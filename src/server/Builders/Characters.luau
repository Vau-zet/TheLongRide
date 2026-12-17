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
local ServerStorage = game:GetService("ServerStorage")

local Avatars = require(script.Parent.Avatars)

local Characters = {}

-- Kamera-Merkmale ("Tells"). Nur das Doppel auf der Tuerkamera sieht so aus.
--   Eyes        rote, leuchtende Augen
--   BlackEyes   komplett schwarze Augen, kein Weiss
--   BloodTears  rote Spuren unter den Augen
--   Grin        zu breites Grinsen
--   Faceless    kein Gesicht
--   NoArm       ein Arm fehlt
--   NoHead      kein Kopf
--   HeadBackwards Kopf um 180 Grad verdreht
--   Turned      ganze Figur steht mit dem Ruecken zur Kamera
--   Tall        Hals und Arme zu lang, Kopf sitzt viel zu hoch
--   LongArms    Arme reichen bis zu den Knien
--   Floating    schwebt ueber dem Boden
--   Silhouette  schwarzer Schatten mit weissen Augen
--   Stranger    ein ganz anderer Mensch
--   Jitter      zittert im Bild wie ein Stoersignal (Client, DoorCam)
--   TwitchHead  Kopf zuckt auf dem Bildschirm staendig (Client, DoorCam)
export type Tell =
	"NoArm"
	| "NoHead"
	| "HeadBackwards"
	| "Eyes"
	| "BlackEyes"
	| "BloodTears"
	| "Silhouette"
	| "Stranger"
	| "Grin"
	| "Faceless"
	| "LongArms"
	| "Floating"
	| "Turned"
	| "Tall"
	| "Jitter"
	| "TwitchHead"

