--[[
	UIKit (client) — the game's look, in one place, so every screen matches:
	  • fonts: FredokaOne for normal text, LuckiestGuy (the chunky "game" font)
	    for anything outlined (titles, buttons, numbers)
	  • icons: our own cartoon icon set (UIKit.ICONS, uploaded images); emoji are
	    swapped for them automatically where an icon exists
	  • chunky 3D buttons (a darker "lip" under the face; the face presses down)
	  • panels with a drop shadow, a colored title banner and a red 3D ✖
	  • currency bars with a big icon (stats stack) and the side menu
	  • 3D toy thumbnails and confetti
]]

local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ObjectFactory = require(Shared.ObjectFactory)
local Palette = require(Shared.Palette)

local UIKit = {}

UIKit.FONT = Enum.Font.FredokaOne
UIKit.TITLE_FONT = Enum.Font.LuckiestGuy -- outlined text (titles, buttons, numbers)
UIKit.INK = Color3.fromRGB(27, 20, 51)
UIKit.WHITE = Color3.new(1, 1, 1)
UIKit.GREEN = Color3.fromRGB(80, 200, 100)
UIKit.GOLD = Color3.fromRGB(255, 200, 50)
UIKit.MAX_SCALE = 1 -- the HUD never grows past its design size (big screens get more open space instead)
UIKit.HUD_HEIGHT = 880 -- design screen height for the always-on HUD (bigger = smaller HUD, more open screen)

function UIKit.make(className: string, props: { [string]: any }, children: { Instance }?): any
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
local make = UIKit.make

-- r = pixels, or nil for fully round
function UIKit.corner(r: number?)
	return make("UICorner", { CornerRadius = if r then UDim.new(0, r) else UDim.new(1, 0) })
end

