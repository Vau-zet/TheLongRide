--!strict
-- Passagier-Begegnungen: Fremde am Strassenrand ansprechen, mitnehmen oder
-- stehen lassen. Der Typ (freundlich / verdaechtig / gefaehrlich) wird zufaellig
-- gewaehlt und ist nur dem Server bekannt. Spieler sehen nur Saetze und Verhalten.
--
-- Ablauf einer Begegnung (state):
--   Waiting  -> steht am Strassenrand, kann angesprochen werden
--   Riding   -> sitzt im Wohnmobil
--   Hostile  -> (nur gefaehrlich) greift die Gruppe an
--   Leaving  -> geht weg und verschwindet

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Characters = require(script.Parent.Parent.Builders.Characters)
local Config = require(ReplicatedStorage.Shared.Config)
local PassengerTypes = require(ReplicatedStorage.Shared.PassengerTypes)
local Net = require(script.Parent.Parent.Net)
local GameState = require(script.Parent.GameState)
local Vehicle = require(script.Parent.Vehicle)
local World = require(script.Parent.World)

type State = "Waiting" | "Riding" | "Hostile" | "Leaving"

type Encounter = {
	id: string,
	ptype: PassengerTypes.PassengerType,
	name: string,
	model: Model,
	humanoid: Humanoid,
	root: BasePart,
	state: State,
	talkPrompt: ProximityPrompt,
	kickPrompt: ProximityPrompt,
	rideStartDistance: number,
	rideTarget: number,
	rideStartTime: number,
	nextLineTime: number,
	warned: boolean,
	askedToStop: boolean,
	lastAttack: number,
	nextHeal: number,
	marker: BasePart?,
}

local Passengers = {}

local encounters: { [string]: Encounter } = {}
local nextId = 0
local greeted: { [string]: boolean } = {}
local rng = Random.new()
local folder: Folder

