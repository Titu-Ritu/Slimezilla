--[[
	SizeMeterController (client) — the size meter and the 💪 / 💨 stat counters.

	  • Size meter (TOP-MIDDLE, only while you're out in a world — it slides away
	    at the Lab): a little slime face in your color, your size ticking up and
	    bouncing when you grow, and a bar toward the NEXT toy you'll be big enough
	    to eat in this world, with its 3D picture ("Next: Teddy Bear").
	    When you can eat everything here it turns gold.
	  • 💪 STRENGTH and 💨 SPEED counters (bottom-left stats stack, money in the
	    middle): your trained stats with what they do ("x1.50 size", "x1.25 speed").
	    They bounce every time training adds to them.
	Reads player attributes SlimeSize, SlimeColor, World, AtLab, Strength, SpeedStat.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EconomyConfig = require(Shared.Config.EconomyConfig)
local Format = require(Shared.Format)
local UIKit = require(script.Parent.Parent:WaitForChild("UIKit"))

local LocalPlayer = Players.LocalPlayer
local make, text, corner, stroke, tween = UIKit.make, UIKit.text, UIKit.corner, UIKit.stroke, UIKit.tween
local INK, WHITE = UIKit.INK, UIKit.WHITE

local SizeMeterController = {}

local Effects
local sizeLabel: TextLabel
local nextLabel: TextLabel
local fill: Frame
local fillGradient: UIGradient
local blob: Frame
local pop: UIScale
local thumbHolder: Frame
local meterHolder: Frame
local meterShown = true
local stats = {} -- [attr] = { Value, Sub, Pop, Last }
local sizeValue = Instance.new("NumberValue")
local lastSize = 0
local lastNextId: string? = nil

local function formatSize(n: number): string
	if n < 1000 then
		return string.format("%.1f", n)
	end
	return Format.Short(n)
end

-- Toys in this world sorted by size: what's the next one you can't eat yet?
local function nextGoal(worldId: string, mySize: number)
	local list = {}
	for id, def in EconomyConfig.Objects do
		if def.World == worldId and (def.SpawnWeight or 0) > 0 then
			table.insert(list, { Id = id, Name = def.DisplayName, Need = def.Size / EconomyConfig.Absorb.SizeRatio })
		end
	end
	table.sort(list, function(a, b)
		return a.Need < b.Need
	end)
	local prevNeed = EconomyConfig.BaseSize(worldId, LocalPlayer:GetAttribute("StartSizeMult"))
	for _, o in list do
		if o.Need > mySize then
			return o, math.min(prevNeed, mySize)
		end
		prevNeed = o.Need
	end
	return nil, prevNeed
end

-- remove the old picture (but keep the bubble's rounded corner + outline)
local function clearThumb()
	for _, c in thumbHolder:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
end

local function refreshGoal()
	local size = LocalPlayer:GetAttribute("SlimeSize") or EconomyConfig.Slime.StartSize
	local worldId = LocalPlayer:GetAttribute("World") or "Bedroom"
	local goal, from = nextGoal(worldId, size)
	if goal then
		local p = math.clamp((size - from) / math.max(goal.Need - from, 0.001), 0, 1)
		tween(fill, 0.4, { Size = UDim2.new(math.max(p, 0.04), 0, 1, 0) }, Enum.EasingStyle.Back)
		fillGradient.Color = ColorSequence.new(Color3.fromRGB(140, 240, 120), Color3.fromRGB(60, 200, 110))
		nextLabel.Text = "Next: " .. goal.Name .. " (" .. formatSize(goal.Need) .. ")"
		if goal.Id ~= lastNextId then
			lastNextId = goal.Id
			clearThumb()
			UIKit.thumbnail(thumbHolder, goal.Id, 3, UDim2.fromScale(0.78, 0.78), UDim2.fromScale(0.11, 0.11), true)
		end
	else
		tween(fill, 0.4, { Size = UDim2.fromScale(1, 1) })
		fillGradient.Color = ColorSequence.new(Color3.fromRGB(255, 230, 110), Color3.fromRGB(255, 170, 40))
		nextLabel.Text = "You can eat EVERYTHING here! 🌟"
		lastNextId = nil
		clearThumb()
		text({ Text = "🌍", Size = UDim2.fromScale(1, 1), Parent = thumbHolder })
	end
end

local function refreshSize()
	local size = LocalPlayer:GetAttribute("SlimeSize") or EconomyConfig.Slime.StartSize
	tween(sizeValue, 0.5, { Value = size })
	if size > lastSize + 0.01 and lastSize > 0 then
		pop.Scale = 1.12
		tween(pop, 0.45, { Scale = 1 }, Enum.EasingStyle.Elastic)
		blob.Size = UDim2.fromOffset(62, 54)
		tween(blob, 0.4, { Size = UDim2.fromOffset(56, 56) }, Enum.EasingStyle.Elastic)
	end
	lastSize = size
	refreshGoal()
end

local function refreshColor()
	blob.BackgroundColor3 = LocalPlayer:GetAttribute("SlimeColor") or EconomyConfig.Slime.DefaultColor
end

-- A 💪 / 💨 counter pill in the bottom-left stack
local function statPill(attr: string, order: number, emoji: string, word: string, top: Color3, bottom: Color3, accent: Color3, sub: (number) -> string)
	local pill = UIKit.StatPill(order, { Word = word, Emoji = emoji, Top = top, Bottom = bottom, Accent = accent, Compact = true })
	local st = { Last = nil }
	stats[attr] = st
	local function refresh()
		local n = LocalPlayer:GetAttribute(attr) or 0
		pill.Value.Text = Format.Short(n)
		pill.Sub.Text = sub(n)
		if st.Last and n > st.Last then
			pill.Pop.Scale = 1.1
			tween(pill.Pop, 0.4, { Scale = 1 }, Enum.EasingStyle.Elastic)
		end
		st.Last = n
	end
	LocalPlayer:GetAttributeChangedSignal(attr):Connect(refresh)
	refresh()
end

-- top-middle size meter: only out in a world, never at the Lab
local function refreshMeterVisible()
	local show = not LocalPlayer:GetAttribute("AtLab")
	if show == meterShown then
		return
	end
	meterShown = show
	if show then
		meterHolder.Visible = true
		tween(meterHolder, 0.45, { Position = UDim2.new(0.5, 0, 0, 8) }, Enum.EasingStyle.Back)
	else
		tween(meterHolder, 0.3, { Position = UDim2.new(0.5, 0, 0, -140) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		task.delay(0.3, function()
			if not meterShown then
				meterHolder.Visible = false
			end
		end)
	end
end

local function build()
	local gui = make("ScreenGui", { Name = "SizeMeter", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = LocalPlayer:WaitForChild("PlayerGui") })
	local holder = make("Frame", {
		Name = "Size",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 8),
		Size = UDim2.fromOffset(330, 92),
		Parent = gui,
	})
	UIKit.fit(holder, UIKit.HUD_HEIGHT)
	meterHolder = holder
	local card = make("Frame", {
		BackgroundColor3 = WHITE,
		Size = UDim2.fromScale(1, 1),
		Parent = holder,
	}, { corner(28), UIKit.gradient(Color3.fromRGB(130, 230, 120), Color3.fromRGB(30, 150, 75)), stroke(INK, 4) })
	pop = make("UIScale", { Parent = card })
	make("Frame", { BackgroundColor3 = WHITE, BackgroundTransparency = 0.75, Size = UDim2.new(1, -40, 0, 18), Position = UDim2.fromOffset(20, 5), Parent = card }, { corner() }) -- shine

	-- slime face in your color
	blob = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromOffset(40, 70),
		Size = UDim2.fromOffset(56, 56),
		BackgroundColor3 = EconomyConfig.Slime.DefaultColor,
		Parent = card,
	}, { corner(), stroke(INK, 3) })
	make("Frame", { BackgroundColor3 = WHITE, BackgroundTransparency = 0.5, Size = UDim2.fromScale(0.36, 0.2), Position = UDim2.fromScale(0.16, 0.12), Parent = blob }, { corner() })
	for _, x in { 0.32, 0.6 } do
		make("Frame", { BackgroundColor3 = INK, Size = UDim2.fromScale(0.13, 0.22), Position = UDim2.fromScale(x, 0.38), Parent = blob }, { corner() })
	end
	make("Frame", { BackgroundColor3 = Color3.fromRGB(255, 140, 170), Size = UDim2.fromScale(0.16, 0.08), Position = UDim2.fromScale(0.42, 0.66), Parent = blob }, { corner() })

	UIKit.text({ Text = "SIZE", TextColor3 = Color3.fromRGB(255, 240, 150), Outline = 2, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.fromOffset(60, 18), Position = UDim2.fromOffset(78, 7), Parent = card })
	sizeLabel = UIKit.text({ Text = "3.0", TextColor3 = WHITE, Outline = 3, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.fromOffset(160, 32), Position = UDim2.fromOffset(78, 25), Parent = card })

	-- progress bar toward the next toy
	local bar = make("Frame", {
		BackgroundColor3 = Color3.fromRGB(25, 70, 45),
		Position = UDim2.fromOffset(78, 59),
		Size = UDim2.new(1, -150, 0, 16),
		Parent = card,
	}, { corner(), stroke(INK, 2.5) })
	fill = make("Frame", { BackgroundColor3 = WHITE, Size = UDim2.fromScale(0.1, 1), Parent = bar }, { corner() })
	fillGradient = UIKit.gradient(Color3.fromRGB(255, 245, 140), Color3.fromRGB(255, 190, 40))
	fillGradient.Rotation = 0
	fillGradient.Parent = fill
	nextLabel = text({
		Text = "",
		TextColor3 = WHITE,
		Outline = 1.5,
		Body = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		Size = UDim2.new(1, -150, 0, 13),
		Position = UDim2.fromOffset(78, 77),
		Parent = card,
	})
	-- 3D picture of the next toy, in a little bubble on the right
	thumbHolder = make("Frame", {
		BackgroundColor3 = WHITE,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(62, 62),
		Parent = card,
	}, { corner(), stroke(INK, 3), UIKit.gradient(WHITE, Color3.fromRGB(215, 240, 255)) })

	sizeValue.Changed:Connect(function(v)
		sizeLabel.Text = formatSize(v)
	end)

	-- 💪 / 💨 counters in the bottom-left stack (money sits between them)
	statPill("Strength", 1, "💪", "STRENGTH", Color3.fromRGB(255, 190, 120), Color3.fromRGB(240, 120, 60), Color3.fromRGB(220, 110, 50), function(n)
		return string.format("x%.2f size", EconomyConfig.StrengthSizeMult(n))
	end)
	statPill("SpeedStat", 3, "💨", "SPEED", Color3.fromRGB(110, 175, 255), Color3.fromRGB(40, 105, 225), Color3.fromRGB(70, 130, 210), function(n)
		return string.format("x%.2f speed", EconomyConfig.SpeedStatMult(n))
	end)
end

function SizeMeterController.Init(controllers)
	Effects = controllers.EffectsController
end

function SizeMeterController.Start()
	build()
	lastSize = LocalPlayer:GetAttribute("SlimeSize") or 0
	sizeValue.Value = lastSize
	sizeLabel.Text = formatSize(lastSize)
	refreshColor()
	refreshGoal()
	LocalPlayer:GetAttributeChangedSignal("SlimeSize"):Connect(refreshSize)
	LocalPlayer:GetAttributeChangedSignal("World"):Connect(refreshGoal)
	LocalPlayer:GetAttributeChangedSignal("StartSizeMult"):Connect(refreshGoal)
	LocalPlayer:GetAttributeChangedSignal("SlimeColor"):Connect(refreshColor)
	LocalPlayer:GetAttributeChangedSignal("AtLab"):Connect(refreshMeterVisible)
	refreshMeterVisible()
end

return SizeMeterController
