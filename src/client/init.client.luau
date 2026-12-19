--!strict
-- Einziger Client-Einstiegspunkt. Laedt alle Controller (Darstellung, Eingabe).
-- Spielregeln entscheidet nur der Server.
-- Jeder Controller laeuft geschuetzt: Ein Fehler in einem stoppt nicht alle anderen.

local Controllers = script:WaitForChild("Controllers")

local ORDER = { "Ui", "CameraController", "DriveController", "Region", "DoorCam", "Ambience", "Cockpit", "Weather", "Hud", "RouteBar", "NeedsHud", "Hotbar", "Dialog", "Voice", "Handbook", "Settings", "GameOver" }

local loaded: { { name: string, mod: any } } = {}
for _, name in ORDER do
	local m = Controllers:WaitForChild(name)
	local ok, mod = pcall(require, m)
	if ok then
		table.insert(loaded, { name = name, mod = mod })
	else
		warn(string.format("[Client] %s konnte nicht geladen werden: %s", name, tostring(mod)))
	end
end

for _, c in loaded do
	if typeof(c.mod.init) == "function" then
		local ok, err = pcall(c.mod.init)
		if not ok then
			warn(string.format("[Client] %s.init fehlgeschlagen: %s", c.name, tostring(err)))
		end
	end
end
for _, c in loaded do
	if typeof(c.mod.start) == "function" then
		-- Endlosschleifen (Region, GameOver ...) bei Fehler neu starten statt dauerhaft zu stoppen
		task.spawn(function()
			for attempt = 1, 50 do
				local ok, err = pcall(c.mod.start)
				if ok then
					return
				end
				warn(string.format("[Client] %s.start Fehler (Versuch %d): %s", c.name, attempt, tostring(err)))
				task.wait(1)
			end
		end)
	end
end
