--!strict
-- Spricht Sätze der Figuren laut aus (Roblox Text-to-Speech, kostenlos).
-- Der Server schickt "Voice" mit Figur, deutschem und (falls vorhanden)
-- englischem Text. Der Client wählt die Sprache nach der Roblox-Einstellung
-- des Spielers. Ohne englischen Text bleibt es für englische Spieler still.
-- Die Stimme kommt räumlich aus dem Kopf der Figur.
--
-- mood:
--   "normal"  ganz normal
--   "subtle"  Anomalie vor der Entscheidung: kaum hörbar anders
--   "creepy"  Anomalie, die sich zeigt: tiefer, langsamer, Hall, zweite Stimme darunter

local LocalizationService = game:GetService("LocalizationService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Voices = require(ReplicatedStorage.Shared.Voices)

local Voice = {}

local PITCH_SCALE = 1 -- falls die Tonhöhen zu stark/schwach wirken, hier anpassen
local MAX_SECONDS = 20

local active: { [Instance]: () -> () } = {}

local function language(): "de" | "en"
	local id = string.lower(LocalizationService.RobloxLocaleId or "")
	if string.sub(id, 1, 2) == "de" then
		return "de"
	end
	return "en"
end

-- "*Erzähltext*" und Anführungszeichen entfernen
local function clean(text: string): string
	local s = string.gsub(text, "%*[^%*]*%*", "")
	s = string.gsub(s, '[„“"]', "")
	s = string.gsub(s, "^%s+", "")
	s = string.gsub(s, "%s+$", "")
	return s
end

local function wire(from: Instance, to: Instance, parent: Instance)
	local w = Instance.new("Wire")
	w.SourceInstance = from
	w.TargetInstance = to
	w.Parent = parent
end

local function speaker(model: Model): BasePart?
	local head = model:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		return head
	end
	return model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
end

local function makeTts(text: string, voiceId: string, pitch: number, speed: number, volume: number, parent: Instance): AudioTextToSpeech
	local tts = Instance.new("AudioTextToSpeech")
	tts.Text = text
	tts.VoiceId = voiceId
	tts.Pitch = pitch * PITCH_SCALE
	tts.Speed = speed
	tts.Volume = volume
	tts.Parent = parent
	return tts
end

local function speak(model: Model, id: string, text: string, mood: string)
	local part = speaker(model)
	if not part then
		return
	end
	local old = active[model]
	if old then
		old()
	end

	local lang = language()
	local prof = Voices.profile(id)
	local voiceId = if lang == "de" then prof.de else prof.en
	local pitch, speed = prof.pitch, prof.speed
	if mood == "subtle" then
		pitch -= 0.4
		speed *= 0.97
	elseif mood == "creepy" then
		pitch -= 3
		speed *= 0.85
	end

	local folder = Instance.new("Folder")
	folder.Name = "Voice"
	folder.Parent = part

	local emitter = Instance.new("AudioEmitter")
	emitter.Parent = part
	local main = makeTts(text, voiceId, pitch, speed, 1.4, folder)
	local voices = { main }

	if mood == "creepy" then
		-- Hall + leichte Verzerrung, darunter dieselbe Stimme viel tiefer
		local reverb = Instance.new("AudioReverb")
		reverb.Parent = folder
		local dist = Instance.new("AudioDistortion")
		dist.Level = 0.25
		dist.Parent = folder
		wire(main, dist, folder)
		local under = makeTts(text, voiceId, pitch - 7, speed, 0.6, folder)
		wire(under, dist, folder)
		table.insert(voices, under)
		wire(dist, reverb, folder)
		wire(reverb, emitter, folder)
	elseif mood == "subtle" then
		-- ein Hauch Echo, fällt nur auf, wenn man genau hinhört
		local echo = Instance.new("AudioEcho")
		echo.DelayTime = 0.09
		echo.Feedback = 0.1
		echo.WetLevel = -18
		echo.Parent = folder
		wire(main, echo, folder)
		wire(echo, emitter, folder)
	else
		wire(main, emitter, folder)
	end

	local done = false
	local function stop()
		if done then
			return
		end
		done = true
		if active[model] == stop then
			active[model] = nil
		end
		for _, v in voices do
			pcall(function()
				v:Stop()
			end)
		end
		folder:Destroy()
		emitter:Destroy()
	end
	active[model] = stop

	main.Ended:Once(stop)
	task.delay(MAX_SECONDS, stop)

	-- Mund bewegt sich mit (KI-Köpfe haben FaceControls)
	local face = model:FindFirstChildWhichIsA("FaceControls", true)
	if face then
		task.spawn(function()
			local fc = face :: any
			while not done and face.Parent do
				local open = if math.random() < 0.2 then 0 else math.random() * (if mood == "creepy" then 0.9 else 0.55)
				pcall(function()
					fc.JawDrop = open
					fc.Funneler = math.random() * 0.3
				end)
				task.wait(0.07 + math.random() * 0.07)
			end
			pcall(function()
				fc.JawDrop = 0
				fc.Funneler = 0
			end)
		end)
	end
	for _, v in voices do
		task.spawn(function()
			pcall(function()
				v:LoadAsync()
			end)
			if not done then
				v:Play()
			end
		end)
	end
end

function Voice.init()
	Remotes.get("Voice").OnClientEvent:Connect(function(payload: any)
		if typeof(payload) ~= "table" or typeof(payload.model) ~= "Instance" or not payload.model:IsA("Model") then
			return
		end
		local text = if language() == "de" then payload.de else payload.en
		if typeof(text) ~= "string" then
			return
		end
		text = clean(text)
		if text == "" then
			return
		end
		local ok, err = pcall(speak, payload.model, tostring(payload.id), text, tostring(payload.mood or "normal"))
		if not ok then
			warn("[Voice] " .. tostring(err))
		end
	end)
end

return Voice
