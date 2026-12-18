--!strict
-- Anzeige: Geld, Benzin, Tempo, Strecke, lebende Mitreisende, Gebiet.
-- Fuer den Fahrer zusaetzlich Gang, Drehzahl und Tasten.
-- Liest nur Attribute, die der Server setzt (ReplicatedStorage.GameState).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local UserInputService = game:GetService("UserInputService")

local Remotes = require(ReplicatedStorage.Shared.Remotes)

local Config = require(ReplicatedStorage.Shared.Config)
local DriveController = require(script.Parent.DriveController)
local Region = require(script.Parent.Region)
local Ui = require(script.Parent.Ui)

local Hud = {}

local state: Folder
local fuelLabel: TextLabel
local fuelFill: Frame
local speedLabel: TextLabel
local distLabel: TextLabel
local aliveLabel: TextLabel
local regionLabel: TextLabel
local conscienceLabel: TextLabel
local root: Frame
local drivePanel: Frame
local gearLabel: TextLabel
local rpmFill: Frame
local hintLabel: TextLabel
local supplyLabel: TextLabel

local function num(name: string): number
	return (state:GetAttribute(name) :: number?) or 0
end

local function refresh()
	local fuel, maxFuel = num("Fuel"), math.max(num("FuelMax"), 1)
	local rangeKm = fuel / Config.Vehicle.FuelPerStud * 0.28 / 1000
	fuelLabel.Text = string.format("Benzin: %d / %d L (Reichweite ca. %.1f km)", math.floor(fuel + 0.5), maxFuel, rangeKm)
	fuelFill.Size = UDim2.fromScale(math.clamp(fuel / maxFuel, 0, 1), 1)
	fuelFill.BackgroundColor3 = if fuel / maxFuel < 0.2 then Color3.fromRGB(190, 50, 40) else Color3.fromRGB(200, 160, 60)
	-- 1 Stud ~ 0.28 m
	distLabel.Text = string.format("Strecke: %.1f km", num("Distance") * 0.28 / 1000)
	local alive, total = 0, 0
	for _, p in Players:GetPlayers() do
		total += 1
		if p:GetAttribute("Alive") then
			alive += 1
		end
	end
	aliveLabel.Text = string.format("Am Leben: %d / %d", alive, total)
	supplyLabel.Text = string.format("Essen %d (F)  Wasser %d (G)", num("Food"), num("Water"))
	distLabel.Text ..= string.format("   Motor %d %%", math.floor(num("Engine") + 0.5))
	local gap = state:GetAttribute("PursuerGap") :: number?
	if gap and gap >= 0 then
		distLabel.Text ..= string.format("   VERFOLGER %d m", math.floor(gap * 0.28))
	end
	aliveLabel.Text ..= string.format("   Reifen: %d platt, %d Ersatz", num("FlatTires"), num("SpareTires"))
	-- Gewissen: volle und leere Punkte, rot wenn knapp
	local c = math.floor(num("Conscience") + 0.5)
	local maxC = Config.Conscience.Max
	conscienceLabel.Text = "Gewissen: " .. string.rep("●", c) .. string.rep("○", math.max(maxC - c, 0))
	conscienceLabel.TextColor3 = if c <= 1 then Color3.fromRGB(220, 60, 50) elseif c <= 2 then Color3.fromRGB(230, 150, 60) else Color3.fromRGB(225, 220, 205)
	root.Visible = state:GetAttribute("RoundState") == "Playing"
end

