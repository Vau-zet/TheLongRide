--!strict
-- Tuerkamera: zeigt auf den Monitoren im Wohnmobil das Bild der Kamera ueber der
-- Tuer, als koerniges Nachtsicht-Bild.
--
-- Der Trick: Die Kamera zeigt Figuren nicht selbst, sondern ihr "Doppel" aus
-- ReplicatedStorage.CameraDoubles (vom Server angelegt, siehe
-- server/Builders/Characters.luau). Menschen sehen dort genauso aus wie durchs
-- Fenster. Wesen nicht: ein Arm fehlt, der Kopf ist verdreht, die Augen leuchten.
--
-- Technik: Pro Monitor ein ViewportFrame. Die Doppel werden geklont und jedes Bild
-- an die Teile der echten Figur gesetzt (Attribute Follow/Offset). Gerendert wird
-- nur, wenn der Spieler in der Naehe eines Monitors ist.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ContextActionService = game:GetService("ContextActionService")
local Workspace = game:GetService("Workspace")

local Region = require(script.Parent.Region)

local DoorCam = {}

local player = Players.LocalPlayer
local VIEW_RANGE = 80 -- Studs um die Kamera, in denen Figuren gezeigt werden
local WATCH_RANGE = 30 -- so nah muss der Spieler an einem Monitor sein
local FPS = 30
local FOV = 72
local SCENE_RANGE = 110 -- Studs: so weit werden echte Baeume, Haeuser, Zaeune in die Kamera kopiert
local SCENE_MAX = 600 -- hoechstens so viele Teile gleichzeitig
local SCENE_BATCH = 70 -- so viele neue Teile pro Durchgang (gegen Ruckler)
local NOISE_W, NOISE_H = 14, 8

type Link = { part: BasePart, src: BasePart, offset: CFrame, jitter: number, twitch: boolean }
type Shown = { clone: Model, links: { Link }, twitchUntil: number, twitchCf: CFrame }
type Screen = {
	part: BasePart?,
	gui: LayerCollector,
	vf: ViewportFrame,
	cam: Camera,
	ground: Part,
	road: Part,
	shown: { [Model]: Shown },
	glitch: Frame,
	rec: TextLabel,
	clock: TextLabel,
	sky: Frame,
	scene: { [BasePart]: BasePart },
	sceneAt: number,
	sceneCenter: Vector3,
	sceneBacklog: boolean,
	noise: { Frame },
	flash: Frame,
	burstUntil: number,
	freezeUntil: number,
	flashUntil: number,
}

local screens: { [BasePart]: Screen } = {}
local full: Screen? = nil
local fullOn = false
local lastRender = 0

local function label(parent: Instance, text: string, pos: UDim2, anchor: Vector2, color: Color3): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(0.4, 0.09)
	l.Position = pos
	l.AnchorPoint = anchor
	l.Font = Enum.Font.Code
	l.TextScaled = true
	l.TextColor3 = color
	l.TextXAlignment = if anchor.X > 0.5 then Enum.TextXAlignment.Right else Enum.TextXAlignment.Left
	l.Text = text
	l.ZIndex = 5
	l.Parent = parent
	return l
end

-- 0 = Tag, 1 = tiefe Nacht (nach Lighting.ClockTime). Im Spiel wirkt es durch Dunst
-- und Farbkorrektur schon ab dem spaeten Nachmittag dunkel, darum frueher dunkel.
local function nightFactor(): number
	local h = Lighting.ClockTime
	if h >= 18.5 or h < 5 then
		return 1
	elseif h < 7 then
		return 1 - (h - 5) / 2
	elseif h < 15 then
		return 0.25
	end
	return 0.25 + 0.75 * (h - 15) / 3.5
end

-- Teile, die nicht in die Kamera kopiert werden sollen (Wohnmobil, Figuren, Monitore)
local sceneParams = OverlapParams.new()
sceneParams.FilterType = Enum.RaycastFilterType.Exclude

local KEEP_CHILD = { Decal = true, Texture = true, SurfaceAppearance = true, SpecialMesh = true }

