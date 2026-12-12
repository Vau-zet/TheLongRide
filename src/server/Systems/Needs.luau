--!strict
-- Grundbeduerfnisse: Hunger, Durst, Energie pro Spieler (Attribute am Player, 0..100).
-- Gemeinsame Vorraete (Food/Water) liegen in ReplicatedStorage.GameState.
-- Nur der Server rechnet; Clients lesen Attribute und schicken "UseSupply".

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local GameState = require(script.Parent.GameState)
local Storage = require(script.Parent.Storage)
local Net = require(script.Parent.Parent.Net)
local World = require(script.Parent.World)

local N = Config.Needs
local Needs = {}

local state: Folder

local function chassis(): BasePart?
	local rv = Workspace:FindFirstChild("RV")
	return rv and rv:FindFirstChild("Chassis") :: BasePart?
end

local function resetPlayer(p: Player)
	p:SetAttribute("Hunger", 100)
	p:SetAttribute("Thirst", 100)
	p:SetAttribute("Energy", 100)
end

local function resetSupplies()
	state:SetAttribute("Food", N.StartFood)
	state:SetAttribute("Water", N.StartWater)
end

local function rootPart(p: Player): BasePart?
	local c = p.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function onUse(player: Player, kind: any)
	if GameState.getRoundState() ~= "Playing" or not player:GetAttribute("Alive") then
		return
	end
	local attr, need, restore, label
	if kind == "food" then
		attr, need, restore, label = "Food", "Hunger", N.FoodRestore, "gegessen"
	elseif kind == "water" then
		attr, need, restore, label = "Water", "Thirst", N.WaterRestore, "getrunken"
	else
		return
	end
	local root, ch = rootPart(player), chassis()
	if not root or not ch or (root.Position - ch.Position).Magnitude > N.UseRange then
		Net.fire(player, "Notify", "Vorraete sind im Wohnmobil.")
		return
	end
	local count = (state:GetAttribute(attr) :: number?) or 0
	if count <= 0 then
		Net.fire(player, "Notify", if kind == "food" then "Kein Essen mehr." else "Kein Wasser mehr.")
		return
	end
	state:SetAttribute(attr, count - 1)
	local cur = (player:GetAttribute(need) :: number?) or 0
	player:SetAttribute(need, math.min(100, cur + restore))
	Net.fire(player, "Notify", "Du hast " .. label .. ".")
end

local function onBuy(player: Player, holder: BasePart)
	if GameState.getRoundState() ~= "Playing" then
		return
	end
	local ch = chassis()
	if not ch or (ch.Position - holder.Position).Magnitude > 60 then
		Net.fire(player, "Notify", "Das Wohnmobil steht zu weit weg.")
		return
	end
	local function full(attr: string): boolean
		return ((state:GetAttribute(attr) :: number?) or 0) >= N.CarryMax
			and ((state:GetAttribute("Stored" .. attr) :: number?) or 0) >= Config.Storage.CabinetMax
	end
	if full("Food") and full("Water") then
		Net.fire(player, "Notify", "Inventar und Schraenke sind voll.")
		return
	end
	if not GameState.trySpend(N.SupplyPrice) then
		Net.fire(player, "Notify", string.format("Vorraete kosten %d $. Zu wenig Geld.", N.SupplyPrice))
		return
	end
	local f = Storage.addSupply("Food")
	local w = Storage.addSupply("Water")
	local where = if f == "cabinet" or w == "cabinet" then " Inventar voll, Rest liegt im Schrank." else ""
	Net.fireAll("Notify", string.format("%s hat Essen und Wasser gekauft (-%d $).%s", player.DisplayName, N.SupplyPrice, where))
end

local function isResting(p: Player): boolean
	local c = p.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	return seat ~= nil and seat:IsA("Seat") and not seat:IsA("VehicleSeat")
end

local function tick(dt: number)
	local m = dt / 60
	for _, p in Players:GetPlayers() do
		if not p:GetAttribute("Alive") then
			continue
		end
		local hunger = math.max(0, ((p:GetAttribute("Hunger") :: number?) or 100) - N.HungerPerMinute * m)
		local thirst = math.max(0, ((p:GetAttribute("Thirst") :: number?) or 100) - N.ThirstPerMinute * m)
		local energy = (p:GetAttribute("Energy") :: number?) or 100
		energy = if isResting(p)
			then math.min(100, energy + N.EnergyRestPerMinute * m)
			else math.max(0, energy - N.EnergyPerMinute * m)
		p:SetAttribute("Hunger", hunger)
		p:SetAttribute("Thirst", thirst)
		p:SetAttribute("Energy", energy)

		local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		if GameState.getRoundState() == "Playing" and (hunger <= 0 or thirst <= 0 or energy <= 0) then
			local why = if hunger <= 0 then "verhungert" elseif thirst <= 0 then "verdurstet" else "vor Erschoepfung zusammengebrochen"
			if hum then
				hum.Health = 0
			end
			GameState.requestGameOver(string.format("%s ist %s. Der Run ist vorbei.", p.DisplayName, why))
			return
		end
		if hum then
			-- Muede: langsamer laufen
			hum.WalkSpeed = if energy <= 0 then 10 else 16
		end
	end
end

function Needs.init()
	state = ReplicatedStorage:WaitForChild("GameState") :: Folder
	resetSupplies()
	World.watch("supplyPrompts", function(prompt: ProximityPrompt)
		local holder = prompt.Parent :: BasePart
		prompt.ObjectText = string.format("Tankstellen-Shop (%d $: Essen + Wasser)", N.SupplyPrice)
		prompt.Triggered:Connect(function(player)
			onBuy(player, holder)
		end)
	end)
	Net.on("UseSupply", 0.5, onUse)
	Players.PlayerAdded:Connect(resetPlayer)
	for _, p in Players:GetPlayers() do
		resetPlayer(p)
	end
	-- Neue Runde: Werte und Vorraete zuruecksetzen
	state:GetAttributeChangedSignal("RoundNumber"):Connect(function()
		resetSupplies()
		for _, p in Players:GetPlayers() do
			resetPlayer(p)
		end
	end)
end

function Needs.start()
	while true do
		local dt = task.wait(1)
		if GameState.getRoundState() == "Playing" then
			tick(dt)
		end
	end
end

return Needs
