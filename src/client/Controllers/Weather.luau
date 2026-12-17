--!strict
-- Regen: Der Server setzt Lighting.Rain (0, 0.5, 1). Ein unsichtbarer Block folgt
-- der Kamera und laesst Tropfen fallen; bei Starkregen gelegentlich Blitze.
-- Offen: Tropfen fallen auch durchs Wohnmobildach (keine Kollision).

local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Ambience = require(script.Parent.Ambience)

local Weather = {}

local holder: Part
local drops: ParticleEmitter
local splash: ParticleEmitter
local current = 0
local target = 0
local nextFlash = 0

local function build()
	holder = Instance.new("Part")
	holder.Name = "RainSource"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.new(120, 1, 120)
	holder.Parent = Workspace

	drops = Instance.new("ParticleEmitter")
	drops.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	drops.Color = ColorSequence.new(Color3.fromRGB(180, 195, 215))
	drops.LightEmission = 0.2
	drops.Transparency = NumberSequence.new(0.35)
	drops.Size = NumberSequence.new(0.12)
	drops.Squash = NumberSequence.new(-3)
	drops.Lifetime = NumberRange.new(1.1, 1.4)
	drops.Speed = NumberRange.new(75, 85)
	drops.EmissionDirection = Enum.NormalId.Bottom
	drops.Orientation = Enum.ParticleOrientation.VelocityParallel
	drops.Rate = 0
	drops.Parent = holder

	splash = Instance.new("ParticleEmitter")
	splash.Texture = "rbxasset://textures/particles/smoke_main.dds"
	splash.Color = ColorSequence.new(Color3.fromRGB(150, 160, 175))
	splash.Transparency = NumberSequence.new(0.85, 1)
	splash.Size = NumberSequence.new(6, 12)
	splash.Lifetime = NumberRange.new(3, 5)
	splash.Speed = NumberRange.new(0)
	splash.Rate = 0
	splash.Parent = holder
end

local function update(dt: number)
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	target = (Lighting:GetAttribute("Rain") :: number?) or 0
	current += (target - current) * math.min(dt * 0.3, 1)
	local p = cam.CFrame.Position
	holder.CFrame = CFrame.new(p.X, p.Y + 45, p.Z) + cam.CFrame.LookVector * Vector3.new(30, 0, 30)
	drops.Rate = current * 1800
	splash.Rate = current * 6

	-- Blitz nur bei Starkregen
	local now = os.clock()
	if current > 0.75 and now >= nextFlash then
		nextFlash = now + math.random(12, 30)
		Ambience.thunder()
		local cc = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
		if cc then
			local base = cc.Brightness
			task.spawn(function()
				for _, b in { 0.5, 0.1, 0.35, 0 } do
					cc.Brightness = base + b
					task.wait(0.06)
				end
				cc.Brightness = base
			end)
		end
	end
end

function Weather.start()
	build()
	RunService.RenderStepped:Connect(update)
end

return Weather
