--!strict
-- Erkennt, in welcher Region die Kamera ist (Shared/Regions.luau), blendet
-- Nebel und Farbstimmung weich um und zeigt beim Betreten den Namen gross an.
-- Nur Darstellung auf diesem Client; Tageszeit setzt weiter der Server.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Regions = require(ReplicatedStorage.Shared.Regions)
local Ui = require(script.Parent.Ui)

local Region = {}

local current: Regions.Region? = nil
local title: TextLabel

function Region.current(): Regions.Region?
	return current
end

local BLEND = TweenInfo.new(6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)

local function apply(r: Regions.Region, instant: boolean)
	local info = if instant then TweenInfo.new(0) else BLEND
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmo then
		TweenService:Create(atmo, info, {
			Density = r.fog.density,
			Haze = r.fog.haze,
			Color = r.fog.color,
			Decay = r.fog.decay,
		}):Play()
	end
	local cc = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
	if cc then
		TweenService:Create(cc, info, { TintColor = r.tint, Saturation = r.saturation }):Play()
	end
end

local function showTitle(name: string)
	title.Text = name
	title.TextTransparency = 1
	title.TextStrokeTransparency = 1
	title.Visible = true
	local fadeIn = TweenService:Create(title, TweenInfo.new(1.5), { TextTransparency = 0.1, TextStrokeTransparency = 0.5 })
	fadeIn:Play()
	task.delay(4, function()
		if title.Text == name then
			TweenService:Create(title, TweenInfo.new(2), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
end

function Region.init()
	title = Instance.new("TextLabel")
	title.Name = "RegionTitle"
	title.BackgroundTransparency = 1
	title.Size = UDim2.new(1, 0, 0, 60)
	title.Position = UDim2.new(0, 0, 0.22, 0)
	title.Font = Ui.FONT
	title.TextSize = 48
	title.TextColor3 = Ui.TEXT
	title.TextStrokeColor3 = Color3.new(0, 0, 0)
	title.Visible = false
	title.Parent = Ui.gui
end

function Region.start()
	while true do
		local cam = Workspace.CurrentCamera
		if cam then
			local r = Regions.at(cam.CFrame.Position.Z)
			if r ~= current then
				local first = current == nil
				current = r
				apply(r, first)
				if not first then
					showTitle(r.name)
				end
			end
		end
		task.wait(0.5)
	end
end

return Region
