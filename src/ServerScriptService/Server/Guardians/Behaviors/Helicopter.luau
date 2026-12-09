--[[
	Helicopter — the City Guardian: the Slime Patrol Helicopter. A chubby
	police chopper with big friendly eyes in its bubble window, a spinning
	rotor, and a net on a long cable (the "Nozzle") skimming the street.
	It flies high, so rooftops and tunnels are your friends.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Palette = require(Shared.Palette)
local RigKit = require(script.Parent.RigKit)

local C, N = Palette.Candy, Palette.Neutral
local NEON, GLASS, METAL = Enum.Material.Neon, Enum.Material.Glass, Enum.Material.Metal

local def = RigKit.Define({
	Scale = 1.8,
	HipHeight = 18,
	RootSize = Vector3.new(9, 7, 14),
	AgentRadius = 6,
	AgentHeight = 30,
	Nozzle = CFrame.new(0, -20.6, -2),
	EyeHeight = 0,
})

local BODY = Color3.fromRGB(70, 120, 230)
local DARK = Color3.fromRGB(50, 55, 80)

local function v(x, y, z)
	return Vector3.new(x, y, z)
end

local Helicopter = table.clone(def)

function Helicopter.Build(at: CFrame): Model
	local kit, root = RigKit.Begin("Helicopter", def, at)
	local S = def.Scale
	local shiny = { Reflectance = 0.15 }

	local body = kit:Ellipsoid(v(9, 8, 14), v(0, 0, 0), BODY, { Name = "Body", Reflectance = 0.15 })
	RigKit.Weld(root, body)
	RigKit.WeldAll(body, {
		kit:Ellipsoid(v(9.2, 2, 14.2), v(0, -1.4, 0), N.White, shiny), -- stripe
		kit:Ellipsoid(v(3, 2.4, 0.6), v(-3.2, -0.6, -2), C.Yellow), -- star badge
		kit:Ellipsoid(v(10, 1, 4), v(0, -5.4, -1), DARK), -- skids
		kit:Box(v(0.8, 2.4, 0.8), v(-3.2, -4.2, -3), DARK),
		kit:Box(v(0.8, 2.4, 0.8), v(3.2, -4.2, -3), DARK),
		kit:Box(v(0.8, 2.4, 0.8), v(-3.2, -4.2, 2), DARK),
		kit:Box(v(0.8, 2.4, 0.8), v(3.2, -4.2, 2), DARK),
		kit:Ellipsoid(v(0.9, 0.9, 12), v(-4.4, -5.8, -0.5), DARK),
		kit:Ellipsoid(v(0.9, 0.9, 12), v(4.4, -5.8, -0.5), DARK),
		kit:CylZ(10, 2.4, v(0, 1, 10), BODY, shiny), -- tail boom
		kit:Box(v(0.6, 5, 3), v(0, 3.4, 15), BODY), -- tail fin
		kit:Ball(1.4, v(-2, 3, 15.4), C.Red, { Material = NEON }),
		kit:Ellipsoid(v(4, 1, 1.4), v(0, -1.2, -7), C.Red, { Material = NEON }), -- siren bar
	})
	-- the bubble window with a face
	local head = kit:Ellipsoid(v(7.6, 6, 6), v(0, 1, -5), Color3.fromRGB(190, 230, 255), { Name = "Head", Material = GLASS, Transparency = 0.15, Reflectance = 0.3 })
	RigKit.Weld(body, head)
	RigKit.Eyes(kit, head, 1.6, -7.7, 1.5, 1.5)
	RigKit.Weld(head, kit:Ellipsoid(v(2.2, 0.6, 0.4), v(0, -0.4, -7.8), DARK))
	-- spinning rotor + tail rotor
	local mast = kit:CylY(2, 1.2, v(0, 4.8, 0), DARK)
	RigKit.Weld(body, mast)
	local rotor = kit:Box(v(30, 0.4, 2), v(0, 5.9, 0), DARK)
	RigKit.Weld(rotor, kit:Box(v(2, 0.4, 30), v(0, 5.9, 0), DARK))
	RigKit.Weld(rotor, kit:CylY(1, 2.4, v(0, 6.2, 0), C.Yellow))
	local spin = RigKit.Motor(body, rotor, at * CFrame.new(0, 5.9 * S, 0), "SpinRotor")
	spin:SetAttribute("Speed", 22)

	-- the cable and the net on the street
	local hook = v(0, -6, -2)
	local nozzlePos = def.Nozzle.Position
	local mid = (hook + nozzlePos) / 2
	RigKit.Weld(root, kit:CylY((hook - nozzlePos).Magnitude, 0.4, CFrame.new(mid), DARK))
	local nozzle = RigKit.Nozzle(kit, root, def, v(6, 0.6, 6), C.Yellow, { Transparency = 1 })
	for i = 0, 9 do
		local a = i * math.pi / 5
		RigKit.Weld(nozzle, kit:Box(v(2.2, 0.5, 0.5), def.Nozzle * CFrame.new(math.cos(a) * 3.2, 0, math.sin(a) * 3.2) * CFrame.Angles(0, -a + math.pi / 2, 0), C.Yellow, { Material = METAL }))
	end
	RigKit.Weld(nozzle, kit:Ellipsoid(v(6.2, 4, 6.2), def.Nozzle * CFrame.new(0, 1.8, 0), N.White, { Transparency = 0.55 }))
	-- a searchlight beam toward the ground
	RigKit.Weld(body, kit:CylY(14, 6, CFrame.new(0, -12, -6) * CFrame.Angles(0.15, 0, 0), Color3.fromRGB(255, 250, 200), { Material = NEON, Transparency = 0.85, CastShadow = false }))

	local model = RigKit.Finish(kit, root, def)
	model:SetAttribute("NoStomp", true) -- it flies
	return model
end

return Helicopter
