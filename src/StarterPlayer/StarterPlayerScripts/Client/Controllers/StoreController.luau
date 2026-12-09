--[[
	StoreController (client) — the one big shop screen and its 🛒 SHOP button
	(side menu, key B; key G jumps to Gifts). Four sections (tabs):

	  🛒 Shop   money upgrades (Sticky, Magnet, Pads) — built by ShopController

	  💎 Store  Game Passes (owned = ✅, Auto Cash-In has an ON/OFF switch) and
	           Developer Products (money packs show exactly how much you'd get).
	  🎨 Style  colors (free; some unlock by rebirthing / finishing book pages),
	           skins and trails. Tap one you own to wear it.
	  🎁 Gifts  the daily reward (7-day streak) and this visit's timed gifts.
	           A red "!" bounces on STORE when something's ready (tapping it then
	           opens the Gifts tab), and the Gifts tab opens by itself when you
	           join with a daily reward waiting.
	Buying: the server answers StoreRequest "Buy" with { Prompt, Id } and we show
	Roblox's purchase prompt; in Studio, items with ID 0 are granted directly.
	Also adds the [⭐ VIP] chat tag.
]]

local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local TextChatService = game:GetService("TextChatService")
local ContextActionService = game:GetService("ContextActionService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config.MonetizationConfig)
local Format = require(Shared.Format)
local Remotes = require(Shared.Remotes)
local UIKit = require(script.Parent.Parent:WaitForChild("UIKit"))

local LocalPlayer = Players.LocalPlayer
local make, text, corner, stroke, tween = UIKit.make, UIKit.text, UIKit.corner, UIKit.stroke, UIKit.tween
local INK, WHITE = UIKit.INK, UIKit.WHITE
local ROBUX = utf8.char(0xE002) -- the Robux icon in Roblox fonts

local StoreController = {}

local Effects
local UI
local Shop -- ShopController (draws the 🛒 Shop section)
local remote: RemoteFunction
local panel: Frame
local panelPop: UIScale
local content: ScrollingFrame
local tabButtons = {}
local giftBadge: TextLabel
local isOpen = false
local currentTab = "Shop"
local lastState = nil
local busy = false
local refreshQueued = false

local GREEN = UIKit.GREEN_BTN
local GREY = UIKit.GREY_BTN
local GOLD = UIKit.GOLD_BTN
local BLUE = UIKit.BLUE_BTN

local function passes(): { [string]: boolean }
	local out = {}
	for key in Config.Passes do
		out[key] = LocalPlayer:GetAttribute("Pass_" .. key) == true
	end
	return out
end

local function ask(...): any
	if busy then
		return nil
	end
	busy = true
	local ok, result = pcall(remote.InvokeServer, remote, ...)
	busy = false
	if not ok or type(result) ~= "table" then
		return nil
	end
	if result.Error then
		UI.Toast(result.Error, "warn")
		Effects.PlaySound("Nope", nil, 1)
	end
	if result.Prompt == "Pass" then
		MarketplaceService:PromptGamePassPurchase(LocalPlayer, result.Id)
	elseif result.Prompt == "Product" then
		MarketplaceService:PromptProductPurchase(LocalPlayer, result.Id)
	elseif result.DailyDue ~= nil or result.Gifts then
		lastState = result
	end
	return result
end

-- ─── Small building blocks ───────────────────────────────────────────────────

local function clear()
	for _, c in content:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
end

local function section(title: string, order: number)
	UIKit.section({ Text = title, LayoutOrder = order, Size = UDim2.new(1, -20, 0, 28), Parent = content })
end

local function row(order: number, height: number): Frame
	return make("Frame", { BackgroundTransparency = 1, LayoutOrder = order, Size = UDim2.new(1, -10, 0, height), Parent = content }, {
		make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10), Wraps = true, SortOrder = Enum.SortOrder.LayoutOrder }),
	})
end

