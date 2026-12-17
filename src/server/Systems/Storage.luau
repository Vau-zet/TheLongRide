--!strict
-- Stauraum im Wohnmobil:
--  * Schraenke (Kueche rechts, Unterschrank links): Tueren oeffnen, Essen/Wasser
--    einlagern oder herausnehmen. Gemeinsamer Vorrat StoredFood/StoredWater.
--  * Dachtraeger: zeigt Ersatzreifen (SpareTires) und Reservekanister (FuelCans)
--    als Ladung auf dem Dach. Kanister fuellt man an der Leiter hinten ein.
-- Werte liegen als Attribute in ReplicatedStorage.GameState.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local SoundFx = require(ReplicatedStorage.Shared.SoundFx)
local SoundIds = require(ReplicatedStorage.Shared.SoundIds)
local GameState = require(script.Parent.GameState)
local Net = require(script.Parent.Parent.Net)

local S = Config.Storage
local Storage = {}

local state: Folder

-- Schraenke in Boden-Koordinaten des Wohnmobils (wie tools/blender/build_rv.py)
local CABINETS = {
	{ tag = "R", name = "Küchenschrank", pos = Vector3.new(2.6, 1.8, 3.4), size = Vector3.new(0.6, 3.4, 8.8) },
	{ tag = "L", name = "Schrank", pos = Vector3.new(-2.9, 1.8, 4.5), size = Vector3.new(0.6, 3.4, 7) },
}
local OPEN_ANGLE = math.rad(100)

type DoorPart = { part: BasePart, closed: CFrame }
type Door = { parts: { DoorPart }, hinge: CFrame, angle: number }

local function getNum(attr: string): number
	return (state:GetAttribute(attr) :: number?) or 0
end

local function setNum(attr: string, v: number)
	state:SetAttribute(attr, v)
end

local function reset()
	setNum("StoredFood", 0)
	setNum("StoredWater", 0)
	setNum("FuelCans", 0)
end

-- Essen/Wasser dazulegen: erst ins Inventar, wenn voll in die Schraenke.
-- Gibt "bag", "cabinet" oder nil (kein Platz) zurueck.
function Storage.addSupply(attr: "Food" | "Water"): string?
	if getNum(attr) < Config.Needs.CarryMax then
		setNum(attr, getNum(attr) + 1)
		return "bag"
	end
	local stored = "Stored" .. attr
	if getNum(stored) < S.CabinetMax then
		setNum(stored, getNum(stored) + 1)
		return "cabinet"
	end
	return nil
end

function Storage.canAddSpareTire(): boolean
	return GameState.getSpareTires() < S.RoofTires
end

function Storage.canAddFuelCan(): boolean
	return getNum("FuelCans") < S.RoofCans
end

function Storage.addFuelCan()
	setNum("FuelCans", getNum("FuelCans") + 1)
end

-- Tueren -------------------------------------------------------------------------

local function reweld(chassis: BasePart, part: BasePart, cf: CFrame)
	for _, c in part:GetChildren() do
		if c:IsA("WeldConstraint") then
			c:Destroy()
		end
	end
	part.CFrame = cf
	local w = Instance.new("WeldConstraint")
	w.Part0 = chassis
	w.Part1 = part
	w.Parent = part
end

-- Sammelt CabDoor_/CabHandle_-Teile des Blender-Modells nach Tuer-Kennung (R1, L2 ...).
local function collectDoors(visual: Instance?, chassis: BasePart, floor: CFrame): { [string]: { Door } }
	local byTag: { [string]: { Door } } = {}
	if not visual then
		return byTag
	end
	local groups: { [string]: { BasePart } } = {}
	for _, d in visual:GetDescendants() do
		if d:IsA("BasePart") then
			local id = string.match(d.Name, "^CabDoor_(%u%d+)") or string.match(d.Name, "^CabHandle_(%u%d+)")
			if id then
				groups[id] = groups[id] or {}
				table.insert(groups[id], d)
			end
		end
	end
	for id, list in groups do
		-- Tuerblatt finden (groesstes Teil), Scharnier an seiner vorderen Kante (kleinstes z)
		local panel = list[1]
		for _, p in list do
			if p.Size.Magnitude > panel.Size.Magnitude then
				panel = p
			end
		end
		local lp = floor:ToObjectSpace(panel.CFrame)
		local ext = (lp.RightVector * panel.Size.X):Abs() + (lp.UpVector * panel.Size.Y):Abs() + (lp.LookVector * panel.Size.Z):Abs()
		local hingeLocal = CFrame.new(lp.Position.X, lp.Position.Y, lp.Position.Z - ext.Z / 2)
		-- Tuer schwingt zur Gangseite (zur Mitte hin auf)
		local angle = if lp.Position.X > 0 then -OPEN_ANGLE else OPEN_ANGLE
		local door: Door = { parts = {}, hinge = hingeLocal, angle = angle }
		for _, p in list do
			table.insert(door.parts, { part = p, closed = floor:ToObjectSpace(p.CFrame) })
		end
		local tag = string.sub(id, 1, 1)
		byTag[tag] = byTag[tag] or {}
		table.insert(byTag[tag], door)
	end
	return byTag
