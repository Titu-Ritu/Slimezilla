--[[
	MeshRig — builds a Guardian from a detailed 3D model (AI-generated meshes,
	split into body parts) instead of the simple shape-built version.

	Each Guardian's model is a published asset (AssetId below), loaded once with
	InsertService. A copy can also sit in ServerStorage.GuardianMeshes.<Behavior>
	(used first, so Studio doesn't need to download it). If neither works the
	Behavior's own Build() is used, so the game never breaks.

	The model is turned to face forward (Yaw), scaled to Height, stood on the
	floor (or hung under the root for flyers), and rigged with the same joints the
	client animates (GuardianController):
	  Waist        root -> body (leans + bobs when running)
	  Neck         body -> head
	  Shoulder_L   body -> the free arm (reaches for you)
	  Shoulder_R   body -> the arm holding the tool
	  Hip_L/Hip_R  root -> legs (front legs for four-legged ones)
	  HipB_L/HipB_R root -> back legs
	  Tail         body -> tail
	  Spin...      spinning parts (wheels around X, rotors around Y)
	Plus the parts the game needs: "Head" (name tag), "Nozzle" (catch point),
	"Suction" (vacuum particles).
]]

local InsertService = game:GetService("InsertService")
local ServerStorage = game:GetService("ServerStorage")

local RigKit = require(script.Parent.RigKit)

local MeshRig = {}

local PI = math.pi

-- Roles: Body, Head, Arm, Leg, LegBack, Tail, Tool, Wheel, Rotor, TailRotor, Ring, Weld
MeshRig.Specs = {
	Mom = {
		AssetId = 139205030318936,
		Yaw = PI,
		Height = 36,
		Parts = {
			torso = "Body", head = "Head", ["left arm"] = "Arm", ["right arm"] = "Arm",
			["left leg"] = "Leg", ["right leg"] = "Leg", ["vacuum cleaner"] = "Tool",
		},
		NozzleAtTool = true, -- the vacuum's floor head is the catch point
	},
	ChefDad = {
		AssetId = 116404684720699,
		Yaw = PI,
		Height = 40,
		Parts = {
			torso = "Body", head = "Head", ["left arm"] = "Arm", ["right arm"] = "Arm",
			["left leg"] = "Leg", ["right leg"] = "Leg", ["giant spatula"] = "Tool",
		},
	},
	GarbageTruck = {
		AssetId = 77962420179465,
		Yaw = PI * 3 / 4, -- this model sits at 45°
		Height = 24,
		Parts = {
			body = "Body", ["front left wheel"] = "Wheel", ["front right wheel"] = "Wheel",
			["back left wheel"] = "Wheel", ["back right wheel"] = "Wheel", ["grabber arm"] = "Tool",
		},
		NoStomp = true,
	},
	Helicopter = {
		AssetId = 70685330143811,
		Yaw = PI,
		Height = 26,
		Flying = true, -- hangs under the (high) root instead of standing on the floor
		Parts = {
			body = "Body", ["main rotor"] = "Rotor", ["tail rotor"] = "TailRotor",
			["landing skids"] = "Weld", ["hanging net"] = "Weld",
		},
		NoStomp = true,
	},
	BigDog = {
		AssetId = 138840256282966,
		Yaw = 0,
		Height = 26,
		Parts = {
			body = "Body", head = "Head", ["front left leg"] = "Leg", ["front right leg"] = "Leg",
			["back left leg"] = "LegBack", ["back right leg"] = "LegBack", tail = "Tail",
		},
	},
	SecurityRobot = {
		AssetId = 117229648404276,
		Yaw = 0,
		Height = 40,
		Parts = {
			torso = "Body", head = "Head", ["left arm"] = "Arm", ["right arm"] = "Arm",
			["left leg"] = "Leg", ["right leg"] = "Leg", flashlight = "Tool",
		},
	},
	MascotBear = {
		AssetId = 129953394582879,
		Yaw = PI / 2,
		Height = 44,
		Parts = {
			torso = "Body", head = "Head", ["left arm"] = "Arm", ["right arm"] = "Arm",
			["left leg"] = "Leg", ["right leg"] = "Leg", ["butterfly net"] = "Tool",
		},
	},
	MamaTRex = {
		AssetId = 121165492574921,
		Yaw = PI / 2,
		Height = 40,
		Parts = {
			body = "Body", head = "Head", ["left arm"] = "Arm", ["right arm"] = "Arm",
			["left leg"] = "Leg", ["right leg"] = "Leg", tail = "Tail",
		},
	},
	GingerbreadGiant = {
		AssetId = 108247215422089,
		Yaw = PI,
		Height = 44,
		Parts = {
			torso = "Body", head = "Head", ["left arm"] = "Arm", ["right arm"] = "Arm",
			["left leg"] = "Leg", ["right leg"] = "Leg", ["candy cane"] = "Tool",
		},
	},
	BlackHole = {
		AssetId = 87212447613269,
		Yaw = PI / 2,
		Height = 28,
		Flying = true,
		Parts = { core = "Body", ["accretion disk"] = "Ring", ["outer ring"] = "Ring" },
		NoStomp = true,
	},
}

local cache: { [string]: Model | false } = {}

local function template(name: string, spec): Model?
	if cache[name] ~= nil then
		return cache[name] or nil
	end
	local found: Model? = nil
	local folder = ServerStorage:FindFirstChild("GuardianMeshes")
	local local_ = folder and folder:FindFirstChild(name)
	if local_ and local_:IsA("Model") then
		found = local_
	elseif spec.AssetId then
		local ok, asset = pcall(InsertService.LoadAsset, InsertService, spec.AssetId)
		if ok and asset then
			found = asset:FindFirstChildWhichIsA("Model") or asset
		else
			warn("MeshRig: couldn't load the " .. name .. " model (" .. tostring(asset) .. "), using the simple one")
		end
	end
	cache[name] = found or false
	return found
end

-- Axis-aligned box of a part in `frame` space
local function boxIn(frame: CFrame, p: BasePart): (Vector3, Vector3)
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	local h = p.Size / 2
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local c = frame:PointToObjectSpace(p.CFrame:PointToWorldSpace(Vector3.new(h.X * sx, h.Y * sy, h.Z * sz)))
				lo, hi = lo:Min(c), hi:Max(c)
			end
		end
	end
	return lo, hi
end

local function boxOf(frame: CFrame, parts: { BasePart }): (Vector3, Vector3)
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, p in parts do
		local a, b = boxIn(frame, p)
		lo, hi = lo:Min(a), hi:Max(b)
	end
	return lo, hi
end

-- The generated models often stand a bit turned (~40°), which made arms and legs
-- swing across the body. Line the model's left/right parts up with X so it faces
-- straight ahead: returns the extra turn to add to spec.Yaw.
local PAIRS = { { "left arm", "right arm" }, { "left leg", "right leg" }, { "front left leg", "front right leg" }, { "back left leg", "back right leg" } }
local function squareUp(src: Instance, yaw: number): number
	local function at(name: string): Vector3?
		local c = src:FindFirstChild(name, false)
		if not c then
			for _, ch in src:GetChildren() do
				if string.lower(ch.Name) == name then
					c = ch
				end
			end
		end
		local p = c and (if c:IsA("BasePart") then c else c:FindFirstChildWhichIsA("BasePart", true))
		return p and CFrame.Angles(0, yaw, 0):PointToWorldSpace(p.Position)
	end
	local sum: Vector3? = nil
	for _, n in PAIRS do
		local l, r = at(n[1]), at(n[2])
		if l and r then
			local v = Vector3.new(r.X - l.X, 0, r.Z - l.Z)
			if sum and v:Dot(sum) < 0 then
				v = -v -- some models have their legs' names swapped
			end
			sum = (sum or Vector3.zero) + v
		end
	end
	if not sum or sum.Magnitude < 0.1 then
		return 0
	end
	return math.atan2(sum.Z, sum.X)
end

-- Build a rigged Guardian from its mesh model, or nil if it has none / can't load
function MeshRig.Build(behaviorName: string, def, at: CFrame): Model?
	local spec = MeshRig.Specs[behaviorName]
	if not spec then
		return nil
	end
	local tpl = template(behaviorName, spec)
	if not tpl then
		return nil
	end
	local src = tpl:Clone()

	-- gather the named body parts (each is a Model with one MeshPart, or a MeshPart)
	local roles = {} -- { { Part, Role, Name } }
	for _, child in src:GetChildren() do
		local role = spec.Parts[string.lower(child.Name)]
		local part = if child:IsA("BasePart") then child else child:FindFirstChildWhichIsA("BasePart", true)
		if role and part then
			table.insert(roles, { Part = part, Role = role, Name = child.Name })
		end
	end
	if #roles == 0 then
		warn("MeshRig: " .. behaviorName .. " model has none of the expected parts")
		return nil
	end
	local all = {}
	for _, r in roles do
		table.insert(all, r.Part)
	end

	-- 1) scale + turn it so it faces -Z, centred on the origin, in "root space"
	local lo, hi = boxOf(CFrame.identity, all)
	local scale = spec.Height / math.max(hi.Y - lo.Y, 0.01)
	local centre = (lo + hi) / 2
	local turn = CFrame.Angles(0, (spec.Yaw or 0) + squareUp(src, spec.Yaw or 0), 0)
	for _, p in all do
		local rel = p.CFrame - centre
		p.CFrame = turn * (CFrame.new(rel.Position * scale) * rel.Rotation)
		p.Size *= scale
	end
	lo, hi = boxOf(CFrame.identity, all)
	-- stand on the floor (root centre is RootHeight above it), or hang under the root
	local bottom = if spec.Flying then -def.RootSize.Y / 2 - 1 else -def.RootHeight
	local shift = Vector3.new(-(lo.X + hi.X) / 2, bottom - lo.Y, -(lo.Z + hi.Z) / 2)
	for _, p in all do
		p.CFrame += shift
	end

	-- 2) the rig: invisible root + parts moved into place around `at`
	local model = Instance.new("Model")
	model.Name = behaviorName
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = def.RootSize
	root.CFrame = at
	root.Transparency = 1
	root.CanCollide = true
	root.CastShadow = false
	root.Parent = model
	for _, p in all do
		p.CFrame = at * p.CFrame
		p.Anchored = false
		p.Parent = model
	end
	src:Destroy()

	local function rootBox(p: BasePart)
		return boxIn(at, p)
	end
	local function joint(localPos: Vector3): CFrame
		return at * CFrame.new(localPos)
	end

	-- find the body first (everything hangs off it)
	local body: BasePart? = nil
	for _, r in roles do
		if r.Role == "Body" then
			body = r.Part
		end
	end
	body = body or roles[1].Part
	local bLo, bHi = rootBox(body)
	local bodyCentre = (bLo + bHi) / 2
	body.Name = "Body"
	RigKit.Motor(root, body, joint(Vector3.new(bodyCentre.X, bLo.Y, bodyCentre.Z)), "Waist")

	-- the tool goes with whichever arm is closest to it
	local tool: BasePart? = nil
	for _, r in roles do
		if r.Role == "Tool" then
			tool = r.Part
		end
	end
	local toolArm: BasePart? = nil
	if tool then
		local best = math.huge
		for _, r in roles do
			if r.Role == "Arm" then
				local d = (r.Part.Position - tool.Position).Magnitude
				if d < best then
					best, toolArm = d, r.Part
				end
			end
		end
	end

	local head: BasePart? = nil
	local spins = 0
	for _, r in roles do
		local p = r.Part
		local lo2, hi2 = rootBox(p)
		local c = (lo2 + hi2) / 2
		if r.Role == "Head" then
			p.Name = "Head"
			head = p
			RigKit.Motor(body, p, joint(Vector3.new(c.X, lo2.Y + (hi2.Y - lo2.Y) * 0.1, c.Z)), "Neck")
		elseif r.Role == "Arm" then
			-- the tool arm is "R"; without a tool, go by side
			local holdsTool = if tool then p == toolArm else c.X >= bodyCentre.X
			p.Name = if holdsTool then "ArmR" else "ArmL"
			-- the shoulder is where the arm meets the body: its inner top edge, not the
			-- middle of the arm (rotating around the middle made it poke out sideways)
			local shoulderX = math.clamp(bodyCentre.X, lo2.X, hi2.X)
			shoulderX = shoulderX + (c.X - shoulderX) * 0.25
			RigKit.Motor(body, p, joint(Vector3.new(shoulderX, hi2.Y - (hi2.Y - lo2.Y) * 0.08, c.Z)), if holdsTool then "Shoulder_R" else "Shoulder_L")
		elseif r.Role == "Leg" or r.Role == "LegBack" then
			local front = r.Role == "Leg"
			local side = if c.X < bodyCentre.X then "_L" else "_R"
			p.Name = (if front then "Leg" else "LegB") .. side
			RigKit.Motor(root, p, joint(Vector3.new(c.X, hi2.Y - (hi2.Y - lo2.Y) * 0.08, c.Z)), (if front then "Hip" else "HipB") .. side)
		elseif r.Role == "Tail" then
			-- pivot at the end nearest the body
			local pivot = Vector3.new(
				math.clamp(bodyCentre.X, lo2.X, hi2.X),
				math.clamp(bodyCentre.Y, lo2.Y, hi2.Y),
				math.clamp(bodyCentre.Z, lo2.Z, hi2.Z)
			)
			p.Name = "Tail"
			RigKit.Motor(body, p, joint(pivot), "Tail")
		elseif r.Role == "Wheel" or r.Role == "Rotor" or r.Role == "TailRotor" or r.Role == "Ring" then
			spins += 1
			local m = RigKit.Motor(body, p, joint(c), "Spin" .. r.Role .. spins)
			if r.Role == "Wheel" then
				m:SetAttribute("Axis", "X")
				m:SetAttribute("Speed", 9)
			elseif r.Role == "TailRotor" then
				m:SetAttribute("Axis", "X")
				m:SetAttribute("Speed", 30)
			elseif r.Role == "Rotor" then
				m:SetAttribute("Speed", 22)
			else
				m:SetAttribute("Speed", if spins % 2 == 0 then -2 else 3)
			end
		elseif r.Role == "Tool" then
			p.Name = "Tool"
			RigKit.Weld(toolArm or body, p)
		else
			RigKit.Weld(body, p)
		end
	end

	-- a name-tag anchor for Guardians without a head (vehicles, the black hole)
	if not head then
		local tag = Instance.new("Part")
		tag.Name = "Head"
		tag.Size = Vector3.one
		tag.Transparency = 1
		tag.CFrame = joint(Vector3.new(bodyCentre.X, bHi.Y - 0.5, bodyCentre.Z))
		tag.Parent = model
		RigKit.Weld(body, tag)
	end

	-- catch point: the tool's lowest point (vacuum head), else the floor in front of / under it
	local lo3, hi3 = boxOf(at, all)
	local floorY = -def.RootHeight + 0.6
	local nozzlePos
	if spec.NozzleAtTool and tool then
		local tLo, tHi = rootBox(tool)
		nozzlePos = Vector3.new((tLo.X + tHi.X) / 2, math.max(tLo.Y + 0.6, floorY), tLo.Z)
	elseif spec.Flying then
		nozzlePos = Vector3.new(0, floorY, 0)
	else
		nozzlePos = Vector3.new(0, floorY, lo3.Z - 1)
	end
	local nozzle = Instance.new("Part")
	nozzle.Name = "Nozzle"
	nozzle.Size = Vector3.new(2, 1, 2)
	nozzle.Transparency = 1
	nozzle.CFrame = joint(nozzlePos)
	nozzle.Parent = model
	RigKit.Weld(if spec.NozzleAtTool and tool then tool else root, nozzle)
	local suction = Instance.new("Part")
	suction.Name = "Suction"
	suction.Shape = Enum.PartType.Ball
	suction.Size = Vector3.one * 9
	suction.Transparency = 1
	suction.CastShadow = false
	suction.CFrame = nozzle.CFrame * CFrame.new(0, 1, -2.5)
	suction.Parent = model
	RigKit.Weld(nozzle, suction)

	local kitLike = { Model = model }
	local out = RigKit.Finish(kitLike, root, def)
	if spec.NoStomp then
		out:SetAttribute("NoStomp", true)
	end
	if spec.Flying then
		out:SetAttribute("Flying", true) -- client: hover bob + tilt instead of a truck's rumble
	end
	out:SetAttribute("MeshRig", true)
	return out
end

return MeshRig
