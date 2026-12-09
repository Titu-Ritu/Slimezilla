--[[
	RigKit — shared plumbing for Guardian rigs (every Behavior module uses it).

	A Guardian rig is one invisible HumanoidRootPart box (the only collider,
	hovering HipHeight above the floor) plus welded / motored visual parts.
	Motor names the client animates (GuardianController): Hip_L, Hip_R,
	Shoulder_L, Shoulder_R, Neck. Any motor named "Spin..." is spun around its
	Y axis by the client (rotors, swirls).
	Required parts: "Head" (name tag sits on it) and "Nozzle" (the catch point,
	with an invisible "Suction" ball the client streams suction particles into).

	RigKit.Define(spec) turns a few numbers (in build units, times Scale) into
	the fields GuardianAI reads: Scale, HipHeight, RootSize, RootHeight,
	AgentRadius, AgentHeight, NozzleOffset, EyeHeight.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local ModelKit = require(Shared.ModelKit)
local Palette = require(Shared.Palette)

local N = Palette.Neutral

local RigKit = {}

-- spec: { Scale, HipHeight, RootSize, AgentRadius, AgentHeight, Nozzle (CFrame, build units), EyeHeight? }
function RigKit.Define(spec)
	local S = spec.Scale or 1
	local def = {
		Scale = S,
		HipHeight = spec.HipHeight * S,
		RootSize = spec.RootSize * S,
		AgentRadius = spec.AgentRadius * S,
		AgentHeight = spec.AgentHeight * S,
		Nozzle = spec.Nozzle, -- build units (Build() uses it)
		NozzleOffset = CFrame.new(spec.Nozzle.Position * S),
		EyeHeight = (spec.EyeHeight or 6) * S,
	}
	def.RootHeight = def.HipHeight + def.RootSize.Y / 2
	return def
end

function RigKit.Motor(root: BasePart, part: BasePart, jointWorld: CFrame, name: string)
	local m = Instance.new("Motor6D")
	m.Name = name
	m.Part0 = root
	m.Part1 = part
	m.C0 = root.CFrame:ToObjectSpace(jointWorld)
	m.C1 = part.CFrame:ToObjectSpace(jointWorld)
	m.Parent = root
	return m
end

function RigKit.Weld(a: BasePart, b: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = a
	w.Part1 = b
	w.Parent = b
end

-- weld a list of parts to one parent part
function RigKit.WeldAll(parent: BasePart, parts: { BasePart })
	for _, p in parts do
		RigKit.Weld(parent, p)
	end
end

-- Start a rig: the kit (positions relative to the root centre, scaled by def.Scale) + the root
function RigKit.Begin(name: string, def, at: CFrame)
	local kit = ModelKit.new(name, def.Scale, false, at)
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = def.RootSize
	root.CFrame = at
	root.Transparency = 1
	root.CanCollide = true
	root.CastShadow = false
	root.Parent = kit.Model
	return kit, root
end

-- The catch point: a visible "Nozzle" part (box by default) + the invisible "Suction" ball
function RigKit.Nozzle(kit, root: BasePart, def, size: Vector3, color: Color3, opts: any?)
	local nozzle = kit:Box(size, def.Nozzle, color, { Name = "Nozzle", Material = opts and opts.Material, Transparency = opts and opts.Transparency })
	RigKit.Weld(root, nozzle)
	local suction = kit:Ball(9, def.Nozzle * CFrame.new(0, 1, -2.5), N.White, { Transparency = 1, Name = "Suction", CastShadow = false })
	RigKit.Weld(nozzle, suction)
	return nozzle
end

-- Two dark eyes with sparkles (build units)
function RigKit.Eyes(kit, parent: BasePart, y: number, z: number, dx: number, r: number)
	for _, s in { -1, 1 } do
		RigKit.Weld(parent, kit:Ellipsoid(Vector3.new(r, r * 1.35, r * 0.5), Vector3.new(s * dx, y, z), N.Ink))
		RigKit.Weld(parent, kit:Ball(r * 0.4, Vector3.new(s * dx - r * 0.2, y + r * 0.3, z - r * 0.3), N.White, { Material = Enum.Material.Neon }))
	end
end

-- Finish: every visual part weightless + non-colliding, add the Humanoid
function RigKit.Finish(kit, root: BasePart, def): Model
	local model = kit.Model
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
	humanoid.HipHeight = def.HipHeight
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

return RigKit
