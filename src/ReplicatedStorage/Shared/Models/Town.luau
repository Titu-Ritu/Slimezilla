-- Town things (unit space: largest side ~1, bottom at y = 0, front faces -Z)

local Palette = require(script.Parent.Parent.Palette)

local C, P, N = Palette.Candy, Palette.Pastel, Palette.Neutral
local NEON, METAL, GLASS, WOOD = Enum.Material.Neon, Enum.Material.Metal, Enum.Material.Glass, Enum.Material.Wood

local function v(x, y, z)
	return Vector3.new(x, y, z)
end

local function eyes(kit, y: number, z: number, dx: number, r: number)
	for _, s in { -1, 1 } do
		kit:Ellipsoid(v(r, r * 1.3, r * 0.6), v(s * dx, y, z), N.Ink)
		kit:Ball(r * 0.4, v(s * dx - r * 0.18, y + r * 0.25, z - r * 0.28), N.White, { Material = NEON })
	end
end

-- a cartoon vehicle body: rounded block with wheels (used by Car, SchoolBus, ice cream truck)
local function vehicle(kit, len: number, height: number, width: number, color: Color3)
	kit:RoundedBox(v(width, height * 0.55, len), v(0, height * 0.42, 0), color, width * 0.18, { Reflectance = 0.12 })
	for _, z in { -len * 0.32, len * 0.32 } do
		for _, x in { -width * 0.5, width * 0.5 } do
			kit:Cyl(width * 0.16, height * 0.36, v(x, height * 0.18, z), N.Ink)
			kit:Cyl(width * 0.17, height * 0.16, v(x, height * 0.18, z), N.White)
		end
	end
	kit:Ball(height * 0.14, v(-width * 0.3, height * 0.45, -len * 0.5), C.Yellow, { Material = NEON })
	kit:Ball(height * 0.14, v(width * 0.3, height * 0.45, -len * 0.5), C.Yellow, { Material = NEON })
end

local M = {}

M.FireHydrant = function(kit, _rng)
	kit:CylY(0.1, 0.62, v(0, 0.05, 0), C.Red)
	kit:CylY(0.62, 0.46, v(0, 0.4, 0), C.Red, { Reflectance = 0.12 })
	kit:CylY(0.08, 0.56, v(0, 0.74, 0), Palette.Darken(C.Red, 0.15))
	kit:Ellipsoid(v(0.44, 0.3, 0.44), v(0, 0.82, 0), C.Red)
	kit:CylY(0.1, 0.12, v(0, 0.98, 0), C.Yellow)
	for _, s in { -1, 1 } do
		kit:Cyl(0.16, 0.18, v(s * 0.28, 0.5, 0), C.Yellow)
	end
	kit:CylZ(0.12, 0.22, v(0, 0.5, -0.26), C.Yellow)
	eyes(kit, 0.68, -0.22, 0.09, 0.07)
end

M.TrafficCone = function(kit, _rng)
	kit:Box(v(0.7, 0.06, 0.7), v(0, 0.03, 0), C.Orange)
	for i = 0, 5 do
		local d = 0.5 - i * 0.075
		kit:CylY(0.16, d, v(0, 0.12 + i * 0.15, 0), if i == 2 or i == 4 then N.White else C.Orange, { Reflectance = 0.08 })
	end
	kit:Ball(0.1, v(0, 0.98, 0), C.Orange)
end

M.Mailbox = function(kit, rng)
	local color = Palette.Pick({ C.Blue, C.Red, C.Mint }, rng)
	kit:CylY(0.5, 0.1, v(0, 0.25, 0), N.WoodDark, { Material = WOOD })
	kit:Box(v(0.4, 0.3, 0.7), v(0, 0.62, 0), color, { Reflectance = 0.1 })
	kit:CylZ(0.7, 0.4, v(0, 0.77, 0), color, { Reflectance = 0.1 })
	kit:Box(v(0.04, 0.24, 0.06), v(0.22, 0.86, 0.15), C.Red) -- flag
	kit:Box(v(0.04, 0.08, 0.14), v(0.22, 0.95, 0.08), C.Red)
	kit:Box(v(0.24, 0.16, 0.02), CFrame.new(0, 0.6, -0.36) * CFrame.Angles(0.3, 0, 0), N.White) -- a letter peeking out
	eyes(kit, 0.75, -0.36, 0.08, 0.06)
end

