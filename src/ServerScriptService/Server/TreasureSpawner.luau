--[[
	TreasureSpawner (server) — puts Treasures into worlds.

	A Treasure is a normal object model (ObjectFactory) plus TreasureConfig.Apply,
	parented to the world's Objects folder, so absorbing, spilling and pads
	already work. Each rarity's challenge is hooked up here:
	  Rare, Epic, Mythic -> RunawayController (they run away; Mythics run to the Guardian)
	  Legendary -> Heavy (hold to slurp, HeavySlurpManager); it stays put
	  Mythic -> runs to the Guardian AND Heavy: touch it and it stops, then hold to slurp
	Spawn rules with Announce = true tell everyone when one shows up.
	Automatic spawning: TreasureConfig.Worlds[world].Spawning[rarity] = { Max, Interval },
	only while someone is in that world. Studio test command: /treasure <Rarity|all>.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TreasureConfig = require(Shared.Config.TreasureConfig)
local ObjectFactory = require(Shared.ObjectFactory)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local Remotes = require(Shared.Remotes)

local WorldManager = require(script.Parent.WorldManager)
local RunawayController = require(script.Parent.RunawayController)

local CHECK_EVERY = 1
local ANNOUNCE = {
	Legendary = "%s %s appeared in the %s! Find it and slurp it up!",
	Mythic = "%s %s appeared in the %s! Catch it before it reaches the Guardian, then slurp it!",
}

local TreasureSpawner = {}

local rng = Random.new()
local notifyEvent: RemoteEvent
local alive: { [string]: { [string]: { [Model]: true } } } = {} -- [world][rarity] = set of auto-spawned models
local lastSpawn: { [string]: number } = {} -- ["world/rarity"] = os.clock()

local function pick(list: { string }): string
	return list[rng:NextInteger(1, #list)]
end

-- Spawn one Treasure. objectId is optional (a random one from that world's
-- pool for the rarity). setup(model) runs just before it appears (EventManager's
-- Mega toys). Returns the model.
function TreasureSpawner.Spawn(worldId: string, rarity: string, cframe: CFrame, objectId: string?, setup: ((Model) -> ())?): Model?
	local world = WorldManager.GetWorld(worldId)
	local pools = TreasureConfig.Worlds[worldId]
	local id = objectId or (pools and pools[rarity] and pick(pools[rarity]))
	if not world or not id then
		return nil
	end
	local seed = rng:NextInteger(1, 2 ^ 30)
	local model = ObjectFactory.Create(id, world.Def.Scale, Random.new(seed))
	TreasureConfig.Apply(model, rarity)
	model:SetAttribute("Seed", seed)
	model:SetAttribute("World", worldId)
	model:SetAttribute("SpawnedAt", workspace:GetServerTimeNow()) -- client plays the pop-in
	model:PivotTo(cframe)
	-- hook up its challenge before it appears, so clients see it from the start
	local r = TreasureConfig.Get(rarity)
	if r.Challenge == "Heavy" then
		model:SetAttribute("Heavy", true) -- AbsorbManager skips it; HeavySlurpManager handles it
	end
	if r.Challenge == "Runaway" or r.Runs then
		RunawayController.Register(model)
	end
	if setup then
		setup(model)
	end
	model.Parent = world.Objects
	return model
end

local function hasPlayers(worldId: string): boolean
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("World") == worldId and not player:GetAttribute("AtLab") then
			return true
		end
	end
	return false
end

local function count(set: { [Model]: true }): number
	local n = 0
	for model in set do
		if model.Parent and not model:GetAttribute("AbsorbedBy") then
			n += 1
		else
			set[model] = nil
		end
	end
	return n
end

local function autoSpawn()
	local now = os.clock()
	for worldId, w in TreasureConfig.Worlds do
		if w.Spawning and WorldManager.GetWorld(worldId) and hasPlayers(worldId) then
			alive[worldId] = alive[worldId] or {}
			for rarity, rule in w.Spawning do
				local set = alive[worldId][rarity] or {}
				alive[worldId][rarity] = set
				local key = worldId .. "/" .. rarity
				if lastSpawn[key] == nil then
					-- the rare ones don't show up the second you walk in
					lastSpawn[key] = now - rule.Interval + (rule.FirstDelay or 0)
				end
				if count(set) < rule.Max and now - (lastSpawn[key] or -math.huge) >= rule.Interval then
					-- runaways start on the floor so kids can chase them; others can be anywhere
					local rc = TreasureConfig.Get(rarity)
					local floorOnly = rc.Challenge == "Runaway" or rc.Runs == true
					local pos = WorldManager.RandomFloorPoint(worldId, floorOnly)
					if pos then
						local model = TreasureSpawner.Spawn(worldId, rarity, CFrame.new(pos) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
						if model then
							set[model] = true
							lastSpawn[key] = now
							if rule.Announce and ANNOUNCE[rarity] then
								local r = TreasureConfig.Get(rarity)
								local def = EconomyConfig.Objects[model:GetAttribute("ObjectId")]
								local name = TreasureConfig.FullName(def and def.DisplayName or model.Name, rarity)
								local worldDef = WorldManager.GetDef(worldId)
								notifyEvent:FireAllClients(string.format(ANNOUNCE[rarity], r.Emoji or "", name, worldDef and worldDef.DisplayName or worldId), "good")
							end
						end
					end
				end
			end
		end
	end
end

function TreasureSpawner.Init()
	notifyEvent = Remotes.Get("Notify")
end

function TreasureSpawner.Start()
	task.spawn(function()
		while true do
			task.wait(CHECK_EVERY)
			autoSpawn()
		end
	end)
end

return TreasureSpawner
