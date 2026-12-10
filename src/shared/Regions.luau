--!strict
-- Regionen entlang der Strasse (Strasse verlaeuft nach -Z).
-- Server: Boden, Baumarten und Dichte. Client: Nebel, Farbe und Regionsname.
--
-- Neue Region = neuer Eintrag. Bereiche muessen lueckenlos aneinander liegen
-- (endZ der einen = startZ der naechsten).
--
-- trees: Gewicht je Objektart. Die Art ist der Name des Blender-Modells bis
-- zum Unterstrich ("Spruce_A" -> "Spruce"). Fehlt eine Art in Studio, wird
-- sie einfach uebersprungen.

export type Fog = {
	density: number,
	haze: number,
	color: Color3,
	decay: Color3,
}

export type Region = {
	id: string,
	name: string,
	startZ: number,
	endZ: number,
	groundColor: Color3,
	groundMaterial: Enum.Material,
	trees: { [string]: number },
	count: number, -- Objekte (Baeume, Straeucher, Felsen) in der ganzen Region
	puddles: number?, -- Wasserpfuetzen (Moor)
	smoke: number?, -- Rauchstellen (Brandgebiet)
	fog: Fog,
	tint: Color3,
	saturation: number,
}

local Regions = {}

Regions.LIST = {
	{
		id = "Darkwood",
		name = "Dunkelwald",
		startZ = 200,
		endZ = -1000,
		groundColor = Color3.fromRGB(40, 52, 34),
		groundMaterial = Enum.Material.Grass,
		trees = { Spruce = 5, Fir = 4, Pine = 1, Bush = 2, Rock = 1, Log = 1 },
		count = 420,
		fog = {
			density = 0.45,
			haze = 2.4,
			color = Color3.fromRGB(140, 145, 155),
			decay = Color3.fromRGB(55, 60, 70),
		},
		tint = Color3.fromRGB(220, 228, 240),
		saturation = -0.25,
	},
	{
		id = "Birches",
		name = "Birkenhain",
		startZ = -1000,
		endZ = -2000,
		groundColor = Color3.fromRGB(72, 86, 46),
		groundMaterial = Enum.Material.LeafyGrass,
		trees = { Birch = 6, Poplar = 2, Bush = 3, Spruce = 1, Rock = 1 },
		count = 320,
		fog = {
			density = 0.36,
			haze = 1.8,
			color = Color3.fromRGB(165, 170, 165),
			decay = Color3.fromRGB(80, 85, 80),
		},
		tint = Color3.fromRGB(235, 238, 230),
		saturation = -0.15,
	},
	{
		id = "Autumn",
		name = "Herbstwald",
		startZ = -2000,
		endZ = -3000,
		groundColor = Color3.fromRGB(92, 70, 38),
		groundMaterial = Enum.Material.LeafyGrass,
		trees = { Maple = 5, Oak = 4, Birch = 1, Bush = 2, Log = 2, Rock = 1 },
		count = 330,
		fog = {
			density = 0.4,
			haze = 2.0,
			color = Color3.fromRGB(175, 150, 120),
			decay = Color3.fromRGB(90, 65, 45),
		},
		tint = Color3.fromRGB(245, 228, 205),
		saturation = -0.1,
	},
	{
		id = "Moor",
		name = "Moor",
		startZ = -3000,
		endZ = -4000,
		groundColor = Color3.fromRGB(52, 54, 38),
		groundMaterial = Enum.Material.Mud,
		trees = { Willow = 4, Dead = 4, Bush = 2, Log = 3 },
		count = 240,
		puddles = 70,
		fog = {
			density = 0.62,
			haze = 3.2,
			color = Color3.fromRGB(130, 145, 125),
			decay = Color3.fromRGB(45, 60, 45),
		},
		tint = Color3.fromRGB(215, 235, 215),
		saturation = -0.35,
	},
	{
		id = "Burnt",
		name = "Brandgebiet",
		startZ = -4000,
		endZ = -5000,
		groundColor = Color3.fromRGB(38, 34, 31),
		groundMaterial = Enum.Material.Ground,
		trees = { Burnt = 8, Dead = 2, Rock = 2, Log = 2 },
		count = 280,
		smoke = 14,
		fog = {
			density = 0.52,
			haze = 2.8,
			color = Color3.fromRGB(150, 125, 110),
			decay = Color3.fromRGB(70, 45, 35),
		},
		tint = Color3.fromRGB(240, 220, 205),
		saturation = -0.5,
	},
	{
		id = "Highlands",
		name = "Kiefernhoehen",
		startZ = -5000,
		endZ = -6100,
		groundColor = Color3.fromRGB(88, 84, 70),
		groundMaterial = Enum.Material.Ground,
		trees = { Pine = 6, Rock = 4, Fir = 2, Spruce = 1, Bush = 1 },
		count = 300,
		fog = {
			density = 0.4,
			haze = 1.6,
			color = Color3.fromRGB(150, 160, 180),
			decay = Color3.fromRGB(60, 70, 95),
		},
		tint = Color3.fromRGB(220, 230, 250),
		saturation = -0.3,
	},
} :: { Region }

-- Region an einer Z-Position (ausserhalb: naechste Region am Rand)
function Regions.at(z: number): Region
	for _, r in Regions.LIST do
		if z <= r.startZ and z > r.endZ then
			return r
		end
	end
	if z > Regions.LIST[1].startZ then
		return Regions.LIST[1]
	end
	return Regions.LIST[#Regions.LIST]
end

return Regions
