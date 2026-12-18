--!strict
-- Was passiert, wenn man eine Anomalie mitnimmt.
--
-- Jede Anomalie hat eine Gestalt. Die Mitfahrt laeuft in Stufen:
--   0 Ruhig     sitzt da, redet normal (mit ihren Merkmalen)
--   1 Unruhe    erste Vorwarnung (WarningLines). Jetzt rauswerfen ist leicht.
--   2 Wirkung   die Gestalt richtet Schaden an (EffectLines, siehe unten)
--   3 Ausbruch  greift an. Wer sie nicht schnell rauswirft, verliert die Runde
--               (Passengers.becomeHostile, Config.Passenger.HostileGameOverDelay).
--
-- Gestalten:
--   Doppelgaenger  kopiert einen echten Menschen. Kaum Wirkung, greift frueh an.
--   Zehrer         Hunger und Durst sinken schneller, Vorraete verschwinden.
--                  Sind Essen und Wasser leer, bricht er aus.
--   Schlaefer      harmlos, bis sich jemand ausruht. Dann greift er den
--                  Schlafenden an. Macht vorher alle muede.
--   Klette         laesst sich nur an einer Tankstelle loswerden. Sonst sitzt sie
--                  nach dem Rauswurf wieder da. Greift in die Kasse.
--   Irrlicht       Licht flackert, Scheinwerfer gehen aus, Sprit verschwindet,
--                  die Strecke springt zurueck.
--   Saboteur       schraubt heimlich: Motorschaden, Reifenpannen.
--   Blutsauger     zieht nach und nach Leben vom Schwaechsten im Wohnmobil.
--   Fluesterer     fluestert einzelnen Spielern Luegen zu (Misstrauen) und
--                  zieht Muedigkeit ab.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local PassengerTypes = require(ReplicatedStorage.Shared.PassengerTypes)
local GameState = require(script.Parent.Parent.Systems.GameState)
local Vehicle = require(script.Parent.Parent.Systems.Vehicle)
local World = require(script.Parent.Parent.Systems.World)
local Tells = require(script.Parent.Tells)

local A = Config.Anomaly
local N = Config.Needs

export type State = {
	stage: number,
	boardedAt: number,
	nextEffect: number,
	nextLight: number,
	restSince: { [Player]: number },
}

-- Was Passengers.luau der Gestalt zur Verfuegung stellt
export type Api = {
	name: string,
	say: (text: string, everyone: boolean?) -> (),
	whisper: (target: Player, text: string) -> (),
	hostile: (target: Player?) -> (),
	playersInRV: () -> { Player },
	position: () -> Vector3,
}

local Gestalten = {}

-- Standard-Zeiten je Gestalt (Sekunden Mitfahrt). Die Figur darf sie ueberschreiben.
local TIMING: { [PassengerTypes.Gestalt]: { unrest: number, effect: number?, outbreak: number? } } = {
	Doppelgaenger = { unrest = 35, effect = nil, outbreak = 50 },
	Zehrer = { unrest = 20, effect = 40, outbreak = 240 },
	Schlaefer = { unrest = 30, effect = 50, outbreak = nil },
	Klette = { unrest = 25, effect = 60, outbreak = 210 },
	Irrlicht = { unrest = 20, effect = 40, outbreak = 200 },
	Saboteur = { unrest = 25, effect = 45, outbreak = 220 },
	Blutsauger = { unrest = 20, effect = 35, outbreak = 200 },
	Fluesterer = { unrest = 15, effect = 30, outbreak = 230 },
}

local DEFAULT_WARNING: { [PassengerTypes.Gestalt]: { string } } = {
	Doppelgaenger = { "*Der Passagier wiederholt fluesternd alles, was ihr sagt.*" },
	Zehrer = { "*Aus der Kueche kommt ein leises Schmatzen.*" },
	Schlaefer = { "*Der Passagier dreht langsam den Kopf, wenn jemand gaehnt.*" },
	Klette = { "*Die Fingernaegel des Passagiers kratzen langsam ueber den Sitz.*" },
	Irrlicht = { "*Die Innenbeleuchtung flackert, jedes Mal, wenn der Passagier spricht.*" },
	Saboteur = { "*Unter dem Wohnmobil klappert etwas. Der Passagier laechelt.*" },
	Blutsauger = { "*Der Passagier rueckt naeher. Er riecht nach Eisen.*" },
	Fluesterer = { "*Der Passagier bewegt die Lippen, aber man hoert nichts.*" },
}

local DEFAULT_EFFECT: { [PassengerTypes.Gestalt]: { string } } = {
	Zehrer = { "*Euer Magen knurrt, obwohl ihr gerade erst gegessen habt.*" },
	Schlaefer = { "*Eine bleierne Muedigkeit legt sich ueber das Wohnmobil.*" },
	Klette = { "*Irgendwer hat in die Kasse gegriffen. Niemand war es.*" },
	Irrlicht = { "*Die Tankanzeige zittert. Draussen zieht derselbe Baum zum zweiten Mal vorbei.*" },
	Saboteur = { "*Der Motor klingt ploetzlich anders. Rauer.*" },
	Blutsauger = { "*Jemand von euch ist auf einmal sehr blass.*" },
	Fluesterer = { "*Ihr hoert Stimmen, die nicht da sein sollten.*" },
}

