--[[
	AttentionController (client) — the Attention Meter on the HUD.

	A cartoon eye beside the money counter: sleepy and half-closed when calm,
	opening wider as attention rises; the pupil darts around when it's close,
	and at 100 the eye shakes and the panel pulses with "SPOTTED!".
	A smooth fill bar goes green -> yellow -> red underneath the Guardian's mood.

	Shown only outside the Lab, in worlds that have a Guardian. Reads the
	server's "Attention" / "AttentionAlert" player attributes; never changes them.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GuardianConfig = require(Shared.Config.GuardianConfig)
local UIKit = require(script.Parent.Parent:WaitForChild("UIKit"))

local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

local FONT = Enum.Font.FredokaOne
local INK = Color3.fromRGB(40, 30, 60)
local WHITE = Color3.new(1, 1, 1)
local GREEN = Color3.fromRGB(110, 220, 120)
local YELLOW = Color3.fromRGB(255, 210, 60)
local RED = Color3.fromRGB(255, 80, 100)
local IRIS_CALM = Color3.fromRGB(90, 170, 255)
local LID = Color3.fromRGB(205, 188, 255)

local AttentionController = {}

local Effects
local cluster: Frame
local panel: Frame
local fitScale: UIScale
local pulseScale: UIScale
local eyeHolder: Frame
local eyePop: UIScale
local topLid: Frame
local bottomLid: Frame
local iris: Frame
local pupil: Frame
local fill: Frame
local label: TextLabel

local shown = false
local displayed = 0 -- smoothed meter value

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

local function round(): UICorner
	return make("UICorner", { CornerRadius = UDim.new(1, 0) })
end

local function guardianName(): string?
	local g = GuardianConfig.Guardians[LocalPlayer:GetAttribute("World") or ""]
	return g and g.DisplayName
end

local function moodText(v: number, alert: boolean): string
	local name = guardianName() or "?"
	if alert then
		return "🚨 SPOTTED!"
	elseif v >= 80 then
		return "😠 " .. name .. ": Almost!"
	elseif v >= 50 then
		return "😮 " .. name .. ": Suspicious"
	elseif v >= 25 then
		return "👀 " .. name .. ": Curious"
	end
	return "💤 " .. name .. ": Snoozing"
end

local function meterColor(t: number): Color3
	if t < 0.5 then
		return GREEN:Lerp(YELLOW, t / 0.5)
	end
	return YELLOW:Lerp(RED, (t - 0.5) / 0.5)
end

local function build()
	local gui = make("ScreenGui", {
		Name = "AttentionHUD",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = LocalPlayer:WaitForChild("PlayerGui"),
	})
	-- sits to the right of the size meter (which is centred, 330 px wide)
	cluster = make("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(250, 78),
		Visible = false,
		Parent = gui,
	})
	fitScale = make("UIScale", { Parent = cluster })

	panel = make("Frame", {
		BackgroundColor3 = WHITE,
		Size = UDim2.fromScale(1, 1),
		Position = UDim2.fromOffset(0, -120),
		Parent = cluster,
	}, {
		round(),
		make("UIStroke", { Color = INK, Thickness = 4, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
		make("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(125, 105, 220), Color3.fromRGB(55, 40, 135)), Rotation = 90 }),
	})
	pulseScale = make("UIScale", { Parent = panel })
	make("Frame", { BackgroundColor3 = WHITE, BackgroundTransparency = 0.8, Size = UDim2.new(1, -110, 0, 14), Position = UDim2.fromOffset(84, 5), Parent = panel }, { round() }) -- shine

	-- the eye: a round CanvasGroup clips the lids into a perfect circle
	eyeHolder = make("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(62, 62),
		Position = UDim2.fromOffset(8, 8),
		Parent = panel,
	}, { round(), make("UIStroke", { Color = INK, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }) })
	eyePop = make("UIScale", { Parent = eyeHolder })
	local eye = make("CanvasGroup", {
		BackgroundColor3 = WHITE,
		Size = UDim2.fromScale(1, 1),
		Parent = eyeHolder,
	}, { round() })
	iris = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(34, 34),
		BackgroundColor3 = IRIS_CALM,
		Parent = eye,
	}, { round() })
	pupil = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.5, 0.5),
		BackgroundColor3 = INK,
		Parent = iris,
	}, { round() })
	make("Frame", { -- glint
		Position = UDim2.fromScale(0.12, 0.1),
		Size = UDim2.fromScale(0.28, 0.28),
		BackgroundColor3 = WHITE,
		Parent = iris,
	}, { round() })
	topLid = make("Frame", {
		BackgroundColor3 = LID,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 0.45),
		Parent = eye,
	}, {
		make("Frame", { -- lash line
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			Size = UDim2.new(1, 0, 0, 3),
			BackgroundColor3 = INK,
			BorderSizePixel = 0,
		}),
	})
	bottomLid = make("Frame", {
		BackgroundColor3 = LID,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.fromScale(1, 0.45),
		Parent = eye,
	}, {
		make("Frame", {
			Size = UDim2.new(1, 0, 0, 2),
			BackgroundColor3 = INK,
			BorderSizePixel = 0,
		}),
	})

	label = make("TextLabel", {
		BackgroundTransparency = 1,
		Font = Enum.Font.LuckiestGuy,
		TextScaled = true,
		TextColor3 = WHITE,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "",
		Size = UDim2.new(1, -96, 0, 28),
		Position = UDim2.fromOffset(80, 9),
		Parent = panel,
	}, { make("UIStroke", { Color = INK, Thickness = 2.5 }) })
	local track = make("Frame", {
		BackgroundColor3 = Color3.fromRGB(25, 18, 50),
		Size = UDim2.new(1, -96, 0, 22),
		Position = UDim2.fromOffset(80, 44),
		Parent = panel,
	}, { round(), make("UIStroke", { Color = INK, Thickness = 2.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }) })
	fill = make("Frame", {
		BackgroundColor3 = GREEN,
		Size = UDim2.fromScale(0, 1),
		Parent = track,
	}, { round() })
	make("Frame", { -- glossy highlight on the fill
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 0.6,
		Size = UDim2.new(1, -8, 0.3, 0),
		Position = UDim2.new(0, 4, 0.12, 0),
		Parent = fill,
	}, { round() })
