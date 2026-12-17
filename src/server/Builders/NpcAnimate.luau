--!strict
-- Animationen fuer Figuren ohne Spieler (Passagiere, Tankwarte, ...):
-- Stehen (Atmen), Gehen, Rennen, Sitzen, Fallen.
--
-- Die IDs sind die Standard-Animationen von Roblox fuer R15. Sie gehoeren
-- Roblox und laufen in jedem Spiel. Abgespielt wird auf dem Server, Roblox
-- schickt die Bewegung an alle Spieler weiter.
--
-- Stil "Anomaly": Die Anomalie tut nur so, als waere sie ein Mensch.
--   - Stehen: kein Atmen, sie steht voellig still (Animation fast eingefroren)
--   - Gehen/Rennen: ruckartig, mal zu schnell, mal kurz stehengeblieben
--   - Sitzen: regungslos, ohne Atmen
-- Das ist ein leises Zeichen. Wer genau hinschaut, merkt es.

local NpcAnimate = {}

export type Style = "Normal" | "Anomaly"

-- Roblox-Standard (passt zu Klotz- und Katalogfiguren)
local IDS_DEFAULT: { [string]: string } = {
	idle = "rbxassetid://507766388",
	walk = "rbxassetid://507777826",
	run = "rbxassetid://507767714",
	sit = "rbxassetid://2506281703",
	fall = "rbxassetid://507767968",
}

-- KI-Figuren (Attribut "Avatar") haben ein anderes Skelett: die Standard-
-- Animationen knicken dort die Knie ein (sieht aus wie Hocken). Darum eigene,
-- mit dem Roblox-KI-Tool erzeugte Animationen. Fehlt eine, nimmt die Figur
-- die Steh-Animation (lieber gleiten als hocken).
-- Hinweis: Animationen muessen dem Spielbesitzer gehoeren. Nach dem Wechsel zur
-- Gruppe muessen sie neu erzeugt bzw. hochgeladen werden.
local IDS_AI: { [string]: string } = {
	idle = "rbxassetid://115859132839273", -- aufrecht stehen, atmen (16.12.2026)
	walk = "rbxassetid://85476701968439", -- ruhig gehen, aufrecht (17.12.2026)
	run = "rbxassetid://85476701968439", -- gleiche Gehanimation, schneller abgespielt
	sit = "rbxassetid://111596307792238", -- entspannt sitzen, Rücken gerade (17.12.2026)
}

-- Alte Figuren: gebückt stehen. Eine gebückte Gehanimation ließ sich noch nicht
-- erzeugen (GenerationFailed), darum gehen sie mit der normalen, aber langsamer.
local IDS_AI_OLD: { [string]: string } = {
	idle = "rbxassetid://113121473667248", -- alt, gebückt, müde atmen (17.12.2026)
}
local OLD: { [string]: boolean } = { Hilde = true, Kowalski = true }
local OLD_WALK_FACTOR = 0.7

local function idsFor(model: Model): { [string]: string }
	local avatar = model:GetAttribute("Avatar")
	if typeof(avatar) ~= "string" then
		return IDS_DEFAULT
	end
	local base = if OLD[avatar] then IDS_AI_OLD else IDS_AI
	local out: { [string]: string } = {}
	for _, n in { "idle", "walk", "run", "sit", "fall" } do
		out[n] = base[n] or IDS_AI[n] or IDS_AI.idle
	end
	return out
end

-- Bei dieser Geschwindigkeit laufen die Standard-Animationen "passend"
local WALK_BASE = 8
local RUN_BASE = 16
local RUN_FROM = 12

local function load(animator: Animator, name: string, id: string, priority: Enum.AnimationPriority, looped: boolean): AnimationTrack?
	local anim = Instance.new("Animation")
	anim.Name = name
	anim.AnimationId = id
	local ok, track = pcall(function()
		return animator:LoadAnimation(anim)
	end)
	if not ok then
		warn("[NpcAnimate] Animation " .. name .. " nicht geladen: " .. tostring(track))
		return nil
	end
	local t = track :: AnimationTrack
	t.Priority = priority
	t.Looped = looped
	return t
end

