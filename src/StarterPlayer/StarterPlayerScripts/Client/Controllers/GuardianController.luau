--[[
	GuardianController (client) — makes Guardians look alive and readable.

	  • Procedural animation through the rig's Motor6Ds (no animation assets):
	    a bouncy waddle when walking; a real run when chasing (body leaning in,
	    bobbing and twisting with every stride, big leg swings, arms pumping,
	    the tool thrust forward); dogs gallop, dinos stomp, trucks bounce on
	    spinning wheels, helicopters tilt into the chase. Arms up on "!", head
	    turning while searching, a head-scratch on "huh?", a wave on "Gotcha!"
	  • A bubble over her head for every state: ❗ 😠 🔍 ❓ 😄
	  • If YOU are the one spotted: red screen flash, siren, "RUN!" pop text
	  • Heavy footsteps: a low thump each step, plus a little screen shake when
	    she's chasing close by
	  • Vacuum: suction particles + looping hum while chasing, and a gentle pull
	    on your slime when you're near the nozzle (always slower than you roll)

	Reads the server's model attributes (State, TargetUserId, ...); the server
	decides everything that matters (chases, catches).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SoundConfig = require(Shared.Config.SoundConfig)
local FeelCfg = require(Shared.Config.GuardianConfig).Feel

local LocalPlayer = Players.LocalPlayer

local FONT = Enum.Font.FredokaOne
local INK = Color3.fromRGB(40, 30, 60)
local ANIM_DISTANCE = 300 -- don't animate Guardians farther away than this

local BUBBLES = {
	Patrol = nil,
	Alerted = { Text = "❗", Color = Color3.fromRGB(255, 80, 100) },
	Chasing = { Text = "😠", Color = Color3.fromRGB(255, 120, 90) },
	Searching = { Text = "🔍", Color = Color3.fromRGB(255, 200, 60) },
	GivingUp = { Text = "❓ Huh?", Color = Color3.fromRGB(150, 180, 255) },
	Caught = { Text = "😄 Gotcha!", Color = Color3.fromRGB(120, 220, 120) },
}

-- Animation style per Guardian (model attribute "Behavior", set by GuardianAI)
local STYLES = {
	Mom = "Biped", ChefDad = "Biped", MascotBear = "Biped", GingerbreadGiant = "Biped",
	BigDog = "Quadruped", MamaTRex = "Dino", SecurityRobot = "Robot",
	GarbageTruck = "Vehicle", Helicopter = "Vehicle", BlackHole = "Vehicle",
}
local CHASE_SPIN = 2.8 -- rotors / sirens / swirls spin this much faster while chasing

local GuardianController = {}

local Effects
local CameraController
local flashFrame: Frame
local guardians = {} -- [model] = state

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

-- ─── Per-guardian setup ──────────────────────────────────────────────────────

-- The world streams in around you, so a Guardian's parts may not exist yet
-- (or may be fresh copies after streaming back in): set up whenever its
-- HumanoidRootPart is here, and again whenever it comes back.
local function setupGuardian(model: Model)
	if guardians[model] then
		return
	end
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local motors = {}
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") then
			motors[d.Name] = d
		end
	end
	local head = model:FindFirstChild("Head", true) :: BasePart?

	-- name tag + state bubble
	local tag = make("BillboardGui", {
		Name = "GuardianTag",
		Size = UDim2.fromOffset(220, 90),
		StudsOffsetWorldSpace = Vector3.new(0, (if head then head.Size.Y else 6) + 3, 0),
		MaxDistance = 250,
		LightInfluence = 0,
		AlwaysOnTop = false,
		Adornee = head or root,
		Parent = model,
	})
	local bubble = make("TextLabel", {
		BackgroundColor3 = Color3.new(1, 1, 1),
		Size = UDim2.new(1, 0, 0.62, 0),
		Font = FONT,
		TextScaled = true,
		TextColor3 = INK,
		Visible = false,
		Parent = tag,
	}, {
		make("UICorner", { CornerRadius = UDim.new(1, 0) }),
		make("UIStroke", { Color = INK, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
		make("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4) }),
	})
	local bubbleScale = make("UIScale", { Parent = bubble })
	make("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromScale(0, 0.64),
		Size = UDim2.fromScale(1, 0.36),
		Font = FONT,
		TextScaled = true,
		TextColor3 = Color3.new(1, 1, 1),
		Text = (model:GetAttribute("Emoji") or "") .. " " .. (model:GetAttribute("DisplayName") or model.Name),
		Parent = tag,
	}, { make("UIStroke", { Color = INK, Thickness = 2.5 }) })

	-- vacuum suction: particles stream INTO the invisible "Suction" ball
	local suction = model:FindFirstChild("Suction", true) :: BasePart?
	local suctionFx: ParticleEmitter? = nil
	local hum: Sound? = nil
	if suction then
		suctionFx = make("ParticleEmitter", {
			Texture = "rbxasset://textures/particles/smoke_main.dds",
			Enabled = false,
			Rate = 40,
			Lifetime = NumberRange.new(0.35, 0.55),
			Speed = NumberRange.new(10, 16),
			Shape = Enum.ParticleEmitterShape.Sphere,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
			ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward,
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0.1) }),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 1) }),
			Color = ColorSequence.new(Color3.fromRGB(220, 240, 255)),
			LightEmission = 0.3,
			Parent = suction,
		})
		local cfg = SoundConfig.Vacuum
		hum = make("Sound", {
			SoundId = cfg.Id,
			Volume = 0,
			Looped = true,
			RollOffMinDistance = 20,
			RollOffMaxDistance = 220,
			SoundGroup = game:GetService("SoundService"):FindFirstChild("SFX"),
			Parent = suction,
		})
	end

	guardians[model] = {
		Model = model,
		Tag = tag,
		Root = root,
		Motors = motors,
		Bubble = bubble,
		BubbleScale = bubbleScale,
		Suction = suction,
		SuctionFx = suctionFx,
		Hum = hum,
		Phase = 0,
		Seed = math.random() * 10, -- so two Guardians never breathe in sync
		LastPos = root.Position,
		Speed = 0,
		Chase = 0,
		Style = STYLES[model:GetAttribute("Behavior") or ""] or "Biped",
		Mesh = model:GetAttribute("MeshRig") == true, -- detailed 3D model with real legs
		State = nil,
		StateClock = os.clock(),
	}
