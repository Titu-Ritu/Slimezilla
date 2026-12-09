--[[
	RebirthController (client) — Step 9: the 🔁 REBIRTH button (side menu) and
	its screen: your rebirths, money bonus now → after, the price with a
	progress bar, what you keep and what starts over, and a big REBIRTH button
	that asks "Are you sure?" on the first tap. A "!" bounces on the button
	when you can afford it. Server: RebirthRequest (RebirthManager).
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

local RebirthController = {}

local Effects
local UI
local remote: RemoteFunction
local panel: Frame
local panelPop: UIScale
local badge: TextLabel
local countLabel: TextLabel
local bonusLabel: TextLabel
local costLabel: TextLabel
local barFill: Frame
local goButton: TextButton
local goLabel: TextLabel
local isOpen = false
local armed = false
local busy = false

local PURPLE_TOP, PURPLE_BOTTOM = Color3.fromRGB(215, 160, 255), Color3.fromRGB(150, 80, 235)

local function state()
	local n = LocalPlayer:GetAttribute("Rebirths") or 0
	local pages = LocalPlayer:GetAttribute("PagesDone") or 0
	local cost = EconomyConfig.RebirthCost(n)
	local money = LocalPlayer:GetAttribute("Money") or 0
	return n, pages, cost, money
end

local function refresh()
	local n, pages, cost, money = state()
	local can = money >= cost
	badge.Visible = can
	if not isOpen then
		return
	end
	countLabel.Text = tostring(n)
	bonusLabel.Text = string.format("x%.2f  >  x%.2f", EconomyConfig.MoneyMult(n, pages), EconomyConfig.MoneyMult(n + 1, pages))
	costLabel.Text = string.format("%s / %s", Format.Money(money), Format.Money(cost))
	tween(barFill, 0.3, { Size = UDim2.fromScale(math.clamp(money / cost, 0, 1), 1) })
	local look = if can then UIKit.PURPLE_BTN else UIKit.GREY_BTN
	UIKit.recolor(goButton, look[1], look[2])
	if not armed then
		goLabel.Text = if can then "REBIRTH!" else "NOT ENOUGH MONEY"
	end
end

function RebirthController.Open()
	if isOpen then
		return
	end
	isOpen = true
	UIKit.Opened("Rebirth", RebirthController.Close)
	armed = false
	panel.Visible = true
	panelPop.Scale = 0.6
	tween(panelPop, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
	Effects.PlaySound("Whoosh", nil, 0.5)
	refresh()
end

function RebirthController.Close()
	if not isOpen then
		return
	end
	isOpen = false
	UIKit.Closed("Rebirth")
	armed = false
	tween(panelPop, 0.15, { Scale = 0.7 }).Completed:Once(function()
		if not isOpen then
			panel.Visible = false
		end
	end)
end

local function shake(b: GuiObject)
	Effects.PlaySound("Nope", nil, 1)
	local base = b.Position
	for i = 1, 4 do
		b.Position = base + UDim2.fromOffset(if i % 2 == 0 then -5 else 5, 0)
		task.wait(0.04)
	end
	b.Position = base
end

local function go()
	if busy then
		return
	end
	local _, _, cost, money = state()
	if money < cost then
		shake(goButton)
		UI.Toast("You need " .. Format.Money(cost) .. " to rebirth! 💰", "warn")
		return
	end
	if not armed then
		armed = true -- first tap: are you sure?
		goLabel.Text = "SURE? TAP AGAIN!"
		task.delay(3, function()
			if armed then
				armed = false
				refresh()
			end
		end)
		return
	end
	armed = false
	busy = true
	local ok, result = pcall(remote.InvokeServer, remote)
	busy = false
	if ok and type(result) == "table" and result.Ok then
		UIKit.confetti(panel, UDim2.fromScale(0.5, 0.8), 40)
		task.delay(0.4, RebirthController.Close)
	else
		shake(goButton)
		if ok and type(result) == "table" and result.Error then
			UI.Toast(result.Error, "warn")
		end
	end
	refresh()
end

local function build()
	local gui = make("ScreenGui", { Name = "Rebirth", ResetOnSpawn = false, DisplayOrder = 4, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = LocalPlayer:WaitForChild("PlayerGui") })
	local button = UIKit.menuButton(5, "🔁", "REBIRTH", PURPLE_TOP, PURPLE_BOTTOM)
	UIKit.squishy(button, function()
		if isOpen then
			RebirthController.Close()
		else
			RebirthController.Open()
		end
	end, Effects)
	badge = UIKit.menuBadge(button)

	local holder = make("Frame", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.53),
		Size = UDim2.fromOffset(500, 450),
		ZIndex = 10,
		Parent = gui,
	})
	UIKit.fit(holder, 560, 580)
	local P = UIKit.panel(holder, {
		Title = "REBIRTH",
		Icon = "rebirth",
		Top = PURPLE_TOP,
		Bottom = PURPLE_BOTTOM,
		OnClose = RebirthController.Close,
		Effects = Effects,
	})
	panel, panelPop = P.Panel, P.Pop

	text({ Text = "Start over for MORE money and +1 pad, forever!", TextColor3 = Color3.fromRGB(110, 80, 160), Size = UDim2.new(1, -40, 0, 20), Position = UDim2.fromOffset(20, 78), Parent = panel })
	-- two stat cards: rebirths so far, money bonus now > after
	local function statCard(x: number, w: number, title: string, color: Color3)
		local c = make("Frame", { BackgroundColor3 = WHITE, Position = UDim2.fromOffset(x, 106), Size = UDim2.fromOffset(w, 82), Parent = panel }, {
			corner(18), stroke(INK, 3), UIKit.gradient(WHITE, color:Lerp(WHITE, 0.55)),
		})
		text({ Text = title, TextColor3 = WHITE, Outline = 2, Size = UDim2.new(1, -16, 0, 22), Position = UDim2.fromOffset(8, 6), Parent = c })
		return text({ Text = "", TextColor3 = WHITE, Outline = 3, Size = UDim2.new(1, -16, 0, 40), Position = UDim2.fromOffset(8, 32), Parent = c })
	end
	countLabel = statCard(20, 150, "REBIRTHS", PURPLE_BOTTOM)
	bonusLabel = statCard(182, 298, "MONEY BONUS", Color3.fromRGB(60, 190, 90))
	-- progress to the next rebirth
	local bar = make("Frame", {
		BackgroundColor3 = Color3.fromRGB(60, 50, 90),
		Size = UDim2.new(1, -40, 0, 34),
		Position = UDim2.fromOffset(20, 202),
		Parent = panel,
	}, { corner(), stroke(INK, 3) })
	barFill = make("Frame", { BackgroundColor3 = WHITE, Size = UDim2.fromScale(0, 1), Parent = bar }, { corner(), UIKit.gradient(PURPLE_TOP, PURPLE_BOTTOM) })
	UIKit.icon("coin", { Size = UDim2.fromOffset(44, 44), Position = UDim2.fromOffset(-10, -5), ZIndex = 2, Parent = bar })
	costLabel = text({ Text = "", TextColor3 = WHITE, Outline = 2.5, Size = UDim2.new(1, -60, 1, -8), Position = UDim2.fromOffset(40, 4), ZIndex = 2, Parent = bar })
	-- what you keep / what starts over
	local function listCard(x: number, title: string, lines: string, color: Color3)
		local c = make("Frame", { BackgroundColor3 = WHITE, Position = UDim2.fromOffset(x, 248), Size = UDim2.fromOffset(222, 100), Parent = panel }, {
			corner(16), stroke(INK, 3), UIKit.gradient(WHITE, color:Lerp(WHITE, 0.7)),
		})
		text({ Text = title, TextColor3 = WHITE, Outline = 2, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, -20, 0, 22), Position = UDim2.fromOffset(10, 6), Parent = c })
		text({ Text = lines, TextColor3 = color:Lerp(INK, 0.45), TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Size = UDim2.new(1, -20, 1, -36), Position = UDim2.fromOffset(10, 32), Parent = c })
	end
	listCard(20, "YOU GET", "🧪 +1 pad forever, 💰 more money, 📦 Toy Box + 📖 Book stay", Color3.fromRGB(60, 190, 90))
	listCard(258, "STARTS OVER", "💰 Money, 🌍 worlds, 🛒 upgrades, 💪 Strength, 💨 Speed, 🍪 Bowl + 🛞 Roller", Color3.fromRGB(230, 80, 90))

	local goFace
	goButton, goFace = UIKit.chunky({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -16),
		Size = UDim2.new(1, -60, 0, 72),
		Top = PURPLE_TOP,
		Bottom = PURPLE_BOTTOM,
		Lip = 8,
		Radius = UDim.new(0, 20),
		Parent = panel,
	})
	UIKit.icon("rebirth", { Size = UDim2.fromOffset(50, 50), Position = UDim2.new(0, 14, 0.5, -25), Parent = goFace })
	goLabel = text({ Text = "", TextColor3 = WHITE, Outline = 3, Size = UDim2.new(1, -90, 1, -20), Position = UDim2.fromOffset(72, 10), Parent = goFace })
	UIKit.squishy(goButton, function()
		task.spawn(go)
	end, Effects)
end

function RebirthController.Init(controllers)
	Effects = controllers.EffectsController
	UI = controllers.UIController
end

function RebirthController.Start()
	remote = Remotes.Get("RebirthRequest")
	build()
	refresh()
	for _, attr in { "Money", "Rebirths", "PagesDone" } do
		LocalPlayer:GetAttributeChangedSignal(attr):Connect(refresh)
	end
end

return RebirthController
