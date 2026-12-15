--!strict
-- Echte Avatar-Teile aus dem Roblox-Katalog fuer die 25 Passagiere:
-- Koerper, Kopf mit Gesicht (Dynamic Head), Haare, Muetzen, 3D-Kleidung, Schuhe.
--
-- Mensch und Anomalie tragen genau dasselbe. Der Unterschied liegt nur in den
-- Merkmalen (Anomalies/Tells.luau) und auf der Tuerkamera (Characters.attachDouble).
--
-- Die Teile muss niemand besitzen: Figuren ohne Spieler duerfen jedes Katalog-Teil
-- tragen. Faellt ein Teil weg (geloescht, gesperrt), baut Characters.build die
-- alte Klotz-Figur mit Farben als Ersatz.

local MarketplaceService = game:GetService("MarketplaceService")

local Avatars = {}

-- Koerper (Rumpf, Arme, Beine, Kopf). Gesichtsfarbe = Hautfarbe aus PassengerTypes.
local BODIES: { [string]: { [string]: number } } = {
	SUMMER = { Torso = 3963485362, RightArm = 3963481369, LeftArm = 3963476651, LeftLeg = 3963479563, RightLeg = 3963483107, Head = 12853000475 },
	DENNY = { Torso = 6445268819, RightArm = 6445263379, LeftArm = 6445260402, LeftLeg = 6445262286, RightLeg = 6445265102, Head = 128985581083096 },
	BILLIE = { Torso = 11748986529, RightArm = 11748984354, LeftArm = 11748981874, LeftLeg = 11748983268, RightLeg = 11748985458, Head = 11748988354 },
	HARPER = { Torso = 11702749784, RightArm = 11702746286, LeftArm = 11702744222, LeftLeg = 11702745067, RightLeg = 11702748396, Head = 11702751287 },
	ADDISON = { Torso = 11702287641, RightArm = 11702284438, LeftArm = 11702279057, LeftLeg = 11702282072, RightLeg = 11702286099, Head = 11702291006 },
	OLIVER = { Torso = 3963871432, RightArm = 3963867514, LeftArm = 3963861732, LeftLeg = 3963864909, RightLeg = 3963869770, Head = 12778883791 },
	MAN = { Torso = 79418338717280, RightArm = 121594678924210, LeftArm = 77458402169586, LeftLeg = 84512788424940, RightLeg = 113243143782428, Head = 12778883791 },
	GRANDPA = { Torso = 95208795044183, RightArm = 138542320020291, LeftArm = 134531818630954, LeftLeg = 92345052746499, RightLeg = 135487249860894, Head = 121144970584890 },
	OLDLADY = { Torso = 98211595260288, RightArm = 99532061712302, LeftArm = 93775466805888, LeftLeg = 89856015986997, RightLeg = 130654714346893, Head = 89847832795184 },
}

-- Schuhe (links, rechts)
local SNEAKER_WHITE = { 9482987287, 9482991343 }
local SNEAKER_GRAY = { 7193165925, 7193166879 }
local CANVAS_WHITE = { 9481782649, 9481786623 }
local BOOTS_BLACK = { 9542395442, 9542450828 }
local BOOTS_BROWN = { 7193168012, 7193169059 }
local BOOTS_TAN = { 7193170137, 7193171232 }
local ARMY_BLACK = { 9614836327, 9614841343 }
local DRESS_BLACK = { 8044843668, 8044852814 }
local FLATS_BLACK = { 7193104827, 7193106211 }
local RUN_RED = { 8722108564, 8722044460 }

-- Hosen und Roecke
local JEANS = 88798201526334
local JEANS2 = 124835249496687
local JOG_BLACK = 6984763785
local JOG_GRAY = 7192664790
local CARGO_BROWN = 6984740059
local CARGO_BLACK = 9112492265
local DRESS_PANTS = 95314484998181
local DRESS_PANTS2 = 90763369230596
local LONG_SKIRT = 9240776381

-- Unterteile, damit offene Jacken keine nackte Brust zeigen
local TEE_GRAY = 9112474888
local TEE_BLACK = 7178736794
local KNIT_BLACK = 9240757332
local KNIT_BEIGE = 6984769289
local BLOUSE_WHITE = 9240752338

-- Gesicht
local GLASSES = 11884330
local SHADES = 301820642
local BEARD_WHITE = 103970674901498
local BEARD_BROWN = 124301902496527
local BEARD_BLACK = 114096975424092

export type Spec = {
	body: string,
	hair: number?,
	hat: number?,
	face: { number }?,
	back: number?,
	items: { number }, -- 3D-Kleidung von innen nach aussen
	shoes: { number }?,
	height: number?,
	width: number?,
}

