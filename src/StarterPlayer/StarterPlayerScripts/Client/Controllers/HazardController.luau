--[[
	HazardController (client) — the hazard bits your own client has to do.

	  • Sticky ground: standing on a part tagged "Chocolate" (Candy Planet) or
	    "Mud" (Backyard puddles) halves your walk speed. Your own client moves
	    your slime, so the slow-down is applied here; the server's WalkSpeed
	    (set from your size) is remembered and restored after.
	  • Bumps: a car / stove / meteor hit (server: HazardManager) knocks your
	    slime away — the server sends the push, your client applies it.
	  • Meteors (Space): a red warning circle grows where one will land, a
	    flaming rock falls from the sky, then BOOM (dust, shake if you're close).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local TweenService = game:GetService("TweenService")
local Remotes = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Remotes)

local LocalPlayer = Players.LocalPlayer

local SLOW = 0.5

local HazardController = {}

local Effects
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
local slowed = false
local baseSpeed = 0
local setSpeed = -1
local lastDrip = 0

local function step()
	local character = LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid then
		return
	end
	local chocolate = CollectionService:GetTagged("Chocolate")
	for _, mud in CollectionService:GetTagged("Mud") do
		table.insert(chocolate, mud)
	end
	local onIt = false
	if #chocolate > 0 then
		rayParams.FilterDescendantsInstances = chocolate
		local depth = root.Size.Y / 2 + humanoid.HipHeight + 1.5
		onIt = workspace:Raycast(root.Position, Vector3.new(0, -depth, 0), rayParams) ~= nil
	end
	-- the server changed our speed (we grew/shrank): take that as the new base
	if humanoid.WalkSpeed ~= setSpeed then
		baseSpeed = humanoid.WalkSpeed
	end
	if onIt then
		setSpeed = baseSpeed * SLOW
		humanoid.WalkSpeed = setSpeed
		if not slowed then
			slowed = true
			Effects.PlaySound("Squish", root.Position, 0.6)
		end
		if os.clock() - lastDrip > 0.4 and humanoid.MoveDirection.Magnitude > 0.1 then
			lastDrip = os.clock()
			Effects.Splat(root.Position - Vector3.new(0, root.Size.Y / 2, 0), Color3.fromRGB(120, 70, 40), 1, 3)
		end
	elseif slowed then
		slowed = false
		humanoid.WalkSpeed = baseSpeed
		setSpeed = -1
	end
end

local CameraController

-- a car / stove / meteor knocked us: fling the slime (our client owns its physics)
local function bump(push: Vector3)
	local character = LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		root.AssemblyLinearVelocity = push
		Effects.PlaySound("Boing", root.Position, 0.8)
	end
end

local function meteor(spot: Vector3, radius: number, impact: number)
	local lead = math.max(0.1, impact - workspace:GetServerTimeNow())
	-- warning circle on the ground, growing until it lands
	local ring = Instance.new("Part")
	ring.Shape = Enum.PartType.Cylinder
	ring.Anchored, ring.CanCollide, ring.CanQuery, ring.CanTouch, ring.CastShadow = true, false, false, false, false
	ring.Material = Enum.Material.Neon
	ring.Color = Color3.fromRGB(255, 70, 70)
	ring.Transparency = 0.45
	ring.Size = Vector3.new(0.2, 2, 2)
	ring.CFrame = CFrame.new(spot + Vector3.new(0, 0.25, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	ring.Parent = workspace
	TweenService:Create(ring, TweenInfo.new(lead, Enum.EasingStyle.Linear), { Size = Vector3.new(0.2, radius * 2, radius * 2) }):Play()
	-- the meteor: a glowing rock with a fiery trail falling from the sky
	local rock = Instance.new("Part")
	rock.Shape = Enum.PartType.Ball
	rock.Anchored, rock.CanCollide, rock.CanQuery, rock.CanTouch = true, false, false, false
	rock.Size = Vector3.one * 7
	rock.Color = Color3.fromRGB(110, 80, 70)
	rock.Material = Enum.Material.Slate
	local from = spot + Vector3.new(30, 160, 20)
	rock.CFrame = CFrame.new(from)
	rock.Parent = workspace
	local fire = Instance.new("Fire")
	fire.Size = 12
	fire.Heat = 18
	fire.Color = Color3.fromRGB(255, 140, 60)
	fire.SecondaryColor = Color3.fromRGB(255, 60, 120)
	fire.Parent = rock
	TweenService:Create(rock, TweenInfo.new(lead, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = CFrame.new(spot + Vector3.new(0, 3, 0)) }):Play()
	task.delay(lead, function()
		ring:Destroy()
		rock:Destroy()
		Effects.Dust(spot, radius, 24)
		Effects.Splat(spot, Color3.fromRGB(255, 150, 70), 2, 16)
		Effects.PlaySound("Stomp", spot, 1)
		local character = LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and CameraController then
			local d = (root.Position - spot).Magnitude
			if d < radius * 4 then
				CameraController.Shake(1.4 * (1 - d / (radius * 4)), 0.4)
			end
		end
	end)
end

function HazardController.Init(controllers)
	Effects = controllers.EffectsController
	CameraController = controllers.CameraController
end

function HazardController.Start()
	RunService.Heartbeat:Connect(step)
	Remotes.Get("Hazard").OnClientEvent:Connect(function(kind: string, a, b, c)
		if kind == "Bump" then
			bump(a)
		elseif kind == "Meteor" then
			meteor(a, b, c)
		end
	end)
end

return HazardController
