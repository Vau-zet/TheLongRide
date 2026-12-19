--!strict
-- Aussehen der importierten Blender-Modelle (Farbe, Material, Transparenz).
-- Der Blender-Export (tools/blender) benennt jedes Teil nach seiner
-- Materialgruppe, z. B. "Body_Paint" oder "Leaves_Oak". Dieser Code setzt
-- daraus das Roblox-Aussehen. Muss zu COLORS in tools/blender/rbxlib.py passen.

type Look = { color: Color3, material: Enum.Material, transparency: number? }

local LOOKS: { [string]: Look } = {
	Body_Paint = { color = Color3.fromRGB(222, 212, 186), material = Enum.Material.SmoothPlastic },
	Body_Lower = { color = Color3.fromRGB(120, 70, 45), material = Enum.Material.SmoothPlastic },
	Stripe_Orange = { color = Color3.fromRGB(200, 110, 40), material = Enum.Material.SmoothPlastic },
	Stripe_Brown = { color = Color3.fromRGB(110, 55, 35), material = Enum.Material.SmoothPlastic },
	Trim_Dark = { color = Color3.fromRGB(30, 30, 32), material = Enum.Material.Plastic },
	Chrome = { color = Color3.fromRGB(200, 200, 205), material = Enum.Material.Metal },
	Glass = { color = Color3.fromRGB(120, 140, 150), material = Enum.Material.Glass, transparency = 0.5 },
	Light_Head = { color = Color3.fromRGB(255, 245, 215), material = Enum.Material.Neon },
	Light_Tail = { color = Color3.fromRGB(170, 20, 20), material = Enum.Material.Neon },
	Light_Amber = { color = Color3.fromRGB(230, 140, 30), material = Enum.Material.Neon },
	Light_Ceiling = { color = Color3.fromRGB(205, 170, 125), material = Enum.Material.Neon },
	Brass = { color = Color3.fromRGB(190, 150, 70), material = Enum.Material.Metal },
	Rubber = { color = Color3.fromRGB(25, 25, 25), material = Enum.Material.Plastic },
	Rust = { color = Color3.fromRGB(95, 55, 35), material = Enum.Material.CorrodedMetal },
	-- grosse Holzflaechen als ruhiges Laminat (Roblox-Holz wirkt dort streifig)
	Wood_Dark = { color = Color3.fromRGB(100, 68, 46), material = Enum.Material.Wood },
	Wood = { color = Color3.fromRGB(168, 128, 88), material = Enum.Material.Plastic },
	Wood_Inner = { color = Color3.fromRGB(62, 44, 32), material = Enum.Material.Plastic },
	-- Schranktueren und Dachladung (das Spiel bewegt bzw. blendet sie ein)
	CabDoor = { color = Color3.fromRGB(128, 88, 58), material = Enum.Material.Wood },
	CabHandle = { color = Color3.fromRGB(200, 200, 205), material = Enum.Material.Metal },
	RoofTire = { color = Color3.fromRGB(28, 28, 28), material = Enum.Material.Plastic },
	RoofRim = { color = Color3.fromRGB(150, 150, 155), material = Enum.Material.Metal },
	RoofCan = { color = Color3.fromRGB(150, 42, 32), material = Enum.Material.Metal },
	RoofCanCap = { color = Color3.fromRGB(30, 30, 32), material = Enum.Material.Plastic },
	Floor = { color = Color3.fromRGB(105, 80, 60), material = Enum.Material.WoodPlanks },
	Fabric_Seat = { color = Color3.fromRGB(95, 70, 65), material = Enum.Material.Fabric },
	Fabric_Bed = { color = Color3.fromRGB(170, 160, 150), material = Enum.Material.Fabric },
	Fabric_Curtain = { color = Color3.fromRGB(120, 95, 70), material = Enum.Material.Fabric },
	Fabric_Blanket = { color = Color3.fromRGB(80, 95, 110), material = Enum.Material.Fabric },
	Kitchen_Metal = { color = Color3.fromRGB(160, 160, 165), material = Enum.Material.Metal },
	Fridge = { color = Color3.fromRGB(225, 225, 218), material = Enum.Material.SmoothPlastic },
	Dash = { color = Color3.fromRGB(40, 40, 42), material = Enum.Material.Plastic },
	Plant_Green = { color = Color3.fromRGB(46, 92, 48), material = Enum.Material.LeafyGrass },
	Rug_Red = { color = Color3.fromRGB(112, 40, 38), material = Enum.Material.Fabric },
	Rug_Cream = { color = Color3.fromRGB(205, 190, 155), material = Enum.Material.Fabric },
	Book_Red = { color = Color3.fromRGB(110, 40, 35), material = Enum.Material.SmoothPlastic },
	Book_Green = { color = Color3.fromRGB(48, 78, 52), material = Enum.Material.SmoothPlastic },
	Plate = { color = Color3.fromRGB(235, 235, 225), material = Enum.Material.SmoothPlastic },
	Underbody = { color = Color3.fromRGB(45, 45, 45), material = Enum.Material.Metal },
	WheelTire = { color = Color3.fromRGB(25, 25, 25), material = Enum.Material.Plastic },
	WheelRim = { color = Color3.fromRGB(190, 190, 195), material = Enum.Material.Metal },
	-- Tuer-Teile (eigene Namen, damit sie sich mit der Tuer oeffnen)
	Door_Paint = { color = Color3.fromRGB(222, 212, 186), material = Enum.Material.SmoothPlastic },
	Door_Glass = { color = Color3.fromRGB(120, 140, 150), material = Enum.Material.Glass, transparency = 0.5 },
	Door_Trim = { color = Color3.fromRGB(30, 30, 32), material = Enum.Material.Plastic },
	Door_Chrome = { color = Color3.fromRGB(200, 200, 205), material = Enum.Material.Metal },
	Door_StripeOrange = { color = Color3.fromRGB(200, 110, 40), material = Enum.Material.SmoothPlastic },
	Door_StripeBrown = { color = Color3.fromRGB(110, 55, 35), material = Enum.Material.SmoothPlastic },
	-- Baeume
	Bark_Brown = { color = Color3.fromRGB(70, 52, 38), material = Enum.Material.Wood },
	Bark_Dark = { color = Color3.fromRGB(45, 38, 32), material = Enum.Material.Wood },
	Bark_Birch = { color = Color3.fromRGB(215, 210, 200), material = Enum.Material.SmoothPlastic },
	Bark_Grey = { color = Color3.fromRGB(95, 90, 85), material = Enum.Material.Wood },
	Leaves_Spruce = { color = Color3.fromRGB(30, 55, 38), material = Enum.Material.Grass },
	Leaves_Pine = { color = Color3.fromRGB(45, 70, 40), material = Enum.Material.Grass },
	Leaves_Oak = { color = Color3.fromRGB(55, 80, 35), material = Enum.Material.LeafyGrass },
	Leaves_Birch = { color = Color3.fromRGB(95, 120, 50), material = Enum.Material.LeafyGrass },
	Leaves_Dry = { color = Color3.fromRGB(110, 85, 45), material = Enum.Material.LeafyGrass },
	Leaves_Beech = { color = Color3.fromRGB(60, 88, 40), material = Enum.Material.LeafyGrass },
	Leaves_Larch = { color = Color3.fromRGB(125, 140, 55), material = Enum.Material.Grass },
	Leaves_Cypress = { color = Color3.fromRGB(28, 52, 38), material = Enum.Material.Grass },
	Grass_Blade = { color = Color3.fromRGB(78, 110, 48), material = Enum.Material.Grass },
	Fern_Leaf = { color = Color3.fromRGB(46, 92, 40), material = Enum.Material.LeafyGrass },
	Flower_White = { color = Color3.fromRGB(235, 235, 228), material = Enum.Material.SmoothPlastic },
	Flower_Yellow = { color = Color3.fromRGB(225, 200, 70), material = Enum.Material.SmoothPlastic },
	Flower_Purple = { color = Color3.fromRGB(150, 115, 200), material = Enum.Material.SmoothPlastic },
	Leaves_Fir = { color = Color3.fromRGB(24, 48, 36), material = Enum.Material.Grass },
	Leaves_Maple = { color = Color3.fromRGB(120, 75, 30), material = Enum.Material.LeafyGrass },
	Leaves_Willow = { color = Color3.fromRGB(85, 105, 55), material = Enum.Material.LeafyGrass },
	Leaves_Poplar = { color = Color3.fromRGB(70, 100, 45), material = Enum.Material.LeafyGrass },
	Leaves_Bush = { color = Color3.fromRGB(45, 70, 35), material = Enum.Material.LeafyGrass },
	Bark_Burnt = { color = Color3.fromRGB(22, 20, 19), material = Enum.Material.Slate },
	Ember = { color = Color3.fromRGB(200, 70, 20), material = Enum.Material.Neon },
	Berry = { color = Color3.fromRGB(120, 20, 30), material = Enum.Material.SmoothPlastic },
	Rock = { color = Color3.fromRGB(105, 105, 100), material = Enum.Material.Rock },
	Moss = { color = Color3.fromRGB(55, 75, 35), material = Enum.Material.Grass },
	Wood_Cut = { color = Color3.fromRGB(175, 140, 95), material = Enum.Material.Wood },
	-- Fahrzeuge und Kulisse (tools/blender/build_props.py)
	-- Bruecken (Pigmentvarianten)
	Stone_1 = { color = Color3.fromRGB(138, 134, 124), material = Enum.Material.Cobblestone },
	Stone_2 = { color = Color3.fromRGB(118, 114, 106), material = Enum.Material.Cobblestone },
	Stone_3 = { color = Color3.fromRGB(152, 140, 118), material = Enum.Material.Cobblestone },
	Stone_4 = { color = Color3.fromRGB(100, 104, 100), material = Enum.Material.Cobblestone },
	Brick_1 = { color = Color3.fromRGB(138, 62, 46), material = Enum.Material.Brick },
	Brick_2 = { color = Color3.fromRGB(120, 52, 40), material = Enum.Material.Brick },
	Brick_3 = { color = Color3.fromRGB(156, 84, 58), material = Enum.Material.Brick },
	Brick_4 = { color = Color3.fromRGB(96, 48, 40), material = Enum.Material.Brick },
	Plank_1 = { color = Color3.fromRGB(128, 96, 66), material = Enum.Material.WoodPlanks },
	Plank_2 = { color = Color3.fromRGB(108, 80, 56), material = Enum.Material.WoodPlanks },
	Plank_3 = { color = Color3.fromRGB(150, 118, 82), material = Enum.Material.WoodPlanks },
	Plank_4 = { color = Color3.fromRGB(88, 68, 50), material = Enum.Material.WoodPlanks },
	Plank_5 = { color = Color3.fromRGB(118, 108, 92), material = Enum.Material.WoodPlanks },
	Steel_Green = { color = Color3.fromRGB(52, 88, 70), material = Enum.Material.Metal },
	Steel_Blue = { color = Color3.fromRGB(46, 78, 118), material = Enum.Material.Metal },
	Steel_Red = { color = Color3.fromRGB(128, 40, 34), material = Enum.Material.Metal },
	Steel_Grey = { color = Color3.fromRGB(120, 124, 126), material = Enum.Material.Metal },
	Rope = { color = Color3.fromRGB(150, 128, 88), material = Enum.Material.Fabric },
	Lamp_Glass = { color = Color3.fromRGB(255, 226, 160), material = Enum.Material.Neon },
	Paint_White = { color = Color3.fromRGB(222, 220, 210), material = Enum.Material.SmoothPlastic },
	Paint_Yellow = { color = Color3.fromRGB(218, 176, 40), material = Enum.Material.SmoothPlastic },
	Graffiti_Red = { color = Color3.fromRGB(190, 40, 50), material = Enum.Material.SmoothPlastic },
	Graffiti_Blue = { color = Color3.fromRGB(50, 110, 200), material = Enum.Material.SmoothPlastic },
	Lichen = { color = Color3.fromRGB(150, 160, 90), material = Enum.Material.Grass },
	Mortar = { color = Color3.fromRGB(176, 170, 156), material = Enum.Material.Concrete },
	Asphalt_Worn = { color = Color3.fromRGB(62, 62, 66), material = Enum.Material.Asphalt },
	Bark_Pale = { color = Color3.fromRGB(150, 142, 128), material = Enum.Material.Wood },
	Corn_Stalk = { color = Color3.fromRGB(146, 128, 72), material = Enum.Material.Grass },
	Corn_Cob = { color = Color3.fromRGB(196, 160, 56), material = Enum.Material.SmoothPlastic },
	Wheat_Stalk = { color = Color3.fromRGB(176, 152, 84), material = Enum.Material.Grass },
	Wheat_Ear = { color = Color3.fromRGB(205, 170, 80), material = Enum.Material.Grass },
	Wheat_Cattail = { color = Color3.fromRGB(92, 60, 40), material = Enum.Material.Wood },
	Bone = { color = Color3.fromRGB(208, 200, 176), material = Enum.Material.Slate },
	Barn_Red = { color = Color3.fromRGB(128, 44, 36), material = Enum.Material.WoodPlanks },
	Camo_Green = { color = Color3.fromRGB(66, 80, 52), material = Enum.Material.Metal },
	Camo_Brown = { color = Color3.fromRGB(108, 82, 54), material = Enum.Material.Metal },
	Camo_Black = { color = Color3.fromRGB(30, 32, 29), material = Enum.Material.Metal },
	Barn_RedDark = { color = Color3.fromRGB(104, 36, 30), material = Enum.Material.WoodPlanks },
	Roof_Metal = { color = Color3.fromRGB(112, 116, 118), material = Enum.Material.CorrodedMetal },
	Fur_Deer = { color = Color3.fromRGB(182, 124, 66), material = Enum.Material.Fabric },
	Fur_Leg = { color = Color3.fromRGB(196, 152, 100), material = Enum.Material.Fabric },
	Fur_Dark = { color = Color3.fromRGB(128, 86, 50), material = Enum.Material.Fabric },
	Fur_Light = { color = Color3.fromRGB(222, 206, 180), material = Enum.Material.Fabric },
	Antler = { color = Color3.fromRGB(205, 190, 150), material = Enum.Material.Slate },
	Hoof = { color = Color3.fromRGB(35, 30, 28), material = Enum.Material.Plastic },
	Eye_Dark = { color = Color3.fromRGB(18, 16, 16), material = Enum.Material.SmoothPlastic },
	Car_Paint = { color = Color3.fromRGB(70, 95, 120), material = Enum.Material.SmoothPlastic },
	Car_Paint2 = { color = Color3.fromRGB(190, 180, 160), material = Enum.Material.SmoothPlastic },
	Car_Burnt = { color = Color3.fromRGB(40, 34, 30), material = Enum.Material.CorrodedMetal },
	Pump_Body = { color = Color3.fromRGB(175, 40, 35), material = Enum.Material.SmoothPlastic },
	Pump_Panel = { color = Color3.fromRGB(225, 220, 205), material = Enum.Material.SmoothPlastic },
	Concrete = { color = Color3.fromRGB(150, 148, 140), material = Enum.Material.Concrete },
	Metal_Old = { color = Color3.fromRGB(110, 115, 115), material = Enum.Material.Metal },
	Poster = { color = Color3.fromRGB(200, 190, 150), material = Enum.Material.SmoothPlastic },
	Wall_Plaster = { color = Color3.fromRGB(176, 168, 150), material = Enum.Material.Concrete },
	Roof_Tar = { color = Color3.fromRGB(52, 52, 55), material = Enum.Material.Slate },
	Roof_Tile = { color = Color3.fromRGB(128, 60, 44), material = Enum.Material.ClayRoofTiles },
	Wood_Siding = { color = Color3.fromRGB(132, 126, 106), material = Enum.Material.WoodPlanks },
	Shutter = { color = Color3.fromRGB(58, 80, 64), material = Enum.Material.WoodPlanks },
	Trim_White = { color = Color3.fromRGB(204, 198, 184), material = Enum.Material.Wood },
	Sheet_Metal = { color = Color3.fromRGB(135, 140, 140), material = Enum.Material.DiamondPlate },
	Sign_Blue = { color = Color3.fromRGB(35, 75, 130), material = Enum.Material.SmoothPlastic },
	Barrel_Red = { color = Color3.fromRGB(150, 42, 32), material = Enum.Material.Metal },
	Barrel_Blue = { color = Color3.fromRGB(40, 72, 130), material = Enum.Material.Metal },
	Tent_Fabric = { color = Color3.fromRGB(72, 100, 62), material = Enum.Material.Fabric },
	Trailer_Paint = { color = Color3.fromRGB(205, 198, 180), material = Enum.Material.SmoothPlastic },
	Ceramic = { color = Color3.fromRGB(215, 215, 205), material = Enum.Material.SmoothPlastic },
	Cable = { color = Color3.fromRGB(20, 20, 20), material = Enum.Material.Plastic },
}

