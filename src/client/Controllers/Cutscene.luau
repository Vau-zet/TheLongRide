--!strict
-- Kurze Halt-Szene an der Bushaltestelle. Laeuft in der echten Spielwelt (nur die
-- Kamera faehrt), passt deshalb immer zur Gegend und Tageszeit.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Cutscene = {}

local active = false
local run = 0
local shot: CFrame? = nil
local fov = 70
local oldType: Enum.CameraType, oldFov: number
local parts: { Instance } = {}

local function piece(size: Vector3, cf: CFrame, color: Color3, transparency: number): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Transparency = transparency
	p.Material = Enum.Material.SmoothPlastic
	p.Parent = Workspace
	table.insert(parts, p)
	return p
end

local function glide(from: CFrame, to: CFrame, seconds: number)
	local t = 0
	while active and t < seconds do
		t += RunService.RenderStepped:Wait()
		shot = from:Lerp(to, TweenService:GetValue(math.min(t / seconds, 1), Enum.EasingStyle.Sine, Enum.EasingDirection.InOut))
	end
end

function Cutscene.stop()
	if not active then
		return
	end
	active = false
	Players.LocalPlayer:SetAttribute("InScene", nil)
	RunService:UnbindFromRenderStep("StopScene")
	for _, p in parts do
		p:Destroy()
	end
	table.clear(parts)
	local cam = Workspace.CurrentCamera
	cam.CameraType = oldType
	cam.FieldOfView = oldFov
end

-- onDialog wird gerufen, sobald das Fenster unten ist
function Cutscene.play(person: Model, chassis: BasePart, onDialog: () -> ())
	local root = person:FindFirstChild("HumanoidRootPart") :: BasePart?
	if active or not root then
		onDialog()
		return
	end
	active = true
	Players.LocalPlayer:SetAttribute("InScene", root.Position)
	run += 1
	local mine = run
	task.delay(20, function()
		if run == mine then
			Cutscene.stop()
		end
	end)
	local cam = Workspace.CurrentCamera
	oldType, oldFov = cam.CameraType, cam.FieldOfView
	local head = root.Position + Vector3.new(0, 1.3, 0)
	-- Richtung von der Strasse zur wartenden Person (quer zur Fahrtrichtung)
	local travel = (chassis.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit
	local d = (root.Position - chassis.Position) * Vector3.new(1, 0, 1)
	d -= travel * d:Dot(travel)
	local dir = if d.Magnitude > 0.1 then d.Unit else travel:Cross(Vector3.yAxis)
	local eye = head + travel * 11 + dir * 2 + Vector3.new(0, 2, 0)
	shot = CFrame.lookAt(eye, chassis.Position:Lerp(head, 0.4))
	RunService:BindToRenderStep("StopScene", Enum.RenderPriority.Camera.Value + 10, function()
		cam.CameraType = Enum.CameraType.Scriptable
		cam.FieldOfView = fov
		cam.CFrame = shot :: CFrame
	end)

	task.spawn(function()
		-- 1) Der Wagen rollt heran und haelt neben der wartenden Person
		fov = 60
		local waited = 0
		repeat
			waited += RunService.RenderStepped:Wait()
			shot = CFrame.lookAt(eye, chassis.Position:Lerp(head, 0.4))
		until not active or waited > 8 or (waited > 1 and chassis.AssemblyLinearVelocity.Magnitude < 1.5)
		task.wait(0.5)
		if not active then
			return
		end
		-- 2) Blick durchs Seitenfenster, Scheibe faehrt runter
		local view = CFrame.lookAt(head - dir * 9 + Vector3.new(0, 0.3, 0), head)
		shot = view
		fov = 55
		local frameColor = Color3.fromRGB(45, 36, 30)
		piece(Vector3.new(8, 1.6, 0.2), view * CFrame.new(0, -1.75, -2.4), frameColor, 0)
		piece(Vector3.new(8, 1.2, 0.2), view * CFrame.new(0, 1.75, -2.4), frameColor, 0)
		piece(Vector3.new(1.2, 5, 0.2), view * CFrame.new(-2.7, 0, -2.4), frameColor, 0)
		piece(Vector3.new(1.2, 5, 0.2), view * CFrame.new(2.7, 0, -2.4), frameColor, 0)
		local glass = piece(Vector3.new(4.4, 2.3, 0.05), view * CFrame.new(0, 0, -2.45), Color3.fromRGB(170, 200, 215), 0.55)
		task.wait(0.5)
		if not active then
			return
		end
		TweenService:Create(glass, TweenInfo.new(1.2, Enum.EasingStyle.Sine), { CFrame = view * CFrame.new(0, -2.4, -2.45) }):Play()
		glide(view, view * CFrame.new(0, 0, -0.5), 1.4)
		if active then
			onDialog()
		end
	end)
end

return Cutscene
