--!strict
-- Rundenablauf: Start, Tod einzelner Spieler, gemeinsames Game Over, neue Runde.
--
-- Regeln (aus dem Projektauftrag):
--  * Tote Spieler werden in derselben Runde NICHT wiederbelebt.
--  * Solange mindestens ein Spieler lebt, laeuft die Runde weiter.
--  * Sind alle tot -> Game Over fuer alle, danach gemeinsam neue Runde.
-- Spieler, die waehrend einer laufenden Runde beitreten, steigen lebend ein.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(script.Parent.Parent.Net)
local GameState = require(script.Parent.GameState)
local Vehicle = require(script.Parent.Vehicle)
local Npcs = require(script.Parent.Npcs)
local Passengers = require(script.Parent.Passengers)
local Atmosphere = require(script.Parent.Atmosphere)

local Round = {}

local readyPlayers: { [Player]: boolean } = {}
local diedConnections: { [Player]: RBXScriptConnection } = {}

local function setAlive(player: Player, alive: boolean)
	player:SetAttribute("Alive", alive)
end

local function countAlive(): number
	local n = 0
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("Alive") then
			n += 1
		end
	end
	return n
end

local function broadcastReady()
	local ready, total = 0, #Players:GetPlayers()
	for p in readyPlayers do
		if p.Parent then
			ready += 1
		end
	end
	ReplicatedStorage.GameState:SetAttribute("ReadyCount", ready)
	ReplicatedStorage.GameState:SetAttribute("ReadyTotal", total)
end

local function endRound(reason: string?)
	if GameState.getRoundState() ~= "Playing" then
		return
	end
	GameState.setRoundState("GameOver")
	table.clear(readyPlayers)
	broadcastReady()
	Net.fireAll("GameOver", {
		distance = math.floor(GameState.getDistance()),
		money = GameState.getMoney(),
		reason = reason or "Alle sind tot.",
	})
end

local function checkGameOver()
	if GameState.getRoundState() == "Playing" and #Players:GetPlayers() > 0 and countAlive() == 0 then
		endRound()
	end
end

local function spawnPlayer(player: Player)
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if player:GetAttribute("Alive") and hum and hum.Health > 0 then
		return -- schon lebendig in dieser Runde
	end
	setAlive(player, true)
	player:LoadCharacter()
end

local function onCharacterAdded(player: Player, character: Model)
	local hum = character:WaitForChild("Humanoid") :: Humanoid
	local old = diedConnections[player]
	if old then
		old:Disconnect()
	end
	-- Kein Umfallen und Zerfallen: die Figur bleibt stehen und verblasst
	hum.BreakJointsOnDeath = false
	diedConnections[player] = hum.Died:Connect(function()
		local root = character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			root.Anchored = true
		end
		task.spawn(function()
			for i = 1, 20 do
				task.wait(0.05)
				for _, d in character:GetDescendants() do
					if (d:IsA("BasePart") and d.Name ~= "HumanoidRootPart") or d:IsA("Decal") then
						d.Transparency = math.max(d.Transparency, i / 20)
					end
				end
			end
		end)
		setAlive(player, false)
		Net.fireAll("Notify", player.DisplayName .. " ist gestorben.")
		checkGameOver()
	end)
end

local function startRound()
	GameState.resetForNewRound()
	Atmosphere.resetForNewRound()
	Vehicle.spawnRV()
	Passengers.spawnForNewRound()
	Npcs.respawn()
	GameState.setRoundState("Playing")
	table.clear(readyPlayers)
	broadcastReady()
	for _, p in Players:GetPlayers() do
		spawnPlayer(p)
	end
end

local function onPlayerAdded(player: Player)
	setAlive(player, false)
	player.CharacterAdded:Connect(function(char)
		onCharacterAdded(player, char)
	end)
	local state = GameState.getRoundState()
	if state == "Waiting" then
		startRound()
	elseif state == "Playing" then
		spawnPlayer(player)
	end
	broadcastReady()
end

local function onPlayerRemoving(player: Player)
	readyPlayers[player] = nil
	local c = diedConnections[player]
	if c then
		c:Disconnect()
		diedConnections[player] = nil
	end
	setAlive(player, false)
	task.defer(function()
		if #Players:GetPlayers() == 0 then
			-- Server leer: aufraeumen, naechster Spieler startet frisch
			Passengers.clearAll()
			Vehicle.destroyRV()
			GameState.setRoundState("Waiting")
			return
		end
		checkGameOver()
		broadcastReady()
		-- Geht im Game-Over-Bild der Letzte weg, der noch nicht bereit war, wuerde sonst
		-- die neue Runde nie starten (alle uebrigen warten schon).
		if GameState.getRoundState() == "GameOver" and next(readyPlayers) ~= nil then
			for _, p in Players:GetPlayers() do
				if not readyPlayers[p] then
					return
				end
			end
			startRound()
		end
	end)
end

local function onRequestNewRound(player: Player)
	if GameState.getRoundState() ~= "GameOver" then
		return
	end
	readyPlayers[player] = true
	broadcastReady()
	for _, p in Players:GetPlayers() do
		if not readyPlayers[p] then
			return
		end
	end
	startRound()
end

function Round.init()
	Players.CharacterAutoLoads = false
	Net.on("RequestNewRound", 0.5, onRequestNewRound)
	GameState.GameOverRequested:Connect(function(reason: string)
		endRound(reason)
	end)
end

function Round.start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, p in Players:GetPlayers() do
		task.spawn(onPlayerAdded, p)
	end
end

return Round
