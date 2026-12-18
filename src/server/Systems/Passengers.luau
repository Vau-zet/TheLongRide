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
		hairStyle = look.hairStyle,
		outfit = look.outfit,
		outfitColor = look.outfitColor,
		extras = look.extras,
		boots = look.boots,
