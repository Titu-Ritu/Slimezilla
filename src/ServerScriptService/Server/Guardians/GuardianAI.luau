--[[
	GuardianAI (server) — one shared state machine that runs every world's Guardian.
	Per-Guardian looks and quirks live in Behaviors/<Name> (e.g. Behaviors/Mom).

	States (shown to clients via the model attribute "State"):
	  Patrol    walk the world's GuardianPatrol points, pausing to look around
	  Alerted   only if AlertTime > 0: stop, turn, "!" first (default 0 = she charges right away)
	  Chasing   chase the closest alerted player (pathfinding; direct when clear)
	  Searching lost sight for LoseSightTime: go to the last seen spot, look around
	  GivingUp  "huh?" — then targets get a grace window and the meter eases to 55
	  Caught    she got someone: they spill ALL their unbanked toys, get stuck on
	          the nozzle, then get flung back to their Lab (spawn protection after)

	Hiding spots are fully safe: the moment a target is Hidden she drops them
	(with the escape grace window) and goes for the closest slime she can see,
	alerted or not. Nobody visible -> "huh?" and back to Patrol.

	Fairness rules (all numbers in GuardianConfig):
	  • small slimes are a bit faster than her (speed curve)   • chases end after ChaseMaxTime
	  • after escaping, GraceTime seconds where she won't re-notice you
	  • the AI only runs when someone is actually in that world

	Model attributes for clients: State, TargetUserId, World, DisplayName, Emoji,
	VacuumRange, VacuumPull.
]]

