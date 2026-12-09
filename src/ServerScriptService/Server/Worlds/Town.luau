--[[
	Town — world 5 (Scale 7). A cheerful little town, 480 x 480 studs.

	  a + shaped main road with crosswalks; sidewalks everywhere
	  four blocks: houses (NW), shops (NE), a park with a fountain (SW), school (SE)
	  hiding spots: the bus stop shelter, a storm drain tunnel, the park bandstand
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local ModelKit = require(Shared.ModelKit)
local Palette = require(Shared.Palette)
local WorldKit = require(script.Parent.WorldKit)

local C, P, N = Palette.Candy, Palette.Pastel, Palette.Neutral
local GRASS, NEON, GLASS = Enum.Material.Grass, Enum.Material.Neon, Enum.Material.Glass

local W, D = 480, 480
local HW, HD = W / 2, D / 2
local ROAD = 40 -- road width
local ASPHALT = Color3.fromRGB(90, 95, 115)
local SIDEWALK = Color3.fromRGB(225, 222, 230)

local Town = {}

local function v(x, y, z)
	return Vector3.new(x, y, z)
end

local function buildGround(kit)
	kit:Box(v(W + 8, 4, D + 8), v(0, -2, 0), SIDEWALK, { Spawnable = true })
	-- roads (+ shape) with dashed lines and crosswalks
	kit:Box(v(W, 0.2, ROAD), v(0, 0.1, 0), ASPHALT, { Spawnable = true })
	kit:Box(v(ROAD, 0.2, D), v(0, 0.1, 0), ASPHALT, { Spawnable = true })
	for t = -HW + 10, HW - 10, 24 do
		if math.abs(t) > ROAD then
			kit:Box(v(10, 0.06, 1.2), v(t, 0.22, 0), C.Yellow, { Collide = false })
			kit:Box(v(1.2, 0.06, 10), v(0, 0.22, t), C.Yellow, { Collide = false })
		end
	end
	for _, side in { -1, 1 } do
		for i = -3, 3 do
			kit:Box(v(4, 0.06, 12), v(side * (ROAD / 2 + 8), 0.22, i * 5.5), N.White, { Collide = false })
			kit:Box(v(12, 0.06, 4), v(i * 5.5, 0.22, side * (ROAD / 2 + 8)), N.White, { Collide = false })
		end
	end
	-- curbs
	for _, s in { -1, 1 } do
		kit:Box(v(W, 1, 1.2), v(0, 0.5, s * (ROAD / 2 + 0.6)), N.White, { Collide = false })
		kit:Box(v(1.2, 1, D), v(s * (ROAD / 2 + 0.6), 0.5, 0), N.White, { Collide = false })
	end
end

local function house(kit, x: number, z: number, wall: Color3, roof: Color3, face: number)
	local cf = CFrame.new(x, 0, z) * CFrame.Angles(0, face, 0)
	kit:Box(v(46, 34, 40), cf * CFrame.new(0, 17, 0), wall)
	kit:Box(v(52, 4, 26), cf * CFrame.new(0, 40, -9) * CFrame.Angles(math.rad(35), 0, 0), roof, { Spawnable = true })
	kit:Box(v(52, 4, 26), cf * CFrame.new(0, 40, 9) * CFrame.Angles(math.rad(-35), 0, 0), roof, { Spawnable = true })
	kit:Box(v(46, 14, 38), cf * CFrame.new(0, 40, 0), wall, { Collide = false }) -- gable fill
	kit:Box(v(12, 20, 1), cf * CFrame.new(0, 10, -20.2), Palette.Darken(roof, 0.2)) -- door
	kit:Ball(1.8, (cf * CFrame.new(4, 10, -21)).Position, C.Yellow, { Collide = false })
	for _, wx in { -14, 14 } do
		kit:Box(v(10, 10, 1), cf * CFrame.new(wx, 22, -20.2), P.Sky, { Material = GLASS, Transparency = 0.2 })
		kit:Box(v(12, 1.2, 2), cf * CFrame.new(wx, 16.4, -20.6), N.White, { Collide = false })
	end
	kit:Box(v(5, 12, 5), cf * CFrame.new(14, 50, 6), Color3.fromRGB(190, 110, 90)) -- chimney
	-- little front garden
	kit:Box(v(30, 1, 10), cf * CFrame.new(0, 0.5, -30), Color3.fromRGB(122, 210, 98), { Material = GRASS, Spawnable = true })
	for i = -2, 2 do
		kit:Ball(4, (cf * CFrame.new(i * 6, 2.5, -32)).Position, Palette.CandyList[(i + 5) % #Palette.CandyList + 1], { Collide = false })
	end
end

local function shop(kit, x: number, z: number, wall: Color3, awning: Color3, label: string)
	kit:Box(v(60, 40, 44), v(x, 20, z), wall)
	kit:Box(v(48, 18, 1), v(x, 14, z + 22.2), Color3.fromRGB(200, 235, 255), { Material = GLASS, Transparency = 0.25 })
	for i = 0, 5 do -- striped awning
		kit:Box(v(10, 1.2, 12), CFrame.new(x - 25 + i * 10, 26, z + 27) * CFrame.Angles(math.rad(-20), 0, 0), if i % 2 == 0 then awning else N.White, { Collide = false })
	end
	local sign = kit:Box(v(44, 8, 1), v(x, 34, z + 22.3), N.White, { Collide = false })
	ModelKit.Label(sign, Enum.NormalId.Back, label, Palette.Darken(awning, 0.3), nil, 8)
	kit:Box(v(62, 2, 46), v(x, 41, z), Palette.Darken(wall, 0.15), { Spawnable = true })
end

local function tree(kit, x: number, z: number, s: number)
	kit:CylY(s * 1.2, s * 0.3, v(x, s * 0.6, z), N.WoodDark)
	kit:Ball(s * 1.4, v(x, s * 1.6, z), Color3.fromRGB(96, 196, 104), { Collide = false })
	kit:Ball(s, v(x + s * 0.4, s * 2, z), Color3.fromRGB(120, 214, 110), { Collide = false })
end

local function buildPark(kit)
	local cx, cz = -130, 130
	kit:Box(v(180, 1, 180), v(cx, 0.5, cz), Color3.fromRGB(122, 210, 98), { Material = GRASS, Spawnable = true })
	-- fountain
	kit:CylY(6, 50, v(cx, 3, cz), Color3.fromRGB(230, 225, 240))
	kit:CylY(1, 44, v(cx, 6.2, cz), Color3.fromRGB(100, 190, 255), { Material = GLASS, Transparency = 0.25, Spawnable = true })
	kit:CylY(16, 6, v(cx, 12, cz), Color3.fromRGB(230, 225, 240))
	kit:CylY(3, 18, v(cx, 21, cz), Color3.fromRGB(230, 225, 240))
	kit:Ball(8, v(cx, 26, cz), Color3.fromRGB(140, 210, 255), { Material = GLASS, Transparency = 0.3, Collide = false })
	-- bandstand (hide under the stage: low gap)
	local bx, bz = cx + 40, cz - 50
	kit:CylY(2, 50, v(bx, 9, bz), N.White, { Spawnable = true })
	for i = 0, 5 do
		local a = i * math.pi / 3
		kit:CylY(9, 2, v(bx + math.cos(a) * 22, 4, bz + math.sin(a) * 22), N.White)
		kit:CylY(24, 2, v(bx + math.cos(a) * 22, 22, bz + math.sin(a) * 22), C.Red)
	end
	kit:Ellipsoid(v(56, 16, 56), v(bx, 36, bz), C.Red, { Collide = false })
	kit:Ball(4, v(bx, 45, bz), C.Yellow, { Collide = false })
	tree(kit, cx - 60, cz - 50, 20)
	tree(kit, cx - 55, cz + 55, 22)
	tree(kit, cx + 60, cz + 60, 18)
	-- benches
	for _, b in { { cx - 30, cz + 30 }, { cx + 30, cz + 30 } } do
		kit:Box(v(20, 1.6, 6), v(b[1], 6, b[2]), N.Wood, { Spawnable = true })
		kit:Box(v(20, 6, 1.4), v(b[1], 10, b[2] + 3), N.Wood)
		kit:Box(v(1.4, 6, 5), v(b[1] - 9, 3, b[2]), N.Ink)
		kit:Box(v(1.4, 6, 5), v(b[1] + 9, 3, b[2]), N.Ink)
	end
end

local function buildSchool(kit)
	local cx, cz = 140, 140
	local brick = Color3.fromRGB(240, 140, 120)
	kit:Box(v(120, 50, 60), v(cx, 25, cz + 20), brick)
	kit:Box(v(126, 3, 66), v(cx, 51.5, cz + 20), N.White, { Spawnable = true })
	kit:Box(v(24, 30, 1), v(cx, 15, cz - 10.2), C.Sky)
	local sign = kit:Box(v(60, 10, 1), v(cx, 42, cz - 10.4), N.White, { Collide = false })
	ModelKit.Label(sign, Enum.NormalId.Front, "🏫 SLIME SCHOOL", C.Red, nil, 6)
	for _, wx in { -44, -26, 26, 44 } do
		for _, wy in { 16, 34 } do
			kit:Box(v(12, 10, 1), v(cx + wx, wy, cz - 10.3), P.Sky, { Material = GLASS, Transparency = 0.2 })
		end
	end
	kit:CylY(70, 1.6, v(cx - 55, 35, cz - 20), N.White) -- flag pole
	kit:Box(v(0.5, 12, 18), v(cx - 55, 62, cz - 29), C.Sky, { Collide = false })
	-- playground slide
	kit:Box(v(14, 22, 14), v(cx + 20, 11, cz - 50), C.Yellow)
	kit:Box(v(10, 2, 40), CFrame.new(cx + 20, 11, cz - 72) * CFrame.Angles(math.rad(30), 0, 0), C.Red, { Spawnable = true })
	WorldKit.Steps(kit, v(cx + 20, 0, cz - 30), v(0, 0, -1), 5, 4.4, 3, 10, { C.Mint, C.Sky }, false)
end

local function buildBusStop(kit)
	-- bus stop shelter on the east road: small slimes hide behind the glass bench box
	local cx, cz = 70, -30
	kit:Box(v(30, 1, 14), v(cx, 0.5, cz), SIDEWALK, { Spawnable = true })
	kit:Box(v(30, 22, 1), v(cx, 11, cz - 7), Color3.fromRGB(200, 235, 255), { Material = GLASS, Transparency = 0.4 })
	kit:Box(v(1, 22, 14), v(cx - 15, 11, cz), Color3.fromRGB(200, 235, 255), { Material = GLASS, Transparency = 0.4 })
	kit:Box(v(1, 22, 14), v(cx + 15, 11, cz), Color3.fromRGB(200, 235, 255), { Material = GLASS, Transparency = 0.4 })
	kit:Box(v(34, 2, 18), v(cx, 23, cz), C.Red, { Spawnable = true })
	kit:Box(v(26, 1.6, 7), v(cx, 8, cz - 3), C.Yellow, { Spawnable = true }) -- bench seat (hide underneath)
	kit:Box(v(1.6, 7.2, 7), v(cx - 12, 3.6, cz - 3), C.Yellow)
	kit:Box(v(1.6, 7.2, 7), v(cx + 12, 3.6, cz - 3), C.Yellow)
	kit:Box(v(26, 6, 1), v(cx, 12, cz - 6.2), C.Yellow)
	local sign = kit:Box(v(10, 10, 1), v(cx + 20, 26, cz), N.White, { Collide = false })
	ModelKit.Label(sign, Enum.NormalId.Front, "🚌", C.Red, nil, 8)
	kit:CylY(26, 1, v(cx + 20, 13, cz), N.Ink)
end

local function buildDrain(kit)
	-- a storm drain pipe under a little bridge: a tunnel along the north road edge
	local cx, cz = -90, -40
	kit:Cyl(40, 16, v(cx, 7, cz), Color3.fromRGB(150, 160, 175), { Collide = false })
	kit:Box(v(40, 2, 18), v(cx, 15, cz), Color3.fromRGB(150, 160, 175), { Spawnable = true })
	kit:Box(v(40, 14, 2), v(cx, 7, cz - 8), Color3.fromRGB(150, 160, 175))
	kit:Box(v(40, 14, 2), v(cx, 7, cz + 8), Color3.fromRGB(150, 160, 175))
	kit:Cyl(1, 17, v(cx - 20, 7, cz), Color3.fromRGB(110, 120, 135), { Collide = false })
	kit:Cyl(1, 17, v(cx + 20, 7, cz), Color3.fromRGB(110, 120, 135), { Collide = false })
end

local function buildStreetBits(kit)
	-- streetlamps, fire hydrants, cones
	for _, p in { { -60, -26 }, { 60, 26 }, { -160, 26 }, { 160, -26 }, { -26, 140 }, { 26, -140 } } do
		kit:CylY(40, 1.6, v(p[1], 20, p[2]), N.Ink)
		kit:Ball(6, v(p[1], 41, p[2]), Color3.fromRGB(255, 240, 180), { Material = NEON, Collide = false })
	end
	for _, p in { { -100, 24 }, { 120, -24 } } do
		kit:CylY(6, 3, v(p[1], 3, p[2]), C.Red)
		kit:Ball(3.2, v(p[1], 6.4, p[2]), C.Red)
	end
	-- a parked car
	kit:RoundedBox(v(14, 7, 28), v(-26, 5, -100), C.Sky, 3)
	kit:Ellipsoid(v(12, 7, 14), v(-26, 10, -100), Color3.fromRGB(200, 235, 255), { Collide = false })
	for _, w in { { -7, -9 }, { 7, -9 }, { -7, 9 }, { 7, 9 } } do
		kit:Cyl(2, 6, v(-26 + w[1], 3, -100 + w[2]), N.Ink, { Collide = false })
	end
end

function Town.Build(parent: Instance, origin: CFrame): Folder
	local folder, kit = WorldKit.Begin("Town", origin)
	buildGround(kit)
	-- NW: houses facing the roads
	house(kit, -90, -90, Color3.fromRGB(255, 220, 180), C.Red, math.pi / 2)
	house(kit, -170, -90, Color3.fromRGB(200, 230, 255), C.Blue, 0)
	house(kit, -90, -180, Color3.fromRGB(220, 255, 210), C.Purple, 0)
	house(kit, -180, -180, Color3.fromRGB(255, 210, 230), C.Orange, 0)
	-- NE: shops
	shop(kit, 90, -110, Color3.fromRGB(255, 230, 240), C.Pink, "🍦 ICE CREAM")
	shop(kit, 170, -110, Color3.fromRGB(230, 245, 255), C.Sky, "🧸 TOYS")
	shop(kit, 130, -190, Color3.fromRGB(255, 245, 210), C.Orange, "🥐 BAKERY")
	buildPark(kit)
	buildSchool(kit)
	buildBusStop(kit)
	buildDrain(kit)
	buildStreetBits(kit)
	tree(kit, 60, 70, 16)
	tree(kit, -60, 70, 14)
	WorldKit.Barrier(kit, W, D)
	WorldKit.SpawnPad(kit, folder, origin, v(-40, 0, 200), C.Sky)

	WorldKit.HideZone(folder, origin, v(70, 3.6, -33), v(22, 7.2, 7), 6.5, "Under the bus stop bench")
	WorldKit.HideZone(folder, origin, v(-90, 6, -40), v(40, 12, 14), 11, "Storm drain")
	WorldKit.HideZone(folder, origin, v(-90, 4, 80), v(36, 8, 36), 7, "Under the bandstand")

	WorldKit.Patrol(folder, origin, { v(0, 0, 0), v(150, 0, 0), v(0, 0, -150), v(-150, 0, 0), v(0, 0, 150), v(-40, 0, 60), v(60, 0, -60) })
	WorldKit.SpawnArea(folder, origin, W - 10, D - 10, 140)
	return WorldKit.Finish(folder, kit, parent)
end

return Town
