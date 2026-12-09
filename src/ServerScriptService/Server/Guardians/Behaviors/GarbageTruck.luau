--[[
	GarbageTruck — the Town Guardian. A big green garbage truck with a happy
	windshield face, a spinning yellow beacon, and a front scoop (the "Nozzle")
	sweeping along the road.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Palette = require(Shared.Palette)
local RigKit = require(script.Parent.RigKit)

local C, N = Palette.Candy, Palette.Neutral
local NEON, METAL = Enum.Material.Neon, Enum.Material.Metal

local def = RigKit.Define({
	Scale = 1.8,
	HipHeight = 3,
	RootSize = Vector3.new(10, 9, 20),
	AgentRadius = 7,
	AgentHeight = 18,
	Nozzle = CFrame.new(0, -6.6, -14.6),
	EyeHeight = 4,
})

local BODY = Color3.fromRGB(80, 190, 110)
local DARK = Color3.fromRGB(55, 60, 80)

local function v(x, y, z)
	return Vector3.new(x, y, z)
end

local GarbageTruck = table.clone(def)

function GarbageTruck.Build(at: CFrame): Model
	local kit, root = RigKit.Begin("GarbageTruck", def, at)
	local S = def.Scale
	local shiny = { Reflectance = 0.12 }

	-- the big container on the back
	local container = kit:RoundedBox(v(10.4, 9.6, 14), v(0, 1.4, 3), BODY, 1.2, shiny)
	local body = table.remove(container, 1)
	body.Name = "Body"
	RigKit.Weld(root, body)
	local bits = container
	table.insert(bits, kit:Box(v(10.6, 1.2, 14.2), v(0, -1.8, 3), N.White)) -- stripe
	table.insert(bits, kit:Box(v(10.6, 1.2, 14.2), v(0, 4.6, 3), C.Yellow))
	table.insert(bits, kit:Box(v(9.4, 7, 0.8), v(0, 1.4, 10.3), DARK)) -- back hatch
	table.insert(bits, kit:Ellipsoid(v(4, 4, 0.4), v(-3, 0, 10.8), C.Yellow)) -- recycle badge
	table.insert(bits, kit:Box(v(11, 1.4, 21), v(0, -3.9, -1.5), DARK)) -- chassis
	-- the cab with a windshield face
	for _, p in kit:RoundedBox(v(10, 7.6, 6.4), v(0, -0.2, -7.6), C.Yellow, 1.4, shiny) do
		table.insert(bits, p)
	end
	table.insert(bits, kit:Box(v(8.4, 3.4, 0.4), v(0, 1.4, -10.85), Color3.fromRGB(190, 230, 255), { Reflectance = 0.3 })) -- windshield
	for _, s in { -1, 1 } do
		table.insert(bits, kit:Ellipsoid(v(1.6, 2, 0.4), v(s * 2, 1.4, -11.1), N.Ink)) -- eyes in the windshield
		table.insert(bits, kit:Ball(0.7, v(s * 2 - 0.3, 1.9, -11.3), N.White, { Material = NEON }))
		table.insert(bits, kit:Ball(1.6, v(s * 3.8, -2.2, -10.9), C.Yellow, { Material = NEON })) -- headlights
		table.insert(bits, kit:Box(v(0.4, 2.4, 1.8), v(s * 5.2, 1.6, -7.5), DARK)) -- mirrors
	end
	table.insert(bits, kit:Ellipsoid(v(4, 1, 0.4), v(0, -1.8, -10.95), DARK)) -- grille smile
	-- wheels
	for _, w in { { -5.2, -7 }, { 5.2, -7 }, { -5.2, 2 }, { 5.2, 2 }, { -5.2, 7 }, { 5.2, 7 } } do
		table.insert(bits, kit:Cyl(1.8, 4.6, v(w[1], -5.2, w[2]), N.Ink))
		table.insert(bits, kit:Cyl(1.9, 2, v(w[1], -5.2, w[2]), Color3.fromRGB(200, 205, 215), { Material = METAL }))
	end
	RigKit.WeldAll(body, bits)

	-- "Head" for the name tag: the cab roof
	local head = kit:Box(v(8, 0.8, 5), v(0, 3.9, -7.6), DARK, { Name = "Head" })
	RigKit.Weld(root, head)
	local beacon = kit:CylY(1.6, 1.8, v(0, 5.1, -7.6), C.Orange, { Material = NEON, Transparency = 0.15 })
	RigKit.Weld(beacon, kit:Box(v(2.4, 1, 0.4), v(0, 5.1, -8.2), N.White, { Material = NEON }))
	local spin = RigKit.Motor(head, beacon, at * CFrame.new(0, 5.1 * S, -7.6 * S), "SpinBeacon")
	spin:SetAttribute("Speed", 10)

	-- front lift forks reaching down to the scoop
	for _, s in { -1, 1 } do
		RigKit.Weld(root, kit:Box(v(0.8, 0.8, 4.6), CFrame.new(s * 3, -4.6, -12.2) * CFrame.Angles(0.3, 0, 0), Color3.fromRGB(190, 195, 210), { Material = METAL }))
	end
	local nozzle = RigKit.Nozzle(kit, root, def, v(9, 1, 3), Color3.fromRGB(190, 195, 210), { Material = METAL })
	RigKit.Weld(nozzle, kit:Box(v(9, 2.6, 0.5), def.Nozzle * CFrame.new(0, 1.2, 1.4), Color3.fromRGB(170, 175, 190), { Material = METAL }))
	RigKit.Weld(nozzle, kit:Box(v(8.6, 0.3, 0.3), def.Nozzle * CFrame.new(0, -0.3, -1.5), C.Yellow, { Material = NEON }))

	local model = RigKit.Finish(kit, root, def)
	model:SetAttribute("NoStomp", true) -- it drives
	return model
end

return GarbageTruck
