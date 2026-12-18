--!strict
-- Verfolger: dunkle Autos tauchen eine Weile nach Rundenstart hinter dem
-- Wohnmobil auf, fahren langsamer als es (Config.Pursuit.Speed) und schiessen,
-- sobald sie nah genug sind. Wer zu lange steht (Tanken, Panne, Reifen), wird
-- eingeholt: Spielende. Fallen sie zu weit zurueck, rutschen sie auf MaxGap nach.
-- Die Autos sind verankerte Teile und werden per CFrame entlang der Strasse
-- bewegt (keine Physik, kein Haengenbleiben).

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local SoundFx = require(ReplicatedStorage.Shared.SoundFx)
local SoundIds = require(ReplicatedStorage.Shared.SoundIds)
local GameState = require(script.Parent.GameState)
local Vehicle = require(script.Parent.Vehicle)
local World = require(script.Parent.World)
local RoadShape = require(script.Parent.RoadShape)

local P = Config.Pursuit

local Pursuers = {}

-- Animierte Panzerteile (Blender: build_props.py pursuer): "*_Turret" dreht sich mit dem Turm,
-- "*_Barrel" zusaetzlich mit Rueckstoss, "*_W<L|R><1-9>" sind Laufrollen/Antriebsrad/Leitrad.
type AnimPart = { part: BasePart, rel: CFrame, kind: string, axis: CFrame?, radius: number }

type Car = {
	model: Model,
	x: number,
	z: number,
	lastShot: number,
	flash: PointLight,
	parts: { AnimPart },
	yaw: number, -- Turmdrehung relativ zur Wanne (rad)
	spin: number, -- zurueckgelegte Strecke fuer die Rollen
	shotAt: number,
	aimPos: Vector3?,
	aimUntil: number,
}

-- Laufwerk: z, y, Radius je Index (gleich wie TANK_WHEELS in build_props.py), x = +-TANK_X
local WHEELS: { [number]: { number } } = {
	[1] = { -4.65, 0.85, 0.8 },
	[2] = { -3.1, 0.85, 0.8 },
	[3] = { -1.55, 0.85, 0.8 },
	[4] = { 0, 0.85, 0.8 },
	[5] = { 1.55, 0.85, 0.8 },
	[6] = { 3.1, 0.85, 0.8 },
	[7] = { 4.65, 0.85, 0.8 },
	[8] = { 6.45, 1.15, 0.95 },
	[9] = { -6.35, 1.0, 0.85 },
}
local TANK_X = 2.6
local TURRET_PIVOT_Z = 0.5
local TURRET_SPEED = 1.6 -- rad/s
local BARREL_RECOIL = 2.4 -- Studs
local HULL_ROCK = math.rad(2.2)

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
local function buildCar(): (Model, PointLight, { AnimPart })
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
	flashHolder.CFrame = CFrame.new(0, 3.7, -12.95)
	if World.placeProp("Pursuer", m, CFrame.new()) then
		local flash = Instance.new("PointLight")
		flash.Range = 45
		flash.Brightness = 18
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
		smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.5), NumberSequenceKeypoint.new(1, 10) })
		smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
		smoke.Color = ColorSequence.new(Color3.fromRGB(70, 70, 70))
		smoke.LightEmission = 0.15
		smoke.Parent = flashHolder
		flashHolder.Parent = m
		m.WorldPivot = CFrame.new()
		-- Auspuff: leichter dunkler Rauch am Heck
		local exhaust = Instance.new("Part")
		exhaust.Name = "Exhaust"
		exhaust.Size = Vector3.new(0.3, 0.3, 0.3)
		exhaust.Transparency = 1
		exhaust.Anchored = true
		exhaust.CanCollide = false
		exhaust.CanQuery = false
		exhaust.CFrame = CFrame.new(1.2, 3.0, 7.7)
		local ex = Instance.new("ParticleEmitter")
		ex.Rate = 7
		ex.Lifetime = NumberRange.new(1, 2)
		ex.Speed = NumberRange.new(3, 6)
		ex.SpreadAngle = Vector2.new(12, 12)
		ex.EmissionDirection = Enum.NormalId.Back
		ex.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 2.4) })
		ex.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1) })
		ex.Color = ColorSequence.new(Color3.fromRGB(45, 45, 45))
		ex.Parent = exhaust
		exhaust.Parent = m
		local parts: { AnimPart } = {}
		for _, d in m:GetDescendants() do
			if not d:IsA("BasePart") then
				continue
			end
			local nm = d.Name
			if nm == "Gun" or string.sub(nm, -7) == "_Barrel" then
				table.insert(parts, { part = d, rel = d.CFrame, kind = "barrel", radius = 1 })
			elseif string.sub(nm, -7) == "_Turret" then
				table.insert(parts, { part = d, rel = d.CFrame, kind = "turret", radius = 1 })
			else
				local side, idx = string.match(nm, "_W([LR])(%d)$")
				local w = idx and WHEELS[tonumber(idx) :: number]
				if side and w then
					local axis = CFrame.new((if side == "L" then -TANK_X else TANK_X), w[2], w[1])
					table.insert(parts, { part = d, rel = d.CFrame, kind = "wheel", axis = axis, radius = w[3] })
				end
			end
		end
		return m, flash, parts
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
	return m, flash, {}
