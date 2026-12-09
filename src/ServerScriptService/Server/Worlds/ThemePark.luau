--[[
	ThemePark — world 6 (Scale 10). A sunny fair, 520 x 520 studs.

	  front: the entrance arch          back-left: a giant Ferris wheel
	  back-right: a roller coaster       middle: the carousel + food carts
	  left: bumper car arena             right: striped circus tent (hide inside)
	  hiding spots: the circus tent, the Tunnel of Fun, under the coaster station
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local ModelKit = require(Shared.ModelKit)
local Palette = require(Shared.Palette)
local WorldKit = require(script.Parent.WorldKit)

local C, P, N = Palette.Candy, Palette.Pastel, Palette.Neutral
local GRASS, NEON, FABRIC, METAL = Enum.Material.Grass, Enum.Material.Neon, Enum.Material.Fabric, Enum.Material.Metal

local W, D = 520, 520
local HW, HD = W / 2, D / 2

local ThemePark = {}

local function v(x, y, z)
	return Vector3.new(x, y, z)
end

local function buildGround(kit)
	kit:Box(v(W + 8, 4, D + 8), v(0, -2, 0), Color3.fromRGB(130, 215, 105), { Material = GRASS, Spawnable = true })
	-- pastel paths: a big loop + spokes
	local path = Color3.fromRGB(255, 225, 200)
	kit:Box(v(60, 0.3, D - 40), v(0, 0.15, 0), path, { Spawnable = true })
	kit:Box(v(W - 40, 0.3, 60), v(0, 0.15, 0), path, { Spawnable = true })
	kit:CylY(0.32, 200, v(0, 0.16, 0), path, { Spawnable = true })
	for i = 0, 11 do -- colorful tiles in the plaza
		local a = i * math.pi / 6
		kit:CylY(0.36, 16, v(math.cos(a) * 80, 0.18, math.sin(a) * 80), Palette.CandyList[i % #Palette.CandyList + 1], { Spawnable = true })
	end
	-- fence of flags around the edge
	for i = 0, 31 do
		local t = i / 32 * 4
		local side = math.floor(t)
		local f = (t - side) * 2 - 1
		local pos = ({ v(f * HW, 0, -HD), v(HW, 0, f * HD), v(-f * HW, 0, HD), v(-HW, 0, -f * HD) })[side + 1]
		kit:CylY(24, 1.2, pos + v(0, 12, 0), N.White)
		kit:Box(v(0.4, 7, 9), CFrame.new(pos + v(0, 20, 0)) * CFrame.Angles(0, (side % 2) * math.pi / 2, 0), Palette.CandyList[i % #Palette.CandyList + 1], { Collide = false })
	end
end

local function buildEntrance(kit)
	local z = HD - 30
	for _, s in { -1, 1 } do
		kit:CylY(70, 10, v(s * 46, 35, z), C.Red)
		kit:Ball(14, v(s * 46, 74, z), C.Yellow)
	end
	local sign = kit:Box(v(110, 20, 4), v(0, 62, z), C.Purple)
	ModelKit.Label(sign, Enum.NormalId.Front, "🎡 SLIME LAND 🎢", N.White, Palette.Darken(C.Purple, 0.4), 6)
	ModelKit.Label(sign, Enum.NormalId.Back, "🎡 SLIME LAND 🎢", N.White, Palette.Darken(C.Purple, 0.4), 6)
	for i = 0, 10 do
		kit:Ball(3, v(-50 + i * 10, 51, z - 2.4), C.Yellow, { Material = NEON, Collide = false })
	end
end

local function buildFerrisWheel(kit)
	local cx, cz = -150, -160
	local r = 90
	local hub = v(cx, r + 16, cz)
	-- A-frame legs
	for _, s in { -1, 1 } do
		kit:CylY(r + 30, 5, CFrame.new(cx, (r + 16) / 2, cz + s * 14) * CFrame.Angles(s * 0.18, 0, 0), N.White)
		kit:CylY(r + 30, 5, CFrame.new(cx, (r + 16) / 2, cz + s * 14) * CFrame.Angles(s * 0.18, 0, 0.35), N.White, { Collide = false })
		kit:CylY(r + 30, 5, CFrame.new(cx, (r + 16) / 2, cz + s * 14) * CFrame.Angles(s * 0.18, 0, -0.35), N.White, { Collide = false })
	end
	kit:CylZ(30, 10, hub, C.Yellow, { Collide = false })
	-- the rim (segments) + spokes + cabins
	local n = 24
	for i = 0, n - 1 do
		local a = i * math.pi * 2 / n
		local p = hub + v(math.cos(a) * r, math.sin(a) * r, 0)
		local p2 = hub + v(math.cos(a + math.pi * 2 / n) * r, math.sin(a + math.pi * 2 / n) * r, 0)
		local mid = (p + p2) / 2
		kit:Box(v((p2 - p).Magnitude + 1, 2.4, 2.4), CFrame.lookAt(mid, mid + v(0, 0, 1)) * CFrame.Angles(0, 0, a + math.pi / 2 + math.pi / n), Palette.CandyList[i % #Palette.CandyList + 1], { Collide = false })
		if i % 2 == 0 then
			kit:Box(v(1.4, r, 1.4), CFrame.new((hub + p) / 2) * CFrame.Angles(0, 0, a - math.pi / 2), N.White, { Collide = false })
		end
		if i % 3 == 0 then
			local cab = p - v(0, 9, 0)
			kit:Ellipsoid(v(14, 12, 12), cab, Palette.CandyList[(i // 3) % #Palette.CandyList + 1], { Collide = false })
			kit:Box(v(10, 5, 12.4), cab + v(0, 2, 0), P.Sky, { Collide = false })
			kit:CylY(9, 0.8, p - v(0, 3, 0), N.Ink, { Collide = false })
		end
	end
end

local function buildCoaster(kit)
	-- a twisty track on stilts (scenery) + the station platform you can hide under
	local cx, cz = 150, -150
	local pts = {}
	for i = 0, 40 do
		local t = i / 40 * math.pi * 2
		local x = cx + math.cos(t) * 90
		local z = cz + math.sin(t * 2) * 50
		local y = 40 + math.sin(t * 3) * 25 + (if t > math.pi then 15 else 0)
		table.insert(pts, v(x, y, z))
	end
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		local mid = (a + b) / 2
		kit:Box(v(10, 1.6, (b - a).Magnitude + 0.6), CFrame.lookAt(mid, b), C.Red, { Collide = false })
		kit:Box(v(12, 0.6, 1.2), CFrame.lookAt(mid, b), N.White, { Collide = false })
		if i % 3 == 0 then
			kit:CylY(mid.Y, 2, v(mid.X, mid.Y / 2, mid.Z), N.White, { Collide = false })
		end
	end
	-- coaster car on the track
	local car = pts[8]
	kit:RoundedBox(v(10, 6, 14), car + v(0, 4, 0), C.Yellow, 2, { Collide = false })
	-- station platform: stage on posts (8 high), the gap below is a hiding spot
	local sx, sz = cx - 40, cz + 80
	kit:Box(v(60, 2, 30), v(sx, 9, sz), C.Sky, { Spawnable = true })
	for _, p in { { -28, -13 }, { 28, -13 }, { -28, 13 }, { 28, 13 } } do
		kit:Box(v(3, 8, 3), v(sx + p[1], 4, sz + p[2]), N.White)
	end
	kit:Box(v(64, 3, 34), v(sx, 30, sz), C.Red, { Collide = false })
	for _, p in { { -28, -13 }, { 28, -13 } } do
		kit:CylY(20, 2, v(sx + p[1], 20, sz + p[2]), N.White, { Collide = false })
	end
	WorldKit.Steps(kit, v(sx, 0, sz + 24), v(0, 0, -1), 2, 4.6, 4, 16, { C.Yellow, C.Pink }, false)
end

local function buildCarousel(kit)
	local cx, cz = 0, -40
	kit:CylY(4, 70, v(cx, 2, cz), N.White, { Spawnable = true })
	kit:CylY(4.2, 66, v(cx, 2.2, cz), P.Pink, { Collide = false })
	kit:CylY(40, 8, v(cx, 24, cz), C.Yellow)
	kit:Ellipsoid(v(80, 18, 80), v(cx, 48, cz), C.Red, { Collide = false })
	for i = 0, 15 do -- roof stripes
		local a = i * math.pi / 8
		kit:Box(v(1, 9.2, 38), CFrame.new(cx + math.cos(a) * 19, 50, cz + math.sin(a) * 19) * CFrame.Angles(0, -a + math.pi / 2, 0) * CFrame.Angles(0.42, 0, 0), N.White, { Collide = false })
	end
	kit:Ball(8, v(cx, 58, cz), C.Yellow, { Collide = false })
	for i = 0, 5 do -- horses on poles
		local a = i * math.pi / 3
		local p = v(cx + math.cos(a) * 26, 0, cz + math.sin(a) * 26)
		kit:CylY(36, 1, p + v(0, 22, 0), C.Yellow, { Collide = false })
		local body = p + v(0, 12 + (i % 2) * 3, 0)
		local yaw = -a
		kit:Ellipsoid(v(4, 5, 10), CFrame.new(body) * CFrame.Angles(0, yaw, 0), N.White, { Collide = false })
		kit:Ellipsoid(v(3, 6, 4), CFrame.new(body) * CFrame.Angles(0, yaw, 0) * CFrame.new(0, 3, -5) * CFrame.Angles(-0.4, 0, 0), N.White, { Collide = false })
		kit:Ellipsoid(v(1, 5, 4), CFrame.new(body) * CFrame.Angles(0, yaw, 0) * CFrame.new(0, 4, -3), Palette.CandyList[i + 1], { Collide = false })
	end
end

local function buildBumperCars(kit)
	local cx, cz = -170, 60
	kit:Box(v(110, 1, 90), v(cx, 0.5, cz), Color3.fromRGB(80, 85, 110), { Spawnable = true })
	for _, s in { { 0, -45, 110, 2 }, { 0, 45, 110, 2 }, { -55, 0, 2, 90 }, { 55, 0, 2, 70 } } do
		kit:Box(v(s[3], 6, s[4]), v(cx + s[1], 3, cz + s[2]), C.Orange)
	end
	kit:Box(v(116, 2, 96), v(cx, 40, cz), C.Purple, { Collide = false })
	for _, p in { { -55, -45 }, { 55, -45 }, { -55, 45 }, { 55, 45 } } do
		kit:CylY(40, 2, v(cx + p[1], 20, cz + p[2]), N.White)
	end
	local rng = Random.new(5)
	for i = 0, 4 do
		local p = v(cx + rng:NextNumber(-40, 40), 0, cz + rng:NextNumber(-30, 30))
		kit:RoundedBox(v(10, 4, 14), p + v(0, 3, 0), Palette.CandyList[i * 2 + 1], 3, { Collide = false })
		kit:CylY(36, 0.5, p + v(0, 22, 4), N.Ink, { Collide = false })
	end
end

local function buildTent(kit)
	-- circus tent with a small door: hide inside
	local cx, cz = 170, 80
	local r = 40
	for i = 0, 17 do
		local a = i * math.pi * 2 / 18
		if not (a > math.pi * 0.4 and a < math.pi * 0.6) then -- leave a doorway toward +Z
			kit:Box(v(14.2, 30, 2), CFrame.new(cx + math.cos(a) * r, 15, cz + math.sin(a) * r) * CFrame.Angles(0, -a + math.pi / 2, 0), if i % 2 == 0 then C.Red else N.White, { Material = FABRIC })
		end
	end
	kit:Box(v(14, 18, 2), CFrame.new(cx, 21, cz + r) * CFrame.Angles(0, 0, 0), C.Red, { Material = FABRIC }) -- over the door
	for i = 0, 11 do -- cone roof
		local a = i * math.pi / 6
		kit:Box(v(22, 2, 46), CFrame.new(cx + math.cos(a) * 18, 40, cz + math.sin(a) * 18) * CFrame.Angles(0, -a + math.pi / 2, 0) * CFrame.Angles(0.55, 0, 0), if i % 2 == 0 then C.Red else N.White, { Material = FABRIC, Collide = false })
	end
	kit:CylY(70, 2, v(cx, 35, cz), C.Yellow, { Collide = false })
	kit:Box(v(0.4, 8, 12), v(cx, 70, cz + 6), C.Yellow, { Collide = false })
	kit:CylY(3, 30, v(cx, 1.5, cz), C.Yellow, { Spawnable = true }) -- ring inside
end

local function buildTunnel(kit)
	-- the Tunnel of Fun: a long low tunnel only small slimes fit through
	local cx, cz = -60, 150
	kit:Box(v(70, 2, 20), v(cx, 13, cz), C.Purple, { Spawnable = true })
	kit:Box(v(70, 12, 2), v(cx, 6, cz - 9), C.Purple)
	kit:Box(v(70, 12, 2), v(cx, 6, cz + 9), C.Purple)
	kit:Ellipsoid(v(76, 14, 24), v(cx, 18, cz), P.Lilac, { Collide = false })
	for i = 0, 6 do
		kit:Ball(3, v(cx - 30 + i * 10, 22, cz - 10), Palette.CandyList[i + 1], { Material = NEON, Collide = false })
	end
	local sign = kit:Box(v(30, 8, 1), v(cx, 30, cz - 10), N.White, { Collide = false })
	ModelKit.Label(sign, Enum.NormalId.Front, "✨ TUNNEL OF FUN", C.Purple, nil, 8)
end

local function buildCarts(kit)
	for i, c in { { 70, 60, C.Pink, "🍭" }, { -70, 60, C.Sky, "🍿" }, { 70, -120, C.Yellow, "🌭" } } do
		local x, z = c[1], c[2]
		kit:RoundedBox(v(20, 12, 12), v(x, 8, z), c[3], 2, { Spawnable = true })
		for _, w in { -7, 7 } do
			kit:Cyl(2, 5, v(x + w, 2.5, z + 6), N.Ink, { Collide = false })
		end
		kit:CylY(18, 1, v(x, 23, z), N.White, { Collide = false })
		kit:Ellipsoid(v(26, 6, 18), v(x, 32, z), if i % 2 == 0 then N.White else C.Red, { Collide = false })
		local sign = kit:Box(v(8, 8, 0.5), v(x, 9, z - 6.3), N.White, { Collide = false })
		ModelKit.Label(sign, Enum.NormalId.Front, c[4], N.White, nil, 8)
	end
	-- balloon bunches
	for _, p in { { 40, 150 }, { -110, -40 }, { 110, 10 } } do
		for j = 0, 4 do
			kit:CylY(30, 0.3, v(p[1] + (j - 2) * 2, 15, p[2]), N.White, { Collide = false })
			kit:Ellipsoid(v(7, 9, 7), v(p[1] + (j - 2) * 4, 32 + (j % 2) * 4, p[2]), Palette.CandyList[j * 2 + 1], { Collide = false, Reflectance = 0.15 })
		end
	end
end

function ThemePark.Build(parent: Instance, origin: CFrame): Folder
	local folder, kit = WorldKit.Begin("ThemePark", origin)
	buildGround(kit)
	buildEntrance(kit)
	buildFerrisWheel(kit)
	buildCoaster(kit)
	buildCarousel(kit)
	buildBumperCars(kit)
	buildTent(kit)
	buildTunnel(kit)
	buildCarts(kit)
	WorldKit.Barrier(kit, W, D)
	WorldKit.SpawnPad(kit, folder, origin, v(0, 0, HD - 60), C.Pink)

	WorldKit.HideZone(folder, origin, v(170, 12, 80), v(70, 24, 70), 12, "Circus tent")
	WorldKit.HideZone(folder, origin, v(-60, 6, 150), v(70, 12, 16), 10, "Tunnel of Fun")
	WorldKit.HideZone(folder, origin, v(110, 4, -70), v(54, 8, 26), 7, "Under the coaster station")

	WorldKit.Patrol(folder, origin, { v(0, 0, 100), v(110, 0, 40), v(30, 0, -110), v(-60, 0, -100), v(-90, 0, 40), v(0, 0, 160), v(60, 0, -40) })
	WorldKit.SpawnArea(folder, origin, W - 10, D - 10, 220)
	return WorldKit.Finish(folder, kit, parent)
end

return ThemePark