end

-- amount: 0 = zu, 1 = ganz offen
local function poseDoors(chassis: BasePart, floorOffset: CFrame, doors: { Door }, amount: number)
	local floor = chassis.CFrame * floorOffset
	for _, door in doors do
		local move = door.hinge * CFrame.Angles(0, door.angle * amount, 0) * door.hinge:Inverse()
		for _, dp in door.parts do
			reweld(chassis, dp.part, floor * move * dp.closed)
		end
	end
end

-- Türen schwingen sichtbar auf/zu (statt zu springen)
local doorAnim: { [{ Door }]: { token: number, amount: number } } = {}
local function setDoors(chassis: BasePart, floorOffset: CFrame, doors: { Door }, open: boolean)
	local st = doorAnim[doors] or { token = 0, amount = 0 }
	doorAnim[doors] = st
	st.token += 1
	local token = st.token
	local target = if open then 1 else 0
	local first = doors[1] and doors[1].parts[1]
	if first then
		SoundFx.play(first.part, SoundIds.Cabinet, 0.45, if open then 1.15 else 1.3, 2)
	end
	task.spawn(function()
		while st.amount ~= target do
			local dt = task.wait()
			if token ~= st.token or not chassis.Parent then
				return
			end
			st.amount = if target > st.amount then math.min(target, st.amount + dt / 0.35) else math.max(target, st.amount - dt / 0.3)
			local a = st.amount
			poseDoors(chassis, floorOffset, doors, a * a * (3 - 2 * a))
		end
	end)
end

local function prompt(parent: Instance, action: string, key: Enum.KeyCode, hold: number?): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.KeyboardKeyCode = key
	-- Controller: jede Taste eigener Knopf, sonst liegen alle auf X
	local pad = ({ [Enum.KeyCode.E] = Enum.KeyCode.ButtonX, [Enum.KeyCode.R] = Enum.KeyCode.ButtonY, [Enum.KeyCode.Q] = Enum.KeyCode.ButtonB }) :: { [Enum.KeyCode]: Enum.KeyCode }
	p.GamepadKeyCode = pad[key] or Enum.KeyCode.ButtonX
	p.HoldDuration = hold or 0
	p.MaxActivationDistance = 7
	p.RequiresLineOfSight = false
	p.Parent = parent
	return p
end

local function holderPart(name: string, chassis: BasePart, floorOffset: CFrame, pos: Vector3, size: Vector3, parent: Instance): Part
	local h = Instance.new("Part")
	h.Name = name
	h.Size = size
	h.Transparency = 1
	h.CanCollide = false
	h.CanQuery = false
	h.CanTouch = false
	h.Massless = true
	h.CFrame = chassis.CFrame * floorOffset * CFrame.new(pos)
	local w = Instance.new("WeldConstraint")
	w.Part0 = chassis
	w.Part1 = h
	w.Parent = h
	h.Parent = parent
	return h
end

local function playing(player: Player): boolean
	return GameState.getRoundState() == "Playing" and player:GetAttribute("Alive") == true
end

local function moveOne(player: Player, toCabinet: boolean)
	if not playing(player) then
		return
	end
	local moved: { string } = {}
	for _, attr in { "Food", "Water" } do
		local from, to = attr, "Stored" .. attr
		local cap = S.CabinetMax
		if not toCabinet then
			from, to = to, from
			cap = Config.Needs.CarryMax
		end
		if getNum(from) > 0 and getNum(to) < cap then
			setNum(from, getNum(from) - 1)
			setNum(to, getNum(to) + 1)
			table.insert(moved, if attr == "Food" then "Essen" else "Wasser")
		end
	end
	if #moved == 0 then
		Net.fire(player, "Notify", if toCabinet then "Nichts zum Einlagern (oder Schrank voll)." else "Nichts zum Herausnehmen (oder Inventar voll).")
		return
	end
	Net.fire(
		player,
		"Notify",
		string.format("%s %s. Schrank: %d Essen, %d Wasser.", table.concat(moved, " und "), if toCabinet then "eingelagert" else "genommen", getNum("StoredFood"), getNum("StoredWater"))
	)
end

