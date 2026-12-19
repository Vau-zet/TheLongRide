--!strict
-- Baut die Welt: Startplatz, eine 18 km lange Landstrasse nach Norden durch
-- acht Regionen (siehe Shared/Regions.luau), Passagier-Haltepunkte,
-- drei Tankstellen, zwei Werkstaetten (verlassene im Norden), ein See, ein Geisterdorf, ein Zeltplatz, ein
-- Hochsitz, eine Stromleitung und eine Strassensperre am Ende.
--
-- Spaeter koennen diese Teile durch in Studio gebaute Modelle ersetzt werden.
-- Die Spiel-Logik nutzt nur die Marker im Ordner workspace.World.Markers.
--
-- Koordinaten: Die Strasse verlaeuft entlang -Z ("Norden"). Rechte Spur bei X = +7.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")

local AssetLook = require(ReplicatedStorage.Shared.AssetLook)
local Regions = require(ReplicatedStorage.Shared.Regions)
local RoadShape = require(script.Parent.RoadShape)

local World = {}

World.ROAD_START_Z = 80
World.ROAD_END_Z = Regions.ENDLESS_START -- danach endlos (Chunks)
World.ROAD_WIDTH = 38 -- vorher 28
-- Strecke ist doppelt so lang (17800 Studs). Orte stehen weit auseinander und nie zwei
-- gleiche Arten hintereinander; zwischen den Bushaltestellen liegt freie Landschaft
-- mit hoechstens einem Ort (Tankstelle, Werkstatt, Camp, Hochsitz, Fluss ...).
-- Reichweite: 80 L Tank / Config.Vehicle.FuelPerStud (0.003) = ca. 26000 Studs; groesste Luecke 8100 (tools/check_layout.py).
World.REST_STOPS = { -3500, -9300, -17400 } -- ab SHABBY_Z heruntergekommen
World.WORKSHOPS = { -7200, -14100 } -- ab ABANDONED_Z verlassen
World.SHABBY_Z = -7400
World.ABANDONED_Z = -8000
World.FILLERS = { -- Hoefe, Teiche und Landmarken (Seite: -1 links, 1 rechts)
	{ z = -1700, kind = "Pond", side = -1 },
	{ z = -2200, kind = "Farm", side = 1 },
	{ z = -3950, kind = "Landmark", side = 1 },
	{ z = -6300, kind = "Landmark", side = 1 },
	{ z = -6700, kind = "Farm", side = -1 },
	{ z = -7800, kind = "Pond", side = 1 },
	{ z = -10200, kind = "Pond", side = -1 },
	{ z = -11300, kind = "Landmark", side = 1 },
	{ z = -14700, kind = "Farm", side = 1 },
	{ z = -14500, kind = "Pond", side = -1 },
} :: { { z: number, kind: string, side: number } }
World.CAMP_Z = -5400
World.HUNTING_STAND_Z = -10700

-- Haltepunkte am rechten Strassenrand: Bushaltestelle, Panne, Autowrack
local PASSENGER_SPOTS = {
	{ z = -1100, kind = "BusStop" },
	{ z = -4700, kind = "BusStop" },
	{ z = -8600, kind = "BusStop" },
	{ z = -12000, kind = "BusStop" },
	{ z = -15300, kind = "BusStop" },
}
World.RIVERS = { -2700, -5800, -9900, -12500, -15700 } -- Fluesse quer unter der Strasse (Bruecken)
World.RIVER_GAP = 30 -- Breite der Rinne inkl. Boeschungen
World.BOUNDARY_X = 170 -- unsichtbare Grenze links/rechts der Strasse
World.LAKE_Z = -13200 -- See links der Strasse mit Steg
World.TOWN_Z = -16600 -- Geisterdorf Alt-Hollen

-- Streckenverlauf (Kurven/Huegel, siehe RoadShape): Orte bleiben auf geraden, flachen Plateaus
do
	local keys: { { number } } = {}
	for _, z in World.REST_STOPS do
		table.insert(keys, { z, 100 })
	end
	for _, z in World.WORKSHOPS do
		table.insert(keys, { z, 65 })
	end
	for _, z in { World.CAMP_Z } do
		table.insert(keys, { z, 60 })
	end
	table.insert(keys, { World.HUNTING_STAND_Z, 50 })
	for _, rz in World.RIVERS do
		table.insert(keys, { rz, 55 })
	end
	table.insert(keys, { World.LAKE_Z, 340 })
	table.insert(keys, { World.TOWN_Z, 270 })
	for _, sp in PASSENGER_SPOTS do
		table.insert(keys, { sp.z, 65 })
	end
	RoadShape.configure(keys)
end

local root: Folder
local markers: Folder
World.passengerMarkers = {} :: { BasePart }

-- Bereich, den die Bau-Funktionen gerade fuellen (feste Welt oder ein Chunk)
local span = {
	top = World.ROAD_START_Z,
	bot = World.ROAD_END_Z,
	regions = Regions.LIST :: { Regions.Region },
	rivers = World.RIVERS :: { number },
	signFirst = false,
}
World.gasPumpPrompts = {} :: { ProximityPrompt }
World.canisterPrompts = {} :: { ProximityPrompt } -- Reservekanister kaufen (Vehicle)
World.phonePrompts = {} :: { ProximityPrompt } -- Telefonzelle (Npcs)
World.supplyPrompts = {} :: { ProximityPrompt } -- Vorraete kaufen (Needs)
World.repairPrompts = {} :: { ProximityPrompt } -- Motor reparieren (Vehicle)
World.tirePrompts = {} :: { ProximityPrompt } -- Ersatzreifen kaufen (Vehicle)

-- Leute an festen Orten (werden von Systems/Npcs erzeugt)
export type NpcSpot = {
	role: string,
	name: string,
	cf: CFrame, -- Stand-Position (HumanoidRootPart), Blick zur Strasse
	lines: { string },
	pale: boolean?,
	hats: { string }?,
	tell: string?, -- Aussehen auf der Tuerkamera (nil = wie im Fenster)
	vanish: boolean?, -- verschwindet, wenn man nah herankommt
}
World.npcSpots = {} :: { NpcSpot }

-- Bereiche ohne Baeume: { z-Mitte, halbe Laenge, xMin, xMax }
local clearZones: { { number } } = {}
local function keepClear(z: number, halfLength: number, xMin: number, xMax: number)
	table.insert(clearZones, { z, halfLength, xMin, xMax })
end
local function isClear(x: number, z: number): boolean
	for _, c in clearZones do
		if math.abs(z - c[1]) < c[2] and x > c[3] and x < c[4] then
			return false
		end
	end
	return true
end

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

-- Orte sind fuer 28 Studs Fahrbahn gebaut (feste x-Werte). Bei breiterer Strasse alles ausserhalb der
-- Fahrspur um die Mehrbreite nach aussen schieben; Teile mit Strassenabstand (Platz) bleiben stehen.
local PLACE_KEEP = { Lot = true }
local function outwardShift(inst: Instance, d: number)
	local function move(p: BasePart)
		if PLACE_KEEP[p.Name] then
			return
		end
		local x = p.Position.X
		if math.abs(x) > 5 then
			p.CFrame = p.CFrame + Vector3.new(math.sign(x) * d, 0, 0)
		end
	end
	if inst:IsA("BasePart") then
		move(inst)
	end
	for _, p in inst:GetDescendants() do
		if p:IsA("BasePart") then
			move(p)
		end
	end
end
local function outward(build: (...any) -> (), ...: any)
	local d = (World.ROAD_WIDTH - 28) / 2
	local seen: { [Instance]: boolean } = {}
	for _, c in root:GetChildren() do
		seen[c] = true
	end
	for _, c in markers:GetChildren() do
		seen[c] = true
	end
	local spotsBefore = #World.npcSpots
	build(...)
	if d <= 0 then
		return
	end
	for _, c in root:GetChildren() do
		if not seen[c] and c ~= markers then
			outwardShift(c, d)
		end
	end
	for _, c in markers:GetChildren() do
		if not seen[c] then
			outwardShift(c, d)
		end
	end
	for i = spotsBefore + 1, #World.npcSpots do
		local spot = World.npcSpots[i]
		local x = spot.cf.X
		if math.abs(x) > 5 then
			spot.cf = spot.cf + Vector3.new(math.sign(x) * d, 0, 0)
		end
	end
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

