-- Backyard toys (unit space: largest side ~1, bottom at y = 0, front faces -Z)

local Palette = require(script.Parent.Parent.Palette)

local C, P, N = Palette.Candy, Palette.Pastel, Palette.Neutral
local NEON, WOOD, FABRIC, METAL = Enum.Material.Neon, Enum.Material.Wood, Enum.Material.Fabric, Enum.Material.Metal

local function v(x, y, z)
	return Vector3.new(x, y, z)
end

local function eyes(kit, y: number, z: number, dx: number, r: number)
	for _, s in { -1, 1 } do
		kit:Ellipsoid(v(r, r * 1.3, r * 0.6), v(s * dx, y, z), N.Ink)
		kit:Ball(r * 0.4, v(s * dx - r * 0.18, y + r * 0.25, z - r * 0.28), N.White, { Material = NEON })
	end
end

local M = {}

M.Acorn = function(kit, _rng)
	local nut = Color3.fromRGB(200, 140, 80)
	kit:Ellipsoid(v(0.62, 0.72, 0.62), v(0, 0.36, 0), nut, { Reflectance = 0.08 })
	kit:Ball(0.14, v(0, 0.02, 0), Palette.Darken(nut, 0.2))
	kit:Ellipsoid(v(0.7, 0.36, 0.7), v(0, 0.7, 0), Color3.fromRGB(150, 100, 60), { Material = FABRIC }) -- cap
	kit:CylY(0.18, 0.08, v(0, 0.92, 0), Color3.fromRGB(110, 70, 40))
	eyes(kit, 0.4, -0.29, 0.1, 0.08)
	kit:Ellipsoid(v(0.1, 0.04, 0.03), v(0, 0.28, -0.3), Color3.fromRGB(170, 50, 80))
end

M.Flower = function(kit, rng)
	local petal = Palette.Pick({ C.Pink, C.Red, C.Purple, C.Orange, C.Sky }, rng)
	kit:CylY(0.6, 0.08, v(0, 0.3, 0), Color3.fromRGB(90, 180, 80))
	kit:Ellipsoid(v(0.3, 0.06, 0.14), CFrame.new(0.14, 0.32, 0) * CFrame.Angles(0, 0, 0.5), Color3.fromRGB(110, 200, 90)) -- leaves
	kit:Ellipsoid(v(0.3, 0.06, 0.14), CFrame.new(-0.14, 0.22, 0) * CFrame.Angles(0, 0, -0.5), Color3.fromRGB(110, 200, 90))
	for i = 0, 5 do
		local a = i * math.pi / 3
		kit:Ellipsoid(v(0.3, 0.3, 0.08), CFrame.new(math.cos(a) * 0.22, 0.75 + math.sin(a) * 0.22, 0) , petal)
	end
	kit:Ball(0.26, v(0, 0.75, -0.04), C.Yellow)
	eyes(kit, 0.78, -0.16, 0.05, 0.05)
end

M.Frisbee = function(kit, rng)
	local color = Palette.Pick({ C.Red, C.Mint, C.Purple, C.Orange, C.Sky }, rng)
	kit:CylY(0.12, 1, v(0, 0.06, 0), color, { Reflectance = 0.12 })
	kit:CylY(0.13, 0.82, v(0, 0.075, 0), Palette.Lighten(color, 0.2))
	kit:CylY(0.135, 0.4, v(0, 0.08, 0), N.White)
	kit:CylY(0.14, 0.2, v(0, 0.085, 0), color)
end

M.GardenGnome = function(kit, rng)
	local hat = Palette.Pick({ C.Red, C.Blue, C.Purple }, rng)
	kit:Ellipsoid(v(0.5, 0.5, 0.44), v(0, 0.26, 0), Palette.Pick({ C.Sky, C.Mint, C.Yellow }, rng)) -- body
	kit:Ellipsoid(v(0.54, 0.08, 0.48), v(0, 0.3, 0), N.Ink) -- belt
	kit:Box(v(0.1, 0.07, 0.02), v(0, 0.3, -0.24), C.Yellow)
	kit:Ball(0.36, v(0, 0.6, 0), Color3.fromRGB(255, 210, 180)) -- face
	kit:Ellipsoid(v(0.4, 0.34, 0.24), v(0, 0.5, -0.12), N.White) -- beard
	kit:Ball(0.12, v(0, 0.62, -0.18), Color3.fromRGB(255, 160, 150)) -- nose
	eyes(kit, 0.7, -0.15, 0.08, 0.06)
	kit:CylY(0.08, 0.42, v(0, 0.76, 0), hat)
	kit:CylY(0.12, 0.3, v(0, 0.86, 0), hat)
	kit:CylY(0.08, 0.18, v(0, 0.96, 0), hat)
	kit:Ball(0.08, v(0, 1.02, 0), hat)
	kit:Ellipsoid(v(0.14, 0.12, 0.18), v(-0.12, 0.04, -0.12), N.Ink) -- boots
	kit:Ellipsoid(v(0.14, 0.12, 0.18), v(0.12, 0.04, -0.12), N.Ink)
