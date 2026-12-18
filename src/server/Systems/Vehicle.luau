--!strict
-- Wohnmobil: Erzeugen, Strecke, Benzin, Licht, Tuer, Tanken.
-- Gefahren wird auf dem Client des Fahrers (Client/Controllers/DriveController):
-- Er ist Network Owner und setzt Motor, Bremsen, Lenkung und Stabilisator selbst,
-- damit es ohne Verzoegerung reagiert. Ohne Fahrer haelt der Server das
-- Fahrzeug mit der Parkbremse fest.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(script.Parent.Parent.Net)
local RVBuilder = require(script.Parent.Parent.Builders.RVBuilder)
local SoundFx = require(ReplicatedStorage.Shared.SoundFx)
local SoundIds = require(ReplicatedStorage.Shared.SoundIds)
local GameState = require(script.Parent.GameState)
local Storage = require(script.Parent.Storage)
local World = require(script.Parent.World)

local Vehicle = {}

local rv: RVBuilder.RVParts? = nil
local connections: { RBXScriptConnection } = {}
local lastPos: Vector3? = nil
local lastCrash = 0
local lastSpeed = 0
local lastSafeCF: CFrame? = nil
local lastSafeAt = 0
local tireRng = Random.new()

-- Fenster und Innenlicht: nur der Server aendert den Zustand, alle sehen es.
local WINDOW_SLIDE = 3 -- Studs: so weit faehrt die Scheibe beim Oeffnen nach unten
local windowClosed: { [BasePart]: CFrame } = {} -- geschlossene Lage je Scheibe
local windowHolder: { [BasePart]: BasePart } = {} -- feste Platte fuer den Prompt
local windowToken: { [BasePart]: number } = {} -- laufende Bewegung je Scheibe
local interiorOn = true

local function disconnectAll()
	for _, c in connections do
		c:Disconnect()
	end
	table.clear(connections)
end

function Vehicle.getRV(): RVBuilder.RVParts?
	return rv
end

-- Vorwaertsgeschwindigkeit in Studs/s (negativ = rueckwaerts)
function Vehicle.getForwardSpeed(): number
	if not rv then
		return 0
	end
	local c = rv.chassis
	return c.AssemblyLinearVelocity:Dot(c.CFrame.LookVector)
end

-- Ist ein Punkt im Innenraum? (lokale Box des Aufbaus)
function Vehicle.isInside(pos: Vector3): boolean
	if not rv then
		return false
	end
	local p = rv.chassis.CFrame:PointToObjectSpace(pos)
	return math.abs(p.X) < 6 and math.abs(p.Z) < 17 and p.Y > -1 and p.Y < 10
end

-- Tür schwenkt um die vordere Kante nach außen (Weld "DoorWeld", siehe RVBuilder)
local DOOR_ANGLE = math.rad(100)
local doorClosedC0: CFrame? = nil
local doorToken = 0

local function setDoor(open: boolean, silent: boolean?)
	if not rv then
		return
	end
	local door = rv.door
	local was = door:GetAttribute("Open") == true
	door:SetAttribute("Open", open)
	local prompt = door:FindFirstChildOfClass("ProximityPrompt")
	if prompt then
		prompt.ActionText = if open then "Schließen" else "Öffnen"
	end
	local weld = door:FindFirstChild("DoorWeld")
	if not weld or not weld:IsA("Weld") then
		-- altes Verhalten ohne Gelenk: einfach durchlässig machen
		door.CanCollide = not open
		door.Transparency = if #rv.doorVisuals > 0 then 1 else (if open then 0.85 else 0)
		for _, v in rv.doorVisuals do
			v.Transparency = if open then 1 else (v:GetAttribute("BaseTransparency") :: number? or 0)
		end
		return
	end
	if #rv.doorVisuals > 0 then
		door.Transparency = 1
	end
	local closed = doorClosedC0 or weld.C0
	doorClosedC0 = closed
	-- Scharnier: Außenkante, vorne (kleineres Z)
	local hinge = CFrame.new(door.Size.X / 2, 0, -door.Size.Z / 2)
	local openC0 = closed * hinge * CFrame.Angles(0, DOOR_ANGLE, 0) * hinge:Inverse()
	local from = weld.C0
	local to = if open then openC0 else closed
	doorToken += 1
	local token = doorToken
	if open then
		door.CanCollide = false
	end
	if not silent and was ~= open then
		SoundFx.play(door, if open then SoundIds.DoorOpen else SoundIds.DoorClose, 0.7, 1, 3)
	end
	task.spawn(function()
		local t = 0
		local dur = if open then 0.55 else 0.45
		while t < 1 do
			t = math.min(1, t + task.wait() / dur)
			if token ~= doorToken or not weld.Parent then
				return
			end
			local a = if open then 1 - (1 - t) ^ 3 else t * t
			weld.C0 = from:Lerp(to, a)
		end
		if not open and token == doorToken then
			door.CanCollide = true
		end
	end)