local function cloneScenePart(src: BasePart): BasePart?
	local ok, c = pcall(function()
		return src:Clone()
	end)
	if not ok or not c then
		return nil
	end
	for _, ch in c:GetChildren() do
		if not (KEEP_CHILD[ch.ClassName] or ch:IsA("DataModelMesh")) then
			ch:Destroy()
		end
	end
	c.Anchored = true
	c.CanCollide = false
	c.CanQuery = false
	c.CanTouch = false
	return c :: BasePart
end

-- Echte Umgebung (Baeume, Haeuser, Schilder, Zaeune ...) in die Kamera holen.
-- Nur ruhende Teile; neue Teile in Haeppchen, damit es nicht ruckelt.
local function refreshScenery(s: Screen, center: Vector3, ignore: { Instance })
	sceneParams.FilterDescendantsInstances = ignore
	local gfx = (player:GetAttribute("GfxLevel") :: number?) or 1
	local found = Workspace:GetPartBoundsInRadius(center, if gfx >= 3 then SCENE_RANGE * 0.5 elseif gfx == 2 then SCENE_RANGE * 0.75 else SCENE_RANGE, sceneParams)
	local want: { [BasePart]: number } = {}
	local list: { BasePart } = {}
	for _, part in found do
		if part.Anchored and part.Transparency < 0.9 and part.Size.Magnitude < 260 and part.Size.Magnitude > 0.8 and not part:IsA("Terrain") then
			want[part] = (part.Position - center).Magnitude
			table.insert(list, part)
		end
	end
	table.sort(list, function(a, b)
		return want[a] < want[b]
	end)
	local kept = 0
	local made = 0
	local backlog = false
	local keep: { [BasePart]: boolean } = {}
	for _, part in list do
		if kept >= SCENE_MAX then
			break
		end
		if s.scene[part] then
			keep[part] = true
			kept += 1
		elseif made < SCENE_BATCH then
			local c = cloneScenePart(part)
			if c then
				c.CFrame = part.CFrame
				c.Parent = s.vf
				s.scene[part] = c
				keep[part] = true
				kept += 1
				made += 1
			end
		else
			backlog = true
		end
	end
	for part, c in s.scene do
		if not keep[part] or part.Parent == nil then
			c:Destroy()
			s.scene[part] = nil
		end
	end
	s.sceneBacklog = backlog
	s.sceneCenter = center
end