end

M.WateringCan = function(kit, rng)
	local color = Palette.Pick({ C.Mint, C.Sky, C.Pink, C.Yellow }, rng)
	kit:CylY(0.6, 0.56, v(0, 0.3, 0), color, { Reflectance = 0.12 })
	kit:CylY(0.04, 0.6, v(0, 0.6, 0), Palette.Darken(color, 0.15))
	kit:Cyl(0.6, 0.1, CFrame.new(0, 0.42, -0.42) * CFrame.Angles(0, math.pi / 2, 0) * CFrame.Angles(0, 0, -0.7), color) -- spout
	kit:CylZ(0.06, 0.18, v(0, 0.66, -0.6), Palette.Darken(color, 0.2)) -- rose
	kit:Cyl(0.5, 0.07, CFrame.new(0, 0.82, 0.05) * CFrame.Angles(0, math.pi / 2, 0), color) -- handle bar
	kit:CylY(0.24, 0.07, v(0, 0.7, -0.18), color)
	kit:CylY(0.24, 0.07, v(0, 0.7, 0.26), color)
	kit:Ball(0.16, v(0.28, 0.32, -0.08), C.Pink) -- a flower sticker
	kit:Ball(0.07, v(0.29, 0.32, -0.08), C.Yellow)
end

M.Lawnmower = function(kit, rng)
	local color = Palette.Pick({ C.Red, C.Lime, C.Orange }, rng)
	kit:RoundedBox(v(0.6, 0.24, 0.6), v(0, 0.22, 0.1), color, 0.12, { Reflectance = 0.1 })
	kit:CylY(0.12, 0.3, v(0, 0.4, 0.1), N.Ink) -- engine
	kit:CylY(0.06, 0.22, v(0, 0.48, 0.1), Palette.Darken(N.White, 0.2))
	for _, w in { { -0.3, -0.12 }, { 0.3, -0.12 }, { -0.3, 0.34 }, { 0.3, 0.34 } } do
		kit:Cyl(0.08, 0.22, v(w[1], 0.11, w[2]), N.Ink)
		kit:Cyl(0.09, 0.1, v(w[1], 0.11, w[2]), N.White)
	end
	kit:Cyl(0.9, 0.05, CFrame.new(0, 0.62, 0.66) * CFrame.Angles(0, math.pi / 2, 0) * CFrame.Angles(0, 0, -0.6), Color3.fromRGB(180, 185, 200)) -- handle
	kit:Cyl(0.5, 0.06, v(0, 0.98, 1.0), N.Ink)
	kit:Ball(0.12, v(-0.18, 0.26, -0.21), C.Yellow, { Material = NEON }) -- headlights
	kit:Ball(0.12, v(0.18, 0.26, -0.21), C.Yellow, { Material = NEON })
end

M.Doghouse = function(kit, rng)
	local wall = Palette.Pick({ Color3.fromRGB(255, 200, 120), P.Sky, P.Mint }, rng)
	kit:Box(v(0.8, 0.6, 0.8), v(0, 0.3, 0), wall, { Material = WOOD })
	kit:Box(v(0.92, 0.06, 0.6), CFrame.new(0, 0.76, -0.18) * CFrame.Angles(math.rad(35), 0, 0), C.Red, { Material = WOOD })
	kit:Box(v(0.92, 0.06, 0.6), CFrame.new(0, 0.76, 0.18) * CFrame.Angles(math.rad(-35), 0, 0), C.Red, { Material = WOOD })
	kit:CylZ(0.02, 0.36, v(0, 0.22, -0.405), Color3.fromRGB(60, 45, 40)) -- door hole
	kit:Box(v(0.36, 0.16, 0.02), v(0, 0.22, -0.4), Color3.fromRGB(60, 45, 40))
	kit:Box(v(0.3, 0.08, 0.01), v(0, 0.5, -0.405), N.White)
	kit:Ellipsoid(v(0.22, 0.08, 0.08), v(0.3, 0.04, -0.5), N.White) -- bone
end

M.GoldenBone = function(kit, _rng)
	local gold = Color3.fromRGB(255, 205, 60)
	local shiny = { Reflectance = 0.4 }
	kit:Cyl(0.7, 0.22, v(0, 0.14, 0), gold, shiny)
	for _, x in { -0.4, 0.4 } do
		kit:Ball(0.28, v(x, 0.14, -0.1), gold, shiny)
		kit:Ball(0.28, v(x, 0.14, 0.1), gold, shiny)
	end
	kit:Ball(0.08, v(-0.1, 0.27, -0.06), N.White, { Material = NEON })
	kit:Ball(0.06, v(0.2, 0.26, 0.05), N.White, { Material = NEON })
end

return M