end

local setupTirePrompt: (RVBuilder.RVParts) -> ()

-- Fenster -------------------------------------------------------------------
-- Die Scheiben haengen an einem Weld (siehe RVBuilder). Der Server schiebt die
-- Scheibe beim Oeffnen in die Wand; das sehen alle Spieler.

local function windowPrompt(pane: BasePart): ProximityPrompt?
	local holder = windowHolder[pane]
	return holder and holder:FindFirstChildOfClass("ProximityPrompt")
end

local function setWindow(pane: BasePart, open: boolean)
	local weld = pane:FindFirstChild("WindowWeld")
	if not weld or not weld:IsA("Weld") then
		return
	end
	local closed = windowClosed[pane] or weld.C0
	windowClosed[pane] = closed
	local token = (windowToken[pane] or 0) + 1
	windowToken[pane] = token
	pane:SetAttribute("Open", open)
	local from = weld.C0
	local to = if open then closed * CFrame.new(0, -WINDOW_SLIDE, 0) else closed
	task.spawn(function()
		local t = 0
		while t < 1 do
			t = math.min(1, t + task.wait() / 0.4)
			if windowToken[pane] ~= token or not pane.Parent or not weld.Parent then
				return
			end
			local a = t * t * (3 - 2 * t) -- weich anfahren und anhalten
			weld.C0 = from:Lerp(to, a)
		end
	end)
	local prompt = windowPrompt(pane)
	if prompt then
		prompt.ActionText = if open then "Schließen" else "Öffnen"
	end
end

local function setupWindows(parts: RVBuilder.RVParts)
	for _, pane in parts.windows do
		local weld = pane:FindFirstChild("WindowWeld")
		if not weld or not weld:IsA("Weld") then
			continue
		end
		windowClosed[pane] = weld.C0
		pane:SetAttribute("Open", false)
		-- Die Platte bleibt an der Wand, damit der Prompt beim offenen Fenster
		-- nicht mit der Scheibe in die Wand faehrt.
		local holder = Instance.new("Part")
		holder.Name = "WindowPrompt"
		holder.Size = Vector3.new(0.5, 2, 0.5)
		holder.CFrame = pane.CFrame
		holder.Transparency = 1
		holder.CanCollide = false
		holder.CanQuery = false
		holder.CanTouch = false
		holder.Massless = true
		holder.Parent = parts.model
		local holderWeld = Instance.new("WeldConstraint")
		holderWeld.Part0 = parts.chassis
		holderWeld.Part1 = holder
		holderWeld.Parent = holder
		windowHolder[pane] = holder

		local prompt = Instance.new("ProximityPrompt")
		prompt.ObjectText = "Fenster"
		prompt.ActionText = "Öffnen"
		prompt.MaxActivationDistance = 7
		prompt.RequiresLineOfSight = false
		prompt.Parent = holder
		prompt.Triggered:Connect(function(player)
			local char = player.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if not hum or hum.Health <= 0 then
				return
			end
			setWindow(pane, not (pane:GetAttribute("Open") == true))
			SoundFx.play(holder, SoundIds.Window, 0.5, 1.6, 2.5)
		end)
	end
