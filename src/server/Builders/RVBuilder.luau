--!strict
-- Baut das Wohnmobil (Greybox) aus Teilen: Fahrgestell, Federung, Raeder,
-- begehbarer Innenraum mit Fahrerkabine, Sitzecke, Kueche mit Unterschrank,
-- Schraenken, Schlafbereich, Fenstern und Tuer.
--
-- Koordinaten (lokal zum Fahrgestell):
--   -Z = vorne (Fahrtrichtung), +X = rechts (Tuerseite), y = 0 Oberkante Boden.
-- Alle Masse in Studs. Das spaetere Studio-/Blender-Modell kann diesen Builder
-- ersetzen, solange es dieselben Namen liefert (siehe RVParts-Typ unten).

local CollectionService = game:GetService("CollectionService")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local AssetLook = require(ReplicatedStorage.Shared.AssetLook)
local Config = require(ReplicatedStorage.Shared.Config)

local RVBuilder = {}

export type WheelInfo = {
	wheel: BasePart,
	strut: BasePart,
	spring: SpringConstraint,
	axle: HingeConstraint, -- Radachse (Motor bei Antriebsraedern)
	steer: HingeConstraint?, -- Lenk-Servo (nur Vorderraeder)
	driven: boolean,
}

export type RVParts = {
	model: Model,
	chassis: BasePart,
	driverSeat: VehicleSeat,
	passengerSeats: { Seat },
	door: BasePart,
	doorExit: Attachment, -- Punkt draussen vor der Tuer
	wheels: { WheelInfo },
	lights: { Light },
	doorVisuals: { BasePart }, -- Teile des Blender-Modells, die zur Tuer gehoeren
	windows: { BasePart }, -- Scheiben der Seitenfenster (schieben beim Oeffnen in die Wand)
	interiorLights: { Light }, -- Deckenlicht und warme Lampen, schaltbar im Wohnmobil
	interiorPanels: { BasePart }, -- leuchtende Flaechen, die mit dem Innenlicht ausgehen
	lightSwitch: BasePart?, -- Schaltertafel an der Wand neben der Tuer
	headlights: { SpotLight },
	headParts: { BasePart }, -- leuchtende Scheinwerfer-Teile (Greybox + Blender)
	tailParts: { BasePart }, -- Ruecklicht-Teile (Greybox + Blender)
	brakeLights: { PointLight },
	reverseLights: { PointLight },
	antiRoll: Torque, -- Stabilisator, wird vom Fahrer-Client gesetzt
}

local W = 12 -- Breite
local L = 34 -- Laenge
local H = 9 -- Innenhoehe
local WALL = 0.5
local WINDOW_BOTTOM = 3.5
local WINDOW_TOP = 6.5
local DOOR_HEIGHT = 7.5

local R = Config.Vehicle.WheelRadius
local WHEEL_WIDTH = 1.6
local WHEEL_X = W / 2 - 0.8
local WHEEL_Y = -1 - R - 0.3 -- Radmitte unter dem Boden
local FRONT_AXLE_Z = -11
local REAR_AXLE_Z = 11
local SPRING_LENGTH = 3

local BODY_GROUP = "RVBody"
local WHEEL_GROUP = "RVWheels"

local COLORS = {
	exterior = Color3.fromRGB(215, 205, 180),
	stripe = Color3.fromRGB(120, 60, 40),
	floor = Color3.fromRGB(105, 80, 60),
	wood = Color3.fromRGB(140, 105, 75),
	fabric = Color3.fromRGB(90, 70, 70),
	metal = Color3.fromRGB(150, 150, 155),
	dark = Color3.fromRGB(35, 35, 38),
	glass = Color3.fromRGB(120, 140, 150),
}

local groupsRegistered = false
local function registerGroups()
	if groupsRegistered then
		return
	end
	groupsRegistered = true
	PhysicsService:RegisterCollisionGroup(BODY_GROUP)
	PhysicsService:RegisterCollisionGroup(WHEEL_GROUP)
	PhysicsService:CollisionGroupSetCollidable(BODY_GROUP, WHEEL_GROUP, false)
	PhysicsService:CollisionGroupSetCollidable(WHEEL_GROUP, WHEEL_GROUP, false)
end

-- Achse einer Attachment nach oben drehen (fuer Federung und Lenkung).
-- Primaerachse (X) zeigt dann nach +Y, Sekundaerachse (Y) nach -X.
local function verticalAxis(pos: Vector3): CFrame
	return CFrame.fromMatrix(pos, Vector3.yAxis, -Vector3.xAxis)
end

-- Das Fahrgestell-Teil sitzt 0.5 unter dem Bezugspunkt (Boden-Oberkante).
-- Attachments am Fahrgestell brauchen Positionen relativ zur Teilmitte.
local CHASSIS_Y = -0.5
local function onChassis(pos: Vector3): Vector3
	return pos - Vector3.new(0, CHASSIS_Y, 0)
end

local function weldTo(part0: BasePart, part1: BasePart)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = part0
	weld.Part1 = part1
	weld.Parent = part1
end

