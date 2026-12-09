-- Kitchen toys (unit space: largest side ~1, bottom at y = 0, front faces -Z)

local Palette = require(script.Parent.Parent.Palette)

local C, P, N = Palette.Candy, Palette.Pastel, Palette.Neutral
local NEON, GLASS, METAL = Enum.Material.Neon, Enum.Material.Glass, Enum.Material.Metal
local STEEL = Color3.fromRGB(210, 214, 225)

local function v(x, y, z)
	return Vector3.new(x, y, z)
end

local function face(kit, y: number, z: number, dx: number, r: number)
	for _, s in { -1, 1 } do
		kit:Ellipsoid(v(r, r * 1.3, r * 0.6), v(s * dx, y, z), N.Ink)
		kit:Ball(r * 0.4, v(s * dx - r * 0.18, y + r * 0.25, z - r * 0.28), N.White, { Material = NEON })
		kit:Ellipsoid(v(r * 1.1, r * 0.6, r * 0.3), v(s * (dx + r * 1.1), y - r * 1.1, z + r * 0.1), Color3.fromRGB(255, 150, 175))
	end
	kit:Ellipsoid(v(r * 1.2, r * 0.45, r * 0.4), v(0, y - r * 1.2, z), Color3.fromRGB(170, 50, 80))
end

local M = {}

M.Spoon = function(kit, _rng)
	kit:Box(v(0.1, 0.05, 0.62), v(0, 0.05, 0.18), STEEL, { Material = METAL, Reflectance = 0.25 }) -- handle
	kit:Ellipsoid(v(0.34, 0.1, 0.42), v(0, 0.06, -0.3), STEEL, { Material = METAL, Reflectance = 0.3 }) -- bowl
	kit:Ellipsoid(v(0.26, 0.04, 0.32), v(0, 0.1, -0.3), Color3.fromRGB(170, 175, 190), { Material = METAL })
	kit:Ball(0.13, v(0, 0.06, 0.5), STEEL, { Material = METAL })
end

M.Apple = function(kit, rng)
	local color = Palette.Pick({ C.Red, C.Red, C.Lime, C.Yellow }, rng)
	kit:Ball(0.86, v(0, 0.43, 0), color, { Reflectance = 0.1 })
	kit:Ellipsoid(v(0.5, 0.2, 0.5), v(0, 0.82, 0), Palette.Darken(color, 0.2))
	kit:CylY(0.22, 0.06, v(0, 0.92, 0), Color3.fromRGB(110, 70, 40))
	kit:Ellipsoid(v(0.28, 0.06, 0.14), CFrame.new(0.12, 0.95, 0) * CFrame.Angles(0, 0, -0.5), Color3.fromRGB(100, 200, 90))
	kit:Ellipsoid(v(0.16, 0.24, 0.08), CFrame.new(-0.22, 0.6, -0.33) * CFrame.Angles(0, 0, 0.4), N.White, { Material = NEON, Transparency = 0.4 })
end

M.Cupcake = function(kit, rng)
	local liner = Palette.Pick({ C.Pink, C.Sky, C.Mint, C.Purple }, rng)
	local frost = Palette.Pick({ P.Pink, P.Lemon, P.Mint, N.White }, rng)
	kit:CylY(0.42, 0.66, v(0, 0.21, 0), liner)
	for i = 0, 7 do -- liner ridges
		local a = i * math.pi / 4
		kit:Box(v(0.06, 0.42, 0.04), CFrame.new(math.cos(a) * 0.33, 0.21, math.sin(a) * 0.33) * CFrame.Angles(0, -a, 0), Palette.Darken(liner, 0.15))
	end
	kit:Ellipsoid(v(0.82, 0.32, 0.82), v(0, 0.5, 0), Color3.fromRGB(200, 140, 90)) -- cake
	kit:Ellipsoid(v(0.78, 0.3, 0.78), v(0, 0.62, 0), frost)
	kit:Ellipsoid(v(0.52, 0.26, 0.52), v(0, 0.76, 0), frost)
	kit:Ball(0.2, v(0, 0.92, 0), C.Red) -- cherry
	for _ = 1, 6 do -- sprinkles
		local a = rng:NextNumber(0, math.pi * 2)
		kit:Box(v(0.08, 0.025, 0.025), CFrame.new(math.cos(a) * 0.26, 0.74, math.sin(a) * 0.26) * CFrame.Angles(0, a, 0), Palette.Pick(Palette.CandyList, rng))
	end
	face(kit, 0.24, -0.34, 0.11, 0.07)
end

M.CerealBox = function(kit, rng)
	local color = Palette.Pick({ C.Red, C.Orange, C.Blue, C.Purple }, rng)
	local box = kit:Box(v(0.7, 1, 0.26), v(0, 0.5, 0), color)
	kit:Box(v(0.6, 0.18, 0.005), v(0, 0.86, -0.131), N.White) -- title strip
	kit.Label(box, Enum.NormalId.Front, "O's", Palette.Darken(color, 0.4), nil)
	kit:CylY(0.02, 0.36, CFrame.new(0, 0.42, -0.14) * CFrame.Angles(math.pi / 2, 0, 0), N.White) -- bowl on the box
	for i = 0, 4 do -- cereal rings
		kit:CylY(0.02, 0.08, CFrame.new(-0.12 + i * 0.06, 0.48 + (i % 2) * 0.03, -0.15) * CFrame.Angles(math.pi / 2, 0, 0), C.Yellow)
	end
	kit:Box(v(0.7, 0.02, 0.27), v(0, 1.01, 0), Palette.Darken(color, 0.15))