end

-- Innenlicht -----------------------------------------------------------------

local function setInteriorLights(parts: RVBuilder.RVParts, on: boolean)
	interiorOn = on
	for _, l in parts.interiorLights do
		l.Enabled = on
	end
	for _, p in parts.interiorPanels do
		p.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
		p.Color = if on then Color3.fromRGB(200, 165, 120) else Color3.fromRGB(85, 80, 72)
	end
	parts.model:SetAttribute("InteriorLights", on)
	local sw = parts.lightSwitch
	if sw then
		sw:SetAttribute("On", on)
		local prompt = sw:FindFirstChildOfClass("ProximityPrompt")
		if prompt then
			prompt.ActionText = if on then "Licht aus" else "Licht an"
		end
	end
end

local function setupLightSwitch(parts: RVBuilder.RVParts)
	local sw = parts.lightSwitch
	if not sw then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.ObjectText = "Lichtschalter"
	prompt.ActionText = "Licht aus"
	prompt.MaxActivationDistance = 7
	prompt.RequiresLineOfSight = false
	prompt.Parent = sw
	prompt.Triggered:Connect(function(player)
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 then
			return
		end
		setInteriorLights(parts, not interiorOn)
		SoundFx.play(sw, SoundIds.LightSwitch, 0.7, 1, 2)
	end)
	setInteriorLights(parts, true)
end

-- Sitzen nur noch per E-Taste (kein versehentliches Hinsetzen beim Beruehren)
local function seatPrompt(seat: Seat | VehicleSeat, text: string, object: string, onSit: (() -> ())?)
	seat.CanTouch = false
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = text
	prompt.ObjectText = object
	prompt.MaxActivationDistance = 6
	prompt.RequiresLineOfSight = false
	prompt.Parent = seat
	prompt.Triggered:Connect(function(player)
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health > 0 and not hum.SeatPart and not seat.Occupant then
			seat:Sit(hum)
			if onSit then
				onSit()
			end
		end
	end)
	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		prompt.Enabled = seat.Occupant == nil
	end)
end

local function setupSeats(parts: RVBuilder.RVParts)
	seatPrompt(parts.driverSeat, "Fahren", "Fahrersitz")
	for _, s in parts.passengerSeats do
		seatPrompt(s, "Hinsetzen", if s.Name == "PassengerSeat" then "Beifahrersitz" else "Sitzbank")
	end
	-- Bett: liegender Schlafplatz (zaehlt wie Ausruhen auf einem Sitz)
	local mattress = parts.model:FindFirstChild("Mattress")
	if mattress and mattress:IsA("BasePart") then
		local bed = Instance.new("Seat")
		bed.Name = "BedSeat"
		bed.Size = Vector3.new(3, 0.2, 3)
		bed.CFrame = mattress.CFrame * CFrame.new(0, mattress.Size.Y / 2, 0)
		bed.Transparency = 1
		bed.CanCollide = false
		bed.Massless = true
		bed.Parent = parts.model
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = parts.chassis
		weld.Part1 = bed
		weld.Parent = bed
		seatPrompt(bed, "Schlafen", "Bett", function()
			local seatWeld = bed:FindFirstChild("SeatWeld")
			if seatWeld and seatWeld:IsA("Weld") then
				seatWeld.C1 = CFrame.identity
				seatWeld.C0 = CFrame.new(0, 0.8, 0) * CFrame.Angles(math.rad(90), 0, 0)
			end
		end)
	end
end

local function setupDoor(parts: RVBuilder.RVParts)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ObjectText = "Tür"
	prompt.ActionText = "Öffnen"
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.Parent = parts.door
	table.insert(
		connections,
		prompt.Triggered:Connect(function(player)
			local char = player.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if not hum or hum.Health <= 0 then
				return
			end
			setDoor(not parts.door:GetAttribute("Open"))
		end)
	)
	doorClosedC0 = nil
	setDoor(false, true)
