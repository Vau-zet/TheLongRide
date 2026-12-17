--!strict
-- Gemeinsame UI-Basis: ein ScreenGui, einfache Bausteine und Meldungen.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Remotes = require(ReplicatedStorage.Shared.Remotes)

local Ui = {}

Ui.FONT = Enum.Font.SpecialElite
Ui.TEXT = Color3.fromRGB(225, 215, 195)
Ui.BG = Color3.fromRGB(15, 14, 13)

Ui.gui = nil :: ScreenGui?
local toastList: Frame

function Ui.label(parent: Instance, text: string, size: UDim2, pos: UDim2): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = Ui.FONT
	l.TextColor3 = Ui.TEXT
	l.TextScaled = true
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.Text = text
	l.Size = size
	l.Position = pos
	l.Parent = parent
	return l
end

function Ui.button(parent: Instance, text: string, size: UDim2, pos: UDim2): TextButton
	local b = Instance.new("TextButton")
	b.BackgroundColor3 = Color3.fromRGB(60, 35, 30)
	b.BorderSizePixel = 0
	b.Font = Ui.FONT
	b.TextColor3 = Ui.TEXT
	b.TextScaled = true
	b.Text = text
	b.Size = size
	b.Position = pos
	b.AutoButtonColor = true
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = b
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 6)
	pad.PaddingBottom = UDim.new(0, 6)
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 8)
	pad.Parent = b
	b.Parent = parent
	return b
end

function Ui.panel(parent: Instance, size: UDim2, pos: UDim2): Frame
	local f = Instance.new("Frame")
	f.BackgroundColor3 = Ui.BG
	f.BackgroundTransparency = 0.25
	f.BorderSizePixel = 0
	f.Size = size
	f.Position = pos
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = f
	f.Parent = parent
	return f
end

-- Kurze Meldung oben in der Mitte, verschwindet nach ein paar Sekunden.
function Ui.toast(text: string)
	local l = Instance.new("TextLabel")
	l.BackgroundColor3 = Ui.BG
	l.BackgroundTransparency = 0.3
	l.BorderSizePixel = 0
	l.Font = Ui.FONT
	l.TextColor3 = Ui.TEXT
	l.TextSize = 20
	l.TextWrapped = true
	l.AutomaticSize = Enum.AutomaticSize.Y
	l.Size = UDim2.new(1, 0, 0, 30)
	l.Text = text
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 6)
	pad.PaddingBottom = UDim.new(0, 6)
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 10)
	pad.Parent = l
	l.Parent = toastList
	task.delay(6, function()
		local tween = TweenService:Create(l, TweenInfo.new(1), { TextTransparency = 1, BackgroundTransparency = 1 })
		tween:Play()
		tween.Completed:Wait()
		l:Destroy()
	end)
end

function Ui.init()
	local gui = Instance.new("ScreenGui")
	gui.Name = "TheLongRideUI"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	Ui.gui = gui

	toastList = Instance.new("Frame")
	toastList.Name = "Toasts"
	toastList.BackgroundTransparency = 1
	toastList.Size = UDim2.new(0.45, 0, 0.4, 0)
	toastList.Position = UDim2.new(0.275, 0, 0.02, 0)
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = toastList
	toastList.Parent = gui

	Remotes.get("Notify").OnClientEvent:Connect(function(text: unknown)
		if typeof(text) == "string" then
			-- Tipps ("Tipp: ...") nur, wenn der Spieler sie am Anfang eingeschaltet hat
			if string.sub(text, 1, 5) == "Tipp:" and not Ui.tipsOn() then
				return
			end
			Ui.toast(text)
		end
	end)

	-- Beim Start fragen: Tipps an oder aus? (Attribut "Tips" am eigenen Spieler)
	local player = Players.LocalPlayer
	player:SetAttribute("Tips", true)
	local ask = Ui.panel(gui, UDim2.new(0, 420, 0, 150), UDim2.new(0.5, -210, 0.35, 0))
	ask.ZIndex = 20
	local q = Ui.label(ask, "Tipps oben einblenden?\n(z. B. „Vergleiche mit der Kamera (C), dann T“)", UDim2.new(1, -20, 0, 60), UDim2.new(0, 10, 0, 10))
	q.TextXAlignment = Enum.TextXAlignment.Center
	q.TextWrapped = true
	q.ZIndex = 21
	local on = Ui.button(ask, "Tipps an", UDim2.new(0.45, 0, 0, 44), UDim2.new(0.03, 0, 1, -54))
	local off = Ui.button(ask, "Tipps aus", UDim2.new(0.45, 0, 0, 44), UDim2.new(0.52, 0, 1, -54))
	on.ZIndex, off.ZIndex = 21, 21
	on.Modal = true
	on.BackgroundColor3 = Color3.fromRGB(45, 70, 45)
	local function choose(v: boolean)
		player:SetAttribute("Tips", v)
		ask:Destroy()
	end
	on.Activated:Connect(function()
		choose(true)
	end)
	off.Activated:Connect(function()
		choose(false)
	end)
end

function Ui.tipsOn(): boolean
	return Players.LocalPlayer:GetAttribute("Tips") ~= false
end

return Ui
