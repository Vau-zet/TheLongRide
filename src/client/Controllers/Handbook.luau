--!strict
-- Handbuch (Taste H): Regeln, woran man Anomalien erkennt. Nur Anzeige.
-- Die Regeln stehen absichtlich hier und nicht im Code der Merkmale, damit
-- Spieler sie lernen koennen, ohne zu wissen, wer gerade eine Anomalie ist.

local ContextActionService = game:GetService("ContextActionService")

local Ui = require(script.Parent.Ui)

local Handbook = {}

local frame: Frame
local shownOnce = false

local PAGES = {
	{
		title = "WER STEIGT EIN?",
		text = table.concat({
			"Manche Leute am Straßenrand sind keine Leute.",
			"Sie sehen genauso aus und heißen genauso wie echte Menschen. Nur Kleinigkeiten verraten sie.",
			"",
			"GRUNDREGEL: Ein komisches Detail kann Zufall sein. Zwei sind keiner.",
			"",
			"SICHERE BEWEISE (gibt es nur bei ihnen):",
			"- Türkamera zeigt etwas anderes als das Fenster (rote Augen, kein Kopf, Grinsen ...)",
			"- wirft bei Tageslicht keinen Schatten",
			"- kennt euren Namen, obwohl ihr euch nie vorgestellt habt",
			"",
			"ABER: Jeden Menschen, den ihr stehen lasst oder an dem ihr vorbeifahrt,",
			"kostet euch einen Punkt GEWISSEN (oben links). Bei null holt euch etwas.",
			"Wer einen Menschen sicher ans Ziel bringt, bekommt einen Punkt zurück.",
		}, "\n"),
	},
	{
		title = "WEICHE ZEICHEN",
		text = table.concat({
			"- Kopf zuckt ruckartig zur Seite",
			"- Augen leuchten im Dunkeln",
			"- steht stocksteif und dreht sich immer nach dem Wohnmobil",
			"- kein Atem in der kalten Nachtluft",
			"- Fliegen schwirren um den Kopf",
			"- sagt 'Guten Morgen' um Mitternacht",
			"- sagt alles doppelt",
			"- stellt sich mit einem anderen Namen vor, als über dem Kopf steht",
			"- Lampen in der Nähe flackern",
			"- wer stehen gelassen wurde, wartet weiter vorne wieder",
			"",
			"HARMLOS (auch echte Menschen): blass, nass, barfuß, dreckig, nervös.",
		}, "\n"),
	},
	{
		title = "WENN IHR EINEN MITGENOMMEN HABT",
		text = table.concat({
			"Erst wird es unruhig (komische Sätze, Geräusche). Dann richtet er Schaden an:",
			"Essen verschwindet, Sprit fehlt, der Motor klappert, jemand wird schwach,",
			"Stimmen flüstern Lügen, wer schläft, wird angegriffen ...",
			"Zum Schluss greift er an. Werft ihn vorher raus (anhalten, F halten)!",
			"",
			"Manche steigen immer wieder ein. Die wird man nur im hellen Licht",
			"einer Tankstelle los.",
		}, "\n"),
	},
}

local page = 1
local titleLabel: TextLabel
local textLabel: TextLabel
local pageLabel: TextLabel

local function render()
	local p = PAGES[page]
	titleLabel.Text = p.title
	textLabel.Text = p.text
	pageLabel.Text = string.format("Seite %d/%d   (H schließen)", page, #PAGES)
end

local function toggle()
	frame.Visible = not frame.Visible
	if frame.Visible then
		render()
	end
end

function Handbook.init()
	local gui = Ui.gui :: ScreenGui
	frame = Ui.panel(gui, UDim2.new(0.5, 0, 0.6, 0), UDim2.new(0.25, 0, 0.17, 0))
	frame.Visible = false
	frame.ZIndex = 5

	titleLabel = Ui.label(frame, "", UDim2.new(1, -20, 0, 34), UDim2.new(0, 10, 0, 8))
	titleLabel.TextColor3 = Color3.fromRGB(200, 60, 45)
	titleLabel.ZIndex = 6

	textLabel = Instance.new("TextLabel")
	textLabel.BackgroundTransparency = 1
	textLabel.Font = Ui.FONT
	textLabel.TextColor3 = Ui.TEXT
	textLabel.TextScaled = true
	textLabel.TextWrapped = true
	textLabel.TextXAlignment = Enum.TextXAlignment.Left
	textLabel.TextYAlignment = Enum.TextYAlignment.Top
	textLabel.Size = UDim2.new(1, -20, 1, -110)
	textLabel.Position = UDim2.new(0, 10, 0, 48)
	textLabel.ZIndex = 6
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 20
	limit.Parent = textLabel
	textLabel.Parent = frame

	pageLabel = Ui.label(frame, "", UDim2.new(0.5, 0, 0, 22), UDim2.new(0, 10, 1, -34))
	pageLabel.ZIndex = 6

	local prev = Ui.button(frame, "<", UDim2.new(0, 44, 0, 36), UDim2.new(1, -106, 1, -46))
	prev.ZIndex = 6
	prev.Activated:Connect(function()
		page = if page <= 1 then #PAGES else page - 1
		render()
	end)
	local nextB = Ui.button(frame, ">", UDim2.new(0, 44, 0, 36), UDim2.new(1, -54, 1, -46))
	nextB.ZIndex = 6
	nextB.Modal = true -- Maus in der Ego-Sicht freigeben, solange das Handbuch offen ist
	nextB.Activated:Connect(function()
		page = if page >= #PAGES then 1 else page + 1
		render()
	end)

	ContextActionService:BindAction("Handbook", function(_, inputState)
		if inputState == Enum.UserInputState.Begin then
			toggle()
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.H, Enum.KeyCode.ButtonSelect)
end

function Handbook.start()
	-- einmal kurz daran erinnern, dass es das Handbuch gibt
	task.wait(8)
	if not shownOnce then
		shownOnce = true
		Ui.toast("H: Handbuch - woran man erkennt, wer kein Mensch ist")
	end
end

return Handbook