-- part = nil: Vollbild-Ansicht (Taste C) statt Monitor im Wohnmobil
local function makeScreen(part: BasePart?): Screen
	local gui: LayerCollector
	if part then
		local sg = Instance.new("SurfaceGui")
		sg.Name = "DoorCamGui"
		sg.Adornee = part
		sg.Face = Enum.NormalId.Front
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 150
		sg.LightInfluence = 0
		sg.Brightness = 1.6
		gui = sg
	else
		local sg = Instance.new("ScreenGui")
		sg.Name = "DoorCamFull"
		sg.DisplayOrder = 20
		sg.IgnoreGuiInset = true
		gui = sg
	end
	gui.ResetOnSpawn = false
	gui.Parent = player:WaitForChild("PlayerGui")

	local sky = Instance.new("Frame")
	sky.Name = "Sky"
	sky.BorderSizePixel = 0
	sky.Size = if part then UDim2.fromScale(1, 1) else UDim2.fromScale(1, 1)
	sky.BackgroundColor3 = Color3.new(1, 1, 1)
	sky.ZIndex = 0
	local skyGrad = Instance.new("UIGradient")
	skyGrad.Rotation = 90
	skyGrad.Parent = sky
	sky.Parent = gui

	local vf = Instance.new("ViewportFrame")
	if part then
		vf.Size = UDim2.fromScale(1, 1)
	else
		vf.Size = UDim2.fromScale(0.8, 0.8)
		vf.Position = UDim2.fromScale(0.5, 0.5)
		vf.AnchorPoint = Vector2.new(0.5, 0.5)
		local ratio = Instance.new("UIAspectRatioConstraint")
		ratio.AspectRatio = 16 / 9
		ratio.Parent = vf
	end
	vf.BackgroundTransparency = 1
	vf.ZIndex = 1
	vf.Ambient = Color3.new(1, 1, 1)
	vf.LightColor = Color3.fromRGB(180, 200, 180)
	vf.LightDirection = Vector3.new(-0.3, -1, -0.4)
	vf.ImageColor3 = Color3.fromRGB(228, 246, 232) -- leichter Nachtsicht-Stich
	vf.Parent = gui

	local cam = Instance.new("Camera")
	cam.FieldOfView = FOV
	cam.Parent = vf
	vf.CurrentCamera = cam

	local ground = Instance.new("Part")
	ground.Anchored = true
	ground.Size = Vector3.new(400, 1, 400)
	ground.Color = Color3.fromRGB(45, 52, 40)
	ground.Material = Enum.Material.Grass
	ground.Parent = vf
	local road = Instance.new("Part")
	road.Anchored = true
	road.Size = Vector3.new(28, 1, 400)
	road.Color = Color3.fromRGB(55, 55, 58)
	road.Material = Enum.Material.Asphalt
	road.Parent = vf

	-- Bildstoerungen: Zeilen, Rand, Glitch-Balken
	for i = 0, 59 do
		local line = Instance.new("Frame")
		line.BorderSizePixel = 0
		line.BackgroundColor3 = Color3.new(0, 0, 0)
		line.BackgroundTransparency = 0.955
		line.Size = UDim2.new(1, 0, 0, 1)
		line.Position = UDim2.fromScale(0, i / 60)
		line.ZIndex = 3
		line.Parent = vf
	end
	local vignette = Instance.new("UIStroke")
	vignette.Thickness = 6
	vignette.Color = Color3.new(0, 0, 0)
	vignette.Transparency = 0.3
	vignette.Parent = vf
	local glitch = Instance.new("Frame")
	glitch.BorderSizePixel = 0
	glitch.BackgroundColor3 = Color3.fromRGB(200, 230, 200)
	glitch.BackgroundTransparency = 0.7
	glitch.Size = UDim2.new(1, 0, 0.05, 0)
	glitch.Visible = false
	glitch.ZIndex = 4
	glitch.Parent = vf

	-- Signalausfall: Rauschen aus Kacheln (nur waehrend eines Ausfalls sichtbar)
	local noise: { Frame } = {}
	for y = 0, NOISE_H - 1 do
		for x = 0, NOISE_W - 1 do
			local f = Instance.new("Frame")
			f.BorderSizePixel = 0
			f.Size = UDim2.fromScale(1 / NOISE_W + 0.002, 1 / NOISE_H + 0.002)
			f.Position = UDim2.fromScale(x / NOISE_W, y / NOISE_H)
			f.Visible = false
			f.ZIndex = 6
			f.Parent = vf
			table.insert(noise, f)
		end
	end
	local flash = Instance.new("Frame")
	flash.BorderSizePixel = 0
	flash.BackgroundColor3 = Color3.fromRGB(235, 245, 235)
	flash.BackgroundTransparency = 0.55
	flash.Size = UDim2.fromScale(1, 1)
	flash.Visible = false
	flash.ZIndex = 7
	flash.Parent = vf

	label(vf, "CAM 1  TÜR", UDim2.fromScale(0.03, 0.03), Vector2.new(0, 0), Color3.fromRGB(220, 240, 220))
	local rec = label(vf, "● REC", UDim2.fromScale(0.97, 0.03), Vector2.new(1, 0), Color3.fromRGB(255, 60, 50))
	local clock = label(vf, "", UDim2.fromScale(0.03, 0.97), Vector2.new(0, 1), Color3.fromRGB(220, 240, 220))

	return {
		part = part,
		gui = gui,
		vf = vf,
		cam = cam,
		ground = ground,
		road = road,
		shown = {},
		glitch = glitch,
		rec = rec,
		clock = clock,
		sky = sky,
		scene = {},
		sceneAt = 0,
		sceneCenter = Vector3.zero,
		sceneBacklog = false,
		noise = noise,
		flash = flash,
		burstUntil = 0,
		freezeUntil = 0,
		flashUntil = 0,
	}
end

local function destroyScreen(s: Screen)
	s.gui:Destroy()
end

