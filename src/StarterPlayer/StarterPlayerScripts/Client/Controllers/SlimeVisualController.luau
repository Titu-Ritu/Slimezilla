--[[
	SlimeVisualController (client) — draws every player's slime.

	The server only moves an invisible box. Here, each client builds a glossy
	jelly body with a cute face on top of it and animates it every frame:
	  • squash on landing, stretch on jumps, wobbly "breathing" when idle
	  • lean + stretch forward while rolling, bounce bob as it moves
	  • springy growth when the size changes (overshoots, then settles)
	  • blinking eyes (sometimes a double-blink), squinting on hard landings
	  • caught by a Guardian: stuck on the nozzle, wiggle, then flung into the sky
	  • spawn protection: a shimmering bubble around the slime
	All parts are client-only, anchored and non-colliding, and moved in one
	BulkMoveTo call per frame (cheap on mobile).

	Public API (used by later steps):
	  SlimeVisualController.Pulse(character, amount)   squash/stretch kick (+ = stretch)
	  SlimeVisualController.Gulp(character)            big open-mouth moment
	  SlimeVisualController.GetBodyCFrame(character)   CFrame, Vector3 size
	  SlimeVisualController.BeginAbsorb(player, model) start the slurp (prediction / server event)
	  SlimeVisualController.IsAbsorbing(model)         true while a world object is mid-slurp

	Carried objects: the Player attribute "CarriedVisual" (set by the server)
	lists what floats inside each slime. Objects seen being absorbed fly in as
	clones; anything else (late joiners, respawns) is rebuilt from its seed.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Spring = require(Shared.Spring)
local ObjectFactory = require(Shared.ObjectFactory)
local Remotes = require(Shared.Remotes)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local GuardianConfig = require(Shared.Config.GuardianConfig)
local Palette = require(Shared.Palette)

local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

local SlimeVisualController = {}

local Effects -- EffectsController, set in Init
local CameraController

local visualsFolder: Folder
local slimes = {} -- [character] = state

local INK = Palette.Neutral.Ink
local WHITE = Palette.Neutral.White
local NEON = Enum.Material.Neon

-- ─── Carried objects floating inside slimes ─────────────────────────────────
local AbsorbCfg = EconomyConfig.Absorb
local CatchCfg = GuardianConfig.Catch
local FLY_TIME = 0.32 -- seconds for an object to arc into the slime
local CONFIRM_TIMEOUT = 1.5 -- a predicted absorb the server never confirmed pops back out
local BUILD_GRACE = 0.35 -- wait this long for a flying clone before building an item from its seed
local ITEM_LOD_DISTANCE = 160 -- other players' inside-items hide beyond this (mobile perf)

local worldScale = {}
for _, w in EconomyConfig.Worlds do
	worldScale[w.Id] = w.Scale
end

local absorbing: { [Model]: any } = setmetatable({}, { __mode = "k" }) :: any -- world model -> its flying item
local itemRng = Random.new()

local function randomUnit(): Vector3
	local v = Vector3.new(itemRng:NextNumber(-1, 1), itemRng:NextNumber(-1, 1), itemRng:NextNumber(-1, 1))
	return if v.Magnitude > 0.01 then v.Unit else Vector3.yAxis
end

-- Locally hide/show a world object (the server still owns and later deletes it)
local function setWorldModelHidden(model: Model, hidden: boolean)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = if hidden then 1 else 0
			if hidden then
				d.CanCollide = false
			end
		elseif d:IsA("SurfaceGui") then
			d.Enabled = not hidden
		end
	end
end

-- Turn a model into a floating item: drop the hitbox, remember each part's offset
local function makeItem(model: Model)
	local hitbox = model:FindFirstChild("Hitbox")
	if hitbox then
		hitbox:Destroy()
	end
	model.PrimaryPart = nil
	local centerCF, size = model:GetBoundingBox()
	local parts, offsets = {}, {}
	local color, biggest = WHITE, -1
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
			d.LocalTransparencyModifier = 0
			table.insert(parts, d)
			table.insert(offsets, centerCF:ToObjectSpace(d.CFrame))
			local volume = d.Size.X * d.Size.Y * d.Size.Z
			if volume > biggest then
				biggest, color = volume, d.Color
			end
		elseif d:IsA("SurfaceGui") then
			d.Enabled = true
		end
	end
	return {
		Model = model,
		Parts = parts,
		Offsets = offsets,
		Radius = size.Magnitude / 2, -- bounding sphere: stays inside the jelly while tumbling
		Extent = math.max(size.X, size.Y, size.Z), -- largest side (for the GULP check)
		Color = color,
		Slot = randomUnit() * itemRng:NextNumber() ^ (1 / 3), -- even spread through the ball
		SpinAxis = randomUnit(),
		SpinSpeed = itemRng:NextNumber(0.5, 1.3) * (if itemRng:NextNumber() < 0.5 then -1 else 1),
		Phase = itemRng:NextNumber(0, 10),
		Born = os.clock(),
		CF = centerCF,
	} :: any
end

local function removeItem(st, item, restoreSource: boolean)
	local i = table.find(st.Items, item)
	if i then
		table.remove(st.Items, i)
	end
	if item.Uid then
		st.ItemsByUid[item.Uid] = nil
	end
	local src = item.Source
	if src then
		absorbing[src] = nil
		if restoreSource and src.Parent and not src:GetAttribute("AbsorbedBy") then
			setWorldModelHidden(src, false)
		end
	end
	item.Model:Destroy()
end

local function parseCarried(text: string?)
	local wanted = {}
	for chunk in string.gmatch(text or "", "[^;]+") do
		local uid, id, seed = string.match(chunk, "^(%d+):([%w_]+):(%d+)$")
		if uid then
			wanted[tonumber(uid) :: number] = { Id = id, Seed = tonumber(seed) }
		end
	end
	return wanted
end

-- Keep the floating items matching the server's list
local function syncItems(st, now: number)
	for i = #st.Items, 1, -1 do
		local item = st.Items[i]
		if item.Uid then
			if not st.Wanted[item.Uid] and now - item.AssignedAt > 1 then
				removeItem(st, item, false)
			end
		elseif now - item.Born > CONFIRM_TIMEOUT then
			removeItem(st, item, true) -- the server said no: put it back in the world
		end
	end
	for uid in st.FirstSeen do
		if not st.Wanted[uid] then
			st.FirstSeen[uid] = nil
		end
	end
	for uid, e in st.Wanted do
		if not st.ItemsByUid[uid] then
			local first = st.FirstSeen[uid]
			if not first then
				st.FirstSeen[uid] = now
			elseif now - first > BUILD_GRACE then
				st.FirstSeen[uid] = nil
				-- nobody saw this one get absorbed (late join, respawn): rebuild it from its seed
				local scale = worldScale[st.Player:GetAttribute("World") or ""] or 1
				local ok, model = pcall(ObjectFactory.Create, e.Id, scale, Random.new(e.Seed))
				if ok then
					local item = makeItem(model)
					item.Uid = uid
					item.AssignedAt = now
					model.Parent = st.Model
					table.insert(st.Items, item)
					st.ItemsByUid[uid] = item
				end
			end
		end
	end
end

-- Face layout. Dir: direction from the body centre (front = -Z). Size: fraction
-- of the diameter (Z = depth along the surface normal). Inset: push along normal.
local FEATURES = {
	{ Name = "EyeL", Kind = "Eye", Dir = Vector3.new(-0.3, 0.24, -1), Size = Vector3.new(0.13, 0.2, 0.08), Inset = -0.018, Color = INK },
	{ Name = "EyeR", Kind = "Eye", Dir = Vector3.new(0.3, 0.24, -1), Size = Vector3.new(0.13, 0.2, 0.08), Inset = -0.018, Color = INK },
	{ Name = "CheekL", Kind = "Cheek", Dir = Vector3.new(-0.5, 0.02, -0.86), Size = Vector3.new(0.15, 0.085, 0.035), Inset = -0.006, Color = Color3.fromRGB(255, 130, 170), Transparency = 0.3 },
	{ Name = "CheekR", Kind = "Cheek", Dir = Vector3.new(0.5, 0.02, -0.86), Size = Vector3.new(0.15, 0.085, 0.035), Inset = -0.006, Color = Color3.fromRGB(255, 130, 170), Transparency = 0.3 },
	{ Name = "Mouth", Kind = "Mouth", Dir = Vector3.new(0, 0.05, -1), Size = Vector3.new(0.1, 0.055, 0.05), Inset = -0.014, Color = Color3.fromRGB(110, 30, 60) },
	{ Name = "Shine", Kind = "Shine", Dir = Vector3.new(-0.42, 0.64, -0.52), Size = Vector3.new(0.22, 0.12, 0.03), Inset = 0.004, Color = WHITE, Material = NEON, Transparency = 0.4 },
	{ Name = "Shine2", Kind = "Shine", Dir = Vector3.new(-0.16, 0.78, -0.4), Size = Vector3.new(0.065, 0.065, 0.02), Inset = 0.004, Color = WHITE, Material = NEON, Transparency = 0.3 },
}
for _, f in FEATURES do
	f.UnitDir = f.Dir.Unit
end

local function makePart(name: string, color: Color3, transparency: number?, material: Enum.Material?, ellipsoid: boolean?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = Vector3.one
	p.Color = color
	p.Transparency = transparency or 0
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if ellipsoid ~= false then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
	end
	return p
end

local function lerpAngle(a: number, b: number, t: number): number
	local diff = (b - a + math.pi) % (2 * math.pi) - math.pi
	return a + diff * t
end

-- ─── Skins + trails (Step 10 cosmetics: player attributes SlimeSkin / SlimeTrail) ──
local SPARKLE_TEX = "rbxasset://textures/particles/sparkles_main.dds"
local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end
local SKINS = {
	Gold = { Color = rgb(255, 185, 30), Reflectance = 0.15, Core = rgb(255, 230, 120), CoreNeon = true, Fx = { Color = rgb(255, 235, 140), Rate = 6 } },
	Glitter = { Reflectance = 0.18, Fx = { Color = WHITE, Rate = 16 } },
	Lava = { Pulse = { rgb(255, 60, 20), rgb(255, 170, 40) }, Core = rgb(255, 220, 90), CoreNeon = true, Fx = { Color = rgb(255, 140, 40), Rate = 10, Rise = true } },
	Galaxy = { Color = rgb(35, 20, 85), Core = rgb(170, 70, 255), CoreNeon = true, Fx = { Color = WHITE, Rate = 24 } },
	Rainbow = { Rainbow = true, Fx = { Color = WHITE, Rate = 6 } },
}
local TRAILS = {
	Sparkle = { ColorSequence.new(rgb(255, 250, 200), rgb(255, 220, 120)), 0.6 },
	Hearts = { ColorSequence.new(rgb(255, 150, 200), rgb(255, 90, 160)), 0.5 },
	Fire = { ColorSequence.new(rgb(255, 230, 80), rgb(255, 60, 20)), 1 },
	RainbowTrail = {
		ColorSequence.new({
			ColorSequenceKeypoint.new(0, rgb(255, 90, 90)),
			ColorSequenceKeypoint.new(0.25, rgb(255, 220, 80)),
			ColorSequenceKeypoint.new(0.5, rgb(100, 230, 120)),
			ColorSequenceKeypoint.new(0.75, rgb(90, 170, 255)),
			ColorSequenceKeypoint.new(1, rgb(200, 110, 255)),
		}),
		0.8,
	},
}

local function applyColor(st)
	local color: Color3 = st.Player:GetAttribute("SlimeColor") or Color3.fromRGB(102, 224, 120)
	local skin = SKINS[st.Player:GetAttribute("SlimeSkin") or ""]
	st.Skin = skin
	if skin and skin.Color then
		color = skin.Color
	end
	st.Body.Color = color
	st.Body.Reflectance = if skin and skin.Reflectance then skin.Reflectance else 0.12
	st.Core.Color = if skin and skin.Core then skin.Core else Palette.Lighten(color, 0.35)
	st.Core.Material = if skin and skin.CoreNeon then NEON else Enum.Material.SmoothPlastic
	st.Highlight.OutlineColor = Palette.Darken(color, 0.5)
	st.Color = color
	-- sparkles / embers / stars on the jelly
	if st.SkinFx then
		st.SkinFx:Destroy()
		st.SkinFx = nil
	end
	if skin and skin.Fx then
		local e = Instance.new("ParticleEmitter")
		e.Name = "SkinFx"
		e.Texture = SPARKLE_TEX
		e.Color = ColorSequence.new(skin.Fx.Color)
		e.LightEmission = 1
		e.Rate = skin.Fx.Rate * (Effects and Effects.FxScale or 1) -- fewer in ⚙️ Low Effects
		e.Lifetime = NumberRange.new(0.6, 1.2)
		e.Speed = NumberRange.new(0, 0)
		e.Acceleration = if skin.Fx.Rise then Vector3.new(0, 4, 0) else Vector3.zero
		e.Rotation = NumberRange.new(0, 360)
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.1), NumberSequenceKeypoint.new(1, 1) })
		e.Parent = st.Body
		st.SkinFx = e
		st.FxD = -1
	end
