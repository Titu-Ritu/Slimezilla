--[[
	HeavySlurpController (client) — hold-to-slurp for Heavy (Legendary) Treasures.

	  • Touch a Heavy Treasure you're big enough for -> the 👅 HOLD button pops up
	    (also F on keyboard, R1 on a controller)
	  • Hold it: the server starts the slurp (SlurpRequest) and owns the timer.
	    You see a purple bead circle filling around your slime, a "👅 62%"
	    bubble, a slurpy beam from the Treasure into your mouth, and the
	    Treasure wobbling and leaning toward you
	  • Let go, drift away, get grabbed or chased -> it breaks (the server says why)
	  • Done -> TreasureController plays the big GULP!
	Everyone sees a Treasure wobble while someone slurps it (model attr SlurpedBy).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TreasureConfig = require(Shared.Config.TreasureConfig)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local Remotes = require(Shared.Remotes)

local Cfg = TreasureConfig.Heavy
local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

local BEADS = 24
local SCAN_EVERY = 0.15
local FONT = Enum.Font.FredokaOne
local INK = Color3.fromRGB(40, 30, 60)
local PURPLE = Color3.fromRGB(185, 90, 255)
local BEAD_OFF = Color3.fromRGB(255, 255, 255)

local HeavySlurpController = {}

local Effects
local UI
local SlimeVisual
local request: RemoteEvent

local heavies = {} -- [model] = { Parts, Base CFrames } (for the wobble)
local candidate: Model? = nil
local target: Model? = nil -- the one we asked the server to slurp
local holding = false
local active = false

local fx: Folder
local beads: { Part } = {}
local bubble: BillboardGui
local bubbleText: TextLabel
local beamFrom: Attachment
local beamTo: Attachment
local beam: Beam
local lastSlurpSound, lastSparkle = 0, 0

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

-- ─── Helpers ─────────────────────────────────────────────────────────────────

local function slimeInfo(): (Vector3?, number)
	local character = LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid then
		return nil, 0
	end
	local d = character:GetAttribute("PhysicalSize") or 3
	local ground = root.Position.Y - root.Size.Y / 2 - humanoid.HipHeight
	return Vector3.new(root.Position.X, ground + d / 2, root.Position.Z), d
end

-- same "edge distance" the server uses
local function edgeDistance(center: Vector3, d: number, model: Model): number
	local hitbox = model.PrimaryPart
	if not hitbox then
		return math.huge
	end
	local p = hitbox.CFrame:PointToObjectSpace(center)
	local h = hitbox.Size / 2
	local closest = Vector3.new(math.clamp(p.X, -h.X, h.X), math.clamp(p.Y, -h.Y, h.Y), math.clamp(p.Z, -h.Z, h.Z))
	return math.max(0, (p - closest).Magnitude - d / 2)
end

-- ─── Which Heavy Treasure can I slurp right now? ─────────────────────────────

local function scan()
	local center, d = slimeInfo()
	candidate = nil
	if not center or LocalPlayer:GetAttribute("AtLab") or LocalPlayer:GetAttribute("Chased") then
		UI.SetSlurpReady(active)
		return
	end
	local mySize = LocalPlayer:GetAttribute("SlimeSize") or 3
	local best = Cfg.Reach + 0.5 -- a little client leeway; the server re-checks
	for model in heavies do
		local by = model:GetAttribute("SlurpedBy")
		if model.Parent and not model:GetAttribute("AbsorbedBy")
			and (by == nil or by == LocalPlayer.UserId)
			and model:GetAttribute("World") == LocalPlayer:GetAttribute("World")
			and (model:GetAttribute("Size") or math.huge) < mySize * EconomyConfig.Absorb.SizeRatio
		then
			local dist = edgeDistance(center, d, model)
			if dist <= best then
				candidate, best = model, dist
			end
		end
	end
	UI.SetSlurpReady(candidate ~= nil or active)
end

local function onSlurpInput(down: boolean)
	if down then
		if holding then
			return
		end
		holding = true
		if candidate and not active then
			target = candidate
			request:FireServer("Start", candidate)
		end
	elseif holding then
		holding = false
		if target then
			request:FireServer("Stop")
		end
	end
end

-- ─── Server said: slurp started / ended ──────────────────────────────────────

local function onSlurpChanged()
	local slurpEnd = LocalPlayer:GetAttribute("SlurpEnd")
	if slurpEnd and not active then
		active = true
		fx.Parent = Camera
		Effects.PlaySound("Slurp", nil, 1)
	elseif not slurpEnd and active then
		active = false
		fx.Parent = nil
		UI.SetSlurpProgress(0)
		local t = target
		target = nil
		-- broke early? (on success the Treasure gets absorbed: TreasureController does the GULP)
		task.delay(0.2, function()
			if t and t.Parent and not t:GetAttribute("AbsorbedBy") then
				Effects.PlaySound("Pop", nil, 0.7)
				Effects.Sparkle(t:GetPivot().Position, 2, 6, PURPLE)
			end
		end)
	end
end

-- ─── Every frame ─────────────────────────────────────────────────────────────

local bulkParts, bulkCFrames = {}, {}

local function slurperOf(model: Model): Player?
	local by = model:GetAttribute("SlurpedBy")
	return by and Players:GetPlayerByUserId(by)
end

local function step()
	table.clear(bulkParts)
	table.clear(bulkCFrames)
	local now = os.clock()

	-- every Treasure being slurped wobbles and leans toward its slurper
	for model, h in heavies do
		local slurper = slurperOf(model)
		if slurper and not model:GetAttribute("AbsorbedBy") then
			if not h.Wobbling then
				-- remember the resting pose right as the wobble starts
				for i, p in h.Parts do
					h.Base[i] = p.CFrame
				end
			end
			local char = slurper.Character
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			local pivot = model:GetPivot()
			local toward = if root then Vector3.new(root.Position.X - pivot.X, 0, root.Position.Z - pivot.Z) else Vector3.zero
			local lean = if toward.Magnitude > 0.1 then toward.Unit * 0.25 else Vector3.zero
			local shake = Vector3.new(math.sin(now * 37), 0, math.cos(now * 31)) * 0.08
			local stretch = 1 + math.abs(math.sin(now * 9)) * 0.06
			for i, p in h.Parts do
				local base = h.Base[i]
				local off = pivot:ToObjectSpace(base)
				local cf = pivot * CFrame.new(off.Position.X, off.Position.Y * stretch, off.Position.Z) * off.Rotation
				table.insert(bulkParts, p)
				table.insert(bulkCFrames, cf + lean * off.Position.Y + shake)
			end
			h.Wobbling = true
		elseif h.Wobbling then
			h.Wobbling = false
			for i, p in h.Parts do
				table.insert(bulkParts, p)
				table.insert(bulkCFrames, h.Base[i])
			end
		end
	end
	if #bulkParts > 0 then
		workspace:BulkMoveTo(bulkParts, bulkCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end

	-- my own slurp: bead circle, % bubble, beam, sounds
	if not active then
		return
	end
	local slurpStart = LocalPlayer:GetAttribute("SlurpStart")
	local slurpEnd = LocalPlayer:GetAttribute("SlurpEnd")
	local center, d = slimeInfo()
	if not slurpStart or not slurpEnd or not center then
		return
	end
	local p = math.clamp((workspace:GetServerTimeNow() - slurpStart) / math.max(slurpEnd - slurpStart, 0.01), 0, 1)
	UI.SetSlurpProgress(p)

	local ground = center - Vector3.new(0, d / 2, 0)
	local radius = d * 0.85 + 1.5
	local beadSize = math.clamp(d * 0.12, 0.6, 3)
	local lit = math.floor(p * BEADS + 0.0001)
	local spin = now * 0.8
	for i, bead in beads do
		local a = (i - 1) / BEADS * math.pi * 2 + spin
		local on = i <= lit
		local bounce = if i == lit then math.abs(math.sin(now * 12)) * beadSize * 0.6 else 0
		bead.Color = if on then PURPLE else BEAD_OFF
		bead.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
		bead.Transparency = if on then 0 else 0.35
		bead.Size = Vector3.one * (if on then beadSize * 1.15 else beadSize)
		bead.CFrame = CFrame.new(ground + Vector3.new(math.cos(a) * radius, beadSize * 0.6 + bounce, math.sin(a) * radius))
	end

	local character = LocalPlayer.Character
	bubble.Adornee = character and character:FindFirstChild("HumanoidRootPart")
	bubble.StudsOffsetWorldSpace = Vector3.new(0, d * 0.7 + 2, 0)
	bubbleText.Text = string.format("👅 %d%%", math.floor(p * 100))

	-- slurpy beam from the Treasure into the slime, wiggling
	local t = target
	if t and t.Parent then
		local from = t:GetPivot().Position + Vector3.new(0, (t:GetAttribute("PhysicalSize") or 2) * 0.4, 0)
		beamFrom.WorldPosition = from
		beamTo.WorldPosition = center
		beam.Width0 = math.clamp(d * 0.35, 0.6, 4) * (1 + math.sin(now * 14) * 0.25)
		beam.Width1 = beam.Width0 * 0.6
		beam.CurveSize0 = math.sin(now * 6) * 1.5
		beam.Enabled = true
		if now - lastSparkle > 0.12 then
			lastSparkle = now
			Effects.Sparkle(from:Lerp(center, math.random()), 1.5, 2, PURPLE)
		end
	else
		beam.Enabled = false
	end
	if now - lastSlurpSound > 0.6 then
		lastSlurpSound = now
		Effects.PlaySound("Slurp", center, 0.6)
		if character then
			SlimeVisual.Pulse(character, -1.5)
		end
	end
end

-- ─── Setup ───────────────────────────────────────────────────────────────────

local function trackHeavy(model: Instance)
	if not model:IsA("Model") or not model:GetAttribute("Heavy") or heavies[model] then
		return
	end
	local parts = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "Hitbox" then
			table.insert(parts, d)
		end
	end
	heavies[model] = { Parts = parts, Base = {}, Wobbling = false }
	model.AncestryChanged:Connect(function()
		if not model:IsDescendantOf(workspace) then
			heavies[model] = nil
		end
	end)
end

local function build()
	fx = make("Folder", { Name = "SlurpFX" })
	for i = 1, BEADS do
		beads[i] = make("Part", {
			Name = "Bead" .. i,
			Shape = Enum.PartType.Ball,
			Anchored = true,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
			Parent = fx,
		})
	end
	local holder = make("Part", {
		Name = "BeamHolder",
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		Transparency = 1,
		Size = Vector3.one * 0.1,
		Parent = fx,
	})
	beamFrom = make("Attachment", { Parent = holder })
	beamTo = make("Attachment", { Parent = holder })
	beam = make("Beam", {
		Attachment0 = beamFrom,
		Attachment1 = beamTo,
		Color = ColorSequence.new(Color3.fromRGB(230, 170, 255), PURPLE),
		LightEmission = 0.8,
		FaceCamera = true,
		Segments = 12,
		Transparency = NumberSequence.new(0.25),
		Enabled = false,
		Parent = holder,
	})
	bubble = make("BillboardGui", {
		Name = "SlurpBubble",
		Size = UDim2.fromOffset(120, 44),
		LightInfluence = 0,
		Parent = fx,
	})
	bubbleText = make("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		Font = FONT,
		TextScaled = true,
		TextColor3 = INK,
		Parent = bubble,
	}, {
		make("UICorner", { CornerRadius = UDim.new(1, 0) }),
		make("UIStroke", { Color = PURPLE, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
		make("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4) }),
	})
end

function HeavySlurpController.Init(controllers)
	Effects = controllers.EffectsController
	UI = controllers.UIController
	SlimeVisual = controllers.SlimeVisualController
end

function HeavySlurpController.Start()
	request = Remotes.Get("SlurpRequest")
	build()

	task.spawn(function()
		local worlds = workspace:WaitForChild("Worlds")
		worlds.DescendantAdded:Connect(function(d)
			if d:IsA("Model") then
				task.defer(trackHeavy, d)
			end
		end)
		for _, d in worlds:GetDescendants() do
			trackHeavy(d)
		end
	end)

	UI.SlurpInput:Connect(onSlurpInput)
	LocalPlayer:GetAttributeChangedSignal("SlurpEnd"):Connect(onSlurpChanged)
	onSlurpChanged()

	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= SCAN_EVERY then
			acc = 0
			scan()
		end
	end)
	RunService.RenderStepped:Connect(step)
end

return HeavySlurpController
