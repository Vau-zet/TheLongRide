--!strict
-- Cockpit: Lenkrad dreht sich mit, Tacho und Drehzahlmesser mit Ziffern und
-- beweglichen Nadeln (beleuchtet). Läuft bei jedem Spieler lokal:
--  * Wer selbst fährt, nimmt die echten Werte aus dem DriveController.
--  * Alle anderen schätzen sie aus der Bewegung des Wohnmobils.
-- Teile: Lenkrad-Teile mit Tag "SteerWheelPart" (Motor6D "SteerMotor"),
-- Zifferblätter mit Tag "Gauge" (Attribut GaugeKind = "Speed" | "RPM"), siehe RVBuilder.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local DriveController = require(script.Parent.DriveController)

local Cockpit = {}

local WHEEL_TURN = math.rad(240) -- voller Einschlag = 240° am Lenkrad
local WHEEL_SIGN = 1 -- falls das Lenkrad falsch herum dreht: -1
local KMH = 0.28 * 3.6 -- wie im HUD
local SPEED_MAX = 80 -- km/h am Ende der Skala
local RPM_MAX = 5000
local RPM_RED = Config.Vehicle.Engine.RedlineRPM

local SIZE = 400 -- Pixel des Zifferblatts
local CENTER = SIZE / 2
local START_DEG, SWEEP_DEG = 225, 270 -- von links unten im Uhrzeigersinn nach rechts unten

type Gauge = { needle: Frame, kind: string, gear: TextLabel?, value: number }
local gauges: { [BasePart]: Gauge } = {}
local steerEstimate = 0

local DIAL = Color3.fromRGB(16, 16, 18)
local INK = Color3.fromRGB(235, 225, 200) -- warmes Instrumentenlicht
local RED = Color3.fromRGB(215, 45, 35)
local NEEDLE = Color3.fromRGB(255, 110, 30)

local function polar(deg: number, r: number): UDim2
	local a = math.rad(deg)
	return UDim2.fromOffset(CENTER + math.cos(a) * r, CENTER - math.sin(a) * r)
end

local function angleFor(f: number): number
	return START_DEG - SWEEP_DEG * math.clamp(f, 0, 1)
end

local function tick(parent: Instance, deg: number, inner: number, len: number, width: number, color: Color3)
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Size = UDim2.fromOffset(width, len)
	f.Position = polar(deg, inner + len / 2)
	f.Rotation = 90 - deg
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.Parent = parent
end

local function text(parent: Instance, s: string, pos: UDim2, size: number, color: Color3): TextLabel
	local t = Instance.new("TextLabel")
	t.AnchorPoint = Vector2.new(0.5, 0.5)
	t.Size = UDim2.fromOffset(120, size + 6)
	t.Position = pos
	t.BackgroundTransparency = 1
	t.Text = s
	t.TextColor3 = color
	t.TextSize = size
	t.Font = Enum.Font.GothamBold
	t.Parent = parent
	return t
end

local function buildGauge(part: BasePart)
	local kind = tostring(part:GetAttribute("GaugeKind"))
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Dial"
	gui.Face = Enum.NormalId.Back -- zeigt zum Fahrer (+Z)
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(SIZE, SIZE)
	gui.LightInfluence = 0.15
	gui.Brightness = 1.4
	gui.AlwaysOnTop = false
	gui.Parent = part

	local dial = Instance.new("Frame")
	dial.Size = UDim2.fromScale(1, 1)
	dial.BackgroundColor3 = DIAL
	dial.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = dial
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new(Color3.fromRGB(40, 40, 46), Color3.fromRGB(10, 10, 12))
	grad.Rotation = 90
	grad.Parent = dial
	dial.Parent = gui

	local majorCount, minorPer, maxLabel
	if kind == "Speed" then
		majorCount, minorPer, maxLabel = 8, 2, SPEED_MAX
	else
		majorCount, minorPer, maxLabel = 5, 4, RPM_MAX / 1000
	end
	local total = majorCount * minorPer
	for i = 0, total do
		local f = i / total
		local deg = angleFor(f)
		local red = kind == "RPM" and f * RPM_MAX >= RPM_RED - 1
		local color = if red then RED else INK
		if i % minorPer == 0 then
			tick(dial, deg, 150, 34, 7, color)
			local value = math.floor(f * maxLabel + 0.5)
			text(dial, tostring(value), polar(deg, 112), 34, color)
		else
			tick(dial, deg, 164, 20, 4, color)
		end
	end
	-- roter Bogen im Drehzahlbereich
	text(dial, if kind == "Speed" then "km/h" else "×1000 U/min", UDim2.fromOffset(CENTER, CENTER + 62), 22, INK)
	local gearLabel: TextLabel? = nil
	if kind == "RPM" then
		gearLabel = text(dial, "N", UDim2.fromOffset(CENTER, CENTER + 112), 40, NEEDLE)
	else
		text(dial, "THE LONG RIDE", UDim2.fromOffset(CENTER, CENTER - 70), 16, Color3.fromRGB(150, 145, 130))
	end

	-- Nadel: doppelt so lang wie sichtbar, damit sie sich um die Mitte dreht
	local needle = Instance.new("Frame")
	needle.AnchorPoint = Vector2.new(0.5, 0.5)
	needle.Size = UDim2.fromOffset(10, 330)
	needle.Position = UDim2.fromOffset(CENTER, CENTER)
	needle.BackgroundTransparency = 1
	needle.Parent = dial
	local visible = Instance.new("Frame")
	visible.AnchorPoint = Vector2.new(0.5, 1)
	visible.Size = UDim2.new(1, 0, 0.5, 18)
	visible.Position = UDim2.new(0.5, 0, 0.5, 18)
	visible.BackgroundColor3 = NEEDLE
	visible.BorderSizePixel = 0
	local nc = Instance.new("UICorner")
	nc.CornerRadius = UDim.new(0.5, 0)
	nc.Parent = visible
	visible.Parent = needle
	-- Kappe in der Mitte
	local cap = Instance.new("Frame")
	cap.AnchorPoint = Vector2.new(0.5, 0.5)
	cap.Size = UDim2.fromOffset(46, 46)
	cap.Position = UDim2.fromOffset(CENTER, CENTER)
	cap.BackgroundColor3 = Color3.fromRGB(60, 60, 64)
	cap.BorderSizePixel = 0
	local cc = Instance.new("UICorner")
	cc.CornerRadius = UDim.new(0.5, 0)
	cc.Parent = cap
	cap.ZIndex = 3
	cap.Parent = dial

	gauges[part] = { needle = needle, kind = kind, gear = gearLabel, value = 0 }
	needle.Rotation = 90 - angleFor(0)
