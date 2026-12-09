-- Toy Store toys (unit space: largest side ~1, bottom at y = 0, front faces -Z)

local Palette = require(script.Parent.Parent.Palette)

local C, P, N = Palette.Candy, Palette.Pastel, Palette.Neutral
local NEON, FABRIC, METAL, WOOD = Enum.Material.Neon, Enum.Material.Fabric, Enum.Material.Metal, Enum.Material.Wood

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

M.ActionFigure = function(kit, rng)
	local suit = Palette.Pick({ C.Red, C.Blue, C.Purple, C.Mint }, rng)
	local cape = Palette.Pick({ C.Yellow, C.Red, C.Orange }, rng)
	local skin = Color3.fromRGB(255, 210, 180)
	kit:Box(v(0.1, 0.32, 0.12), v(-0.08, 0.16, 0), suit) -- legs
	kit:Box(v(0.1, 0.32, 0.12), v(0.08, 0.16, 0), suit)
	kit:Box(v(0.3, 0.32, 0.16), v(0, 0.48, 0), suit) -- torso
	kit:Ellipsoid(v(0.14, 0.12, 0.02), v(0, 0.52, -0.085), C.Yellow) -- chest emblem
	kit:Box(v(0.32, 0.05, 0.17), v(0, 0.33, 0), C.Yellow) -- belt
	kit:Box(v(0.08, 0.3, 0.1), CFrame.new(-0.2, 0.62, 0) * CFrame.Angles(0, 0, -2.6), suit) -- arm up (flying pose!)
	kit:Box(v(0.08, 0.28, 0.1), v(0.2, 0.44, 0), suit)
	kit:Ball(0.24, v(0, 0.76, 0), skin)
	kit:Ellipsoid(v(0.26, 0.1, 0.25), v(0, 0.86, 0.01), Color3.fromRGB(90, 60, 40)) -- hair
	kit:Box(v(0.22, 0.05, 0.02), v(0, 0.78, -0.115), N.Ink) -- mask
	kit:Ellipsoid(v(0.34, 0.5, 0.04), CFrame.new(0, 0.42, 0.12) * CFrame.Angles(0.15, 0, 0), cape)
	kit:Box(v(0.26, 0.05, 0.2), v(0, 0.025, 0), Color3.fromRGB(200, 200, 215)) -- stand
end

M.Yoyo = function(kit, rng)
	local a = Palette.Pick(Palette.CandyList, rng)
	local b = Palette.Pick(Palette.CandyList, rng)
	kit:Cyl(0.26, 0.9, v(-0.15, 0.45, 0), a, { Reflectance = 0.15 })
	kit:Cyl(0.26, 0.9, v(0.15, 0.45, 0), b, { Reflectance = 0.15 })
	kit:Cyl(0.06, 0.3, v(0, 0.45, 0), N.White)
	kit:Cyl(0.01, 0.4, v(-0.285, 0.45, 0), N.White)
	kit:Cyl(0.01, 0.4, v(0.285, 0.45, 0), N.White)
	kit:Ball(0.14, v(-0.29, 0.45, 0), C.Yellow, { Material = NEON })
	kit:CylY(0.4, 0.02, v(0, 0.82, 0), N.White) -- string
	kit:Ball(0.08, v(0, 1.02, 0), C.Red)
end

M.RobotToy = function(kit, rng)
	local color = Palette.Pick({ C.Sky, C.Red, C.Mint, C.Orange }, rng)
	local dark = Color3.fromRGB(70, 75, 100)
	kit:Box(v(0.12, 0.24, 0.14), v(-0.1, 0.12, 0), dark)
	kit:Box(v(0.12, 0.24, 0.14), v(0.1, 0.12, 0), dark)
	kit:Box(v(0.42, 0.34, 0.3), v(0, 0.42, 0), color, { Reflectance = 0.12 })
	kit:Box(v(0.2, 0.14, 0.02), v(0, 0.44, -0.155), C.Yellow, { Material = NEON }) -- chest light panel
	kit:Ball(0.04, v(-0.06, 0.44, -0.165), C.Red, { Material = NEON })
	kit:Box(v(0.08, 0.26, 0.08), CFrame.new(-0.27, 0.42, 0) * CFrame.Angles(0, 0, 0.3), dark)
	kit:Box(v(0.08, 0.26, 0.08), CFrame.new(0.27, 0.42, 0) * CFrame.Angles(0, 0, -0.3), dark)
	kit:Box(v(0.36, 0.26, 0.28), v(0, 0.74, 0), color, { Reflectance = 0.12 }) -- head
	kit:Box(v(0.28, 0.1, 0.02), v(0, 0.76, -0.145), dark)
	kit:Ellipsoid(v(0.06, 0.06, 0.02), v(-0.07, 0.76, -0.16), C.Sky, { Material = NEON })
	kit:Ellipsoid(v(0.06, 0.06, 0.02), v(0.07, 0.76, -0.16), C.Sky, { Material = NEON })
	kit:CylY(0.14, 0.03, v(0, 0.94, 0), dark)
	kit:Ball(0.07, v(0, 1.0, 0), C.Red, { Material = NEON })
