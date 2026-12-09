--[[
	EffectsController (client) — pooled sounds, particles and slime droplets.
	Nothing here is ever created per-use and thrown away: sounds, emitters and
	droplet parts are reused, which keeps mobile frame rates steady.

	API:
	  PlaySound(name, position?, volumeMul?)   3D if position given, else 2D
	  Landing(groundPos, size, color, fallSpeed, isLocal)
	  Splat(pos, color, size, count)           jelly droplets that fly and puddle
	  Dust(pos, size, count)                   soft puff ring
	  Sparkle(pos, size, count, color?)        twinkly burst (spawns, rares)
	  AbsorbBurst(pos, color, slimeSize, ratio, isLocal)  squish / slurp / GULP
	  PopText(pos, text, color, size?)         bouncy floating words
	  Coins(pos, count, size?)                 spinning gold coins that pop up
]]

local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SoundConfig = require(Shared.Config.SoundConfig)

local EffectsController = {}

local rng = Random.new()
local fxFolder: Folder

-- ─── Sound groups (Step 11: the ⚙️ settings switch these on and off) ─────────
local groups: { [string]: SoundGroup } = {}
function EffectsController.Group(name: string): SoundGroup
	if not groups[name] then
		local g = SoundService:FindFirstChild(name)
		if not (g and g:IsA("SoundGroup")) then
			g = Instance.new("SoundGroup")
			g.Name = name
			g.Volume = 1
			g.Parent = SoundService
		end
		groups[name] = g :: SoundGroup
	end
	return groups[name]
end

-- Low Effects mode: fewer particles everywhere (SettingsController sets this)
EffectsController.FxScale = 1
local function scaled(count: number): number
	return math.max(1, math.floor(count * EffectsController.FxScale + 0.5))
end

-- ─── Sounds ──────────────────────────────────────────────────────────────────
local MAX_VOICES = 6
local soundPools: { [string]: { any } } = {}

