--[[
	BookController (client) — Step 9: the 📖 collection book (BOOK button in the side menu).

	  • One page per world (tabs on the left). Every toy of that world has a card:
	    found = its 3D picture + name, not found yet = a dark "???" silhouette.
	    Five little gems show which rarities you've found (Common → Mythic).
	  • Find every toy on a page (any rarity) = page complete: +10% money forever
	    (the server works it out: RebirthManager, attribute PagesDone).
	  • A "NEW" badge bounces on the button when you've found something new.
	Key: K (gamepad: D-pad up). Data: BookRequest remote.
]]

local Players = game:GetService("Players")
local ContextActionService = game:GetService("ContextActionService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EconomyConfig = require(Shared.Config.EconomyConfig)
local TreasureConfig = require(Shared.Config.TreasureConfig)
local Format = require(Shared.Format)
local Remotes = require(Shared.Remotes)
local UIKit = require(script.Parent.Parent:WaitForChild("UIKit"))

local LocalPlayer = Players.LocalPlayer
local make, text, corner, stroke, tween = UIKit.make, UIKit.text, UIKit.corner, UIKit.stroke, UIKit.tween
local INK, WHITE = UIKit.INK, UIKit.WHITE

local BookController = {}

local Effects
local remote: RemoteFunction
local gui: ScreenGui
local panel: Frame
local panelPop: UIScale
local tabs: ScrollingFrame
local grid: ScrollingFrame
local pageTitle: TextLabel
local pageInfo: TextLabel
local barFill: Frame
local badge: TextLabel
local isOpen = false
local currentWorld = "Bedroom"
local found: { [string]: { [string]: boolean } } = {} -- [objectId][rarity]
local seenCount = 0

local function unlocked(worldId: string): boolean
	return worldId == "Bedroom" or table.find(string.split(LocalPlayer:GetAttribute("UnlockedWorlds") or "", ","), worldId) ~= nil
end

local function pageProgress(worldId: string): (number, number)
	local page = EconomyConfig.BookPage(worldId)
	local n = 0
	for _, id in page do
		if found[id] then
			n += 1
		end
	end
	return n, #page
end

local function clear(frame: Instance)
	for _, c in frame:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
end

local function card(id: string, order: number)
	local def = EconomyConfig.Objects[id]
	local got = found[id]
	local best = "Common"
	for _, r in TreasureConfig.Order do
		if got and got[r] then
			best = r
		end
	end
	local color = if got then TreasureConfig.Get(best).Color else Color3.fromRGB(150, 140, 180)
	local frame = make("Frame", {
		Name = id,
		LayoutOrder = order,
		BackgroundColor3 = WHITE,
		Parent = grid,
	}, { corner(18), stroke(if got then INK else Color3.fromRGB(150, 140, 185), 3), UIKit.gradient(WHITE, color:Lerp(WHITE, 0.5)) })
	local vp = UIKit.thumbnail(frame, id, 5, UDim2.new(1, -10, 0, 78), UDim2.fromOffset(5, 4), got ~= nil)
	if not got then
		vp.ImageColor3 = Color3.fromRGB(45, 35, 70) -- silhouette
		text({ Text = "?", TextColor3 = WHITE, TextTransparency = 0.2, Size = UDim2.fromOffset(40, 40), Position = UDim2.new(0.5, -20, 0, 24), Parent = frame })
	end
	text({ Text = if got then string.upper(def.DisplayName) else "???", TextColor3 = WHITE, Outline = 2, Size = UDim2.new(1, -10, 0, 19), Position = UDim2.fromOffset(5, 83), Parent = frame })
	text({
		Text = if def.Signature then "🌈 Mythic only" else ("+" .. Format.Money(def.Value) .. "/s"),
		TextColor3 = if def.Signature then Color3.fromRGB(200, 80, 170) else Color3.fromRGB(60, 150, 80),
		Size = UDim2.new(1, -10, 0, 14),
		Position = UDim2.fromOffset(5, 103),
		Parent = frame,
	})
	-- rarity gems
	local row = make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -10, 0, 14), Position = UDim2.fromOffset(5, 121), Parent = frame }, {
		make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	for i, r in TreasureConfig.Order do
		local has = got and got[r]
		make("Frame", {
			LayoutOrder = i,
			Size = UDim2.fromOffset(13, 13),
			Rotation = 45,
			BackgroundColor3 = if has then TreasureConfig.Get(r).Color else Color3.fromRGB(220, 215, 235),
			Parent = row,
		}, { corner(3), stroke(if has then INK else Color3.fromRGB(190, 184, 214), 1.5) })
	end
end

local function showPage(worldId: string)
	currentWorld = worldId
	local w = EconomyConfig.World(worldId)
	local n, total = pageProgress(worldId)
	local done = n >= total and total > 0
	pageTitle.Text = (w and w.Emoji or "") .. " " .. (w and w.DisplayName or worldId) .. (if done then "  ✅" else "")
	pageInfo.Text = if done
		then string.format("Page complete! +%d%% money forever 🎉", math.floor(EconomyConfig.Book.PageBonus * 100 + 0.5))
		else string.format("%d / %d found  —  find them all for +%d%% money forever!", n, total, math.floor(EconomyConfig.Book.PageBonus * 100 + 0.5))
	pageInfo.TextColor3 = if done then Color3.fromRGB(50, 160, 80) else Color3.fromRGB(110, 100, 140)
	tween(barFill, 0.35, { Size = UDim2.fromScale(if total > 0 then n / total else 0, 1) })
	clear(grid)
	for i, id in EconomyConfig.BookPage(worldId) do
		card(id, i)
	end
	for _, b in tabs:GetChildren() do
		if b:IsA("GuiButton") then
			b.UIStroke.Thickness = if b.Name == worldId then 4 else 2
			b.UIStroke.Color = if b.Name == worldId then Color3.fromRGB(255, 170, 40) else INK
		end
	end
end

local function buildTabs()
	clear(tabs)
	for i, w in EconomyConfig.Worlds do
		local n, total = pageProgress(w.Id)
		local open = unlocked(w.Id)
		local b = make("TextButton", {
			Name = w.Id,
			Text = "",
			AutoButtonColor = false,
			LayoutOrder = i,
			BackgroundColor3 = if n >= total and total > 0 then Color3.fromRGB(190, 240, 190) elseif open then WHITE else Color3.fromRGB(225, 220, 238),
			Size = UDim2.fromOffset(64, 56),
			Parent = tabs,
		}, { corner(16), stroke(INK, 3) })
		UIKit.icon(if open or n > 0 then w.Emoji else "🔒", { Size = UDim2.fromOffset(34, 30), Position = UDim2.fromOffset(15, 3), Parent = b })
		text({ Text = n .. "/" .. total, TextColor3 = Color3.fromRGB(110, 100, 140), Size = UDim2.fromOffset(56, 16), Position = UDim2.fromOffset(4, 36), Parent = b })
		UIKit.squishy(b, function()
			showPage(w.Id)
		end, Effects)
	end
end

local function refresh()
	local ok, result = pcall(remote.InvokeServer, remote)
	if not ok or type(result) ~= "table" then
		return
	end
	found = {}
	for _, key in result.Found or {} do
		local id, rarity = string.match(key, "^([^|]+)|(.+)$")
		if id then
			found[id] = found[id] or {}
			found[id][rarity] = true
		end
	end
	buildTabs()
	showPage(currentWorld)
end

function BookController.Open()
	if isOpen then
		return
	end
	isOpen = true
	UIKit.Opened("Book", BookController.Close)
	seenCount = LocalPlayer:GetAttribute("DiscoveredCount") or 0
	badge.Visible = false
	local world = LocalPlayer:GetAttribute("World")
	if world and EconomyConfig.World(world) then
		currentWorld = world
	end
	panel.Visible = true
	panelPop.Scale = 0.6
	tween(panelPop, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
	Effects.PlaySound("Whoosh", nil, 0.5)
	task.spawn(refresh)
end

function BookController.Close()
	if not isOpen then
		return
	end
	isOpen = false
	UIKit.Closed("Book")
	tween(panelPop, 0.15, { Scale = 0.7 }).Completed:Once(function()
		if not isOpen then
			panel.Visible = false
		end
	end)
end

function BookController.Toggle()
	if isOpen then
		BookController.Close()
	else
		BookController.Open()
	end
end

local function build()
	gui = make("ScreenGui", { Name = "Book", ResetOnSpawn = false, DisplayOrder = 4, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = LocalPlayer:WaitForChild("PlayerGui") })
	-- the BOOK button in the side menu
	local button = UIKit.menuButton(4, "📖", "BOOK", Color3.fromRGB(140, 210, 255), Color3.fromRGB(60, 140, 235), "K")
	UIKit.squishy(button, BookController.Toggle, Effects)
	badge = UIKit.menuBadge(button, "NEW")

	local holder = make("Frame", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.53),
		Size = UDim2.fromOffset(820, 500),
		ZIndex = 10,
		Parent = gui,
	})
	UIKit.fit(holder, 590, 900)
	local P = UIKit.panel(holder, {
		Title = "TOY COLLECTION",
		Icon = "book",
		Top = Color3.fromRGB(120, 200, 255),
		Bottom = Color3.fromRGB(40, 110, 230),
		OnClose = BookController.Close,
		Effects = Effects,
	})
	panel, panelPop = P.Panel, P.Pop

	tabs = make("ScrollingFrame", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(14, 80),
		Size = UDim2.new(0, 82, 1, -94),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 5,
		Parent = panel,
	}, {
		make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
		make("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4) }),
	})
	pageTitle = text({ Text = "", TextColor3 = WHITE, Outline = 2.5, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, -130, 0, 30), Position = UDim2.fromOffset(108, 78), Parent = panel })
	pageInfo = text({ Text = "", TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, -130, 0, 16), Position = UDim2.fromOffset(108, 110), Parent = panel })
	local bar = make("Frame", {
		BackgroundColor3 = Color3.fromRGB(225, 222, 240),
		Size = UDim2.new(1, -130, 0, 12),
		Position = UDim2.fromOffset(108, 130),
		Parent = panel,
	}, { corner(), stroke(INK, 2) })
	barFill = make("Frame", { BackgroundColor3 = WHITE, Size = UDim2.fromScale(0, 1), Parent = bar }, {
		corner(),
		UIKit.gradient(Color3.fromRGB(140, 240, 120), Color3.fromRGB(40, 190, 90)),
	})
	grid = make("ScrollingFrame", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(104, 150),
		Size = UDim2.new(1, -118, 1, -164),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 6,
		Parent = panel,
	}, {
		make("UIGridLayout", { CellSize = UDim2.fromOffset(108, 142), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
		make("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4) }),
	})
end

function BookController.Init(controllers)
	Effects = controllers.EffectsController
end

function BookController.Start()
	remote = Remotes.Get("BookRequest")
	build()
	seenCount = LocalPlayer:GetAttribute("DiscoveredCount") or 0
	local loaded = false
	task.delay(8, function()
		loaded = true -- the first burst is your save loading, not new finds
		seenCount = LocalPlayer:GetAttribute("DiscoveredCount") or 0
	end)
	LocalPlayer:GetAttributeChangedSignal("DiscoveredCount"):Connect(function()
		local n = LocalPlayer:GetAttribute("DiscoveredCount") or 0
		if isOpen then
			seenCount = n
			task.spawn(refresh)
		elseif loaded and n > seenCount then
			badge.Visible = true
			local s = badge:FindFirstChildOfClass("UIScale") or make("UIScale", { Parent = badge })
			s.Scale = 1.5
			tween(s, 0.5, { Scale = 1 }, Enum.EasingStyle.Elastic)
		end
	end)
	ContextActionService:BindAction("SlimeBook", function(_, state)
		if state == Enum.UserInputState.Begin and not UserInputService:GetFocusedTextBox() then
			BookController.Toggle()
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.K, Enum.KeyCode.DPadUp)
end

return BookController
