--[[
	SpillManager (server) — toys that come OUT of a slime outside the Lab.

	  • SpillOnCatch: a Guardian caught you -> your unbanked toys (Catch.SpillFraction,
	    all of them by default) scatter around the catch spot for anyone to grab.
	  • SpitOut: you pressed Spit outside the Lab -> your biggest few toys fly
	    out in front of you, so you shrink (handy for squeezing into a hiding spot).

	Dropped toys are normal objects in the world's Objects folder, so anyone can
	absorb them (AbsorbManager). They last Spill.Lifetime seconds, then vanish.
	Model attributes for clients/AbsorbManager:
	  Spilled, SpillFrom (Vector3), SpawnedAt, ExpiresAt, NoPickupUntil,
	  OwnerId + OwnerUntil (the dropper can't instantly re-absorb them)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GuardianConfig = require(Shared.Config.GuardianConfig)
local ObjectFactory = require(Shared.ObjectFactory)
local TreasureConfig = require(Shared.Config.TreasureConfig)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local Remotes = require(Shared.Remotes)

local Server = script.Parent
local WorldManager = require(Server.WorldManager)
local AbsorbManager = require(Server.AbsorbManager)

local S = GuardianConfig.Spill
local C = GuardianConfig.Catch

local SpillManager = {}

local droppedEvent: RemoteEvent
local notifyEvent: RemoteEvent
local live: { [string]: { Model } } = {} -- [worldId] = dropped models, oldest first
local lastSpit: { [Player]: number } = {}
local rng = Random.new()

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include

local function scaleOf(worldId: string): number
	local def = WorldManager.GetDef(worldId)
	return if def then def.Scale else 1
end

local function slimeInfo(player: Player): (Vector3?, number, Vector3)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid then
		return nil, 0, Vector3.zAxis
	end
	local d = character:GetAttribute("PhysicalSize") or 3
	local ground = root.Position.Y - root.Size.Y / 2 - humanoid.HipHeight
	local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	return Vector3.new(root.Position.X, ground + d / 2, root.Position.Z), d, if look.Magnitude > 0.01 then look.Unit else Vector3.zAxis
end

-- A floor spot near `origin`: inside the room (no walls in between), on a flat surface
local function landingSpot(origin: Vector3, angle: number, dist: number): Vector3
	for try = 1, 6 do
		local a = angle + (if try == 1 then 0 else rng:NextNumber(-1, 1) * try * 0.4)
		local r = dist * (1 - (try - 1) * 0.12)
		local p = origin + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		local from = origin + Vector3.new(0, 1, 0)
		if workspace:Raycast(from, Vector3.new(p.X, from.Y, p.Z) - from, rayParams) == nil then
			local hit = workspace:Raycast(p + Vector3.new(0, 25, 0), Vector3.new(0, -120, 0), rayParams)
			if hit and hit.Normal.Y > 0.8 then
				return hit.Position
			end
		end
	end
	local hit = workspace:Raycast(origin + Vector3.new(0, 2, 0), Vector3.new(0, -120, 0), rayParams)
	return if hit then hit.Position else origin
end

local function track(worldId: string, model: Model)
	local list = live[worldId]
	if not list then
		list = {}
		live[worldId] = list
	end
	table.insert(list, model)
	-- lag guard: too many on the floor -> the oldest go first
	while #list > S.MaxPerWorld do
		local old = table.remove(list, 1)
		if old and old.Parent and not old:GetAttribute("AbsorbedBy") then
			old:Destroy()
		end
	end
end

local function untrack(worldId: string, model: Model)
	local list = live[worldId]
	local i = list and table.find(list, model)
	if i then
		table.remove(list, i)
	end
end

-- Put carried entries back into the world as real, absorbable objects.
-- angleFor(i) / distFor(i) pick where each one lands.
local function drop(player: Player, entries, origin: Vector3, angleFor: (number) -> number, distFor: (number) -> number, kind: string)
	local worldId = player:GetAttribute("World") or ""
	local world = WorldManager.GetWorld(worldId)
	if not world or #entries == 0 then
		return
	end
	rayParams.FilterDescendantsInstances = { world.Map }
	local now = workspace:GetServerTimeNow()
	for i, e in entries do
		local ok, model = pcall(ObjectFactory.Create, e.Id, scaleOf(e.World), Random.new(e.Seed))
		if ok then
			TreasureConfig.Apply(model, e.Rarity) -- spilled Treasures keep their rarity + glow
			if e.Mega then -- still MEGA: same value, same big size
				model:SetAttribute("Mega", true)
				model:SetAttribute("Value", e.Value)
				model:ScaleTo(EconomyConfig.Events.Mega.Scale)
				model:SetAttribute("Size", e.Size)
			end
			local spot = landingSpot(origin, angleFor(i), distFor(i))
			model:PivotTo(CFrame.new(spot) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
			model:SetAttribute("Seed", e.Seed)
			model:SetAttribute("World", e.World)
			model:SetAttribute("Spilled", true)
			model:SetAttribute("SpillFrom", origin)
			model:SetAttribute("SpawnedAt", now)
			model:SetAttribute("ExpiresAt", now + S.Lifetime)
			model:SetAttribute("NoPickupUntil", now + S.FlyTime)
			model:SetAttribute("OwnerId", player.UserId)
			model:SetAttribute("OwnerUntil", now + S.OwnerPickupDelay)
			model.Parent = world.Objects
			track(worldId, model)
			model.AncestryChanged:Connect(function(_, parent)
				if parent == nil then
					untrack(worldId, model)
				end
			end)
			task.delay(S.Lifetime, function()
				if model.Parent and not model:GetAttribute("AbsorbedBy") then
					model:Destroy() -- clients play a little "poof"
				end
			end)
		end
	end
	droppedEvent:FireAllClients(player, #entries, kind, origin)
end

-- Caught! Spill the unbanked toys around the catch spot. Returns how many hit the floor.
function SpillManager.SpillOnCatch(player: Player): number
	local center, d = slimeInfo(player)
	local carried = AbsorbManager.GetCarried(player)
	local lose = math.floor(#carried * C.SpillFraction + 0.5) -- how many toys you lose
	local count = math.min(lose, C.MaxSpill) -- how many of those land on the floor
	if not center or lose <= 0 then
		return 0
	end
	-- a random pick of the carried toys (not always the best or the worst)
	local pool = table.clone(carried)
	local entries = {}
	for i = 1, lose do
		local e = table.remove(pool, rng:NextInteger(1, #pool))
		local removed = AbsorbManager.RemoveCarried(player, e.Uid) -- shrinks the slime
		if removed and i <= count then
			table.insert(entries, removed) -- (past MaxSpill they're simply lost: lag guard)
		end
	end
	-- a bigger pile spreads out wider so it's not one huge clump
	local spread = S.ScatterMax + math.sqrt(#entries) * 2
	local spin = rng:NextNumber(0, math.pi * 2)
	drop(player, entries, center, function(i)
		return spin + i * 2.4 -- golden-angle-ish spread, so they don't clump
	end, function()
		return d / 2 + rng:NextNumber(S.ScatterMin, spread)
	end, "Spill")
	return #entries
end

-- Spit button outside the Lab: biggest toys first, out in front of you
function SpillManager.SpitOut(player: Player)
	local now = os.clock()
	if now - (lastSpit[player] or 0) < S.SpitCooldown or player:GetAttribute("Grabbed") then
		return
	end
	lastSpit[player] = now
	local center, d, look = slimeInfo(player)
	local carried = AbsorbManager.GetCarried(player)
	if not center then
		return
	end
	if #carried == 0 then
		notifyEvent:FireClient(player, "Your slime is empty! Go eat some toys 🍭", "warn")
		return
	end
	local sorted = table.clone(carried)
	table.sort(sorted, function(a, b)
		return a.Size > b.Size
	end)
	local count = math.clamp(math.ceil(#sorted * S.SpitFraction), 1, S.SpitMax)
	local entries = {}
	for i = 1, count do
		local removed = AbsorbManager.RemoveCarried(player, sorted[i].Uid)
		if removed then
			table.insert(entries, removed)
		end
	end
	local base = math.atan2(look.Z, look.X)
	local mouth = center + look * d * 0.45
	drop(player, entries, mouth, function(i)
		return base + (i - (count + 1) / 2) * 0.35 + rng:NextNumber(-0.1, 0.1)
	end, function()
		return d / 2 + rng:NextNumber(S.SpitMin, S.SpitFar)
	end, "Spit")
end

function SpillManager.Init()
	droppedEvent = Remotes.Get("Dropped")
	notifyEvent = Remotes.Get("Notify")
end

function SpillManager.Start()
	Players.PlayerRemoving:Connect(function(player)
		lastSpit[player] = nil
	end)
end

return SpillManager