end

local function findChassis(): BasePart?
	local rv = Workspace:FindFirstChild("RV")
	local ch = rv and rv:FindFirstChild("Chassis")
	if ch and ch:IsA("BasePart") then
		return ch
	end
	return nil
end

-- Drehzahl schätzen (für Mitfahrer): Gänge wie im Fahrmodell
local function estimateRpm(speed: number): (number, number)
	local e = Config.Vehicle.Engine
	local v = math.abs(speed) / Config.Vehicle.MaxSpeed
	local gears = #Config.Vehicle.Gears
	local per = 1 / gears
	local gear = math.clamp(math.floor(v / per) + 1, 1, gears)
	local inGear = (v - (gear - 1) * per) / per
	local rpm = e.IdleRPM + inGear * (e.UpshiftRPM - e.IdleRPM)
	if speed < 0.5 then
		rpm = e.IdleRPM
	end
	return rpm, gear
end

local function update(dt: number)
	local ch = findChassis()
	if not ch then
		return
	end
	local state = DriveController.getState()
	local driving = state.active
	local look = ch.CFrame.LookVector
	local fwd = ch.AssemblyLinearVelocity:Dot(Vector3.new(look.X, 0, look.Z).Unit)

	-- Lenkrad
	local steer: number
	if driving then
		steer = DriveController.getSteer()
	else
		local yaw = ch.AssemblyAngularVelocity.Y
		local est = 0
		if math.abs(fwd) > 2 then
			est = math.clamp(-yaw / (1.1 * math.clamp(fwd / 14, -1, 1)), -1, 1)
		end
		steerEstimate += (est - steerEstimate) * math.min(dt * 6, 1)
		steer = steerEstimate
	end
	for _, p in CollectionService:GetTagged("SteerWheelPart") do
		local m = p:FindFirstChild("SteerMotor")
		if m and m:IsA("Motor6D") then
			m.Transform = CFrame.Angles(0, 0, -steer * WHEEL_TURN * WHEEL_SIGN)
		end
	end

	-- Instrumente
	local rpm, gear
	if driving then
		rpm, gear = state.rpm, state.gear
	else
		rpm, gear = estimateRpm(fwd)
	end
	local seat = ch.Parent and ch.Parent:FindFirstChild("DriverSeat")
	local engineOn: boolean = driving or (seat ~= nil and seat:IsA("VehicleSeat") and seat.Occupant ~= nil)
	if not engineOn then
		rpm = 0
	end
	for part, g in gauges do
		if not part.Parent then
			gauges[part] = nil
			continue
		end
		local f = if g.kind == "Speed" then math.abs(fwd) * KMH / SPEED_MAX else rpm / RPM_MAX
		-- Nadel federt leicht nach (wie echte Instrumente)
		g.value += (f - g.value) * math.min(dt * 8, 1)
		local wobble = if g.kind == "RPM" and engineOn then math.sin(os.clock() * 37) * 0.004 else 0
		g.needle.Rotation = 90 - angleFor(g.value + wobble)
		if g.gear then
			g.gear.Text = if not engineOn then "-" elseif gear < 0 then "R" elseif math.abs(fwd) < 0.3 and (not driving or state.throttle < 0.05) then "N" else "D" .. tostring(gear)
		end
	end
end

function Cockpit.start()
	for _, p in CollectionService:GetTagged("Gauge") do
		if p:IsA("BasePart") then
			buildGauge(p)
		end
	end
	CollectionService:GetInstanceAddedSignal("Gauge"):Connect(function(p)
		if p:IsA("BasePart") then
			buildGauge(p)
		end
	end)
	RunService.PreRender:Connect(update)
end

return Cockpit
