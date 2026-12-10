--!strict
-- Grundstimmung: Daemmerung, Nebel, langsamer Tag-Nacht-Wechsel.
-- Spaeter: Wetter und gebietsabhaengige Beleuchtung (Phase 4).

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local Atmosphere = {}

function Atmosphere.init()
	Lighting.ClockTime = Config.StartClockTime
	Lighting.Brightness = 1.5
	Lighting.Ambient = Color3.fromRGB(20, 20, 28)
	Lighting.OutdoorAmbient = Color3.fromRGB(45, 45, 55)
	Lighting.GlobalShadows = true
	Lighting.EnvironmentDiffuseScale = 0.4
	Lighting.EnvironmentSpecularScale = 0.4
	pcall(function()
		-- Future braucht mehr Leistung, sieht aber deutlich besser aus.
		-- Bei Performance-Problemen auf ShadowMap stellen.
		(Lighting :: any).Technology = Enum.Technology.Future
	end)

	local atmo = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	atmo.Density = 0.42
	atmo.Offset = 0.1
	atmo.Color = Color3.fromRGB(150, 150, 160)
	atmo.Decay = Color3.fromRGB(60, 60, 75)
	atmo.Glare = 0
	atmo.Haze = 2.2
	atmo.Parent = Lighting

	local cc = Instance.new("ColorCorrectionEffect")
	cc.Saturation = -0.25
	cc.Contrast = 0.08
	cc.TintColor = Color3.fromRGB(225, 230, 240)
	cc.Parent = Lighting
end

function Atmosphere.resetForNewRound()
	Lighting.ClockTime = Config.StartClockTime
end

function Atmosphere.start()
	local hoursPerSecond = 24 / (Config.DayLengthMinutes * 60)
	-- Nur einmal pro Sekunde setzen, damit nicht jeder Frame repliziert wird.
	while true do
		local dt = task.wait(1)
		Lighting.ClockTime = (Lighting.ClockTime + dt * hoursPerSecond) % 24
	end
end

return Atmosphere