end

local function clearAll()
	for _, c in cars do
		c.model:Destroy()
	end
	table.clear(cars)
	state:SetAttribute("PursuerGap", -1)
end

local function spawnCar(z: number, x: number)
	local m, flash, parts = buildCar()
	local c: Car = {
		model = m,
		x = x,
		z = z,
		lastShot = os.clock(),
		flash = flash,
		parts = parts,
		yaw = 0,
		spin = 0,
		shotAt = -10,
		aimPos = nil,
		aimUntil = 0,
	}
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

-- Turm dreht zum Ziel, Rohr und Wanne reagieren auf den Schuss, Rollen drehen mit der Fahrt
local function animate(c: Car, base: CFrame, dt: number, rvPos: Vector3)
	local now = os.clock()
	local t = now - c.shotAt
	local recoil = 0
	if t < 0.06 then
		recoil = t / 0.06
	elseif t < 1.3 then
		local k = (t - 0.06) / 1.24
		recoil = (1 - k) * (1 - k)
	end
	local root = base * CFrame.Angles(HULL_ROCK * recoil, 0, 0)
	c.model:PivotTo(root)
	if #c.parts == 0 then
		return
	end
	local aim = if c.aimPos and c.aimUntil > now then c.aimPos else rvPos
	local lp = base:PointToObjectSpace(aim)
	local want = math.atan2(-lp.X, -lp.Z)
	local diff = (want - c.yaw + math.pi) % (2 * math.pi) - math.pi
	c.yaw += math.clamp(diff, -TURRET_SPEED * dt, TURRET_SPEED * dt)
	c.spin += P.Speed * dt
	local pivot = CFrame.new(0, 0, TURRET_PIVOT_Z)
	local turretCF = pivot * CFrame.Angles(0, c.yaw, 0) * pivot:Inverse()
	local barrelCF = turretCF * CFrame.new(0, 0, BARREL_RECOIL * recoil)
	for _, a in c.parts do
		if a.kind == "turret" then
			a.part.CFrame = root * turretCF * a.rel
		elseif a.kind == "barrel" then
			a.part.CFrame = root * barrelCF * a.rel
		else
			local axis = a.axis :: CFrame
			a.part.CFrame = root * axis * CFrame.Angles(-c.spin / a.radius, 0, 0) * axis:Inverse() * a.rel
		end
	end
end

-- Druckwelle an der Muendung
local function shockwave(from: Vector3, to: Vector3)
	local ring = Instance.new("Part")
	ring.Name = "MuzzleWave"
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.3, 2, 2)
	ring.Material = Enum.Material.Neon
	ring.Color = Color3.fromRGB(255, 220, 170)
	ring.Transparency = 0.35
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.CFrame = CFrame.lookAt(from, to) * CFrame.new(0, 0, -1) * CFrame.Angles(0, math.rad(90), 0)
	ring.Parent = Workspace
	TweenService:Create(ring, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.3, 16, 16),
		Transparency = 1,
	}):Play()
	Debris:AddItem(ring, 0.4)