end

local function onDriverChanged(parts: RVBuilder.RVParts)
	local occupant = parts.driverSeat.Occupant
	local player = occupant and Players:GetPlayerFromCharacter(occupant.Parent)
	-- Fahrer simuliert die Physik selbst -> keine Verzoegerung beim Lenken.
	-- Ohne Fahrer uebernimmt der Server, damit das stehende Fahrzeug stabil bleibt.
	-- Raeder und Federbeine sind eigene Baugruppen und brauchen denselben Besitzer.
	local assemblies: { BasePart } = { parts.chassis }
	for _, w in parts.wheels do
		table.insert(assemblies, w.wheel)
		table.insert(assemblies, w.strut)
		local knuckle = w.steer and w.steer.Attachment1 and w.steer.Attachment1.Parent
		if knuckle and knuckle:IsA("BasePart") then
			table.insert(assemblies, knuckle)
		end
	end
	for _, p in assemblies do
		if p:CanSetNetworkOwnership() then
			p:SetNetworkOwner(player)
		end
	end
end

local headlightsOn = true
local function setHeadlights(parts: RVBuilder.RVParts, on: boolean)
	headlightsOn = on
	for _, l in parts.headlights do
		l.Enabled = on
	end
	for _, p in parts.headParts do
		p.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
		p.Color = if on then Color3.fromRGB(255, 245, 215) else Color3.fromRGB(150, 150, 140)
	end
	parts.model:SetAttribute("Headlights", on)
end

local lastBrake: boolean? = nil
local lastReverse: boolean? = nil
local function setRearLights(parts: RVBuilder.RVParts, braking: boolean, reversing: boolean)
	if braking ~= lastBrake then
		lastBrake = braking
		for _, l in parts.brakeLights do
			l.Brightness = if braking then 2.5 else 0
		end
		for _, p in parts.tailParts do
			p.Color = if braking then Color3.fromRGB(255, 40, 30) else Color3.fromRGB(150, 18, 18)
		end
	end
	if reversing ~= lastReverse then
		lastReverse = reversing
		for _, l in parts.reverseLights do
			l.Enabled = reversing
		end
	end
end

local function parkBrake(parts: RVBuilder.RVParts)
	local mass = (parts.chassis:GetAttribute("TotalMass") :: number?) or 0
	for _, w in parts.wheels do
		w.axle.AngularVelocity = 0
		w.axle.MotorMaxTorque = mass * workspace.Gravity * RVBuilder.WHEEL_RADIUS * 0.3
		if w.steer then
			w.steer.TargetAngle = 0
		end
	end
	parts.antiRoll.Torque = Vector3.zero
end