-- Doppel fuer eine Figur holen und mit der echten Figur verknuepfen
local function makeShown(source: Model): Shown?
	local template: Instance? = nil
	local id = source:GetAttribute("CamId")
	local doubles = ReplicatedStorage:FindFirstChild("CameraDoubles")
	if typeof(id) == "string" and doubles then
		template = doubles:FindFirstChild(id)
	end
	local clone: Model
	if template and template:IsA("Model") then
		clone = template:Clone()
	else
		-- Spieler und alles ohne Doppel: einfache Kopie (zeigt die Wahrheit)
		local was = source.Archivable
		source.Archivable = true
		local c = source:Clone()
		source.Archivable = was
		if not c then
			return nil
		end
		clone = c
		for _, d in clone:GetDescendants() do
			if d:IsA("LuaSourceContainer") or d:IsA("Sound") or d:IsA("JointInstance") or d:IsA("Constraint") then
				d:Destroy()
			elseif d:IsA("Humanoid") then
				d.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			end
		end
	end
	local links = {}
	-- Katalog-Zubehoer heisst immer "Handle": dort sucht die Kamera ueber das Attribut Key
	local byKey: { [string]: BasePart } = {}
	for _, d in source:GetDescendants() do
		local key = d:GetAttribute("Key")
		if d:IsA("BasePart") and typeof(key) == "string" then
			byKey[key] = d
		end
	end
	for _, d in clone:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			local followName = d:GetAttribute("Follow")
			local offset = d:GetAttribute("Offset")
			local key = d:GetAttribute("Key")
			local src: Instance? = nil
			if typeof(followName) == "string" then
				src = source:FindFirstChild(followName, true)
			elseif typeof(key) == "string" then
				src = byKey[key]
			else
				src = source:FindFirstChild(d.Name, true)
			end
			if src and src:IsA("BasePart") then
				local jitter = d:GetAttribute("Jitter")
				table.insert(links, {
					part = d,
					src = src,
					offset = if typeof(offset) == "CFrame" then offset else CFrame.identity,
					jitter = if typeof(jitter) == "number" then jitter else 0,
					twitch = d:GetAttribute("TwitchHead") == true,
				})
			else
				d:Destroy()
			end
		end
	end
	return { clone = clone, links = links, twitchUntil = 0, twitchCf = CFrame.identity }
end

-- Stoersignal und Kopfzucken nur auf dem Bildschirm (Merkmale "Jitter", "TwitchHead")
local function placeLinks(shown: Shown, now: number)
	if now > shown.twitchUntil and math.random() < 0.08 then
		shown.twitchUntil = now + 0.12 + math.random() * 0.15
		shown.twitchCf = CFrame.Angles(math.rad(math.random(-35, 35)), math.rad(math.random(-70, 70)), math.rad(math.random(-40, 40)))
	end
	local twitching = now < shown.twitchUntil
	local shake = math.random() < 0.35
	for _, link in shown.links do
		local cf = link.src.CFrame * link.offset
		if link.twitch and twitching then
			cf = cf * shown.twitchCf
		end
		if link.jitter > 0 and shake then
			local j = link.jitter
			cf = cf * CFrame.new((math.random() - 0.5) * j, (math.random() - 0.5) * j, (math.random() - 0.5) * j)
		end
		link.part.CFrame = cf
	end
end