end

local function applyTrail(st)
	if st.Trail then
		st.Trail:Destroy()
		st.TrailA:Destroy()
		st.TrailB:Destroy()
		st.Trail = nil
	end
	local def = TRAILS[st.Player:GetAttribute("SlimeTrail") or ""]
	if not def then
		return
	end
	local a = Instance.new("Attachment")
	a.Parent = st.Body
	local b = Instance.new("Attachment")
	b.Parent = st.Body
	local t = Instance.new("Trail")
	t.Attachment0 = a
	t.Attachment1 = b
	t.Color = def[1]
	t.LightEmission = def[2]
	t.Lifetime = 0.55
	t.MinLength = 0.05
	t.FaceCamera = true
	t.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) })
	t.Parent = st.Body
	st.Trail, st.TrailA, st.TrailB, st.TrailD = t, a, b, -1
end

-- ⭐ VIP name tag (other players see it over your slime)
local function refreshTag(st)
	if not st.NameTag then
		return
	end
	local label = st.NameTag:FindFirstChildOfClass("TextLabel")
	local vip = st.Player:GetAttribute("Pass_VIP") == true
	label.Text = (if vip then "⭐ " else "") .. st.Player.DisplayName
	label.TextColor3 = if vip then Color3.fromRGB(255, 215, 80) else WHITE
