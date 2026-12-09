-- Dino Island things (unit space: largest side ~1, bottom at y = 0, front faces -Z)

local Palette = require(script.Parent.Parent.Palette)

local C, P, N = Palette.Candy, Palette.Pastel, Palette.Neutral
local NEON, GLASS, WOOD = Enum.Material.Neon, Enum.Material.Glass, Enum.Material.Wood

local function v(x, y, z)
	return Vector3.new(x, y, z)
end

local function eyes(kit, y: number, z: number, dx: number, r: number)
	for _, s in { -1, 1 } do
		kit:Ellipsoid(v(r, r * 1.3, r * 0.6), v(s * dx, y, z), N.Ink)
		kit:Ball(r * 0.4, v(s * dx - r * 0.18, y + r * 0.25, z - r * 0.28), N.White, { Material = NEON })
	end
end

-- a cute little dino body (Triceratops / LongNeck share the legs)
local function legs(kit, color: Color3, w: number, l: number, h: number)
	for _, x in { -w, w } do
		for _, z in { -l, l } do
			kit:CylY(h, 0.14, v(x, h / 2, z), color)
		end
	end
end

local M = {}

M.Fern = function(kit, rng)
	local green = Palette.Pick({ Color3.fromRGB(80, 170, 80), Color3.fromRGB(100, 190, 90) }, rng)
	for i = 0, 6 do
		local a = i * math.pi * 2 / 7
		kit:Ellipsoid(v(0.18, 0.05, 0.6), CFrame.new(0, 0.25, 0) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -0.25) * CFrame.Angles(0.6, 0, 0), green)
	end
	kit:CylY(0.3, 0.06, v(0, 0.15, 0), Palette.Darken(green, 0.2))
	kit:Ball(0.12, v(0, 0.36, 0), Palette.Lighten(green, 0.3))
end

M.DinoEgg = function(kit, rng)
	local shell = Palette.Pick({ P.Mint, P.Sky, P.Lemon, P.Pink }, rng)
	kit:Ellipsoid(v(0.7, 0.96, 0.7), v(0, 0.48, 0), shell, { Reflectance = 0.08 })
	for _ = 1, 6 do
		local a = rng:NextNumber(0, math.pi * 2)
		local y = rng:NextNumber(0.25, 0.75)
		kit:Ellipsoid(v(0.14, 0.14, 0.04), CFrame.new(math.cos(a) * 0.32, y, math.sin(a) * 0.32) * CFrame.Angles(0, -a + math.pi / 2, 0), Palette.Darken(shell, 0.2))
	end
	-- a crack with a baby dino peeking out
	kit:Ellipsoid(v(0.3, 0.26, 0.16), v(0, 0.86, -0.18), C.Lime)
	eyes(kit, 0.9, -0.26, 0.06, 0.05)
end

M.Fossil = function(kit, _rng)
	local rock = Color3.fromRGB(190, 170, 150)
	local bone = Color3.fromRGB(250, 240, 220)
	kit:RoundedBox(v(1, 0.3, 0.7), v(0, 0.15, 0), rock, 0.15)
	-- a little dino skeleton pressed into the rock
	kit:Ellipsoid(v(0.2, 0.04, 0.16), v(-0.3, 0.31, 0), bone) -- skull
	for i = 0, 5 do
		kit:Box(v(0.06, 0.03, 0.06), v(-0.18 + i * 0.08, 0.31, 0), bone) -- spine
		if i > 0 and i < 4 then
			kit:Box(v(0.03, 0.03, 0.22), v(-0.18 + i * 0.08, 0.31, 0), bone) -- ribs
		end
	end
	kit:Ellipsoid(v(0.3, 0.03, 0.06), CFrame.new(0.38, 0.31, 0.06) * CFrame.Angles(0, 0.4, 0), bone) -- tail
end