-- a card: emoji badge, name, a line of text, and a button at the bottom
local function card(parent: Instance, order: number, p: { Emoji: string, Name: string, Line: string?, Color: Color3?, Button: string, Grad: { Color3 }, OnTap: () -> (), Width: number?, Selected: boolean? })
	local color = p.Color or Color3.fromRGB(200, 200, 230)
	local frame = make("Frame", {
		LayoutOrder = order,
		BackgroundColor3 = WHITE,
		Size = UDim2.fromOffset(p.Width or 150, 186),
		Parent = parent,
	}, { corner(20), stroke(if p.Selected then Color3.fromRGB(255, 190, 40) else INK, if p.Selected then 5 else 3), UIKit.gradient(WHITE, color:Lerp(WHITE, 0.45)) })
	if UIKit.iconId(p.Emoji) then
		UIKit.icon(p.Emoji, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 2), Size = UDim2.fromOffset(66, 66), Parent = frame })
	else
		local circle = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 8),
			Size = UDim2.fromOffset(56, 56),
			BackgroundColor3 = color,
			Parent = frame,
		}, { corner(), stroke(INK, 3), UIKit.gradient(color:Lerp(WHITE, 0.35), color) })
		text({ Text = p.Emoji, Size = UDim2.fromScale(0.7, 0.7), Position = UDim2.fromScale(0.15, 0.15), Parent = circle })
	end
	text({ Text = p.Name, TextColor3 = WHITE, Outline = 2, Size = UDim2.new(1, -12, 0, 22), Position = UDim2.fromOffset(6, 66), Parent = frame })
	if p.Line then
		local line = text({ Text = p.Line, TextWrapped = true, TextColor3 = Color3.fromRGB(105, 95, 135), Size = UDim2.new(1, -12, 0, 44), Position = UDim2.fromOffset(6, 88), Parent = frame })
		make("UITextSizeConstraint", { MaxTextSize = 20, Parent = line }) -- short lines ("Free") stay small
	end
	local button, face = UIKit.chunky({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -8),
		Size = UDim2.new(1, -16, 0, 42),
		Top = p.Grad[1],
		Bottom = p.Grad[2],
		Lip = 5,
		Radius = UDim.new(0, 12),
		Parent = frame,
	})
	-- the Robux sign only exists in the normal font
	text({ Text = p.Button, TextColor3 = WHITE, Outline = 2, Body = string.find(p.Button, ROBUX, 1, true) ~= nil, Size = UDim2.new(1, -12, 1, -12), Position = UDim2.fromOffset(6, 6), Parent = face })
	UIKit.squishy(button, p.OnTap, Effects)
	return frame
end

local function priceText(id: number, price: number): (string, { Color3 })
	if id == 0 and not (lastState and lastState.Studio) then
		return "Soon", GREY
	end
	return ROBUX .. " " .. price .. (if id == 0 then " (test)" else ""), GREEN
end

-- ─── Tabs ────────────────────────────────────────────────────────────────────

local render

local function shopTab()
	section("🛒 Upgrades — paid with your 💰 money, yours forever", 1)
	local holder = make("Frame", { BackgroundTransparency = 1, LayoutOrder = 2, Size = UDim2.new(1, -10, 0, 280), Parent = content })
	Shop.Build(holder)
end

-- ─── 💎 Store (Robux) ───────────────────────────────────────────────────────
-- Looks like the big simulator shops: a dark studded backdrop, colored section
-- headers, wide banners and colored studded cards with big art and a chunky
-- green Robux button. The jump buttons on the right scroll to each section.

local sectionRefs: { [string]: GuiObject } = {}
local storeBack: Frame
local jumpColumn: Frame

-- scroll the Store so this section's header is at the top
local function jumpTo(name: string)
	local target = sectionRefs[name]
	if not target or not target.Parent then
		return
	end
	local y = 4 -- UIPadding
	for _, c in content:GetChildren() do
		if c:IsA("GuiObject") and c.LayoutOrder < target.LayoutOrder then
			y += c.Size.Y.Offset + 8
		end
	end
	tween(content, 0.35, { CanvasPosition = Vector2.new(0, y) }, Enum.EasingStyle.Quad)
end

local THEMES = {
	Gold = { Color3.fromRGB(255, 220, 90), Color3.fromRGB(240, 150, 30) },
	Purple = { Color3.fromRGB(200, 120, 255), Color3.fromRGB(110, 45, 205) },
	Green = { Color3.fromRGB(110, 235, 90), Color3.fromRGB(35, 165, 55) },
	Blue = { Color3.fromRGB(90, 200, 255), Color3.fromRGB(30, 115, 230) },
	Orange = { Color3.fromRGB(255, 180, 80), Color3.fromRGB(235, 100, 40) },
}

