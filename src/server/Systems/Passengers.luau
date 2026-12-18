--!strict
-- Passagier-Begegnungen: Fremde am Strassenrand ansprechen, mitnehmen oder
-- stehen lassen.
--
-- Es gibt 25 Figuren (shared/PassengerTypes.luau). Jede Figur steht entweder als
-- Mensch oder als Anomalie am Strassenrand, beide sehen gleich aus. Anomalien
-- erkennt man an ihren Merkmalen (server/Anomalies/Tells.luau). Was eine
-- mitgenommene Anomalie anrichtet, regelt ihre Gestalt
-- (server/Anomalies/Gestalten.luau). Ob Mensch oder Anomalie, weiss nur der Server.
--
-- Ablauf einer Begegnung (state):
--   Waiting   -> steht am Strassenrand, kann angesprochen werden
--   Riding    -> sitzt im Wohnmobil
--   Hostile   -> (nur Anomalie) greift die Gruppe an
--   Clinging  -> (nur Klette) wurde rausgeworfen und kommt gleich wieder
--   Leaving   -> geht weg und verschwindet

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Characters = require(script.Parent.Parent.Builders.Characters)
local NpcAnimate = require(script.Parent.Parent.Builders.NpcAnimate)
local Gestalten = require(script.Parent.Parent.Anomalies.Gestalten)
local Tells = require(script.Parent.Parent.Anomalies.Tells)
local Config = require(ReplicatedStorage.Shared.Config)
local PassengerTypes = require(ReplicatedStorage.Shared.PassengerTypes)
local Voices = require(ReplicatedStorage.Shared.Voices)
local SoundFx = require(ReplicatedStorage.Shared.SoundFx)
local SoundIds = require(ReplicatedStorage.Shared.SoundIds)
local Net = require(script.Parent.Parent.Net)
local GameState = require(script.Parent.GameState)
local Storage = require(script.Parent.Storage)
local Vehicle = require(script.Parent.Vehicle)
local World = require(script.Parent.World)

local A = Config.Anomaly

type State = "Waiting" | "Riding" | "Hostile" | "Clinging" | "Leaving"

type Encounter = {
	id: string,
	ptype: PassengerTypes.PassengerType,
	isAnomaly: boolean,
	tells: { Tells.TellId },
	live: Tells.Live,
	anomaly: Gestalten.State?,
	revenant: boolean,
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
	askedToStop: boolean,
	lastAttack: number,
	nextHeal: number,
	clingReturnAt: number,
	hostileTarget: Player?,
	marker: BasePart?,
	seenNear: boolean?, -- Wohnmobil war schon nah dran (für "vorbeigefahren")
	pose: string?, -- laufende Handlung beim Warten (NpcAnimate.ACTIONS)
	atDoor: boolean?, -- steht unten vor der Tür und klopft
	abandoned: boolean?, -- schon vom Gewissen abgezogen
}

-- Abgelehnter Wiedergaenger, der weiter vorne wieder auftaucht
type Revenant = { ptype: PassengerTypes.PassengerType, tells: { Tells.TellId } }

local Passengers = {}

local encounters: { [string]: Encounter } = {}
local revenants: { Revenant } = {}
local recentIds: { string } = {}
local greeted: { [string]: boolean } = {}
local nextId = 0
local rng = Random.new()
local folder: Folder
local lastTick = os.clock()

local GESTALT_NAME: { [PassengerTypes.Gestalt]: string } = {
	Doppelgaenger = "Doppelgänger",
	Zehrer = "Zehrer",
	Schlaefer = "Schläfer",
	Klette = "Klette",
	Irrlicht = "Irrlicht",
	Saboteur = "Saboteur",
	Blutsauger = "Blutsauger",
	Fluesterer = "Flüsterer",
}

