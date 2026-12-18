--!strict
-- Belagerung: Steht das Wohnmobil nachts zu lange abseits von Tankstellen und
-- Werkstaetten, kommen Wesen aus dem Wald. Erst haemmern sie an die Tuer, dann
-- brechen sie ein und verletzen alle drinnen. Wer draussen steht, wird sofort
-- angegriffen. Losfahren vertreibt sie, Scheinwerfer bremsen die vorderen.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local GameState = require(script.Parent.GameState)
local Net = require(script.Parent.Parent.Net)
local Vehicle = require(script.Parent.Vehicle)
local World = require(script.Parent.World)
local RoadShape = require(script.Parent.RoadShape)

local Siege = {}

local S = Config.Siege

type Creature = {
	model: Model,
	root: BasePart,
	fleeing: boolean,
	atDoor: number, -- Sekunden am Wagen
	nextHit: number,
	angle: number, -- Platz rund um den Wagen
	parts: { { any } }, -- { Part, Offset }
}

local folder: Folder
local creatures: { Creature } = {}
local stillTime = 0
local nextSpawn = 0
local warned = false
local rng = Random.new()

-- Gelaendehoehe an einer Stelle (Huegel der Strecke)
local function groundAt(p: Vector3): number
	return RoadShape.y(p.Z) * RoadShape.profile(math.abs(p.X - RoadShape.x(p.Z)))
end

local function isNight(): boolean
	local t = Lighting.ClockTime
	return t >= S.NightFrom or t < S.NightTo
end

local function isSafe(pos: Vector3): boolean
	if pos.Z > -150 then
		return true
	end
	for _, z in World.REST_STOPS do
		if math.abs(pos.Z - z) < S.SafeRadius then
			return true
		end
	end
	for _, z in World.WORKSHOPS do
		if math.abs(pos.Z - z) < S.SafeRadius then
			return true
		end
	end
	return false
end