end

local function makeNameTag(st)
	local gui = Instance.new("BillboardGui")
	gui.Name = "NameTag"
	gui.Size = UDim2.fromOffset(220, 44)
	gui.MaxDistance = 140
	gui.LightInfluence = 0
	gui.Adornee = st.Body
	gui.Parent = st.Body

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.FredokaOne
	label.Text = st.Player.DisplayName
	label.TextScaled = true
	label.TextColor3 = WHITE
	label.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2.5
	stroke.Color = INK
	stroke.Parent = label
	return gui
end

local function destroyVisual(character: Model)
	local st = slimes[character]
	if st then
		slimes[character] = nil
		for _, c in st.Connections do
			c:Disconnect()
		end
		st.Model:Destroy()
	end
end

local function createVisual(player: Player, character: Model)
	local root = character:WaitForChild("HumanoidRootPart", 15) :: BasePart?
	local humanoid = character:WaitForChild("Humanoid", 15) :: Humanoid?
	if not root or not humanoid or not character.Parent then
		return
	end
	destroyVisual(character)

	local model = Instance.new("Model")
	model.Name = player.Name .. "_Slime"

	local body = makePart("Body", WHITE, 0.28)
	body.Reflectance = 0.12
	body.CastShadow = true
	body.Parent = model

	-- lighter inner "core" gives the jelly a sense of depth
	local core = makePart("Core", WHITE, 0.8)
	core.Parent = model

	local features = {}
	for _, f in FEATURES do
		local p = makePart(f.Name, f.Color, f.Transparency, f.Material)
		p.Parent = model
		features[f.Name] = p
	end
	local glints = {
		EyeL = makePart("GlintL", WHITE, 0, NEON),
		EyeR = makePart("GlintR", WHITE, 0, NEON),
	}
	glints.EyeL.Parent = model
	glints.EyeR.Parent = model

	-- cartoon outline around the body silhouette (not the face parts)
	local highlight = Instance.new("Highlight")
	highlight.FillTransparency = 1
	highlight.OutlineTransparency = 0.15
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Adornee = body
	highlight.Parent = model

	local startSize = character:GetAttribute("PhysicalSize") or root.Size.X / 0.9
	local st = {
		Player = player,
		Character = character,
		Root = root,
		Humanoid = humanoid,
		IsLocal = player == LocalPlayer,
		Model = model,
		Body = body,
		Core = core,
		Features = features,
		Glints = glints,
		Highlight = highlight,
		SizeSpring = Spring.new(startSize * 0.2, 9, 0.45), -- starts tiny: "pops" in on spawn
		Squash = Spring.new(0, 16, 0.32),
		Stretch = 0,
		Lean = 0,
		Yaw = 0,
		PrevVy = 0,
		Phase = math.random() * 10,
		NextBlink = os.clock() + 1 + math.random() * 2,
		BlinkStart = -10,
		MouthBoost = 0,
		LastTagD = -1,
		Connections = {},
		Items = {}, -- floating carried objects
		ItemsByUid = {},
		Wanted = parseCarried(player:GetAttribute("CarriedVisual")),
		FirstSeen = {},
		HideAlpha = 0, -- 0 = normal, 1 = fully "hidden" see-through look
	}
	st.SizeSpring.Target = startSize
	applyColor(st)
	applyTrail(st)
	if not st.IsLocal then
		st.NameTag = makeNameTag(st)
		refreshTag(st)
	end
	for _, attr in { "SlimeSkin" } do
		table.insert(st.Connections, player:GetAttributeChangedSignal(attr):Connect(function()
			applyColor(st)
		end))
	end
	table.insert(st.Connections, player:GetAttributeChangedSignal("SlimeTrail"):Connect(function()
		applyTrail(st)
	end))
	table.insert(st.Connections, player:GetAttributeChangedSignal("Pass_VIP"):Connect(function()
		refreshTag(st)
	end))

	table.insert(st.Connections, player:GetAttributeChangedSignal("CarriedVisual"):Connect(function()
		st.Wanted = parseCarried(player:GetAttribute("CarriedVisual"))
	end))
	table.insert(st.Connections, player:GetAttributeChangedSignal("SlimeColor"):Connect(function()
		applyColor(st)
	end))
	table.insert(st.Connections, character.AncestryChanged:Connect(function()
		if not character:IsDescendantOf(game) then
			destroyVisual(character)
		end
	end))

	slimes[character] = st
	model.Parent = visualsFolder