end

local function refreshFit()
	local s = math.clamp(Camera.ViewportSize.Y / UIKit.HUD_HEIGHT, 0.55, UIKit.MAX_SCALE) -- same as the size meter
	fitScale.Scale = s
	-- size meter is 330 wide and centred: start just right of it
	cluster.Position = UDim2.new(0.5, (165 + 12) * s, 0, 8 + 7 * s)
end

local function refreshVisible()
	local want = guardianName() ~= nil and not LocalPlayer:GetAttribute("AtLab")
	if want == shown then
		return
	end
	shown = want
	if want then
		cluster.Visible = true
		panel.Position = UDim2.fromOffset(0, -120)
		TweenService:Create(panel, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = UDim2.fromOffset(0, 0) }):Play()
	else
		local t = TweenService:Create(panel, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Position = UDim2.fromOffset(0, -120) })
		t.Completed:Connect(function()
			if not shown then
				cluster.Visible = false
			end
		end)
		t:Play()
	end
end

local lastValue = 0
local function onAttentionChanged()
	local v = LocalPlayer:GetAttribute("Attention") or 0
	if v - lastValue >= 4 and shown then
		-- a sudden spike (absorb combo, big object): the eye pops
		eyePop.Scale = 1.3
		TweenService:Create(eyePop, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		Effects.PlaySound("Pop", nil, 0.5)
	end
	lastValue = v
end

local function step(dt: number)
	if not shown then
		return
	end
	local target = LocalPlayer:GetAttribute("Attention") or 0
	local alert = LocalPlayer:GetAttribute("AttentionAlert") == true
	displayed += (target - displayed) * (1 - math.exp(-8 * dt))
	local t = math.clamp(displayed / 100, 0, 1)
	local now = os.clock()

	-- eyelids: sleepy at 0, wide open at 100
	local open = 0.14 + 0.86 * t ^ 0.8
	local lid = (1 - open) / 2
	topLid.Size = UDim2.fromScale(1, lid)
	bottomLid.Size = UDim2.fromScale(1, lid)

	-- iris dilates and turns red; pupil wanders lazily, then darts when close
	iris.Size = UDim2.fromOffset(32 + 10 * t, 32 + 10 * t)
	iris.BackgroundColor3 = IRIS_CALM:Lerp(RED, math.clamp((t - 0.4) / 0.6, 0, 1))
	local speed = if t > 0.8 then 5 else 0.8
	local wander = if t > 0.8 then 9 else 6
	iris.Position = UDim2.new(0.5, math.sin(now * speed) * wander + math.sin(now * speed * 2.3) * 2, 0.5, math.cos(now * speed * 0.7) * 2)

	-- shake when nearly spotted, pulse when spotted
	eyeHolder.Rotation = if t > 0.85 then math.sin(now * 40) * 5 * (t - 0.85) / 0.15 else 0
	pulseScale.Scale = if alert then 1 + math.abs(math.sin(now * 6)) * 0.07 else 1

	fill.Size = UDim2.fromScale(t, 1)
	fill.BackgroundColor3 = if alert and math.floor(now * 6) % 2 == 0 then WHITE else meterColor(t)
	label.Text = string.upper(moodText(displayed, alert))
	label.TextColor3 = if alert then Color3.fromRGB(255, 120, 130) else WHITE
end

function AttentionController.Init(controllers)
	Effects = controllers.EffectsController
end

function AttentionController.Start()
	build()
	refreshFit()
	Camera:GetPropertyChangedSignal("ViewportSize"):Connect(refreshFit)
	refreshVisible()
	LocalPlayer:GetAttributeChangedSignal("AtLab"):Connect(refreshVisible)
	LocalPlayer:GetAttributeChangedSignal("World"):Connect(refreshVisible)
	LocalPlayer:GetAttributeChangedSignal("Attention"):Connect(onAttentionChanged)
	RunService.RenderStepped:Connect(step)
end

return AttentionController
