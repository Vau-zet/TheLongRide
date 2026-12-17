--!strict
-- Geräuschkulisse auf dem Client: Motor des Wohnmobils (Tonhöhe nach Tempo und
-- simuliertem Gang), Regen (drinnen gedämpft aufs Dach, draußen offen) und Donner
-- nach den Blitzen aus Weather. Läuft bei jedem Spieler selbst, nichts geht übers Netz.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local SoundIds = require(ReplicatedStorage.Shared.SoundIds)

local Ambience = {}

local engine: Sound? = nil
local engineHost: BasePart? = nil
local rainOut: Sound
local rainIn: Sound

local GEARS = Config.Vehicle.Gears
local TOP = Config.Vehicle.MaxSpeed
local IDLE_PITCH = 0.75
local smoothPitch = IDLE_PITCH
local smoothVol = 0.35

local function findChassis(): BasePart?
	local rv = Workspace:FindFirstChild("RV")
	local ch = rv and rv:FindFirstChild("Chassis")
	if ch and ch:IsA("BasePart") then
		return ch
	end
	return nil
end

local function isInside(ch: BasePart, pos: Vector3): boolean
	local p = ch.CFrame:PointToObjectSpace(pos)
	return math.abs(p.X) < 6 and math.abs(p.Z) < 17 and p.Y > -1 and p.Y < 10
end

local function loop(id: string, parent: Instance): Sound
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Looped = true
	s.Volume = 0
	s.Parent = parent
	s:Play()
	return s
end

-- Simulierte Drehzahl: Gangwechsel wie im Fahrmodell (oben schalten, Drehzahl fällt)
local function engineRatio(speed: number): number
	local v = math.abs(speed) / TOP
	local per = 1 / #GEARS
	local gear = math.clamp(math.floor(v / per) + 1, 1, #GEARS)
	local inGear = (v - (gear - 1) * per) / per
	return math.clamp(0.15 + inGear * 0.85 * (1 - (gear - 1) * 0.12), 0, 1)
end

local function updateEngine(dt: number, ch: BasePart?)
	if not ch then
		if engine then
			engine:Destroy()
			engine = nil
			engineHost = nil
		end
		return
	end
	if engineHost ~= ch then
		if engine then
			engine:Destroy()
		end
		local s = Instance.new("Sound")
		s.Name = "Engine"
		s.SoundId = SoundIds.Engine
		s.Looped = true
		s.RollOffMinDistance = 15
		s.RollOffMaxDistance = 160
		s.Parent = ch
		s:Play()
		engine = s
		engineHost = ch
	end
	local e = engine :: Sound
	local speed = ch.AssemblyLinearVelocity.Magnitude
	local ratio = engineRatio(speed)
	local moving = speed > 1
	-- Motor läuft nur mit Fahrer (sonst still)
	local seat = ch.Parent and ch.Parent:FindFirstChild("DriverSeat")
	local running = seat ~= nil and seat:IsA("VehicleSeat") and seat.Occupant ~= nil
	local targetPitch = IDLE_PITCH + ratio * 0.75
	local targetVol = if moving then 0.45 + ratio * 0.35 else 0.3
	local k = 1 - math.exp(-dt * 4)
	smoothPitch += (targetPitch - smoothPitch) * k
	smoothVol += (targetVol - smoothVol) * k
	e.PlaybackSpeed = smoothPitch
	-- von innen klingt der Motor dumpfer und leiser
	local cam = Workspace.CurrentCamera
	local inside = cam ~= nil and isInside(ch, cam.CFrame.Position)
	e.Volume = if running then smoothVol * (if inside then 0.7 else 1) else 0
end

local function updateRain(ch: BasePart?)
	local rain = (Lighting:GetAttribute("Rain") :: number?) or 0
	local cam = Workspace.CurrentCamera
	local inside = ch ~= nil and cam ~= nil and isInside(ch, cam.CFrame.Position)
	local target = rain * 0.6
	rainOut.Volume += ((if inside then target * 0.15 else target) - rainOut.Volume) * 0.05
	rainIn.Volume += ((if inside then target * 1.1 else 0) - rainIn.Volume) * 0.05
end

-- Wird von Weather nach jedem Blitz aufgerufen
function Ambience.thunder()
	local delay = 0.4 + math.random() * 2.5 -- Licht ist schneller als Schall
	task.delay(delay, function()
		local s = Instance.new("Sound")
		s.SoundId = SoundIds.Thunder
		s.Volume = 0.9 - delay * 0.2
		s.PlaybackSpeed = 0.75 - delay * 0.08 -- weiter weg = tiefer, grollender
		s.Parent = SoundService
		s:Play()
		task.delay(12, function()
			s:Destroy()
		end)
	end)
end

function Ambience.init()
	rainOut = loop(SoundIds.RainOutside, SoundService)
	rainIn = loop(SoundIds.RainInside, SoundService)
end

function Ambience.start()
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		local ch = findChassis()
		updateEngine(dt, ch)
		if acc > 0.1 then
			acc = 0
			updateRain(ch)
		end
	end)
end

return Ambience
