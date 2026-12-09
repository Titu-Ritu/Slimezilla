--[[
	UIController (client) — the HUD.

	  • Money pill (bottom-left stats stack): the number ticks up smoothly, with "+$X/s" below
	  • SPIT button (E / gamepad X): pulses when you're at the Lab with toys inside;
	    at your own Lab it opens the pad picker (PadPickerController)
	  • HOME button (H / gamepad Y): teleport to your lab with a soft flash
	  • Carried badge: how many toys are inside you
	  • Toasts: short friendly messages from the server or the HUD

	Every button squishes when pressed and grows a little on hover. The whole HUD
	scales with screen height so it reads well on phones and TVs.
	The size meter, shop and popups live in SizeMeterController, ShopController
	and PopupController (Step 4); shared look helpers are in Client/UIKit.
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local UIKit = require(script.Parent.Parent:WaitForChild("UIKit"))
local Format = require(Shared.Format)

local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

local FONT = Enum.Font.FredokaOne
local INK = Color3.fromRGB(40, 30, 60)
local WHITE = Color3.new(1, 1, 1)

local UIController = {}

local Effects
local PadPicker
local gui: ScreenGui
local fitScales: { UIScale } = {}
local moneyLabel: TextLabel
local incomeLabel: TextLabel
local moneyPop: UIScale
local carriedBadge: Frame
local carriedLabel: TextLabel
local spitPulse: UIScale
local spitStroke: UIStroke
local pulseTween: Tween?
local toastFrame: Frame
local toastLabel: TextLabel
local toastScale: UIScale
local toastToken = 0
local flash: Frame
local homeWrap: Frame
local homeButton: TextButton
local slurpWrap: Frame
local slurpScale: UIScale
local slurpFill: Frame
local slurpShown = false
local slurpInput = Instance.new("BindableEvent") -- fires (true) on press, (false) on release
local moneyValue = Instance.new("NumberValue")

-- ─── Little UI helpers ───────────────────────────────────────────────────────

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

local function corner(radius: UDim?)
	return make("UICorner", { CornerRadius = radius or UDim.new(1, 0) })
end

local function stroke(color: Color3, thickness: number)
	return make("UIStroke", { Color = color, Thickness = thickness, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end

local function textStroke(thickness: number?)
	return make("UIStroke", { Color = INK, Thickness = thickness or 3 })
end

local function gradient(top: Color3, bottom: Color3)
	return make("UIGradient", { Color = ColorSequence.new(top, bottom), Rotation = 90 })
end

local function tween(inst: Instance, time: number, props, style: Enum.EasingStyle?, dir: Enum.EasingDirection?)
	local t = TweenService:Create(inst, TweenInfo.new(time, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	t:Play()
	return t
end

local function fit(parent: Instance)
	local s = make("UIScale", { Name = "Fit", Parent = parent })
	table.insert(fitScales, s)
	return s
end

-- Bouncy feel for every button
local function bouncy(button: GuiButton, onActivate: () -> ())
	local scale = make("UIScale", { Parent = button })
	button.MouseEnter:Connect(function()
		tween(scale, 0.15, { Scale = 1.06 }, Enum.EasingStyle.Back)
	end)
	button.MouseLeave:Connect(function()
		tween(scale, 0.15, { Scale = 1 })
	end)
	button.MouseButton1Down:Connect(function()
		tween(scale, 0.08, { Scale = 0.88 })
	end)
	button.MouseButton1Up:Connect(function()
		tween(scale, 0.35, { Scale = 1 }, Enum.EasingStyle.Elastic)
	end)
	button.Activated:Connect(function()
		Effects.PlaySound("Click")
		onActivate()
	end)
end

-- Big chunky 3D button: icon on top, word underneath, optional key chip.
-- Returns wrap (positions it, pulses), the button, the pulse scale and the face outline.
local function bigButton(parent: Instance, name: string, emoji: string, word: string, top: Color3, bottom: Color3, size: number, keyHint: string?)
	local wrap = make("Frame", {
		Name = name .. "Wrap",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(size, size + 8),
		AnchorPoint = Vector2.new(1, 1),
		Parent = parent,
	})
	local pulse = make("UIScale", { Parent = wrap })
	local button, face = UIKit.chunky({ Name = name, Size = UDim2.fromScale(1, 1), Top = top, Bottom = bottom, Lip = 8, Parent = wrap })
	UIKit.icon(emoji, { Name = "Icon", Size = UDim2.fromScale(0.66, 0.58), Position = UDim2.fromScale(0.17, 0.04), Parent = face })
	UIKit.text({ Name = "Word", Text = word, TextColor3 = WHITE, Outline = 2.5, Size = UDim2.fromScale(0.9, 0.27), Position = UDim2.fromScale(0.05, 0.66), Parent = face })
	if keyHint then
		make("TextLabel", {
			Name = "KeyHint",
			Text = keyHint,
			Font = UIKit.TITLE_FONT,
			TextScaled = true,
			TextColor3 = WHITE,
			BackgroundColor3 = INK,
			Size = UDim2.fromOffset(28, 28),
			Position = UDim2.fromOffset(-9, -9),
			Visible = UserInputService.KeyboardEnabled,
			ZIndex = 5,
			Parent = button,
		}, { corner(), make("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 3) }), stroke(WHITE, 2) })
	end
	return wrap, button, pulse, face:FindFirstChildOfClass("UIStroke")
end

-- ─── Toast + flash ───────────────────────────────────────────────────────────

local TOAST_COLORS = {
	info = Color3.fromRGB(110, 180, 255),
	warn = Color3.fromRGB(255, 150, 110),
	good = Color3.fromRGB(120, 220, 120),
}

function UIController.Toast(text: string, kind: string?)
	toastToken += 1
	local token = toastToken
	toastLabel.Text = text
	toastFrame.UIStroke.Color = TOAST_COLORS[kind or "info"] or TOAST_COLORS.info
	toastFrame.Visible = true
	toastScale.Scale = 0.4
	tween(toastScale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
	task.delay(2.4, function()
		if token == toastToken then
			tween(toastScale, 0.2, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In).Completed:Wait()
			if token == toastToken then
				toastFrame.Visible = false
			end
		end
	end)
end

local function flashScreen()
	flash.BackgroundTransparency = 1
	tween(flash, 0.15, { BackgroundTransparency = 0.25 })
	task.delay(0.2, function()
		tween(flash, 0.45, { BackgroundTransparency = 1 })
	end)
end

-- ─── Actions ─────────────────────────────────────────────────────────────────

-- At your Lab: open the pad picker (SPIT again = the rest into the Toy Box).
-- Out in a world: spit a few of your biggest toys onto the floor to shrink.
local function doSpit()
	if PadPicker.IsOpen() then
		PadPicker.BoxAll()
		return
	end
	if PadPicker.InOwnLab() then
		PadPicker.Open() -- also lets you manage your pads with an empty slime
		return
	end
	if (LocalPlayer:GetAttribute("CarriedCount") or 0) == 0 then
		UIController.Toast("Your slime is empty! Eat some toys first 🍭", "warn")
		return
	end
	Remotes.Get("SpitRequest"):FireServer()
end

local function shakeHome()
	task.spawn(function()
		for i = 1, 6 do
			homeWrap.Rotation = if i % 2 == 0 then -12 else 12
			task.wait(0.045)
		end
		homeWrap.Rotation = 0
	end)
end

local function doHome()
	if LocalPlayer:GetAttribute("Chased") then
		shakeHome()
		UIController.Toast("You're being chased! Lose them first! 🏃", "warn")
		return
	end
	Remotes.Get("GoHome"):FireServer() -- starts (or stops) the drain; the server decides
end

function UIController.Flash()
	flashScreen()
end

-- ─── Hold-to-slurp button (HeavySlurpController drives it) ──────────────────

UIController.SlurpInput = slurpInput.Event

function UIController.SetSlurpReady(ready: boolean)
	if ready == slurpShown then
		return
	end
	slurpShown = ready
	if ready then
		slurpWrap.Visible = true
		slurpWrap.UIScale.Scale = 0.2
		tween(slurpWrap.UIScale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
		Effects.PlaySound("Pop", nil, 0.5)
	else
		local t = TweenService:Create(slurpWrap.UIScale, TweenInfo.new(0.15), { Scale = 0 })
		t.Completed:Connect(function()
			if not slurpShown then
				slurpWrap.Visible = false
			end
		end)
		t:Play()
	end
end

-- 0..1 fill on the button while slurping
function UIController.SetSlurpProgress(p: number)
	slurpFill.Size = UDim2.fromScale(1, math.clamp(p, 0, 1))
end

-- Home button: red + "LOCKED" while chased, "STOP" while draining
local function refreshHomeLook()
	local chased = LocalPlayer:GetAttribute("Chased") == true
	local draining = LocalPlayer:GetAttribute("DrainEnd") ~= nil
	local c = if chased then UIKit.RED_BTN else UIKit.BLUE_BTN
	UIKit.recolor(homeButton, c[1], c[2])
	homeButton.Face.Word.Text = if draining then "STOP" elseif chased then "LOCKED" else "HOME"
end

-- ─── Live updates ────────────────────────────────────────────────────────────

local function refreshSpitPulse()
	local ready = LocalPlayer:GetAttribute("AtLab") and (LocalPlayer:GetAttribute("CarriedCount") or 0) > 0
	if ready and not pulseTween then
		pulseTween = TweenService:Create(spitPulse, TweenInfo.new(0.55, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Scale = 1.1 })
		pulseTween:Play()
		spitStroke.Color = Color3.fromRGB(255, 255, 255)
		spitStroke.Thickness = 5
	elseif not ready and pulseTween then
		pulseTween:Cancel()
		pulseTween = nil
		tween(spitPulse, 0.2, { Scale = 1 })
		spitStroke.Color = INK
		spitStroke.Thickness = 4
	end
end

local function refreshCarried()
	local count = LocalPlayer:GetAttribute("CarriedCount") or 0
	carriedLabel.Text = "🍬 x" .. count
	if count > 0 and not carriedBadge.Visible then
		carriedBadge.Visible = true
		carriedBadge.UIScale.Scale = 0.3
		tween(carriedBadge.UIScale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
	elseif count == 0 then
		carriedBadge.Visible = false
	elseif count > 0 then
		carriedBadge.UIScale.Scale = 1.15
		tween(carriedBadge.UIScale, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
	end
	refreshSpitPulse()
end

local lastMoney = 0
local function refreshMoney()
	local money = LocalPlayer:GetAttribute("Money") or 0
	local gain = money - lastMoney
	lastMoney = money
	tween(moneyValue, 0.45, { Value = money })
	if gain > 0 then
		-- bigger gains (sales) get a bigger bounce than the steady income tick
		local income = LocalPlayer:GetAttribute("Income") or 0
		moneyPop.Scale = if gain > income * 1.5 then 1.15 else 1.04
		tween(moneyPop, 0.4, { Scale = 1 }, Enum.EasingStyle.Back)
	end
end

local function refreshIncome()
	incomeLabel.Text = "+" .. Format.Money(LocalPlayer:GetAttribute("Income") or 0) .. "/s"
end

local function refreshFit()
	local s = math.clamp(Camera.ViewportSize.Y / UIKit.HUD_HEIGHT, 0.6, UIKit.MAX_SCALE)
	for _, f in fitScales do
		f.Scale = s
	end
end

-- ─── Build ───────────────────────────────────────────────────────────────────

local function build()
	gui = make("ScreenGui", {
		Name = "HUD",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = LocalPlayer:WaitForChild("PlayerGui"),
	})

	-- money pill (middle of the bottom-left stats stack)
	local money = UIKit.StatPill(2, {
		Word = "MONEY",
		Emoji = "$",
		Top = Color3.fromRGB(255, 230, 110),
		Bottom = Color3.fromRGB(245, 170, 30),
		Accent = Color3.fromRGB(60, 170, 70),
	})
	make("UIStroke", { Color = Color3.fromRGB(150, 90, 10), Thickness = 2, Parent = money.Emoji })
	moneyPop, moneyLabel, incomeLabel = money.Pop, money.Value, money.Sub
	incomeLabel.Text = "+$0/s"

	-- toast (top centre)
	toastFrame = make("Frame", {
		BackgroundColor3 = Color3.fromRGB(30, 24, 56),
		BackgroundTransparency = 0.08,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 112),
		Size = UDim2.fromOffset(440, 50),
		Visible = false,
		Parent = gui,
	}, { corner(), stroke(INK, 3.5) })
	fit(toastFrame)
	toastLabel = make("TextLabel", {
		BackgroundTransparency = 1,
		Font = FONT,
		TextScaled = true,
		TextColor3 = WHITE,
		Size = UDim2.new(1, -32, 1, -14),
		Position = UDim2.fromOffset(16, 7),
		Parent = toastFrame,
	}, { textStroke(1.5) })
	-- one UIScale per object: the frame has Fit, so the pop scale lives on the label
	toastScale = make("UIScale", { Parent = toastLabel })

	-- action buttons (bottom-right; lifted above the jump button on touch screens)
	local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local actions = make("Frame", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 1),
		Position = if touch then UDim2.new(1, -24, 1, -175) else UDim2.new(1, -24, 1, -24),
		Size = UDim2.fromOffset(250, 170),
		Parent = gui,
	})
	fit(actions)
	local spitWrap, spitButton, pulse, outline = bigButton(actions, "Spit", "💦", "SPIT", Color3.fromRGB(140, 240, 120), Color3.fromRGB(40, 190, 90), 124, "E")
	spitWrap.Position = UDim2.fromScale(1, 1)
	spitPulse, spitStroke = pulse, outline
	bouncy(spitButton, doSpit)

	homeWrap, homeButton = bigButton(actions, "Home", "🏠", "HOME", Color3.fromRGB(150, 205, 255), Color3.fromRGB(70, 130, 245), 96, "H")
	homeWrap.Position = UDim2.new(1, -138, 1, -6)
	bouncy(homeButton, doHome)

	-- SLURP (hold): only pops up next to a Heavy Treasure you can slurp
	local slurpButton
	slurpWrap, slurpButton = bigButton(actions, "Slurp", "👅", "HOLD", Color3.fromRGB(215, 150, 255), Color3.fromRGB(150, 70, 230), 116, "F")
	slurpWrap.Position = UDim2.new(1, -2, 1, -180)
	slurpWrap.Visible = false
	slurpScale = make("UIScale", { Parent = slurpButton })
	-- the button fills up from the bottom while you hold
	slurpFill = make("Frame", {
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 0.55,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.fromScale(1, 0),
		Parent = slurpButton.Face,
	}, { corner(UDim.new(0.28, 0)) })
	slurpButton.MouseButton1Down:Connect(function()
		tween(slurpScale, 0.08, { Scale = 0.9 })
		slurpInput:Fire(true)
	end)
	local function release()
		tween(slurpScale, 0.3, { Scale = 1 }, Enum.EasingStyle.Elastic)
		slurpInput:Fire(false)
	end
	slurpButton.MouseButton1Up:Connect(release)
	slurpButton.MouseLeave:Connect(release)

	carriedBadge = make("Frame", {
		BackgroundColor3 = WHITE,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(1, -62, 1, -142),
		Size = UDim2.fromOffset(110, 38),
		Visible = false,
		Parent = actions,
	}, { corner(), stroke(INK, 3), gradient(Color3.fromRGB(255, 160, 210), Color3.fromRGB(230, 70, 150)), make("UIScale", {}) })
	carriedLabel = make("TextLabel", {
		BackgroundTransparency = 1,
		Font = UIKit.TITLE_FONT,
		TextScaled = true,
		TextColor3 = WHITE,
		Size = UDim2.new(1, -18, 1, -10),
		Position = UDim2.fromOffset(9, 6),
		Parent = carriedBadge,
	}, { textStroke(2) })

	flash = make("Frame", {
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 50,
		Active = false,
		Parent = gui,
	})
end

function UIController.Init(controllers)
	Effects = controllers.EffectsController
	PadPicker = controllers.PadPickerController
end

function UIController.Start()
	build()
	refreshFit()
	Camera:GetPropertyChangedSignal("ViewportSize"):Connect(refreshFit)

	moneyValue.Changed:Connect(function(value)
		moneyLabel.Text = Format.Money(value)
	end)
	lastMoney = LocalPlayer:GetAttribute("Money") or 0
	moneyValue.Value = lastMoney
	moneyLabel.Text = Format.Money(lastMoney)
	refreshIncome()
	refreshCarried()

	LocalPlayer:GetAttributeChangedSignal("Money"):Connect(refreshMoney)
	LocalPlayer:GetAttributeChangedSignal("Income"):Connect(refreshIncome)
	LocalPlayer:GetAttributeChangedSignal("CarriedCount"):Connect(refreshCarried)
	LocalPlayer:GetAttributeChangedSignal("AtLab"):Connect(refreshSpitPulse)
	LocalPlayer:GetAttributeChangedSignal("Chased"):Connect(refreshHomeLook)
	LocalPlayer:GetAttributeChangedSignal("DrainEnd"):Connect(refreshHomeLook)
	refreshHomeLook()

	Remotes.Get("Notify").OnClientEvent:Connect(UIController.Toast)

	-- PC + console keys (touch uses the on-screen buttons)
	ContextActionService:BindAction("SlimeSpit", function(_, state)
		if state == Enum.UserInputState.Begin then
			doSpit()
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.E, Enum.KeyCode.ButtonX)
	ContextActionService:BindAction("SlimeSlurp", function(_, state)
		if state == Enum.UserInputState.Begin then
			slurpInput:Fire(true)
		elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
			slurpInput:Fire(false)
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.F, Enum.KeyCode.ButtonR1)
	ContextActionService:BindAction("SlimeHome", function(_, state)
		if state == Enum.UserInputState.Begin then
			doHome()
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.H, Enum.KeyCode.ButtonY)
end

return UIController
