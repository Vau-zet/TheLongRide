--!strict
-- Fahrsystem des Wohnmobils. Laeuft nur beim Spieler am Steuer.
-- Der Fahrer ist Network Owner des Fahrzeugs, deshalb wirken die hier
-- gesetzten Werte (Motor, Bremsen, Lenkung, Stabilisator) sofort und ohne
-- Verzoegerung. Strecke und Benzin zaehlt weiterhin der Server.
--
-- Modell: Motor mit Drehmomentkurve, 4-Gang-Automatik mit Rueckwaertsgang,
-- Bremsen mit Verteilung vorne/hinten, Handbremse, Motorbremse,
-- Rollwiderstand, Lenkung mit Ackermann-Winkeln und geschwindigkeits-
-- abhaengigem Einschlag, Stabilisator gegen Wanken.
--
-- Tasten: W/S Gas und Bremse (im Stand S = rueckwaerts), A/D lenken,
-- Q Handbremse, L Licht, Leertaste aussteigen.
-- Controller: RT Gas, LT Bremse/rueckwaerts, linker Stick lenken, X Handbremse,
-- Y Licht, RB/LB Gang +/-, Steuerkreuz hoch Getriebe, A aussteigen.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local DriveController = {}

type Wheel = {
	part: BasePart,
	axle: HingeConstraint,
	steer: HingeConstraint?,
	front: boolean,
	driven: boolean,
	left: boolean,
}

export type State = {
	active: boolean,
	gear: number, -- -1 = R, 1..4
	rpm: number,
	speed: number, -- Studs/s, vorwaerts positiv
	throttle: number,
	brake: number,
	handbrake: boolean,
	engineOn: boolean,
	manual: boolean, -- Schaltgetriebe statt Automatik
}

local state: State = {
	active = false,
	gear = 1,
	rpm = 0,
	speed = 0,
	throttle = 0,
	brake = 0,
	handbrake = false,
	engineOn = false,
	manual = false,
}

local cfg = Config.Vehicle
local player = Players.LocalPlayer

local seat: VehicleSeat? = nil
local chassis: BasePart? = nil
local antiRoll: Torque? = nil
local wheels: { Wheel } = {}
local wheelBase = 22
local track = 10.4

local throttleSmooth = 0
local steerSmooth = 0
local shiftTimer = 0
local reverseHold = 0
local handbrakeKey = false
local stuckTime = 0
local wetness = 0 -- 0 trocken .. 1 klatschnass (folgt dem Regen langsam)
local lastFriction = -1
local shiftRequest = 0 -- Schaltwunsch im manuellen Modus (+1/-1)

-- Aktueller Lenkeinschlag -1..1 (nur gueltig, wenn man selbst faehrt)
function DriveController.getSteer(): number
	return steerSmooth
end

function DriveController.getState(): State
	return state
end

local function approach(current: number, target: number, step: number): number
	if current < target then
		return math.min(current + step, target)
	end
	return math.max(current - step, target)
end

-- Drehmoment relativ zum Hoechstwert (0..1) bei einer Drehzahl
local function torqueCurve(rpm: number): number
	local e = cfg.Engine
	if rpm >= e.RedlineRPM then
		return 0 -- Drehzahlbegrenzer
	end
	if rpm <= e.PeakRPM then
		local t = math.clamp((rpm - e.IdleRPM) / (e.PeakRPM - e.IdleRPM), 0, 1)
		return 0.75 + 0.25 * t
	end
	local t = (rpm - e.PeakRPM) / (e.RedlineRPM - e.PeakRPM)
	return 1 - 0.45 * t * t
end

local function gearRatio(gear: number): number
	if gear < 0 then
		return cfg.ReverseGear
	end
	return cfg.Gears[gear]
end

local function rpmFor(speed: number, gear: number): number
	local wheelOmega = math.abs(speed) / cfg.WheelRadius
	return wheelOmega * gearRatio(gear) * cfg.FinalDrive * 60 / (2 * math.pi)
end

