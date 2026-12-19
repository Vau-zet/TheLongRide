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
	cover: { [string]: number }?, -- Bodendecker (Gras, Farn, Blumen, Pilze, Steine): Anzahl je Art
	hills: Color3?, -- Farbe der Huegel am Horizont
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
		endZ = -2000,
		groundColor = Color3.fromRGB(40, 52, 34),
		groundMaterial = Enum.Material.Grass,
		trees = { Spruce = 5, Fir = 4, Pine = 1, Cypress = 1, Sapling = 1, Bush = 2, Rock = 1, Log = 1, Stump = 1, Gnarled = 2, Bones = 1 },
		count = 1142,
		cover = { Grass = 1040, Fern = 416, Mushroom = 96, Stone = 128 },
		hills = Color3.fromRGB(30, 42, 28),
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
		startZ = -2000,
		endZ = -4000,
		groundColor = Color3.fromRGB(72, 86, 46),
		groundMaterial = Enum.Material.LeafyGrass,
		trees = { Birch = 6, Poplar = 2, Beech = 2, Larch = 1, Sapling = 2, Bush = 3, Spruce = 1, Rock = 1, Stump = 1, Wheat = 3, Corn = 2, Scarecrow = 1 },
		count = 870,
		cover = { Grass = 1280, Flower = 384, Fern = 128, Stone = 96 },
		hills = Color3.fromRGB(60, 78, 40),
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
		startZ = -4000,
		endZ = -6000,
		groundColor = Color3.fromRGB(92, 70, 38),
		groundMaterial = Enum.Material.LeafyGrass,
		trees = { Maple = 5, Oak = 4, Beech = 2, Larch = 2, Sapling = 1, Birch = 1, Bush = 2, Log = 2, Rock = 1, Stump = 1, Corn = 3, Wheat = 1, Scarecrow = 1, Gnarled = 1 },
		count = 898,
		cover = { Grass = 896, Leaf = 512, Mushroom = 144, Stone = 96 },
		hills = Color3.fromRGB(95, 62, 30),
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
		startZ = -6000,
		endZ = -8000,
		groundColor = Color3.fromRGB(52, 54, 38),
		groundMaterial = Enum.Material.Mud,
		trees = { Willow = 4, Dead = 4, Sapling = 1, Cypress = 1, Bush = 2, Log = 3, Stump = 2, Swamp = 3, Gnarled = 1, Bones = 1 },
		count = 653,
		puddles = 112,
		cover = { Reed = 576, Grass = 768, Stone = 64 },
		hills = Color3.fromRGB(45, 50, 35),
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
		startZ = -8000,
		endZ = -10000,
		groundColor = Color3.fromRGB(38, 34, 31),
		groundMaterial = Enum.Material.Ground,
		trees = { Burnt = 8, Dead = 2, Rock = 2, Log = 2, Stump = 2, Gnarled = 2, Bones = 2 },
		count = 762,
		smoke = 22,
		cover = { Ash = 416, Grass = 192, Stone = 224 },
		hills = Color3.fromRGB(35, 30, 28),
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
		name = "Kiefernhöhen",
		startZ = -10000,
		endZ = -12200,
		groundColor = Color3.fromRGB(88, 84, 70),
		groundMaterial = Enum.Material.Ground,
		trees = { Pine = 6, Rock = 4, Fir = 2, Larch = 2, Cypress = 1, Spruce = 1, Bush = 1 },
		count = 816,
		cover = { Grass = 960, Stone = 416, Flower = 96 },
		hills = Color3.fromRGB(80, 78, 66),
		fog = {
			density = 0.4,
			haze = 1.6,
			color = Color3.fromRGB(150, 160, 180),
			decay = Color3.fromRGB(60, 70, 95),
		},
		tint = Color3.fromRGB(220, 230, 250),
		saturation = -0.3,
	},
	{
		id = "Lakeside",
		name = "Schwarzer See",
		startZ = -12200,
		endZ = -14800,
		groundColor = Color3.fromRGB(58, 74, 52),
		groundMaterial = Enum.Material.Grass,
		trees = { Willow = 4, Birch = 3, Beech = 1, Sapling = 2, Spruce = 2, Bush = 3, Rock = 1, Log = 1, Wheat = 2, Swamp = 1 },
		count = 832,
		cover = { Reed = 672, Grass = 1152, Flower = 128, Stone = 96 },
		hills = Color3.fromRGB(50, 64, 48),
		puddles = 48,
		fog = {
			density = 0.5,
			haze = 2.4,
			color = Color3.fromRGB(150, 170, 175),
			decay = Color3.fromRGB(55, 75, 80),
		},
		tint = Color3.fromRGB(210, 230, 235),
		saturation = -0.3,
	},
	{
		id = "Ghosttown",
		name = "Alt-Hollen",
		startZ = -14800,
		endZ = -17800,
		groundColor = Color3.fromRGB(60, 58, 48),
		groundMaterial = Enum.Material.Ground,
		trees = { Dead = 5, Oak = 2, Cypress = 1, Sapling = 1, Bush = 3, Log = 2, Rock = 2, Stump = 1, Gnarled = 2, Corn = 1, Bones = 1, Scarecrow = 1 },
		count = 672,
		cover = { Grass = 832, Stone = 320, Mushroom = 64 },
		hills = Color3.fromRGB(55, 52, 45),
		smoke = 6,
		fog = {
			density = 0.58,
			haze = 3,
			color = Color3.fromRGB(135, 130, 125),
			decay = Color3.fromRGB(50, 45, 45),
		},
		tint = Color3.fromRGB(225, 220, 215),
		saturation = -0.55,
	},
} :: { Region }

