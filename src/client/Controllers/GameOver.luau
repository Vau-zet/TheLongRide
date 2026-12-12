--!strict
-- Tod und Game Over:
--  * Eigener Tod, Runde laeuft weiter -> Zuschauen bei lebenden Mitreisenden.
--  * Alle tot -> Game-Over-Bildschirm, alle bestaetigen "Neue Runde".

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Ui = require(script.Parent.Ui)

local GameOver = {}

local player = Players.LocalPlayer
local state: Folder
local overlay: Frame
local statsLabel: TextLabel
local readyButton: TextButton
local spectateBar: Frame
local spectateLabel: TextLabel
local spectateIndex = 1
local isReady = false

local function alivePlayers(): { Player }
	local list = {}
	for _, p in Players:GetPlayers() do
		if p ~= player and p:GetAttribute("Alive") then
			table.insert(list, p)
		end
	end
	return list
end

local function updateSpectate()
	local playing = state:GetAttribute("RoundState") == "Playing"
	local dead = not player:GetAttribute("Alive")
	local others = alivePlayers()
	local active = playing and dead and #others > 0
	spectateBar.Visible = active
	local camera = Workspace.CurrentCamera
	if not active then
		return
	end
	spectateIndex = ((spectateIndex - 1) % #others) + 1
	local target = others[spectateIndex]
	local hum = target.Character and target.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		camera.CameraSubject = hum -- Ego-Sicht aus dem Kopf des Mitreisenden
		spectateLabel.Text = "Du bist tot. Du siehst zu: " .. target.DisplayName
	end
end

local function updateReady()
	local ready = (state:GetAttribute("ReadyCount") :: number?) or 0
	local total = (state:GetAttribute("ReadyTotal") :: number?) or 0
	readyButton.Text = if isReady
		then string.format("Warte auf andere... (%d/%d bereit)", ready, total)
		else string.format("Neue Runde starten (%d/%d bereit)", ready, total)
end

local function showGameOver(stats: any)
	isReady = false
	local km = 0
	local money = 0
	local reason = ""
	if typeof(stats) == "table" then
		km = (tonumber(stats.distance) or 0) * 0.28 / 1000
		money = tonumber(stats.money) or 0
		reason = if typeof(stats.reason) == "string" then stats.reason .. "\n\n" else ""
	end
	-- Anomalien dieser Runde (Attribute setzt server/Systems/Passengers)
	local function n(attr: string): number
		local v = state:GetAttribute(attr)
		return if typeof(v) == "number" then v else 0
	end
	local anomalies = string.format(
		"\nAnomalien stehen gelassen: %d\nAnomalien mitgenommen: %d (rausgeworfen: %d)",
		n("AnomaliesAvoided"),
		n("AnomaliesBoarded"),
		n("AnomaliesRemoved")
	)
	statsLabel.Text = reason .. string.format("Gemeinsam gereist: %.1f km\nGeld am Ende: %d $", km, money) .. anomalies
	updateReady()
	overlay.Visible = true
	overlay.BackgroundTransparency = 1
	TweenService:Create(overlay, TweenInfo.new(2.5), { BackgroundTransparency = 0.05 }):Play()
end

function GameOver.init()
	state = ReplicatedStorage:WaitForChild("GameState") :: Folder
	local gui = Ui.gui :: ScreenGui

	overlay = Instance.new("Frame")
	overlay.Name = "GameOver"
	overlay.BackgroundColor3 = Color3.new(0, 0, 0)
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.Visible = false
	overlay.ZIndex = 10
	overlay.Parent = gui

	local title = Ui.label(overlay, "DIE REISE IST ZU ENDE", UDim2.new(0.6, 0, 0.1, 0), UDim2.new(0.2, 0, 0.25, 0))
	title.TextXAlignment = Enum.TextXAlignment.Center
	title.TextColor3 = Color3.fromRGB(170, 30, 25)
	title.ZIndex = 11
	statsLabel = Ui.label(overlay, "", UDim2.new(0.5, 0, 0.19, 0), UDim2.new(0.25, 0, 0.38, 0))
	statsLabel.TextXAlignment = Enum.TextXAlignment.Center
	statsLabel.ZIndex = 11
	readyButton = Ui.button(overlay, "", UDim2.new(0.34, 0, 0, 54), UDim2.new(0.33, 0, 0.6, 0))
	readyButton.ZIndex = 11
	readyButton.Modal = true -- Maus in der Ego-Sicht freigeben
	local request = Remotes.get("RequestNewRound")
	readyButton.Activated:Connect(function()
		if not isReady then
			isReady = true
			request:FireServer()
			updateReady()
		end
	end)

	spectateBar = Ui.panel(gui, UDim2.new(0.4, 0, 0, 50), UDim2.new(0.3, 0, 1, -110))
	spectateBar.Visible = false
	spectateLabel = Ui.label(spectateBar, "", UDim2.new(0.68, 0, 1, -12), UDim2.new(0, 10, 0, 6))
	local nextButton = Ui.button(spectateBar, "Naechster", UDim2.new(0.28, 0, 1, -12), UDim2.new(0.7, 0, 0, 6))
	nextButton.Modal = true
	nextButton.Activated:Connect(function()
		spectateIndex += 1
		updateSpectate()
	end)

	Remotes.get("GameOver").OnClientEvent:Connect(showGameOver)

	state.AttributeChanged:Connect(function(name)
		if name == "RoundState" then
			if state:GetAttribute("RoundState") == "Playing" then
				overlay.Visible = false
			end
			updateSpectate()
		elseif name == "ReadyCount" or name == "ReadyTotal" then
			updateReady()
		end
	end)
	player:GetAttributeChangedSignal("Alive"):Connect(function()
		task.wait(2) -- kurz die eigene Todesszene zeigen
		updateSpectate()
	end)
	Players.PlayerRemoving:Connect(function()
		task.defer(updateSpectate)
	end)
end

function GameOver.start()
	-- Zuschauer-Ziel regelmaessig pruefen (z. B. wenn das Ziel stirbt)
	while true do
		task.wait(1)
		if spectateBar.Visible or (not player:GetAttribute("Alive") and state:GetAttribute("RoundState") == "Playing") then
			updateSpectate()
		end
	end
end

return GameOver