M.ParkBench = function(kit, rng)
	local wood = Palette.Pick({ Color3.fromRGB(200, 140, 90), C.Mint, C.Red }, rng)
	for i = 0, 2 do
		kit:Box(v(1, 0.05, 0.1), v(0, 0.36, -0.12 + i * 0.12), wood, { Material = WOOD })
	end
	for i = 0, 1 do
		kit:Box(v(1, 0.1, 0.04), CFrame.new(0, 0.5 + i * 0.13, 0.18) * CFrame.Angles(-0.2, 0, 0), wood, { Material = WOOD })
	end
	for _, x in { -0.42, 0.42 } do
		kit:Box(v(0.06, 0.36, 0.06), v(x, 0.18, -0.14), N.Ink, { Material = METAL })
		kit:Box(v(0.06, 0.66, 0.06), v(x, 0.33, 0.16), N.Ink, { Material = METAL })
		kit:Box(v(0.06, 0.04, 0.34), v(x, 0.44, 0.02), N.Ink, { Material = METAL })
	end
end

M.StreetLamp = function(kit, _rng)
	kit:CylY(0.08, 0.2, v(0, 0.04, 0), N.Ink)
	kit:CylY(0.86, 0.06, v(0, 0.48, 0), N.Ink, { Material = METAL })
	kit:Cyl(0.24, 0.05, v(0.1, 0.9, 0), N.Ink)
	kit:CylY(0.08, 0.18, v(0.22, 0.88, 0), N.Ink)
	kit:Ellipsoid(v(0.14, 0.12, 0.14), v(0.22, 0.8, 0), Color3.fromRGB(255, 240, 180), { Material = NEON })
	kit:Ball(0.08, v(0, 0.96, 0), C.Yellow)
end

M.Car = function(kit, rng)
	local color = Palette.Pick({ C.Red, C.Sky, C.Yellow, C.Mint, C.Purple }, rng)
	vehicle(kit, 1, 0.55, 0.5, color)
	kit:Ellipsoid(v(0.42, 0.28, 0.5), v(0, 0.48, 0.04), P.Sky, { Reflectance = 0.3 })
	kit:Ellipsoid(v(0.44, 0.12, 0.38), v(0, 0.6, 0.06), color, { Reflectance = 0.12 })
	kit:Ellipsoid(v(0.2, 0.04, 0.02), v(0, 0.24, -0.51), Palette.Darken(color, 0.3))
end

M.SchoolBus = function(kit, _rng)
	local yellow = Color3.fromRGB(255, 200, 40)
	vehicle(kit, 1, 0.5, 0.32, yellow)
	kit:Box(v(0.3, 0.16, 0.96), v(0, 0.42, 0.02), yellow, { Reflectance = 0.1 })
	for i = 0, 5 do -- windows
		for _, x in { -0.161, 0.161 } do
			kit:Box(v(0.01, 0.1, 0.11), v(x, 0.44, -0.3 + i * 0.13), P.Sky)
		end
	end
	kit:Box(v(0.326, 0.03, 0.98), v(0, 0.3, 0), N.Ink)
	kit:Box(v(0.24, 0.12, 0.01), v(0, 0.44, -0.495), P.Sky)
	kit:Box(v(0.06, 0.06, 0.02), v(-0.17, 0.32, -0.3), C.Red) -- stop sign
end

M.GoldenIceCreamTruck = function(kit, _rng)
	local gold = Color3.fromRGB(255, 205, 60)
	vehicle(kit, 1, 0.6, 0.46, gold)
	kit:Box(v(0.44, 0.24, 0.6), v(0, 0.48, 0.15), gold, { Reflectance = 0.35 })
	kit:Box(v(0.01, 0.14, 0.34), v(-0.226, 0.48, 0.15), P.Pink) -- serving window
	kit:Box(v(0.4, 0.14, 0.3), v(0, 0.5, -0.28), P.Sky, { Reflectance = 0.3 })
	-- a giant ice cream cone on the roof
	kit:CylY(0.14, 0.12, v(0, 0.66, 0.15), Color3.fromRGB(230, 170, 100))
	kit:CylY(0.1, 0.07, v(0, 0.58, 0.15), Color3.fromRGB(230, 170, 100))
	kit:Ball(0.2, v(0, 0.8, 0.15), P.Pink)
	kit:Ball(0.15, v(0, 0.93, 0.15), P.Mint)
	kit:Ball(0.06, v(0, 1.02, 0.15), C.Red)
	kit:Ball(0.07, v(0.12, 0.62, -0.1), N.White, { Material = NEON })
end

return M