local function drive(dt: number)
	local parts = rv
	if not parts then
		return
	end
	local seat = parts.driverSeat
	local hasDriver = seat.Occupant ~= nil
	local speed = Vehicle.getForwardSpeed()
	-- Physik-Ausreisser sind kein Unfall (sonst Motor sofort 0 %)
	if parts.chassis.AssemblyLinearVelocity.Magnitude > 180 or math.abs(lastSpeed) > 180 then
		lastSpeed = speed
		lastPos = nil
		return
	end

	-- Absicherung: nicht ins Nichts fallen, nie verschwinden (Roblox loescht Teile unter -500)
	do
		local cf = parts.chassis.CFrame
		local p0 = cf.Position
		local bad = p0.Y < -12 or p0.Y ~= p0.Y or p0.X ~= p0.X or p0.Z ~= p0.Z or math.abs(p0.X) > 120
		if not bad and p0.Y > 1 and p0.Y < 30 and cf.UpVector.Y > 0.7 and os.clock() - lastSafeAt > 1 then
			lastSafeCF = cf
			lastSafeAt = os.clock()
		end
		if bad and lastSafeCF then
			local safe = lastSafeCF
			parts.model:PivotTo(CFrame.new(safe.Position + Vector3.new(0, 4, 0)) * (safe - safe.Position))
			for _, d in parts.model:GetDescendants() do
				if d:IsA("BasePart") then
					d.AssemblyLinearVelocity = Vector3.zero
					d.AssemblyAngularVelocity = Vector3.zero
				end
			end
			lastPos = nil
			Net.fireAll("Notify", "Das Wohnmobil wurde zurueck auf die Strasse gesetzt.")
			return
		end
		-- Spieler, die ins Nichts gefallen sind, zurueck zum Wohnmobil (statt Tod)
		for _, pl in Players:GetPlayers() do
			local hrp = pl.Character and pl.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hrp and hrp.Position.Y < -25 then
				hrp.AssemblyLinearVelocity = Vector3.zero
				hrp.CFrame = CFrame.new(parts.chassis.Position + Vector3.new(0, 6, -14))
			end
		end
	end

	if hasDriver then
		-- Brems- und Rueckfahrlicht fuer alle sichtbar (Eingabe kommt vom Fahrer-Client)
		local throttle = seat.ThrottleFloat
		local braking = (throttle < -0.05 and speed > 1.5) or (throttle > 0.05 and speed < -1.5)
		local reversing = throttle < -0.05 and speed <= 1.5
		setRearLights(parts, braking, reversing)
	else
		parkBrake(parts)
		local v = parts.chassis.AssemblyLinearVelocity
		parts.chassis.AssemblyLinearVelocity = Vector3.new(v.X * 0.9, v.Y, v.Z * 0.9)
		setRearLights(parts, false, false)
	end

	-- Strecke und Benzinverbrauch (nur horizontal gemessen)
	local fuel = GameState.getFuel()
	local maxSpeed = Config.Vehicle.MaxSpeed
	local pos = parts.chassis.Position
	if lastPos then
		local delta = Vector3.new(pos.X - lastPos.X, 0, pos.Z - lastPos.Z).Magnitude
		-- Teleport/Physik-Ausreisser ignorieren
		if delta < maxSpeed * 2 * math.max(dt, 1 / 60) then
			GameState.addDistance(delta)
			if hasDriver then
				GameState.setFuel(fuel - delta * Config.Vehicle.FuelPerStud)
				GameState.setEngine(GameState.getEngine() - delta * Config.Engine.WearPerStud)
				if GameState.getFlatTires() < 4 and tireRng:NextNumber() < delta * Config.Tires.PuncturePerStud then
					GameState.setFlatTires(GameState.getFlatTires() + 1)
					Net.fireAll("Notify", "Reifenpanne! Halt an und wechsle den Reifen (hinten am Wohnmobil).")
				end
			end
		end
	end
	lastPos = pos

	-- Unfall: abrupter Geschwindigkeitsverlust beschaedigt den Motor
	local drop = math.abs(lastSpeed) - math.abs(speed)
	if drop > Config.Engine.CrashMinSpeedDrop and os.clock() - lastCrash > 2 then
		lastCrash = os.clock()
		local before = GameState.getEngine()
		GameState.setEngine(before - (drop - Config.Engine.CrashMinSpeedDrop) * Config.Engine.CrashDamagePerStudPerSec)
		Net.fireAll("Notify", string.format("Unfall! Motor bei %d %%.", math.floor(GameState.getEngine())))
		if rv then
			SoundFx.play(rv.chassis, SoundIds.Crash, 1, 0.9 + tireRng:NextNumber() * 0.2, 4)
		end
		if GameState.getFlatTires() < 4 and tireRng:NextNumber() < Config.Tires.CrashFlatChance then
			GameState.setFlatTires(GameState.getFlatTires() + 1)
			Net.fireAll("Notify", "Ein Reifen ist geplatzt!")
		end
	end
	lastSpeed = speed
end

