--!strict
-- Wildwechsel: Ab und zu laeuft ein Reh vor dem Wohnmobil ueber die Strasse. Wer nicht
-- bremst oder ausweicht, rammt es (Motorschaden, evtl. Reifenpanne). Bringt Abwechslung
-- auf den langen Stuecken. Das Tier ist ein verankertes Modell (Blender: Deer), ohne
-- Kollision; getroffen wird per Abstandspruefung zum Wohnmobil.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local GameState = require(script.Parent.GameState)
local Net = require(script.Parent.Parent.Net)
local RoadShape = require(script.Parent.RoadShape)
local DeerRig = require(script.Parent.DeerRig)
local Vehicle = require(script.Parent.Vehicle)
local World = require(script.Parent.World)

local W = Config.Wildlife
local Wildlife = {}

-- Ein Teil des Rehs mit seiner Gelenkkette (Gelenke im Ruheraum des Modells)
type RigPart = { part: BasePart, rest: CFrame, joints: { Vector3 }, kind: string, side: number }

type Deer = {
	model: Model,
	rig: { RigPart }?, -- nil: Modell ohne Einzelteile (Fallback), wird als Ganzes bewegt
	bodyJ: Vector3,
	phase: number,
	pivot0: CFrame, -- Pivot des Modells, wenn sein Boden im Ursprung steht
	from: Vector3, -- Start am Strassenrand
	dir: Vector3, -- Laufrichtung (quer zur Strasse)
	t: number,
	life: number,
	done: boolean,
}

local folder: Folder
local deer: Deer? = nil
local rng = Random.new()
local driveTime = 0
local nextAt = W.FirstDelay

local function piece(parent: Instance, size: Vector3, pos: Vector3, color: Color3): Part
	local p = Instance.new("Part")
	p.Size = size
	p.CFrame = CFrame.new(pos)
	p.Color = color
	p.Material = Enum.Material.Fabric
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Parent = parent
	return p
end

-- Falls das Blender-Modell noch nicht hochgeladen ist: einfaches Reh aus Teilen
local function fallbackDeer(): Model
	local m = Instance.new("Model")
	m.Name = "Deer"
	local fur = Color3.fromRGB(140, 98, 62)
	piece(m, Vector3.new(1.8, 2, 4), Vector3.new(0, 3.4, 0.2), fur)
	piece(m, Vector3.new(0.7, 2.2, 0.8), Vector3.new(0, 4.9, -2.2), fur)
	piece(m, Vector3.new(0.7, 0.8, 1.4), Vector3.new(0, 6, -3.1), fur)
	for _, sx in { -1, 1 } do
		for _, z in { -1.4, 1.9 } do
			piece(m, Vector3.new(0.4, 2.6, 0.4), Vector3.new(sx * 0.55, 1.3, z), Color3.fromRGB(110, 76, 48))
		end
	end
	m.PrimaryPart = m:FindFirstChildWhichIsA("BasePart")
	return m
end

-- Bild-ID der Fell-Textur (assets/textures/Deer_Color.png, einmal in Studio hochladen:
-- Asset Manager > Bilder > Massenimport, dann die Nummer hier eintragen, z. B. "rbxassetid://123456789").
-- Leer lassen = Reh bleibt einfarbig.
local DEER_TEXTURE = ""

local function makeDeer(): (Model, CFrame)
	local m = World.placeProp("Deer", folder, CFrame.new())
	if not m then
		m = fallbackDeer()
		m.Parent = folder
	end
	local model = m :: Model
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			if DEER_TEXTURE ~= "" and d:IsA("MeshPart") then
				d.TextureID = DEER_TEXTURE
				d.Color = Color3.new(1, 1, 1)
			end
		end
	end
	return model, model:GetPivot()
end