local Players = game:GetService("Players")
local PathfindingService = game:GetService("PathfindingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GuardianConfig = require(Shared.Config.GuardianConfig)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local Remotes = require(Shared.Remotes)

local Server = script.Parent.Parent
local WorldManager = require(Server.WorldManager)
local AttentionManager = require(Server.AttentionManager)
local LabManager = require(Server.LabManager)
local SlimeManager = require(Server.SlimeManager)
local SpillManager = require(Server.SpillManager)
local Behaviors = script.Parent:WaitForChild("Behaviors")
local MeshRig = require(Behaviors:WaitForChild("MeshRig"))

local Chase = GuardianConfig.Chase
local CatchCfg = GuardianConfig.Catch

local GuardianAI = {}

local guardians = {} -- [worldId] = Guardian
local guardiansFolder: Folder
local notifyEvent: RemoteEvent
local popupEvent: RemoteEvent

-- ─── Guardian object ─────────────────────────────────────────────────────────

local Guardian = {}
Guardian.__index = Guardian

local function slimeCenter(player: Player): (Vector3?, number)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid then
		return nil, 0
	end
	local d = character:GetAttribute("PhysicalSize") or 3
	local ground = root.Position.Y - root.Size.Y / 2 - humanoid.HipHeight
	return Vector3.new(root.Position.X, ground + d / 2, root.Position.Z), d
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

function Guardian.new(worldId: string, cfg, world)
	local self = setmetatable({}, Guardian)
	self.WorldId = worldId
	self.Cfg = cfg
	self.World = world
	self.Behavior = require(Behaviors:WaitForChild(cfg.Behavior))

	local patrolFolder = world.Folder:WaitForChild("GuardianPatrol")
	local points = patrolFolder:GetChildren()
	table.sort(points, function(a, b)
		return (tonumber(string.match(a.Name, "%d+")) or 0) < (tonumber(string.match(b.Name, "%d+")) or 0)
	end)
	self.Patrol = {}
	for _, p in points do
		table.insert(self.Patrol, (p :: BasePart).Position - Vector3.new(0, 0.5, 0))
	end
	self.PatrolIndex = 1

	local start = self.Patrol[1] + Vector3.new(0, self.Behavior.RootHeight, 0)
	-- the detailed 3D model if it has one (Behaviors/MeshRig), else the shape-built one
	local okMesh, meshModel = pcall(MeshRig.Build, cfg.Behavior, self.Behavior, CFrame.new(start))
	if not okMesh then
		warn("MeshRig failed for " .. cfg.Behavior .. ": " .. tostring(meshModel))
	end
	local model = (okMesh and meshModel) or self.Behavior.Build(CFrame.new(start))
	model.Name = cfg.DisplayName
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- the whole rig streams in together (clients animate its joints)
	model:SetAttribute("World", worldId)
	model:SetAttribute("DisplayName", cfg.DisplayName)
	model:SetAttribute("Emoji", cfg.Emoji)
	model:SetAttribute("Behavior", cfg.Behavior) -- clients pick the animation style from this
	model:SetAttribute("VacuumRange", cfg.VacuumRange or 0)
	model:SetAttribute("VacuumPull", cfg.VacuumPull or 0)
	model.Parent = guardiansFolder
	self.Model = model
	self.Root = model.PrimaryPart :: BasePart
	self.Humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	self.Nozzle = model:FindFirstChild("Nozzle", true) :: BasePart?
	self.Root:SetNetworkOwner(nil) -- the server simulates her, always

	-- plan paths for the Guardian's REAL width (its collision box), so it never
	-- gets sent through a gap it can't fit through
	local rs = self.Behavior.RootSize
	self.AgentRadius = math.max(self.Behavior.AgentRadius, math.sqrt((rs.X / 2) ^ 2 + (rs.Z / 2) ^ 2) + 0.5)
	self.Path = PathfindingService:CreatePath({
		AgentRadius = self.AgentRadius,
		AgentHeight = self.Behavior.AgentHeight,
		AgentCanJump = false,
		WaypointSpacing = 6,
	})
	self.PathTime = 0
	self.Waypoints = nil

	self.Targets = {} -- [Player] = true
	self.Target = nil :: Player?
	self.LastSeen = 0
	self.LastSeenPos = start
	self.ChaseStart = 0
	self.PauseUntil = 0

	self.SightParams = RaycastParams.new()
	self.SightParams.FilterType = Enum.RaycastFilterType.Include
	self.SightParams.FilterDescendantsInstances = { world.Map }

	-- the Helicopter and the Black Hole really fly (see SetupFlight)
	self.Flying = model:GetAttribute("Flying") == true or cfg.Behavior == "Helicopter" or cfg.Behavior == "BlackHole"
	if self.Flying then
		self:SetupFlight(start)
	end
	self.StuckTime = 0

	self:SetState("Patrol")
	return self
end

-- ─── Flying Guardians ────────────────────────────────────────────────────────
-- Flyers don't walk: no collisions, no pathfinding. Physics movers steer the
-- root (so it moves smoothly for everyone) at cruising height, and they look
-- ahead and rise over rooftops / rocks / hills, then sink back down.
function Guardian:SetupFlight(start: Vector3)
	local root = self.Root
	root.CanCollide = false
	self.Humanoid.PlatformStand = true -- the Humanoid stops walking/hovering it
	local att = Instance.new("Attachment")
	att.Name = "FlyAttachment"
	att.Parent = root
	local align = Instance.new("AlignPosition")
	align.Name = "Fly"
	align.Mode = Enum.PositionAlignmentMode.OneAttachment
	align.Attachment0 = att
	align.MaxForce = math.huge
	align.MaxVelocity = 20
	align.Responsiveness = 35
	align.Position = start
	align.Parent = root
	local turn = Instance.new("AlignOrientation")
	turn.Name = "FlyTurn"
	turn.Mode = Enum.OrientationAlignmentMode.OneAttachment
	turn.Attachment0 = att
	turn.MaxTorque = math.huge
	turn.Responsiveness = 12
	turn.CFrame = CFrame.new()
	turn.Parent = root
	self.FlyAlign, self.FlyTurn = align, turn
	self.FlyBaseY = start.Y -- normal cruising height
end

-- highest surface of the map below this point (-inf if nothing)
function Guardian:SurfaceY(p: Vector3): number
	local hit = workspace:Raycast(Vector3.new(p.X, self.FlyBaseY + 400, p.Z), Vector3.new(0, -900, 0), self.SightParams)
	return if hit then hit.Position.Y else -math.huge
end

function Guardian:FlyToward(goal: Vector3, speed: number)
	local pos = self.Root.Position
	local d = flat(goal - pos)
	local dist = d.Magnitude
	local dir = if dist > 0.1 then d.Unit else Vector3.zero
	-- rise early for anything just ahead
	local ahead = pos + dir * math.min(dist, 14 + speed * 0.6)
	local y = math.max(self.FlyBaseY, math.max(self:SurfaceY(pos), self:SurfaceY(ahead)) + self.Behavior.RootHeight)
	local step = math.min(dist, speed * 1.5)
	self.FlyAlign.MaxVelocity = speed + 25 -- a little extra so climbing doesn't slow it down
	self.FlyAlign.Position = Vector3.new(pos.X + dir.X * step, y, pos.Z + dir.Z * step)
	if dist > 0.5 then
		self.FlyTurn.CFrame = CFrame.lookAt(Vector3.zero, dir)
	end
end

-- ─── Getting unstuck (walkers) ───────────────────────────────────────────────
-- Trying to move but not moving for a second: re-plan the path and jump.
-- Still stuck after 3 s: hop to the next point on its path (or the patrol point
-- nearest to where it's going).
function Guardian:CheckStuck()
	local busy = self.State == "Caught" or self.State == "GivingUp" or self.State == "Alerted"
	if self.Flying or not self.MoveGoal or busy then
		self.StuckTime = 0
		self.StuckRef = nil
		return
	end
	-- real progress over the last second (pushing into a wall still shows speed)
	local now = os.clock()
	local here = self.Root.Position
	if not self.StuckRef then
		self.StuckRef, self.StuckRefTime = here, now
		return
	end
	if now - self.StuckRefTime < 1 then
		return
	end
	local progress = flat(here - self.StuckRef).Magnitude
	local span = now - self.StuckRefTime
	self.StuckRef, self.StuckRefTime = here, now
	local far = flat(self.MoveGoal - self:Ground()).Magnitude > 6
	if far and progress < 2 and self.Humanoid.WalkSpeed > 0 then
		self.StuckTime += span
	else
		self.StuckTime = 0
		self.TriedJump = false
		return
	end
	if self.StuckTime >= 1 and not self.TriedJump then
		self.TriedJump = true
		self.Waypoints = nil
		self.PathTime = 0
		self.Humanoid.Jump = true
	elseif self.StuckTime >= 3 then
		self.StuckTime = 0
		self.TriedJump = false
		local wp = self.Waypoints and self.Waypoints[self.WaypointIndex]
		local spot = if wp then wp.Position else nil
		if not spot then
			local best = math.huge
			for _, p in self.Patrol do
				local dd = flat(p - self.MoveGoal).Magnitude
				if dd < best then
					best, spot = dd, p
				end
			end
		end
		if spot then
			local look = self.Root.CFrame.LookVector
			self.Model:PivotTo(CFrame.lookAt(spot + Vector3.new(0, self.Behavior.RootHeight + 1, 0), spot + Vector3.new(look.X, self.Behavior.RootHeight + 1, look.Z)))
		end
		self.Waypoints = nil
		self.StuckRef = nil
	end
end

function Guardian:SetState(state: string, target: Player?)
	self.State = state
	self.StateStart = os.clock()
	self.Target = target
	-- target first: clients react to State changes and need to know who it's about
	self.Model:SetAttribute("TargetUserId", if target then target.UserId else 0)
	self.Model:SetAttribute("State", state)
end

-- floor position under the root (pathfinding wants ground points)
function Guardian:Ground(): Vector3
	return self.Root.Position - Vector3.new(0, self.Behavior.RootHeight, 0)
end

function Guardian:EyePosition(): Vector3
	return self.Root.Position + Vector3.new(0, self.Behavior.EyeHeight or 9, 0)
end

function Guardian:CanSee(player: Player): boolean
	if player:GetAttribute("Hidden") then
		return false -- hiding spots (piece 4)
	end
	local center = slimeCenter(player)
	if not center then
		return false
	end
	local from = self:EyePosition()
	return workspace:Raycast(from, center - from, self.SightParams) == nil
end

function Guardian:ClearPath(goal: Vector3): boolean
	-- straight walk possible? sweep a ball as wide as the Guardian (a thin ray
	-- would let a big Guardian walk into gaps it can't fit through)
	local r = math.min(self.AgentRadius * 0.9, 14)
	local from = self:Ground() + Vector3.new(0, r + 2, 0)
	local to = Vector3.new(goal.X, from.Y, goal.Z)
	return workspace:Spherecast(from, r, to - from, self.SightParams) == nil
end

function Guardian:MoveToward(goal: Vector3, speed: number)
	self.MoveGoal = goal
	if self.Flying then
		self:FlyToward(goal, speed)
		return
	end
	self.Humanoid.WalkSpeed = speed
	local ground = self:Ground()
	local goalGround = Vector3.new(goal.X, ground.Y, goal.Z)
	if (flat(goalGround - ground)).Magnitude < Chase.DirectChaseRange and self:ClearPath(goalGround) then
		self.Waypoints = nil
		self.Humanoid:MoveTo(goalGround)
		return
	end
	local now = os.clock()
	if not self.Waypoints or now - self.PathTime > Chase.PathRecompute then
		self.PathTime = now
		local ok = pcall(function()
			self.Path:ComputeAsync(ground, goalGround)
		end)
		if ok and self.Path.Status == Enum.PathStatus.Success then
			self.Waypoints = self.Path:GetWaypoints()
			self.WaypointIndex = math.min(2, #self.Waypoints)
		else
			self.Waypoints = nil
			self.Humanoid:MoveTo(goalGround) -- best effort
			return
		end
	end
	local wps = self.Waypoints
	while self.WaypointIndex <= #wps and flat(wps[self.WaypointIndex].Position - ground).Magnitude < 4 do
		self.WaypointIndex += 1
	end
	local wp = wps[self.WaypointIndex]
	self.Humanoid:MoveTo(if wp then wp.Position else goalGround)
end

function Guardian:Stop()
	self.Waypoints = nil
	self.MoveGoal = nil
	if self.Flying then
		local p = self.Root.Position
		self.FlyAlign.Position = Vector3.new(p.X, math.max(self.FlyBaseY, self:SurfaceY(p) + self.Behavior.RootHeight), p.Z) -- hover here
		return
	end
	self.Humanoid:MoveTo(self:Ground())
end

function Guardian:Face(pos: Vector3)
	local p = self.Root.Position
	local look = flat(pos - p)
	if look.Magnitude > 0.1 then
		if self.Flying then
			self.FlyTurn.CFrame = CFrame.lookAt(Vector3.zero, look.Unit)
		else
			self.Root.CFrame = CFrame.lookAt(p, p + look)
		end
	end
end

-- She spotted someone: a short "!" (AlertTime) or, with AlertTime 0, straight into the chase
function Guardian:Alert(player: Player)
	if (self.Cfg.AlertTime or 0) > 0 then
		self:SetState("Alerted", player)
		return
	end
	local now = os.clock()
	self.ChaseStart = now
	self.LastSeen = now
	self:SetState("Chasing", player)
end

function Guardian:AddTarget(player: Player)
	self.Targets[player] = true
end

-- who is still a valid target? (left the world, went home, left the game...)
function Guardian:PruneTargets(): boolean
	local lostCurrentToHome = false
	for player in self.Targets do
		local valid = player.Parent ~= nil
			and player:GetAttribute("World") == self.WorldId
			and not player:GetAttribute("AtLab")
			and slimeCenter(player) ~= nil
		if not valid then
			self.Targets[player] = nil
			if player == self.Target and player:GetAttribute("AtLab") then
				lostCurrentToHome = true
			end
		end
	end
	return lostCurrentToHome
end

function Guardian:ClosestTarget(): Player?
	local best, bestDist = nil, math.huge
	local here = self.Root.Position
	for player in self.Targets do
		local c = slimeCenter(player)
		if c then
			local d = flat(c - here).Magnitude
			if d < bestDist then
				best, bestDist = player, d
			end
		end
	end
	return best
end

-- Game ending moments for a target, kept kind: grace window + meter eased down
local function release(player: Player, cfg)
	AttentionManager.ClearAlert(player)
	AttentionManager.Add(player, cfg.AfterEscapeAttention - AttentionManager.Get(player))
	AttentionManager.SetGrace(player, cfg.GraceTime)
	popupEvent:FireClient(player, "Escaped", cfg.DisplayName) -- big "ESCAPED!"
end

function Guardian:GiveUp()
	for player in self.Targets do
		release(player, self.Cfg)
	end
	table.clear(self.Targets)
	self:Stop()
	self:SetState("GivingUp")
end

local function isProtected(player: Player): boolean
	return (player:GetAttribute("ProtectedUntil") or 0) > workspace:GetServerTimeNow()
end

-- The funny part: stuck on the nozzle, wiggle wiggle... YEET back to the Lab.
-- Clients animate it from the Grab* attributes; the server just holds you still.
local function grabAndFling(player: Player, nozzle: Vector3, cfg, spilled: number)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local now = workspace:GetServerTimeNow()
	local total = CatchCfg.GrabTime + CatchCfg.FlingTime
	player:SetAttribute("ProtectedUntil", now + total + CatchCfg.ProtectTime)
	player:SetAttribute("GrabFrom", nozzle)
	player:SetAttribute("GrabStart", now)
	player:SetAttribute("Grabbed", true)
	if humanoid then
		humanoid.WalkSpeed = 0
		humanoid.JumpPower = 0
	end
	task.delay(total, function()
		player:SetAttribute("Grabbed", nil)
		player:SetAttribute("GrabStart", nil)
		player:SetAttribute("GrabFrom", nil)
		if not player.Parent then
			return
		end
		if character and character.Parent then
			SlimeManager.SetSize(player, SlimeManager.GetSize(player)) -- walk + jump back
		end
		LabManager.SendHome(player, CatchCfg.DropHeight)
		local text = if spilled > 0
			then string.format("%s caught you! All %d toy%s spilled on the floor — hurry back before someone grabs them! ⏱️", cfg.DisplayName, spilled, if spilled == 1 then "" else "s")
			else cfg.DisplayName .. " caught you! Back to the Lab 🧹"
		notifyEvent:FireClient(player, text, "warn")
	end)
end

function Guardian:Catch(player: Player)
	self.Targets[player] = nil
	AttentionManager.Reset(player)
	local nozzle = if self.Nozzle then self.Nozzle.Position else self.Root.Position
	local spilled = SpillManager.SpillOnCatch(player) -- ALL your UNBANKED toys spill out; pads + money are safe
	grabAndFling(player, nozzle, self.Cfg, spilled)
	self:Stop()
	self:SetState("Caught", player)
end

function Guardian:ChaseSpeed(player: Player): number
	-- Based on the slime's SIZE, not its current WalkSpeed (draining sets that to 0)
	local character = player.Character
	local slime = EconomyConfig.Slime
	local d = (character and character:GetAttribute("PhysicalSize")) or slime.StartSize
	local doublings = math.log(math.max(d, 0.01) / slime.StartSize, 2)
	local walk = math.max(10, slime.BaseWalkSpeed + slime.WalkSpeedPerDoubling * doublings) -- same formula as SlimeManager
	return walk * GuardianConfig.ChaseSpeedRatio(math.max(0, doublings)) * (self.Cfg.SpeedMult or 1)
end

function Guardian:TryCatch(player: Player): boolean
	if player:GetAttribute("Hidden") or player:GetAttribute("Grabbed") or isProtected(player) then
		return false -- a hidden (or protected) slime is safe, even right under her nose
	end
	local center, d = slimeCenter(player)
	if not center then
		return false
	end
	local radius = d / 2
	local nozzle = if self.Nozzle then self.Nozzle.Position else self.Root.Position
	local nearNozzle = (center - nozzle).Magnitude - radius <= self.Cfg.CatchReach
	local bumped = flat(center - self.Root.Position).Magnitude - radius <= self.Behavior.AgentRadius
		and math.abs(center.Y - self:Ground().Y) < self.Behavior.AgentHeight
	if nearNozzle or bumped then
		self:Catch(player)
		return true
	end
	return false
end

-- Hiding spots are safe: drop hidden targets right away (they get the escape grace)
function Guardian:DropHidden(): boolean
	local dropped = false
	for player in self.Targets do
		if player:GetAttribute("Hidden") then
			self.Targets[player] = nil
			release(player, self.Cfg)
			dropped = true
		end
	end
	return dropped
end

-- The closest slime she can see right now (anyone in her world, alerted or not)
function Guardian:FindVisibleSlime(): Player?
	local best, bestDist = nil, self.Cfg.SightRange
	local here = self.Root.Position
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("World") == self.WorldId
			and not player:GetAttribute("AtLab")
			and not player:GetAttribute("Hidden")
			and not player:GetAttribute("Grabbed")
			and not isProtected(player)
		then
			local c = slimeCenter(player)
			local dist = c and flat(c - here).Magnitude
			if dist and dist < bestDist and self:CanSee(player) then
				best, bestDist = player, dist
			end
		end
	end
	return best
end

-- Patrolling: anyone she can see in front of her (not hidden) gets noticed
-- little by little — their Attention fills while they stay in her view
function Guardian:Spot(dt: number)
	local range = self.Cfg.SpotRange or 0
	if range <= 0 then
		return
	end
	local here = self.Root.Position
	local look = flat(self.Root.CFrame.LookVector)
	look = if look.Magnitude > 0.01 then look.Unit else Vector3.zAxis
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("World") == self.WorldId
			and not player:GetAttribute("AtLab")
			and not player:GetAttribute("Hidden")
			and not player:GetAttribute("Grabbed")
			and not isProtected(player)
		then
			local c, d = slimeCenter(player)
			if c then
				local to = flat(c - here)
				local dist = to.Magnitude - (d or 0) / 2
				if dist < range and (dist < 6 or to.Unit:Dot(look) > 0.35) and self:CanSee(player) then
					-- closer = noticed faster
					local closeness = 1.5 - math.clamp(dist / range, 0, 1)
					AttentionManager.Add(player, (self.Cfg.SpotFill or 0) * closeness * dt * (player:GetAttribute("StealthMult") or 1)) -- 🥷 Stealth
				end
			end
		end
	end
end

function Guardian:HasPlayersInWorld(): boolean
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("World") == self.WorldId and not player:GetAttribute("AtLab") then
			return true
		end
	end
	return false
end

-- ─── The state machine ───────────────────────────────────────────────────────

function Guardian:Step()
	local now = os.clock()
	local cfg = self.Cfg
	self:CheckStuck()
	local elapsed = now - self.StateStart
	local escapedHome = self:PruneTargets()

	-- someone dove into a hiding spot: drop them, and go for another slime if she sees one
	local hunting = self.State == "Alerted" or self.State == "Chasing" or self.State == "Searching"
	if hunting and self:DropHidden() and not next(self.Targets) then
		local other = self:FindVisibleSlime()
		self:Stop()
		if other then
			self:AddTarget(other)
			AttentionManager.Add(other, GuardianConfig.Attention.Max - AttentionManager.Get(other)) -- meter shows it
			self:Alert(other)
		else
			self:SetState("GivingUp")
		end
		return
	end

	if self.State == "Patrol" then
		local t = self:ClosestTarget()
		if t then
			self:Stop()
			self:Alert(t)
			return
		end
		if not self:HasPlayersInWorld() then
			self:Stop() -- nobody here: rest and save the CPU
			return
		end
		self:Spot(Chase.AITick) -- also while she stops to look around
		if now < self.PauseUntil then
			return
		end
		local goal = self.Patrol[self.PatrolIndex]
		if flat(goal - self:Ground()).Magnitude < 5 then
			self.PatrolIndex = self.PatrolIndex % #self.Patrol + 1
			self.PauseUntil = now + cfg.PatrolPause
			self:Stop()
		else
			self:MoveToward(goal, cfg.PatrolSpeed)
		end

	elseif self.State == "Alerted" then
		local t = self.Target
		if not t or not self.Targets[t] then
			t = self:ClosestTarget()
			if not t then
				self:SetState("Patrol")
				return
			end
			self.Target = t
		end
		local c = slimeCenter(t)
		if c then
			self:Face(c)
		end
		if elapsed >= cfg.AlertTime then
			self.ChaseStart = now
			self.LastSeen = now
			self:SetState("Chasing", t)
		end

	elseif self.State == "Chasing" then
		if escapedHome and not next(self.Targets) then
			self:GiveUp() -- they made it home!
			return
		end
		local t = self:ClosestTarget()
		if not t then
			self:GiveUp()
			return
		end
		if t ~= self.Target then
			self:SetState("Chasing", t) -- switch to whoever is closest
			self.StateStart = self.ChaseStart
		end
		local c = slimeCenter(t)
		if not c then
			return
		end
		if self:CanSee(t) then
			self.LastSeen = now
			self.LastSeenPos = c
		end
		if self:TryCatch(t) then
			return
		end
		if now - self.ChaseStart > cfg.ChaseMaxTime then
			self:GiveUp()
		elseif now - self.LastSeen > cfg.LoseSightTime then
			self:SetState("Searching", t)
		else
			-- chase where she last saw you (so hiding really works)
			local goal = if now - self.LastSeen < 0.3 then c else self.LastSeenPos
			self:MoveToward(goal, self:ChaseSpeed(t))
		end

	elseif self.State == "Searching" then
		-- spotted again?
		for player in self.Targets do
			local c = slimeCenter(player)
			if c and flat(c - self.Root.Position).Magnitude < cfg.SightRange and self:CanSee(player) then
				self.LastSeen = now
				self:SetState("Chasing", player)
				return
			end
		end
		if not next(self.Targets) or elapsed > cfg.SearchTime then
			self:GiveUp()
			return
		end
		if flat(self.LastSeenPos - self:Ground()).Magnitude > 5 then
			self:MoveToward(self.LastSeenPos, cfg.PatrolSpeed * 1.3)
		else
			self:Stop()
		end

	elseif self.State == "GivingUp" then
		if elapsed >= cfg.GiveUpTime then
			self:SetState("Patrol")
		end

	elseif self.State == "Caught" then
		if elapsed >= cfg.CaughtTime then
			local t = self:ClosestTarget()
			if t then
				self.ChaseStart = os.clock()
				self.LastSeen = os.clock()
				self:SetState("Chasing", t)
			else
				self:SetState("Patrol")
			end
		end
	end
end

-- ─── Module ──────────────────────────────────────────────────────────────────

function GuardianAI.GetGuardian(worldId: string)
	return guardians[worldId]
end

-- Is this player currently being chased by any Guardian? (Drain Home uses this)
function GuardianAI.IsChased(player: Player): boolean
	for _, g in guardians do
		if g.Targets[player] and (g.State == "Alerted" or g.State == "Chasing" or g.State == "Searching") then
			return true
		end
	end
	return false
end

function GuardianAI.Init()
	notifyEvent = Remotes.Get("Notify")
	popupEvent = Remotes.Get("BigPopup")
	guardiansFolder = Instance.new("Folder")
	guardiansFolder.Name = "Guardians"
	guardiansFolder.Parent = workspace
end

function GuardianAI.Start()
	for worldId, cfg in GuardianConfig.Guardians do
		local world = WorldManager.GetWorld(worldId)
		if world and cfg.Behavior and Behaviors:FindFirstChild(cfg.Behavior) then
			guardians[worldId] = Guardian.new(worldId, cfg, world)
		end
	end

	AttentionManager.Alerted:Connect(function(player)
		local g = guardians[player:GetAttribute("World") or ""]
		if g then
			g:AddTarget(player)
		end
	end)

	task.spawn(function()
		while true do
			task.wait(Chase.AITick)
			for _, g in guardians do
				local ok, err = pcall(g.Step, g)
				if not ok then
					warn("[GuardianAI] " .. g.WorldId .. ": " .. tostring(err))
				end
			end
			-- tell each player whether they're being chased (locks the Home button)
			for _, player in Players:GetPlayers() do
				local chased = GuardianAI.IsChased(player)
				if player:GetAttribute("Chased") ~= chased then
					player:SetAttribute("Chased", chased)
				end
				-- safety net: meter is at "alert" but no Guardian is after them
				-- (e.g. it hit 100 during a teleport) -> she notices them now
				local g = guardians[player:GetAttribute("World") or ""]
				if g and player:GetAttribute("AttentionAlert") and not g.Targets[player]
					and not player:GetAttribute("AtLab") and not player:GetAttribute("Hidden")
					and not player:GetAttribute("Grabbed") and not isProtected(player)
				then
					g:AddTarget(player)
				end
			end
		end
	end)
end

return GuardianAI
