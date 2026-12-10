--!strict
-- Einziger Server-Einstiegspunkt.
-- Zwei Phasen: erst init() fuer alle Systeme (synchron, ohne Schleifen),
-- danach start() (darf Schleifen und Wartezeiten enthalten).

local Systems = script:WaitForChild("Systems")

-- Feste Reihenfolge, damit der Start nachvollziehbar bleibt.
local ORDER = { "GameState", "World", "Atmosphere", "Vehicle", "Passengers", "Npcs", "Round" }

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
		task.spawn(entry.mod.start)
	end
end

print("[TheLongRide] Server gestartet")
