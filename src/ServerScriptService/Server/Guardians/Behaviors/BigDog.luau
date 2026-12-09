--[[
	BigDog — the Backyard Guardian. A huge, goofy golden pup with floppy ears,
	a wagging tail, a red collar with a bone tag, and its nose to the ground.
	Its mouth is the "Nozzle": it sniffs you out and scoops you up.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Palette = require(Shared.Palette)
local RigKit = require(script.Parent.RigKit)

local C, N = Palette.Candy, Palette.Neutral
local FABRIC = Enum.Material.Fabric

local def = RigKit.Define({
	Scale = 1.7,
	HipHeight = 7,
	RootSize = Vector3.new(7, 6, 12),
	AgentRadius = 6,
	AgentHeight = 20,
	Nozzle = CFrame.new(0, -8.4, -11.5),
	EyeHeight = 5,
})

local FUR = Color3.fromRGB(240, 190, 110)
local FUR_LIGHT = Color3.fromRGB(255, 232, 190)
local EAR = Color3.fromRGB(190, 130, 70)

local function v(x, y, z)
	return Vector3.new(x, y, z)
end

local BigDog = table.clone(def)

function BigDog.Build(at: CFrame): Model
	local kit, root = RigKit.Begin("BigDog", def, at)
	local S = def.Scale
	local fab = { Material = FABRIC }

	-- body (welded to the root) + fluffy chest
	local body = kit:Ellipsoid(v(7.4, 6.8, 13), v(0, 0, 0.5), FUR, { Material = FABRIC, Name = "Body" })
	RigKit.Weld(root, body)
	RigKit.WeldAll(body, {
		kit:Ellipsoid(v(5.6, 5.4, 4), v(0, -0.6, -5), FUR_LIGHT, fab),
		kit:Ellipsoid(v(5, 2.4, 8), v(0, -2.6, 0.6), FUR_LIGHT, fab), -- belly
		kit:Ellipsoid(v(3, 3, 3), v(2.2, 2, 2), EAR, fab), -- a brown patch
	})

	-- four legs: front ones are Hip_L/Hip_R, back ones HipB_L/HipB_R (the client swings them)
	for _, leg in { { -2.3, -4.2, "Hip_L" }, { 2.3, -4.2, "Hip_R" }, { -2.3, 4.6, "HipB_L" }, { 2.3, 4.6, "HipB_R" } } do
		local x, z = leg[1], leg[2]
		local part = kit:CylY(7.4, 2.4, v(x, -6.2, z), FUR, fab)
		RigKit.WeldAll(part, {
			kit:Ellipsoid(v(2.8, 1.6, 3.4), v(x, -9.6, z - 0.6), FUR_LIGHT, fab), -- paw
			kit:Ball(0.6, v(x - 0.6, -9.6, z - 2.2), N.Ink), -- toe beans... well, toes
			kit:Ball(0.6, v(x + 0.6, -9.6, z - 2.2), N.Ink),
		})
		RigKit.Motor(root, part, at * CFrame.new(x * S, -2.6 * S, z * S), leg[3])
	end

	-- head, lowered and sniffing
	local head = kit:Ball(7, v(0, -2, -8.8), FUR, { Material = FABRIC, Name = "Head" })
	RigKit.WeldAll(head, {
		kit:Ellipsoid(v(4.2, 3.4, 4.6), v(0, -4.4, -11.4), FUR_LIGHT, fab), -- snout
		kit:Ellipsoid(v(2.2, 1.5, 1.5), v(0, -3.4, -13.6), N.Ink), -- nose
		kit:Ball(0.6, v(-0.5, -3.1, -14.2), N.White, { Material = Enum.Material.Neon }),
		kit:Ellipsoid(v(1.6, 2.6, 0.8), CFrame.new(0, -6.8, -12.6) * CFrame.Angles(0.3, 0, 0), Color3.fromRGB(255, 120, 150)), -- tongue
		kit:Ellipsoid(v(2, 6, 3.6), CFrame.new(-3.8, -2.6, -8.6) * CFrame.Angles(0, 0, 0.25), EAR, fab), -- floppy ears
		kit:Ellipsoid(v(2, 6, 3.6), CFrame.new(3.8, -2.6, -8.6) * CFrame.Angles(0, 0, -0.25), EAR, fab),
		kit:Ellipsoid(v(2.6, 0.7, 0.6), CFrame.new(-1.5, 0.9, -11.6) * CFrame.Angles(0, 0, -0.25), EAR), -- happy eyebrows
		kit:Ellipsoid(v(2.6, 0.7, 0.6), CFrame.new(1.5, 0.9, -11.6) * CFrame.Angles(0, 0, 0.25), EAR),
	})
	RigKit.Eyes(kit, head, -0.6, -11.8, 1.5, 1.3)
	RigKit.Motor(root, head, at * CFrame.new(0, 0.5 * S, -6 * S), "Neck")

	-- red collar with a golden bone tag
	local collar = kit:Ellipsoid(v(6.4, 1.4, 4.6), CFrame.new(0, 0.8, -6) * CFrame.Angles(0.5, 0, 0), C.Red)
	RigKit.Weld(body, collar)
	RigKit.Weld(collar, kit:Ellipsoid(v(2.4, 1.1, 0.5), v(0, -0.6, -8.2), C.Yellow, { Reflectance = 0.3 }))

	-- wagging tail
	local tail = kit:Ellipsoid(v(1.6, 6, 1.6), CFrame.new(0, 3.4, 7.4) * CFrame.Angles(-0.6, 0, 0), FUR, fab)
	RigKit.Weld(tail, kit:Ball(2, v(0, 5.8, 8.8), FUR_LIGHT, fab))
	RigKit.Motor(root, tail, at * CFrame.new(0, 1.6 * S, 6.6 * S), "Tail")

	-- the mouth = catch point (invisible box just in front of the snout, near the ground)
	RigKit.Nozzle(kit, root, def, v(5, 1, 2), N.Ink, { Transparency = 1 })

	local model = RigKit.Finish(kit, root, def)
	return model
end

return BigDog