local function getVoice(name: string, positional: boolean, cfg)
	local key = name .. (if positional then "_3D" else "_2D")
	local pool = soundPools[key]
	if not pool then
		pool = {}
		soundPools[key] = pool
	end
	for _, v in pool do
		if not v.Sound.IsPlaying then
			return v
		end
	end
	if #pool >= MAX_VOICES then
		return pool[rng:NextInteger(1, #pool)] -- steal a voice rather than pile up sounds
	end
	local voice = {}
	local sound = Instance.new("Sound")
	sound.SoundId = cfg.Id
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance = 25
	sound.RollOffMaxDistance = 350
	sound.SoundGroup = EffectsController.Group("SFX")
	if positional then
		local att = Instance.new("Attachment")
		att.Name = key
		att.Parent = workspace.Terrain
		sound.Parent = att
		voice.Attachment = att
	else
		sound.Parent = SoundService
	end
	voice.Sound = sound
	table.insert(pool, voice)
	return voice
end

function EffectsController.PlaySound(name: string, position: Vector3?, volumeMul: number?)
	local cfg = SoundConfig[name]
	if not cfg or cfg.Id == "" then
		return
	end
	local voice = getVoice(name, position ~= nil, cfg)
	if voice.Attachment and position then
		voice.Attachment.WorldPosition = position
	end
	voice.Sound.Volume = cfg.Volume * (volumeMul or 1)
	voice.Sound.PlaybackSpeed = rng:NextNumber(cfg.Pitch[1], cfg.Pitch[2])
	voice.Sound.TimePosition = 0
	voice.Sound:Play()
end

-- ─── Particle emitters (one of each, moved to where they're needed) ──────────
local dustEmitter: ParticleEmitter
local dustAttachment: Attachment
local sparkleEmitter: ParticleEmitter
local sparkleAttachment: Attachment

local function seq(...)
	local points = {}
	local args = { ... }
	for i = 1, #args, 2 do
		table.insert(points, NumberSequenceKeypoint.new(args[i], args[i + 1]))
	end
	return NumberSequence.new(points)
end

local function makeEmitters()
	dustAttachment = Instance.new("Attachment")
	dustAttachment.Name = "DustFX"
	dustAttachment.Parent = workspace.Terrain
	dustEmitter = Instance.new("ParticleEmitter")
	dustEmitter.Enabled = false
	dustEmitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
	dustEmitter.Color = ColorSequence.new(Color3.fromRGB(255, 246, 236))
	dustEmitter.Lifetime = NumberRange.new(0.45, 0.75)
	dustEmitter.SpreadAngle = Vector2.new(88, 88)
	dustEmitter.Drag = 5
	dustEmitter.Rotation = NumberRange.new(0, 360)
	dustEmitter.RotSpeed = NumberRange.new(-60, 60)
	dustEmitter.Transparency = seq(0, 0.35, 1, 1)
	dustEmitter.LightEmission = 0.1
	dustEmitter.Parent = dustAttachment

	sparkleAttachment = Instance.new("Attachment")
	sparkleAttachment.Name = "SparkleFX"
	sparkleAttachment.Parent = workspace.Terrain
	sparkleEmitter = Instance.new("ParticleEmitter")
	sparkleEmitter.Enabled = false
	sparkleEmitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparkleEmitter.Lifetime = NumberRange.new(0.4, 0.8)
	sparkleEmitter.SpreadAngle = Vector2.new(180, 180)
	sparkleEmitter.Drag = 4
	sparkleEmitter.Rotation = NumberRange.new(0, 360)
	sparkleEmitter.Transparency = seq(0, 0, 0.7, 0.2, 1, 1)
	sparkleEmitter.LightEmission = 1
	sparkleEmitter.Parent = sparkleAttachment
end

function EffectsController.Dust(pos: Vector3, size: number, count: number)
	dustAttachment.WorldPosition = pos + Vector3.new(0, size * 0.1, 0)
	dustEmitter.Size = seq(0, size * 0.25, 1, size * 0.9)
	dustEmitter.Speed = NumberRange.new(size * 1.6, size * 3)
	dustEmitter.Acceleration = Vector3.new(0, size * 0.8, 0)
	dustEmitter:Emit(scaled(count))
end

function EffectsController.Sparkle(pos: Vector3, size: number, count: number, color: Color3?)
	sparkleAttachment.WorldPosition = pos
	sparkleEmitter.Color = ColorSequence.new(color or Color3.fromRGB(255, 244, 170))
	sparkleEmitter.Size = seq(0, size * 0.35, 1, 0)
	sparkleEmitter.Speed = NumberRange.new(size * 2, size * 4)
	sparkleEmitter:Emit(scaled(count))
end

-- ─── Jelly droplets (pooled parts, simple ballistic motion) ──────────────────
local MAX_DROPS = 60
local dropPool: { Part } = {}
local liveDrops = {}

local function takeDrop(): Part?
	local p = table.remove(dropPool)
	if p then
		return p
	end
	if #liveDrops >= MAX_DROPS then
		return nil
	end
	p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.Reflectance = 0.1
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

function EffectsController.Splat(pos: Vector3, color: Color3, size: number, count: number)
	for _ = 1, scaled(count) do
		local p = takeDrop()
		if not p then
			return
		end
		local r = size * rng:NextNumber(0.07, 0.13)
		p.Color = color
		p.Transparency = 0.2
		p.Size = Vector3.one * r
		p.Parent = fxFolder
		local angle = rng:NextNumber(0, math.pi * 2)
		local out = rng:NextNumber(1.5, 3) * math.sqrt(size) * 2
		table.insert(liveDrops, {
			Part = p,
			Pos = pos + Vector3.new(0, size * 0.15, 0),
			Vel = Vector3.new(math.cos(angle) * out, rng:NextNumber(2.5, 4.5) * math.sqrt(size) * 2, math.sin(angle) * out),
			GroundY = pos.Y,
			R = r,
			Age = 0,
			Life = rng:NextNumber(0.7, 1.1),
			Landed = false,
		})
	end
end

local function updateDrops(dt: number)
	local gravity = workspace.Gravity * 0.7
	for i = #liveDrops, 1, -1 do
		local d = liveDrops[i]
		d.Age += dt
		local t = d.Age / d.Life
		if t >= 1 then
			d.Part.Parent = nil
			table.insert(dropPool, d.Part)
			table.remove(liveDrops, i)
		else
			if not d.Landed then
				d.Vel -= Vector3.new(0, gravity * dt, 0)
				d.Pos += d.Vel * dt
				if d.Pos.Y <= d.GroundY then
					d.Pos = Vector3.new(d.Pos.X, d.GroundY, d.Pos.Z)
					d.Landed = true -- splat into a tiny puddle
				end
				d.Part.Size = Vector3.new(d.R, d.R * 1.25, d.R) -- teardrop stretch in flight
			else
				local shrink = 1 - math.max(0, (t - 0.5) / 0.5)
				d.Part.Size = Vector3.new(d.R * 1.8 * shrink, d.R * 0.3 * shrink, d.R * 1.8 * shrink)
			end
			d.Part.CFrame = CFrame.new(d.Pos)
		end
	end
end

-- ─── Gold coins (pooled spinning discs that pop up and fade) ─────────────────
local MAX_COINS = 80
local coinPool: { Part } = {}
local liveCoins = {}

local function takeCoin(): Part?
	local p = table.remove(coinPool)
	if p then
		return p
	end
	if #liveCoins >= MAX_COINS then
		return nil
	end
	p = Instance.new("Part")
	p.Shape = Enum.PartType.Cylinder
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Color = Color3.fromRGB(255, 204, 48)
	p.Material = Enum.Material.SmoothPlastic
	p.Reflectance = 0.3
	return p
end

function EffectsController.Coins(pos: Vector3, count: number, size: number?)
	local s = size or 1
	for _ = 1, scaled(count) do
		local p = takeCoin()
		if not p then
			return
		end
		p.Size = Vector3.new(0.18, 1, 1) * s
		p.Parent = fxFolder
		table.insert(liveCoins, {
			Part = p,
			Pos = pos,
			Vel = Vector3.new(rng:NextNumber(-3, 3), rng:NextNumber(10, 15), rng:NextNumber(-3, 3)) * math.sqrt(s),
			Age = 0,
			Life = rng:NextNumber(0.8, 1.1),
			Spin = rng:NextNumber(8, 14),
			Size = s,
		})
	end
end

local function updateCoins(dt: number)
	local gravity = workspace.Gravity * 0.3
	for i = #liveCoins, 1, -1 do
		local c = liveCoins[i]
		c.Age += dt
		local t = c.Age / c.Life
		if t >= 1 then
			c.Part.Parent = nil
			table.insert(coinPool, c.Part)
			table.remove(liveCoins, i)
		else
			c.Vel -= Vector3.new(0, gravity * dt, 0)
			c.Pos += c.Vel * dt
			local shrink = if t > 0.7 then 1 - (t - 0.7) / 0.3 else 1
			c.Part.Size = Vector3.new(0.18, 1, 1) * c.Size * shrink
			c.Part.CFrame = CFrame.new(c.Pos) * CFrame.Angles(0, c.Age * c.Spin, 0)
		end
	end
end

-- ─── Composite moments ───────────────────────────────────────────────────────
function EffectsController.Landing(groundPos: Vector3, size: number, color: Color3, fallSpeed: number, isLocal: boolean)
	local vol = if isLocal then 1 else 0.5
	EffectsController.PlaySound("Land", groundPos, vol * math.clamp(fallSpeed / 40, 0.4, 1.2))
	if fallSpeed > 18 then
		EffectsController.Dust(groundPos, size, math.floor(math.clamp(fallSpeed / 6, 4, 14)))
	end
	if fallSpeed > 32 then
		EffectsController.Splat(groundPos, color, size, math.floor(math.clamp(fallSpeed / 10, 3, 8)))
		EffectsController.PlaySound("Splat", groundPos, vol)
	end
end

-- Something just landed inside a slime. ratio = object size / slime size.
function EffectsController.AbsorbBurst(pos: Vector3, color: Color3, slimeSize: number, ratio: number, isLocal: boolean)
	local vol = if isLocal then 1 else 0.45
	if ratio >= 0.45 then
		EffectsController.PlaySound("Gulp", pos, vol)
		EffectsController.PlaySound("Splat", pos, vol * 0.7)
		EffectsController.Splat(pos - Vector3.new(0, slimeSize * 0.45, 0), color, slimeSize, 7)
		EffectsController.Sparkle(pos, slimeSize * 0.6, 14, color)
	elseif ratio >= 0.25 then
		EffectsController.PlaySound("Slurp", pos, vol)
		EffectsController.Sparkle(pos, slimeSize * 0.45, 8, color)
	else
		EffectsController.PlaySound("Squish", pos, vol * 0.8)
		EffectsController.Sparkle(pos, slimeSize * 0.35, 5, color)
	end
end

-- ─── Floating pop text ("GULP!", "+5", ...) — pooled billboards ─────────────
local textPool = {}

local function makeText()
	local att = Instance.new("Attachment")
	att.Name = "PopTextFX"
	att.Parent = workspace.Terrain
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(300, 100)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.Adornee = att
	gui.Enabled = false
	gui.Parent = att
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 4
	stroke.Color = Color3.fromRGB(40, 30, 60)
	stroke.Parent = label
	local scale = Instance.new("UIScale")
	scale.Parent = label
	return { Att = att, Gui = gui, Label = label, Stroke = stroke, Scale = scale }
end

function EffectsController.PopText(pos: Vector3, text: string, color: Color3, size: number?)
	local t = table.remove(textPool) or makeText()
	local s = size or 1
	t.Att.WorldPosition = pos
	t.Gui.Size = UDim2.fromOffset(300 * s, 100 * s)
	t.Gui.StudsOffsetWorldSpace = Vector3.zero
	t.Label.Text = text
	t.Label.TextColor3 = color
	t.Label.TextTransparency = 0
	t.Stroke.Transparency = 0
	t.Scale.Scale = 0.2
	t.Label.Rotation = rng:NextNumber(-8, 8)
	t.Gui.Enabled = true

	TweenService:Create(t.Scale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	TweenService:Create(t.Gui, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { StudsOffsetWorldSpace = Vector3.new(0, 4 * s, 0) }):Play()
	local fade = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.75)
	TweenService:Create(t.Label, fade, { TextTransparency = 1 }):Play()
	TweenService:Create(t.Stroke, fade, { Transparency = 1 }):Play()
	task.delay(1.15, function()
		t.Gui.Enabled = false
		table.insert(textPool, t)
	end)
end

function EffectsController.Init()
	fxFolder = Instance.new("Folder")
	fxFolder.Name = "ClientFX"
	fxFolder.Parent = workspace
	makeEmitters()
	EffectsController.Group("SFX")
	EffectsController.Group("Music")
end

function EffectsController.Start()
	RunService.RenderStepped:Connect(function(dt)
		if #liveDrops > 0 then
			updateDrops(dt)
		end
		if #liveCoins > 0 then
			updateCoins(dt)
		end
	end)
end

return EffectsController