local function collect(rvModel: Model, ch: BasePart)
	table.clear(wheels)
	local frontZ, rearZ, xs = 0, 0, 0
	local nFront, nRear = 0, 0
	for _, p in rvModel:GetChildren() do
		if p:IsA("BasePart") and (p.Name == "WheelFront" or p.Name == "WheelRear") then
			local axle = p:FindFirstChild("Axle")
			if not (axle and axle:IsA("HingeConstraint")) then
				continue
			end
			local localPos = ch.CFrame:PointToObjectSpace(p.Position)
			local front = p:GetAttribute("Front") == true
			-- Lenk-Servo: sitzt am Achsschenkel, an dem die Radachse haengt
			local steer: HingeConstraint? = nil
			local hubAtt = axle.Attachment0
			local hub = hubAtt and hubAtt.Parent
			if front and hub then
				local h = hub:FindFirstChild("Steer")
				if h and h:IsA("HingeConstraint") then
					steer = h
				end
			end
			table.insert(wheels, {
				part = p,
				axle = axle,
				steer = steer,
				front = front,
				driven = p:GetAttribute("Driven") == true,
				left = localPos.X < 0,
			})
			xs = math.max(xs, math.abs(localPos.X))
			if front then
				frontZ += localPos.Z
				nFront += 1
			else
				rearZ += localPos.Z
				nRear += 1
			end
		end
	end
	if nFront > 0 and nRear > 0 then
		wheelBase = math.abs(rearZ / nRear - frontZ / nFront)
		track = xs * 2
	end
end

local control: RemoteEvent? = nil

-- Tasten nur binden, solange man faehrt (sonst stoeren die Touch-Buttons)
local function bindControls()
	ContextActionService:BindAction("RVHandbrake", function(_, inputState)
		handbrakeKey = inputState == Enum.UserInputState.Begin
		return Enum.ContextActionResult.Sink
	end, true, Enum.KeyCode.Q, Enum.KeyCode.ButtonX)
	ContextActionService:SetTitle("RVHandbrake", "Handbremse")
	ContextActionService:BindAction("RVLights", function(_, inputState)
		if inputState == Enum.UserInputState.Begin and control then
			control:FireServer("lights")
		end
		return Enum.ContextActionResult.Sink
	end, true, Enum.KeyCode.L, Enum.KeyCode.ButtonY)
	ContextActionService:SetTitle("RVLights", "Licht")
	ContextActionService:BindAction("RVGearMode", function(_, inputState)
		if inputState == Enum.UserInputState.Begin then
			state.manual = not state.manual
		end
		return Enum.ContextActionResult.Sink
	end, true, Enum.KeyCode.M, Enum.KeyCode.DPadUp)
	ContextActionService:SetTitle("RVGearMode", "Getriebe")
	ContextActionService:BindAction("RVShiftUp", function(_, inputState)
		if inputState == Enum.UserInputState.Begin then
			shiftRequest = 1
		end
		return Enum.ContextActionResult.Sink
	end, true, Enum.KeyCode.LeftShift, Enum.KeyCode.E, Enum.KeyCode.ButtonR1)
	ContextActionService:SetTitle("RVShiftUp", "Gang +")
	ContextActionService:BindAction("RVShiftDown", function(_, inputState)
		if inputState == Enum.UserInputState.Begin then
			shiftRequest = -1
		end
		return Enum.ContextActionResult.Sink
	end, true, Enum.KeyCode.LeftControl, Enum.KeyCode.R, Enum.KeyCode.ButtonL1)
	ContextActionService:SetTitle("RVShiftDown", "Gang -")
end

local function unbindControls()
	ContextActionService:UnbindAction("RVHandbrake")
	ContextActionService:UnbindAction("RVLights")
	ContextActionService:UnbindAction("RVGearMode")
	ContextActionService:UnbindAction("RVShiftUp")
	ContextActionService:UnbindAction("RVShiftDown")
end