-- Vegetation ------------------------------------------------------------------
-- Liegen in ServerStorage.Assets.Trees Modelle (Import aus assets/Trees/*.fbx),
-- werden sie benutzt. Sonst einfache Ersatzformen. Die Art ist der Modellname
-- bis zum Unterstrich ("Fir_B" -> "Fir"); welche Art wie oft vorkommt, steht
-- je Region in Shared/Regions.luau.

type Template = { model: Model, bottom: Vector3, kind: string? }
local templates: { [string]: { Template } } = {}

-- Teile ohne Kollision (Laub, Kleinkram)
local NO_COLLIDE = { "Leaves", "Ember", "Berry", "Moss", "Grass", "Fern", "Flower", "Wheat", "Corn" }

local function loadTemplates()
	local assets = ServerStorage:FindFirstChild("Assets")
	local folder = assets and assets:FindFirstChild("Trees")
	if not folder then
		return
	end
	local found = 0
	for _, m in folder:GetChildren() do
		if not m:IsA("Model") then
			continue
		end
		local template = m:Clone()
		for _, d in template:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				AssetLook.apply(d)
				local solid = true
				for _, prefix in NO_COLLIDE do
					if string.sub(d.Name, 1, #prefix) == prefix then
						solid = false
					end
				end
				d.CanCollide = solid
				d.CanQuery = solid
				d.CanTouch = false
				d.CastShadow = d.Size.Magnitude > 2 and not (string.sub(d.Name, 1, 5) == "Grass" or string.sub(d.Name, 1, 4) == "Fern" or string.sub(d.Name, 1, 6) == "Flower")
			end
		end
		-- Falls der Import einen ganz anderen Massstab hatte (z. B. Faktor 100)
		local _, size = template:GetBoundingBox()
		if size.Y < 0.5 or size.Y > 300 then
			template:ScaleTo(template:GetScale() * 28 / size.Y)
		end
		local cf, size2 = template:GetBoundingBox()
		local kind = string.match(m.Name, "^([^_]+)") or m.Name
		templates[kind] = templates[kind] or {}
		table.insert(templates[kind], {
			model = template,
			bottom = cf.Position - Vector3.new(0, size2.Y / 2, 0),
			kind = kind,
		})
		found += 1
	end
	print(string.format("[World] %d Blender-Modelle für Bäume/Felsen geladen", found))
end

-- Fahrzeuge und Kulisse aus Blender (ServerStorage.Assets.Props) --------------------
local props: { [string]: Model } = {}

local function loadProps()
	local assets = ServerStorage:FindFirstChild("Assets")
	local folder = assets and assets:FindFirstChild("Props")
	if not folder then
		return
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
				d.CanTouch = false
				local small = string.sub(d.Name, 1, 6) == "Light_" or string.sub(d.Name, 1, 5) == "Ember"
				d.CanCollide = not small
				d.CanQuery = not small
			end
		end
		props[m.Name] = template
	end
	print(string.format("[World] Blender-Kulisse geladen: %d Modelle", #folder:GetChildren()))
end

-- Stellt ein Blender-Modell mit der Unterseite auf cf. nil, wenn es nicht importiert ist.
local function placeProp(name: string, parent: Instance, cf: CFrame): Model?
	local t = props[name]
	if not t then
		return nil
	end
	local obj = t:Clone()
	local pivot = obj:GetPivot()
	local box, size = obj:GetBoundingBox()
	local bottom = pivot:PointToObjectSpace(box.Position - Vector3.new(0, size.Y / 2, 0))
	obj:PivotTo(cf * pivot.Rotation * CFrame.new(-bottom))
	obj.Parent = parent
	return obj
end

World.placeProp = placeProp

local function partsWithPrefix(m: Model, prefix: string): { BasePart }
	local out = {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and string.sub(d.Name, 1, #prefix) == prefix then
			table.insert(out, d)
		end
	end
	return out
end

local SMALL_KINDS_PLACE = { Rock = true, Log = true, Corn = true, Wheat = true, Bones = true, Scarecrow = true }
local function placeTemplate(parent: Instance, t: Template, pos: Vector3, rng: Random, scale: number)
	local obj = t.model:Clone()
	local pivot = obj:GetPivot()
	local bottomOffset = pivot:PointToObjectSpace(t.bottom)
	obj:ScaleTo(obj:GetScale() * scale)
	local tilt = if SMALL_KINDS_PLACE[t.kind or ""] then 0 else math.rad(rng:NextNumber(-4, 4))
	local placed = CFrame.new(pos) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0) * CFrame.Angles(tilt, 0, math.rad(rng:NextNumber(-4, 4)))
	-- Fusspunkt leicht in den Boden, damit nichts schwebt
	obj:PivotTo(placed * pivot.Rotation * CFrame.new(-bottomOffset * scale) * CFrame.new(0, -0.3, 0))
	-- jeder Baum etwas anders getoent (heller/dunkler, gelblicher/blaeulicher)
	local shade = rng:NextNumber(0.82, 1.15)
	local warm = rng:NextNumber(-0.06, 0.06)
	for _, d in obj:GetDescendants() do
		if d:IsA("BasePart") then
			local c = d.Color
			d.Color = Color3.new(math.clamp(c.R * shade + warm, 0, 1), math.clamp(c.G * shade + warm * 0.5, 0, 1), math.clamp(c.B * shade - warm, 0, 1))
		end
	end
	obj.Parent = parent
end

-- Ersatzformen, solange keine Blender-Modelle importiert sind
local FALLBACK_LEAVES: { [string]: Color3 } = {
	Spruce = Color3.fromRGB(30, 55, 38),
	Fir = Color3.fromRGB(24, 48, 36),
	Pine = Color3.fromRGB(45, 70, 40),
	Birch = Color3.fromRGB(95, 120, 50),
	Poplar = Color3.fromRGB(70, 100, 45),
	Oak = Color3.fromRGB(55, 80, 35),
	Maple = Color3.fromRGB(150, 85, 30),
	Willow = Color3.fromRGB(85, 105, 55),
	Beech = Color3.fromRGB(60, 88, 40),
	Larch = Color3.fromRGB(125, 140, 55),
	Cypress = Color3.fromRGB(28, 52, 38),
	Sapling = Color3.fromRGB(95, 120, 50),
}

local function fallback(parent: Instance, kind: string, pos: Vector3, rng: Random, scale: number)
	if kind == "Rock" then
		local r = rng:NextNumber(3, 7) * scale
		part({
			Name = "Rock",
			Size = Vector3.new(r * 1.3, r * 0.7, r),
			Position = pos + Vector3.new(0, r * 0.25, 0),
			Orientation = Vector3.new(0, rng:NextNumber(0, 360), 0),
			Color = Color3.fromRGB(105, 105, 100),
			Material = Enum.Material.Rock,
			Parent = parent,
		})
		return
	elseif kind == "Bush" then
		part({
			Name = "Leaves_Bush",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * rng:NextNumber(4, 7) * scale,
			Position = pos + Vector3.new(0, 1.5, 0),
			Color = Color3.fromRGB(45, 70, 35),
			Material = Enum.Material.Grass,
			CanCollide = false,
			Parent = parent,
		})
		return
	elseif kind == "Stump" then
		part({
			Name = "Stump",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(2.5 * scale, 2.8, 2.8),
			CFrame = CFrame.new(pos + Vector3.new(0, 1.2, 0)) * CFrame.Angles(0, 0, math.pi / 2),
			Color = Color3.fromRGB(70, 52, 38),
			Material = Enum.Material.Wood,
			Parent = parent,
		})
		return
	elseif kind == "Corn" or kind == "Wheat" then
		part({
			Name = "Cover_" .. kind,
			Size = Vector3.new(0.5, if kind == "Corn" then 6 else 3, 0.5),
			Position = pos + Vector3.new(0, if kind == "Corn" then 3 else 1.5, 0),
			Color = if kind == "Corn" then Color3.fromRGB(140, 125, 70) else Color3.fromRGB(190, 160, 80),
			Material = Enum.Material.Grass,
			CanCollide = false,
			Parent = parent,
		})
		return
	elseif kind == "Bones" then
		part({
			Name = "Bones",
			Size = Vector3.new(2.5, 0.5, 1.2),
			Position = pos + Vector3.new(0, 0.25, 0),
			Orientation = Vector3.new(0, rng:NextNumber(0, 360), 0),
			Color = Color3.fromRGB(208, 200, 176),
			Material = Enum.Material.Slate,
			CanCollide = false,
			Parent = parent,
		})
		return
	elseif kind == "Scarecrow" then
		part({
			Name = "Scarecrow",
			Size = Vector3.new(0.3, 7, 0.3),
			Position = pos + Vector3.new(0, 3.5, 0),
			Color = Color3.fromRGB(60, 45, 30),
			Material = Enum.Material.Wood,
			Parent = parent,
		})
		part({
			Name = "ScarecrowArms",
			Size = Vector3.new(5, 0.25, 0.25),
			Position = pos + Vector3.new(0, 5.2, 0),
			Color = Color3.fromRGB(60, 45, 30),
			Material = Enum.Material.Wood,
			CanCollide = false,
			Parent = parent,
		})
		return
	elseif kind == "Log" then
		part({
			Name = "Log",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(rng:NextNumber(12, 18), 2, 2),
			Position = pos + Vector3.new(0, 1, 0),
			Orientation = Vector3.new(0, rng:NextNumber(0, 360), 0),
			Color = Color3.fromRGB(55, 42, 32),
			Material = Enum.Material.Wood,
			Parent = parent,
		})
		return
	end
	local height = rng:NextNumber(18, 34) * scale
	local barkColor = if kind == "Birch"
		then Color3.fromRGB(215, 210, 200)
		elseif kind == "Burnt" then Color3.fromRGB(22, 20, 19)
		else Color3.fromRGB(55, 40, 30)
	if kind == "Burnt" then
		height *= 0.6
	end
	part({
		Name = "Trunk",
		Size = Vector3.new(1.8, height, 1.8),
		Position = pos + Vector3.new(0, height / 2, 0),
		Color = barkColor,
		Material = Enum.Material.Wood,
		Parent = parent,
	})
	local leaves = FALLBACK_LEAVES[kind]
	if leaves then
		local conical = kind == "Spruce" or kind == "Fir" or kind == "Poplar"
		local crownSize = if conical
			then Vector3.new(9, height * 0.75, 9)
			else Vector3.one * rng:NextNumber(10, 16)
		part({
			Name = "Crown",
			Shape = if conical then Enum.PartType.Block else Enum.PartType.Ball,
			Size = crownSize,
			Position = pos + Vector3.new(0, if conical then height * 0.6 else height, 0),
			Color = leaves,
			Material = Enum.Material.Grass,
			CanCollide = false,
			Parent = parent,
		})
	end
end

local function pickKind(weights: { [string]: number }, rng: Random, useTemplates: boolean): string?
	local total = 0
	for kind, w in weights do
		if not useTemplates or templates[kind] then
			total += w
		end
	end
	if total <= 0 then
		return nil
	end
	local roll = rng:NextNumber() * total
	local last: string? = nil
	for kind, w in weights do
		if not useTemplates or templates[kind] then
			roll -= w
			last = kind
			if roll <= 0 then
				return kind
			end
		end
	end
	return last
end

local SMALL_KINDS = { Bush = true, Rock = true, Log = true, Stump = true, Corn = true, Wheat = true, Bones = true, Scarecrow = true }
local FIELD_KINDS = { Corn = 9, Wheat = 12 }

local function buildVegetation(region: Regions.Region, parent: Folder)
	local rng = Random.new(4711 + math.floor(-region.startZ))
	local useTemplates = next(templates) ~= nil
	local zFrom = math.min(region.startZ, span.top + 150)
	local zTo = math.max(region.endZ, span.bot - 60)
	for _ = 1, math.floor(region.count * 0.8) do -- Lichtungen sparen einen Teil wieder ein
		local kind = pickKind(region.trees, rng, useTemplates)
		if not kind then
			return
		end
		local side = if rng:NextNumber() < 0.5 then -1 else 1
		-- dichter an der Strasse, nach aussen lichter
		local z = rng:NextNumber(zTo, zFrom)
		-- Waldrand unregelmaessig: mal dicht an der Strasse, mal weite Wiese
		local verge = (math.noise(z / 140, side * 7.3) + 1) * 4
		local minX = World.ROAD_WIDTH / 2 + (if SMALL_KINDS[kind] then 4 else 8) + verge
		-- Waldcharakter: grosse Flecken (~400 Studs) wechseln zwischen dichtem Hain, normalem
		-- Wald und offener Lichtung; Lichtungen kommen nur fuer Baeume, Kleinkram bleibt
		local patch = math.noise(z / 380 + region.startZ * 0.013, side * 3.7 + 0.5)
		local reach = 240
		if patch < -0.3 and not SMALL_KINDS[kind] then
			if rng:NextNumber() < 0.85 then
				continue
			end
		elseif patch > 0.35 then
			reach = 120 -- dichter Hain: naeher an der Strasse zusammengedraengt
		end
		local x = side * (minX + reach * rng:NextNumber() ^ 2)
		if isClear(x, z) then
			local scale = rng:NextNumber(0.7, 1.4)
			if not SMALL_KINDS[kind] and rng:NextNumber() < 0.45 and templates["Bush"] and useTemplates then
				local bp = Vector3.new(x + rng:NextNumber(-6, 6), 0, z + rng:NextNumber(-6, 6))
				if isClear(bp.X, bp.Z) then
					local bl = templates["Bush"]
					placeTemplate(parent, bl[rng:NextInteger(1, #bl)], bp, rng, rng:NextNumber(0.6, 1.3))
				end
			end
			local pos = Vector3.new(x, 0, z)
			local list = templates[kind]
			local fieldN = FIELD_KINDS[kind]
			if fieldN then
				-- Feld: Raster aus Pflanzen, manchmal mit Vogelscheuche in der Mitte
				local step = if kind == "Corn" then 5 else 4.5
				for gx = -2, 2 do
					for gz = -2, 2 do
						if rng:NextNumber() < 0.8 then
							local fp = pos + Vector3.new(gx * step + rng:NextNumber(-0.8, 0.8), 0, gz * step + rng:NextNumber(-0.8, 0.8))
							if isClear(fp.X, fp.Z) then
								if useTemplates and list then
									placeTemplate(parent, list[rng:NextInteger(1, #list)], fp, rng, rng:NextNumber(0.85, 1.2))
								else
									fallback(parent, kind, fp, rng, 1)
								end
							end
						end
					end
				end
				local sc = templates["Scarecrow"]
				if sc and rng:NextNumber() < 0.4 then
					placeTemplate(parent, sc[rng:NextInteger(1, #sc)], pos, rng, rng:NextNumber(0.9, 1.2))
				end
			elseif useTemplates and list then
				placeTemplate(parent, list[rng:NextInteger(1, #list)], pos, rng, scale)
			else
				fallback(parent, kind, pos, rng, scale)
			end
		end
	end
end

-- Bodendecker: viele kleine Teile ohne Kollision und Schatten, dicht an der Strasse
local COVER: { [string]: { color: Color3, material: Enum.Material, size: Vector3, shape: Enum.PartType?, y: number } } = {
	Grass = { color = Color3.fromRGB(70, 95, 45), material = Enum.Material.Grass, size = Vector3.new(2.5, 1.2, 2.5), y = 0.4 },
	Fern = { color = Color3.fromRGB(40, 75, 35), material = Enum.Material.LeafyGrass, size = Vector3.new(3.5, 1.6, 3.5), shape = Enum.PartType.Ball, y = 0.3 },
	Flower = { color = Color3.fromRGB(220, 205, 90), material = Enum.Material.SmoothPlastic, size = Vector3.new(0.6, 1.4, 0.6), y = 0.7 },
	Mushroom = { color = Color3.fromRGB(170, 60, 45), material = Enum.Material.SmoothPlastic, size = Vector3.new(0.9, 0.5, 0.9), shape = Enum.PartType.Ball, y = 0.5 },
	Leaf = { color = Color3.fromRGB(165, 85, 30), material = Enum.Material.LeafyGrass, size = Vector3.new(4, 0.15, 4), y = 0.08 },
	Reed = { color = Color3.fromRGB(120, 115, 70), material = Enum.Material.Grass, size = Vector3.new(0.4, 4, 0.4), y = 2 },
	Ash = { color = Color3.fromRGB(70, 66, 62), material = Enum.Material.Sand, size = Vector3.new(5, 0.2, 5), y = 0.1 },
	Stone = { color = Color3.fromRGB(110, 108, 100), material = Enum.Material.Slate, size = Vector3.new(1.2, 0.7, 1), y = 0.3 },
}
local FLOWER_COLORS = {
	Color3.fromRGB(220, 205, 90),
	Color3.fromRGB(200, 80, 90),
	Color3.fromRGB(150, 120, 210),
	Color3.fromRGB(235, 235, 235),
}

local BLENDER_COVER = { Grass = "Grass", Fern = "Fern", Flower = "Flowers" }

-- Leistung: nur grosse Teile werfen Schatten, Lichter ohne Schatten
local function optimize(container: Instance)
	for _, d in container:GetDescendants() do
		if d:IsA("BasePart") then
			if d.CastShadow and (d.Size.Magnitude < 12 or (d:IsA("MeshPart") and string.sub(d.Name, 1, 4) ~= "Bark")) then
				d.CastShadow = false
			end
			-- Unsichtbar fuer den Spieler, spart Physik: keine Beruehrungen,
			-- Kleinkram ohne Kollision
			if d.Anchored and not d:IsA("Seat") and not d:IsA("VehicleSeat") and not d:IsA("SpawnLocation") then
				d.CanTouch = false
				if d.Size.Magnitude < 2.5 then
					d.CanCollide = false
					d.CanQuery = false
				end
			end
		elseif d:IsA("Light") then
			d.Shadows = false
		end
	end
end

local function buildCover(region: Regions.Region, parent: Folder)
	local cover = region.cover
	if not cover then
		return
	end
	local rng = Random.new(31 + math.floor(-region.startZ))
	for kind, n in cover do
		local spec = COVER[kind]
		-- Blender-Modelle (Grass, Farn, Blumen), falls importiert
		local tKind = BLENDER_COVER[kind]
		local tList = tKind and templates[tKind]
		if spec then
			-- Deko am Boden kostet am meisten Teile: nur ein Teil davon
			for _ = 1, math.floor(n * (if tList then 0.35 else 0.6)) do
				local side = if rng:NextNumber() < 0.5 then -1 else 1
				local x = side * (17 + 160 * rng:NextNumber() ^ 2)
				local z = rng:NextNumber(region.endZ, region.startZ)
				if tList and isClear(x, z) then
					placeTemplate(parent, tList[rng:NextInteger(1, #tList)], Vector3.new(x, 0, z), rng, rng:NextNumber(0.8, 1.8))
				elseif isClear(x, z) then
					local k = rng:NextNumber(0.6, 1.5)
					local color = if kind == "Flower" then FLOWER_COLORS[rng:NextInteger(1, #FLOWER_COLORS)] else spec.color
					local h = rng:NextNumber(-0.06, 0.06)
					local p = part({
						Name = "Cover_" .. kind,
						Size = spec.size * k,
						CFrame = CFrame.new(x, spec.y * k, z) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0),
						Color = Color3.new(
							math.clamp(color.R + h, 0, 1),
							math.clamp(color.G + h, 0, 1),
							math.clamp(color.B + h, 0, 1)
						),
						Material = spec.material,
						CanCollide = false,
						CanQuery = false,
						CanTouch = false,
						CastShadow = false,
						Parent = parent,
					})
					if spec.shape then
						p.Shape = spec.shape
					end
				end
			end
		end
	end
end

-- Strassenrand: Weidezaun, Leitplanken, Kilometersteine, Felsgruppen
local function buildRoadside(region: Regions.Region, parent: Folder)
	local rng = Random.new(83 + math.floor(-region.startZ))
	local edge = World.ROAD_WIDTH / 2 + 5
	local z = region.startZ - rng:NextNumber(20, 60)
	while z > region.endZ + 40 do
		local side = if rng:NextNumber() < 0.5 then -1 else 1
		local roll = rng:NextNumber()
		local segLen = rng:NextNumber(40, 110)
		if roll < 0.35 and isClear(side * (edge + 9), z) and isClear(side * (edge + 9), z - segLen) then
			-- Holzzaun mit zwei Latten, teils schief
			local x = side * (edge + 9)
			local zz = z
			while zz > z - segLen do
				part({
					Name = "FencePost",
					Size = Vector3.new(0.5, 4, 0.5),
					CFrame = CFrame.new(x, 2, zz) * CFrame.Angles(math.rad(rng:NextNumber(-6, 6)), 0, math.rad(rng:NextNumber(-6, 6))),
					Color = Color3.fromRGB(80, 62, 45),
					Material = Enum.Material.Wood,
					Parent = parent,
				})
				zz -= 8
			end
			for _, y in { 1.6, 3.0 } do
				part({
					Name = "FenceRail",
					Size = Vector3.new(0.25, 0.35, segLen),
					Position = Vector3.new(x, y, z - segLen / 2),
					Color = Color3.fromRGB(95, 75, 55),
					Material = Enum.Material.WoodPlanks,
					CanCollide = false,
					Parent = parent,
				})
			end
		elseif roll < 0.55 then
			-- Leitplanke direkt neben dem Schotter
			local x = side * (edge + 0.8)
			if isClear(x, z) and isClear(x, z - segLen) then
				local zz = z
				while zz > z - segLen do
					part({
						Name = "RailPost",
						Size = Vector3.new(0.4, 2.6, 0.4),
						Position = Vector3.new(x, 1.3, zz),
						Color = Color3.fromRGB(120, 120, 118),
						Material = Enum.Material.DiamondPlate,
						Parent = parent,
					})
					zz -= 10
				end
				part({
					Name = "GuardRail",
					Size = Vector3.new(0.3, 1, segLen),
					Position = Vector3.new(x - side * 0.3, 2.1, z - segLen / 2),
					Color = Color3.fromRGB(165, 165, 160),
					Material = Enum.Material.Metal,
					Reflectance = 0.1,
					Parent = parent,
				})
			end
		elseif roll < 0.8 then
			-- Felsgruppe etwas abseits
			local cx = side * rng:NextNumber(edge + 14, edge + 50)
			if isClear(cx, z) then
				for _ = 1, rng:NextInteger(3, 6) do
					local r = rng:NextNumber(2, 6)
					part({
						Name = "Boulder",
						Size = Vector3.new(r * 1.3, r * 0.8, r),
						CFrame = CFrame.new(cx + rng:NextNumber(-7, 7), r * 0.25, z + rng:NextNumber(-7, 7))
							* CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, 6.28), rng:NextNumber(-0.3, 0.3)),
						Color = Color3.fromRGB(100, 98, 92):Lerp(region.groundColor, 0.25),
						Material = Enum.Material.Rock,
						Parent = parent,
					})
				end
			end
		end
		z -= segLen + rng:NextNumber(30, 120)
	end

	-- Kilometersteine alle 250 Studs rechts
	local k = math.floor(-region.startZ / 250) + 1
	while -k * 250 > region.endZ do
		local zk = -k * 250
		if isClear(edge + 1.5, zk) then
			local stone = part({
				Name = "KmStone",
				Size = Vector3.new(0.8, 2.2, 1.4),
				Position = Vector3.new(edge + 1.5, 1.1, zk),
				Color = Color3.fromRGB(215, 215, 205),
				Material = Enum.Material.Concrete,
				Parent = parent,
			})
			part({
				Name = "KmStoneTop",
				Size = Vector3.new(0.82, 0.4, 1.42),
				Position = stone.Position + Vector3.new(0, 0.9, 0),
				Color = Color3.fromRGB(190, 40, 35),
				Material = Enum.Material.SmoothPlastic,
				CanCollide = false,
				Parent = parent,
			})
			local gui = Instance.new("SurfaceGui")
			gui.Face = Enum.NormalId.Left
			gui.Parent = stone
			local t = Instance.new("TextLabel")
			t.BackgroundTransparency = 1
			t.Size = UDim2.fromScale(1, 0.5)
			t.TextScaled = true
			t.Font = Enum.Font.GothamBold
			t.TextColor3 = Color3.fromRGB(30, 30, 30)
			t.Text = string.format("%.2f", k * 0.25)
			t.Parent = gui
		end
		k += 1
	end
end

-- Huegel am Rand: grosse halb versenkte Kugeln, geben dem Horizont Form
local function buildHills(region: Regions.Region, parent: Folder)
	local color = region.hills
	if not color then
		return
	end
	local rng = Random.new(57 + math.floor(-region.startZ))
	local z = region.startZ
	while z > region.endZ do
		for _, side in { -1, 1 } do
			local r = rng:NextNumber(120, 260)
			local hx = side * rng:NextNumber(330, 440)
			if not isClear(hx * 0.6, z) then
				continue
			end
			part({
				Name = "Hill",
				Shape = Enum.PartType.Ball,
				Size = Vector3.one * r * 2,
				Position = Vector3.new(hx, -r * rng:NextNumber(0.6, 0.8), z),
				Color = color,
				Material = region.groundMaterial,
				CanQuery = false,
				CastShadow = false,
				Parent = parent,
			})
		end
		z -= rng:NextNumber(160, 260)
	end
end

local function buildPuddles(region: Regions.Region, parent: Folder, n: number)
	local rng = Random.new(99 + math.floor(-region.startZ))
	for _ = 1, n do
		local side = if rng:NextNumber() < 0.5 then -1 else 1
		local x = side * rng:NextNumber(20, 220)
		local z = rng:NextNumber(region.endZ, region.startZ)
		if isClear(x, z) then
			local w = rng:NextNumber(8, 30)
			part({
				Name = "Puddle",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.2, w, w),
				CFrame = CFrame.new(x, 0.08, z) * CFrame.Angles(0, rng:NextNumber(0, math.pi), math.rad(90)),
				Color = Color3.fromRGB(35, 45, 40),
				Material = Enum.Material.Glass,
				Reflectance = 0.15,
				Transparency = 0.15,
				CanCollide = false,
				CanQuery = false,
				Parent = parent,
			})
		end
	end
end

local function buildSmoke(region: Regions.Region, parent: Folder, n: number)
	local rng = Random.new(7 + math.floor(-region.startZ))
	for i = 1, n do
		local side = if rng:NextNumber() < 0.5 then -1 else 1
		local pos = Vector3.new(side * rng:NextNumber(30, 200), 0.5, rng:NextNumber(region.endZ, region.startZ))
		local holder = part({
			Name = "SmokeSource",
			Size = Vector3.new(1, 1, 1),
			Position = pos,
			Transparency = 1,
			CanCollide = false,
			CanQuery = false,
			Parent = parent,
		})
		local smoke = Instance.new("Smoke")
		smoke.Color = Color3.fromRGB(70, 65, 60)
		smoke.Opacity = 0.18
		smoke.RiseVelocity = 3
		smoke.Size = 6
		smoke.Parent = holder
		if i % 4 == 0 then
			local fire = Instance.new("Fire")
			fire.Size = 3
			fire.Heat = 4
			fire.Parent = holder
			local glow = Instance.new("PointLight")
			glow.Color = Color3.fromRGB(255, 120, 50)
			glow.Range = 14
			glow.Brightness = 1.5
			glow.Parent = holder
		end
	end
end

-- 3D-Gras: Terrain mit Gras-Dekoration (von Roblox instanziert und mit LOD, kaum FPS)
-- in Streifen neben der Strasse; Orte (keepClear) bleiben frei, sonst waechst Gras durch Boeden.
local GRASS_MATS = { [Enum.Material.Grass] = true, [Enum.Material.LeafyGrass] = true }
local GRASS_OUTER = 300
local grassBoxes: { { any } } = {}
local function addGrass(zTop: number, zBot: number, mat: Enum.Material)
	local inner = World.ROAD_WIDTH / 2 + 6
	local w = GRASS_OUTER - inner
	for _, s in { -1, 1 } do
		-- Oberkante y = 0.2: knapp ueber dem Bodenteil (kein Flackern), unter der Fahrbahn
		table.insert(grassBoxes, { CFrame.new(s * (inner + w / 2), -1.9, (zTop + zBot) / 2), Vector3.new(w, 4.2, zTop - zBot), mat })
	end
end
local function applyGrass(zones: { { number } }): { { any } }
	local terrain = Workspace.Terrain
	local boxes = grassBoxes
	grassBoxes = {}
	for _, bx in boxes do
		terrain:FillBlock(bx[1], bx[2], bx[3])
	end
	for _, c in zones do
		terrain:FillBlock(CFrame.new((c[3] + c[4]) / 2 + RoadShape.x(c[1]), 1, c[1]), Vector3.new(c[4] - c[3], 10, c[2] * 2), Enum.Material.Air)
	end
	-- Gras-Terrain unter/neben Kurven und Huegeln wegnehmen (sonst waechst es durch die Strasse)
	local z = World.ROAD_START_Z
	while z > RoadShape.FIXED_END do
		if RoadShape.active(z, z - 30) then
			local hilly = RoadShape.y(z) > 0.05 or RoadShape.y(z - 30) > 0.05
			local w = if hilly then (RoadShape.RIDGE_HALF + RoadShape.SLOPE_WIDTH) * 2 + 10 else World.ROAD_WIDTH + 16
			terrain:FillBlock(CFrame.new(RoadShape.x(z - 15), 1, z - 15), Vector3.new(w, 10, 36), Enum.Material.Air)
		end
		z -= 30
	end
	return boxes
end

local GROUND_MAX = 1500 -- Roblox: Teile max. 2048 Studs lang
local function buildGroundAndRoad()
	-- Boden je Region (max. Teilgroesse in Roblox: 2048 Studs)
	-- Fluesse schneiden Rinnen in den Boden, daher Boden in Stuecken
	local half = World.RIVER_GAP / 2
	for _, region in span.regions do
		local cuts: { number } = {}
		for _, rz in span.rivers do
			if rz < region.startZ and rz > region.endZ then
				table.insert(cuts, rz)
			end
		end
		table.sort(cuts, function(a, b)
			return a > b
		end)
		local top = region.startZ
		local pieces: { { number } } = {}
		for _, rz in cuts do
			table.insert(pieces, { top, rz + half })
			top = rz - half
		end
		table.insert(pieces, { top, region.endZ })
		-- Teile duerfen hoechstens 2048 Studs lang sein: lange Stuecke in gleich grosse teilen
		local split: { { number } } = {}
		for _, pc in pieces do
			local n = math.max(1, math.ceil((pc[1] - pc[2]) / GROUND_MAX))
			local step = (pc[1] - pc[2]) / n
			for k = 0, n - 1 do
				table.insert(split, { pc[1] - k * step, pc[1] - (k + 1) * step, if k > 0 then 1 else 0 })
			end
		end
		pieces = split
		for _, pc in pieces do
			local len = pc[1] - pc[2]
			part({
				Name = "Ground_" .. region.id,
				Size = Vector3.new(900, 4, len + (if pc[1] == region.startZ or pc[3] == 1 then 1 else 0)),
				Position = Vector3.new(0, -2, (pc[1] + pc[2]) / 2),
				Color = region.groundColor,
				Material = region.groundMaterial,
				Parent = root,
			})
			-- Gras fast ueberall; nur im Brandgebiet (Asche) waechst keins
			if region.id ~= "Burnt" then
				addGrass(pc[1], pc[2], if GRASS_MATS[region.groundMaterial] then region.groundMaterial elseif region.id == "Moor" then Enum.Material.LeafyGrass else Enum.Material.Grass)
			end
		end
	end

	-- Strasse in Stuecken von 500 Studs (kurze Teile flackern weniger), exakt aneinander.
	-- Wo die Strasse Kurven/Huegel hat (RoadShape), stattdessen kurze Segmente entlang der Kurve.
	local road = Instance.new("Folder")
	road.Name = "Road"
	road.Parent = root
	local function roadSegments(zTop: number, zBot: number)
		local SEG = 10
		local rw = World.ROAD_WIDTH
		local z = zTop
		while z > zBot do
			local z1 = math.max(z - SEG, zBot)
			local a = Vector3.new(RoadShape.x(z), RoadShape.y(z), z)
			local b = Vector3.new(RoadShape.x(z1), RoadShape.y(z1), z1)
			local zm = (z + z1) / 2
			local look = CFrame.lookAt((a + b) / 2, b)
			local len = (a - b).Magnitude + 0.1
			local function seg(name: string, size: Vector3, off: Vector3, color: Color3, mat: Enum.Material, solid: boolean)
				local p = part({
					Name = name,
					Size = size,
					CFrame = look * CFrame.new(off),
					Color = color,
					Material = mat,
					CanCollide = solid,
					CanQuery = solid,
					Parent = road,
				})
				p:SetAttribute("Bent", true)
				return p
			end
			seg("Road", Vector3.new(rw, 0.4, len), Vector3.new(0, 0.2, 0), Color3.fromRGB(45, 45, 48), Enum.Material.Asphalt, true)
			for _, s in { -1, 1 } do
				seg("Shoulder", Vector3.new(5, 0.3, len), Vector3.new(s * (rw / 2 + 2.52), 0.17, 0), Color3.fromRGB(85, 80, 70), Enum.Material.Pebble, true)
				seg("EdgeLine", Vector3.new(0.4, 0.04, len), Vector3.new(s * (rw / 2 - 1), 0.54, 0), Color3.fromRGB(150, 150, 142), Enum.Material.SmoothPlastic, false)
			end
			-- Huegelruecken: breite Platte unter der Strasse, seitlich auslaufende Keile
			local ya, yb = a.Y, b.Y
			if math.max(ya, yb) > 0.3 then
				local region = Regions.at(zm)
				local top = math.max(ya, yb)
				local thick = top + 2
				local half = RoadShape.RIDGE_HALF
				local slab = seg("HillRidge", Vector3.new(half * 2, thick, len), Vector3.new(0, -0.05 - thick / 2, 0), region.groundColor, region.groundMaterial, true)
				slab.CastShadow = false
				local h = (ya + yb) / 2
				local mx = (a.X + b.X) / 2
				for _, s in { -1, 1 } do
					local w = Instance.new("WedgePart")
					w.Name = "HillSlope"
					w.Anchored = true
					w.Size = Vector3.new(math.abs(z - z1) + 0.1, h, RoadShape.SLOPE_WIDTH)
					w.CFrame = CFrame.new(mx + s * (half + RoadShape.SLOPE_WIDTH / 2), h / 2 - 0.05, zm) * CFrame.Angles(0, if s > 0 then -math.pi / 2 else math.pi / 2, 0)
					w.Color = region.groundColor
					w.Material = region.groundMaterial
					w.TopSurface = Enum.SurfaceType.Smooth
					w.BottomSurface = Enum.SurfaceType.Smooth
					w.CastShadow = false
					w:SetAttribute("Bent", true)
					w.Parent = road
				end
			end
			z = z1
		end
	end
	local z0 = span.top
	while z0 > span.bot do
		local z1 = math.max(z0 - 500, span.bot)
		if RoadShape.active(z0, z1) then
			roadSegments(z0, z1)
			z0 = z1
			continue
		end
		local len = z0 - z1
		local cz = (z0 + z1) / 2
		part({
			Name = "Road",
			Size = Vector3.new(World.ROAD_WIDTH, 0.4, len),
			Position = Vector3.new(0, 0.2, cz),
			Color = Color3.fromRGB(45, 45, 48),
			Material = Enum.Material.Asphalt,
			Parent = road,
		})
		-- Seitenstreifen (Schotter) und Randlinien
		for _, s in { -1, 1 } do
			part({
				Name = "Shoulder",
				Size = Vector3.new(5, 0.3, len),
				Position = Vector3.new(s * (World.ROAD_WIDTH / 2 + 2.52), 0.17, cz),
				Color = Color3.fromRGB(85, 80, 70),
				Material = Enum.Material.Pebble,
				Parent = road,
			})
			part({
				Name = "EdgeLine",
				Size = Vector3.new(0.4, 0.04, len),
				Position = Vector3.new(s * (World.ROAD_WIDTH / 2 - 1), 0.54, cz),
				Color = Color3.fromRGB(150, 150, 142),
				Material = Enum.Material.SmoothPlastic,
				CanCollide = false,
				CanQuery = false,
				Parent = road,
			})
		end
		z0 = z1
	end

	-- Mittelstreifen und Leitpfosten (nur Optik, ohne Kollision)
	local z = span.top - 10
	local n = 0
	while z > span.bot + 10 do
		part({
			Name = "LaneMark",
			Size = Vector3.new(0.5, 0.04, 8),
			Position = Vector3.new(0, 0.54, z),
			Color = Color3.fromRGB(150, 142, 112),
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			CanQuery = false,
			Parent = road,
		})
		if n % 3 == 0 then
			for _, s in { -1, 1 } do
				local post = part({
					Name = "Delineator",
					Size = Vector3.new(0.5, 3.2, 0.5),
					Position = Vector3.new(s * (World.ROAD_WIDTH / 2 + 4.5), 1.6, z),
					Color = Color3.fromRGB(225, 225, 220),
					Material = Enum.Material.SmoothPlastic,
					CanCollide = false,
					Parent = road,
				})
				part({
					Name = "Reflector",
					Size = Vector3.new(0.52, 0.5, 0.52),
					Position = post.Position + Vector3.new(0, 1.1, 0),
					Color = if s > 0 then Color3.fromRGB(220, 120, 30) else Color3.fromRGB(230, 230, 230),
					Material = Enum.Material.SmoothPlastic,
					Transparency = 0,
					CanCollide = false,
					CanQuery = false,
					Parent = road,
				})
			end
		end
		n += 1
		z -= 24
	end
end

-- Fluss: flache Rinne quer zur Strasse, knietief begehbar, Bruecke fuer die Strasse
local function buildRiver(z0: number, index: number)
	local f = Instance.new("Folder")
	f.Name = "River" .. index
	f.Parent = root
	local region = Regions.at(z0)
	local half = World.RIVER_GAP / 2
	local bankW = 6
	local bedW = World.RIVER_GAP - bankW * 2
	keepClear(z0, half + 3, -1000, 1000)
	-- Flussbett
	part({
		Name = "RiverBed",
		Size = Vector3.new(900, 1, bedW + 0.2),
		Position = Vector3.new(0, -3.5, z0),
		Color = Color3.fromRGB(70, 66, 55),
		Material = Enum.Material.Pebble,
		Parent = f,
	})
	-- Boeschungen (Keile: hoch am Ufer, tief zur Mitte)
	for _, side in { 1, -1 } do
		local w = Instance.new("WedgePart")
		w.Name = "RiverBank"
		w.Anchored = true
		w.Size = Vector3.new(900, 3, bankW)
		w.CFrame = CFrame.new(0, -1.5, z0 + side * (half - bankW / 2)) * CFrame.Angles(0, if side > 0 then 0 else math.pi, 0)
		w.Color = region.groundColor:Lerp(Color3.fromRGB(80, 70, 50), 0.4)
		w.Material = Enum.Material.Mud
		w.TopSurface = Enum.SurfaceType.Smooth
		w.Parent = f
	end
	-- Wasser: knietief, ohne Kollision (man watet hindurch)
	part({
		Name = "RiverWater",
		Size = Vector3.new(900, 0.3, World.RIVER_GAP - 4),
		Position = Vector3.new(0, -1.55, z0),
		Color = Color3.fromRGB(40, 62, 66),
		Material = Enum.Material.Glass,
		Reflectance = 0.3,
		Transparency = 0.25,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = f,
	})
	-- Steine, Schilf und Schaum am Ufer
	local rng = Random.new(500 + index)
	for _ = 1, 170 do
		local x = rng:NextNumber(-200, 200)
		if math.abs(x) > World.ROAD_WIDTH / 2 + 6 then
			local bank = if rng:NextNumber() < 0.5 then -1 else 1
			local zz = z0 + bank * rng:NextNumber(half - 7, half - 1)
			if rng:NextNumber() < 0.5 then
				local r = rng:NextNumber(1, 3)
				part({
					Name = "RiverStone",
					Size = Vector3.new(r * 1.4, r * 0.7, r),
					CFrame = CFrame.new(x, -2.6 + r * 0.3, zz) * CFrame.Angles(0, rng:NextNumber(0, 6.28), rng:NextNumber(-0.2, 0.2)),
					Color = Color3.fromRGB(95, 95, 88),
					Material = Enum.Material.Rock,
					Parent = f,
				})
			elseif templates["Reed"] and rng:NextNumber() < 0.7 then
				local rl = templates["Reed"]
				placeTemplate(f, rl[rng:NextInteger(1, #rl)], Vector3.new(x, -2, zz), rng, rng:NextNumber(0.8, 1.4))
			else
				part({
					Name = "Reed",
					Size = Vector3.new(0.35, rng:NextNumber(3, 5), 0.35),
					CFrame = CFrame.new(x, -0.8, zz) * CFrame.Angles(rng:NextNumber(-0.2, 0.2), 0, rng:NextNumber(-0.2, 0.2)),
					Color = Color3.fromRGB(105, 110, 65),
					Material = Enum.Material.Grass,
					CanCollide = false,
					CanQuery = false,
					CastShadow = false,
					Parent = f,
				})
			end
		end
	end
	-- Bruecke: Blender-Modell oder Ersatz aus Teilen (Strasse selbst ist die Fahrbahn)
	local BRIDGE_BY_REGION = {
		Birches = { "Bridge_Stone", "Bridge_Brick" },
		Autumn = { "Bridge_Brick", "Bridge_Stone", "Bridge_Wood" },
		Highlands = { "Bridge_Stone", "Bridge_Truss" },
		Darkwood = { "Bridge_Wood", "Bridge_Stone" },
		Lakeside = { "Bridge_Wood", "Bridge_Brick" },
		Moor = { "Bridge_Wood", "Bridge" },
		Ghosttown = { "Bridge_Truss", "Bridge" },
		Burnt = { "Bridge", "Bridge_Truss" },
	}
	local choices = BRIDGE_BY_REGION[region.id] or { "Bridge", "Bridge_Truss" }
	local bridgeName = choices[rng:NextInteger(1, #choices)]
	local bridgeCF = CFrame.new(0, -3, z0)
	local bridgeModel = placeProp(bridgeName, f, bridgeCF) or placeProp("Bridge", f, bridgeCF)
	if bridgeModel then
		-- Blender-Bruecken sind fuer 28 Studs Fahrbahn gebaut: quer auf die heutige Breite dehnen
		local k = World.ROAD_WIDTH / 28
		for _, d in (bridgeModel :: Instance):GetDescendants() do
			if d:IsA("BasePart") then
				local p = d.Position
				if d.Size.X > 10 then
					d.Size = Vector3.new(d.Size.X * k, d.Size.Y, d.Size.Z)
				end
				d.Position = Vector3.new(p.X * k, p.Y, p.Z)
			end
		end
	else
		local wHalf = World.ROAD_WIDTH / 2 + 5
		for _, side in { -1, 1 } do
			part({
				Name = "Parapet",
				Size = Vector3.new(0.8, 1.4, World.RIVER_GAP + 8),
				Position = Vector3.new(side * (wHalf + 0.4), 1.1, z0),
				Color = Color3.fromRGB(140, 138, 130),
				Material = Enum.Material.Concrete,
				Parent = f,
			})
			part({
				Name = "Railing",
				Size = Vector3.new(0.25, 0.25, World.RIVER_GAP + 8),
				Position = Vector3.new(side * (wHalf + 0.4), 2.6, z0),
				Color = Color3.fromRGB(90, 70, 55),
				Material = Enum.Material.CorrodedMetal,
				Parent = f,
			})
			for k = -2, 2 do
				part({
					Name = "RailPost",
					Size = Vector3.new(0.25, 1.2, 0.25),
					Position = Vector3.new(side * (wHalf + 0.4), 2.0, z0 + k * 8),
					Color = Color3.fromRGB(90, 70, 55),
					Material = Enum.Material.CorrodedMetal,
					Parent = f,
				})
			end
		end
		part({
			Name = "Deck",
			Size = Vector3.new(wHalf * 2 + 1.6, 1.2, World.RIVER_GAP + 4),
			Position = Vector3.new(0, -0.6, z0),
			Color = Color3.fromRGB(120, 118, 112),
			Material = Enum.Material.Concrete,
			Parent = f,
		})
		for _, px in { -8, 8 } do
			part({
				Name = "Pier",
				Size = Vector3.new(2.5, 3, 3),
				Position = Vector3.new(px, -2.5, z0),
				Color = Color3.fromRGB(110, 108, 100),
				Material = Enum.Material.Concrete,
				Parent = f,
			})
		end
	end
	sign(root, CFrame.new(24, 6, z0 + half + 14), "Bach")
end

-- Unsichtbare Grenze: man kann ins Gelaende laufen, aber nicht ewig weit
local function buildBoundary()
	local f = Instance.new("Folder")
	f.Name = "Boundary"
	f.Parent = root
	local z0 = span.top + 200
	while z0 > span.bot - 200 do
		local z1 = math.max(z0 - 2000, span.bot - 200)
		for _, side in { -1, 1 } do
			part({
				Name = "Wall",
				Size = Vector3.new(2, 120, z0 - z1),
				Position = Vector3.new(side * World.BOUNDARY_X, 58, (z0 + z1) / 2),
				Transparency = 1,
				CanQuery = false,
				CastShadow = false,
				Parent = f,
			})
		end
		z0 = z1
	end
end

-- Strassendetails: Flickstellen, Risse, Reifenspuren, Schlagloecher, ausgebrochene
-- Kanten. Alles flach ueber dem Asphalt (eigene Hoehenstufen gegen Flackern).
local function buildRoadWear()
	local f = Instance.new("Folder")
	f.Name = "RoadWear"
	f.Parent = root
	local rng = Random.new(2024)
	local halfW = World.ROAD_WIDTH / 2
	local function flat(name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material)
		part({
			Name = name,
			Size = size,
			-- Schichten mit Abstand, sonst flackert die Fahrbahn
			CFrame = cf + Vector3.new(0, if name == "TireTrack" then 0.015 elseif name == "AsphaltField" then 0.04 else 0.07, 0),
			Color = color,
			Material = mat,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
			Parent = f,
		})
	end
	-- Reifenspuren: dunklere Baender in beiden Fahrspuren
	local z = span.top
	while z > span.bot do
		local z1 = math.max(z - 500, span.bot)
		for _, lane in { -7, 7 } do
			for _, off in { -2.6, 2.6 } do
				flat("TireTrack", Vector3.new(1.6, 0.02, z - z1), CFrame.new(lane + off, 0.405, (z + z1) / 2), Color3.fromRGB(38, 38, 40), Enum.Material.Asphalt)
			end
		end
		z = z1
	end
	-- Je Chunk eigene Zufallsfolge (sonst wiederholt sich das Muster)
	rng = Random.new(math.floor(span.top) * 7 + 2024)
	local function shade(base: number, spread: number): Color3
		local v = base + rng:NextNumber(-spread, spread)
		return Color3.fromRGB(v, v, v + 2)
	end
	-- Querfugen (Teerfugen) in unregelmaessigen Abstaenden
	z = span.top - 5
	while z > span.bot + 5 do
		flat("TarSeam", Vector3.new(World.ROAD_WIDTH - 1, 0.02, 0.18), CFrame.new(0, 0.412, z) * CFrame.Angles(0, rng:NextNumber(-0.03, 0.03), 0), Color3.fromRGB(26, 26, 28), Enum.Material.SmoothPlastic)
		z -= rng:NextNumber(9, 22)
	end
	-- Asphaltfelder in leicht anderen Grautoenen (Ausbesserungen aus anderen Jahren)
	z = span.top - 10
	while z > span.bot + 40 do
		local len = rng:NextNumber(20, 90)
		local lane = rng:NextInteger(0, 1) * 2 - 1
		local wd = rng:NextNumber(5, 12)
		flat("AsphaltField", Vector3.new(wd, 0.025, len), CFrame.new(lane * rng:NextNumber(2, 8), 0.408, z - len / 2), shade(52, 9), Enum.Material.Asphalt)
		z -= len + rng:NextNumber(10, 60)
	end
	-- Schmutz und Sand an den Raendern, Laub und Kies
	z = span.top - 4
	while z > span.bot + 10 do
		local side = if rng:NextNumber() < 0.5 then -1 else 1
		local len = rng:NextNumber(6, 28)
		flat("EdgeDirt", Vector3.new(rng:NextNumber(1.5, 4.5), 0.03, len), CFrame.new(side * (halfW - rng:NextNumber(0.5, 2)), 0.414, z - len / 2), Color3.fromRGB(rng:NextInteger(84, 104), rng:NextInteger(74, 90), rng:NextInteger(56, 70)), Enum.Material.Sand)
		for _ = 1, rng:NextInteger(0, 3) do
			local lx = side * rng:NextNumber(halfW - 7, halfW - 1)
			flat("RoadGravel", Vector3.new(rng:NextNumber(0.2, 0.5), 0.05, rng:NextNumber(0.2, 0.5)), CFrame.new(lx, 0.43, z - rng:NextNumber(0, len)) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), Color3.fromRGB(110, 104, 94), Enum.Material.Pebble)
		end
		z -= rng:NextNumber(10, 24)
	end
	-- Zufaellige Schaeden und Details
	z = span.top - 20
	while z > span.bot + 20 do
		local roll = rng:NextNumber()
		local x = rng:NextNumber(-halfW + 2, halfW - 2)
		if roll < 0.18 then
			flat("Patch", Vector3.new(rng:NextNumber(3, 9), 0.03, rng:NextNumber(4, 14)), CFrame.new(x, 0.41, z) * CFrame.Angles(0, rng:NextNumber(-0.1, 0.1), 0), shade(32, 5), Enum.Material.Asphalt)
			flat("PatchEdge", Vector3.new(0.12, 0.032, rng:NextNumber(4, 10)), CFrame.new(x, 0.412, z), Color3.fromRGB(20, 20, 20), Enum.Material.SmoothPlastic)
		elseif roll < 0.38 then
			local cx, cz = x, z
			for _ = 1, rng:NextInteger(4, 10) do
				local a = rng:NextNumber(-0.9, 0.9)
				local l = rng:NextNumber(1.2, 4)
				local dir = Vector3.new(math.sin(a), 0, -math.cos(a))
				local mid = Vector3.new(cx, 0.425, cz) + dir * l / 2
				flat("Crack", Vector3.new(rng:NextNumber(0.08, 0.2), 0.02, l), CFrame.lookAt(mid, mid + dir), Color3.fromRGB(20, 20, 21), Enum.Material.SmoothPlastic)
				if rng:NextNumber() < 0.3 then
					local b = Vector3.new(cx, 0.425, cz) + dir * l * 0.5
					local ba = a + rng:NextNumber(-1.2, 1.2)
					local bd = Vector3.new(math.sin(ba), 0, -math.cos(ba))
					flat("CrackBranch", Vector3.new(0.07, 0.02, 1.6), CFrame.lookAt(b + bd * 0.8, b + bd * 1.6), Color3.fromRGB(22, 22, 23), Enum.Material.SmoothPlastic)
				end
				cx += dir.X * l
				cz += dir.Z * l
				if math.abs(cx) > halfW - 1 then
					break
				end
			end
		elseif roll < 0.46 then
			local r = rng:NextNumber(1.2, 2.6)
			flat("Pothole", Vector3.new(0.03, r * 2, r * 1.6), CFrame.new(x, 0.43, z) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(28, 27, 26), Enum.Material.Slate)
			flat("PotholeRim", Vector3.new(0.025, r * 2.5, r * 2.1), CFrame.new(x, 0.42, z) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(58, 56, 54), Enum.Material.Pebble)
		elseif roll < 0.54 then
			local side = if rng:NextNumber() < 0.5 then -1 else 1
			flat("EdgeBreak", Vector3.new(rng:NextNumber(1, 2.5), 0.03, rng:NextNumber(4, 10)), CFrame.new(side * (halfW - 0.8), 0.413, z), Color3.fromRGB(85, 80, 70), Enum.Material.Pebble)
		elseif roll < 0.62 then
			-- Bremsspur: zwei schwarze Streifen, leicht gebogen
			local a0 = rng:NextNumber(-0.12, 0.12)
			for _, off in { -0.9, 0.9 } do
				for k = 0, 3 do
					flat("SkidMark", Vector3.new(0.45, 0.02, 3.2), CFrame.new(x + off + math.sin(a0) * k * 3, 0.415, z - k * 3) * CFrame.Angles(0, a0, 0), Color3.fromRGB(16, 16, 17), Enum.Material.SmoothPlastic)
				end
			end
		elseif roll < 0.72 then
			-- Oelfleck: dunkel, glaenzend, unregelmaessig aus Ellipsen
			for _ = 1, rng:NextInteger(2, 4) do
				local r = rng:NextNumber(0.5, 1.6)
				flat("OilStain", Vector3.new(0.02, r * 2, r * rng:NextNumber(1.2, 2.2)), CFrame.new(x + rng:NextNumber(-1, 1), 0.416, z + rng:NextNumber(-1, 1)) * CFrame.Angles(math.rad(rng:NextNumber(-3, 3)), rng:NextNumber(0, 6), math.rad(90)), Color3.fromRGB(14, 14, 18), Enum.Material.Glass)
			end
		elseif roll < 0.8 then
			-- Kanaldeckel
			local lx = if rng:NextNumber() < 0.5 then rng:NextNumber(-12, -3) else rng:NextNumber(3, 12)
			flat("Manhole", Vector3.new(0.05, 2.2, 2.2), CFrame.new(lx, 0.43, z) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(58, 52, 46), Enum.Material.CorrodedMetal)
			flat("ManholeRing", Vector3.new(0.04, 2.7, 2.7), CFrame.new(lx, 0.42, z) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(30, 30, 30), Enum.Material.Metal)
			for k = -1, 1 do
				flat("ManholeRib", Vector3.new(0.07, 0.12, 1.8), CFrame.new(lx + k * 0.5, 0.44, z), Color3.fromRGB(42, 38, 34), Enum.Material.Metal)
			end
		elseif roll < 0.87 then
			-- Abflussgitter am Rand
			local side = if rng:NextNumber() < 0.5 then -1 else 1
			flat("DrainFrame", Vector3.new(1.6, 0.05, 3.2), CFrame.new(side * (halfW - 1.1), 0.42, z), Color3.fromRGB(40, 40, 42), Enum.Material.Metal)
			for k = -3, 3 do
				flat("DrainBar", Vector3.new(1.3, 0.07, 0.1), CFrame.new(side * (halfW - 1.1), 0.44, z + k * 0.4), Color3.fromRGB(80, 78, 74), Enum.Material.CorrodedMetal)
			end
		elseif roll < 0.93 then
			-- Laub und Zweige auf der Fahrbahn
			for _ = 1, rng:NextInteger(5, 14) do
				flat("RoadLeaf", Vector3.new(rng:NextNumber(0.25, 0.6), 0.03, rng:NextNumber(0.25, 0.6)), CFrame.new(x + rng:NextNumber(-3, 3), 0.43, z + rng:NextNumber(-3, 3)) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), Color3.fromRGB(rng:NextInteger(90, 140), rng:NextInteger(60, 90), rng:NextInteger(25, 45)), Enum.Material.Grass)
			end
			flat("RoadTwig", Vector3.new(0.12, 0.08, rng:NextNumber(1.5, 3.5)), CFrame.new(x, 0.45, z) * CFrame.Angles(0, rng:NextNumber(0, 3), 0), Color3.fromRGB(60, 44, 32), Enum.Material.Wood)
		else
			-- Pfuetze (spiegelnd)
			local r = rng:NextNumber(1.5, 3.5)
			flat("Puddle", Vector3.new(0.02, r * 2, r * rng:NextNumber(1.4, 2.4)), CFrame.new(x, 0.418, z) * CFrame.Angles(0, rng:NextNumber(0, 3), math.rad(90)), Color3.fromRGB(36, 44, 50), Enum.Material.Glass)
		end
		z -= rng:NextNumber(8, 20)
	end
	-- Leitnaegel (Katzenaugen) in der Mittellinie
	z = span.top - 6
	while z > span.bot + 6 do
		part({
			Name = "RoadStud",
			Size = Vector3.new(0.4, 0.12, 0.3),
			Position = Vector3.new(0, 0.47, z),
			Color = Color3.fromRGB(150, 135, 80),
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
			Parent = f,
		})
		z -= 24
	end
end

local function buildRegions()
	local veg = Instance.new("Folder")
	veg.Name = "Vegetation"
	veg.Parent = root
	for i, region in span.regions do
		local f = Instance.new("Folder")
		f.Name = region.id
		f.Parent = veg
		buildVegetation(region, f)
		buildCover(region, f)
		buildHills(region, f)
		buildRoadside(region, f)
		if region.puddles then
			buildPuddles(region, f, region.puddles)
		end
		if region.smoke then
			buildSmoke(region, f, region.smoke)
		end
		-- Ortsschild am Regionsbeginn (nicht bei der ersten)
		if i > 1 or span.signFirst then
			sign(root, CFrame.new(24, 8, region.startZ), region.name)
		end
	end
end

local function buildStartArea()
	local area = Instance.new("Folder")
	area.Name = "StartArea"
	area.Parent = root
	keepClear(20, 40, -58, 20)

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

	lamp(area, Vector3.new(-(World.ROAD_WIDTH / 2 + 4), 0.4, 30), Color3.fromRGB(255, 200, 140))
	sign(area, CFrame.new(-40, 8, -5) * CFrame.Angles(0, math.rad(90), 0), "Nordstraße  >  Tankstelle 3,5 km")

	-- Wohnmobil-Startpunkt: rechte Spur, Blick nach -Z
	marker("RVSpawn", CFrame.new(7, 0.4, 10))
end

-- Haltepunkte ------------------------------------------------------------------
local spawnCount = 0
local function passengerSpawn(cf: CFrame)
	spawnCount += 1
	table.insert(World.passengerMarkers, marker("PassengerSpawn_" .. spawnCount, cf))
end

local function oldCar(parent: Instance, cf: CFrame, color: Color3, burnt: boolean)
	local model = placeProp(if burnt then "Wreck" else "Sedan", parent, cf)
	if model then
		if burnt then
			local body = partsWithPrefix(model, "Car_Burnt")[1]
			if body then
				local smoke = Instance.new("Smoke")
				smoke.Color = Color3.fromRGB(60, 55, 50)
				smoke.Opacity = 0.15
				smoke.Size = 5
				smoke.Parent = body
			end
		else
			-- Warnblinker: alle orangen Lampen des Modells
			local amber = partsWithPrefix(model, "Light_Amber")
			local lights = {}
			for _, p in amber do
				local light = Instance.new("PointLight")
				light.Color = Color3.fromRGB(255, 150, 40)
				light.Range = 12
				light.Brightness = 2
				light.Parent = p
				table.insert(lights, light)
			end
			task.spawn(function()
				local on = true
				while model.Parent do
					on = not on
					for i, p in amber do
						p.Transparency = if on then 0 else 0.7
						lights[i].Enabled = on
					end
					task.wait(0.6)
				end
			end)
		end
		return
	end
	-- Ersatz-Graubox, solange das Blender-Modell fehlt
	local mat = if burnt then Enum.Material.CorrodedMetal else Enum.Material.SmoothPlastic
	local col = if burnt then Color3.fromRGB(40, 34, 30) else color
	part({ Name = "CarBody", Size = Vector3.new(7, 3, 15), CFrame = cf * CFrame.new(0, 2.2, 0), Color = col, Material = mat, Parent = parent })
	part({ Name = "CarCabin", Size = Vector3.new(6.4, 2.6, 7), CFrame = cf * CFrame.new(0, 5, 1), Color = col, Material = mat, Parent = parent })
	part({
		Name = "CarWindows",
		Size = Vector3.new(6.5, 2, 7.1),
		CFrame = cf * CFrame.new(0, 5, 1),
		Color = Color3.fromRGB(25, 30, 35),
		Material = Enum.Material.Glass,
		Transparency = if burnt then 1 else 0.3,
		CanCollide = false,
		Parent = parent,
	})
	for _, wx in { -3.4, 3.4 } do
		for _, wz in { -5, 5 } do
			part({
				Name = "CarWheel",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(1, 2.6, 2.6),
				CFrame = cf * CFrame.new(wx, 1.3, wz),
				Color = Color3.fromRGB(25, 25, 25),
				Material = Enum.Material.Plastic,
				Parent = parent,
			})
		end
	end
	if not burnt then
		-- offene Motorhaube und Warnblinker
		part({
			Name = "Hood",
			Size = Vector3.new(6.6, 0.3, 4.5),
			CFrame = cf * CFrame.new(0, 5.2, -7.6) * CFrame.Angles(math.rad(55), 0, 0),
			Color = col,
			Material = mat,
			Parent = parent,
		})
		for _, sx in { -3, 3 } do
			local blinker = part({
				Name = "Hazard",
				Size = Vector3.new(0.8, 0.5, 0.2),
				CFrame = cf * CFrame.new(sx, 3, 7.55),
				Color = Color3.fromRGB(230, 140, 30),
				Material = Enum.Material.Neon,
				CanCollide = false,
				Parent = parent,
			})
			local light = Instance.new("PointLight")
			light.Color = Color3.fromRGB(255, 150, 40)
			light.Range = 12
			light.Brightness = 2
			light.Parent = blinker
			-- Warnblinker: nur Optik, eigener Thread
			task.spawn(function()
				while blinker.Parent do
					light.Enabled = not light.Enabled
					blinker.Transparency = if light.Enabled then 0 else 0.7
					task.wait(0.6)
				end
			end)
		end
	else
		local smoke = Instance.new("Smoke")
		smoke.Color = Color3.fromRGB(60, 55, 50)
		smoke.Opacity = 0.15
		smoke.Size = 5
		smoke.Parent = parent:FindFirstChild("CarBody")
	end
end

local function buildPassengerSpots()
	for i, spot in PASSENGER_SPOTS do
		local folder = Instance.new("Folder")
		folder.Name = "PassengerSpot" .. i
		folder.Parent = root
		local z = spot.z
		keepClear(z, 40, 14, 60)

		if spot.kind == "BusStop" and placeProp("BusStop", folder, CFrame.new(22, 0.3, z) * CFrame.Angles(0, math.rad(90), 0)) then
			lamp(folder, Vector3.new(24, 0, z - 10), Color3.fromRGB(200, 220, 255))
		elseif spot.kind == "BusStop" then
			-- Kaputte Bushaltestelle am rechten Strassenrand (Tuerseite des Wohnmobils)
			part({
				Name = "BusStopRoof",
				Size = Vector3.new(4, 0.4, 10),
				Position = Vector3.new(21, 8, z),
				Color = Color3.fromRGB(60, 65, 70),
				Material = Enum.Material.CorrodedMetal,
				Parent = folder,
			})
			for _, dz in { -4.5, 4.5 } do
				part({
					Name = "BusStopPole",
					Size = Vector3.new(0.4, 8, 0.4),
					Position = Vector3.new(22.5, 4, z + dz),
					Color = Color3.fromRGB(60, 65, 70),
					Material = Enum.Material.CorrodedMetal,
					Parent = folder,
				})
			end
			lamp(folder, Vector3.new(24, 0, z - 8), Color3.fromRGB(200, 220, 255))
		elseif spot.kind == "Breakdown" then
			oldCar(folder, CFrame.new(26, 0.3, z + 12) * CFrame.Angles(0, math.rad(4), 0), Color3.fromRGB(70, 95, 120), false)
		elseif spot.kind == "Wreck" then
			oldCar(folder, CFrame.new(30, 0.3, z + 14) * CFrame.Angles(0, math.rad(-20), math.rad(4)), Color3.new(), true)
		end

		passengerSpawn(CFrame.new(18, 3, z) * CFrame.Angles(0, math.rad(90), 0))
	end
end

-- Text auf einer duennen Tafel, lesbar von -X (Strassenseite rechts)
local function textBoard(parent: Instance, pos: Vector3, size: Vector2, text: string, color: Color3, bg: Color3?)
	local board = part({
		Name = "TextBoard",
		Size = Vector3.new(0.1, size.Y, size.X),
		Position = pos,
		Color = bg or Color3.new(0, 0, 0),
		Transparency = if bg then 0 else 1,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Left
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0.3
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Font = Enum.Font.GothamBlack
	label.TextColor3 = color
	label.Text = text
	label.Parent = gui
	return board
end

-- Unsichtbarer Halter fuer einen ProximityPrompt
local function promptHolder(parent: Instance, pos: Vector3, action: string, object: string, hold: number): ProximityPrompt
	local holder = part({
		Name = "PromptHolder",
		Size = Vector3.new(1.5, 2, 1.5),
		Position = pos,
		Transparency = 1,
		CanCollide = false,
		Parent = parent,
	})
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = action
	prompt.ObjectText = object
	prompt.HoldDuration = hold
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = holder
	return prompt
end

-- Modell dunkler und kaputter machen (verlassene Orte)
local function decay(m: Instance)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Color = d.Color:Lerp(Color3.fromRGB(20, 18, 16), 0.45)
			if string.sub(d.Name, 1, 6) == "Light_" then
				d.Material = Enum.Material.SmoothPlastic
			elseif d.Name == "Glass" then
				d.Transparency = 0.85
			end
		end
	end
end

-- Werkstatt (offen mit Mechaniker, ab World.ABANDONED_Z verlassen) ----------------------
local workshopWorks = false -- in Chunks: meist wieder in Betrieb
local function buildWorkshop(z0: number, index: number)
	local folder = Instance.new("Folder")
	folder.Name = "Workshop" .. index
	folder.Parent = root
	local abandoned = z0 <= World.ABANDONED_Z and not workshopWorks
	keepClear(z0, 45, 14, 85)

	part({
		Name = "Lot",
		Size = Vector3.new(66, 0.36, 56),
		Position = Vector3.new(World.ROAD_WIDTH / 2 + 33.05, 0.18, z0),
		Color = if abandoned then Color3.fromRGB(60, 58, 54) else Color3.fromRGB(58, 58, 60),
		Material = if abandoned then Enum.Material.Cobblestone else Enum.Material.Asphalt,
		Parent = folder,
	})
	-- Gebaeude: Vorderseite (Tore) zeigt zur Strasse
	local building = placeProp("Workshop", folder, CFrame.new(53, 0.4, z0))
	if building then
		if abandoned then
			decay(building)
		end
	else
		part({
			Name = "WorkshopBox",
			Size = Vector3.new(22, 14, 34),
			Position = Vector3.new(53, 7.4, z0),
			Color = Color3.fromRGB(176, 168, 150),
			Material = Enum.Material.Concrete,
			Parent = folder,
		})
		part({
			Name = "WorkshopGate",
			Size = Vector3.new(0.2, 10, 10),
			Position = Vector3.new(41.9, 5.4, z0 - 9),
			Color = Color3.fromRGB(25, 25, 25),
			Parent = folder,
		})
	end
	textBoard(
		folder,
		Vector3.new(41.5, 12.4, z0 - 3),
		Vector2.new(19, 2.2),
		if abandoned then "W RKST TT  BR  DT" else "WERKSTATT BRANDT",
		if abandoned then Color3.fromRGB(120, 110, 100) else Color3.fromRGB(240, 235, 220)
	)

	if not abandoned then
		lamp(folder, Vector3.new(18, 0.4, z0 - 22), Color3.fromRGB(255, 200, 140))
		lamp(folder, Vector3.new(18, 0.4, z0 + 22), Color3.fromRGB(255, 200, 140))
		-- Reservekanister zum Kaufen
		local canPos = Vector3.new(37, 0.4, z0 + 13)
		if not placeProp("Canister", folder, CFrame.new(canPos) * CFrame.Angles(0, math.rad(20), 0)) then
			part({
				Name = "Canister",
				Size = Vector3.new(0.8, 1.5, 1.2),
				Position = canPos + Vector3.new(0, 0.75, 0),
				Color = Color3.fromRGB(150, 42, 32),
				Material = Enum.Material.Metal,
				Parent = folder,
			})
		end
		table.insert(World.canisterPrompts, promptHolder(folder, canPos + Vector3.new(0, 1, 0), "Kanister kaufen", "Reservekanister", 0.8))
		table.insert(World.repairPrompts, promptHolder(folder, canPos + Vector3.new(0, 1, 6), "Reparieren", "Werkstatt", 2))
		table.insert(World.tirePrompts, promptHolder(folder, canPos + Vector3.new(0, 1, -6), "Reifen kaufen", "Werkstatt", 0.8))
		table.insert(World.npcSpots, {
			role = "Mechaniker",
			name = "Mechaniker Brandt",
			cf = CFrame.lookAt(Vector3.new(36, 3.4, z0 + 5), Vector3.new(0, 3.4, z0 + 5)),
			hats = { "Cap" },
			lines = {
				"Reservekanister gibt's hier. Zwanzig Liter, fünfundzwanzig Dollar.",
				"Habt ihr eine Kamera über der Tür? Gut. Schaut drauf, bevor ihr wen reinlasst.",
				"Mein Kollege hat die Werkstatt am Brandgebiet. Hatte. Fahrt da nicht rein.",
			},
		})
	else
		-- Telefonzelle, die klingelt, und ein Mechaniker, den es nicht gibt
		if not placeProp("PhoneBooth", folder, CFrame.new(24, 0, z0 - 24)) then
			part({
				Name = "PhoneBoothBox",
				Size = Vector3.new(3.6, 8, 3.6),
				Position = Vector3.new(24, 4, z0 - 24),
				Color = Color3.fromRGB(35, 75, 130),
				Material = Enum.Material.Glass,
				Transparency = 0.4,
				Parent = folder,
			})
		end
		table.insert(World.phonePrompts, promptHolder(folder, Vector3.new(24, 3, z0 - 24), "Abheben", "Telefonzelle", 0.5))
		table.insert(World.npcSpots, {
			role = "Geist",
			name = "Mechaniker",
			cf = CFrame.lookAt(Vector3.new(46, 3.4, z0 - 9), Vector3.new(0, 3.4, z0 - 9)),
			pale = true,
			hats = { "Cap" },
			tell = "NoHead",
			vanish = true,
			lines = { "Wir haben geschlossen. Schon lange." },
		})
	end
end

-- Zeltplatz mit altem Wohnwagen ------------------------------------------------
local function buildCamp(z0: number)
	local folder = Instance.new("Folder")
	folder.Name = "Camp"
	folder.Parent = root
	keepClear(z0, 35, 14, 80)

	local camp = placeProp("Camp", folder, CFrame.new(40, 0, z0))
	local embers = if camp then partsWithPrefix(camp, "Ember") else {}
	if #embers == 0 then
		embers = {
			part({
				Name = "Fire",
				Size = Vector3.new(1.6, 0.4, 1.6),
				Position = Vector3.new(37, 0.2, z0),
				Color = Color3.fromRGB(255, 120, 40),
				Material = Enum.Material.Neon,
				CanCollide = false,
				Parent = folder,
			}),
		}
	end
	local fire = Instance.new("PointLight")
	fire.Color = Color3.fromRGB(255, 140, 60)
	fire.Range = 26
	fire.Brightness = 2.5
	fire.Shadows = true
	fire.Parent = embers[1]
	task.spawn(function()
		local r = Random.new(9)
		while fire.Parent do
			fire.Brightness = r:NextNumber(1.8, 3)
			task.wait(r:NextNumber(0.08, 0.2))
		end
	end)
	if not placeProp("Trailer", folder, CFrame.new(60, 0, z0 + 12) * CFrame.Angles(0, math.rad(200), 0)) then
		part({
			Name = "TrailerBox",
			Size = Vector3.new(7.6, 7, 16),
			CFrame = CFrame.new(60, 5, z0 + 12) * CFrame.Angles(0, math.rad(200), 0),
			Color = Color3.fromRGB(205, 198, 180),
			Parent = folder,
		})
	end
	sign(folder, CFrame.new(20, 8, z0 - 22) * CFrame.Angles(0, math.rad(-90), 0), "Zeltplatz Moorblick")
end

-- Hochsitz eines Jaegers ------------------------------------------------------------
local function buildHuntingStand(z0: number)
	local folder = Instance.new("Folder")
	folder.Name = "HuntingStand"
	folder.Parent = root
	keepClear(z0, 20, 14, 50)
	if not placeProp("HuntingStand", folder, CFrame.new(34, 0, z0)) then
		for _, off in { Vector3.new(-2, 0, -2), Vector3.new(2, 0, -2), Vector3.new(-2, 0, 2), Vector3.new(2, 0, 2) } do
			part({
				Name = "StandLeg",
				Size = Vector3.new(0.6, 11, 0.6),
				Position = Vector3.new(34, 5.5, z0) + off,
				Color = Color3.fromRGB(95, 65, 45),
				Material = Enum.Material.Wood,
				Parent = folder,
			})
		end
		part({
			Name = "StandCabin",
			Size = Vector3.new(5, 4, 5),
			Position = Vector3.new(34, 13, z0),
			Color = Color3.fromRGB(95, 65, 45),
			Material = Enum.Material.WoodPlanks,
			Parent = folder,
		})
	end
end

-- Stromleitung am linken Strassenrand ----------------------------------------------
local POLE_X = -26
local POLE_STEP = 160
local WIRE_POINTS = { Vector3.new(-3.2, 22.3, 0), Vector3.new(3.2, 22.3, 0), Vector3.new(0, 24.5, 0) }

local function wire(parent: Instance, a: Vector3, b: Vector3)
	-- zwei Stuecke mit Durchhang
	local mid = (a + b) / 2 - Vector3.new(0, 2, 0)
	for _, seg in { { a, mid }, { mid, b } } do
		local p0, p1 = seg[1], seg[2]
		part({
			Name = "Wire",
			Size = Vector3.new(0.12, 0.12, (p1 - p0).Magnitude),
			CFrame = CFrame.lookAt((p0 + p1) / 2, p1),
			Color = Color3.fromRGB(20, 20, 20),
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = parent,
		})
	end
end

local function buildPowerLine()
	local folder = Instance.new("Folder")
	folder.Name = "PowerLine"
	folder.Parent = root
	local first, last = math.min(-80, span.top - 10), span.bot + 10
	keepClear((first + last) / 2, (first - last) / 2 + 10, POLE_X - 4, POLE_X + 4)
	local prev: Vector3? = nil
	local z = first
	while z >= last do
		-- nicht in ein Flussbett stellen
		for _, rz in span.rivers do
			if math.abs(z - rz) < World.RIVER_GAP / 2 + 2 then
				z = rz - World.RIVER_GAP / 2 - 3
			end
		end
		local base = Vector3.new(POLE_X + RoadShape.x(z), RoadShape.y(z) * RoadShape.profile(math.abs(POLE_X)), z)
		if not placeProp("PowerPole", folder, CFrame.new(base)) then
			part({
				Name = "Pole",
				Size = Vector3.new(0.8, 24, 0.8),
				Position = base + Vector3.new(0, 12, 0),
				Color = Color3.fromRGB(95, 90, 85),
				Material = Enum.Material.Wood,
				Parent = folder,
			})
			part({
				Name = "Crossbar",
				Size = Vector3.new(8, 0.5, 0.45),
				Position = base + Vector3.new(0, 21.6, 0),
				Color = Color3.fromRGB(95, 65, 45),
				Material = Enum.Material.Wood,
				Parent = folder,
			})
		end
		if prev then
			for _, wp in WIRE_POINTS do
				wire(folder, prev + wp, base + wp)
			end
		end
		prev = base
		z -= POLE_STEP
	end
end

-- Rastplatz mit Tankstelle (index 1 = normal, 2 = heruntergekommen) --------------
local restShabby: boolean? = nil -- in Chunks: je nach Gegend
local function buildRestStop(z0: number, index: number)
	local stop = Instance.new("Folder")
	stop.Name = "RestStop" .. index
	stop.Parent = root
	local shabby = if restShabby ~= nil then restShabby else z0 <= World.SHABBY_Z
	keepClear(z0, 90, 0, 140)

	-- Parkplatz rechts neben der Strasse
	part({
		Name = "Lot",
		Size = Vector3.new(90, 0.36, 120),
		Position = Vector3.new(World.ROAD_WIDTH / 2 + 45.05, 0.18, z0),
		Color = if shabby then Color3.fromRGB(62, 60, 56) else Color3.fromRGB(55, 55, 58),
		Material = if shabby then Enum.Material.Cobblestone else Enum.Material.Asphalt,
		Parent = stop,
	})

	-- Tankstellen-Dach
	local canopy = part({
		Name = "Canopy",
		Size = Vector3.new(30, 1, 40),
		CFrame = CFrame.new(40, 16, z0) * CFrame.Angles(0, 0, if shabby then math.rad(3) else 0),
		Color = if shabby then Color3.fromRGB(70, 75, 60) else Color3.fromRGB(150, 30, 30),
		Material = if shabby then Enum.Material.CorrodedMetal else Enum.Material.Metal,
		Parent = stop,
	})
	local canopyPillars: { Part } = {}
	for _, off in { Vector3.new(-12, 0, -17), Vector3.new(12, 0, -17), Vector3.new(-12, 0, 17), Vector3.new(12, 0, 17) } do
		table.insert(canopyPillars, part({
			Name = "CanopyPillar",
			Size = Vector3.new(1, 16, 1),
			Position = Vector3.new(40, 8, z0) + off,
			Color = Color3.fromRGB(200, 200, 200),
			Material = if shabby then Enum.Material.CorrodedMetal else Enum.Material.Metal,
			Parent = stop,
		}))
	end
	-- Blender-Dach: die einfachen Teile bleiben unsichtbar (Kollision und Licht), das Modell ist die Optik
	local canopyModel = placeProp("GasCanopy", stop, CFrame.new(40, 0.4, z0))
	if canopyModel then
		canopy.Transparency = 1
		for _, p in canopyPillars do
			p.Transparency = 1
		end
		if shabby then
			decay(canopyModel)
		end
		textBoard(
			stop,
			Vector3.new(24.45, 16.4, z0),
			Vector2.new(13, 2),
			if shabby then "T NKST LLE" else "TANKSTELLE",
			if shabby then Color3.fromRGB(110, 40, 40) else Color3.fromRGB(170, 30, 30)
		)
	end
	local canopyLight = Instance.new("SurfaceLight")
	canopyLight.Face = Enum.NormalId.Bottom
	canopyLight.Range = 22
	canopyLight.Brightness = if shabby then 0.6 else 1.2
	canopyLight.Color = if shabby then Color3.fromRGB(200, 235, 210) else Color3.fromRGB(255, 240, 210)
	canopyLight.Parent = canopy
	if shabby then
		-- flackerndes Licht
		task.spawn(function()
			local rng = Random.new(5)
			while canopy.Parent do
				canopyLight.Enabled = rng:NextNumber() > 0.15
				task.wait(rng:NextNumber(0.05, 0.6))
			end
		end)
	end

	-- Zapfsaeule mit Tank-Prompt
	local pump = part({
		Name = "GasPump",
		Size = Vector3.new(3, 6, 2),
		Position = Vector3.new(34, 3.4, z0),
		Color = if shabby then Color3.fromRGB(120, 110, 95) else Color3.fromRGB(180, 170, 150),
		Material = Enum.Material.Metal,
		Parent = stop,
	})
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Tanken"
	prompt.ObjectText = "Zapfsäule"
	prompt.HoldDuration = 1
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = pump
	table.insert(World.gasPumpPrompts, prompt)
	table.insert(World.supplyPrompts, promptHolder(stop, Vector3.new(40, 2, z0 + 6), "Vorräte kaufen", "Tankstellen-Shop", 0.8))
	-- Blender-Zapfsaeule; die Graubox bleibt unsichtbar als Halter fuer den Prompt
	if placeProp("GasPump", stop, CFrame.new(34, 0.4, z0) * CFrame.Angles(0, math.rad(90), 0)) then
		pump.Transparency = 1
		pump.CanCollide = false
	end
	-- zweite Saeule (nur Kulisse) und Preismast an der Strasse
	local pump2 = placeProp("GasPump", stop, CFrame.new(46, 0.4, z0) * CFrame.Angles(0, math.rad(-90), 0))
	if pump2 and shabby then
		decay(pump2)
	end
	local priceSign = placeProp("GasSign", stop, CFrame.new(World.ROAD_WIDTH / 2 + 7, 0.4, z0 - 36))
	if priceSign and shabby then
		decay(priceSign)
	end

	-- Kleiner Laden (geschlossen, nur Kulisse)
	local shopModel = placeProp("GasShop", stop, CFrame.new(85, 0.4, z0 + 20))
	if shopModel and shabby then
		decay(shopModel)
	end
	local shopBox = part({
		Name = "Shop",
		Size = Vector3.new(30, 14, 26),
		Position = Vector3.new(85, 7.4, z0 + 20),
		Color = if shabby then Color3.fromRGB(95, 90, 80) else Color3.fromRGB(120, 110, 95),
		Material = Enum.Material.Brick,
		Parent = stop,
	})
	if shopModel then
		shopBox.Transparency = 1
	end
	local shopWindow = part({
		Name = "ShopWindow",
		Size = Vector3.new(0.2, 6, 14),
		Position = Vector3.new(69.9, 6, z0 + 20),
		Color = Color3.fromRGB(30, 35, 40),
		Material = Enum.Material.Glass,
		Transparency = if shabby then 0.6 else 0.3,
		Parent = stop,
	})
	if shopModel then
		shopWindow.Transparency = 1
		shopWindow.CanCollide = false
	end
	if shabby then
		-- Bretter vor dem Fenster
		for k = -1, 1 do
			part({
				Name = "Plank",
				Size = Vector3.new(0.3, 1, 15),
				CFrame = CFrame.new(69.6, 6 + k * 1.8, z0 + 20) * CFrame.Angles(math.rad(k * 6), 0, 0),
				Color = Color3.fromRGB(110, 85, 60),
				Material = Enum.Material.WoodPlanks,
				Parent = stop,
			})
		end
	end
	sign(
		stop,
		CFrame.new(70, 17, z0 + 20) * CFrame.Angles(0, math.rad(-90), 0),
		if shabby then "TANKSTELLE" else "TANKSTELLE  -  24h"
	)

	lamp(stop, Vector3.new(18, 0.4, z0 - 50), Color3.fromRGB(255, 190, 120))
	lamp(stop, Vector3.new(18, 0.4, z0 + 50), Color3.fromRGB(255, 190, 120))

	marker("RestStopCenter" .. index, CFrame.new(40, 2, z0))
	table.insert(World.npcSpots, {
		role = "Tankwart",
		name = if shabby then "Der alte Tankwart" else "Tankwart",
		cf = CFrame.lookAt(Vector3.new(37, 3.4, z0 + 7), Vector3.new(0, 3.4, z0 + 7)),
		pale = shabby, -- sieht unheimlich aus, ist aber ein Mensch (Kamera zeigt ihn normal)
		hats = { "Cap" },
		lines = if shabby
			then {
				"Volltanken? Hier tankt seit Wochen keiner mehr. Außer euch.",
				"Die Straße hört nicht auf. Sie hört nie auf.",
				"Ich seh blass aus, ich weiß. Schaut auf eure Kamera, wenn ihr mir nicht glaubt.",
			}
			else {
				"Zapfsäule ist offen. Bezahlt wird beim Zapfen.",
				"Nehmt nachts keine Fremden mit. Und wenn doch: erst auf den Bildschirm schauen.",
				"Die Werkstatt weiter vorn verkauft Kanister. Falls euch der Sprit ausgeht.",
			},
	})
end

-- See mit Steg, Bootshaus und Schilf (links der Strasse) -------------------------
local function buildLake(z0: number)
	local f = Instance.new("Folder")
	f.Name = "Lake"
	f.Parent = root
	keepClear(z0, 330, -420, -30)
	-- Wasser liegt knapp ueber dem Boden in einer Mulde aus dunklem Schlamm
	part({
		Name = "LakeBed",
		Size = Vector3.new(380, 0.3, 640),
		Position = Vector3.new(-230, 0.05, z0),
		Color = Color3.fromRGB(35, 40, 32),
		Material = Enum.Material.Mud,
		CanCollide = false,
		CastShadow = false,
		Parent = f,
	})
	part({
		Name = "Water",
		Size = Vector3.new(360, 0.2, 620),
		Position = Vector3.new(-232, 0.35, z0),
		Color = Color3.fromRGB(25, 40, 45),
		Material = Enum.Material.Glass,
		Reflectance = 0.35,
		Transparency = 0.1,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = f,
	})
	-- Ufer: Kies und Schilf rundherum
	local rng = Random.new(606)
	for i = 1, 160 do
		local t = i / 160 * math.pi * 2
		local x = -232 + math.cos(t) * 185 + rng:NextNumber(-6, 6)
		local z = z0 + math.sin(t) * 315 + rng:NextNumber(-6, 6)
		part({
			Name = "Reed",
			Size = Vector3.new(0.4, rng:NextNumber(3, 6), 0.4),
			CFrame = CFrame.new(x, 2, z) * CFrame.Angles(rng:NextNumber(-0.2, 0.2), 0, rng:NextNumber(-0.2, 0.2)),
			Color = Color3.fromRGB(110, 110, 70),
			Material = Enum.Material.Grass,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = f,
		})
	end
	-- Steg ins Wasser
	for i = 0, 13 do
		part({
			Name = "Plank",
			Size = Vector3.new(4.6, 0.3, 2.8),
			Position = Vector3.new(-54 - i * 3, 1.4, z0 - 20),
			Orientation = Vector3.new(0, 90, rng:NextNumber(-2, 2)),
			Color = Color3.fromRGB(95, 78, 60),
			Material = Enum.Material.WoodPlanks,
			Parent = f,
		})
		if i % 3 == 0 then
			for _, dz in { -2.2, 2.2 } do
				part({
					Name = "Pile",
					Size = Vector3.new(0.6, 3, 0.6),
					Position = Vector3.new(-54 - i * 3, 0.2, z0 - 20 + dz),
					Color = Color3.fromRGB(60, 50, 40),
					Material = Enum.Material.Wood,
					Parent = f,
				})
			end
		end
	end
	-- Ruderboot am Steg
	if not placeProp("Boat", f, CFrame.new(-84, 0.1, z0 - 27) * CFrame.Angles(0, 0.3, 0)) then
	part({
		Name = "Boat",
		Size = Vector3.new(4, 1.4, 10),
		CFrame = CFrame.new(-84, 0.7, z0 - 27) * CFrame.Angles(0, 0.3, math.rad(6)),
		Color = Color3.fromRGB(110, 60, 45),
		Material = Enum.Material.WoodPlanks,
		CanCollide = false,
		Parent = f,
	})
	end
	-- Bootshaus
	local hx, hz = -50, z0 + 30
	for _, w in {
		{ Vector3.new(14, 9, 0.6), Vector3.new(hx, 4.5, hz - 8) },
		{ Vector3.new(14, 9, 0.6), Vector3.new(hx, 4.5, hz + 8) },
		{ Vector3.new(0.6, 9, 16), Vector3.new(hx - 7, 4.5, hz) },
	} do
		part({
			Name = "BoathouseWall",
			Size = w[1],
			Position = w[2],
			Color = Color3.fromRGB(70, 58, 48),
			Material = Enum.Material.WoodPlanks,
			Parent = f,
		})
	end
	part({
		Name = "BoathouseRoof",
		Size = Vector3.new(16, 0.6, 19),
		CFrame = CFrame.new(hx, 9.6, hz) * CFrame.Angles(0, 0, math.rad(12)),
		Color = Color3.fromRGB(50, 45, 42),
		Material = Enum.Material.CorrodedMetal,
		Parent = f,
	})
	lamp(f, Vector3.new(-40, 0, z0 - 20), Color3.fromRGB(150, 190, 255))
end

-- Geisterdorf: Reihe verfallener Haeuser beidseits der Strasse --------------------
local function house(parent: Instance, base: CFrame, w: number, d: number, h: number, rng: Random, ruined: boolean)
	local variant = if ruined then "House_Ruin" elseif rng:NextNumber() < 0.5 then "House_A" else "House_B"
	if placeProp(variant, parent, base) then
		return
	end
	local wallColor = Color3.fromRGB(rng:NextInteger(90, 130), rng:NextInteger(80, 110), rng:NextInteger(70, 95))
	local walls = {
		{ Vector3.new(w, h, 0.8), Vector3.new(0, h / 2, -d / 2) },
		{ Vector3.new(0.8, h, d), Vector3.new(-w / 2, h / 2, 0) },
		{ Vector3.new(0.8, h, d), Vector3.new(w / 2, h / 2, 0) },
	}
	for _, wl in walls do
		part({
			Name = "Wall",
			Size = wl[1],
			CFrame = base * CFrame.new(wl[2]),
			Color = wallColor,
			Material = Enum.Material.Brick,
			Parent = parent,
		})
	end
	-- Front mit Tuerloch und Fenstern (zur Strasse)
	local side = (w - 4) / 2
	for _, sx in { -1, 1 } do
		part({
			Name = "Front",
			Size = Vector3.new(side, h, 0.8),
			CFrame = base * CFrame.new(sx * (2 + side / 2), h / 2, d / 2),
			Color = wallColor,
			Material = Enum.Material.Brick,
			Parent = parent,
		})
		part({
			Name = "Window",
			Size = Vector3.new(2.4, 2.4, 0.3),
			CFrame = base * CFrame.new(sx * (2 + side / 2), h * 0.55, d / 2 + 0.3),
			Color = if rng:NextNumber() < 0.15 then Color3.fromRGB(255, 190, 110) else Color3.fromRGB(15, 15, 18),
			Material = if rng:NextNumber() < 0.15 then Enum.Material.Neon else Enum.Material.Glass,
			CanCollide = false,
			Parent = parent,
		})
	end
	part({
		Name = "Lintel",
		Size = Vector3.new(4, h - 7, 0.8),
		CFrame = base * CFrame.new(0, 7 + (h - 7) / 2, d / 2),
		Color = wallColor,
		Material = Enum.Material.Brick,
		Parent = parent,
	})
	if not ruined then
		for _, sx in { -1, 1 } do
			part({
				Name = "Roof",
				Size = Vector3.new(w / 2 + 1.5, 0.6, d + 2),
				CFrame = base * CFrame.new(sx * w / 4, h + w / 8, 0) * CFrame.Angles(0, 0, sx * -math.rad(30)),
				Color = Color3.fromRGB(70, 40, 35),
				Material = Enum.Material.Slate,
				Parent = parent,
			})
		end
	else
		-- Eingestuerzt: Balken und Schutt
		for _ = 1, 5 do
			part({
				Name = "Beam",
				Size = Vector3.new(0.6, 0.6, rng:NextNumber(6, 11)),
				CFrame = base * CFrame.new(rng:NextNumber(-w / 3, w / 3), rng:NextNumber(1, h * 0.8), rng:NextNumber(-d / 3, d / 3))
					* CFrame.Angles(rng:NextNumber(-0.8, 0.8), rng:NextNumber(0, 3), rng:NextNumber(-0.5, 0.5)),
				Color = Color3.fromRGB(45, 35, 28),
				Material = Enum.Material.Wood,
				Parent = parent,
			})
		end
		part({
			Name = "Rubble",
			Size = Vector3.new(w * 0.7, 1.4, d * 0.6),
			CFrame = base * CFrame.new(0, 0.5, 0) * CFrame.Angles(0, 0, 0.05),
			Color = wallColor:Lerp(Color3.new(0.2, 0.2, 0.2), 0.4),
			Material = Enum.Material.Slate,
			Parent = parent,
		})
	end
end

-- Kleiner Teich neben der Strasse (Wasser, Schlamm, Schilf, Steine, manchmal Steg)
local function buildPond(z0: number, side: number, seed: number)
	local rng = Random.new(seed)
	local f = Instance.new("Folder")
	f.Name = "Pond"
	f.Parent = root
	local r = rng:NextNumber(26, 48)
	local cx = side * (r + rng:NextNumber(34, 60))
	local xa, xb = math.min(cx - r - 8, cx + r + 8), math.max(cx - r - 8, cx + r + 8)
	keepClear(z0, r * 0.85 + 8, xa, xb)
	local d = r * 2
	local sy = rng:NextNumber(0.7, 1.0)
	part({
		Name = "PondBed",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.3, d * 1.12, d * 1.12 * sy),
		CFrame = CFrame.new(cx, 0.05, z0) * CFrame.Angles(0, 0, math.pi / 2),
		Color = Color3.fromRGB(45, 42, 33),
		Material = Enum.Material.Mud,
		CanCollide = false,
		CastShadow = false,
		Parent = f,
	})
	part({
		Name = "Water",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.2, d, d * sy),
		CFrame = CFrame.new(cx, 0.35, z0) * CFrame.Angles(0, 0, math.pi / 2),
		Color = Color3.fromRGB(32, 62, 70),
		Material = Enum.Material.Glass,
		Reflectance = 0.3,
		Transparency = 0.15,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = f,
	})
	for i = 1, 70 do
		local t = rng:NextNumber(0, math.pi * 2)
		local rr = r * rng:NextNumber(0.95, 1.12)
		local x, z = cx + math.cos(t) * rr, z0 + math.sin(t) * rr * sy
		if rng:NextNumber() < 0.7 then
			part({
				Name = "Reed",
				Size = Vector3.new(0.35, rng:NextNumber(3, 6), 0.35),
				CFrame = CFrame.new(x, 2.2, z) * CFrame.Angles(rng:NextNumber(-0.2, 0.2), 0, rng:NextNumber(-0.2, 0.2)),
				Color = Color3.fromRGB(110, 112, 70),
				Material = Enum.Material.Grass,
				CanCollide = false,
				CanQuery = false,
				CastShadow = false,
				Parent = f,
			})
		else
			local sz = rng:NextNumber(1, 2.6)
			part({
				Name = "Stone",
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(sz * 1.3, sz, sz),
				CFrame = CFrame.new(x, sz * 0.3, z) * CFrame.Angles(0, rng:NextNumber(0, 6), 0),
				Color = Color3.fromRGB(95, 92, 88),
				Material = Enum.Material.Slate,
				Parent = f,
			})
		end
	end
	-- Seerosen
	for _ = 1, 14 do
		local t = rng:NextNumber(0, math.pi * 2)
		local rr = r * rng:NextNumber(0.1, 0.8)
		part({
			Name = "LilyPad",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.1, rng:NextNumber(1.6, 3), rng:NextNumber(1.6, 3)),
			CFrame = CFrame.new(cx + math.cos(t) * rr, 0.5, z0 + math.sin(t) * rr * sy) * CFrame.Angles(0, 0, math.pi / 2),
			Color = Color3.fromRGB(55, 95, 48),
			Material = Enum.Material.Grass,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = f,
		})
	end
	-- Steg zum Strassenrand
	if rng:NextNumber() < 0.5 then
		for i = 0, 6 do
			part({
				Name = "Plank",
				Size = Vector3.new(4.4, 0.3, 2.8),
				Position = Vector3.new(cx - side * (r - 2 - i * 3), 1.2, z0),
				Orientation = Vector3.new(0, 90, 0),
				Color = Color3.fromRGB(95, 78, 60),
				Material = Enum.Material.WoodPlanks,
				Parent = f,
			})
		end
	end
end

-- Landmarken gegen Langeweile: Windmuehle, Brunnen, Heuhaufen, Vogelscheuche, Steinkreis
local function buildLandmark(z0: number, side: number, seed: number)
	local rng = Random.new(seed)
	local f = Instance.new("Folder")
	f.Name = "Landmark"
	f.Parent = root
	local x = side * rng:NextNumber(45, 75)
	keepClear(z0, 22, math.min(x, x) - 22, x + 22)
	local pick = rng:NextInteger(1, 5)
	local wood, stone = Color3.fromRGB(80, 62, 45), Color3.fromRGB(120, 116, 108)
	if pick == 1 then
		-- Windmuehle
		part({ Name = "MillBase", Shape = Enum.PartType.Cylinder, Size = Vector3.new(22, 11, 11), CFrame = CFrame.new(x, 11, z0) * CFrame.Angles(0, 0, math.pi / 2), Color = stone, Material = Enum.Material.Brick, Parent = f })
		part({ Name = "MillTop", Shape = Enum.PartType.Cylinder, Size = Vector3.new(4, 12, 12), CFrame = CFrame.new(x, 24, z0) * CFrame.Angles(0, 0, math.pi / 2), Color = Color3.fromRGB(80, 55, 40), Material = Enum.Material.Wood, Parent = f })
		for i = 0, 3 do
			local a = i * math.pi / 2 + rng:NextNumber(0, 1)
			part({ Name = "Blade", Size = Vector3.new(1, 22, 0.4), CFrame = CFrame.new(x, 20, z0 - 6.3) * CFrame.Angles(0, 0, a) * CFrame.new(0, 11, 0), Color = Color3.fromRGB(150, 135, 110), Material = Enum.Material.WoodPlanks, CanCollide = false, Parent = f })
		end
	elseif pick == 2 then
		-- Brunnen
		part({ Name = "WellRing", Shape = Enum.PartType.Cylinder, Size = Vector3.new(3, 6, 6), CFrame = CFrame.new(x, 1.5, z0) * CFrame.Angles(0, 0, math.pi / 2), Color = stone, Material = Enum.Material.Cobblestone, Parent = f })
		for _, dx in { -2.6, 2.6 } do
			part({ Name = "WellPost", Size = Vector3.new(0.6, 7, 0.6), Position = Vector3.new(x + dx, 5, z0), Color = wood, Material = Enum.Material.Wood, Parent = f })
		end
		part({ Name = "WellRoof", Size = Vector3.new(7, 0.5, 4.5), CFrame = CFrame.new(x, 8.6, z0) * CFrame.Angles(0, 0, 0), Color = Color3.fromRGB(70, 50, 38), Material = Enum.Material.Wood, Parent = f })
	elseif pick == 3 then
		-- Heuhaufen
		for _ = 1, rng:NextInteger(3, 6) do
			local s = rng:NextNumber(5, 8)
			part({ Name = "Haystack", Shape = Enum.PartType.Ball, Size = Vector3.new(s, s * 0.85, s), Position = Vector3.new(x + rng:NextNumber(-12, 12), s * 0.3, z0 + rng:NextNumber(-12, 12)), Color = Color3.fromRGB(176, 150, 78), Material = Enum.Material.Grass, Parent = f })
		end
	elseif pick == 4 then
		-- Vogelscheuche
		part({ Name = "ScarePost", Size = Vector3.new(0.5, 8, 0.5), Position = Vector3.new(x, 4, z0), Color = wood, Material = Enum.Material.Wood, Parent = f })
		part({ Name = "ScareArms", Size = Vector3.new(6, 0.5, 0.5), Position = Vector3.new(x, 6.2, z0), Orientation = Vector3.new(0, 0, rng:NextNumber(-8, 8)), Color = wood, Material = Enum.Material.Wood, Parent = f })
		part({ Name = "ScareBody", Size = Vector3.new(2.4, 3.2, 1.2), Position = Vector3.new(x, 5.2, z0), Color = Color3.fromRGB(90, 70, 50), Material = Enum.Material.Fabric, CanCollide = false, Parent = f })
		part({ Name = "ScareHead", Shape = Enum.PartType.Ball, Size = Vector3.new(1.8, 1.8, 1.8), Position = Vector3.new(x, 7.6, z0), Color = Color3.fromRGB(180, 150, 90), Material = Enum.Material.Fabric, CanCollide = false, Parent = f })
	else
		-- Steinkreis
		for i = 1, 9 do
			local a = i / 9 * math.pi * 2
			local h = rng:NextNumber(4, 8)
			part({ Name = "Menhir", Size = Vector3.new(rng:NextNumber(1.6, 2.6), h, rng:NextNumber(1.2, 2)), CFrame = CFrame.new(x + math.cos(a) * 11, h / 2 - 0.3, z0 + math.sin(a) * 11) * CFrame.Angles(rng:NextNumber(-0.06, 0.06), a, rng:NextNumber(-0.06, 0.06)), Color = Color3.fromRGB(100, 98, 92), Material = Enum.Material.Slate, Parent = f })
		end
	end
end

-- Mehr Umgebung am Strassenrand: Scheunen, Silos, Wasserturm, Werbetafeln, Traktoren,
-- Zaeune, Briefkaesten, Heuballen (Blender-Modelle, sonst einfache Ersatzteile)
local ROADSIDE_BY_REGION: { [string]: { string } } = {
	Darkwood = { "Fence", "Billboard", "Mailbox", "Bale" },
	Birches = { "Barn", "Fence", "Bale", "Mailbox", "Tractor", "Billboard" },
	Autumn = { "Barn", "Silo", "Fence", "Bale", "Tractor", "Mailbox" },
	Moor = { "Fence", "Bale", "Billboard" },
	Burnt = { "Billboard", "Tractor", "WaterTower" },
	Highlands = { "Fence", "WaterTower", "Billboard", "Tractor" },
	Lakeside = { "Barn", "Fence", "Mailbox", "Billboard", "Bale" },
	Ghosttown = { "WaterTower", "Billboard", "Silo", "Mailbox", "Tractor" },
}
-- Bauernhof: Hof (Scheune, Silo, Haus, Traktor, Ballen) mit richtigen Feldern (Furchen, Pflanzen, Zaun, Vogelscheuche) ---
local FARM_CROPS = {
	{ name = "Corn", color = Color3.fromRGB(140, 125, 70), h = 3.2 },
	{ name = "Wheat", color = Color3.fromRGB(190, 160, 80), h = 1.6 },
	{ name = "Beet", color = Color3.fromRGB(60, 92, 42), h = 1.1 },
	{ name = "Dead", color = Color3.fromRGB(88, 72, 50), h = 0.9 },
}
local FARM_FARMERS = {
	Birches = 0.7, Autumn = 0.75, Lakeside = 0.6, Ghosttown = 0.45, Highlands = 0.3, Darkwood = 0.2, Moor = 0.15,
}

local function buildFarm(z0: number, side: number, seed: number)
	local rng = Random.new(seed)
	local f = Instance.new("Folder")
	f.Name = "Farm"
	f.Parent = root
	local function X(u: number): number
		return side * (World.ROAD_WIDTH / 2 + u)
	end
	local lo, hi = X(6), X(250)
	keepClear(z0 - 35, 125, math.min(lo, hi), math.max(lo, hi))
	local facing = CFrame.Angles(0, side * math.pi / 2, 0)
	local soil = Color3.fromRGB(72, 54, 38)

	-- Zufahrt und Hofflaeche
	part({ Name = "Driveway", Size = Vector3.new(66, 0.3, 11), Position = Vector3.new(X(33), 0.15, z0), Color = Color3.fromRGB(96, 84, 66), Material = Enum.Material.Ground, CanCollide = false, Parent = f })
	part({ Name = "Yard", Size = Vector3.new(60, 0.3, 80), Position = Vector3.new(X(92), 0.15, z0 - 6), Color = Color3.fromRGB(88, 76, 58), Material = Enum.Material.Ground, CanCollide = false, Parent = f })

	-- Felder
	local fields = {
		{ u = 185, dz = -62, w = 90, d = 72 },
		{ u = 185, dz = 22, w = 90, d = 84 },
		{ u = 92, dz = -104, w = 64, d = 56 },
	}
	for _, fd in fields do
		local crop = FARM_CROPS[rng:NextInteger(1, #FARM_CROPS)]
		local cx, cz = X(fd.u), z0 + fd.dz
		part({ Name = "FieldSoil", Size = Vector3.new(fd.w, 0.3, fd.d), Position = Vector3.new(cx, 0.15, cz), Color = soil, Material = Enum.Material.Mud, CanCollide = false, Parent = f })
		local rows = math.floor(fd.d / 5)
		for r = 0, rows - 1 do
			local rz = cz - fd.d / 2 + 3 + r * 5
			part({ Name = "Row_" .. crop.name, Size = Vector3.new(fd.w - 4, crop.h, 1.8), Position = Vector3.new(cx, crop.h / 2 + 0.2, rz), Color = crop.color, Material = if crop.name == "Dead" then Enum.Material.Sand else Enum.Material.Grass, CanCollide = false, Parent = f })
			if (crop.name == "Corn" or crop.name == "Wheat") and templates[crop.name] and r % 3 == 1 then
				for k = 0, math.floor((fd.w - 10) / 22) do
					local list = templates[crop.name]
					placeTemplate(f, list[rng:NextInteger(1, #list)], Vector3.new(cx - fd.w / 2 + 6 + k * 22 + rng:NextNumber(-1, 1), 0, rz), rng, rng:NextNumber(0.9, 1.2))
				end
			end
		end
		-- Vogelscheuche mitten im Feld
		local sc = templates["Scarecrow"]
		if sc then
			placeTemplate(f, sc[rng:NextInteger(1, #sc)], Vector3.new(cx + rng:NextNumber(-12, 12), 0, cz + rng:NextNumber(-8, 8)), rng, rng:NextNumber(1, 1.3))
		else
			part({ Name = "ScarePost", Size = Vector3.new(0.5, 8, 0.5), Position = Vector3.new(cx, 4, cz), Color = Color3.fromRGB(70, 52, 38), Material = Enum.Material.Wood, Parent = f })
			part({ Name = "ScareArms", Size = Vector3.new(6, 0.5, 0.5), Position = Vector3.new(cx, 6.2, cz), Color = Color3.fromRGB(70, 52, 38), Material = Enum.Material.Wood, CanCollide = false, Parent = f })
		end
		-- Knochen am Feldrand
		if templates["Bones"] and rng:NextNumber() < 0.6 then
			local bl = templates["Bones"]
			placeTemplate(f, bl[rng:NextInteger(1, #bl)], Vector3.new(cx + rng:NextNumber(-fd.w / 3, fd.w / 3), 0, cz + fd.d / 2 + 2), rng, 1)
		end
		-- Zaun an der Strassenseite des Feldes
		for k = 0, math.floor(fd.d / 8) - 1 do
			placeProp("Fence", f, CFrame.new(X(fd.u - fd.w / 2 - 2), 0, cz - fd.d / 2 + 4 + k * 8) * CFrame.Angles(0, side * math.pi / 2, 0))
		end
	end

	-- Hofgebaeude
	local barnCF = CFrame.new(X(88), 0, z0 - 24) * facing
	if not placeProp("Barn", f, barnCF) then
		part({ Name = "BarnWalls", Size = Vector3.new(26, 14, 20), CFrame = CFrame.new(X(88), 7, z0 - 24), Color = Color3.fromRGB(128, 44, 36), Material = Enum.Material.WoodPlanks, Parent = f })
		part({ Name = "BarnRoof", Size = Vector3.new(28, 1.2, 22), CFrame = CFrame.new(X(88), 14.6, z0 - 24), Color = Color3.fromRGB(80, 80, 84), Material = Enum.Material.CorrodedMetal, Parent = f })
	end
	if not placeProp("Silo", f, CFrame.new(X(112), 0, z0 - 28) * facing) then
		part({ Name = "SiloBody", Shape = Enum.PartType.Cylinder, Size = Vector3.new(32, 11, 11), CFrame = CFrame.new(X(112), 16, z0 - 28) * CFrame.Angles(0, 0, math.pi / 2), Color = Color3.fromRGB(150, 150, 146), Material = Enum.Material.Concrete, Parent = f })
	end
	house(f, CFrame.new(X(74), 0, z0 + 26) * facing, 16, 14, 9, rng, rng:NextNumber() < 0.5)
	placeProp("Tractor", f, CFrame.new(X(60), 0, z0 - 10) * CFrame.Angles(0, side * math.pi / 2 + rng:NextNumber(-0.6, 0.6), 0))
	for _ = 1, rng:NextInteger(2, 5) do
		placeProp("Bale", f, CFrame.new(X(rng:NextNumber(60, 110)), 0, z0 + rng:NextNumber(40, 60)) * CFrame.Angles(0, rng:NextNumber(0, 3), 0))
	end
	if rng:NextNumber() < 0.5 then
		placeProp("WaterTower", f, CFrame.new(X(126), 0, z0 + 30) * facing)
	end
	placeProp("Mailbox", f, CFrame.new(X(6), 0, z0 - 9) * facing)
	if templates["Gnarled"] then
		local gl = templates["Gnarled"]
		placeTemplate(f, gl[rng:NextInteger(1, #gl)], Vector3.new(X(60), 0, z0 + 44), rng, 1.1)
	end
	-- Hof-Lampe, schwaches kaltes Licht
	local lampPart = part({ Name = "FarmLamp", Size = Vector3.new(0.6, 9, 0.6), Position = Vector3.new(X(70), 4.5, z0 - 4), Color = Color3.fromRGB(50, 44, 38), Material = Enum.Material.Wood, Parent = f })
	local pl = Instance.new("PointLight")
	pl.Color = Color3.fromRGB(255, 200, 120)
	pl.Range = 36
	pl.Brightness = 1.4
	pl.Parent = lampPart
end

local function buildRoadsideProps(zTop: number, zBot: number, seed: number)
	local rng = Random.new(seed)
	local f = Instance.new("Folder")
	f.Name = "RoadsideProps"
	f.Parent = root
	local z = zTop - 80
	while z > zBot + 80 do
		local region = Regions.at(z)
		local list = ROADSIDE_BY_REGION[region.id] or { "Fence", "Billboard", "Bale" }
		local kind = list[rng:NextInteger(1, #list)]
		local side = if rng:NextNumber() < 0.5 then -1 else 1
		local x = side * (World.ROAD_WIDTH / 2 + rng:NextNumber(14, 55))
		local yaw = side * math.pi / 2 + rng:NextNumber(-0.15, 0.15)
		local big = kind == "Barn" or kind == "Silo" or kind == "WaterTower" or kind == "Billboard"
		if big then
			x = side * (World.ROAD_WIDTH / 2 + rng:NextNumber(30, 80))
		end
		if isClear(x, z) then
			if kind == "Fence" then
				for k = 0, rng:NextInteger(3, 8) do
					placeProp("Fence", f, CFrame.new(x, 0, z - k * 8) * CFrame.Angles(0, side * math.pi / 2, 0))
				end
			elseif kind == "Mailbox" then
				placeProp("Mailbox", f, CFrame.new(side * (World.ROAD_WIDTH / 2 + 8), 0, z) * CFrame.Angles(0, yaw, 0))
			elseif kind == "Bale" then
				for _ = 1, rng:NextInteger(1, 4) do
					placeProp("Bale", f, CFrame.new(x + rng:NextNumber(-6, 6), 0, z + rng:NextNumber(-8, 8)) * CFrame.Angles(0, rng:NextNumber(0, 3), 0))
				end
			else
				if not placeProp(kind, f, CFrame.new(x, 0, z) * CFrame.Angles(0, yaw, 0)) then
					if kind == "Billboard" then
						for _, dx in { -5, 5 } do
							part({ Name = "BillboardPost", Size = Vector3.new(0.5, 9, 0.5), CFrame = CFrame.new(x, 4.5, z) * CFrame.Angles(0, yaw, 0) * CFrame.new(dx, 0, 0), Color = Color3.fromRGB(100, 104, 104), Material = Enum.Material.Metal, Parent = f })
						end
						part({ Name = "BillboardBoard", Size = Vector3.new(13, 6, 0.4), CFrame = CFrame.new(x, 8.5, z) * CFrame.Angles(0, yaw, 0), Color = Color3.fromRGB(190, 180, 140), Material = Enum.Material.SmoothPlastic, Parent = f })
					elseif kind == "Barn" then
						part({ Name = "BarnBody", Size = Vector3.new(14, 7, 22), CFrame = CFrame.new(x, 3.5, z) * CFrame.Angles(0, yaw, 0), Color = Color3.fromRGB(128, 44, 36), Material = Enum.Material.WoodPlanks, Parent = f })
					elseif kind == "Silo" then
						part({ Name = "SiloBody", Shape = Enum.PartType.Cylinder, Size = Vector3.new(10, 6.4, 6.4), CFrame = CFrame.new(x, 5, z) * CFrame.Angles(0, 0, math.pi / 2), Color = Color3.fromRGB(135, 140, 140), Material = Enum.Material.CorrodedMetal, Parent = f })
					elseif kind == "WaterTower" then
						part({ Name = "TowerTank", Shape = Enum.PartType.Cylinder, Size = Vector3.new(4.6, 8.4, 8.4), CFrame = CFrame.new(x, 15.5, z) * CFrame.Angles(0, 0, math.pi / 2), Color = Color3.fromRGB(95, 55, 35), Material = Enum.Material.CorrodedMetal, Parent = f })
						for _, dx in { -3, 3 } do
							for _, dz in { -3, 3 } do
								part({ Name = "TowerLeg", Size = Vector3.new(0.4, 13, 0.4), Position = Vector3.new(x + dx, 6.5, z + dz), Color = Color3.fromRGB(110, 115, 115), Material = Enum.Material.Metal, Parent = f })
							end
						end
					end
				end
			end
			keepClear(z, 14, x - 12, x + 12)
		end
		z -= rng:NextNumber(200, 420) -- viel freie Landschaft zwischen den Props
	end
end

local function buildTown(z0: number)
	local f = Instance.new("Folder")
	f.Name = "Ghosttown"
	f.Parent = root
	local rng = Random.new(1313)
	keepClear(z0, 260, -80, 80)
	sign(root, CFrame.new(24, 8, z0 + 270), "ALT-HOLLEN  -  Einw. 0")
	local z = z0 + 230
	while z > z0 - 230 do
		for _, side in { -1, 1 } do
			if rng:NextNumber() < 0.8 then
				local w, d, h = rng:NextNumber(14, 22), rng:NextNumber(12, 18), rng:NextNumber(10, 15)
				local x = side * (World.ROAD_WIDTH / 2 + 14 + d / 2 + rng:NextNumber(0, 8))
				local base = CFrame.new(x, 0, z) * CFrame.Angles(0, if side > 0 then math.rad(90) else math.rad(-90), 0)
				house(f, base, w, d, h, rng, rng:NextNumber() < 0.35)
				-- Gartenzaun vorne
				if rng:NextNumber() < 0.5 then
					part({
						Name = "PicketFence",
						Size = Vector3.new(0.3, 2.4, w + 4),
						Position = Vector3.new(side * (World.ROAD_WIDTH / 2 + 10), 1.2, z),
						Color = Color3.fromRGB(180, 175, 160),
						Material = Enum.Material.WoodPlanks,
						Transparency = 0.1,
						Parent = f,
					})
				end
			end
		end
		z -= rng:NextNumber(30, 44)
	end
	-- Gehwege und Laternen
	for _, side in { -1, 1 } do
		part({
			Name = "Sidewalk",
			Size = Vector3.new(4, 0.5, 520),
			Position = Vector3.new(side * (World.ROAD_WIDTH / 2 + 7.5), 0.25, z0),
			Color = Color3.fromRGB(120, 118, 112),
			Material = Enum.Material.Concrete,
			Parent = f,
		})
	end
	for zz = z0 + 220, z0 - 220, -90 do
		lamp(f, Vector3.new(World.ROAD_WIDTH / 2 + 9, 0.5, zz), Color3.fromRGB(255, 170, 90))
	end
	-- Kirche am Ortsende
	local cz = z0 - 200
	if not placeProp("Church", f, CFrame.new(-56, 0, cz)) then
	part({ Name = "Church", Size = Vector3.new(22, 16, 34), Position = Vector3.new(-56, 8, cz), Color = Color3.fromRGB(150, 145, 135), Material = Enum.Material.Cobblestone, Parent = f })
	part({ Name = "Tower", Size = Vector3.new(9, 30, 9), Position = Vector3.new(-56, 15, cz + 20), Color = Color3.fromRGB(140, 135, 125), Material = Enum.Material.Cobblestone, Parent = f })
	part({ Name = "Spire", Size = Vector3.new(7, 12, 7), CFrame = CFrame.new(-56, 36, cz + 20) * CFrame.Angles(0, math.rad(45), 0), Color = Color3.fromRGB(50, 50, 55), Material = Enum.Material.Slate, Parent = f })
	end
	part({ Name = "BellLight", Size = Vector3.new(2, 3, 0.3), Position = Vector3.new(-56, 24, cz + 24.6), Color = Color3.fromRGB(255, 80, 60), Material = Enum.Material.Neon, CanCollide = false, Parent = f })
	-- Friedhof
	for i = 0, 17 do
		part({
			Name = "Grave",
			Size = Vector3.new(0.6, rng:NextNumber(2, 3.4), 2),
			CFrame = CFrame.new(-34 - (i % 6) * 5, 1, cz - 30 - math.floor(i / 6) * 6) * CFrame.Angles(0, 0, rng:NextNumber(-0.15, 0.15)),
			Color = Color3.fromRGB(110, 110, 108),
			Material = Enum.Material.Slate,
			Parent = f,
		})
	end
end

-- Verschiebt alles, was bei x=0 gerade gebaut wurde, passend zum Streckenverlauf:
-- seitlich um RoadShape.x(z), in der Hoehe um RoadShape.y(z) * Gelaendeprofil(|x|).
-- Fahrbahn-Details (RoadWear, Mittelstreifen) werden zusaetzlich mit der Strasse gekippt.
local function bendWorld(container: Instance)
	for _, d in container:GetDescendants() do
		if not d:IsA("BasePart") or d:GetAttribute("Bent") then
			continue
		end
		local name = d.Name
		if string.sub(name, 1, 7) == "Ground_" or name == "Wall" or name == "Hill" or d:FindFirstAncestor("PowerLine") then
			continue
		end
		local cf = d.CFrame
		local pos = cf.Position
		local dx, hy = RoadShape.x(pos.Z), RoadShape.y(pos.Z)
		if dx == 0 and hy == 0 then
			continue
		end
		local dy = hy * RoadShape.profile(math.abs(pos.X))
		local parent = d.Parent
		local onRoad = name == "LaneMark" or (parent ~= nil and parent.Name == "RoadWear")
		if onRoad then
			d.CFrame = CFrame.new(pos + Vector3.new(dx, dy, 0)) * RoadShape.tilt(pos.Z) * cf.Rotation
		else
			d.CFrame = cf + Vector3.new(dx, dy, 0)
		end
	end
end

function World.init()
	-- Reste der Studio-Vorlage "Baseplate" stoeren: zweiter Spawnpunkt am Ursprung,
	-- Bodenplatte ueberschneidet sich mit dem Wohnmobil und zerlegt es beim Start.
	for _, name in { "Baseplate", "SpawnLocation" } do
		local leftover = Workspace:FindFirstChild(name)
		if leftover and leftover:IsA("BasePart") then
			leftover:Destroy()
		end
	end

	root = Instance.new("Folder")
	root.Name = "World"
	markers = Instance.new("Folder")
	markers.Name = "Markers"
	markers.Parent = root

	-- Streckenmarken fuer die Routenleiste im HUD (Client liest das Attribut)
	do
		local marks: { { z: number, k: string } } = {}
		for _, z in World.REST_STOPS do
			table.insert(marks, { z = z, k = "fuel" })
		end
		for _, z in World.WORKSHOPS do
			table.insert(marks, { z = z, k = "repair" })
		end
		for _, sp in PASSENGER_SPOTS do
			table.insert(marks, { z = sp.z, k = "bus" })
		end
		for _, z in World.RIVERS do
			table.insert(marks, { z = z, k = "river" })
		end
		table.insert(marks, { z = World.CAMP_Z, k = "camp" })
		table.insert(marks, { z = World.HUNTING_STAND_Z, k = "stand" })
		table.insert(marks, { z = World.LAKE_Z, k = "lake" })
		table.insert(marks, { z = World.TOWN_Z, k = "town" })
		game:GetService("Workspace"):SetAttribute("RouteMarks", game:GetService("HttpService"):JSONEncode(marks))
		game:GetService("Workspace"):SetAttribute("RouteEnd", World.ROAD_END_Z)
	end
	-- Blender-Modelle zuerst laden, sonst bauen die Orte nur Grauboxen
	loadTemplates()
	loadProps()
	-- Zuerst alles, was Platz braucht (keepClear), dann die Vegetation
	buildGroundAndRoad()
	buildStartArea()
	outward(buildPassengerSpots)
	for i, z in World.REST_STOPS do
		outward(buildRestStop, z, i)
	end
	for i, z in World.WORKSHOPS do
		outward(buildWorkshop, z, i)
	end
	outward(buildCamp, World.CAMP_Z)
	outward(buildHuntingStand, World.HUNTING_STAND_Z)
	for i, rz in World.RIVERS do
		buildRiver(rz, i)
	end
	buildBoundary()
	buildRoadWear()
	buildLake(World.LAKE_Z)
	outward(buildTown, World.TOWN_Z)
	-- Abwechslung zwischen den Haltestellen: hoechstens ein Hof, Teich oder eine Landmarke je
	-- Abschnitt, jeweils mind. 400 Studs von Tankstelle, Werkstatt, Fluss und Haltestelle weg
	for i, f in World.FILLERS do
		if f.kind == "Farm" then
			pcall(buildFarm, f.z, f.side, 1100 + i)
		elseif f.kind == "Pond" then
			pcall(buildPond, f.z, f.side, 700 + i)
		else
			pcall(buildLandmark, f.z, f.side, 900 + i)
		end
	end
	pcall(buildRoadsideProps, World.ROAD_START_Z - 400, Regions.ENDLESS_START, 1300)
	buildPowerLine()
	buildRegions()
	bendWorld(root)
	-- Orte mit eigenen Positionsdaten (nicht nur Teile) mitverschieben
	for _, spot in World.npcSpots do
		local p = spot.cf.Position
		spot.cf = spot.cf + Vector3.new(RoadShape.x(p.Z), RoadShape.y(p.Z) * RoadShape.profile(math.abs(p.X)), 0)
	end
	-- Warnschilder vor Kurven- und Huegelabschnitten (am Ende des geraden Plateaus, rechts)
	do
		local signs = Instance.new("Folder")
		signs.Name = "WarnSigns"
		signs.Parent = root
		for _, g in RoadShape.gaps do
			local z = g.hi + 30
			if not (g.curvy or g.hilly) then
				continue
			end
			local text = if g.curvy and g.hilly then "Kurven und Huegel" elseif g.curvy then "Kurven" else "Steigung"
			local px = RoadShape.x(z) + World.ROAD_WIDTH / 2 + 8
			part({ Name = "WarnPost", Size = Vector3.new(0.4, 6, 0.4), Position = Vector3.new(px, 3, z), Color = Color3.fromRGB(80, 80, 82), Material = Enum.Material.Metal, Parent = signs })
			local board = part({ Name = "WarnSign", Size = Vector3.new(6, 3, 0.3), Position = Vector3.new(px, 7, z), Color = Color3.fromRGB(215, 175, 30), Material = Enum.Material.SmoothPlastic, Parent = signs })
			local gui = Instance.new("SurfaceGui")
			gui.Face = Enum.NormalId.Back -- zeigt zum ankommenden Verkehr (+Z)
			gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			gui.PixelsPerStud = 40
			gui.Parent = board
			local label = Instance.new("TextLabel")
			label.Size = UDim2.fromScale(1, 1)
			label.BackgroundTransparency = 1
			label.Text = "ACHTUNG\n" .. text
			label.TextScaled = true
			label.Font = Enum.Font.GothamBold
			label.TextColor3 = Color3.fromRGB(25, 25, 25)
			label.Parent = gui
		end
	end
	local terrain = Workspace.Terrain
	pcall(function()
		terrain.Decoration = true
	end)
	terrain:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(56, 70, 44))
	terrain:SetMaterialColor(Enum.Material.LeafyGrass, Color3.fromRGB(84, 82, 46))
	applyGrass(clearZones)

	optimize(root)
	root.Parent = Workspace
end

-- ===== Endlose Strecke =====
-- Hinter der festen Welt entstehen Chunks (Regions.CHUNK Studs) vor den Spielern
-- und verschwinden hinter ihnen. Inhalt je Chunk aus dem Zufall seiner Nummer,
-- also immer gleich, wenn derselbe Chunk spaeter neu gebaut wird.
local WATCHED = { "tirePrompts", "repairPrompts", "canisterPrompts", "gasPumpPrompts", "supplyPrompts", "phonePrompts", "npcSpots", "passengerMarkers", "REST_STOPS", "WORKSHOPS" }
local AHEAD, BEHIND = 1800, 600
local watchers: { [string]: { { add: (any) -> (), remove: ((any) -> ())? } } } = {}
type Chunk = { folder: Folder, items: { [string]: { any } }, zones: { { number } }, grass: { { any } } }
local chunks: { [number]: Chunk } = {}
local focusFns: { () -> number? } = {}

-- Weitere Z-Positionen, um die herum Chunks stehen bleiben (z. B. das Wohnmobil)
function World.addFocus(fn: () -> number?)
	table.insert(focusFns, fn)
end

-- fn fuer jedes vorhandene und jedes spaeter (in Chunks) entstehende Element einer
-- World-Liste; onRemove, wenn der Chunk wieder abgebaut wird
function World.watch(listName: string, fn: (any) -> (), onRemove: ((any) -> ())?)
	watchers[listName] = watchers[listName] or {}
	table.insert(watchers[listName], { add = fn, remove = onRemove })
	for _, item in (World :: any)[listName] do
		fn(item)
	end
end

local function buildChunk(n: number)
	local top = Regions.ENDLESS_START - (n - 1) * Regions.CHUNK
	local bot = top - Regions.CHUNK
	local rng = Random.new(n * 7919 + 13)
	local folder = Instance.new("Folder")
	folder.Name = "Chunk" .. n
	local mk = Instance.new("Folder")
	mk.Name = "Markers"
	mk.Parent = folder
	local before: { [string]: number } = {}
	for _, name in WATCHED do
		before[name] = #(World :: any)[name]
	end
	local zoneCount = #clearZones
	local savedRoot, savedMarkers, savedSpan, savedSpots = root, markers, span, PASSENGER_SPOTS
	root, markers = folder, mk

	-- Landschaft passend zur Etappe; jeder Chunk etwas anders (Dichte, Baummix),
	-- der erste Chunk einer Etappe als Uebergang aus der vorigen
	local leg, idx = Regions.legAt(n)
	local base = leg.region
	local id = base.id
	local region = table.clone(base)
	region.startZ = top
	region.endZ = bot
	local trees = table.clone(base.trees)
	for kind, w in trees do
		trees[kind] = w * rng:NextNumber(0.5, 1.5)
	end
	local density = rng:NextNumber(0.75, 1.25)
	local forest = id == "Darkwood" or id == "Birches" or id == "Autumn"
	if forest and idx > 1 and rng:NextNumber() < 0.18 then
		density = 0.3 -- Lichtung
	end
	if idx == 1 then
		for kind, w in leg.prev.trees do
			trees[kind] = (trees[kind] or 0) + w * 0.6
		end
		region.groundColor = base.groundColor:Lerp(leg.prev.groundColor, 0.45)
	end
	region.trees = trees
	local scale = 1 / Regions.COUNT_SCALE -- feste Regionen sind laenger als ein Chunk
	region.count = math.floor(base.count * scale * density)
	if base.puddles then
		region.puddles = math.floor(base.puddles * scale)
	end
	if base.smoke then
		region.smoke = math.max(1, math.floor(base.smoke * scale))
	end
	if base.cover then
		local cover = table.clone(base.cover)
		for kind, c in cover do
			-- Gras bleibt auch in Lichtungen fast voll da
			cover[kind] = math.floor(c * scale * (if kind == "Grass" then math.max(density, 0.9) else density))
		end
		region.cover = cover
	end

	-- Sonderorte nur dort, wo sie hinpassen
	local mid = (leg.length + 1) // 2
	local special: string? = nil
	if idx == mid and id == "Lakeside" then
		special = "Lake"
	elseif idx == mid and id == "Ghosttown" then
		special = "Town"
	end
	local RIVER_CHANCE = { Moor = 0.7, Lakeside = 0.6, Birches = 0.45, Darkwood = 0.4, Autumn = 0.4, Highlands = 0.3, Ghosttown = 0.2, Burnt = 0.15 }
	local rivers: { number } = {}
	if not special and rng:NextNumber() < (RIVER_CHANCE[id] or 0.35) then
		rivers = { top - 1080 }
	end
	local poor = id == "Ghosttown" or id == "Burnt" or id == "Moor"
	span = { top = top, bot = bot, regions = { region }, rivers = rivers, signFirst = idx == 1 }

	local ok, err = pcall(buildGroundAndRoad)
	local okF, errF = pcall(function()
	-- Versorgung im festen Takt (alle 5 Chunks = 6000 Studs Tankstelle, alle 7 = 8400
	-- Studs Werkstatt), dazwischen nur selten ein Camp oder Hochsitz. Nie zwei Orte im
	-- selben Chunk, und der Chunk nach einem Ort bleibt frei.
	if n % 5 == 3 then
		restShabby = poor
		outward(buildRestStop, top - 220, 100 + n)
		restShabby = nil
		table.insert(World.REST_STOPS, top - 220)
	elseif n % 7 == 5 then
		workshopWorks = rng:NextNumber() < (if poor then 0.5 else 0.9)
		outward(buildWorkshop, top - 220, 100 + n)
		workshopWorks = false
		table.insert(World.WORKSHOPS, top - 220)
	elseif id == "Highlands" and n % 4 == 1 and rng:NextNumber() < 0.5 then
		outward(buildHuntingStand, top - 220)
	elseif forest and n % 4 == 2 and rng:NextNumber() < 0.4 then
		outward(buildCamp, top - 220)
	end
	local KINDS = {
		Burnt = { "Wreck", "Breakdown" },
		Ghosttown = { "BusStop", "Wreck" },
		Highlands = { "Breakdown" },
		Moor = { "Breakdown", "Wreck" },
	}
	local kinds = { "BusStop" }
	local spots = {}
	-- Haltestellen weit auseinander: nur jeder dritte Chunk (3600 Studs), im Chunk davor
	-- und danach ist freie Strecke. Beim See und im Dorf zusaetzlich.
	if special or n % 3 == 1 then
		table.insert(spots, { z = if special then top - 1010 else top - 600, kind = kinds[rng:NextInteger(1, #kinds)] })
	end
	PASSENGER_SPOTS = spots :: any
	outward(buildPassengerSpots)
	if special == "Lake" then
		buildLake(top - 640)
	elseif special == "Town" then
		outward(buildTown, top - 640)
	end
	for _, rz in rivers do
		buildRiver(rz, 100 + n)
	end
	if not special then
		-- Abwechslung: Teiche (Moor/Seeland oefter) und Landmarken, abseits von Rastplatz (220), Fahrgast (600), Fluss (1080)
		local pondChance = if id == "Lakeside" or id == "Moor" then 0.85 elseif id == "Burnt" then 0.1 else 0.5
		local farmSide = if rng:NextNumber() < 0.5 then -1 else 1
		local isFarm = #rivers == 0 and rng:NextNumber() < (FARM_FARMERS[id] or 0.2)
		if isFarm then
			pcall(buildFarm, top - 720, farmSide, 1100 + n)
		elseif #rivers == 0 and rng:NextNumber() < pondChance then
			pcall(buildPond, top - 860, if rng:NextNumber() < 0.5 then -1 else 1, 700 + n)
		end
		if rng:NextNumber() < 0.45 then
			pcall(buildLandmark, top - 400, if rng:NextNumber() < 0.5 then -1 else 1, 900 + n)
		end
	end
	pcall(buildRoadsideProps, top, bot, 1300 + n)
	buildBoundary()
	buildRoadWear()
	buildPowerLine()
	buildRegions()
	end)

	root, markers, span, PASSENGER_SPOTS = savedRoot, savedMarkers, savedSpan, savedSpots
	workshopWorks = false
	restShabby = nil
	if ok and not okF then
		-- Boden und Strasse stehen; nur ein Ort fehlt
		warn("[World] Chunk " .. n .. " unvollständig: " .. tostring(errF))
	end
	if not ok then
		-- halb gebauten Chunk verwerfen, Listen zurueck auf den alten Stand
		grassBoxes = {}
		folder:Destroy()
		for i = #clearZones, zoneCount + 1, -1 do
			table.remove(clearZones, i)
		end
		for _, name in WATCHED do
			local list = (World :: any)[name]
			for i = #list, before[name] + 1, -1 do
				table.remove(list, i)
			end
		end
		error(err)
	end
	local c: Chunk = { folder = folder, items = {}, zones = {}, grass = {} }
	for i = zoneCount + 1, #clearZones do
		table.insert(c.zones, clearZones[i])
	end
	c.grass = applyGrass(c.zones)
	optimize(folder)
	-- Pflanzen ueber mehrere Frames einhaengen, sonst ruckelt jeder neue Abschnitt
	local later: { { any } } = {}
	local veg = folder:FindFirstChild("Vegetation")
	if veg then
		for _, region in veg:GetChildren() do
			for _, child in region:GetChildren() do
				table.insert(later, { child, region })
				child.Parent = nil
			end
		end
	end
	folder.Parent = root
	for i, entry in later do
		entry[1].Parent = entry[2]
		if i % 40 == 0 then
			task.wait()
		end
	end
	chunks[n] = c
	for _, name in WATCHED do
		local list = (World :: any)[name]
		local added = {}
		for i = before[name] + 1, #list do
			table.insert(added, list[i])
		end
		c.items[name] = added
		for _, w in watchers[name] or {} do
			for _, item in added do
				task.spawn(w.add, item)
			end
		end
	end
end

local function removeChunk(n: number)
	local c = chunks[n]
	chunks[n] = nil
	for name, added in c.items do
		local list = (World :: any)[name]
		for _, item in added do
			local i = table.find(list, item)
			if i then
				table.remove(list, i)
			end
			for _, w in watchers[name] or {} do
				if w.remove then
					task.spawn(w.remove :: any, item)
				end
			end
		end
	end
	for _, zone in c.zones do
		local i = table.find(clearZones, zone)
		if i then
			table.remove(clearZones, i)
		end
	end
	for _, bx in c.grass do
		Workspace.Terrain:FillBlock(bx[1], bx[2] + Vector3.new(0, 4, 0), Enum.Material.Air)
	end
	c.folder:Destroy()
end

function World.start()
	while true do
		task.wait(0.5)
		local want: { [number]: boolean } = {}
		local focus: { number } = {}
		for _, p in Players:GetPlayers() do
			local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if r then
				table.insert(focus, r.Position.Z)
			end
		end
		for _, fn in focusFns do
			local z = fn()
			if z then
				table.insert(focus, z)
			end
		end
		if #focus == 0 then
			continue -- niemand da (z. B. alle beim Respawn): nichts abbauen
		end
		for _, z in focus do
			for n = math.max(1, Regions.chunkAt(z + BEHIND)), Regions.chunkAt(z - AHEAD) do
				want[n] = true
			end
		end
		for n in chunks do
			if not want[n] then
				removeChunk(n)
			end
		end
		-- naechster fehlender Chunk (vorderster zuerst nah am Spieler)
		local best: number? = nil
		for n in want do
			if not chunks[n] and (best == nil or n < best) then
				best = n
			end
		end
		if best then
			local ok, err = pcall(buildChunk, best)
			if not ok then
				warn("[World] Chunk " .. best .. " fehlgeschlagen: " .. tostring(err))
				chunks[best] = { folder = Instance.new("Folder"), items = {}, zones = {} } -- nicht endlos neu versuchen
			end
		end
	end
end

function World.getMarker(name: string): BasePart
	local m = markers:FindFirstChild(name)
	assert(m and m:IsA("BasePart"), "Marker fehlt: " .. name)
	return m
end

-- Alle Marker, deren Name mit prefix beginnt
function World.getMarkers(prefix: string): { BasePart }
	local list: { BasePart } = {}
	for _, m in markers:GetChildren() do
		if m:IsA("BasePart") and string.sub(m.Name, 1, #prefix) == prefix then
			table.insert(list, m)
		end
	end
	return list
end

return World
