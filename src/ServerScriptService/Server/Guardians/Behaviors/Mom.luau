--[[
	Mom — the Bedroom Guardian. A big, friendly cartoon mom in a fluffy polka-dot
	robe, a bob haircut with a curler bun, pearl earrings and bunny slippers,
	pushing a shiny red canister vacuum.

	Build() returns a Humanoid rig the server drives with pathfinding:
	  HumanoidRootPart (invisible box)  — the only collider; it floats HipHeight
	                                      above the floor, so small slimes zip
	                                      right under her legs
	  Motor6Ds Hip_L, Hip_R, Shoulder_L, Shoulder_R, Neck — animated on clients
	  "Nozzle" part — the vacuum mouth (catch point + suction effects)
	  "Suction" part — invisible ball the client's suction particles stream into

	To swap in a real model, put it at ReplicatedStorage.Assets.Guardians.Mom with
	the same part/motor names (see README); everything else keeps working.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ModelKit = require(Shared.ModelKit)
local Palette = require(Shared.Palette)

local C, P, N = Palette.Candy, Palette.Pastel, Palette.Neutral
local FABRIC, NEON = Enum.Material.Fabric, Enum.Material.Neon

local Mom = {}

Mom.Scale = 1.5 -- how big she is (1 = the original size); everything below scales with it
local S = Mom.Scale

Mom.HipHeight = 8 * S
Mom.RootSize = Vector3.new(7, 10, 5) * S
Mom.RootHeight = Mom.HipHeight + Mom.RootSize.Y / 2 -- root centre above the floor
Mom.AgentRadius = 4.5 * S
Mom.AgentHeight = 26 * S
local NOZZLE = CFrame.new(0.5, -12.3, -8) -- nozzle in build units (before scaling)
Mom.NozzleOffset = CFrame.new(NOZZLE.Position * S) -- nozzle relative to the root

local SKIN = Color3.fromRGB(255, 214, 182)
local ROBE = Color3.fromRGB(255, 150, 195)
local HAIR = Color3.fromRGB(130, 82, 60)
local PJ = Color3.fromRGB(140, 200, 255)
local ROBE_DARK = Color3.fromRGB(240, 120, 175)
local SLIPPER = Color3.fromRGB(255, 245, 250)
local BLUSH = Color3.fromRGB(255, 150, 175)

local function v(x, y, z)
	return Vector3.new(x, y, z)
end

-- Joint parts so the client can swing them; everything else is welded
local function motor(root: BasePart, part: BasePart, jointWorld: CFrame, name: string)
	local m = Instance.new("Motor6D")
	m.Name = name
	m.Part0 = root
	m.Part1 = part
	m.C0 = root.CFrame:ToObjectSpace(jointWorld)
	m.C1 = part.CFrame:ToObjectSpace(jointWorld)
	m.Parent = root
end

local function weld(a: BasePart, b: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = a
	w.Part1 = b
	w.Parent = b
end

function Mom.Build(at: CFrame): Model
	local kit = ModelKit.new("Mom", S, false, at) -- positions below are relative to the root centre (scaled by S)
	local model = kit.Model
	local fab = { Material = FABRIC }

	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Mom.RootSize
	root.CFrame = at
	root.Transparency = 1
	root.CanCollide = true
	root.CastShadow = false
	root.Parent = model

	-- legs: polka-dot pyjama pants + bunny slippers, swing from the hips
	for _, side in { -1, 1 } do
		local x = side * 1.7
		local leg = kit:CylY(7.2, 2.6, v(x, -8.1, 0), PJ, { Material = FABRIC, Name = if side < 0 then "LegL" else "LegR" })
		local bits = {
			kit:CylY(0.9, 3, v(x, -11.1, 0), N.White, fab), -- cuff
			kit:Ellipsoid(v(3.3, 1.7, 4.8), v(x, -11.9, -0.7), SLIPPER, fab), -- bunny slipper
			kit:Ellipsoid(v(0.9, 2.6, 0.5), CFrame.new(x - 0.6, -10.4, -2) * CFrame.Angles(-0.35, 0, 0.2), SLIPPER, fab), -- ears
			kit:Ellipsoid(v(0.9, 2.6, 0.5), CFrame.new(x + 0.6, -10.4, -2) * CFrame.Angles(-0.35, 0, -0.2), SLIPPER, fab),
			kit:Ellipsoid(v(0.45, 1.8, 0.3), CFrame.new(x - 0.6, -10.4, -2.12) * CFrame.Angles(-0.35, 0, 0.2), BLUSH),
			kit:Ellipsoid(v(0.45, 1.8, 0.3), CFrame.new(x + 0.6, -10.4, -2.12) * CFrame.Angles(-0.35, 0, -0.2), BLUSH),
			kit:Ball(0.45, v(x - 0.55, -11.5, -2.95), N.Ink), -- bunny eyes + nose
			kit:Ball(0.45, v(x + 0.55, -11.5, -2.95), N.Ink),
			kit:Ball(0.4, v(x, -11.95, -3.1), C.Pink),
		}
		for _, d in { { -0.5, -6.5 }, { 0.6, -8.5 }, { -0.4, -10 } } do -- pyjama dots
			table.insert(bits, kit:Ellipsoid(v(0.7, 0.7, 0.3), v(x + d[1], d[2], -1.25), N.White))
		end
		for _, p in bits do
			weld(leg, p)
		end
		motor(root, leg, at * CFrame.new(x * S, -4.5 * S, 0), if side < 0 then "Hip_L" else "Hip_R")
	end

	-- fluffy polka-dot robe with a flared hem
	local body = kit:Ellipsoid(v(8.4, 11, 6.4), v(0, 0.5, 0), ROBE, { Material = FABRIC, Name = "Body" })
	local bodyBits = {
		kit:Ellipsoid(v(9.4, 4.5, 7.2), v(0, -3.4, 0.1), ROBE, fab), -- hem flare
		kit:Ellipsoid(v(9.5, 1, 7.3), v(0, -4.9, 0.1), N.White, fab), -- fluffy hem trim
		kit:Ellipsoid(v(8.7, 1.1, 6.7), v(0, -1, 0), N.White, fab), -- belt
		kit:Ellipsoid(v(1.6, 1.2, 0.8), CFrame.new(-0.9, -1, -3.25) * CFrame.Angles(0, 0, 0.3), N.White, fab), -- bow
		kit:Ellipsoid(v(1.6, 1.2, 0.8), CFrame.new(0.9, -1, -3.25) * CFrame.Angles(0, 0, -0.3), N.White, fab),
		kit:Ball(0.8, v(0, -1, -3.4), BLUSH),
		kit:Ellipsoid(v(0.6, 2.2, 0.4), CFrame.new(-0.5, -2.6, -3.1) * CFrame.Angles(0, 0, 0.2), N.White, fab), -- bow tails
		kit:Ellipsoid(v(0.6, 2.2, 0.4), CFrame.new(0.5, -2.6, -3.1) * CFrame.Angles(0, 0, -0.2), N.White, fab),
		kit:Ellipsoid(v(1.3, 4.4, 0.7), CFrame.new(-1.15, 3.4, -2.95) * CFrame.Angles(0, 0, -0.35), N.White, fab), -- collar
		kit:Ellipsoid(v(1.3, 4.4, 0.7), CFrame.new(1.15, 3.4, -2.95) * CFrame.Angles(0, 0, 0.35), N.White, fab),
		kit:Ellipsoid(v(2.4, 2, 0.6), v(2.4, -2.6, -3.15), ROBE_DARK, fab), -- pocket
		kit:Ellipsoid(v(1.2, 0.9, 0.4), CFrame.new(2.5, -1.6, -3.3) * CFrame.Angles(0, 0, 0.4), C.Yellow, fab), -- hanky
	}
	for _, d in { { -2.6, 2.2 }, { 2.3, 1.5 }, { -1.8, -3.4 }, { 0.6, -3.9 }, { -3.4, -0.2 }, { 3.3, 3 } } do
		table.insert(bodyBits, kit:Ellipsoid(v(0.9, 0.9, 0.4), v(d[1], d[2], -2.9 + math.abs(d[1]) * 0.12), N.White))
	end
	weld(root, body)
	for _, p in bodyBits do
		weld(body, p)
	end

	-- head: bob haircut, a bun with curlers, a headband, and a big happy face
	local head = kit:Ball(6.4, v(0, 9.2, 0), SKIN, { Name = "Head" })
	local headBits = {
		kit:Ellipsoid(v(7.1, 5.4, 7), v(0, 10.4, 0.6), HAIR), -- hair cap
		kit:Ellipsoid(v(2.6, 4.6, 3.6), v(-2.9, 8.6, 0.9), HAIR), -- bob sides
		kit:Ellipsoid(v(2.6, 4.6, 3.6), v(2.9, 8.6, 0.9), HAIR),
		kit:Ellipsoid(v(3.2, 1.6, 1.4), CFrame.new(-1.3, 11.6, -2.5) * CFrame.Angles(0, 0, 0.25), HAIR), -- bangs
		kit:Ellipsoid(v(3.2, 1.6, 1.4), CFrame.new(1.3, 11.6, -2.5) * CFrame.Angles(0, 0, -0.25), HAIR),
		kit:Ellipsoid(v(7.3, 1, 6.6), CFrame.new(0, 11.9, 0.3) * CFrame.Angles(0.25, 0, 0), C.Mint), -- headband
		kit:Ball(3.4, v(0, 13.8, 1.6), HAIR), -- bun
		kit:Cyl(2.6, 1.3, v(-1.8, 13.2, -0.4), C.Pink), -- curlers
		kit:Cyl(2.6, 1.3, v(0, 14.4, -0.6), P.Lilac),
		kit:Cyl(2.6, 1.3, v(1.8, 13.2, -0.4), C.Sky),
		-- face
		kit:Ellipsoid(v(1, 1.4, 0.5), v(-1.2, 9.6, -3.05), N.Ink), -- eyes
		kit:Ellipsoid(v(1, 1.4, 0.5), v(1.2, 9.6, -3.05), N.Ink),
		kit:Ball(0.4, v(-1.4, 10, -3.32), N.White, { Material = NEON }),
		kit:Ball(0.4, v(1.0, 10, -3.32), N.White, { Material = NEON }),
		kit:Box(v(0.7, 0.18, 0.2), CFrame.new(-1.9, 10.2, -2.9) * CFrame.Angles(0, 0.3, 0.6), N.Ink), -- lashes
		kit:Box(v(0.7, 0.18, 0.2), CFrame.new(1.9, 10.2, -2.9) * CFrame.Angles(0, -0.3, -0.6), N.Ink),
		kit:Ellipsoid(v(1.3, 0.35, 0.3), CFrame.new(-1.25, 11, -2.95) * CFrame.Angles(0, 0, -0.2), HAIR), -- eyebrows (happy arch)
		kit:Ellipsoid(v(1.3, 0.35, 0.3), CFrame.new(1.25, 11, -2.95) * CFrame.Angles(0, 0, 0.2), HAIR),
		kit:Ellipsoid(v(0.8, 0.6, 0.6), v(0, 8.95, -3.2), Palette.Darken(SKIN, 0.08)), -- nose
		kit:Ellipsoid(v(1.5, 0.75, 0.4), v(-2.1, 8.5, -2.75), BLUSH),
		kit:Ellipsoid(v(1.5, 0.75, 0.4), v(2.1, 8.5, -2.75), BLUSH),
		kit:Ellipsoid(v(1.1, 0.38, 0.35), CFrame.new(-0.4, 8.0, -3.02) * CFrame.Angles(0, 0, -0.3), Color3.fromRGB(170, 50, 80)), -- smile (two tilted halves = a curve)
		kit:Ellipsoid(v(1.1, 0.38, 0.35), CFrame.new(0.4, 8.0, -3.02) * CFrame.Angles(0, 0, 0.3), Color3.fromRGB(170, 50, 80)),
		kit:Ball(0.9, v(-3.25, 8.7, 0), SKIN), -- ears + pearl earrings
		kit:Ball(0.9, v(3.25, 8.7, 0), SKIN),
		kit:Ball(0.6, v(-3.35, 7.9, -0.1), N.White, { Reflectance = 0.3 }),
		kit:Ball(0.6, v(3.35, 7.9, -0.1), N.White, { Reflectance = 0.3 }),
	}
	for _, p in headBits do
		weld(head, p)
	end
	motor(root, head, at * CFrame.new(0, 6 * S, 0), "Neck")

	-- arms: the left swings freely, the right holds the vacuum wand forward
	local shoulderL = at * CFrame.new(-4.1 * S, 4 * S, 0)
	local armL = kit:Ellipsoid(v(2.3, 7, 2.3), CFrame.new(-4.5, 0.6, 0) * CFrame.Angles(0, 0, -0.12), ROBE, { Material = FABRIC, Name = "ArmL" })
	weld(armL, kit:Ball(2.6, v(-4.85, -2.1, 0), N.White, fab)) -- fluffy cuff
	weld(armL, kit:Ball(2.1, v(-4.95, -3.1, 0), SKIN))
	motor(root, armL, shoulderL, "Shoulder_L")

	local shoulderR = at * CFrame.new(4.1 * S, 4 * S, 0)
	local armLocal = CFrame.new(4.1, 4, 0) * CFrame.Angles(math.rad(50), 0, 0)
	local armR = kit:Ellipsoid(v(2.3, 7, 2.3), armLocal * CFrame.new(0, -3.3, 0), ROBE, { Material = FABRIC, Name = "ArmR" })
	local handPos = (armLocal * CFrame.new(0, -6.6, 0)).Position
	weld(armR, kit:Ball(2.6, (armLocal * CFrame.new(0, -5.6, 0)).Position, N.White, fab))
	weld(armR, kit:Ball(2.1, handPos, SKIN))
	motor(root, armR, shoulderR, "Shoulder_R")

	-- the vacuum: a shiny red canister on wheels, a ribbed hose, wand and nozzle
	local canister = kit:Ellipsoid(v(5, 4.4, 6.5), v(3.8, -10.8, 3), C.Red, { Reflectance = 0.12, Name = "Vacuum" })
	local vacBits = {
		kit:Cyl(0.9, 2.1, v(1.4, -12, 4.6), N.Ink), -- wheels
		kit:Cyl(0.9, 2.1, v(6.2, -12, 4.6), N.Ink),
		kit:Cyl(0.95, 1, v(1.4, -12, 4.6), Color3.fromRGB(210, 210, 225)),
		kit:Cyl(0.95, 1, v(6.2, -12, 4.6), Color3.fromRGB(210, 210, 225)),
		kit:Ball(1.4, v(3.8, -12.3, 0.4), N.Ink), -- front caster
		kit:Ellipsoid(v(5.1, 1.1, 6.6), v(3.8, -10.4, 3), N.White), -- stripe
		kit:Ellipsoid(v(2.8, 1.3, 3.6), v(3.8, -8.6, 3.2), Palette.Darken(C.Red, 0.15)), -- lid
		kit:CylZ(2.8, 0.6, v(3.8, -7.6, 3.2), N.Ink), -- carry handle
		kit:CylY(0.3, 0.9, v(3.8, -8, 5.2), C.Lime, { Material = NEON }), -- power light
		kit:Ellipsoid(v(1.6, 1.6, 0.5), v(3.8, -10.6, 6.25), C.Yellow), -- cute sticker
	}
	weld(root, canister)
	for _, p in vacBits do
		weld(canister, p)
	end
	-- ribbed hose: alternating grey beads from the canister to the hand
	local hoseStart = v(3.4, -9.4, 0.2)
	for i = 1, 7 do
		local t = i / 8
		local p = hoseStart:Lerp(handPos, t) + v(0, math.sin(t * math.pi) * -1.5, 0)
		weld(canister, kit:Ball(1.25, p, if i % 2 == 0 then Color3.fromRGB(150, 150, 170) else Color3.fromRGB(175, 175, 195)))
	end
	-- wand from the hand to the nozzle
	local nozzlePos = NOZZLE.Position
	local mid = (handPos + nozzlePos) / 2
	local len = (handPos - nozzlePos).Magnitude
	local wand = kit:Cyl(len, 0.9, CFrame.lookAt(mid, nozzlePos) * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(200, 200, 215), { Reflectance = 0.25 })
	weld(root, wand)
	local nozzle = kit:Box(v(6, 1.3, 2.4), NOZZLE, Color3.fromRGB(70, 70, 90), { Name = "Nozzle" })
	weld(root, nozzle)
	weld(nozzle, kit:Cyl(6, 1.3, NOZZLE * CFrame.new(0, 0, 1.2), Color3.fromRGB(70, 70, 90))) -- rounded back
	weld(nozzle, kit:Box(v(5.6, 0.3, 0.3), NOZZLE * CFrame.new(0, -0.4, -1.25), C.Sky, { Material = NEON }))
	weld(nozzle, kit:Box(v(5.8, 0.4, 0.5), NOZZLE * CFrame.new(0, -0.75, -0.6), Color3.fromRGB(240, 200, 120))) -- bristles
	-- invisible ball the client's suction particles stream into
	local suction = kit:Ball(9, NOZZLE * CFrame.new(0, 1, -2.5), N.White, { Transparency = 1, Name = "Suction", CastShadow = false })
	weld(nozzle, suction)

	-- every visual part: weightless and non-colliding (only the root collides)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d ~= root then
			d.Anchored = false
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
		end
	end

	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R15
	humanoid.AutomaticScalingEnabled = false
	humanoid.HipHeight = Mom.HipHeight
	humanoid.RequiresNeck = false
	humanoid.BreakJointsOnDeath = false
	humanoid.MaxHealth = math.huge
	humanoid.Health = math.huge
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.Parent = model

	model.PrimaryPart = root
	return model
end

return Mom
