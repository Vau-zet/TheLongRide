--!strict
-- Kleine Leiste unten in der Mitte: zeigt, was man dabei hat.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Hotbar = {}

local SLOTS = {
	{ key = "F", name = "Essen", attr = "Food" },
	{ key = "G", name = "Wasser", attr = "Water" },
	{ key = "", name = "Ersatzreifen", attr = "SpareTires" },
	{ key = "C", name = "Kamera", attr = "" },
}

function Hotbar.start()
	local state = ReplicatedStorage:WaitForChild("GameState")
	local gui = Instance.new("ScreenGui")
	gui.Name = "Hotbar"
	gui.ResetOnSpawn = false

	local bar = Instance.new("Frame")
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Position = UDim2.new(0.5, 0, 1, -12)
	bar.Size = UDim2.fromOffset(#SLOTS * 92 - 8, 60)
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
		l.Size = UDim2.fromOffset(84, 60)
		l.BackgroundColor3 = Color3.fromRGB(15, 14, 12)
		l.BackgroundTransparency = 0.3
		l.BorderSizePixel = 0
		l.Font = Enum.Font.SpecialElite
		l.TextSize = 15
		l.TextWrapped = true
		l.TextColor3 = Color3.fromRGB(225, 215, 190)
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 6)
		c.Parent = l
		l.Parent = bar
		labels[i] = l
	end
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	RunService.Heartbeat:Connect(function()
		for i, slot in SLOTS do
			local count = ""
			if slot.attr ~= "" then
				count = " x" .. tostring(state:GetAttribute(slot.attr) or 0)
			end
			local key = if slot.key ~= "" then "[" .. slot.key .. "]" else ""
			labels[i].Text = string.format("%s\n%s%s", key, slot.name, count)
		end
	end)
end

return Hotbar
