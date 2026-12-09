--[[
	HideController (client) — helps kids find and use hiding spots.

	  • When the Guardian is suspicious (Attention >= HINT_ATTENTION) or chasing,
	    nearby hiding spots show a tag: "🙈 Hide here!" if you fit, "🔒 Too big!"
	    if you don't (spit some toys out to shrink!)
	  • While you're hidden: a "🙈 HIDDEN" badge pops in at the top of the screen
	    (your slime also turns see-through — SlimeVisualController does that)
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GuardianConfig = require(ReplicatedStorage:WaitForChild("Shared").Config.GuardianConfig)

local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

local FONT = Enum.Font.FredokaOne
local INK = Color3.fromRGB(40, 30, 60)
local GREEN = Color3.fromRGB(110, 220, 120)
local GREY = Color3.fromRGB(170, 160, 190)
local HINT_ATTENTION = 40
local HINT_RANGE = 70
local REFRESH = 0.25

local HideController = {}

local Effects
local hints = {} -- [zone] = hint
local badge: Frame
local badgeLabel: TextLabel
local badgeScale: UIScale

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

local function makeHint(zone: BasePart)
	local gui = make("BillboardGui", {
		Name = "HideHint",
		Size = UDim2.fromOffset(160, 42),
		StudsOffsetWorldSpace = Vector3.new(0, zone.Size.Y / 2 + 3, 0),
		LightInfluence = 0,
		MaxDistance = HINT_RANGE + 20,
		Adornee = zone,
		Enabled = false,
		Parent = Camera,
	})
	local pill = make("Frame", {
		BackgroundColor3 = Color3.new(1, 1, 1),
		Size = UDim2.fromScale(1, 1),
		Parent = gui,
	}, { make("UICorner", { CornerRadius = UDim.new(1, 0) }) })
	local stroke = make("UIStroke", { Thickness = 3, Color = GREEN, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = pill })
	local scale = make("UIScale", { Parent = pill })
	local label = make("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -16, 1, -8),
		Position = UDim2.fromOffset(8, 4),
		Font = FONT,
		TextScaled = true,
		TextColor3 = INK,
		Parent = pill,
	})
	local hint = { Gui = gui, Label = label, Stroke = stroke, Scale = scale, Shown = false, Fits = nil }
	hints[zone] = hint
	zone.AncestryChanged:Connect(function()
		if not zone:IsDescendantOf(workspace) then
			gui:Destroy()
			hints[zone] = nil
		end
	end)
	return hint
end

local function refreshHints()
	local character = LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local inGuardianWorld = GuardianConfig.Guardians[LocalPlayer:GetAttribute("World") or ""] ~= nil
	local worried = (LocalPlayer:GetAttribute("Attention") or 0) >= HINT_ATTENTION or LocalPlayer:GetAttribute("Chased") == true
	local want = root ~= nil and inGuardianWorld and worried
		and not LocalPlayer:GetAttribute("AtLab")
		and not LocalPlayer:GetAttribute("Hidden")
	local d = (character and character:GetAttribute("PhysicalSize")) or 3

	for _, zone in CollectionService:GetTagged("HideSpot") do
		if zone:IsA("BasePart") then
			local hint = hints[zone] or makeHint(zone)
			local show = want and (zone.Position - (root :: BasePart).Position).Magnitude < HINT_RANGE
			if show then
				local fits = d <= (zone:GetAttribute("MaxSize") or 0)
				if fits ~= hint.Fits then
					hint.Fits = fits
					hint.Label.Text = if fits then "🙈 Hide here!" else "🔒 Too big!"
					hint.Stroke.Color = if fits then GREEN else GREY
				end
				if not hint.Shown then
					hint.Gui.Enabled = true
					hint.Scale.Scale = 0.3
					TweenService:Create(hint.Scale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
				end
			elseif hint.Shown then
				hint.Gui.Enabled = false
			end
			hint.Shown = show
		end
	end
end

local function onHiddenChanged()
	local hidden = LocalPlayer:GetAttribute("Hidden") == true
	if hidden then
		local g = GuardianConfig.Guardians[LocalPlayer:GetAttribute("World") or ""]
		badgeLabel.Text = "🙈 HIDDEN! " .. (if g then g.DisplayName .. " can't see you" else "")
		badge.Visible = true
		badgeScale.Scale = 0.3
		TweenService:Create(badgeScale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		Effects.PlaySound("Pop", nil, 0.6)
	else
		local t = TweenService:Create(badgeScale, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Scale = 0 })
		t.Completed:Connect(function()
			if not LocalPlayer:GetAttribute("Hidden") then
				badge.Visible = false
			end
		end)
		t:Play()
	end
	refreshHints()
end

function HideController.Init(controllers)
	Effects = controllers.EffectsController
end

function HideController.Start()
	local gui = make("ScreenGui", {
		Name = "HideHUD",
		ResetOnSpawn = false,
		Parent = LocalPlayer:WaitForChild("PlayerGui"),
	})
	local holder = make("Frame", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 158),
		Size = UDim2.fromOffset(380, 46),
		Parent = gui,
	})
	-- same screen-height scaling as the rest of the HUD
	local fit = make("UIScale", { Parent = holder })
	local function refreshFit()
		fit.Scale = math.clamp(Camera.ViewportSize.Y / 760, 0.68, 1) -- never past design size (UIKit.MAX_SCALE)
	end
	refreshFit()
	Camera:GetPropertyChangedSignal("ViewportSize"):Connect(refreshFit)

	badge = make("Frame", {
		BackgroundColor3 = Color3.fromRGB(235, 255, 240),
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		Parent = holder,
	}, {
		make("UICorner", { CornerRadius = UDim.new(1, 0) }),
		make("UIStroke", { Color = GREEN, Thickness = 3.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
	})
	badgeScale = make("UIScale", { Parent = badge })
	badgeLabel = make("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -24, 1, -10),
		Position = UDim2.fromOffset(12, 5),
		Font = FONT,
		TextScaled = true,
		TextColor3 = INK,
		Parent = badge,
	})

	LocalPlayer:GetAttributeChangedSignal("Hidden"):Connect(onHiddenChanged)
	LocalPlayer:GetAttributeChangedSignal("Chased"):Connect(refreshHints)

	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= REFRESH then
			acc = 0
			refreshHints()
		end
	end)
end

return HideController
