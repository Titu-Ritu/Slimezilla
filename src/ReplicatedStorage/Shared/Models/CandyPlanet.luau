-- Candy Planet things (unit space: largest side ~1, bottom at y = 0, front faces -Z)

local Palette = require(script.Parent.Parent.Palette)

local C, P, N = Palette.Candy, Palette.Pastel, Palette.Neutral
local NEON = Enum.Material.Neon

local CHOCOLATE = Color3.fromRGB(120, 70, 45)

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

M.Gumdrop = function(kit, rng)
	local color = Palette.Pick({ C.Red, C.Lime, C.Orange, C.Purple, C.Yellow }, rng)
	kit:CylY(0.3, 0.9, v(0, 0.15, 0), color, { Reflectance = 0.15 })
	kit:Ellipsoid(v(0.9, 1.1, 0.9), v(0, 0.3, 0), color, { Reflectance = 0.15 })
	for _ = 1, 8 do -- sugar crystals
		local a = rng:NextNumber(0, math.pi * 2)
		local y = rng:NextNumber(0.2, 0.75)
		local r = 0.45 * math.sqrt(math.max(0, 1 - ((y - 0.3) / 0.55) ^ 2))
		kit:Box(v(0.05, 0.05, 0.05), v(math.cos(a) * r, y, math.sin(a) * r), N.White)
	end
	eyes(kit, 0.42, -0.42, 0.12, 0.08)
end

M.Lollipop = function(kit, rng)
	local color = Palette.Pick({ C.Pink, C.Sky, C.Orange, C.Purple }, rng)
	kit:CylY(0.5, 0.05, v(0, 0.25, 0), N.White)
	kit:CylZ(0.08, 0.5, v(0, 0.74, 0), color)
	kit:CylZ(0.085, 0.34, v(0, 0.74, 0), N.White)
	kit:CylZ(0.09, 0.18, v(0, 0.74, 0), color)
	kit:Box(v(0.14, 0.06, 0.06), CFrame.new(0, 0.48, 0) * CFrame.Angles(0, 0, 0.6), C.Yellow) -- ribbon
	eyes(kit, 0.78, -0.05, 0.08, 0.05)
end

M.CandyCane = function(kit, _rng)
	for i = 0, 7 do -- straight part
		kit:CylY(0.11, 0.12, v(0, 0.06 + i * 0.1, 0), if i % 2 == 0 then C.Red else N.White)
	end
	for i = 0, 5 do -- the hook
		local a = i * math.pi / 5
		kit:Ball(0.13, v(0.14 - math.cos(a) * 0.14, 0.82 + math.sin(a) * 0.14, 0), if i % 2 == 0 then C.Red else N.White)
	end
	kit:Box(v(0.18, 0.08, 0.08), CFrame.new(0.02, 0.5, 0) * CFrame.Angles(0, 0, 0.5), C.Lime) -- bow
end

M.GumdropHouse = function(kit, rng)
	local color = Palette.Pick({ C.Lime, C.Orange, C.Purple, C.Pink }, rng)
	kit:Ellipsoid(v(1, 0.9, 1), v(0, 0.35, 0), color, { Reflectance = 0.12 })
	kit:CylY(0.08, 1, v(0, 0.04, 0), Palette.Darken(color, 0.15))
	kit:Ellipsoid(v(0.26, 0.36, 0.04), v(0, 0.18, -0.48), CHOCOLATE) -- door
	kit:Ball(0.04, v(0.07, 0.18, -0.5), C.Yellow)
	for _, x in { -0.25, 0.25 } do
		kit:CylZ(0.03, 0.14, v(x, 0.42, -0.42), N.White) -- round windows
	end
	kit:CylY(0.16, 0.08, v(0.22, 0.82, 0.1), C.Red) -- chimney
	kit:Ball(0.1, v(0.22, 0.95, 0.1), N.White)
end

M.LollipopTree = function(kit, rng)
	local color = Palette.Pick({ C.Pink, C.Sky, C.Purple, C.Orange }, rng)
	kit:CylY(0.6, 0.06, v(0, 0.3, 0), N.White)
	for i = 0, 2 do
		kit:Box(v(0.065, 0.04, 0.065), CFrame.new(0, 0.12 + i * 0.18, 0) * CFrame.Angles(0, i, 0.5), C.Red)
	end
	kit:Cyl(0.1, 0.62, v(0, 0.72, 0), color)
	kit:Cyl(0.11, 0.4, v(0, 0.72, 0), N.White)
	kit:Cyl(0.12, 0.18, v(0, 0.72, 0), color)
	eyes(kit, 0.76, -0.07, 0.07, 0.05)
end

M.CandyCastle = function(kit, _rng)
	local wall = Color3.fromRGB(255, 220, 240)
	kit:Box(v(0.8, 0.4, 0.4), v(0, 0.2, 0), wall)
	for _, x in { -0.38, 0.38 } do
		kit:CylY(0.7, 0.2, v(x, 0.35, 0), P.Lilac)
		kit:CylY(0.12, 0.24, v(x, 0.72, 0), C.Purple)
		kit:CylY(0.1, 0.16, v(x, 0.82, 0), C.Pink)
		kit:CylY(0.08, 0.08, v(x, 0.9, 0), C.Pink)
		kit:Ball(0.06, v(x, 0.97, 0), C.Yellow, { Material = NEON })
	end
	kit:Ellipsoid(v(0.2, 0.26, 0.04), v(0, 0.13, -0.2), CHOCOLATE) -- gate
	for i = 0, 4 do
		kit:Ellipsoid(v(0.07, 0.08, 0.04), v(-0.24 + i * 0.12, 0.34, -0.205), Palette.CandyList[i + 1])
	end
end

M.ChocolateVolcano = function(kit, _rng)
	for i = 0, 4 do
		kit:CylY(0.16, 0.95 - i * 0.18, v(0, 0.08 + i * 0.16, 0), Palette.Lighten(CHOCOLATE, i * 0.05))
	end
	kit:CylY(0.06, 0.2, v(0, 0.8, 0), Color3.fromRGB(255, 240, 220)) -- melted marshmallow top
	for i = 0, 5 do -- chocolate drips
		local a = i * math.pi / 3
		kit:Ellipsoid(v(0.08, 0.3, 0.04), CFrame.new(math.cos(a) * 0.26, 0.6, math.sin(a) * 0.26) * CFrame.Angles(0, -a + math.pi / 2, 0) * CFrame.Angles(0.3, 0, 0), Palette.Darken(CHOCOLATE, 0.2))
	end
	for i = 0, 3 do -- sprinkles erupting
		kit:Box(v(0.04, 0.12, 0.04), CFrame.new(math.cos(i * 1.6) * 0.08, 0.92 + i * 0.03, math.sin(i * 1.6) * 0.08) * CFrame.Angles(0.3, i, 0.4), Palette.CandyList[i * 2 + 1], { Material = NEON })
	end
end

return M