function RVBuilder.build(spawnCFrame: CFrame): RVParts
	registerGroups()

	local model = Instance.new("Model")
	model.Name = "RV"
	-- nie wegstreamen: sonst laeuft man beim Client durch fehlende Teile
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent

	local bodyParts: { BasePart } = {}

	-- Erstellt ein Karosserie-/Innenraumteil an lokaler Position (relativ zum Boden).
	local function body(name: string, size: Vector3, localCf: CFrame, props: { [string]: any }?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = spawnCFrame * localCf
		p.Anchored = true
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Color = COLORS.exterior
		p.Material = Enum.Material.SmoothPlastic
		p.CollisionGroup = BODY_GROUP
		if props then
			for k, v in props do
				(p :: any)[k] = v
			end
		end
		p.Parent = model
		table.insert(bodyParts, p)
		return p
	end

	local function at(x: number, y: number, z: number): CFrame
		return CFrame.new(x, y, z)
	end

	-- Fahrgestell / Boden (Wurzelteil, traegt die Masse) ---------------------
	local chassis = body("Chassis", Vector3.new(W, 1, L), at(0, CHASSIS_Y, 0), {
		Color = COLORS.floor,
		Material = Enum.Material.WoodPlanks,
		CustomPhysicalProperties = PhysicalProperties.new(2, 0.6, 0.1),
	})
	model.PrimaryPart = chassis

	-- Ballast tief unten gegen Umkippen
	body("Ballast", Vector3.new(8, 1, 20), at(0, -1.6, 0), {
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CustomPhysicalProperties = PhysicalProperties.new(8, 0.3, 0),
	})

	-- Seitenwaende mit Fenstern und Tuer -------------------------------------
	type Opening = { z0: number, z1: number, kind: "window" | "door" }
	local windows: { BasePart } = {}

	local function sideWall(side: number, openings: { Opening })
		local x = side * (W / 2 - WALL / 2)
		table.sort(openings, function(a, b)
			return a.z0 < b.z0
		end)
		local cursor = -L / 2
		local function solid(z0: number, z1: number)
			if z1 - z0 > 0.01 then
				body("Wall", Vector3.new(WALL, H, z1 - z0), at(x, H / 2, (z0 + z1) / 2))
			end
		end
		local door: BasePart? = nil
		for _, o in openings do
			solid(cursor, o.z0)
			local len = o.z1 - o.z0
			local zc = (o.z0 + o.z1) / 2
			if o.kind == "window" then
				body("Wall", Vector3.new(WALL, WINDOW_BOTTOM, len), at(x, WINDOW_BOTTOM / 2, zc))
				local pane = body("Window", Vector3.new(WALL * 0.4, WINDOW_TOP - WINDOW_BOTTOM, len), at(x, (WINDOW_BOTTOM + WINDOW_TOP) / 2, zc), {
					Color = COLORS.glass,
					Material = Enum.Material.Glass,
					Transparency = 0.55,
					CastShadow = false,
				})
				-- Merkmal fuer die Weld-Art unten und fuer den Server (Vehicle.luau)
				pane:SetAttribute("SlideWindow", true)
				table.insert(windows, pane)
				body("Wall", Vector3.new(WALL, H - WINDOW_TOP, len), at(x, (WINDOW_TOP + H) / 2, zc))
			else
				door = body("Door", Vector3.new(WALL * 0.8, DOOR_HEIGHT, len), at(x, DOOR_HEIGHT / 2, zc), {
					Color = COLORS.stripe,
				})
				-- Weld statt WeldConstraint: der Server schwenkt die Tür auf (Vehicle.setDoor)
				if door then
					door:SetAttribute("SwingDoor", true)
				end
				body("Wall", Vector3.new(WALL, H - DOOR_HEIGHT, len), at(x, (DOOR_HEIGHT + H) / 2, zc))
			end
			cursor = o.z1
		end
		solid(cursor, L / 2)
		return door
	end

	-- Links (-X): Fahrerfenster, Sitzecke, Schrankbereich, Schlafzimmer
	sideWall(-1, {
		{ z0 = -16, z1 = -12, kind = "window" },
		{ z0 = -10, z1 = -4, kind = "window" },
		{ z0 = 11, z1 = 15, kind = "window" },
	})
	-- Rechts (+X): Beifahrerfenster, Tuer, Kuechenfenster, Schlafzimmer
	local door = sideWall(1, {
		{ z0 = -16, z1 = -12, kind = "window" },
		{ z0 = -7, z1 = -3, kind = "door" },
		{ z0 = 0, z1 = 4, kind = "window" },
		{ z0 = 11, z1 = 15, kind = "window" },
	})
	assert(door, "Tür wurde nicht erzeugt")

	-- Front mit Windschutzscheibe
	local fz = -L / 2 + WALL / 2
	body("FrontLower", Vector3.new(W, WINDOW_BOTTOM, WALL), at(0, WINDOW_BOTTOM / 2, fz))
	body("Windshield", Vector3.new(W - 1, 8 - WINDOW_BOTTOM, WALL * 0.4), at(0, (WINDOW_BOTTOM + 8) / 2, fz), {
		Color = COLORS.glass,
		Material = Enum.Material.Glass,
		Transparency = 0.6,
		CastShadow = false,
	})
	for _, s in { -1, 1 } do
		body("WindshieldPillar", Vector3.new(0.5, 8 - WINDOW_BOTTOM, WALL), at(s * (W / 2 - 0.25), (WINDOW_BOTTOM + 8) / 2, fz))
	end
	body("FrontUpper", Vector3.new(W, H - 8, WALL), at(0, (8 + H) / 2, fz))

	-- Heck mit Fenster
	local rz = L / 2 - WALL / 2
	body("RearLower", Vector3.new(W, 4, WALL), at(0, 2, rz))
	body("RearWindow", Vector3.new(6, 3, WALL * 0.4), at(0, 5.5, rz), {
		Color = COLORS.glass,
		Material = Enum.Material.Glass,
		Transparency = 0.55,
		CastShadow = false,
	})
	for _, s in { -1, 1 } do
		body("RearSide", Vector3.new((W - 6) / 2, 3, WALL), at(s * (3 + (W - 6) / 4), 5.5, rz))
	end
	body("RearUpper", Vector3.new(W, H - 7, WALL), at(0, (7 + H) / 2, rz))

	-- Dach und Zierstreifen
	body("Roof", Vector3.new(W + 0.4, 0.6, L + 0.4), at(0, H + 0.3, 0), {
		Color = Color3.fromRGB(190, 185, 170),
	})
	for _, s in { -1, 1 } do
		body("Stripe", Vector3.new(0.1, 0.8, L), at(s * (W / 2 + 0.05), 2.2, 0), {
			Color = COLORS.stripe,
			CanCollide = false,
			CanQuery = false,
		})
	end

	-- Fahrerkabine -------------------------------------------------------------
	body("Dashboard", Vector3.new(W - 1, 3, 2), at(0, 1.5, -15.5), { Color = COLORS.dark })

	local driverSeat = Instance.new("VehicleSeat")
	driverSeat.Name = "DriverSeat"
	driverSeat.Size = Vector3.new(2.6, 1, 2.6)
	driverSeat.CFrame = spawnCFrame * at(-2.8, 1.6, -12.5)
	driverSeat.Anchored = true
	driverSeat.Color = COLORS.fabric
	driverSeat.CollisionGroup = BODY_GROUP
	driverSeat.MaxSpeed = Config.Vehicle.MaxSpeed
	driverSeat.HeadsUpDisplay = false
	driverSeat.Parent = model
	table.insert(bodyParts, driverSeat)
	body("DriverSeatBase", Vector3.new(2.6, 1.1, 2.6), at(-2.8, 0.55, -12.5), { Color = COLORS.dark })
	body("DriverBackrest", Vector3.new(2.6, 3.2, 0.5), at(-2.8, 3.6, -11), { Color = COLORS.fabric })

	local steering = body("SteeringWheel", Vector3.new(0.3, 2, 2), at(-2.8, 3.8, -14.3) * CFrame.Angles(0, math.rad(90), math.rad(-35)), {
		Shape = Enum.PartType.Cylinder,
		Color = COLORS.dark,
		CanCollide = false,
	})
	steering.Name = "SteeringWheel"

	local passengerSeats: { Seat } = {}
	local function seat(name: string, localCf: CFrame, backOffset: number?): Seat
		local s = Instance.new("Seat")
		s.Name = name
		s.Size = Vector3.new(2.6, 1, 2.6)
		s.CFrame = spawnCFrame * localCf
		s.Anchored = true
		s.Color = COLORS.fabric
		s.CollisionGroup = BODY_GROUP
		s.Parent = model
		table.insert(bodyParts, s)
		table.insert(passengerSeats, s)
		body(name .. "Base", Vector3.new(2.6, 1.1, 2.6), localCf * CFrame.new(0, -1.05, 0), { Color = COLORS.dark })
		if backOffset then
			body(name .. "Back", Vector3.new(2.6, 3.2, 0.5), localCf * CFrame.new(0, 2, backOffset), { Color = COLORS.fabric })
		end
		return s
	end

	-- Beifahrersitz
	seat("PassengerSeat", at(2.8, 1.6, -12.5), 1.5)

	-- Sitzecke links: zwei Baenke mit Tisch dazwischen
	seat("BenchFront", at(-4, 1.6, -9.5) * CFrame.Angles(0, math.pi, 0), 1.5)
	seat("BenchBack", at(-4, 1.6, -4), 1.5)
	body("Table", Vector3.new(3, 0.3, 2.6), at(-4, 3.2, -6.75), { Color = COLORS.wood, Material = Enum.Material.Wood })
	body("TableLeg", Vector3.new(0.4, 3, 0.4), at(-4, 1.5, -6.75), { Color = COLORS.metal })

	-- Kueche rechts hinter der Tuer
	body("KitchenCounter", Vector3.new(2.6, 3.6, 8.8), at(W / 2 - WALL - 1.3, 1.8, 3.4), {
		Color = COLORS.wood,
		Material = Enum.Material.Wood,
	})
	body("Stove", Vector3.new(2, 0.1, 2), at(W / 2 - WALL - 1.3, 3.65, 3.5), { Color = COLORS.dark, CanCollide = false })
	body("Sink", Vector3.new(1.8, 0.1, 1.8), at(W / 2 - WALL - 1.3, 3.65, 0.6), { Color = COLORS.metal, CanCollide = false })

	-- Schraenke links (Stauraum)
	body("CabinetLow", Vector3.new(2.4, 3.6, 7), at(-(W / 2 - WALL - 1.2), 1.8, 4.5), {
		Color = COLORS.wood,
		Material = Enum.Material.Wood,
	})
	body("CabinetHighLeft", Vector3.new(2, 2, 7), at(-(W / 2 - WALL - 1), H - 1, 4.5), {
		Color = COLORS.wood,
		Material = Enum.Material.Wood,
	})
	body("CabinetHighRight", Vector3.new(2, 2, 6), at(W / 2 - WALL - 1, H - 1, 2), {
		Color = COLORS.wood,
		Material = Enum.Material.Wood,
	})

	-- Trennwand zum Schlafbereich mit Durchgang
	local pz = 9
	local gap = 3.4
	local sideLen = (W - 2 * WALL - gap) / 2
	for _, s in { -1, 1 } do
		body("Partition", Vector3.new(sideLen, H, 0.4), at(s * (gap / 2 + sideLen / 2), H / 2, pz), {
			Color = COLORS.wood,
			Material = Enum.Material.Wood,
		})
	end
	body("PartitionTop", Vector3.new(gap, H - DOOR_HEIGHT, 0.4), at(0, (DOOR_HEIGHT + H) / 2, pz), {
		Color = COLORS.wood,
		Material = Enum.Material.Wood,
	})

	-- Betten im Heck
	body("Bed", Vector3.new(W - 2 * WALL, 2.4, 6), at(0, 1.2, 13.5), { Color = COLORS.wood, Material = Enum.Material.Wood })
	body("Mattress", Vector3.new(W - 2 * WALL - 0.4, 0.8, 5.6), at(0, 2.8, 13.5), {
		Color = Color3.fromRGB(170, 160, 150),
		Material = Enum.Material.Fabric,
	})
	for _, s in { -2.6, 2.6 } do
		body("Pillow", Vector3.new(2.2, 0.5, 1.2), at(s, 3.45, 15.8), {
			Color = Color3.fromRGB(200, 195, 185),
			Material = Enum.Material.Fabric,
			CanCollide = false,
		})
	end

	-- Einstiegsstufen vor der Tuer (aussen)
	local doorZ = -5
	for i, topY in { -1.4, -2.8, -4.2 } do
		body("Step", Vector3.new(0.9, 0.4, 3.6), at(W / 2 + 0.45 + 0.9 * (i - 1), topY - 0.2, doorZ), {
			Color = COLORS.metal,
			Material = Enum.Material.DiamondPlate,
		})
	end
	local doorExit = Instance.new("Attachment")
	doorExit.Name = "DoorExit"
	doorExit.Position = onChassis(Vector3.new(W / 2 + 5, -2.5, doorZ))
	doorExit.Parent = chassis

	-- Tuerkamera ------------------------------------------------------------------
	-- Aussen ueber der Tuer, schaut schraeg nach vorn auf den Strassenrand. Das Bild
	-- erscheint auf zwei Monitoren (neben der Tuer und am Armaturenbrett), siehe
	-- client/Controllers/DoorCam. Teile mit KeepVisible bleiben auch mit dem
	-- Blender-Modell sichtbar.
	local keep = { CanCollide = false, CanQuery = false, CanTouch = false, Massless = true }
	local function keepPart(name: string, size: Vector3, cf: CFrame, props: { [string]: any }): Part
		local merged = table.clone(keep)
		for k, v in props do
			merged[k] = v
		end
		local p = body(name, size, cf, merged)
		p:SetAttribute("KeepVisible", true)
		return p
	end
	local camPos = Vector3.new(W / 2 + 0.75, DOOR_HEIGHT + 0.8, doorZ + 2.8)
	local camTarget = Vector3.new(W / 2 + 16, -2.5, doorZ - 4)
	keepPart("DoorCamArm", Vector3.new(0.9, 0.2, 0.2), at(W / 2 + 0.3, DOOR_HEIGHT + 0.8, doorZ + 2.8), { Color = COLORS.dark })
	local camLook = CFrame.lookAt(camPos, camTarget)
	keepPart("DoorCamHousing", Vector3.new(0.6, 0.6, 1.1), camLook, { Color = Color3.fromRGB(210, 210, 205) })
	local lens = keepPart("DoorCamLens", Vector3.new(0.35, 0.35, 0.1), camLook * CFrame.new(0, 0, -0.58), {
		Color = Color3.fromRGB(15, 15, 18),
		Material = Enum.Material.Glass,
	})
	CollectionService:AddTag(lens, "DoorCamLens")
	keepPart("DoorCamLed", Vector3.new(0.1, 0.1, 0.05), camLook * CFrame.new(0.2, 0.2, -0.56), {
		Color = Color3.fromRGB(255, 30, 30),
		Material = Enum.Material.Neon,
	})

	local function monitor(name: string, cf: CFrame, size: Vector2)
		keepPart(name .. "Frame", Vector3.new(size.X + 0.25, size.Y + 0.25, 0.2), cf * CFrame.new(0, 0, 0.06), {
			Color = Color3.fromRGB(25, 25, 27),
		})
		local screen = keepPart(name, Vector3.new(size.X, size.Y, 0.1), cf, {
			Color = Color3.fromRGB(5, 8, 6),
			Material = Enum.Material.SmoothPlastic,
		})
		-- Vorderseite (-Z des Teils) zeigt in den Raum
		CollectionService:AddTag(screen, "DoorCamScreen")
		return screen
	end
	-- unter der Decke direkt ueber der Tuer, nach innen (-X) und schraeg nach unten:
	-- wer vor der Tuer steht, sieht Kamera und Tuer gleichzeitig (nichts verdeckt ihn)
	monitor(
		"DoorCamScreen",
		at(W / 2 - WALL - 0.75, 7.95, doorZ) * CFrame.Angles(0, math.rad(90), 0) * CFrame.Angles(math.rad(-30), 0, 0),
		Vector2.new(2.3, 1.35)
	)
	-- auf dem Armaturenbrett, zum Fahrer gedreht
	monitor("DashCamScreen", at(1.0, 3.75, -15.0) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(math.rad(-12), 0, 0), Vector2.new(1.7, 1.15))
	-- Instrumente: Zifferblaetter fuer Tacho und Drehzahl (Zahlen und Nadeln zeichnet
	-- client/Controllers/Cockpit). Sitzen direkt vor den Blender-Gehaeusen.
	for _, g in { { "Speed", -3.15 }, { "RPM", -2.45 } } do
		local face = keepPart("Gauge_" .. g[1], Vector3.new(0.66, 0.66, 0.02), at(g[2], 3.55, -14.43), {
			Color = Color3.fromRGB(18, 18, 20),
			Material = Enum.Material.SmoothPlastic,
			Transparency = 1,
		})
		face:SetAttribute("GaugeKind", g[1])
		CollectionService:AddTag(face, "Gauge")
	end

	-- Zettel neben dem Monitor
	local note = keepPart("CamNote", Vector3.new(0.9, 0.9, 0.03), at(W / 2 - WALL - 0.04, 5.4, -2.0) * CFrame.Angles(0, math.rad(90), math.rad(4)), {
		Color = Color3.fromRGB(240, 225, 120),
	})
	local noteGui = Instance.new("SurfaceGui")
	noteGui.Face = Enum.NormalId.Front
	noteGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	noteGui.PixelsPerStud = 120
	noteGui.Parent = note
	local noteText = Instance.new("TextLabel")
	noteText.Size = UDim2.fromScale(1, 1)
	noteText.BackgroundTransparency = 1
	noteText.TextScaled = true
	noteText.Font = Enum.Font.PermanentMarker
	noteText.TextColor3 = Color3.fromRGB(40, 30, 30)
	noteText.Text = "ERST KAMERA, DANN TÜR!\nSieht er da anders aus\nals im Fenster: NICHT\nreinlassen."
	noteText.Parent = noteGui

	-- Licht -------------------------------------------------------------------
	local lights: { Light } = {}
	local interiorLights: { Light } = {}
	local interiorPanels: { BasePart } = {}
	local headlights: { SpotLight } = {}
	local headParts: { BasePart } = {}
	local tailParts: { BasePart } = {}
	local brakeLights: { PointLight } = {}
	local reverseLights: { PointLight } = {}
	for _, s in { -1, 1 } do
		local head = body("Headlight", Vector3.new(1.6, 1, 0.3), at(s * 4.4, 1.5, -L / 2 - 0.15), {
			Color = Color3.fromRGB(255, 245, 220),
			Material = Enum.Material.Neon,
			CanCollide = false,
		})
		local spot = Instance.new("SpotLight")
		spot.Face = Enum.NormalId.Front -- zeigt nach -Z (nach vorne)
		spot.Angle = 50
		spot.Range = 60
		spot.Brightness = 3
		spot.Shadows = false
		spot.Color = Color3.fromRGB(255, 240, 210)
		spot.Parent = head
		table.insert(lights, spot)
		table.insert(headlights, spot)
		table.insert(headParts, head)

		local tail = body("Taillight", Vector3.new(1.2, 1, 0.3), at(s * 4.8, 2, L / 2 + 0.15), {
			Color = Color3.fromRGB(160, 20, 20),
			Material = Enum.Material.Neon,
			CanCollide = false,
		})
		table.insert(tailParts, tail)
		local brake = Instance.new("PointLight")
		brake.Name = "BrakeGlow"
		brake.Color = Color3.fromRGB(255, 30, 20)
		brake.Range = 10
		brake.Brightness = 0
		brake.Parent = tail
		table.insert(brakeLights, brake)
		local rev = Instance.new("PointLight")
		rev.Name = "ReverseLight"
		rev.Color = Color3.fromRGB(240, 240, 255)
		rev.Range = 16
		rev.Brightness = 1.5
		rev.Enabled = false
		rev.Parent = tail
		table.insert(reverseLights, rev)
	end
	for _, z in { -8, 3, 13 } do
		local panel = body("CeilingLight", Vector3.new(2, 0.15, 2), at(0, H - 0.1, z), {
			Color = Color3.fromRGB(200, 165, 120),
			Material = Enum.Material.Neon,
			CanCollide = false,
		})
		local pl = Instance.new("PointLight")
		pl.Range = 15
		pl.Brightness = 0.4
		pl.Color = Color3.fromRGB(255, 215, 170)
		pl.Shadows = false
		pl.Parent = panel
		table.insert(lights, pl)
		table.insert(interiorLights, pl)
		table.insert(interiorPanels, panel)
		-- breites Licht nach unten, damit Boden und Moebel hell sind
		local sl = Instance.new("SurfaceLight")
		sl.Face = Enum.NormalId.Bottom
		sl.Angle = 150
		sl.Range = 11
		sl.Brightness = 0.22
		sl.Color = Color3.fromRGB(255, 220, 180)
		sl.Shadows = false
		sl.Parent = panel
		table.insert(lights, sl)
		table.insert(interiorLights, sl)
	end

	-- warme Zusatzlichter: Haengelampe ueber dem Tisch, Nachttischlampe, Lichterkette
	for _, wl in { { -4, 6.4, -6.75, 14, 1.6 }, { -5.1, 5.6, 15.2, 12, 1.2 }, { 0, 7.9, -9.8, 16, 0.9 } } do
		local lp = body("WarmLight", Vector3.new(0.3, 0.3, 0.3), at(wl[1], wl[2], wl[3]), {
			Transparency = 1,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
		})
		local wlight = Instance.new("PointLight")
		wlight.Range = wl[4]
		wlight.Brightness = wl[5] * 0.55
		wlight.Color = Color3.fromRGB(255, 190, 120)
		wlight.Shadows = false
		wlight.Parent = lp
		table.insert(lights, wlight)
		table.insert(interiorLights, wlight)
	end

	-- Lichtschalter an der Wand neben der Tuer. Das Auslösen macht Vehicle.luau,
	-- die Tafel und die Lampe bleiben also auch mit Blender-Modell sichtbar.
	local switchPlate = body("LightSwitch", Vector3.new(0.12, 1, 0.7), at(W / 2 - WALL - 0.06, 4.2, -7.7), {
		Color = Color3.fromRGB(225, 222, 210),
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	switchPlate:SetAttribute("KeepVisible", true)
	local switchLamp = body("LightSwitchLamp", Vector3.new(0.14, 0.4, 0.28), at(W / 2 - WALL - 0.16, 4.2, -7.7), {
		Color = Color3.fromRGB(255, 225, 170),
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	switchLamp:SetAttribute("KeepVisible", true)
	table.insert(interiorPanels, switchLamp)

	-- Alles ausser Fahrgestell und Ballast masselos, damit der Schwerpunkt unten bleibt.
	for _, p in bodyParts do
		if p ~= chassis and p.Name ~= "Ballast" then
			p.Massless = true
		end
		if p ~= chassis then
			if p:GetAttribute("SlideWindow") or p:GetAttribute("SwingDoor") then
				-- Fenster haengen an einem Weld (kein WeldConstraint): nur so kann der
				-- Server die Scheibe spaeter in die Wand schieben (Vehicle.setWindow).
				local weld = Instance.new("Weld")
				weld.Name = if p:GetAttribute("SwingDoor") then "DoorWeld" else "WindowWeld"
				weld.Part0 = chassis
				weld.Part1 = p
				weld.C0 = chassis.CFrame:Inverse() * p.CFrame
				weld.C1 = CFrame.identity
				weld.Parent = p
			else
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = chassis
				weld.Part1 = p
				weld.Parent = p
			end
		end
	end

	-- Federung und Raeder ------------------------------------------------------
	local wheels: { WheelInfo } = {}
	local wheelProps = PhysicalProperties.new(1.5, 1.3, 0.05, 10, 1)
	local helperProps = PhysicalProperties.new(0.5, 0.3, 0)

	local function makeWheel(x: number, z: number, front: boolean)
		local center = Vector3.new(x, WHEEL_Y, z)

		-- Federbein: bewegt sich nur senkrecht zum Fahrgestell
		local strut = Instance.new("Part")
		strut.Name = "Strut"
		strut.Size = Vector3.new(0.6, 0.6, 0.6)
		strut.CFrame = spawnCFrame * CFrame.new(center)
		strut.Transparency = 1
		strut.CanCollide = false
		strut.CanQuery = false
		strut.CanTouch = false
		strut.Anchored = true
		strut.CustomPhysicalProperties = helperProps
		strut.Parent = model

		local cSlide = Instance.new("Attachment")
		cSlide.Name = "SuspensionChassis"
		cSlide.CFrame = verticalAxis(onChassis(center))
		cSlide.Parent = chassis
		local sSlide = Instance.new("Attachment")
		sSlide.Name = "SuspensionStrut"
		sSlide.CFrame = verticalAxis(Vector3.zero)
		sSlide.Parent = strut

		local prism = Instance.new("PrismaticConstraint")
		prism.Attachment0 = cSlide
		prism.Attachment1 = sSlide
		prism.LimitsEnabled = true
		prism.LowerLimit = -Config.Vehicle.SuspensionTravel
		prism.UpperLimit = Config.Vehicle.SuspensionTravel
		prism.Parent = strut

		local cSpring = Instance.new("Attachment")
		cSpring.Name = "SpringTop"
		cSpring.Position = onChassis(center + Vector3.new(0, SPRING_LENGTH, 0))
		cSpring.Parent = chassis
		local sSpring = Instance.new("Attachment")
		sSpring.Name = "SpringBottom"
		sSpring.Parent = strut
		local spring = Instance.new("SpringConstraint")
		spring.Attachment0 = cSpring
		spring.Attachment1 = sSpring
		spring.Visible = false
		spring.Parent = strut

		-- Achstraeger: bei Vorderraedern zusaetzlich drehbar (Lenkung)
		local hub: BasePart = strut
		local steer: HingeConstraint? = nil
		if front then
			local knuckle = strut:Clone()
			knuckle.Name = "Knuckle"
			knuckle:ClearAllChildren()
			knuckle.Parent = model
			local a0 = Instance.new("Attachment")
			a0.Name = "SteerStrut"
			a0.CFrame = verticalAxis(Vector3.zero)
			a0.Parent = strut
			local a1 = Instance.new("Attachment")
			a1.Name = "SteerKnuckle"
			a1.CFrame = verticalAxis(Vector3.zero)
			a1.Parent = knuckle
			local hinge = Instance.new("HingeConstraint")
			hinge.ActuatorType = Enum.ActuatorType.Servo
			hinge.Attachment0 = a0
			hinge.Attachment1 = a1
			hinge.Name = "Steer"
			-- Glaettung macht der Fahrer-Client, der Servo folgt schnell.
			-- Etwas Reserve ueber MaxSteerAngle fuer das kurveninnere Rad (Ackermann).
			hinge.AngularSpeed = 8
			hinge.LimitsEnabled = true
			hinge.LowerAngle = -(Config.Vehicle.MaxSteerAngle + 8)
			hinge.UpperAngle = Config.Vehicle.MaxSteerAngle + 8
			hinge.Parent = knuckle
			steer = hinge
			hub = knuckle
		end

		local wheel = Instance.new("Part")
		wheel.Name = if front then "WheelFront" else "WheelRear"
		wheel.Shape = Enum.PartType.Cylinder -- Zylinderachse = lokale X-Achse
		wheel.Size = Vector3.new(WHEEL_WIDTH, R * 2, R * 2)
		wheel.CFrame = spawnCFrame * CFrame.new(center)
		wheel.Color = COLORS.dark
		wheel.Material = Enum.Material.Rubber
		wheel.CustomPhysicalProperties = wheelProps
		wheel.CollisionGroup = WHEEL_GROUP
		wheel.Anchored = true
		wheel.Parent = model

		local hubAtt = Instance.new("Attachment")
		hubAtt.Name = "AxleHub"
		hubAtt.Parent = hub
		local wheelAtt = Instance.new("Attachment")
		wheelAtt.Name = "AxleWheel"
		wheelAtt.Parent = wheel
		local axle = Instance.new("HingeConstraint")
		axle.Attachment0 = hubAtt
		axle.Attachment1 = wheelAtt
		axle.Name = "Axle"
		-- Alle Raeder haben einen Motor: hinten Antrieb, ueberall Bremse
		axle.ActuatorType = Enum.ActuatorType.Motor
		axle.MotorMaxAcceleration = math.huge
		axle.Parent = wheel
		wheel:SetAttribute("Front", front)
		wheel:SetAttribute("Driven", not front)

		-- Felge: fuellt das Loch im Reifenmodell
		local rim = Instance.new("Part")
		rim.Name = "Rim"
		rim.Shape = Enum.PartType.Cylinder
		rim.Size = Vector3.new(0.9, R * 1.5, R * 1.5)
		rim.CFrame = wheel.CFrame
		rim.Color = Color3.fromRGB(125, 128, 132)
		rim.Material = Enum.Material.Metal
		rim.CanCollide = false
		rim.CanQuery = false
		rim.CanTouch = false
		rim.Massless = true
		rim.Anchored = true
		rim:SetAttribute("KeepVisible", true)
		rim.Parent = wheel
		weldTo(wheel, rim)

		table.insert(wheels, {
			wheel = wheel,
			strut = strut,
			spring = spring,
			axle = axle,
			steer = steer,
			driven = not front,
		})
	end

	-- Stabilisator: Drehmoment am Fahrgestell, Wert setzt der Fahrer-Client
	local rollAtt = Instance.new("Attachment")
	rollAtt.Name = "RollCenter"
	rollAtt.Parent = chassis
	local antiRoll = Instance.new("Torque")
	antiRoll.Name = "AntiRoll"
	antiRoll.Attachment0 = rollAtt
	antiRoll.RelativeTo = Enum.ActuatorRelativeTo.World
	antiRoll.Torque = Vector3.zero
	antiRoll.Parent = chassis

	makeWheel(-WHEEL_X, FRONT_AXLE_Z, true)
	makeWheel(WHEEL_X, FRONT_AXLE_Z, true)
	makeWheel(-WHEEL_X, REAR_AXLE_Z, false)
	makeWheel(WHEEL_X, REAR_AXLE_Z, false)

	return {
		model = model,
		chassis = chassis,
		driverSeat = driverSeat,
		passengerSeats = passengerSeats,
		door = door :: BasePart,
		doorExit = doorExit,
		wheels = wheels,
		lights = lights,
		windows = windows,
		interiorLights = interiorLights,
		interiorPanels = interiorPanels,
		lightSwitch = switchPlate,
		doorVisuals = {},
		headlights = headlights,
		headParts = headParts,
		tailParts = tailParts,
		brakeLights = brakeLights,
		reverseLights = reverseLights,
		antiRoll = antiRoll,
	}
end

-- Federn passend zur Masse einstellen (nach dem Einfuegen in Workspace).
-- Wird aus der Masse berechnet, damit Aenderungen am Modell die Federung
-- nicht kaputt machen. Zusatzfaktor fuer bis zu 4 Spieler + Passagier.
function RVBuilder.tuneSuspension(rv: RVParts)
	local total = 0
	for _, d in rv.model:GetDescendants() do
		if d:IsA("BasePart") and not d.Massless then
			total += d:GetMass()
		end
	end
	local loadFactor = 1.25
	local perWheel = total * workspace.Gravity * loadFactor / #rv.wheels
	local sag = Config.Vehicle.SuspensionSag
	local stiffness = perWheel / sag
	local wheelMass = total / #rv.wheels
	local damping = 2 * 0.6 * math.sqrt(stiffness * wheelMass) -- leicht unterkritisch gedaempft
	for _, w in rv.wheels do
		w.spring.Stiffness = stiffness
		w.spring.Damping = damping
		-- Gleichgewicht genau in der gebauten Lage
		w.spring.FreeLength = SPRING_LENGTH + sag
		-- Parkbremse, bis ein Fahrer einsteigt
		w.axle.AngularVelocity = 0
		w.axle.MotorMaxTorque = total * workspace.Gravity * R * 0.3
		if w.steer then
			w.steer.ServoMaxTorque = total * workspace.Gravity * 2
		end
	end
	-- Fuer den Fahrer-Client: Kraefte werden aus der Masse berechnet
	rv.chassis:SetAttribute("TotalMass", total)
	return total
end

-- Blender-Modell ---------------------------------------------------------------
-- Liegt in ServerStorage.Assets ein Modell "RV" (Import aus assets/RV.fbx), wird es
-- als sichtbare Huelle an die Greybox geschweisst. Die Greybox bleibt unsichtbar
-- fuer Kollision und Physik zustaendig. Ausrichtung und Massstab kommen aus den
-- Marker-Teilen im Modell, deshalb ist die Import-Einstellung in Studio egal.

local function findMarker(model: Model, name: string): BasePart?
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and string.sub(d.Name, 1, #name) == name then
			return d
		end
	end
	return nil
end

-- Muss aufgerufen werden, solange das Wohnmobil noch verankert (Anchored) ist.
function RVBuilder.attachVisual(rv: RVParts): boolean
	local assets = ServerStorage:FindFirstChild("Assets")
	local template = assets and assets:FindFirstChild("RV")
	if not template or not template:IsA("Model") then
		return false
	end
	local visual = template:Clone()

	local origin = findMarker(visual, "Marker_Origin")
	local front = findMarker(visual, "Marker_Front")
	local right = findMarker(visual, "Marker_Right")
	if not (origin and front and right) then
		warn("[RVBuilder] Assets.RV hat keine Marker_Origin/Front/Right - Modell wird nicht benutzt")
		visual:Destroy()
		return false
	end

	-- Massstab: Marker_Front liegt 17 Studs vor Marker_Origin
	local dist = (front.Position - origin.Position).Magnitude
	if dist > 0.001 and math.abs(17 / dist - 1) > 0.01 then
		visual:ScaleTo(visual:GetScale() * 17 / dist)
	end

	local fwd = (front.Position - origin.Position).Unit
	local rightDir = (right.Position - origin.Position).Unit
	local up = rightDir:Cross(fwd)
	if up.Magnitude < 0.5 then
		warn("[RVBuilder] Marker im RV-Modell liegen falsch - Modell wird nicht benutzt")
		visual:Destroy()
		return false
	end
	local modelFrame = CFrame.fromMatrix(origin.Position, rightDir, up.Unit)
	local floorFrame = rv.chassis.CFrame * CFrame.new(0, -CHASSIS_Y, 0)
	visual:PivotTo(floorFrame * modelFrame:Inverse() * visual:GetPivot())

	-- Greybox unsichtbar machen (Kollision bleibt)
	for _, d in rv.model:GetDescendants() do
		if d:IsA("BasePart") and not d:GetAttribute("KeepVisible") then
			d.Transparency = 1
		end
	end

	-- Scheinwerfer an die Position der Blender-Scheinwerfer setzen
	for _, p in rv.model:GetChildren() do
		if p:IsA("BasePart") and p.Name == "Headlight" then
			local isLeft = rv.chassis.CFrame:PointToObjectSpace(p.Position).X < 0
			local marker = findMarker(visual, if isLeft then "Marker_HeadlightL" else "Marker_HeadlightR")
			if marker then
				local w = p:FindFirstChildOfClass("WeldConstraint")
				if w then
					w:Destroy()
				end
				p.CFrame = rv.chassis.CFrame.Rotation + marker.Position
				weldTo(rv.chassis, p)
			end
		end
	end

	local unknown: { string } = {}
	for _, d in visual:GetDescendants() do
		if not d:IsA("BasePart") then
			continue
		end
		if string.sub(d.Name, 1, 7) == "Marker_" then
			d:Destroy()
			continue
		end
		d.Anchored = true
		d.CanCollide = false
		d.CanQuery = false
		d.CanTouch = false
		d.Massless = true
		if not AssetLook.apply(d) then
			table.insert(unknown, d.Name)
		end
		if string.sub(d.Name, 1, 5) == "Wheel" then
			-- an das naechstgelegene Physik-Rad haengen, damit es sich mitdreht
			local best: BasePart = rv.chassis
			local bestDist = math.huge
			for _, w in rv.wheels do
				local dd = (w.wheel.Position - d.Position).Magnitude
				if dd < bestDist then
					best, bestDist = w.wheel, dd
				end
			end
			weldTo(best, d)
		elseif string.sub(d.Name, 1, 10) == "Light_Head" then
			weldTo(rv.chassis, d)
			table.insert(rv.headParts, d)
		elseif string.sub(d.Name, 1, 10) == "Light_Tail" then
			weldTo(rv.chassis, d)
			table.insert(rv.tailParts, d)
		elseif string.find(d.Name, "_Steer", 1, true) then
			-- Lenkrad: Motor6D um die Lenksaeule, der Client dreht es (Transform)
			local pivot = floorFrame * CFrame.new(-2.8, 3.9, -13.95) * CFrame.Angles(math.rad(-38), 0, 0)
			local m = Instance.new("Motor6D")
			m.Name = "SteerMotor"
			m.Part0 = rv.chassis
			m.Part1 = d
			m.C0 = rv.chassis.CFrame:ToObjectSpace(pivot)
			m.C1 = d.CFrame:ToObjectSpace(pivot)
			m.Parent = d
			d.Anchored = false
			CollectionService:AddTag(d, "SteerWheelPart")
		elseif string.sub(d.Name, 1, 5) == "Door_" then
			weldTo(rv.door, d)
			d:SetAttribute("BaseTransparency", d.Transparency)
			table.insert(rv.doorVisuals, d)
		else
			weldTo(rv.chassis, d)
		end
	end
	if #unknown > 0 then
		warn("[RVBuilder] Unbekannte Teilnamen im RV-Modell (Standardfarbe): " .. table.concat(unknown, ", "))
	end

	-- Sichtbare Blender-Scheiben an die Greybox-Fenster haengen: so faehrt das Glas
	-- mit, wenn der Server das Fenster oeffnet (Vehicle.setWindow).
	for _, pane in rv.windows do
		for _, d in visual:GetDescendants() do
			-- Seitenscheiben heissen "Glass_WinL1" usw. (aeltere Modelle: alles in "Glass")
			if d:IsA("BasePart") and string.sub(d.Name, 1, 5) == "Glass" and not d:GetAttribute("WindowGlass") then
				if (d.Position - pane.Position).Magnitude < 2.5 then
					local old = d:FindFirstChildOfClass("WeldConstraint")
					if old then
						old:Destroy()
					end
					d:SetAttribute("WindowGlass", true)
					weldTo(pane, d)
				end
			end
		end
	end

	-- Die Blender-Huelle ragt vorne und hinten ueber die Greybox hinaus:
	-- unsichtbare Sperren, damit man nicht durch Haube und Stossstange laeuft.
	for _, span in { { -21, -17 }, { 17, 18.4 } } do
		local block = Instance.new("Part")
		block.Name = "Bumper"
		block.Size = Vector3.new(12.4, 6, span[2] - span[1])
		block.CFrame = floorFrame * CFrame.new(0, 3, (span[1] + span[2]) / 2)
		block.Transparency = 1
		block.Massless = true
		block.CanQuery = false
		block.CanTouch = false
		block.CollisionGroup = BODY_GROUP
		block.Parent = visual
		weldTo(rv.chassis, block)
	end

	-- Unter dem Boden ist sonst Platz zum Durchlaufen: unsichtbare Schuerze.
	-- Bleibt ueber dem Boden und innerhalb der Waende (Tuerstufen frei).
	local skirt = Instance.new("Part")
	skirt.Name = "Skirt"
	skirt.Size = Vector3.new(11.6, 4, 39)
	skirt.CFrame = rv.chassis.CFrame * CFrame.new(-0.1, -2.1, -1.3)
	skirt.Transparency = 1
	skirt.Massless = true
	skirt.CanQuery = false
	skirt.CanTouch = false
	skirt.CollisionGroup = BODY_GROUP
	skirt.Parent = visual
	weldTo(rv.chassis, skirt)

	visual.Name = "Visual"
	visual.Parent = rv.model
	return true
end

RVBuilder.WHEEL_RADIUS = R
RVBuilder.GROUND_TO_FLOOR = -(WHEEL_Y - R) -- Hoehe Bodenoberkante ueber Strasse

return RVBuilder