local FIGURES: { [string]: Spec } = {
	Mara = { body = "SUMMER", hair = 3963490791, hat = 137453318984076, back = 2042023834, items = { 16751546391, JEANS }, shoes = SNEAKER_WHITE },
	Jonas = { body = "DENNY", hair = 6445270994, face = { GLASSES }, items = { 17480623789, JOG_GRAY }, shoes = SNEAKER_GRAY },
	Rosi = { body = "BILLIE", hair = 301819020, hat = 13741783226, items = { 114858644495002, CARGO_BROWN }, shoes = BOOTS_BROWN },
	Lenz = { body = "MAN", hair = 13743113117, face = { GLASSES, BEARD_WHITE }, items = { TEE_GRAY, 105073838372864, DRESS_PANTS }, shoes = DRESS_BLACK },
	Haas = { body = "HARPER", hair = 9244021842, hat = 16250975134, items = { KNIT_BEIGE, 111700527997408, CARGO_BROWN }, shoes = BOOTS_TAN },
	Hilde = { body = "OLDLADY", hair = 111583447312751, face = { GLASSES }, items = { 9746056938, LONG_SKIRT }, shoes = FLATS_BLACK, height = 0.92 },
	Brandt = { body = "OLIVER", hair = 4637254498, face = { GLASSES }, items = { 122066860939591, DRESS_PANTS }, shoes = DRESS_BLACK },
	Kalle = { body = "MAN", hat = 13724925278, face = { BEARD_BROWN }, items = { TEE_GRAY, 9063515287, CARGO_BLACK }, shoes = BOOTS_BLACK, width = 1.12 },
	Elif = { body = "ADDISON", hair = 6993754725, items = { 77370301147973, JEANS2 }, shoes = CANVAS_WHITE },
	Tobias = { body = "MAN", hair = 301819845, face = { BEARD_BROWN }, items = { 9038991482, CARGO_BLACK }, shoes = ARMY_BLACK, width = 1.08 },
	Greta = { body = "HARPER", hair = 9243987340, items = { 8648397446, JEANS }, shoes = BOOTS_BROWN },
	Kowalski = { body = "GRANDPA", hat = 13724841516, face = { BEARD_WHITE }, items = { 111700527997408, 18863614932, CARGO_BROWN }, shoes = BOOTS_TAN },
	Ayla = { body = "ADDISON", hair = 9244021842, items = { TEE_BLACK, 12930542203, CARGO_BLACK }, shoes = BOOTS_BLACK },
	Bernd = { body = "OLIVER", hat = 13725218184, items = { 14182411952, CARGO_BLACK }, shoes = BOOTS_BLACK },
	Lena = { body = "BILLIE", hair = 9243987340, hat = 18927174337, back = 417455866, items = { 78733274586053, JOG_BLACK }, shoes = CANVAS_WHITE },
	Hannes = { body = "OLIVER", hat = 12412863888, items = { 9180222399, JOG_GRAY }, shoes = SNEAKER_GRAY },
	Svea = { body = "SUMMER", hair = 301818464, items = { TEE_GRAY, 8648389231, JOG_BLACK }, shoes = RUN_RED },
	Matteo = { body = "MAN", hat = 6603386310, face = { BEARD_BLACK }, items = { 11332013358, DRESS_PANTS }, shoes = DRESS_BLACK },
	Ines = { body = "HARPER", hair = 9244021842, hat = 140733880447712, items = { 122125423174643, CARGO_BLACK }, shoes = ARMY_BLACK },
	Wendt = { body = "MAN", hair = 4637254498, items = { KNIT_BLACK, 112139675895657, DRESS_PANTS2 }, shoes = DRESS_BLACK, height = 1.1 },
	Dima = { body = "DENNY", hat = 137529656030702, items = { TEE_BLACK, 7192549218, JOG_BLACK }, shoes = SNEAKER_GRAY },
	Lore = { body = "SUMMER", hair = 6993754725, items = { KNIT_BLACK, 13956862963, JOG_BLACK }, shoes = FLATS_BLACK },
	Rocco = { body = "DENNY", hat = 94040609294463, face = { SHADES }, items = { 97514451433804, CARGO_BLACK }, shoes = SNEAKER_WHITE },
	Roth = { body = "ADDISON", hair = 2492675286, face = { GLASSES }, items = { BLOUSE_WHITE, 17535210394, DRESS_PANTS2 }, shoes = FLATS_BLACK },
	Kai = { body = "OLIVER", hat = 72426675841683, items = { 9233360497, CARGO_BROWN }, shoes = SNEAKER_WHITE },
}

