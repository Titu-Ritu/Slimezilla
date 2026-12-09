--[[
	PlaceholderModels — good-looking stand-ins built from rounded parts.

	Each builder draws its object in "unit space": the largest dimension is ~1,
	the bottom sits at y = 0, and the front faces -Z. ObjectFactory scales the
	kit so the result matches the object's configured size.

	To replace one with a real mesh, drop a model into
	ReplicatedStorage.Assets.Objects.<World>.<ObjectId> — no code changes needed.

	The Bedroom's toys are below; every other world's toys live in
	Shared/Models/<World> and are merged in at the bottom.
]]

local Palette = require(script.Parent.Palette)

local C = Palette.Candy
local P = Palette.Pastel
local N = Palette.Neutral
local FABRIC = Enum.Material.Fabric
local GLASS = Enum.Material.Glass
local NEON = Enum.Material.Neon
local WOOD = Enum.Material.Wood

local BLUSH = Color3.fromRGB(255, 150, 175)
local SHINY = { Reflectance = 0.08 }

local function v(x, y, z)
	return Vector3.new(x, y, z)
end

-- two dark eyes with a white sparkle (dx = half the gap, r = eye size)
local function eyes(kit, y: number, z: number, dx: number, r: number)
	for _, s in { -1, 1 } do
		kit:Ellipsoid(v(r, r * 1.3, r * 0.6), v(s * dx, y, z), N.Ink)
		kit:Ball(r * 0.38, v(s * dx - r * 0.18, y + r * 0.25, z - r * 0.28), N.White, { Material = NEON })
	end
end

local Builders = {}

Builders.Marble = function(kit, rng)
	local a = Palette.Pick(Palette.CandyList, rng)
	local b = Palette.Pick(Palette.CandyList, rng)
	kit:Ball(1, v(0, 0.5, 0), Palette.Lighten(a, 0.6), { Material = GLASS, Transparency = 0.35, Reflectance = 0.25 })
	-- two twisting ribbons of color inside the glass
	kit:Ellipsoid(v(0.82, 0.2, 0.34), CFrame.new(0, 0.5, 0) * CFrame.Angles(0.5, 0.6, 0.2), a)
	kit:Ellipsoid(v(0.8, 0.16, 0.28), CFrame.new(0, 0.5, 0) * CFrame.Angles(-0.4, -0.9, 0.7), b)
	kit:Ball(0.28, v(0, 0.5, 0), Palette.Lighten(a, 0.3), { Material = NEON, Transparency = 0.4 })
	kit:Ellipsoid(v(0.24, 0.12, 0.12), CFrame.new(-0.2, 0.78, -0.22) * CFrame.Angles(0, 0, 0.6), N.White, { Material = NEON, Transparency = 0.15 })
end

Builders.Crayon = function(kit, rng)
	local color = Palette.Pick(Palette.CandyList, rng)
	local paper = Palette.Lighten(color, 0.45)
	local dark = Palette.Darken(color, 0.35)
	local y = 0.1
	kit:Cyl(0.6, 0.2, v(-0.14, y, 0), color) -- wax
	kit:Cyl(0.46, 0.21, v(-0.14, y, 0), paper) -- paper wrapper
	for _, x in { -0.34, -0.3, 0.02, 0.06 } do
		kit:Cyl(0.022, 0.215, v(x, y, 0), dark) -- wrapper zig-zag bands
	end
	kit:Ellipsoid(v(0.2, 0.05, 0.11), v(-0.14, 0.205, 0), N.White) -- label
	kit:Ellipsoid(v(0.1, 0.03, 0.05), v(-0.14, 0.225, 0), color)
	-- pointy tip
	kit:Cyl(0.08, 0.17, v(0.2, y, 0), color)
	kit:Cyl(0.07, 0.12, v(0.27, y, 0), color)
	kit:Cyl(0.06, 0.07, v(0.33, y, 0), color)
	kit:Ball(0.07, v(0.36, y, 0), Palette.Lighten(color, 0.15))
	kit:Cyl(0.02, 0.17, v(-0.45, y, 0), dark) -- flat end
end

