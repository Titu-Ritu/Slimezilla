--[[
	MascotBear — the Theme Park Guardian. A giant fuzzy mascot bear in a
	striped vest with a big bow tie and a propeller cap, swooping a huge
	butterfly net (the "Nozzle") along the ground.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Palette = require(Shared.Palette)
local RigKit = require(script.Parent.RigKit)

local C, N = Palette.Candy, Palette.Neutral
local FABRIC = Enum.Material.Fabric

local def = RigKit.Define({
	Scale = 1.8,
	HipHeight = 7,
	RootSize = Vector3.new(8, 10, 6),
	AgentRadius = 5,
	AgentHeight = 28,
	Nozzle = CFrame.new(0.5, -11.4, -9.5),
	EyeHeight = 9,
})

local FUR = Color3.fromRGB(150, 100, 70)
local LIGHT = Color3.fromRGB(240, 205, 160)

local function v(x, y, z)
	return Vector3.new(x, y, z)
end

local MascotBear = table.clone(def)

function MascotBear.Build(at: CFrame): Model
	local kit, root = RigKit.Begin("MascotBear", def, at)
	local S = def.Scale
	local fab = { Material = FABRIC }

	for _, side in { -1, 1 } do
		local x = side * 2.2
		local leg = kit:Ellipsoid(v(3.4, 7, 3.4), v(x, -8, 0), FUR, { Material = FABRIC, Name = if side < 0 then "LegL" else "LegR" })
		RigKit.WeldAll(leg, {
			kit:Ellipsoid(v(4, 2.2, 5), v(x, -11.2, -0.8), FUR, fab), -- big feet
			kit:Ellipsoid(v(2.4, 1.6, 0.5), v(x, -11.1, -3.3), LIGHT, fab), -- paw pads
		})
		RigKit.Motor(root, leg, at * CFrame.new(x * S, -4.5 * S, 0), if side < 0 then "Hip_L" else "Hip_R")
	end

	local body = kit:Ellipsoid(v(10, 11, 8), v(0, 0, 0), FUR, { Material = FABRIC, Name = "Body" })
	local bits = {
		kit:Ellipsoid(v(6.4, 7.4, 1), v(0, -0.6, -3.7), LIGHT, fab), -- tummy
		kit:Ellipsoid(v(10.4, 4.6, 8.4), v(0, 2.6, 0), C.Sky, fab), -- vest
	}
	for i = -2, 2 do -- vest stripes
		table.insert(bits, kit:Box(v(0.8, 4.4, 0.3), v(i * 1.6, 2.6, -4.05 + math.abs(i) * 0.25), N.White))
	end
	table.insert(bits, kit:Ellipsoid(v(2.6, 2, 1.2), v(-1.6, 4.6, -3.7), C.Red)) -- bow tie
	table.insert(bits, kit:Ellipsoid(v(2.6, 2, 1.2), v(1.6, 4.6, -3.7), C.Red))
	table.insert(bits, kit:Ball(1.2, v(0, 4.6, -4.1), Palette.Darken(C.Red, 0.2)))
	table.insert(bits, kit:Ellipsoid(v(2.6, 2, 0.6), v(2.6, -0.2, -3.6), C.Yellow)) -- name badge
	RigKit.Weld(root, body)
	RigKit.WeldAll(body, bits)

	-- the big mascot head
	local head = kit:Ball(8.4, v(0, 9.4, 0), FUR, { Material = FABRIC, Name = "Head" })
	RigKit.WeldAll(head, {
		kit:Ball(3.2, v(-3.4, 12.8, 0), FUR, fab), -- ears
		kit:Ball(3.2, v(3.4, 12.8, 0), FUR, fab),
		kit:Ball(1.8, v(-3.4, 12.8, -0.9), LIGHT, fab),
		kit:Ball(1.8, v(3.4, 12.8, -0.9), LIGHT, fab),
		kit:Ellipsoid(v(4.4, 3.2, 3), v(0, 8.2, -3.4), LIGHT, fab), -- muzzle
		kit:Ellipsoid(v(1.8, 1.2, 1), v(0, 9.2, -4.9), N.Ink), -- nose
		kit:Ellipsoid(v(1.4, 0.5, 0.5), CFrame.new(-0.6, 7.4, -4.8) * CFrame.Angles(0, 0, -0.4), N.Ink), -- smile
		kit:Ellipsoid(v(1.4, 0.5, 0.5), CFrame.new(0.6, 7.4, -4.8) * CFrame.Angles(0, 0, 0.4), N.Ink),
		kit:Ellipsoid(v(1.6, 0.8, 0.5), v(-2.8, 8.4, -3.5), Color3.fromRGB(255, 150, 170)), -- cheeks
		kit:Ellipsoid(v(1.6, 0.8, 0.5), v(2.8, 8.4, -3.5), Color3.fromRGB(255, 150, 170)),
		kit:Ellipsoid(v(6, 2.4, 6), v(0, 13.2, 0), C.Yellow), -- propeller cap
		kit:Ellipsoid(v(4, 0.6, 3), v(0, 12.4, -3.2), C.Red), -- cap brim
	})
	RigKit.Eyes(kit, head, 10.6, -3.6, 1.5, 1.3)
	RigKit.Motor(root, head, at * CFrame.new(0, 6 * S, 0), "Neck")
	local propeller = kit:Box(v(7, 0.3, 1.2), v(0, 14.9, 0), C.Red)
	RigKit.Weld(propeller, kit:Box(v(1.2, 0.3, 7), v(0, 14.9, 0), C.Sky))
	RigKit.Weld(propeller, kit:CylY(1, 0.8, v(0, 14.4, 0), C.Yellow))
	local spin = RigKit.Motor(head, propeller, at * CFrame.new(0, 14.9 * S, 0), "SpinPropeller")
	spin:SetAttribute("Speed", 12)

	local shoulderL = at * CFrame.new(-5 * S, 3 * S, 0)
	local armL = kit:Ellipsoid(v(3, 7.4, 3), CFrame.new(-5.4, -0.4, 0) * CFrame.Angles(0, 0, -0.15), FUR, { Material = FABRIC, Name = "ArmL" })
	RigKit.Weld(armL, kit:Ball(3, v(-5.9, -3.8, 0), FUR, fab))
	RigKit.Motor(root, armL, shoulderL, "Shoulder_L")

	local shoulderR = at * CFrame.new(5 * S, 3 * S, 0)
	local armLocal = CFrame.new(5, 3, 0) * CFrame.Angles(math.rad(50), 0, 0)
	local armR = kit:Ellipsoid(v(3, 7.4, 3), armLocal * CFrame.new(0, -3.4, 0), FUR, { Material = FABRIC, Name = "ArmR" })
	local handPos = (armLocal * CFrame.new(0, -6.8, 0)).Position
	RigKit.Weld(armR, kit:Ball(3, handPos, FUR, fab))
	RigKit.Motor(root, armR, shoulderR, "Shoulder_R")

	-- the butterfly net: pole + hoop + see-through net
	local nozzlePos = def.Nozzle.Position
	local mid = (handPos + nozzlePos) / 2
	local len = (handPos - nozzlePos).Magnitude
	RigKit.Weld(root, kit:Cyl(len, 0.8, CFrame.lookAt(mid, nozzlePos) * CFrame.Angles(0, math.pi / 2, 0), C.Yellow))
	local nozzle = RigKit.Nozzle(kit, root, def, v(7, 0.6, 7), C.Pink, { Transparency = 1 })
	for i = 0, 11 do -- hoop
		local a = i * math.pi / 6
		RigKit.Weld(nozzle, kit:Box(v(1.9, 0.5, 0.5), def.Nozzle * CFrame.new(math.cos(a) * 3.5, 0, math.sin(a) * 3.5) * CFrame.Angles(0, -a + math.pi / 2, 0), C.Pink))
	end
	RigKit.Weld(nozzle, kit:Ellipsoid(v(6.8, 5, 6.8), def.Nozzle * CFrame.new(0, 2.2, 0), N.White, { Transparency = 0.55, Material = FABRIC }))

	return RigKit.Finish(kit, root, def)
end

return MascotBear
