-- City things (unit space: largest side ~1, bottom at y = 0, front faces -Z)

local Palette = require(script.Parent.Parent.Palette)

local C, P, N = Palette.Candy, Palette.Pastel, Palette.Neutral
local NEON, GLASS, METAL = Enum.Material.Neon, Enum.Material.Glass, Enum.Material.Metal

local function v(x, y, z)
	return Vector3.new(x, y, z)
end

local function eyes(kit, y: number, z: number, dx: number, r: number)
	for _, s in { -1, 1 } do
		kit:Ellipsoid(v(r, r * 1.3, r * 0.6), v(s * dx, y, z), N.Ink)
		kit:Ball(r * 0.4, v(s * dx - r * 0.18, y + r * 0.25, z - r * 0.28), N.White, { Material = NEON })
	end
end

-- a little skyscraper (used by Skyscraper + GoldenSkyscraper)
local function skyscraper(kit, color: Color3, windows: Color3, opts)
	kit:Box(v(0.36, 0.7, 0.36), v(0, 0.35, 0), color, opts)
	kit:Box(v(0.28, 0.2, 0.28), v(0, 0.8, 0), color, opts)
	kit:Box(v(0.18, 0.08, 0.18), v(0, 0.94, 0), color, opts)
	kit:CylY(0.1, 0.02, v(0, 1.03, 0), N.White)
	for y = 0.08, 0.84, 0.08 do
		local w = if y > 0.7 then 0.29 else 0.37
		kit:Box(v(w, 0.035, w), v(0, y, 0), windows, { Material = NEON, Transparency = 0.3 })
	end
end

local M = {}

M.Pigeon = function(kit, _rng)
	local grey = Color3.fromRGB(170, 175, 200)
	kit:Ellipsoid(v(0.5, 0.5, 0.8), v(0, 0.36, 0.05), grey)
	kit:Ellipsoid(v(0.4, 0.34, 0.36), v(0, 0.48, -0.18), Color3.fromRGB(150, 200, 190)) -- shiny neck
	kit:Ball(0.36, v(0, 0.74, -0.24), grey)
	kit:Ellipsoid(v(0.12, 0.06, 0.16), v(0, 0.72, -0.46), C.Orange)
	eyes(kit, 0.8, -0.4, 0.09, 0.07)
	kit:Ellipsoid(v(0.06, 0.24, 0.5), CFrame.new(-0.26, 0.4, 0.08) * CFrame.Angles(0, 0, 0.2), Color3.fromRGB(140, 145, 175))
	kit:Ellipsoid(v(0.06, 0.24, 0.5), CFrame.new(0.26, 0.4, 0.08) * CFrame.Angles(0, 0, -0.2), Color3.fromRGB(140, 145, 175))
	kit:Ellipsoid(v(0.3, 0.06, 0.3), CFrame.new(0, 0.38, 0.5) * CFrame.Angles(-0.3, 0, 0), Color3.fromRGB(140, 145, 175))
	kit:CylY(0.12, 0.04, v(-0.08, 0.06, 0), C.Pink)
	kit:CylY(0.12, 0.04, v(0.08, 0.06, 0), C.Pink)
end

M.PhoneBooth = function(kit, rng)
	local color = Palette.Pick({ C.Red, C.Sky }, rng)
	kit:Box(v(0.44, 0.9, 0.44), v(0, 0.45, 0), color, { Reflectance = 0.1 })
	for _, s in { { 0, -0.221 }, { -0.221, 0 }, { 0.221, 0 } } do
		for r = 0, 2 do
			kit:Box(v(if s[1] == 0 then 0.3 else 0.01, 0.16, if s[1] == 0 then 0.01 else 0.3), v(s[1], 0.3 + r * 0.2, s[2]), P.Sky, { Material = GLASS })
		end
	end
	kit:Box(v(0.48, 0.1, 0.48), v(0, 0.95, 0), Palette.Darken(color, 0.15))
	kit:Box(v(0.3, 0.06, 0.01), v(0, 0.86, -0.225), N.White, { Material = NEON })
end

