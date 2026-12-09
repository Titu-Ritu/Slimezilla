--[[
	DinoIsland — world 8 (Scale 25). A tropical island, 520 x 520 studs.

	  back: a smoking volcano with a LAVA RIVER flowing down the middle
	        (touching lava makes you spit toys out and shrink — use the log bridges!)
	  jungle: palm trees, giant ferns, a fossil arch, dino nests
	  hiding spots: the hollow log, the rock cave, the giant fern thicket
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local ModelKit = require(Shared.ModelKit)
local Palette = require(Shared.Palette)
local WorldKit = require(script.Parent.WorldKit)

local C, P, N = Palette.Candy, Palette.Pastel, Palette.Neutral
local GRASS, SAND, NEON, ROCK, WOOD = Enum.Material.Grass, Enum.Material.Sand, Enum.Material.Neon, Enum.Material.Slate, Enum.Material.Wood

local W, D = 520, 520
local HW, HD = W / 2, D / 2

local LAVA = Color3.fromRGB(235, 70, 25)
local STONE = Color3.fromRGB(150, 140, 135)
local JUNGLE = Color3.fromRGB(90, 190, 90)

local DinoIsland = {}

local function v(x, y, z)
	return Vector3.new(x, y, z)
end

local function buildGround(kit)
	kit:Box(v(W + 8, 4, D + 8), v(0, -2, 0), Color3.fromRGB(245, 222, 160), { Material = SAND, Spawnable = true })
	kit:CylY(1, 440, v(0, 0.5, 0), JUNGLE, { Material = GRASS, Spawnable = true })
	-- ocean all around (scenery)
	kit:Box(v(2200, 1, 2200), v(0, -3, 0), Color3.fromRGB(60, 180, 240), { Material = Enum.Material.Glass, Transparency = 0.2, Collide = false, CastShadow = false })
	for i = 0, 23 do -- foam
		local a = i * math.pi / 12
		kit:Ellipsoid(v(40, 1, 14), CFrame.new(math.cos(a) * 300, -2.3, math.sin(a) * 300) * CFrame.Angles(0, -a + math.pi / 2, 0), N.White, { Collide = false, Transparency = 0.3 })
	end
end

local function palm(kit, x: number, z: number, h: number)
	for i = 0, 5 do -- trunk segments, slightly curved
		local y = i * h / 6 + h / 12
		kit:CylY(h / 6 + 0.4, 5 - i * 0.4, v(x + i * 0.8, y, z), if i % 2 == 0 then Color3.fromRGB(180, 130, 80) else Color3.fromRGB(160, 110, 70), { Material = WOOD })
	end
	local top = v(x + 5, h, z)
	for i = 0, 6 do
		local a = i * math.pi * 2 / 7
		kit:Ellipsoid(v(6, 1.2, 30), CFrame.new(top) * CFrame.Angles(0, a, 0) * CFrame.new(0, -3, -13) * CFrame.Angles(-0.35, 0, 0), JUNGLE, { Collide = false })
	end
	for i = 0, 2 do -- coconuts
		kit:Ball(4, top + v(math.cos(i * 2.1) * 2.5, -3, math.sin(i * 2.1) * 2.5), Color3.fromRGB(130, 90, 60), { Collide = false })
	end
end

local function fern(kit, x: number, z: number, s: number)
	for i = 0, 5 do
		local a = i * math.pi / 3
		kit:Ellipsoid(v(s * 0.35, s * 0.08, s * 1.4), CFrame.new(x, s * 0.25, z) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -s * 0.5) * CFrame.Angles(0.5, 0, 0), Color3.fromRGB(80, 170, 80), { Collide = false })
	end
end

local function buildVolcano(kit)
	local cx, cz = 0, -180
	local tiers = { { 170, 22 }, { 140, 22 }, { 108, 22 }, { 78, 22 }, { 52, 16 } }
	local y = 0
	for i, t in tiers do
		kit:CylY(t[2], t[1], v(cx, y + t[2] / 2, cz), Palette.Darken(STONE, i * 0.05), { Material = ROCK })
		y += t[2]
	end
	kit:CylY(2, 40, v(cx, y + 0.5, cz), LAVA, { Material = NEON }) -- lava pool on top
	for i = 0, 4 do -- smoke puffs
		kit:Ball(18 + i * 6, v(cx + math.sin(i) * 8, y + 20 + i * 18, cz + math.cos(i) * 6), Color3.fromRGB(200, 195, 200), { Collide = false, Transparency = 0.25, CastShadow = false })
	end
	for i = 0, 5 do -- lava drips down the sides
		local a = i * math.pi / 3 + 0.3
		kit:Box(v(6, 60, 1), CFrame.new(cx + math.cos(a) * 56, 52, cz + math.sin(a) * 56) * CFrame.Angles(0, -a + math.pi / 2, 0) * CFrame.Angles(0.5, 0, 0), LAVA, { Material = NEON, Collide = false })
	end
	-- smoke particles from the top
	local vent = kit:Box(v(10, 1, 10), v(cx, y + 2, cz), STONE, { Transparency = 1, Collide = false })
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Rate = 6
	smoke.Lifetime = NumberRange.new(4, 6)
	smoke.Speed = NumberRange.new(8, 14)
	smoke.Size = NumberSequence.new(10, 30)
	smoke.Transparency = NumberSequence.new(0.4, 1)
	smoke.Color = ColorSequence.new(Color3.fromRGB(220, 215, 220))
	smoke.Parent = vent
end

local function buildLavaRiver(kit)
	-- a winding lava river from the volcano to the south beach
	local pts = {}
	for i = 0, 12 do
		local z = -95 + i * 26
		table.insert(pts, v(math.sin(i * 0.7) * 30, 0, z))
	end
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		local mid = (a + b) / 2
		local seg = kit:Box(v(14, 0.6, (b - a).Magnitude + 2), CFrame.lookAt(mid + v(0, 0.8, 0), b + v(0, 0.8, 0)), LAVA, { Material = NEON })
		WorldKit.Hazard(seg, "Lava")
		kit:Box(v(18, 0.4, (b - a).Magnitude + 2), CFrame.lookAt(mid + v(0, 0.6, 0), b + v(0, 0.6, 0)), Color3.fromRGB(90, 70, 70), { Material = ROCK, Collide = false }) -- dark banks
	end
	-- log bridges across it (stand on the log, not the lava!)
	for _, i in { 3, 7, 10 } do
		local p = pts[i]
		kit:Cyl(30, 6, CFrame.new(p + v(0, 4, 0)), Color3.fromRGB(160, 110, 70), { Material = WOOD, Spawnable = true })
		for _, s in { -1, 1 } do -- little ramps up onto the log
			kit:Box(v(8, 1, 8), CFrame.new(p + v(s * 19, 2, 0)) * CFrame.Angles(0, 0, s * 0.45), Color3.fromRGB(160, 110, 70), { Material = WOOD })
		end
	end
	local sign = kit:Box(v(16, 8, 1), v(34, 12, 80), N.White, { Collide = false })
	ModelKit.Label(sign, Enum.NormalId.Back, "🔥 HOT LAVA!", C.Red, nil, 8)
	kit:CylY(12, 1, v(34, 6, 80), N.WoodDark, { Collide = false })
end

local function buildFossilArch(kit)
	local cx, cz = 150, -40
	local bone = Color3.fromRGB(245, 235, 210)
	for i = 0, 8 do -- a giant ribcage arch
		local z = cz - 32 + i * 8
		for _, s in { -1, 1 } do
			kit:Ellipsoid(v(4, 40, 4), CFrame.new(cx + s * 12, 18, z) * CFrame.Angles(0, 0, s * 0.35), bone, { Collide = false })
		end
	end
	kit:CylZ(76, 6, v(cx, 36, cz), bone, { Collide = false }) -- spine
	kit:Ellipsoid(v(26, 18, 34), v(cx, 30, cz - 50), bone, { Collide = false }) -- skull
	kit:Ball(6, v(cx - 6, 34, cz - 64), N.Ink, { Collide = false })
	kit:Ball(6, v(cx + 6, 34, cz - 64), N.Ink, { Collide = false })
end

local function buildNest(kit, x: number, z: number)
	for i = 0, 11 do
		local a = i * math.pi / 6
		kit:Cyl(14, 2, CFrame.new(x + math.cos(a) * 14, 2, z + math.sin(a) * 14) * CFrame.Angles(0, -a, 0.2), Color3.fromRGB(170, 130, 80), { Material = WOOD })
	end
	kit:CylY(1, 26, v(x, 0.5, z), Color3.fromRGB(200, 170, 110), { Spawnable = true })
	for i = 0, 2 do
		kit:Ellipsoid(v(7, 9, 7), v(x + (i - 1) * 7, 4.5, z + (i % 2) * 4), ({ P.Mint, P.Sky, P.Lemon })[i + 1], { Collide = false })
	end
end

local function buildHideSpots(kit)
	-- hollow log (both ends open)
	local lx, lz = -150, 40
	local wood = Color3.fromRGB(150, 100, 60)
	kit:Box(v(60, 2, 16), v(lx, 13, lz), wood, { Material = WOOD, Spawnable = true })
	kit:Box(v(60, 12, 2), v(lx, 6, lz - 7), wood, { Material = WOOD })
	kit:Box(v(60, 12, 2), v(lx, 6, lz + 7), wood, { Material = WOOD })
	kit:Cyl(60, 18, v(lx, 7, lz), wood, { Material = WOOD, Collide = false, Transparency = 0.02 })
	kit:Cyl(0.6, 14, v(lx - 30.2, 7, lz), Color3.fromRGB(60, 40, 30), { Collide = false })
	kit:Cyl(0.6, 14, v(lx + 30.2, 7, lz), Color3.fromRGB(60, 40, 30), { Collide = false })
	for i = 0, 3 do
		kit:Ellipsoid(v(8, 3, 6), v(lx - 20 + i * 14, 16, lz + (i % 2) * 3), Color3.fromRGB(110, 200, 100), { Collide = false }) -- moss
	end
	-- rock cave: boulders around a hollow, entrance facing +X
	local rx, rz = 120, 120
	kit:Box(v(4, 16, 32), v(rx - 14, 8, rz), STONE, { Material = ROCK }) -- back wall
	kit:Box(v(30, 16, 4), v(rx, 8, rz - 14), STONE, { Material = ROCK }) -- side walls
	kit:Box(v(30, 16, 4), v(rx, 8, rz + 14), STONE, { Material = ROCK })
	kit:Box(v(32, 4, 32), v(rx, 16, rz), STONE, { Material = ROCK, Spawnable = true }) -- roof
	for _, b in { { -14, -14, 22 }, { -14, 14, 22 }, { 2, -16, 18 }, { 2, 16, 18 }, { -6, 0, 26 } } do -- boulder look
		kit:Ball(b[3], v(rx + b[1], 8 + b[3] * 0.2, rz + b[2]), Palette.Lighten(STONE, 0.05), { Material = ROCK, Collide = false })
	end
	-- giant fern thicket (decor; the hiding zone sits under the fronds)
	for _, f in { { -60, 160 }, { -45, 175 }, { -75, 178 } } do
		fern(kit, f[1], f[2], 40)
	end
end

function DinoIsland.Build(parent: Instance, origin: CFrame): Folder
	local folder, kit = WorldKit.Begin("DinoIsland", origin)
	buildGround(kit)
	buildVolcano(kit)
	buildLavaRiver(kit)
	buildFossilArch(kit)
	buildNest(kit, -160, -100)
	buildNest(kit, 170, 190)
	buildHideSpots(kit)
	for _, p in { { -200, -40, 60 }, { -190, 150, 70 }, { 200, 60, 64 }, { 90, 210, 56 }, { -100, -190, 66 }, { 190, -150, 60 }, { -40, 90, 58 } } do
		palm(kit, p[1], p[2], p[3])
	end
	for _, f in { { 60, 40 }, { -100, 0 }, { 100, -120 }, { -60, -60 }, { 200, 140 } } do
		fern(kit, f[1], f[2], 24)
	end
	WorldKit.Barrier(kit, W, D)
	WorldKit.SpawnPad(kit, folder, origin, v(-60, 0, 215), C.Lime)

	WorldKit.HideZone(folder, origin, v(-150, 6, 40), v(60, 12, 12), 10, "Hollow log")
	WorldKit.HideZone(folder, origin, v(122, 7, 120), v(22, 14, 22), 10, "Rock cave")
	WorldKit.HideZone(folder, origin, v(-60, 5, 172), v(40, 10, 30), 7, "Fern thicket")

	WorldKit.Patrol(folder, origin, { v(-80, 0, 40), v(-100, 0, -60), v(80, 0, -60), v(80, 0, 60), v(150, 0, 30), v(-150, 0, 120), v(70, 0, 160) })
	WorldKit.SpawnArea(folder, origin, W - 10, D - 10, 260)
	return WorldKit.Finish(folder, kit, parent)
end

return DinoIsland