Builders.LegoBrick = function(kit, rng)
	local color = Palette.Pick(Palette.CandyList, rng)
	local light = Palette.Lighten(color, 0.3)
	kit:Box(v(0.96, 0.05, 0.62), v(0, 0.025, 0), Palette.Darken(color, 0.25)) -- bottom lip
	kit:Box(v(1, 0.36, 0.66), v(0, 0.22, 0), color, SHINY)
	kit:Box(v(1.005, 0.02, 0.665), v(0, 0.39, 0), light) -- shiny top edge
	for _, x in { -0.33, 0, 0.33 } do
		for _, z in { -0.165, 0.165 } do
			kit:CylY(0.1, 0.22, v(x, 0.45, z), color, SHINY)
			kit:CylY(0.012, 0.15, v(x, 0.505, z), light)
		end
	end
end

Builders.Sock = function(kit, rng)
	local color = Palette.Pick({ C.Red, C.Sky, C.Purple, C.Mint, C.Pink, C.Orange }, rng)
	local accent = Palette.Pick({ N.White, P.Lemon, P.Pink }, rng)
	local o = { Material = FABRIC }
	kit:Ellipsoid(v(0.36, 0.16, 0.78), v(-0.18, 0.08, -0.12), color, o) -- leg
	kit:Ellipsoid(v(0.68, 0.16, 0.36), v(0.04, 0.08, 0.28), color, o) -- foot
	kit:Ellipsoid(v(0.24, 0.165, 0.32), v(0.3, 0.082, 0.28), accent, o) -- toe
	kit:Ellipsoid(v(0.26, 0.165, 0.28), v(-0.2, 0.082, 0.3), accent, o) -- heel
	kit:Ellipsoid(v(0.36, 0.17, 0.06), v(-0.18, 0.083, -0.3), accent, o) -- stripes
	kit:Ellipsoid(v(0.36, 0.17, 0.06), v(-0.18, 0.083, -0.16), accent, o)
	-- ribbed cuff
	kit:Ellipsoid(v(0.4, 0.19, 0.14), v(-0.18, 0.09, -0.47), accent, o)
	for _, z in { -0.51, -0.47, -0.43 } do
		kit:Ellipsoid(v(0.41, 0.195, 0.015), v(-0.18, 0.09, z), Palette.Darken(accent, 0.12), o)
	end
	-- a little heart on the foot
	kit:Ball(0.07, v(0.0, 0.16, 0.26), accent)
	kit:Ball(0.07, v(0.05, 0.16, 0.26), accent)
	kit:Box(v(0.06, 0.01, 0.06), CFrame.new(0.025, 0.165, 0.29) * CFrame.Angles(0, math.rad(45), 0), accent)
end

Builders.RubberDuck = function(kit, rng)
	local yellow = Palette.Pick({ C.Yellow, C.Yellow, C.Yellow, Color3.fromRGB(255, 190, 220) }, rng)
	local wing = Palette.Darken(yellow, 0.1)
	kit:Ellipsoid(v(0.66, 0.5, 0.86), v(0, 0.26, 0.06), yellow, SHINY) -- body
	kit:Ellipsoid(v(0.56, 0.46, 0.5), v(0, 0.3, -0.16), yellow, SHINY) -- chest
	kit:Ball(0.46, v(0, 0.68, -0.2), yellow, SHINY) -- head
	kit:Ellipsoid(v(0.05, 0.14, 0.05), CFrame.new(0, 0.94, -0.19) * CFrame.Angles(0, 0, 0.3), yellow) -- tuft
	kit:Ellipsoid(v(0.05, 0.1, 0.05), CFrame.new(0.04, 0.93, -0.16) * CFrame.Angles(0, 0, -0.4), yellow)
	kit:Ellipsoid(v(0.24, 0.08, 0.22), v(0, 0.65, -0.47), C.Orange) -- beak
	kit:Ellipsoid(v(0.18, 0.05, 0.16), v(0, 0.6, -0.44), Palette.Darken(C.Orange, 0.15))
	eyes(kit, 0.75, -0.41, 0.11, 0.08)
	kit:Ellipsoid(v(0.08, 0.05, 0.03), v(-0.17, 0.66, -0.38), BLUSH)
	kit:Ellipsoid(v(0.08, 0.05, 0.03), v(0.17, 0.66, -0.38), BLUSH)
	kit:Ellipsoid(v(0.07, 0.24, 0.42), CFrame.new(-0.32, 0.3, 0.08) * CFrame.Angles(0, 0, 0.2), wing) -- wings
	kit:Ellipsoid(v(0.07, 0.24, 0.42), CFrame.new(0.32, 0.3, 0.08) * CFrame.Angles(0, 0, -0.2), wing)
	kit:Ellipsoid(v(0.2, 0.24, 0.14), CFrame.new(0, 0.44, 0.48) * CFrame.Angles(-0.7, 0, 0), yellow) -- tail
