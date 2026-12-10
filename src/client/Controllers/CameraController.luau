--!strict
-- Wechsel zwischen Ego- und Third-Person-Perspektive (Taste V oder Button).
-- Third Person nutzt einen kurzen Zoom, damit die Kamera im Wohnmobil nicht
-- durch Waende schneidet. Roblox zieht die Kamera bei Hindernissen
-- automatisch nach vorne (DevCameraOcclusionMode = Zoom).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Ui = require(script.Parent.Ui)

local CameraController = {}

local player = Players.LocalPlayer
local firstPerson = false
local toggleButton: TextButton

local function apply()
	player.DevCameraOcclusionMode = Enum.DevCameraOcclusionMode.Zoom
	if firstPerson then
		player.CameraMode = Enum.CameraMode.LockFirstPerson
	else
		player.CameraMode = Enum.CameraMode.Classic
		player.CameraMaxZoomDistance = Config.Camera.ThirdPersonMaxZoom
		-- Mindestabstand kurz anheben, damit die Kamera aus dem Kopf herauszoomt
		player.CameraMinZoomDistance = Config.Camera.ThirdPersonMinZoom
		task.delay(0.1, function()
			if not firstPerson then
				player.CameraMinZoomDistance = 0.5
			end
		end)
	end
	if toggleButton then
		toggleButton.Text = if firstPerson then "Ansicht: Ego [V]" else "Ansicht: 3rd [V]"
	end
end

function CameraController.toggle()
	firstPerson = not firstPerson
	apply()
end

function CameraController.init()
	local gui = Ui.gui :: ScreenGui
	toggleButton = Ui.button(gui, "", UDim2.new(0, 170, 0, 36), UDim2.new(1, -180, 1, -46))
	toggleButton.Activated:Connect(CameraController.toggle)

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.KeyCode == Config.Camera.ToggleKey then
			CameraController.toggle()
		end
	end)

	player.CharacterAdded:Connect(function()
		task.wait()
		apply()
	end)
	apply()
end

return CameraController