-- Endlose Strecke: hinter der letzten festen Region folgen Abschnitte (Chunks)
-- von CHUNK Studs. Je zwei Chunks bilden eine Region aus LIST (wechselnde Folge).
-- Die festen Regionen sind etwa doppelt so lang wie die Chunks einer Etappe; ihre Mengen
-- (count, cover, puddles, smoke) sind mit COUNT_SCALE auf die Laenge hochgerechnet.
Regions.COUNT_SCALE = 1.6
Regions.ENDLESS_START = -17800
Regions.CHUNK = 1200

-- Chunk-Nummer (1, 2, ...) an einer Z-Position; <= 0 = noch in der festen Welt
function Regions.chunkAt(z: number): number
	return math.floor((Regions.ENDLESS_START - z) / Regions.CHUNK) + 1
end

-- Reiseroute hinter der festen Welt: Etappen von je 4 bis 8 Chunks (4800 bis 9600
-- Studs). Die naechste Landschaft ist immer ein plausibler Nachbar der vorigen
-- (Moor -> See, Wald -> Brandgebiet, ...), nie direkt zurueck zur vorletzten.
-- Alles haengt nur von der Etappennummer ab: Server und Client rechnen gleich.
Regions.NEIGHBORS = {
	Birches = { "Darkwood", "Autumn", "Lakeside", "Highlands" },
	Darkwood = { "Birches", "Autumn", "Moor", "Burnt" },
	Autumn = { "Birches", "Darkwood", "Highlands", "Lakeside" },
	Moor = { "Darkwood", "Lakeside", "Ghosttown" },
	Burnt = { "Darkwood", "Ghosttown", "Highlands" },
	Highlands = { "Birches", "Autumn", "Burnt", "Lakeside" },
	Lakeside = { "Moor", "Birches", "Autumn" },
	Ghosttown = { "Moor", "Burnt", "Darkwood" },
} :: { [string]: { string } }

export type Leg = { index: number, region: Region, prev: Region, firstChunk: number, length: number }

local byId: { [string]: Region } = {}
local legs: { Leg } = {}

local function legAfter(i: number): Leg
	local last = legs[i - 1]
	local cur = if last then last.region else nil
	local before = if last then last.prev else nil
	if not cur then
		-- feste Welt endet im Geisterdorf
		for _, r in Regions.LIST do
			byId[r.id] = r
		end
		cur = Regions.LIST[#Regions.LIST]
		before = Regions.LIST[#Regions.LIST - 1]
	end
	local rng = Random.new(90001 + i * 131)
	local options: { Region } = {}
	for _, id in Regions.NEIGHBORS[(cur :: Region).id] do
		local r = byId[id]
		if r and r ~= before then
			table.insert(options, r)
		end
	end
	local nextRegion = options[rng:NextInteger(1, #options)]
	return {
		index = i,
		region = nextRegion,
		prev = cur :: Region,
		firstChunk = if last then last.firstChunk + last.length else 1,
		length = rng:NextInteger(4, 8),
	}
end

-- Etappe eines Chunks und Position darin (1 = erster Chunk der Etappe)
function Regions.legAt(n: number): (Leg, number)
	n = math.max(n, 1)
	if #legs == 0 then
		legs[1] = legAfter(1)
	end
	while legs[#legs].firstChunk + legs[#legs].length <= n do
		legs[#legs + 1] = legAfter(#legs + 1)
	end
	-- binaere Suche (Liste waechst nur)
	local lo, hi = 1, #legs
	while lo < hi do
		local mid = (lo + hi + 1) // 2
		if legs[mid].firstChunk <= n then
			lo = mid
		else
			hi = mid - 1
		end
	end
	local leg = legs[lo]
	return leg, n - leg.firstChunk + 1
end

function Regions.forChunk(n: number): Region
	if n <= 0 then
		return Regions.LIST[#Regions.LIST]
	end
	local leg = Regions.legAt(n)
	return leg.region
end

-- Region an einer Z-Position (vor dem Start: erste Region)
function Regions.at(z: number): Region
	if z <= Regions.ENDLESS_START then
		return Regions.forChunk(Regions.chunkAt(z))
	end
	for _, r in Regions.LIST do
		if z <= r.startZ and z > r.endZ then
			return r
		end
	end
	return Regions.LIST[1]
end

return Regions