end

local function teardown(model: Model)
	local g = guardians[model]
	if g then
		if g.Tag then
			g.Tag:Destroy()
		end
		guardians[model] = nil
	end
end

-- ─── State changes ───────────────────────────────────────────────────────────

local function flashRed()
	flashFrame.BackgroundTransparency = 1
	TweenService:Create(flashFrame, TweenInfo.new(0.12), { BackgroundTransparency = 0.55 }):Play()
	task.delay(0.15, function()
		TweenService:Create(flashFrame, TweenInfo.new(0.6), { BackgroundTransparency = 1 }):Play()
	end)
end

local function onStateChanged(g, state: string)
	local prev = g.State
	-- the "SPOTTED YOU!" moment: an Alerted pause, or a chase starting straight from patrol
	local spotted = state == "Alerted" or (state == "Chasing" and prev ~= "Alerted" and prev ~= "Chasing" and prev ~= "Searching" and prev ~= "Caught")
	g.State = state
	g.StateClock = os.clock()
	local targetIsMe = g.Model:GetAttribute("TargetUserId") == LocalPlayer.UserId
	local headPos = g.Root.Position + Vector3.new(0, g.Root.Size.Y * 1.2, 0)

	local b = if spotted then BUBBLES.Alerted else BUBBLES[state]
	if b then
		g.Bubble.Text = b.Text
		g.Bubble.UIStroke.Color = b.Color
		g.Bubble.Visible = true
		g.BubbleScale.Scale = 0.2
		TweenService:Create(g.BubbleScale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	else
		g.Bubble.Visible = false
	end

	if spotted and state == "Chasing" then
		task.delay(0.9, function() -- "❗" first, then the angry chase face
			if g.State == "Chasing" then
				g.Bubble.Text = BUBBLES.Chasing.Text
				g.Bubble.UIStroke.Color = BUBBLES.Chasing.Color
			end
		end)
	end

	if spotted then
		Effects.PlaySound("Siren", headPos, if targetIsMe then 1 else 0.4)
		if targetIsMe then
			flashRed()
			CameraController.Shake(0.6, 0.35)
			local character = LocalPlayer.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if root then
				local name = string.upper(g.Model:GetAttribute("DisplayName") or "SHE")
				Effects.PopText(root.Position + Vector3.new(0, 6, 0), name .. " SPOTTED YOU! RUN!", Color3.fromRGB(255, 90, 110), 1.3)
			end
		end
	elseif state == "GivingUp" then
		Effects.PlaySound("Huh", headPos, 1)
	elseif state == "Caught" then
		Effects.PlaySound("Boing", headPos, 1)
		if targetIsMe then
			flashRed()
			CameraController.Shake(1.2, 0.4)
		end
	end

	local chasing = state == "Chasing"
	if g.SuctionFx then
		g.SuctionFx.Enabled = chasing
	end
	if g.Hum then
		if chasing and not g.Hum.IsPlaying then
			g.Hum.TimePosition = 2 -- skip the start-up whirr
			g.Hum:Play()
		end
		TweenService:Create(g.Hum, TweenInfo.new(0.4), { Volume = if chasing then SoundConfig.Vacuum.Volume else 0 }):Play()
		if not chasing then
			task.delay(0.45, function()
				if g.State ~= "Chasing" and g.Hum then
					g.Hum:Stop()
				end
			end)
		end
	end
end

-- ─── Animation ───────────────────────────────────────────────────────────────


-- Every joint eases toward its target pose (no snapping when the state changes)
local function drive(g, name: string, target: CFrame, rate: number?)
	local m = g.Motors[name]
	if not m then
		return
	end
	g.Cur = g.Cur or {}
	local cur = g.Cur[name] or CFrame.identity
	cur = cur:Lerp(target, math.min(1, (rate or 14) * g.Dt))
	g.Cur[name] = cur
	m.Transform = cur
end

local function footDust(g)
	local foot = g.Root.Position - Vector3.new(0, g.Root.Size.Y / 2 + (g.Hip or 0), 0)
	Effects.Dust(foot, math.clamp(g.Root.Size.X * 0.4, 2, 6), if g.Chase > 0.5 then 4 else 1)
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local A = CFrame.Angles

local function animate(g, dt: number, now: number)
	g.Dt = dt
	local root = g.Root
	local pos = root.Position
	local moved = Vector3.new(pos.X - g.LastPos.X, 0, pos.Z - g.LastPos.Z).Magnitude
	g.LastPos = pos
	local rawSpeed = math.min(moved / math.max(dt, 1e-3), 80)
	local prevSpeed = g.Speed
	g.Speed += (rawSpeed - g.Speed) * math.min(1, dt * 8)
	local accel = (g.Speed - prevSpeed) / math.max(dt, 1e-3)
	local state = g.State
	local chasing = state == "Chasing"
	g.Chase += ((if chasing then 1 else 0) - g.Chase) * math.min(1, dt * 5)
	local c = g.Chase
	local style = g.Style
	local height = root.Size.Y
	local K = math.clamp(height / 12, 0.6, 3) -- bigger Guardians bob further
	local walk = math.clamp(g.Speed / 10, 0, 1.3)
	local moving = walk > 0.08
	local t = now - g.StateClock

	-- turning: lean into the turn
	local look = root.CFrame.LookVector
	local yaw = math.atan2(-look.X, -look.Z)
	local dyaw = (yaw - (g.Yaw or yaw) + math.pi) % (2 * math.pi) - math.pi
	g.Yaw = yaw
	g.Turn = (g.Turn or 0) + (dyaw / math.max(dt, 1e-3) - (g.Turn or 0)) * math.min(1, dt * 6)
	local bank = math.clamp(-g.Turn * 0.08, -0.25, 0.25) * math.min(walk, 1)

	-- how close is the slime she's chasing? (lunge when it's in reach)
	local lunge = 0
	if chasing then
		local target = Players:GetPlayerByUserId(g.Model:GetAttribute("TargetUserId") or 0)
		local tr = target and target.Character and target.Character:FindFirstChild("HumanoidRootPart")
		if tr then
			local d = Vector3.new(tr.Position.X - pos.X, 0, tr.Position.Z - pos.Z).Magnitude
			lunge = math.clamp(1 - (d - height * 0.6) / (height * 1.2), 0, 1)
		end
	end
	g.Lunge = lerp(g.Lunge or 0, lunge, math.min(1, dt * 8))

	-- step cycle: one full cycle = two steps; longer legs = slower, bigger steps
	local stride = height * lerp(0.9, 0.75, c)
	g.Phase += dt * math.max(if moving then 3.2 else 0, math.pi * g.Speed / math.max(stride, 1))
	local ph = g.Phase
	local s, s2, cs = math.sin(ph), math.sin(ph * 2), math.cos(ph)
	local bounce = (0.5 - 0.5 * math.cos(ph * 2)) -- 0..1, peaks twice per cycle (each step)

	-- footsteps (thump + dust when chasing), once per step
	local stepIndex = math.floor(ph / math.pi)
	if stepIndex ~= g.LastStep then
		g.LastStep = stepIndex
		if walk > 0.35 and style ~= "Vehicle" and not g.Model:GetAttribute("NoStomp") then
			local foot = pos - Vector3.new(0, height * 1.25, 0)
			Effects.PlaySound("Stomp", foot, if chasing then 1 else 0.45)
			if chasing then
				footDust(g)
				local character = LocalPlayer.Character
				local myRoot = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if myRoot then
					local d = Vector3.new(myRoot.Position.X - pos.X, 0, myRoot.Position.Z - pos.Z).Magnitude
					if d < FeelCfg.StompDistance then
						CameraController.Shake(FeelCfg.StompShake * (1 - d / FeelCfg.StompDistance), 0.18)
					end
				end
			end
		end
	end
	if style == "Vehicle" and chasing and walk > 0.3 and now - (g.LastDust or 0) > 0.12 then
		g.LastDust = now
		footDust(g)
	end

	-- spinning parts (wheels roll with the ground speed, rotors spin faster when chasing)
	for name, m in g.Motors do
		if string.sub(name, 1, 4) == "Spin" then
			local speed = (m:GetAttribute("Speed") or 6) * (1 + c * (CHASE_SPIN - 1))
			if string.find(name, "Wheel") then
				speed = -g.Speed * 0.6
			end
			g.SpinAngle = g.SpinAngle or {}
			g.SpinAngle[name] = ((g.SpinAngle[name] or 0) + dt * speed) % (math.pi * 2)
			m.Transform = if m:GetAttribute("Axis") == "X" then A(g.SpinAngle[name], 0, 0) else A(0, g.SpinAngle[name], 0)
		end
	end

	local idle = not moving and not chasing
	local breathe = math.sin(now * 1.7 + (g.Seed or 0))

	-- ── vehicles + flyers ──────────────────────────────────────────────────
	if style == "Vehicle" then
		if g.Model:GetAttribute("Flying") then
			local fwd = math.min(g.Speed / 30, 1)
			drive(g, "Waist", CFrame.new(0, math.sin(now * 2) * 0.7 * K, 0)
				* A(-0.06 - 0.32 * fwd - c * 0.08, math.sin(now * 0.8) * 0.05, bank * 1.6 + math.sin(now * 1.3) * 0.04), 6)
		else
			-- truck: rumbling suspension, squat when speeding up, lean out in turns
			local rumble = math.sin(now * 23) * 0.05 * walk * K
			local hop = if chasing then math.abs(math.sin(now * 6)) * 0.3 * K else 0
			drive(g, "Waist", CFrame.new(0, rumble + hop, 0)
				* A(math.clamp(accel * 0.004, -0.08, 0.08) + math.sin(now * 3) * 0.01 * walk, 0, -bank * 0.8 + math.sin(now * 4) * 0.03 * c), 10)
		end
		return
	end

	-- ── state poses that override walking ──────────────────────────────────
	if state == "Alerted" then
		-- "!" : jump in surprise, arms up
		drive(g, "Waist", CFrame.new(0, math.abs(math.sin(t * 10)) * 0.6 * K, 0) * A(0.1, 0, 0), 18)
		drive(g, "Shoulder_L", A(-2.7 + math.sin(now * 18) * 0.15, 0, -0.3), 18)
		drive(g, "Shoulder_R", A(-2.2, 0, 0.3), 18)
		drive(g, "Neck", A(0.15, 0, 0), 18)
		drive(g, "Hip_L", CFrame.identity)
		drive(g, "Hip_R", CFrame.identity)
		return
	elseif state == "GivingUp" then
		-- "huh?": scratch the head, shrug
		drive(g, "Waist", CFrame.new(0, breathe * 0.05 * K, 0) * A(0, 0, 0.05), 8)
		drive(g, "Shoulder_L", A(-2.5, 0, 0.6 + math.sin(now * 14) * 0.12), 10)
		drive(g, "Shoulder_R", A(0.1, 0, -0.4), 8)
		drive(g, "Neck", A(0, 0, 0.35), 8)
		drive(g, "Hip_L", CFrame.identity, 8)
		drive(g, "Hip_R", CFrame.identity, 8)
		return
	elseif state == "Caught" then
		-- "Gotcha!": happy bouncing, waving
		drive(g, "Waist", CFrame.new(0, math.abs(math.sin(now * 8)) * 0.5 * K, 0), 14)
		drive(g, "Shoulder_L", A(-2.6, 0, -0.4 + math.sin(now * 12) * 0.5), 14)
		drive(g, "Shoulder_R", A(-2.6, 0, 0.4 - math.sin(now * 12) * 0.5), 14)
		drive(g, "Neck", A(0, 0, math.sin(now * 8) * 0.15), 14)
		drive(g, "Hip_L", CFrame.identity, 10)
		drive(g, "Hip_R", CFrame.identity, 10)
		drive(g, "Tail", A(0, math.sin(now * 16) * 0.7, 0), 20)
		return
	end

	-- ── four legs: the dog ─────────────────────────────────────────────────
	if style == "Quadruped" then
		local amp = lerp(0.5, 1.0, c) * math.min(walk, 1.1)
		if c < 0.5 then
			-- trot: diagonal pairs together
			drive(g, "Hip_L", A(s * amp, 0, 0))
			drive(g, "HipB_R", A(s * amp, 0, 0))
			drive(g, "Hip_R", A(-s * amp, 0, 0))
			drive(g, "HipB_L", A(-s * amp, 0, 0))
		else
			-- gallop: front pair reaches together, back pair pushes together
			drive(g, "Hip_L", A(s * amp, 0, 0))
			drive(g, "Hip_R", A(math.sin(ph + 0.35) * amp, 0, 0))
			drive(g, "HipB_L", A(-math.sin(ph + 1.2) * amp, 0, 0))
			drive(g, "HipB_R", A(-math.sin(ph + 1.55) * amp, 0, 0))
		end
		drive(g, "Waist", CFrame.new(0, (bounce * lerp(0.12, 0.45, c) * walk + (if idle then breathe * 0.04 else 0)) * K, 0)
			* A(lerp(0, math.sin(ph) * 0.16, c) - g.Lunge * 0.1, 0, bank))
		drive(g, "Neck", CFrame.new(0, -c * 0.3 * K, 0) * A(lerp(s2 * 0.06 * walk, -0.15 + s * 0.12, c) + (if idle then math.sin(now * 0.7) * 0.1 else 0), if idle then math.sin(now * 0.5) * 0.5 else 0, 0))
		drive(g, "Tail", A(0.2 + c * 0.3, math.sin(now * lerp(if idle then 5 else 9, 16, c)) * lerp(0.5, 0.75, c), 0), 20)
		return
	end

	-- ── two legs: Mom, Chef, Robot, Bear, T-Rex, Gingerbread ───────────────
	local robot = style == "Robot"
	local dino = style == "Dino"
	-- these legs are one straight piece (no knees), so a big swing looks like the
	-- splits: keep the stride modest and let a faster cadence sell the speed
	local legAmp = lerp(0.35, if robot then 0.45 else 0.55, c) * math.min(walk, 1.1)
	local swing = if robot then math.clamp(s * 1.6, -1, 1) * legAmp else s * legAmp
	local lift = math.max(0, cs) * 0.12 * c * walk -- the forward leg kicks up a touch

	-- the whole body (legs too) bobs together, so nothing comes apart
	local bob = bounce * lerp(0.12, 0.3, c) * walk * K
	local idleBob = if idle then breathe * 0.06 * K else 0
	local lungeZ = -g.Lunge * 0.3 * K
	local lift3 = CFrame.new(0, bob + idleBob, lungeZ)
	drive(g, "Hip_L", lift3 * A(swing + lift, 0, 0))
	drive(g, "Hip_R", lift3 * A(-swing + math.max(0, -cs) * 0.12 * c * walk, 0, 0))

	-- body: twist with the stride, sway the hips, lean into the run
	local leanFwd = lerp(-0.03 * walk, if dino then -0.16 else -0.2, c) - g.Lunge * 0.15
	local twist = s * lerp(0.06, 0.1, c) * walk * (if robot then 0.4 else 1)
	local sway = s * lerp(0.04, 0.03, c) * walk
	drive(g, "Waist", lift3 * A(leanFwd, twist, sway + bank))

	-- arms: swing opposite the legs when walking; when chasing the free arm
	-- reaches for you and the tool arm thrusts the vacuum / spatula / net forward
	local armWalk = -s * 0.45 * math.min(walk, 1)
	local freeArm, toolArm
	if dino then
		-- tiny T-Rex arms: flap like crazy when chasing
		freeArm = A(lerp(armWalk * 0.4, math.sin(now * 22) * 0.7, c), 0, 0)
		toolArm = A(lerp(-armWalk * 0.4, math.sin(now * 22 + 1.6) * 0.7, c), 0, 0)
	elseif robot then
		freeArm = A(lerp(armWalk * 0.6, 1.4 + math.sin(now * 14) * 0.3, c) + g.Lunge * 0.3, 0, 0)
		toolArm = A(lerp(-armWalk * 0.5 + 0.1, 0.9 + s2 * 0.1, c), 0, 0)
	else
		-- arms are one rigid piece each, so big swings look broken: the free arm
		-- pumps with the run (opposite the legs), a little forward, and only
		-- reaches out when she's about to grab you; the tool arm stays low so the
		-- vacuum / spatula / net sweeps along the floor
		freeArm = A(lerp(armWalk, 0.3 - s * 0.45, c) + g.Lunge * 0.5, 0, 0.06)
		toolArm = A(lerp(-armWalk * 0.5 + 0.15, 0.25 + s * 0.15, c) + g.Lunge * 0.2, 0, -0.04 * c)
	end
	if idle then
		freeArm = A(breathe * 0.05, 0, 0.06 + breathe * 0.03)
		toolArm = A(0.15 + breathe * 0.04, 0, -0.04)
	end
	if state == "Searching" then
		freeArm = A(-2.4, 0, -0.5) -- hand over the eyes, looking around
	end
	drive(g, "Shoulder_L", freeArm)
	drive(g, "Shoulder_R", toolArm)

	-- head: steadies against the bob, looks around when idle / searching,
	-- tips back up while leaning in so it keeps its eyes on you
	local headYaw = if state == "Searching" then math.sin(now * 2.2) * 0.75
		elseif idle then math.sin(now * 0.55 + (g.Seed or 0)) * 0.55
		else math.sin(now * 3) * 0.1 * c
	local headPitch = -leanFwd * 0.75 - bounce * 0.04 * walk + (if dino then math.abs(math.sin(now * 7)) * 0.25 * c else 0)
	drive(g, "Neck", A(headPitch, headYaw, -sway * 0.6), 10)

	-- T-Rex tail swings opposite the hips
	drive(g, "Tail", A(0, -s * lerp(0.25, 0.5, c) * math.max(walk, 0.3) + (if idle then math.sin(now * 1.3) * 0.2 else 0), 0), 12)
