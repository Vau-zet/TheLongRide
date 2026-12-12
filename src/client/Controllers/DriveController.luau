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

local function step(dt: number)
	local s = seat
	local ch = chassis
	if not s or not ch or not ch.Parent then
		return
	end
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

	-- Kletterhilfe: haengt der Wagen mit Gas fest (Stein, Baumstamm, Bordstein),
	-- wird die Front leicht angehoben und nach vorn geschoben
	if state.engineOn and state.gear > 0 and inThrottle > 0.5 and speed < 2.5 then
		stuckTime += dt
	else
		stuckTime = math.max(stuckTime - dt * 2, 0)
	end
	if stuckTime > 0.35 and stuckTime < 3 then
		local cf = ch.CFrame
		local front = cf.Position + cf.LookVector * (ch.Size.Z * 0.4)
		local impulse = (Vector3.yAxis * cfg.ClimbLiftG + cf.LookVector * cfg.ClimbPushG) * mass * g * dt
		ch:ApplyImpulseAtPosition(impulse, front)
	end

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

	-- Kraefte (gesamt, in Masse * Studs/s^2)
	local ratio = gearRatio(state.gear)
	local weight = mass * g
	local driveForce = 0
	if shiftTimer <= 0 then
		driveForce = weight * e.AccelG * torqueCurve(rpm) * throttleSmooth * (ratio / cfg.Gears[1])
	end
	-- Nasse Strasse: weniger Haftung (Reifen-Reibung), laengere Bremswege,
	-- Raeder drehen beim Anfahren eher durch, Lenkung traeger
	local rain = (Lighting:GetAttribute("Rain") :: number?) or 0
	wetness += (rain - wetness) * math.min(dt * 0.05, 1)
	local grip = 1 - cfg.RainGripLoss * wetness
	local friction = cfg.TireFriction * grip
	if math.abs(friction - lastFriction) > 0.02 then
		lastFriction = friction
		for _, w in wheels do
			local pp = w.part.CurrentPhysicalProperties
			w.part.CustomPhysicalProperties = PhysicalProperties.new(pp.Density, friction, pp.Elasticity, 10, 1)
		end
	end
	local brakeForce = weight * cfg.BrakeG * brake * grip
	local handForce = if handbrakeKey then weight * cfg.HandbrakeG * grip else 0
	local engineBrake = if throttleSmooth < 0.05 and state.gear > 0
		then weight * e.EngineBrakeG * math.clamp(rpm / e.RedlineRPM, 0, 1)
		else 0
	local flats = if gameState then (gameState:GetAttribute("FlatTires") :: number?) or 0 else 0
	driveForce *= math.max(0.2, 1 - flats * Config.Tires.DriveLossPerFlat)
	driveForce *= 1 - 0.5 * cfg.RainGripLoss * wetness
	local rolling = weight * cfg.RollingG * (1 + flats * Config.Tires.RollingPerFlat)

	-- Radgeschwindigkeit, bei der der Motor die Drehzahlgrenze erreicht
	local topOmega = (e.RedlineRPM * 2 * math.pi / 60) / (ratio * cfg.FinalDrive)
	if state.gear < 0 then
		topOmega = math.min(topOmega, cfg.MaxReverseSpeed / R)
	end
	-- Raddrehung: vorwaerts (-Z) entspricht negativer Drehung um die Radachse
	local forwardSign = -cfg.DriveSign
	local dirSign = if state.gear < 0 then -1 else 1

	local nDriven = 0
	for _, w in wheels do
		if w.driven then
			nDriven += 1
		end
	end
	nDriven = math.max(nDriven, 1)

	for _, w in wheels do
		local share = if w.front then cfg.BrakeFront / 2 else (1 - cfg.BrakeFront) / 2
		local hold = brakeForce * share + rolling / 4
		if not w.front then
			hold += handForce / 2
		end
		if w.driven then
			hold += engineBrake / nDriven
		end
		if w.driven and driveForce > 0 and brake < 0.05 and not handbrakeKey then
			w.axle.AngularVelocity = forwardSign * dirSign * topOmega
			w.axle.MotorMaxTorque = driveForce / nDriven * R
		else
			w.axle.AngularVelocity = 0
			w.axle.MotorMaxTorque = hold * R
		end
	end

	-- Lenkung: geglaettet, bei Tempo weniger Einschlag
	local steerRate = if math.abs(inSteer) > math.abs(steerSmooth) or inSteer * steerSmooth < 0
		then cfg.SteerSpeed
		else cfg.SteerReturnSpeed
	steerSmooth = approach(steerSmooth, inSteer, steerRate * dt * (1 - 0.3 * wetness))
	local speedRatio = math.clamp(math.abs(speed) / cfg.MaxSpeed, 0, 1)
	local maxAngle = cfg.MaxSteerAngle * (1 - cfg.SteerAtSpeed * speedRatio)
	-- SteerFloat > 0 = rechts. Negativer Servowinkel = Rad zeigt nach rechts.
	-- Ackermann wird fuer die gewollte Richtung gerechnet, SteerSign dreht nur den Servo.
	local pull = if math.abs(speed) > 3 then flats * Config.Tires.SteerPullPerFlat else 0
	local center = -math.clamp(steerSmooth + pull, -1, 1) * maxAngle
	local leftAngle, rightAngle = steerAngles(center)
	for _, w in wheels do
		if w.steer then
			w.steer.TargetAngle = (if w.left then leftAngle else rightAngle) * cfg.SteerSign
		end
	end

	-- Ohne Lenkeingabe faehrt der Wagen geradeaus; Trudeln nach Unfaellen begrenzen
	local spin = ch.AssemblyAngularVelocity
	if spin.Magnitude > 2.5 then
		spin = spin.Unit * 2.5
		ch.AssemblyAngularVelocity = spin
	end
	if inSteer == 0 and math.abs(speed) > 3 then
		ch.AssemblyAngularVelocity = Vector3.new(spin.X, spin.Y * math.max(1 - 6 * dt, 0), spin.Z)
	end

	-- Stabilisator: daempft Wanken und Nicken, solange das Fahrzeug aufrecht steht
	local t = antiRoll
	if t then
		local cf = ch.CFrame
		if cf.UpVector.Y > 0.4 then
			local fwd, right = cf.LookVector, cf.RightVector
			local roll = math.asin(math.clamp(right.Y, -1, 1))
			local pitch = math.asin(math.clamp(fwd.Y, -1, 1))
			local av = ch.AssemblyAngularVelocity
			local k = weight * cfg.AntiRoll
			local inertia = mass * (track * track) / 12
			local c = 2 * cfg.AntiRollDamping * math.sqrt(k * inertia)
			local rollTorque = math.clamp(k * roll - c * av:Dot(fwd), -k * 0.4, k * 0.4)
			-- Nicken nur daempfen (Bremsen/Anfahren), nicht festhalten
			local pitchTorque = -c * 0.5 * av:Dot(right) - k * 0.15 * pitch
			t.Torque = fwd * rollTorque + right * pitchTorque
		else
			t.Torque = Vector3.zero
		end
	end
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
