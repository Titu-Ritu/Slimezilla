--[[
	CandyPlanet — world 9 (Scale 40). A sugary planet, 520 x 520 studs.

	  back: the candy castle with a chocolate moat and a cookie drawbridge
	  everywhere: lollipop trees, gumdrop houses, candy cane fences, cupcake hills
	  CHOCOLATE RIVERS slow you down (sticky!)
	  hiding spots: inside a gumdrop house, under the drawbridge, inside the giant cupcake
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local ModelKit = require(Shared.ModelKit)
local Palette = require(Shared.Palette)
local WorldKit = require(script.Parent.WorldKit)

local C, P, N = Palette.Candy, Palette.Pastel, Palette.Neutral
local NEON, FABRIC = Enum.Material.Neon, Enum.Material.Fabric

local W, D = 520, 520
local HW, HD = W / 2, D / 2

local CHOCOLATE = Color3.fromRGB(85, 45, 25)
local GROUND = Color3.fromRGB(255, 175, 210)

local CandyPlanet = {}

local function v(x, y, z)
	return Vector3.new(x, y, z)
end

local function buildGround(kit, rng)
	kit:Box(v(W + 8, 4, D + 8), v(0, -2, 0), GROUND, { Spawnable = true })
	for _ = 1, 40 do -- sprinkles on the ground
		local p = v(rng:NextNumber(-HW + 10, HW - 10), 0.05, rng:NextNumber(-HD + 10, HD - 10))
		kit:Box(v(6, 0.1, 1.6), CFrame.new(p) * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0), Palette.Pick(Palette.CandyList, rng), { Collide = false })
	end
	-- frosting swirl path from the spawn to the castle
	kit:Box(v(44, 0.3, 360), v(0, 0.15, 30), N.White, { Spawnable = true })
	for i = 0, 17 do
		kit:Ball(6, v(-22 + (i % 2) * 44, 1, -150 + i * 20), Palette.CandyList[i % #Palette.CandyList + 1], { Collide = false })
	end
end

local function chocolateRiver(kit, from: Vector3, to: Vector3, width: number)
	local mid = (from + to) / 2
	local river = kit:Box(v(width, 0.5, (to - from).Magnitude), CFrame.lookAt(mid + v(0, 0.4, 0), to + v(0, 0.4, 0)), CHOCOLATE, { Reflectance = 0.15 })
	WorldKit.Hazard(river, "Chocolate")
	kit:Box(v(width + 4, 0.3, (to - from).Magnitude), CFrame.lookAt(mid + v(0, 0.2, 0), to + v(0, 0.2, 0)), Color3.fromRGB(150, 95, 65), { Collide = false })
	return river
end

local function lollipopTree(kit, x: number, z: number, h: number, color: Color3)
	kit:CylY(h, 3, v(x, h / 2, z), N.White)
	for i = 0, 3 do
		kit:Box(v(3.1, 1.6, 3.1), CFrame.new(x, h * (i + 0.5) / 4, z) * CFrame.Angles(0, i * 0.8, 0.5), C.Red, { Collide = false })
	end
	kit:Cyl(4, h * 0.6, v(x, h + h * 0.25, z), color, { Collide = false })
	kit:Cyl(4.2, h * 0.36, v(x, h + h * 0.25, z), N.White, { Collide = false })
	kit:Cyl(4.4, h * 0.16, v(x, h + h * 0.25, z), color, { Collide = false })
	kit:Box(v(4.6, 2, 2), CFrame.new(x, h + h * 0.05, z) * CFrame.Angles(0, 0, 0.6), C.Yellow, { Collide = false }) -- ribbon
end

local function gumdropHouse(kit, x: number, z: number, color: Color3, door: boolean)
	-- a big gumdrop dome with a door facing +Z (hide inside)
	local r = 26
	for i = 0, 13 do
		local a = i * math.pi * 2 / 14
		if not (door and a > math.pi * 0.38 and a < math.pi * 0.62) then
			kit:Box(v(12.2, 20, 3), CFrame.new(x + math.cos(a) * r, 10, z + math.sin(a) * r) * CFrame.Angles(0, -a + math.pi / 2, 0), color, { Reflectance = 0.1 })
		end
	end
	kit:Ellipsoid(v(58, 40, 58), v(x, 18, z), color, { Collide = false, Reflectance = 0.1 })
	for i = 0, 7 do -- sugar crystals
		local a = i * 0.8
		kit:Ball(3, v(x + math.cos(a) * 18, 26 + (i % 3) * 4, z + math.sin(a) * 18), N.White, { Collide = false })
	end
	if door then
		kit:Ellipsoid(v(14, 18, 2), v(x, 9, z + r + 1), CHOCOLATE, { Collide = false, Transparency = 0.2 })
		kit:Ball(2, v(x + 4, 9, z + r + 2), C.Yellow, { Collide = false })
	end
end

local function buildCastle(kit)
	local cx, cz = 0, -170
	local wall = Color3.fromRGB(255, 220, 240)
	kit:Box(v(160, 50, 60), v(cx, 25, cz), wall)
	kit:Box(v(164, 4, 64), v(cx, 51, cz), C.Pink, { Spawnable = true })
	for i = -7, 7 do -- battlements
		kit:Box(v(8, 8, 8), v(cx + i * 11, 57, cz + 30), wall)
	end
	for _, tx in { -80, 80 } do -- towers
		kit:CylY(90, 34, v(cx + tx, 45, cz + 10), P.Lilac)
		kit:CylY(4, 38, v(cx + tx, 92, cz + 10), C.Purple, { Collide = false })
		for j = 0, 3 do -- cone roof
			kit:CylY(10, 34 - j * 9, v(cx + tx, 98 + j * 9, cz + 10), C.Pink, { Collide = false })
		end
		kit:Ball(6, v(cx + tx, 136, cz + 10), C.Yellow, { Material = NEON, Collide = false })
	end
	-- the gate + cookie drawbridge over the chocolate moat
	kit:Box(v(30, 36, 2), v(cx, 18, cz + 30.5), CHOCOLATE)
	kit:Ellipsoid(v(30, 14, 2), v(cx, 36, cz + 30.5), CHOCOLATE, { Collide = false })
	for i = 0, 7 do -- gumdrop decorations on the wall
		kit:Ellipsoid(v(6, 7, 3), v(cx - 70 + i * 20, 44, cz + 31), Palette.CandyList[i + 1], { Collide = false })
	end
	chocolateRiver(kit, v(-HW, 0, cz + 52), v(HW, 0, cz + 52), 30)
	-- drawbridge: a cookie deck on posts (8 studs up), only small slimes fit under it
	local bz = cz + 52
	kit:Box(v(40, 3, 40), v(cx, 9.5, bz), Color3.fromRGB(220, 170, 110), { Spawnable = true })
	for i = 0, 5 do
		kit:Ball(4, v(cx - 14 + (i % 3) * 14, 11.2, bz - 10 + (i // 3) * 20), CHOCOLATE, { Collide = false }) -- chocolate chips
	end
	for _, p in { { -18, -18 }, { 18, -18 }, { -18, 18 }, { 18, 18 } } do -- corner posts
		kit:Box(v(3, 8, 3), v(cx + p[1], 4, bz + p[2]), Color3.fromRGB(200, 150, 95))
	end
	WorldKit.Steps(kit, v(cx, 0, bz + 28), v(0, 0, -1), 2, 4.5, 6, 16, { Color3.fromRGB(220, 170, 110) }, false)
end

local function buildCupcake(kit)
	-- a giant cupcake you can crawl inside (opening on the +X side)
	local cx, cz = 170, 60
	local r = 30
	for i = 0, 15 do
		local a = i * math.pi / 8
		if not (a < 0.3 or a > math.pi * 2 - 0.3) then
			kit:Box(v(12.5, 26, 3), CFrame.new(cx + math.cos(a) * r, 13, cz + math.sin(a) * r) * CFrame.Angles(0, -a + math.pi / 2, 0), if i % 2 == 0 then C.Sky else Palette.Lighten(C.Sky, 0.3))
		end
	end
	kit:Box(v(66, 3, 66), v(cx, 27.5, cz), Color3.fromRGB(200, 140, 90), { Spawnable = true }) -- cake roof
	kit:Ellipsoid(v(76, 30, 76), v(cx, 36, cz), P.Pink, { Collide = false }) -- frosting
	kit:Ellipsoid(v(46, 22, 46), v(cx, 50, cz), P.Pink, { Collide = false })
	kit:Ball(16, v(cx, 64, cz), C.Red, { Collide = false }) -- cherry
	kit:CylY(10, 1.4, v(cx + 2, 75, cz), Color3.fromRGB(90, 160, 80), { Collide = false })
end

local function candyCaneFence(kit, from: Vector3, to: Vector3)
	local dir = (to - from).Unit
	local len = (to - from).Magnitude
	for t = 0, len, 14 do
		local p = from + dir * t
		kit:CylY(18, 2.4, p + v(0, 9, 0), N.White)
		for i = 0, 3 do
			kit:Box(v(2.5, 1.4, 2.5), CFrame.new(p + v(0, 2 + i * 4.5, 0)) * CFrame.Angles(0, i, 0.5), C.Red, { Collide = false })
		end
		kit:Cyl(6, 2.4, CFrame.new(p + v(0, 19, 0)) * CFrame.Angles(0, math.atan2(-dir.X, -dir.Z), 0) * CFrame.new(-2, 0, 0), N.White, { Collide = false })
	end
end

function CandyPlanet.Build(parent: Instance, origin: CFrame): Folder
	local rng = Random.new(4040)
	local folder, kit = WorldKit.Begin("CandyPlanet", origin)
	buildGround(kit, rng)
	buildCastle(kit)
	buildCupcake(kit)
	gumdropHouse(kit, -150, 40, C.Lime, true)
	gumdropHouse(kit, -170, 170, C.Orange, false)
	gumdropHouse(kit, 120, 190, C.Purple, false)
	chocolateRiver(kit, v(-HW, 0, 100), v(-40, 0, 120), 22)
	chocolateRiver(kit, v(40, 0, -20), v(HW, 0, -40), 22)
	for _, t in { { -100, -60, 50, C.Pink }, { 80, 110, 46, C.Sky }, { -220, -20, 54, C.Purple }, { 210, 160, 44, C.Orange }, { 60, -80, 40, C.Mint }, { -60, 200, 42, C.Yellow } } do
		lollipopTree(kit, t[1], t[2], t[3], t[4])
	end
	candyCaneFence(kit, v(-60, 0, 230), v(-200, 0, 230))
	candyCaneFence(kit, v(60, 0, 230), v(200, 0, 230))
	WorldKit.Barrier(kit, W, D)
	WorldKit.SpawnPad(kit, folder, origin, v(0, 0, 210), C.Pink)

	WorldKit.HideZone(folder, origin, v(-150, 9, 40), v(40, 18, 40), 12, "Gumdrop house")
	WorldKit.HideZone(folder, origin, v(0, 4, -118), v(38, 8, 34), 7, "Under the drawbridge")
	WorldKit.HideZone(folder, origin, v(170, 12, 60), v(50, 24, 50), 12, "Giant cupcake")

	WorldKit.Patrol(folder, origin, { v(0, 0, 100), v(110, 0, 40), v(100, 0, -80), v(-60, 0, -90), v(-110, 0, -20), v(-80, 0, 160), v(80, 0, 150) })
	WorldKit.SpawnArea(folder, origin, W - 10, D - 10, 200)
	return WorldKit.Finish(folder, kit, parent)
end

return CandyPlanet
