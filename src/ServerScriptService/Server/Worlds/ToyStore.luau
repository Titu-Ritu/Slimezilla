--[[
	ToyStore — world 4 (Scale 4). A huge, shiny toy shop, 380 x 380 studs.

	  four long aisles of shelves: the bottom shelf is a low cubby you can hide in
	  back-right: a giant stuffed giraffe     back wall: big TOY STORE sign
	  front-left: checkout counter            front-right: ball pit (hide in the balls!)
	  middle front: display tables
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local ModelKit = require(Shared.ModelKit)
local Palette = require(Shared.Palette)
local WorldKit = require(script.Parent.WorldKit)

local C, P, N = Palette.Candy, Palette.Pastel, Palette.Neutral
local NEON, FABRIC, GLASS = Enum.Material.Neon, Enum.Material.Fabric, Enum.Material.Glass

local W, D, WALL_H = 380, 380, 120
local HW, HD = W / 2, D / 2

local ToyStore = {}

local function v(x, y, z)
	return Vector3.new(x, y, z)
end

local function buildFloorAndWalls(kit)
	kit:Box(v(W + 8, 2, D + 8), v(0, -1, 0), Color3.fromRGB(255, 236, 244), { Spawnable = true, Reflectance = 0.06 })
	for i = -9, 9 do -- tile grid lines
		kit:Box(v(0.4, 0.04, D), v(i * 20, 0.02, 0), Color3.fromRGB(255, 255, 255), { Collide = false })
		kit:Box(v(W, 0.04, 0.4), v(0, 0.02, i * 20), Color3.fromRGB(255, 255, 255), { Collide = false })
	end
	-- a rainbow carpet runner down the middle
	for i, c in { C.Red, C.Orange, C.Yellow, C.Lime, C.Sky, C.Purple } do
		kit:Box(v(6, 0.2, 260), v(-15 + (i - 1) * 6, 0.1, 30), c, { Material = FABRIC, Spawnable = true })
	end
	local wall = Color3.fromRGB(190, 220, 255)
	kit:Box(v(W + 8, WALL_H, 4), v(0, WALL_H / 2, -HD - 2), wall)
	kit:Box(v(4, WALL_H, D + 8), v(-HW - 2, WALL_H / 2, 0), wall)
	kit:Box(v(4, WALL_H, D + 8), v(HW + 2, WALL_H / 2, 0), wall)
	-- front wall with big glass doors in the middle
	kit:Box(v(150, WALL_H, 4), v(-115, WALL_H / 2, HD + 2), wall)
	kit:Box(v(150, WALL_H, 4), v(115, WALL_H / 2, HD + 2), wall)
	kit:Box(v(80, WALL_H - 60, 4), v(0, 60 + (WALL_H - 60) / 2, HD + 2), wall)
	kit:Box(v(80, 60, 1), v(0, 30, HD + 2), Color3.fromRGB(200, 240, 255), { Material = GLASS, Transparency = 0.5 })
	kit:Box(v(1.5, 60, 2), v(0, 30, HD + 1), N.White)
	-- colorful bunting along the top of every wall
	for i = 0, 18 do
		local x = -HW + 10 + i * 20
		kit:Box(v(8, 8, 0.4), CFrame.new(x, WALL_H - 10, -HD + 0.4) * CFrame.Angles(0, 0, math.pi / 4), Palette.CandyList[i % #Palette.CandyList + 1], { Collide = false })
	end
	-- the big sign
	local sign = kit:Box(v(140, 26, 2), v(0, WALL_H - 30, -HD + 1.5), C.Pink)
	ModelKit.Label(sign, Enum.NormalId.Front, "🧸 TOY STORE 🚂", N.White, Palette.Darken(C.Pink, 0.4), 8)
	for i = 0, 13 do -- marquee lights around the sign
		kit:Ball(2.4, v(-68 + i * 10.5, WALL_H - 16, -HD + 3), C.Yellow, { Material = NEON, Collide = false })
		kit:Ball(2.4, v(-68 + i * 10.5, WALL_H - 44, -HD + 3), C.Yellow, { Material = NEON, Collide = false })
	end
end

-- One aisle shelf unit. The bottom tier is a low cubby (0..9 studs) only small slimes fit in.
local function shelf(kit, folder, origin, x: number, z0: number, z1: number, color: Color3, rng)
	local len = z1 - z0
	local cz = (z0 + z1) / 2
	kit:Box(v(22, 46, 2), v(x, 23, z0), color) -- end panels
	kit:Box(v(22, 46, 2), v(x, 23, z1), color)
	kit:Box(v(2, 46, len), v(x, 23, cz), Palette.Lighten(color, 0.35)) -- back panel (middle)
	for _, y in { 9.5, 21.5, 33.5 } do
		kit:Box(v(22, 1, len), v(x, y, cz), N.White, { Spawnable = true })
	end
	kit:Box(v(22, 1, len), v(x, 45.5, cz), color)
	-- price stripes
	for _, y in { 9.5, 21.5, 33.5 } do
		kit:Box(v(0.4, 1.2, len), v(x - 11.1, y, cz), C.Yellow, { Collide = false })
		kit:Box(v(0.4, 1.2, len), v(x + 11.1, y, cz), C.Yellow, { Collide = false })
	end
	-- a step block at each end so small slimes can hop up to the first shelf
	for _, ez in { z0 - 5, z1 + 5 } do
		kit:Box(v(10, 5, 8), v(x, 2.5, ez), Palette.Pick(Palette.CandyList, rng), { Spawnable = true })
	end
	-- boxed toys on the upper shelves (decor)
	for _, y in { 22, 34 } do
		for zz = z0 + 8, z1 - 8, 14 do
			if rng:NextNumber() < 0.6 then
				local h = rng:NextNumber(5, 9)
				local box = kit:Box(v(8, h, 10), v(x + (if rng:NextNumber() < 0.5 then -5 else 5), y + h / 2, zz), Palette.Pick(Palette.CandyList, rng), { Collide = false })
				if rng:NextNumber() < 0.5 then
					ModelKit.Label(box, if box.Position.X > origin.Position.X + x then Enum.NormalId.Right else Enum.NormalId.Left, Palette.Pick({ "🤖", "🚀", "🦄", "🧩", "🎲" } :: any, rng) :: any, N.White, nil, 6)
				end
			end
		end
	end
	-- the cubby under the bottom shelf = hiding spot
	WorldKit.HideZone(folder, origin, v(x, 4.5, cz), v(20, 9, len - 4), 8, "Bottom shelf")
end

local function buildGiraffe(kit)
	local cx, cz = 135, -125
	local spot = Color3.fromRGB(200, 130, 60)
	local body = Color3.fromRGB(255, 214, 110)
	for _, l in { { -10, -12 }, { 10, -12 }, { -10, 12 }, { 10, 12 } } do
		kit:CylY(40, 7, v(cx + l[1], 20, cz + l[2]), body, { Material = FABRIC })
		kit:Ellipsoid(v(8, 4, 9), v(cx + l[1], 2, cz + l[2] - 1), Color3.fromRGB(150, 100, 60))
	end
	kit:Ellipsoid(v(30, 20, 42), v(cx, 46, cz), body, { Material = FABRIC, Collide = false })
	kit:CylY(54, 8, CFrame.new(cx, 76, cz - 18) * CFrame.Angles(-0.35, 0, 0), body, { Material = FABRIC, Collide = false })
	kit:Ellipsoid(v(14, 13, 20), v(cx, 104, cz - 32), body, { Material = FABRIC, Collide = false })
	kit:Ellipsoid(v(9, 8, 8), v(cx, 101, cz - 42), Color3.fromRGB(255, 230, 170), { Collide = false })
	for _, s in { -1, 1 } do
		kit:Ball(3.4, v(cx + s * 4, 107, cz - 40), N.Ink, { Collide = false })
		kit:Ball(1.2, v(cx + s * 4 - 0.6, 108, cz - 41.5), N.White, { Material = NEON, Collide = false })
		kit:CylY(6, 1.4, v(cx + s * 3, 113, cz - 30), Color3.fromRGB(150, 100, 60), { Collide = false })
		kit:Ball(3, v(cx + s * 3, 116.5, cz - 30), Color3.fromRGB(150, 100, 60), { Collide = false })
		kit:Ellipsoid(v(3, 7, 2), CFrame.new(cx + s * 8, 108, cz - 27) * CFrame.Angles(0, 0, s * 0.8), body, { Collide = false })
	end
	for i = 0, 9 do -- spots
		local a = i * 0.9
		kit:Ellipsoid(v(7, 6, 1), CFrame.new(cx + math.cos(a) * 14, 46 + math.sin(a * 2) * 5, cz + math.sin(a) * 18) * CFrame.Angles(0, -a + math.pi / 2, 0), spot, { Collide = false })
	end
	local tag = kit:Box(v(14, 8, 0.4), v(cx + 15.5, 42, cz), N.White, { Collide = false })
	ModelKit.Label(tag, Enum.NormalId.Right, "NOT FOR SALE", C.Red, nil, 6)
end

local function buildCheckout(kit)
	local cx, cz = -120, 130
	kit:Box(v(70, 24, 20), v(cx, 12, cz), C.Purple)
	kit:Box(v(74, 2, 24), v(cx, 25, cz), N.White, { Spawnable = true })
	kit:Box(v(16, 10, 12), v(cx - 18, 31, cz), Color3.fromRGB(80, 80, 100)) -- register
	kit:Box(v(14, 4, 1), CFrame.new(cx - 18, 38, cz - 3) * CFrame.Angles(-0.4, 0, 0), C.Mint, { Material = NEON, Collide = false })
	kit:CylY(10, 1, v(cx + 20, 31, cz), N.Ink, { Collide = false }) -- balloon bunch
	for i, c in { C.Red, C.Sky, C.Yellow } do
		kit:CylY(26, 0.2, v(cx + 20 + (i - 2) * 3, 46, cz), N.White, { Collide = false })
		kit:Ellipsoid(v(8, 10, 8), v(cx + 20 + (i - 2) * 6, 60 + (i % 2) * 4, cz), c, { Collide = false, Reflectance = 0.15 })
	end
	-- steps up to the counter
	WorldKit.Steps(kit, v(-120, 0, 108), v(0, 0, 1), 5, 4.6, 4, 16, { C.Yellow, C.Mint, C.Pink, C.Sky, C.Orange }, false)
end

local function buildBallPit(kit)
	local cx, cz = 120, 120
	local r = 34
	for i = 0, 15 do
		local a = i * math.pi / 8
		kit:Box(v(14, 7, 3), CFrame.new(cx + math.cos(a) * r, 3.5, cz + math.sin(a) * r) * CFrame.Angles(0, -a + math.pi / 2, 0), if i % 2 == 0 then C.Sky else C.Yellow)
	end
	kit:CylY(0.3, r * 2, v(cx, 0.15, cz), Color3.fromRGB(80, 160, 230))
	local rng = Random.new(9)
	for _ = 1, 70 do -- balls (decor: you sink in and hide)
		local a, d = rng:NextNumber(0, math.pi * 2), rng:NextNumber(0, r - 4)
		kit:Ball(rng:NextNumber(4, 5.5), v(cx + math.cos(a) * d, rng:NextNumber(1.5, 6), cz + math.sin(a) * d), Palette.Pick(Palette.CandyList, rng), { Collide = false, CastShadow = false })
	end
	local sign = kit:Box(v(26, 8, 1), v(cx, 14, cz - r - 3), N.White, { Collide = false })
	ModelKit.Label(sign, Enum.NormalId.Front, "🔴🟡🔵 BALL PIT", C.Purple, nil, 8)
	kit:CylY(10, 1, v(cx, 5, cz - r - 3), N.White, { Collide = false })
end

local function buildDisplays(kit, rng)
	for _, t in { { -40, 110 }, { 40, 110 } } do
		kit:CylY(14, 36, v(t[1], 7, t[2]), C.Mint)
		kit:CylY(1.5, 40, v(t[1], 14.75, t[2]), N.White, { Spawnable = true })
		WorldKit.Steps(kit, v(t[1], 0, t[2] + 26), v(0, 0, -1), 3, 4.6, 3, 10, { C.Pink, C.Yellow, C.Sky }, false)
		for i = 0, 2 do
			local a = i * 2.1
			kit:Box(v(7, 7, 7), CFrame.new(t[1] + math.cos(a) * 10, 19, t[2] + math.sin(a) * 10) * CFrame.Angles(0, a, 0), Palette.Pick(Palette.CandyList, rng), { Collide = false })
			kit:Box(v(7.2, 1.4, 7.2), CFrame.new(t[1] + math.cos(a) * 10, 19, t[2] + math.sin(a) * 10) * CFrame.Angles(0, a, 0), N.White, { Collide = false }) -- ribbon
		end
	end
end

function ToyStore.Build(parent: Instance, origin: CFrame): Folder
	local rng = Random.new(404)
	local folder, kit = WorldKit.Begin("ToyStore", origin)
	buildFloorAndWalls(kit)
	for i, x in { -125, -45, 45 } do
		shelf(kit, folder, origin, x, -110, 40, ({ C.Sky, C.Pink, C.Lime })[i], rng)
	end
	shelf(kit, folder, origin, 125, -40, 60, C.Orange, rng)
	buildGiraffe(kit)
	buildCheckout(kit)
	buildBallPit(kit)
	buildDisplays(kit, rng)
	WorldKit.Barrier(kit, W, D)
	WorldKit.SpawnPad(kit, folder, origin, v(0, 0, 160), C.Pink)

	WorldKit.HideZone(folder, origin, v(120, 5, 120), v(60, 10, 60), 10, "Ball pit")

	WorldKit.Patrol(folder, origin, { v(0, 0, 70), v(-85, 0, -40), v(-85, 0, 80), v(0, 0, -140), v(85, 0, -40), v(160, 0, 0), v(85, 0, 70) })
	WorldKit.SpawnArea(folder, origin, W - 10, D - 10, WALL_H + 30)
	return WorldKit.Finish(folder, kit, parent)
end

return ToyStore
