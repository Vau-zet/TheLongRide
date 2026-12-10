--!strict
-- Wohnmobil: Erzeugen, Fahren, Benzin, Tuer, Tanken.
-- Der Server steuert Motor und Lenkung anhand der Eingaben am VehicleSeat
-- (ThrottleFloat/SteerFloat werden vom Fahrer-Client automatisch gesetzt).
-- Die Physik simuliert der Fahrer-Client (Network Owner) fuer fluessiges Fahren.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(script.Parent.Parent.Net)
local RVBuilder = require(script.Parent.Parent.Builders.RVBuilder)
local GameState = require(script.Parent.GameState)
local World = require(script.Parent.World)

local Vehicle = {}

local rv: RVBuilder.RVParts? = nil
local connections: { RBXScriptConnection } = {}
local lastPos: Vector3? = nil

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

local function setDoor(open: boolean)
	if not rv then
		return
	end
	local door = rv.door
	door.CanCollide = not open
	if #rv.doorVisuals > 0 then
		-- Blender-Tuer sichtbar/unsichtbar, Greybox-Tuer bleibt unsichtbar
		door.Transparency = 1
		for _, v in rv.doorVisuals do
			v.Transparency = if open then 1 else (v:GetAttribute("BaseTransparency") :: number? or 0)
		end
	else
		door.Transparency = if open then 0.85 else 0
	end
	door:SetAttribute("Open", open)
	local prompt = door:FindFirstChildOfClass("ProximityPrompt")
	if prompt then
		prompt.ActionText = if open then "Schliessen" else "Oeffnen"
	end
end

local function setupDoor(parts: RVBuilder.RVParts)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ObjectText = "Tuer"
	prompt.ActionText = "Oeffnen"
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
	setDoor(false)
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

local function drive(dt: number)
	local parts = rv
	if not parts then
		return
	end
	local seat = parts.driverSeat
	local hasDriver = seat.Occupant ~= nil
	local fuel = GameState.getFuel()

	local throttle = if hasDriver and fuel > 0 then seat.ThrottleFloat else 0
	local steer = if hasDriver then seat.SteerFloat else 0
	local speed = Vehicle.getForwardSpeed()
	local maxSpeed = Config.Vehicle.MaxSpeed
	local R = RVBuilder.WHEEL_RADIUS

	local targetLinear = 0
	local torqueScale = 0.08 -- im Leerlauf leicht ausrollen statt hart bremsen
	if throttle > 0.05 then
		if speed < -2 then
			targetLinear, torqueScale = 0, 1 -- erst abbremsen
		else
			targetLinear, torqueScale = maxSpeed * throttle, 1
		end
	elseif throttle < -0.05 then
		if speed > 2 then
			targetLinear, torqueScale = 0, 1 -- Bremse
		else
			targetLinear, torqueScale = -Config.Vehicle.MaxReverseSpeed, 1
		end
	elseif not hasDriver then
		torqueScale = 1 -- ohne Fahrer: Handbremse
	end

	-- Raddrehung: Vorwaerts (-Z) entspricht negativer Drehung um die +X-Achse.
	local angular = -(targetLinear / R) * Config.Vehicle.DriveSign

	-- Bei hoher Geschwindigkeit weniger stark einlenken
	local steerScale = 1 - 0.6 * math.clamp(math.abs(speed) / maxSpeed, 0, 1)
	local steerAngle = -steer * Config.Vehicle.MaxSteerAngle * steerScale

	for _, w in parts.wheels do
		if w.driven then
			w.axle.AngularVelocity = angular
			w.axle.MotorMaxTorque = (w.axle:GetAttribute("BaseTorque") :: number? or 0) * torqueScale
		end
		if w.steer then
			w.steer.TargetAngle = steerAngle
		end
	end

	-- Strecke und Benzinverbrauch (nur horizontal gemessen)
	local pos = parts.chassis.Position
	if lastPos then
		local delta = Vector3.new(pos.X - lastPos.X, 0, pos.Z - lastPos.Z).Magnitude
		-- Teleport/Physik-Ausreisser ignorieren
		if delta < maxSpeed * 3 * math.max(dt, 1 / 60) then
			GameState.addDistance(delta)
			if hasDriver then
				GameState.setFuel(fuel - delta * Config.Vehicle.FuelPerStud)
			end
		end
	end
	lastPos = pos
end

function Vehicle.destroyRV()
	disconnectAll()
	if rv then
		rv.model:Destroy()
		rv = nil
	end
	lastPos = nil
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

	rv = parts
	setupDoor(parts)
	table.insert(
		connections,
		parts.driverSeat:GetPropertyChangedSignal("Occupant"):Connect(function()
			onDriverChanged(parts)
		end)
	)
	onDriverChanged(parts)
end

local function onRefuel(player: Player)
	local parts = rv
	local prompt = World.gasPumpPrompt
	if not parts or not prompt or GameState.getRoundState() ~= "Playing" then
		return
	end
	local pump = prompt.Parent :: BasePart
	if (parts.chassis.Position - pump.Position).Magnitude > 35 then
		Net.fire(player, "Notify", "Das Wohnmobil steht zu weit weg von der Zapfsaeule.")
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

function Vehicle.init()
	local prompt = World.gasPumpPrompt
	if prompt then
		prompt.ObjectText = string.format("Zapfsaeule (%d $ pro Liter)", Config.FuelPricePerLiter)
		prompt.Triggered:Connect(onRefuel)
	end
end

function Vehicle.start()
	local warnedEmpty = false
	RunService.Heartbeat:Connect(function(dt)
		drive(dt)
		local empty = rv ~= nil and GameState.getFuel() <= 0
		if empty and not warnedEmpty then
			Net.fireAll("Notify", "Der Tank ist leer!")
		end
		warnedEmpty = empty
	end)
end

return Vehicle
