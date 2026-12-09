--[[
	ObjectController (client) — how world objects feel to YOUR slime.

	  • Edible objects stop colliding (locally), so you roll right into them;
	    too-big ones stay solid and show a little "🔒 Size 8.1" tag nearby.
	  • Predicted absorbing: the moment you touch something edible, the slurp
	    animation starts instantly. The server still decides (AbsorbManager);
	    if it disagrees, the object pops back out after a moment.
	  • Heavy worlds (EconomyConfig PickupTime): keep touching a toy and it
	    wobbles while a little 💪 meter fills; when it's full, GULP.
	  • New spawns drop in with a bouncy "plop" and a sparkle.
	  • Spilled / spat toys (SpillManager) arc out of the slime, bounce, glow
	    gold, hop now and then, blink before they vanish, and "poof" when they do.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EconomyConfig = require(Shared.Config.EconomyConfig)
local GuardianConfig = require(Shared.Config.GuardianConfig)
local Remotes = require(Shared.Remotes)

local Cfg = EconomyConfig.Absorb
local SpillCfg = GuardianConfig.Spill
local LocalPlayer = Players.LocalPlayer

local PREDICT_REACH = 1.0 -- a bit tighter than the server's Reach, so predictions are rarely wrong
local REFRESH_INTERVAL = 0.2
local LOCK_TAGS = 3

local ObjectController = {}

local Effects
local SlimeVisual

local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Include
local collisionState: { [BasePart]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local predictTokens = 0

-- ─── Helpers ─────────────────────────────────────────────────────────────────

local function objectsFolder(): Instance?
	local worlds = workspace:FindFirstChild("Worlds")
	local world = worlds and worlds:FindFirstChild(LocalPlayer:GetAttribute("World") or "")
	return world and world:FindFirstChild("Objects")
end

-- returns slime centre and physical diameter
local function slimeInfo(): (Vector3?, number)
	local character = LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 then
		return nil, 0
	end
	local d = character:GetAttribute("PhysicalSize") or 3
	local ground = root.Position.Y - root.Size.Y / 2 - humanoid.HipHeight
	return Vector3.new(root.Position.X, ground + d / 2, root.Position.Z), d
end

local function isEdible(model: Model, mySize: number): boolean
	local size = model:GetAttribute("Size")
	return size ~= nil and size < mySize * Cfg.SizeRatio
end

-- same rule as the server (AbsorbManager): no grabbing spilled toys mid-air,
-- and the slime that dropped them waits a moment
local function canPickUp(model: Model, now: number): boolean
	if now < (model:GetAttribute("NoPickupUntil") or 0) then
		return false
	end
	return not (model:GetAttribute("OwnerId") == LocalPlayer.UserId and now < (model:GetAttribute("OwnerUntil") or 0))
end

-- ─── "Too big" lock tags ─────────────────────────────────────────────────────

local lockTags = {}

local function makeLockTag()
	local gui = Instance.new("BillboardGui")
	gui.Name = "LockTag"
	gui.Size = UDim2.fromOffset(118, 36)
	gui.LightInfluence = 0
	gui.MaxDistance = 80
	gui.Enabled = false

	local pill = Instance.new("Frame")
	pill.Size = UDim2.fromScale(1, 1)
	pill.BackgroundColor3 = Color3.fromRGB(40, 30, 60)
	pill.BackgroundTransparency = 0.2
	pill.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = pill
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(255, 120, 150)
	stroke.Thickness = 2
	stroke.Parent = pill
	local scale = Instance.new("UIScale")
	scale.Parent = pill

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.new(1, -12, 1, -6)
	label.Position = UDim2.fromOffset(6, 3)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Parent = pill

	gui.Parent = workspace.CurrentCamera -- (PlayerGui is wiped on respawn; the camera isn't)
	return { Gui = gui, Label = label, Scale = scale, Target = nil :: Model? }
end

local function showLock(tag, model: Model)
	if tag.Target == model then
		return
	end
	tag.Target = model
	local hitbox = model.PrimaryPart
	if not hitbox then
		return
	end
	local need = (model:GetAttribute("Size") or 0) / Cfg.SizeRatio
	tag.Label.Text = string.format("🔒 Size %.1f", math.ceil(need * 10) / 10)
	tag.Gui.Adornee = hitbox
	tag.Gui.StudsOffsetWorldSpace = Vector3.new(0, hitbox.Size.Y / 2 + 1.4, 0)
	tag.Gui.Enabled = true
	tag.Scale.Scale = 0.3
	TweenService:Create(tag.Scale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

local function hideLock(tag)
	tag.Target = nil
	tag.Gui.Enabled = false
	tag.Gui.Adornee = nil
end

-- ─── Collision + lock tags (5x per second) ───────────────────────────────────

local function refreshNearby()
	local objects = objectsFolder()
	local center, d = slimeInfo()
	if not objects or not center then
		for _, tag in lockTags do
			hideLock(tag)
		end
		return
	end
	local mySize = LocalPlayer:GetAttribute("SlimeSize") or 3
	overlap.FilterDescendantsInstances = { objects }
	local hits = workspace:GetPartBoundsInRadius(center, d * 3 + 25, overlap)

	local blocked = {}
	for _, hitbox in hits do
		local model = hitbox.Parent
		if model and model:IsA("Model") and model.PrimaryPart == hitbox then
			local edible = isEdible(model, mySize)
			-- Heavy Treasures stay solid: you bump into them and hold to slurp
			local passThrough = edible and not model:GetAttribute("Heavy")
			if collisionState[hitbox] ~= passThrough then
				collisionState[hitbox] = passThrough
				hitbox.CanCollide = not passThrough -- local only: your slime passes through food
			end
			if not edible then
				local gap = (hitbox.Position - center).Magnitude - hitbox.Size.Magnitude / 2 - d / 2
				if gap < 6 + d then
					table.insert(blocked, { Model = model, Gap = gap })
				end
			end
		end
	end

	table.sort(blocked, function(a, b)
		return a.Gap < b.Gap
	end)
	for i, tag in lockTags do
		local b = blocked[i]
		if b then
			showLock(tag, b.Model)
		else
			hideLock(tag)
		end
	end
end

-- ─── Heavy pickups: wobble + lift meter ──────────────────────────────────────

local LIFT_METERS = 3
local lifting = {} -- [model] = { Since, Need, Base }
local liftMeters = {}

local function makeLiftMeter()
	local gui = Instance.new("BillboardGui")
	gui.Name = "LiftMeter"
	gui.Size = UDim2.fromOffset(74, 22)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.Enabled = false
	local back = Instance.new("Frame")
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = Color3.fromRGB(40, 30, 60)
	back.BackgroundTransparency = 0.25
	back.Parent = gui
	Instance.new("UICorner", back).CornerRadius = UDim.new(1, 0)
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.new(0, 0, 1, -6)
	fill.Position = UDim2.fromOffset(3, 3)
	fill.BackgroundColor3 = Color3.fromRGB(140, 240, 120)
	fill.Parent = back
	Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)
	local icon = Instance.new("TextLabel")
	icon.BackgroundTransparency = 1
	icon.Size = UDim2.fromOffset(22, 22)
	icon.Position = UDim2.new(0, -24, 0, 0)
	icon.Text = "💪"
	icon.TextScaled = true
	icon.Parent = gui
	gui.Parent = workspace.CurrentCamera
	return { Gui = gui, Fill = fill }
end

local function stopLifting(model: Model)
	local l = lifting[model]
	if l then
		lifting[model] = nil
		if model.Parent and not model:GetAttribute("AbsorbedBy") and not SlimeVisual.IsAbsorbing(model) then
			model:PivotTo(l.Base) -- settle back down
		end
	end
end

local function drawLifting()
	local now = os.clock()
	local i = 0
	for model, l in lifting do
		if not model.Parent then
			lifting[model] = nil
			continue
		end
		local p = math.clamp((now - l.Since) / l.Need, 0, 1)
		-- wobble harder as it comes loose
		local w = 0.04 + p * 0.12
		model:PivotTo(l.Base * CFrame.new(0, p * 0.15 * (model:GetAttribute("PhysicalSize") or 2), 0)
			* CFrame.Angles(math.sin(now * 30) * w, 0, math.cos(now * 26) * w))
		i += 1
		local meter = liftMeters[i]
		if meter then
			local hitbox = model.PrimaryPart
			meter.Gui.Adornee = hitbox
			meter.Gui.StudsOffsetWorldSpace = Vector3.new(0, (if hitbox then hitbox.Size.Y / 2 else 1) + 1.6, 0)
			meter.Gui.Enabled = true
			meter.Fill.Size = UDim2.new(p, -6 * p, 1, -6)
		end
	end
	for j = i + 1, #liftMeters do
		liftMeters[j].Gui.Enabled = false
	end
end

-- ─── Predicted absorbing (every frame) ───────────────────────────────────────

local function predict(dt: number)
	local rate = Cfg.BaseAbsorbsPerSecond * (LocalPlayer:GetAttribute("StickinessMult") or 1)
	predictTokens = math.min(rate, predictTokens + rate * dt)
	if predictTokens < 1 or (LocalPlayer:GetAttribute("CarriedCount") or 0) >= Cfg.MaxCarried or LocalPlayer:GetAttribute("Grabbed") then
		return
	end
	local objects = objectsFolder()
	local center, d = slimeInfo()
	if not objects or not center then
		return
	end
	local mySize = LocalPlayer:GetAttribute("SlimeSize") or 3
	local magnet = Cfg.BaseMagnetRange + (LocalPlayer:GetAttribute("MagnetRange") or 0)
	overlap.FilterDescendantsInstances = { objects }
	local hits = workspace:GetPartBoundsInRadius(center, d / 2 * PREDICT_REACH + magnet, overlap)
	local now = workspace:GetServerTimeNow()
	local clock = os.clock()
	local worldId = LocalPlayer:GetAttribute("World")
	local stickiness = LocalPlayer:GetAttribute("StickinessMult")
	local touching = {}
	for _, hitbox in hits do
		local model = hitbox.Parent
		if model and model:IsA("Model") and model.PrimaryPart == hitbox
			and not model:GetAttribute("AbsorbedBy")
			and not SlimeVisual.IsAbsorbing(model)
			and isEdible(model, mySize)
			and canPickUp(model, now)
			and not model:GetAttribute("Heavy") -- hold-to-slurp instead (HeavySlurpController)
		then
			local need = EconomyConfig.PickupTime(worldId, model:GetAttribute("Size") or 0, mySize, stickiness)
			local go = need <= 0
			if not go then
				touching[model] = true
				local l = lifting[model]
				if not l then
					lifting[model] = { Since = clock, Need = need, Base = model:GetPivot() }
				elseif clock - l.Since >= need + 0.05 then -- a hair later than the server, so it rarely pops back
					go = true
				end
			end
			if go then
				if lifting[model] then
					model:PivotTo(lifting[model].Base)
					lifting[model] = nil
				end
				SlimeVisual.BeginAbsorb(LocalPlayer, model)
				predictTokens -= 1
				if predictTokens < 1 then
					break
				end
			end
		end
	end
	for model in lifting do
		if not touching[model] then
			stopLifting(model)
		end
	end
end

-- ─── Spawn "plop" ────────────────────────────────────────────────────────────

local function bounceOut(t: number): number
	local n, d = 7.5625, 2.75
	if t < 1 / d then
		return n * t * t
	elseif t < 2 / d then
		t -= 1.5 / d
		return n * t * t + 0.75
	elseif t < 2.5 / d then
		t -= 2.25 / d
		return n * t * t + 0.9375
	end
	t -= 2.625 / d
	return n * t * t + 0.984375
end

local function playSpawn(model: Model)
	local spawnedAt = model:GetAttribute("SpawnedAt")
	-- only objects that spawned just now (not ones streaming in as you walk around)
	if not spawnedAt or workspace:GetServerTimeNow() - spawnedAt > 1.5 then
		return
	end
	local size = model:GetAttribute("PhysicalSize") or 2
	local target = model:GetPivot()
	local height = size * 1.5 + 2
	local start = os.clock()
	local duration = 0.6
	model:PivotTo(target + Vector3.new(0, height, 0))

	local conn
	conn = RunService.RenderStepped:Connect(function()
		if not model.Parent or model:GetAttribute("AbsorbedBy") then
			conn:Disconnect()
			return
		end
		local a = math.min((os.clock() - start) / duration, 1)
		model:PivotTo(target + Vector3.new(0, height * (1 - bounceOut(a)), 0))
		if a >= 1 then
			conn:Disconnect()
		end
	end)
	task.delay(duration * 0.36, function() -- first touch-down of the bounce
		if model.Parent then
			Effects.Sparkle(target.Position + Vector3.new(0, size * 0.3, 0), size, 6)
			Effects.PlaySound("Pop", target.Position, 0.6)
		end
	end)
end

-- ─── Spilled / spat toys ─────────────────────────────────────────────────────

local SPILL_LOD = 260 -- don't animate spilled toys farther than this from the camera
local GOLD = Color3.fromRGB(255, 196, 40)
local spilled = {} -- [model] = state
local spillFolder: Folder
local spillRng = Random.new()

local function setSpillHidden(s, hidden: boolean)
	if s.Hidden == hidden then
		return
	end
	s.Hidden = hidden
	for _, part in s.Parts do
		part.LocalTransparencyModifier = if hidden then 0.85 else 0
	end
end

local function dropGlow(s)
	if s.Glow then
		s.Glow:Destroy()
		s.Glow = nil
	end
end

local function registerSpilled(model: Model)
	if spilled[model] then
		return
	end
	local base = model:GetPivot()
	local size = model:GetAttribute("PhysicalSize") or 2
	local parts, offsets = {}, {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "Hitbox" then
			table.insert(parts, d)
			table.insert(offsets, base:ToObjectSpace(d.CFrame))
		end
	end

	-- a soft golden glow disc on the floor + a few twinkles: "pick me up!"
	local glow = Instance.new("Part")
	glow.Name = "SpillGlow"
	glow.Shape = Enum.PartType.Cylinder
	glow.Anchored = true
	glow.CanCollide = false
	glow.CanQuery = false
	glow.CanTouch = false
	glow.CastShadow = false
	glow.Material = Enum.Material.Neon
	glow.Color = GOLD
	glow.Transparency = 0.3
	glow.Size = Vector3.new(0.12, size * 1.5 + 0.8, size * 1.5 + 0.8)
	glow.CFrame = CFrame.new(base.Position + Vector3.new(0, 0.06, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	local twinkle = Instance.new("ParticleEmitter")
	twinkle.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	twinkle.Color = ColorSequence.new(GOLD)
	twinkle.LightEmission = 1
	twinkle.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, math.clamp(size * 0.25, 0.3, 2)), NumberSequenceKeypoint.new(1, 0) })
	twinkle.Lifetime = NumberRange.new(0.6, 1)
	twinkle.Rate = 2.5
	twinkle.Speed = NumberRange.new(size * 0.6, size * 1.2)
	twinkle.EmissionDirection = Enum.NormalId.Right -- the cylinder's axis points up
	twinkle.SpreadAngle = Vector2.new(25, 25)
	twinkle.Parent = glow
	glow.Parent = spillFolder

	local from = model:GetAttribute("SpillFrom")
	local startedAt = model:GetAttribute("SpawnedAt") or 0
	spilled[model] = {
		Model = model,
		Parts = parts,
		Offsets = offsets,
		Base = base,
		Size = size,
		From = if typeof(from) == "Vector3" then from else base.Position,
		Start = startedAt,
		Expires = model:GetAttribute("ExpiresAt") or math.huge,
		Phase = spillRng:NextNumber(0, 10),
		Spin = Vector3.new(spillRng:NextNumber(-1, 1), spillRng:NextNumber(-1, 1), spillRng:NextNumber(-1, 1)),
		Landed = workspace:GetServerTimeNow() - startedAt > SpillCfg.FlyTime,
		Glow = glow,
		Hidden = false,
	}

	model.AncestryChanged:Connect(function()
		if model:IsDescendantOf(workspace) then
			return
		end
		local s = spilled[model]
		spilled[model] = nil
		if not s then
			return
		end
		dropGlow(s)
		-- timed out (nobody ate it): a little poof
		if not model:GetAttribute("AbsorbedBy") and not SlimeVisual.IsAbsorbing(model)
			and (s.Base.Position - workspace.CurrentCamera.CFrame.Position).Magnitude < SPILL_LOD
		then
			Effects.Sparkle(s.Base.Position + Vector3.new(0, s.Size * 0.4, 0), s.Size, 8, GOLD)
			Effects.Dust(s.Base.Position, s.Size, 4)
		end
	end)
end

local spillParts, spillCFrames = {}, {}

local function stepSpilled()
	local now = os.clock()
	local serverNow = workspace:GetServerTimeNow()
	local camPos = workspace.CurrentCamera.CFrame.Position
	table.clear(spillParts)
	table.clear(spillCFrames)
	for model, s in spilled do
		if model:GetAttribute("AbsorbedBy") or SlimeVisual.IsAbsorbing(model) then
			dropGlow(s) -- being slurped: the slime visual owns it now
			continue
		end
		if (s.Base.Position - camPos).Magnitude > SPILL_LOD then
			continue
		end
		local t = serverNow - s.Start
		local cf
		if t < SpillCfg.FlyTime then
			-- arc out of the slime, tumbling
			local a = math.max(t, 0) / SpillCfg.FlyTime
			local dist = (s.Base.Position - s.From).Magnitude
			local pos = s.From:Lerp(s.Base.Position, a) + Vector3.new(0, math.sin(a * math.pi) * (3 + dist * 0.45), 0)
			cf = CFrame.new(pos) * s.Base.Rotation * CFrame.Angles(s.Spin.X * a * 7, s.Spin.Y * a * 7, s.Spin.Z * a * 7)
			if s.Glow then
				s.Glow.Transparency = 1
			end
		else
			if not s.Landed then
				s.Landed = true
				Effects.PlaySound("Pop", s.Base.Position, 0.35)
				Effects.Dust(s.Base.Position, s.Size, 3)
			end
			-- two quick bounces after landing, then a happy little hop every couple of seconds
			local since = t - SpillCfg.FlyTime
			local h = 0
			if since < 0.7 then
				h = math.abs(math.sin(since / 0.35 * math.pi)) * s.Size * 0.4 * (1 - since / 0.7)
			else
				local c = (now + s.Phase) % 2.4
				if c < 0.32 then
					h = math.sin(c / 0.32 * math.pi) * (s.Size * 0.2 + 0.2)
				end
			end
			cf = s.Base + Vector3.new(0, h, 0)
			if s.Glow then
				s.Glow.Transparency = 0.3 + math.sin(now * 4 + s.Phase) * 0.15
			end
		end
		-- blink during the last seconds (faster at the very end)
		local left = s.Expires - serverNow
		setSpillHidden(s, left < SpillCfg.BlinkTime and math.floor(now * (if left < 3 then 9 else 4)) % 2 == 0)
		for i, part in s.Parts do
			table.insert(spillParts, part)
			table.insert(spillCFrames, cf * s.Offsets[i])
		end
	end
	if #spillParts > 0 then
		workspace:BulkMoveTo(spillParts, spillCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- Someone's slime let toys out (caught, or spat outside the Lab)
local function onDropped(player: Player, count: number, kind: string, origin: Vector3)
	local character = player.Character
	if character then
		SlimeVisual.Spit(character)
	end
	local isLocal = player == LocalPlayer
	Effects.PlaySound("Spit", origin, if isLocal then 1 else 0.5)
	if kind == "Spit" and isLocal then
		Effects.PopText(origin + Vector3.new(0, 3, 0), "PTOO!", Color3.fromRGB(140, 240, 120), 0.9)
	elseif kind == "Spill" then
		Effects.Sparkle(origin, 4, 14, GOLD)
		if isLocal then
			Effects.PopText(origin + Vector3.new(0, 4, 0), "-" .. count .. " toys!", Color3.fromRGB(255, 120, 140), 1.1)
		end
	end
end

local function onObjectAdded(child: Instance)
	if not child:IsA("Model") then
		return
	end
	if child:GetAttribute("Spilled") then
		registerSpilled(child)
	else
		playSpawn(child)
	end
end

local function watchWorld(worldFolder: Instance)
	local objects = worldFolder:WaitForChild("Objects", 30)
	if not objects then
		return
	end
	objects.ChildAdded:Connect(onObjectAdded)
	for _, child in objects:GetChildren() do
		if child:IsA("Model") and child:GetAttribute("Spilled") then
			registerSpilled(child) -- already on the floor when we joined
		end
	end
end

-- ─── Lifecycle ───────────────────────────────────────────────────────────────

function ObjectController.Init(controllers)
	Effects = controllers.EffectsController
	SlimeVisual = controllers.SlimeVisualController
end

-- When the server grows your slime, lift it by the extra height on THIS client
-- (which owns its physics) so the bigger body never sinks into the floor and
-- movement stays perfectly smooth.
local function watchGrowth(character: Model)
	local last = character:GetAttribute("PhysicalSize")
	character:GetAttributeChangedSignal("PhysicalSize"):Connect(function()
		local d = character:GetAttribute("PhysicalSize")
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if last and d and root and d > last then
			root.CFrame += Vector3.new(0, (d - last) * 0.65, 0)
		end
		last = d
	end)
end

function ObjectController.Start()
	spillFolder = Instance.new("Folder")
	spillFolder.Name = "SpillGlows"
	spillFolder.Parent = workspace.CurrentCamera
	Remotes.Get("Dropped").OnClientEvent:Connect(onDropped)
	RunService.RenderStepped:Connect(stepSpilled)

	for _ = 1, LOCK_TAGS do
		table.insert(lockTags, makeLockTag())
	end
	for _ = 1, LIFT_METERS do
		table.insert(liftMeters, makeLiftMeter())
	end
	RunService.RenderStepped:Connect(drawLifting)

	LocalPlayer.CharacterAdded:Connect(watchGrowth)
	if LocalPlayer.Character then
		watchGrowth(LocalPlayer.Character)
	end

	local worlds = workspace:WaitForChild("Worlds")
	worlds.ChildAdded:Connect(watchWorld)
	for _, w in worlds:GetChildren() do
		task.spawn(watchWorld, w)
	end

	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		predict(dt)
		acc += dt
		if acc >= REFRESH_INTERVAL then
			acc = 0
			refreshNearby()
		end
	end)
end

return ObjectController
