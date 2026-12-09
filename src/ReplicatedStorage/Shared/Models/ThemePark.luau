-- Theme Park things (unit space: largest side ~1, bottom at y = 0, front faces -Z)

local Palette = require(script.Parent.Parent.Palette)

local C, P, N = Palette.Candy, Palette.Pastel, Palette.Neutral
local NEON, GLASS, FABRIC = Enum.Material.Neon, Enum.Material.Glass, Enum.Material.Fabric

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

M.CottonCandy = function(kit, rng)
	local fluff = Palette.Pick({ P.Pink, P.Sky, P.Lilac }, rng)
	kit:CylY(0.5, 0.08, v(0, 0.25, 0), N.White) -- paper cone stick
	kit:CylY(0.12, 0.14, v(0, 0.4, 0), N.White)
	kit:Ball(0.6, v(0, 0.72, 0), fluff, { Material = FABRIC })
	kit:Ball(0.4, v(-0.2, 0.62, 0.05), fluff, { Material = FABRIC })
	kit:Ball(0.42, v(0.2, 0.78, -0.02), Palette.Lighten(fluff, 0.2), { Material = FABRIC })
	eyes(kit, 0.74, -0.29, 0.08, 0.07)
end

M.Balloon = function(kit, rng)
	local color = Palette.Pick({ C.Red, C.Sky, C.Yellow, C.Purple, C.Pink }, rng)
	kit:CylY(0.08, 0.16, v(0, 0.04, 0), C.Yellow) -- weight
	kit:CylY(0.4, 0.02, v(0, 0.28, 0), N.White) -- string
	kit:Ellipsoid(v(0.5, 0.58, 0.5), v(0, 0.72, 0), color, { Reflectance = 0.2 })
	kit:CylY(0.06, 0.08, v(0, 0.45, 0), color)
	kit:Ellipsoid(v(0.12, 0.18, 0.06), CFrame.new(-0.12, 0.84, -0.2) * CFrame.Angles(0, 0, 0.4), N.White, { Material = NEON, Transparency = 0.3 })
	eyes(kit, 0.72, -0.24, 0.07, 0.06)
end

M.Popcorn = function(kit, _rng)
	kit:CylY(0.6, 0.5, v(0, 0.3, 0), N.White)
	for i = 0, 7 do -- red stripes
		local a = i * math.pi / 4
		kit:Box(v(0.08, 0.6, 0.02), CFrame.new(math.cos(a) * 0.25, 0.3, math.sin(a) * 0.25) * CFrame.Angles(0, -a + math.pi / 2, 0), C.Red)
	end
	local rng = Random.new(3)
	for _ = 1, 12 do
		kit:Ball(rng:NextNumber(0.12, 0.18), v(rng:NextNumber(-0.2, 0.2), rng:NextNumber(0.62, 0.8), rng:NextNumber(-0.2, 0.2)), Color3.fromRGB(255, 245, 210))
	end
	kit:Ball(0.1, v(0.05, 0.86, 0), C.Yellow)
end

M.BumperCar = function(kit, rng)
	local color = Palette.Pick({ C.Red, C.Sky, C.Lime, C.Purple }, rng)
	kit:RoundedBox(v(0.7, 0.24, 1), v(0, 0.14, 0), N.Ink, 0.3) -- rubber bumper
	kit:RoundedBox(v(0.64, 0.3, 0.9), v(0, 0.3, 0), color, 0.26, { Reflectance = 0.15 })
	kit:Ellipsoid(v(0.4, 0.3, 0.32), v(0, 0.48, 0.18), Palette.Darken(color, 0.2)) -- seat
	kit:CylY(0.04, 0.2, CFrame.new(0, 0.5, -0.18) * CFrame.Angles(-0.6, 0, 0), N.Ink) -- steering wheel
	kit:CylY(0.5, 0.03, v(0, 0.7, 0.36), N.Ink) -- antenna pole
	kit:Ball(0.06, v(0, 0.96, 0.36), C.Yellow, { Material = NEON })
	kit:Ball(0.09, v(-0.18, 0.32, -0.45), C.Yellow, { Material = NEON })
	kit:Ball(0.09, v(0.18, 0.32, -0.45), C.Yellow, { Material = NEON })
