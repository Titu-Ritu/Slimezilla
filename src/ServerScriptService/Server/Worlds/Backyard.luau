--[[
	Backyard — world 3 (Scale 2.5). A sunny fenced garden, 420 x 420 studs.

	  back: the house with a wooden deck (hide underneath!)
	  left: tool shed (hide inside), sandbox     right: kiddie pool, swing set, doghouse
	  middle: big shady trees, flower beds, two bushes with a gap (hide between them)
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local ModelKit = require(Shared.ModelKit)
local Palette = require(Shared.Palette)
local WorldKit = require(script.Parent.WorldKit)

local C, P, N = Palette.Candy, Palette.Pastel, Palette.Neutral
local WOOD, GRASS, FABRIC, NEON = Enum.Material.Wood, Enum.Material.Grass, Enum.Material.Fabric, Enum.Material.Neon

local W, D = 420, 420
local HW, HD = W / 2, D / 2

local GRASS_C = Color3.fromRGB(122, 210, 98)
local FENCE = Color3.fromRGB(255, 248, 235)
local DECK = Color3.fromRGB(200, 140, 90)
local HEDGE = Color3.fromRGB(80, 170, 80)

local Backyard = {}

local function v(x, y, z)
	return Vector3.new(x, y, z)
end

local function buildGround(kit)
	kit:Box(v(W + 8, 4, D + 8), v(0, -2, 0), GRASS_C, { Material = GRASS, Spawnable = true })
	for i = -5, 5 do -- freshly mowed stripes
		kit:Box(v(18, 0.04, D - 20), v(i * 38, 0.02, 0), Color3.fromRGB(140, 222, 110), { Material = GRASS, Collide = false })
	end
	-- stepping-stone path from the spawn to the deck
	for i = 0, 9 do
		kit:CylY(0.5, 12, v(math.sin(i * 0.7) * 10, 0.25, 170 - i * 30), Color3.fromRGB(225, 215, 200), { Spawnable = true })
	end
	-- sticky mud puddles: they slow you right down (HazardController)
	local MUD = Color3.fromRGB(120, 82, 52)
	for _, p in { { -95, 110, 30 }, { 105, 55, 26 }, { -70, -115, 28 }, { 125, -120, 24 } } do
		local puddle = kit:CylY(0.25, p[3], v(p[1], 0.13, p[2]), MUD, { Material = Enum.Material.Mud, Collide = false })
		WorldKit.Hazard(puddle, "Mud")
		kit:CylY(0.27, p[3] * 0.55, v(p[1] + 2, 0.14, p[2] - 1), Color3.fromRGB(140, 98, 62), { Material = Enum.Material.Mud, Collide = false })
		for k = 0, 4 do
			local a = k * 1.3
			kit:Ellipsoid(v(3, 0.8, 2.2), v(p[1] + math.cos(a) * p[3] * 0.55, 0.3, p[2] + math.sin(a) * p[3] * 0.55), MUD, { Collide = false })
		end
	end
end

local function buildFence(kit)
	local function run(from: Vector3, to: Vector3)
		local dir = (to - from).Unit
		local len = (to - from).Magnitude
		local yaw = math.atan2(-dir.X, -dir.Z)
		local mid = (from + to) / 2
		kit:Box(v(1.2, 2, len), CFrame.new(mid + v(0, 10, 0)) * CFrame.Angles(0, yaw, 0), FENCE, { Collide = false })
		kit:Box(v(1.2, 2, len), CFrame.new(mid + v(0, 22, 0)) * CFrame.Angles(0, yaw, 0), FENCE, { Collide = false })
		kit:Box(v(1, 30, len), CFrame.new(mid + v(0, 15, 0)) * CFrame.Angles(0, yaw, 0), FENCE, { Transparency = 1 }) -- solid
		for t = 0, len, 7 do
			local p = from + dir * t
			kit:Box(v(5, 28, 1.4), CFrame.new(p + v(0, 14, 0)) * CFrame.Angles(0, yaw + math.pi / 2, 0), FENCE)
			kit:Box(v(3.6, 3.6, 1.4), CFrame.new(p + v(0, 28, 0)) * CFrame.Angles(0, yaw + math.pi / 2, 0) * CFrame.Angles(0, 0, math.pi / 4), FENCE, { Collide = false })
		end
	end
	run(v(-HW, 0, -HD + 60), v(-HW, 0, HD))
	run(v(HW, 0, -HD + 60), v(HW, 0, HD))
	run(v(-HW, 0, HD), v(HW, 0, HD))
end

local function buildHouse(kit)
	local z = -HD + 30
	local wall = Color3.fromRGB(180, 210, 255)
	kit:Box(v(W + 8, 150, 60), v(0, 75, z - 30), wall)
	for y = 6, 146, 6 do -- siding lines
		kit:Box(v(W + 8, 0.5, 0.4), v(0, y, z + 0.2), Palette.Darken(wall, 0.08), { Collide = false })
	end
	-- back door + windows
	kit:Box(v(36, 64, 1), v(0, 44, z + 0.5), Color3.fromRGB(255, 160, 120))
	kit:Box(v(28, 26, 1.2), v(0, 58, z + 0.6), P.Sky, { Material = Enum.Material.Glass, Transparency = 0.3 })
	kit:Ball(3, v(12, 42, z + 2), C.Yellow, { Collide = false })
	for _, wx in { -120, -70, 70, 120 } do
		kit:Box(v(34, 34, 1), v(wx, 70, z + 0.5), N.White)
		kit:Box(v(28, 28, 1.2), v(wx, 70, z + 0.6), P.Sky, { Material = Enum.Material.Glass, Transparency = 0.3 })
		kit:Box(v(1.2, 28, 1.4), v(wx, 70, z + 0.7), N.White, { Collide = false })
		kit:Box(v(28, 1.2, 1.4), v(wx, 70, z + 0.7), N.White, { Collide = false })
		kit:Box(v(36, 3, 6), v(wx, 51, z + 3), N.White)
		for i = -1, 1 do -- flower box
			kit:Ball(5, v(wx + i * 9, 54, z + 3), Palette.CandyList[(wx + i * 7) % #Palette.CandyList + 1], { Collide = false })
		end
	end
	-- the deck: you can hide underneath (the gap is too low for the dog)
	local deckZ = z + 32
	kit:Box(v(170, 2, 64), v(0, 11, deckZ), DECK, { Material = WOOD, Spawnable = true })
	for x = -80, 80, 8 do
		kit:Box(v(0.4, 2.05, 64), v(x, 11, deckZ), Palette.Darken(DECK, 0.2), { Material = WOOD, Collide = false })
	end
	for _, px in { -82, -40, 0, 40, 82 } do
		kit:Box(v(3, 10, 3), v(px, 5, deckZ + 30), Palette.Darken(DECK, 0.25), { Material = WOOD })
	end
	-- railing on the sides
	for _, side in { -1, 1 } do
		kit:Box(v(2, 2, 64), v(side * 84, 22, deckZ), N.White)
		for zz = deckZ - 30, deckZ + 30, 10 do
			kit:Box(v(1.4, 10, 1.4), v(side * 84, 17, zz), N.White)
		end
	end
	-- steps up onto the deck: they're just for looks; an invisible ramp over them
	-- is what you (and the Big Dog) actually walk on, so nobody snags on a step edge
	for i = 1, 3 do
		kit:Box(v(40, i * 3.6, 6), v(0, i * 1.8, deckZ + 32 + (4 - i) * 6), DECK, { Material = WOOD, Collide = false })
	end
	local run, rise = 21, 12 -- from the ground in front of the steps up to the deck top
	local tilt = math.atan2(rise, run)
	local up = Vector3.new(0, math.cos(tilt), math.sin(tilt))
	local mid = v(0, rise / 2, deckZ + 32 + run / 2) - up * 1
	kit:Box(v(40, 2, math.sqrt(run * run + rise * rise) + 3), CFrame.new(mid) * CFrame.Angles(tilt, 0, 0), DECK, { Transparency = 1, CastShadow = false })
	-- patio chair + a big potted plant on the deck
	kit:RoundedBox(v(18, 2, 16), v(50, 18, deckZ - 6), C.Orange, 3, { Spawnable = true })
	kit:Box(v(18, 16, 2), v(50, 26, deckZ - 14), C.Orange)
	for _, l in { { -7, -6 }, { 7, -6 }, { -7, 6 }, { 7, 6 } } do
		kit:CylY(6, 1.4, v(50 + l[1], 15, deckZ - 6 + l[2]), N.White)
	end
	kit:CylY(12, 12, v(-60, 18, deckZ - 14), C.Pink)
	kit:Ball(18, v(-60, 30, deckZ - 14), Color3.fromRGB(96, 196, 110), { Collide = false })
end

local function tree(kit, x: number, z: number, s: number)
	kit:CylY(s * 1.4, s * 0.32, v(x, s * 0.7, z), N.WoodDark, { Material = WOOD })
	kit:Ball(s * 1.6, v(x, s * 1.9, z), Color3.fromRGB(90, 185, 95), { Collide = false })
	kit:Ball(s * 1.1, v(x + s * 0.6, s * 2.3, z + s * 0.2), Color3.fromRGB(115, 205, 100), { Collide = false })
	kit:Ball(s * 1.1, v(x - s * 0.55, s * 2.2, z - s * 0.3), Color3.fromRGB(100, 195, 98), { Collide = false })
	for i = 0, 3 do -- apples
		local a = i * 1.6
		kit:Ball(s * 0.14, v(x + math.cos(a) * s * 0.75, s * 1.7 + (i % 2) * s * 0.3, z + math.sin(a) * s * 0.75 - s * 0.2), C.Red, { Collide = false })
	end
end

local function buildShed(kit)
	local cx, cz = -150, -40
	local wall = Color3.fromRGB(150, 205, 170)
	-- walls with a doorway on the +X side (too narrow for the dog)
	kit:Box(v(60, 40, 2), v(cx, 20, cz - 29), wall, { Material = WOOD })
	kit:Box(v(60, 40, 2), v(cx, 20, cz + 29), wall, { Material = WOOD })
	kit:Box(v(2, 40, 60), v(cx - 29, 20, cz), wall, { Material = WOOD })
	kit:Box(v(2, 40, 22), v(cx + 29, 20, cz - 19), wall, { Material = WOOD })
	kit:Box(v(2, 40, 22), v(cx + 29, 20, cz + 19), wall, { Material = WOOD })
	kit:Box(v(2, 26, 16), v(cx + 29, 27, cz), wall, { Material = WOOD })
	kit:Box(v(72, 3, 72), CFrame.new(cx, 46, cz) * CFrame.Angles(0, 0, 0.25), C.Red, { Spawnable = true })
	local sign = kit:Box(v(0.5, 6, 16), v(cx + 30.2, 34, cz), N.White, { Collide = false })
	ModelKit.Label(sign, Enum.NormalId.Right, "🔧 SHED", Color3.fromRGB(60, 110, 80), nil, 10)
	-- inside: shelves and a rake
	kit:Box(v(12, 2, 40), v(cx - 22, 16, cz), N.Wood, { Spawnable = true })
	kit:Cyl(30, 1.2, CFrame.new(cx - 18, 16, cz + 22) * CFrame.Angles(0, 0, 1.2), N.WoodDark, { Collide = false })
end

local function buildSandbox(kit)
	local cx, cz = -130, 120
	for _, s in { { 0, -30, 64, 4 }, { 0, 30, 64, 4 }, { -30, 0, 4, 56 }, { 30, 0, 4, 56 } } do
		kit:Box(v(s[3], 6, s[4]), v(cx + s[1], 3, cz + s[2]), N.Wood, { Material = WOOD, Spawnable = true })
	end
	kit:Box(v(56, 4, 56), v(cx, 2, cz), Color3.fromRGB(245, 222, 160), { Material = Enum.Material.Sand, Spawnable = true })
	kit:Ellipsoid(v(22, 10, 18), v(cx - 6, 4, cz - 4), Color3.fromRGB(240, 214, 150), { Material = Enum.Material.Sand, Collide = false }) -- sandcastle mound
	kit:CylY(10, 10, v(cx - 6, 12, cz - 4), Color3.fromRGB(240, 214, 150), { Material = Enum.Material.Sand, Collide = false })
	kit:CylY(6, 3, v(cx - 6, 20, cz - 4), C.Red, { Collide = false }) -- flag
	kit:CylY(8, 7, v(cx + 14, 8, cz + 12), C.Sky) -- bucket
	kit:Cyl(10, 1, CFrame.new(cx + 10, 6, cz - 16) * CFrame.Angles(0, 0.5, 0.2), C.Yellow, { Collide = false }) -- shovel
end

local function buildPool(kit)
	local cx, cz = 130, 110
	kit:CylY(1.5, 76, v(cx, 0.75, cz), Color3.fromRGB(200, 235, 255))
	kit:CylY(3, 70, v(cx, 1.5, cz), Color3.fromRGB(90, 190, 255), { Material = Enum.Material.Glass, Transparency = 0.25, Reflectance = 0.2, Spawnable = true })
	for i = 0, 23 do -- inflatable ring
		local a = i * math.pi / 12
		kit:Ball(9, v(cx + math.cos(a) * 37, 4.5, cz + math.sin(a) * 37), if i % 2 == 0 then C.Sky else N.White)
	end
	kit:Ellipsoid(v(14, 4, 14), v(cx + 10, 4, cz - 8), C.Yellow, { Collide = false }) -- floaty duck ring
	kit:Ball(6, v(cx + 10, 8, cz - 15), C.Yellow, { Collide = false })
end

local function buildSwings(kit)
	local cx, cz = 140, -10
	local frame = C.Red
	for _, side in { -1, 1 } do
		local x = cx + side * 30
		kit:CylY(52, 2.4, CFrame.new(x, 24, cz - 7) * CFrame.Angles(0.25, 0, 0), frame) -- A-frame legs
		kit:CylY(52, 2.4, CFrame.new(x, 24, cz + 7) * CFrame.Angles(-0.25, 0, 0), frame)
	end
	kit:Cyl(64, 2.4, v(cx, 49, cz), frame)
	for _, sx in { -12, 12 } do
		kit:CylY(36, 0.4, v(cx + sx - 4, 31, cz), N.Ink, { Collide = false })
		kit:CylY(36, 0.4, v(cx + sx + 4, 31, cz), N.Ink, { Collide = false })
		kit:Box(v(10, 1.2, 5), v(cx + sx, 13, cz), C.Yellow, { Spawnable = true })
	end
end

local function buildHedge(kit)
	-- two big bushes side by side with a narrow gap between them (hide in it)
	local cx, cz = 0, 30
	kit:Ellipsoid(v(70, 34, 26), v(cx - 50, 14, cz), HEDGE, { Material = GRASS })
	kit:Ellipsoid(v(70, 34, 26), v(cx + 50, 14, cz), HEDGE, { Material = GRASS })
	-- (two separate bushes with an open gap between them, no roof joining them)
	for i = 0, 9 do -- flowers on the bushes (none floating over the gap)
		local x = cx - 80 + i * 18
		if math.abs(x - cx) > 20 then
			kit:Ball(4, v(x, 26 + (i % 3) * 3, cz - 12), Palette.CandyList[i % #Palette.CandyList + 1], { Collide = false })
		end
	end
end

local function buildDoghouse(kit)
	local cx, cz = 165, -110
	local wall = Color3.fromRGB(255, 200, 120)
	kit:Box(v(40, 30, 40), v(cx, 15, cz), wall, { Material = WOOD })
	kit:Box(v(46, 3, 30), CFrame.new(cx, 36, cz - 9) * CFrame.Angles(math.rad(35), 0, 0), C.Red, { Material = WOOD })
	kit:Box(v(46, 3, 30), CFrame.new(cx, 36, cz + 9) * CFrame.Angles(math.rad(-35), 0, 0), C.Red, { Material = WOOD })
	kit:CylZ(1, 18, v(cx, 12, cz + 20.2), Color3.fromRGB(70, 50, 40), { Collide = false })
	local sign = kit:Box(v(16, 5, 0.5), v(cx, 26, cz + 20.4), N.White, { Collide = false })
	ModelKit.Label(sign, Enum.NormalId.Back, "🐶 BOSS", C.Red, nil, 10)
	kit:CylY(3, 14, v(cx - 30, 1.5, cz + 26), C.Sky) -- food bowl
	kit:Ellipsoid(v(16, 6, 6), CFrame.new(cx + 30, 3, cz + 30) * CFrame.Angles(0, 0.6, 0), N.White, { Collide = false }) -- chew bone
end

local function buildFlowerBeds(kit, rng)
	for _, bed in { { -100, -100 }, { 60, -100 }, { -40, 150 }, { 50, 160 } } do
		kit:RoundedBox(v(50, 3, 18), v(bed[1], 1.5, bed[2]), Color3.fromRGB(150, 100, 70), 4, { Spawnable = true })
		for i = 0, 5 do
			local x = bed[1] - 20 + i * 8
			kit:CylY(10, 0.8, v(x, 8, bed[2]), Color3.fromRGB(80, 170, 80), { Collide = false })
			kit:Ball(6, v(x, 14, bed[2]), Palette.Pick(Palette.CandyList, rng), { Collide = false })
			kit:Ball(2.4, v(x, 14, bed[2] - 2.6), C.Yellow, { Material = NEON, Collide = false })
		end
	end
end

function Backyard.Build(parent: Instance, origin: CFrame): Folder
	local rng = Random.new(77)
	local folder, kit = WorldKit.Begin("Backyard", origin)
	buildGround(kit)
	buildFence(kit)
	buildHouse(kit)
	buildShed(kit)
	buildSandbox(kit)
	buildPool(kit)
	buildSwings(kit)
	buildHedge(kit)
	buildDoghouse(kit)
	buildFlowerBeds(kit, rng)
	tree(kit, -60, -90, 22)
	tree(kit, 90, 40, 26)
	tree(kit, -170, 40, 20)
	WorldKit.Barrier(kit, W, D)
	WorldKit.SpawnPad(kit, folder, origin, v(0, 0, 175), C.Lime)

	WorldKit.HideZone(folder, origin, v(0, 4.5, -HD + 62), v(160, 9, 58), 9, "Under the deck")
	WorldKit.HideZone(folder, origin, v(-150, 10, -40), v(54, 20, 54), 14, "Tool shed")
	WorldKit.HideZone(folder, origin, v(0, 5, 30), v(30, 10, 26), 9, "Between the bushes")

	WorldKit.Patrol(folder, origin, { v(0, 0, -100), v(100, 0, -60), v(60, 0, 80), v(0, 0, 120), v(-80, 0, 70), v(-90, 0, -60), v(40, 0, -10) })
	WorldKit.SpawnArea(folder, origin, W - 10, D - 10, 180)
	return WorldKit.Finish(folder, kit, parent)
end

return Backyard