-- Teile des Blender-Rehs den Gelenken zuordnen (Namen: ..._LegFLUp, ..._Head..., ..._Tail...)
local function buildRig(model: Model): ({ RigPart }?, Vector3)
	local body = model:FindFirstChild(DeerRig.body, true)
	if not body or not body:IsA("BasePart") then
		return nil, Vector3.zero
	end
	local bodyRest = body.CFrame
	local function joint(name: string): Vector3
		local c = DeerRig.centers[DeerRig.body] :: Vector3
		return bodyRest:PointToWorldSpace((DeerRig.joints[name] :: Vector3) - c)
	end
	local list: { RigPart } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			local n = d.Name
			local fb, lr, seg = string.match(n, "Leg([FB])([LR])(%a+)$")
			local joints: { Vector3 } = {}
			local kind = "body"
			local side = 0
			if fb and lr then
				kind = "leg" .. fb
				side = if lr == "L" then 0 else 1
				table.insert(joints, joint("hip" .. fb .. lr))
				if string.sub(seg, 1, 3) == "Low" then
					table.insert(joints, joint("knee" .. fb .. lr))
					kind = kind .. "Low"
				end
			elseif string.find(n, "Head", 1, true) then
				kind = "head"
				table.insert(joints, joint("head"))
			elseif string.find(n, "Tail", 1, true) then
				kind = "tail"
				table.insert(joints, joint("tail"))
			end
			table.insert(list, { part = d, rest = d.CFrame, joints = joints, kind = kind, side = side })
		end
	end
	return list, bodyRest.Position
end

local function around(j: Vector3, angle: number): CFrame
	return CFrame.new(j) * CFrame.Angles(angle, 0, 0) * CFrame.new(-j)
end

-- Galopp (Springgalopp mit Flugphase): Beinpaare vorn/hinten leicht versetzt, Knie knicken beim Vorschwingen,
-- Koerper nickt, Kopf wippt, Schwanz wedelt. k = 0 Stand ... 1 voller Lauf. Gibt die Hoehe des Sprungs zurueck.
local function animate(d: Deer, base: CFrame, k: number): number
	local rig = d.rig
	if not rig then
		return 0
	end
	local ph = d.phase
	local hop = math.abs(math.sin(ph * 0.5 + 0.4)) * 0.9 * k
	local pitch = math.sin(ph + 0.6) * 0.1 * k
	local bodyTf = around(d.bodyJ, pitch)
	for _, r in rig do
		local cf = r.rest
		if r.kind == "head" then
			cf = around(r.joints[1], -0.12 * k + math.sin(ph + 1.6) * 0.1 * k + math.sin(d.life * 1.3) * 0.03 * (1 - k)) * cf
		elseif r.kind == "tail" then
			cf = around(r.joints[1], 0.5 * k + math.sin(ph * 2) * 0.25 * k) * cf
		elseif r.kind ~= "body" then
			local front = string.sub(r.kind, 4, 4) == "F"
			local p = ph + (if front then 0 else math.pi * 0.9) + (if r.side == 1 then 0.35 else 0) * math.pi
			local swing = math.sin(p) * (if front then 0.75 else 0.65) * k
			local lift = math.max(0, math.cos(p))
			if #r.joints == 2 then
				local bend = -(0.15 + 1.0 * lift * lift) * k
				cf = around(r.joints[1], swing) * around(r.joints[2], bend) * cf
			else
				cf = around(r.joints[1], swing) * cf
			end
		end
		r.part.CFrame = base * CFrame.new(0, hop, 0) * bodyTf * cf
	end
	return hop
end

local function remove()
	if deer then
		deer.model:Destroy()
		deer = nil
	end
end

-- Darf hier ein Tier laufen? Nicht an Orten (dort steht schon etwas) und nicht im Dorf/See.
local function allowed(z: number): boolean
	if z > -200 then
		return false
	end
	local function near(list: { number }): boolean
		for _, v in list do
			if math.abs(z - v) < W.SafeRadius then
				return true
			end
		end
		return false
	end
	if near(World.REST_STOPS) or near(World.WORKSHOPS) or near(World.RIVERS) then
		return false
	end
	if math.abs(z - World.LAKE_Z) < 400 or math.abs(z - World.TOWN_Z) < 320 then
		return false
	end
	return true
end

local function spawn(rvPos: Vector3, rvLook: Vector3)
	-- voraus in Fahrtrichtung (Wohnmobil faehrt nach -Z)
	local z = rvPos.Z - W.SpawnAhead
	if not allowed(z) then
		return
	end
	local side = if rng:NextNumber() < 0.5 then -1 else 1
	local roadX = RoadShape.x(z)
	local edge = World.ROAD_WIDTH / 2 + 9
	local from = Vector3.new(roadX + side * edge, RoadShape.y(z) + 0.4, z)
	local model, pivot0 = makeDeer()
	local rig, bodyJ = buildRig(model)
	deer = {
		model = model,
		rig = rig,
		bodyJ = bodyJ,
		phase = 0,
		pivot0 = pivot0,
		from = from,
		dir = Vector3.new(-side, 0, 0),
		t = 0,
		life = 0,
		done = false,
	}
	local _ = rvLook
	model:PivotTo(CFrame.lookAt(from, from + Vector3.new(-side, 0, 0)) * pivot0)