-- Luegen, die der Fluesterer einzelnen Spielern zufluestert (%s = anderer Spieler)
local WHISPERS = {
	"*Eine Stimme in deinem Ohr: \"%s will dich hier draussen loswerden.\"*",
	"*Jemand fluestert: \"%s hat das Geld genommen. Ich hab's gesehen.\"*",
	"*Eine Stimme: \"Schau dir %s auf der Kamera an. Schau genau hin.\"*",
	"*Ganz nah an deinem Ohr: \"%s ist nicht mehr %s.\"*",
}
local WHISPERS_ALONE = {
	"*Eine Stimme in deinem Ohr: \"Du bist ganz allein hier. Das warst du immer.\"*",
	"*Jemand fluestert: \"Halt an. Steig aus. Nur kurz.\"*",
	"*Eine Stimme: \"Der Tank ist fast leer. Schau nicht nach.\"*",
}

local function pick<T>(list: { T }, rng: Random): T
	return list[rng:NextInteger(1, #list)]
end

function Gestalten.new(now: number): State
	return {
		stage = 0,
		boardedAt = now,
		nextEffect = 0,
		nextLight = 0,
		restSince = {},
	}
end

-- Zeiten einer Figur (eigene Werte oder Standard der Gestalt)
function Gestalten.timing(v: PassengerTypes.AnomalyVariant): (number, number?, number?)
	local t = TIMING[v.Gestalt]
	return v.UnrestDelay or t.unrest, v.EffectDelay or t.effect, v.OutbreakDelay or t.outbreak
end

local function isResting(p: Player): boolean
	local c = p.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	return seat ~= nil and seat:IsA("Seat") and not seat:IsA("VehicleSeat")
end

local function drainNeed(p: Player, attr: string, amount: number)
	local cur = p:GetAttribute(attr)
	if typeof(cur) == "number" then
		p:SetAttribute(attr, math.max(0, cur - amount))
	end
end

local function supplies(): Folder?
	return ReplicatedStorage:FindFirstChild("GameState") :: Folder?
end

-- Nahe einer Tankstelle? Nur dort laesst sich eine Klette loswerden.
function Gestalten.isNearStation(pos: Vector3): boolean
	for _, z in World.REST_STOPS do
		if math.abs(pos.Z - z) < A.LeechSafeRadius then
			return true
		end
	end
	return false
end

-- Eigene Wirkung je Gestalt (laeuft ab Stufe 1 bzw. 2)
local function effect(st: State, v: PassengerTypes.AnomalyVariant, api: Api, rng: Random, dt: number, now: number)
	local g = v.Gestalt
	local inside = api.playersInRV()
	local m = dt / 60

	if g == "Zehrer" and st.stage >= 2 then
		for _, p in inside do
			drainNeed(p, "Hunger", N.HungerPerMinute * A.ZehrerDrain * m)
			drainNeed(p, "Thirst", N.ThirstPerMinute * A.ZehrerDrain * m)
		end
		if now >= st.nextEffect then
			st.nextEffect = now + A.ZehrerSupplyInterval
			local state = supplies()
			if state then
				-- Vorrat: erst Schraenke (StoredFood/StoredWater, Storage.luau), dann Inventar
				local folder: Folder = state
				local function num(attr: string): number
					return (folder:GetAttribute(attr) :: number?) or 0
				end
				local options: { string } = {}
				for _, attr in { "StoredFood", "StoredWater", "Food", "Water" } do
					if num(attr) > 0 then
						table.insert(options, attr)
					end
				end
				if #options == 0 then
					api.say(string.format("*%s findet nichts mehr zu essen. Und dreht sich zu euch um.*", api.name), true)
					api.hostile(nil)
					return
				end
				-- Schraenke zuerst leeren
				local attr = options[1]
				if (attr == "StoredFood" or attr == "StoredWater") and #options > 1 and string.sub(options[2], 1, 6) == "Stored" and rng:NextNumber() < 0.5 then
					attr = options[2]
				end
				folder:SetAttribute(attr, num(attr) - 1)
				if attr == "StoredFood" then
					api.say("*Im Kuechenschrank fehlt eine Dose. Keiner hat sie gegessen.*")
				elseif attr == "StoredWater" then
					api.say("*Im Schrank liegt eine leere Wasserflasche. Ausgeleckt.*")
				elseif attr == "Food" then
					api.say("*Euer Proviant ist leichter geworden. Ein Brot fehlt.*")
				else
					api.say("*Eine Wasserflasche liegt leer auf dem Boden. Ausgeleckt.*")
				end
			end
		end
	elseif g == "Schlaefer" then
		if st.stage >= 2 then
			for _, p in inside do
				drainNeed(p, "Energy", A.SleeperEnergyDrain * m)
			end
		end
		if st.stage >= 1 then
			for _, p in inside do
				if isResting(p) then
					st.restSince[p] = st.restSince[p] or now
					if now - (st.restSince[p] :: number) >= A.SleeperRestTime then
						api.say(string.format("*%s steht ueber %s, waehrend er die Augen zu hat.*", api.name, p.DisplayName), true)
						api.hostile(p)
						return
					end
				else
					st.restSince[p] = nil
				end
			end
		end
	elseif g == "Klette" and st.stage >= 2 then
		if now >= st.nextEffect then
			st.nextEffect = now + A.LeechMoneyInterval
			local taken = GameState.takeMoney(A.LeechMoney)
			if taken > 0 then
				api.say(string.format("*Die Kasse ist %d $ leichter. %s hat die Haende im Schoss.*", taken, api.name))
			end
		end
	elseif g == "Irrlicht" then
		if now >= st.nextLight then
			st.nextLight = now + rng:NextNumber(2, 5)
			Tells.flicker(api.position(), 30, rng)
		end
		if st.stage >= 2 and now >= st.nextEffect then
			st.nextEffect = now + A.WispInterval
			local roll = rng:NextInteger(1, 3)
			if roll == 1 then
				local fuel = GameState.getFuel()
				local liters = math.min(fuel, A.WispFuel)
				GameState.setFuel(fuel - liters)
				api.say("*Die Tankanzeige faellt. Einfach so. Kein Tropfen auf der Strasse.*")
			elseif roll == 2 then
				Vehicle.setHeadlights(false)
				api.say("*Die Scheinwerfer gehen aus. Im Dunkeln leuchtet nur noch etwas auf dem Beifahrersitz.*")
			else
				GameState.addDistance(-math.min(GameState.getDistance(), A.WispDistance))
				api.say("*Am Strassenrand zieht ein Kilometerstein vorbei. Den habt ihr schon gesehen.*")
			end
		end
	elseif g == "Saboteur" and st.stage >= 2 then
		if now >= st.nextEffect then
			st.nextEffect = now + A.SaboteurInterval
			if rng:NextNumber() < 0.6 then
				GameState.setEngine(math.max(0, GameState.getEngine() - A.SaboteurEngine))
				api.say(string.format("*Ein Knacken im Motorraum. Der Motor verliert %d %%.*", A.SaboteurEngine))
			else
				GameState.setFlatTires(GameState.getFlatTires() + 1)
				api.say("*Ein Zischen unter dem Wohnmobil. Ein Reifen verliert Luft.*")
			end
		end
	elseif g == "Blutsauger" and st.stage >= 2 then
		if now >= st.nextEffect then
			st.nextEffect = now + A.BloodInterval
			-- der Schwaechste im Wohnmobil
			local victim: Player? = nil
			local lowest = math.huge
			for _, p in inside do
				local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
				if hum and hum.Health > 0 and hum.Health < lowest then
					victim, lowest = p, hum.Health
				end
			end
			if victim then
				local hum = (victim.Character :: Model):FindFirstChildOfClass("Humanoid") :: Humanoid
				hum:TakeDamage(A.BloodDamage)
				api.whisper(victim, "*Dir wird schwindelig. Am Hals juckt etwas.*")
			end
		end
	elseif g == "Fluesterer" then
		if st.stage >= 1 and now >= st.nextEffect and #inside > 0 then
			st.nextEffect = now + rng:NextNumber(A.WhisperInterval * 0.7, A.WhisperInterval * 1.3)
			local target = pick(inside, rng)
			local others: { Player } = {}
			for _, p in Players:GetPlayers() do
				if p ~= target and p:GetAttribute("Alive") then
					table.insert(others, p)
				end
			end
			if #others > 0 then
				local other = pick(others, rng).DisplayName
				api.whisper(target, string.format(pick(WHISPERS, rng), other, other))
			else
				api.whisper(target, pick(WHISPERS_ALONE, rng))
			end
		end
		if st.stage >= 2 then
			for _, p in inside do
				drainNeed(p, "Energy", A.SleeperEnergyDrain * 0.5 * m)
			end
		end
	end
end

-- Alle 0,25 s waehrend der Mitfahrt
function Gestalten.update(st: State, v: PassengerTypes.AnomalyVariant, api: Api, rng: Random, dt: number)
	local now = os.clock()
	local t = now - st.boardedAt
	local unrest, effectAt, outbreak = Gestalten.timing(v)

	if st.stage < 1 and t >= unrest then
		st.stage = 1
		api.say(pick(v.WarningLines or DEFAULT_WARNING[v.Gestalt], rng))
	end
	if st.stage < 2 and effectAt and t >= effectAt then
		st.stage = 2
		st.nextEffect = now + 5
		local lines = v.EffectLines or DEFAULT_EFFECT[v.Gestalt]
		if lines then
			api.say(pick(lines, rng))
		end
	end
	if outbreak and t >= outbreak then
		st.stage = 3
		api.hostile(nil)
		return
	end
	effect(st, v, api, rng, dt, now)
end

return Gestalten
