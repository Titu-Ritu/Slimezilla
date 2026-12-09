--[[
	Kitchen — world 2 (Scale 1.5). A giant cartoon kitchen, 300 x 300 studs.

	  back wall: long counter with sink (window above), stove + oven, tall fridge
	  left wall: counter with an open cabinet (hiding spot), cookbook stairs up
	  middle: kitchen island with cookbook stairs on its end
	  front-right: table and chairs (hide underneath)   front-left: paper grocery bag (hide inside)

	Countertops are Spawnable: climb up for the good stuff.
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local ModelKit = require(Shared.ModelKit)
local Palette = require(Shared.Palette)
local WorldKit = require(script.Parent.WorldKit)

local C, P, N = Palette.Candy, Palette.Pastel, Palette.Neutral
local WOOD, GLASS, NEON, METAL = Enum.Material.Wood, Enum.Material.Glass, Enum.Material.Neon, Enum.Material.Metal

local W, D, WALL_H = 300, 300, 110
local HW, HD = W / 2, D / 2
local COUNTER_H = 36
local TOP = COUNTER_H + 2 -- countertop surface height

local WALL = Color3.fromRGB(255, 236, 176)
local CABINET = Color3.fromRGB(150, 214, 200)
local COUNTERTOP = Color3.fromRGB(250, 250, 255)
local STEEL = Color3.fromRGB(205, 210, 220)
local BOOKS = { C.Red, C.Blue, C.Yellow, C.Mint, C.Purple, C.Orange, C.Pink, C.Sky }

local Kitchen = {}

local function v(x, y, z)
	return Vector3.new(x, y, z)
end

local function buildFloor(kit)
	kit:Box(v(W + 8, 2, D + 8), v(0, -1, 0), Color3.fromRGB(250, 248, 240), { Spawnable = true })
	-- checkerboard tiles (paper-thin, no collision: the floor below does the work)
	for i = 0, 9 do
		for j = 0, 9 do
			if (i + j) % 2 == 0 then
				kit:Box(v(30, 0.04, 30), v(-HW + 15 + i * 30, 0.02, -HD + 15 + j * 30), Color3.fromRGB(176, 228, 214), { Collide = false })
			end
		end
	end
	-- a cozy mat in front of the sink
	kit:RoundedBox(v(50, 0.2, 18), v(-60, 0.1, -108), C.Pink, 6, { Material = Enum.Material.Fabric, Spawnable = true })
end

local function buildWalls(kit)
	-- back wall with a window hole above the sink (x -93..-27, y 52..96)
	kit:Box(v(57, WALL_H, 4), v(-121.5, WALL_H / 2, -HD - 2), WALL)
	kit:Box(v(177, WALL_H, 4), v(61.5, WALL_H / 2, -HD - 2), WALL)
	kit:Box(v(66, 52, 4), v(-60, 26, -HD - 2), WALL)
	kit:Box(v(66, 14, 4), v(-60, 103, -HD - 2), WALL)
	-- sunny garden outside the window
	kit:Box(v(400, 2, 300), v(-60, 20, -HD - 160), Color3.fromRGB(120, 214, 110), { Material = Enum.Material.Grass, Collide = false })
	kit:Ball(40, v(-20, 70, -HD - 200), Color3.fromRGB(100, 200, 100), { Collide = false })
	kit:Ball(30, v(-110, 60, -HD - 170), Color3.fromRGB(120, 215, 110), { Collide = false })
	kit:Box(v(W, WALL_H, 4), v(0, WALL_H / 2, HD + 2), WALL)
	kit:Box(v(4, WALL_H, D + 8), v(-HW - 2, WALL_H / 2, 0), WALL)
	kit:Box(v(4, WALL_H, D + 8), v(HW + 2, WALL_H / 2, 0), WALL)
	-- tiled backsplash strip above the counters
	kit:Box(v(W, 20, 0.4), v(0, TOP + 10, -HD + 0.2), Color3.fromRGB(200, 236, 255), { Collide = false })
	kit:Box(v(0.4, 20, 140), v(-HW + 0.2, TOP + 10, -50), Color3.fromRGB(200, 236, 255), { Collide = false })
	for i = 0, 14 do
		kit:Box(v(0.6, 20, 0.5), v(-HW + 10 + i * 20, TOP + 10, -HD + 0.3), N.White, { Collide = false })
	end
	-- baseboards + top trim
	kit:Box(v(W, 3, 1), v(0, 1.5, HD - 0.5), N.White)
	kit:Box(v(1, 3, D), v(HW - 0.5, 1.5, 0), N.White)
	kit:Box(v(W + 8, 3, 6), v(0, WALL_H, -HD - 2), N.White)
	kit:Box(v(W + 8, 3, 6), v(0, WALL_H, HD + 2), N.White)
	kit:Box(v(6, 3, D + 8), v(-HW - 2, WALL_H, 0), N.White)
	kit:Box(v(6, 3, D + 8), v(HW + 2, WALL_H, 0), N.White)
end

local function knob(kit, pos: Vector3)
	kit:Ball(1.6, pos, C.Yellow, { Collide = false })
end

-- Back counter (sink + stove), with a window above the sink
local function buildBackCounter(kit)
	local x0, x1 = -HW, 70
	local len = x1 - x0
	local cx = (x0 + x1) / 2
	local z = -HD + 15
	kit:Box(v(len, COUNTER_H, 30), v(cx, COUNTER_H / 2, z), CABINET, { Material = WOOD })
	kit:Box(v(len + 2, 2, 32), v(cx, COUNTER_H + 1, z + 1), COUNTERTOP, { Spawnable = true, Reflectance = 0.05 })
	kit:Box(v(len, 4, 0.6), v(cx, 2, z + 15.2), Palette.Darken(CABINET, 0.25), { Collide = false }) -- toe kick
	for x = x0 + 12, x1 - 12, 24 do -- cabinet doors
		kit:Box(v(20, 26, 0.6), v(x, 17, z + 15.3), Palette.Lighten(CABINET, 0.2), { Collide = false })
		knob(kit, v(x + 7, 22, z + 16))
	end

	-- sink with a window above
	local sx = -60
	kit:Box(v(36, 0.4, 20), v(sx, TOP + 0.1, z), STEEL, { Material = METAL, Collide = false })
	kit:Box(v(32, 0.5, 16), v(sx, TOP + 0.15, z), Color3.fromRGB(160, 170, 185), { Material = METAL, Collide = false })
	kit:CylY(10, 2, v(sx, TOP + 5, z - 11), STEEL, { Material = METAL })
	kit:Cyl(9, 2, v(sx, TOP + 10, z - 7), STEEL, { Material = METAL, Collide = false })
	kit:Box(v(64, 44, 0.6), v(sx, 74, -HD - 1), Color3.fromRGB(170, 220, 255), { Material = GLASS, Transparency = 0.45, Collide = false })
	kit:Box(v(70, 3, 6), v(sx, 50.5, -HD + 1), N.White) -- sill
	kit:Box(v(70, 3, 3), v(sx, 97.5, -HD), N.White)
	kit:Box(v(3, 50, 3), v(sx - 33.5, 74, -HD), N.White)
	kit:Box(v(3, 50, 3), v(sx + 33.5, 74, -HD), N.White)
	kit:Box(v(1.5, 44, 1.5), v(sx, 74, -HD - 0.5), N.White, { Collide = false })
	kit:CylY(5, 5, v(sx - 20, 54, -HD + 2), C.Orange) -- little plant pots on the sill
	kit:Ball(6, v(sx - 20, 59, -HD + 2), Color3.fromRGB(110, 200, 120), { Collide = false })
	kit:CylY(5, 5, v(sx + 20, 54, -HD + 2), C.Sky)
	kit:Ball(5, v(sx + 20, 58.5, -HD + 2), C.Pink, { Collide = false })

	-- stove + oven
	local ox = 30
	kit:Box(v(36, 1, 28), v(ox, TOP + 0.5, z), Color3.fromRGB(60, 60, 75), { Spawnable = true })
	for _, b in { { -9, -6 }, { 9, -6 }, { -9, 7 }, { 9, 7 } } do
		kit:CylY(0.3, 10, v(ox + b[1], TOP + 1.1, z + b[2]), Color3.fromRGB(40, 40, 50), { Collide = false })
		local burner = kit:CylY(0.6, 7, v(ox + b[1], TOP + 1.2, z + b[2]), Color3.fromRGB(255, 110, 80), { Material = NEON, Transparency = 0.45, Collide = false })
		WorldKit.Hazard(burner, "HotPlate") -- hot! touching a burner knocks toys out of you
	end
	kit:Box(v(34, 22, 0.8), v(ox, 16, z + 15.4), Color3.fromRGB(60, 60, 75), { Collide = false }) -- oven door
	kit:Box(v(24, 10, 0.4), v(ox, 17, z + 15.9), Color3.fromRGB(255, 170, 90), { Material = NEON, Transparency = 0.5, Collide = false })
	kit:Cyl(26, 1.4, v(ox, 28, z + 16.5), STEEL, { Material = METAL, Collide = false })
	-- a big friendly pot on the stove
	kit:CylY(12, 16, v(ox + 9, TOP + 7, z - 6), C.Red, { Reflectance = 0.1 })
	kit:CylY(1.2, 17, v(ox + 9, TOP + 13.6, z - 6), Palette.Darken(C.Red, 0.2))
	kit:Ball(3, v(ox + 9, TOP + 15, z - 6), N.White)

	-- upper cabinets (not over the window)
	for _, ux in { -125, -100, 0, 25, 50 } do
		kit:Box(v(22, 26, 16), v(ux, 82, -HD + 8), Palette.Lighten(CABINET, 0.1), { Material = WOOD })
		kit:Box(v(18, 22, 0.5), v(ux, 82, -HD + 16.2), Palette.Lighten(CABINET, 0.3), { Collide = false })
		knob(kit, v(ux + 6, 74, -HD + 16.8))
	end
end

-- Left counter with an open cabinet you can hide in, and cookbook stairs
local function buildLeftCounter(kit)
	local x = -HW + 15
	local function segment(z0, z1)
		local len = z1 - z0
		kit:Box(v(30, COUNTER_H, len), v(x, COUNTER_H / 2, (z0 + z1) / 2), CABINET, { Material = WOOD })
		for zz = z0 + 10, z1 - 10, 20 do
			kit:Box(v(0.6, 26, 17), v(x + 15.3, 17, zz), Palette.Lighten(CABINET, 0.2), { Collide = false })
			knob(kit, v(x + 16, 22, zz - 6))
		end
	end
	segment(-120, -64)
	segment(-36, 20)
	-- the open cabinet: floor, back and roof, door swung open
	kit:Box(v(30, 2, 28), v(x, 1, -50), Palette.Darken(CABINET, 0.15))
	kit:Box(v(2, COUNTER_H, 28), v(-HW + 1, COUNTER_H / 2, -50), Palette.Darken(CABINET, 0.3))
	kit:Box(v(30, 3, 28), v(x, COUNTER_H - 1.5, -50), CABINET, { Material = WOOD })
	kit:Box(v(18, 26, 0.6), CFrame.new(x + 22, 17, -36) * CFrame.Angles(0, math.rad(-70), 0), Palette.Lighten(CABINET, 0.2), { Collide = false })
	kit:Box(v(26, 12, 10), v(x - 2, 8, -58), C.Yellow, { Collide = false }) -- a bag of flour inside
	kit:Box(v(32, 2, 140), v(x + 1, COUNTER_H + 1, -50), COUNTERTOP, { Spawnable = true, Reflectance = 0.05 })

	-- cookbook stairs up to the counter
	WorldKit.Steps(kit, v(-92, 0, 0), v(-1, 0, 0), 8, 4.5, 4, 14, BOOKS, false)
	-- canisters + cutting board on top
	for i, c in { C.Pink, C.Mint, C.Sky } do
		kit:CylY(10 - i, 8, v(x - 4, TOP + (10 - i) / 2, -100 + i * 10), c, { Collide = false })
		kit:CylY(1, 8.6, v(x - 4, TOP + 10 - i, -100 + i * 10), N.White, { Collide = false })
	end
	kit:RoundedBox(v(16, 1, 24), v(x, TOP + 0.5, -10), N.Wood, 3, { Material = WOOD, Spawnable = true })
end

local function buildFridge(kit)
	local x, z = 112, -HD + 18
	kit:RoundedBox(v(50, 108, 36), v(x, 54, z), Color3.fromRGB(235, 245, 255), 4, { Reflectance = 0.08 })
	kit:Box(v(48, 0.6, 0.6), v(x, 70, z + 18.2), Color3.fromRGB(190, 200, 215), { Collide = false })
	kit:CylY(26, 2, v(x - 20, 92, z + 19.5), STEEL, { Material = METAL, Collide = false }) -- handles
	kit:CylY(36, 2, v(x - 20, 40, z + 19.5), STEEL, { Material = METAL, Collide = false })
	for i, m in { { -6, 88, C.Red }, { 8, 80, C.Yellow }, { 2, 50, C.Mint }, { 14, 40, C.Purple }, { -4, 30, C.Pink } } do -- magnets + a drawing
		kit:Box(v(5, 5, 0.6), v(x + m[1], m[2], z + 18.4), m[3], { Collide = false })
	end
	local drawing = kit:Box(v(12, 14, 0.3), v(x + 6, 60, z + 18.4), N.White, { Collide = false })
	ModelKit.Label(drawing, Enum.NormalId.Front, "🌈", N.White, nil, 6)
end

local function buildIsland(kit)
	local cx, cz = 10, -10
	kit:Box(v(96, COUNTER_H, 36), v(cx, COUNTER_H / 2, cz), Color3.fromRGB(205, 190, 255), { Material = WOOD })
	kit:Box(v(104, 2, 44), v(cx, COUNTER_H + 1, cz), COUNTERTOP, { Spawnable = true, Reflectance = 0.05 })
	for x = cx - 36, cx + 36, 24 do
		kit:Box(v(20, 26, 0.6), v(x, 17, cz + 18.3), Color3.fromRGB(225, 215, 255), { Collide = false })
		knob(kit, v(x + 7, 22, cz + 19))
	end
	WorldKit.Steps(kit, v(92, 0, cz), v(-1, 0, 0), 8, 4.5, 4, 14, BOOKS, false)
	-- fruit bowl
	kit:CylY(4, 18, v(cx - 25, TOP + 2, cz), Color3.fromRGB(255, 220, 150), { Collide = false })
	for i, c in { C.Red, C.Orange, C.Lime, C.Yellow } do
		kit:Ball(6, v(cx - 25 + (i - 2.5) * 4, TOP + 6, cz + (i % 2) * 3 - 1.5), c, { Collide = false })
	end
	-- pendant lamps
	for _, lx in { cx - 30, cx + 30 } do
		kit:CylY(40, 0.6, v(lx, WALL_H - 20, cz), N.Ink, { Collide = false })
		local shade = kit:CylY(8, 14, v(lx, WALL_H - 44, cz), C.Mint, { Collide = false })
		kit:Ball(5, v(lx, WALL_H - 48, cz), Color3.fromRGB(255, 240, 200), { Material = NEON, Collide = false })
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 225, 180)
		light.Brightness = 1.2
		light.Range = 50
		light.Shadows = false
		light.Parent = shade
	end
end

local function buildTable(kit)
	local cx, cz = 80, 90
	local wood = Color3.fromRGB(240, 196, 140)
	kit:RoundedBox(v(60, 3, 40), v(cx, 30, cz), wood, 4, { Material = WOOD, Spawnable = true })
	for _, l in { { -26, -16 }, { 26, -16 }, { -26, 16 }, { 26, 16 } } do
		kit:CylY(28.5, 3, v(cx + l[1], 14.25, cz + l[2]), Palette.Darken(wood, 0.2), { Material = WOOD })
	end
	kit:CylY(0.3, 30, v(cx, 31.65, cz), Color3.fromRGB(255, 200, 220), { Material = Enum.Material.Fabric, Collide = false }) -- placemat
	kit:CylY(1, 14, v(cx, 32, cz), N.White, { Collide = false }) -- plate
	kit:CylY(2, 10, v(cx, 33.5, cz), Color3.fromRGB(255, 220, 150), { Collide = false }) -- pancakes!
	kit:CylY(0.6, 6, v(cx, 34.8, cz), C.Yellow, { Collide = false })
	for _, side in { -1, 1 } do -- chairs
		local chz = cz + side * 28
		kit:RoundedBox(v(18, 2, 16), v(cx, 18, chz), C.Pink, 3)
		for _, l in { { -7, -6 }, { 7, -6 }, { -7, 6 }, { 7, 6 } } do
			kit:CylY(17, 1.6, v(cx + l[1], 8.5, chz + l[2]), N.White)
		end
		kit:Box(v(18, 18, 1.6), v(cx, 28, chz + side * 7.5), C.Pink)
	end
end

local function buildGroceryBag(kit)
	local cx, cz = -60, 100
	local paper = Color3.fromRGB(214, 170, 120)
	-- lying on its side, open end facing the room centre (+X)
	kit:Box(v(26, 1, 18), v(cx, 0.5, cz), paper)
	kit:Box(v(26, 1, 18), v(cx, 16.5, cz), paper)
	kit:Box(v(26, 16, 1), v(cx, 8.5, cz - 8.5), paper)
	kit:Box(v(26, 16, 1), v(cx, 8.5, cz + 8.5), paper)
	kit:Box(v(1, 17, 18), v(cx - 12.5, 8.5, cz), Palette.Darken(paper, 0.1))
	local side = kit:Box(v(14, 8, 0.2), v(cx, 9, cz + 9.1), paper, { Collide = false })
	ModelKit.Label(side, Enum.NormalId.Back, "🛒 BAG", N.Ink, nil, 10)
	kit:Ball(8, v(cx - 4, 4.5, cz - 2), C.Red, { Collide = false }) -- apple + carrot peeking out
	kit:Cyl(10, 3, CFrame.new(cx + 6, 2.5, cz + 4) * CFrame.Angles(0, 0.4, 0), C.Orange, { Collide = false })
end

local function buildDecor(kit)
	-- wall clock shaped like a plate, on the right wall
	kit:Cyl(1, 22, v(HW - 0.5, 72, 40), N.White)
	kit:Cyl(1.2, 18, v(HW - 0.7, 72, 40), C.Sky)
	kit:Box(v(0.3, 7, 1), v(HW - 1.4, 75, 40), N.Ink, { Collide = false })
	kit:Box(v(0.3, 1, 6), v(HW - 1.5, 72, 37.5), N.Ink, { Collide = false })
	-- hanging rack of utensils on the left wall
	kit:Cyl(60, 1.4, CFrame.new(-HW + 3, 66, 60) * CFrame.Angles(0, math.pi / 2, 0), STEEL, { Material = METAL, Collide = false })
	for i, c in { C.Red, C.Mint, C.Orange, C.Sky } do
		local z = 40 + i * 9
		kit:CylY(14, 1, v(-HW + 3, 58, z), STEEL, { Material = METAL, Collide = false })
		kit:Ellipsoid(v(1.6, 6, 5), v(-HW + 3, 49, z), c, { Collide = false })
	end
	-- trash can (solid, climbable lid)
	kit:CylY(26, 18, v(130, 13, 130), C.Mint)
	kit:CylY(2, 19, v(130, 27, 130), Palette.Darken(C.Mint, 0.2), { Spawnable = true })
end

function Kitchen.Build(parent: Instance, origin: CFrame): Folder
	local folder, kit = WorldKit.Begin("Kitchen", origin)
	buildFloor(kit)
	buildWalls(kit)
	buildBackCounter(kit)
	buildLeftCounter(kit)
	buildFridge(kit)
	buildIsland(kit)
	buildTable(kit)
	buildGroceryBag(kit)
	buildDecor(kit)
	WorldKit.Barrier(kit, W, D)
	WorldKit.SpawnPad(kit, folder, origin, v(0, 0, 125), C.Orange)

	WorldKit.HideZone(folder, origin, v(80, 4.5, 90), v(52, 9, 32), 10, "Under the table")
	WorldKit.HideZone(folder, origin, v(-HW + 15, 9, -50), v(26, 16, 24), 12, "Open cabinet")
	WorldKit.HideZone(folder, origin, v(-61, 8, 100), v(22, 14, 15), 10, "Grocery bag")

	WorldKit.Patrol(folder, origin, { v(0, 0, 60), v(70, 0, 35), v(110, 0, -70), v(40, 0, -75), v(-60, 0, -75), v(-90, 0, 40), v(-20, 0, 105) })
	WorldKit.SpawnArea(folder, origin, W - 8, D - 8, WALL_H + 30)
	return WorldKit.Finish(folder, kit, parent)
end

return Kitchen
