--[[
	SlimeManager (server) — owns every slime's size. Clients only draw it.

	The character is a custom rig: one invisible HumanoidRootPart box plus a Humanoid.
	A Humanoid gives us PC / mobile thumbstick / gamepad movement and jumping for free.
	The cute glossy body is drawn on each client by SlimeVisualController.

	Attributes (replicate automatically):
	  Player.SlimeSize        true size (the number the economy cares about)
	  Player.SlimeColor       Color3
	  Player.BaseSize         empty-slime true size in the current world (StartSize * world Scale)
	  Character.PhysicalSize  diameter in studs in the current world (visuals read this)
]]

local Players = game:GetService("Players")
local StarterPlayer = game:GetService("StarterPlayer")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EconomyConfig = require(ReplicatedStorage:WaitForChild("Shared").Config.EconomyConfig)
local WorldManager = require(script.Parent.WorldManager)

local Cfg = EconomyConfig.Slime

local SlimeManager = {}

-- The root box is a bit smaller than the visual ball, and it "hovers" HipHeight
-- above the floor. That hover lets the slime glide over tiny bumps.
local function rootSizeFor(d: number): Vector3
	return Vector3.new(d * 0.9, d * 0.7, d * 0.9)
end

local function hipHeightFor(d: number): number
	return d * 0.3
end

local function buildStarterCharacter()
	local old = StarterPlayer:FindFirstChild("StarterCharacter")
	if old then
		old:Destroy() -- code is the source of truth for the rig
	end

	local model = Instance.new("Model")
	model.Name = "StarterCharacter"

	local d = Cfg.StartSize
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = rootSizeFor(d)
	root.Transparency = 1
	root.CanCollide = true
	root.CastShadow = false
	root.TopSurface = Enum.SurfaceType.Smooth
	root.BottomSurface = Enum.SurfaceType.Smooth
	root.CFrame = CFrame.new(0, 10, 0)
	root.Parent = model

	-- Humanoids expect a Head; this one is invisible and weightless
	local head = Instance.new("Part")
	head.Name = "Head"
	head.Size = Vector3.one
	head.Transparency = 1
	head.CanCollide = false
	head.CanQuery = false
	head.CanTouch = false
	head.Massless = true
	head.CastShadow = false
	head.CFrame = root.CFrame
	head.Parent = model
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = head
	weld.Parent = head

	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R15 -- R15 uses HipHeight directly
	humanoid.AutomaticScalingEnabled = false -- we set HipHeight ourselves
	humanoid.HipHeight = hipHeightFor(d)
	humanoid.RequiresNeck = false
	humanoid.BreakJointsOnDeath = false
	humanoid.UseJumpPower = true
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None -- we draw our own name tag
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.Parent = model

	model.PrimaryPart = root
	model.Parent = StarterPlayer
end

local function worldScaleOf(player: Player): (number, string)
	local worldId = player:GetAttribute("World") or "Bedroom"
	local def = WorldManager.GetDef(worldId)
	return (def and def.Scale) or 1, worldId
end