function UIKit.stroke(color: Color3?, thickness: number?)
	return make("UIStroke", { Color = color or UIKit.INK, Thickness = thickness or 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end

function UIKit.gradient(top: Color3, bottom: Color3)
	return make("UIGradient", { Color = ColorSequence.new(top, bottom), Rotation = 90 })
end

-- Text label. props.Outline = outline thickness: outlined text is "game" text
-- (titles, buttons, numbers) and uses the chunky TITLE_FONT. props.Body = true
-- keeps the normal font even with an outline.
function UIKit.text(props)
	local outline = props.Outline
	local body = props.Body
	props.Outline = nil
	props.Body = nil
	props.BackgroundTransparency = 1
	props.Font = if outline and not body then UIKit.TITLE_FONT else UIKit.FONT
	props.TextScaled = true
	props.TextColor3 = props.TextColor3 or UIKit.INK
	local label = make("TextLabel", props)
	if outline then
		make("UIStroke", { Color = UIKit.INK, Thickness = outline, LineJoinMode = Enum.LineJoinMode.Round, Parent = label })
	end
	return label
end

-- ─── Icons ───────────────────────────────────────────────────────────────────
-- Our own icon set (cartoon style: dark outline, gradient, shine). Source SVGs
-- were drawn for this game and uploaded as images.
UIKit.ICONS = {
	shop = "rbxassetid://124014787605487",
	store = "rbxassetid://99084548450064",
	style = "rbxassetid://109594564959234",
	gifts = "rbxassetid://127256295907506",
	book = "rbxassetid://115389384866119",
	rebirth = "rbxassetid://75626808271968",
	settings = "rbxassetid://90243333095010",
	home = "rbxassetid://131275753877985",
	spit = "rbxassetid://96823049916245",
	slurp = "rbxassetid://127268666636044",
	coin = "rbxassetid://106563819855300",
	strength = "rbxassetid://120493393639955",
	speed = "rbxassetid://84369865466336",
	lock = "rbxassetid://117972624945832",
	-- store product art
	cash1 = "rbxassetid://88276920520882",
	cash2 = "rbxassetid://97143935861414",
	moneybag = "rbxassetid://81004588909772",
	vault = "rbxassetid://70886814668837",
	crown = "rbxassetid://97648872871628",
	robot = "rbxassetid://124704527894701",
	pads = "rbxassetid://106583286280062",
	mushroom = "rbxassetid://100329863155827",
	raincloud = "rbxassetid://109193846110510",
}
UIKit.STUDS = "rbxassetid://126822002163054" -- LEGO-style stud tile (store cards + backdrop)
UIKit.STRIPES = "rbxassetid://122458875210883" -- diagonal stripe tile for panels

-- emoji used around the game -> our icon for it
local EMOJI_ICON = {
	["🛒"] = "shop", ["💎"] = "store", ["🎨"] = "style", ["🎁"] = "gifts", ["📖"] = "book",
	["🔁"] = "rebirth", ["⚙️"] = "settings", ["🏠"] = "home", ["💦"] = "spit", ["👅"] = "slurp",
	["$"] = "coin", ["💰"] = "coin", ["💪"] = "strength", ["💨"] = "speed", ["🔒"] = "lock",
}

function UIKit.iconId(nameOrEmoji: string?): string?
	if not nameOrEmoji then
		return nil
	end
	return UIKit.ICONS[nameOrEmoji] or UIKit.ICONS[EMOJI_ICON[nameOrEmoji] or ""]
end

-- An icon image (or the emoji as text if there's no icon for it)
function UIKit.icon(nameOrEmoji: string, props)
	local id = UIKit.iconId(nameOrEmoji)
	props.BackgroundTransparency = 1
	if id then
		props.Image = id
		props.ScaleType = Enum.ScaleType.Fit
		return make("ImageLabel", props)
	end
	props.Text = nameOrEmoji
	return UIKit.text(props)
end

local function darker(c: Color3, k: number?): Color3
	return c:Lerp(Color3.new(0, 0, 0), k or 0.35)
end
UIKit.darker = darker

-- ─── Chunky 3D buttons ───────────────────────────────────────────────────────
-- A TextButton with a darker "lip" under a colored face. The face sinks into the
-- lip when pressed. Returns button, face (put icons / labels inside the face).
-- p = { Size, Position?, AnchorPoint?, Top, Bottom, Parent, Name?, Radius?, Lip?, LayoutOrder? }
function UIKit.chunky(p)
	local lip = p.Lip or 6
	local radius = p.Radius or UDim.new(0.28, 0)
	local button = make("TextButton", {
		Name = p.Name or "Button",
		Text = "",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		Size = p.Size,
		Position = p.Position or UDim2.new(),
		AnchorPoint = p.AnchorPoint or Vector2.zero,
		LayoutOrder = p.LayoutOrder or 0,
		ZIndex = p.ZIndex or 1,
		Parent = p.Parent,
	})
	local z = button.ZIndex
	make("Frame", {
		Name = "Lip",
		BackgroundColor3 = darker(p.Bottom, 0.3),
		Size = UDim2.new(1, 0, 1, -lip),
		Position = UDim2.fromOffset(0, lip),
		ZIndex = z,
		Parent = button,
	}, { make("UICorner", { CornerRadius = radius }), UIKit.stroke(UIKit.INK, 3) })
	local face = make("Frame", {
		Name = "Face",
		BackgroundColor3 = UIKit.WHITE,
		Size = UDim2.new(1, 0, 1, -lip),
		ZIndex = z,
		Parent = button,
	}, { make("UICorner", { CornerRadius = radius }), UIKit.gradient(p.Top, p.Bottom), UIKit.stroke(UIKit.INK, 3) })
	make("Frame", { -- shine across the top
		Name = "Shine",
		BackgroundColor3 = UIKit.WHITE,
		BackgroundTransparency = 0.7,
		Size = UDim2.new(1, -12, 0.3, 0),
		Position = UDim2.new(0, 6, 0, 4),
		ZIndex = z,
		Parent = face,
	}, { make("UICorner", { CornerRadius = radius }) })
	-- press: the face sinks into the lip
	local function down()
		UIKit.tween(face, 0.06, { Position = UDim2.fromOffset(0, lip * 0.75) })
	end
	local function up()
		UIKit.tween(face, 0.15, { Position = UDim2.new() }, Enum.EasingStyle.Back)
	end
	button.MouseButton1Down:Connect(down)
	button.MouseButton1Up:Connect(up)
	button.MouseLeave:Connect(up)
	button:SetAttribute("Chunky", true)
	return button, face
end

-- Recolor a chunky button (e.g. green "buy" -> grey "can't afford")
function UIKit.recolor(button: GuiObject, top: Color3, bottom: Color3)
	local face = button:FindFirstChild("Face")
	local lip = button:FindFirstChild("Lip")
	if face and face:FindFirstChildOfClass("UIGradient") then
		face:FindFirstChildOfClass("UIGradient").Color = ColorSequence.new(top, bottom)
	end
	if lip then
		lip.BackgroundColor3 = darker(bottom, 0.3)
	end
end

UIKit.GREEN_BTN = { Color3.fromRGB(150, 245, 110), Color3.fromRGB(40, 185, 70) }
UIKit.GREY_BTN = { Color3.fromRGB(205, 205, 222), Color3.fromRGB(150, 150, 172) }
UIKit.GOLD_BTN = { Color3.fromRGB(255, 228, 100), Color3.fromRGB(245, 160, 30) }
UIKit.BLUE_BTN = { Color3.fromRGB(130, 210, 255), Color3.fromRGB(40, 130, 240) }
UIKit.RED_BTN = { Color3.fromRGB(255, 120, 120), Color3.fromRGB(220, 45, 65) }
UIKit.PURPLE_BTN = { Color3.fromRGB(215, 160, 255), Color3.fromRGB(140, 70, 235) }

-- A red 3D ✖ in the corner of a panel
function UIKit.closeButton(parent: GuiObject, onClose: () -> (), Effects)
	local button, face = UIKit.chunky({
		Name = "Close",
		Size = UDim2.fromOffset(50, 54),
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 10, 0, -12),
		Top = UIKit.RED_BTN[1],
		Bottom = UIKit.RED_BTN[2],
		Radius = UDim.new(0.3, 0),
		ZIndex = 6,
		Parent = parent,
	})
	UIKit.text({ Text = "X", TextColor3 = UIKit.WHITE, Outline = 3, Size = UDim2.fromScale(0.6, 0.6), Position = UDim2.fromScale(0.2, 0.18), ZIndex = 6, Parent = face })
	UIKit.squishy(button, onClose, Effects)
	return button
end

-- ─── Panels ──────────────────────────────────────────────────────────────────
-- A window: drop shadow, light striped body, a colored title banner (icon + big
-- outlined title) and a red ✖. Returns { Panel, Header, Close, Pop }:
--   Panel: the frame to show/hide and put content in (content y >= 70 sits
--   under the banner). p = { Title?, Icon?, Top?, Bottom?, OnClose, Effects, Name? }
UIKit.HEADER = 66
function UIKit.panel(holder: GuiObject, p)
	local top = p.Top or Color3.fromRGB(120, 190, 255)
	local bottom = p.Bottom or Color3.fromRGB(45, 110, 235)
	local panel = make("Frame", {
		Name = p.Name or "Panel",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		Parent = holder,
	})
	local pop = make("UIScale", { Parent = panel })
	make("Frame", { -- drop shadow
		Name = "Shadow",
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.6,
		Size = UDim2.fromScale(1, 1),
		Position = UDim2.fromOffset(0, 10),
		ZIndex = -3,
		Parent = panel,
	}, { UIKit.corner(30) })
	local body = make("Frame", {
		Name = "Body",
		BackgroundColor3 = UIKit.WHITE,
		Size = UDim2.fromScale(1, 1),
		ZIndex = -2,
		Parent = panel,
	}, { UIKit.corner(30), UIKit.stroke(UIKit.INK, 5), UIKit.gradient(Color3.fromRGB(250, 252, 255), Color3.fromRGB(214, 228, 250)) })
	make("ImageLabel", { -- faint stripes
		Name = "Stripes",
		BackgroundTransparency = 1,
		Image = UIKit.STRIPES,
		ImageColor3 = Color3.fromRGB(110, 150, 230),
		ImageTransparency = 0.9,
		ScaleType = Enum.ScaleType.Tile,
		TileSize = UDim2.fromOffset(96, 96),
		Size = UDim2.fromScale(1, 1),
		ZIndex = -2,
		Parent = body,
	}, { UIKit.corner(30) })
	local header = make("Frame", {
		Name = "Header",
		BackgroundColor3 = UIKit.WHITE,
		Size = UDim2.new(1, 0, 0, UIKit.HEADER),
		ZIndex = -1,
		Parent = panel,
	}, { UIKit.corner(30), UIKit.gradient(top, bottom), UIKit.stroke(UIKit.INK, 5) })
	make("Frame", { -- squares off the banner's bottom corners
		BackgroundColor3 = bottom,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 30),
		Position = UDim2.new(0, 0, 1, -30),
		ZIndex = -1,
		Parent = header,
	})
	make("Frame", { -- shine on the banner
		BackgroundColor3 = UIKit.WHITE,
		BackgroundTransparency = 0.75,
		Size = UDim2.new(1, -40, 0, 16),
		Position = UDim2.fromOffset(20, 6),
		ZIndex = -1,
		Parent = header,
	}, { UIKit.corner() })
	make("Frame", { -- dark line under the banner
		BackgroundColor3 = UIKit.INK,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 4),
		Position = UDim2.new(0, 0, 1, -2),
		ZIndex = -1,
		Parent = header,
	})
	if p.Title then
		local x = 24
		if p.Icon and UIKit.iconId(p.Icon) then
			UIKit.icon(p.Icon, { Size = UDim2.fromOffset(62, 62), Position = UDim2.fromOffset(18, -6), ZIndex = 2, Parent = panel })
			x = 88
		end
		UIKit.text({ Name = "Title", Text = p.Title, TextColor3 = UIKit.WHITE, Outline = 3.5, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, -x - 70, 0, 42), Position = UDim2.fromOffset(x, 12), ZIndex = 2, Parent = panel })
	end
	local close = UIKit.closeButton(panel, p.OnClose, p.Effects)
	return { Panel = panel, Header = header, Close = close, Pop = pop }
