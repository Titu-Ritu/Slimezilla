--[[
	WorldKit — the parts every world map needs, so each map file only describes
	its own scenery. Every map builds this layout (WorldManager, GuardianAI and
	HideSpotManager read it):

	  Workspace.Worlds.<Id>
	    Map             Model; parts with Spawnable=true get objects
	    SpawnLocation   where players arrive (a pad inside Map marks it)
	    SpawnArea       invisible box above the map; spawns raycast down from it
	    HideSpots       invisible parts tagged "HideSpot" (MaxSize = biggest slime that fits)
	    GuardianPatrol  P1, P2, ... floor points the Guardian walks between

	All positions here are studs relative to the world's origin (y = 0 is the floor).
]]

local CollectionService = game:GetService("CollectionService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local ModelKit = require(Shared.ModelKit)
local Palette = require(Shared.Palette)

local C, N = Palette.Candy, Palette.Neutral

local WorldKit = {}

local function invisiblePart(name: string, size: Vector3, cf: CFrame, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Parent = parent
	return p
end

-- Start a world: returns the folder, the scenery kit (scale 1, collidable) and the origin
function WorldKit.Begin(name: string, origin: CFrame)
	local folder = Instance.new("Folder")
	folder.Name = name
	local kit = ModelKit.new("Map", 1, true, origin)
	local hide = Instance.new("Folder")
	hide.Name = "HideSpots"
	hide.Parent = folder
	return folder, kit, origin
end

-- An invisible hiding zone. Slimes no bigger than maxSize standing inside are "Hidden".
function WorldKit.HideZone(folder: Instance, origin: CFrame, center: Vector3, size: Vector3, maxSize: number, label: string)
	local zone = invisiblePart(label, size, origin * CFrame.new(center), folder:FindFirstChild("HideSpots") or folder)
	zone:SetAttribute("MaxSize", maxSize)
	zone:SetAttribute("Label", label)
	CollectionService:AddTag(zone, "HideSpot")
	return zone
end

-- A round spawn pad (scenery) + the SpawnLocation players arrive on
function WorldKit.SpawnPad(kit, folder: Instance, origin: CFrame, pos: Vector3, color: Color3?)
	local c = color or C.Mint
	kit:CylY(0.6, 13, pos + Vector3.new(0, 0.3, 0), N.White)
	kit:CylY(1, 11, pos + Vector3.new(0, 0.5, 0), c, { Reflectance = 0.1 })
	kit:CylY(1.1, 6, pos + Vector3.new(0, 0.55, 0), Palette.Lighten(c, 0.4), { Material = Enum.Material.Neon, Transparency = 0.3, Collide = false })
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "SpawnLocation"
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.CanQuery = false
	spawn.Size = Vector3.new(10, 1, 10)
	spawn.CFrame = origin * CFrame.new(pos + Vector3.new(0, 0.6, 0))
	spawn.Parent = folder
	return spawn
end

-- The Guardian's patrol route (P1 is where it starts)
function WorldKit.Patrol(folder: Instance, origin: CFrame, points: { Vector3 })
	local patrol = Instance.new("Folder")
	patrol.Name = "GuardianPatrol"
	for i, p in points do
		invisiblePart("P" .. i, Vector3.new(2, 1, 2), origin * CFrame.new(p + Vector3.new(0, 0.5, 0)), patrol)
	end
	patrol.Parent = folder
end

-- The box WorldManager raycasts down from to find Spawnable surfaces
function WorldKit.SpawnArea(folder: Instance, origin: CFrame, sizeX: number, sizeZ: number, height: number)
	invisiblePart("SpawnArea", Vector3.new(sizeX, 1, sizeZ), origin * CFrame.new(0, height, 0), folder)
end

-- Tall, thick invisible walls around a w x d area so nobody leaves the world
-- (thick so even huge, fast slimes can't push through; WorldManager also puts
-- anyone who still gets out back inside)
function WorldKit.Barrier(kit, w: number, d: number, h: number?)
	local height = h or 1500
	local t = 30
	local o = { Transparency = 1, CastShadow = false }
	kit:Box(Vector3.new(w + 2 * t, height, t), Vector3.new(0, height / 2, -d / 2 - t / 2), N.White, o)
	kit:Box(Vector3.new(w + 2 * t, height, t), Vector3.new(0, height / 2, d / 2 + t / 2), N.White, o)
	kit:Box(Vector3.new(t, height, d + 2 * t), Vector3.new(-w / 2 - t / 2, height / 2, 0), N.White, o)
	kit:Box(Vector3.new(t, height, d + 2 * t), Vector3.new(w / 2 + t / 2, height / 2, 0), N.White, o)
end

-- A staircase of blocks so small slimes can climb onto something tall.
-- from = bottom step's centre on the floor, dir = unit direction the stairs go,
-- each step rises `rise` (keep <= 4.5 so a fresh slime can hop it).
function WorldKit.Steps(kit, from: Vector3, dir: Vector3, count: number, rise: number, run: number, width: number, colors: { Color3 }, spawnableTop: boolean?)
	local yaw = math.atan2(-dir.X, -dir.Z)
	for i = 1, count do
		local h = rise * i
		local pos = from + dir * (run * (i - 1)) + Vector3.new(0, h / 2, 0)
		kit:Box(Vector3.new(width, h, run), CFrame.new(pos) * CFrame.Angles(0, yaw, 0), colors[(i - 1) % #colors + 1], {
			Spawnable = spawnableTop and i == count,
		})
	end
end

-- Mark a part as a hazard: "Lava" / "HotPlate" (knock toys out, server: HazardManager)
-- or "Chocolate" / "Mud" (slow you down, client: HazardController)
function WorldKit.Hazard(part: BasePart, kind: string)
	part.CanQuery = true -- the hazard checks find it even if you can walk through it
	CollectionService:AddTag(part, kind)
	return part
end

-- Finish: parent the map and the folder into Workspace.Worlds
function WorldKit.Finish(folder: Folder, kit, parent: Instance): Folder
	-- the whole map streams in at once when you're in that world (big outdoor maps
	-- would otherwise only load the parts near you, so the far side looked empty)
	kit.Model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	kit.Model.Parent = folder
	folder.Parent = parent
	return folder
end

return WorldKit