-- Haengt die Animationen an eine Figur. Mehrfaches Aufrufen schadet nicht.
function NpcAnimate.attach(model: Model, style: Style?)
	if model:GetAttribute("Animated") then
		return
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	if not hum then
		return
	end
	model:SetAttribute("Animated", true)
	local anomaly = style == "Anomaly"

	local animator = hum:FindFirstChildOfClass("Animator")
	if not animator then
		local a = Instance.new("Animator")
		a.Parent = hum
		animator = a
	end
	local an = animator :: Animator

	local IDS = idsFor(model)
	local avatar = model:GetAttribute("Avatar")
	local isAi = typeof(avatar) == "string"
	local isOld = isAi and OLD[avatar :: string] == true
	-- Erzeugte Gehanimation passt bei etwa 6 Studs/s, die Standard-Animation bei 8
	local walkBase = if isAi then 6 else WALK_BASE
	local runBase = if isAi then 6 else RUN_BASE
	local tempo = if isOld then OLD_WALK_FACTOR else 1
	local tracks: { [string]: AnimationTrack? } = {
		idle = load(an, "Idle", IDS.idle, Enum.AnimationPriority.Idle, true),
		walk = load(an, "Walk", IDS.walk, Enum.AnimationPriority.Movement, true),
		run = load(an, "Run", IDS.run, Enum.AnimationPriority.Movement, true),
		sit = load(an, "Sit", IDS.sit, Enum.AnimationPriority.Action, true),
		fall = load(an, "Fall", IDS.fall, Enum.AnimationPriority.Movement, true),
	}

	local current: string? = nil
	local moveSpeed = 0 -- gewuenschte Abspielgeschwindigkeit beim Gehen

	local function play(name: string, fade: number?)
		if current == name then
			return
		end
		local f = fade or 0.2
		for n, t in tracks do
			if t and n ~= name and t.IsPlaying then
				t:Stop(f)
			end
		end
		local t = tracks[name]
		if t then
			t:Play(f)
			if (name == "idle" or name == "sit") and anomaly then
				-- kein Atmen, kein Wippen
				t:AdjustSpeed(0.03)
			end
		end
		current = name
	end

	local function onRunning(speed: number)
		if hum.Sit then
			return
		end
		if speed > 0.5 then
			local name = if speed >= RUN_FROM then "run" else "walk"
			play(name, 0.15)
			moveSpeed = speed / (if name == "run" then runBase else walkBase) * tempo
			local t = tracks[name]
			if t and not anomaly then
				t:AdjustSpeed(moveSpeed)
			end
		else
			moveSpeed = 0
			play("idle", 0.25)
		end
	end

	local conns: { RBXScriptConnection } = {}
	table.insert(conns, hum.Running:Connect(onRunning))
	table.insert(
		conns,
		hum.Seated:Connect(function(active: boolean)
			if active then
				play("sit", 0.3)
			else
				play("idle", 0.3)
			end
		end)
	)
	table.insert(
		conns,
		hum.StateChanged:Connect(function(_, new: Enum.HumanoidStateType)
			if new == Enum.HumanoidStateType.Freefall then
				play("fall", 0.2)
			elseif new == Enum.HumanoidStateType.Landed then
				play(if hum.MoveDirection.Magnitude > 0.1 then "walk" else "idle", 0.15)
			elseif new == Enum.HumanoidStateType.Dead then
				for _, t in tracks do
					if t then
						t:Stop(0.1)
					end
				end
			end
		end)
	)

	-- Anomalie: ruckartiges Gehen (Tempo springt, manchmal kurzer Stillstand)
	if anomaly then
		task.spawn(function()
			local rng = Random.new()
			while model.Parent and hum.Parent do
				if current == "walk" or current == "run" then
					local t = tracks[current :: string]
					if t then
						if rng:NextNumber() < 0.15 then
							t:AdjustSpeed(0) -- kurz eingefroren
						else
							t:AdjustSpeed(math.max(moveSpeed, 0.6) * rng:NextNumber(0.35, 1.8))
						end
					end
					task.wait(rng:NextNumber(0.15, 0.5))
				else
					task.wait(0.5)
				end
			end
		end)
	end

	model.Destroying:Connect(function()
		for _, c in conns do
			c:Disconnect()
		end
	end)

	if hum.Sit then
		play("sit", 0)
	else
		play("idle", 0)
	end
end

-- Einzelne Handlungen (Klopfen, Daumen raus, Augen abschirmen ...). Erzeugt mit dem
-- Roblox-KI-Tool fuer KI-Figuren. Fehlt eine Id, passiert einfach nichts.
NpcAnimate.ACTIONS = {
	knock = nil :: string?, -- an die Tuer klopfen
	hitch = nil :: string?, -- Anhalter: Daumen raus
	shield = nil :: string?, -- Hand vor die Augen (Scheinwerfer)
	talk = nil :: string?, -- Gesten beim Reden
	wave = nil :: string?, -- winken
	sad = nil :: string?, -- enttaeuscht, Arme haengen, Kopf runter
	shiver = nil :: string?, -- frieren, Arme verschraenkt
	phone = nil :: string?, -- aufs Handy schauen
	radio = nil :: string?, -- ins Funkgeraet sprechen
	photo = nil :: string?, -- Kamera vors Auge
	lean = nil :: string?, -- angelehnt stehen
}

local actionTracks: { [Model]: { [string]: AnimationTrack } } = {}

-- Spielt eine Handlung (looped = bis stopAction). Gibt den Track zurueck oder nil.
function NpcAnimate.action(model: Model, name: string, looped: boolean?, speed: number?): AnimationTrack?
	local id = (NpcAnimate.ACTIONS :: any)[name]
	if typeof(id) ~= "string" or id == "" then
		return nil
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	local an = hum and hum:FindFirstChildOfClass("Animator")
	if not an then
		return nil
	end
	local list = actionTracks[model]
	if not list then
		list = {}
		actionTracks[model] = list
		model.Destroying:Connect(function()
			actionTracks[model] = nil
		end)
	end
	local track = list[name]
	if not track then
		track = load(an, "Act_" .. name, id, Enum.AnimationPriority.Action2, looped == true)
		if not track then
			return nil
		end
		list[name] = track
	end
	local t = track :: AnimationTrack
	t.Looped = looped == true
	t:Play(0.25)
	if speed then
		t:AdjustSpeed(speed)
	end
	return t
end

function NpcAnimate.stopAction(model: Model, name: string?)
	local list = actionTracks[model]
	if not list then
		return
	end
	for n, t in list do
		if name == nil or n == name then
			t:Stop(0.3)
		end
	end
end

return NpcAnimate
