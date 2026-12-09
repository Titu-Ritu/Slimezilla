--[[
	PopupController (client) — celebration popups.

	  • NEW toy (Common, first time ever): a small "NEW!" card slides down
	    under the money counter with the toy's 3D picture and its $/s.
	  • NEW Treasure (Rare and up, first time) or a new world unlocked: a BIG
	    popup — the screen dims, rainbow rays spin, the toy turns in 3D, its
	    rarity banner stamps in, confetti and a fanfare. Tap to continue.
	Popups queue up so they never overlap.

	Server -> Discovered remote (objectId, rarity, value, worldId).
	Other controllers can call PopupController.Big({ Title, Subtitle, Color, Emoji | ObjectId }).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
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

local SMALL_TIME = 1.8
local BIG_TIME = 3.2

local PopupController = {}

local Effects
local gui: ScreenGui
local smallHolder: Frame
local bigHolder: Frame
local queue = {}
local running = false

-- ─── Small "NEW!" card ───────────────────────────────────────────────────────

local function showSmall(p)
	local card = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, -120),
		Size = UDim2.fromOffset(330, 78),
		BackgroundColor3 = WHITE,
		Parent = smallHolder,
	}, { corner(24), stroke(INK, 4), UIKit.gradient(WHITE, Color3.fromRGB(225, 240, 255)) })
	local tag = make("Frame", {
		Position = UDim2.fromOffset(-10, -12),
		Size = UDim2.fromOffset(70, 30),
		BackgroundColor3 = Color3.fromRGB(255, 90, 120),
		Rotation = -10,
		ZIndex = 3,
		Parent = card,
	}, { corner(12), stroke(INK, 2.5) })
	text({ Text = "NEW!", TextColor3 = WHITE, Size = UDim2.new(1, -10, 1, -6), Position = UDim2.fromOffset(5, 3), Outline = 2, ZIndex = 3, Parent = tag })
	local thumb = make("Frame", { BackgroundColor3 = Color3.fromRGB(240, 248, 255), Position = UDim2.fromOffset(10, 9), Size = UDim2.fromOffset(60, 60), Parent = card }, { corner(), stroke(INK, 2) })
	UIKit.thumbnail(thumb, p.ObjectId, 5, UDim2.fromScale(1, 1), UDim2.new(), true)
	text({ Text = string.upper(p.Title), TextColor3 = WHITE, Outline = 2.5, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, -96, 0, 30), Position = UDim2.fromOffset(82, 10), Parent = card })
	text({ Text = p.Subtitle, TextColor3 = Color3.fromRGB(70, 180, 90), TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, -96, 0, 22), Position = UDim2.fromOffset(82, 44), Parent = card })
	Effects.PlaySound("Pop", nil, 0.9)
	tween(card, 0.4, { Position = UDim2.new(0.5, 0, 0, 0) }, Enum.EasingStyle.Back)
	task.wait(SMALL_TIME)
	tween(card, 0.25, { Position = UDim2.new(0.5, 0, 0, -120) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	task.wait(0.25)
	card:Destroy()
end

-- ─── BIG popup ───────────────────────────────────────────────────────────────

local function showBig(p)
	local color = p.Color or UIKit.GOLD
	local root = make("TextButton", { -- the whole screen: tap to continue
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Parent = bigHolder,
	})
	tween(root, 0.25, { BackgroundTransparency = 0.45 })
	local center = make("Frame", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.48),
		Size = UDim2.fromOffset(520, 520),
		Parent = root,
	})
	UIKit.fit(center, 700)
	local pop = make("UIScale", { Scale = 0.2, Parent = make("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = center }) })
	local stage = pop.Parent

	-- spinning rays
	local rays = make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromOffset(10, 10), Parent = stage })
	for i = 0, 11 do
		-- a frame turns around its own middle, so each ray is a full-length arm
		-- centred on the bubble with the visible beam in its top half
		local arm = make("Frame", {
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(44, 540),
			Rotation = i * 30,
			Parent = rays,
		})
		make("Frame", {
			Size = UDim2.fromScale(1, 0.5),
			BackgroundColor3 = if i % 2 == 0 then color else color:Lerp(WHITE, 0.6),
			BackgroundTransparency = 0.3,
			Parent = arm,
		}, { make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.15), NumberSequenceKeypoint.new(1, 0.5) }), Rotation = 90 }) })
	end
	local spin = RunService.RenderStepped:Connect(function(dt)
		rays.Rotation += dt * 25
	end)

	-- the toy (spinning 3D) or a big emoji, in a glowing bubble
	local bubble = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.42),
		Size = UDim2.fromOffset(220, 220),
		BackgroundColor3 = WHITE,
		Parent = stage,
	}, { corner(), make("UIStroke", { Color = color, Thickness = 8 }), UIKit.gradient(WHITE, color:Lerp(WHITE, 0.55)) })
	if p.ObjectId then
		UIKit.thumbnail(bubble, p.ObjectId, 5, UDim2.fromScale(0.9, 0.9), UDim2.fromScale(0.05, 0.05), true)
	else
		UIKit.icon(p.Emoji or "🎉", { Size = UDim2.fromScale(0.7, 0.7), Position = UDim2.fromScale(0.15, 0.15), Parent = bubble })
	end

	-- banner + texts
	local banner = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.72),
		Size = UDim2.fromOffset(420, 64),
		BackgroundColor3 = color,
		Rotation = -3,
		Parent = stage,
	}, { corner(20), stroke(INK, 4), UIKit.gradient(color:Lerp(WHITE, 0.25), color) })
	text({ Text = p.Title, TextColor3 = WHITE, Size = UDim2.new(1, -24, 1, -12), Position = UDim2.fromOffset(12, 6), Outline = 3.5, Parent = banner })
	text({ Text = p.Subtitle or "", TextColor3 = WHITE, Size = UDim2.new(1, 0, 0, 34), Position = UDim2.fromScale(0, 0.8), Outline = 3, Body = true, Parent = stage })
	text({ Text = "TAP TO CONTINUE", TextColor3 = Color3.fromRGB(230, 230, 240), Size = UDim2.new(1, 0, 0, 18), Position = UDim2.fromScale(0, 0.89), Outline = 2, Parent = stage })

	tween(pop, 0.5, { Scale = 1 }, Enum.EasingStyle.Back)
	Effects.PlaySound("Fanfare", nil, 0.9)
	task.delay(0.15, function()
		UIKit.confetti(root, UDim2.fromScale(0.5, 0.42), 40)
	end)

	local done = false
	root.Activated:Connect(function()
		done = true
	end)
	local t0 = os.clock()
	while not done and os.clock() - t0 < BIG_TIME do
		task.wait(0.05)
	end
	tween(pop, 0.2, { Scale = 0.3 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
	tween(root, 0.2, { BackgroundTransparency = 1 })
	task.wait(0.2)
	spin:Disconnect()
	root:Destroy()
end

-- ─── Queue ───────────────────────────────────────────────────────────────────

local function pump()
	if running then
		return
	end
	running = true
	task.spawn(function()
		while #queue > 0 do
			local p = table.remove(queue, 1)
			if p.Big then
				showBig(p)
			else
				showSmall(p)
			end
		end
		running = false
	end)
end

function PopupController.Big(p)
	p.Big = true
	table.insert(queue, p)
	pump()
end

function PopupController.Small(p)
	table.insert(queue, p)
	pump()
end

local function onDiscovered(objectId: string, rarity: string?, value: number?, _worldId: string?)
	local def = EconomyConfig.Objects[objectId]
	if not def then
		return
	end
	local name = TreasureConfig.FullName(def.DisplayName, rarity)
	local perSecond = "+" .. Format.Money(value or def.Value) .. "/s on a pad"
	if TreasureConfig.IsTreasure(rarity) then
		local r = TreasureConfig.Get(rarity)
		PopupController.Big({
			Title = (r.Emoji or "✨") .. " NEW " .. string.upper(r.DisplayName) .. "!",
			Subtitle = name .. "  •  " .. perSecond,
			Color = r.Color,
			ObjectId = objectId,
		})
	else
		PopupController.Small({ Title = def.DisplayName, Subtitle = perSecond, ObjectId = objectId })
	end
end

function PopupController.Init(controllers)
	Effects = controllers.EffectsController
end

function PopupController.Start()
	gui = make("ScreenGui", { Name = "Popups", ResetOnSpawn = false, DisplayOrder = 9, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = LocalPlayer:WaitForChild("PlayerGui") })
	smallHolder = make("Frame", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 172),
		Size = UDim2.fromOffset(340, 100),
		Parent = gui,
	})
	UIKit.fit(smallHolder, UIKit.HUD_HEIGHT)
	bigHolder = make("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = gui })
	Remotes.Get("Discovered").OnClientEvent:Connect(onDiscovered)
end

return PopupController