function Hud.init()
	state = ReplicatedStorage:WaitForChild("GameState") :: Folder
	local gui = Ui.gui :: ScreenGui

	root = Ui.panel(gui, UDim2.new(0, 260, 0, 232), UDim2.new(0, 12, 0, 12))
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 4)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = root
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 8)
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 10)
	pad.Parent = root

	local rowSize = UDim2.new(1, 0, 0, 24)
	fuelLabel = Ui.label(root, "", rowSize, UDim2.new())
	fuelLabel.LayoutOrder = 2

	local bar = Instance.new("Frame")
	bar.Size = UDim2.new(1, 0, 0, 10)
	bar.BackgroundColor3 = Color3.fromRGB(40, 38, 35)
	bar.BorderSizePixel = 0
	bar.LayoutOrder = 3
	bar.Parent = root
	fuelFill = Instance.new("Frame")
	fuelFill.BorderSizePixel = 0
	fuelFill.Parent = bar

	speedLabel = Ui.label(root, "", rowSize, UDim2.new())
	speedLabel.LayoutOrder = 4
	distLabel = Ui.label(root, "", rowSize, UDim2.new())
	distLabel.LayoutOrder = 5
	aliveLabel = Ui.label(root, "", rowSize, UDim2.new())
	aliveLabel.LayoutOrder = 6
	regionLabel = Ui.label(root, "", rowSize, UDim2.new())
	regionLabel.LayoutOrder = 7
	supplyLabel = Ui.label(root, "", rowSize, UDim2.new())
	supplyLabel.LayoutOrder = 9
	conscienceLabel = Ui.label(root, "", rowSize, UDim2.new())
	conscienceLabel.LayoutOrder = 1

	Players.LocalPlayer.AttributeChanged:Connect(refresh)
	local useSupply = Remotes.get("UseSupply")
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.F or input.KeyCode == Enum.KeyCode.DPadLeft then
			useSupply:FireServer("food")
		elseif input.KeyCode == Enum.KeyCode.G or input.KeyCode == Enum.KeyCode.DPadRight then
			useSupply:FireServer("water")
		end
	end)

	-- Fahrer-Anzeige unten rechts: Gang, Drehzahl, Tasten
	drivePanel = Ui.panel(gui, UDim2.new(0, 320, 0, 112), UDim2.new(1, -332, 1, -124))
	drivePanel.Visible = false
	gearLabel = Ui.label(drivePanel, "", UDim2.new(1, -20, 0, 26), UDim2.new(0, 10, 0, 6))
	local rpmBar = Instance.new("Frame")
	rpmBar.Size = UDim2.new(1, -20, 0, 10)
	rpmBar.Position = UDim2.new(0, 10, 0, 36)
	rpmBar.BackgroundColor3 = Color3.fromRGB(40, 38, 35)
	rpmBar.BorderSizePixel = 0
	rpmBar.Parent = drivePanel
	rpmFill = Instance.new("Frame")
	rpmFill.BorderSizePixel = 0
	rpmFill.Parent = rpmBar
	hintLabel = Ui.label(drivePanel, "W/S Gas/Bremse  A/D Lenken  Q Handbremse  L Licht\nM Automatik/Manuell  Shift/Strg Gang +/-\nV Kamera  C Türkamera  Leertaste Aussteigen", UDim2.new(1, -20, 0, 56), UDim2.new(0, 10, 0, 50))
	hintLabel.TextScaled = false
	hintLabel.TextSize = 14
	hintLabel.TextWrapped = true
	local KEY_HINT = hintLabel.Text
	local PAD_HINT = "RT Gas  LT Bremse  Stick Lenken  X Handbremse  Y Licht\nSteuerkreuz hoch Getriebe  RB/LB Gang +/-\nR3 Kamera  Steuerkreuz runter Türkamera  A Aussteigen"
	local function updateHint()
		hintLabel.Text = if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then PAD_HINT else KEY_HINT
	end
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(updateHint)
	updateHint()
	-- Tastenhilfe gehört zu den Tipps (Auswahl beim Start, siehe Ui)
	local function updateTips()
		hintLabel.Visible = Players.LocalPlayer:GetAttribute("Tips") ~= false
	end
	Players.LocalPlayer:GetAttributeChangedSignal("Tips"):Connect(updateTips)
	updateTips()

	state.AttributeChanged:Connect(refresh)
	Players.PlayerAdded:Connect(function(p)
		p:GetAttributeChangedSignal("Alive"):Connect(refresh)
		refresh()
	end)
	Players.PlayerRemoving:Connect(function()
		task.defer(refresh)
	end)
	for _, p in Players:GetPlayers() do
		p:GetAttributeChangedSignal("Alive"):Connect(refresh)
	end
	refresh()
end

function Hud.start()
	-- Tacho: aus der Geschwindigkeit des Fahrgestells (rein optisch)
	RunService.RenderStepped:Connect(function()
		local rv = Workspace:FindFirstChild("RV")
		local chassis = rv and rv:FindFirstChild("Chassis") :: BasePart?
		if chassis then
			local studsPerSec = chassis.AssemblyLinearVelocity:Dot(chassis.CFrame.LookVector)
			speedLabel.Text = string.format("Tempo: %d km/h", math.floor(math.abs(studsPerSec) * 0.28 * 3.6 + 0.5))
		else
			speedLabel.Text = "Tempo: -"
		end
		local r = Region.current()
		regionLabel.Text = if r then "Gebiet: " .. r.name else ""

		local d = DriveController.getState()
		drivePanel.Visible = d.active and root.Visible
		if d.active then
			local gear = if d.gear < 0 then "R" else tostring(d.gear)
			local extra = ""
			if d.handbrake then
				extra ..= "  HANDBREMSE"
			end
			if not d.engineOn then
				extra ..= "  MOTOR AUS"
			end
			local rv = Workspace:FindFirstChild("RV")
			if rv and rv:GetAttribute("Headlights") == false then
				extra ..= "  Licht aus"
			end
			local mode = if d.manual then "M" else "A"
			gearLabel.Text = string.format("[%s] Gang %s   %d U/min%s", mode, gear, math.floor(d.rpm / 50 + 0.5) * 50, extra)
			local ratio = math.clamp(d.rpm / Config.Vehicle.Engine.RedlineRPM, 0, 1)
			rpmFill.Size = UDim2.fromScale(ratio, 1)
			rpmFill.BackgroundColor3 = if ratio > 0.88 then Color3.fromRGB(200, 60, 40) else Color3.fromRGB(200, 160, 60)
		end
	end)
end

return Hud