M.PalmTree = function(kit, _rng)
	for i = 0, 4 do
		kit:CylY(0.2, 0.12 - i * 0.01, v(i * 0.02, 0.1 + i * 0.18, 0), if i % 2 == 0 then Color3.fromRGB(180, 130, 80) else Color3.fromRGB(160, 110, 70), { Material = WOOD })
	end
	local top = v(0.1, 0.92, 0)
	for i = 0, 5 do
		local a = i * math.pi / 3
		kit:Ellipsoid(v(0.14, 0.04, 0.6), CFrame.new(top) * CFrame.Angles(0, a, 0) * CFrame.new(0, -0.06, -0.24) * CFrame.Angles(-0.3, 0, 0), Color3.fromRGB(90, 190, 90))
	end
	kit:Ball(0.1, top + v(0.06, -0.08, 0), Color3.fromRGB(130, 90, 60))
	kit:Ball(0.1, top + v(-0.06, -0.08, 0.04), Color3.fromRGB(130, 90, 60))
end

M.Triceratops = function(kit, rng)
	local color = Palette.Pick({ C.Orange, C.Sky, C.Purple }, rng)
	legs(kit, color, 0.16, 0.22, 0.24)
	kit:Ellipsoid(v(0.5, 0.42, 0.8), v(0, 0.42, 0.05), color)
	kit:Ellipsoid(v(0.3, 0.3, 0.36), v(0, 0.48, -0.42), color) -- head
	kit:Ellipsoid(v(0.56, 0.5, 0.08), CFrame.new(0, 0.62, -0.3) * CFrame.Angles(-0.4, 0, 0), Palette.Lighten(color, 0.3)) -- frill
	kit:CylY(0.22, 0.05, CFrame.new(-0.1, 0.66, -0.52) * CFrame.Angles(-1, 0, 0), N.White) -- horns
	kit:CylY(0.22, 0.05, CFrame.new(0.1, 0.66, -0.52) * CFrame.Angles(-1, 0, 0), N.White)
	kit:CylY(0.12, 0.05, CFrame.new(0, 0.48, -0.62) * CFrame.Angles(-1.2, 0, 0), N.White)
	eyes(kit, 0.54, -0.58, 0.08, 0.06)
	kit:Ellipsoid(v(0.16, 0.16, 0.4), CFrame.new(0, 0.36, 0.5) * CFrame.Angles(0.3, 0, 0), color) -- tail
end

M.LongNeck = function(kit, rng)
	local color = Palette.Pick({ C.Mint, C.Lime, C.Sky }, rng)
	legs(kit, color, 0.12, 0.2, 0.28)
	kit:Ellipsoid(v(0.4, 0.34, 0.64), v(0, 0.4, 0.1), color)
	kit:CylY(0.6, 0.12, CFrame.new(0, 0.7, -0.24) * CFrame.Angles(-0.35, 0, 0), color) -- long neck
	kit:Ellipsoid(v(0.18, 0.16, 0.26), v(0, 1.0, -0.4), color) -- head
	eyes(kit, 1.04, -0.5, 0.05, 0.045)
	kit:Ellipsoid(v(0.06, 0.03, 0.02), v(0, 0.96, -0.53), Color3.fromRGB(170, 50, 80))
	for i = 0, 3 do
		kit:Ellipsoid(v(0.1, 0.1, 0.03), v(0, 0.56 - i * 0.02, -0.04 + i * 0.12), Palette.Darken(color, 0.15)) -- spots
	end
	kit:Ellipsoid(v(0.1, 0.1, 0.5), CFrame.new(0, 0.34, 0.56) * CFrame.Angles(0.3, 0, 0), color)
end

M.DiamondDinoEgg = function(kit, _rng)
	local crystal = Color3.fromRGB(180, 235, 255)
	kit:Ellipsoid(v(0.7, 0.96, 0.7), v(0, 0.48, 0), crystal, { Material = GLASS, Transparency = 0.2, Reflectance = 0.4 })
	for i = 0, 7 do -- facets
		local a = i * math.pi / 4
		kit:Box(v(0.22, 0.5, 0.02), CFrame.new(math.cos(a) * 0.32, 0.48, math.sin(a) * 0.32) * CFrame.Angles(0, -a + math.pi / 2, 0), Color3.fromRGB(230, 250, 255), { Material = GLASS, Transparency = 0.15, Reflectance = 0.5 })
	end
	kit:Ellipsoid(v(0.36, 0.5, 0.36), v(0, 0.48, 0), Color3.fromRGB(140, 220, 255), { Material = NEON, Transparency = 0.4 })
	kit:CylY(0.06, 0.8, v(0, 0.03, 0), Color3.fromRGB(255, 205, 60), { Reflectance = 0.3 }) -- golden nest ring
end

return M