-- Apply a size to the physical rig: root box, hover height, speed and jump
local function applyPhysical(player: Player, character: Model)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid then
		return
	end

	local scale = worldScaleOf(player)
	local trueSize = player:GetAttribute("SlimeSize") or Cfg.StartSize
	local d = math.clamp(trueSize / scale, Cfg.MinPhysicalSize, Cfg.MaxPhysicalSize)
	root.Size = rootSizeFor(d)
	humanoid.HipHeight = hipHeightFor(d)
	-- Never write the root's CFrame here: the player's own client simulates its
	-- slime, and the server's copy of the position is a few frames old, so a
	-- server write would snap the slime backwards. The client lifts itself when
	-- it grows (ObjectController).

	local doublings = math.log(math.max(d, 0.01) / Cfg.StartSize, 2)
	humanoid.WalkSpeed = math.max(10, Cfg.BaseWalkSpeed + Cfg.WalkSpeedPerDoubling * doublings) * (player:GetAttribute("SpeedMult") or 1)
	local jumpHeight = math.max(Cfg.MinJumpHeight, d * Cfg.JumpHeightPerSize) * (player:GetAttribute("JumpMult") or 1) -- 🦘 Bounce upgrade
	humanoid.JumpPower = math.sqrt(2 * workspace.Gravity * jumpHeight)
	-- draining home or stuck on a Guardian: stay frozen even if your size changes
	-- (e.g. you absorb a toy you're sitting on). DrainManager / GuardianAI clear
	-- those attributes first, then call SetSize to give your speed back.
	if player:GetAttribute("DrainEnd") or player:GetAttribute("Grabbed") then
		humanoid.WalkSpeed = 0
		humanoid.JumpPower = 0
	end

	character:SetAttribute("PhysicalSize", d)
end

-- Moving to another world: keep everything you've eaten, but your empty size
-- becomes that world's base (so every world starts you small again).
local function rebase(player: Player)
	local newBase = EconomyConfig.BaseSize(player:GetAttribute("World"), player:GetAttribute("StartSizeMult"))
	local oldBase = player:GetAttribute("BaseSize") or Cfg.StartSize
	if math.abs(newBase - oldBase) < 1e-6 then
		return
	end
	local size = player:GetAttribute("SlimeSize") or oldBase
	local eaten = math.max(0, size ^ 3 - oldBase ^ 3)
	player:SetAttribute("BaseSize", newBase)
	SlimeManager.SetSize(player, (newBase ^ 3 + eaten) ^ (1 / 3))
end

-- Recalculate your empty size (world change, or the Bigger Start upgrade)
function SlimeManager.Rebase(player: Player)
	rebase(player)
end

function SlimeManager.GetSize(player: Player): number
	return player:GetAttribute("SlimeSize") or Cfg.StartSize
end

-- Add (sign = 1) or remove (sign = -1) an object's volume. Used by absorbing and spitting.
function SlimeManager.ChangeVolume(player: Player, objectSize: number, sign: number)
	local d = SlimeManager.GetSize(player)
	local volume = d ^ 3 + sign * EconomyConfig.GrowthFor(player:GetAttribute("World")) * objectSize ^ 3
	SlimeManager.SetSize(player, math.max(volume, 0) ^ (1 / 3))
end

-- The ONLY way size should change. Later steps (absorb, spit, hazards) call this.
function SlimeManager.SetSize(player: Player, newSize: number)
	newSize = math.max(Cfg.MinSize, newSize)
	player:SetAttribute("SlimeSize", newSize)
	if player.Character then
		applyPhysical(player, player.Character)
	end
end

local function onCharacterAdded(player: Player, character: Model)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not root or not humanoid then
		return
	end
	character:SetAttribute("IsSlime", true)
	character:SetAttribute("PhysicalSize", nil)
	applyPhysical(player, character)

	-- Slimes (re)spawn at their Lab house (LabManager). Only without a lab plot
	-- do they go to their current world's spawn.
	local worldId = player:GetAttribute("World") or "Bedroom"
	task.defer(function()
		if character.Parent and not player:GetAttribute("Plot") then
			character:PivotTo(WorldManager.GetSpawnCFrame(worldId))
		end
	end)
end

local function onPlayerAdded(player: Player)
	if player:GetAttribute("SlimeSize") == nil then
		player:SetAttribute("SlimeSize", Cfg.StartSize) -- default; DataManager then loads the saved size
	end
	if player:GetAttribute("SlimeColor") == nil then
		player:SetAttribute("SlimeColor", Cfg.DefaultColor)
	end
	if player:GetAttribute("World") == nil then
		player:SetAttribute("World", "Bedroom")
	end
	if player:GetAttribute("BaseSize") == nil then
		player:SetAttribute("BaseSize", Cfg.StartSize)
	end
	rebase(player)
	player:GetAttributeChangedSignal("World"):Connect(function()
		rebase(player)
	end)

	player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end)
	-- In Studio the first character can spawn before this script ran: respawn it as a slime
	if player.Character and not player.Character:GetAttribute("IsSlime") then
		player:LoadCharacter()
	elseif player.Character then
		onCharacterAdded(player, player.Character)
	end
end

function SlimeManager.Init()
	buildStarterCharacter()
	-- An empty "Animate" stops Roblox inserting its default walk/jump animation
	-- script, which would spam errors on our slime rig (it has no limbs)
	local scripts = StarterPlayer:WaitForChild("StarterCharacterScripts")
	if not scripts:FindFirstChild("Animate") then
		local blank = Instance.new("LocalScript")
		blank.Name = "Animate"
		blank.Parent = scripts
	end
end

function SlimeManager.Start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
end

return SlimeManager
