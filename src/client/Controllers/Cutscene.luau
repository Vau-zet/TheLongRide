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

-- Seitenfenster vorne rechts (Beifahrerseite)
local function sideWindow(chassis: BasePart): BasePart?
	local best: BasePart? = nil
	local bestZ = math.huge
	for _, p in (chassis.Parent :: Instance):GetChildren() do
		if p:IsA("BasePart") and p.Name == "Window" then
			local rel = chassis.CFrame:PointToObjectSpace(p.Position)
			if rel.X > 0 and rel.Z < bestZ then
				best, bestZ = p, rel.Z
			end
		end
	end
	return best
end

-- Scheibe faehrt nur bei mir herunter und bleibt unten, solange jemand davor steht
local function lowerWindow(window: BasePart, person: Model)
	local glass = window:Clone()
	glass:ClearAllChildren()
	glass.Anchored = true
	glass.CanCollide = false
	glass.Massless = true
	glass.Transparency = 0.45
	glass.Parent = Workspace
	window.LocalTransparencyModifier = 1
	TweenService:Create(glass, TweenInfo.new(1.1, Enum.EasingStyle.Sine), { CFrame = window.CFrame - Vector3.new(0, window.Size.Y, 0), Transparency = 1 }):Play()
	task.spawn(function()
		repeat
			task.wait(0.5)
			local root = person:FindFirstChild("HumanoidRootPart") :: BasePart?
		until not person.Parent or not window.Parent or not root or (root.Position - window.Position).Magnitude > 6
		glass:Destroy()
		if window.Parent then
			window.LocalTransparencyModifier = 0
		end
	end)
end

-- Anfahren, halten, Fenster runter. Danach hat der Spieler wieder die Kontrolle.
function Cutscene.play(person: Model, chassis: BasePart)
	local root = person:FindFirstChild("HumanoidRootPart") :: BasePart?
	if active or not root then
		return
	end
	active = true
	Players.LocalPlayer:SetAttribute("InScene", root.Position)
	run += 1
	local mine = run
	task.delay(12, function()
		if run == mine then
			Cutscene.stop()
		end
	end)
	local cam = Workspace.CurrentCamera
	oldType, oldFov = cam.CameraType, cam.FieldOfView
	local head = root.Position + Vector3.new(0, 1.3, 0)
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
		fov = 60
		local waited = 0
		repeat
			waited += RunService.RenderStepped:Wait()
			shot = CFrame.lookAt(eye, chassis.Position:Lerp(head, 0.4))
		until not active or waited > 4 or (waited > 0.8 and chassis.AssemblyLinearVelocity.Magnitude < 1.5)
		local window = sideWindow(chassis)
		-- warten, bis die Person am Fenster steht
		local t = 0
		while active and window and t < 3 and (root.Position - window.Position).Magnitude > 6 do
			t += task.wait()
		end
		if active and window then
			local outward = chassis.CFrame.RightVector
			local view = CFrame.lookAt(window.Position - outward * 2.8 + Vector3.new(0, 0.3, 0), window.Position + outward)
			fov = 65
			shot = view
			lowerWindow(window, person)
			glide(view, view * CFrame.new(0, 0, -0.4), 1.5)
		end
		if run == mine then
			Cutscene.stop()
		end
	end)
end

return Cutscene
