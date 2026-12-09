--[[
	City — world 7 (Scale 15). A bright skyline, 520 x 520 studs.

	  a 3 x 3 grid of roads; city blocks full of towers with glowing windows
	  a stadium (SE), a parking garage with ramps up to its rooftop (NW) — the
	  helicopter can't land up there, so rooftops are a good escape
	  hiding spots: the subway tunnel, under the overpass, the stadium tunnel
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local ModelKit = require(Shared.ModelKit)
local Palette = require(Shared.Palette)
local WorldKit = require(script.Parent.WorldKit)

local C, P, N = Palette.Candy, Palette.Pastel, Palette.Neutral
local NEON, GLASS, GRASS = Enum.Material.Neon, Enum.Material.Glass, Enum.Material.Grass

local W, D = 520, 520
local HW, HD = W / 2, D / 2
local ROAD = 36
local ROADS = { -130, 0, 130 }
local ASPHALT = Color3.fromRGB(85, 90, 110)
local SIDEWALK = Color3.fromRGB(220, 222, 232)

local City = {}

local function v(x, y, z)
	return Vector3.new(x, y, z)
end

local function buildGround(kit)
	kit:Box(v(W + 8, 4, D + 8), v(0, -2, 0), SIDEWALK, { Spawnable = true })
	for _, r in ROADS do
		kit:Box(v(W, 0.2, ROAD), v(0, 0.1, r), ASPHALT, { Spawnable = true })
		kit:Box(v(ROAD, 0.2, D), v(r, 0.1, 0), ASPHALT, { Spawnable = true })
		for t = -HW + 12, HW - 12, 26 do
			kit:Box(v(12, 0.06, 1.2), v(t, 0.22, r), N.White, { Collide = false })
			kit:Box(v(1.2, 0.06, 12), v(r, 0.22, t), N.White, { Collide = false })
		end
	end
end

-- A tower with glowing window bands and a rooftop detail
local function tower(kit, x: number, z: number, w: number, d: number, h: number, color: Color3, rng)
	kit:Box(v(w, h, d), v(x, h / 2, z), color, { Reflectance = 0.05 })
	for y = 12, h - 8, 12 do
		kit:Box(v(w + 0.4, 5, d + 0.4), v(x, y, z), Color3.fromRGB(200, 230, 255), { Material = GLASS, Transparency = 0.15, Reflectance = 0.3, Collide = false })
	end
	kit:Box(v(w + 2, 2, d + 2), v(x, h + 1, z), Palette.Darken(color, 0.2), { Spawnable = true })
	if rng:NextNumber() < 0.5 then
		kit:CylY(16, 1, v(x, h + 10, z), N.White, { Collide = false }) -- antenna
		kit:Ball(2.4, v(x, h + 18, z), C.Red, { Material = NEON, Collide = false })
	else
		kit:Box(v(w * 0.5, 8, d * 0.5), v(x, h + 6, z), N.White) -- rooftop room
	end
	-- shop window at street level
	kit:Box(v(w * 0.7, 10, 0.4), v(x, 6, z - d / 2 - 0.2), Palette.Pick({ P.Pink, P.Lemon, P.Mint, P.Sky }, rng), { Material = NEON, Transparency = 0.4, Collide = false })
end

local function block(kit, cx: number, cz: number, rng)
	local colors = { Color3.fromRGB(140, 170, 230), Color3.fromRGB(230, 170, 200), Color3.fromRGB(170, 220, 210), Color3.fromRGB(240, 210, 150), Color3.fromRGB(190, 180, 240) }
	for _, o in { { -24, -24 }, { 24, -24 }, { -24, 24 }, { 24, 24 } } do
		if rng:NextNumber() < 0.85 then
			tower(kit, cx + o[1], cz + o[2], rng:NextNumber(30, 38), rng:NextNumber(30, 38), rng:NextInteger(6, 16) * 12, Palette.Pick(colors, rng), rng)
		else
			kit:Box(v(36, 1, 36), v(cx + o[1], 0.5, cz + o[2]), Color3.fromRGB(122, 210, 98), { Material = GRASS, Spawnable = true }) -- tiny park
			kit:CylY(14, 3, v(cx + o[1], 7, cz + o[2]), N.WoodDark)
			kit:Ball(20, v(cx + o[1], 20, cz + o[2]), Color3.fromRGB(96, 196, 104), { Collide = false })
		end
	end
end

local function buildGarage(kit)
	-- NW block: a 3-level parking garage, ramps up to the open rooftop
	local cx, cz = -195, -195
	local levels = { 12, 24, 36 }
	for _, y in levels do
		kit:Box(v(80, 2, 80), v(cx, y, cz), Color3.fromRGB(190, 195, 210), { Spawnable = true })
		kit:Box(v(80, 3, 1.4), v(cx, y + 2.5, cz - 40), C.Yellow)
		kit:Box(v(1.4, 3, 80), v(cx - 40, y + 2.5, cz), C.Yellow)
	end
	for _, p in { { -36, -36 }, { 36, -36 }, { -36, 36 }, { 36, 36 }, { 0, 0 } } do
		kit:Box(v(4, 36, 4), v(cx + p[1], 18, cz + p[2]), Color3.fromRGB(170, 175, 190))
	end
	-- a big staircase up the east side to the rooftop (8 steps of 4.5)
	WorldKit.Steps(kit, v(cx + 45, 0, cz + 36), v(0, 0, -1), 8, 4.5, 8, 10, { C.Yellow, Color3.fromRGB(170, 175, 190) }, false)
	local sign = kit:Box(v(30, 10, 1), v(cx, 46, cz + 40.6), C.Sky, { Collide = false })
	ModelKit.Label(sign, Enum.NormalId.Back, "🅿️ ROOFTOP", N.White, nil, 6)
end

local function buildStadium(kit)
	local cx, cz = 195, 195
	local r = 42
	kit:CylY(1, r * 2 - 10, v(cx, 0.5, cz), Color3.fromRGB(110, 200, 100), { Material = GRASS, Spawnable = true })
	for i = 0, 23 do
		local a = i * math.pi / 12
		if i ~= 18 then -- leave the players' tunnel gap toward -Z
			kit:Box(v(12, 30, 6), CFrame.new(cx + math.cos(a) * r, 15, cz + math.sin(a) * r) * CFrame.Angles(0, -a + math.pi / 2, 0) * CFrame.Angles(0.3, 0, 0), if i % 2 == 0 then C.Red else N.White)
		end
	end
	-- players' tunnel (hide inside): low roof over the gap
	local tz = cz - r
	kit:Box(v(12, 2, 22), v(cx, 11, tz), C.Red, { Spawnable = true })
	kit:Box(v(1.5, 10, 22), v(cx - 6, 5, tz), C.Red)
	kit:Box(v(1.5, 10, 22), v(cx + 6, 5, tz), C.Red)
	for i = 0, 3 do -- floodlights
		local a = i * math.pi / 2 + math.pi / 4
		local p = v(cx + math.cos(a) * (r + 10), 0, cz + math.sin(a) * (r + 10))
		kit:CylY(70, 2, p + v(0, 35, 0), N.White, { Collide = false })
		kit:Box(v(12, 8, 2), p + v(0, 72, 0), Color3.fromRGB(255, 250, 220), { Material = NEON, Collide = false })
	end
end

local function buildSubway(kit)
	-- a covered subway tunnel along the middle road's sidewalk
	local cx, cz = -65, 23
	kit:Box(v(70, 2, 12), v(cx, 11, cz), Color3.fromRGB(120, 130, 150), { Spawnable = true })
	kit:Box(v(70, 10, 1.4), v(cx, 5, cz - 5.3), Color3.fromRGB(120, 130, 150))
	kit:Box(v(70, 10, 1.4), v(cx, 5, cz + 5.3), Color3.fromRGB(120, 130, 150))
	local sign = kit:Box(v(14, 6, 1), v(cx - 36, 14, cz), C.Sky, { Collide = false })
	ModelKit.Label(sign, Enum.NormalId.Front, "🚇 METRO", N.White, nil, 8)
	for i = 0, 6 do
		kit:Box(v(4, 0.4, 8), v(cx - 30 + i * 10, 9.8, cz), Color3.fromRGB(255, 240, 200), { Material = NEON, Collide = false })
	end
end

local function buildOverpass(kit)
	-- a road bridge over the east road: the low space under its ends is a hiding spot
	local cx, cz = 130, -65
	kit:Box(v(60, 3, 30), v(cx, 18, cz), Color3.fromRGB(160, 165, 185), { Spawnable = true })
	for _, s in { -1, 1 } do
		kit:Box(v(60, 2, 1.2), v(cx, 20.5, cz + s * 15), C.Yellow)
		kit:Box(v(6, 16.5, 30), v(cx + s * 27, 8.25, cz), Color3.fromRGB(150, 155, 175))
	end
	-- low crawl space under the ramp on the west side
	kit:Box(v(24, 1.5, 30), v(cx - 42, 7.5, cz), Color3.fromRGB(150, 155, 175), { Spawnable = true })
	kit:Box(v(24, 7, 1.5), v(cx - 42, 3.5, cz - 15), Color3.fromRGB(150, 155, 175))
	WorldKit.Steps(kit, v(cx - 42, 0, cz + 22), v(0, 0, -1), 2, 4.2, 3, 12, { C.Yellow, C.Orange }, false)
end

local function buildBillboards(kit)
	for _, b in { { -65, -195, "🍕 PIZZA!", C.Orange }, { 65, 65, "🧃 SLIME JUICE", C.Lime }, { -195, 65, "🎮 PLAY!", C.Purple } } do
		local s = kit:Box(v(40, 20, 2), v(b[1], 60, b[2] - 30), b[4], { Collide = false })
		ModelKit.Label(s, Enum.NormalId.Front, b[3], N.White, Palette.Darken(b[4], 0.4), 5)
		kit:CylY(50, 2, v(b[1] - 14, 25, b[2] - 30), N.Ink, { Collide = false })
		kit:CylY(50, 2, v(b[1] + 14, 25, b[2] - 30), N.Ink, { Collide = false })
	end
end

function City.Build(parent: Instance, origin: CFrame): Folder
	local rng = Random.new(1500)
	local folder, kit = WorldKit.Begin("City", origin)
	buildGround(kit)
	for _, bx in { -195, -65, 65, 195 } do
		for _, bz in { -195, -65, 65, 195 } do
			local special = (bx == -195 and bz == -195) or (bx == 195 and bz == 195) or (bx == -65 and bz == 65) or (bx == 65 and bz == -65)
			if not special then
				block(kit, bx, bz, rng)
			end
		end
	end
	buildGarage(kit)
	buildStadium(kit)
	buildSubway(kit)
	buildOverpass(kit)
	buildBillboards(kit)
	-- an open plaza with a fountain where the spawn is
	kit:CylY(6, 40, v(-65, 3, 80), Color3.fromRGB(230, 230, 245))
	kit:CylY(1, 34, v(-65, 6.2, 80), Color3.fromRGB(110, 200, 255), { Material = GLASS, Transparency = 0.25, Spawnable = true })
	kit:CylY(14, 5, v(-65, 10, 80), Color3.fromRGB(230, 230, 245))
	WorldKit.Barrier(kit, W, D)
	WorldKit.SpawnPad(kit, folder, origin, v(-65, 0, 50), C.Sky)

	WorldKit.HideZone(folder, origin, v(-65, 5, 23), v(70, 10, 9), 8, "Subway tunnel")
	WorldKit.HideZone(folder, origin, v(88, 3.5, -65), v(24, 7, 28), 6, "Under the overpass")
	WorldKit.HideZone(folder, origin, v(195, 5, 153), v(10, 10, 22), 8, "Stadium tunnel")

	WorldKit.Patrol(folder, origin, { v(0, 0, 0), v(130, 0, 130), v(0, 0, -130), v(-130, 0, 0), v(-130, 0, 130), v(130, 0, -130), v(0, 0, 130) })
	WorldKit.SpawnArea(folder, origin, W - 10, D - 10, 260)
	return WorldKit.Finish(folder, kit, parent)
end

return City