end

-- ─── Per-frame animation ─────────────────────────────────────────────────────

local bulkParts: { BasePart } = {}
local bulkCFrames: { CFrame } = {}

local function push(part: BasePart, cf: CFrame)
	table.insert(bulkParts, part)
	table.insert(bulkCFrames, cf)
end

local function updateSlime(st, dt: number, now: number)
	local root = st.Root
	if not root.Parent then
		-- streamed out or respawning: hide until the root is back
		local newRoot = st.Character:FindFirstChild("HumanoidRootPart")
		if not newRoot then
			st.Model.Parent = nil
			return
		end
		st.Root = newRoot
		root = newRoot
	end
	if st.Model.Parent ~= visualsFolder then
		st.Model.Parent = visualsFolder
	end

	-- size: springs toward the server's size, overshooting a little = juicy growth
	local targetD = st.Character:GetAttribute("PhysicalSize") or root.Size.X / 0.9
	st.SizeSpring.Target = targetD
	local d = math.max(0.1, st.SizeSpring:Update(dt))

	local rootCF = root.CFrame
	local vel = root.AssemblyLinearVelocity
	local vy = vel.Y
	local flatSpeed = Vector3.new(vel.X, 0, vel.Z).Magnitude
	local walk = math.max(st.Humanoid.WalkSpeed, 1)
	local speed01 = math.clamp(flatSpeed / walk, 0, 1.2)
	-- on your Lab's Roller: run in place, facing down the belt
	local runYaw: number? = nil
	if st.Player:GetAttribute("Training") == "Roller" then
		speed01 = 1.2
		local plots = workspace:FindFirstChild("LabPlaza") and workspace.LabPlaza:FindFirstChild("Plots")
		local plot = plots and plots:FindFirstChild("Plot" .. tostring(st.Player:GetAttribute("Plot")))
		local roller = plot and plot:FindFirstChild("Roller")
		local origin: CFrame? = roller and roller:GetAttribute("Origin")
		if origin then
			local dir = -origin.LookVector
			runYaw = math.atan2(-dir.X, -dir.Z)
		end
	end

	-- Land / jump detection from vertical speed works for everyone's slime,
	-- including other players whose Humanoid state we can't see reliably.
	local prev = st.PrevVy
	if prev < -10 and vy > -2 then
		st.Squash:Impulse(-math.clamp(-prev / 14, 1.5, 7))
		SlimeVisualController._onLand(st, -prev, d, rootCF)
	elseif prev < 4 and vy > 12 then
		st.Squash:Impulse(3.5)
		if st.IsLocal then
			Effects.PlaySound("Jump", rootCF.Position)
		end
	end
	st.PrevVy = vy

	local airborne = math.abs(vy) > 3
	if airborne then
		st.Squash.Target = math.clamp(vy / 90, -0.12, 0.22) -- stretch rising, slight squash falling
	else
		st.Squash.Target = math.sin(now * 2.6 + st.Phase) * 0.025 -- idle breathing
	end
	local q = st.Squash:Update(dt)
	local bob = if airborne then 0 elseif runYaw then math.sin(now * 20 + st.Phase) * 0.07 else math.sin(now * 13 + st.Phase) * 0.04 * speed01

	local sy = math.clamp(1 + q + bob, 0.5, 1.7)
	local sxz = 1 / math.sqrt(sy) -- keep volume roughly constant

	-- Drain Home: squeeze down into the Goo Pipe (DrainController draws the pipe)
	local drainSink = 0
	local drainEnd = st.Player:GetAttribute("DrainEnd")
	if drainEnd then
		local drainStart = st.Player:GetAttribute("DrainStart") or drainEnd - 1
		local rise = GuardianConfig.Drain.PipeRise
		local t = workspace:GetServerTimeNow() - drainStart
		local p = math.clamp((t - rise) / math.max(drainEnd - drainStart - rise, 0.01), 0, 1)
		local wiggle = math.sin(now * 16) * 0.05 * p
		sy *= 1 + p * 0.3 + wiggle -- stretched tall as it squeezes in...
		sxz *= 1 - p * 0.32 - wiggle * 0.5 -- ...and thinner
		drainSink = p * p * d * 1.25 -- slow at first, then glug-glug-gone
	end
	-- Caught by a Guardian: stuck on the vacuum nozzle, wiggle wiggle... YEET!
	local grabOffset: Vector3?, grabSpin = nil, 0
	local grabStart = st.Player:GetAttribute("GrabStart")
	local grabFrom = st.Player:GetAttribute("GrabFrom")
	if grabStart and grabFrom then
		local t = workspace:GetServerTimeNow() - grabStart
		local groundPos = Vector3.new(rootCF.X, rootCF.Y - root.Size.Y / 2 - st.Humanoid.HipHeight, rootCF.Z)
		local toNozzle = grabFrom - (groundPos + Vector3.new(0, d / 2, 0))
		if t < CatchCfg.GrabTime then
			grabOffset = toNozzle * math.clamp(t / 0.15, 0, 1)
			local wig = math.sin(t * 38) * 0.22
			sy *= 1 + wig
			sxz *= 1 - wig * 0.5
			if not st.GrabStage then
				st.GrabStage = 1
				Effects.PlaySound("Squish", grabFrom, if st.IsLocal then 1 else 0.5)
			end
		else
			local u = math.clamp((t - CatchCfg.GrabTime) / CatchCfg.FlingTime, 0, 1)
			grabOffset = toNozzle + Vector3.new(0, u * u * 110 + u * 25, 0)
			grabSpin = u * 16
			sy *= 1 + 0.6 * (1 - u) -- stretched like a rubber band, then tumbling away
			sxz *= 1 - 0.25 * (1 - u)
			if st.GrabStage ~= 2 then
				st.GrabStage = 2
				Effects.PlaySound("Whoosh", grabFrom, if st.IsLocal then 1 else 0.5)
				if st.IsLocal then
					Effects.PopText(grabFrom + Vector3.new(0, d + 3, 0), "WHEEEE!", Color3.fromRGB(255, 200, 90), 1.3)
				end
			end
		end
	else
		st.GrabStage = nil
	end

	local ease = 1 - math.exp(-8 * dt)
	st.Stretch += (0.1 * speed01 - st.Stretch) * ease
	st.Lean += (-0.14 * speed01 - st.Lean) * ease
	local bodySize = Vector3.new(d * sxz * (1 - st.Stretch * 0.5), d * sy, d * sxz * (1 + st.Stretch))

	local look = rootCF.LookVector
	if runYaw then
		st.Yaw = lerpAngle(st.Yaw, runYaw, 1 - math.exp(-10 * dt))
	elseif look.X * look.X + look.Z * look.Z > 0.01 then
		st.Yaw = lerpAngle(st.Yaw, math.atan2(-look.X, -look.Z), 1 - math.exp(-14 * dt))
	end

	-- Bottom of the slime = the virtual floor under the hovering root box
	local groundY = rootCF.Y - root.Size.Y / 2 - st.Humanoid.HipHeight - drainSink
	local base = CFrame.new(rootCF.X, groundY, rootCF.Z) * CFrame.Angles(0, st.Yaw, 0) * CFrame.Angles(st.Lean, 0, 0)
	if grabOffset then
		-- tumble around the body's middle while flying off
		local mid = Vector3.new(0, bodySize.Y / 2, 0)
		base = CFrame.new(base.Position + grabOffset + mid) * base.Rotation * CFrame.Angles(grabSpin, grabSpin * 0.6, 0) * CFrame.new(-mid)
	end
	local bodyCF = base * CFrame.new(0, bodySize.Y / 2, 0)
	st.BodyCFrame, st.BodySize = bodyCF, bodySize

	-- Fade the face out when the camera is behind the slime (it would show through the jelly)
	local toCam = Camera.CFrame.Position - bodyCF.Position
	local facing = if toCam.Magnitude > 0.01 then toCam.Unit:Dot(bodyCF.LookVector) else 1
	local faceHidden = 1 - math.clamp((facing + 0.15) / 0.35, 0, 1)

	-- tucked into a hiding spot: turn see-through
	st.HideAlpha += ((if st.Player:GetAttribute("Hidden") then 1 else 0) - st.HideAlpha) * math.min(1, dt * 6)
	st.Body.Transparency = 0.28 + 0.4 * st.HideAlpha

	st.Body.Size = bodySize
	push(st.Body, bodyCF)

	-- spawn protection: a shimmering bubble (blinks just before it pops)
	local protectLeft = (st.Player:GetAttribute("ProtectedUntil") or 0) - workspace:GetServerTimeNow()
	if protectLeft > 0 and not grabStart and not st.Player:GetAttribute("AtLab") then
		if not st.Shield then
			st.Shield = makePart("Shield", Color3.fromRGB(140, 220, 255), 0.5, Enum.Material.ForceField)
			st.Shield.Parent = st.Model
		end
		st.Shield.Size = bodySize * 1.3 + Vector3.one * 0.6
		st.Shield.Transparency = if protectLeft < 1.2 and math.floor(now * 10) % 2 == 0 then 1 else 0.35
		push(st.Shield, bodyCF)
	elseif st.Shield then
		st.Shield:Destroy()
		st.Shield = nil
		if protectLeft <= 0 and not grabStart and not st.Player:GetAttribute("AtLab") then
			Effects.PlaySound("Pop", bodyCF.Position, if st.IsLocal then 0.8 else 0.3)
		end
	end
	st.Core.Size = bodySize * 0.7
	push(st.Core, bodyCF * CFrame.new(0, bodySize.Y * 0.06, 0))

	-- blink + squint
	if now >= st.NextBlink then
		st.BlinkStart = now
		st.NextBlink = now + (if math.random() < 0.18 then 0.3 else 2 + math.random() * 3)
	end
	local bt = (now - st.BlinkStart) / 0.13
	local open = if bt >= 0 and bt < 1 then 1 - math.sin(bt * math.pi) * 0.9 else 1
	if q < 0 then
		open *= math.clamp(1 + q * 1.4, 0.3, 1)
	end
	st.MouthBoost *= math.exp(-5 * dt)
	local mouthOpen = 1 + math.clamp(vy / 25, 0, 1) * 1.3 + st.MouthBoost

	-- place each face feature on the ellipsoid surface, facing outward
	local r = bodySize / 2
	for _, f in FEATURES do
		local u = f.UnitDir
		local p = Vector3.new(u.X * r.X, u.Y * r.Y, u.Z * r.Z)
		local n = Vector3.new(p.X / (r.X * r.X), p.Y / (r.Y * r.Y), p.Z / (r.Z * r.Z)).Unit
		local pos = p + n * (f.Inset * d)
		local cf = bodyCF * CFrame.lookAt(pos, pos + n) -- -Z of the part points out of the slime

		local size = f.Size * d
		if f.Kind == "Eye" then
			size = Vector3.new(size.X, size.Y * open, size.Z)
			local glint = st.Glints[f.Name]
			glint.Size = Vector3.one * d * 0.05
			glint.Transparency = if open < 0.45 then 1 else 0
			glint.LocalTransparencyModifier = faceHidden
			push(glint, cf * CFrame.new(0.025 * d, 0.045 * d * open, -0.03 * d))
		elseif f.Kind == "Mouth" then
			size = Vector3.new(size.X * (1 + (mouthOpen - 1) * 0.4), size.Y * mouthOpen, size.Z)
		end
		local part = st.Features[f.Name]
		part.Size = size
		if f.Kind ~= "Shine" then
			part.LocalTransparencyModifier = faceHidden
		end
		push(part, cf)
	end

	-- carried objects float and tumble inside the jelly
	syncItems(st, now)
	local showItems = st.IsLocal or (rootCF.Position - Camera.CFrame.Position).Magnitude < ITEM_LOD_DISTANCE
	local inner = math.min(bodySize.X, bodySize.Y, bodySize.Z) / 2
	for _, item in st.Items do
		local parent = if showItems or item.FlyStart then st.Model else nil
		if item.Model.Parent ~= parent then
			item.Model.Parent = parent
		end
		if parent then
			local maxR = math.max(0, inner - item.Radius * 0.9) * 0.85
			local bobY = math.sin(now * 1.4 + item.Phase) * 0.12
			local localPos = (item.Slot + Vector3.new(0, bobY, 0)) * maxR
			local target = bodyCF * CFrame.new(localPos) * CFrame.fromAxisAngle(item.SpinAxis, now * item.SpinSpeed + item.Phase)
			local cf = target
			if item.FlyStart then
				local a = math.clamp((now - item.FlyStart) / FLY_TIME, 0, 1)
				local e = a * a * (3 - 2 * a) -- smoothstep
				local arc = math.sin(a * math.pi) * (d * 0.35 + 1)
				cf = CFrame.new(item.FlyFrom.Position:Lerp(target.Position, e) + Vector3.new(0, arc, 0))
					* item.FlyFrom.Rotation:Lerp(target.Rotation, e)
				if a >= 1 then
					item.FlyStart = nil
					SlimeVisualController._onSwallow(st, item, d, bodyCF)
				end
			end
			for i, part in item.Parts do
				push(part, cf * item.Offsets[i])
			end
		end
	end

	-- skins that change over time + keep skin sparkles / the trail sized to the slime
	local skin = st.Skin
	if skin then
		if skin.Rainbow then
			local c = Color3.fromHSV((now * 0.15) % 1, 0.55, 1)
			st.Body.Color = c
			st.Core.Color = Color3.fromHSV((now * 0.15 + 0.3) % 1, 0.4, 1)
		elseif skin.Pulse then
			st.Body.Color = skin.Pulse[1]:Lerp(skin.Pulse[2], (math.sin(now * 2.5 + st.Phase) + 1) / 2)
		end
	end
	if st.SkinFx then
		st.SkinFx.Enabled = st.HideAlpha < 0.5
		if math.abs(d - (st.FxD or -1)) > 0.2 then
			st.FxD = d
			st.SkinFx.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, d * 0.04), NumberSequenceKeypoint.new(0.4, d * 0.09), NumberSequenceKeypoint.new(1, 0) })
		end
	end
	if st.Trail and math.abs(d - st.TrailD) > 0.1 then
		st.TrailD = d
		st.TrailA.Position = Vector3.new(-d * 0.28, -d * 0.25, d * 0.1)
		st.TrailB.Position = Vector3.new(d * 0.28, -d * 0.25, d * 0.1)
		st.Trail.WidthScale = NumberSequence.new(1, 0.2)
	end

	if st.NameTag and math.abs(d - st.LastTagD) > 0.05 then
		st.LastTagD = d
		st.NameTag.StudsOffsetWorldSpace = Vector3.new(0, d * 0.6 + 1.5, 0)
	end