local function subjects(camPos: Vector3): { Model }
	local list: { Model } = {}
	local function consider(m: Instance?)
		if m and m:IsA("Model") and m.Parent then
			local root = m:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") and (root.Position - camPos).Magnitude <= VIEW_RANGE then
				table.insert(list, m)
			end
		end
	end
	for _, m in CollectionService:GetTagged("CamSubject") do
		consider(m)
	end
	for _, p in Players:GetPlayers() do
		consider(p.Character)
	end
	return list
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function render(s: Screen, lens: BasePart, now: number)
	-- Bild friert kurz ein (Signal haengt)
	if now < s.freezeUntil then
		return
	end
	local camCf = lens.CFrame
	local night = nightFactor()
	-- Wartet jemand vor der Tuer: nah und von vorne zeigen, damit man vergleichen kann
	local target: BasePart? = nil
	local targetModel: Model? = nil
	local best = 40
	for _, m in CollectionService:GetTagged("CamSubject") do
		local r = m:FindFirstChild("HumanoidRootPart")
		local hum = m:FindFirstChildOfClass("Humanoid")
		if r and r:IsA("BasePart") and m:IsDescendantOf(Workspace) and not (hum and hum.SeatPart) then
			-- wer am Fenster steht, hat Vorrang
			local d = (r.Position - camCf.Position).Magnitude - (if m:GetAttribute("AtWindow") then 100 else 0)
			if d < best then
				best, target = d, r
				targetModel = m
			end
		end
	end
	if target and targetModel then
		-- Nah am Gesicht: kleiner Abstand, Blick auf Kopf und Brust (Arme bleiben sichtbar)
		local head = targetModel:FindFirstChild("Head")
		local top = if head and head:IsA("BasePart") then head.Position else target.Position + Vector3.new(0, 1.6, 0)
		local focus = top - Vector3.new(0, 0.9, 0)
		local dist = if targetModel:GetAttribute("AtWindow") then 3.8 else 5
		s.cam.CFrame = CFrame.lookAt(focus + target.CFrame.LookVector * dist + Vector3.new(0, 0.4, 0), focus)
		s.cam.FieldOfView = 42
	else
		s.cam.CFrame = camCf
		s.cam.FieldOfView = FOV
	end

	-- Boden unter der Kamera finden (Wohnmobil und Figuren ignorieren)
	local rv = lens:FindFirstAncestorOfClass("Model")
	local ignore: { Instance } = {}
	if rv then
		table.insert(ignore, rv)
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	rayParams.FilterDescendantsInstances = ignore
	-- Echte Umgebung nachladen (alle 2 s oder wenn noch Teile fehlen)
	if now - s.sceneAt > 2 or s.sceneBacklog then
		s.sceneAt = now
		local skip: { Instance } = {}
		for _, inst in ignore do
			table.insert(skip, inst)
		end
		for _, m in CollectionService:GetTagged("CamSubject") do
			table.insert(skip, m)
		end
		refreshScenery(s, camCf.Position, skip)
	end

	-- Himmel und Licht nach Tageszeit
	local top = Color3.fromRGB(95, 140, 190):Lerp(Color3.fromRGB(6, 10, 22), night)
	local bottom = Color3.fromRGB(200, 215, 225):Lerp(Color3.fromRGB(30, 40, 58), night)
	local grad = s.sky:FindFirstChildOfClass("UIGradient")
	if grad then
		grad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, top),
			ColorSequenceKeypoint.new(0.55, bottom:Lerp(top, 0.25)),
			ColorSequenceKeypoint.new(1, bottom),
		})
	end
	s.vf.Ambient = Color3.fromRGB(150, 150, 150):Lerp(Color3.fromRGB(78, 90, 100), night)
	s.vf.LightColor = Color3.fromRGB(255, 248, 232):Lerp(Color3.fromRGB(170, 195, 185), night)

	local region = Region.current()
	if region then
		s.ground.Color = region.groundColor:Lerp(Color3.new(0, 0, 0), 0.35 * night)
	end
	local hit = Workspace:Raycast(camCf.Position, Vector3.new(0, -40, 0), rayParams)
	local groundY = if hit then hit.Position.Y else camCf.Position.Y - 12
	s.ground.CFrame = CFrame.new(camCf.Position.X, groundY - 0.55, camCf.Position.Z)
	s.road.CFrame = CFrame.new(0, groundY - 0.45, camCf.Position.Z)

	-- Figuren abgleichen
	local seen: { [Model]: boolean } = {}
	for _, m in subjects(camCf.Position) do
		seen[m] = true
		local shown = s.shown[m]
		if not shown then
			local made = makeShown(m)
			if made then
				made.clone.Parent = s.vf
				s.shown[m] = made
				shown = made
			end
		end
		if shown then
			placeLinks(shown, now)
		end
	end
	for m, shown in s.shown do
		if not seen[m] then
			shown.clone:Destroy()
			s.shown[m] = nil
		end
	end

	-- Stoerungen und Anzeige
	s.rec.Visible = math.floor(now * 1.5) % 2 == 0
	local h = Lighting.ClockTime
	s.clock.Text = string.format("%02d:%02d:%02d", math.floor(h), math.floor(h % 1 * 60), math.floor(h * 3600 % 60))
	if math.random() < 0.06 then
		s.glitch.Visible = true
		s.glitch.Position = UDim2.fromScale(0, math.random())
		s.glitch.Size = UDim2.new(1, 0, math.random() * 0.12 + 0.02, 0)
	else
		s.glitch.Visible = false
	end

	-- Mehr Grusel: Signalausfall mit Rauschen, Einfrieren, heller Blitz, Ruckeln.
	-- Nachts oefter. Kommt zufaellig, verraet also nichts ueber die Person.
	local chance = 0.004 + 0.007 * night
	if now > s.burstUntil and math.random() < chance then
		s.burstUntil = now + 0.1 + math.random() * 0.22
	end
	if now > s.freezeUntil and math.random() < 0.0025 + 0.003 * night then
		s.freezeUntil = now + 0.15 + math.random() * 0.35
	end
	if now > s.flashUntil and math.random() < 0.0012 + 0.002 * night then
		s.flashUntil = now + 0.05
	end
	s.flash.Visible = now < s.flashUntil
	local bursting = now < s.burstUntil
	for _, f in s.noise do
		f.Visible = bursting
		if bursting then
			local g = math.random()
			f.BackgroundColor3 = Color3.new(g * 0.8, g, g * 0.85)
			f.BackgroundTransparency = 0.15 + math.random() * 0.5
		end
	end
	if bursting then
		s.cam.CFrame = s.cam.CFrame * CFrame.Angles(math.rad(math.random(-3, 3)), math.rad(math.random(-4, 4)), math.rad(math.random(-2, 2)))
	end
