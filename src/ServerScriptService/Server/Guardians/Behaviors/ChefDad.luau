--[[
	ChefDad — the Kitchen Guardian. A tall, jolly chef with a puffy hat, a big
	moustache, a striped apron and checkered pants, swooping a giant spatula
	along the floor (the spatula is his "Nozzle": that's what scoops you up).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Palette = require(Shared.Palette)
local RigKit = require(script.Parent.RigKit)

local C, N = Palette.Candy, Palette.Neutral
local FABRIC = Enum.Material.Fabric

local def = RigKit.Define({
	Scale = 1.6,
	HipHeight = 8,
	RootSize = Vector3.new(7, 10, 5),
	AgentRadius = 4.5,
	AgentHeight = 28,
	Nozzle = CFrame.new(0.5, -12.4, -8.5),
	EyeHeight = 9,
})

local SKIN = Color3.fromRGB(250, 205, 170)
local HAIR = Color3.fromRGB(90, 60, 45)
local PANTS = Color3.fromRGB(70, 70, 90)
local BLUSH = Color3.fromRGB(255, 150, 160)

local function v(x, y, z)
	return Vector3.new(x, y, z)
end

local ChefDad = table.clone(def)

function ChefDad.Build(at: CFrame): Model
	local kit, root = RigKit.Begin("ChefDad", def, at)
	local S = def.Scale
	local fab = { Material = FABRIC }

	-- legs: checkered chef pants + clogs
	for _, side in { -1, 1 } do
		local x = side * 1.7
		local leg = kit:CylY(7.2, 2.7, v(x, -8.1, 0), PANTS, { Material = FABRIC, Name = if side < 0 then "LegL" else "LegR" })
		local bits = {
			kit:Ellipsoid(v(3.2, 1.8, 4.8), v(x, -11.9, -0.7), C.Red), -- clog
			kit:Ellipsoid(v(2.6, 0.6, 2), v(x, -11.2, -2.2), N.White),
		}
		for i = 0, 2 do -- checks
			table.insert(bits, kit:Box(v(0.8, 0.8, 0.3), v(x + (i % 2) * 0.9 - 0.45, -6 - i * 1.6, -1.3), N.White))
		end
		RigKit.WeldAll(leg, bits)
		RigKit.Motor(root, leg, at * CFrame.new(x * S, -4.5 * S, 0), if side < 0 then "Hip_L" else "Hip_R")
	end

	-- chef jacket + striped apron
	local body = kit:Ellipsoid(v(8.6, 11, 6.6), v(0, 0.5, 0), N.White, { Material = FABRIC, Name = "Body" })
	local bodyBits = {
		kit:Ellipsoid(v(6.6, 8.4, 0.8), v(0, -1.2, -3.05), C.Sky, fab), -- apron
		kit:Ellipsoid(v(9, 1, 6.9), v(0, -0.8, 0), C.Sky, fab), -- apron string
	}
	for i = -2, 2 do -- apron stripes
		table.insert(bodyBits, kit:Box(v(0.5, 6.4, 0.3), v(i * 1.3, -1.6, -3.42 + math.abs(i) * 0.12), N.White))
	end
	for _, y in { 3.6, 2.2, 0.8 } do -- double-breasted buttons
		table.insert(bodyBits, kit:Ball(0.7, v(-1.4, y, -3.15), N.Ink))
		table.insert(bodyBits, kit:Ball(0.7, v(1.4, y, -3.15), N.Ink))
	end
	table.insert(bodyBits, kit:Ellipsoid(v(3.4, 1.6, 1.4), v(0, 5, -2.4), C.Red, fab)) -- neckerchief
	RigKit.Weld(root, body)
	RigKit.WeldAll(body, bodyBits)

	-- head: chef hat, moustache, rosy cheeks
	local head = kit:Ball(6.4, v(0, 9.2, 0), SKIN, { Name = "Head" })
	local headBits = {
		kit:Ellipsoid(v(6.8, 3, 6.6), v(0, 10.9, 0.7), HAIR),
		kit:CylY(3.4, 6.4, v(0, 13.2, 0), N.White, fab), -- hat band
		kit:Ball(4.4, v(-1.8, 16, 0), N.White, fab), -- puffy hat top
		kit:Ball(4.6, v(1.6, 16.4, 0.4), N.White, fab),
		kit:Ball(4.2, v(0, 17.4, -0.6), N.White, fab),
		kit:Ellipsoid(v(2.6, 1.1, 1), CFrame.new(-1.2, 8.3, -3.05) * CFrame.Angles(0, 0, 0.35), HAIR), -- moustache
		kit:Ellipsoid(v(2.6, 1.1, 1), CFrame.new(1.2, 8.3, -3.05) * CFrame.Angles(0, 0, -0.35), HAIR),
		kit:Ellipsoid(v(1.1, 0.9, 0.9), v(0, 9, -3.3), Color3.fromRGB(240, 160, 140)), -- nose
		kit:Ellipsoid(v(1.4, 0.7, 0.4), v(-2.1, 8.9, -2.7), BLUSH),
		kit:Ellipsoid(v(1.4, 0.7, 0.4), v(2.1, 8.9, -2.7), BLUSH),
		kit:Ellipsoid(v(1.2, 0.35, 0.3), CFrame.new(-1.2, 10.9, -2.95) * CFrame.Angles(0, 0, -0.2), HAIR), -- eyebrows
		kit:Ellipsoid(v(1.2, 0.35, 0.3), CFrame.new(1.2, 10.9, -2.95) * CFrame.Angles(0, 0, 0.2), HAIR),
		kit:Ball(0.9, v(-3.25, 9, 0), SKIN),
		kit:Ball(0.9, v(3.25, 9, 0), SKIN),
	}
	RigKit.WeldAll(head, headBits)
	RigKit.Eyes(kit, head, 9.9, -3.05, 1.2, 1)
	RigKit.Motor(root, head, at * CFrame.new(0, 6 * S, 0), "Neck")

	-- arms: left one free (holding a wooden spoon), right one sweeping the spatula
	local shoulderL = at * CFrame.new(-4.2 * S, 4 * S, 0)
	local armL = kit:Ellipsoid(v(2.3, 7, 2.3), CFrame.new(-4.6, 0.6, 0) * CFrame.Angles(0, 0, -0.12), N.White, { Material = FABRIC, Name = "ArmL" })
	RigKit.WeldAll(armL, {
		kit:Ball(2.1, v(-5, -3, 0), SKIN),
		kit:CylY(7, 0.6, v(-5, -1, -0.8), Color3.fromRGB(220, 170, 110)), -- wooden spoon
		kit:Ellipsoid(v(1.4, 2, 0.6), v(-5, 2.8, -0.8), Color3.fromRGB(220, 170, 110)),
	})
	RigKit.Motor(root, armL, shoulderL, "Shoulder_L")

	local shoulderR = at * CFrame.new(4.2 * S, 4 * S, 0)
	local armLocal = CFrame.new(4.2, 4, 0) * CFrame.Angles(math.rad(50), 0, 0)
	local armR = kit:Ellipsoid(v(2.3, 7, 2.3), armLocal * CFrame.new(0, -3.3, 0), N.White, { Material = FABRIC, Name = "ArmR" })
	local handPos = (armLocal * CFrame.new(0, -6.6, 0)).Position
	RigKit.Weld(armR, kit:Ball(2.1, handPos, SKIN))
	RigKit.Motor(root, armR, shoulderR, "Shoulder_R")

	-- giant spatula: handle from the hand to the blade on the floor
	local nozzlePos = def.Nozzle.Position
	local mid = (handPos + nozzlePos) / 2
	local len = (handPos - nozzlePos).Magnitude
	local handle = kit:Cyl(len, 1, CFrame.lookAt(mid, nozzlePos) * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(230, 120, 90))
	RigKit.Weld(root, handle)
	local nozzle = RigKit.Nozzle(kit, root, def, v(6.5, 0.6, 4), Color3.fromRGB(200, 205, 215), { Material = Enum.Material.Metal })
	for i = -2, 2 do -- slots in the blade
		RigKit.Weld(nozzle, kit:Box(v(0.4, 0.62, 2.4), def.Nozzle * CFrame.new(i * 1.1, 0, -0.3), Color3.fromRGB(120, 125, 140)))
	end

	return RigKit.Finish(kit, root, def)
end

return ChefDad
