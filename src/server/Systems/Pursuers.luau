--!strict
-- Verfolger: dunkle Autos tauchen eine Weile nach Rundenstart hinter dem
-- Wohnmobil auf, fahren langsamer als es (Config.Pursuit.Speed) und schiessen,
-- sobald sie nah genug sind. Wer zu lange steht (Tanken, Panne, Reifen), wird
-- eingeholt: Spielende. Fallen sie zu weit zurueck, rutschen sie auf MaxGap nach.
-- Die Autos sind verankerte Teile und werden per CFrame entlang der Strasse
-- bewegt (keine Physik, kein Haengenbleiben).

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local GameState = require(script.Parent.GameState)
local Vehicle = require(script.Parent.Vehicle)
local World = require(script.Parent.World)
local RoadShape = require(script.Parent.RoadShape)

local P = Config.Pursuit

local Pursuers = {}

type Car = { model: Model, x: number, z: number, lastShot: number, flash: PointLight }

local cars: { Car } = {}
local folder: Folder
local state: Folder
local rng = Random.new()
local lastRound = -1
local roundStart = 0
local caught = false
local rampage = 0 -- Sekunden Dauerfeuer aus der Naehe

local function piece(m: Model, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat
	if shape then
		p.Shape = shape
	end
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = m
	return p
end

-- Schwarzer Wagen, Front zeigt nach -Z (Fahrtrichtung), Unterkante bei y = 0
local function buildCar(): (Model, PointLight)
	local m = Instance.new("Model")
	m.Name = "Pursuer"
	local flashHolder = Instance.new("Part")
	flashHolder.Name = "Gun"
	flashHolder.Size = Vector3.new(0.3, 0.3, 0.3)
	flashHolder.Transparency = 1
	flashHolder.Anchored = true
	flashHolder.CanCollide = false
	flashHolder.CanQuery = false
	-- Kanonenmuendung des Panzer-Modells (Blender: build_props.py pursuer)
	flashHolder.CFrame = CFrame.new(0, 4.4, -9.4)
	if World.placeProp("Pursuer", m, CFrame.new()) then
		local flash = Instance.new("PointLight")
		flash.Range = 30
		flash.Brightness = 10
		flash.Color = Color3.fromRGB(255, 200, 120)
		flash.Enabled = false
		flash.Parent = flashHolder
		local smoke = Instance.new("ParticleEmitter")
		smoke.Name = "MuzzleSmoke"
		smoke.Enabled = false
		smoke.Rate = 0
		smoke.Lifetime = NumberRange.new(1.2, 2.2)
		smoke.Speed = NumberRange.new(6, 18)
		smoke.SpreadAngle = Vector2.new(14, 14)
		smoke.EmissionDirection = Enum.NormalId.Front
		smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 5) })
		smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
		smoke.Color = ColorSequence.new(Color3.fromRGB(70, 70, 70))
		smoke.LightEmission = 0.15
		smoke.Parent = flashHolder
		flashHolder.Parent = m
		m.WorldPivot = CFrame.new()
		return m, flash
	end
	local black = Color3.fromRGB(22, 22, 25)
	local glass = Color3.fromRGB(15, 18, 22)
	piece(m, "Body", Vector3.new(6.6, 2.2, 15), CFrame.new(0, 2.0, 0), black, Enum.Material.Metal)
	piece(m, "Cabin", Vector3.new(6, 1.9, 7), CFrame.new(0, 4.05, 1), black, Enum.Material.Metal)
	piece(m, "Windshield", Vector3.new(5.6, 1.6, 0.2), CFrame.new(0, 4.0, -2.55) * CFrame.Angles(math.rad(-25), 0, 0), glass, Enum.Material.Glass)
	for _, s in { -1, 1 } do
		piece(m, "SideWindow", Vector3.new(0.1, 1.3, 5.6), CFrame.new(s * 3.02, 4.1, 1), glass, Enum.Material.Glass)
		for _, wz in { -4.8, 4.8 } do
			piece(m, "Wheel", Vector3.new(1.4, 2.6, 2.6), CFrame.new(s * 3.0, 1.3, wz), Color3.fromRGB(15, 15, 15), Enum.Material.Rubber, Enum.PartType.Cylinder)
		end
		local lamp = piece(m, "Headlight", Vector3.new(1.4, 0.5, 0.2), CFrame.new(s * 2.3, 2.3, -7.55), Color3.fromRGB(255, 245, 210), Enum.Material.Neon)
		if s > 0 then
			local spot = Instance.new("SpotLight")
			spot.Face = Enum.NormalId.Front
			spot.Range = 60
			spot.Angle = 50
			spot.Brightness = 3
			spot.Color = Color3.fromRGB(255, 240, 210)
			spot.Parent = lamp
		end
		piece(m, "TailLight", Vector3.new(1.4, 0.4, 0.2), CFrame.new(s * 2.4, 2.4, 7.55), Color3.fromRGB(150, 10, 10), Enum.Material.Neon)
	end
	piece(m, "Bumper", Vector3.new(6.8, 0.6, 0.6), CFrame.new(0, 1.2, -7.6), Color3.fromRGB(60, 60, 62), Enum.Material.Metal)
	-- Schuetze im Beifahrerfenster: Muendungsfeuer
	local gun = piece(m, "Gun", Vector3.new(0.3, 0.3, 2.2), CFrame.new(3.4, 4.0, -1), Color3.fromRGB(30, 30, 30), Enum.Material.Metal)
	local flash = Instance.new("PointLight")
	flash.Range = 14
	flash.Brightness = 6
	flash.Color = Color3.fromRGB(255, 200, 120)
	flash.Enabled = false
	flash.Parent = gun
	m.WorldPivot = CFrame.new()
	return m, flash