-- Katalog-Typ jedes Kleidungsstuecks (in Studio nachgeschlagen, 15.12.2026).
-- Fehlt eins, fragt der Server einmal beim Katalog nach.
local TYPE_BY_ID: { [number]: number } = {
	[124835249496687] = 66, [9240776381] = 72, [8648397446] = 67, [6984763785] = 66, [78733274586053] = 65,
	[17480623789] = 64, [16751546391] = 65, [112139675895657] = 67, [12930542203] = 67, [114858644495002] = 65,
	[9112492265] = 66, [95314484998181] = 66, [122125423174643] = 67, [90763369230596] = 66, [7192664790] = 66,
	[9746056938] = 68, [8648389231] = 67, [18863614932] = 67, [7192549218] = 67, [11332013358] = 67,
	[111700527997408] = 67, [9180222399] = 64, [88798201526334] = 66, [6984740059] = 66, [77370301147973] = 67,
	[105073838372864] = 65, [9233360497] = 64, [17535210394] = 67, [97514451433804] = 64, [122066860939591] = 67,
	[13956862963] = 67, [9038991482] = 67, [9063515287] = 67, [14182411952] = 65,
	[9112474888] = 64, [7178736794] = 64, [9240757332] = 68, [6984769289] = 68, [9240752338] = 65,
}

local ACCESSORY_BY_TYPE: { [number]: Enum.AccessoryType } = {
	[64] = Enum.AccessoryType.TShirt,
	[65] = Enum.AccessoryType.Shirt,
	[66] = Enum.AccessoryType.Pants,
	[67] = Enum.AccessoryType.Jacket,
	[68] = Enum.AccessoryType.Sweater,
	[69] = Enum.AccessoryType.Shorts,
	[72] = Enum.AccessoryType.DressSkirt,
}

local function layeredType(id: number): Enum.AccessoryType?
	local t = TYPE_BY_ID[id]
	if t == nil then
		local ok, info = pcall(function()
			return MarketplaceService:GetProductInfo(id, Enum.InfoType.Asset)
		end)
		t = if ok and typeof(info) == "table" and typeof(info.AssetTypeId) == "number" then info.AssetTypeId else -1
		TYPE_BY_ID[id] = t
	end
	return ACCESSORY_BY_TYPE[t :: number]
end

function Avatars.has(id: string): boolean
	return FIGURES[id] ~= nil
end

-- Beschreibung fuer eine Figur. skin faerbt Kopf, Haende und alles Nackte.
function Avatars.description(id: string, skin: Color3): HumanoidDescription?
	local spec = FIGURES[id]
	local body = spec and BODIES[spec.body]
	if not (spec and body) then
		return nil
	end
	local desc = Instance.new("HumanoidDescription")
	desc.Torso = body.Torso
	desc.RightArm = body.RightArm
	desc.LeftArm = body.LeftArm
	desc.RightLeg = body.RightLeg
	desc.LeftLeg = body.LeftLeg
	desc.Head = body.Head
	desc.HeadColor = skin
	desc.TorsoColor = skin
	desc.LeftArmColor = skin
	desc.RightArmColor = skin
	desc.LeftLegColor = skin
	desc.RightLegColor = skin
	desc.HeightScale = spec.height or 1
	desc.WidthScale = spec.width or 1
	desc.DepthScale = spec.width or 1

	local list = {}
	local function rigid(assetId: number?, kind: Enum.AccessoryType)
		if assetId then
			table.insert(list, { AssetId = assetId, AccessoryType = kind })
		end
	end
	rigid(spec.hair, Enum.AccessoryType.Hair)
	rigid(spec.hat, Enum.AccessoryType.Hat)
	for _, f in spec.face or {} do
		rigid(f, Enum.AccessoryType.Face)
	end
	rigid(spec.back, Enum.AccessoryType.Back)
	local order = 1
	for _, item in spec.items do
		local kind = layeredType(item)
		if kind then
			table.insert(list, { AssetId = item, AccessoryType = kind, IsLayered = true, Order = order })
			order += 1
		end
	end
	if spec.shoes then
		table.insert(list, { AssetId = spec.shoes[1], AccessoryType = Enum.AccessoryType.LeftShoe, IsLayered = true, Order = order })
		table.insert(list, { AssetId = spec.shoes[2], AccessoryType = Enum.AccessoryType.RightShoe, IsLayered = true, Order = order })
	end
	local ok = pcall(function()
		desc:SetAccessories(list, true)
	end)
	if not ok then
		desc:Destroy()
		return nil
	end
	return desc
end

return Avatars