local function attach(s: VehicleSeat)
	lastFriction = -1
	local rvModel = s.Parent
	local ch = rvModel and rvModel:FindFirstChild("Chassis")
	if not (rvModel and rvModel:IsA("Model") and ch and ch:IsA("BasePart")) then
		return
	end
	seat = s
	chassis = ch
	local t = ch:FindFirstChild("AntiRoll")
	antiRoll = if t and t:IsA("Torque") then t else nil
	collect(rvModel, ch)
	throttleSmooth, steerSmooth, shiftTimer, reverseHold = 0, 0, 0, 0
	state.gear = 1
	state.active = true
	bindControls()
end

local function detach()
	if state.active then
		unbindControls()
	end
	seat = nil
	chassis = nil
	antiRoll = nil
	table.clear(wheels)
	state.active = false
	state.handbrake = false
	handbrakeKey = false
end

-- Lenkwinkel je Rad (Ackermann: kurveninneres Rad schlaegt staerker ein)
local function steerAngles(center: number): (number, number)
	-- liefert (links, rechts) in Grad; center > 0 = Rad zeigt nach links
	if math.abs(center) < 0.05 then
		return center, center
	end
	local radius = wheelBase / math.tan(math.rad(math.abs(center)))
	local inner = math.deg(math.atan(wheelBase / math.max(radius - track / 2, 0.5)))
	local outer = math.deg(math.atan(wheelBase / (radius + track / 2)))
	local sign = if center > 0 then 1 else -1
	if center > 0 then
		return sign * inner, sign * outer -- Linkskurve: links innen
	end
	return sign * outer, sign * inner
end

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.RespectCanCollide = true

-- Alle beweglichen Baugruppen des Wohnmobils (Aufbau, Raeder, Achsen)
local function assemblies(model: Instance): { BasePart }
	local out = {}
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and not p.Anchored and p.AssemblyRootPart == p then
			table.insert(out, p)
		end
	end
	return out
end

-- Notbremse, falls die Physik ausrastet: Wagen anhalten (ohne Teleport)
local function rescue(ch: BasePart): boolean
	local v = ch.AssemblyLinearVelocity.Magnitude
	if v == v and v <= 110 then
		return false
	end
	for _, p in assemblies(ch.Parent :: Instance) do
		p.AssemblyLinearVelocity = Vector3.zero
		p.AssemblyAngularVelocity = Vector3.zero
	end
	return true
end

