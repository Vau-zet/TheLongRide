--!strict
-- Baut Figuren (Passagiere und Leute an der Strecke) und ihre Kamera-Doppel.
--
-- Die Tuerkamera am Wohnmobil (client/Controllers/DoorCam) zeigt nicht die echte
-- Figur, sondern ihr Doppel aus ReplicatedStorage.CameraDoubles. Das Doppel folgt
-- jeder Bewegung der echten Figur. Bei Menschen ist es eine genaue Kopie. Bei
-- Wesen, die nur so tun, als waeren sie Menschen, stimmt etwas nicht: ein Arm
-- fehlt, der Kopf ist verdreht, die Augen leuchten ... ("Tell").
--
-- Teile im Doppel koennen zwei Attribute haben:
--   Follow  Name des Teils in der echten Figur, dem es folgt (Standard: eigener Name)
--   Offset  CFrame relativ zu diesem Teil (Standard: keins)
--
-- Hinweis: Clients koennen die Doppel technisch auslesen. Fuer ein Koop-Spiel
-- unter Freunden ist das in Ordnung (siehe BUGS_AND_TASKS.md, T-18).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Characters = {}

export type Tell = "NoArm" | "NoHead" | "HeadBackwards" | "Eyes" | "Silhouette" | "Stranger" | "Grin" | "LongArms" | "Floating"

export type LookOptions = {
	pale: number?, -- Wahrscheinlichkeit fuer auffaellig blasse Haut
	backpack: number?, -- Wahrscheinlichkeit fuer einen Rucksack
	hats: { string }?, -- Auswahl aus "Beanie", "Cap", "None"
	shirts: { Color3 }?, -- feste Auswahl, sonst zufaellig
}

local SKIN = {
	Color3.fromRGB(234, 192, 160),
	Color3.fromRGB(214, 168, 130),
	Color3.fromRGB(198, 140, 100),
	Color3.fromRGB(140, 95, 65),
	Color3.fromRGB(95, 65, 45),
}
local PALE = Color3.fromRGB(205, 205, 198)
local PANTS = {
	Color3.fromRGB(45, 55, 80),
	Color3.fromRGB(60, 60, 60),
	Color3.fromRGB(95, 80, 60),
	Color3.fromRGB(70, 75, 55),
	Color3.fromRGB(30, 30, 35),
}
local SHOES = Color3.fromRGB(35, 30, 28)

-- Welche Koerperteile zu welcher "Schicht" gehoeren (fuer Farben und "Stranger")
local LAYER: { [string]: string } = {
	Head = "Skin",
	LeftHand = "Skin",
	RightHand = "Skin",
	UpperTorso = "Shirt",
	LeftUpperArm = "Shirt",
	RightUpperArm = "Shirt",
	LeftLowerArm = "Sleeve",
	RightLowerArm = "Sleeve",
	LowerTorso = "Pants",
	LeftUpperLeg = "Pants",
	RightUpperLeg = "Pants",
	LeftLowerLeg = "Pants",
	RightLowerLeg = "Pants",
	LeftFoot = "Shoes",
	RightFoot = "Shoes",
}

