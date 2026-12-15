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

local DoorCam = {}

local player = Players.LocalPlayer
local VIEW_RANGE = 80 -- Studs um die Kamera, in denen Figuren gezeigt werden
local WATCH_RANGE = 30 -- so nah muss der Spieler an einem Monitor sein
local FPS = 20
local FOV = 72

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

-- part = nil: Vollbild-Ansicht (Taste C) statt Monitor im Wohnmobil
local function makeScreen(part: BasePart?): Screen
	local gui: LayerCollector
	if part then
		local sg = Instance.new("SurfaceGui")
		sg.Name = "DoorCamGui"
		sg.Adornee = part
		sg.Face = Enum.NormalId.Front
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 110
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
	vf.BackgroundColor3 = Color3.fromRGB(10, 14, 11)
	vf.Ambient = Color3.new(1, 1, 1)
	vf.LightColor = Color3.fromRGB(180, 200, 180)
	vf.LightDirection = Vector3.new(-0.3, -1, -0.4)
	vf.ImageColor3 = Color3.fromRGB(235, 250, 235) -- gruenstichig wie Nachtsicht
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
	for i = 0, 29 do
		local line = Instance.new("Frame")
		line.BorderSizePixel = 0
		line.BackgroundColor3 = Color3.new(0, 0, 0)
		line.BackgroundTransparency = 0.94
		line.Size = UDim2.new(1, 0, 0, 2)
		line.Position = UDim2.fromScale(0, i / 30)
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

	label(vf, "CAM 1  TUER", UDim2.fromScale(0.03, 0.03), Vector2.new(0, 0), Color3.fromRGB(220, 240, 220))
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
	local camCf = lens.CFrame
	-- Wartet jemand vor der Tuer: nah und von vorne zeigen, damit man vergleichen kann
	local target: BasePart? = nil
	local best = 40
	for _, m in CollectionService:GetTagged("CamSubject") do
		local r = m:FindFirstChild("HumanoidRootPart")
		local hum = m:FindFirstChildOfClass("Humanoid")
		if r and r:IsA("BasePart") and m:IsDescendantOf(Workspace) and not (hum and hum.SeatPart) then
			-- wer am Fenster steht, hat Vorrang
			local d = (r.Position - camCf.Position).Magnitude - (if m:GetAttribute("AtWindow") then 100 else 0)
			if d < best then
				best, target = d, r
			end
		end
	end
	if target then
		s.cam.CFrame = CFrame.lookAt(target.Position + target.CFrame.LookVector * 7 + Vector3.new(0, 0.8, 0), target.Position)
		s.cam.FieldOfView = 50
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
	if now - lastRender < 1 / FPS then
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
			render(s, lens, now)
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
