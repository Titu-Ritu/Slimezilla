-- Space things (unit space: largest side ~1, bottom at y = 0, front faces -Z)

local Palette = require(script.Parent.Parent.Palette)

local C, P, N = Palette.Candy, Palette.Pastel, Palette.Neutral
local NEON, METAL, ROCK = Enum.Material.Neon, Enum.Material.Metal, Enum.Material.Slate

local function v(x, y, z)
	return Vector3.new(x, y, z)
end

local function eyes(kit, y: number, z: number, dx: number, r: number)
	for _, s in { -1, 1 } do
		kit:Ellipsoid(v(r, r * 1.3, r * 0.6), v(s * dx, y, z), N.Ink)
		kit:Ball(r * 0.4, v(s * dx - r * 0.18, y + r * 0.25, z - r * 0.28), N.White, { Material = NEON })
	end
end

local function lumpy(kit, rng, color: Color3, size: number)
	kit:Ellipsoid(v(size, size * 0.8, size * 0.9), v(0, size * 0.4, 0), color, { Material = ROCK })
	for _ = 1, 4 do
		local a = rng:NextNumber(0, math.pi * 2)
		kit:Ball(size * rng:NextNumber(0.3, 0.45), v(math.cos(a) * size * 0.32, size * rng:NextNumber(0.3, 0.6), math.sin(a) * size * 0.3), Palette.Darken(color, 0.08), { Material = ROCK })
	end
	for _ = 1, 3 do -- craters
		local a = rng:NextNumber(0, math.pi * 2)
		kit:Ellipsoid(v(size * 0.18, size * 0.18, size * 0.05), CFrame.new(math.cos(a) * size * 0.46, size * 0.45, math.sin(a) * size * 0.42) * CFrame.Angles(0, -a + math.pi / 2, 0), Palette.Darken(color, 0.25))
	end
end

local M = {}

M.SpaceRock = function(kit, rng)
	lumpy(kit, rng, Palette.Pick({ Color3.fromRGB(175, 165, 205), Color3.fromRGB(190, 180, 210) }, rng), 0.9)
	eyes(kit, 0.42, -0.4, 0.12, 0.09)
end

M.Asteroid = function(kit, rng)
	lumpy(kit, rng, Color3.fromRGB(150, 135, 160), 1)
	for i = 0, 2 do -- glowing crystal bits
		kit:Box(v(0.08, 0.26, 0.08), CFrame.new(-0.2 + i * 0.18, 0.86, 0.1) * CFrame.Angles(0, i, (i - 1) * 0.4), Palette.Pick({ C.Sky, C.Pink, C.Mint }, rng), { Material = NEON })
	end
end

M.Satellite = function(kit, _rng)
	kit:Box(v(0.3, 0.3, 0.3), v(0, 0.45, 0), C.Yellow, { Reflectance = 0.25 })
	for _, s in { -1, 1 } do
		kit:Box(v(0.34, 0.02, 0.22), v(s * 0.34, 0.45, 0), Color3.fromRGB(70, 110, 220), { Reflectance = 0.35 })
		for i = 0, 2 do
			kit:Box(v(0.005, 0.025, 0.22), v(s * (0.2 + i * 0.1), 0.45, 0), N.White)
		end
	end
	kit:Ellipsoid(v(0.3, 0.1, 0.3), CFrame.new(0, 0.7, -0.05) * CFrame.Angles(0.5, 0, 0), N.White) -- dish
	kit:CylY(0.14, 0.02, v(0, 0.78, -0.1), N.Ink)
	kit:Ball(0.05, v(0, 0.86, -0.12), C.Red, { Material = NEON })
	kit:CylY(0.3, 0.04, v(0, 0.15, 0), Color3.fromRGB(190, 195, 215), { Material = METAL }) -- stand
	kit:CylY(0.04, 0.3, v(0, 0.02, 0), Color3.fromRGB(190, 195, 215), { Material = METAL })
end

