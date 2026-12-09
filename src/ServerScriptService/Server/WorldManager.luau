--[[
	WorldManager (server) — builds world maps and keeps them stocked with objects.

	Workspace.Worlds.<WorldId>
	  Map            (Model)  the scenery; parts with attribute Spawnable=true get objects
	  SpawnLocation           where players appear
	  SpawnArea      (Part)   invisible box above the map; spawns raycast down from it
	  Objects        (Folder) live absorbable objects (created here)

	Player attribute "World" = which world the player is in (client lighting reads it).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EconomyConfig = require(Shared.Config.EconomyConfig)
local ObjectFactory = require(Shared.ObjectFactory)

local WorldBuilders = script.Parent:WaitForChild("Worlds")

local WorldManager = {}

type WorldState = {
	Def: any,
	Folder: Folder,
	Map: Model,
	SpawnArea: BasePart,
	Spawn: BasePart?,
	Objects: Folder,
	Pool: { { Id: string, Weight: number } },
	Live: { [Model]: { Pos: Vector3, Radius: number } },
	Count: number,
	Settings: any,
	Rng: Random,
}

local worlds: { [string]: WorldState } = {}
local worldDefs: { [string]: any } = {}

for _, def in EconomyConfig.Worlds do
	worldDefs[def.Id] = def
end

function WorldManager.GetDef(worldId: string)
	return worldDefs[worldId]
end

function WorldManager.GetWorld(worldId: string): WorldState?
	return worlds[worldId]
end

local function ensureAssetFolders()
	-- Empty folders showing exactly where custom models go (see README)
	local assets = ReplicatedStorage:FindFirstChild("Assets") or Instance.new("Folder")
	assets.Name = "Assets"
	assets.Parent = ReplicatedStorage
	local objects = assets:FindFirstChild("Objects") or Instance.new("Folder")
	objects.Name = "Objects"
	objects.Parent = assets
	for _, def in EconomyConfig.Worlds do
		if not objects:FindFirstChild(def.Id) then
			local f = Instance.new("Folder")
			f.Name = def.Id
			f.Parent = objects
		end
	end
end

local function weightedPick(pool, rng: Random): string
	local total = 0
	for _, e in pool do
		total += e.Weight
	end
	local roll = rng:NextNumber() * total
	for _, e in pool do
		roll -= e.Weight
		if roll <= 0 then
			return e.Id
		end
	end
	return pool[#pool].Id
end

local function isFarEnough(world: WorldState, pos: Vector3, radius: number): boolean
	for _, info in world.Live do
		local d = Vector3.new(pos.X - info.Pos.X, 0, pos.Z - info.Pos.Z).Magnitude
		if d < radius + info.Radius + 0.4 and math.abs(pos.Y - info.Pos.Y) < 4 then
			return false
		end
	end
	return true
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include

-- Try a few random points; returns true if an object was placed
local function trySpawnOne(world: WorldState): boolean
	local area = world.SpawnArea
	local objectId = weightedPick(world.Pool, world.Rng)
	local physical = EconomyConfig.Objects[objectId].Size / world.Def.Scale
	rayParams.FilterDescendantsInstances = { world.Map }

	for _ = 1, 8 do
		local local_ = Vector3.new(
			world.Rng:NextNumber(-area.Size.X / 2, area.Size.X / 2),
			0,
			world.Rng:NextNumber(-area.Size.Z / 2, area.Size.Z / 2)
		)
		local from = area.CFrame:PointToWorldSpace(local_)
		local hit = workspace:Raycast(from, Vector3.new(0, -area.Position.Y - 200, 0), rayParams)
		if hit and hit.Normal.Y > 0.9 and hit.Instance:GetAttribute("Spawnable") then
			local radius = physical / 2
			if isFarEnough(world, hit.Position, radius) then
				-- the seed lets every client rebuild an identical copy (same colors) later
				local seed = world.Rng:NextInteger(1, 2 ^ 30)
				local model = ObjectFactory.Create(objectId, world.Def.Scale, Random.new(seed))
				model:SetAttribute("Seed", seed)
				model:PivotTo(CFrame.new(hit.Position) * CFrame.Angles(0, world.Rng:NextNumber(0, math.pi * 2), 0))
				model:SetAttribute("World", world.Def.Id)
				model:SetAttribute("SpawnedAt", workspace:GetServerTimeNow()) -- client plays a pop-in
				world.Live[model] = { Pos = hit.Position, Radius = radius }
				world.Count += 1
				-- Whenever the object leaves (absorbed in Step 2), free its slot
				model.AncestryChanged:Connect(function(_, parent)
					if parent == nil and world.Live[model] then
						world.Live[model] = nil
						world.Count -= 1
					end
				end)
				model.Parent = world.Objects
				return true
			end
		end
	end
	return false
end

local function setupWorld(def)
	local worldsFolder = workspace:FindFirstChild("Worlds") or Instance.new("Folder")
	worldsFolder.Name = "Worlds"
	worldsFolder.Parent = workspace

	local folder = worldsFolder:FindFirstChild(def.Id)
	if not folder then
		local builder = WorldBuilders:FindFirstChild(def.Id)
		if not builder then
			return -- world not built yet (later steps)
		end
		folder = require(builder).Build(worldsFolder, CFrame.new(def.Origin))
	end

	local objects = folder:FindFirstChild("Objects")
	if objects then
		objects:ClearAllChildren() -- baked objects from Studio are replaced by live spawns
	else
		objects = Instance.new("Folder")
		objects.Name = "Objects"
		objects.Parent = folder
	end

	local pool = {}
	for id, obj in EconomyConfig.Objects do
		if obj.World == def.Id then
			table.insert(pool, { Id = id, Weight = obj.SpawnWeight })
		end
	end
	table.sort(pool, function(a, b)
		return a.Id < b.Id
	end)

	worlds[def.Id] = {
		Def = def,
		Folder = folder,
		Map = folder:WaitForChild("Map"),
		SpawnArea = folder:WaitForChild("SpawnArea"),
		Spawn = folder:FindFirstChildWhichIsA("SpawnLocation", true),
		Objects = objects,
		Pool = pool,
		Live = {},
		Count = 0,
		Settings = EconomyConfig.Spawning[def.Id] or { MaxObjects = 60, RespawnInterval = 1, SpawnPerTick = 1 },
		Rng = Random.new(),
	}
end

-- A random spot on a Spawnable surface of a world (used by TreasureSpawner).
-- floorOnly = only surfaces near the world's floor height (not on furniture).
function WorldManager.RandomFloorPoint(worldId: string, floorOnly: boolean?): Vector3?
	local world = worlds[worldId]
	if not world then
		return nil
	end
	local area = world.SpawnArea
	rayParams.FilterDescendantsInstances = { world.Map }
	for _ = 1, 12 do
		local from = area.CFrame:PointToWorldSpace(Vector3.new(
			world.Rng:NextNumber(-area.Size.X / 2 + 4, area.Size.X / 2 - 4),
			0,
			world.Rng:NextNumber(-area.Size.Z / 2 + 4, area.Size.Z / 2 - 4)
		))
		local hit = workspace:Raycast(from, Vector3.new(0, -area.Position.Y - 200, 0), rayParams)
		if hit and hit.Normal.Y > 0.9 and hit.Instance:GetAttribute("Spawnable")
			and (not floorOnly or hit.Position.Y - world.Def.Origin.Y < 2)
		then
			return hit.Position
		end
	end
	return nil
end

function WorldManager.GetSpawnCFrame(worldId: string): CFrame
	local world = worlds[worldId]
	if world and world.Spawn then
		return world.Spawn.CFrame + Vector3.new(0, 4, 0)
	end
	return CFrame.new(worldDefs[worldId].Origin + Vector3.new(0, 10, 0))
end

function WorldManager.Init()
	ensureAssetFolders()
	for _, def in EconomyConfig.Worlds do
		setupWorld(def)
	end
end

-- Safety net: if a slime ever gets outside its world's walls (too big for them,
-- a glitchy jump), put it back at the world's spawn. (Falling off the map sends
-- you home instead: LabManager.)
local function keepPlayersInside()
	local Players = game:GetService("Players")
	local strikes: { [Player]: number } = {}
	while true do
		task.wait(0.5)
		for _, player in Players:GetPlayers() do
			local world = worlds[player:GetAttribute("World") or ""]
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local out = false
			if world and root and not player:GetAttribute("AtLab") then
				local p = world.SpawnArea.CFrame:PointToObjectSpace(root.Position)
				local half = world.SpawnArea.Size / 2
				out = (math.abs(p.X) > half.X + 14 or math.abs(p.Z) > half.Z + 14)
					and root.Position.Y >= world.Def.Origin.Y - 40
			end
			-- two checks in a row, so a portal trip in progress never counts
			strikes[player] = if out then (strikes[player] or 0) + 1 else nil
			if out and strikes[player] >= 2 then
				strikes[player] = nil
				root.AssemblyLinearVelocity = Vector3.zero
				character:PivotTo(WorldManager.GetSpawnCFrame(world.Def.Id))
			end
		end
		for player in strikes do
			if player.Parent == nil then
				strikes[player] = nil
			end
		end
	end
end

function WorldManager.Start()
	task.spawn(keepPlayersInside)
	-- Fill each world quickly at start, then top up gently forever
	for _, world in worlds do
		task.spawn(function()
			local guard = 0
			while world.Count < world.Settings.MaxObjects and guard < world.Settings.MaxObjects * 3 do
				trySpawnOne(world)
				guard += 1
				if guard % 20 == 0 then
					task.wait() -- spread the work over frames
				end
			end
			while true do
				task.wait(world.Settings.RespawnInterval)
				for _ = 1, world.Settings.SpawnPerTick do
					if world.Count < world.Settings.MaxObjects then
						trySpawnOne(world)
					end
				end
			end
		end)
	end
end

return WorldManager
