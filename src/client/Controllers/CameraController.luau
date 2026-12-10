--!strict
-- Das Spiel laeuft immer in der Ego-Perspektive (Entscheidung des Teams,
-- ersetzt den frueheren Wechsel zwischen Ego und Third Person).

local Players = game:GetService("Players")

local CameraController = {}

local player = Players.LocalPlayer

local function apply()
	player.CameraMode = Enum.CameraMode.LockFirstPerson
	player.CameraMinZoomDistance = 0.5
	player.CameraMaxZoomDistance = 0.5
	player.DevCameraOcclusionMode = Enum.DevCameraOcclusionMode.Zoom
end

function CameraController.init()
	player.CharacterAdded:Connect(function()
		task.wait()
		apply()
	end)
	apply()
end

return CameraController
