--!strict
-- Merkmale ("Tells"), an denen man Anomalien erkennt.
--
-- Grundregel fuer die Spieler: Ein komisches Detail kann Zufall sein. Zwei sind
-- eine Anomalie.
--
--   Sicher   Gibt es NUR bei Anomalien. Jede Anomalie hat genau einen davon.
--            Camera      sieht auf der Tuerkamera anders aus (rote Augen, kein Kopf ...)
--            NoShadow    wirft keinen Schatten (nur tagsueber gewuerfelt, siehe roll)
--            KnowsNames  nennt euch beim Namen, ohne dass ihr euch vorgestellt habt
--   Weich    Gibt es NUR bei Anomalien, ist aber leicht zu uebersehen. Jede Anomalie
--            hat ein bis zwei davon (eins ist immer ihr Erkennungszeichen).
--            HeadTwitch  Kopf zuckt ab und zu ruckartig zur Seite
--            GlowEyes    Augen leuchten schwach im Dunkeln (wie bei Tieren)
--            Staring     steht stocksteif und dreht sich immer zum Wohnmobil
--            NoBreath    kein Atem in der kalten Nachtluft (Menschen atmen sichtbar)
--            Flies       Fliegen schwirren um den Kopf
--            WrongTime   sagt "Guten Morgen" mitten in der Nacht (und umgekehrt)
--            Echo        sagt Saetze doppelt, Wort fuer Wort
--            WrongName   stellt sich mit einem anderen Namen vor, als ueber dem Kopf steht
--            Flicker     Lampen in der Naehe flackern
--            Returns     wer sie stehen laesst, trifft sie weiter vorne wieder
--   Harmlos  Gibt es bei Menschen UND Anomalien (falsche Faehrten). Menschen haben
--            hoechstens eine davon.
--            Pale, Wet, Barefoot, Dirty, Nervous
--
-- Die Zuordnung kennt nur der Server. Alles hier wird auf dem Server gebaut und
-- ist fuer alle Spieler gleich sichtbar.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Characters = require(script.Parent.Parent.Builders.Characters)

local A = Config.Anomaly

export type TellId =
	"Camera"
	| "NoShadow"
	| "KnowsNames"
	| "HeadTwitch"
	| "GlowEyes"
	| "Staring"
	| "NoBreath"
	| "Flies"
	| "WrongTime"
	| "Echo"
	| "WrongName"
	| "Flicker"
	| "Returns"
	| "Pale"
	| "Wet"
	| "Barefoot"
	| "Dirty"
	| "Nervous"

-- Laufende Effekte einer Figur (Kopfzucken, Atem, Flackern ...)
export type Live = {
	nextTwitch: number,
	nextBreath: number,
	nextFlicker: number,
	nextNervous: number,
	neck: Motor6D?,
	neckC0: CFrame,
}

local Tells = {}

Tells.SURE = { "Camera", "NoShadow", "KnowsNames" } :: { TellId }
Tells.SOFT = { "HeadTwitch", "GlowEyes", "Staring", "NoBreath", "Flies", "WrongTime", "Echo", "WrongName", "Flicker", "Returns" } :: { TellId }
Tells.HARMLESS = { "Pale", "Wet", "Barefoot", "Dirty", "Nervous" } :: { TellId }

-- Bereich, in dem man das Merkmal bemerkt. Weiche Merkmale einer Anomalie
-- kommen moeglichst aus verschiedenen Bereichen.
Tells.CHANNEL = {
	Camera = "Kamera",
	NoShadow = "Koerper",
	KnowsNames = "Gespraech",
	HeadTwitch = "Koerper",
	GlowEyes = "Koerper",
	Staring = "Verhalten",
	NoBreath = "Koerper",
	Flies = "Koerper",
	WrongTime = "Gespraech",
	Echo = "Gespraech",
	WrongName = "Gespraech",
	Flicker = "Umgebung",
	Returns = "Verhalten",
	Pale = "Koerper",
	Wet = "Koerper",
	Barefoot = "Koerper",
	Dirty = "Koerper",
	Nervous = "Verhalten",
} :: { [TellId]: string }