local function studs(parent: Instance, transparency: number?)
	return make("ImageLabel", {
		Name = "Studs",
		BackgroundTransparency = 1,
		Image = UIKit.STUDS,
		ScaleType = Enum.ScaleType.Tile,
		TileSize = UDim2.fromOffset(38, 38),
		ImageTransparency = transparency or 0.35,
		Size = UDim2.fromScale(1, 1),
		Parent = parent,
	}, { corner(10) })
end

-- "-- MONEY --"
local function storeHeader(name: string, color: Color3, order: number)
	local h = text({
		Name = name .. "Header",
		Text = "-- " .. string.upper(name) .. " --",
		TextColor3 = color,
		Outline = 3.5,
		LayoutOrder = order,
		Size = UDim2.new(1, -10, 0, 42),
		Parent = content,
	})
	make("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 2), Parent = h })
	sectionRefs[name] = h
	return h
end

-- a colored, studded card frame
local function studCard(parent: Instance, theme, size: UDim2, order: number?, glow: boolean?): Frame
	local f = make("Frame", {
		BackgroundColor3 = WHITE,
		LayoutOrder = order or 0,
		Size = size,
		Parent = parent,
	}, { corner(10), stroke(INK, 4), UIKit.gradient(theme[1], theme[2]) })
	studs(f, 0.45)
	if not glow then
		return f
	end
	-- a soft light behind the art (product cards only)
	make("Frame", {
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 0.82,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.4),
		Size = UDim2.fromScale(0.7, 0.7),
		Parent = f,
	}, { corner() })
	return f
end

-- the chunky green Robux button (or OWNED / ON / OFF)
local function robuxButton(parent: Instance, label: string, grad, onTap, size: UDim2, pos: UDim2, anchor: Vector2?)
	local b, face = UIKit.chunky({
		Size = size,
		Position = pos,
		AnchorPoint = anchor or Vector2.new(0.5, 1),
		Top = grad[1],
		Bottom = grad[2],
		Lip = 6,
		Radius = UDim.new(0, 8),
		Parent = parent,
	})
	text({ Text = label, TextColor3 = WHITE, Outline = 3, Body = string.find(label, ROBUX, 1, true) ~= nil, Size = UDim2.new(1, -14, 1, -14), Position = UDim2.fromOffset(7, 7), Parent = face })
	UIKit.squishy(b, onTap, Effects)
	return b
end

-- what a pass's button says right now
local function passButton(key: string)
	local p = Config.Passes[key]
	local label, grad = priceText(p.Id, p.Price)
	local onTap = function()
		if ask("Buy", "Pass", key) then
			render()
		end
	end
	if passes()[key] then
		if key == "AutoCashIn" then
			local off = LocalPlayer:GetAttribute("AutoCashOff") == true
			label, grad = if off then "OFF" else "ON", if off then GREY else GREEN
			onTap = function()
				ask("Toggle", "AutoCashIn")
				task.wait(0.1)
				render()
			end
		else
			label, grad = "OWNED", GOLD
			onTap = function() end
		end
	end
	return label, grad, onTap
end

-- a product card: big art, the big amount/name over it, a small line, the button
local function productCard(parent: Instance, order: number, theme, icon: string, big: string, bigColor: Color3, line: string?, label: string, grad, onTap)
	local f = studCard(parent, theme, UDim2.fromOffset(262, 236), order, true)
	UIKit.icon(icon, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 2), Size = UDim2.fromOffset(150, 140), Parent = f })
	text({ Text = big, TextColor3 = bigColor, Outline = 3.5, Size = UDim2.new(1, -16, 0, 40), Position = UDim2.fromOffset(8, 118), Parent = f })
	if line then
		text({ Text = line, TextColor3 = WHITE, Outline = 1.8, Body = true, Size = UDim2.new(1, -20, 0, 18), Position = UDim2.fromOffset(10, 158), Parent = f })
	end
	robuxButton(f, label, grad, onTap, UDim2.new(1, -24, 0, 54), UDim2.new(0.5, 0, 1, -8))
	return f
end

