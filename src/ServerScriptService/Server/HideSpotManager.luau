--[[
	HideSpotManager (server) — decides who is hidden.

	A hiding spot is any invisible part tagged "HideSpot" (CollectionService) with
	a "MaxSize" attribute (studs). A slime whose centre is inside the part and
	whose physical size is <= MaxSize gets the Player attribute Hidden = true.

	While hidden: the Guardian can't see you (so she loses you after
	LoseSightTime and starts Searching), she can't grab you, the vacuum doesn't
	pull you, and your Attention drains at HiddenDrain.

	Add hiding spots anywhere: drop a transparent, non-colliding part over the
	inside of a box, bush, tunnel... tag it HideSpot and give it MaxSize.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")

local TICK = 0.2

local HideSpotManager = {}

local function slimeCenter(player: Player): (Vector3?, number)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid then
		return nil, 0
	end
	local d = character:GetAttribute("PhysicalSize") or 3
	local ground = root.Position.Y - root.Size.Y / 2 - humanoid.HipHeight
	return Vector3.new(root.Position.X, ground + d / 2, root.Position.Z), d
end

local function isInside(zone: BasePart, point: Vector3): boolean
	local p = zone.CFrame:PointToObjectSpace(point)
	local h = zone.Size / 2
	return math.abs(p.X) <= h.X and math.abs(p.Y) <= h.Y and math.abs(p.Z) <= h.Z
end

-- The hiding spot a player is in right now, or nil
function HideSpotManager.SpotFor(player: Player): BasePart?
	if player:GetAttribute("AtLab") then
		return nil
	end
	local center, d = slimeCenter(player)
	if not center then
		return nil
	end
	for _, zone in CollectionService:GetTagged("HideSpot") do
		if zone:IsA("BasePart") and d <= (zone:GetAttribute("MaxSize") or 0) and isInside(zone, center) then
			return zone
		end
	end
	return nil
end

function HideSpotManager.Init() end

function HideSpotManager.Start()
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < TICK then
			return
		end
		acc = 0
		for _, player in Players:GetPlayers() do
			local hidden = HideSpotManager.SpotFor(player) ~= nil
			if player:GetAttribute("Hidden") ~= hidden then
				player:SetAttribute("Hidden", hidden)
			end
		end
	end)
end

return HideSpotManager
