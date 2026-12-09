--[[
	DrainController (client) — the Goo Pipe you escape home through.

	Press Home and a weathered metal drain pipe pops up out of the floor
	around your slime. Your slime squeezes down into its dark opening
	(SlimeVisualController does the squeeze + sink) while lights around the
	pipe's rim fill up like a progress ring, with a "🏠 2.4" bubble above.
	  • Done: the pipe gulps, sinks back into the floor, and a matching pipe
	    pops up at your Lab and boings you out
	  • Cancelled / caught: the pipe just sinks away
	Everyone sees everyone's pipes; the rim lights + countdown are yours only.
	All timing comes from the server's DrainStart / DrainEnd player attributes.
	While you drain, your slime is locked in place (no walking, jumping or sliding).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GuardianConfig = require(Shared.Config.GuardianConfig)

local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

local RISE = GuardianConfig.Drain.PipeRise -- seconds for the pipe to pop up
local SINK = 0.3 -- seconds for it to sink away
local EXIT_HOLD = 0.7 -- how long the Lab pipe stays after boinging you out
local BEADS = 20
local FONT = Enum.Font.FredokaOne
local INK = Color3.fromRGB(40, 30, 60)

-- a plain, weathered metal drain pipe: grey-green steel, a bolted collar at
-- the top, a joint ring halfway down, and a dark opening
local PIPE = Color3.fromRGB(116, 134, 128)
local PIPE_DARK = Color3.fromRGB(86, 100, 97)
local COLLAR = Color3.fromRGB(98, 113, 109)
local BOLT = Color3.fromRGB(64, 70, 72)
local HOLE = Color3.fromRGB(24, 28, 30)
local METAL = Enum.Material.Metal
local BEAD_OFF = Color3.fromRGB(255, 255, 255)
local BEAD_ON = Color3.fromRGB(120, 235, 140)

local DrainController = {}

local Effects
local UI
local SlimeVisual

local folder: Folder
local pipes = {} -- [Player] = the pipe they're draining into
local exits = {} -- pipes sinking away, or popping slimes out at the Lab
local wasDraining: { [Player]: number } = {} -- player -> os.clock() their drain ended
local beads: { Part } = {}
local bubble: BillboardGui
local countdown: TextLabel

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

local function fxPart(shape: Enum.PartType, color: Color3, material: Enum.Material?): Part
	return make("Part", {
		Shape = shape,
		Color = color,
		Material = material or Enum.Material.SmoothPlastic,
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Size = Vector3.one,
	})
end

local function easeOutBack(t: number): number
	local c1, c3 = 1.70158, 2.70158
	return 1 + c3 * (t - 1) ^ 3 + c1 * (t - 1) ^ 2
end

local function slimeColor(player: Player): Color3
	return player:GetAttribute("SlimeColor") or Color3.fromRGB(102, 224, 120)
end

local function groundOf(player: Player): (Vector3?, number)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid then
		return nil, 0
	end
	local d = character:GetAttribute("PhysicalSize") or 3
	return Vector3.new(root.Position.X, root.Position.Y - root.Size.Y / 2 - humanoid.HipHeight, root.Position.Z), d
end

-- ─── Building a pipe ─────────────────────────────────────────────────────────

local function newPipe(player: Player, ground: Vector3, d: number)
	local D = d * 1.25 + 1.2 -- body diameter: the slime just fits
	local H = d * 0.4 + 0.8 -- short, so you can watch your slime squeeze down into it
	local model = make("Folder", { Name = "GooPipe_" .. player.Name })
	local parts, offsets = {}, {}
	local function add(p: Part, size: Vector3, offset: CFrame)
		p.Size = size
		p.Parent = model
		table.insert(parts, p)
		table.insert(offsets, offset)
		return p
	end
	local up = CFrame.Angles(0, 0, math.pi / 2) -- cylinders point along X; stand them up
	add(fxPart(Enum.PartType.Cylinder, PIPE_DARK, METAL), Vector3.new(0.3, D * 1.12, D * 1.12), CFrame.new(0, 0.15, 0) * up) -- floor flange
	add(fxPart(Enum.PartType.Cylinder, PIPE, METAL), Vector3.new(H, D, D), CFrame.new(0, H / 2, 0) * up) -- body
	add(fxPart(Enum.PartType.Cylinder, PIPE_DARK, METAL), Vector3.new(math.max(0.25, H * 0.08), D * 1.05, D * 1.05), CFrame.new(0, H * 0.45, 0) * up) -- joint ring
	local rimH = math.max(0.45, H * 0.16)
	add(fxPart(Enum.PartType.Cylinder, COLLAR, METAL), Vector3.new(rimH, D * 1.14, D * 1.14), CFrame.new(0, H + rimH / 2 - 0.05, 0) * up) -- bolted collar
	for i = 0, 7 do -- bolts around the collar
		local a = i / 8 * math.pi * 2
		local r = D * 0.57
		add(fxPart(Enum.PartType.Cylinder, BOLT, METAL), Vector3.new(math.max(0.15, D * 0.04), math.max(0.2, D * 0.06), math.max(0.2, D * 0.06)),
			CFrame.new(math.cos(a) * r, H + rimH * 0.5, math.sin(a) * r) * CFrame.Angles(0, -a, 0))
	end
	-- the dark opening (your slime sinks down into it)
	add(fxPart(Enum.PartType.Cylinder, HOLE), Vector3.new(0.1, D * 0.9, D * 0.9), CFrame.new(0, H + rimH + 0.02, 0) * up)
	model.Parent = folder
	return {
		Player = player,
		Model = model,
		Parts = parts,
		Offsets = offsets,
		Ground = ground,
		D = D,
		H = H,
		RimTop = H + rimH,
		State = "Rising",
		StateClock = os.clock(),
	}
end

local function sinkPipe(pipe)
	if pipe.State ~= "Sinking" then
		pipe.State = "Sinking"
		pipe.StateClock = os.clock()
	end
end

-- ─── Draining starts / ends ──────────────────────────────────────────────────

local function onDrainChanged(player: Player)
	local draining = player:GetAttribute("DrainEnd") ~= nil
	local pipe = pipes[player]
	if draining and not pipe then
		local ground, d = groundOf(player)
		if not ground then
			return
		end
		pipes[player] = newPipe(player, ground, d)
		local near = (ground - Camera.CFrame.Position).Magnitude < 150
		if near then
			Effects.PlaySound("Pop", ground, if player == LocalPlayer then 1 else 0.5)
			Effects.Dust(ground, d * 1.2, 8)
		end
		if player == LocalPlayer then
			Effects.PlaySound("Slurp", ground, 0.8)
		end
	elseif not draining and pipe then
		pipes[player] = nil
		sinkPipe(pipe)
		table.insert(exits, pipe) -- keep animating it until it's gone
		-- did they make it? (the server sends them home right as the drain ends;
		-- the teleport waits for the Lab to stream in, so give it a moment)
		local ended = os.clock()
		wasDraining[player] = ended
		task.spawn(function()
			task.wait() -- attributes from the same server frame arrive together
			if player:GetAttribute("Grabbed") then
				return -- caught mid-drain: no Lab pipe (the Guardian flings you instead)
			end
			while not player:GetAttribute("AtLab") and os.clock() - ended < 2 and player.Parent do
				task.wait(0.05)
			end
			task.wait(0.05) -- let the new position replicate
			if player:GetAttribute("AtLab") and wasDraining[player] == ended then
				Effects.PlaySound("Gulp", pipe.Ground, if player == LocalPlayer then 0.9 else 0.4)
				-- a matching pipe boings them out at the Lab
				local ground, d = groundOf(player)
				if ground then
					local exit = newPipe(player, ground, d)
					exit.Exit = true
					table.insert(exits, exit)
					if player == LocalPlayer then
						Effects.PlaySound("Boing", ground, 1)
						Effects.PlaySound("Whoosh")
						UI.Flash()
					end
					if player.Character then
						SlimeVisual.Pulse(player.Character, 7) -- pop up out of the pipe
					end
					Effects.Splat(ground + Vector3.new(0, exit.RimTop, 0), slimeColor(player), d, 10)
				end
			end
		end)
	end
end

-- ─── Every frame ─────────────────────────────────────────────────────────────

local bulkParts, bulkCFrames = {}, {}

-- place one pipe; returns false once it has fully sunk away
local function drawPipe(pipe, now: number): boolean
	local t = now - pipe.StateClock
	local lift
	if pipe.State == "Rising" then
		local a = math.min(t / RISE, 1)
		lift = -pipe.H * (1 - easeOutBack(a)) - pipe.RimTop * (1 - a) * 0.2
		if a >= 1 then
			pipe.State = if pipe.Exit then "Holding" else "Up"
			pipe.StateClock = now
		end
	elseif pipe.State == "Holding" then
		lift = 0
		if t >= EXIT_HOLD then
			sinkPipe(pipe)
		end
	elseif pipe.State == "Sinking" then
		local a = math.min(t / SINK, 1)
		lift = -pipe.RimTop * 1.1 * a * a
		if a >= 1 then
			pipe.Model:Destroy()
			return false
		end
	else
		lift = 0
	end
	local base = CFrame.new(pipe.Ground + Vector3.new(0, lift, 0))
	pipe.Lift = lift
	for i, part in pipe.Parts do
		table.insert(bulkParts, part)
		table.insert(bulkCFrames, base * pipe.Offsets[i])
	end
	return true
end

local function drawLocalProgress(now: number)
	local pipe = pipes[LocalPlayer]
	local drainStart = LocalPlayer:GetAttribute("DrainStart")
	local drainEnd = LocalPlayer:GetAttribute("DrainEnd")
	if not pipe or not drainStart or not drainEnd then
		for _, bead in beads do
			bead.Transparency = 1
		end
		bubble.Enabled = false
		return
	end
	local p = math.clamp((workspace:GetServerTimeNow() - drainStart) / math.max(drainEnd - drainStart, 0.01), 0, 1)
	local lit = math.floor(p * BEADS + 0.0001)
	local rimY = pipe.Ground.Y + pipe.RimTop + (pipe.Lift or 0)
	local radius = pipe.D * 0.6 + 0.4
	local beadSize = math.clamp(pipe.D * 0.08, 0.35, 2)
	for i, bead in beads do
		local a = (i - 1) / BEADS * math.pi * 2 + now * 0.5
		local on = i <= lit
		local bounce = if i == lit then math.abs(math.sin(now * 12)) * beadSize * 0.8 else 0
		bead.Color = if on then BEAD_ON else BEAD_OFF
		bead.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
		bead.Transparency = if on then 0 else 0.35
		bead.Size = Vector3.one * (if on then beadSize * 1.2 else beadSize)
		table.insert(bulkParts, bead)
		table.insert(bulkCFrames, CFrame.new(pipe.Ground.X + math.cos(a) * radius, rimY + beadSize * 0.7 + bounce, pipe.Ground.Z + math.sin(a) * radius))
	end
	bubble.Enabled = true
	DrainController._anchor.WorldPosition = pipe.Ground + Vector3.new(0, pipe.RimTop + pipe.D * 0.6 + 2, 0)
	countdown.Text = string.format("🏠 %.1f", math.max(0, drainEnd - workspace:GetServerTimeNow()))
end

local function step()
	local now = os.clock()
	table.clear(bulkParts)
	table.clear(bulkCFrames)
	for player, pipe in pipes do
		if not player.Parent then
			pipes[player] = nil
			pipe.Model:Destroy()
		else
			drawPipe(pipe, now)
		end
	end
	for i = #exits, 1, -1 do
		if not drawPipe(exits[i], now) then
			table.remove(exits, i)
		end
	end
	drawLocalProgress(now)
	if #bulkParts > 0 then
		workspace:BulkMoveTo(bulkParts, bulkCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- ─── Setup ───────────────────────────────────────────────────────────────────

local function build()
	folder = make("Folder", { Name = "GooPipes", Parent = Camera })
	for i = 1, BEADS do
		beads[i] = fxPart(Enum.PartType.Ball, BEAD_OFF)
		beads[i].Transparency = 1
		beads[i].Parent = folder
	end
	-- countdown bubble above the pipe (pixel-sized, so it reads the same at any distance)
	local anchor = make("Attachment", { Parent = workspace.Terrain, Name = "DrainCountdownAnchor" })
	bubble = make("BillboardGui", {
		Name = "DrainCountdown",
		Size = UDim2.fromOffset(120, 44),
		LightInfluence = 0,
		Adornee = anchor,
		Enabled = false,
		Parent = folder,
	})
	countdown = make("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		Font = FONT,
		TextScaled = true,
		TextColor3 = INK,
		Parent = bubble,
	}, {
		make("UICorner", { CornerRadius = UDim.new(1, 0) }),
		make("UIStroke", { Color = INK, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
		make("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4) }),
	})
	DrainController._anchor = anchor
end

function DrainController.Init(controllers)
	Effects = controllers.EffectsController
	UI = controllers.UIController
	SlimeVisual = controllers.SlimeVisualController
end

function DrainController.Start()
	build()
	local function watch(player: Player)
		player:GetAttributeChangedSignal("DrainEnd"):Connect(function()
			onDrainChanged(player)
		end)
		onDrainChanged(player)
	end
	Players.PlayerAdded:Connect(watch)
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	Players.PlayerRemoving:Connect(function(player)
		wasDraining[player] = nil
	end)
	RunService.RenderStepped:Connect(step)

	-- While YOU drain, your slime is locked in place. Your own client moves your
	-- slime, so we hold it here too: no walking, no jumping, no sliding.
	-- When the drain ends (or is cancelled) we put your speed back ourselves, in
	-- case the server's "you can move again" update never reaches us (it would
	-- otherwise leave you stuck at speed 0 forever).
	local saved: { Walk: number, Jump: number }? = nil
	RunService.Heartbeat:Connect(function()
		local character = LocalPlayer.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not LocalPlayer:GetAttribute("DrainEnd") then
			if saved and humanoid then
				if humanoid.WalkSpeed <= 0 then
					humanoid.WalkSpeed = saved.Walk
				end
				if humanoid.JumpPower <= 0 then
					humanoid.JumpPower = saved.Jump
				end
			end
			saved = nil
			return
		end
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if humanoid and root then
			if not saved and humanoid.WalkSpeed > 0 then
				saved = { Walk = humanoid.WalkSpeed, Jump = humanoid.JumpPower }
			end
			humanoid.WalkSpeed = 0
			humanoid.JumpPower = 0
			humanoid:Move(Vector3.zero)
			local vel = root.AssemblyLinearVelocity
			root.AssemblyLinearVelocity = Vector3.new(0, math.min(vel.Y, 0), 0)
		end
	end)
end

return DrainController
