--[[
	RunawayVisualController (client) — makes runaway Treasures look alive.

	The server moves runaways ~15x a second. Here each client hides the server
	copy and draws a smooth local copy that glides after it, plus:
	  • little legs + googly eyes that pop out when it starts running
	  • a bouncy run cycle (bob, waddle, scurrying feet)
	  • a giggle + "Hehe!" when it gets startled, "Phew!" when it's tired
	  • dust puffs from its feet while running

	Model attributes from the server: Runaway, RunState (Idle/Fleeing/Tired/Caught).
	API: RunawayVisualController.GetDisplayCFrame(model) -> where it's drawn
	(TreasureController uses this so the glow follows it).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

local ANIM_RANGE = 260
local INK = Color3.fromRGB(40, 30, 60)
local WHITE = Color3.new(1, 1, 1)

local RunawayVisualController = {}

local Effects
local SlimeVisual
local folder: Folder
local runners = {} -- [model] = state

local function part(name: string, color: Color3, ball: boolean?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = if ball then Enum.PartType.Ball else Enum.PartType.Cylinder
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.Color = color
	return p
end

local function setOriginalHidden(model: Model, hidden: boolean)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "Hitbox" then
			d.LocalTransparencyModifier = if hidden then 1 else 0
		elseif d:IsA("SurfaceGui") then
			d.Enabled = not hidden
		end
	end
end

local function cleanup(model: Model)
	local r = runners[model]
	if r then
		runners[model] = nil
		r.Folder:Destroy()
	end
end

local function onStateChanged(r)
	local state = r.Model:GetAttribute("RunState")
	local pos = r.Display.Position + Vector3.new(0, r.Height + 1.5, 0)
	local near = (pos - Camera.CFrame.Position).Magnitude < 90
	if state == "Fleeing" and r.State == "Idle" then
		Effects.PlaySound("Giggle", pos, 1)
		Effects.Dust(r.Display.Position, r.Size, 6)
		if near then
			Effects.PopText(pos, "Hehe!", Color3.fromRGB(110, 190, 255), 0.8)
		end
	elseif state == "Tired" and near then
		Effects.PopText(pos, "Phew... 😮‍💨", Color3.fromRGB(200, 220, 255), 0.75)
	end
	r.State = state
end

local function register(model: Model)
	if runners[model] or not model:GetAttribute("Runaway") or not model:IsDescendantOf(workspace) then
		return
	end
	local pivot = model:GetPivot()
	local size = model:GetAttribute("PhysicalSize") or 2

	-- local copy we can move smoothly every frame
	local copyFolder = Instance.new("Folder")
	copyFolder.Name = "Runaway_" .. model.Name
	local parts, offsets = {}, {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "Hitbox" then
			local c = d:Clone()
			c:ClearAllChildren()
			for _, child in d:GetChildren() do
				if child:IsA("DataModelMesh") or child:IsA("SurfaceGui") or child:IsA("Decal") then
					child:Clone().Parent = c
				end
			end
			c.Anchored = true
			c.CanCollide = false
			c.CanQuery = false
			c.CanTouch = false
			c.LocalTransparencyModifier = 0
			c.Parent = copyFolder
			table.insert(parts, c)
			table.insert(offsets, pivot:ToObjectSpace(d.CFrame))
		end
	end

	-- stubby legs, round feet, googly eyes (hidden until it runs)
	local legW = math.clamp(size * 0.13, 0.18, 1.2)
	local legs = {}
	for i, side in { -1, 1 } do
		local leg = part("Leg" .. i, Color3.fromRGB(255, 200, 80))
		local foot = part("Foot" .. i, Color3.fromRGB(255, 140, 60), true)
		leg.Parent = copyFolder
		foot.Parent = copyFolder
		legs[i] = { Leg = leg, Foot = foot, Side = side }
	end
	local eyes = {}
	for i, side in { -1, 1 } do
		local white = part("EyeWhite" .. i, WHITE, true)
		local pupil = part("Pupil" .. i, INK, true)
		white.Parent = copyFolder
		pupil.Parent = copyFolder
		eyes[i] = { White = white, Pupil = pupil, Side = side }
	end

	copyFolder.Parent = folder
	setOriginalHidden(model, true)

	local _, ext = model:GetBoundingBox()
	local r = {
		Model = model,
		Folder = copyFolder,
		Parts = parts,
		Offsets = offsets,
		Legs = legs,
		Eyes = eyes,
		LegW = legW,
		Size = size,
		Height = ext.Y,
		Depth = ext.Z,
		Width = ext.X,
		Display = pivot,
		LegOut = 0, -- 0 = tucked away, 1 = fully out
		Phase = math.random() * 10,
		LastPos = pivot.Position,
		Speed = 0,
		DustT = 0,
		State = model:GetAttribute("RunState") or "Idle",
	}
	runners[model] = r

	model:GetAttributeChangedSignal("RunState"):Connect(function()
		if runners[model] then
			onStateChanged(r)
		end
	end)
	model.AncestryChanged:Connect(function()
		if not model:IsDescendantOf(workspace) then
			cleanup(model)
		end
	end)
end

local bulkParts, bulkCFrames = {}, {}

local function push(p: BasePart, cf: CFrame)
	table.insert(bulkParts, p)
	table.insert(bulkCFrames, cf)
end

local function step(dt: number)
	table.clear(bulkParts)
	table.clear(bulkCFrames)
	local now = os.clock()
	local camPos = Camera.CFrame.Position
	for model, r in runners do
		if model:GetAttribute("AbsorbedBy") or SlimeVisual.IsAbsorbing(model) then
			cleanup(model) -- the slurp animation takes over
			continue
		end
		local target = model:GetPivot()
		if (target.Position - camPos).Magnitude > ANIM_RANGE then
			continue
		end
		-- glide after the server position (snap if it jumped far)
		if (target.Position - r.Display.Position).Magnitude > 20 then
			r.Display = target
		else
			r.Display = r.Display:Lerp(target, 1 - math.exp(-14 * dt))
		end
		local moved = (r.Display.Position - r.LastPos).Magnitude / math.max(dt, 1e-3)
		r.LastPos = r.Display.Position
		r.Speed += (moved - r.Speed) * math.min(1, dt * 10)

		local running = r.State ~= "Idle"
		r.LegOut += ((if running then 1 else 0) - r.LegOut) * math.min(1, dt * 10)
		local legLen = r.Size * 0.35 * r.LegOut
		local cycle = now * (if r.State == "Caught" then 30 elseif r.State == "Tired" then 9 else 18) -- caught: legs kick, trying to get away + r.Phase
		local runAmt = math.clamp(r.Speed / 8, 0, 1) * r.LegOut

		-- body: lifted onto its legs, bobbing and waddling
		local bob = math.abs(math.sin(cycle)) * r.Size * 0.12 * runAmt
		local body = r.Display * CFrame.new(0, legLen + bob, 0) * CFrame.Angles(0, 0, math.sin(cycle) * 0.12 * runAmt)
		for i, p in r.Parts do
			push(p, body * r.Offsets[i])
		end

		-- legs swing from the hips, feet patter
		for _, l in r.Legs do
			local visible = r.LegOut > 0.05
			l.Leg.Transparency = if visible then 0 else 1
			l.Foot.Transparency = if visible then 0 else 1
			if visible then
				local swing = math.sin(cycle + (if l.Side < 0 then 0 else math.pi)) * 0.8 * runAmt
				local hip = r.Display * CFrame.new(l.Side * r.Width * 0.22, legLen + bob, 0) * CFrame.Angles(swing, 0, 0)
				l.Leg.Size = Vector3.new(math.max(legLen, 0.05), r.LegW, r.LegW)
				push(l.Leg, hip * CFrame.new(0, -legLen / 2, 0) * CFrame.Angles(0, 0, math.pi / 2))
				l.Foot.Size = Vector3.one * r.LegW * 1.7
				push(l.Foot, hip * CFrame.new(0, -legLen, -r.LegW * 0.3))
			end
		end

		-- googly eyes on the front, pupils jiggling
		for _, e in r.Eyes do
			local visible = r.LegOut > 0.3
			e.White.Transparency = if visible then 0 else 1
			e.Pupil.Transparency = if visible then 0 else 1
			if visible then
				local eyeSize = math.clamp(r.Size * 0.22, 0.25, 2) * r.LegOut
				local eyeCF = body * CFrame.new(e.Side * r.Width * 0.18, r.Height * 0.75, -r.Depth * 0.45)
				e.White.Size = Vector3.one * eyeSize
				push(e.White, eyeCF)
				e.Pupil.Size = Vector3.one * eyeSize * 0.5
				local jiggle = Vector3.new(math.sin(now * 23 + e.Side) * 0.12, math.cos(now * 19) * 0.12, 0) * eyeSize
				push(e.Pupil, eyeCF * CFrame.new(jiggle.X, jiggle.Y, -eyeSize * 0.32))
			end
		end

		-- dust from scurrying feet
		if runAmt > 0.5 then
			r.DustT -= dt
			if r.DustT <= 0 then
				r.DustT = 0.18
				Effects.Dust(r.Display.Position, r.Size * 0.5, 1)
			end
		end
	end
	if #bulkParts > 0 then
		workspace:BulkMoveTo(bulkParts, bulkCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- Where a runaway is drawn right now: its body (lifted onto its legs) and the
-- floor under it. nil if it isn't one we're drawing.
function RunawayVisualController.GetDisplayCFrame(model: Model): (CFrame?, CFrame?)
	local r = runners[model]
	if not r then
		return nil, nil
	end
	return r.Display * CFrame.new(0, r.Size * 0.35 * r.LegOut, 0), r.Display
end

function RunawayVisualController.Init(controllers)
	Effects = controllers.EffectsController
	SlimeVisual = controllers.SlimeVisualController
end

function RunawayVisualController.Start()
	folder = Instance.new("Folder")
	folder.Name = "Runaways"
	folder.Parent = Camera

	task.spawn(function()
		local worlds = workspace:WaitForChild("Worlds")
		worlds.DescendantAdded:Connect(function(d)
			if d:IsA("Model") and d:GetAttribute("Runaway") then
				task.defer(register, d)
			end
		end)
		for _, d in worlds:GetDescendants() do
			if d:IsA("Model") and d:GetAttribute("Runaway") then
				register(d)
			end
		end
	end)
	RunService.RenderStepped:Connect(step)
end

return RunawayVisualController
