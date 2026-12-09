--[[
	ModelKit — tiny toolkit for building stylized, rounded models from parts.

	Everything you pass in (positions and sizes) is multiplied by the kit's scale K,
	then placed relative to the kit's Origin. So a builder written at "1 stud" size
	can produce a 3-stud crayon or a 30-stud crayon with identical proportions.

	Ellipsoids use a SpecialMesh (MeshType Sphere), which renders as a smooth,
	non-uniform blob. Note: collisions for a SpecialMesh part are still its box,
	so collidable round furniture uses real Ball / Cylinder parts instead.
]]

local ModelKit = {}
ModelKit.__index = ModelKit

export type PartOptions = {
	Name: string?,
	Material: Enum.Material?,
	Transparency: number?,
	Reflectance: number?,
	Collide: boolean?,
	CastShadow: boolean?,
	Spawnable: boolean?, -- objects may spawn on top of this part
	Parent: Instance?,
}

function ModelKit.new(name: string, scale: number?, collide: boolean?, origin: CFrame?)
	local self = setmetatable({}, ModelKit)
	self.Model = Instance.new("Model")
	self.Model.Name = name
	self.K = scale or 1
	self.Collide = collide == true
	self.Origin = origin or CFrame.identity
	return self
end

local function toCFrame(v: Vector3 | CFrame): CFrame
	if typeof(v) == "Vector3" then
		return CFrame.new(v)
	end
	return v :: CFrame
end

-- Unit-space CFrame -> world CFrame (scaled, then offset by Origin)
function ModelKit:_world(cf: CFrame): CFrame
	return self.Origin * (CFrame.new(cf.Position * self.K) * cf.Rotation)
end

-- Tiny details (eyes, buttons, stripes) and see-through bits don't cast shadows:
-- nobody can see those shadows, and every shadow costs frame time on phones.
ModelKit.SHADOW_MIN = 1.2 -- studs

function ModelKit:_make(shape: Enum.PartType, size: Vector3, at: Vector3 | CFrame, color: Color3, opts: PartOptions?): Part
	local o: PartOptions = opts or {}
	local p = Instance.new("Part")
	p.Name = o.Name or "Part"
	p.Shape = shape
	p.Size = size * self.K
	p.CFrame = self:_world(toCFrame(at))
	p.Color = color
	p.Material = o.Material or Enum.Material.SmoothPlastic
	p.Transparency = o.Transparency or 0
	p.Reflectance = o.Reflectance or 0
	p.Anchored = true
	local collide = if o.Collide ~= nil then o.Collide else self.Collide
	p.CanCollide = collide
	p.CanQuery = collide
	p.CanTouch = false
	p.CastShadow = o.CastShadow ~= false and p.Transparency < 0.5
		and math.max(p.Size.X, p.Size.Y, p.Size.Z) >= ModelKit.SHADOW_MIN
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if o.Spawnable then
		p:SetAttribute("Spawnable", true)
	end
	p.Parent = o.Parent or self.Model
	return p
end

function ModelKit:Box(size: Vector3, at: Vector3 | CFrame, color: Color3, opts: PartOptions?): Part
	return self:_make(Enum.PartType.Block, size, at, color, opts)
end

function ModelKit:Ball(diameter: number, at: Vector3 | CFrame, color: Color3, opts: PartOptions?): Part
	return self:_make(Enum.PartType.Ball, Vector3.one * diameter, at, color, opts)
end

-- Cylinder lying along the X axis of `at`
function ModelKit:Cyl(length: number, diameter: number, at: Vector3 | CFrame, color: Color3, opts: PartOptions?): Part
	return self:_make(Enum.PartType.Cylinder, Vector3.new(length, diameter, diameter), at, color, opts)
end

-- Upright cylinder (axis = Y)
function ModelKit:CylY(height: number, diameter: number, at: Vector3 | CFrame, color: Color3, opts: PartOptions?): Part
	return self:Cyl(height, diameter, toCFrame(at) * CFrame.Angles(0, 0, math.pi / 2), color, opts)
end

-- Cylinder lying along the Z axis
function ModelKit:CylZ(length: number, diameter: number, at: Vector3 | CFrame, color: Color3, opts: PartOptions?): Part
	return self:Cyl(length, diameter, toCFrame(at) * CFrame.Angles(0, math.pi / 2, 0), color, opts)
end

-- Smooth stretched sphere (visual only; collision is its bounding box)
function ModelKit:Ellipsoid(size: Vector3, at: Vector3 | CFrame, color: Color3, opts: PartOptions?): Part
	local p = self:_make(Enum.PartType.Block, size, at, color, opts)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

-- Box with rounded vertical edges: two crossed boxes + four corner cylinders
function ModelKit:RoundedBox(size: Vector3, at: Vector3 | CFrame, color: Color3, radius: number, opts: PartOptions?): { Part }
	local cf = toCFrame(at)
	local r = math.min(radius, size.X / 2 - 0.01, size.Z / 2 - 0.01)
	local parts = {
		self:Box(Vector3.new(size.X - 2 * r, size.Y, size.Z), cf, color, opts),
		self:Box(Vector3.new(size.X, size.Y, size.Z - 2 * r), cf, color, opts),
	}
	local hx, hz = size.X / 2 - r, size.Z / 2 - r
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			table.insert(parts, self:CylY(size.Y, 2 * r, cf * CFrame.new(sx * hx, 0, sz * hz), color, opts))
		end
	end
	return parts
end

-- Big bold text/emoji painted on one face of a part
function ModelKit.Label(part: BasePart, face: Enum.NormalId, text: string, textColor: Color3, strokeColor: Color3?, pixelsPerStud: number?)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = pixelsPerStud or 24
	gui.LightInfluence = 1
	gui.Parent = part

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(0.86, 0.86)
	label.Position = UDim2.fromScale(0.07, 0.07)
	label.Font = Enum.Font.FredokaOne
	label.Text = text
	label.TextScaled = true
	label.TextColor3 = textColor
	label.Parent = gui

	if strokeColor then
		local stroke = Instance.new("UIStroke")
		stroke.Color = strokeColor
		stroke.Thickness = 3
		stroke.Parent = label
	end
	return gui
end

return ModelKit