end

M.Kite = function(kit, rng)
	local a = Palette.Pick({ C.Red, C.Purple, C.Sky }, rng)
	local b = Palette.Pick({ C.Yellow, C.Mint, C.Pink }, rng)
	-- a diamond kite resting on the floor, tilted up
	local base = CFrame.new(0, 0.42, 0) * CFrame.Angles(-1.1, 0, 0)
	kit:Box(v(0.5, 0.5, 0.02), base * CFrame.new(-0.18, 0.18, 0) * CFrame.Angles(0, 0, math.pi / 4) * CFrame.new(0, 0, 0), a)
	kit:Box(v(0.5, 0.5, 0.02), base * CFrame.new(0.18, 0.18, 0) * CFrame.Angles(0, 0, math.pi / 4), b)
	kit:Box(v(0.5, 0.5, 0.02), base * CFrame.new(-0.18, -0.18, 0) * CFrame.Angles(0, 0, math.pi / 4), b)
	kit:Box(v(0.5, 0.5, 0.02), base * CFrame.new(0.18, -0.18, 0) * CFrame.Angles(0, 0, math.pi / 4), a)
	kit:Box(v(0.03, 1, 0.03), base, Color3.fromRGB(150, 100, 60), { Material = WOOD })
	kit:Box(v(0.7, 0.03, 0.03), base * CFrame.new(0, 0.15, -0.01), Color3.fromRGB(150, 100, 60), { Material = WOOD })
	for i = 1, 4 do -- tail bows
		kit:Ellipsoid(v(0.12, 0.05, 0.06), v(0, 0.03, 0.2 + i * 0.13), Palette.CandyList[i * 2])
	end
end

M.ToyTrain = function(kit, rng)
	local color = Palette.Pick({ C.Red, C.Blue, C.Mint }, rng)
	kit:Box(v(0.34, 0.12, 1), v(0, 0.14, 0), N.Ink) -- chassis
	kit:Cyl(0.34, 0.34, CFrame.new(0, 0.36, -0.18) * CFrame.Angles(0, math.pi / 2, 0), color, { Reflectance = 0.15 }) -- boiler
	kit:Box(v(0.36, 0.42, 0.34), v(0, 0.41, 0.25), color, { Reflectance = 0.15 }) -- cab
	kit:Box(v(0.4, 0.06, 0.4), v(0, 0.65, 0.25), C.Yellow)
	kit:Box(v(0.26, 0.16, 0.02), v(0, 0.48, 0.075), P.Sky)
	kit:CylY(0.22, 0.12, v(0, 0.62, -0.3), N.Ink) -- chimney
	kit:CylY(0.06, 0.18, v(0, 0.74, -0.3), N.Ink)
	kit:Ball(0.1, v(0, 0.86, -0.32), N.White) -- puff
	kit:Ball(0.07, v(0.04, 0.95, -0.36), N.White)
	kit:CylZ(0.02, 0.16, v(0, 0.36, -0.36), C.Yellow, { Material = NEON }) -- headlight
	for _, z in { -0.3, -0.05, 0.3 } do
		for _, x in { -0.19, 0.19 } do
			kit:Cyl(0.05, 0.2, v(x, 0.1, z), C.Red)
			kit:Cyl(0.055, 0.08, v(x, 0.1, z), C.Yellow)
		end
	end
	kit:Box(v(0.3, 0.06, 0.04), v(0, 0.1, -0.5), C.Red) -- cow catcher
end

M.Bike = function(kit, rng)
	local color = Palette.Pick({ C.Pink, C.Sky, C.Red, C.Mint }, rng)
	for _, z in { -0.32, 0.32 } do
		kit:Cyl(0.06, 0.4, v(0, 0.2, z), N.Ink) -- tyres
		kit:Cyl(0.065, 0.3, v(0, 0.2, z), N.White)
		kit:Cyl(0.07, 0.08, v(0, 0.2, z), color)
	end
	kit:Box(v(0.04, 0.04, 0.5), CFrame.new(0, 0.34, 0) * CFrame.Angles(0.25, 0, 0), color) -- frame
	kit:Box(v(0.04, 0.3, 0.04), CFrame.new(0, 0.32, 0.12) * CFrame.Angles(-0.25, 0, 0), color)
	kit:Box(v(0.04, 0.3, 0.04), CFrame.new(0, 0.34, -0.26) * CFrame.Angles(0.3, 0, 0), color)
	kit:Ellipsoid(v(0.1, 0.05, 0.18), v(0, 0.48, 0.14), N.Ink) -- seat
	kit:Box(v(0.36, 0.035, 0.035), v(0, 0.5, -0.3), color) -- handlebars
	kit:Ball(0.06, v(-0.18, 0.5, -0.3), C.Yellow)
	kit:Ball(0.06, v(0.18, 0.5, -0.3), C.Yellow)
	kit:Box(v(0.16, 0.12, 0.12), v(0, 0.42, -0.38), Color3.fromRGB(240, 200, 140), { Material = WOOD }) -- basket
	kit:Ball(0.08, v(0, 0.52, -0.38), C.Red) -- a flower in the basket