-- Zu jedem Laub ein hellerer und ein dunklerer Ton (wie COLORS in rbxlib.py)
local leafNames: { string } = {}
for k in LOOKS do
	if string.sub(k, 1, 7) == "Leaves_" then
		table.insert(leafNames, k)
	end
end
for _, k in leafNames do
	local base = LOOKS[k]
	local r, g, b = base.color.R * 255, base.color.G * 255, base.color.B * 255
	LOOKS[k .. "Light"] = {
		color = Color3.fromRGB(math.min(255, r * 1.3 + 8), math.min(255, g * 1.3 + 8), math.min(255, b * 1.3 + 8)),
		material = base.material,
	}
	LOOKS[k .. "Dark"] = {
		color = Color3.fromRGB(r * 0.72, g * 0.72, b * 0.72),
		material = base.material,
	}
end

-- Laengste passende Vorsilbe gewinnt ("Wood_Dark" vor "Wood").
local keys: { string } = {}
for k in LOOKS do
	table.insert(keys, k)
end
table.sort(keys, function(a, b)
	return #a > #b
end)

local AssetLook = {}

function AssetLook.find(name: string): Look?
	for _, k in keys do
		if string.sub(name, 1, #k) == k then
			return LOOKS[k]
		end
	end
	return nil
end

-- Wendet das Aussehen an. Gibt true zurueck, wenn der Name bekannt war.
function AssetLook.apply(part: BasePart): boolean
	local look = AssetLook.find(part.Name)
	if not look then
		return false
	end
	part.Color = look.color
	part.Material = look.material
	part.Transparency = look.transparency or 0
	if look.material == Enum.Material.Glass or look.material == Enum.Material.Neon then
		part.CastShadow = false
	end
	return true
end

return AssetLook
