--!strict
-- Gespraech mit einem Fremden: Saetze anzeigen, "Mitnehmen" oder "Stehen lassen".
-- Der Client sendet nur die Wahl. Ob sie gilt, entscheidet der Server.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Ui = require(script.Parent.Ui)
local Cutscene = require(script.Parent.Cutscene)

local Dialog = {}

local frame: Frame
local nameLabel: TextLabel
local textLabel: TextLabel
local currentId: string? = nil
local decision: RemoteEvent

local function hide()
	frame.Visible = false
	currentId = nil
	Cutscene.stop()
end

local function choose(choice: "take" | "decline")
	if currentId then
		decision:FireServer(currentId, choice)
	end
	hide()
end

function Dialog.isOpen(): boolean
	return frame ~= nil and frame.Visible
end

function Dialog.init()
	local gui = Ui.gui :: ScreenGui
	decision = Remotes.get("PassengerDecision")

	frame = Ui.panel(gui, UDim2.new(0.5, 0, 0, 220), UDim2.new(0.25, 0, 1, -240))
	frame.Visible = false

	nameLabel = Ui.label(frame, "", UDim2.new(1, -20, 0, 30), UDim2.new(0, 10, 0, 8))
	nameLabel.TextColor3 = Color3.fromRGB(230, 170, 120)

	textLabel = Instance.new("TextLabel")
	textLabel.BackgroundTransparency = 1
	textLabel.Font = Ui.FONT
	textLabel.TextColor3 = Ui.TEXT
	textLabel.TextSize = 20
	textLabel.TextWrapped = true
	textLabel.TextXAlignment = Enum.TextXAlignment.Left
	textLabel.TextYAlignment = Enum.TextYAlignment.Top
	textLabel.Size = UDim2.new(1, -20, 0, 110)
	textLabel.Position = UDim2.new(0, 10, 0, 42)
	textLabel.Parent = frame

	local take = Ui.button(frame, "Mitnehmen", UDim2.new(0.45, 0, 0, 44), UDim2.new(0.03, 0, 1, -54))
	take.BackgroundColor3 = Color3.fromRGB(45, 70, 45)
	take.Modal = true -- gibt in der Ego-Sicht die Maus frei, solange der Dialog offen ist
	take.Activated:Connect(function()
		choose("take")
	end)
	local decline = Ui.button(frame, "Stehen lassen", UDim2.new(0.45, 0, 0, 44), UDim2.new(0.52, 0, 1, -54))
	decline.Activated:Connect(function()
		choose("decline")
	end)

	local close = Ui.button(frame, "X", UDim2.new(0, 34, 0, 34), UDim2.new(1, -42, 0, 8))
	close.Activated:Connect(hide)

	Remotes.get("PassengerDialog").OnClientEvent:Connect(function(payload: any)
		if typeof(payload) ~= "table" or typeof(payload.id) ~= "string" then
			return
		end
		if payload.close then
			if currentId == payload.id then
				hide()
			end
			return
		end
		currentId = payload.id
		nameLabel.Text = tostring(payload.name)
		local lines = {}
		for _, l in payload.lines do
			table.insert(lines, '"' .. tostring(l) .. '"')
		end
		textLabel.Text = table.concat(lines, "\n\n")
		local person, chassis = payload.person, payload.chassis
		if person and chassis then
			frame.Visible = false
			local id = payload.id
			Cutscene.play(person, chassis, function()
				if currentId == id then
					frame.Visible = true
				else
					Cutscene.stop()
				end
			end)
		else
			frame.Visible = true
		end
	end)
end

return Dialog
