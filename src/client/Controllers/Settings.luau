--!strict
-- Grafik-Einstellungen: Hoch / Mittel / Niedrig. Handy und Tablet starten auf Niedrig.
-- Alles nur lokal auf dem Client; Hoch = unveraenderte Optik.

local Lighting = game:GetService("Lighting")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local Workspace = game:GetService("Workspace")

local Ui = require(script.Parent.Ui)

local Settings = {}

local NAMES = { "Hoch", "Mittel", "Niedrig" }
local PARTICLE_FACTOR = { 1, 0.6, 0.25 }

local DETAIL = { "Grass", "Fern", "Flower", "Wheat", "Corn", "Berry", "Moss" }
local CELL = 200
local RANGE = { math.huge, 260, 130 }
local level = 1
local cells: { [number]: { parts: { BasePart }, hidden: boolean } } = {}
local shadowParts: { [BasePart]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local lights: { [Light]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local emitters: { [ParticleEmitter]: number } = setmetatable({}, { __mode = "k" }) :: any
local buttons: { TextButton } = {}
local panel: Frame

local function isDetail(name: string): boolean
	for _, prefix in DETAIL do
		if string.sub(name, 1, #prefix) == prefix then
			return true
		end
	end
	return false
end

local function track(d: Instance)
	if d:IsA("BasePart") then
		if isDetail(d.Name) then
			local key = math.floor(d.Position.Z / CELL)
			local c = cells[key]
			if not c then
				c = { parts = {}, hidden = false }
				cells[key] = c
			end
			table.insert(c.parts, d)
			if c.hidden then
				d.LocalTransparencyModifier = 1
			end
		end
		if d.CastShadow then
			shadowParts[d] = true
			if level > 1 then
				d.CastShadow = false
			end
		end
	elseif d:IsA("Light") then
		if d.Shadows then
			lights[d] = true
			if level > 1 then
				d.Shadows = false
			end
		end
	elseif d:IsA("ParticleEmitter") then
		emitters[d] = d.Rate
		d.Rate = d.Rate * PARTICLE_FACTOR[level]
	end
end

local function applyGlobal()
	Lighting.GlobalShadows = level == 1
	for _, e in Lighting:GetChildren() do
		if e:IsA("SunRaysEffect") or e:IsA("DepthOfFieldEffect") then
			e.Enabled = level == 1
		elseif e:IsA("BloomEffect") then
			e.Enabled = level <= 2
		end
	end
	pcall(function()
		local s = (UserSettings() :: any):GetService("UserGameSettings")
		s.SavedQualityLevel = if level == 1 then Enum.SavedQualitySetting.Automatic elseif level == 2 then Enum.SavedQualitySetting.QualityLevel5 else Enum.SavedQualitySetting.QualityLevel1
	end)
end

local function applyTracked()
	local on = level == 1
	local n = 0
	for p in shadowParts do
		p.CastShadow = on
		n += 1
		if n % 3000 == 0 then
			task.wait()
		end
	end
	for l in lights do
		l.Shadows = on
	end
	for e, rate in emitters do
		e.Rate = rate * PARTICLE_FACTOR[level]
	end
end

-- Ferne Kleinteile (Gras, Getreide, Beeren ...) ausblenden: weniger Zeichenaufwand, nur Mittel/Niedrig
local function cull()
	if Lighting.GlobalShadows ~= (level == 1) then
		Lighting.GlobalShadows = level == 1
	end
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local z = cam.CFrame.Position.Z
	local range = RANGE[level]
	for key, c in cells do
		local want = level > 1 and math.abs((key + 0.5) * CELL - z) > range + CELL / 2
		if want ~= c.hidden then
			c.hidden = want
			local v = if want then 1 else 0
			for _, p in c.parts do
				if p.Parent then
					p.LocalTransparencyModifier = v
				end
			end
		end
	end
end

local function refreshButtons()
	for i, b in buttons do
		b.BackgroundColor3 = if i == level then Color3.fromRGB(150, 50, 40) else Color3.fromRGB(60, 35, 30)
	end
end

function Settings.set(newLevel: number)
	level = math.clamp(newLevel, 1, 3)
	game:GetService("Players").LocalPlayer:SetAttribute("GfxLevel", level)
	applyGlobal()
	task.spawn(applyTracked)
	refreshButtons()
end

function Settings.init()
	local touchOnly = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	level = if touchOnly then 3 else 1

	local gui = Ui.gui :: ScreenGui
	local gear = Ui.button(gui, "GFX", UDim2.new(0, 48, 0, 48), UDim2.new(1, -58, 0.5, -24))
	gear.ZIndex = 8

	panel = Ui.panel(gui, UDim2.new(0.34, 0, 0.42, 0), UDim2.new(0.33, 0, 0.29, 0))
	panel.Visible = false
	panel.ZIndex = 9
	local title = Ui.label(panel, "Grafik / Leistung", UDim2.new(1, -20, 0, 34), UDim2.new(0, 10, 0, 8))
	title.ZIndex = 10
	for i, name in NAMES do
		local b = Ui.button(panel, name, UDim2.new(1, -20, 0, 40), UDim2.new(0, 10, 0, 50 + (i - 1) * 48))
		b.ZIndex = 10
		b.Activated:Connect(function()
			Settings.set(i)
		end)
		table.insert(buttons, b)
	end
	local hint = Ui.label(panel, "Niedrig: für Handy und schwache PCs", UDim2.new(1, -20, 0, 22), UDim2.new(0, 10, 1, -66))
	hint.ZIndex = 10
	local close = Ui.button(panel, "Schließen", UDim2.new(1, -20, 0, 34), UDim2.new(0, 10, 1, -40))
	close.ZIndex = 10
	close.Modal = true
	local function toggle()
		panel.Visible = not panel.Visible
	end
	gear.Activated:Connect(toggle)
	close.Activated:Connect(function()
		panel.Visible = false
	end)
	ContextActionService:BindAction("GraphicsSettings", function(_, state)
		if state == Enum.UserInputState.Begin then
			toggle()
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.O)

	task.spawn(function()
		local n = 0
		for _, d in Workspace:GetDescendants() do
			track(d)
			n += 1
			if n % 3000 == 0 then
				task.wait()
			end
		end
		Workspace.DescendantAdded:Connect(track)
	end)
	task.spawn(function()
		while true do
			cull()
			task.wait(0.5)
		end
	end)
	Settings.set(level)
end

return Settings
