--[[
	WorldPickerController (client) — the "Pick a world" panel.

	Opens when you step into the Plaza portal (OpenWorlds). One card per world:
	its emoji, name, Guardian, how big things are there, and either GO
	(unlocked) or 🔒 its price. Tapping asks the server (TravelRequest), which
	buys the world if needed and sends you there.
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UIKit = require(script.Parent.Parent:WaitForChild("UIKit"))
local Remotes = require(Shared.Remotes)
local Format = require(Shared.Format)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local GuardianConfig = require(Shared.Config.GuardianConfig)

local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

local FONT = Enum.Font.FredokaOne
local INK = Color3.fromRGB(40, 30, 60)
local WHITE = Color3.new(1, 1, 1)

-- a soft card color per world
local TINTS = {
	Bedroom = Color3.fromRGB(205, 188, 255), Kitchen = Color3.fromRGB(255, 226, 170), Backyard = Color3.fromRGB(170, 230, 150),
	ToyStore = Color3.fromRGB(255, 190, 220), Town = Color3.fromRGB(180, 215, 255), ThemePark = Color3.fromRGB(255, 205, 150),
	City = Color3.fromRGB(190, 200, 230), DinoIsland = Color3.fromRGB(190, 230, 160), CandyPlanet = Color3.fromRGB(255, 180, 230),
	Space = Color3.fromRGB(170, 150, 240),
}

local WorldPicker = {}

local Effects
local UI
local Popups
local UIKit_GOLD = Color3.fromRGB(255, 200, 50)
local remote: RemoteFunction
local panel: Frame
local pop: UIScale
local fitScale: UIScale
local grid: ScrollingFrame
local isOpen = false
local busy = false

local function make(className: string, props: { [string]: any }, children: { Instance }?): any
	local inst: any = Instance.new(className)
	for k, val in props do
		if k ~= "Parent" then
			inst[k] = val
		end
	end
	for _, child in children or {} do
		child.Parent = inst
	end
	if props.Parent then
		inst.Parent = props.Parent
	end
	return inst
end

local function corner(r: number)
	return make("UICorner", { CornerRadius = UDim.new(0, r) })
end

local function text(props)
	props.BackgroundTransparency = 1
	props.Font = FONT
	props.TextScaled = true
	props.TextColor3 = props.TextColor3 or INK
	return make("TextLabel", props)
end

local function tween(inst: Instance, time: number, props, style: Enum.EasingStyle?)
	local t = TweenService:Create(inst, TweenInfo.new(time, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props)
	t:Play()
	return t
end

local function squishy(button: GuiButton, onActivate: () -> ())
	local scale = make("UIScale", { Parent = button })
	button.MouseButton1Down:Connect(function()
		tween(scale, 0.08, { Scale = 0.92 })
	end)
	button.MouseButton1Up:Connect(function()
		tween(scale, 0.3, { Scale = 1 }, Enum.EasingStyle.Elastic)
	end)
	button.MouseLeave:Connect(function()
		tween(scale, 0.15, { Scale = 1 })
	end)
	button.Activated:Connect(function()
		Effects.PlaySound("Click")
		onActivate()
	end)
end

local function unlockedSet(): { [string]: boolean }
	local set = { Bedroom = true }
	for id in string.gmatch(LocalPlayer:GetAttribute("UnlockedWorlds") or "", "[^,]+") do
		set[id] = true
	end
	return set
end

local refresh

local function travel(worldId: string)
	if busy then
		return
	end
	busy = true
	local wasUnlocked = unlockedSet()[worldId] == true
	local ok, result = pcall(remote.InvokeServer, remote, worldId)
	busy = false
	if ok and type(result) == "table" then
		if result.Ok then
			WorldPicker.Close()
			local def = EconomyConfig.World(worldId)
			if not wasUnlocked and def and Popups then
				Popups.Big({
					Title = string.upper(def.DisplayName) .. " UNLOCKED!",
					Subtitle = "Everything here is " .. def.Scale .. "x bigger. Go get it!",
					Color = TINTS[worldId] and TINTS[worldId]:Lerp(Color3.new(0, 0, 0), 0.15) or UIKit_GOLD,
					Emoji = def.Emoji,
				})
			end
			return
		end
		if result.Error then
			UI.Toast(result.Error, "warn")
		end
	end
	if isOpen then
		refresh()
	end
end

local function card(def, order: number, unlocked: boolean, money: number)
	local tint = TINTS[def.Id] or Color3.fromRGB(220, 220, 240)
	local here = LocalPlayer:GetAttribute("World") == def.Id
	local b = make("TextButton", {
		Name = def.Id,
		Text = "",
		AutoButtonColor = false,
		LayoutOrder = order,
		BackgroundColor3 = WHITE,
		Parent = grid,
	}, {
		corner(20),
		make("UIStroke", { Color = if here then Color3.fromRGB(255, 200, 40) else INK, Thickness = if here then 5 else 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
		make("UIGradient", { Color = ColorSequence.new(WHITE, tint), Rotation = 90 }),
	})
	text({ Text = def.Emoji or "🌍", Size = UDim2.new(1, 0, 0, 52), Position = UDim2.fromOffset(0, 6), Parent = b })
	UIKit.text({ Text = string.upper(def.DisplayName), TextColor3 = WHITE, Outline = 2.5, Size = UDim2.new(1, -12, 0, 26), Position = UDim2.fromOffset(6, 58), Parent = b })
	local g = GuardianConfig.Guardians[def.Id]
	text({
		Text = if g then (g.Emoji .. " " .. g.DisplayName) else "",
		TextColor3 = Color3.fromRGB(110, 90, 140),
		Size = UDim2.new(1, -12, 0, 16),
		Position = UDim2.fromOffset(6, 86),
		Parent = b,
	})
	text({
		Text = if def.Scale == 1 then "Start here!" else ("Everything " .. def.Scale .. "x bigger"),
		TextColor3 = Color3.fromRGB(110, 90, 140),
		Size = UDim2.new(1, -12, 0, 14),
		Position = UDim2.fromOffset(6, 104),
		Parent = b,
	})
	local prev = EconomyConfig.PreviousWorld(def.Id)
	local inOrder = prev == nil or unlockedSet()[prev.Id] == true -- worlds unlock one after another
	local affordable = inOrder and money >= (def.UnlockCost or 0)
	local label = if here and unlocked then "YOU'RE HERE" elseif unlocked then "GO!" else Format.Money(def.UnlockCost or 0)
	local look = if unlocked then UIKit.GREEN_BTN elseif affordable then UIKit.GOLD_BTN else UIKit.GREY_BTN
	-- a chunky (look-only) button bar: the whole card is the real button
	local bar = make("Frame", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -8),
		Size = UDim2.new(1, -18, 0, 40),
		Parent = b,
	})
	make("Frame", { BackgroundColor3 = UIKit.darker(look[2], 0.3), Size = UDim2.new(1, 0, 1, -5), Position = UDim2.fromOffset(0, 5), Parent = bar }, {
		corner(12), make("UIStroke", { Color = INK, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
	})
	local face = make("Frame", { BackgroundColor3 = WHITE, Size = UDim2.new(1, 0, 1, -5), Parent = bar }, {
		corner(12), make("UIStroke", { Color = INK, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }), UIKit.gradient(look[1], look[2]),
	})
	if not unlocked then
		UIKit.icon("lock", { Size = UDim2.fromOffset(26, 26), Position = UDim2.new(0, 4, 0.5, -13), Parent = face })
	end
	UIKit.text({ Text = label, TextColor3 = WHITE, Outline = 2, Size = UDim2.new(1, if unlocked then -12 else -36, 1, -10), Position = UDim2.fromOffset(if unlocked then 6 else 30, 5), Parent = face })
	squishy(b, function()
		if unlocked or affordable then
			travel(def.Id)
		elseif not inOrder and prev then
			UI.Toast(string.format("Unlock the %s %s first! 🔒", prev.Emoji or "", prev.DisplayName), "warn")
		else
			UI.Toast(string.format("Save up %s to unlock the %s! 💰", Format.Money(def.UnlockCost or 0), def.DisplayName), "warn")
		end
	end)
end

refresh = function()
	for _, c in grid:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	local set = unlockedSet()
	local money = LocalPlayer:GetAttribute("Money") or 0
	local worldsFolder = workspace:FindFirstChild("Worlds")
	for i, def in EconomyConfig.Worlds do
		if worldsFolder and worldsFolder:FindFirstChild(def.Id) then -- only worlds that are built
			card(def, i, set[def.Id] == true, money)
		end
	end
end

function WorldPicker.IsOpen(): boolean
	return isOpen
end

function WorldPicker.Open()
	if isOpen then
		return
	end
	isOpen = true
	UIKit.Opened("Worlds", WorldPicker.Close)
	refresh()
	panel.Visible = true
	pop.Scale = 0.6
	tween(pop, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
	Effects.PlaySound("Click")
end

function WorldPicker.Close()
	if not isOpen then
		return
	end
	isOpen = false
	UIKit.Closed("Worlds")
	tween(pop, 0.15, { Scale = 0.7 }).Completed:Once(function()
		if not isOpen then
			panel.Visible = false
		end
	end)
end

local function build()
	local gui = make("ScreenGui", {
		Name = "WorldPicker",
		ResetOnSpawn = false,
		DisplayOrder = 6,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = LocalPlayer:WaitForChild("PlayerGui"),
	})
	local holder = make("Frame", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.53),
		Size = UDim2.fromOffset(860, 540),
		Parent = gui,
	})
	fitScale = make("UIScale", { Parent = holder })
	local P = UIKit.panel(holder, {
		Title = "PICK A WORLD",
		Icon = "🌍",
		Top = Color3.fromRGB(130, 220, 255),
		Bottom = Color3.fromRGB(40, 140, 230),
		OnClose = WorldPicker.Close,
		Effects = Effects,
	})
	panel, pop = P.Panel, P.Pop
	text({
		Text = "Every world makes you small again, its Guardian is faster, and its toys are heavier... and worth WAY more!",
		TextColor3 = Color3.fromRGB(90, 85, 130),
		Size = UDim2.new(1, -80, 0, 18),
		Position = UDim2.fromOffset(40, 76),
		Parent = panel,
	})
	grid = make("ScrollingFrame", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.new(1, -36, 1, -116),
		Position = UDim2.fromOffset(18, 104),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 6,
		Parent = panel,
	}, {
		make("UIGridLayout", { CellSize = UDim2.fromOffset(152, 196), CellPadding = UDim2.fromOffset(10, 12), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center }),
		make("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }),
	})
end

local function refreshFit()
	fitScale.Scale = math.clamp(math.min(Camera.ViewportSize.Y / 620, Camera.ViewportSize.X / 920), 0.5, 1.2)
end

function WorldPicker.Init(controllers)
	Effects = controllers.EffectsController
	UI = controllers.UIController
	Popups = controllers.PopupController
end

function WorldPicker.Start()
	remote = Remotes.Get("TravelRequest")
	build()
	refreshFit()
	Camera:GetPropertyChangedSignal("ViewportSize"):Connect(refreshFit)
	Remotes.Get("OpenWorlds").OnClientEvent:Connect(WorldPicker.Open)
	LocalPlayer:GetAttributeChangedSignal("Money"):Connect(function()
		if isOpen and not busy then
			refresh()
		end
	end)
	LocalPlayer:GetAttributeChangedSignal("AtLab"):Connect(function()
		if not LocalPlayer:GetAttribute("AtLab") then
			WorldPicker.Close()
		end
	end)
end

return WorldPicker