local function cardRow(order: number, height: number): Frame
	return make("Frame", { BackgroundTransparency = 1, LayoutOrder = order, Size = UDim2.new(1, -10, 0, height), Parent = content }, {
		make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
end

local function storeTab()
	table.clear(sectionRefs)
	local income = LocalPlayer:GetAttribute("Income") or 0
	local worlds = LocalPlayer:GetAttribute("UnlockedWorlds")

	-- ⭐ FEATURED: the VIP banner
	storeHeader("Featured", Color3.fromRGB(255, 215, 60), 1)
	do
		local b = studCard(content, THEMES.Purple, UDim2.new(1, -16, 0, 200), 2)
		UIKit.icon("crown", { Position = UDim2.fromOffset(14, 14), Size = UDim2.fromOffset(170, 170), Parent = b })
		local tag = make("Frame", { BackgroundColor3 = Color3.fromRGB(230, 40, 60), Position = UDim2.fromOffset(196, 16), Size = UDim2.fromOffset(150, 38), Parent = b }, { corner(6), stroke(INK, 3) })
		text({ Text = "BEST VALUE!", TextColor3 = WHITE, Outline = 2.5, Size = UDim2.new(1, -12, 1, -10), Position = UDim2.fromOffset(6, 5), Parent = tag })
		text({ Text = "VIP", TextColor3 = Color3.fromRGB(255, 220, 70), Outline = 4, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.fromOffset(300, 70), Position = UDim2.fromOffset(196, 58), Parent = b })
		text({ Text = "⭐ VIP chat + name tag  •  👑 Gold slime skin  •  🏠 Golden Lab", TextColor3 = WHITE, Outline = 2, Body = true, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, -440, 0, 44), Position = UDim2.fromOffset(196, 132), TextWrapped = true, Parent = b })
		local label, grad, onTap = passButton("VIP")
		robuxButton(b, label, grad, onTap, UDim2.fromOffset(220, 74), UDim2.new(1, -18, 0.5, 0), Vector2.new(1, 0.5))
	end

	-- 💰 MONEY: "DOUBLE your MONEY" banner + cash packs
	storeHeader("Money", Color3.fromRGB(110, 240, 90), 3)
	do
		local b = studCard(content, THEMES.Green, UDim2.new(1, -16, 0, 170), 4)
		UIKit.icon("cash2", { Position = UDim2.fromOffset(10, 18), Size = UDim2.fromOffset(150, 140), Parent = b })
		local title = text({ Text = "", RichText = true, TextColor3 = WHITE, Outline = 3, Size = UDim2.new(1, -200, 0, 50), Position = UDim2.fromOffset(170, 12), Parent = b })
		title.Text = '<font color="#FFE14D">DOUBLE</font> YOUR MONEY'
		local x = text({ Text = "", RichText = true, TextColor3 = WHITE, Outline = 4, Size = UDim2.fromOffset(360, 92), Position = UDim2.fromOffset(170, 66), Parent = b })
		x.Text = 'X1  <font color="#FFE14D">▶  X2</font>'
		local label, grad, onTap = passButton("DoubleMoney")
		robuxButton(b, label, grad, onTap, UDim2.fromOffset(200, 74), UDim2.new(1, -18, 0.62, 0), Vector2.new(1, 0.5))
	end
	local r = cardRow(5, 236)
	local packs = { { "MoneySmall", "cash1" }, { "MoneyMedium", "moneybag" }, { "MoneyLarge", "vault" } }
	for i, pk in packs do
		local p = Config.Products[pk[1]]
		local label, grad = priceText(p.Id, p.Price)
		local amount = Config.RewardMoney(income, worlds, p.Minutes, p.NextWorldShare)
		productCard(r, i, THEMES.Green, pk[2], "+" .. Format.Money(amount), Color3.fromRGB(110, 255, 90), p.Name, label, grad, function()
			ask("Buy", "Product", pk[1])
		end)
	end

	-- ⚡ PASSES (yours forever)
	storeHeader("Passes", Color3.fromRGB(90, 200, 255), 6)
	local r2 = cardRow(7, 236)
	local passCards = { { "FasterAbsorb", "speed" }, { "ExtraPads", "pads" }, { "AutoCashIn", "robot" } }
	for i, pc in passCards do
		local p = Config.Passes[pc[1]]
		local label, grad, onTap = passButton(pc[1])
		productCard(r2, i, THEMES.Blue, pc[2], string.upper(p.Name), WHITE, p.Description, label, grad, onTap)
	end

	-- 🍄 BOOSTS (buy any time)
	storeHeader("Boosts", Color3.fromRGB(255, 170, 70), 8)
	local r3 = cardRow(9, 236)
	local boosts = { { "SizeBoost", "mushroom", "2X SIZE" }, { "MoneyRain", "raincloud", "MONEY RAIN" } }
	for i, bo in boosts do
		local p = Config.Products[bo[1]]
		local label, grad = priceText(p.Id, p.Price)
		productCard(r3, i, THEMES.Orange, bo[2], bo[3], Color3.fromRGB(255, 230, 90), p.Description, label, grad, function()
			ask("Buy", "Product", bo[1])
		end)
	end
	text({
		Text = "Everything here can also be earned by playing. Nothing is random. 💖",
		TextColor3 = Color3.fromRGB(220, 220, 235),
		LayoutOrder = 10,
		Size = UDim2.new(1, -20, 0, 20),
		Parent = content,
	})
end

local function styleTab()
	local rebirths = LocalPlayer:GetAttribute("Rebirths") or 0
	local pages = LocalPlayer:GetAttribute("PagesDone") or 0
	local owned = LocalPlayer:GetAttribute("OwnedCosmetics")
	local myPasses = passes()

	section("🎨 Colors — free!", 1)
	local colors = row(2, 70)
	local current = LocalPlayer:GetAttribute("SlimeColor")
	for i, c in Config.Colors do
		local locked = (c.Rebirths and rebirths < c.Rebirths) or (c.Pages and pages < c.Pages)
		local selected = typeof(current) == "Color3" and (current :: Color3):ToHex() == c.Color:ToHex()
		local b = make("TextButton", {
			Text = "",
			AutoButtonColor = false,
			LayoutOrder = i,
			BackgroundColor3 = c.Color,
			Size = UDim2.fromOffset(56, 56),
			Parent = colors,
		}, { corner(), stroke(if selected then Color3.fromRGB(255, 170, 40) else INK, if selected then 4.5 else 2.5) })
		if locked then
			text({ Text = "🔒", Size = UDim2.fromScale(0.5, 0.5), Position = UDim2.fromScale(0.25, 0.1), Parent = b })
			text({
				Text = if c.Rebirths then "🔁" .. c.Rebirths else "📖" .. c.Pages,
				TextColor3 = WHITE,
				Outline = 2,
				Size = UDim2.new(1, 0, 0, 16),
				Position = UDim2.new(0, 0, 1, -20),
				Parent = b,
			})
		end
		UIKit.squishy(b, function()
			if locked then
				UI.Toast(if c.Rebirths then ("Rebirth " .. c.Rebirths .. " time" .. (if c.Rebirths > 1 then "s" else "") .. " to unlock " .. c.Name .. "! 🔁") else ("Finish " .. c.Pages .. " book pages to unlock " .. c.Name .. "! 📖"), "info")
				return
			end
			ask("Equip", "Color", tostring(i))
			task.wait(0.1)
			render()
		end, Effects)
	end

	local function cosmeticRow(kind: string, title: string, order: number, list: { string }, defs)
		section(title, order)
		local r = row(order + 1, 186)
		local wearing = LocalPlayer:GetAttribute(if kind == "Skin" then "SlimeSkin" else "SlimeTrail")
		for i, id in list do
			local d = defs[id]
			local has = Config.HasCosmetic(kind, id, owned, myPasses, rebirths, pages)
			local label, grad, line
			if has then
				label, grad = if wearing == id then "WEARING" else "WEAR", if wearing == id then GOLD else BLUE
				line = if d.Free then "Free" else "Yours!"
			elseif d.Pass then
				label, grad, line = "Get VIP", GREY, "Comes with ⭐ VIP"
			elseif d.Pages then
				label, grad, line = "🔒 Locked", GREY, "Finish " .. d.Pages .. " book pages"
			elseif d.Daily then
				label, grad, line = "🔒 Locked", GREY, "Day 7 daily reward"
			else
				label, grad = priceText(d.ProductId or 0, d.Price or 0)
				line = "Yours forever"
			end
			card(r, i, {
				Emoji = d.Emoji,
				Name = d.Name,
				Line = line,
				Color = d.Color,
				Width = 124,
				Selected = wearing == id,
				Button = label,
				Grad = grad,
				OnTap = function()
					if has then
						ask("Equip", kind, id)
					elseif d.Pass then
						ask("Buy", "Pass", d.Pass)
					elseif d.ProductId then
						ask("Buy", kind, id)
					else
						UI.Toast(line .. " to unlock this! 🔒", "info")
					end
					task.wait(0.1)
					render()
				end,
			})
		end
	end
	cosmeticRow("Skin", "✨ Skins", 3, Config.SkinOrder, Config.Skins)
	cosmeticRow("Trail", "🌠 Trails", 5, Config.TrailOrder, Config.Trails)
end

local function fmtTime(s: number): string
	return string.format("%d:%02d", math.floor(s / 60), s % 60)
end

local function rewardLine(r): string
	if r.Minutes then
		return "+" .. Format.Money(Config.RewardMoney(LocalPlayer:GetAttribute("Income") or 0, LocalPlayer:GetAttribute("UnlockedWorlds"), r.Minutes, r.NextWorldShare or 0))
	elseif r.SizeBoost then
		return "🍄 " .. math.floor(r.SizeBoost / 60) .. " min"
	end
	return ""
end

local function giftsTab()
	local st = lastState or ask("Info")
	if not st then
		return
	end
	local due = st.DailyDue
	section(if due then "📅 Daily reward — ready!" else "📅 Daily reward — come back tomorrow for the next one", 1)
	local r1 = row(2, 186)
	local streak = st.DailyStreak or 0
	for day, reward in Config.Daily do
		local isToday = due == day
		local done = (due and day < due) or (not due and day <= streak)
		local line = rewardLine(reward)
		if reward.Trail then
			line ..= "\n+ ✨ Sparkle trail"
		end
		card(r1, day, {
			Emoji = reward.Emoji,
			Name = "Day " .. day,
			Line = line,
			Color = if isToday then Color3.fromRGB(255, 200, 60) else Color3.fromRGB(190, 200, 230),
			Width = 108,
			Selected = isToday,
			Button = if isToday then "CLAIM!" elseif done then "✅" else "🔒",
			Grad = if isToday then GREEN elseif done then GOLD else GREY,
			OnTap = function()
				if isToday and ask("ClaimDaily") then
					render()
				end
			end,
		})
	end
	section("🎁 Gifts for playing", 3)
	local r2 = row(4, 186)
	for i, g in Config.Gifts do
		local info = st.Gifts and st.Gifts[i] or { Claimed = false, Left = 9999 }
		local ready = not info.Claimed and info.Left <= 0
		card(r2, i, {
			Emoji = g.Emoji,
			Name = g.Minutes .. " min",
			Line = rewardLine(g.Reward),
			Color = if ready then Color3.fromRGB(120, 220, 140) else Color3.fromRGB(190, 200, 230),
			Width = 124,
			Selected = ready,
			Button = if info.Claimed then "✅" elseif ready then "OPEN!" else "⏳ " .. fmtTime(info.Left),
			Grad = if info.Claimed then GOLD elseif ready then GREEN else GREY,
			OnTap = function()
				if ready and ask("ClaimGift", i) then
					render()
				end
			end,
		})
	end
end

render = function()
	if not isOpen then
		return
	end
	clear()
	for name, b in tabButtons do
		local open = name == currentTab
		local st = b.Face:FindFirstChildOfClass("UIStroke")
		st.Thickness = if open then 4 else 3
		st.Color = if open then Color3.fromRGB(255, 255, 255) else INK
		b.Position = UDim2.fromOffset(b.Position.X.Offset, if open then 4 else 8)
	end
	storeBack.Visible = currentTab == "Store"
	jumpColumn.Visible = currentTab == "Store"
	content.ScrollBarImageColor3 = if currentTab == "Store" then WHITE else INK
	if currentTab == "Shop" then
		shopTab()
	elseif currentTab == "Store" then
		storeTab()
	elseif currentTab == "Style" then
		styleTab()
	else
		giftsTab()
	end
end

local function queueRender()
	if refreshQueued then
		return
	end
	refreshQueued = true
	task.delay(0.2, function()
		refreshQueued = false
		render()
	end)
end

-- ─── Open / close ────────────────────────────────────────────────────────────

function StoreController.Open(tab: string?)
	currentTab = tab or currentTab
	if not isOpen then
		isOpen = true
		UIKit.Opened("Store", StoreController.Close)
		panel.Visible = true
		panelPop.Scale = 0.6
		tween(panelPop, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
		Effects.PlaySound("Whoosh", nil, 0.5)
	end
	task.spawn(function()
		ask("Info")
		render()
	end)
end

function StoreController.Close()
	if not isOpen then
		return
	end
	isOpen = false
	UIKit.Closed("Store")
	tween(panelPop, 0.15, { Scale = 0.7 }).Completed:Once(function()
		if not isOpen then
			panel.Visible = false
		end
	end)
end

local function toggle(tab: string)
	if isOpen and currentTab == tab then
		StoreController.Close()
	else
		StoreController.Open(tab)
	end
end

-- the "!" on SHOP: a gift is ready (chime!) or you can afford an upgrade
local giftReady = false
local function refreshBadge()
	local ready = LocalPlayer:GetAttribute("DailyReady") == true
	if lastState and lastState.Gifts then
		for _, g in lastState.Gifts do
			if not g.Claimed and g.Left <= 0 then
				ready = true
			end
		end
	end
	local show = ready or Shop.CanAfford()
	if (ready and not giftReady) or (show and not giftBadge.Visible) then
		if ready and not giftReady then
			Effects.PlaySound("Chime", nil, 1)
		end
		local s = giftBadge:FindFirstChildOfClass("UIScale") or make("UIScale", { Parent = giftBadge })
		s.Scale = 1.6
		tween(s, 0.5, { Scale = 1 }, Enum.EasingStyle.Elastic)
	end
	giftReady = ready
	giftBadge.Visible = show
end

local function build()
	local gui = make("ScreenGui", { Name = "Store", ResetOnSpawn = false, DisplayOrder = 4, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = LocalPlayer:WaitForChild("PlayerGui") })
	local buttons = {
		{ "Shop", "🛒", "SHOP", Color3.fromRGB(255, 200, 110), Color3.fromRGB(245, 140, 60) },
		{ "Store", "💎", "STORE", Color3.fromRGB(120, 230, 255), Color3.fromRGB(40, 150, 235) },
		{ "Style", "🎨", "STYLE", Color3.fromRGB(255, 170, 220), Color3.fromRGB(235, 90, 170) },
		{ "Gifts", "🎁", "GIFTS", Color3.fromRGB(150, 240, 130), Color3.fromRGB(50, 185, 80) },
	}
	-- one SHOP button in the side menu opens the whole screen. Its "!" means a
	-- gift is ready (then it opens on Gifts) or you can afford an upgrade.
	local shopButton = UIKit.menuButton(1, "🛒", "SHOP", buttons[1][4], buttons[1][5], "B")
	UIKit.squishy(shopButton, function()
		if isOpen then
			StoreController.Close()
		else
			StoreController.Open(if giftReady then "Gifts" else "Shop")
		end
	end, Effects)
	giftBadge = UIKit.menuBadge(shopButton)

	local holder = make("Frame", {
		Name = "Holder",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.53),
		Size = UDim2.fromOffset(880, 520),
		ZIndex = 10,
		Parent = gui,
	})
	UIKit.fit(holder, 600, 960)
	local P = UIKit.panel(holder, {
		Top = Color3.fromRGB(255, 205, 110),
		Bottom = Color3.fromRGB(240, 130, 45),
		OnClose = StoreController.Close,
		Effects = Effects,
	})
	panel, panelPop = P.Panel, P.Pop
	-- the four section tabs sit in the banner (chunky buttons; the open one is lifted + outlined gold)
	for i, b in buttons do
		local tab, face = UIKit.chunky({
			Name = b[1] .. "Tab",
			Position = UDim2.fromOffset(22 + (i - 1) * 176, 8),
			Size = UDim2.fromOffset(166, 52),
			Top = b[4],
			Bottom = b[5],
			Lip = 6,
			Radius = UDim.new(0, 14),
			ZIndex = 2,
			Parent = panel,
		})
		UIKit.icon(b[2], { Size = UDim2.fromOffset(40, 40), Position = UDim2.fromOffset(8, 2), ZIndex = 2, Parent = face })
		text({ Text = b[3], TextColor3 = WHITE, Outline = 2.5, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, -58, 1, -14), Position = UDim2.fromOffset(52, 7), ZIndex = 2, Parent = face })
		UIKit.squishy(tab, function()
			StoreController.Open(b[1])
		end, Effects)
		tabButtons[b[1]] = tab
	end
	-- the 💎 Store section sits on a dark studded backdrop (like the big simulator shops)
	storeBack = make("Frame", {
		Name = "StoreBack",
		BackgroundColor3 = Color3.fromRGB(46, 46, 56),
		Position = UDim2.fromOffset(12, 72),
		Size = UDim2.new(1, -24, 1, -84),
		Visible = false,
		Parent = panel,
	}, { corner(14), stroke(INK, 3) })
	studs(storeBack, 0.25)
	-- jump buttons on the right of the panel: scroll straight to a section
	jumpColumn = make("Frame", {
		Name = "Jump",
		BackgroundTransparency = 1,
		Position = UDim2.new(1, 14, 0, 84),
		Size = UDim2.fromOffset(120, 360),
		Visible = false,
		Parent = panel,
	}, { make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }) })
	for i, j in { { "Featured", "crown" }, { "Money", "cash2" }, { "Passes", "speed" }, { "Boosts", "mushroom" } } do
		local b = make("TextButton", { Name = j[1] .. "Jump", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, LayoutOrder = i, Size = UDim2.fromOffset(120, 84), Parent = jumpColumn })
		UIKit.icon(j[2], { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 0), Size = UDim2.fromOffset(62, 58), Parent = b })
		text({ Text = string.upper(j[1]), TextColor3 = WHITE, Outline = 3, Size = UDim2.new(1, 0, 0, 26), Position = UDim2.fromOffset(0, 56), Parent = b })
		UIKit.squishy(b, function()
			jumpTo(j[1])
		end, Effects)
	end
	content = make("ScrollingFrame", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(20, 78),
		Size = UDim2.new(1, -40, 1, -92),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 6,
		Parent = panel,
	}, {
		make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
		make("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4) }),
	})