end

local function hit(d: Deer, pos: Vector3, rv: { chassis: BasePart })
	d.done = true
	Net.fireAll("Notify", "Ein Reh! Der Wagen hat es erwischt ...")
	GameState.setEngine(GameState.getEngine() - W.EngineDamage)
	if rng:NextNumber() < W.TireChance and GameState.getFlatTires() < 4 then
		GameState.setFlatTires(GameState.getFlatTires() + 1)
		Net.fireAll("Notify", "Reifenpanne! Halt an und wechsle den Reifen (hinten am Wohnmobil).")
	end
	-- Tier fliegt weg und verschwindet
	for _, p in d.model:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = false
			p.CanCollide = false
			p.AssemblyLinearVelocity = rv.chassis.CFrame.LookVector * 25 + Vector3.new(rng:NextNumber(-8, 8), rng:NextNumber(18, 30), 0)
			p.AssemblyAngularVelocity = Vector3.new(rng:NextNumber(-6, 6), rng:NextNumber(-6, 6), rng:NextNumber(-6, 6))
		end
	end
	Debris:AddItem(d.model, 2.5)
	deer = nil
	local _ = pos
end

local function step(dt: number)
	if GameState.getRoundState() ~= "Playing" then
		driveTime = 0
		nextAt = W.FirstDelay
		remove()
		return
	end
	local rv = Vehicle.getRV()
	if not rv or not rv.chassis.Parent then
		remove()
		return
	end
	local speed = math.abs(Vehicle.getForwardSpeed())
	local rvPos = rv.chassis.Position
	if not deer then
		if speed >= W.MinSpeed and GameState.getFuel() > 0 then
			driveTime += dt
		end
		if driveTime >= nextAt then
			driveTime = 0
			nextAt = rng:NextNumber(W.IntervalMin, W.IntervalMax)
			spawn(rvPos, rv.chassis.CFrame.LookVector)
		end
		return
	end
	local d = deer :: Deer
	d.life += dt
	-- Tier startet zu rennen, wenn das Wohnmobil naht (so dass es auf der Fahrbahn ist, wenn man ankommt)
	local ahead = rvPos.Z - d.from.Z -- > 0: Tier ist noch voraus
	if d.t == 0 and (ahead < math.max(speed, 20) * 2.2 or d.life > 6) then
		d.t = 0.001
	end
	local run = if d.t > 0 then d.t else 0
	if d.t > 0 then
		d.t += dt
		run = d.t
	end
	local pos = d.from + d.dir * (W.RunSpeed * run)
	local k = math.clamp(run * 4, 0, 1) -- weicher Start: Stand -> Lauf
	d.phase += dt * 9 * k
	pos = Vector3.new(pos.X, RoadShape.y(pos.Z) + 0.4, pos.Z)
	local base = CFrame.lookAt(pos, pos + d.dir)
	if d.rig then
		local _ = animate(d, base, k)
	else
		local gait = if run > 0 then math.sin(run * 14) * 0.25 else 0
		d.model:PivotTo(
			CFrame.lookAt(pos + Vector3.new(0, math.abs(gait), 0), pos + d.dir) * CFrame.Angles(gait * 0.12, 0, 0) * d.pivot0
		)
	end
	-- Treffer: Tier im (leicht vergroesserten) Rechteck des Wohnmobils?
	local lp = rv.chassis.CFrame:PointToObjectSpace(pos)
	if run > 0 and math.abs(lp.X) < 5.2 and math.abs(lp.Z) < 10.5 then
		hit(d, pos, rv)
		return
	end
	-- am anderen Strassenrand angekommen oder zu weit zurueck: weg
	local crossed = W.RunSpeed * run > World.ROAD_WIDTH + 20
	if crossed or rvPos.Z < d.from.Z - 60 or d.life > 25 then
		remove()
	end
end

function Wildlife.init()
	folder = Instance.new("Folder")
	folder.Name = "Wildlife"
	folder.Parent = Workspace
end

function Wildlife.start()
	RunService.Heartbeat:Connect(function(dt)
		local ok, err = pcall(step, dt)
		if not ok then
			warn("[Wildlife] " .. tostring(err))
			remove()
		end
	end)
end

return Wildlife