end

-- Kanonenschuss: Muendungsfeuer-Kegel, Funken, Rauch, Bodenstaub, fliegende Granate, Einschlag
local function tankFireEffects(c: Car, from: Vector3, aim: Vector3)
	local gun = c.model:FindFirstChild("Gun") :: BasePart
	local smoke = gun:FindFirstChild("MuzzleSmoke") :: ParticleEmitter
	smoke:Emit(30)
	local dir = (aim - from).Unit
	-- Feuerkegel (lang gezogene Kugel) und heller Kern
	for _, spec in { { 4.5, 4.5, 16, 255, 150, 50, 0.12 }, { 2.4, 2.4, 9, 255, 245, 200, 0.07 } } do
		local f = Instance.new("Part")
		f.Name = "MuzzleFire"
		f.Shape = Enum.PartType.Ball
		f.Size = Vector3.new(spec[1], spec[2], spec[3])
		f.Material = Enum.Material.Neon
		f.Color = Color3.fromRGB(spec[4], spec[5], spec[6])
		f.Anchored = true
		f.CanCollide = false
		f.CanQuery = false
		f.CanTouch = false
		f.CastShadow = false
		f.CFrame = CFrame.lookAt(from, aim) * CFrame.new(0, 0, -spec[3] / 2)
		f.Parent = Workspace
		TweenService:Create(f, TweenInfo.new(spec[7], Enum.EasingStyle.Quad), { Transparency = 1, Size = Vector3.new(spec[1] * 0.4, spec[2] * 0.4, spec[3] * 1.4) }):Play()
		Debris:AddItem(f, spec[7] + 0.05)
	end
	-- Funken und Bodenstaub
	local fx = Instance.new("Part")
	fx.Name = "MuzzleFx"
	fx.Anchored = true
	fx.CanCollide = false
	fx.CanQuery = false
	fx.Transparency = 1
	fx.Size = Vector3.one
	fx.CFrame = CFrame.lookAt(from, aim)
	fx.Parent = Workspace
	local sparks = Instance.new("ParticleEmitter")
	sparks.Rate = 0
	sparks.Lifetime = NumberRange.new(0.3, 0.7)
	sparks.Speed = NumberRange.new(40, 90)
	sparks.SpreadAngle = Vector2.new(20, 20)
	sparks.Size = NumberSequence.new(0.35, 0)
	sparks.LightEmission = 1
	sparks.Color = ColorSequence.new(Color3.fromRGB(255, 190, 80))
	sparks.Acceleration = Vector3.new(0, -40, 0)
	sparks.EmissionDirection = Enum.NormalId.Front
	sparks.Parent = fx
	sparks:Emit(40)
	local dust = Instance.new("ParticleEmitter")
	dust.Rate = 0
	dust.Lifetime = NumberRange.new(1.5, 3)
	dust.Speed = NumberRange.new(10, 26)
	dust.SpreadAngle = Vector2.new(80, 80)
	dust.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 9) })
	dust.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 1) })
	dust.Color = ColorSequence.new(Color3.fromRGB(140, 120, 90))
	dust.EmissionDirection = Enum.NormalId.Top
	dust.Parent = fx
	fx.CFrame = c.model:GetPivot() * CFrame.new(0, 0.5, -4)
	dust:Emit(24)
	Debris:AddItem(fx, 4)
	-- Granate fliegt sichtbar zum Ziel, dann Einschlag mit Feuerball und Rauch
	local shell = Instance.new("Part")
	shell.Name = "Shell"
	shell.Size = Vector3.new(0.5, 0.5, 2.4)
	shell.Material = Enum.Material.Neon
	shell.Color = Color3.fromRGB(255, 200, 110)
	shell.Anchored = true
	shell.CanCollide = false
	shell.CanQuery = false
	shell.CanTouch = false
	shell.CFrame = CFrame.lookAt(from, aim)
	shell.Parent = Workspace
	local trail0 = Instance.new("Attachment")
	trail0.Position = Vector3.new(0, 0, 1)
	trail0.Parent = shell
	local trail1 = Instance.new("Attachment")
	trail1.Position = Vector3.new(0, 0, -1)
	trail1.Parent = shell
	local trail = Instance.new("Trail")
	trail.Attachment0 = trail0
	trail.Attachment1 = trail1
	trail.Lifetime = 0.35
	trail.LightEmission = 1
	trail.Color = ColorSequence.new(Color3.fromRGB(255, 170, 70))
	trail.Transparency = NumberSequence.new(0.2, 1)
	trail.WidthScale = NumberSequence.new(1, 0.2)
	trail.Parent = shell
	local flight = math.clamp((aim - from).Magnitude / 420, 0.08, 0.5)
	TweenService:Create(shell, TweenInfo.new(flight, Enum.EasingStyle.Linear), { CFrame = CFrame.lookAt(aim, aim + dir) }):Play()
	Debris:AddItem(shell, flight + 0.05)
	task.delay(flight, function()
		local hitFx = Instance.new("Part")
		hitFx.Name = "ShellImpact"
		hitFx.Anchored = true
		hitFx.CanCollide = false
		hitFx.CanQuery = false
		hitFx.Transparency = 1
		hitFx.Size = Vector3.one
		hitFx.Position = aim
		hitFx.Parent = Workspace
		local fire = Instance.new("ParticleEmitter")
		fire.Rate = 0
		fire.Lifetime = NumberRange.new(0.3, 0.7)
		fire.Speed = NumberRange.new(8, 28)
		fire.SpreadAngle = Vector2.new(180, 180)
		fire.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 4), NumberSequenceKeypoint.new(1, 9) })
		fire.LightEmission = 1
		fire.Color = ColorSequence.new(Color3.fromRGB(255, 150, 50), Color3.fromRGB(120, 40, 10))
		fire.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
		fire.Parent = hitFx
		fire:Emit(26)
		local smk = Instance.new("ParticleEmitter")
		smk.Rate = 0
		smk.Lifetime = NumberRange.new(2, 4)
		smk.Speed = NumberRange.new(4, 14)
		smk.SpreadAngle = Vector2.new(60, 60)
		smk.EmissionDirection = Enum.NormalId.Top
		smk.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 4), NumberSequenceKeypoint.new(1, 16) })
		smk.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
		smk.Color = ColorSequence.new(Color3.fromRGB(50, 48, 46))
		smk.Parent = hitFx
		smk:Emit(18)
		boom(aim)
		Debris:AddItem(hitFx, 5)
	end)
end

-- Ziel: naechster lebender Spieler ausserhalb, sonst das Wohnmobil
local function shoot(c: Car, rvPos: Vector3)
	c.lastShot = os.clock()
	local gun = c.model:FindFirstChild("Gun") :: BasePart
	local from = gun.Position
	SoundFx.play(gun, SoundIds.Gunshot, 0.9, 0.95 + math.random() * 0.1, 3)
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
	c.shotAt = os.clock()
	c.aimPos = targetPos
	c.aimUntil = os.clock() + 1.5
	if isTank then
		-- aus der Naehe schiesst er schnell: die grossen Effekte hoechstens alle 0.6 s
		local lastFx = c.model:GetAttribute("LastFx") :: number?
		if not lastFx or os.clock() - lastFx > 0.6 then
			c.model:SetAttribute("LastFx", os.clock())
			shockwave(from, aim)
			tankFireEffects(c, from, aim)
		else
			tracer(from, aim, 0.3)
		end
	else
		tracer(from, aim, nil)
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
			animate(c, CFrame.new(cx, cy, c.z) * RoadShape.tilt(c.z) * CFrame.Angles(0, steer, 0), dt, rvPos)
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