local function onVehicleControl(player: Player, action: any)
	local parts = rv
	if not parts or typeof(action) ~= "string" then
		return
	end
	-- Nur der Fahrer darf schalten
	local occupant = parts.driverSeat.Occupant
	if not occupant or Players:GetPlayerFromCharacter(occupant.Parent) ~= player then
		return
	end
	if action == "lights" then
		setHeadlights(parts, not headlightsOn)
	end
end

-- Scheinwerfer von aussen schalten (z. B. Anomalie "Irrlicht")
function Vehicle.setHeadlights(on: boolean)
	if rv then
		setHeadlights(rv, on)
	end
end

function Vehicle.destroyRV()
	disconnectAll()
	if rv then
		rv.model:Destroy()
		rv = nil
	end
	lastPos = nil
	lastSafeCF = nil
	lastSpeed = 0
	table.clear(windowClosed)
	table.clear(windowHolder)
	table.clear(windowToken)
end

function Vehicle.spawnRV()
	Vehicle.destroyRV()
	local marker = World.getMarker("RVSpawn")
	local spawnCf = marker.CFrame * CFrame.new(0, RVBuilder.GROUND_TO_FLOOR + 0.15, 0)
	local parts = RVBuilder.build(spawnCf)
	local hasVisual = RVBuilder.attachVisual(parts)
	parts.model.Parent = Workspace

	for _, d in parts.model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
		end
	end
	local mass = RVBuilder.tuneSuspension(parts)
	print(string.format("[Vehicle] Wohnmobil erzeugt, Masse %.0f, Blender-Modell: %s", mass, tostring(hasVisual)))

	-- Starrer Wagen: keine Federn und Gelenke, die ausrasten koennen
	for _, d in parts.model:GetDescendants() do
		if d:IsA("Constraint") then
			d.Enabled = false
		end
	end
	for _, d in parts.model:GetDescendants() do
		if d:IsA("BasePart") and d ~= parts.chassis and not d.Anchored and d.AssemblyRootPart ~= parts.chassis then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = parts.chassis
			weld.Part1 = d
			weld.Parent = d
		end
	end

	-- Die starren Raeder drehen sich nicht: ohne Reibung, sonst bleibt der Wagen stehen
	for _, w in parts.wheels do
		w.wheel.CustomPhysicalProperties = PhysicalProperties.new(1, 0, 0, 100, 100)
	end

	setupSeats(parts)

	rv = parts
	lastBrake, lastReverse = nil, nil
	setHeadlights(parts, true)
	setupDoor(parts)
	setupTirePrompt(parts)
	Storage.attach(parts.model, parts.chassis, CFrame.new(0, 0.5, 0))

	setupWindows(parts)
	setupLightSwitch(parts)
	table.insert(
		connections,
		parts.driverSeat:GetPropertyChangedSignal("Occupant"):Connect(function()
			onDriverChanged(parts)
		end)
	)
	onDriverChanged(parts)
end

local function onRefuel(player: Player, pump: BasePart)
	local parts = rv
	if not parts or GameState.getRoundState() ~= "Playing" then
		return
	end
	if (parts.chassis.Position - pump.Position).Magnitude > 35 then
		Net.fire(player, "Notify", "Das Wohnmobil steht zu weit weg von der Zapfsäule.")
		return
	end
	local missing = math.floor(Config.FuelMax - GameState.getFuel())
	if missing < 1 then
		Net.fire(player, "Notify", "Der Tank ist schon voll.")
		return
	end
	local affordable = math.floor(GameState.getMoney() / Config.FuelPricePerLiter)
	local liters = math.min(missing, affordable)
	if liters < 1 then
		Net.fire(player, "Notify", "Nicht genug Geld zum Tanken.")
		return
	end
	if GameState.trySpend(liters * Config.FuelPricePerLiter) then
		GameState.setFuel(GameState.getFuel() + liters)
		Net.fireAll("Notify", string.format("%s hat %d Liter getankt (-%d $).", player.DisplayName, liters, liters * Config.FuelPricePerLiter))
	end
end

