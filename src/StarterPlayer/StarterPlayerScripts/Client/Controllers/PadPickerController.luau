--[[
	PadPickerController (client) — choose which toys go on your pads.

	At your own Lab, SPIT opens this panel:
	  • Top row: your pads. Tap a pad toy to toss it into the Toy Box.
	  • Grid: the toys inside your slime (grouped, best first). Tap one to put
	    it on a free pad.
	  • ⭐ BEST ON PADS: your best toys fill your pads automatically.
	  • 📦 REST IN BOX: everything still inside you goes into the box (one-time
	    cash by rarity). SPIT / E again does the same.
	Every action goes through the LabRequest RemoteFunction; the server checks
	everything and sends back the new state.
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local Format = require(Shared.Format)
local ObjectFactory = require(Shared.ObjectFactory)
local TreasureConfig = require(Shared.Config.TreasureConfig)
local EconomyConfig = require(Shared.Config.EconomyConfig)

local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

local FONT = Enum.Font.FredokaOne
local UIKit = require(script.Parent.Parent:WaitForChild("UIKit"))
local INK = Color3.fromRGB(40, 30, 60)
local WHITE = Color3.new(1, 1, 1)
local GREEN = Color3.fromRGB(60, 180, 80)
local LAB_REACH = 36 -- plot half size + a little (matches the server)

local PadPicker = {}

local Effects
local UI
local remote: RemoteFunction
local gui: ScreenGui
local panel: Frame
local panelPop: UIScale
local fitScale: UIScale
local padsTitle: TextLabel
local padsRow: ScrollingFrame
local cardsTitle: TextLabel
local cardsGrid: ScrollingFrame
local emptyLabel: TextLabel
local boxLabel: TextLabel
local busyCover: Frame
local isOpen = false
local busy = false
local refreshQueued = false

-- ─── UI helpers ──────────────────────────────────────────────────────────────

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

local function corner(r: number?)
	return make("UICorner", { CornerRadius = UDim.new(0, r or 14) })
end

local function stroke(color: Color3, thickness: number)
	return make("UIStroke", { Color = color, Thickness = thickness, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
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
		tween(scale, 0.08, { Scale = 0.9 })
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

local function rarityColor(rarity: string?): Color3
	return if TreasureConfig.IsTreasure(rarity) then TreasureConfig.Get(rarity).Color else Color3.fromRGB(200, 196, 220)
end

-- A little 3D picture of the toy
local function thumbnail(parent: Instance, id: string, seed: number, size: UDim2, position: UDim2)
	local vp = make("ViewportFrame", {
		BackgroundTransparency = 1,
		Size = size,
		Position = position,
		Ambient = Color3.fromRGB(200, 200, 210),
		LightColor = Color3.new(1, 1, 1),
		LightDirection = Vector3.new(-1, -2, -1),
		Parent = parent,
	})
	local ok, model = pcall(ObjectFactory.Create, id, 1, Random.new(seed), 2)
	if not ok then
		return vp
	end
	model:PivotTo(CFrame.new())
	model.Parent = vp
	local cf, ext = model:GetBoundingBox()
	local cam = Instance.new("Camera")
	cam.FieldOfView = 40
	local dist = math.max(ext.X, ext.Y, ext.Z) * 1.75
	cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(0.75, 0.6, -1).Unit * dist, cf.Position)
	cam.Parent = vp
	vp.CurrentCamera = cam
	return vp
end

-- ─── Where am I? ─────────────────────────────────────────────────────────────

function PadPicker.InOwnLab(): boolean
	local plotIndex = LocalPlayer:GetAttribute("Plot")
	local plaza = workspace:FindFirstChild("LabPlaza")
	local plot = plotIndex and plaza and plaza:FindFirstChild("Plots") and plaza.Plots:FindFirstChild("Plot" .. plotIndex)
	local center = plot and plot:GetAttribute("Center")
	local character = LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not center or not root then
		return false
	end
	local d = Vector3.new(root.Position.X - center.X, 0, root.Position.Z - center.Z).Magnitude
	return d <= LAB_REACH and math.abs(root.Position.Y - center.Y) <= 60
end

-- ─── Talking to the server ───────────────────────────────────────────────────

local apply

local function request(action: string, a: any?, b: any?)
	if busy then
		return
	end
	busy = true
	busyCover.Visible = true
	local ok, state = pcall(remote.InvokeServer, remote, action, a, b)
	busy = false
	busyCover.Visible = false
	if ok and type(state) == "table" then
		if state.Error then
			UI.Toast(state.Error, "warn")
		end
		if isOpen then
			apply(state)
		end
	end
end

-- ─── Building the lists ──────────────────────────────────────────────────────

local function clearList(list: Instance)
	for _, c in list:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
end

local function padSlot(i: number, entry, mult: number)
	local filled = entry ~= false and entry ~= nil
	local button = make("TextButton", {
		Name = "Pad" .. i,
		Text = "",
		AutoButtonColor = false,
		LayoutOrder = i,
		BackgroundColor3 = if filled then Color3.fromRGB(255, 255, 255) else Color3.fromRGB(236, 232, 248),
		Size = UDim2.fromOffset(88, 100),
		Parent = padsRow,
	}, { corner(14), stroke(if filled then rarityColor(entry.Rarity) else Color3.fromRGB(190, 184, 214), 3) })
	if not filled then
		text({ Text = "empty", TextColor3 = Color3.fromRGB(150, 144, 180), Size = UDim2.new(1, -16, 0, 26), Position = UDim2.fromOffset(8, 37), Parent = button })
		squishy(button, function()
			UI.Toast("Tap a toy below to put it on this pad! 👇", "info")
		end)
		return
	end
	thumbnail(button, entry.Id, entry.Seed, UDim2.new(1, -8, 0, 62), UDim2.fromOffset(4, 2))
	text({ Text = "+" .. Format.Money(entry.Value * mult) .. "/s", TextColor3 = GREEN, Size = UDim2.new(1, -10, 0, 18), Position = UDim2.fromOffset(5, 62), Parent = button })
	local tier = EconomyConfig.MergeTier(entry.Merge)
	if tier or entry.Mega then
		-- merged (Giant / Colossal) or Mega toys wear a little badge
		make("Frame", {
			BackgroundColor3 = if tier then tier.Color else Color3.fromRGB(255, 200, 40),
			Position = UDim2.fromOffset(3, 3),
			Size = UDim2.fromOffset(if entry.Mega then 50 else 62, 18),
			Parent = button,
		}, { corner(9), stroke(INK, 2), text({ Text = if entry.Mega then "⭐ MEGA" else string.upper(tier.Name), TextColor3 = WHITE, Size = UDim2.new(1, -6, 1, -4), Position = UDim2.fromOffset(3, 2) }) })
	end
	make("Frame", {
		BackgroundColor3 = Color3.fromRGB(214, 170, 112),
		Size = UDim2.new(1, -12, 0, 16),
		Position = UDim2.fromOffset(6, 81),
		Parent = button,
	}, {
		corner(8),
		text({ Text = "📦 +" .. Format.Money(entry.BoxPay), TextColor3 = WHITE, Size = UDim2.new(1, -6, 1, -2), Position = UDim2.fromOffset(3, 1) }),
	})
	squishy(button, function()
		request("Toss", i)
	end)
end

local function toyCard(g, order: number, mult: number)
	local color = rarityColor(g.Rarity)
	local card = make("TextButton", {
		Name = g.Id,
		Text = "",
		AutoButtonColor = false,
		LayoutOrder = order,
		BackgroundColor3 = WHITE,
		Parent = cardsGrid,
	}, {
		corner(14),
		stroke(color, if TreasureConfig.IsTreasure(g.Rarity) then 3.5 else 2.5),
		make("UIGradient", { Color = ColorSequence.new(WHITE, color:Lerp(WHITE, 0.6)), Rotation = 90 }),
	})
	thumbnail(card, g.Id, g.Seed, UDim2.new(1, -8, 0, 70), UDim2.fromOffset(4, 2))
	text({ Text = g.Name, Size = UDim2.new(1, -10, 0, 18), Position = UDim2.fromOffset(5, 72), Parent = card })
	text({ Text = "+" .. Format.Money(g.Value * mult) .. "/s", TextColor3 = GREEN, Size = UDim2.new(1, -10, 0, 18), Position = UDim2.fromOffset(5, 91), Parent = card })
	text({ Text = "📦 +" .. Format.Money(g.BoxPay), TextColor3 = Color3.fromRGB(150, 100, 50), Size = UDim2.new(1, -10, 0, 14), Position = UDim2.fromOffset(5, 110), Parent = card })
	if g.Merges then
		-- putting this one on a pad completes a set of 3: it'll MERGE
		make("Frame", {
			BackgroundColor3 = Color3.fromRGB(255, 160, 60),
			Position = UDim2.fromOffset(4, 4),
			Size = UDim2.fromOffset(60, 20),
			Parent = card,
		}, { corner(10), stroke(INK, 2), text({ Text = "🔶 MERGE", TextColor3 = WHITE, Size = UDim2.new(1, -6, 1, -4), Position = UDim2.fromOffset(3, 2) }) })
	end
	if g.Count > 1 then
		make("Frame", {
			BackgroundColor3 = INK,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -4, 0, 4),
			Size = UDim2.fromOffset(36, 22),
			Parent = card,
		}, { corner(11), text({ Text = "x" .. g.Count, TextColor3 = WHITE, Size = UDim2.new(1, -6, 1, -4), Position = UDim2.fromOffset(3, 2) }) })
	end
	squishy(card, function()
		request("Place", g.Id, g.Rarity)
	end)
end

apply = function(state)
	local mult = state.MoneyMult or 1
	clearList(padsRow)
	local used = 0
	for i = 1, state.PadCount do
		local e = state.Pads[i]
		if e then
			used += 1
		end
		padSlot(i, e, mult)
	end
	padsTitle.Text = string.format("🧪 YOUR PADS %d/%d  ·  TAP ONE TO BOX IT", used, state.PadCount)

	clearList(cardsGrid)
	-- which carried toys would finish a set of 3 twins on the pads?
	local onPads = {}
	for i = 1, state.PadCount do
		local e = state.Pads[i]
		if e and not e.Merge and not e.Mega then
			local k = e.Id .. "|" .. e.Rarity
			onPads[k] = (onPads[k] or 0) + 1
		end
	end
	for _, g in state.Carried do
		local have = onPads[g.Id .. "|" .. g.Rarity] or 0
		g.Merges = not g.Mega and have > 0 and have + g.Count >= EconomyConfig.Merge.Count
	end
	local total, count = 0, 0
	for i, g in state.Carried do
		if i <= 60 then
			toyCard(g, i, mult)
		end
		total += g.BoxPay * g.Count
		count += g.Count
	end
	emptyLabel.Visible = #state.Carried == 0
	cardsTitle.Text = if count > 0
		then string.format("🍬 INSIDE YOUR SLIME (%d)  ·  TAP TO PLACE", count)
		else "🍬 INSIDE YOUR SLIME"
	boxLabel.Text = if count > 0 then "📦 REST IN BOX  +" .. Format.Money(total) else "📦 BOX IS HUNGRY"
end

-- ─── Open / close ────────────────────────────────────────────────────────────

function PadPicker.IsOpen(): boolean
	return isOpen
end

function PadPicker.Open()
	if isOpen then
		return
	end
	isOpen = true
	UIKit.Opened("Pads", PadPicker.Close)
	panel.Visible = true
	panelPop.Scale = 0.6
	tween(panelPop, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
	Effects.PlaySound("Click")
	task.spawn(request, "Info")
end

function PadPicker.Close()
	if not isOpen then
		return
	end
	isOpen = false
	UIKit.Closed("Pads")
	tween(panelPop, 0.15, { Scale = 0.7 }).Completed:Once(function()
		if not isOpen then
			panel.Visible = false
		end
	end)
end

-- Everything left inside you goes into the box
function PadPicker.BoxAll()
	PadPicker.Close()
	if busy then
		return
	end
	if (LocalPlayer:GetAttribute("CarriedCount") or 0) == 0 then
		UI.Toast("Your slime is empty! Go eat some toys 🍭", "warn")
		return
	end
	task.spawn(function()
		pcall(remote.InvokeServer, remote, "Box")
	end)
end

-- ─── Build ───────────────────────────────────────────────────────────────────

local function bottomButton(name: string, word: string, top: Color3, bottom: Color3, x: number, width: number, onActivate)
	local b, face = UIKit.chunky({
		Name = name,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, x, 1, -14),
		Size = UDim2.fromOffset(width, 60),
		Top = top,
		Bottom = bottom,
		Radius = UDim.new(0, 16),
		Parent = panel,
	})
	local label = UIKit.text({ Text = word, TextColor3 = WHITE, Outline = 2.5, Size = UDim2.new(1, -20, 1, -18), Position = UDim2.fromOffset(10, 9), Parent = face })
	squishy(b, onActivate)
	return b, label
end

local function build()
	gui = make("ScreenGui", {
		Name = "PadPicker",
		ResetOnSpawn = false,
		DisplayOrder = 5,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = LocalPlayer:WaitForChild("PlayerGui"),
	})
	local holder = make("Frame", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.52),
		Size = UDim2.fromOffset(640, 490),
		Parent = gui,
	})
	fitScale = make("UIScale", { Parent = holder })
	local P = UIKit.panel(holder, {
		Title = "PICK YOUR PAD TOYS",
		Top = Color3.fromRGB(150, 235, 140),
		Bottom = Color3.fromRGB(40, 175, 90),
		OnClose = PadPicker.Close,
		Effects = Effects,
	})
	panel, panelPop = P.Panel, P.Pop
	text({
		Text = "Pads pay every second. Everything else goes in the 📦 Toy Box for quick cash.",
		TextColor3 = Color3.fromRGB(90, 85, 130),
		Size = UDim2.new(1, -60, 0, 18),
		Position = UDim2.fromOffset(30, 74),
		Parent = panel,
	})

	padsTitle = UIKit.section({ Text = "🧪 Your pads", Size = UDim2.new(1, -40, 0, 22), Position = UDim2.fromOffset(22, 98), Parent = panel })
	padsRow = make("ScrollingFrame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -36, 0, 112),
		Position = UDim2.fromOffset(18, 122),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		ScrollingDirection = Enum.ScrollingDirection.X,
		ScrollBarThickness = 6,
		BorderSizePixel = 0,
		Parent = panel,
	}, {
		make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
		make("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4) }),
	})

	cardsTitle = UIKit.section({ Text = "🍬 Inside your slime", Size = UDim2.new(1, -40, 0, 22), Position = UDim2.fromOffset(22, 238), Parent = panel })
	cardsGrid = make("ScrollingFrame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -36, 0, 150),
		Position = UDim2.fromOffset(18, 262),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 6,
		BorderSizePixel = 0,
		Parent = panel,
	}, {
		make("UIGridLayout", { CellSize = UDim2.fromOffset(108, 128), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
		make("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4) }),
	})
	emptyLabel = text({
		Text = "Your slime is empty! Go eat some toys 🍭",
		TextColor3 = Color3.fromRGB(150, 144, 180),
		Size = UDim2.new(1, -80, 0, 28),
		Position = UDim2.fromOffset(40, 320),
		Visible = false,
		Parent = panel,
	})

	bottomButton("Auto", "⭐ BEST ON PADS", Color3.fromRGB(255, 226, 110), Color3.fromRGB(245, 170, 40), 22, 230, function()
		request("Auto")
	end)
	local _, label = bottomButton("Box", "📦 REST IN BOX", Color3.fromRGB(226, 182, 124), Color3.fromRGB(176, 120, 64), 268, 350, PadPicker.BoxAll)
	boxLabel = label

	busyCover = make("Frame", {
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 0.6,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		Active = true,
		ZIndex = 10,
		Parent = panel,
	}, { corner(26) })
end

local function refreshFit()
	fitScale.Scale = math.clamp(math.min(Camera.ViewportSize.Y / 560, Camera.ViewportSize.X / 700), 0.55, 1.2)
end

-- the slime changed while the panel is open (e.g. a toy flew onto a pad): refresh once
local function queueRefresh()
	if not isOpen or busy or refreshQueued then
		return
	end
	refreshQueued = true
	task.delay(0.25, function()
		refreshQueued = false
		if isOpen and not busy then
			request("Info")
		end
	end)
end

function PadPicker.Init(controllers)
	Effects = controllers.EffectsController
	UI = controllers.UIController
end

function PadPicker.Start()
	remote = Remotes.Get("LabRequest")
	build()
	refreshFit()
	Camera:GetPropertyChangedSignal("ViewportSize"):Connect(refreshFit)
	LocalPlayer:GetAttributeChangedSignal("CarriedCount"):Connect(queueRefresh)
	LocalPlayer:GetAttributeChangedSignal("Grabbed"):Connect(function()
		if LocalPlayer:GetAttribute("Grabbed") then
			PadPicker.Close()
		end
	end)
	-- walking out of your lab closes it
	task.spawn(function()
		while true do
			task.wait(0.5)
			if isOpen and not PadPicker.InOwnLab() then
				PadPicker.Close()
			end
		end
	end)
end

return PadPicker
