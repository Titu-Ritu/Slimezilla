--[[
	Space — world 10 (Scale 60). A purple moon surface, 560 x 560 studs, with
	floaty low gravity (EconomyConfig: Space.Gravity).

	  craters, moon rocks, floating asteroid stepping stones, satellites,
	  a space station, a crashed rocket, planets + the Sun in the sky
	  hiding spots: the space station pod, inside the crashed rocket, the crater cave
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local ModelKit = require(Shared.ModelKit)
local Palette = require(Shared.Palette)
local WorldKit = require(script.Parent.WorldKit)

local C, P, N = Palette.Candy, Palette.Pastel, Palette.Neutral
local NEON, GLASS, METAL, ROCK = Enum.Material.Neon, Enum.Material.Glass, Enum.Material.Metal, Enum.Material.Slate

local W, D = 560, 560
local HW, HD = W / 2, D / 2

local MOON = Color3.fromRGB(175, 165, 205)
local MOON_DARK = Color3.fromRGB(140, 130, 175)

local Space = {}

local function v(x, y, z)
	return Vector3.new(x, y, z)
end

local function crater(kit, x: number, z: number, r: number)
	for i = 0, 15 do
		local a = i * math.pi / 8
		kit:Ellipsoid(v(r * 0.5, r * 0.18, r * 0.3), CFrame.new(x + math.cos(a) * r, 0, z + math.sin(a) * r) * CFrame.Angles(0, -a + math.pi / 2, 0), MOON_DARK, { Material = ROCK, Spawnable = true })
	end
	kit:CylY(0.3, r * 1.6, v(x, 0.15, z), Palette.Darken(MOON, 0.12), { Material = ROCK, Spawnable = true })
end

local function buildGround(kit, rng)
	kit:Box(v(W + 8, 4, D + 8), v(0, -2, 0), MOON, { Material = ROCK, Spawnable = true })
	crater(kit, -140, -60, 40)
	crater(kit, 150, 140, 34)
	crater(kit, 60, -170, 28)
	crater(kit, -180, 170, 30)
	for _ = 1, 30 do -- moon rocks
		local s = rng:NextNumber(4, 12)
		kit:Ball(s, v(rng:NextNumber(-HW + 20, HW - 20), s * 0.25, rng:NextNumber(-HD + 20, HD - 20)), Palette.Pick({ MOON_DARK, MOON, Color3.fromRGB(190, 180, 220) }, rng), { Material = ROCK })
	end
	for _ = 1, 26 do -- glowing crystals
		local p = v(rng:NextNumber(-HW + 20, HW - 20), 0, rng:NextNumber(-HD + 20, HD - 20))
		local c = Palette.Pick({ C.Sky, C.Pink, C.Mint, C.Purple }, rng)
		for j = 0, 2 do
			kit:Box(v(2, 7 + j * 2, 2), CFrame.new(p + v(j * 1.5, 3, 0)) * CFrame.Angles(0, j, (j - 1) * 0.35), c, { Material = NEON, Transparency = 0.2, Collide = false })
		end
	end
end

local function buildSky(kit)
	-- planets and the Sun far away (scenery only)
	kit:Ball(260, v(700, 380, -900), Color3.fromRGB(255, 220, 90), { Material = NEON, Collide = false, CastShadow = false })
	kit:Ball(120, v(-500, 260, -700), Color3.fromRGB(120, 180, 255), { Collide = false, CastShadow = false })
	kit:Ellipsoid(v(140, 10, 140), v(-500, 300, -700), Color3.fromRGB(255, 200, 160), { Collide = false, CastShadow = false }) -- cloud band
	kit:Ball(90, v(300, 300, 700), Color3.fromRGB(255, 160, 200), { Collide = false, CastShadow = false })
	kit:CylY(4, 200, CFrame.new(300, 300, 700) * CFrame.Angles(0.3, 0, 0.2), Color3.fromRGB(255, 230, 160), { Collide = false, CastShadow = false, Transparency = 0.2 }) -- rings
	kit:Ball(50, v(-700, 200, 400), Color3.fromRGB(160, 255, 200), { Collide = false, CastShadow = false })
end

local function buildAsteroids(kit, rng)
	-- floating stepping stones up to a high crystal platform (low gravity jumps!)
	local path = { v(80, 8, 40), v(110, 16, 20), v(140, 25, 0), v(170, 34, -20), v(200, 44, -40) }
	for i, p in path do
		kit:Ellipsoid(v(18, 8, 16), CFrame.new(p) * CFrame.Angles(0, i, 0), Palette.Pick({ MOON_DARK, Color3.fromRGB(160, 150, 190) }, rng), { Material = ROCK })
		kit:CylY(1, 14, p + v(0, 3.6, 0), MOON_DARK, { Material = ROCK, Spawnable = true })
	end
	local top = v(220, 50, -70)
	kit:CylY(4, 46, top, Color3.fromRGB(150, 140, 190), { Material = ROCK, Spawnable = true })
	for j = 0, 4 do
		kit:Box(v(4, 18, 4), CFrame.new(top + v(math.cos(j * 1.25) * 14, 11, math.sin(j * 1.25) * 14)) * CFrame.Angles(0, j, 0.2), C.Sky, { Material = NEON, Transparency = 0.15, Collide = false })
	end
end

local function buildStation(kit)
	-- a space station: a hub dome + tubes + a small pod you can hide in (door on +Z)
	local cx, cz = -40, -140
	kit:Ellipsoid(v(70, 44, 70), v(cx, 0, cz), N.White, { Reflectance = 0.15 })
	kit:CylY(3, 74, v(cx, 1.5, cz), Color3.fromRGB(120, 140, 200), { Spawnable = true })
	for i = 0, 5 do -- window ring
		local a = i * math.pi / 3
		kit:Ellipsoid(v(10, 6, 2), CFrame.new(cx + math.cos(a) * 33, 10, cz + math.sin(a) * 33) * CFrame.Angles(0, -a + math.pi / 2, 0), C.Sky, { Material = NEON, Transparency = 0.3, Collide = false })
	end
	kit:CylY(30, 3, v(cx, 37, cz), Color3.fromRGB(190, 195, 215), { Material = METAL, Collide = false }) -- antenna
	kit:Ball(5, v(cx, 54, cz), C.Red, { Material = NEON, Collide = false })
	-- the pod: walls with a doorway toward +Z
	local px, pz = cx + 70, cz + 10
	for i = 0, 11 do
		local a = i * math.pi / 6
		if not (a > math.pi * 0.35 and a < math.pi * 0.65) then
			kit:Box(v(9, 18, 2), CFrame.new(px + math.cos(a) * 16, 9, pz + math.sin(a) * 16) * CFrame.Angles(0, -a + math.pi / 2, 0), N.White, { Reflectance = 0.1 })
		end
	end
	kit:Ellipsoid(v(36, 22, 36), v(px, 18, pz), N.White, { Collide = false, Reflectance = 0.1 })
	kit:Box(v(30, 2, 30), v(px, 19, pz), N.White, { Spawnable = true })
	kit:Cyl(36, 8, v(cx + 50, 8, cz + 6), Color3.fromRGB(190, 195, 215), { Material = METAL, Collide = false }) -- connecting tube
	local sign = kit:Box(v(14, 5, 0.5), v(px, 22, pz + 17), C.Sky, { Collide = false })
	ModelKit.Label(sign, Enum.NormalId.Back, "🚀 POD", N.White, nil, 8)
end

local function buildRocket(kit)
	-- a crashed (well, parked sideways) rocket: crawl inside through the open hatch
	local cx, cz = -170, 60
	for i = 0, 7 do -- hollow body made of panels around the long axis (X)
		local a = i * math.pi / 4
		if i ~= 5 then -- the open hatch, low on the front side
			kit:Box(v(70, 2, 12), CFrame.new(cx, 13 + math.sin(a) * 13, cz + math.cos(a) * 13) * CFrame.Angles(math.pi / 2 - a, 0, 0), if i % 2 == 0 then N.White else Color3.fromRGB(235, 235, 245), { Reflectance = 0.1 })
		end
	end
	kit:Ball(26, v(cx - 36, 13, cz), C.Red, { Collide = false }) -- nose cone
	for _, s in { -1, 1 } do -- fins
		kit:Box(v(16, 2, 14), CFrame.new(cx + 34, 13, cz + s * 18) * CFrame.Angles(0, 0, 0.3), C.Red)
	end
	kit:Box(v(16, 14, 2), CFrame.new(cx + 34, 30, cz), C.Red)
	kit:Cyl(4, 22, v(cx + 37, 13, cz), Color3.fromRGB(120, 120, 140), { Material = METAL, Collide = false }) -- engine
	for i = 0, 2 do
		kit:Cyl(1, 6, v(cx - 10 + i * 14, 13, cz - 13.5), C.Sky, { Material = NEON, Collide = false }) -- windows
	end
	-- a ramp up into the hatch
	kit:Box(v(16, 1.4, 14), CFrame.new(cx, 3, cz - 16) * CFrame.Angles(-0.35, 0, 0), Color3.fromRGB(170, 175, 195), { Material = METAL })
end

local function buildSatellites(kit)
	for _, s in { { 160, -120 }, { -120, 210 }, { 220, 90 } } do
		local p = v(s[1], 0, s[2])
		kit:CylY(24, 3, p + v(0, 12, 0), Color3.fromRGB(190, 195, 215), { Material = METAL })
		kit:Box(v(10, 10, 10), p + v(0, 28, 0), C.Yellow, { Reflectance = 0.2 })
		for _, side in { -1, 1 } do
			kit:Box(v(22, 0.6, 9), p + v(side * 17, 28, 0), Color3.fromRGB(70, 110, 220), { Reflectance = 0.3, Collide = false })
		end
		kit:Ellipsoid(v(12, 4, 12), CFrame.new(p + v(0, 36, 0)) * CFrame.Angles(0.5, 0, 0), N.White, { Collide = false }) -- dish
		kit:Ball(2, p + v(0, 38, -4), C.Red, { Material = NEON, Collide = false })
	end
	-- a flag!
	kit:CylY(30, 1.2, v(30, 15, 200), N.White)
	local flag = kit:Box(v(0.4, 12, 18), v(30, 24, 209), C.Mint, { Collide = false })
	ModelKit.Label(flag, Enum.NormalId.Right, "🟢 SLIMES WERE HERE", N.White, nil, 6)
end

function Space.Build(parent: Instance, origin: CFrame): Folder
	local rng = Random.new(6060)
	local folder, kit = WorldKit.Begin("Space", origin)
	buildGround(kit, rng)
	buildSky(kit)
	buildAsteroids(kit, rng)
	buildStation(kit)
	buildRocket(kit)
	buildSatellites(kit)
	WorldKit.Barrier(kit, W, D)
	WorldKit.SpawnPad(kit, folder, origin, v(0, 0, 230), C.Purple)

	WorldKit.HideZone(folder, origin, v(30, 8, -130), v(26, 16, 26), 12, "Station pod")
	WorldKit.HideZone(folder, origin, v(-170, 13, 60), v(64, 20, 20), 14, "Crashed rocket")

	WorldKit.Patrol(folder, origin, { v(0, 0, 100), v(120, 0, 60), v(80, 0, -80), v(-60, 0, -60), v(-110, 0, 120), v(40, 0, 200), v(-200, 0, -150) })
	WorldKit.SpawnArea(folder, origin, W - 10, D - 10, 200)
	return WorldKit.Finish(folder, kit, parent)
end

return Space