end

M.StuffedGiraffe = function(kit, _rng)
	local body = Color3.fromRGB(255, 214, 110)
	local spot = Color3.fromRGB(200, 130, 60)
	local o = { Material = FABRIC }
	for _, l in { { -0.1, -0.1 }, { 0.1, -0.1 }, { -0.1, 0.1 }, { 0.1, 0.1 } } do
		kit:CylY(0.28, 0.08, v(l[1], 0.14, l[2]), body, o)
	end
	kit:Ellipsoid(v(0.3, 0.24, 0.42), v(0, 0.38, 0), body, o)
	kit:CylY(0.42, 0.1, CFrame.new(0, 0.62, -0.14) * CFrame.Angles(-0.35, 0, 0), body, o)
	kit:Ellipsoid(v(0.16, 0.14, 0.24), v(0, 0.86, -0.24), body, o)
	kit:Ellipsoid(v(0.1, 0.08, 0.08), v(0, 0.83, -0.36), Color3.fromRGB(255, 230, 170), o)
	eyes(kit, 0.9, -0.33, 0.045, 0.04)
	for _, s in { -1, 1 } do
		kit:CylY(0.08, 0.02, v(s * 0.035, 0.97, -0.2), spot)
		kit:Ball(0.035, v(s * 0.035, 1.01, -0.2), spot)
	end
	for i = 0, 5 do
		local a = i * 1.1
		kit:Ellipsoid(v(0.07, 0.06, 0.01), CFrame.new(math.cos(a) * 0.15, 0.4 + math.sin(a * 2) * 0.05, math.sin(a) * 0.2) * CFrame.Angles(0, -a + math.pi / 2, 0), spot)
	end
end

M.RainbowRockingHorse = function(kit, _rng)
	local rainbow = { C.Red, C.Orange, C.Yellow, C.Lime, C.Sky, C.Purple }
	-- curved rainbow rockers: each rocker is an arc of colored segments
	for _, s in { -1, 1 } do
		for i, c in rainbow do
			local t = -0.55 + (i - 0.5) * (1.1 / #rainbow)
			local y = 0.86 - 0.82 * math.cos(t)
			local z = 0.82 * math.sin(t)
			kit:Box(v(0.05, 0.05, 0.16), CFrame.new(s * 0.14, y, z) * CFrame.Angles(t, 0, 0), c, { Reflectance = 0.2 })
		end
	end
	for _, l in { { -0.12, -0.25 }, { 0.12, -0.25 }, { -0.12, 0.25 }, { 0.12, 0.25 } } do
		kit:CylY(0.44, 0.06, v(l[1], 0.32, l[2]), N.White, { Reflectance = 0.3 })
	end
	kit:Ellipsoid(v(0.32, 0.26, 0.62), v(0, 0.58, 0), N.White, { Reflectance = 0.25 }) -- body
	kit:CylY(0.3, 0.14, CFrame.new(0, 0.78, -0.28) * CFrame.Angles(-0.5, 0, 0), N.White, { Reflectance = 0.25 })
	kit:Ellipsoid(v(0.16, 0.18, 0.3), v(0, 0.92, -0.4), N.White, { Reflectance = 0.25 })
	eyes(kit, 0.96, -0.5, 0.05, 0.045)
	for i, c in rainbow do -- rainbow mane + tail
		kit:Ellipsoid(v(0.04, 0.12, 0.1), v(0, 0.98 - i * 0.04, -0.28 + i * 0.035), c)
		kit:Ellipsoid(v(0.05, 0.16, 0.04), CFrame.new((i - 3.5) * 0.02, 0.56, 0.34 + i * 0.01) * CFrame.Angles(0.6, 0, 0), c)
	end
	kit:Ellipsoid(v(0.34, 0.06, 0.22), v(0, 0.71, 0.02), C.Pink) -- saddle
	kit:Ball(0.08, v(0, 1.04, -0.42), C.Yellow, { Material = NEON }) -- sparkle
end

return M