end

-- A white outlined section title for inside panels
function UIKit.section(props)
	props.TextColor3 = props.TextColor3 or UIKit.INK
	props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
	props.Text = string.upper(props.Text or "") -- the game font looks best in capitals
	props.Font = nil
	local label = UIKit.text(props)
	label.Font = UIKit.TITLE_FONT
	return label
end

-- Only one big panel (Shop, Book, Rebirth, Settings, Pads, Worlds) open at a time:
-- opening one closes whatever else was open.
local openNow: { Name: string, Close: () -> () }? = nil

function UIKit.Opened(name: string, close: () -> ())
	local prev = openNow
	openNow = { Name = name, Close = close }
	if prev and prev.Name ~= name then
		prev.Close()
	end
end

function UIKit.Closed(name: string)
	if openNow and openNow.Name == name then
		openNow = nil
	end
end

function UIKit.AnyOpen(): boolean
	return openNow ~= nil
end

function UIKit.tween(inst: Instance, time: number, props, style: Enum.EasingStyle?, dir: Enum.EasingDirection?)
	local t = TweenService:Create(inst, TweenInfo.new(time, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	t:Play()
	return t
end

-- Every button squishes when pressed and grows a little on hover
function UIKit.squishy(button: GuiButton, onActivate: () -> (), Effects)
	local scale = make("UIScale", { Parent = button })
	button.MouseEnter:Connect(function()
		UIKit.tween(scale, 0.15, { Scale = 1.05 }, Enum.EasingStyle.Back)
	end)
	button.MouseLeave:Connect(function()
		UIKit.tween(scale, 0.15, { Scale = 1 })
	end)
	button.MouseButton1Down:Connect(function()
		UIKit.tween(scale, 0.08, { Scale = 0.9 })
	end)
	button.MouseButton1Up:Connect(function()
		UIKit.tween(scale, 0.35, { Scale = 1 }, Enum.EasingStyle.Elastic)
	end)
	button.Activated:Connect(function()
		if Effects then
			Effects.PlaySound("Click")
		end
		onActivate()
	end)
	return scale
end

-- A UIScale on `holder` that keeps it readable on phones and TVs
function UIKit.fit(holder: GuiObject, designHeight: number, designWidth: number?)
	local camera = workspace.CurrentCamera
	local s = make("UIScale", { Parent = holder })
	local function refresh()
		local v = camera.ViewportSize
		local k = v.Y / designHeight
		if designWidth then
			k = math.min(k, v.X / designWidth)
		end
		s.Scale = math.clamp(k, 0.55, UIKit.MAX_SCALE)
	end
	refresh()
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(refresh)
	return s
end

-- A little 3D picture of a toy. spin = true keeps it turning slowly.
function UIKit.thumbnail(parent: Instance, id: string, seed: number?, size: UDim2, position: UDim2, spin: boolean?)
	local vp = make("ViewportFrame", {
		BackgroundTransparency = 1,
		Size = size,
		Position = position,
		Ambient = Color3.fromRGB(200, 200, 210),
		LightColor = Color3.new(1, 1, 1),
		LightDirection = Vector3.new(-1, -2, -1),
		Parent = parent,
	})
	local ok, model = pcall(ObjectFactory.Create, id, 1, Random.new(seed or 7), 2)
	if not ok then
		return vp
	end
	model:PivotTo(CFrame.new())
	model.Parent = vp
	local cf, ext = model:GetBoundingBox()
	local cam = Instance.new("Camera")
	cam.FieldOfView = 40
	local dist = math.max(ext.X, ext.Y, ext.Z) * 1.8
	local center = cf.Position
	local function place(angle: number)
		cam.CFrame = CFrame.lookAt(center + Vector3.new(math.sin(angle) * 0.75, 0.6, -math.cos(angle)).Unit * dist, center)
	end
	place(-0.6)
	cam.Parent = vp
	vp.CurrentCamera = cam
	if spin then
		local start = os.clock()
		local conn
		conn = RunService.RenderStepped:Connect(function()
			if not vp.Parent then
				conn:Disconnect()
				return
			end
			place(-0.6 + (os.clock() - start) * 1.2)
		end)
	end
	return vp
end

-- Confetti that bursts out of `origin` (a UDim2 inside `parent`) and falls
function UIKit.confetti(parent: GuiObject, origin: UDim2, count: number?)
	local rng = Random.new()
	for _ = 1, count or 26 do
		local bit = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = origin,
			Size = UDim2.fromOffset(rng:NextInteger(8, 14), rng:NextInteger(5, 9)),
			BackgroundColor3 = Palette.Pick(Palette.CandyList, rng),
			Rotation = rng:NextNumber(0, 360),
			ZIndex = 20,
			Parent = parent,
		}, { make("UICorner", { CornerRadius = UDim.new(0, 2) }) })
		local a = rng:NextNumber(0, math.pi * 2)
		local d = rng:NextNumber(90, 230)
		local mid = origin + UDim2.fromOffset(math.cos(a) * d, math.sin(a) * d * 0.6 - 60)
		local t1 = TweenService:Create(bit, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = mid, Rotation = bit.Rotation + rng:NextNumber(-180, 180) })
		t1:Play()
		t1.Completed:Once(function()
			local t2 = TweenService:Create(bit, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				Position = mid + UDim2.fromOffset(rng:NextNumber(-30, 30), rng:NextNumber(120, 200)),
				BackgroundTransparency = 1,
				Rotation = bit.Rotation + rng:NextNumber(-360, 360),
			})
			t2:Play()
			t2.Completed:Once(function()
				bit:Destroy()
			end)
		end)
	end
