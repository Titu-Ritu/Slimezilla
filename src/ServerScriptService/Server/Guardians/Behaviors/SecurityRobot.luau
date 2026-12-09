--[[
	SecurityRobot — the Toy Store Guardian. A round-bellied patrol robot on a
	glowing hover ball, with a visor face, a spinning siren on top, and a
	grabber claw (the "Nozzle") reaching down to the floor.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Palette = require(Shared.Palette)
local RigKit = require(script.Parent.RigKit)

local C, N = Palette.Candy, Palette.Neutral
local NEON, METAL = Enum.Material.Neon, Enum.Material.Metal

local def = RigKit.Define({
	Scale = 1.8,
	HipHeight = 6,
	RootSize = Vector3.new(8, 10, 8),
	AgentRadius = 5,
	AgentHeight = 26,
	Nozzle = CFrame.new(1, -10.4, -8.5),
	EyeHeight = 10,
})

local SHELL = Color3.fromRGB(235, 240, 250)
local TRIM = Color3.fromRGB(90, 140, 255)
local DARK = Color3.fromRGB(60, 65, 90)

local function v(x, y, z)
	return Vector3.new(x, y, z)
end

local SecurityRobot = table.clone(def)

function SecurityRobot.Build(at: CFrame): Model
	local kit, root = RigKit.Begin("SecurityRobot", def, at)
	local S = def.Scale
	local shiny = { Reflectance = 0.15 }

	-- body: a round belly with a badge, on a glowing hover ball
	local body = kit:Ellipsoid(v(10, 11, 9), v(0, 0, 0), SHELL, { Name = "Body", Reflectance = 0.15 })
	RigKit.Weld(root, body)
	RigKit.WeldAll(body, {
		kit:Ellipsoid(v(10.4, 1.4, 9.4), v(0, -1, 0), TRIM, shiny), -- belt stripe
		kit:Ellipsoid(v(3, 3.4, 0.8), v(-2, 2.2, -4.2), C.Yellow, { Reflectance = 0.3 }), -- police badge
		kit:Ball(1.2, v(-2, 2.2, -4.7), Palette.Darken(C.Yellow, 0.2)),
		kit:Ellipsoid(v(4, 2.4, 0.6), v(1.8, -3.4, -4), DARK), -- speaker grille
		kit:Ellipsoid(v(7, 3, 7), v(0, -5.6, 0), DARK, shiny), -- skirt
		kit:Ball(6, v(0, -8.6, 0), C.Sky, { Material = NEON, Transparency = 0.2 }), -- hover ball
		kit:Ellipsoid(v(9, 0.8, 9), v(0, -11.6, 0), C.Sky, { Material = NEON, Transparency = 0.7 }), -- glow on the floor
	})
	-- left/right "legs" are just hip motors on the hover ball's fins (they wiggle as it rolls)
	for _, side in { -1, 1 } do
		local fin = kit:Ellipsoid(v(1.2, 3.4, 4), v(side * 3.6, -7.2, 0), TRIM, shiny)
		RigKit.Motor(root, fin, at * CFrame.new(side * 3.6 * S, -5.6 * S, 0), if side < 0 then "Hip_L" else "Hip_R")
	end

	-- head: a dome with a glowing visor, antenna and a spinning siren
	local head = kit:Ellipsoid(v(8, 6.6, 7.4), v(0, 8.2, 0), SHELL, { Name = "Head", Reflectance = 0.15 })
	RigKit.WeldAll(head, {
		kit:Ellipsoid(v(6.4, 2.6, 1.4), v(0, 8.4, -3.2), DARK), -- visor
		kit:Ellipsoid(v(1.6, 1.6, 0.6), v(-1.4, 8.5, -3.9), C.Sky, { Material = NEON }), -- eyes
		kit:Ellipsoid(v(1.6, 1.6, 0.6), v(1.4, 8.5, -3.9), C.Sky, { Material = NEON }),
		kit:Ellipsoid(v(2.4, 0.5, 0.4), v(0, 6.3, -3.4), DARK), -- little smile
		kit:Cyl(1, 2.4, v(-4.1, 8.2, 0), TRIM), -- ear bolts
		kit:Cyl(1, 2.4, v(4.1, 8.2, 0), TRIM),
		kit:CylY(1.6, 3.6, v(0, 11.6, 0), DARK),
	})
	RigKit.Motor(root, head, at * CFrame.new(0, 5.4 * S, 0), "Neck")
	local siren = kit:CylY(2.6, 3.2, v(0, 13.6, 0), C.Red, { Material = NEON, Transparency = 0.15 })
	RigKit.WeldAll(siren, {
		kit:Box(v(3.4, 1.6, 0.6), v(0, 13.6, -1.2), N.White, { Material = NEON }), -- the rotating beam
		kit:Ball(1.6, v(0, 15.2, 0), C.Red, { Material = NEON }),
	})
	local spin = RigKit.Motor(head, siren, at * CFrame.new(0, 13.6 * S, 0), "SpinSiren")
	spin:SetAttribute("Speed", 9)

	-- arms: the left waves, the right reaches down with the claw
	local shoulderL = at * CFrame.new(-5.4 * S, 2 * S, 0)
	local armL = kit:CylY(6, 1.6, v(-5.8, -1, 0), DARK, { Name = "ArmL" })
	RigKit.Weld(armL, kit:Ball(2.4, v(-5.8, -4.4, 0), TRIM, shiny))
	RigKit.Motor(root, armL, shoulderL, "Shoulder_L")

	local shoulderR = at * CFrame.new(5.4 * S, 2 * S, 0)
	local armR = kit:CylY(3, 1.6, v(5.6, 0.5, 0), DARK, { Name = "ArmR" })
	RigKit.Motor(root, armR, shoulderR, "Shoulder_R")
	-- telescoping arm from the shoulder down to the claw on the floor
	local handPos = v(5.6, -1, 0)
	local nozzlePos = def.Nozzle.Position
	local mid = (handPos + nozzlePos) / 2
	local len = (handPos - nozzlePos).Magnitude
	RigKit.Weld(root, kit:Cyl(len, 1.2, CFrame.lookAt(mid, nozzlePos) * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(190, 195, 210), { Material = METAL, Reflectance = 0.2 }))
	local nozzle = RigKit.Nozzle(kit, root, def, v(5, 1.6, 3), TRIM, { Material = METAL })
	for _, s in { -1, 1 } do -- claw fingers
		RigKit.Weld(nozzle, kit:Box(v(0.8, 2.2, 0.8), def.Nozzle * CFrame.new(s * 2.2, -0.9, -1) * CFrame.Angles(0, 0, s * 0.3), DARK))
	end
	RigKit.Weld(nozzle, kit:Box(v(4, 0.3, 0.3), def.Nozzle * CFrame.new(0, -0.5, -1.6), C.Red, { Material = NEON }))

	local model = RigKit.Finish(kit, root, def)
	model:SetAttribute("NoStomp", true) -- it hovers
	return model
end

return SecurityRobot