end

function SlimeVisualController._onLand(st, fallSpeed: number, d: number, rootCF: CFrame)
	local ground = Vector3.new(rootCF.X, rootCF.Y - st.Root.Size.Y / 2 - st.Humanoid.HipHeight, rootCF.Z)
	Effects.Landing(ground, d, st.Color, fallSpeed, st.IsLocal)
	if st.IsLocal and d >= 12 and fallSpeed > 30 then
		CameraController.Shake(math.clamp(d * 0.08, 0.5, 4), 0.35) -- giants shake the world
	end
end

-- An absorbed object just landed inside: squish, sound, and a GULP for big ones
function SlimeVisualController._onSwallow(st, item, d: number, bodyCF: CFrame)
	local ratio = item.Extent / d
	st.Squash:Impulse(-math.clamp(1.5 + ratio * 8, 1.5, 6))
	st.MouthBoost = math.max(st.MouthBoost, 0.8)
	Effects.AbsorbBurst(bodyCF.Position, item.Color, d, ratio, st.IsLocal)
	if ratio >= AbsorbCfg.GulpRatio then
		st.MouthBoost = 2.5
		if st.IsLocal then
			CameraController.Punch(10)
			CameraController.Shake(math.clamp(d * 0.06, 0.3, 3), 0.3)
			Effects.PopText(bodyCF.Position + Vector3.new(0, d * 0.7, 0), "GULP!", Color3.fromRGB(255, 225, 90), 1.2)
		end
	end
