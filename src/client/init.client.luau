--!strict
-- Einziger Client-Einstiegspunkt. Laedt alle Controller (Darstellung, Eingabe).
-- Spielregeln entscheidet nur der Server.

local Controllers = script:WaitForChild("Controllers")

local ORDER = { "Ui", "CameraController", "DriveController", "Region", "DoorCam", "Hud", "Dialog", "GameOver" }

local loaded = {}
for _, name in ORDER do
	local m = Controllers:WaitForChild(name)
	table.insert(loaded, require(m) :: any)
end

for _, c in loaded do
	if typeof(c.init) == "function" then
		c.init()
	end
end
for _, c in loaded do
	if typeof(c.start) == "function" then
		task.spawn(c.start)
	end
end
