--[[
	ShopController (client) — the 🛒 Shop section (money upgrades).

	It lives inside the one big shop screen (StoreController), as its first
	section, next to 💎 Store, 🎨 Style and 🎁 Gifts. StoreController calls
	ShopController.Build(container) whenever the Shop section is shown.

	  • One card per upgrade (EconomyConfig.Upgrades): emoji, level dots, what it
	    does now -> after buying, and a price button (green = buy, grey = can't
	    afford yet, gold = MAX).
	  • Buying asks the server (UpgradeRequest); on success the card pops,
	    confetti flies and a "LEVEL UP!" sticker stamps on it.
	  • ShopController.CanAfford() tells the SHOP button when to show its "!".
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EconomyConfig = require(Shared.Config.EconomyConfig)
local Format = require(Shared.Format)
local Remotes = require(Shared.Remotes)
local UIKit = require(script.Parent.Parent:WaitForChild("UIKit"))

local LocalPlayer = Players.LocalPlayer
local make, text, corner, stroke, tween = UIKit.make, UIKit.text, UIKit.corner, UIKit.stroke, UIKit.tween
local INK, WHITE = UIKit.INK, UIKit.WHITE
local Upgrades = EconomyConfig.Upgrades

local ShopController = {}

local Effects
local UI
local remote: RemoteFunction
local container: GuiObject? = nil -- where the cards are shown right now (nil = section closed)
local cards = {} -- [id] = { Frame, Level, Effect, Price, PriceButton, Dots, Pop }
local busy = false

local function level(id: string): number
	return LocalPlayer:GetAttribute("Up_" .. id) or 0
end

function ShopController.CanAfford(): boolean
	local money = LocalPlayer:GetAttribute("Money") or 0
	for _, id in Upgrades.Order do
		local u = Upgrades[id]
		if level(id) < u.MaxLevel and money >= EconomyConfig.UpgradeCost(id, level(id)) then
			return true
		end
	end
	return false
end

local function shown(): boolean
	return container ~= nil and container.Parent ~= nil
end

local function refreshCard(id: string)
	local c = cards[id]
	if not c or not c.Frame.Parent then
		return
	end
	local u = Upgrades[id]
	local lv = level(id)
	local maxed = lv >= u.MaxLevel
	local money = LocalPlayer:GetAttribute("Money") or 0
	c.Level.Text = if maxed then "MAX LEVEL" else ("Level " .. lv)
	local now = u.Format(u.Effect(lv))
	c.Effect.Text = if maxed then now else (now .. "  →  " .. u.Format(u.Effect(lv + 1)))
	-- level dots (up to 10 shown, as a progress strip)
	local dotsShown = math.min(u.MaxLevel, 10)
	local filled = math.floor(lv / u.MaxLevel * dotsShown + 0.5)
	for i, dot in c.Dots do
		dot.BackgroundColor3 = if i <= filled then u.Color else Color3.fromRGB(225, 225, 235)
		dot.Visible = i <= dotsShown
	end
	local look
	if maxed then
		c.Price.Text = "MAX"
		look = UIKit.GOLD_BTN
	else
		local cost = EconomyConfig.UpgradeCost(id, lv)
		c.Price.Text = Format.Money(cost)
		look = if money >= cost then UIKit.GREEN_BTN else UIKit.GREY_BTN
	end
	UIKit.recolor(c.PriceButton, look[1], look[2])
end

local function refreshAll()
	if not shown() then
		return
	end
	for _, id in Upgrades.Order do
		refreshCard(id)
	end
end

local function stamp(card: Frame)
	local s = text({
		Text = "LEVEL UP!",
		TextColor3 = WHITE,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.36),
		Size = UDim2.fromOffset(150, 40),
		Rotation = -12,
		ZIndex = 15,
		Outline = 3,
		Parent = card,
	})
	local sc = make("UIScale", { Scale = 2.4, Parent = s })
	tween(sc, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
	task.delay(0.9, function()
		tween(s, 0.3, { TextTransparency = 1 })
		tween(s.UIStroke, 0.3, { Transparency = 1 }).Completed:Once(function()
			s:Destroy()
		end)
	end)
end

local function buy(id: string)
	if busy then
		return
	end
	busy = true
	local ok, result = pcall(remote.InvokeServer, remote, id)
	busy = false
	local c = cards[id]
	if not c or not c.Frame.Parent then
		return
	end
	if ok and type(result) == "table" and result.Ok then
		Effects.PlaySound("Coin", nil, 1)
		Effects.PlaySound("Pop", nil, 0.8)
		c.Pop.Scale = 1.12
		tween(c.Pop, 0.5, { Scale = 1 }, Enum.EasingStyle.Elastic)
		UIKit.confetti(c.Frame, UDim2.fromScale(0.5, 0.4), 22)
		stamp(c.Frame)
	else
		-- shake the price button: can't buy
		Effects.PlaySound("Nope", nil, 1)
		local b = c.PriceButton
		local base = b.Position
		for i = 1, 4 do
			b.Position = base + UDim2.fromOffset(if i % 2 == 0 then -5 else 5, 0)
			task.wait(0.04)
		end
		b.Position = base
		if ok and type(result) == "table" and result.Error then
			UI.Toast(result.Error, "warn")
		end
	end
	refreshAll()
end

local function darken(c: Color3): Color3
	return c:Lerp(Color3.new(0, 0, 0), 0.35)
end

local function makeCard(id: string, order: number, grid: Instance)
	local u = Upgrades[id]
	local frame = make("Frame", {
		Name = id,
		LayoutOrder = order,
		BackgroundColor3 = WHITE,
		Parent = grid,
	}, { corner(22), stroke(INK, 3.5), UIKit.gradient(WHITE, u.Color:Lerp(WHITE, 0.45)) })
	local pop = make("UIScale", { Parent = frame })
	-- emoji badge
	local circle = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 10),
		Size = UDim2.fromOffset(70, 70),
		BackgroundColor3 = u.Color,
		Parent = frame,
	}, { corner(), stroke(INK, 3.5), UIKit.gradient(u.Color:Lerp(WHITE, 0.35), u.Color) })
	make("Frame", { BackgroundColor3 = WHITE, BackgroundTransparency = 0.65, Size = UDim2.fromScale(0.6, 0.25), Position = UDim2.fromScale(0.2, 0.1), Parent = circle }, { corner() })
	text({ Text = u.Emoji, Size = UDim2.fromScale(0.7, 0.7), Position = UDim2.fromScale(0.15, 0.15), Parent = circle })
	text({ Text = string.upper(u.DisplayName), TextColor3 = WHITE, Outline = 2.5, Size = UDim2.new(1, -14, 0, 26), Position = UDim2.fromOffset(7, 84), Parent = frame })
	local lvl = text({ Text = "Level 0", TextColor3 = darken(u.Color), Size = UDim2.new(1, -14, 0, 16), Position = UDim2.fromOffset(7, 110), Parent = frame })
	-- level dots
	local dotsRow = make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -20, 0, 10), Position = UDim2.fromOffset(10, 130), Parent = frame }, {
		make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 3) }),
	})
	local dots = {}
	for i = 1, 10 do
		table.insert(dots, make("Frame", { Size = UDim2.fromOffset(11, 10), BackgroundColor3 = Color3.fromRGB(225, 225, 235), LayoutOrder = i, Parent = dotsRow }, { corner(3) }))
	end
	text({ Text = u.Description, TextColor3 = Color3.fromRGB(100, 95, 130), Size = UDim2.new(1, -16, 0, 30), Position = UDim2.fromOffset(8, 146), TextWrapped = true, Parent = frame })
	local effect = text({ Text = "", TextColor3 = Color3.fromRGB(60, 150, 80), Size = UDim2.new(1, -14, 0, 18), Position = UDim2.fromOffset(7, 180), Parent = frame })
	local priceButton, priceFace = UIKit.chunky({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -10),
		Size = UDim2.new(1, -20, 0, 48),
		Top = UIKit.GREEN_BTN[1],
		Bottom = UIKit.GREEN_BTN[2],
		Radius = UDim.new(0, 14),
		Parent = frame,
	})
	UIKit.icon("coin", { Size = UDim2.fromOffset(32, 32), Position = UDim2.new(0, 8, 0.5, -16), Parent = priceFace })
	local price = text({ Text = "", TextColor3 = WHITE, Size = UDim2.new(1, -52, 1, -14), Position = UDim2.fromOffset(44, 7), Outline = 2.5, Parent = priceFace })
	UIKit.squishy(priceButton, function()
		task.spawn(buy, id)
	end, Effects)
	cards[id] = { Frame = frame, Level = lvl, Effect = effect, Price = price, PriceButton = priceButton, Dots = dots, Pop = pop }
end

-- Put the upgrade cards into `parent` (a frame in the shop screen's Shop section)
function ShopController.Build(parent: GuiObject)
	table.clear(cards)
	container = parent
	-- 5 cards per row; make room for every row
	parent.Size = UDim2.new(1, -10, 0, math.ceil(#Upgrades.Order / 5) * 284)
	local grid = make("Frame", {
		Name = "UpgradeGrid",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Parent = parent,
	}, {
		make("UIGridLayout", {
			CellSize = UDim2.fromOffset(156, 270),
			CellPadding = UDim2.fromOffset(10, 10),
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	for i, id in Upgrades.Order do
		makeCard(id, i, grid)
	end
	refreshAll()
end

function ShopController.Init(controllers)
	Effects = controllers.EffectsController
	UI = controllers.UIController
end

function ShopController.Start()
	remote = Remotes.Get("UpgradeRequest")
	LocalPlayer:GetAttributeChangedSignal("Money"):Connect(refreshAll)
	for _, id in Upgrades.Order do
		LocalPlayer:GetAttributeChangedSignal("Up_" .. id):Connect(refreshAll)
	end
end

return ShopController