end

Builders.ToyCar = function(kit, rng)
	local color = Palette.Pick({ C.Red, C.Blue, C.Orange, C.Mint, C.Purple, C.Pink }, rng)
	local dark = Palette.Darken(color, 0.3)
	local shiny = { Reflectance = 0.15 }
	local glass = { Reflectance = 0.3 }
	-- body with rounded nose and tail
	kit:Box(v(0.56, 0.2, 0.78), v(0, 0.22, 0), color, shiny)
	kit:Cyl(0.56, 0.2, v(0, 0.22, -0.39), color, shiny)
	kit:Cyl(0.56, 0.2, v(0, 0.22, 0.39), color, shiny)
	kit:Box(v(0.12, 0.01, 0.98), v(0, 0.325, 0), N.White) -- racing stripe
	-- cabin: glass all round with a colored roof
	kit:Ellipsoid(v(0.46, 0.32, 0.52), v(0, 0.38, 0.06), P.Sky, glass)
	kit:Ellipsoid(v(0.48, 0.16, 0.42), v(0, 0.5, 0.08), color, shiny)
	-- wheels
	for _, x in { -0.27, 0.27 } do
		for _, z in { -0.3, 0.3 } do
			kit:Cyl(0.1, 0.26, v(x, 0.13, z), N.Ink)
			kit:Cyl(0.11, 0.14, v(x, 0.13, z), N.White)
			kit:Cyl(0.115, 0.05, v(x, 0.13, z), color)
		end
	end
	-- number on the doors
	for _, x in { -0.285, 0.285 } do
		kit:Cyl(0.01, 0.15, v(x, 0.23, 0.1), N.White)
		kit:Cyl(0.012, 0.07, v(x, 0.23, 0.1), dark)
	end
	-- friendly face: headlights + bumper smile
	kit:Ball(0.1, v(-0.16, 0.25, -0.48), C.Yellow, { Material = NEON })
	kit:Ball(0.1, v(0.16, 0.25, -0.48), C.Yellow, { Material = NEON })
	kit:Cyl(0.48, 0.06, v(0, 0.12, -0.5), Color3.fromRGB(210, 210, 225), shiny)
	kit:Ellipsoid(v(0.18, 0.04, 0.03), v(0, 0.19, -0.5), dark)
	-- tail lights + spoiler
	kit:Ball(0.07, v(-0.18, 0.25, 0.49), C.Red, { Material = NEON })
	kit:Ball(0.07, v(0.18, 0.25, 0.49), C.Red, { Material = NEON })
	kit:Box(v(0.03, 0.1, 0.03), v(-0.18, 0.37, 0.44), dark)
	kit:Box(v(0.03, 0.1, 0.03), v(0.18, 0.37, 0.44), dark)
	kit:Box(v(0.52, 0.03, 0.12), v(0, 0.43, 0.45), dark)
end