export type LookOptions = {
	pale: number?, -- Wahrscheinlichkeit fuer auffaellig blasse Haut
	backpack: number?, -- Wahrscheinlichkeit fuer einen Rucksack
	hats: { string }?, -- Auswahl aus "Beanie", "Cap", "None"
	shirts: { Color3 }?, -- feste Auswahl, sonst zufaellig
	-- Feste Merkmale einer Figur (Passagiere: Mensch und Anomalie sehen gleich aus)
	skin: number?, -- 1..5 (hell bis dunkel)
	pants: number?, -- 1..5
	longSleeves: boolean?,
	hatColor: Color3?,
	glasses: boolean?,
	scarf: Color3?,
	beard: Color3?,
	hair: Color3?, -- Haarschopf (nur ohne Muetze sichtbar)
	height: number?, -- 0.85..1.15
	avatar: string?, -- Passagier-Id: KI-Figur aus ServerStorage.PassengerAvatars
	catalog: boolean?, -- ohne KI-Figur: Katalog-Teile aus Avatars.luau (sonst Klotzfigur)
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

-- Teile am Kopf (Muetze, Haare, Brille, Bart), selbst gebaut oder Katalog-Zubehoer
local HEAD_PARTS: { [string]: boolean } = {
	Head = true,
	Hat = true,
	HatBrim = true,
	Hair = true,
	GlassesL = true,
	GlassesR = true,
	Beard = true,
}
local HEAD_ATTACHMENTS: { [string]: boolean } = {
	HatAttachment = true,
	HairAttachment = true,
	FaceFrontAttachment = true,
	FaceCenterAttachment = true,
}
local FACE_ATTACHMENTS: { [string]: boolean } = {
	FaceFrontAttachment = true,
	FaceCenterAttachment = true,
}

local function isHeadPart(d: Instance): boolean
	return HEAD_PARTS[d.Name] == true or d:GetAttribute("OnHead") == true
end

-- Zubehoer heisst immer "Handle". Damit Tuerkamera und Merkmale jedes Teil
-- wiederfinden, bekommt es einen eigenen Schluessel (Attribut Key).
local function markAccessories(model: Model)
	local i = 0
	for _, acc in model:GetDescendants() do
		if not acc:IsA("Accessory") then
			continue
		end
		local handle = acc:FindFirstChild("Handle")
		if not (handle and handle:IsA("BasePart")) then
			continue
		end
		i += 1
		handle:SetAttribute("Key", "Acc" .. i)
		handle.CanCollide = false
		handle.CanQuery = false
		handle.CanTouch = false
		handle.Massless = true
		for _, a in handle:GetChildren() do
			if a:IsA("Attachment") then
				if HEAD_ATTACHMENTS[a.Name] then
					handle:SetAttribute("OnHead", true)
				end
				if FACE_ATTACHMENTS[a.Name] then
					handle:SetAttribute("OnFace", true)
				end
			end
		end
	end
end

-- KI-Figuren (in Studio mit dem Roblox-KI-Tool erzeugt) liegen im Ort unter
-- ServerStorage.PassengerAvatars: "<Id>" ist der Mensch, "<Id>_Anomalie" die
-- wahre Gestalt fuer die Tuerkamera. Rojo verwaltet ServerStorage nicht, die
-- Modelle sind also im Ort gespeichert, nicht auf GitHub.
local AI_SCALE = 0.88 -- KI-Figuren sind ca. 6 Studs gross, Roblox-Figuren ca. 5

local function aiTemplate(id: string): Model?
	local folder = ServerStorage:FindFirstChild("PassengerAvatars")
	local m = folder and folder:FindFirstChild(id)
	return if m and m:IsA("Model") then m else nil
end

local function prepareAi(template: Model, height: number?): Model
	local m = template:Clone()
	pcall(function()
		m:ScaleTo(AI_SCALE * (height or 1))
	end)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
			if d.Name ~= "HumanoidRootPart" then
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
			end
		end
	end
	return m
end

function Characters.hasAiForm(id: string): boolean
	return aiTemplate(id .. "_Anomalie") ~= nil
end

-- Katalog-Figur bauen. nil, wenn ein Teil nicht geladen werden kann.
local function buildAvatar(id: string, skin: Color3): Model?
	local desc = Avatars.description(id, skin)
	if not desc then
		return nil
	end
	local ok, result = pcall(function()
		return Players:CreateHumanoidModelFromDescription(desc :: HumanoidDescription, Enum.HumanoidRigType.R15)
	end)
	desc:Destroy()
	if not ok or typeof(result) ~= "Instance" or not result:IsA("Model") then
		warn("[Characters] Avatar " .. id .. " nicht geladen, nehme Ersatzfigur: " .. tostring(result))
		return nil
	end
	local m = result :: Model
	markAccessories(m)
	m:SetAttribute("Avatar", id)
	return m
end

-- Neue Figur. Der Name erscheint ueber dem Kopf.
function Characters.build(name: string, rng: Random, opts: LookOptions?): Model
	local o: LookOptions = opts or {}
	local desc = Instance.new("HumanoidDescription")
	desc.HeightScale = o.height or rng:NextNumber(0.92, 1.06)
	desc.WidthScale = rng:NextNumber(0.85, 1.05)
	desc.DepthScale = desc.WidthScale
	desc.HeadScale = rng:NextNumber(0.95, 1.03)

	-- Zufallszahlen immer in derselben Reihenfolge ziehen, damit eine Figur mit
	-- gleichem Startwert (Random.new(seed)) jedes Mal gleich aussieht.
	local paleRoll = rng:NextNumber()
	local skinRoll = pick(rng, SKIN)
	local shirtRoll = if o.shirts then pick(rng, o.shirts) else randomShirt(rng)
	local pantsRoll = pick(rng, PANTS)
	local sleeveRoll = rng:NextNumber() < 0.6
	local skin = if paleRoll < (o.pale or 0) then PALE elseif o.skin then SKIN[math.clamp(o.skin, 1, #SKIN)] else skinRoll
	local shirt = shirtRoll
	local pants = if o.pants then PANTS[math.clamp(o.pants, 1, #PANTS)] else pantsRoll
	local longSleeves = if o.longSleeves ~= nil then o.longSleeves else sleeveRoll

	-- Passagiere: KI-Figur aus dem Ort (oder, wenn eingeschaltet, Katalog-Teile).
	-- Die Klotz-Teile weiter unten sind nur noch der Ersatz.
	if o.avatar then
		local ai = aiTemplate(o.avatar)
		local avatarModel = if ai then prepareAi(ai, o.height) else nil
		if avatarModel then
			markAccessories(avatarModel)
			avatarModel:SetAttribute("Avatar", o.avatar)
			avatarModel:SetAttribute("AiHeight", o.height)
		elseif o.catalog then
			avatarModel = buildAvatar(o.avatar, skin)
		end
		if avatarModel then
			desc:Destroy()
			avatarModel.Name = "NPC_" .. name
			for _, d in avatarModel:GetDescendants() do
				if d:IsA("BodyColors") then
					d:Destroy()
				end
			end
			local ahum = avatarModel:FindFirstChildOfClass("Humanoid") :: Humanoid
			ahum.DisplayName = name
			ahum.NameDisplayDistance = 30
			ahum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
			avatarModel:SetAttribute("Skin", skin)
			avatarModel:SetAttribute("Shirt", shirt)
			avatarModel:SetAttribute("Pants", pants)
			return avatarModel
		end
	end

	-- Farben schon in der Beschreibung setzen. Sonst legt Roblox ein
	-- "Body Colors"-Objekt mit Standardfarben an, das unsere Farben beim
	-- Einfuegen in den Workspace wieder ueberschreibt (alle sahen gleich aus).
	desc.HeadColor = skin
	desc.TorsoColor = shirt
	desc.LeftArmColor = if longSleeves then shirt else skin
	desc.RightArmColor = desc.LeftArmColor
	desc.LeftLegColor = pants
	desc.RightLegColor = pants
	local model = Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	desc:Destroy()
	model.Name = "NPC_" .. name
	for _, d in model:GetDescendants() do
		if d:IsA("BodyColors") then
			d:Destroy()
		end
	end
	paint(model, skin, shirt, pants, longSleeves)

	local hat = pick(rng, o.hats or { "None", "None", "Beanie", "Cap" })
	local hatColor = o.hatColor or randomShirt(rng)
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

	if o.hair and hat == "None" then
		addon(model, "Head", "Hair", Vector3.new(1.25, 0.45, 1.25), CFrame.new(0, 0.5, 0.05), { Color = o.hair })
	end
	if o.glasses then
		for i, x in { -0.22, 0.22 } do
			addon(model, "Head", if i == 1 then "GlassesL" else "GlassesR", Vector3.new(0.3, 0.2, 0.05), CFrame.new(x, 0.1, -0.6), {
				Color = Color3.fromRGB(20, 20, 22),
				Transparency = 0.3,
				Material = Enum.Material.Glass,
			})
		end
	end
	if o.beard then
		addon(model, "Head", "Beard", Vector3.new(0.9, 0.45, 0.25), CFrame.new(0, -0.42, -0.5), { Color = o.beard })
	end
	if o.scarf then
		addon(model, "UpperTorso", "Scarf", Vector3.new(1.3, 0.35, 1.1), CFrame.new(0, 0.95, -0.05), { Color = o.scarf })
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

-- Hautfarbe nachtraeglich aendern (z. B. Merkmal "blass")
function Characters.setSkin(model: Model, skin: Color3)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			local layer = LAYER[d.Name]
			if layer == "Skin" or (layer == "Sleeve" and d.Color == model:GetAttribute("Skin")) then
				d.Color = skin
			end
		end
	end
	model:SetAttribute("Skin", skin)
end

Characters.PALE = PALE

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
	-- Zubehoer folgt ueber seinen Schluessel (Key), nicht ueber den Namen "Handle"
	if not (target == part.Name and part:GetAttribute("Key") ~= nil) then
		part:SetAttribute("Follow", target)
	end
	part:SetAttribute("Offset", offset)
end

-- Gegenstueck eines Doppel-Teils in der echten Figur
local function findSource(real: Model, d: Instance): BasePart?
	local key = d:GetAttribute("Key")
	if key ~= nil then
		for _, x in real:GetDescendants() do
			if x:IsA("BasePart") and x:GetAttribute("Key") == key then
				return x
			end
		end
		return nil
	end
	local src = real:FindFirstChild(d.Name, true)
	return if src and src:IsA("BasePart") then src else nil
end

-- Oberflaeche entfernen (Gesicht, Stoffmuster), damit Farbe sichtbar wird
local function stripLook(part: BasePart)
	if part:IsA("MeshPart") then
		part.TextureID = ""
	end
	for _, c in part:GetChildren() do
		if c:IsA("SurfaceAppearance") or c:IsA("Decal") then
			c:Destroy()
		end
	end
end

-- Groesse des Kopfes: Katalog-Koepfe sind kleiner als der alte Klotzkopf
local function faceScale(double: Model): (number, number)
	local head = double:FindFirstChild("Head", true)
	if head and head:IsA("BasePart") then
		return head.Size.Y / 1.2, head.Size.Z * 0.5 + 0.02
	end
	return 1, 0.6
end

-- Kleines Zusatzteil im Doppel, das dem Kopf folgt (Augen, Mund)
local function headExtra(double: Model, name: string, size: Vector3, offset: CFrame, color: Color3, neon: boolean)
	-- Offsets sind fuer den alten Klotzkopf (Gesicht bei z = -0.6) geschrieben
	local s, z = faceScale(double)
	local pos = offset.Position
	offset = CFrame.new(pos.X * s, pos.Y * s, if pos.Z < 0 then pos.Z / 0.6 * z else pos.Z * s)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size * s
	p.Color = color
	p.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	follow(p, "Head", offset)
	p.Parent = double
end

local function removeFace(double: Model)
	local head = double:FindFirstChild("Head", true)
	if head and head:IsA("BasePart") then
		stripLook(head)
	end
	-- Brille und Bart sitzen sonst noch vor dem leeren Gesicht
	for _, d in double:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("OnFace") == true then
			d:Destroy()
		end
	end
end

local function destroyHeadParts(double: Model)
	for _, d in double:GetDescendants() do
		if d:IsA("BasePart") and isHeadPart(d) and d.Parent then
			d:Destroy()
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
		destroyHeadParts(double)
	elseif tell == "HeadBackwards" then
		local head = real:FindFirstChild("Head", true) :: BasePart?
		for _, p in double:GetDescendants() do
			if p:IsA("BasePart") and isHeadPart(p) then
				local src = findSource(real, p)
				if src and head then
					-- um die Kopfmitte gedreht, Muetze dreht mit
					p:SetAttribute("Key", nil)
					follow(p, "Head", CFrame.Angles(0, math.pi, 0) * head.CFrame:ToObjectSpace(src.CFrame))
				end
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
				stripLook(d)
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
		-- Katalog-Kleidung weg, Koerper neu einfaerben
		for _, d in double:GetDescendants() do
			if d:IsA("BasePart") then
				if d:GetAttribute("Key") ~= nil then
					d:Destroy()
				elseif LAYER[d.Name] then
					stripLook(d)
				end
			end
		end
		paint(double, skin, shirt, pants, true)
		for _, n in { "Hat", "HatBrim", "Backpack", "Bedroll", "Hair", "GlassesL", "GlassesR", "Beard", "Scarf" } do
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
	elseif tell == "BlackEyes" then
		removeFace(double)
		for _, x in { -0.2, 0.2 } do
			headExtra(double, "Eye" .. x, Vector3.new(0.24, 0.2, 0.05), CFrame.new(x, 0.1, -0.6), Color3.new(0, 0, 0), false)
		end
		headExtra(double, "Mouth", Vector3.new(0.35, 0.06, 0.05), CFrame.new(0, -0.25, -0.6), Color3.fromRGB(20, 10, 10), false)
	elseif tell == "BloodTears" then
		for _, x in { -0.2, 0.2 } do
			headExtra(double, "Tear" .. x, Vector3.new(0.06, 0.45, 0.05), CFrame.new(x, -0.15, -0.61), Color3.fromRGB(120, 0, 0), false)
			headExtra(double, "Eye" .. x, Vector3.new(0.16, 0.1, 0.05), CFrame.new(x, 0.1, -0.6), Color3.fromRGB(150, 0, 0), true)
		end
	elseif tell == "Faceless" then
		removeFace(double)
		destroyNamed(double, { "GlassesL", "GlassesR", "Beard" })
		local fhead = double:FindFirstChild("Head", true)
		local skinAttr = real:GetAttribute("Skin")
		if fhead and fhead:IsA("BasePart") and typeof(skinAttr) == "Color3" then
			fhead.Color = skinAttr
		end
	elseif tell == "Turned" then
		-- jedes Teil um die Hueftachse der echten Figur gedreht
		local root = real:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			for _, d in double:GetDescendants() do
				if d:IsA("BasePart") then
					local src = findSource(real, d)
					if src then
						d:SetAttribute("Key", nil)
						follow(d, "HumanoidRootPart", CFrame.Angles(0, math.pi, 0) * root.CFrame:ToObjectSpace(src.CFrame))
					end
				end
			end
		end
	elseif tell == "Tall" then
		local up = CFrame.new(0, 1.6, 0)
		for _, d in double:GetDescendants() do
			if d:IsA("BasePart") then
				local n = d.Name
				local onHead = isHeadPart(d)
				if onHead then
					follow(d, n, up)
				elseif string.find(n, "Arm") or string.find(n, "Hand") then
					follow(d, n, CFrame.new(0, -0.8, 0))
				end
			end
		end
		-- Hals als duenner Stab
		local neck = Instance.new("Part")
		neck.Name = "LongNeck"
		neck.Size = Vector3.new(0.35, 1.7, 0.35)
		neck.Anchored = true
		neck.CanCollide = false
		neck.Color = real:GetAttribute("Skin") or Color3.new(0.8, 0.7, 0.6)
		follow(neck, "Head", CFrame.new(0, 0.6, 0))
		neck.Parent = double
	elseif tell == "Jitter" or tell == "TwitchHead" then
		-- Das Zittern rechnet die Tuerkamera (Client) aus diesen Attributen
		for _, d in double:GetDescendants() do
			if d:IsA("BasePart") then
				local n = d.Name
				local onHead = isHeadPart(d)
				if tell == "Jitter" then
					d:SetAttribute("Jitter", 0.35)
				elseif onHead then
					d:SetAttribute("TwitchHead", true)
				end
			end
		end
		double:SetAttribute("Glitch", tell)
	end
end

-- Legt das Doppel an. tell = nil: genaue Kopie (Mensch). Statt eines einzelnen
-- Merkmals darf auch eine Liste kommen (mehrere Merkmale auf einmal).
-- aiForm: Id einer KI-Anomalie ("<Id>_Anomalie"). Dann zeigt die Kamera diese
-- wahre Gestalt, die sich genau wie die echte Figur bewegt.
function Characters.attachDouble(model: Model, tell: (Tell | { Tell })?, rng: Random, aiForm: string?)
	nextCamId += 1
	local id = "C" .. nextCamId
	local formTemplate = if aiForm then aiTemplate(aiForm) else nil
	-- KI-Figur mit Merkmal "Stranger": die Kamera zeigt eine andere KI-Figur (ein ganz
	-- anderer Mensch). Umfaerben geht bei KI-Figuren nicht (ergibt graue Flecken).
	local avatar = model:GetAttribute("Avatar")
	if not formTemplate and typeof(avatar) == "string" then
		local list: { Tell } = if typeof(tell) == "table" then table.clone(tell :: { Tell }) elseif tell then { tell :: Tell } else {}
		local idx = table.find(list, "Stranger" :: Tell)
		if idx then
			table.remove(list, idx)
			local folder = ServerStorage:FindFirstChild("PassengerAvatars")
			if folder then
				local others = {}
				for _, m in folder:GetChildren() do
					if m:IsA("Model") and m.Name ~= avatar and not string.find(m.Name, "_Anomalie", 1, true) then
						table.insert(others, m)
					end
				end
				if #others > 0 then
					formTemplate = others[rng:NextInteger(1, #others)]
				end
			end
			tell = list
		end
		-- Merkmale, die Farben/Texturen tauschen, sehen auf KI-Figuren falsch aus
		if typeof(tell) == "table" then
			local keep: { Tell } = {}
			for _, t in tell :: { Tell } do
				if t ~= "Stranger" then
					table.insert(keep, t)
				end
			end
			tell = keep
		end
	end
	local double: Model
	if formTemplate then
		local h = model:GetAttribute("AiHeight")
		double = prepareAi(formTemplate, if typeof(h) == "number" then h else nil)
		double:SetAttribute("Skin", model:GetAttribute("Skin"))
	else
		double = model:Clone()
	end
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
	if typeof(tell) == "table" then
		for _, t in tell :: { Tell } do
			applyTell(double, model, t, rng)
		end
	elseif tell then
		applyTell(double, model, tell :: Tell, rng)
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