end

M.TeacupRide = function(kit, rng)
	local cup = Palette.Pick({ P.Pink, P.Sky, P.Mint, P.Lemon }, rng)
	kit:CylY(0.06, 1, v(0, 0.03, 0), C.Purple) -- spinning plate
	kit:CylY(0.08, 0.3, v(0, 0.1, 0), Palette.Darken(cup, 0.2))
	kit:Ellipsoid(v(0.74, 0.7, 0.74), v(0, 0.44, 0), cup, { Reflectance = 0.1 })
	kit:CylY(0.04, 0.64, v(0, 0.66, 0), Palette.Darken(cup, 0.15))
	kit:Ellipsoid(v(0.06, 0.3, 0.22), v(0.4, 0.44, 0), cup) -- handle
	for i = 0, 5 do -- polka dots
		local a = i * math.pi / 3
		kit:Ellipsoid(v(0.1, 0.1, 0.03), CFrame.new(math.cos(a) * 0.36, 0.42, math.sin(a) * 0.36) * CFrame.Angles(0, -a + math.pi / 2, 0), N.White)
	end
	eyes(kit, 0.46, -0.37, 0.09, 0.07)
end

M.FerrisWheel = function(kit, _rng)
	local hub = v(0, 0.55, 0)
	kit:Box(v(0.04, 0.6, 0.04), CFrame.new(-0.12, 0.28, 0) * CFrame.Angles(0, 0, -0.35), N.White) -- legs
	kit:Box(v(0.04, 0.6, 0.04), CFrame.new(0.12, 0.28, 0) * CFrame.Angles(0, 0, 0.35), N.White)
	kit:Box(v(0.4, 0.03, 0.12), v(0, 0.015, 0), N.White)
	kit:CylZ(0.1, 0.08, hub, C.Yellow)
	for i = 0, 11 do
		local a = i * math.pi / 6
		local p = hub + v(math.cos(a) * 0.42, math.sin(a) * 0.42, 0)
		kit:Box(v(0.22, 0.03, 0.03), CFrame.new(p) * CFrame.Angles(0, 0, a + math.pi / 2), Palette.CandyList[i % #Palette.CandyList + 1])
		if i % 2 == 0 then
			kit:Box(v(0.02, 0.42, 0.02), CFrame.new((hub + p) / 2) * CFrame.Angles(0, 0, a - math.pi / 2), N.White)
			kit:Ellipsoid(v(0.08, 0.08, 0.08), p - v(0, 0.06, 0), Palette.CandyList[(i // 2) % #Palette.CandyList + 1])
		end
	end
end

M.CrystalCarousel = function(kit, _rng)
	local crystal = Color3.fromRGB(200, 240, 255)
	local glass = { Material = GLASS, Transparency = 0.25, Reflectance = 0.35 }
	kit:CylY(0.08, 1, v(0, 0.04, 0), crystal, glass)
	kit:CylY(0.7, 0.08, v(0, 0.43, 0), crystal, glass)
	kit:Ellipsoid(v(1, 0.3, 1), v(0, 0.82, 0), crystal, glass)
	kit:Ball(0.14, v(0, 1.0, 0), Color3.fromRGB(150, 230, 255), { Material = NEON })
	for i = 0, 5 do
		local a = i * math.pi / 3
		local p = v(math.cos(a) * 0.36, 0, math.sin(a) * 0.36)
		kit:CylY(0.62, 0.02, p + v(0, 0.39, 0), N.White, { Reflectance = 0.4 })
		kit:Ellipsoid(v(0.08, 0.1, 0.2), CFrame.new(p + v(0, 0.32 + (i % 2) * 0.06, 0)) * CFrame.Angles(0, -a, 0), crystal, glass)
		kit:Ball(0.05, p + v(0, 0.7, 0), Palette.CandyList[i + 1], { Material = NEON })
	end
end

return M
