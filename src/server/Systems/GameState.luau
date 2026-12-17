--!strict
-- Gemeinsamer Zustand der Reisegruppe (Geld, Benzin, Strecke, Rundenstatus).
-- Nur der Server schreibt. Clients lesen die Attribute am Ordner
-- ReplicatedStorage.GameState (Attribute werden automatisch repliziert).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

export type RoundState = "Waiting" | "Playing" | "GameOver"

local GameState = {}

local folder: Folder

-- Andere Systeme (Verfolger, Passagiere) beenden die Runde ueber dieses Signal;
-- Round hoert zu (kein gegenseitiges require).
local gameOverEvent = Instance.new("BindableEvent")
GameState.GameOverRequested = gameOverEvent.Event

function GameState.requestGameOver(reason: string)
	gameOverEvent:Fire(reason)
end

function GameState.init()
	folder = Instance.new("Folder")
	folder.Name = "GameState"
	folder.Parent = ReplicatedStorage
	folder:SetAttribute("RoundState", "Waiting")
	folder:SetAttribute("RoundNumber", 0)
	GameState.resetForNewRound()
end

function GameState.resetForNewRound()
	folder:SetAttribute("Money", Config.StartMoney)
	folder:SetAttribute("Fuel", Config.StartFuel)
	folder:SetAttribute("FuelMax", Config.FuelMax)
	folder:SetAttribute("Distance", 0)
	folder:SetAttribute("Engine", 100)
	folder:SetAttribute("FlatTires", 0)
	folder:SetAttribute("SpareTires", Config.Tires.StartSpares)
	folder:SetAttribute("Conscience", Config.Conscience.Max)
end

function GameState.getRoundState(): RoundState
	return folder:GetAttribute("RoundState") :: RoundState
end

function GameState.setRoundState(state: RoundState)
	folder:SetAttribute("RoundState", state)
	if state == "Playing" then
		folder:SetAttribute("RoundNumber", (folder:GetAttribute("RoundNumber") :: number) + 1)
	end
end

-- Geld --------------------------------------------------------------------

function GameState.getMoney(): number
	return folder:GetAttribute("Money") :: number
end

function GameState.addMoney(amount: number)
	assert(amount >= 0, "addMoney erwartet einen positiven Betrag")
	folder:SetAttribute("Money", GameState.getMoney() + math.floor(amount))
end

-- Zieht Geld ab, wenn genug da ist. Gibt true zurueck bei Erfolg.
function GameState.trySpend(amount: number): boolean
	amount = math.floor(amount)
	local money = GameState.getMoney()
	if amount < 0 or money < amount then
		return false
	end
	folder:SetAttribute("Money", money - amount)
	return true
end

-- Nimmt bis zu `amount` weg (z. B. Diebstahl). Gibt den echten Betrag zurueck.
function GameState.takeMoney(amount: number): number
	local money = GameState.getMoney()
	local taken = math.clamp(math.floor(amount), 0, money)
	folder:SetAttribute("Money", money - taken)
	return taken
end

-- Benzin --------------------------------------------------------------------

function GameState.getFuel(): number
	return folder:GetAttribute("Fuel") :: number
end

function GameState.setFuel(value: number)
	folder:SetAttribute("Fuel", math.clamp(value, 0, Config.FuelMax))
end

-- Strecke --------------------------------------------------------------------

function GameState.getDistance(): number
	return folder:GetAttribute("Distance") :: number
end

function GameState.addDistance(studs: number)
	folder:SetAttribute("Distance", GameState.getDistance() + studs)
end

-- Motor ---------------------------------------------------------------------

function GameState.getEngine(): number
	return (folder:GetAttribute("Engine") :: number?) or 100
end

function GameState.setEngine(value: number)
	folder:SetAttribute("Engine", math.clamp(value, 0, 100))
end

-- Reifen --------------------------------------------------------------------

function GameState.getFlatTires(): number
	return (folder:GetAttribute("FlatTires") :: number?) or 0
end

function GameState.setFlatTires(n: number)
	folder:SetAttribute("FlatTires", math.clamp(n, 0, 4))
end

function GameState.getSpareTires(): number
	return (folder:GetAttribute("SpareTires") :: number?) or 0
end

function GameState.setSpareTires(n: number)
	folder:SetAttribute("SpareTires", math.max(0, n))
end

function GameState.getConscience(): number
	return (folder:GetAttribute("Conscience") :: number?) or Config.Conscience.Max
end

function GameState.setConscience(n: number)
	folder:SetAttribute("Conscience", math.clamp(n, 0, Config.Conscience.Max))
end

return GameState