local function useFuelCan(player: Player)
	if not playing(player) then
		return
	end
	if getNum("FuelCans") <= 0 then
		Net.fire(player, "Notify", "Kein Kanister auf dem Dach.")
		return
	end
	if Config.FuelMax - GameState.getFuel() < 1 then
		Net.fire(player, "Notify", "Der Tank ist schon voll.")
		return
	end
	setNum("FuelCans", getNum("FuelCans") - 1)
	local before = GameState.getFuel()
	GameState.setFuel(before + Config.Passenger.CanisterLiters)
	Net.fireAll("Notify", string.format("%s hat einen Kanister vom Dach eingefüllt (+%d Liter).", player.DisplayName, math.floor(GameState.getFuel() - before)))
end

-- Dachladung je nach Vorrat ein-/ausblenden
local function collectRoof(visual: Instance?): ({ [number]: { BasePart } }, { [number]: { BasePart } })
	local tires: { [number]: { BasePart } } = {}
	local cans: { [number]: { BasePart } } = {}
	if not visual then
		return tires, cans
	end
	for _, d in visual:GetDescendants() do
		if d:IsA("BasePart") then
			local t = string.match(d.Name, "^RoofTire_(%d+)") or string.match(d.Name, "^RoofRim_(%d+)")
			local c = string.match(d.Name, "^RoofCanCap_(%d+)") or string.match(d.Name, "^RoofCan_(%d+)")
			if t then
				local n = tonumber(t) :: number
				tires[n] = tires[n] or {}
				table.insert(tires[n], d)
			elseif c then
				local n = tonumber(c) :: number
				cans[n] = cans[n] or {}
				table.insert(cans[n], d)
			end
		end
	end
	return tires, cans
end

local function showCount(groups: { [number]: { BasePart } }, count: number)
	for n, list in groups do
		for _, p in list do
			p.Transparency = if n <= count then 0 else 1
		end
	end
end

-- Wird von Vehicle.spawnRV aufgerufen, nachdem das Wohnmobil fertig ist.
function Storage.attach(model: Model, chassis: BasePart, floorOffset: CFrame)
	local visual = model:FindFirstChild("Visual")
	local floor = chassis.CFrame * floorOffset
	local doorsByTag = collectDoors(visual, chassis, floor)
	local conns: { RBXScriptConnection } = {}

	for _, cab in CABINETS do
		local holder = holderPart("Storage_" .. cab.tag, chassis, floorOffset, cab.pos, cab.size, model)
		local isOpen = false
		local toggle = prompt(holder, "Öffnen", Enum.KeyCode.E)
		local put = prompt(holder, "Einlagern", Enum.KeyCode.R)
		local take = prompt(holder, "Herausnehmen", Enum.KeyCode.Q)
		put.Enabled, take.Enabled = false, false
		local function refresh()
			local text = string.format("%s (Essen %d, Wasser %d)", cab.name, getNum("StoredFood"), getNum("StoredWater"))
			for _, p in { toggle, put, take } do
				p.ObjectText = text
			end
		end
		refresh()
		table.insert(conns, state:GetAttributeChangedSignal("StoredFood"):Connect(refresh))
		table.insert(conns, state:GetAttributeChangedSignal("StoredWater"):Connect(refresh))
		toggle.Triggered:Connect(function(player)
			if not playing(player) then
				return
			end
			isOpen = not isOpen
			toggle.ActionText = if isOpen then "Schließen" else "Öffnen"
			put.Enabled, take.Enabled = isOpen, isOpen
			local doors = doorsByTag[cab.tag]
			if doors then
				setDoors(chassis, floorOffset, doors, isOpen)
			end
		end)
		put.Triggered:Connect(function(player)
			moveOne(player, true)
		end)
		take.Triggered:Connect(function(player)
			moveOne(player, false)
		end)
	end

	-- Dachtraeger: Bedienung an der Leiter hinten rechts
	local ladder = holderPart("RoofRack", chassis, floorOffset, Vector3.new(4.1, 3, 17.8), Vector3.new(2, 3, 1), model)
	local pour = prompt(ladder, "Kanister einfüllen", Enum.KeyCode.E, 1.5)
	pour.MaxActivationDistance = 9
	local tires, cans = collectRoof(visual)
	local function refreshRoof()
		pour.ObjectText = string.format("Dachträger (Reifen %d/%d, Kanister %d/%d)", GameState.getSpareTires(), S.RoofTires, getNum("FuelCans"), S.RoofCans)
		showCount(tires, GameState.getSpareTires())
		showCount(cans, getNum("FuelCans"))
	end
	refreshRoof()
	table.insert(conns, state:GetAttributeChangedSignal("SpareTires"):Connect(refreshRoof))
	table.insert(conns, state:GetAttributeChangedSignal("FuelCans"):Connect(refreshRoof))
	pour.Triggered:Connect(useFuelCan)

	model.Destroying:Connect(function()
		for _, c in conns do
			c:Disconnect()
		end
	end)
end

function Storage.init()
	state = ReplicatedStorage:WaitForChild("GameState") :: Folder
	reset()
	state:GetAttributeChangedSignal("RoundNumber"):Connect(reset)
end

return Storage