end

-- Gentle vacuum pull on MY slime (my client owns my slime's physics)
local function vacuumPull(g, dt: number)
	if g.State ~= "Chasing" or not g.Suction then
		return
	end
	local range = g.Model:GetAttribute("VacuumRange") or 0
	local pull = g.Model:GetAttribute("VacuumPull") or 0
	local character = LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or range <= 0 or LocalPlayer:GetAttribute("Hidden") then
		return
	end
	local offset = Vector3.new(g.Suction.Position.X - root.Position.X, 0, g.Suction.Position.Z - root.Position.Z)
	local dist = offset.Magnitude
	if dist < range and dist > 0.5 then
		local strength = pull * (1 - dist / range) ^ 2
		root.CFrame += offset.Unit * strength * dt
	end
end

-- ─── Lifecycle ───────────────────────────────────────────────────────────────

function GuardianController.Init(controllers)
	Effects = controllers.EffectsController
	CameraController = controllers.CameraController
end

function GuardianController.Start()
	local gui = make("ScreenGui", {
		Name = "GuardianFX",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 5,
		Parent = LocalPlayer:WaitForChild("PlayerGui"),
	})
	flashFrame = make("Frame", {
		BackgroundColor3 = Color3.fromRGB(255, 60, 80),
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Active = false,
		Parent = gui,
	})

	local folder = workspace:WaitForChild("Guardians")
	local function add(model: Instance)
		if not model:IsA("Model") then
			return
		end
		local pending = false
		-- (re)build when its parts stream in; quietly pick up the current state
		local function refresh()
			pending = false
			local g = guardians[model]
			if g and g.Root.Parent then
				return
			end
			teardown(model)
			setupGuardian(model)
			g = guardians[model]
			if g then
				g.State = model:GetAttribute("State") or "Patrol"
				g.StateClock = os.clock()
				local b = BUBBLES[g.State]
				g.Bubble.Visible = b ~= nil
				if b then
					g.Bubble.Text = b.Text
					g.Bubble.UIStroke.Color = b.Color
				end
			end
		end
		model.DescendantAdded:Connect(function(d)
			local g = guardians[model]
			if g and d:IsA("Motor6D") then
				g.Motors[d.Name] = d -- joints can arrive a moment after the parts
			end
			if not pending and (not g or not g.Root.Parent) then
				pending = true
				task.defer(refresh)
			end
		end)
		model:GetAttributeChangedSignal("State"):Connect(function()
			local g = guardians[model]
			if g then
				onStateChanged(g, model:GetAttribute("State") or "Patrol")
			end
		end)
		model.AncestryChanged:Connect(function()
			if not model:IsDescendantOf(workspace) then
				teardown(model)
			end
		end)
		refresh()
	end
	folder.ChildAdded:Connect(add)
	for _, m in folder:GetChildren() do
		add(m)
	end

	RunService.RenderStepped:Connect(function(dt)
		local now = os.clock()
		-- the camera can be replaced (respawn / teleport): always use the current one
		local camPos = workspace.CurrentCamera.CFrame.Position
		for _, g in guardians do
			if g.Root.Parent and (g.Root.Position - camPos).Magnitude < ANIM_DISTANCE then
				-- one Guardian's problem never freezes the others
				local ok, err = pcall(animate, g, dt, now)
				if not ok and not g.Warned then
					g.Warned = true
					warn("GuardianController: animation error on " .. g.Model.Name .. ": " .. tostring(err))
					g.Model:SetAttribute("AnimError", tostring(err))
				end
				vacuumPull(g, dt)
			end
		end
	end)
end

return GuardianController
