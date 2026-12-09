--[[
	Bedroom — builds the first world: a giant kid's bedroom seen from toy height.

	Layout (160 x 160 layout units, built at SCALE = 240 x 240 studs, open ceiling so the sun lights it like a dollhouse):
	  back-left: bed with a book staircase to climb onto it
	  back-centre: big window with curtains   back-right: desk, chair, globe
	  right wall: bookshelf    centre: round rug + spawn pad
	  front-left: open toy box and block tower   front-right: beanbag, road playmat
	  left wall: dresser + mirror   by the window: a big potted plant
	  walls: cream wainscot, chair rail, wallpaper stripes, fairy lights, a clock

	Surfaces tagged Spawnable get objects spawned on them by WorldManager.
	Built once at server start unless Workspace.Worlds.Bedroom already exists
	(so you can bake it in Studio and hand-edit it — see README).
]]

local CollectionService = game:GetService("CollectionService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local ModelKit = require(Shared.ModelKit)
local Palette = require(Shared.Palette)

local C, P, N = Palette.Candy, Palette.Pastel, Palette.Neutral
local FABRIC, WOOD, GLASS, NEON = Enum.Material.Fabric, Enum.Material.Wood, Enum.Material.Glass, Enum.Material.Neon

local ROOM = 160 -- inner floor width
local HALF = ROOM / 2
local WALL_H = 64
local WALL_T = 4
local SCALE = 1.5 -- the whole room (furniture too) is built this much bigger than the layout numbers below

local Bedroom = {}

local function v(x, y, z)
	return Vector3.new(x, y, z)
end

local function buildFloor(kit)
	-- dark base shows through as the gaps between planks
	kit:Box(v(ROOM + 8, 2, ROOM + 8), v(0, -1.4, 0), N.WoodDark, { Material = WOOD })
	local tones = { Color3.fromRGB(236, 182, 124), Color3.fromRGB(226, 170, 112), Color3.fromRGB(242, 192, 138) }
	local count = ROOM / 8
	for i = 0, count - 1 do
		local x = -HALF + 4 + i * 8
		kit:Box(v(7.7, 0.4, ROOM), v(x, -0.2, 0), tones[i % 3 + 1], { Material = WOOD, Spawnable = true })
	end

	-- round layered rug in the middle
	local rug = { { 72, P.Pink }, { 58, P.Lemon }, { 42, P.Sky }, { 24, P.Pink } }
	for i, ring in rug do
		local h = 0.26 + i * 0.04
		kit:CylY(h, ring[1], v(0, h / 2, 12), ring[2], { Material = FABRIC, Spawnable = true })
	end
	for i = 0, 11 do -- a ring of soft dots on the yellow band
		local a = i * math.pi / 6
		kit:Ellipsoid(v(3, 0.12, 3), v(math.cos(a) * 25, 0.36, 12 + math.sin(a) * 25), Palette.CandyList[i % #Palette.CandyList + 1], { Material = FABRIC, Collide = false })
	end
	for i = 0, 5 do -- little stars on the blue band
		local a = i * math.pi / 3 + 0.5
		local star = kit:CylY(0.1, 3.4, v(math.cos(a) * 15, 0.42, 12 + math.sin(a) * 15), P.Sky, { Collide = false })
		ModelKit.Label(star, Enum.NormalId.Top, "★", C.Yellow, nil, 20)
	end
end

local function buildWalls(kit)
	local wall = Color3.fromRGB(198, 182, 255)
	local stripe = Color3.fromRGB(214, 202, 255)
	local trim = N.White

	-- back wall (z = -HALF) with a window hole: x -20..20, y 20..48
	local bz = -HALF - WALL_T / 2
	kit:Box(v(64, WALL_H, WALL_T), v(-52, WALL_H / 2, bz), wall)
	kit:Box(v(64, WALL_H, WALL_T), v(52, WALL_H / 2, bz), wall)
	kit:Box(v(40, 20, WALL_T), v(0, 10, bz), wall)
	kit:Box(v(40, 16, WALL_T), v(0, 56, bz), wall)

	-- side + front walls
	kit:Box(v(WALL_T, WALL_H, ROOM + 2 * WALL_T), v(-HALF - WALL_T / 2, WALL_H / 2, 0), wall)
	kit:Box(v(WALL_T, WALL_H, ROOM + 2 * WALL_T), v(HALF + WALL_T / 2, WALL_H / 2, 0), wall)
	kit:Box(v(ROOM, WALL_H, WALL_T), v(0, WALL_H / 2, HALF + WALL_T / 2), wall)

	-- soft vertical wallpaper stripes above the chair rail
	local sh = WALL_H - 21
	local sy = 18 + sh / 2
	for i = -4, 4 do
		local o = i * 16
		kit:Box(v(0.2, sh, 5), v(-HALF + 0.1, sy, o), stripe, { Collide = false })
		kit:Box(v(0.2, sh, 5), v(HALF - 0.1, sy, o), stripe, { Collide = false })
		kit:Box(v(5, sh, 0.2), v(o, sy, HALF - 0.1), stripe, { Collide = false })
		if math.abs(o) > 24 then
			kit:Box(v(5, sh, 0.2), v(o, sy, -HALF + 0.1), stripe, { Collide = false })
		end
	end
	-- wainscot: a cream lower wall with a chair rail and panel frames
	local panel, rail = Color3.fromRGB(255, 244, 236), Color3.fromRGB(255, 255, 255)
	local wh = 14
	kit:Box(v(0.3, wh, ROOM), v(-HALF + 0.15, 3 + wh / 2, 0), panel, { Collide = false })
	kit:Box(v(0.3, wh, ROOM), v(HALF - 0.15, 3 + wh / 2, 0), panel, { Collide = false })
	kit:Box(v(ROOM, wh, 0.3), v(0, 3 + wh / 2, HALF - 0.15), panel, { Collide = false })
	kit:Box(v(ROOM, wh, 0.3), v(0, 3 + wh / 2, -HALF + 0.15), panel, { Collide = false })
	kit:Box(v(1.2, 1.2, ROOM), v(-HALF + 0.6, 17.4, 0), rail, { Collide = false })
	kit:Box(v(1.2, 1.2, ROOM), v(HALF - 0.6, 17.4, 0), rail, { Collide = false })
	kit:Box(v(ROOM, 1.2, 1.2), v(0, 17.4, HALF - 0.6), rail, { Collide = false })
	kit:Box(v(ROOM, 1.2, 1.2), v(0, 17.4, -HALF + 0.6), rail, { Collide = false })
	local frame = Color3.fromRGB(240, 222, 214)
	for i = -3, 3 do -- raised panel outlines on the side + front walls
		local o = i * 22
		for _, side in { -1, 1 } do
			local x = side * (HALF - 0.35)
			kit:Box(v(0.2, 0.6, 16), v(x, 14.2, o), frame, { Collide = false })
			kit:Box(v(0.2, 0.6, 16), v(x, 6, o), frame, { Collide = false })
			kit:Box(v(0.2, 8.8, 0.6), v(x, 10.1, o - 7.7), frame, { Collide = false })
			kit:Box(v(0.2, 8.8, 0.6), v(x, 10.1, o + 7.7), frame, { Collide = false })
		end
		kit:Box(v(16, 0.6, 0.2), v(o, 14.2, HALF - 0.35), frame, { Collide = false })
		kit:Box(v(16, 0.6, 0.2), v(o, 6, HALF - 0.35), frame, { Collide = false })
		kit:Box(v(0.6, 8.8, 0.2), v(o - 7.7, 10.1, HALF - 0.35), frame, { Collide = false })
		kit:Box(v(0.6, 8.8, 0.2), v(o + 7.7, 10.1, HALF - 0.35), frame, { Collide = false })
	end
	-- crown molding
	kit:Box(v(ROOM, 2, 1.6), v(0, WALL_H - 1, -HALF + 0.8), rail, { Collide = false })
	kit:Box(v(ROOM, 2, 1.6), v(0, WALL_H - 1, HALF - 0.8), rail, { Collide = false })
	kit:Box(v(1.6, 2, ROOM), v(-HALF + 0.8, WALL_H - 1, 0), rail, { Collide = false })
	kit:Box(v(1.6, 2, ROOM), v(HALF - 0.8, WALL_H - 1, 0), rail, { Collide = false })

	-- baseboards + top trim
	kit:Box(v(ROOM, 3, 1), v(0, 1.5, -HALF + 0.5), trim)
	kit:Box(v(ROOM, 3, 1), v(0, 1.5, HALF - 0.5), trim)
	kit:Box(v(1, 3, ROOM), v(-HALF + 0.5, 1.5, 0), trim)
	kit:Box(v(1, 3, ROOM), v(HALF - 0.5, 1.5, 0), trim)
	kit:Box(v(ROOM + 12, 2, WALL_T + 2), v(0, WALL_H, -HALF - WALL_T / 2), trim)
	kit:Box(v(ROOM + 12, 2, WALL_T + 2), v(0, WALL_H, HALF + WALL_T / 2), trim)
	kit:Box(v(WALL_T + 2, 2, ROOM + 12), v(-HALF - WALL_T / 2, WALL_H, 0), trim)
	kit:Box(v(WALL_T + 2, 2, ROOM + 12), v(HALF + WALL_T / 2, WALL_H, 0), trim)

	-- invisible barrier above the walls so jumping giants can't leave
	local barrierH, bt = 1000, 20
	local o = { Transparency = 1, CastShadow = false }
	kit:Box(v(ROOM + 2 * bt, barrierH, bt), v(0, WALL_H + barrierH / 2, -HALF - bt / 2), N.White, o)
	kit:Box(v(ROOM + 2 * bt, barrierH, bt), v(0, WALL_H + barrierH / 2, HALF + bt / 2), N.White, o)
	kit:Box(v(bt, barrierH, ROOM + 2 * bt), v(-HALF - bt / 2, WALL_H + barrierH / 2, 0), N.White, o)
	kit:Box(v(bt, barrierH, ROOM + 2 * bt), v(HALF + bt / 2, WALL_H + barrierH / 2, 0), N.White, o)
	-- (the window glass blocks the window hole)
end

local function buildWindow(kit)
	local z = -HALF
	kit:Box(v(40, 28, 0.4), v(0, 34, z - 2), P.Sky, { Material = GLASS, Transparency = 0.55, Reflectance = 0.15 })
	kit:Box(v(46, 2, 6), v(0, 19.5, z + 1), N.White) -- sill
	kit:Box(v(46, 2, 3), v(0, 49, z - 0.5), N.White)
	kit:Box(v(2, 30, 3), v(-21, 34, z - 0.5), N.White)
	kit:Box(v(2, 30, 3), v(21, 34, z - 0.5), N.White)
	kit:Box(v(1, 28, 1), v(0, 34, z - 1.5), N.White, { Collide = false }) -- cross bars
	kit:Box(v(40, 1, 1), v(0, 34, z - 1.5), N.White, { Collide = false })

	-- curtain rod and puffy curtains
	kit:Cyl(66, 1, v(0, 52, z + 3), C.Yellow, { Collide = false })
	kit:Ball(2.4, v(-33, 52, z + 3), C.Yellow, { Collide = false })
	kit:Ball(2.4, v(33, 52, z + 3), C.Yellow, { Collide = false })
	for _, side in { -1, 1 } do
		local x = side * 27
		kit:Ellipsoid(v(9, 36, 3), v(x, 34, z + 3), P.Pink, { Material = FABRIC, Collide = false })
		kit:Ellipsoid(v(10.5, 1.6, 4), v(x, 30, z + 3.2), C.Pink, { Material = FABRIC, Collide = false }) -- tie-back
	end

	-- sunny sky outside: a smiling sun and puffy clouds
	kit:Ball(34, v(46, 92, -HALF - 260), Color3.fromRGB(255, 226, 110), { Material = NEON, Collide = false, CastShadow = false })
	for _, cl in { { -40, 70, -230, 1 }, { 10, 84, -280, 1.3 }, { 70, 64, -210, 0.9 }, { -90, 88, -300, 1.2 } } do
		local s = cl[4]
		for _, b in { { 0, 0, 16 }, { -10, -2, 11 }, { 10, -2, 12 }, { 4, 5, 11 } } do
			kit:Ball(b[3] * s, v(cl[1] + b[1] * s, cl[2] + b[2] * s, cl[3]), N.White, { Collide = false, CastShadow = false })
		end
	end

	-- the world outside the window: grass and a few round trees
	kit:Box(v(900, 2, 600), v(0, -4, -HALF - 300), Color3.fromRGB(120, 214, 110), { Material = Enum.Material.Grass, Collide = false })
	local trees = { { -60, -170, 28 }, { 15, -210, 36 }, { 85, -160, 24 }, { -10, -150, 18 } }
	for _, t in trees do
		local x, zz, s = t[1], t[2], t[3]
		kit:CylY(s * 0.9, s * 0.18, v(x, s * 0.45 - 3, zz), N.WoodDark, { Collide = false })
		kit:Ball(s, v(x, s * 1.05, zz), Color3.fromRGB(96, 200, 100), { Collide = false })
		kit:Ball(s * 0.7, v(x + s * 0.35, s * 1.25, zz + s * 0.1), Color3.fromRGB(120, 220, 110), { Collide = false })
	end
end

local function buildBed(kit)
	local cx, cz = -63, -58 -- bed centre; headboard against the back wall
	local frame = Color3.fromRGB(245, 205, 160)
	local board = Color3.fromRGB(255, 170, 200)

	-- the frame sits on the corner posts, leaving a low gap: tiny slimes can hide under the bed
	kit:RoundedBox(v(30, 1.6, 40), v(cx, 4.4, cz), frame, 2, { Material = WOOD })
	kit:RoundedBox(v(28, 4, 38), v(cx, 7, cz), N.White, 2, { Material = FABRIC })
	kit:RoundedBox(v(29, 1.2, 26), v(cx, 9.4, cz + 7), C.Sky, 1.5, { Material = FABRIC, Spawnable = true }) -- blanket
	kit:Box(v(29.2, 1.6, 3), v(cx, 9.8, cz - 6), N.White, { Material = FABRIC, Spawnable = true }) -- folded edge
	-- patchwork quilt
	local patches = { P.Pink, P.Lemon, P.Mint, P.Lilac, P.Peach, P.Sky }
	for i = 0, 5 do
		local col, row = i % 3, i // 3
		kit:Box(v(9, 0.12, 12), v(cx - 9.5 + col * 9.5, 10.06, cz + 1 + row * 12.5), patches[(i + row) % #patches + 1], { Material = FABRIC, Collide = false })
	end
	for i = 0, 3 do -- stitched seams
		kit:Box(v(0.3, 0.14, 25), v(cx - 14.25 + i * 9.5, 10.07, cz + 7.25), N.White, { Material = FABRIC, Collide = false })
	end
	kit:Box(v(28.5, 0.14, 0.3), v(cx, 10.07, cz + 7.25), N.White, { Material = FABRIC, Collide = false })
	kit:Ellipsoid(v(12, 4, 7), v(cx + 7, 11.6, cz - 12.5), P.Pink, { Material = FABRIC, Collide = false }) -- second pillow
	-- a plush bunny keeping the bed warm
	local bx, bz = cx - 6, cz - 7
	kit:Ellipsoid(v(4.4, 4.6, 3.6), v(bx, 12.2, bz), N.White, { Material = FABRIC, Collide = false })
	kit:Ball(3.8, v(bx, 15.6, bz - 0.3), N.White, { Material = FABRIC, Collide = false })
	for _, sx in { -1, 1 } do
		kit:Ellipsoid(v(1.1, 4.4, 0.8), CFrame.new(bx + sx * 0.8, 18.6, bz) * CFrame.Angles(0, 0, sx * -0.18), N.White, { Material = FABRIC, Collide = false })
		kit:Ellipsoid(v(0.5, 3, 0.3), CFrame.new(bx + sx * 0.8, 18.6, bz - 0.4) * CFrame.Angles(0, 0, sx * -0.18), P.Pink, { Collide = false })
		kit:Ball(0.55, v(bx + sx * 0.65, 15.9, bz - 2.05), N.Ink, { Collide = false })
		kit:Ellipsoid(v(0.8, 0.4, 0.2), v(bx + sx * 1.15, 15.2, bz - 1.95), P.Pink, { Collide = false })
	end
	kit:Ball(0.5, v(bx, 15.3, bz - 2.15), C.Pink, { Collide = false })
	kit:Ellipsoid(v(20, 4.5, 9), v(cx, 11, cz - 13), N.White, { Material = FABRIC, Spawnable = true }) -- pillow

	-- headboard with a round top and a heart
	local head = kit:Box(v(30, 16, 2), v(cx, 8, -HALF + 1), board)
	kit:CylZ(2, 30, v(cx, 16, -HALF + 1), board)
	ModelKit.Label(head, Enum.NormalId.Back, "♥", N.White, nil, 8)
	kit:Box(v(30, 4.4, 2), v(cx, 5.8, cz + 20), board) -- footboard (raised off the floor too)

	-- posts with candy-ball tops
	for _, p in { { -77, -78, 22 }, { -49, -78, 22 }, { -77, -38, 12 }, { -49, -38, 12 } } do
		kit:CylY(p[3], 3, v(p[1], p[3] / 2, p[2] + 1), frame, { Material = WOOD })
		kit:Ball(4, v(p[1], p[3] + 1, p[2] + 1), C.Yellow)
	end

	-- book staircase so tiny slimes can climb onto the bed
	local steps = { { -40, -34, 1 }, { -40, -43, 2 }, { -40, -52, 3 } }
	for _, s in steps do
		for level = 1, s[3] do
			local color = Palette.CandyList[(level + s[3] * 2) % #Palette.CandyList + 1]
			local y = (level - 1) * 3 + 1.5
			kit:Box(v(10, 3, 9), v(s[1], y, s[2]), color, { Spawnable = level == s[3] })
			kit:Box(v(9.4, 2.4, 9.2), v(s[1] + 0.4, y, s[2]), N.Cream, { Collide = false })
		end
	end
end

local function buildNightstand(kit)
	local x, z = -38, -73
	kit:RoundedBox(v(12, 14, 10), v(x, 7, z), P.Mint, 1.2, { Spawnable = true })
	kit:Box(v(10, 0.4, 0.3), v(x, 7, z + 5), Palette.Darken(P.Mint, 0.15), { Collide = false })
	kit:Ball(1.2, v(x, 9.5, z + 5.2), C.Pink, { Collide = false })
	-- lamp
	kit:CylY(1, 5, v(x, 14.5, z), C.Purple)
	kit:CylY(8, 0.8, v(x, 19, z), N.White)
	local shade = kit:CylY(6, 9, v(x, 25, z), Color3.fromRGB(255, 226, 140), { Transparency = 0.1 })
	kit:Ball(2.2, v(x, 22.5, z), Color3.fromRGB(255, 240, 200), { Material = NEON, Collide = false })
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 214, 160)
	light.Brightness = 1.6
	light.Range = 30 * SCALE
	light.Shadows = false -- cheaper on mobile
	light.Parent = shade
end

local function buildDesk(kit)
	local x, z = 50, -68
	local top = Color3.fromRGB(255, 245, 230)
	local legs = Color3.fromRGB(150, 120, 230)
	kit:RoundedBox(v(44, 2, 20), v(x, 17, z), top, 1.5, { Material = WOOD, Spawnable = true })
	for _, l in { { -20, -8 }, { 20, -8 }, { -20, 8 }, { 20, 8 } } do
		kit:CylY(16, 2.4, v(x + l[1], 8, z + l[2]), legs)
	end
	-- pencil cup
	kit:CylY(5, 4, v(x + 14, 20.5, z - 4), C.Mint)
	for i, c in { C.Red, C.Yellow, C.Blue } do
		local px, pz = x + 14 + (i - 2) * 0.9, z - 4 + (i % 2) * 0.6
		kit:CylY(8, 0.7, v(px, 24, pz), c, { Collide = false })
		kit:Ball(0.7, v(px, 28, pz), Palette.Lighten(c, 0.2), { Collide = false })
	end
	-- globe
	kit:CylY(0.6, 4, v(x - 12, 18.3, z - 4), C.Purple)
	kit:CylY(4, 0.5, v(x - 12, 20, z - 4), C.Yellow)
	kit:Ball(6, v(x - 12, 24, z - 4), C.Sky, { Reflectance = 0.1 })
	kit:Ellipsoid(v(2.6, 2.2, 1.4), v(x - 13, 25, z - 6.4), C.Lime, { Collide = false })
	kit:Ellipsoid(v(1.8, 2.6, 1.4), v(x - 10.4, 23.3, z - 6), C.Lime, { Collide = false })
	-- chair
	local cz = z + 16
	kit:RoundedBox(v(12, 1.6, 12), v(x, 10, cz), C.Pink, 2)
	for _, l in { { -5, -5 }, { 5, -5 }, { -5, 5 }, { 5, 5 } } do
		kit:CylY(9.2, 1.4, v(x + l[1], 4.6, cz + l[2]), N.White)
	end
	kit:Box(v(12, 10, 1.4), v(x, 16, cz + 5.5), C.Pink)
	kit:CylZ(1.4, 12, v(x, 21, cz + 5.5), C.Pink)
	-- a frilly skirt hangs from the desk top: a cozy hiding spot underneath
	kit:Box(v(42, 6, 0.4), v(x, 13, z + 9.8), P.Lilac, { Material = FABRIC, Collide = false })
	for _, sx in { -1, 1 } do
		kit:Box(v(0.4, 6, 19.6), v(x + sx * 21, 13, z), P.Lilac, { Material = FABRIC, Collide = false })
	end
	for i = 0, 13 do -- scalloped trim
		kit:Ball(1.4, v(x - 19.5 + i * 3, 10, z + 9.8), if i % 2 == 0 then C.Pink else P.Lemon, { Collide = false })
	end
end

-- Dresser with a round mirror against the left wall
local function buildDresser(kit)
	local x, z = -75, -18
	local body = Color3.fromRGB(255, 236, 214)
	kit:RoundedBox(v(10, 18, 24), v(x, 9, z), body, 1, { Material = WOOD })
	kit:RoundedBox(v(11, 1.2, 25), v(x, 18.6, z), Palette.Darken(body, 0.06), 1, { Material = WOOD, Spawnable = true })
	local fronts = { P.Pink, P.Mint, P.Sky }
	for row = 0, 2 do
		for col = 0, 1 do
			local dz = z - 5.6 + col * 11.2
			local y = 3.6 + row * 5.2
			kit:Box(v(0.6, 4.4, 10.4), v(x + 5.1, y, dz), fronts[row + 1], { Collide = false })
			kit:Ball(1.2, v(x + 5.6, y, dz), C.Yellow, { Collide = false })
		end
	end
	for _, dz in { -10, 10 } do -- little feet
		kit:CylY(1.2, 2, v(x + 3.5, 0.6, z + dz), N.WoodDark)
	end
	-- mirror
	kit:Cyl(0.6, 18, v(-HALF + 0.4, 32, z), Color3.fromRGB(255, 200, 120))
	kit:Cyl(0.7, 15.4, v(-HALF + 0.45, 32, z), Color3.fromRGB(210, 235, 255), { Reflectance = 0.45 })
	kit:Ellipsoid(v(0.2, 4, 1.4), CFrame.new(-HALF + 0.85, 34, z - 3.5) * CFrame.Angles(0.5, 0, 0), N.White, { Material = NEON, Transparency = 0.4, Collide = false })
	-- photo frame + a tiny cactus on top
	local photo = kit:Box(v(1, 5, 4), CFrame.new(x - 1, 21.7, z + 6) * CFrame.Angles(0, 0, -0.15), C.Purple, { Collide = false })
	ModelKit.Label(photo, Enum.NormalId.Right, "🐱", N.White, nil, 10)
	kit:CylY(2.4, 3, v(x, 20.4, z - 7), C.Orange)
	kit:Ellipsoid(v(1.8, 3.6, 1.8), v(x, 23.2, z - 7), Color3.fromRGB(110, 200, 120), { Collide = false })
	kit:Ball(0.8, v(x, 25.2, z - 7), C.Pink, { Collide = false })
end

-- Big leafy plant in a pot next to the window
local function buildPlant(kit)
	local x, z = -26, -70
	local pot = Color3.fromRGB(240, 140, 100)
	kit:CylY(7, 7, v(x, 3.5, z), pot)
	kit:CylY(1.4, 8, v(x, 7, z), Palette.Lighten(pot, 0.2))
	kit:CylY(0.3, 6.6, v(x, 7.6, z), Color3.fromRGB(110, 76, 52), { Collide = false })
	kit:Box(v(7.2, 0.8, 0.2), v(x, 4, z + 3.5), N.White, { Collide = false }) -- painted band
	local leaf = Color3.fromRGB(96, 196, 110)
	local leafs = { { 0, 0.15 }, { 1.2, 0.5 }, { 2.4, 0.3 }, { 3.6, 0.55 }, { 4.8, 0.25 }, { 5.6, 0.6 } }
	for i, l in leafs do
		local a = l[1]
		local tilt = 0.55 + l[2]
		local h = 8 + (i % 3) * 3
		kit:CylY(h, 0.5, CFrame.new(x, 7.6 + h / 2, z) * CFrame.Angles(math.sin(a) * 0.25, 0, math.cos(a) * 0.25), Color3.fromRGB(80, 160, 90), { Collide = false })
		local tip = v(x + math.cos(a) * 3, 7.6 + h, z + math.sin(a) * 3)
		kit:Ellipsoid(v(5.5, 0.6, 9), CFrame.new(tip) * CFrame.Angles(0, -a + math.pi / 2, 0) * CFrame.Angles(tilt, 0, 0), if i % 2 == 0 then leaf else Palette.Lighten(leaf, 0.15), { Collide = false })
	end
end

-- Round wall clock on the right wall
local function buildClock(kit)
	local z, y = 52, 40
	local x = HALF - 0.6
	kit:Cyl(1, 12, v(x, y, z), C.Mint)
	kit:Cyl(1.2, 10, v(x - 0.1, y, z), N.White)
	for i = 0, 11 do
		local a = i * math.pi / 6
		kit:Ball(if i % 3 == 0 then 1 else 0.6, v(x - 0.75, y + math.cos(a) * 4, z + math.sin(a) * 4), N.Ink, { Collide = false })
	end
	kit:Box(v(0.2, 3, 0.6), CFrame.new(x - 0.8, y + 1.3, z) , N.Ink, { Collide = false })
	kit:Box(v(0.2, 0.6, 3.8), CFrame.new(x - 0.85, y, z - 1.7), C.Pink, { Collide = false })
	kit:Ball(0.9, v(x - 0.9, y, z), C.Yellow, { Collide = false })
	kit:Ball(2.2, v(x - 0.2, y + 6.4, z - 3.2), C.Yellow) -- bells
	kit:Ball(2.2, v(x - 0.2, y + 6.4, z + 3.2), C.Yellow)
end

-- Twinkly fairy lights draped along the back wall
local function buildFairyLights(kit)
	local z = -HALF + 1.2
	local i = 0
	for x = -76, 76, 4 do
		local swag = (x + 76) % 24 / 24
		local y = 57 - math.sin(swag * math.pi) * 5
		if math.abs(x) > 23 or y < 50 then
			kit:Ball(1.4, v(x, y - 0.8, z), Palette.CandyList[i % #Palette.CandyList + 1], { Material = NEON, Collide = false, CastShadow = false })
		end
		i += 1
	end
end

local function buildBookshelf(kit, rng)
	local x, zc = 74.5, 10
	local wood = P.Mint
	kit:Box(v(9, 44, 1.5), v(x, 22, zc - 19.25), wood)
	kit:Box(v(9, 44, 1.5), v(x, 22, zc + 19.25), wood)
	kit:Box(v(1, 44, 40), v(HALF - 1.5, 22, zc), Palette.Lighten(wood, 0.3))
	local shelves = { 0.6, 11, 22, 33, 44 }
	for _, y in shelves do
		kit:Box(v(9, 1.2, 40), v(x, y, zc), wood, { Spawnable = true })
	end
	for s = 1, 3 do
		local base = shelves[s] + 0.6
		local z = zc - 17.5
		while z < zc + 14 do
			local w = rng:NextNumber(1.4, 2.4)
			local h = rng:NextNumber(6, 9)
			kit:Box(v(6, h, w), v(x - 0.5, base + h / 2, z + w / 2), Palette.Pick(Palette.CandyList, rng))
			z += w + rng:NextNumber(0.1, 0.4)
			if rng:NextNumber() < 0.15 then
				z += 4 -- leave a gap for spawned toys
			end
		end
	end
end

local function buildToys(kit)
	-- open toy box
	local x, z = -62, 58
	kit:RoundedBox(v(24, 12, 16), v(x, 6, z), C.Yellow, 1.5, { Spawnable = true })
	local band = kit:Box(v(24.3, 2.4, 16.3), v(x, 9, z), C.Red)
	ModelKit.Label(band, Enum.NormalId.Front, "★ TOYS ★", N.White, Palette.Darken(C.Red, 0.4), 6)
	kit:Box(v(24, 1.4, 16), CFrame.new(x, 12, z + 8) * CFrame.Angles(math.rad(70), 0, 0) * CFrame.new(0, 0.7, -8), C.Orange)

	-- big ABC block tower (decor, climbable)
	local blocks = { { -40, 3.5, 62, C.Red, "A" }, { -32, 3.5, 66, C.Blue, "B" }, { -36, 10.5, 64, C.Lime, "C" } }
	for _, b in blocks do
		local part = kit:Box(v(7, 7, 7), CFrame.new(b[1], b[2], b[3]) * CFrame.Angles(0, math.rad(b[1] * 7), 0), b[4], { Spawnable = true })
		for _, face in { Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right } do
			ModelKit.Label(part, face, b[5], N.White, Palette.Darken(b[4], 0.4), 12)
		end
	end

	-- beanbag: real Ball part sunk into the floor = correct round collision
	kit:Ball(26, v(56, 5, 54), Color3.fromRGB(255, 150, 90), { Material = FABRIC, Spawnable = true })
	kit:Ball(10, v(56, 17.2, 54), Color3.fromRGB(255, 170, 110), { Material = FABRIC, Collide = false })

	-- road playmat
	local mx, mz = 52, -20
	kit:RoundedBox(v(34, 0.3, 30), v(mx, 0.15, mz), C.Lime, 3, { Material = FABRIC, Spawnable = true })
	kit:Box(v(34, 0.36, 8), v(mx, 0.18, mz), Color3.fromRGB(110, 115, 140), { Material = FABRIC, Spawnable = true })
	for i = -2, 2 do
		kit:Box(v(3.4, 0.4, 0.6), v(mx + i * 6.5, 0.2, mz), N.White, { Collide = false })
	end
end

local function buildPosters(kit)
	local posters = {
		{ v(-38, 42, -HALF + 0.3), v(14, 18, 0.5), P.Mint, "🦖", Enum.NormalId.Back },
		{ v(50, 42, -HALF + 0.3), v(14, 18, 0.5), P.Lilac, "🚀", Enum.NormalId.Back },
		{ v(-HALF + 0.3, 38, 14), v(0.5, 16, 14), P.Sky, "⭐", Enum.NormalId.Right },
		{ v(HALF - 0.3, 38, -40), v(0.5, 16, 14), P.Lemon, "🌈", Enum.NormalId.Left },
	}
	for _, p in posters do
		local pos, size, color, emoji, face = p[1], p[2], p[3], p[4], p[5]
		local onBackWall = size.X > 1
		local framePad = if onBackWall then v(1.2, 1.2, 0) else v(0, 1.2, 1.2)
		local poke = if onBackWall then v(0, 0, 0.2) else v(0.2, 0, 0) -- picture sits slightly proud of the frame
		kit:Box(size + framePad, pos, N.White, { Collide = false })
		local inner = kit:Box(size + poke, pos, color, { Collide = false })
		ModelKit.Label(inner, face, emoji, N.White, nil, 10)
	end
end

-- Hiding places: a pink blanket fort and a cardboard tunnel (plus under the bed)
local function buildHideProps(kit)
	-- blanket fort against the left wall, open toward the middle of the room
	local pink, lilac = P.Pink, P.Lilac
	kit:Box(v(20, 0.6, 16.3), CFrame.new(-60, 7, 9.5) * CFrame.Angles(math.rad(-47.5), 0, 0), pink, { Material = FABRIC })
	kit:Box(v(20, 0.6, 16.3), CFrame.new(-60, 7, 20.5) * CFrame.Angles(math.rad(47.5), 0, 0), lilac, { Material = FABRIC })
	kit:Box(v(0.6, 11, 22), v(-70, 5.5, 15), P.Sky, { Material = FABRIC }) -- blanket hung at the back
	kit:Cyl(22, 1, v(-60, 13.3, 15), N.Wood, { Collide = false }) -- ridge pole
	kit:CylY(5, 0.5, v(-51, 15.5, 15), N.Wood, { Collide = false }) -- little flag on top
	kit:Box(v(0.2, 2, 3), v(-51, 17, 16.5), C.Yellow, { Collide = false })
	for i = 0, 5 do -- string lights along the front edges
		local t = i / 5
		for _, side in { -1, 1 } do
			local pos = v(-49.6, 1 + 12 * t, 15 + side * 11 * (1 - t))
			kit:Ball(0.8, pos, Palette.CandyList[(i * 2 + (side + 1)) % #Palette.CandyList + 1], { Material = NEON, Collide = false })
		end
	end
	kit:Ellipsoid(v(8, 2.4, 6), v(-64, 1.2, 15), P.Lemon, { Material = FABRIC, Collide = false }) -- cozy pillow inside
	local sign = kit:Box(v(0.4, 2.4, 7), v(-49.8, 10.5, 15), N.White, { Collide = false })
	ModelKit.Label(sign, Enum.NormalId.Right, "🏰 FORT", C.Pink, N.Ink, 14)

	-- cardboard tunnel (both ends open)
	local cardboard = Color3.fromRGB(214, 160, 104)
	kit:Box(v(18, 7, 0.6), v(40, 3.5, 18.2), cardboard)
	kit:Box(v(18, 7, 0.6), v(40, 3.5, 25.8), cardboard)
	kit:Box(v(18, 0.6, 8.2), v(40, 7.3, 22), cardboard)
	kit:Box(v(18.2, 0.12, 1.4), v(40, 7.66, 22), N.Cream, { Collide = false }) -- tape
	local side = kit:Box(v(10, 3, 0.1), v(40, 4, 26.15), cardboard, { Collide = false }) -- faces the spawn pad
	ModelKit.Label(side, Enum.NormalId.Back, "📦 TUNNEL", N.Ink, nil, 14)
end

-- An invisible hiding zone. Slimes no bigger than MaxSize standing inside are "Hidden".
local function hideZone(parent: Instance, origin: CFrame, center: Vector3, size: Vector3, maxSize: number, label: string)
	local zone = Instance.new("Part")
	zone.Name = label
	zone.Anchored = true
	zone.CanCollide = false
	zone.CanQuery = false
	zone.CanTouch = false
	zone.Transparency = 1
	zone.Size = size * SCALE
	zone.CFrame = origin * CFrame.new(center * SCALE)
	zone:SetAttribute("MaxSize", maxSize * SCALE) -- bigger furniture = roomier hiding spots
	zone:SetAttribute("Label", label)
	CollectionService:AddTag(zone, "HideSpot")
	zone.Parent = parent
end

local function buildSpawnPad(parent: Instance, origin: CFrame)
	local kit = ModelKit.new("SpawnPad", 1, true, origin)
	local pos = v(0, 0, 60 * SCALE)
	kit:CylY(0.6, 13, pos + v(0, 0.3, 0), N.White)
	kit:CylY(1, 11, pos + v(0, 0.5, 0), C.Mint, { Reflectance = 0.1 })
	kit:CylY(1.1, 6, pos + v(0, 0.55, 0), Palette.Lighten(C.Mint, 0.4), { Material = NEON, Transparency = 0.3, Collide = false })
	-- inside the Map so spawn raycasts hit it (it isn't Spawnable, so no toys land on/under it)
	kit.Model.Parent = parent:FindFirstChild("Map") or parent

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "SpawnLocation"
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0 -- no forcefield bubble
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.CanQuery = false
	spawn.Size = v(10, 1, 10)
	spawn.CFrame = origin * CFrame.new(pos + v(0, 0.6, 0))
	spawn.Parent = parent
	return spawn
end

function Bedroom.Build(parent: Instance, origin: CFrame): Folder
	local rng = Random.new(1234) -- fixed seed = same room every server
	local folder = Instance.new("Folder")
	folder.Name = "Bedroom"

	local kit = ModelKit.new("Map", SCALE, true, origin)
	buildFloor(kit)
	buildWalls(kit)
	buildWindow(kit)
	buildBed(kit)
	buildNightstand(kit)
	buildDesk(kit)
	buildBookshelf(kit, rng)
	buildToys(kit)
	buildPosters(kit)
	buildHideProps(kit)
	buildDresser(kit)
	buildPlant(kit)
	buildClock(kit)
	buildFairyLights(kit)
	kit.Model.Parent = folder

	buildSpawnPad(folder, origin)

	-- Hiding spots (CollectionService tag "HideSpot", attribute MaxSize = biggest slime that fits)
	local hideSpots = Instance.new("Folder")
	hideSpots.Name = "HideSpots"
	hideZone(hideSpots, origin, v(-63, 1.7, -58), v(28, 3.4, 36), 3.4, "Under the bed")
	hideZone(hideSpots, origin, v(40, 3.3, 22), v(17, 6.6, 6.8), 5.5, "Cardboard tunnel")
	hideZone(hideSpots, origin, v(-60, 4.5, 15), v(18, 9, 16), 8, "Blanket fort")
	hideZone(hideSpots, origin, v(50, 4, -68), v(38, 8, 16), 7, "Under the desk")
	hideSpots.Parent = folder

	-- Mom's patrol route (P1 is where she starts). Invisible, walkable floor spots.
	local patrol = Instance.new("Folder")
	patrol.Name = "GuardianPatrol"
	local points = { v(0, 0, -42), v(26, 0, -32), v(56, 0, -6), v(30, 0, 40), v(-24, 0, 38), v(-30, 0, 2) }
	for i, p in points do
		local marker = Instance.new("Part")
		marker.Name = "P" .. i
		marker.Anchored = true
		marker.CanCollide = false
		marker.CanQuery = false
		marker.CanTouch = false
		marker.Transparency = 1
		marker.Size = v(2, 1, 2)
		marker.CFrame = origin * CFrame.new(p * SCALE + v(0, 0.5, 0))
		marker.Parent = patrol
	end
	patrol.Parent = folder

	-- WorldManager raycasts down from this box to find Spawnable surfaces
	local area = Instance.new("Part")
	area.Name = "SpawnArea"
	area.Anchored = true
	area.CanCollide = false
	area.CanQuery = false
	area.CanTouch = false
	area.Transparency = 1
	area.Size = v(ROOM - 6, 1, ROOM - 6) * SCALE
	area.CFrame = origin * CFrame.new(0, WALL_H * SCALE + 10, 0)
	area.Parent = folder

	folder.Parent = parent
	return folder
end

return Bedroom
