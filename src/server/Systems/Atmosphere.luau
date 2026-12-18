--!strict
-- Grundstimmung: Daemmerung, Nebel, langsamer Tag-Nacht-Wechsel.
-- Spaeter: Wetter und gebietsabhaengige Beleuchtung (Phase 4).

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)

local Atmosphere = {}

function Atmosphere.init()
	Lighting.ClockTime = Config.StartClockTime
	-- Technology = Future steht in default.project.json (Scripts duerfen es nicht setzen).
	Lighting.Brightness = 2
	Lighting.Ambient = Color3.fromRGB(40, 40, 52)
	Lighting.OutdoorAmbient = Color3.fromRGB(70, 78, 100)
	Lighting.GlobalShadows = true
	Lighting.EnvironmentDiffuseScale = 1
	Lighting.EnvironmentSpecularScale = 1
	Lighting.ShadowSoftness = 0.3
	-- Kaltes Mondlicht statt grauem Einheitslicht
	Lighting.ColorShift_Top = Color3.fromRGB(120, 140, 190)
	Lighting.ColorShift_Bottom = Color3.fromRGB(20, 25, 40)

	local bloom = Lighting:FindFirstChildOfClass("BloomEffect") or Instance.new("BloomEffect")
	bloom.Intensity = 0.25
	bloom.Size = 30
	bloom.Threshold = 2.2
	bloom.Parent = Lighting

	local sky = Lighting:FindFirstChildOfClass("Sky") or Instance.new("Sky")
	sky.MoonAngularSize = 14
	sky.StarCount = 4000
	sky.CelestialBodiesShown = true
	sky.Parent = Lighting

	for _, d in Lighting:GetChildren() do
		if d:IsA("SunRaysEffect") then
			d.Enabled = false
		end
	end

	local atmo = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	atmo.Density = 0.42
	atmo.Offset = 0.1
	atmo.Color = Color3.fromRGB(150, 150, 160)
	atmo.Decay = Color3.fromRGB(60, 60, 75)
	atmo.Glare = 0
	atmo.Haze = 2.2
	atmo.Parent = Lighting

	-- Wolkendecke (dichter bei Regen, siehe start) und leichte Tiefenunschaerfe
	local clouds = Workspace.Terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
	clouds.Cover = 0.55
	clouds.Density = 0.55
	clouds.Color = Color3.fromRGB(170, 172, 180)
	clouds.Parent = Workspace.Terrain
	local dof = Lighting:FindFirstChildOfClass("DepthOfFieldEffect") or Instance.new("DepthOfFieldEffect")
	dof.FarIntensity = 0.12
	dof.FocusDistance = 40
	dof.InFocusRadius = 120
	dof.NearIntensity = 0
	dof.Parent = Lighting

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
	-- Wetter: alle 2-4 Minuten neu wuerfeln, Regen (0..1) als Attribut fuer die Clients
	local rng = Random.new()
	local nextWeather = os.clock() + 60
	Lighting:SetAttribute("Rain", 0)
	while true do
		local dt = task.wait(1)
		Lighting.ClockTime = (Lighting.ClockTime + dt * hoursPerSecond) % 24
		if os.clock() >= nextWeather then
			nextWeather = os.clock() + rng:NextNumber(120, 240)
			local roll = rng:NextNumber()
			Lighting:SetAttribute("Rain", if roll < 0.45 then 0 elseif roll < 0.8 then 0.5 else 1)
			local clouds = Workspace.Terrain:FindFirstChildOfClass("Clouds")
			if clouds then
				local rain = Lighting:GetAttribute("Rain") :: number
				clouds.Cover = 0.55 + 0.4 * rain
				clouds.Density = 0.55 + 0.35 * rain
				clouds.Color = Color3.fromRGB(170, 172, 180):Lerp(Color3.fromRGB(95, 98, 105), rain)
			end
		end
	end
end

return Atmosphere