-- Reservekanister aus der Werkstatt: kommt auf den Dachtraeger, ist der voll, direkt in den Tank
local function onBuyCanister(player: Player, holder: BasePart)
	local parts = rv
	if not parts or GameState.getRoundState() ~= "Playing" then
		return
	end
	if (parts.chassis.Position - holder.Position).Magnitude > 60 then
		Net.fire(player, "Notify", "Das Wohnmobil steht zu weit weg.")
		return
	end
	local toRoof = Storage.canAddFuelCan()
	if not toRoof and Config.FuelMax - GameState.getFuel() < 1 then
		Net.fire(player, "Notify", "Tank und Dachträger sind voll.")
		return
	end
	local price = Config.Passenger.CanisterPrice
	if not GameState.trySpend(price) then
		Net.fire(player, "Notify", string.format("Ein Kanister kostet %d $. Zu wenig Geld.", price))
		return
	end
	if toRoof then
		Storage.addFuelCan()
		Net.fireAll("Notify", string.format("%s hat einen Kanister gekauft, er liegt auf dem Dach (-%d $).", player.DisplayName, price))
		return
	end
	local before = GameState.getFuel()
	GameState.setFuel(before + Config.Passenger.CanisterLiters)
	Net.fireAll(
		"Notify",
		string.format("%s hat einen Kanister nachgefüllt (+%d Liter, -%d $).", player.DisplayName, math.floor(GameState.getFuel() - before), price)
	)
end

local function onRepair(player: Player, holder: BasePart)
	local parts = rv
	if not parts or GameState.getRoundState() ~= "Playing" then
		return
	end
	if (parts.chassis.Position - holder.Position).Magnitude > 60 then
		Net.fire(player, "Notify", "Das Wohnmobil steht zu weit weg.")
		return
	end
	if GameState.getEngine() >= 99 then
		Net.fire(player, "Notify", "Der Motor ist in Ordnung.")
		return
	end
	local price = Config.Engine.RepairPrice
	if not GameState.trySpend(price) then
		Net.fire(player, "Notify", string.format("Reparatur kostet %d $. Zu wenig Geld.", price))
		return
	end
	GameState.setEngine(GameState.getEngine() + Config.Engine.RepairAmount)
	Net.fireAll("Notify", string.format("%s hat den Motor repariert (-%d $).", player.DisplayName, price))
end

local function onBuyTire(player: Player, holder: BasePart)
	local parts = rv
	if not parts or GameState.getRoundState() ~= "Playing" then
		return
	end
	if (parts.chassis.Position - holder.Position).Magnitude > 60 then
		Net.fire(player, "Notify", "Das Wohnmobil steht zu weit weg.")
		return
	end
	if not Storage.canAddSpareTire() then
		Net.fire(player, "Notify", "Auf dem Dachträger ist kein Platz mehr für Reifen.")
		return
	end
	local price = Config.Tires.SparePrice
	if not GameState.trySpend(price) then
		Net.fire(player, "Notify", string.format("Ein Ersatzreifen kostet %d $. Zu wenig Geld.", price))
		return
	end
	GameState.setSpareTires(GameState.getSpareTires() + 1)
	Net.fireAll("Notify", string.format("%s hat einen Ersatzreifen gekauft (-%d $).", player.DisplayName, price))
end

local function onChangeTire(player: Player)
	if not rv or GameState.getRoundState() ~= "Playing" then
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") or Vehicle.isInside(root.Position) then
		return -- nur von außen, nicht durch die Rückwand
	end
	if GameState.getFlatTires() <= 0 then
		Net.fire(player, "Notify", "Alle Reifen sind heil.")
		return
	end
	if math.abs(Vehicle.getForwardSpeed()) > Config.Tires.ChangeMaxSpeed then
		Net.fire(player, "Notify", "Erst anhalten!")
		return
	end
	if GameState.getSpareTires() <= 0 then
		Net.fire(player, "Notify", "Kein Ersatzreifen mehr. In einer Werkstatt kaufen.")
		return
	end
	GameState.setSpareTires(GameState.getSpareTires() - 1)
	GameState.setFlatTires(GameState.getFlatTires() - 1)
	Net.fireAll("Notify", string.format("%s hat einen Reifen gewechselt.", player.DisplayName))
