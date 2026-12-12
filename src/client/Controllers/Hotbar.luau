--!strict
-- Kleine Leiste unten in der Mitte: zeigt, was man dabei hat.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Dialog = require(script.Parent.Dialog)

local Hotbar = {}

local SLOTS = {
	{ key = "F", icon = "🍎", attr = "Food" },
	{ key = "G", icon = "💧", attr = "Water" },
	{ key = "", icon = "", attr = "SpareTires" },
	{ key = "", icon = "⛽", attr = "FuelCans" },
	{ key = "C", icon = "📷", attr = "" },
}

function Hotbar.start()
	local state = ReplicatedStorage:WaitForChild("GameState")
	local gui = Instance.new("ScreenGui")
	gui.Name = "Hotbar"
	gui.ResetOnSpawn = false

	local bar = Instance.new("Frame")
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Position = UDim2.new(0.5, 0, 1, -12)
	bar.Size = UDim2.fromOffset(#SLOTS * 72 - 8, 64)
	bar.BackgroundTransparency = 1
	bar.Parent = gui
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = bar

	local labels: { TextLabel } = {}
	for i, slot in SLOTS do
		local l = Instance.new("TextLabel")
		l.LayoutOrder = i
		l.Size = UDim2.fromOffset(64, 64)
		l.BackgroundColor3 = Color3.fromRGB(15, 14, 12)
		l.BackgroundTransparency = 0.3
		l.BorderSizePixel = 0
		l.Font = Enum.Font.SpecialElite
		l.TextSize = 30
		l.TextWrapped = true
		l.TextColor3 = Color3.fromRGB(225, 215, 190)
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 6)
		c.Parent = l
		l.Text = slot.icon
		l.Parent = bar

		-- Ersatzreifen: gezeichneter Ring
		if slot.icon == "" then
			local ring = Instance.new("Frame")
			ring.AnchorPoint = Vector2.new(0.5, 0.5)
			ring.Position = UDim2.fromScale(0.5, 0.5)
			ring.Size = UDim2.fromOffset(28, 28)
			ring.BackgroundColor3 = Color3.fromRGB(120, 122, 126)
			ring.Parent = l
			local round = Instance.new("UICorner")
			round.CornerRadius = UDim.new(1, 0)
			round.Parent = ring
			local tyre = Instance.new("UIStroke")
			tyre.Thickness = 6
			tyre.Color = Color3.fromRGB(45, 45, 48)
			tyre.Parent = ring
		end

		local function small(text: string, x: number, y: number): TextLabel
			local t = Instance.new("TextLabel")
			t.AnchorPoint = Vector2.new(x, y)
			t.Position = UDim2.new(x, if x == 0 then 5 else -5, y, if y == 0 then 3 else -3)
			t.Size = UDim2.fromOffset(30, 16)
			t.BackgroundTransparency = 1
			t.Font = Enum.Font.SpecialElite
			t.TextSize = 14
			t.TextColor3 = Color3.fromRGB(225, 215, 190)
			t.TextXAlignment = if x == 0 then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right
			t.Text = text
			t.Parent = l
			return t
		end
		small(slot.key, 0, 0)
		labels[i] = small("", 1, 1)
	end
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	RunService.Heartbeat:Connect(function()
		gui.Enabled = not Dialog.isOpen()
		for i, slot in SLOTS do
			if slot.attr ~= "" then
				-- Essen/Wasser/Reifen gelten fuer die ganze Gruppe
				labels[i].Text = tostring(state:GetAttribute(slot.attr) or 0)
			end
		end
	end)
end

return Hotbar
