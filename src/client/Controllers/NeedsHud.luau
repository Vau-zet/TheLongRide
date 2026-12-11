--!strict
-- Kompakte Lebens-Anzeige unten links: Leben, Hunger, Durst und Geld.
-- Alles aus UI-Formen gebaut (laeuft ohne Bilder). Animiert: weiche Balken,
-- Schadens-Schleppbalken, Puls bei niedrigen Werten, Geld zaehlt hoch,
-- "+10 $"-Popups. Liest nur Attribute (Spieler, GameState) und den Humanoid.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Ui = require(script.Parent.Ui)

local NeedsHud = {}

local LOW = 25

type Stat = {
	key: string,
	fill: Frame,
	ghost: Frame,
	value: TextLabel,
	icon: Frame,
	scale: UIScale,
	stroke: UIStroke,
	color: Color3,
	shown: number,
	trail: number,
	last: number,
	flash: number,
}

local state: Folder
local root: Frame
local stats: { Stat } = {}
local moneyLabel: TextLabel
local coin: Frame
local coinScale: UIScale
local popupHolder: Frame
local moneyShown = 0
local moneyTarget = 0
local moneyInit = false
local t = 0

local function corner(parent: Instance, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = parent
end

local function shape(parent: Instance, color: Color3, size: Vector2, center: Vector2, round: boolean, rot: number?): Frame
	local f = Instance.new("Frame")
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Size = UDim2.fromOffset(size.X, size.Y)
	f.Position = UDim2.fromOffset(center.X, center.Y)
	f.Rotation = rot or 0
	if round then
		corner(f, math.max(size.X, size.Y))
	else
		corner(f, 2)
	end
	f.Parent = parent
	return f
end

-- Symbole (30x30 Pixel) -------------------------------------------------------
local function iconHeart(p: Frame)
	local c = Color3.fromRGB(200, 55, 55)
	shape(p, c, Vector2.new(15, 15), Vector2.new(10, 11), true)
	shape(p, c, Vector2.new(15, 15), Vector2.new(20, 11), true)
	shape(p, c, Vector2.new(15, 15), Vector2.new(15, 14.5), false, 45)
	shape(p, Color3.fromRGB(255, 160, 160), Vector2.new(4, 4), Vector2.new(8, 8), true)
end

local function iconDrop(p: Frame)
	local c = Color3.fromRGB(70, 150, 215)
	shape(p, c, Vector2.new(13, 13), Vector2.new(15, 10), false, 45)
	shape(p, c, Vector2.new(19, 19), Vector2.new(15, 19), true)
	shape(p, Color3.fromRGB(200, 230, 255), Vector2.new(5, 5), Vector2.new(11, 18), true)
end

local function iconApple(p: Frame)
	local c = Color3.fromRGB(205, 120, 45)
	shape(p, c, Vector2.new(15, 19), Vector2.new(10, 18), true)
	shape(p, c, Vector2.new(15, 19), Vector2.new(20, 18), true)
	shape(p, Color3.fromRGB(110, 70, 35), Vector2.new(2.5, 7), Vector2.new(15, 7), false, 10)
	shape(p, Color3.fromRGB(95, 140, 60), Vector2.new(9, 5), Vector2.new(20, 6), true, -25)
	shape(p, Color3.fromRGB(255, 205, 140), Vector2.new(4, 4), Vector2.new(8, 15), true)
end

local function iconSleep(p: Frame)
	local c = Color3.fromRGB(135, 120, 210)
	shape(p, c, Vector2.new(24, 24), Vector2.new(15, 15), true)
	shape(p, Color3.fromRGB(190, 180, 245), Vector2.new(6, 6), Vector2.new(10, 10), true)
	local z = Ui.label(p, "Zz", UDim2.fromScale(1, 1), UDim2.new())
	z.TextXAlignment = Enum.TextXAlignment.Center
	z.TextScaled = false
	z.TextSize = 14
	z.TextColor3 = Color3.fromRGB(30, 25, 60)
end

-- Eine Zeile: Symbol, Balken, Zahl ----------------------------------------------
local function makeStat(parent: Frame, key: string, order: number, color: Color3, draw: (Frame) -> ()): Stat
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, 30)
	row.LayoutOrder = order
	row.Parent = parent

	local icon = Instance.new("Frame")
	icon.BackgroundTransparency = 1
	icon.Size = UDim2.fromOffset(30, 30)
	icon.AnchorPoint = Vector2.new(0, 0.5)
	icon.Position = UDim2.new(0, 0, 0.5, 0)
	icon.Parent = row
	draw(icon)
	local scale = Instance.new("UIScale")
	scale.Parent = icon

	local bar = Instance.new("Frame")
	bar.BackgroundColor3 = Color3.fromRGB(28, 26, 24)
	bar.BorderSizePixel = 0
	bar.Size = UDim2.new(1, -78, 0, 12)
	bar.AnchorPoint = Vector2.new(0, 0.5)
	bar.Position = UDim2.new(0, 38, 0.5, 0)
	bar.ClipsDescendants = true
	bar.Parent = row
	corner(bar, 6)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(70, 64, 58)
	stroke.Thickness = 1.5
	stroke.Parent = bar

	local ghost = Instance.new("Frame")
	ghost.BackgroundColor3 = Color3.fromRGB(235, 225, 205)
	ghost.BackgroundTransparency = 0.35
	ghost.BorderSizePixel = 0
	ghost.Size = UDim2.fromScale(1, 1)
	ghost.Parent = bar
	corner(ghost, 6)

	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = color
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(1, 1)
	fill.Parent = bar
	corner(fill, 6)
	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(150, 150, 150))
	grad.Parent = fill

	local value = Ui.label(row, "100", UDim2.fromOffset(34, 20), UDim2.new(1, -34, 0.5, -10))
	value.TextXAlignment = Enum.TextXAlignment.Right
	value.TextScaled = false
	value.TextSize = 16

	return {
		key = key,
		fill = fill,
		ghost = ghost,
		value = value,
		icon = icon,
		scale = scale,
		stroke = stroke,
		color = color,
		shown = 100,
		trail = 100,
		last = 100,
		flash = 0,
	}
