--!strict
-- Baut die Test-Welt als "Greybox" aus einfachen Teilen:
-- Startplatz, eine Landstrasse nach Norden, ein Passagier-Haltepunkt am
-- Strassenrand, ein Rastplatz mit Tankstelle und eine Strassensperre.
--
-- Spaeter koennen diese Teile durch in Studio gebaute Modelle ersetzt werden.
-- Die Spiel-Logik nutzt nur die Marker im Ordner workspace.World.Markers.
--
-- Koordinaten: Die Strasse verlaeuft entlang -Z ("Norden"). Rechte Spur bei X = +7.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local AssetLook = require(ReplicatedStorage.Shared.AssetLook)

local World = {}

World.ROAD_START_Z = 80
World.ROAD_END_Z = -1900
World.ROAD_WIDTH = 28
World.REST_STOP_Z = -1200
World.PASSENGER_SPOT_Z = -500

local root: Folder
local markers: Folder
World.gasPumpPrompt = nil :: ProximityPrompt?

local function part(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		(p :: any)[k] = v
	end
	return p
end

local function marker(name: string, cf: CFrame)
	local m = part({
		Name = name,
		Size = Vector3.new(2, 2, 2),
		CFrame = cf,
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		Parent = markers,
	})
	return m
end

local function sign(parent: Instance, cf: CFrame, text: string)
	local board = part({
		Name = "Sign",
		Size = Vector3.new(10, 4, 0.4),
		CFrame = cf,
		Color = Color3.fromRGB(70, 60, 45),
		Material = Enum.Material.Wood,
		Parent = parent,
	})
	part({
		Name = "SignPost",
		Size = Vector3.new(0.6, 6, 0.6),
		CFrame = cf * CFrame.new(0, -4, 0),
		Color = Color3.fromRGB(60, 50, 40),
		Material = Enum.Material.Wood,
		Parent = parent,
	})
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		gui.Parent = board
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.TextScaled = true
		label.Font = Enum.Font.SpecialElite
		label.TextColor3 = Color3.fromRGB(230, 220, 200)
		label.Text = text
		label.Parent = gui
	end
end

local function lamp(parent: Instance, pos: Vector3, color: Color3)
	part({
		Name = "LampPost",
		Size = Vector3.new(0.6, 14, 0.6),
		Position = pos + Vector3.new(0, 7, 0),
		Color = Color3.fromRGB(40, 40, 40),
		Material = Enum.Material.Metal,
		Parent = parent,
	})
	local head = part({
		Name = "LampHead",
		Size = Vector3.new(1.6, 0.6, 1.6),
		Position = pos + Vector3.new(0, 14.2, 0),
		Color = color,
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = parent,
	})
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 40
	light.Brightness = 1.6
	light.Shadows = true
	light.Parent = head
end

local function tree(parent: Instance, pos: Vector3, rng: Random)
	local height = rng:NextNumber(18, 34)
	local trunk = part({
		Name = "Trunk",
		Size = Vector3.new(1.8, height, 1.8),
		Position = pos + Vector3.new(0, height / 2, 0),
		Color = Color3.fromRGB(55, 40, 30),
		Material = Enum.Material.Wood,
		Parent = parent,
	})
	trunk.CastShadow = true
	local crown = part({
		Name = "Crown",
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * rng:NextNumber(9, 15),
		Position = pos + Vector3.new(0, height, 0),
		Color = Color3.fromRGB(25, rng:NextInteger(45, 60), 30),
		Material = Enum.Material.Grass,
		CanCollide = false,
		Parent = parent,
	})
	crown.CastShadow = true
end

-- Blender-Baeume ---------------------------------------------------------------
-- Liegen in ServerStorage.Assets.Trees Modelle (Import aus assets/Trees/*.fbx),
-- werden sie statt der Greybox-Baeume benutzt. Haeufigkeit nach Baumart.
local TREE_WEIGHTS = { Spruce = 4, Pine = 3, Birch = 2, Oak = 2, Dead = 1 }

type TreeTemplate = { model: Model, weight: number, bottom: Vector3 }

local function loadTreeTemplates(): { TreeTemplate }
	local list: { TreeTemplate } = {}
	local assets = ServerStorage:FindFirstChild("Assets")
	local folder = assets and assets:FindFirstChild("Trees")
	if not folder then
		return list
	end
	for _, m in folder:GetChildren() do
		if not m:IsA("Model") then
			continue
		end
		local template = m:Clone()
		for _, d in template:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				AssetLook.apply(d)
				local isLeaves = string.sub(d.Name, 1, 6) == "Leaves"
				d.CanCollide = not isLeaves
				d.CanQuery = not isLeaves
				d.CanTouch = false
				d.CastShadow = true
			end
		end
		-- Falls der Import einen anderen Massstab hatte: auf sinnvolle Hoehe bringen
		local _, size = template:GetBoundingBox()
		if size.Y < 3 or size.Y > 200 then
			template:ScaleTo(template:GetScale() * 28 / size.Y)
		end
		local cf, size2 = template:GetBoundingBox()
		local weight = 1
		for prefix, w in TREE_WEIGHTS do
			if string.sub(m.Name, 1, #prefix) == prefix then
				weight = w
			end
		end
		table.insert(list, {
			model = template,
			weight = weight,
			bottom = cf.Position - Vector3.new(0, size2.Y / 2, 0),
		})
	end
	return list
end

local function importedTree(parent: Instance, templates: { TreeTemplate }, pos: Vector3, rng: Random)
	local total = 0
	for _, t in templates do
		total += t.weight
	end
	local roll = rng:NextNumber() * total
	local chosen = templates[1]
	for _, t in templates do
		roll -= t.weight
		if roll <= 0 then
			chosen = t
			break
		end
	end
	local tree = chosen.model:Clone()
	local scale = rng:NextNumber(0.8, 1.2)
	-- Fusspunkt auf den Boden, zufaellig drehen und skalieren
	local pivot = tree:GetPivot()
	local bottomOffset = pivot:PointToObjectSpace(chosen.bottom)
	tree:ScaleTo(tree:GetScale() * scale)
	local placed = CFrame.new(pos) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
	tree:PivotTo(placed * pivot.Rotation * CFrame.new(-bottomOffset * scale))
	tree.Parent = parent
end

local function buildGroundAndRoad()
	local roadLength = World.ROAD_START_Z - World.ROAD_END_Z
	local roadCenterZ = (World.ROAD_START_Z + World.ROAD_END_Z) / 2

	-- Boden (max. Teilgroesse in Roblox: 2048 Studs)
	part({
		Name = "Ground",
		Size = Vector3.new(900, 4, 2048),
		Position = Vector3.new(0, -2, roadCenterZ),
		Color = Color3.fromRGB(45, 55, 35),
		Material = Enum.Material.Grass,
		Parent = root,
	})

	-- Strasse: ein einziges langes Teil, damit es keine Kanten zwischen Stuecken gibt.
	part({
		Name = "Road",
		Size = Vector3.new(World.ROAD_WIDTH, 0.4, roadLength),
		Position = Vector3.new(0, 0.2, roadCenterZ),
		Color = Color3.fromRGB(45, 45, 48),
		Material = Enum.Material.Asphalt,
		Parent = root,
	})

	-- Mittelstreifen (nur Optik, ohne Kollision)
	local z = World.ROAD_START_Z - 10
	while z > World.ROAD_END_Z + 10 do
		part({
			Name = "LaneMark",
			Size = Vector3.new(0.5, 0.05, 8),
			Position = Vector3.new(0, 0.42, z),
			Color = Color3.fromRGB(200, 190, 150),
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			CanQuery = false,
			Parent = root,
		})
		z -= 24
	end

	-- Wald links und rechts, gleiche Verteilung in jeder Runde (fester Seed)
	local forest = Instance.new("Folder")
	forest.Name = "Forest"
	forest.Parent = root
	local rng = Random.new(4711)
	local templates = loadTreeTemplates()
	for _ = 1, 320 do
		local side = if rng:NextNumber() < 0.5 then -1 else 1
		local x = side * rng:NextNumber(30, 300)
		local tz = rng:NextNumber(World.ROAD_END_Z, World.ROAD_START_Z + 100)
		-- Rastplatz und Haltepunkt freilassen
		local nearRestStop = math.abs(tz - World.REST_STOP_Z) < 90 and x > 0 and x < 140
		local nearSpot = math.abs(tz - World.PASSENGER_SPOT_Z) < 30 and x > 0 and x < 50
		local nearStart = tz > -40 and math.abs(x) < 80
		if not (nearRestStop or nearSpot or nearStart) then
			if #templates > 0 then
				importedTree(forest, templates, Vector3.new(x, 0, tz), rng)
			else
				tree(forest, Vector3.new(x, 0, tz), rng)
			end
		end
	end
end

local function buildStartArea()
	local area = Instance.new("Folder")
	area.Name = "StartArea"
	area.Parent = root

	part({
		Name = "Gravel",
		Size = Vector3.new(50, 0.4, 60),
		Position = Vector3.new(-30, 0.2, 20),
		Color = Color3.fromRGB(90, 85, 75),
		Material = Enum.Material.Pebble,
		Parent = area,
	})

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "PlayerSpawn"
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Size = Vector3.new(12, 0.6, 12)
	spawn.Position = Vector3.new(-22, 0.7, 10)
	spawn.Color = Color3.fromRGB(80, 75, 65)
	spawn.Material = Enum.Material.Concrete
	spawn.Parent = area

	lamp(area, Vector3.new(-14, 0.4, 30), Color3.fromRGB(255, 200, 140))
	sign(area, CFrame.new(-40, 8, -5) * CFrame.Angles(0, math.rad(90), 0), "Nordstrasse  >  Rastplatz 1200 m")

	-- Wohnmobil-Startpunkt: rechte Spur, Blick nach -Z
	marker("RVSpawn", CFrame.new(7, 0.4, 10))
end

local function buildPassengerSpot()
	local spot = Instance.new("Folder")
	spot.Name = "PassengerSpot"
	spot.Parent = root

	-- Kaputte Bushaltestelle am rechten Strassenrand (Tuerseite des Wohnmobils)
	part({
		Name = "BusStopRoof",
		Size = Vector3.new(4, 0.4, 10),
		Position = Vector3.new(21, 8, World.PASSENGER_SPOT_Z),
		Color = Color3.fromRGB(60, 65, 70),
		Material = Enum.Material.CorrodedMetal,
		Parent = spot,
	})
	for _, dz in { -4.5, 4.5 } do
		part({
			Name = "BusStopPole",
			Size = Vector3.new(0.4, 8, 0.4),
			Position = Vector3.new(22.5, 4, World.PASSENGER_SPOT_Z + dz),
			Color = Color3.fromRGB(60, 65, 70),
			Material = Enum.Material.CorrodedMetal,
			Parent = spot,
		})
	end
	lamp(spot, Vector3.new(24, 0, World.PASSENGER_SPOT_Z - 8), Color3.fromRGB(200, 220, 255))

	marker("PassengerSpot1", CFrame.new(18, 3, World.PASSENGER_SPOT_Z) * CFrame.Angles(0, math.rad(90), 0))
end

local function buildRestStop()
	local stop = Instance.new("Folder")
	stop.Name = "RestStop"
	stop.Parent = root
	local z0 = World.REST_STOP_Z

	-- Parkplatz rechts neben der Strasse
	part({
		Name = "Lot",
		Size = Vector3.new(90, 0.4, 120),
		Position = Vector3.new(14 + 45, 0.2, z0),
		Color = Color3.fromRGB(55, 55, 58),
		Material = Enum.Material.Asphalt,
		Parent = stop,
	})

	-- Tankstellen-Dach
	part({
		Name = "Canopy",
		Size = Vector3.new(30, 1, 40),
		Position = Vector3.new(40, 16, z0),
		Color = Color3.fromRGB(150, 30, 30),
		Material = Enum.Material.Metal,
		Parent = stop,
	})
	for _, off in { Vector3.new(-12, 0, -17), Vector3.new(12, 0, -17), Vector3.new(-12, 0, 17), Vector3.new(12, 0, 17) } do
		part({
			Name = "CanopyPillar",
			Size = Vector3.new(1, 16, 1),
			Position = Vector3.new(40, 8, z0) + off,
			Color = Color3.fromRGB(200, 200, 200),
			Material = Enum.Material.Metal,
			Parent = stop,
		})
	end
	local canopyLight = Instance.new("SurfaceLight")
	canopyLight.Face = Enum.NormalId.Bottom
	canopyLight.Range = 22
	canopyLight.Brightness = 1.2
	canopyLight.Color = Color3.fromRGB(255, 240, 210)
	canopyLight.Parent = stop:FindFirstChild("Canopy")

	-- Zapfsaeule mit Tank-Prompt
	local pump = part({
		Name = "GasPump",
		Size = Vector3.new(3, 6, 2),
		Position = Vector3.new(34, 3.4, z0),
		Color = Color3.fromRGB(180, 170, 150),
		Material = Enum.Material.Metal,
		Parent = stop,
	})
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Tanken"
	prompt.ObjectText = "Zapfsaeule"
	prompt.HoldDuration = 1
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = pump
	World.gasPumpPrompt = prompt

	-- Kleiner Laden (geschlossen, nur Kulisse)
	part({
		Name = "Shop",
		Size = Vector3.new(30, 14, 26),
		Position = Vector3.new(85, 7.4, z0 + 20),
		Color = Color3.fromRGB(120, 110, 95),
		Material = Enum.Material.Brick,
		Parent = stop,
	})
	part({
		Name = "ShopWindow",
		Size = Vector3.new(0.2, 6, 14),
		Position = Vector3.new(69.9, 6, z0 + 20),
		Color = Color3.fromRGB(30, 35, 40),
		Material = Enum.Material.Glass,
		Transparency = 0.3,
		Parent = stop,
	})
	sign(stop, CFrame.new(70, 17, z0 + 20) * CFrame.Angles(0, math.rad(-90), 0), "TANKSTELLE  -  24h")

	lamp(stop, Vector3.new(18, 0.4, z0 - 50), Color3.fromRGB(255, 190, 120))
	lamp(stop, Vector3.new(18, 0.4, z0 + 50), Color3.fromRGB(255, 190, 120))

	marker("RestStopCenter", CFrame.new(40, 2, z0))
end

local function buildRoadBlock()
	local block = Instance.new("Folder")
	block.Name = "RoadBlock"
	block.Parent = root
	local z = World.ROAD_END_Z + 6
	part({
		Name = "Barrier",
		Size = Vector3.new(World.ROAD_WIDTH + 10, 4, 2),
		Position = Vector3.new(0, 2.4, z),
		Color = Color3.fromRGB(200, 60, 40),
		Material = Enum.Material.Concrete,
		Parent = block,
	})
	sign(block, CFrame.new(0, 9, z + 1.5), "STRASSE GESPERRT")
end

function World.init()
	root = Instance.new("Folder")
	root.Name = "World"
	markers = Instance.new("Folder")
	markers.Name = "Markers"
	markers.Parent = root

	buildGroundAndRoad()
	buildStartArea()
	buildPassengerSpot()
	buildRestStop()
	buildRoadBlock()

	root.Parent = Workspace
end

function World.getMarker(name: string): BasePart
	local m = markers:FindFirstChild(name)
	assert(m and m:IsA("BasePart"), "Marker fehlt: " .. name)
	return m
end

return World
