--[[
	BlackHole — the Space Guardian. A round, grumpy-cute little black hole with
	big glowing eyes, wrapped in a spinning ring of purple-and-pink space dust.
	It glides over the moon and its pull is the strongest of any Guardian
	(GuardianConfig: VacuumRange / VacuumPull). Its centre is the "Nozzle".
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Palette = require(Shared.Palette)
local RigKit = require(script.Parent.RigKit)

local C, N = Palette.Candy, Palette.Neutral
local NEON = Enum.Material.Neon

local def = RigKit.Define({
	Scale = 2,
	HipHeight = 3,
	RootSize = Vector3.new(10, 10, 10),
	AgentRadius = 6,
	AgentHeight = 18,
	Nozzle = CFrame.new(0, -6.4, -5.5),
	EyeHeight = 2,
})

local function v(x, y, z)
	return Vector3.new(x, y, z)
end

local BlackHole = table.clone(def)

function BlackHole.Build(at: CFrame): Model
	local kit, root = RigKit.Begin("BlackHole", def, at)
	local S = def.Scale

	-- the dark core with a face
	local head = kit:Ball(11, v(0, 0, 0), Color3.fromRGB(25, 15, 40), { Name = "Head", Reflectance = 0.3 })
	RigKit.Weld(root, head)
	RigKit.Weld(head, kit:Ball(12.4, v(0, 0, 0), Color3.fromRGB(150, 90, 255), { Material = NEON, Transparency = 0.82, CastShadow = false })) -- glow halo
	for _, s in { -1, 1 } do
		RigKit.Weld(head, kit:Ellipsoid(v(2.4, 3, 0.8), v(s * 2, 1.2, -5.1), C.Sky, { Material = NEON }))
		RigKit.Weld(head, kit:Ball(1, v(s * 2 - 0.4, 1.8, -5.5), N.White, { Material = NEON }))
		RigKit.Weld(head, kit:Ellipsoid(v(2.6, 0.6, 0.6), CFrame.new(s * 2, 3.6, -4.8) * CFrame.Angles(0, 0, s * 0.3), C.Purple, { Material = NEON })) -- grumpy brows
	end
	RigKit.Weld(head, kit:Ellipsoid(v(3, 1.2, 0.6), v(0, -2, -5.2), C.Pink, { Material = NEON })) -- little "o" mouth

	-- spinning accretion ring (around the vertical axis)
	local ring = kit:CylY(0.6, 26, v(0, -1, 0), Color3.fromRGB(150, 90, 255), { Material = NEON, Transparency = 0.45, CastShadow = false })
	local ringBits = {
		kit:CylY(0.7, 20, v(0, -1, 0), C.Pink, { Material = NEON, Transparency = 0.4, CastShadow = false }),
		kit:CylY(0.8, 14, v(0, -1, 0), Color3.fromRGB(255, 230, 140), { Material = NEON, Transparency = 0.35, CastShadow = false }),
	}
	for i = 0, 7 do -- clumps of space dust riding the ring
		local a = i * math.pi / 4
		table.insert(ringBits, kit:Ball(1.6 + (i % 3) * 0.6, v(math.cos(a) * 11, -1 + (i % 2) * 0.6, math.sin(a) * 11), Palette.CandyList[i + 1], { Material = NEON }))
	end
	RigKit.WeldAll(ring, ringBits)
	local spin = RigKit.Motor(root, ring, at * CFrame.new(0, -1 * S, 0), "SpinRing")
	spin:SetAttribute("Speed", 3)

	-- the pull point just in front, near the ground (invisible)
	RigKit.Nozzle(kit, root, def, v(6, 2, 4), N.Ink, { Transparency = 1 })

	local model = RigKit.Finish(kit, root, def)
	model:SetAttribute("NoStomp", true) -- it floats
	return model
end

return BlackHole
