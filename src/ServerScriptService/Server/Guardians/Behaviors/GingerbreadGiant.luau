--[[
	GingerbreadGiant — the Candy Planet Guardian. A huge gingerbread cookie
	with wavy white icing, gumdrop buttons, a candy bow tie, and a giant
	candy cane hook (the "Nozzle") scooping along the ground.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Palette = require(Shared.Palette)
local RigKit = require(script.Parent.RigKit)

local C, N = Palette.Candy, Palette.Neutral

local def = RigKit.Define({
	Scale = 2,
	HipHeight = 8,
	RootSize = Vector3.new(9, 10, 4),
	AgentRadius = 5.5,
	AgentHeight = 28,
	Nozzle = CFrame.new(0.5, -12.4, -8.5),
	EyeHeight = 9,
})

local COOKIE = Color3.fromRGB(200, 125, 70)
local ICING = Color3.fromRGB(255, 255, 255)

local function v(x, y, z)
	return Vector3.new(x, y, z)
end

-- a squiggly icing line across a limb (little balls in a zig-zag)
local function icing(kit, parent: BasePart, center: Vector3, width: number, axis: string)
	for i = 0, 4 do
		local t = (i / 4 - 0.5) * width
		local off = if axis == "x" then v(t, (i % 2) * 0.5, 0) else v((i % 2) * 0.5, t, 0)
		RigKit.Weld(parent, kit:Ball(0.8, center + off, ICING))
	end
end

local GingerbreadGiant = table.clone(def)

function GingerbreadGiant.Build(at: CFrame): Model
	local kit, root = RigKit.Begin("GingerbreadGiant", def, at)
	local S = def.Scale

	for _, side in { -1, 1 } do
		local x = side * 2.4
		local leg = kit:Ellipsoid(v(4, 9, 3), v(x, -8, 0), COOKIE, { Name = if side < 0 then "LegL" else "LegR" })
		RigKit.Weld(leg, kit:Ellipsoid(v(4.4, 2.6, 3.6), v(x, -11.6, -0.4), COOKIE))
		icing(kit, leg, v(x, -10.2, -1.6), 3.2, "x")
		RigKit.Motor(root, leg, at * CFrame.new(x * S, -4.5 * S, 0), if side < 0 then "Hip_L" else "Hip_R")
	end

	local body = kit:Ellipsoid(v(10, 11, 3.6), v(0, 0, 0), COOKIE, { Name = "Body" })
	RigKit.Weld(root, body)
	local bits = {}
	for i, c in { C.Red, C.Lime, C.Sky } do -- gumdrop buttons
		table.insert(bits, kit:Ellipsoid(v(1.8, 1.6, 1.2), v(0, 2.6 - (i - 1) * 2.4, -1.9), c))
	end
	table.insert(bits, kit:Ellipsoid(v(2.6, 2, 1), v(-1.5, 5, -1.8), C.Pink)) -- candy bow tie
	table.insert(bits, kit:Ellipsoid(v(2.6, 2, 1), v(1.5, 5, -1.8), C.Pink))
	table.insert(bits, kit:Ball(1.2, v(0, 5, -2.1), C.Yellow))
	RigKit.WeldAll(body, bits)
	icing(kit, body, v(0, -4.4, -1.7), 7, "x")

	local head = kit:Ball(7.6, v(0, 9.2, 0), COOKIE, { Name = "Head" })
	RigKit.WeldAll(head, {
		kit:Ellipsoid(v(1.6, 0.6, 0.6), CFrame.new(-0.7, 7.4, -3.5) * CFrame.Angles(0, 0, -0.45), ICING), -- icing smile
		kit:Ellipsoid(v(1.6, 0.6, 0.6), CFrame.new(0.7, 7.4, -3.5) * CFrame.Angles(0, 0, 0.45), ICING),
		kit:Ellipsoid(v(1.6, 0.8, 0.4), v(-2.4, 8.6, -3.2), Color3.fromRGB(255, 150, 170)), -- cheeks
		kit:Ellipsoid(v(1.6, 0.8, 0.4), v(2.4, 8.6, -3.2), Color3.fromRGB(255, 150, 170)),
	})
	for i = 0, 8 do -- icing trim around the head
		local a = i * math.pi / 8 + math.pi * 0.0
		RigKit.Weld(head, kit:Ball(0.9, v(math.cos(a) * 3.7, 9.2 + math.sin(a) * 3.7, -0.8), ICING))
	end
	RigKit.Eyes(kit, head, 10, -3.4, 1.3, 1.2)
	RigKit.Motor(root, head, at * CFrame.new(0, 6 * S, 0), "Neck")

	local shoulderL = at * CFrame.new(-4.6 * S, 3 * S, 0)
	local armL = kit:Ellipsoid(v(3, 8, 3), CFrame.new(-5.6, 0.6, 0) * CFrame.Angles(0, 0, -0.5), COOKIE, { Name = "ArmL" })
	icing(kit, armL, v(-7.2, -2.2, -1.2), 2.6, "x")
	RigKit.Motor(root, armL, shoulderL, "Shoulder_L")

	local shoulderR = at * CFrame.new(4.6 * S, 3 * S, 0)
	local armLocal = CFrame.new(4.6, 3, 0) * CFrame.Angles(math.rad(50), 0, 0)
	local armR = kit:Ellipsoid(v(3, 8, 3), armLocal * CFrame.new(0, -3.4, 0), COOKIE, { Name = "ArmR" })
	local handPos = (armLocal * CFrame.new(0, -7, 0)).Position
	RigKit.Motor(root, armR, shoulderR, "Shoulder_R")

	-- the candy cane hook: a striped pole down to a curled hook on the ground
	local nozzlePos = def.Nozzle.Position
	local dir = (nozzlePos - handPos).Unit
	local len = (handPos - nozzlePos).Magnitude
	for i = 0, 7 do
		local p = handPos + dir * (len * (i + 0.5) / 8)
		RigKit.Weld(root, kit:Cyl(len / 8 + 0.1, 1.4, CFrame.lookAt(p, p + dir) * CFrame.Angles(0, math.pi / 2, 0), if i % 2 == 0 then C.Red else N.White))
	end
	local nozzle = RigKit.Nozzle(kit, root, def, v(6, 1.2, 4), C.Red, { Transparency = 1 })
	for i = 0, 5 do -- the curl of the hook
		local a = i * math.pi / 5
		RigKit.Weld(nozzle, kit:Ball(1.6, (def.Nozzle * CFrame.new(math.cos(a) * 2.4, 0.4, math.sin(a) * 2.4 - 0.5)).Position, if i % 2 == 0 then C.Red else N.White))
	end

	return RigKit.Finish(kit, root, def)
end

return GingerbreadGiant
