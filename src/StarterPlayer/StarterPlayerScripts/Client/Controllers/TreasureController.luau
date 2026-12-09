--[[
	TreasureController (client) — makes Treasures look special.

	Any object model with a "Rarity" attribute (Rare and up), in a world, on
	the floor after a spill, or on a Lab pad, gets:
	  • a Highlight outline (pooled: only the nearest few, Roblox caps them)
	  • sparkles, a shimmering aura bubble and a pulsing floor ring
	  • a floating rarity label ("💎 RARE")
	  • Legendary / Mythic: a light pillar you can see from across the room
	  • Mythic: everything cycles through the rainbow
	Absorbing one plays an extra-satisfying burst with its name and value.

	All parts here are client-only, anchored and non-colliding.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TreasureConfig = require(Shared.Config.TreasureConfig)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local Remotes = require(Shared.Remotes)
local Format = require(Shared.Format)

local FxCfg = TreasureConfig.Effects
local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

local FONT = Enum.Font.FredokaOne
local INK = Color3.fromRGB(40, 30, 60)
local SPARKLE_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"
local HIGHLIGHT_REFRESH = 0.4

local TreasureController = {}

local Effects
local SlimeVisual
local RunawayVisual
local CameraController
local UI
local fxFolder: Folder
local treasures = {} -- [model] = fx state
local highlights: { Highlight } = {}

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

local function fxPart(name: string, shape: Enum.PartType, color: Color3, material: Enum.Material, transparency: number): Part
	return make("Part", {
		Name = name,
		Shape = shape,
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Material = material,
		Color = color,
		Transparency = transparency,
	})
end

-- ─── Decorating one Treasure ─────────────────────────────────────────────────

local function cleanup(model: Model)
	local t = treasures[model]
	if not t then
		return
	end
	treasures[model] = nil
	t.Folder:Destroy()
	t.Label:Destroy()
end

local function decorate(model: Model)
	local rarity = model:GetAttribute("Rarity")
	if treasures[model] or not TreasureConfig.IsTreasure(rarity) or not model:IsDescendantOf(workspace) then
		return
	end
	local r = TreasureConfig.Get(rarity)
	local v = r.Visual
	local hitbox = model.PrimaryPart or model:FindFirstChild("Hitbox") :: BasePart?
	if not hitbox then
		return
	end
	local size = hitbox.Size
	local ext = math.max(size.X, size.Y, size.Z)
	local center = hitbox.Position
	local floor = center - Vector3.new(0, size.Y / 2, 0)

	local folder = make("Folder", { Name = model.Name .. "_" .. rarity })

	-- shimmering aura bubble around the object
	local auraSize = size * v.AuraScale + Vector3.one * 0.6
	local aura = fxPart("Aura", Enum.PartType.Ball, r.Color, Enum.Material.ForceField, 0)
	local auraMesh = make("SpecialMesh", { MeshType = Enum.MeshType.Sphere, Parent = aura })
	aura.Size = auraSize
	aura.CFrame = CFrame.new(center)
	aura.Parent = folder

	-- glowing floor ring
	local ringD = ext * v.RingScale + 1
	local ring = fxPart("Ring", Enum.PartType.Cylinder, r.Color, Enum.Material.Neon, 0.45)
	ring.Size = Vector3.new(0.12, ringD, ringD)
	ring.CFrame = CFrame.new(floor + Vector3.new(0, 0.08, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	ring.Parent = folder

	-- sparkles drifting up out of it
	local att = make("Attachment", { Parent = aura })
	local emitter = make("ParticleEmitter", {
		Texture = SPARKLE_TEXTURE,
		Color = ColorSequence.new(r.Color),
		LightEmission = 1,
		Rate = v.Sparkles * (Effects and Effects.FxScale or 1), -- fewer in ⚙️ Low Effects
		Lifetime = NumberRange.new(0.8, 1.4),
		Speed = NumberRange.new(ext * 0.3, ext * 0.8),
		SpreadAngle = Vector2.new(180, 180),
		Acceleration = Vector3.new(0, ext * 0.6, 0),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-90, 90),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.3, math.clamp(ext * 0.22, 0.35, 3)),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Parent = att,
	})

	-- light pillar for the top rarities (you can spot it across the room)
	local beam
	if v.Pillar > 0 then
		local a0 = make("Attachment", { Parent = ring })
		local a1 = make("Attachment", { Parent = ring })
		a0.WorldPosition = floor
		a1.WorldPosition = floor + Vector3.new(0, v.Pillar, 0)
		beam = make("Beam", {
			Attachment0 = a0,
			Attachment1 = a1,
			Color = ColorSequence.new(r.Color),
			LightEmission = 1,
			FaceCamera = true,
			Segments = 1,
			Width0 = ext * 0.7 + 1,
			Width1 = 0.3,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.35),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Parent = ring,
		})
	end

	-- floating label (parented to the camera: PlayerGui is wiped on respawn)
	local label = make("BillboardGui", {
		Name = "TreasureLabel",
		Size = UDim2.fromOffset(if model:GetAttribute("Mega") then 230 else 150, 38),
		StudsOffsetWorldSpace = Vector3.new(0, size.Y / 2 + 1.4 + ext * 0.2, 0),
		LightInfluence = 0,
		MaxDistance = v.LabelRange,
		Adornee = aura, -- the aura follows runaways around
		Parent = Camera,
	})
	local pill = make("Frame", {
		BackgroundColor3 = INK,
		BackgroundTransparency = 0.15,
		Size = UDim2.fromScale(1, 1),
		Parent = label,
	}, { make("UICorner", { CornerRadius = UDim.new(1, 0) }) })
	local stroke = make("UIStroke", { Thickness = 2.5, Color = r.Color, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = pill })
	local text = make("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -14, 1, -6),
		Position = UDim2.fromOffset(7, 3),
		Font = FONT,
		TextScaled = true,
		TextColor3 = r.Color,
		Text = if model:GetAttribute("Mega") then "⭐ MEGA OF THE DAY" else (r.Emoji or "") .. " " .. string.upper(r.DisplayName),
		Parent = pill,
	})
	local labelScale = make("UIScale", { Scale = 0.3, Parent = pill })
	TweenService:Create(labelScale, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()

	folder.Parent = fxFolder
	treasures[model] = {
		Model = model,
		Rarity = rarity,
		Cfg = r,
		Folder = folder,
		Aura = aura,
		AuraMesh = auraMesh,
		AuraSize = auraSize,
		Ring = ring,
		Emitter = emitter,
		Beam = beam,
		Label = label,
		LabelStroke = stroke,
		LabelText = text,
		LabelOffset = label.StudsOffsetWorldSpace,
		Center = center,
		HalfY = size.Y / 2,
		Phase = math.random() * 10,
	}

	model.AncestryChanged:Connect(function()
		if not model:IsDescendantOf(workspace) then
			cleanup(model)
		end
	end)
end

local SPAWN_SETTLE = 0.7 -- new spawns drop in with a bounce (ObjectController); decorate once landed

local function watch(container: Instance)
	container.DescendantAdded:Connect(function(d)
		if d:IsA("Model") and d:GetAttribute("Rarity") then
			local spawnedAt = d:GetAttribute("SpawnedAt")
			local fresh = spawnedAt and not d:GetAttribute("Spilled") and workspace:GetServerTimeNow() - spawnedAt < 1.5
			task.delay(if fresh then SPAWN_SETTLE else 0, decorate, d)
		end
	end)
	for _, d in container:GetDescendants() do
		if d:IsA("Model") and d:GetAttribute("Rarity") then
			decorate(d)
		end
	end
end

-- ─── Per frame ───────────────────────────────────────────────────────────────

local function setColor(t, c: Color3)
	t.Aura.Color = c
	t.Ring.Color = c
	t.Emitter.Color = ColorSequence.new(c)
	if t.Beam then
		t.Beam.Color = ColorSequence.new(c)
	end
	t.LabelStroke.Color = c
	t.LabelText.TextColor3 = c
end

local function step()
	local now = os.clock()
	local camPos = Camera.CFrame.Position
	for model, t in treasures do
		local gone = model:GetAttribute("AbsorbedBy") or SlimeVisual.IsAbsorbing(model)
		if gone then
			cleanup(model) -- being slurped: the slime visual owns it now
			continue
		end
		-- runaways: the glow runs along with them
		local body, floor = RunawayVisual.GetDisplayCFrame(model)
		if body and floor then
			t.Center = body.Position + Vector3.new(0, t.HalfY, 0)
			t.Aura.CFrame = CFrame.new(t.Center)
			t.Ring.CFrame = CFrame.new(floor.Position + Vector3.new(0, 0.08, 0)) * CFrame.Angles(0, 0, math.pi / 2)
		end
		if (t.Center - camPos).Magnitude > FxCfg.VisualRange then
			continue
		end
		local pulse = math.sin(now * 3 + t.Phase)
		t.Aura.Size = t.AuraSize * (1 + pulse * 0.05)
		t.Ring.Transparency = 0.45 + pulse * 0.15
		t.Label.StudsOffsetWorldSpace = t.LabelOffset + Vector3.new(0, math.sin(now * 2 + t.Phase) * 0.25, 0)
		if t.Cfg.Rainbow then
			setColor(t, TreasureConfig.RainbowAt(now + t.Phase))
		end
	end
end

-- Only the nearest few Treasures get a Highlight (Roblox draws at most 31)
local function refreshHighlights()
	local camPos = Camera.CFrame.Position
	local list = {}
	for model, t in treasures do
		local d = (t.Center - camPos).Magnitude
		if d < FxCfg.VisualRange then
			table.insert(list, { T = t, D = d })
		end
	end
	table.sort(list, function(a, b)
		return a.D < b.D
	end)
	local now = os.clock()
	for i, h in highlights do
		local entry = list[i]
		if entry then
			local t = entry.T
			local c = if t.Cfg.Rainbow then TreasureConfig.RainbowAt(now + t.Phase) else t.Cfg.Color
			h.Adornee = t.Model
			h.OutlineColor = c
			h.FillColor = c
			h.FillTransparency = t.Cfg.Visual.FillTransparency
			h.DepthMode = if t.Cfg.Visual.SeeThroughWalls then Enum.HighlightDepthMode.AlwaysOnTop else Enum.HighlightDepthMode.Occluded
			h.Enabled = true
		else
			h.Enabled = false
			h.Adornee = nil
		end
	end
end

-- ─── Absorbing one: extra-satisfying ─────────────────────────────────────────

local function onAbsorbed(player: Player, _uid: number, model: Model?, objectId: string)
	local rarity = model and model:GetAttribute("Rarity")
	if not TreasureConfig.IsTreasure(rarity) then
		return
	end
	local r = TreasureConfig.Get(rarity)
	local pos = (model :: Model):GetPivot().Position
	local isLocal = player == LocalPlayer
	Effects.Sparkle(pos + Vector3.new(0, 1, 0), if isLocal then 6 else 3, if isLocal then 30 else 10, r.Color)
	if not isLocal then
		return
	end
	local def = EconomyConfig.Objects[objectId]
	local name = TreasureConfig.FullName(def and def.DisplayName or objectId, rarity)
	Effects.PopText(pos + Vector3.new(0, 4, 0), (r.Emoji or "") .. " " .. name .. "!", r.Color, 1.3)
	task.delay(0.3, function()
		Effects.PopText(pos + Vector3.new(0, 2, 0), "+" .. Format.Money((model :: Model):GetAttribute("Value") or 0) .. "/s", Color3.fromRGB(120, 255, 130), 1)
	end)
	Effects.PlaySound(if r.Order >= 3 then "Fanfare" else "Coin", nil, 0.8)
	CameraController.Punch(6 + r.Order * 2)
	if (model :: Model):GetAttribute("Heavy") then
		-- slurped a Heavy one: the biggest GULP
		Effects.PopText(pos + Vector3.new(0, 7, 0), "GULP!", Color3.fromRGB(255, 225, 90), 1.8)
		CameraController.Shake(1.4, 0.4)
		CameraController.Punch(18)
		Effects.PlaySound("Gulp", nil, 1)
		local character = LocalPlayer.Character
		if character then
			SlimeVisual.Gulp(character)
		end
		UI.Toast((r.Emoji or "") .. " " .. name .. "!  +" .. Format.Money((model :: Model):GetAttribute("Value") or 0) .. "/s", "good")
	end
	if (model :: Model):GetAttribute("Runaway") and (model :: Model):GetAttribute("RunState") ~= "Idle" then
		-- caught one on the run!
		Effects.PopText(pos + Vector3.new(0, 6.5, 0), "GOTCHA!", Color3.fromRGB(255, 225, 90), 1.5)
		Effects.PlaySound("Fanfare", nil, 0.7)
		CameraController.Shake(0.6, 0.25)
	end
end

-- ─── Lifecycle ───────────────────────────────────────────────────────────────

function TreasureController.Init(controllers)
	Effects = controllers.EffectsController
	SlimeVisual = controllers.SlimeVisualController
	RunawayVisual = controllers.RunawayVisualController
	CameraController = controllers.CameraController
	UI = controllers.UIController
end

function TreasureController.Start()
	fxFolder = make("Folder", { Name = "TreasureFX", Parent = Camera })
	for _ = 1, FxCfg.MaxHighlights do
		table.insert(highlights, make("Highlight", {
			Enabled = false,
			OutlineTransparency = 0,
			Parent = fxFolder,
		}))
	end

	Remotes.Get("Absorbed").OnClientEvent:Connect(onAbsorbed)
	RunService.RenderStepped:Connect(step)

	task.spawn(function()
		watch(workspace:WaitForChild("Worlds"))
	end)
	task.spawn(function()
		local plaza = workspace:WaitForChild("LabPlaza", 60)
		if plaza then
			watch(plaza)
		end
	end)

	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= HIGHLIGHT_REFRESH then
			acc = 0
			refreshHighlights()
		end
	end)
end

return TreasureController
