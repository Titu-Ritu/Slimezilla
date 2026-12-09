--[[
	RunawayController (server) — Treasures that sprout legs and run (Rare, Epic, Mythic).
	Settings per rarity: TreasureConfig.RunawayFor(rarity).

	States (model attribute "RunState"; clients animate legs, giggles, puffs):
	  Idle     sitting still like any Treasure
	  Fleeing  a slime came within TriggerDistance: run away, zigzag, hop over
	           small things, and prefer heading toward cover
	           (Mythics instead run to the Guardian and dodge around her feet)
	  Tired    after TiredAfter seconds of running it slows down for a bit
	           (so every runaway is catchable, even by small or slow slimes)
	Nobody chasing within ChaseDistance for CalmTime -> back to Idle.

	Cheap steering instead of pathfinding: a few raycasts per tick to pick the
	clearest direction near the one it wants. Only runs in worlds with players.
	Catching = the normal absorb (AbsorbManager overlaps the moving hitbox).
	Chasing one is noisy: slimes within ChaseDistance get extra Attention.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TreasureConfig = require(Shared.Config.TreasureConfig)
local EconomyConfig = require(Shared.Config.EconomyConfig)

local Server = script.Parent
local WorldManager = require(Server.WorldManager)
local AttentionManager = require(Server.AttentionManager)

local Cfg = TreasureConfig.Runaway
local STEP_UP = 1.2 -- small ledges (rug edges) are just walked onto

local RunawayController = {}

local runners = {} -- [model] = state
local coverByWorld: { [string]: { Vector3 } } = {}
local rng = Random.new()

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function rotateY(v: Vector3, angle: number): Vector3
	local c, s = math.cos(angle), math.sin(angle)
	return Vector3.new(v.X * c - v.Z * s, 0, v.X * s + v.Z * c)
end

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

-- Cover = hiding spots roomy enough that slimes can follow it in
local function coverPoints(worldId: string, world): { Vector3 }
	local list = coverByWorld[worldId]
	if list then
		return list
	end
	list = {}
	for _, zone in CollectionService:GetTagged("HideSpot") do
		if zone:IsA("BasePart") and zone:IsDescendantOf(world.Folder) and (zone:GetAttribute("MaxSize") or 0) >= Cfg.CoverMinSize then
			table.insert(list, zone.Position)
		end
	end
	coverByWorld[worldId] = list
	return list
end

-- where the world's Guardian is standing (Mythics run to her)
local function guardianPosition(worldId: string): Vector3?
	local folder = workspace:FindFirstChild("Guardians")
	if not folder then
		return nil
	end
	for _, g in folder:GetChildren() do
		if g:IsA("Model") and g:GetAttribute("World") == worldId and g.PrimaryPart then
			return g.PrimaryPart.Position
		end
	end
	return nil
end

local function setState(r, state: string)
	if r.State ~= state then
		r.State = state
		r.Model:SetAttribute("RunState", state)
	end
end

-- ─── Steering ────────────────────────────────────────────────────────────────

-- "clear", "hop" (something low ahead) or "blocked" for a step in dir
local function probe(r, world, dir: Vector3, look: number): string
	local pos = r.Pos
	-- stay inside the world's play area
	local nextPos = pos + dir * look
	local localP = world.SpawnArea.CFrame:PointToObjectSpace(nextPos)
	local half = world.SpawnArea.Size / 2
	if math.abs(localP.X) > half.X - 2 or math.abs(localP.Z) > half.Z - 2 then
		return "blocked"
	end
	if workspace:Raycast(pos + Vector3.new(0, STEP_UP + 0.1, 0), dir * look, rayParams) == nil then
		return "clear"
	end
	if workspace:Raycast(pos + Vector3.new(0, r.Cfg.HopHeight + 0.3, 0), dir * look, rayParams) == nil then
		return "hop"
	end
	return "blocked"
end

local TRY_ANGLES = { 0, 0.5, -0.5, 1, -1, 1.6, -1.6, 2.3, -2.3, math.pi }

local function chooseDirection(r, world, desired: Vector3, speed: number): (Vector3?, boolean)
	local look = r.Radius + speed * 0.3 + 0.6
	local onGround = r.Vy == 0
	for _, a in TRY_ANGLES do
		local dir = rotateY(desired, a)
		local result = probe(r, world, dir, look)
		if result == "clear" then
			return dir, false
		elseif result == "hop" and onGround then
			return dir, true
		end
	end
	return nil, false
end

-- a fat ray (sphere) so it never drops into the gaps between floor planks
local function groundBelow(pos: Vector3, radius: number): number?
	local r = math.clamp(radius * 0.6, 0.3, 1.2)
	local hit = workspace:Spherecast(pos + Vector3.new(0, STEP_UP + r + 0.5, 0), r, Vector3.new(0, -80, 0), rayParams)
	return hit and hit.Position.Y
end

local function run(r, world, threat: Vector3, dt: number, now: number)
	local away = flat(r.Pos - threat)
	away = if away.Magnitude > 0.1 then away.Unit else rotateY(Vector3.xAxis, rng:NextNumber(0, math.pi * 2))
	local desired = away
	local c = r.Cfg

	local guardian = if c.Mode == "ToGuardian" then guardianPosition(r.World) else nil
	if guardian then
		-- Mythic: run to the Guardian, then dodge around her feet
		local toMom = flat(guardian - r.Pos)
		local dist = toMom.Magnitude
		if dist > c.GuardianStay then
			desired = (toMom.Unit * 1.4 + away * 0.5).Unit
		elseif dist > 0.1 then
			local around = Vector3.new(-toMom.Z, 0, toMom.X).Unit * (if r.Phase > 5 then 1 else -1)
			desired = (away * 0.6 + around).Unit
		end
	else
		-- prefer heading toward cover that isn't back past the slime
		local best, bestDist = nil, 70
		for _, p in coverPoints(r.World, world) do
			local to = flat(p - r.Pos)
			local dist = to.Magnitude
			if dist > 3 and dist < bestDist and to.Unit:Dot(away) > -0.1 then
				best, bestDist = to.Unit, dist
			end
		end
		if best then
			desired = (desired + best * c.CoverPull).Unit
		end
	end

	-- zigzag so it's fun (and a bit tricky) to chase
	desired = rotateY(desired, math.sin(now * c.ZigzagRate + r.Phase) * c.Zigzag)

	local speed = EconomyConfig.Slime.BaseWalkSpeed * c.SpeedRatio * (if r.State == "Tired" then c.TiredSpeed else 1)
	local dir, hop = chooseDirection(r, world, desired, speed)
	if not dir then
		return -- cornered: it trembles in place (easy catch!)
	end
	if hop then
		r.Vy = math.sqrt(2 * workspace.Gravity * (c.HopHeight + 0.5))
	end
	r.Pos += dir * speed * dt
	-- face where it runs (smoothly)
	local targetYaw = math.atan2(-dir.X, -dir.Z)
	local diff = (targetYaw - r.Yaw + math.pi) % (2 * math.pi) - math.pi
	r.Yaw += diff * math.min(1, dt * 12)
end

-- gravity + walking onto low ledges + falling off furniture
local function settle(r, dt: number)
	local ground = groundBelow(r.Pos, r.Radius)
	if not ground then
		return
	end
	if r.Vy == 0 and ground > r.Pos.Y and ground - r.Pos.Y <= STEP_UP then
		r.Pos = Vector3.new(r.Pos.X, ground, r.Pos.Z)
		return
	end
	if r.Vy ~= 0 or r.Pos.Y > ground + 0.01 then
		r.Vy -= workspace.Gravity * dt
		local y = r.Pos.Y + r.Vy * dt
		if y <= ground then
			y = ground
			r.Vy = 0
		end
		r.Pos = Vector3.new(r.Pos.X, y, r.Pos.Z)
	end
end

-- ─── Main loop ───────────────────────────────────────────────────────────────

local function step(dt: number)
	local now = os.clock()

	-- slimes per world, once per tick
	local slimes: { [string]: { { Player: Player, Center: Vector3, Radius: number } } } = {}
	for _, player in Players:GetPlayers() do
		local worldId = player:GetAttribute("World")
		if worldId and not player:GetAttribute("AtLab") and not player:GetAttribute("Grabbed") then
			local c, d = slimeCenter(player)
			if c then
				slimes[worldId] = slimes[worldId] or {}
				table.insert(slimes[worldId], { Player = player, Center = c, Radius = d / 2 })
			end
		end
	end

	for model, r in runners do
		if not model.Parent or model:GetAttribute("AbsorbedBy") then
			runners[model] = nil
			continue
		end
		local world = WorldManager.GetWorld(r.World)
		local here = slimes[r.World]
		if not world or not here then
			setState(r, "Idle") -- nobody around: rest (and save the CPU)
			continue
		end
		rayParams.FilterDescendantsInstances = { world.Map }

		-- the closest slime (edge distance)
		local threat, threatDist = nil, math.huge
		for _, s in here do
			local dist = flat(s.Center - r.Pos).Magnitude - s.Radius - r.Radius
			if dist < threatDist then
				threat, threatDist = s, dist
			end
		end

		if r.State == "Idle" then
			if threat and threatDist < r.Cfg.TriggerDistance then
				setState(r, "Fleeing")
				r.RunStart, r.LastChased = now, now
			end
		else
			if threat and threatDist < r.Cfg.ChaseDistance then
				r.LastChased = now
				-- chasing a runaway is noisy
				for _, s in here do
					if flat(s.Center - r.Pos).Magnitude - s.Radius < r.Cfg.ChaseDistance then
						AttentionManager.Add(s.Player, r.Cfg.NoisePerSecond * dt * AttentionManager.NoiseMult(s.Player))
					end
				end
			end
			if now - r.LastChased > r.Cfg.CalmTime then
				setState(r, "Idle")
			elseif r.State == "Fleeing" and now - r.RunStart > r.Cfg.TiredAfter then
				setState(r, "Tired")
				r.TiredUntil = now + r.Cfg.TiredTime
			elseif r.State == "Tired" and now > r.TiredUntil then
				setState(r, "Fleeing")
				r.RunStart = now
			end
			-- Heavy runners (Mythics): a slime big enough to slurp it that catches up and
			-- touches it pins it in place, so they can hold Slurp. Let go and it runs again.
			if model:GetAttribute("Heavy") and threat and threatDist <= TreasureConfig.Heavy.Reach + 0.5 then
				local size = threat.Player:GetAttribute("SlimeSize") or 0
				if (model:GetAttribute("Size") or math.huge) < size * EconomyConfig.Absorb.SizeRatio then
					r.CaughtUntil = now + 0.8
				end
			end
			if model:GetAttribute("SlurpedBy") or (r.CaughtUntil and now < r.CaughtUntil) then
				r.LastChased = now -- pinned while someone touches it / holds Slurp on it
				if r.State ~= "Caught" then
					setState(r, "Caught")
				end
			elseif r.State == "Caught" then
				setState(r, "Fleeing") -- got away! a fresh burst of running
				r.RunStart = now
			elseif r.State ~= "Idle" and threat then
				run(r, world, threat.Center, dt, now)
			end
		end

		local before = r.Pos
		settle(r, dt)
		if r.State ~= "Idle" or r.Pos ~= before or r.Moved then
			r.Moved = r.State ~= "Idle"
			model:PivotTo(CFrame.new(r.Pos) * CFrame.Angles(0, r.Yaw, 0))
		end
	end
end

-- ─── API ─────────────────────────────────────────────────────────────────────

-- Make a Treasure a runaway (TreasureSpawner calls this before parenting it).
function RunawayController.Register(model: Model)
	local pivot = model:GetPivot()
	local _, yaw = pivot:ToEulerAnglesYXZ()
	local r = {
		Model = model,
		Cfg = TreasureConfig.RunawayFor(model:GetAttribute("Rarity"), model:GetAttribute("World")), -- Rare / Epic / Mythic settings, faster in later worlds
		World = model:GetAttribute("World") or "",
		Pos = pivot.Position,
		Yaw = yaw,
		Vy = 0,
		Radius = (model:GetAttribute("PhysicalSize") or 2) / 2,
		State = "",
		RunStart = 0,
		LastChased = 0,
		TiredUntil = 0,
		Phase = rng:NextNumber(0, 10),
	}
	model:SetAttribute("Runaway", true)
	setState(r, "Idle")
	runners[model] = r
end

function RunawayController.Count(worldId: string): number
	local n = 0
	for _, r in runners do
		if r.World == worldId then
			n += 1
		end
	end
	return n
end

function RunawayController.Init() end

function RunawayController.Start()
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= Cfg.Tick then
			local stepDt = math.min(acc, 0.2)
			acc = 0
			step(stepDt)
		end
	end)
end

return RunawayController