end

-- The stats stack in the bottom-left corner: the big Money pill at the bottom and
-- slim 💪 Strength / 💨 Speed pills above it (biggest at the bottom).
-- On phones it sits on the left, just under the top menu row (clear of the thumbstick).
local stack: Frame? = nil
UIKit.PILL_SIZE = Vector2.new(214, 58) -- the Money bar
UIKit.SLIM_SIZE = Vector2.new(214, 46) -- the 💪 / 💨 bars above it

-- A currency bar: a big icon overlapping the left end of a colored bar, the value
-- in big outlined game font, the note ("+$5/s", "x1.50 size") small on the right.
local function currencyBar(order: number, p, height: number)
	local WHITE = UIKit.WHITE
	local card = make("Frame", {
		Name = p.Word,
		LayoutOrder = order,
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(UIKit.PILL_SIZE.X, height),
		Parent = UIKit.StatsStack(),
	})
	local pop = make("UIScale", { Parent = card })
	local inset = math.floor(height * 0.42)
	local bar = make("Frame", {
		Name = "Bar",
		BackgroundColor3 = WHITE,
		Position = UDim2.fromOffset(inset, math.floor(height * 0.1)),
		Size = UDim2.new(1, -inset, 1, -math.floor(height * 0.2)),
		Parent = card,
	}, { UIKit.corner(), UIKit.gradient(p.Top, p.Bottom), UIKit.stroke(UIKit.INK, 3) })
	make("Frame", { -- shine
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 0.72,
		Size = UDim2.new(1, -height, 0.28, 0),
		Position = UDim2.new(0, height * 0.6, 0.1, 0),
		Parent = bar,
	}, { UIKit.corner() })
	local icon = UIKit.icon(p.Emoji, {
		Name = "Icon",
		Size = UDim2.fromOffset(height + 6, height + 6),
		Position = UDim2.fromOffset(-6, -3),
		ZIndex = 2,
		Parent = card,
	})
	local value = UIKit.text({
		Name = "Value",
		Text = "0",
		TextColor3 = WHITE,
		Outline = 2.5,
		TextXAlignment = Enum.TextXAlignment.Left,
		Size = UDim2.new(0.52, -height * 0.4, 0.72, 0),
		Position = UDim2.new(0, height * 0.62, 0.14, 0),
		Parent = bar,
	})
	local sub = UIKit.text({
		Name = "Sub",
		Text = "",
		TextColor3 = WHITE,
		Outline = 1.6,
		Body = true,
		TextXAlignment = Enum.TextXAlignment.Right,
		Size = UDim2.new(0.36, 0, 0.4, 0),
		Position = UDim2.new(0.64, -14, 0.3, 0),
		Parent = bar,
	})
	-- (old callers style the emoji label; there isn't one any more)
	local emoji = make("TextLabel", { Name = "Emoji", Visible = false, Parent = card })
	return { Card = card, Value = value, Sub = sub, Pop = pop, Icon = icon, Emoji = emoji }
end

-- One counter: a currency bar. p.Compact = a slimmer bar stacked above Money
-- (💪 / 💨). Returns { Card, Value, Sub, Pop }.
function UIKit.StatPill(order: number, p: { Word: string, Emoji: string, Top: Color3, Bottom: Color3, Accent: Color3, Compact: boolean? })
	if p.Compact then
		return currencyBar(order - 10, p, UIKit.SLIM_SIZE.Y) -- always above Money
	end
	return currencyBar(order, p, UIKit.PILL_SIZE.Y)
end

function UIKit.StatsStack(): Frame
	if stack then
		return stack
	end
	local Players = game:GetService("Players")
	local UserInputService = game:GetService("UserInputService")
	local gui = make("ScreenGui", {
		Name = "StatsStack",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	})
	local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	stack = make("Frame", {
		Name = "Stack",
		BackgroundTransparency = 1,
		AnchorPoint = if touch then Vector2.new(0, 0) else Vector2.new(0, 1),
		Position = if touch then UDim2.fromOffset(20, 90) else UDim2.new(0, 20, 1, -20),
		Size = UDim2.fromOffset(UIKit.PILL_SIZE.X, UIKit.PILL_SIZE.Y + 2 * UIKit.SLIM_SIZE.Y + 2 * 6),
		Parent = gui,
	}, {
		make("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			VerticalAlignment = Enum.VerticalAlignment.Bottom,
			HorizontalAlignment = Enum.HorizontalAlignment.Left,
			Padding = UDim.new(0, 6),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	UIKit.fit(stack, UIKit.HUD_HEIGHT)
	if touch then
		-- keep it just below the SHOP / BOOK / REBIRTH row, whatever the screen size
		local row = UIKit.SideMenu()
		local function place()
			local bottom = row.AbsolutePosition.Y + row.AbsoluteSize.Y
			stack.Position = UDim2.fromOffset(20, math.floor(bottom + 4))
		end
		row:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
		row:GetPropertyChangedSignal("AbsolutePosition"):Connect(place)
		task.defer(place)
	end
	return stack :: Frame
end

-- ─── The side menu: every screen button in one tidy column ──────────────────
-- PC / console: a column on the left edge, centred top to bottom.
-- Phones: one row along the top-left (the thumbstick owns the bottom-left).
-- Controllers add their button with UIKit.menuButton(order, ...).
local menu: Frame? = nil
UIKit.MENU_BUTTON = 70

function UIKit.SideMenu(): Frame
	if menu then
		return menu
	end
	local Players = game:GetService("Players")
	local UserInputService = game:GetService("UserInputService")
	local gui = make("ScreenGui", {
		Name = "SideMenu",
		ResetOnSpawn = false,
		DisplayOrder = 3,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	})
	local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	menu = make("Frame", {
		Name = "Menu",
		BackgroundTransparency = 1,
		AnchorPoint = if touch then Vector2.new(0, 0) else Vector2.new(0, 0.5),
		Position = if touch then UDim2.fromOffset(12, 10) else UDim2.new(0, 14, 0.5, 0),
		AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.new(),
		Parent = gui,
	}, {
		make("UIListLayout", {
			FillDirection = if touch then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 10),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
		make("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8) }),
	})
	UIKit.fit(menu, UIKit.HUD_HEIGHT)
	return menu :: Frame
end

-- A chunky 3D icon button with its word underneath (and a key chip on PC)
local function keyChip(button: GuiObject, key: string)
	if not game:GetService("UserInputService").KeyboardEnabled then
		return
	end
	make("TextLabel", {
		Name = "Key",
		Text = key,
		Font = UIKit.TITLE_FONT,
		TextScaled = true,
		TextColor3 = UIKit.WHITE,
		BackgroundColor3 = UIKit.INK,
		Size = UDim2.fromOffset(22, 22),
		Position = UDim2.fromOffset(-7, -7),
		ZIndex = 5,
		Parent = button,
	}, { UIKit.corner(), make("UIPadding", { PaddingTop = UDim.new(0, 3), PaddingBottom = UDim.new(0, 2) }), UIKit.stroke(UIKit.WHITE, 1.5) })
end

function UIKit.menuButton(order: number, emoji: string, word: string, top: Color3, bottom: Color3, keyHint: string?, size: number?)
	local s = size or UIKit.MENU_BUTTON
	local button, face = UIKit.chunky({
		Name = word .. "Button",
		Size = UDim2.fromOffset(s, s + 6),
		Top = top,
		Bottom = bottom,
		LayoutOrder = order,
		Parent = UIKit.SideMenu(),
	})
	local withWord = s >= 56
	UIKit.icon(emoji, {
		Name = "Icon",
		Size = if withWord then UDim2.fromScale(0.74, 0.66) else UDim2.fromScale(0.76, 0.76),
		Position = if withWord then UDim2.fromScale(0.13, 0.0) else UDim2.fromScale(0.12, 0.12),
		Parent = face,
	})
	if withWord then
		UIKit.text({ Name = "Word", Text = word, TextColor3 = UIKit.WHITE, Size = UDim2.new(1, 6, 0.3, 0), Position = UDim2.new(0, -3, 0.66, 0), Outline = 2, Parent = face })
	end
	if keyHint then
		keyChip(button, keyHint)
	end
	return button
end

-- the little red "!" / "NEW" bubble in a menu button's top-right corner
function UIKit.menuBadge(button: GuiObject, label: string?): TextLabel
	return make("TextLabel", {
		Text = label or "!",
		Font = UIKit.TITLE_FONT,
		TextScaled = true,
		TextColor3 = UIKit.WHITE,
		BackgroundColor3 = Color3.fromRGB(240, 70, 90),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -4, 0, 4),
		Size = if label then UDim2.fromOffset(40, 22) else UDim2.fromOffset(26, 26),
		Visible = false,
		ZIndex = 6,
		Parent = button,
	}, { UIKit.corner(), UIKit.stroke(UIKit.INK, 2.5), UIKit.gradient(Color3.fromRGB(255, 110, 120), Color3.fromRGB(225, 40, 60)) })
end

-- A big chunky 3D action button: icon on top, a word underneath, optional key chip
function UIKit.bigButton(parent: Instance, emoji: string, word: string, top: Color3, bottom: Color3, size: number, keyHint: string?)
	local button, face = UIKit.chunky({ Size = UDim2.fromOffset(size, size + 8), Top = top, Bottom = bottom, Lip = 8, Parent = parent })
	UIKit.icon(emoji, { Name = "Icon", Size = UDim2.fromScale(0.68, 0.6), Position = UDim2.fromScale(0.16, 0.04), Parent = face })
	UIKit.text({ Name = "Word", Text = word, TextColor3 = UIKit.WHITE, Size = UDim2.fromScale(0.9, 0.28), Position = UDim2.fromScale(0.05, 0.64), Outline = 2.5, Parent = face })
	if keyHint then
		keyChip(button, keyHint)
	end
	return button
end

return UIKit