end

-- Geld-Popup: "+10 $" steigt auf und verblasst
local function popup(delta: number)
	if delta == 0 then
		return
	end
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = Ui.FONT
	l.TextSize = 20
	l.Text = string.format("%s%d $", if delta > 0 then "+" else "-", math.abs(delta))
	l.TextColor3 = if delta > 0 then Color3.fromRGB(150, 225, 120) else Color3.fromRGB(225, 110, 100)
	l.Size = UDim2.fromOffset(90, 22)
	l.Position = UDim2.fromOffset(0, 0)
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.Parent = popupHolder
	local info = TweenInfo.new(1.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(l, info, { Position = UDim2.fromOffset(0, -34), TextTransparency = 1 }):Play()
	task.delay(1.5, function()
		l:Destroy()
	end)
end

local function humanoid(): Humanoid?
	local ch = Players.LocalPlayer.Character
	return ch and ch:FindFirstChildOfClass("Humanoid")
end

local function target(s: Stat): number
	if s.key == "Health" then
		local h = humanoid()
		if h and h.MaxHealth > 0 then
			return math.clamp(h.Health / h.MaxHealth * 100, 0, 100)
		end
		return 100
	end
	return math.clamp((Players.LocalPlayer:GetAttribute(s.key) :: number?) or 100, 0, 100)
end

local function step(dt: number)
	t += dt
	root.Visible = state:GetAttribute("RoundState") == "Playing"
	if not root.Visible then
		return
	end
	local follow = 1 - math.exp(-dt * 7)
	for _, s in stats do
		local goal = target(s)
		-- Schaden: kurzes Aufblitzen und Zittern
		if goal < s.last - 0.5 then
			s.flash = 1
		end
		s.last = goal
		s.shown += (goal - s.shown) * follow
		-- Schleppbalken folgt langsam nach unten, springt nach oben mit
		if s.shown >= s.trail then
			s.trail = s.shown
		else
			s.trail = math.max(s.shown, s.trail - dt * 22)
		end
		s.fill.Size = UDim2.fromScale(math.clamp(s.shown / 100, 0, 1), 1)
		s.ghost.Size = UDim2.fromScale(math.clamp(s.trail / 100, 0, 1), 1)
		s.value.Text = tostring(math.floor(goal + 0.5))
		s.flash = math.max(0, s.flash - dt * 3)

		local low = goal <= LOW
		local pulse = if low then (math.sin(t * (if goal <= 10 then 9 else 5.5)) + 1) / 2 else 0
		local base = s.color
		if low then
			base = base:Lerp(Color3.fromRGB(215, 45, 40), 0.55 + 0.35 * pulse)
		end
		s.fill.BackgroundColor3 = base:Lerp(Color3.new(1, 1, 1), s.flash * 0.6)
		s.stroke.Color = Color3.fromRGB(70, 64, 58):Lerp(Color3.fromRGB(220, 60, 50), if low then pulse else 0)
		s.scale.Scale = 1 + (if low then 0.16 * pulse else 0) + s.flash * 0.12
		s.icon.Rotation = if s.flash > 0 then math.sin(t * 60) * 8 * s.flash else 0
		s.value.TextColor3 = if low then Color3.fromRGB(235, 120, 105) else Ui.TEXT
	end

	-- Geld zaehlt hoch/runter
	local money = (state:GetAttribute("Money") :: number?) or 0
	if not moneyInit then
		moneyInit = true
		moneyShown, moneyTarget = money, money
	end
	if money ~= moneyTarget then
		popup(money - moneyTarget)
		moneyTarget = money
		coinScale.Scale = 1.35
	end
	moneyShown += (moneyTarget - moneyShown) * (1 - math.exp(-dt * 9))
	if math.abs(moneyTarget - moneyShown) < 0.5 then
		moneyShown = moneyTarget
	end
	moneyLabel.Text = string.format("%d $", math.floor(moneyShown + 0.5))
	coinScale.Scale += (1 - coinScale.Scale) * (1 - math.exp(-dt * 8))
	-- Muenze "dreht" sich leicht (Breite schwingt)
	coin.Size = UDim2.fromOffset(math.floor(26 * (0.8 + 0.2 * math.abs(math.cos(t * 1.4)))), 26)
end

function NeedsHud.init()
	state = ReplicatedStorage:WaitForChild("GameState") :: Folder
	local gui = Ui.gui :: ScreenGui

	root = Ui.panel(gui, UDim2.fromOffset(226, 182), UDim2.new(0, 12, 1, -194))
	root.BackgroundTransparency = 0.3
	local edge = Instance.new("UIStroke")
	edge.Color = Color3.fromRGB(95, 85, 70)
	edge.Thickness = 1.5
	edge.Transparency = 0.4
	edge.Parent = root
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 8)
	pad.PaddingBottom = UDim.new(0, 8)
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 10)
	pad.Parent = root
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 4)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = root

	table.insert(stats, makeStat(root, "Health", 1, Color3.fromRGB(205, 55, 50), iconHeart))
	table.insert(stats, makeStat(root, "Hunger", 2, Color3.fromRGB(215, 140, 55), iconApple))
	table.insert(stats, makeStat(root, "Thirst", 3, Color3.fromRGB(70, 150, 215), iconDrop))
	table.insert(stats, makeStat(root, "Energy", 4, Color3.fromRGB(135, 120, 210), iconSleep))

	-- Geld-Zeile
	local moneyRow = Instance.new("Frame")
	moneyRow.BackgroundTransparency = 1
	moneyRow.Size = UDim2.new(1, 0, 0, 30)
	moneyRow.LayoutOrder = 5
	moneyRow.Parent = root
	local coinHolder = Instance.new("Frame")
	coinHolder.BackgroundTransparency = 1
	coinHolder.Size = UDim2.fromOffset(30, 30)
	coinHolder.Parent = moneyRow
	coin = Instance.new("Frame")
	coin.AnchorPoint = Vector2.new(0.5, 0.5)
	coin.Position = UDim2.fromScale(0.5, 0.5)
	coin.Size = UDim2.fromOffset(26, 26)
	coin.BackgroundColor3 = Color3.fromRGB(235, 190, 70)
	coin.BorderSizePixel = 0
	coin.Parent = coinHolder
	corner(coin, 13)
	local cg = Instance.new("UIGradient")
	cg.Rotation = 45
	cg.Color = ColorSequence.new(Color3.fromRGB(255, 240, 170), Color3.fromRGB(190, 135, 40))
	cg.Parent = coin
	local cs = Instance.new("UIStroke")
	cs.Color = Color3.fromRGB(150, 105, 30)
	cs.Thickness = 2
	cs.Parent = coin
	coinScale = Instance.new("UIScale")
	coinScale.Parent = coin
	local sign = Ui.label(coin, "$", UDim2.fromScale(1, 1), UDim2.new())
	sign.TextXAlignment = Enum.TextXAlignment.Center
	sign.TextColor3 = Color3.fromRGB(110, 75, 20)
	sign.TextScaled = false
	sign.TextSize = 18
	moneyLabel = Ui.label(moneyRow, "0 $", UDim2.new(1, -40, 1, 0), UDim2.fromOffset(40, 0))
	moneyLabel.TextScaled = false
	moneyLabel.TextSize = 22
	moneyLabel.TextColor3 = Color3.fromRGB(240, 205, 110)
	popupHolder = Instance.new("Frame")
	popupHolder.BackgroundTransparency = 1
	popupHolder.Size = UDim2.fromOffset(90, 22)
	popupHolder.Position = UDim2.fromOffset(130, 4)
	popupHolder.Parent = moneyRow
end

function NeedsHud.start()
	RunService.RenderStepped:Connect(function(dt)
		local ok, err = pcall(step, dt)
		if not ok then
			warn("[NeedsHud] " .. tostring(err))
		end
	end)
end

return NeedsHud