local SURE_WEIGHT = { Camera = 2, NoShadow = 1, KnowsNames = 1 } :: { [TellId]: number }
local SOFT_WEIGHT = {
	HeadTwitch = 6,
	GlowEyes = 2,
	Staring = 2,
	NoBreath = 2,
	Flies = 1,
	WrongTime = 1,
	Echo = 1,
	WrongName = 1,
	Flicker = 2,
	Returns = 1,
} :: { [TellId]: number }

local function weightedPick(list: { TellId }, weights: { [TellId]: number }, rng: Random): TellId?
	local total = 0
	for _, id in list do
		total += weights[id] or 1
	end
	if total <= 0 then
		return nil
	end
	local roll = rng:NextNumber() * total
	for _, id in list do
		roll -= weights[id] or 1
		if roll <= 0 then
			return id
		end
	end
	return list[#list]
end

function Tells.has(tells: { TellId }, id: TellId): boolean
	return table.find(tells, id) ~= nil
end

local function channelUsed(tells: { TellId }, id: TellId): boolean
	local ch = Tells.CHANNEL[id]
	for _, t in tells do
		if t ~= "Camera" and Tells.CHANNEL[t] == ch then
			return true
		end
	end
	return false
end

-- Merkmale wuerfeln. signature: Erkennungszeichen dieser Anomalie (immer dabei).
-- night: Scheinwerfer und Strassenlampen werfen (aus Leistungsgruenden) keine
-- Schatten, "NoShadow" waere nachts also unsichtbar und wird dann nicht gewaehlt.
function Tells.roll(isAnomaly: boolean, rng: Random, signature: { string }?, night: boolean?): { TellId }
	local result: { TellId } = {}
	if not isAnomaly then
		if rng:NextNumber() < A.HumanQuirkChance then
			table.insert(result, Tells.HARMLESS[rng:NextInteger(1, #Tells.HARMLESS)])
		end
		return result
	end

	-- genau ein sicherer Beweis
	local sureWeights = SURE_WEIGHT
	if night then
		sureWeights = table.clone(SURE_WEIGHT)
		sureWeights.NoShadow = 0
	end
	table.insert(result, weightedPick(Tells.SURE, sureWeights, rng) :: TellId)

	-- Erkennungszeichen der Figur
	local soft = 0
	if signature then
		for _, id in signature do
			local t = id :: TellId
			if table.find(Tells.SOFT, t) and not Tells.has(result, t) then
				table.insert(result, t)
				soft += 1
			end
		end
	end

	-- auf ein bis zwei weiche Merkmale auffuellen
	local want = if rng:NextNumber() < A.SecondSoftChance then 2 else 1
	local guard = 0
	while soft < want and guard < 30 do
		guard += 1
		local pool: { TellId } = {}
		for _, id in Tells.SOFT do
			if not Tells.has(result, id) and (guard > 15 or not channelUsed(result, id)) then
				table.insert(pool, id)
			end
		end
		local id = weightedPick(pool, SOFT_WEIGHT, rng)
		if id then
			table.insert(result, id)
			soft += 1
		end
	end

	-- manchmal zusaetzlich eine harmlose Eigenart (macht es nicht leichter)
	if rng:NextNumber() < A.AnomalyAmbiguousChance then
		table.insert(result, Tells.HARMLESS[rng:NextInteger(1, #Tells.HARMLESS)])
	end
	return result
end

-- Koerper ----------------------------------------------------------------------

local function weld(base: BasePart, part: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = base
	w.Part1 = part
	w.Parent = part
end

local function smallPart(model: Model, name: string, size: Vector3, cf: CFrame, color: Color3, base: BasePart): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	weld(base, p)
	p.Parent = model
	return p
end

local function darken(c: Color3, f: number): Color3
	return Color3.new(c.R * f, c.G * f, c.B * f)
end

local function emitter(parent: Instance, name: string, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = parent
	return e
end

-- Sichtbare Merkmale an die Figur bauen. Vor Characters.attachDouble aufrufen,
-- damit die Tuerkamera sie ebenfalls zeigt.
function Tells.applyBody(model: Model, tells: { TellId }, rng: Random): Live
	local head = model:FindFirstChild("Head") :: BasePart?
	local torso = model:FindFirstChild("UpperTorso") :: BasePart?
	local hum = model:FindFirstChildOfClass("Humanoid") :: Humanoid?

	if Tells.has(tells, "Pale") then
		Characters.setSkin(model, Characters.PALE)
	end
	if Tells.has(tells, "NoShadow") then
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				d.CastShadow = false
			end
		end
	end
	if Tells.has(tells, "GlowEyes") and head then
		for _, x in { -0.18, 0.18 } do
			local eye = smallPart(model, "Eyeshine", Vector3.new(0.12, 0.07, 0.04), head.CFrame * CFrame.new(x, 0.1, -0.6), Color3.fromRGB(215, 255, 170), head)
			eye.Material = Enum.Material.Neon
			eye.Transparency = 0.35
		end
	end
	if Tells.has(tells, "Barefoot") then
		local skin = model:GetAttribute("Skin")
		for _, n in { "LeftFoot", "RightFoot" } do
			local f = model:FindFirstChild(n) :: BasePart?
			if f and typeof(skin) == "Color3" then
				f.Color = skin
			end
		end
	end
	if Tells.has(tells, "Wet") then
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
				d.Color = darken(d.Color, 0.78)
				d.Reflectance = 0.08
			end
		end
		if torso then
			emitter(torso, "Drips", {
				Texture = "rbxasset://textures/particles/sparkles_main.dds",
				Color = ColorSequence.new(Color3.fromRGB(170, 200, 230)),
				Size = NumberSequence.new(0.07),
				Lifetime = NumberRange.new(0.5, 0.9),
				Rate = 7,
				Speed = NumberRange.new(0.5, 1),
				Acceleration = Vector3.new(0, -30, 0),
				SpreadAngle = Vector2.new(40, 40),
				LightEmission = 0,
			})
		end
	end
	if Tells.has(tells, "Dirty") then
		local spots = { "UpperTorso", "LowerTorso", "LeftUpperLeg", "RightLowerLeg", "LeftUpperArm" }
		for i = 1, 4 do
			local base = model:FindFirstChild(spots[rng:NextInteger(1, #spots)]) :: BasePart?
			if base then
				local off = CFrame.new(rng:NextNumber(-0.3, 0.3), rng:NextNumber(-0.3, 0.3), -base.Size.Z / 2 - 0.01)
				local stain = smallPart(model, "Stain" .. i, Vector3.new(rng:NextNumber(0.25, 0.5), rng:NextNumber(0.2, 0.4), 0.03), base.CFrame * off, Color3.fromRGB(60, 45, 30), base)
				stain.Material = Enum.Material.Slate
			end
		end
	end
	if Tells.has(tells, "Flies") and head then
		emitter(head, "Flies", {
			Texture = "rbxasset://textures/particles/sparkles_main.dds",
			Color = ColorSequence.new(Color3.new(0.05, 0.05, 0.05)),
			Size = NumberSequence.new(0.09),
			Lifetime = NumberRange.new(1, 2),
			Rate = 10,
			Speed = NumberRange.new(1, 3),
			SpreadAngle = Vector2.new(180, 180),
			Drag = 3,
			RotSpeed = NumberRange.new(-200, 200),
			LightEmission = 0,
			LightInfluence = 1,
		})
	end
	-- Atem: Menschen (und Anomalien ohne "NoBreath") atmen nachts sichtbar
	if head and not Tells.has(tells, "NoBreath") then
		emitter(head, "Breath", {
			Texture = "rbxasset://textures/particles/smoke_main.dds",
			Color = ColorSequence.new(Color3.fromRGB(235, 235, 240)),
			Transparency = NumberSequence.new(0.55, 1),
			Size = NumberSequence.new(0.25, 1.1),
			Lifetime = NumberRange.new(0.9, 1.4),
			Rate = 0,
			Speed = NumberRange.new(1, 2),
			EmissionDirection = Enum.NormalId.Front,
			SpreadAngle = Vector2.new(15, 15),
			LightEmission = 0.1,
		})
	end
	if hum and Tells.has(tells, "Staring") then
		hum.AutoRotate = false
	end

	local neck: Motor6D? = nil
	if head then
		local n = head:FindFirstChild("Neck")
		if n and n:IsA("Motor6D") then
			neck = n
		end
	end
	local now = os.clock()
	return {
		nextTwitch = now + rng:NextNumber(2, 6),
		nextBreath = now + rng:NextNumber(0, 3),
		nextFlicker = now + rng:NextNumber(1, 3),
		nextNervous = now + rng:NextNumber(3, 8),
		neck = neck,
		neckC0 = if neck then neck.C0 else CFrame.identity,
	}
end

-- Lampen in der Naehe kurz dunkler werden lassen (aendert nur Brightness, damit
-- Ein/Aus der Scheinwerfer nicht durcheinanderkommt)
local flickerParams = OverlapParams.new()
flickerParams.MaxParts = 400

function Tells.flicker(pos: Vector3, radius: number, rng: Random)
	local parts = Workspace:GetPartBoundsInRadius(pos, radius, flickerParams)
	for _, part in parts do
		for _, l in part:GetChildren() do
			if l:IsA("Light") then
				local base = l:GetAttribute("BaseBrightness")
				if typeof(base) ~= "number" then
					base = l.Brightness
					l:SetAttribute("BaseBrightness", base)
				end
				local b = base :: number
				l.Brightness = b * rng:NextNumber(0, 0.25)
				task.delay(rng:NextNumber(0.05, 0.18), function()
					if l.Parent then
						l.Brightness = b
					end
				end)
			end
		end
	end
end

local function isCold(): boolean
	local t = Lighting.ClockTime
	local rain = Lighting:GetAttribute("Rain")
	return t >= 19 or t < 7.5 or (typeof(rain) == "number" and rain > 0)
end

-- Laufende Merkmale, alle 0,25 s vom Passagier-System aufgerufen.
-- lookAt: wohin "Staring" blickt (Wohnmobil), stage: Unruhe-Stufe (zuckt dann oefter)
function Tells.update(model: Model, tells: { TellId }, live: Live, rng: Random, lookAt: Vector3?, standing: boolean, stage: number)
	local now = os.clock()
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end

	-- Kopfzucken: kurzer Ruck im Nacken, dann zurueck. Mit Merkmal "HeadTwitch"
	-- immer; jede andere Anomalie faengt ab der Unruhe (stage >= 1) auch damit an.
	local twitcher = Tells.has(tells, "HeadTwitch") or stage >= 1
	if twitcher and live.neck and now >= live.nextTwitch then
		local neck = live.neck :: Motor6D
		local pace = if stage >= 3 then 0.25 elseif stage >= 1 then 0.4 else 1
		if not Tells.has(tells, "HeadTwitch") then
			pace *= 1.6
		end
		live.nextTwitch = now + rng:NextNumber(3, 9) * pace
		local jerk = CFrame.Angles(
			math.rad(rng:NextNumber(-25, 25)),
			math.rad(rng:NextNumber(-60, 60)),
			math.rad((if rng:NextNumber() < 0.5 then -1 else 1) * rng:NextNumber(20, 45))
		)
		neck.C0 = live.neckC0 * jerk
		task.delay(rng:NextNumber(0.08, 0.2), function()
			if neck.Parent then
				-- manchmal ein zweites, kleineres Zucken
				if rng:NextNumber() < 0.35 then
					neck.C0 = live.neckC0 * CFrame.Angles(0, math.rad(rng:NextNumber(-20, 20)), math.rad(rng:NextNumber(-15, 15)))
					task.wait(0.07)
				end
				neck.C0 = live.neckC0
			end
		end)
	end

	-- Atem in der Kaelte
	if now >= live.nextBreath then
		live.nextBreath = now + rng:NextNumber(2.2, 3.8)
		local head = model:FindFirstChild("Head")
		local breath = head and head:FindFirstChild("Breath")
		if breath and breath:IsA("ParticleEmitter") and isCold() then
			breath:Emit(4)
		end
	end

	-- Flackern
	if Tells.has(tells, "Flicker") and now >= live.nextFlicker then
		live.nextFlicker = now + rng:NextNumber(0.6, 2.5) * (if stage >= 1 then 0.6 else 1)
		Tells.flicker(root.Position, A.FlickerRadius, rng)
	end

	if not standing then
		return
	end

	-- Starrt das Wohnmobil an
	if Tells.has(tells, "Staring") and lookAt then
		local flat = Vector3.new(lookAt.X, root.Position.Y, lookAt.Z)
		if (flat - root.Position).Magnitude > 1 and (flat - root.Position).Magnitude < 200 then
			root.CFrame = CFrame.lookAt(root.Position, flat)
		end
	end

	-- Nervoes: tritt von einem Fuss auf den anderen, schaut sich um (harmlos)
	if Tells.has(tells, "Nervous") and now >= live.nextNervous then
		live.nextNervous = now + rng:NextNumber(2, 5)
		root.CFrame = root.CFrame * CFrame.Angles(0, math.rad(rng:NextNumber(-70, 70)), 0)
	end
end

-- Gespraech ---------------------------------------------------------------------

local function isNight(): boolean
	local t = Lighting.ClockTime
	return t >= 19 or t < 6
end

local WRONG_NIGHT = {
	"Guten Morgen! Was fuer ein sonniger Tag heute.",
	"Morgen! Die Sonne ist ja schon richtig warm.",
	"Schoenen guten Morgen. Habt ihr schon gefruehstueckt?",
}
local WRONG_DAY = {
	"Gute Nacht. Schlaft schoen, ihr alle.",
	"So spaet noch unterwegs? Es ist doch stockdunkel.",
	"Gute Nacht... oh. Ich meine: Hallo.",
}
local INTRO = { "Ich bin %s.", "Ich heisse %s, uebrigens.", "Ach so, ich bin %s." }

local function pick<T>(list: { T }, rng: Random): T
	return list[rng:NextInteger(1, #list)]
end

local function echo(text: string): string
	return text .. " " .. text
end

export type DialogInput = {
	name: string, -- Name ueber dem Kopf
	greeting: string,
	request: string,
	speaker: Player, -- wer angesprochen hat
	otherName: string, -- falscher Name fuer "WrongName"
	returning: boolean, -- Wiedergaenger, schon einmal stehen gelassen
}

-- Saetze fuer den Dialog am Strassenrand
function Tells.dialogLines(tells: { TellId }, d: DialogInput, rng: Random): { string }
	local lines: { string } = {}
	if d.returning then
		table.insert(lines, pick({ "Da seid ihr ja wieder.", "Ihr schon wieder. Wie schoen.", "Ich wusste, dass ihr zurueckkommt." }, rng))
	end
	if Tells.has(tells, "WrongTime") then
		table.insert(lines, pick(if isNight() then WRONG_NIGHT else WRONG_DAY, rng))
	end
	local greeting = d.greeting
	if Tells.has(tells, "KnowsNames") then
		greeting = string.format("Hallo, %s. %s", d.speaker.DisplayName, greeting)
	end
	if Tells.has(tells, "Echo") then
		greeting = echo(greeting)
	end
	table.insert(lines, greeting)
	-- Vorstellen: Menschen manchmal, "WrongName" immer (mit falschem Namen)
	if Tells.has(tells, "WrongName") then
		table.insert(lines, string.format(pick(INTRO, rng), d.otherName))
	elseif rng:NextNumber() < 0.3 then
		table.insert(lines, string.format(pick(INTRO, rng), d.name))
	end
	table.insert(lines, if Tells.has(tells, "Echo") then echo(d.request) else d.request)
	return lines
end

-- Satz waehrend der Fahrt (Merkmale faerben ihn ein)
function Tells.rideLine(tells: { TellId }, line: string, rng: Random, playerNames: { string }): string
	if string.sub(line, 1, 1) == "*" then
		return line
	end
	local out = line
	if Tells.has(tells, "KnowsNames") and #playerNames > 0 and rng:NextNumber() < 0.5 then
		out = string.format("%s, %s", pick(playerNames, rng), string.lower(string.sub(out, 1, 1)) .. string.sub(out, 2))
	end
	if Tells.has(tells, "Echo") and rng:NextNumber() < 0.6 then
		out = echo(out)
	end
	return out
end

return Tells