end

function setupTirePrompt(parts: RVBuilder.RVParts)
	local holder = Instance.new("Part")
	holder.Name = "SpareTireHolder"
	holder.Size = Vector3.new(2, 2, 1)
	holder.Transparency = 1
	holder.CanCollide = false
	holder.CanQuery = false
	holder.Massless = true
	holder.CFrame = parts.chassis.CFrame * CFrame.new(-2.4, 2, 18)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = holder
	weld.Part1 = parts.chassis
	weld.Parent = holder
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Reifen wechseln"
	prompt.ObjectText = "Ersatzrad"
	prompt.HoldDuration = 3
	prompt.MaxActivationDistance = 7
	prompt.RequiresLineOfSight = false
	prompt.Parent = holder
	holder.Parent = parts.model
	prompt.Triggered:Connect(onChangeTire)
	-- Prompt nur zeigen, wenn man draußen steht (sonst sieht man es durch die Rückwand)
	prompt.Enabled = false
	task.spawn(function()
		while holder.Parent do
			local outsideNear = false
			for _, p in Players:GetPlayers() do
				local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
				if r and r:IsA("BasePart") and (r.Position - holder.Position).Magnitude < 12 and not Vehicle.isInside(r.Position) then
					outsideNear = true
					break
				end
			end
			prompt.Enabled = outsideNear
			task.wait(0.4)
		end
	end)
end

function Vehicle.init()
	World.watch("tirePrompts", function(prompt: ProximityPrompt)
		local holder = prompt.Parent :: BasePart
		prompt.ObjectText = string.format("Ersatzreifen (%d $)", Config.Tires.SparePrice)
		prompt.Triggered:Connect(function(player)
			onBuyTire(player, holder)
		end)
	end)
	World.watch("repairPrompts", function(prompt: ProximityPrompt)
		local holder = prompt.Parent :: BasePart
		prompt.ObjectText = string.format("Werkstatt (%d $, +%d %% Motor)", Config.Engine.RepairPrice, Config.Engine.RepairAmount)
		prompt.Triggered:Connect(function(player)
			onRepair(player, holder)
		end)
	end)
	World.watch("canisterPrompts", function(prompt: ProximityPrompt)
		local holder = prompt.Parent :: BasePart
		prompt.ObjectText = string.format("Reservekanister (%d $, %d Liter)", Config.Passenger.CanisterPrice, Config.Passenger.CanisterLiters)
		prompt.Triggered:Connect(function(player)
			onBuyCanister(player, holder)
		end)
	end)
	World.watch("gasPumpPrompts", function(prompt: ProximityPrompt)
		local pump = prompt.Parent :: BasePart
		prompt.ObjectText = string.format("Zapfsäule (%d $ pro Liter)", Config.FuelPricePerLiter)
		prompt.Triggered:Connect(function(player)
			onRefuel(player, pump)
		end)
	end)
	Net.on("VehicleControl", 0.25, onVehicleControl)
	World.addFocus(function(): number?
		return if rv and rv.chassis.Parent then rv.chassis.Position.Z else nil
	end)
end

function Vehicle.start()
	local warnedEmpty = false
	local warnedEngine = false
	RunService.Heartbeat:Connect(function(dt)
		drive(dt)
		local empty = rv ~= nil and GameState.getFuel() <= 0
		if empty and not warnedEmpty then
			Net.fireAll("Notify", "Der Tank ist leer!")
		end
		warnedEmpty = empty
		local broken = rv ~= nil and GameState.getEngine() <= 0
		if broken and not warnedEngine then
			Net.fireAll("Notify", "Der Motor ist kaputt! Zur Werkstatt schieben ... oder beten.")
		end
		warnedEngine = broken
	end)
end

return Vehicle