end

M.Teapot = function(kit, rng)
	local color = Palette.Pick({ P.Pink, P.Sky, P.Mint, P.Lilac }, rng)
	kit:Ellipsoid(v(0.7, 0.62, 0.7), v(0, 0.36, 0), color, { Reflectance = 0.1 })
	kit:CylY(0.06, 0.5, v(0, 0.04, 0), Palette.Darken(color, 0.15))
	kit:Ellipsoid(v(0.44, 0.14, 0.44), v(0, 0.68, 0), Palette.Lighten(color, 0.3)) -- lid
	kit:Ball(0.12, v(0, 0.78, 0), C.Yellow)
	kit:Cyl(0.36, 0.11, CFrame.new(0, 0.42, -0.42) * CFrame.Angles(0, math.pi / 2, 0) * CFrame.Angles(0, 0, 0.6), color) -- spout
	kit:Cyl(0.06, 0.06, v(0, 0.56, -0.56), color)
	kit:Ellipsoid(v(0.08, 0.36, 0.24), v(0, 0.42, 0.38), color) -- handle
	for _ = 1, 4 do -- polka dots
		local a = rng:NextNumber(-1.2, 1.2)
		kit:Ellipsoid(v(0.1, 0.1, 0.04), CFrame.new(math.sin(a) * 0.35, 0.4 + rng:NextNumber(-0.1, 0.1), -math.cos(a) * 0.33) * CFrame.Angles(0, a, 0), N.White)
	end
end

M.Toaster = function(kit, rng)
	local color = Palette.Pick({ C.Mint, C.Red, C.Sky, C.Yellow }, rng)
	kit:Box(v(1, 0.6, 0.56), v(0, 0.32, 0), color, { Reflectance = 0.12 })
	kit:Cyl(1, 0.56, v(0, 0.62, 0), color, { Reflectance = 0.12 }) -- rounded top
	kit:Box(v(0.9, 0.06, 0.06), v(0, 0.02, 0), N.Ink)
	for _, x in { -0.22, 0.22 } do
		kit:Box(v(0.32, 0.02, 0.12), v(x, 0.9, 0), N.Ink) -- slots
		kit:Box(v(0.28, 0.18, 0.06), v(x, 0.98, 0), Color3.fromRGB(230, 170, 90)) -- toast popping up
	end
	kit:Box(v(0.06, 0.12, 0.08), v(0.52, 0.5, 0), N.Ink) -- lever
	kit:Cyl(0.04, 0.1, v(0.36, 0.2, -0.29), N.White) -- dial
	face(kit, 0.42, -0.29, 0.16, 0.09)
end

M.Fridge = function(kit, rng)
	local color = Palette.Pick({ Color3.fromRGB(235, 245, 255), P.Mint, P.Pink }, rng)
	kit:RoundedBox(v(0.5, 1, 0.46), v(0, 0.5, 0), color, 0.05, { Reflectance = 0.08 })
	kit:Box(v(0.48, 0.01, 0.005), v(0, 0.66, -0.231), Palette.Darken(color, 0.15))
	kit:CylY(0.18, 0.03, v(-0.18, 0.82, -0.24), STEEL, { Material = METAL })
	kit:CylY(0.3, 0.03, v(-0.18, 0.4, -0.24), STEEL, { Material = METAL })
	for i, c in { C.Red, C.Yellow, C.Sky } do
		kit:Box(v(0.05, 0.05, 0.01), v(0.04 + i * 0.05, 0.78 - i * 0.05, -0.235), c)
	end
	face(kit, 0.5, -0.235, 0.09, 0.05)
end

M.DiamondCookieJar = function(kit, _rng)
	local crystal = Color3.fromRGB(190, 240, 255)
	kit:CylY(0.7, 0.8, v(0, 0.35, 0), crystal, { Material = GLASS, Transparency = 0.3, Reflectance = 0.35 })
	for i = 0, 5 do -- facets
		local a = i * math.pi / 3
		kit:Box(v(0.32, 0.6, 0.03), CFrame.new(math.cos(a) * 0.39, 0.35, math.sin(a) * 0.39) * CFrame.Angles(0, -a + math.pi / 2, 0), Color3.fromRGB(230, 250, 255), { Material = GLASS, Transparency = 0.2, Reflectance = 0.4 })
	end
	for i = 0, 4 do -- cookies inside
		kit:CylY(0.08, 0.3, CFrame.new((i % 2) * 0.12 - 0.06, 0.12 + i * 0.11, 0) * CFrame.Angles(0.3 * (i % 2), 0, 0.2), Color3.fromRGB(205, 150, 90))
	end
	kit:CylY(0.12, 0.86, v(0, 0.76, 0), crystal, { Material = GLASS, Reflectance = 0.4 }) -- lid
	kit:Ball(0.22, v(0, 0.9, 0), Color3.fromRGB(140, 220, 255), { Material = NEON })
end

return M