Builders.ABCBlock = function(kit, rng)
	local letters = { "A", "B", "C", "D", "E", "F", "1", "2", "3", "★", "♥" }
	local wood = Color3.fromRGB(246, 222, 178)
	local o = { Material = WOOD }
	-- three crossed boxes = a softly bevelled wooden cube
	kit:Box(v(1, 0.9, 0.9), v(0, 0.5, 0), wood, o)
	kit:Box(v(0.9, 1, 0.9), v(0, 0.5, 0), wood, o)
	kit:Box(v(0.9, 0.9, 1), v(0, 0.5, 0), wood, o)
	-- a colored panel with a big letter on every face
	local faces = {
		{ Enum.NormalId.Front, v(0.72, 0.72, 0.02), v(0, 0.5, -0.5) },
		{ Enum.NormalId.Back, v(0.72, 0.72, 0.02), v(0, 0.5, 0.5) },
		{ Enum.NormalId.Left, v(0.02, 0.72, 0.72), v(-0.5, 0.5, 0) },
		{ Enum.NormalId.Right, v(0.02, 0.72, 0.72), v(0.5, 0.5, 0) },
		{ Enum.NormalId.Top, v(0.72, 0.02, 0.72), v(0, 1, 0) },
	}
	for _, f in faces do
		local color = Palette.Pick(Palette.CandyList, rng)
		local panel = kit:Box(f[2], f[3], color)
		kit.Label(panel, f[1], letters[rng:NextInteger(1, #letters)], N.White, Palette.Darken(color, 0.45))
	end
end

Builders.Book = function(kit, rng)
	local color = Palette.Pick({ C.Red, C.Blue, C.Purple, C.Mint, C.Orange, C.Pink }, rng)
	local dark = Palette.Darken(color, 0.25)
	local emblems = { "★", "♥", "☀", "♪", "✿" }
	kit:Box(v(0.76, 0.05, 1), v(0.02, 0.025, 0), color) -- back cover
	kit:Box(v(0.7, 0.15, 0.94), v(0.05, 0.125, 0), N.Cream) -- pages
	kit:Box(v(0.705, 0.006, 0.945), v(0.05, 0.1, 0), Color3.fromRGB(225, 215, 195)) -- page lines
	kit:Box(v(0.705, 0.006, 0.945), v(0.05, 0.15, 0), Color3.fromRGB(225, 215, 195))
	kit:Box(v(0.76, 0.05, 1), v(0.02, 0.225, 0), color) -- front cover
	kit:CylZ(1, 0.25, v(-0.34, 0.125, 0), color) -- rounded spine
	kit:CylZ(0.04, 0.26, v(-0.34, 0.125, -0.38), dark)
	kit:CylZ(0.04, 0.26, v(-0.34, 0.125, 0.38), dark)
	local panel = kit:Box(v(0.5, 0.012, 0.7), v(0.07, 0.256, 0), Palette.Lighten(color, 0.3))
	kit.Label(panel, Enum.NormalId.Top, emblems[rng:NextInteger(1, #emblems)], C.Yellow, dark)
	kit:Box(v(0.07, 0.012, 0.24), v(0.2, 0.15, 0.58), C.Red) -- bookmark ribbon
end

Builders.BeachBall = function(kit, rng)
	local sets = {
		{ C.Red, C.Sky, C.Yellow },
		{ C.Pink, C.Mint, C.Orange },
		{ C.Purple, C.Lime, C.Sky },
	}
	local bands = sets[rng:NextInteger(1, #sets)]
	kit:Ball(1, v(0, 0.5, 0), N.White, SHINY)
	-- three slightly bigger flattened spheres through the poles poke out as six
	-- colored panels with white panels between them
	for i, color in bands do
		local cf = CFrame.new(0, 0.5, 0) * CFrame.Angles(0, (i - 1) * math.pi / 3, 0)
		kit:Ellipsoid(v(0.75, 1.03, 1.03), cf, color, SHINY)
	end
	kit:CylY(0.03, 0.26, v(0, 1.005, 0), N.White) -- top cap
	kit:CylY(0.05, 0.07, v(0.06, 1.02, 0), Palette.Darken(bands[1], 0.2)) -- valve
	kit:Ellipsoid(v(0.24, 0.12, 0.08), CFrame.new(-0.24, 0.76, -0.36) * CFrame.Angles(0.4, 0.5, 0.6), N.White, { Material = NEON, Transparency = 0.3 })
end

Builders.TeddyBear = function(kit, rng)
	local furs = { Color3.fromRGB(196, 138, 90), Color3.fromRGB(226, 172, 112), Color3.fromRGB(232, 160, 190), Color3.fromRGB(170, 150, 230) }
	local fur = Palette.Pick(furs, rng)
	local light = Palette.Lighten(fur, 0.5)
	local bow = Palette.Pick({ C.Red, C.Sky, C.Pink, C.Mint }, rng)
	local o = { Material = FABRIC }
	kit:Ellipsoid(v(0.52, 0.56, 0.46), v(0, 0.31, 0.02), fur, o) -- body
	kit:Ellipsoid(v(0.34, 0.36, 0.1), v(0, 0.29, -0.18), light, o) -- belly
	kit:Ball(0.06, v(-0.025, 0.36, -0.235), C.Red) -- heart patch
	kit:Ball(0.06, v(0.025, 0.36, -0.235), C.Red)
	kit:Box(v(0.05, 0.05, 0.02), CFrame.new(0, 0.335, -0.235) * CFrame.Angles(0, 0, math.rad(45)), C.Red)
	kit:Ball(0.48, v(0, 0.76, 0), fur, o) -- head
	for _, s in { -1, 1 } do
		kit:Ball(0.18, v(s * 0.19, 0.96, 0.03), fur, o) -- ears
		kit:Ellipsoid(v(0.1, 0.1, 0.04), v(s * 0.19, 0.96, -0.05), BLUSH, o)
		kit:Ellipsoid(v(0.08, 0.04, 0.03), v(s * 0.16, 0.72, -0.19), BLUSH) -- cheeks
		kit:Ellipsoid(v(0.15, 0.32, 0.15), CFrame.new(s * 0.28, 0.36, -0.05) * CFrame.Angles(0, 0, s * 0.5), fur, o) -- arms
		kit:Ellipsoid(v(0.19, 0.18, 0.32), v(s * 0.15, 0.09, -0.14), fur, o) -- legs
		kit:Ellipsoid(v(0.12, 0.12, 0.03), v(s * 0.15, 0.1, -0.3), light, o) -- paw pads
		kit:Ellipsoid(v(0.14, 0.1, 0.05), CFrame.new(s * 0.08, 0.55, -0.21) * CFrame.Angles(0, 0, s * -0.3), bow) -- bow loops
	end
	kit:Ball(0.06, v(0, 0.55, -0.23), Palette.Darken(bow, 0.15)) -- bow knot
	kit:Ellipsoid(v(0.22, 0.16, 0.14), v(0, 0.71, -0.2), light, o) -- muzzle
	kit:Ellipsoid(v(0.08, 0.06, 0.05), v(0, 0.75, -0.27), N.Ink) -- nose
	kit:Ellipsoid(v(0.05, 0.02, 0.02), v(0, 0.68, -0.275), N.Ink) -- mouth
	eyes(kit, 0.82, -0.2, 0.1, 0.07)
end

Builders.Pillow = function(kit, rng)
	local color = Palette.Pick({ P.Pink, P.Sky, P.Lilac, P.Mint, P.Lemon }, rng)
	local o = { Material = FABRIC }
	kit:Ellipsoid(v(1, 0.34, 0.7), v(0, 0.17, 0), color, o)
	for _, x in { -0.34, 0.34 } do
		for _, z in { -0.2, 0.2 } do
			kit:Ellipsoid(v(0.3, 0.2, 0.28), v(x, 0.12, z), color, o) -- puffy corners
		end
	end
	kit:Ellipsoid(v(0.9, 0.22, 0.6), v(0, 0.2, 0), Palette.Lighten(color, 0.3), o)
	-- a sleepy happy face on top
	kit:Ellipsoid(v(0.1, 0.03, 0.04), v(-0.13, 0.33, -0.06), N.Ink)
	kit:Ellipsoid(v(0.1, 0.03, 0.04), v(0.13, 0.33, -0.06), N.Ink)
	kit:Ellipsoid(v(0.08, 0.03, 0.05), v(0, 0.33, 0.04), Color3.fromRGB(200, 70, 110))
	kit:Ellipsoid(v(0.1, 0.02, 0.06), v(-0.22, 0.32, 0.0), BLUSH)
	kit:Ellipsoid(v(0.1, 0.02, 0.06), v(0.22, 0.32, 0.0), BLUSH)
end

-- every other world's toys
local models = script.Parent:FindFirstChild("Models")
if models then
	for _, module in models:GetChildren() do
		if module:IsA("ModuleScript") then
			for id, builder in require(module) do
				Builders[id] = builder
			end
		end
	end
end

return Builders