end

-- [⭐ VIP] in chat
local function chatTags()
	if TextChatService.ChatVersion ~= Enum.ChatVersion.TextChatService then
		return
	end
	TextChatService.OnIncomingMessage = function(message: TextChatMessage)
		local props = Instance.new("TextChatMessageProperties")
		local source = message.TextSource
		local player = source and Players:GetPlayerByUserId(source.UserId)
		if player and player:GetAttribute("Pass_VIP") then
			props.PrefixText = "<font color='#FFD24D'>[⭐ VIP]</font> " .. message.PrefixText
		end
		return props
	end
end

function StoreController.Init(controllers)
	Effects = controllers.EffectsController
	UI = controllers.UIController
	Shop = controllers.ShopController
end

function StoreController.Start()
	remote = Remotes.Get("StoreRequest")
	build()
	chatTags()
	-- live updates while the panel is open
	for _, attr in { "SlimeColor", "SlimeSkin", "SlimeTrail", "OwnedCosmetics", "AutoCashOff", "Rebirths", "PagesDone", "DailyReady" } do
		LocalPlayer:GetAttributeChangedSignal(attr):Connect(queueRender)
	end
	for key in Config.Passes do
		LocalPlayer:GetAttributeChangedSignal("Pass_" .. key):Connect(queueRender)
	end
	LocalPlayer:GetAttributeChangedSignal("DailyReady"):Connect(refreshBadge)
	LocalPlayer:GetAttributeChangedSignal("Money"):Connect(refreshBadge)
	-- gift countdowns + the badge
	task.spawn(function()
		local opened = false
		while true do
			task.wait(if isOpen and currentTab == "Gifts" then 1 else 10)
			ask("Info")
			refreshBadge()
			if isOpen and currentTab == "Gifts" then
				render()
			end
			-- a daily reward is waiting when you join: show it (once)
			if not opened and LocalPlayer:GetAttribute("DailyReady") and LocalPlayer:GetAttribute("DataLoaded") ~= nil then
				opened = true
				task.wait(3)
				if not UIKit.AnyOpen() then -- don't pop over something you're using
					StoreController.Open("Gifts")
				end
			end
		end
	end)
	ContextActionService:BindAction("SlimeGifts", function(_, state)
		if state == Enum.UserInputState.Begin and not UserInputService:GetFocusedTextBox() then
			toggle("Gifts")
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.G, Enum.KeyCode.DPadRight)
	ContextActionService:BindAction("SlimeShop", function(_, state)
		if state == Enum.UserInputState.Begin and not UserInputService:GetFocusedTextBox() then
			toggle("Shop")
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.B, Enum.KeyCode.ButtonL1)
end

return StoreController