end

local function stateFor(player: Player)
	local character = player.Character
	return character and slimes[character]
end

function SlimeVisualController.IsAbsorbing(model: Model): boolean
	return absorbing[model] ~= nil
end

-- Start the slurp: hide the world object locally and fly a copy into the slime
function SlimeVisualController.BeginAbsorb(player: Player, model: Model)
	local existing = absorbing[model]
	local st = stateFor(player)
	if existing or not st or not model.Parent then
		return existing
	end
	local clone = model:Clone()
	setWorldModelHidden(model, true)
	local item = makeItem(clone)
	item.Source = model
	item.Owner = st
	item.FlyFrom = item.CF
	item.FlyStart = os.clock()
	clone.Parent = st.Model
	table.insert(st.Items, item)
	absorbing[model] = item
	return item
end

-- The server confirmed an absorb (ours, predicted, or another player's)
local function onAbsorbed(player: Player, uid: number, model: Model?)
	local st = stateFor(player)
	if not st then
		if model then
			setWorldModelHidden(model, true)
		end
		return
	end
	if st.ItemsByUid[uid] then
		return
	end
	local item = model and absorbing[model]
	if item and item.Owner ~= st then
		-- our prediction lost a race to another slime: hand it to the real eater
		removeItem(item.Owner, item, false)
		item = nil
	end
	if not item and model and model.Parent then
		item = SlimeVisualController.BeginAbsorb(player, model)
	end
	if item then
		item.Uid = uid
		item.AssignedAt = os.clock()
		st.ItemsByUid[uid] = item
		st.FirstSeen[uid] = nil
	end
end

-- ─── Public API ──────────────────────────────────────────────────────────────

function SlimeVisualController.Pulse(character: Model, amount: number)
	local st = slimes[character]
	if st then
		st.Squash:Impulse(amount)
	end
end

function SlimeVisualController.Gulp(character: Model)
	local st = slimes[character]
	if st then
		st.MouthBoost = 2.5
		st.Squash:Impulse(-4)
	end
end

-- Spit: a big stretch + open mouth
function SlimeVisualController.Spit(character: Model)
	local st = slimes[character]
	if st then
		st.Squash:Impulse(3.5)
		st.MouthBoost = math.max(st.MouthBoost, 1.8)
	end
end

-- Detach a floating item (being spat out) so LabController can fly it to a pad.
-- Returns { Model, Parts, Offsets, CF, Radius, Color } or nil if it isn't shown.
function SlimeVisualController.TakeItem(player: Player, uid: number)
	local st = stateFor(player)
	local item = st and st.ItemsByUid[uid]
	if not item then
		return nil
	end
	local i = table.find(st.Items, item)
	if i then
		table.remove(st.Items, i)
	end
	st.ItemsByUid[uid] = nil
	item.CF = item.Parts[1].CFrame * item.Offsets[1]:Inverse()
	item.Model.Parent = visualsFolder
	return item
end

function SlimeVisualController.GetBodyCFrame(character: Model): (CFrame?, Vector3?)
	local st = slimes[character]
	if st then
		return st.BodyCFrame, st.BodySize
	end
	return nil, nil
end

function SlimeVisualController.Init(controllers)
	Effects = controllers.EffectsController
	CameraController = controllers.CameraController
	visualsFolder = Instance.new("Folder")
	visualsFolder.Name = "SlimeVisuals"
	visualsFolder.Parent = workspace
end

function SlimeVisualController.Start()
	local function watch(player: Player)
		player.CharacterAdded:Connect(function(character)
			createVisual(player, character)
		end)
		if player.Character then
			task.spawn(createVisual, player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(watch)
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	Remotes.Get("Absorbed").OnClientEvent:Connect(onAbsorbed)

	RunService.RenderStepped:Connect(function(dt)
		local now = os.clock()
		table.clear(bulkParts)
		table.clear(bulkCFrames)
		local camPos = Camera.CFrame.Position
		for _, st in slimes do
			-- skip slimes far off-screen distance (they'd be specks anyway)
			local root = st.Root
			if root.Parent and (root.Position - camPos).Magnitude > 600 then
				st.Model.Parent = nil
			else
				updateSlime(st, dt, now)
			end
		end
		if #bulkParts > 0 then
			workspace:BulkMoveTo(bulkParts, bulkCFrames, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end)
end

return SlimeVisualController