end

local function clearAll()
	for _, c in cars do
		c.model:Destroy()
	end
	table.clear(cars)
	state:SetAttribute("PursuerGap", -1)
end

local function spawnCar(z: number, x: number)
	local m, flash = buildCar()
	local c: Car = { model = m, x = x, z = z, lastShot = os.clock(), flash = flash }
	m:PivotTo(CFrame.new(RoadShape.x(c.z) + c.x, 0.4 + RoadShape.y(c.z), c.z))
	m.Parent = folder
	table.insert(cars, c)
end

local function tracer(from: Vector3, to: Vector3, thick: number?)
	local dist = (to - from).Magnitude
	local w = thick or 0.12
	local p = Instance.new("Part")
	p.Name = "Tracer"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = Color3.fromRGB(255, 210, 120)
	p.Size = Vector3.new(w, w, dist)
	p.CFrame = CFrame.lookAt((from + to) / 2, to)
	p.Parent = Workspace
	Debris:AddItem(p, 0.08)
end

-- Ein sichtbares Teil des Wohnmobils wegschiessen
local function breakPart()
	local rv = Vehicle.getRV()
	if not rv then
		return
	end
	local visible: { BasePart } = {}
	for _, d in rv.model:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 and not d:IsA("Seat") and not d:IsA("VehicleSeat") then
			table.insert(visible, d)
		end
	end
	if #visible == 0 then
		return
	end
	local part = visible[rng:NextInteger(1, #visible)]
	local chunk = part:Clone()
	chunk:ClearAllChildren()
	chunk.Anchored = false
	chunk.CanCollide = false
	chunk.Massless = false
	chunk.Parent = Workspace
	chunk.AssemblyLinearVelocity = Vector3.new(rng:NextNumber(-30, 30), rng:NextNumber(20, 50), rng:NextNumber(-30, 30))
	chunk.AssemblyAngularVelocity = Vector3.new(rng:NextNumber(-8, 8), rng:NextNumber(-8, 8), rng:NextNumber(-8, 8))
	Debris:AddItem(chunk, 3)
	part.Transparency = 1
end

local function boom(pos: Vector3)
	local e = Instance.new("Explosion")
	e.BlastPressure = 0
	e.DestroyJointRadiusPercent = 0
	e.BlastRadius = 14
	e.Position = pos
	e.Parent = Workspace
end

-- Ziel: naechster lebender Spieler ausserhalb, sonst das Wohnmobil
local function shoot(c: Car, rvPos: Vector3)
	c.lastShot = os.clock()
	local gun = c.model:FindFirstChild("Gun") :: BasePart
	local from = gun.Position
	local target: Humanoid? = nil
	local targetPos = rvPos + Vector3.new(0, 4, 0)
	local best = P.ShootRange
	for _, p in Players:GetPlayers() do
		local char = p.Character
		local r = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if r and hum and hum.Health > 0 and not Vehicle.isInside(r.Position) then
			local d = (r.Position - from).Magnitude
			if d < best then
				best = d
				target = hum
				targetPos = r.Position
			end
		end
	end
	local hit = rng:NextNumber() < 0.6
	local aim = if hit then targetPos else targetPos + Vector3.new(rng:NextNumber(-6, 6), rng:NextNumber(-1, 4), rng:NextNumber(-6, 6))
	local isTank = gun:FindFirstChild("MuzzleSmoke") ~= nil
	tracer(from, aim, if isTank then 0.45 else nil)
	if isTank then
		-- Kanonenschuss: Muendungsfeuer + Rauch, Einschlag mit Explosionseffekt (ohne Druck)
		local smoke = gun:FindFirstChild("MuzzleSmoke") :: ParticleEmitter
		smoke:Emit(18)
		local fire = Instance.new("Part")
		fire.Name = "MuzzleFire"
		fire.Shape = Enum.PartType.Ball
		fire.Size = Vector3.new(3.2, 3.2, 3.2)
		fire.Material = Enum.Material.Neon
		fire.Color = Color3.fromRGB(255, 170, 70)
		fire.Anchored = true
		fire.CanCollide = false
		fire.CanQuery = false
		fire.CanTouch = false
		fire.CFrame = CFrame.lookAt(from, aim) * CFrame.new(0, 0, -1.6)
		fire.Parent = Workspace
		Debris:AddItem(fire, 0.1)
		boom(aim)
	end
	if rampage > 0 and not target then
		breakPart()
		if rng:NextNumber() < 0.05 and GameState.getFlatTires() < 4 then
			GameState.setFlatTires(GameState.getFlatTires() + 1)
		end
	end
	c.flash.Enabled = true
	task.delay(0.07, function()
		c.flash.Enabled = false
	end)
	if not hit then
		return
	end
	if target then
		target:TakeDamage(P.PlayerDamage)
	else
		GameState.setEngine(math.max(0, GameState.getEngine() - P.EngineDamage))
	end
end

function Pursuers.init()
	state = ReplicatedStorage:WaitForChild("GameState") :: Folder
	state:SetAttribute("PursuerGap", -1)
	folder = Instance.new("Folder")
	folder.Name = "Pursuers"
	folder.Parent = Workspace
end

function Pursuers.start()
	local last = os.clock()
	while true do
		task.wait(0.05)
		local now = os.clock()
		local dt = math.min(now - last, 0.2)
		last = now
		if GameState.getRoundState() ~= "Playing" then
			if #cars > 0 then
				clearAll()
			end
			continue
		end
		local round = state:GetAttribute("RoundNumber") :: number
		if round ~= lastRound then
			clearAll()
			lastRound = round
			roundStart = 0
			caught = false
			rampage = 0
		end
		local rv = Vehicle.getRV()
		if not rv or not rv.chassis.Parent then
			continue
		end
		local rvPos = rv.chassis.Position
		-- Uhr laeuft erst, wenn das Wohnmobil weit genug vom Start weg ist
		if roundStart == 0 then
			if rvPos.Z < World.ROAD_START_Z - 300 then
				roundStart = now
			else
				continue
			end
		end
		local elapsed = now - roundStart
		local wanted = if elapsed < P.StartDelay then 0 else math.min(P.Max, 1 + (elapsed - P.StartDelay) // P.ExtraEvery)
		while #cars < wanted do
			spawnCar(rvPos.Z + P.SpawnGap + #cars * 40, if #cars % 2 == 0 then 7 else -7)
		end
		local nearest = math.huge
		for i, c in cars do
			-- nachruecken, aber nie vor das Wohnmobil; Abstand untereinander halten
			local minZ = rvPos.Z + 30 + (i - 1) * 18
			if c.z - rvPos.Z > P.MaxGap then
				c.z = rvPos.Z + P.MaxGap + (i - 1) * 30
			end
			c.z = math.max(c.z - P.Speed * dt, minZ)
			-- c.x ist der Abstand zur Strassenmitte (die Strasse hat Kurven und Huegel)
			local laneX = math.clamp(rvPos.X - RoadShape.x(rvPos.Z) + (if i == 1 then 0 elseif i % 2 == 0 then -8 else 8), -10, 10)
			c.x += (laneX - c.x) * math.min(dt * 0.8, 1)
			local steer = math.atan2(-(laneX - c.x) * 0.3, 8)
			local cx, cy = RoadShape.x(c.z) + c.x, 0.4 + RoadShape.y(c.z)
			c.model:PivotTo(CFrame.new(cx, cy, c.z) * RoadShape.tilt(c.z) * CFrame.Angles(0, steer, 0))
			local gap = c.z - rvPos.Z
			nearest = math.min(nearest, gap)
			local close = gap < P.CatchDistance
			if gap < P.ShootRange and now - c.lastShot > (if close then P.RampageInterval else P.ShootInterval) then
				shoot(c, rvPos)
			end
		end
		rampage = if nearest < P.CatchDistance then rampage + dt else 0
		if rampage > P.RampageTime and not caught then
			caught = true
			boom(rvPos)
			GameState.requestGameOver("Eingeholt - die Verfolger haben alles zerschossen.")
		end
		state:SetAttribute("PursuerGap", if nearest < math.huge then math.floor(nearest) else -1)
	end
end

return Pursuers