local function pick<T>(list: { T }): T
	return list[rng:NextInteger(1, #list)]
end

local function isNight(): boolean
	local t = Lighting.ClockTime
	return t >= 19 or t < 6
end

-- Fester Startwert je Figur: Mensch und Anomalie sehen dadurch gleich aus
local function seedFor(id: string): number
	local h = 7
	for i = 1, #id do
		h = (h * 31 + string.byte(id, i)) % 2147483647
	end
	return h
end

local function stats(): Folder?
	return ReplicatedStorage:FindFirstChild("GameState") :: Folder?
end

local function countStat(attr: string)
	local f = stats()
	if f then
		f:SetAttribute(attr, ((f:GetAttribute(attr) :: number?) or 0) + 1)
	end
end

-- Figur auswaehlen: keine, die gerade schon irgendwo steht oder mitfaehrt,
-- und moeglichst keine der letzten acht
local function pickType(): PassengerTypes.PassengerType
	local busy: { [string]: boolean } = {}
	for _, enc in encounters do
		if enc.state ~= "Leaving" then
			busy[enc.ptype.Id] = true
		end
	end
	local function candidates(avoidRecent: boolean): { PassengerTypes.PassengerType }
		local list = {}
		for _, t in PassengerTypes do
			if not busy[t.Id] and not (avoidRecent and table.find(recentIds, t.Id)) then
				table.insert(list, t)
			end
		end
		return list
	end
	local list = candidates(true)
	if #list == 0 then
		list = candidates(false)
	end
	if #list == 0 then
		list = PassengerTypes
	end
	local total = 0
	for _, t in list do
		total += t.Weight
	end
	local roll = rng:NextNumber() * total
	local chosen = list[#list]
	for _, t in list do
		roll -= t.Weight
		if roll <= 0 then
			chosen = t
			break
		end
	end
	table.insert(recentIds, chosen.Id)
	if #recentIds > 8 then
		table.remove(recentIds, 1)
	end
	return chosen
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

local function playerNames(): { string }
	local list = {}
	for _, p in alivePlayers() do
		table.insert(list, p.DisplayName)
	end
	return list
end

-- Satz an eine Spielergruppe (Fallback: alle)
-- Stimme: wie klingt die Figur gerade? (siehe client/Controllers/Voice.luau)
local function voiceMood(enc: Encounter): string
	if not enc.isAnomaly then
		return "normal"
	end
	local st = enc.anomaly
	if enc.state == "Hostile" or (st and st.stage >= 1) then
		return "creepy"
	end
	return "subtle"
end

-- Figur spricht laut. en = englische Fassung (ohne bleibt es für englische Spieler still)
local function voice(enc: Encounter, de: string, en: string?, targets: { Player }, mood: string?)
	local spoken = string.gsub(de, "%*[^%*]*%*", "")
	if not string.find(spoken, "%w") then
		return -- nur Erzähltext, nichts zu sprechen
	end
	local payload = { model = enc.model, id = enc.ptype.Id, de = de, en = en, mood = mood or voiceMood(enc) }
	for _, p in targets do
		Net.fire(p, "Voice", payload)
	end
end

local function say(enc: Encounter, text: string, audience: { Player }?, en: string?, mood: string?)
	local targets = audience or playersInRV()
	if #targets == 0 then
		targets = Players:GetPlayers()
	end
	local line = if string.sub(text, 1, 1) == "*" then text else enc.name .. ': "' .. text .. '"'
	for _, p in targets do
		Net.fire(p, "Notify", line)
	end
	voice(enc, text, en, targets, mood)
end

-- Figur bauen: festes Aussehen, Merkmale, Kamera-Doppel
local function makeModel(ptype: PassengerTypes.PassengerType, isAnomaly: boolean, tells: { Tells.TellId }): (Model, Tells.Live)
	local look = ptype.Look
	local model = Characters.build(ptype.Name, Random.new(seedFor(ptype.Id)), {
		skin = look.skin,
		pants = look.pants,
		shirts = { look.shirt },
		longSleeves = look.longSleeves,
		hats = { look.hat or "None" },
		hatColor = look.hatColor,
		hair = look.hair,
		glasses = look.glasses,
		scarf = look.scarf,
		beard = look.beard,
		backpack = if look.backpack then 1 else 0,
		height = look.height,
		avatar = ptype.Id, -- KI-Figur aus ServerStorage.PassengerAvatars, sonst Klotzfigur
		hairStyle = look.hairStyle,
		outfit = look.outfit,
		outfitColor = look.outfitColor,
		extras = look.extras,
		boots = look.boots,
	})
	model.Name = "Passenger_" .. ptype.Id

	-- Merkmale am Koerper (vor dem Doppel, damit die Kamera sie auch zeigt)
	local live = Tells.applyBody(model, tells, rng)

	-- Tuerkamera: Menschen sehen dort genauso aus. Anomalien nur dann anders,
	-- wenn die Kamera ihr sicherer Beweis ist (ein oder zwei Kamera-Merkmale).
	local camTells: { Characters.Tell }? = nil
	if isAnomaly and Tells.has(tells, "Camera") then
		local options = table.clone(ptype.Anomaly.CameraTells)
		local list: { Characters.Tell } = {}
		local count = if rng:NextNumber() < 0.35 and #options > 1 then 2 else 1
		for _ = 1, count do
			local i = rng:NextInteger(1, #options)
			table.insert(list, table.remove(options, i) :: any)
		end
		camTells = list
	end
	-- Gibt es eine KI-Anomalie ("<Id>_Anomalie"), zeigt die Kamera deren wahre
	-- Gestalt. Dazu passen nur Merkmale, die Bewegung oder Lage aendern.
	local aiForm: string? = nil
	if camTells and Characters.hasAiForm(ptype.Id) then
		aiForm = ptype.Id .. "_Anomalie"
		local MOTION = { Jitter = true, TwitchHead = true, Floating = true, Tall = true, LongArms = true, Turned = true, HeadBackwards = true, NoArm = true }
		local kept: { Characters.Tell } = { "TwitchHead" }
		for _, t in camTells do
			if MOTION[t] and t ~= "TwitchHead" then
				table.insert(kept, t)
			end
		end
		camTells = kept
	end
	Characters.attachDouble(model, camTells, rng, aiForm)
	return model, live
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

local function serverOwns(enc: Encounter)
	task.defer(function()
		if enc.root.Parent and enc.root:CanSetNetworkOwnership() then
			enc.root:SetNetworkOwner(nil)
		end
	end)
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

local function greetingsOf(enc: Encounter): ({ string }, { string })
	local p = enc.ptype
	if enc.isAnomaly then
		return p.Anomaly.Greetings or p.Greetings, p.Anomaly.Requests or p.Requests
	end
	return p.Greetings, p.Requests
end

local function onTalk(enc: Encounter, player: Player)
	if enc.state ~= "Waiting" or GameState.getRoundState() ~= "Playing" then
		return
	end
	local audience = playersNear(enc.root.Position, Config.Passenger.DialogAudienceDistance)
	if not table.find(audience, player) then
		table.insert(audience, player)
	end
	-- falscher Name fuer "WrongName": eine andere Figur
	local other = enc.name
	for _ = 1, 10 do
		local t = pick(PassengerTypes)
		if t.Name ~= enc.name then
			other = t.Name
			break
		end
	end
	local greetings, requests = greetingsOf(enc)
	local lines = Tells.dialogLines(enc.tells, {
		name = enc.name,
		greeting = pick(greetings),
		request = pick(requests),
		speaker = player,
		otherName = other,
		returning = enc.revenant,
	}, rng)
	local payload = { id = enc.id, name = enc.name, lines = lines }
	for _, p in audience do
		Net.fire(p, "PassengerDialog", payload)
	end
	-- Begrüßung laut vorlesen (vorerst nur Deutsch, englische Texte fehlen noch)
	voice(enc, table.concat(lines, " "), nil, audience)
	-- Gesten beim Reden (Anomalien: keine, sie stehen still)
	if not enc.isAnomaly then
		NpcAnimate.stopAction(enc.model)
		NpcAnimate.action(enc.model, "talk")
	end
end

local function sitDown(enc: Encounter, seat: Seat)
	enc.model:PivotTo(seat.CFrame * CFrame.new(0, 3, 0))
	seat:Sit(enc.humanoid)
end

local function board(enc: Encounter, player: Player)
	local rv = Vehicle.getRV()
	if not rv or (rv.chassis.Position - enc.root.Position).Magnitude > 70 then
		Net.fire(player, "Notify", "Das Wohnmobil ist zu weit weg. Fahrt näher heran.")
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
	enc.humanoid.AutoRotate = true
	enc.atDoor = false
	NpcAnimate.stopAction(enc.model)
	-- echt einsteigen: zur Tür gehen, kurz verschwinden, dann auf dem Sitz
	task.spawn(function()
		local rvNow = Vehicle.getRV()
		if rvNow then
			local inFront = rvNow.door.Position + rvNow.chassis.CFrame.RightVector * 1.2
			enc.humanoid.WalkSpeed = 6
			enc.humanoid:MoveTo(Vector3.new(inFront.X, enc.root.Position.Y, inFront.Z))
			local t = 0
			while t < 1.6 and enc.state == "Riding" and (enc.root.Position - inFront).Magnitude > 2.5 do
				t += task.wait(0.1)
			end
		end
		if enc.state == "Riding" and seat.Parent then
			sitDown(enc, seat)
		end
	end)
	enc.rideStartDistance = GameState.getDistance()
	local range = enc.ptype.RideDistance
	enc.rideTarget = rng:NextNumber(range[1], range[2])
	enc.rideStartTime = os.clock()
	enc.nextLineTime = os.clock() + rng:NextNumber(15, 30)
	if enc.isAnomaly then
		enc.anomaly = Gestalten.new(os.clock())
		countStat("AnomaliesBoarded")
	end
	closeDialog(enc)
	Net.fireAll("Notify", string.format("%s hat %s ins Wohnmobil gelassen.", player.DisplayName, enc.name))
	local vl = Voices.lines(enc.ptype.Id)
	local line = if enc.isAnomaly then vl.aTake else vl.take
	say(enc, line.de, Players:GetPlayers(), line.en)
end

local creepAt: { [string]: number } = {}
local watchThenLeave: (Encounter) -> ()
local mirrorGhost: (Encounter) -> ()

-- Gewissen --------------------------------------------------------------------
-- Menschen stehen lassen oder an ihnen vorbeifahren kostet einen Punkt (Config.Conscience).
-- Bei 0 holt euch etwas aus dem Wald. Anomalien zählen nicht (stehen lassen war richtig).
local doomed = false
local CONSCIENCE_LINES: { [number]: string } = {
	[4] = "*Hinter euch wird es still. %s wartet nicht mehr auf euch.*",
	[3] = "*Im Rückspiegel steht jemand am Straßenrand. Ihr wisst, wer.*",
	[2] = "*Das Funkgerät rauscht. Stimmen, die ihr kennt. Sie zählen.*",
	[1] = "*Zwischen den Bäumen bewegt sich etwas, immer neben euch. Noch ein Mensch, dann holt es euch.*",
}

local function doom()
	if doomed then
		return
	end
	doomed = true
	Net.fireAll("Notify", "*Ihr habt zu viele zurückgelassen. Das Licht flackert. Etwas steht vor der Tür.*")
	local rv = Vehicle.getRV()
	if rv then
		for _, l in rv.interiorLights do
			task.spawn(function()
				for _ = 1, 8 do
					l.Enabled = not l.Enabled
					task.wait(0.15 + rng:NextNumber() * 0.3)
				end
				l.Enabled = false
			end)
		end
	end
	task.delay(Config.Conscience.DoomDelay, function()
		if GameState.getRoundState() ~= "Playing" then
			return
		end
		GameState.requestGameOver("Euer Gewissen hat euch eingeholt.\nZu viele Menschen habt ihr am Straßenrand zurückgelassen.")
		for _, p in Players:GetPlayers() do
			local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 then
				hum.Health = 0
			end
		end
	end)
end

local function abandon(enc: Encounter)
	if enc.isAnomaly or enc.abandoned or doomed then
		return
	end
	enc.abandoned = true
	local left = GameState.getConscience() - 1
	GameState.setConscience(left)
	local line = CONSCIENCE_LINES[left]
	if line then
		Net.fireAll("Notify", string.format(line, enc.name))
	end
	if left <= 0 then
		doom()
	end
end

local function rescued(enc: Encounter)
	if enc.isAnomaly or doomed then
		return
	end
	local before = GameState.getConscience()
	if before < Config.Conscience.Max then
		GameState.setConscience(before + 1)
		Net.fireAll("Notify", string.format("*%s dreht sich noch einmal um und winkt. Euer Gewissen wird leichter.*", enc.name))
	end
end

-- Stehengelassene Wiedergaenger (Merkmal "Returns") tauchen weiter vorne auf
local function rememberRevenant(enc: Encounter)
	if enc.isAnomaly and Tells.has(enc.tells, "Returns") and rng:NextNumber() < A.ReturnChance then
		table.insert(revenants, { ptype = enc.ptype, tells = enc.tells })
	end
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
		local near = playersNear(enc.root.Position, 40)
		local vl = Voices.lines(enc.ptype.Id)
		if #near == 0 then
			near = { player }
		end
		if enc.isAnomaly then
			countStat("AnomaliesAvoided")
			local custom = enc.ptype.Anomaly.DeclineLines
			local de = if custom then pick(custom) else vl.aLeave.de
			say(enc, de, near, vl.aLeave.en, "creepy")
			rememberRevenant(enc)
			mirrorGhost(enc)
		else
			say(enc, vl.leave.de, near, vl.leave.en, "normal")
			abandon(enc)
		end
		watchThenLeave(enc)
	end
end

-- Klette: kommt nach dem Rauswurf wieder, ausser an einer Tankstelle
local function cling(enc: Encounter, player: Player)
	enc.state = "Clinging"
	enc.kickPrompt.Enabled = false
	enc.hostileTarget = nil
	enc.humanoid.WalkSpeed = 16
	enc.kickPrompt.ActionText = "Rauswerfen"
	unseat(enc)
	local rv = Vehicle.getRV()
	if rv then
		enc.model:PivotTo(CFrame.new(rv.doorExit.WorldPosition))
	end
	serverOwns(enc)
	enc.clingReturnAt = os.clock() + A.LeechReturnDelay
	Net.fireAll("Notify", string.format("%s hat %s rausgeworfen.", player.DisplayName, enc.name))
	say(enc, "*" .. enc.name .. " steigt aus. Ohne ein Wort. Ohne sich umzudrehen.*", Players:GetPlayers())
end

local function updateClinging(enc: Encounter)
	if os.clock() < enc.clingReturnAt then
		return
	end
	local seat = freeSeat()
	if not seat then
		enc.clingReturnAt = os.clock() + 3
		return
	end
	enc.state = "Riding"
	enc.kickPrompt.Enabled = true
	sitDown(enc, seat)
	-- beruhigt sich, faengt aber wieder bei der Unruhe an
	local st = enc.anomaly
	if st then
		local unrest = Gestalten.timing(enc.ptype.Anomaly)
		st.boardedAt = os.clock() - unrest
		st.stage = 1
	end
	say(enc, "*Ein Sitz knarzt. " .. enc.name .. " sitzt wieder da. Als wäre nichts gewesen.*", Players:GetPlayers())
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
	if enc.isAnomaly and enc.ptype.Anomaly.Gestalt == "Klette" then
		local rv = Vehicle.getRV()
		local pos = if rv then rv.chassis.Position else enc.root.Position
		if not Gestalten.isNearStation(pos) then
			cling(enc, player)
			return
		end
		Net.fireAll("Notify", string.format("%s hat %s rausgeworfen.", player.DisplayName, enc.name))
		say(enc, "*" .. enc.name .. " bleibt im Licht der Tankstelle stehen und wird blasser und blasser, bis sie weg ist.*", Players:GetPlayers())
		countStat("AnomaliesRemoved")
		leave(enc)
		return
	end
	Net.fireAll("Notify", string.format("%s hat %s rausgeworfen.", player.DisplayName, enc.name))
	if enc.isAnomaly then
		countStat("AnomaliesRemoved")
		if not wasHostile then
			say(enc, "*" .. enc.name .. " lächelt. Steigt aus, ohne sich umzudrehen.*", Players:GetPlayers())
		end
	end
	leave(enc)
end

local function becomeHostile(enc: Encounter, target: Player?)
	if enc.state == "Hostile" then
		return
	end
	enc.state = "Hostile"
	enc.hostileTarget = target
	local st = enc.anomaly
	if st then
		st.stage = 3
	end
	unseat(enc)
	enc.humanoid.WalkSpeed = Config.Passenger.HostileWalkSpeed
	enc.kickPrompt.Enabled = true
	enc.kickPrompt.ActionText = "Rauswerfen!"
	say(enc, "*" .. enc.name .. " springt auf und greift an!*", Players:GetPlayers())
	-- Falscher Passagier: wer ihn nicht schnell rauswirft, verliert die Runde
	task.delay(Config.Passenger.HostileGameOverDelay, function()
		if enc.state == "Hostile" and encounters[enc.id] and GameState.getRoundState() == "Playing" then
			local g = enc.ptype.Anomaly.Gestalt
			GameState.requestGameOver(string.format("Anomalie mitgenommen: %s war ein %s.", enc.name, GESTALT_NAME[g] or g))
		end
	end)
	serverOwns(enc)
end

local function updateHostile(enc: Encounter)
	local best: Player? = nil
	local bestDist = math.huge
	local target = enc.hostileTarget
	for _, p in alivePlayers() do
		local root = (p.Character :: Model):FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			local d = (root.Position - enc.root.Position).Magnitude
			if p == target then
				d *= 0.25 -- das Opfer zuerst (Schlaefer)
			end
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
	local realDist = (targetRoot.Position - enc.root.Position).Magnitude
	local now = os.clock()
	if realDist <= Config.Passenger.HostileAttackRange and now - enc.lastAttack >= Config.Passenger.HostileAttackCooldown then
		enc.lastAttack = now
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum then
			hum:TakeDamage(Config.Passenger.HostileDamage)
		end
	end
end

-- Menschen steigen am Ziel aus und bezahlen (oder stehlen)
local function arrive(enc: Encounter)
	local ptype = enc.ptype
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
		say(enc, string.format("*%s füllt %d Liter nach, schraubt kurz am Motor (+%d %%) und steigt aus.*", enc.name, math.floor(liters), math.floor(fixed)), Players:GetPlayers())
	elseif ptype.Perk == "Food" then
		Storage.addSupply("Food")
		Storage.addSupply("Water")
		if ptype.Payment > 0 then
			GameState.addMoney(ptype.Payment)
		end
		say(enc, string.format("*%s lässt Essen und Wasser da, zahlt %d $ und steigt aus.*", enc.name, ptype.Payment), Players:GetPlayers())
	elseif ptype.Payment > 0 then
		GameState.addMoney(ptype.Payment)
		say(enc, string.format("*%s bezahlt %d $ und steigt aus.*", enc.name, ptype.Payment), Players:GetPlayers())
	end
	rescued(enc)
	leave(enc)
end

local function anomalyApi(enc: Encounter): Gestalten.Api
	return {
		name = enc.name,
		say = function(text: string, everyone: boolean?)
			say(enc, text, if everyone then Players:GetPlayers() else nil)
		end,
		whisper = function(target: Player, text: string)
			Net.fire(target, "Notify", text)
		end,
		hostile = function(target: Player?)
			becomeHostile(enc, target)
		end,
		playersInRV = playersInRV,
		position = function(): Vector3
			return enc.root.Position
		end,
	}
end

local function updateRiding(enc: Encounter, dt: number)
	local now = os.clock()
	local ptype = enc.ptype

	-- Falls der Passagier vom Sitz gerutscht ist: wieder hinsetzen
	if not enc.humanoid.SeatPart then
		local seat = freeSeat()
		if seat then
			sitDown(enc, seat)
		end
	end

	if now >= enc.nextLineTime then
		enc.nextLineTime = now + rng:NextNumber(25, 45)
		local lines = if enc.isAnomaly then ptype.Anomaly.RideLines else ptype.RideLines
		say(enc, Tells.rideLine(enc.tells, pick(lines), rng, playerNames()))
	end

	if enc.isAnomaly then
		local st = enc.anomaly
		if st then
			Gestalten.update(st, ptype.Anomaly, anomalyApi(enc), rng, dt)
		end
		return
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

	local ridden = GameState.getDistance() - enc.rideStartDistance
	if ridden < enc.rideTarget then
		return
	end
	if not enc.askedToStop then
		enc.askedToStop = true
		say(enc, "Hier ist es gut. Haltet bitte kurz an, dann steige ich aus.")
	end
	if math.abs(Vehicle.getForwardSpeed()) <= Config.Vehicle.MaxSpeedForThrowOut then
		arrive(enc)
	end
end

type Forced = { ptype: PassengerTypes.PassengerType, isAnomaly: boolean, tells: { Tells.TellId }, revenant: boolean }

local function spawnEncounter(spawnCf: CFrame, marker: BasePart?, forced: Forced?)
	nextId += 1
	local ptype: PassengerTypes.PassengerType
	local isAnomaly: boolean
	local tells: { Tells.TellId }
	local revenant = false
	if forced then
		ptype = forced.ptype
		isAnomaly = forced.isAnomaly
		tells = forced.tells
		revenant = forced.revenant
	else
		ptype = pickType()
		local chance = A.Chance * (if isNight() then A.NightWeightBonus else 1)
		isAnomaly = rng:NextNumber() < chance
		tells = Tells.roll(isAnomaly, rng, if isAnomaly then ptype.Anomaly.Signature else nil, isNight())
	end
	local name = ptype.Name
	local model, live = makeModel(ptype, isAnomaly, tells)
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
		isAnomaly = isAnomaly,
		tells = tells,
		live = live,
		anomaly = nil,
		revenant = revenant,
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
		askedToStop = false,
		lastAttack = 0,
		nextHeal = 0,
		clingReturnAt = 0,
		hostileTarget = nil,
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
	-- Gehen, Stehen, Sitzen. Anomalien bewegen sich leicht falsch (siehe NpcAnimate).
	NpcAnimate.attach(model, if isAnomaly then "Anomaly" else "Normal")
	if root:CanSetNetworkOwnership() then
		root:SetNetworkOwner(nil)
	end
end

-- Neuer Haltepunkt: manchmal steht dort ein Wiedergaenger, wenn er weit genug vorne liegt
local function spawnAtMarker(m: BasePart)
	local rv = Vehicle.getRV()
	if #revenants > 0 and rv and m.Position.Z < rv.chassis.Position.Z - 300 then
		local r = table.remove(revenants, 1) :: Revenant
		spawnEncounter(m.CFrame, m, { ptype = r.ptype, isAnomaly = true, tells = r.tells, revenant = true })
	else
		spawnEncounter(m.CFrame, m)
	end
end

-- Verhalten an der Strasse ------------------------------------------------------

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude

-- Bodenhoehe unter einem Punkt (Wohnmobil und Figuren ignoriert)
local function groundAt(pos: Vector3): Vector3
	local ignore: { Instance } = { folder }
	local rv = Vehicle.getRV()
	if rv then
		table.insert(ignore, rv.model)
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	groundParams.FilterDescendantsInstances = ignore
	local hit = Workspace:Raycast(pos + Vector3.new(0, 25, 0), Vector3.new(0, -80, 0), groundParams)
	return if hit then hit.Position else pos
end

local function faceToward(enc: Encounter, point: Vector3, snap: boolean?)
	local p = enc.root.Position
	local want = CFrame.lookAt(p, Vector3.new(point.X, p.Y, point.Z))
	local cf = if snap then want else enc.root.CFrame:Lerp(want, 0.25)
	local offset = enc.root.CFrame:ToObjectSpace(enc.model:GetPivot())
	enc.model:PivotTo(cf * offset)
end

-- Laufende Warte-Handlung wechseln (Anhalter, geblendet, frieren, Handy ...)
local ACTIVITY: { [string]: string } = {
	Tobias = "radio",
	Jonas = "phone",
	Elif = "photo",
	Kai = "phone",
	Rocco = "phone",
	Kalle = "lean",
	Wendt = "lean",
	Ines = "lean",
	Svea = "shiver",
}
local function setPose(enc: Encounter, pose: string?)
	if enc.pose == pose then
		return
	end
	if enc.pose then
		NpcAnimate.stopAction(enc.model, enc.pose)
	end
	enc.pose = pose
	if pose then
		NpcAnimate.action(enc.model, pose, true, if enc.isAnomaly then 0.6 else 1)
	end
end

local function updatePose(enc: Encounter, rv: any, rvPos: Vector3?)
	if greeted[enc.id] or enc.atDoor then
		return
	end
	local pose: string? = ACTIVITY[enc.ptype.Id]
	if (Lighting:GetAttribute("Rain") :: number? or 0) > 0.4 then
		pose = "shiver"
	end
	if rv and rvPos then
		local rel = enc.root.Position - rvPos
		local ahead = rel:Dot(rv.chassis.CFrame.LookVector)
		local dist = rel.Magnitude
		if ahead > 0 and dist < 170 then
			pose = "hitch" -- Daumen raus, das Wohnmobil kommt
			local night = Lighting.ClockTime >= 18.5 or Lighting.ClockTime < 6
			if night and dist < 55 and rv.model:GetAttribute("Headlights") ~= false then
				pose = "shield" -- geblendet von den Scheinwerfern
			end
		end
	end
	setPose(enc, pose)
end

-- Klopfen an der Tür: Menschen unregelmäßig, Anomalien zu gleichmäßig und zu lange
local function knock(enc: Encounter)
	task.spawn(function()
		local rounds = if enc.isAnomaly then 6 else 2
		for r = 1, rounds do
			local rv = Vehicle.getRV()
			if not rv or enc.state ~= "Waiting" or not enc.atDoor then
				return
			end
			NpcAnimate.action(enc.model, "knock")
			local count = if enc.isAnomaly then 4 else rng:NextInteger(2, 3)
			for _ = 1, count do
				SoundFx.play(rv.door, SoundIds.Knock, 0.8, if enc.isAnomaly then 1 else rng:NextNumber(0.92, 1.1), 2)
				task.wait(if enc.isAnomaly then 0.5 else rng:NextNumber(0.22, 0.38))
			end
			task.wait(if enc.isAnomaly then 2.0 else rng:NextNumber(5, 8))
			if r >= 2 and not enc.isAnomaly then
				return
			end
		end
	end)
end

-- Unten vor die Tür gehen (statt auf Fensterhöhe zu schweben)
local function walkToDoor(enc: Encounter, rv: any): boolean
	local right = rv.chassis.CFrame.RightVector
	local gap = if enc.isAnomaly and enc.ptype.Anomaly.Gestalt == "Klette" then 0.9 else 2.4
	local spot = rv.door.Position + right * (rv.door.Size.X / 2 + gap)
	spot = groundAt(spot)
	enc.root.Anchored = false
	enc.humanoid.WalkSpeed = if enc.isAnomaly then 9 else 7
	enc.humanoid:MoveTo(spot)
	local t = 0
	while t < 7 and enc.state == "Waiting" do
		local flat = (enc.root.Position - spot) * Vector3.new(1, 0, 1)
		if flat.Magnitude < 1.2 then
			break
		end
		t += task.wait(0.1)
	end
	if enc.state ~= "Waiting" or not enc.root.Parent then
		return false
	end
	local flat = (enc.root.Position - spot) * Vector3.new(1, 0, 1)
	if flat.Magnitude > 3 then
		-- nicht angekommen (Hindernis): direkt hinstellen, Füße auf den Boden
		local h = enc.humanoid.HipHeight + enc.root.Size.Y / 2
		enc.model:PivotTo(enc.model:GetPivot() + (spot + Vector3.new(0, h, 0) - enc.root.Position))
	end
	faceToward(enc, rv.door.Position, true)
	enc.root.Anchored = true
	return true
end

-- Abgelehnt: Mensch schaut euch enttäuscht nach, Anomalie starrt (und dreht sich zu weit mit)
function watchThenLeave(enc: Encounter)
	enc.talkPrompt.Enabled = false
	enc.atDoor = false
	setPose(enc, if enc.isAnomaly then nil else "sad")
	task.spawn(function()
		local t = 0
		while t < 9 and enc.root.Parent and enc.state == "Waiting" do
			local rv = Vehicle.getRV()
			if rv then
				if enc.isAnomaly then
					-- dreht sich ruckartig immer weiter mit, auch wenn es zu weit ist
					faceToward(enc, rv.chassis.Position, true)
				else
					faceToward(enc, rv.chassis.Position, false)
				end
			end
			t += task.wait(if enc.isAnomaly then 0.4 else 0.15)
		end
		if not enc.isAnomaly then
			NpcAnimate.action(enc.model, "wave")
		end
		leave(enc)
	end)
end

-- Stehengelassene Anomalie taucht später kurz hinter dem Wohnmobil auf der Straße auf
function mirrorGhost(enc: Encounter)
	local ghost = enc.model:Clone()
	for _, d in ghost:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("ProximityPrompt") or d:IsA("Sound") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		elseif d:IsA("Humanoid") then
			d.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		end
	end
	ghost.Name = "Ghost"
	task.delay(rng:NextNumber(25, 70), function()
		local rv = Vehicle.getRV()
		if not rv or GameState.getRoundState() ~= "Playing" or math.abs(Vehicle.getForwardSpeed()) < 5 then
			ghost:Destroy()
			return
		end
		local back = rv.chassis.Position - rv.chassis.CFrame.LookVector * 45
		local g = groundAt(back)
		local h = enc.humanoid.HipHeight + enc.root.Size.Y / 2
		ghost:PivotTo(CFrame.lookAt(g + Vector3.new(0, h, 0), Vector3.new(rv.chassis.Position.X, g.Y + h, rv.chassis.Position.Z)))
		ghost.Parent = Workspace
		task.delay(2.2, function()
			ghost:Destroy()
		end)
	end)
end

-- Anomalie vor der Tür rückt näher, wenn gerade keiner hinschaut
local function creepIfUnwatched(enc: Encounter, rv: any)
	local watched = false
	for _, p in Players:GetPlayers() do
		local head = p.Character and p.Character:FindFirstChild("Head")
		if head and head:IsA("BasePart") then
			local to = (enc.root.Position - head.Position)
			if to.Magnitude < 90 and head.CFrame.LookVector:Dot(to.Unit) > 0.55 then
				watched = true
				break
			end
		end
	end
	if watched then
		return
	end
	local toDoor = (rv.door.Position - enc.root.Position) * Vector3.new(1, 0, 1)
	if toDoor.Magnitude > rv.door.Size.X / 2 + 1.0 then
		local step = toDoor.Unit * math.min(0.8, toDoor.Magnitude - rv.door.Size.X / 2 - 0.9)
		enc.model:PivotTo(enc.model:GetPivot() + step)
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
	if enc.state ~= "Waiting" or not enc.root.Parent then
		return
	end
	setPose(enc, nil)
	-- kommt zur Tür gelaufen und klopft (Schweben am Fenster gibt es nicht mehr)
	if not walkToDoor(enc, rv) then
		return
	end
	enc.atDoor = true
	enc.model:SetAttribute("AtWindow", true) -- Türkamera zeigt diese Person
	enc.talkPrompt.ActionText = "Antworten"
	enc.talkPrompt.KeyboardKeyCode = Enum.KeyCode.T
	knock(enc)
	Net.fireAll("Notify", "Tipp: Jemand klopft an die Tür. Vergleiche mit der Kamera (C), dann T.")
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
	table.clear(revenants)
end

function Passengers.spawnForNewRound()
	doomed = false
	Passengers.clearAll()
	table.clear(recentIds)
	local f = stats()
	if f then
		f:SetAttribute("AnomaliesBoarded", 0)
		f:SetAttribute("AnomaliesAvoided", 0)
		f:SetAttribute("AnomaliesRemoved", 0)
	end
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
			spawnAtMarker(m)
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
		local now = os.clock()
		local dt = math.min(now - lastTick, 1)
		lastTick = now
		if GameState.getRoundState() == "Playing" then
			markStop()
			local rv = Vehicle.getRV()
			local rvPos = if rv then rv.chassis.Position else nil
			for _, enc in encounters do
				local st = enc.anomaly
				local stage = if st then st.stage else 0
				if enc.state == "Waiting" then
					-- am Fenster (verankert) nicht mehr drehen, nur zucken/atmen/flackern
					local standing = enc.model:GetAttribute("AtWindow") ~= true
					Tells.update(enc.model, enc.tells, enc.live, rng, rvPos, standing, stage)
					checkStop(enc)
					updatePose(enc, rv, rvPos)
					if enc.isAnomaly and enc.atDoor and rv and now >= (creepAt[enc.id] or 0) then
						creepAt[enc.id] = now + 2.5
						creepIfUnwatched(enc, rv)
					end
					-- Vorbeigefahren? (erst nah dran, dann weit dahinter)
					if rv and rvPos and not enc.abandoned then
						local rel = enc.root.Position - rvPos
						if rel.Magnitude < Config.Conscience.SeenWithin then
							enc.seenNear = true
						end
						if enc.seenNear and rel:Dot(rv.chassis.CFrame.LookVector) < -Config.Conscience.PassBehind then
							abandon(enc)
						end
					end
				elseif enc.state == "Riding" then
					Tells.update(enc.model, enc.tells, enc.live, rng, nil, false, stage)
					updateRiding(enc, dt)
				elseif enc.state == "Hostile" then
					Tells.update(enc.model, enc.tells, enc.live, rng, nil, false, 3)
					updateHostile(enc)
				elseif enc.state == "Clinging" then
					updateClinging(enc)
				end
			end
		end
	end
end

return Passengers
