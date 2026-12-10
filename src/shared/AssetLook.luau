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
	Light_Ceiling = { color = Color3.fromRGB(255, 220, 170), material = Enum.Material.Neon },
	Rubber = { color = Color3.fromRGB(25, 25, 25), material = Enum.Material.Plastic },
	Rust = { color = Color3.fromRGB(95, 55, 35), material = Enum.Material.CorrodedMetal },
	Wood_Dark = { color = Color3.fromRGB(95, 65, 45), material = Enum.Material.Wood },
	Wood = { color = Color3.fromRGB(140, 105, 75), material = Enum.Material.Wood },
	Floor = { color = Color3.fromRGB(105, 80, 60), material = Enum.Material.WoodPlanks },
	Fabric_Seat = { color = Color3.fromRGB(95, 70, 65), material = Enum.Material.Fabric },
	Fabric_Bed = { color = Color3.fromRGB(170, 160, 150), material = Enum.Material.Fabric },
	Fabric_Curtain = { color = Color3.fromRGB(120, 95, 70), material = Enum.Material.Fabric },
	Fabric_Blanket = { color = Color3.fromRGB(80, 95, 110), material = Enum.Material.Fabric },
	Kitchen_Metal = { color = Color3.fromRGB(160, 160, 165), material = Enum.Material.Metal },
	Fridge = { color = Color3.fromRGB(225, 225, 218), material = Enum.Material.SmoothPlastic },
	Dash = { color = Color3.fromRGB(40, 40, 42), material = Enum.Material.Plastic },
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
	Leaves_Spruce = { color = Color3.fromRGB(30, 55, 38), material = Enum.Material.SmoothPlastic },
	Leaves_Pine = { color = Color3.fromRGB(45, 70, 40), material = Enum.Material.SmoothPlastic },
	Leaves_Oak = { color = Color3.fromRGB(55, 80, 35), material = Enum.Material.SmoothPlastic },
	Leaves_Birch = { color = Color3.fromRGB(95, 120, 50), material = Enum.Material.SmoothPlastic },
	Leaves_Dry = { color = Color3.fromRGB(110, 85, 45), material = Enum.Material.SmoothPlastic },
}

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
