--!strict
-- Leute an festen Orten (Tankwarte, Mechaniker, ...) und die Telefonzelle.
-- Die Orte legt World fest (World.npcSpots, World.phonePrompts). Jede Runde
-- werden die Figuren neu erzeugt. Auch sie haben ein Kamera-Doppel: Der alte
-- Tankwart sieht unheimlich aus, ist auf der Kamera aber ein normaler Mensch.
-- Der Mechaniker in der verlassenen Werkstatt hat dort keinen Kopf.

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Characters = require(script.Parent.Parent.Builders.Characters)
local NpcAnimate = require(script.Parent.Parent.Builders.NpcAnimate)
local Net = require(script.Parent.Parent.Net)
local GameState = require(script.Parent.GameState)
local World = require(script.Parent.World)

local Npcs = {}

type Active = { spot: World.NpcSpot, model: Model, root: BasePart }

local folder: Folder
local active: { Active } = {}
local rng = Random.new()

local PHONE_LINES = {
	"*Rauschen. Dann eine Kinderstimme: \"Ihr seid zu viert, oder?\"*",
	"*Jemand atmet. Dann: \"Dreht euch nicht um.\" Aufgelegt.*",
	"*Eine Ansage vom Band: \"Die Nordstrasse ist gesperrt. Die Nordstrasse ist gesperrt.\"*",
	"*Eure eigene Stimme sagt: \"Hallo? Hallo?\"*",
	"*Nur das Freizeichen. Das Kabel des Hoerers ist durchgeschnitten.*",
}

local function despawn(a: Active)
	Characters.removeDouble(a.model)
	if a.model.Parent then
		a.model:Destroy()
	end
end

local function spawnNpc(spot: World.NpcSpot)
	local model = Characters.build(spot.name, rng, {
		pale = if spot.pale then 1 else 0,
		hats = spot.hats,
	})
	model.Name = "Npc_" .. spot.role
	Characters.attachDouble(model, spot.tell :: any, rng)
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	root.Anchored = true
	model:PivotTo(spot.cf)

	local talk = Instance.new("ProximityPrompt")
	talk.ActionText = "Ansprechen"
	talk.ObjectText = spot.name
	talk.MaxActivationDistance = 12
	talk.RequiresLineOfSight = false
	talk.Parent = root
	talk.Triggered:Connect(function(player)
		local line = spot.lines[rng:NextInteger(1, #spot.lines)]
		Net.fire(player, "Notify", spot.name .. ': "' .. line .. '"')
	end)

	model.Parent = folder
	NpcAnimate.attach(model, "Normal")
	table.insert(active, { spot = spot, model = model, root = root })
end

function Npcs.respawn()
	for _, a in active do
		despawn(a)
	end
	table.clear(active)
	for _, spot in World.npcSpots do
		spawnNpc(spot)
	end
end

local function onPhone(player: Player)
	Net.fire(player, "Notify", PHONE_LINES[rng:NextInteger(1, #PHONE_LINES)])
end

function Npcs.init()
	folder = Instance.new("Folder")
	folder.Name = "Npcs"
	folder.Parent = Workspace
	World.watch("phonePrompts", function(prompt: ProximityPrompt)
		prompt.Triggered:Connect(onPhone)
	end)
	-- Haltepunkte in neuen Chunks: sofort besetzen; beim Abbau wieder weg
	World.watch("npcSpots", function(spot)
		if GameState.getRoundState() == "Playing" then
			spawnNpc(spot)
		end
	end, function(spot)
		for i = #active, 1, -1 do
			if active[i].spot == spot then
				despawn(active[i])
				table.remove(active, i)
			end
		end
	end)
end

function Npcs.start()
	-- Wer verschwinden soll, ist weg, sobald jemand nah herankommt
	while true do
		task.wait(0.5)
		for i = #active, 1, -1 do
			local a = active[i]
			if not a.spot.vanish then
				continue
			end
			for _, p in Players:GetPlayers() do
				local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if r and (r.Position - a.root.Position).Magnitude < 10 then
					Net.fire(p, "Notify", "*Da ist niemand. Da war nie jemand.*")
					despawn(a)
					table.remove(active, i)
					break
				end
			end
		end
	end
end

return Npcs
