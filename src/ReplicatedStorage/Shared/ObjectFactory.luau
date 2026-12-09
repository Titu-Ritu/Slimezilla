--[[
	ObjectFactory — makes an absorbable object model by id.

	1. If ReplicatedStorage.Assets.Objects.<World>.<ObjectId> exists, clone it
	   and scale it so its largest side matches the configured size.
	2. Otherwise build the placeholder from PlaceholderModels.

	Every object gets the same shape of data, so the rest of the game never
	cares which one it got:
	  • PrimaryPart "Hitbox": invisible box around the model (touch + collisions)
	  • WorldPivot at the bottom-centre, so PivotTo() sets it on a surface
	  • Attributes: ObjectId, Size (true size), PhysicalSize (studs), Value
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = script.Parent
local EconomyConfig = require(Shared.Config.EconomyConfig)
local ModelKit = require(Shared.ModelKit)
local Placeholders = require(Shared.PlaceholderModels)

local ObjectFactory = {}

local function findCustomModel(world: string, objectId: string): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local objects = assets and assets:FindFirstChild("Objects")
	local folder = objects and objects:FindFirstChild(world)
	local model = folder and folder:FindFirstChild(objectId)
	if model and model:IsA("Model") then
		return model
	end
	return nil
end

-- Visual parts never collide or get touched; only the hitbox does.
local function prepareVisualParts(model: Model)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
		end
	end
end

function ObjectFactory.Finalize(model: Model)
	local old = model:FindFirstChild("Hitbox")
	if old then
		old:Destroy()
	end
	model.PrimaryPart = nil -- bounding box in world axes
	local cf, size = model:GetBoundingBox()

	local hitbox = Instance.new("Part")
	hitbox.Name = "Hitbox"
	hitbox.Transparency = 1
	hitbox.Anchored = true
	hitbox.CanCollide = true
	hitbox.CanTouch = true
	hitbox.CanQuery = true
	hitbox.CastShadow = false
	hitbox.Size = size
	hitbox.CFrame = cf
	hitbox.Parent = model

	model.PrimaryPart = hitbox
	-- pivot at the bottom-centre so PivotTo() sets it ON a surface. With a PrimaryPart,
	-- the pivot comes from the hitbox's PivotOffset (Model.WorldPivot would be ignored).
	hitbox.PivotOffset = CFrame.new(0, -size.Y / 2, 0)
end

-- displaySize (optional) overrides the size in studs, e.g. for showcase pads
function ObjectFactory.Create(objectId: string, worldScale: number, rng: Random?, displaySize: number?): Model
	local def = EconomyConfig.Objects[objectId]
	assert(def, "Unknown object id: " .. tostring(objectId))
	local r = rng or Random.new()
	local physicalSize = displaySize or def.Size / worldScale

	local model: Model
	local custom = findCustomModel(def.World, objectId)
	if custom then
		model = custom:Clone()
		local _, extents = model:GetBoundingBox()
		local largest = math.max(extents.X, extents.Y, extents.Z)
		if largest > 0 then
			model:ScaleTo(model:GetScale() * physicalSize / largest)
		end
	else
		local builder = Placeholders[objectId]
		assert(builder, "No placeholder builder for " .. objectId)
		local kit = ModelKit.new(objectId, physicalSize, false)
		builder(kit, r)
		model = kit.Model
	end

	model.Name = objectId
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- streams in whole, never half a duck
	prepareVisualParts(model)
	ObjectFactory.Finalize(model)

	model:SetAttribute("ObjectId", objectId)
	model:SetAttribute("Size", def.Size)
	model:SetAttribute("PhysicalSize", physicalSize)
	model:SetAttribute("Value", def.Value)
	return model
end

return ObjectFactory