local function bodyPart(model: Model, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Parent = model
	return p
end

-- Lange, duenne Gestalt mit zu langen Armen und gluehenden Augen
local function makeCreature(pos: Vector3): Creature
	local model = Instance.new("Model")
	model.Name = "Creature"
	local skin = Color3.fromRGB(28, 26, 26)
	local root = bodyPart(model, "Root", Vector3.new(1.6, 6, 1), CFrame.new(pos + Vector3.new(0, 7 + groundAt(pos), 0)), skin, Enum.Material.Slate)
	local rcf = root.CFrame
	local parts: { { any } } = {}
	local function add(name: string, size: Vector3, offset: CFrame, color: Color3?, mat: Enum.Material?)
		local p = bodyPart(model, name, size, rcf * offset, color or skin, mat or Enum.Material.Slate)
		table.insert(parts, { p, offset })
		return p
	end
	add("Head", Vector3.new(1.4, 1.8, 1.4), CFrame.new(0, 4.1, -0.2) * CFrame.Angles(0.3, 0, 0.2))
	for _, s in { -1, 1 } do
		add("Arm", Vector3.new(0.45, 7.5, 0.45), CFrame.new(s * 1.2, -0.6, -0.6) * CFrame.Angles(0.35, 0, s * 0.12))
		add("Leg", Vector3.new(0.55, 4.5, 0.55), CFrame.new(s * 0.5, -5, 0))
		local eye = add("Eye", Vector3.new(0.25, 0.25, 0.1), CFrame.new(s * 0.32, 4.3, -0.95), Color3.fromRGB(255, 40, 30), Enum.Material.Neon)
		if s > 0 then
			local light = Instance.new("PointLight")
			light.Color = Color3.fromRGB(255, 40, 30)
			light.Range = 8
			light.Brightness = 2
			light.Parent = eye
		end
	end
	model.PrimaryPart = root
	model:SetAttribute("Creature", true)
	model.Parent = folder
	local c: Creature = {
		model = model,
		root = root,
		fleeing = false,
		atDoor = 0,
		nextHit = 0,
		angle = rng:NextNumber(0, math.pi * 2),
		parts = parts,
	}
	return c
end

local function place(c: Creature, cf: CFrame)
	c.root.CFrame = cf
	for _, entry in c.parts do
		(entry[1] :: Part).CFrame = cf * (entry[2] :: CFrame)
	end
end

local function clearAll()
	for _, c in creatures do
		c.model:Destroy()
	end
	table.clear(creatures)
	stillTime = 0
	warned = false
end

local function hurt(player: Player, amount: number)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health > 0 then
		hum:TakeDamage(amount)
	end
end

local function step(dt: number)
	if GameState.getRoundState() ~= "Playing" then
		if #creatures > 0 then
			clearAll()
		end
		return
	end
	local rv = Vehicle.getRV()
	if not rv or not rv.chassis.Parent then
		return
	end
	local ch = rv.chassis
	local rvPos = ch.Position
	local speed = math.abs(Vehicle.getForwardSpeed())
	local now = os.clock()

	local threatened = isNight() and not isSafe(rvPos)
	if speed < 2 and threatened then
		stillTime += dt
	else
		stillTime = 0
	end

	-- Neue Wesen
	if stillTime > S.StartAfter and #creatures < S.MaxCreatures and now >= nextSpawn then
		nextSpawn = now + S.SpawnInterval
		local a = rng:NextNumber(0, math.pi * 2)
		local pos = rvPos + Vector3.new(math.cos(a), 0, math.sin(a)) * S.SpawnDistance
		table.insert(creatures, makeCreature(Vector3.new(pos.X, 0, pos.Z)))
		if not warned then
			warned = true
			Net.fireAll("Notify", "Da bewegt sich etwas zwischen den Baeumen ...")
		end
	end

	local headlights = rv.model:GetAttribute("Headlights") == true
	for i = #creatures, 1, -1 do
		local c = creatures[i]
		local pos = c.root.Position
		local flat = Vector3.new(pos.X, 0, pos.Z)
		local center = Vector3.new(rvPos.X, 0, rvPos.Z)
		if speed > 10 or not threatened then
			c.fleeing = true
		end
		if c.fleeing then
			local away = flat - center
			away = if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis
			local nextPos = flat + away * S.FleeSpeed * dt
			place(c, CFrame.lookAt(nextPos + Vector3.new(0, 7 + groundAt(nextPos), 0), nextPos + away + Vector3.new(0, 7 + groundAt(nextPos), 0)))
			if (nextPos - center).Magnitude > 160 then
				c.model:Destroy()
				table.remove(creatures, i)
			end
		else
			-- Ziel: ein Platz rund um den Wagen, das erste Wesen an die Tuer (rechts)
			local target = if i == 1
				then (ch.CFrame * CFrame.new(8, 0, -4)).Position
				else center + Vector3.new(math.cos(c.angle), 0, math.sin(c.angle)) * 11
			target = Vector3.new(target.X, 0, target.Z)
			local dir = target - flat
			local dist = dir.Magnitude
			local v = S.Speed
			local rel = flat - center
			if headlights and rel.Magnitude > 0.1 and rel.Unit:Dot(ch.CFrame.LookVector) > 0.5 then
				v *= S.LightScare
			end
			local nextPos = if dist > 0.5 then flat + dir.Unit * math.min(v * dt, dist) else flat
			-- leichtes Schwanken beim Gehen
			local sway = math.sin(now * 6 + c.angle) * 0.08
			place(c, CFrame.lookAt(nextPos + Vector3.new(0, 7 + groundAt(nextPos), 0), center + Vector3.new(0, 7 + groundAt(nextPos), 0)) * CFrame.Angles(0, 0, sway))

			if (nextPos - center).Magnitude < S.AttackRange then
				c.atDoor += dt
				if now >= c.nextHit then
					c.nextHit = now + S.AttackInterval
					local broke = c.atDoor > S.BreakInTime
					for _, p in Players:GetPlayers() do
						local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
						if r and r:IsA("BasePart") then
							if Vehicle.isInside(r.Position) then
								if broke then
									hurt(p, S.DamageInside)
								end
							elseif (r.Position - nextPos).Magnitude < 20 then
								hurt(p, S.DamageOutside)
							end
						end
					end
					if i == 1 then
						Net.fireAll(
							"Notify",
							if broke then "Sie sind drin! FAHRT LOS!" else "Etwas haemmert gegen die Tuer!"
						)
					end
				end
			end
		end
	end
end

function Siege.init()
	folder = Instance.new("Folder")
	folder.Name = "Creatures"
	folder.Parent = Workspace
	local state = ReplicatedStorage:WaitForChild("GameState")
	state:GetAttributeChangedSignal("RoundNumber"):Connect(clearAll)
end

function Siege.start()
	RunService.Heartbeat:Connect(step)
end

return Siege