M.Rocket = function(kit, rng)
	local stripe = Palette.Pick({ C.Red, C.Sky, C.Purple }, rng)
	kit:CylY(0.56, 0.3, v(0, 0.42, 0), N.White, { Reflectance = 0.1 })
	kit:CylY(0.08, 0.31, v(0, 0.5, 0), stripe)
	kit:CylY(0.12, 0.22, v(0, 0.76, 0), stripe)
	kit:CylY(0.08, 0.13, v(0, 0.86, 0), stripe)
	kit:Ball(0.08, v(0, 0.93, 0), stripe)
	kit:CylZ(0.02, 0.12, v(0, 0.58, -0.155), C.Sky, { Material = NEON }) -- window
	for i = 0, 2 do -- fins
		local a = i * math.pi * 2 / 3
		kit:Box(v(0.03, 0.22, 0.16), CFrame.new(math.cos(a) * 0.17, 0.2, math.sin(a) * 0.17) * CFrame.Angles(0, -a, 0), stripe)
	end
	kit:CylY(0.1, 0.18, v(0, 0.1, 0), Color3.fromRGB(120, 120, 140), { Material = METAL })
	kit:Ball(0.14, v(0, 0.02, 0), C.Orange, { Material = NEON, Transparency = 0.2 }) -- engine glow
end

M.Moon = function(kit, rng)
	lumpy(kit, rng, Color3.fromRGB(235, 230, 245), 1)
	eyes(kit, 0.48, -0.44, 0.13, 0.1)
	kit:Ellipsoid(v(0.12, 0.05, 0.04), v(0, 0.34, -0.45), Color3.fromRGB(170, 50, 80))
	kit:Ellipsoid(v(0.1, 0.06, 0.03), v(-0.24, 0.38, -0.42), Color3.fromRGB(255, 160, 190))
	kit:Ellipsoid(v(0.1, 0.06, 0.03), v(0.24, 0.38, -0.42), Color3.fromRGB(255, 160, 190))
end

M.RingedPlanet = function(kit, rng)
	local color = Palette.Pick({ Color3.fromRGB(255, 180, 120), Color3.fromRGB(180, 160, 255), Color3.fromRGB(150, 220, 200) }, rng)
	kit:Ball(0.66, v(0, 0.5, 0), color)
	kit:CylY(0.04, 0.68, v(0, 0.58, 0), Palette.Darken(color, 0.12)) -- stripes
	kit:CylY(0.04, 0.66, v(0, 0.4, 0), Palette.Lighten(color, 0.2))
	kit:CylY(0.02, 1, CFrame.new(0, 0.5, 0) * CFrame.Angles(0.35, 0, 0.2), Color3.fromRGB(255, 235, 170), { Reflectance = 0.2 }) -- ring
	kit:CylY(0.025, 0.78, CFrame.new(0, 0.5, 0) * CFrame.Angles(0.35, 0, 0.2), color)
	eyes(kit, 0.56, -0.3, 0.1, 0.07)
end

M.TheSun = function(kit, _rng)
	local sun = Color3.fromRGB(255, 210, 70)
	kit:Ball(0.7, v(0, 0.5, 0), sun, { Material = NEON })
	for i = 0, 11 do -- rays
		local a = i * math.pi / 6
		kit:Ellipsoid(v(0.1, 0.24, 0.06), CFrame.new(math.cos(a) * 0.4, 0.5 + math.sin(a) * 0.4, 0) * CFrame.Angles(0, 0, a - math.pi / 2), Color3.fromRGB(255, 160, 50), { Material = NEON })
	end
	eyes(kit, 0.56, -0.32, 0.11, 0.08)
	kit:Ellipsoid(v(0.16, 0.06, 0.04), v(0, 0.4, -0.33), Color3.fromRGB(200, 90, 40)) -- smile
	kit:Ellipsoid(v(0.1, 0.05, 0.03), v(-0.2, 0.44, -0.3), Color3.fromRGB(255, 130, 120))
	kit:Ellipsoid(v(0.1, 0.05, 0.03), v(0.2, 0.44, -0.3), Color3.fromRGB(255, 130, 120))
	kit:Ball(0.95, v(0, 0.5, 0), Color3.fromRGB(255, 230, 120), { Material = NEON, Transparency = 0.8 }) -- glow
end

return M