end

local function myPosition(): Vector3?
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root.Position
	end
	return nil
end

local function update()
	local now = os.clock()
	local gfxLevel = (player:GetAttribute("GfxLevel") :: number?) or 1
	if now - lastRender < (1 / FPS) * (if gfxLevel >= 3 then 2 elseif gfxLevel == 2 then 1.5 else 1) then
		return
	end
	lastRender = now

	-- Monitore abgleichen (Wohnmobil wird jede Runde neu gebaut)
	local present: { [BasePart]: boolean } = {}
	for _, inst in CollectionService:GetTagged("DoorCamScreen") do
		if inst:IsA("BasePart") and inst:IsDescendantOf(Workspace) then
			present[inst] = true
			if not screens[inst] then
				screens[inst] = makeScreen(inst)
			end
		end
	end
	for part, s in screens do
		if not present[part] then
			destroyScreen(s)
			screens[part] = nil
		end
	end

	local lens: BasePart? = nil
	for _, inst in CollectionService:GetTagged("DoorCamLens") do
		if inst:IsA("BasePart") and inst:IsDescendantOf(Workspace) then
			lens = inst
			break
		end
	end
	local me = myPosition()
	local anyNear = false
	for part, s in screens do
		local near = me ~= nil and lens ~= nil and (part.Position - (me :: Vector3)).Magnitude <= WATCH_RANGE
		anyNear = anyNear or near
		s.gui.Enabled = near and not fullOn
		if near and lens and not fullOn then
			-- Nur zeichnen, wenn der Monitor ungefaehr im Blickfeld liegt (grosszuegig, ca. 75 Grad)
			local cam = Workspace.CurrentCamera
			local seen = true
			if cam then
				local to = part.Position - cam.CFrame.Position
				seen = to.Magnitude < 4 or to.Unit:Dot(cam.CFrame.LookVector) > 0.25
			end
			if seen then
				render(s, lens, now)
			end
		end
	end

	-- Vollbild nur in Reichweite eines Monitors (also im Wohnmobil)
	if fullOn and not anyNear then
		fullOn = false
	end
	if fullOn and lens then
		if not full then
			full = makeScreen(nil)
		end
		local f = full :: Screen
		f.gui.Enabled = true
		render(f, lens, now)
	elseif full then
		full.gui.Enabled = false
	end
end

function DoorCam.start()
	ContextActionService:BindAction("DoorCamFull", function(_, inputState)
		if inputState == Enum.UserInputState.Begin then
			fullOn = not fullOn
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.C, Enum.KeyCode.DPadDown)
	RunService.RenderStepped:Connect(update)
end

return DoorCam
