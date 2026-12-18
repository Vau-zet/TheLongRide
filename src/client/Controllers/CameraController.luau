--!strict
-- Kamera: Ego-Perspektive, mit V (Gamepad R3) zu Fuss Schulterkamera.
-- Nur am Steuer kann man mit V (Gamepad: R3) auf eine Verfolger-Kamera
-- hinter dem Wohnmobil umschalten und wieder zurueck. Mit gedrueckter
-- rechter Maustaste kann man sich in der Verfolger-Kamera umsehen.
--
-- Die Verfolger-Kamera ist eine eigene Kamera (Scriptable), damit die
-- Waende des Wohnmobils sie nicht in den Innenraum ziehen.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local CameraController = {}

local player = Players.LocalPlayer

local CHASE_DISTANCE = 40
local CHASE_HEIGHT = 14
local LOOK_HEIGHT = 5

local driving = false
local thirdPerson = false
local chassis: BasePart? = nil
local camPos: Vector3? = nil
local yaw = 0 -- Umsehen (rechte Maustaste), kehrt langsam zurueck
local pitch = 0
local orbiting = false

local function applyFirstPerson()
	local cam = Workspace.CurrentCamera
	if cam then
		cam.CameraType = Enum.CameraType.Custom
	end
	player.CameraMode = Enum.CameraMode.LockFirstPerson
	player.CameraMinZoomDistance = 0.5
	player.CameraMaxZoomDistance = 0.5
end

local function applyThirdPerson()
	player.CameraMode = Enum.CameraMode.Classic
	player.CameraMaxZoomDistance = 60
	local cam = Workspace.CurrentCamera
	if cam then
		cam.CameraType = Enum.CameraType.Scriptable
	end
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	camPos = nil
	yaw, pitch = 0, 0
end

local footThird = false -- zu Fuss: Schulterkamera statt Ego

local function applyFootThird()
	local cam = Workspace.CurrentCamera
	if cam then
		cam.CameraType = Enum.CameraType.Custom
	end
	player.CameraMode = Enum.CameraMode.Classic
	player.CameraMinZoomDistance = 6
	player.CameraMaxZoomDistance = 18
end

local function setThirdPerson(on: boolean)
	thirdPerson = on and driving
	if thirdPerson then
		applyThirdPerson()
	elseif footThird and not driving then
		applyFootThird()
	else
		applyFirstPerson()
	end
end

function CameraController.isThirdPerson(): boolean
	return thirdPerson
end

local function onToggle(_: string, inputState: Enum.UserInputState): Enum.ContextActionResult
	if inputState == Enum.UserInputState.Begin then
		if driving then
			setThirdPerson(not thirdPerson)
		else
			footThird = not footThird
			setThirdPerson(false)
		end
	end
	return Enum.ContextActionResult.Sink
end

local function setDriving(seat: BasePart?)
	local isDriver = seat ~= nil and seat:IsA("VehicleSeat") and seat.Name == "DriverSeat"
	if isDriver and seat then
		local ch = seat.Parent and seat.Parent:FindFirstChild("Chassis")
		chassis = if ch and ch:IsA("BasePart") then ch else nil
		if not driving then
			driving = true
			setThirdPerson(false)
		end
	else
		driving = false
		chassis = nil
		setThirdPerson(false)
	end
end

local function updateChase(dt: number)
	if not thirdPerson then
		return
	end
	local cam = Workspace.CurrentCamera
	local ch = chassis
	if not cam or not ch or not ch.Parent then
		setThirdPerson(false)
		return
	end
	-- Umsehen mit rechter Maustaste, sonst langsam zurueck hinter das Fahrzeug
	local stick = Vector2.zero
	for _, input in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
		if input.KeyCode == Enum.KeyCode.Thumbstick2 then
			stick = Vector2.new(input.Position.X, input.Position.Y)
		end
	end
	if stick.Magnitude < 0.2 then
		stick = Vector2.zero
	end
	if orbiting then
		local delta = UserInputService:GetMouseDelta()
		yaw -= delta.X * 0.005
		pitch = math.clamp(pitch - delta.Y * 0.004, -0.35, 0.6)
	elseif stick ~= Vector2.zero then
		-- Umsehen mit dem rechten Stick
		yaw -= stick.X * 2.5 * dt
		pitch = math.clamp(pitch + stick.Y * 1.5 * dt, -0.35, 0.6)
	else
		local k = 1 - math.exp(-dt * 1.5)
		yaw -= yaw * k
		pitch -= pitch * k
	end

	local cf = ch.CFrame
	-- nur die Fahrtrichtung in der Ebene, damit Wanken die Kamera nicht schuettelt
	local look = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
	if look.Magnitude < 0.1 then
		look = Vector3.new(0, 0, -1)
	end
	look = look.Unit
	local back = CFrame.fromAxisAngle(Vector3.yAxis, yaw):VectorToWorldSpace(-look)
	local target = cf.Position + Vector3.new(0, LOOK_HEIGHT, 0)
	local desired = target + back * CHASE_DISTANCE * math.cos(pitch)
		+ Vector3.new(0, CHASE_HEIGHT + CHASE_DISTANCE * math.sin(pitch), 0)

	-- nicht unter den Boden
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { ch.Parent :: Instance, player.Character :: Instance }
	local hit = Workspace:Raycast(desired + Vector3.new(0, 20, 0), Vector3.new(0, -40, 0), params)
	if hit and desired.Y < hit.Position.Y + 2 then
		desired = Vector3.new(desired.X, hit.Position.Y + 2, desired.Z)
	end

	local current = camPos or desired
	current = current:Lerp(desired, 1 - math.exp(-dt * 6))
	camPos = current
	cam.CFrame = CFrame.lookAt(current, target)
end

function CameraController.init()
	player.CharacterAdded:Connect(function(char)
		setDriving(nil)
		task.wait()
		setThirdPerson(false)
		local hum = char:WaitForChild("Humanoid", 10)
		if hum and hum:IsA("Humanoid") then
			hum:GetPropertyChangedSignal("SeatPart"):Connect(function()
				setDriving(hum.SeatPart)
			end)
			hum.Died:Connect(function()
				setDriving(nil)
			end)
		end
	end)
	applyFirstPerson()
	ContextActionService:BindAction("RVCamera", onToggle, false, Enum.KeyCode.V, Enum.KeyCode.ButtonR3)

	UserInputService.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton2 and thirdPerson then
			orbiting = true
			UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton2 then
			orbiting = false
			if thirdPerson then
				UserInputService.MouseBehavior = Enum.MouseBehavior.Default
			end
		end
	end)
end

function CameraController.start()
	RunService:BindToRenderStep("RVChaseCamera", Enum.RenderPriority.Camera.Value + 1, updateChase)
end

return CameraController