local function step(dt: number)
	local s = seat
	local ch = chassis
	if not s or not ch or not ch.Parent then
		return
	end
	if rescue(ch) then
		return
	end
	dt = math.min(dt, 1 / 30)
	local mass = (ch:GetAttribute("TotalMass") :: number?) or ch.AssemblyMass
	local g = workspace.Gravity
	local R = cfg.WheelRadius
	local e = cfg.Engine

	local gameState = ReplicatedStorage:FindFirstChild("GameState")
	local fuel = if gameState then (gameState:GetAttribute("Fuel") :: number?) or 0 else 0
	local engine = if gameState then (gameState:GetAttribute("Engine") :: number?) or 100 else 100
	state.engineOn = fuel > 0 and engine > 0

	local speed = ch.AssemblyLinearVelocity:Dot(ch.CFrame.LookVector)
	state.speed = speed
	local inThrottle = s.ThrottleFloat
	-- Tastatur direkt lesen: nur solange A/D gedrueckt ist wird gelenkt
	local inSteer = s.SteerFloat
	if UserInputService.KeyboardEnabled and UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then
		local right = UserInputService:IsKeyDown(Enum.KeyCode.D) or UserInputService:IsKeyDown(Enum.KeyCode.Right)
		local left = UserInputService:IsKeyDown(Enum.KeyCode.A) or UserInputService:IsKeyDown(Enum.KeyCode.Left)
		inSteer = (if right then 1 else 0) - (if left then 1 else 0)
	end

	-- Controller analog lesen (Trigger = Pedale, linker Stick = Lenkung)
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		local rt, lt, stickX = 0, 0, 0
		for _, input in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
			if input.KeyCode == Enum.KeyCode.ButtonR2 then
				rt = input.Position.Z
			elseif input.KeyCode == Enum.KeyCode.ButtonL2 then
				lt = input.Position.Z
			elseif input.KeyCode == Enum.KeyCode.Thumbstick1 then
				stickX = input.Position.X
			end
		end
		local dead = 0.15
		local function shape(x: number): number
			if math.abs(x) < dead then
				return 0
			end
			return math.sign(x) * (math.abs(x) - dead) / (1 - dead)
		end
		inThrottle = math.clamp(shape(rt) - shape(lt), -1, 1)
		inSteer = shape(stickX)
	end

	inSteer = (s:GetAttribute("TestSteer") :: number?) or inSteer

	-- Gangwahl: im Stand S halten = Rueckwaertsgang, W = vorwaerts
	if state.manual then
		-- Schaltgetriebe: Rueckwaertsgang nur fast im Stand
		if shiftRequest > 0 then
			if state.gear < 0 then
				if speed > -1.5 then
					state.gear = 1
				end
			elseif state.gear < #cfg.Gears then
				state.gear += 1
				shiftTimer = cfg.ShiftTime
			end
		elseif shiftRequest < 0 then
			if state.gear > 1 then
				state.gear -= 1
				shiftTimer = cfg.ShiftTime * 0.6
			elseif state.gear == 1 and math.abs(speed) < 1.2 then
				state.gear = -1
			end
		end
		shiftRequest = 0
	elseif state.gear < 0 then
		if inThrottle > 0.1 and speed > -1.5 then
			state.gear = 1
		end
	else
		if inThrottle < -0.1 and math.abs(speed) < 1.2 then
			reverseHold += dt
			if reverseHold > 0.25 then
				state.gear = -1
			end
		else
			reverseHold = 0
		end
	end

	-- Pedale je nach Fahrtrichtung
	local accel, brake = 0, 0
	if state.gear > 0 then
		accel, brake = math.max(inThrottle, 0), math.max(-inThrottle, 0)
	else
		accel, brake = math.max(-inThrottle, 0), math.max(inThrottle, 0)
	end
	if not state.engineOn then
		accel = 0
	end
	local rate = if accel > throttleSmooth then cfg.ThrottleRise else cfg.ThrottleFall
	throttleSmooth = approach(throttleSmooth, accel, rate * dt)
	state.throttle = throttleSmooth
	state.brake = brake
	state.handbrake = handbrakeKey

	-- Drehzahl aus der Geschwindigkeit, im Stand schleift die Kupplung (Leerlauf)
	local rpm = rpmFor(speed, state.gear)
	rpm = math.max(rpm, e.IdleRPM + throttleSmooth * 900)

	-- Automatik
	shiftTimer = math.max(shiftTimer - dt, 0)
	if state.gear > 0 and shiftTimer <= 0 and not state.manual then
		if rpm > e.UpshiftRPM and state.gear < #cfg.Gears and throttleSmooth > 0.1 then
			state.gear += 1
			shiftTimer = cfg.ShiftTime
		elseif state.gear > 1 then
			local lower = rpmFor(speed, state.gear - 1)
			local kickdown = throttleSmooth > 0.95 and lower < e.UpshiftRPM - 400
			if (rpmFor(speed, state.gear) < e.DownshiftRPM and lower < e.RedlineRPM * 0.9) or kickdown then
				state.gear -= 1
				shiftTimer = cfg.ShiftTime * 0.6
			end
		end
		rpm = math.max(rpmFor(speed, state.gear), e.IdleRPM + throttleSmooth * 900)
	end
	state.rpm = math.min(rpm, e.RedlineRPM)

	-- Einfaches, stabiles Fahrmodell: der Wagen ist ein starrer Koerper.
	-- Tempo, Hoehe und Drehung werden direkt gesetzt.
	steerSmooth = approach(steerSmooth, inSteer, cfg.SteerSpeed * dt)
	local flats = if gameState then (gameState:GetAttribute("FlatTires") :: number?) or 0 else 0

	local flat = Vector3.new(ch.CFrame.LookVector.X, 0, ch.CFrame.LookVector.Z)
	if flat.Magnitude < 0.1 then
		return
	end
	flat = flat.Unit
	local velocity = ch.AssemblyLinearVelocity
	local v = velocity:Dot(flat)

	local top = cfg.MaxSpeed * math.max(0.35, 1 - flats * 0.2)
	if handbrakeKey or brake > 0 then
		v = approach(v, 0, (45 * brake + (if handbrakeKey then 25 else 0)) * dt)
	elseif throttleSmooth > 0 then
		if state.gear < 0 then
			v = approach(v, -cfg.MaxReverseSpeed, 14 * throttleSmooth * dt)
		else
			-- schweres Fahrzeug: kraeftig anfahren, oben heraus zaeh
			local frac = math.clamp(v / top, 0, 1)
			local pull = cfg.Accel * math.max(cfg.AccelMinFactor, 1 - frac * frac)
			if shiftTimer > 0 then
				pull *= 0.15 -- beim Schalten kurz kaum Zug
			end
			v = approach(v, top, pull * throttleSmooth * dt)
		end
	else
		v = approach(v, 0, 8 * dt)
	end

	-- An der Bushaltestelle sanft von selbst halten, waehrend der Szene stehen bleiben
	local scene = player:GetAttribute("InScene") :: Vector3?
	local stopPos = scene or ch:GetAttribute("StopPos") :: Vector3?
	if stopPos and (v > 0 or scene) then
		local ahead = (stopPos - ch.Position):Dot(flat)
		local lateral = ((stopPos - ch.Position) * Vector3.new(1, 0, 1) - flat * ahead).Magnitude
		if ahead > -6 and lateral < 36 then
			-- In der Szene rollt der Wagen allein bis zur Haltestelle
			if scene then
				v = math.max(v, 16)
			end
			v = math.min(v, math.sqrt(60 * math.max(ahead, 0)))
		end
	end

	groundParams.FilterDescendantsInstances = { ch.Parent :: Instance, player.Character :: Instance }
	local hit = workspace:Raycast(ch.Position, Vector3.new(0, -12, 0), groundParams)
	local vy = velocity.Y
	if hit then
		vy = math.clamp((hit.Position.Y + 5.3 - ch.Position.Y) * 8, -15, 12) + workspace.Gravity * dt
	end

	-- Seitenhalt: kein Rutschen (ausser mit Handbremse)
	local side = velocity - Vector3.yAxis * velocity.Y
	side -= flat * side:Dot(flat)
	side *= if handbrakeKey then 0.96 else 0

	ch.AssemblyLinearVelocity = flat * v + side + Vector3.yAxis * vy

	-- Lenken: gleichmaessig, bei hohem Tempo sanfter, im Stand gar nicht
	local yaw = -steerSmooth * (if handbrakeKey then 1.7 else 1.1) * math.clamp(v / 14, -1, 1)
	local limit = 38 / math.max(math.abs(v), 1)
	yaw = math.clamp(yaw, -limit, limit)
	-- immer aufrecht halten
	-- Auf Steigungen mit der Fahrbahn nicken (Normale der Strasse), sonst waagerecht
	local targetUp = Vector3.yAxis
	if hit and hit.Normal.Y > 0.9 then
		targetUp = hit.Normal
	end
	local level = ch.CFrame.UpVector:Cross(targetUp) * 6
	ch.AssemblyAngularVelocity = Vector3.new(level.X, yaw, level.Z)
end

local function onSeatChanged(hum: Humanoid)
	local sp = hum.SeatPart
	if sp and sp:IsA("VehicleSeat") and sp.Name == "DriverSeat" then
		attach(sp)
	else
		detach()
	end
end

local function onCharacter(char: Model)
	detach()
	local hum = char:WaitForChild("Humanoid", 10)
	if hum and hum:IsA("Humanoid") then
		hum:GetPropertyChangedSignal("SeatPart"):Connect(function()
			onSeatChanged(hum)
		end)
		onSeatChanged(hum)
	end
end

function DriveController.init()
	control = Remotes.get("VehicleControl")
end

function DriveController.start()
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
	-- Vor der Physik rechnen, damit die Werte im selben Schritt wirken
	RunService.PreSimulation:Connect(function(dt)
		if state.active then
			step(dt)
		end
	end)
end

return DriveController