local function pick<T>(rng: Random, list: { T }): T
	return list[rng:NextInteger(1, #list)]
end

local function randomShirt(rng: Random): Color3
	return Color3.fromHSV(rng:NextNumber(), rng:NextNumber(0.2, 0.6), rng:NextNumber(0.25, 0.7))
end

local function paint(model: Model, skin: Color3, shirt: Color3, pants: Color3, longSleeves: boolean)
	for _, d in model:GetDescendants() do
		if not d:IsA("BasePart") then
			continue
		end
		local layer = LAYER[d.Name]
		if layer == "Skin" then
			d.Color = skin
		elseif layer == "Shirt" then
			d.Color = shirt
		elseif layer == "Sleeve" then
			d.Color = if longSleeves then shirt else skin
		elseif layer == "Pants" then
			d.Color = pants
		elseif layer == "Shoes" then
			d.Color = SHOES
		end
	end
end

-- Zubehoer-Teil an ein Koerperteil schweissen
local function addon(model: Model, attachTo: string, name: string, size: Vector3, offset: CFrame, props: { [string]: any }): BasePart?
	local base = model:FindFirstChild(attachTo, true)
	if not (base and base:IsA("BasePart")) then
		return nil
	end
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = base.CFrame * offset
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.Fabric
	for k, v in props do
		(p :: any)[k] = v
	end
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = base
	weld.Part1 = p
	weld.Parent = p
	p.Parent = model
	return p
end

-- Neue Figur. Der Name erscheint ueber dem Kopf.
function Characters.build(name: string, rng: Random, opts: LookOptions?): Model
	local o: LookOptions = opts or {}
	local desc = Instance.new("HumanoidDescription")
	desc.HeightScale = rng:NextNumber(0.92, 1.06)
	desc.WidthScale = rng:NextNumber(0.85, 1.05)
	desc.DepthScale = desc.WidthScale
	desc.HeadScale = rng:NextNumber(0.95, 1.03)
	local model = Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	desc:Destroy()
	model.Name = "NPC_" .. name

	local skin = if rng:NextNumber() < (o.pale or 0) then PALE else pick(rng, SKIN)
	local shirt = if o.shirts then pick(rng, o.shirts) else randomShirt(rng)
	local pants = pick(rng, PANTS)
	paint(model, skin, shirt, pants, rng:NextNumber() < 0.6)

	local hat = pick(rng, o.hats or { "None", "None", "Beanie", "Cap" })
	local hatColor = randomShirt(rng)
	if hat == "Beanie" or hat == "Cap" then
		addon(model, "Head", "Hat", Vector3.new(0.5, 1.28, 1.28), CFrame.new(0, 0.5, 0) * CFrame.Angles(0, 0, math.rad(90)), {
			Shape = Enum.PartType.Cylinder,
			Color = hatColor,
		})
	end
	if hat == "Cap" then
		addon(model, "Head", "HatBrim", Vector3.new(1.0, 0.1, 0.6), CFrame.new(0, 0.32, -0.8), { Color = hatColor })
	end
	if rng:NextNumber() < (o.backpack or 0) then
		local pack = Color3.fromHSV(rng:NextNumber(), 0.5, 0.45)
		addon(model, "UpperTorso", "Backpack", Vector3.new(1.4, 1.7, 0.7), CFrame.new(0, 0.1, 0.75), { Color = pack })
		addon(model, "UpperTorso", "Bedroll", Vector3.new(1.6, 0.55, 0.55), CFrame.new(0, 1.15, 0.75), {
			Shape = Enum.PartType.Cylinder,
			Color = Color3.fromRGB(90, 110, 70),
		})
	end

	local hum = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	hum.DisplayName = name
	hum.NameDisplayDistance = 30
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	model:SetAttribute("Skin", skin)
	model:SetAttribute("Shirt", shirt)
	model:SetAttribute("Pants", pants)
	return model
end

-- Kamera-Doppel -----------------------------------------------------------------

local doublesFolder: Folder? = nil
local nextCamId = 0

local function getFolder(): Folder
	if not doublesFolder then
		local f = Instance.new("Folder")
		f.Name = "CameraDoubles"
		f.Parent = ReplicatedStorage
		doublesFolder = f
	end
	return doublesFolder :: Folder
end

local function follow(part: BasePart, target: string, offset: CFrame)
	part:SetAttribute("Follow", target)
	part:SetAttribute("Offset", offset)
end

-- Kleines Zusatzteil im Doppel, das dem Kopf folgt (Augen, Mund)
local function headExtra(double: Model, name: string, size: Vector3, offset: CFrame, color: Color3, neon: boolean)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	follow(p, "Head", offset)
	p.Parent = double
end

local function removeFace(double: Model)
	local head = double:FindFirstChild("Head", true)
	if head then
		for _, d in head:GetChildren() do
			if d:IsA("Decal") then
				d:Destroy()
			end
		end
	end
end

local function destroyNamed(double: Model, names: { string })
	for _, n in names do
		local p = double:FindFirstChild(n, true)
		if p then
			p:Destroy()
		end
	end
end

local function applyTell(double: Model, real: Model, tell: Tell, rng: Random)
	if tell == "NoArm" then
		local side = if rng:NextNumber() < 0.5 then "Left" else "Right"
		destroyNamed(double, { side .. "UpperArm", side .. "LowerArm", side .. "Hand" })
	elseif tell == "NoHead" then
		destroyNamed(double, { "Head", "Hat", "HatBrim" })
	elseif tell == "HeadBackwards" then
		local head = real:FindFirstChild("Head", true) :: BasePart?
		for _, n in { "Head", "Hat", "HatBrim" } do
			local p = double:FindFirstChild(n, true) :: BasePart?
			local src = real:FindFirstChild(n, true) :: BasePart?
			if p and src and head then
				-- um die Kopfmitte gedreht, Muetze dreht mit
				follow(p, "Head", CFrame.Angles(0, math.pi, 0) * head.CFrame:ToObjectSpace(src.CFrame))
			end
		end
	elseif tell == "Eyes" then
		removeFace(double)
		for _, x in { -0.2, 0.2 } do
			headExtra(double, "Eye" .. x, Vector3.new(0.18, 0.12, 0.05), CFrame.new(x, 0.08, -0.6), Color3.fromRGB(255, 30, 20), true)
		end
	elseif tell == "Silhouette" then
		for _, d in double:GetDescendants() do
			if d:IsA("BasePart") then
				d.Color = Color3.new(0, 0, 0)
				d.Material = Enum.Material.SmoothPlastic
			end
		end
		removeFace(double)
		for _, x in { -0.2, 0.2 } do
			headExtra(double, "Eye" .. x, Vector3.new(0.14, 0.14, 0.05), CFrame.new(x, 0.08, -0.6), Color3.new(1, 1, 1), true)
		end
	elseif tell == "Stranger" then
		-- Ein ganz anderer Mensch: andere Haut, andere Kleidung
		local skin = SKIN[rng:NextInteger(1, #SKIN)]
		local shirt = randomShirt(rng)
		local pants = PANTS[rng:NextInteger(1, #PANTS)]
		paint(double, skin, shirt, pants, true)
		for _, n in { "Hat", "HatBrim", "Backpack", "Bedroll" } do
			destroyNamed(double, { n })
		end
	elseif tell == "Grin" then
		removeFace(double)
		headExtra(double, "Mouth", Vector3.new(0.9, 0.16, 0.05), CFrame.new(0, -0.25, -0.6), Color3.fromRGB(10, 5, 5), false)
		headExtra(double, "Teeth", Vector3.new(0.8, 0.05, 0.06), CFrame.new(0, -0.21, -0.61), Color3.fromRGB(230, 225, 200), false)
		for _, x in { -0.22, 0.22 } do
			headExtra(double, "Eye" .. x, Vector3.new(0.2, 0.2, 0.05), CFrame.new(x, 0.12, -0.6), Color3.new(0, 0, 0), false)
		end
	elseif tell == "LongArms" then
		for _, side in { "Left", "Right" } do
			local lower = double:FindFirstChild(side .. "LowerArm", true) :: BasePart?
			local hand = double:FindFirstChild(side .. "Hand", true) :: BasePart?
			if lower then
				follow(lower, lower.Name, CFrame.new(0, -0.9, 0))
			end
			if hand then
				follow(hand, hand.Name, CFrame.new(0, -1.9, 0))
			end
		end
	elseif tell == "Floating" then
		for _, d in double:GetDescendants() do
			if d:IsA("BasePart") then
				follow(d, d.Name, CFrame.new(0, 1.8, 0))
			end
		end
	end
end

-- Legt das Doppel an. tell = nil: genaue Kopie (Mensch).
function Characters.attachDouble(model: Model, tell: Tell?, rng: Random)
	nextCamId += 1
	local id = "C" .. nextCamId
	local double = model:Clone()
	for _, d in double:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("Sound") or d:IsA("ProximityPrompt") or d:IsA("Constraint") or d:IsA("JointInstance") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
		elseif d:IsA("Humanoid") then
			d.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		end
	end
	if tell then
		applyTell(double, model, tell, rng)
	end
	double.Name = id
	double.Parent = getFolder()
	model:SetAttribute("CamId", id)
	CollectionService:AddTag(model, "CamSubject")
end

function Characters.removeDouble(model: Model)
	local id = model:GetAttribute("CamId")
	if typeof(id) == "string" then
		local d = getFolder():FindFirstChild(id)
		if d then
			d:Destroy()
		end
	end
end

return Characters