M.HotDogCart = function(kit, _rng)
	kit:RoundedBox(v(0.8, 0.36, 0.44), v(0, 0.34, 0), C.Yellow, 0.08)
	kit:Box(v(0.82, 0.04, 0.46), v(0, 0.52, 0), N.White)
	kit:Cyl(0.06, 0.3, v(-0.4, 0.15, 0.12), N.Ink)
	kit:Cyl(0.06, 0.3, v(0.4, 0.15, 0.12), N.Ink)
	kit:CylY(0.5, 0.03, v(0, 0.77, 0), N.White)
	kit:Ellipsoid(v(0.9, 0.16, 0.6), v(0, 1.0, 0), C.Red) -- umbrella
	kit:Ellipsoid(v(0.5, 0.12, 0.22), v(0.18, 0.6, -0.04), Color3.fromRGB(230, 170, 100)) -- giant hot dog
	kit:Cyl(0.48, 0.1, v(0.18, 0.64, -0.04), Color3.fromRGB(210, 90, 70))
	kit:Box(v(0.3, 0.015, 0.03), v(0.18, 0.69, -0.04), C.Yellow) -- mustard
end

M.Taxi = function(kit, _rng)
	local yellow = Color3.fromRGB(255, 205, 40)
	kit:RoundedBox(v(0.48, 0.26, 1), v(0, 0.24, 0), yellow, 0.1, { Reflectance = 0.12 })
	kit:Ellipsoid(v(0.42, 0.26, 0.5), v(0, 0.44, 0.02), P.Sky, { Reflectance = 0.3 })
	kit:Ellipsoid(v(0.44, 0.1, 0.4), v(0, 0.55, 0.03), yellow, { Reflectance = 0.12 })
	kit:Box(v(0.2, 0.08, 0.1), v(0, 0.62, 0.03), N.White) -- TAXI sign
	for i = 0, 4 do -- checker stripe
		kit:Box(v(0.49, 0.04, 0.08), v(0, 0.28, -0.3 + i * 0.15), N.Ink)
	end
	for _, z in { -0.32, 0.32 } do
		for _, x in { -0.25, 0.25 } do
			kit:Cyl(0.08, 0.2, v(x, 0.1, z), N.Ink)
			kit:Cyl(0.085, 0.09, v(x, 0.1, z), N.White)
		end
	end
	kit:Ball(0.08, v(-0.15, 0.26, -0.5), C.Yellow, { Material = NEON })
	kit:Ball(0.08, v(0.15, 0.26, -0.5), C.Yellow, { Material = NEON })
end

M.Billboard = function(kit, rng)
	local color = Palette.Pick({ C.Pink, C.Lime, C.Orange, C.Purple }, rng)
	kit:Box(v(0.04, 0.5, 0.04), v(-0.3, 0.25, 0), N.Ink, { Material = METAL })
	kit:Box(v(0.04, 0.5, 0.04), v(0.3, 0.25, 0), N.Ink, { Material = METAL })
	local board = kit:Box(v(1, 0.5, 0.06), v(0, 0.72, 0), color)
	kit:Box(v(1.04, 0.54, 0.04), v(0, 0.72, 0.03), N.White)
	kit.Label(board, Enum.NormalId.Front, Palette.Pick({ "🍕", "🧃", "🎮", "🍩" } :: any, rng) :: any, N.White, nil)
	for i = 0, 4 do
		kit:Ball(0.05, v(-0.4 + i * 0.2, 1.0, -0.04), C.Yellow, { Material = NEON })
	end
end

M.WaterTower = function(kit, _rng)
	for _, l in { { -0.22, -0.22 }, { 0.22, -0.22 }, { -0.22, 0.22 }, { 0.22, 0.22 } } do
		kit:CylY(0.5, 0.05, v(l[1], 0.25, l[2]), Color3.fromRGB(150, 110, 80))
	end
	kit:CylY(0.4, 0.66, v(0, 0.7, 0), Color3.fromRGB(190, 140, 100))
	kit:CylY(0.02, 0.68, v(0, 0.6, 0), N.Ink)
	kit:CylY(0.02, 0.68, v(0, 0.8, 0), N.Ink)
	kit:Ellipsoid(v(0.72, 0.24, 0.72), v(0, 0.92, 0), Color3.fromRGB(150, 110, 80))
	kit:Ball(0.08, v(0, 1.04, 0), C.Red)
	eyes(kit, 0.72, -0.33, 0.1, 0.08)
end

M.Skyscraper = function(kit, rng)
	local color = Palette.Pick({ Color3.fromRGB(140, 170, 230), Color3.fromRGB(230, 170, 200), Color3.fromRGB(170, 220, 210) }, rng)
	skyscraper(kit, color, Color3.fromRGB(255, 240, 180), { Reflectance = 0.05 })
end

M.GoldenSkyscraper = function(kit, _rng)
	skyscraper(kit, Color3.fromRGB(255, 205, 60), Color3.fromRGB(255, 255, 220), { Reflectance = 0.4 })
	kit:Ball(0.08, v(0, 1.08, 0), N.White, { Material = NEON })
end

return M