local function pick<T>(list: { T }): T
	return list[rng:NextInteger(1, #list)]
end

local function pickType(): PassengerTypes.PassengerType
	local total = 0
	for _, t in PassengerTypes do
		total += t.Weight
	end
	local roll = rng:NextNumber() * total
	for _, t in PassengerTypes do
		roll -= t.Weight
		if roll <= 0 then
			return t
		end
	end
	return PassengerTypes[1]
end

local function alivePlayers(): { Player }
	local list = {}
	for _, p in Players:GetPlayers() do
		local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health > 0 and p:GetAttribute("Alive") then
			table.insert(list, p)
		end
	end
	return list
end

local function playersNear(pos: Vector3, radius: number): { Player }
	local list = {}
	for _, p in alivePlayers() do
		local root = (p.Character :: Model):FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and (root.Position - pos).Magnitude <= radius then
			table.insert(list, p)
		end
	end
	return list
end

local function playersInRV(): { Player }
	local list = {}
	for _, p in alivePlayers() do
		local root = (p.Character :: Model):FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and Vehicle.isInside(root.Position) then
			table.insert(list, p)
		end
	end
	return list
end

-- Satz an eine Spielergruppe (Fallback: alle)
local function say(enc: Encounter, text: string, audience: { Player }?)
	local targets = audience or playersInRV()
	if #targets == 0 then
		targets = Players:GetPlayers()
	end
	local line = if string.sub(text, 1, 1) == "*" then text else enc.name .. ': "' .. text .. '"'
	for _, p in targets do
		Net.fire(p, "Notify", line)
	end
end

local function makeModel(ptype: PassengerTypes.PassengerType, name: string): Model
	local model = Characters.build(name, rng, {
		pale = ptype.Pale,
		backpack = ptype.Backpack,
		hats = ptype.Hats,
	})
	model.Name = "Passenger_" .. name
	-- Tuerkamera: Menschen sehen dort genauso aus, Wesen meistens nicht
	local tell: Characters.Tell? = nil
	local tells = ptype.CameraTells
	if tells and #tells > 0 and (ptype.Kind == "Dangerous" or rng:NextNumber() < (ptype.TellChance or 0.9)) then
		tell = pick(tells) :: any
	end
	Characters.attachDouble(model, tell, rng)
	return model
end

local function freeSeat(): Seat?
	local rv = Vehicle.getRV()
	if not rv then
		return nil
	end
	for _, s in rv.passengerSeats do
		if not s.Occupant then
			return s
		end
	end
	return nil
end

local function removeEncounter(enc: Encounter)
	encounters[enc.id] = nil
	Characters.removeDouble(enc.model)
	if enc.model.Parent then
		enc.model:Destroy()
	end
end

-- Vom Sitz loesen: erst die Sitz-Schweissung entfernen, dann Sit zuruecksetzen.
local function unseat(enc: Encounter)
	local seatPart = enc.humanoid.SeatPart
	if seatPart then
		local weld = seatPart:FindFirstChild("SeatWeld")
		if weld then
			weld:Destroy()
		end
	end
	enc.humanoid.Sit = false
end

-- Passagier verlaesst das Wohnmobil (oder den Rastplatz) und verschwindet.
local function leave(enc: Encounter)
	if enc.state == "Leaving" then
		return
	end
	local wasInside = enc.state == "Riding" or enc.state == "Hostile"
	enc.state = "Leaving"
	enc.root.Anchored = false
	enc.model:SetAttribute("AtWindow", nil)
	enc.talkPrompt.Enabled = false
	enc.kickPrompt.Enabled = false
	unseat(enc)
	local rv = Vehicle.getRV()
	if wasInside and rv then
		enc.model:PivotTo(CFrame.new(rv.doorExit.WorldPosition))
	end
	task.defer(function()
		if enc.root:CanSetNetworkOwnership() then
			enc.root:SetNetworkOwner(nil)
		end
		local away = enc.root.Position + Vector3.new(rng:NextNumber(30, 60), 0, rng:NextNumber(-40, 40))
		enc.humanoid:MoveTo(away)
	end)
	task.delay(Config.Passenger.DespawnAfterLeaving, function()
		removeEncounter(enc)
	end)
end

local function closeDialog(enc: Encounter)
	Net.fireAll("PassengerDialog", { id = enc.id, close = true })
end

local function onTalk(enc: Encounter, player: Player)
	if enc.state ~= "Waiting" or GameState.getRoundState() ~= "Playing" then
		return
	end
	local audience = playersNear(enc.root.Position, Config.Passenger.DialogAudienceDistance)
	if not table.find(audience, player) then
		table.insert(audience, player)
	end
	local payload = {
		id = enc.id,
		name = enc.name,
		lines = { pick(enc.ptype.Greetings), pick(enc.ptype.Requests) },
	}
	for _, p in audience do
		Net.fire(p, "PassengerDialog", payload)
	end
end

local function board(enc: Encounter, player: Player)
	local rv = Vehicle.getRV()
	if not rv or (rv.chassis.Position - enc.root.Position).Magnitude > 70 then
		Net.fire(player, "Notify", "Das Wohnmobil ist zu weit weg. Fahrt naeher heran.")
		return
	end
	local seat = freeSeat()
	if not seat then
		Net.fire(player, "Notify", "Kein freier Sitzplatz mehr im Wohnmobil.")
		return
	end
	enc.state = "Riding"
	enc.root.Anchored = false
	enc.model:SetAttribute("AtWindow", nil)
	enc.talkPrompt.Enabled = false
	enc.kickPrompt.Enabled = true
	enc.model:PivotTo(seat.CFrame * CFrame.new(0, 3, 0))
	seat:Sit(enc.humanoid)
	enc.rideStartDistance = GameState.getDistance()
	local range = enc.ptype.RideDistance
	enc.rideTarget = rng:NextNumber(range[1], range[2])
	enc.rideStartTime = os.clock()
	enc.nextLineTime = os.clock() + rng:NextNumber(15, 30)
	closeDialog(enc)
	Net.fireAll("Notify", string.format("%s hat %s ins Wohnmobil gelassen.", player.DisplayName, enc.name))
end

local function onDecision(player: Player, id: unknown, choice: unknown)
	if typeof(id) ~= "string" or (choice ~= "take" and choice ~= "decline") then
		return
	end
	local enc = encounters[id]
	if not enc or enc.state ~= "Waiting" or GameState.getRoundState() ~= "Playing" then
		return
	end
	local rv = Vehicle.getRV()
	local inStoppedRV = rv ~= nil
		and (rv.chassis.Position - enc.root.Position).Magnitude <= 45
		and table.find(playersInRV(), player) ~= nil
	if not inStoppedRV and not table.find(playersNear(enc.root.Position, Config.Passenger.DialogAudienceDistance), player) then
		return -- nur wer wirklich vor Ort ist, darf entscheiden
	end
	if choice == "take" then
		board(enc, player)
	else
		closeDialog(enc)
		say(enc, "Schon gut. Dann warte ich auf den Naechsten.", playersNear(enc.root.Position, 40))
		leave(enc)
	end
end

local function onKick(enc: Encounter, player: Player)
	if enc.state ~= "Riding" and enc.state ~= "Hostile" then
		return
	end
	if enc.state == "Riding" and math.abs(Vehicle.getForwardSpeed()) > Config.Vehicle.MaxSpeedForThrowOut then
		Net.fire(player, "Notify", "Haltet erst an, bevor ihr jemanden rauswerft.")
		return
	end
	local wasHostile = enc.state == "Hostile"
	Net.fireAll("Notify", string.format("%s hat %s rausgeworfen.", player.DisplayName, enc.name))
	if not wasHostile and enc.ptype.Kind == "Dangerous" then
		say(enc, "*Der Passagier laechelt. Er steigt aus, ohne sich umzudrehen.*", Players:GetPlayers())
	end
	leave(enc)
end

local function becomeHostile(enc: Encounter)
	enc.state = "Hostile"
	unseat(enc)
	enc.humanoid.WalkSpeed = Config.Passenger.HostileWalkSpeed
	enc.kickPrompt.ActionText = "Rauswerfen!"
	say(enc, "*" .. enc.name .. " springt auf und greift an!*", Players:GetPlayers())
	-- Falscher Passagier: wer ihn nicht schnell rauswirft, verliert die Runde
	task.delay(Config.Passenger.HostileGameOverDelay, function()
		if enc.state == "Hostile" and encounters[enc.id] and GameState.getRoundState() == "Playing" then
			GameState.requestGameOver("Falscher Passagier: " .. enc.name)
		end
	end)
	task.defer(function()
		if enc.root:CanSetNetworkOwnership() then
			enc.root:SetNetworkOwner(nil)
		end
	end)
end

local function updateHostile(enc: Encounter)
	local best: Player? = nil
	local bestDist = math.huge
	for _, p in alivePlayers() do
		local root = (p.Character :: Model):FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			local d = (root.Position - enc.root.Position).Magnitude
			if d < bestDist then
				best, bestDist = p, d
			end
		end
	end
	if not best then
		return
	end
	local char = best.Character :: Model
	local targetRoot = char:FindFirstChild("HumanoidRootPart") :: BasePart
	enc.humanoid:MoveTo(targetRoot.Position)
	local now = os.clock()
	if bestDist <= Config.Passenger.HostileAttackRange and now - enc.lastAttack >= Config.Passenger.HostileAttackCooldown then
		enc.lastAttack = now
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum then
			hum:TakeDamage(Config.Passenger.HostileDamage)
		end
	end
end

local function updateRiding(enc: Encounter)
	local now = os.clock()
	local ptype = enc.ptype

	-- Falls der Passagier vom Sitz gerutscht ist: wieder hinsetzen
	if not enc.humanoid.SeatPart then
		local seat = freeSeat()
		if seat then
			enc.model:PivotTo(seat.CFrame * CFrame.new(0, 3, 0))
			seat:Sit(enc.humanoid)
		end
	end

	if now >= enc.nextLineTime then
		enc.nextLineTime = now + rng:NextNumber(25, 45)
		say(enc, pick(ptype.RideLines))
	end

	if ptype.Perk == "Heal" and now >= enc.nextHeal then
		enc.nextHeal = now + Config.Passenger.PerkHealInterval
		local healed = false
		for _, p in playersInRV() do
			local hum = (p.Character :: Model):FindFirstChildOfClass("Humanoid")
			if hum and hum.Health < hum.MaxHealth then
				hum.Health = math.min(hum.MaxHealth, hum.Health + Config.Passenger.PerkHealAmount)
				healed = true
			end
		end
		if healed then
			say(enc, "*" .. enc.name .. " verbindet eure Wunden.*")
		end
	end

	if ptype.Kind == "Dangerous" then
		local warnAt = enc.rideStartTime + (ptype.WarningDelay or 30)
		if not enc.warned and now >= warnAt then
			enc.warned = true
			say(enc, pick(ptype.WarningLines or { "*Irgendetwas stimmt nicht.*" }))
		elseif enc.warned and now >= warnAt + (ptype.AttackDelay or 15) then
			becomeHostile(enc)
		end
		return
	end

	local ridden = GameState.getDistance() - enc.rideStartDistance
	if ridden < enc.rideTarget then
		return
	end
	if not enc.askedToStop then
		enc.askedToStop = true
		say(enc, "Hier ist es gut. Haltet bitte kurz an, dann steige ich aus.")
	end
	if math.abs(Vehicle.getForwardSpeed()) <= Config.Vehicle.MaxSpeedForThrowOut then
		if ptype.Kind == "Suspicious" and rng:NextNumber() < (ptype.StealChance or 0) then
			if ptype.StealFuel then
				local fuel = GameState.getFuel()
				local liters = math.min(fuel, ptype.StealFuel)
				GameState.setFuel(fuel - liters)
				say(enc, string.format("*%s ist weg. Der Tank ist %d Liter leerer als vorhin.*", enc.name, liters), Players:GetPlayers())
			else
				local stolen = GameState.takeMoney(rng:NextInteger(20, 40))
				say(enc, string.format("*%s ist ausgestiegen. In der Kasse fehlen %d $.*", enc.name, stolen), Players:GetPlayers())
			end
		elseif ptype.Perk == "Fuel" then
			local liters = math.min(Config.Passenger.PerkFuelLiters, Config.FuelMax - GameState.getFuel())
			GameState.setFuel(GameState.getFuel() + liters)
			local fixed = math.min(40, 100 - GameState.getEngine())
			GameState.setEngine(GameState.getEngine() + fixed)
			if ptype.Payment > 0 then
				GameState.addMoney(ptype.Payment)
			end
			say(enc, string.format("*%s fuellt %d Liter nach, schraubt kurz am Motor (+%d %%) und steigt aus.*", enc.name, math.floor(liters), math.floor(fixed)), Players:GetPlayers())
		elseif ptype.Payment > 0 then
			GameState.addMoney(ptype.Payment)
			say(enc, string.format("*%s bezahlt %d $ und steigt aus.*", enc.name, ptype.Payment), Players:GetPlayers())
		end
		leave(enc)
	end
end

local function spawnEncounter(spawnCf: CFrame, marker: BasePart?)
	nextId += 1
	local ptype = pickType()
	local name = pick(ptype.Names)
	local model = makeModel(ptype, name)
	local hum = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart

	local talk = Instance.new("ProximityPrompt")
	talk.ActionText = "Ansprechen"
	talk.ObjectText = name
	talk.MaxActivationDistance = Config.Passenger.TalkDistance
	talk.RequiresLineOfSight = false
	talk.Parent = root

	local kick = Instance.new("ProximityPrompt")
	kick.ActionText = "Rauswerfen"
	kick.ObjectText = name
	kick.HoldDuration = 1.5
	kick.MaxActivationDistance = 8
	kick.RequiresLineOfSight = false
	kick.KeyboardKeyCode = Enum.KeyCode.F
	kick.GamepadKeyCode = Enum.KeyCode.ButtonY
	kick.UIOffset = Vector2.new(0, 60)
	kick.Enabled = false
	kick.Parent = root

	local enc: Encounter = {
		id = tostring(nextId),
		ptype = ptype,
		name = name,
		model = model,
		humanoid = hum,
		root = root,
		state = "Waiting",
		talkPrompt = talk,
		kickPrompt = kick,
		rideStartDistance = 0,
		rideTarget = 0,
		rideStartTime = 0,
		nextLineTime = 0,
		warned = false,
		askedToStop = false,
		lastAttack = 0,
		nextHeal = 0,
		marker = marker,
	}
	encounters[enc.id] = enc

	talk.Triggered:Connect(function(player)
		onTalk(enc, player)
	end)
	kick.Triggered:Connect(function(player)
		onKick(enc, player)
	end)
	hum.Died:Connect(function()
		task.delay(3, function()
			removeEncounter(enc)
		end)
	end)

	model:PivotTo(spawnCf)
	model.Parent = folder
	if root:CanSetNetworkOwnership() then
		root:SetNetworkOwner(nil)
	end
end

-- Wagen haelt neben jemandem: Halt-Szene mit Gespraech fuer alle im Wagen
local function goToWindow(enc: Encounter)
	local rv = Vehicle.getRV()
	if not rv then
		return
	end
	local t = 0
	while t < 6 and (t < 0.8 or math.abs(Vehicle.getForwardSpeed()) > 1.5) do
		t += task.wait(0.1)
	end
	local chassis = rv.chassis
	local window: BasePart? = nil
	local bestZ = math.huge
	for _, p in rv.model:GetChildren() do
		if p:IsA("BasePart") and p.Name == "Window" then
			local rel = chassis.CFrame:PointToObjectSpace(p.Position)
			if rel.X > 0 and rel.Z < bestZ then
				window, bestZ = p, rel.Z
			end
		end
	end
	if not window or enc.state ~= "Waiting" or not enc.root.Parent then
		return
	end
	local pos = window.Position + chassis.CFrame.RightVector * 1.8 - Vector3.new(0, 1.4, 0)
	enc.root.Anchored = true
	enc.model:PivotTo(CFrame.lookAt(pos, Vector3.new(window.Position.X, pos.Y, window.Position.Z)))
	enc.model:SetAttribute("AtWindow", true)
	enc.talkPrompt.ActionText = "Antworten"
	enc.talkPrompt.KeyboardKeyCode = Enum.KeyCode.T
	Net.fireAll("Notify", "Jemand steht am Fenster. Vergleiche mit der Kamera (C), dann T.")
end

local function checkStop(enc: Encounter)
	local rv = Vehicle.getRV()
	if greeted[enc.id] or not rv or not enc.root.Parent then
		return
	end
	-- Szene beginnt schon beim Heranfahren
	local offset = (enc.root.Position - rv.chassis.Position) * Vector3.new(1, 0, 1)
	local ahead = offset:Dot(rv.chassis.CFrame.LookVector)
	local lateral = math.abs(offset:Dot(rv.chassis.CFrame.RightVector))
	if ahead < -10 or ahead > 75 or lateral > 36 then
		return
	end
	local audience = playersInRV()
	if #audience == 0 then
		return
	end
	greeted[enc.id] = true
	task.spawn(goToWindow, enc)
	local payload = { id = enc.id, person = enc.model, chassis = rv.chassis }
	for _, p in audience do
		Net.fire(p, "PassengerDialog", payload)
	end
end

-- Haltepunkt melden: der Wagen bremst dort von selbst (DriveController)
local function markStop()
	local rv = Vehicle.getRV()
	if not rv then
		return
	end
	local best: Vector3? = nil
	local bestDist = 160
	for _, enc in encounters do
		if enc.state == "Waiting" and not greeted[enc.id] and enc.root.Parent and freeSeat() then
			local d = (enc.root.Position - rv.chassis.Position).Magnitude
			if d < bestDist then
				best, bestDist = enc.root.Position, d
			end
		end
	end
	rv.chassis:SetAttribute("StopPos", best)
end

function Passengers.clearAll()
	table.clear(greeted)
	for _, enc in encounters do
		removeEncounter(enc)
	end
	table.clear(encounters)
end

function Passengers.spawnForNewRound()
	Passengers.clearAll()
	-- Ein Fremder an jedem Haltepunkt (Bushaltestelle, Panne, Wrack, Rastplaetze)
	for _, m in World.passengerMarkers do
		spawnEncounter(m.CFrame, m)
	end
end

function Passengers.init()
	folder = Instance.new("Folder")
	folder.Name = "Passengers"
	folder.Parent = Workspace
	Net.on("PassengerDecision", 0.3, onDecision)
	-- Endlose Strecke: neue Haltepunkte sofort besetzen, wartende Fremde beim
	-- Abbau des Chunks mit entfernen (Mitfahrer bleiben)
	World.watch("passengerMarkers", function(m: BasePart)
		if GameState.getRoundState() == "Playing" then
			spawnEncounter(m.CFrame, m)
		end
	end, function(m: BasePart)
		for _, enc in encounters do
			if enc.marker == m and enc.state == "Waiting" then
				removeEncounter(enc)
			end
		end
	end)
end

function Passengers.start()
	while true do
		task.wait(0.25)
		if GameState.getRoundState() == "Playing" then
			markStop()
			for _, enc in encounters do
				if enc.state == "Waiting" then
					checkStop(enc)
				elseif enc.state == "Riding" then
					updateRiding(enc)
				elseif enc.state == "Hostile" then
					updateHostile(enc)
				end
			end
		end
	end
end

return Passengers
