--[[
	MamaTRex — the Dino Island Guardian. A big, round, green mama T-Rex with
	a pink belly, back spikes, tiny flappy arms, a swishing tail and a bow on
	her head. Her big mouth (the "Nozzle") snaps along the ground.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Palette = require(Shared.Palette)
local RigKit = require(script.Parent.RigKit)

local C, N = Palette.Candy, Palette.Neutral

local def = RigKit.Define({
	Scale = 1.9,
	HipHeight = 8,
	RootSize = Vector3.new(9, 9, 12),
	AgentRadius = 6.5,
	AgentHeight = 26,
	Nozzle = CFrame.new(0, -11.2, -12.5),
	EyeHeight = 8,
})

local SKIN = Color3.fromRGB(110, 200, 110)
local BELLY = Color3.fromRGB(255, 200, 200)
local SPIKE = Color3.fromRGB(255, 170, 60)

local function v(x, y, z)
	return Vector3.new(x, y, z)
end

local MamaTRex = table.clone(def)

function MamaTRex.Build(at: CFrame): Model
	local kit, root = RigKit.Begin("MamaTRex", def, at)
	local S = def.Scale

	-- legs
	for _, side in { -1, 1 } do
		local x = side * 3.4
		local leg = kit:Ellipsoid(v(4.2, 9, 5), v(x, -7.5, 1), SKIN, { Name = if side < 0 then "LegL" else "LegR" })
		RigKit.WeldAll(leg, {
			kit:Ellipsoid(v(4.6, 2.2, 6.4), v(x, -12, -0.6), SKIN),
			kit:Ball(1, v(x - 1.3, -12.2, -3.6), N.White), -- toe claws
			kit:Ball(1, v(x, -12.2, -3.8), N.White),
			kit:Ball(1, v(x + 1.3, -12.2, -3.6), N.White),
		})
		RigKit.Motor(root, leg, at * CFrame.new(x * S, -3.5 * S, 1 * S), if side < 0 then "Hip_L" else "Hip_R")
	end

	-- round body + belly + back spikes
	local body = kit:Ellipsoid(v(11, 11, 14), v(0, 0, 0.5), SKIN, { Name = "Body" })
	local bits = { kit:Ellipsoid(v(7, 8, 3), v(0, -1, -5.6), BELLY) }
	for i = 0, 5 do
		table.insert(bits, kit:Box(v(0.8, 2.6, 2.6), CFrame.new(0, 5.4 - i * 0.6, -3 + i * 2.4) * CFrame.Angles(math.pi / 4, 0, 0), SPIKE))
	end
	for _, sp in { { -3, 2, -5 }, { 3.4, -1, -5.2 }, { 3, 3, 2 } } do -- cute spots
		table.insert(bits, kit:Ellipsoid(v(1.8, 1.8, 0.4), v(sp[1], sp[2], sp[3]), Palette.Darken(SKIN, 0.15)))
	end
	RigKit.Weld(root, body)
	RigKit.WeldAll(body, bits)

	-- head: big snout lowered toward the ground, with a pink bow
	local head = kit:Ellipsoid(v(9, 8, 12), v(0, 3.4, -9.6), SKIN, { Name = "Head" })
	RigKit.WeldAll(head, {
		kit:Ellipsoid(v(8, 3, 8), v(0, -0.2, -11.6), BELLY), -- lower jaw
		kit:Ellipsoid(v(7, 0.8, 7), v(0, 1.2, -12), Color3.fromRGB(200, 70, 90)), -- mouth line
		kit:Box(v(0.8, 1.2, 0.8), v(-2.2, 0.8, -15.2), N.White), -- teeth (friendly, rounded)
		kit:Box(v(0.8, 1.2, 0.8), v(2.2, 0.8, -15.2), N.White),
		kit:Ball(1, v(-1.2, 5.2, -15.4), Palette.Darken(SKIN, 0.3)), -- nostrils
		kit:Ball(1, v(1.2, 5.2, -15.4), Palette.Darken(SKIN, 0.3)),
		kit:Ellipsoid(v(3, 2.4, 1.4), CFrame.new(-1.8, 8, -8) * CFrame.Angles(0, 0, 0.4), C.Pink), -- bow
		kit:Ellipsoid(v(3, 2.4, 1.4), CFrame.new(1.8, 8, -8) * CFrame.Angles(0, 0, -0.4), C.Pink),
		kit:Ball(1.4, v(0, 8, -8.2), Palette.Darken(C.Pink, 0.2)),
		kit:Ellipsoid(v(2, 1, 0.5), v(-3.8, 3.4, -12), Color3.fromRGB(255, 150, 170)), -- cheeks
		kit:Ellipsoid(v(2, 1, 0.5), v(3.8, 3.4, -12), Color3.fromRGB(255, 150, 170)),
	})
	RigKit.Eyes(kit, head, 5.8, -13.3, 2.4, 1.6)
	RigKit.Motor(root, head, at * CFrame.new(0, 3 * S, -6 * S), "Neck")

	-- tiny arms (flap when she's excited)
	for _, side in { -1, 1 } do
		local arm = kit:Ellipsoid(v(1.4, 3.6, 1.4), CFrame.new(side * 4.4, -0.6, -5.4) * CFrame.Angles(0.8, 0, 0), SKIN, { Name = if side < 0 then "ArmL" else "ArmR" })
		RigKit.Motor(root, arm, at * CFrame.new(side * 4.4 * S, 0.6 * S, -4.6 * S), if side < 0 then "Shoulder_L" else "Shoulder_R")
	end

	-- swishing tail
	local tail = kit:Ellipsoid(v(6, 6, 14), CFrame.new(0, -1.4, 12) * CFrame.Angles(0.25, 0, 0), SKIN)
	RigKit.WeldAll(tail, {
		kit:Ellipsoid(v(3, 3, 8), v(0, -3, 20), SKIN),
		kit:Box(v(0.7, 2, 2), CFrame.new(0, 2, 10) * CFrame.Angles(math.pi / 4, 0, 0), SPIKE),
		kit:Box(v(0.7, 1.6, 1.6), CFrame.new(0, 0.6, 15) * CFrame.Angles(math.pi / 4, 0, 0), SPIKE),
	})
	RigKit.Motor(root, tail, at * CFrame.new(0, 0, 6 * S), "Tail")

	RigKit.Nozzle(kit, root, def, v(7, 1.2, 3), N.Ink, { Transparency = 1 })
	return RigKit.Finish(kit, root, def)
end

return MamaTRex
