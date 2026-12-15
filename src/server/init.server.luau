--!strict
-- Einziger Server-Einstiegspunkt.
-- Zwei Phasen: erst init() fuer alle Systeme (synchron, ohne Schleifen),
-- danach start() (darf Schleifen und Wartezeiten enthalten).

local Systems = script:WaitForChild("Systems")

-- Blender-Modelle aus Roblox nachladen (nur wenn hochgeladen, siehe ModelIds). Das
-- wartet kurz und muss vor World.init fertig sein, sonst baut die Welt Grauboxen.
local okLoader, loaderErr = pcall(function()
	require(script:WaitForChild("Builders"):WaitForChild("AssetLoader")).ensure()
end)
if not okLoader then
	warn("[TheLongRide] AssetLoader fehlgeschlagen: " .. tostring(loaderErr))
end

-- Feste Reihenfolge, damit der Start nachvollziehbar bleibt.
-- Wildlife (Rehe) ist deaktiviert (auf Wunsch entfernt); zum Reaktivieren "Wildlife" vor "Round" in ORDER eintragen.
local ORDER = { "GameState", "Storage", "World", "Atmosphere", "Vehicle", "Passengers", "Npcs", "Needs", "Siege", "Pursuers", "Round" }

local loaded: { { name: string, mod: any } } = {}
for _, name in ORDER do
	local moduleScript = Systems:FindFirstChild(name)
	assert(moduleScript and moduleScript:IsA("ModuleScript"), "System fehlt: " .. name)
	table.insert(loaded, { name = name, mod = require(moduleScript) :: any })
end

for _, entry in loaded do
	if typeof(entry.mod.init) == "function" then
		entry.mod.init()
	end
end

for _, entry in loaded do
	if typeof(entry.mod.start) == "function" then
		-- Endlosschleifen duerfen an einem einzelnen Fehler nicht sterben (sonst stehen z. B.
		-- Passagiere oder Verfolger fuer immer still): bei Fehler warnen und neu starten.
		task.spawn(function()
			for attempt = 1, 50 do
				local ok, err = pcall(entry.mod.start)
				if ok then
					return
				end
				warn(string.format("[TheLongRide] %s.start Fehler (Versuch %d): %s", entry.name, attempt, tostring(err)))
				task.wait(1)
			end
		end)
	end
end

print("[TheLongRide] Server gestartet")
