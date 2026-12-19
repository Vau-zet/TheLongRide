--!strict
-- Routenleiste oben in der Mitte: Fortschritt auf der festen Strecke mit Tankstellen,
-- Werkstaetten, Haltestellen, Fluessen. Liest die Attribute RouteMarks/RouteEnd (Workspace).

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Ui = require(script.Parent.Ui)

local RouteBar = {}

local START_Z = 80
local KINDS: { [string]: { text: string, color: Color3, name: string } } = {
	fuel = { text = "⛽", color = Color3.fromRGB(230, 190, 70), name = "Tankstelle" },
	repair = { text = "🔧", color = Color3.fromRGB(150, 190, 220), name = "Werkstatt" },
	bus = { text = "●", color = Color3.fromRGB(120, 200, 120), name = "Haltestelle" },
	river = { text = "~", color = Color3.fromRGB(90, 150, 220), name = "Fluss" },
	camp = { text = "▲", color = Color3.fromRGB(190, 150, 100), name = "Camp" },
	stand = { text = "▲", color = Color3.fromRGB(190, 150, 100), name = "Hochsitz" },
	lake = { text = "≈", color = Color3.fromRGB(90, 150, 220), name = "See" },
	town = { text = "⌂", color = Color3.fromRGB(200, 120, 110), name = "Alt-Hollen" },
}

local panel: Frame
local track: Frame
local marker: Frame
local info: TextLabel
local marks: { { z: number, k: string } } = {}
local endZ = -17800
local dots: { Frame } = {}

local function frac(z: number): number
	return math.clamp((START_Z - z) / (START_Z - endZ), 0, 1)
end

local function rebuild()
	for _, d in dots do
		d:Destroy()
	end
	table.clear(dots)
	local raw = Workspace:GetAttribute("RouteMarks")
	endZ = (Workspace:GetAttribute("RouteEnd") :: number?) or endZ
	if type(raw) ~= "string" then
		return
	end
	local ok, decoded = pcall(HttpService.JSONDecode, HttpService, raw)
	if not ok or type(decoded) ~= "table" then
		return
	end
	marks = decoded :: any
	for _, m in marks do
		local kind = KINDS[m.k]
		if kind then
			local l = Instance.new("TextLabel")
			l.BackgroundTransparency = 1
			l.Font = Ui.FONT
			l.Text = kind.text
			l.TextColor3 = kind.color
			l.TextSize = if m.k == "river" or m.k == "bus" then 12 else 16
			l.Size = UDim2.fromOffset(20, 20)
			l.AnchorPoint = Vector2.new(0.5, 0.5)
			l.Position = UDim2.new(frac(m.z), 0, 0.5, 0)
			l.ZIndex = 2
			l.Parent = track
			table.insert(dots, l :: any)
		end
	end
end

local function update()
	local rv = Workspace:FindFirstChild("RV")
	local chassis = rv and rv:FindFirstChild("Chassis") :: BasePart?
	if not chassis then
		return
	end
	local z = chassis.Position.Z
	marker.Position = UDim2.new(frac(z), 0, 0.5, 0)
	local nextMark, best = nil :: { z: number, k: string }?, math.huge
	for _, m in marks do
		local d = z - m.z
		if d > 20 and d < best and (m.k == "fuel" or m.k == "repair" or m.k == "bus") then
			best, nextMark = d, m
		end
	end
	if nextMark then
		local kind = KINDS[nextMark.k]
		info.Text = string.format("Nächstes: %s in %.1f km", kind.name, best * 0.28 / 1000)
	else
		info.Text = if z <= endZ then "Endlose Strecke" else ""
	end
end

function RouteBar.init()
	local gui = Ui.gui :: ScreenGui
	panel = Ui.panel(gui, UDim2.new(0, 420, 0, 44), UDim2.new(0.5, -210, 0, 8))
	panel.Visible = false
	track = Instance.new("Frame")
	track.BackgroundColor3 = Color3.fromRGB(70, 66, 60)
	track.BorderSizePixel = 0
	track.Size = UDim2.new(1, -28, 0, 4)
	track.Position = UDim2.new(0, 14, 0, 14)
	track.Parent = panel
	marker = Instance.new("Frame")
	marker.BackgroundColor3 = Color3.fromRGB(235, 90, 70)
	marker.BorderSizePixel = 0
	marker.Size = UDim2.fromOffset(6, 16)
	marker.AnchorPoint = Vector2.new(0.5, 0.5)
	marker.ZIndex = 3
	marker.Parent = track
	info = Ui.label(panel, "", UDim2.new(1, -20, 0, 16), UDim2.new(0, 10, 0, 25))
	info.TextXAlignment = Enum.TextXAlignment.Center
	info.TextScaled = false
	info.TextSize = 13

	Workspace:GetAttributeChangedSignal("RouteMarks"):Connect(rebuild)
	rebuild()
end

function RouteBar.start()
	local state = ReplicatedStorage:WaitForChild("GameState") :: Folder
	local acc = 0
	game:GetService("RunService").Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.25 then
			return
		end
		acc = 0
		panel.Visible = state:GetAttribute("RoundState") == "Playing"
		if panel.Visible then
			update()
		end
	end)
end

return RouteBar
