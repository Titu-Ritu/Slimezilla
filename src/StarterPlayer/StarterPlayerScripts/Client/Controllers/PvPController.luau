--[[
	PvPController (client) — Step 8: makes slime-vs-slime readable for kids.

	  • Over every other slime in your world (from the Kitchen on):
	      😋 green  = you're big enough to slurp them
	      ⚠️ red    = they can slurp YOU — keep away!
	    (nothing when you're about the same size, or someone is protected / safe)
	  • A glowing 🛡️ SAFE ZONE ring around each world's spawn pad (nobody can be
	    slurped inside it)
	  • When a slime gets slurped: a big GULP, a splat in the victim's color and
	    "SLURP!" over the spot (+ a red flash if it was you)
	Server: PvPManager (remote SlimeSlurped, attributes InSafeZone, ProtectedUntil).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EconomyConfig = require(Shared.Config.EconomyConfig)
local Remotes = require(Shared.Remotes)

local LocalPlayer = Players.LocalPlayer
local Cfg = EconomyConfig.PvP

local PvPController = {}

local Effects
local CameraController
local tags: { [Player]: { Gui: BillboardGui, Label: TextLabel } } = {}

local function makeTag(player: Player, character: Model)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not root then
		return
	end
	if tags[player] then
		tags[player].Gui:Destroy()
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "PvPTag"
	gui.Size = UDim2.fromOffset(64, 64)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 160
	gui.LightInfluence = 0
	gui.Enabled = false
	gui.Adornee = root
	gui.Parent = character
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Parent = label
	tags[player] = { Gui = gui, Label = label }
end

local function watch(player: Player)
	if player == LocalPlayer then
		return
	end
	player.CharacterAdded:Connect(function(c)
		task.spawn(makeTag, player, c)
	end)
	if player.Character then
		task.spawn(makeTag, player, player.Character)
	end
end

local function protected(player: Player): boolean
	return (player:GetAttribute("ProtectedUntil") or 0) > workspace:GetServerTimeNow()
end

local function refreshTags()
	local myWorld = LocalPlayer:GetAttribute("World")
	local mySize = LocalPlayer:GetAttribute("SlimeSize") or 0
	local active = EconomyConfig.IsPvPWorld(myWorld) and not LocalPlayer:GetAttribute("AtLab")
	for player, t in tags do
		local show, text, color = false, "", Color3.new(1, 1, 1)
		if active and player.Parent and player:GetAttribute("World") == myWorld and not player:GetAttribute("AtLab")
			and not player:GetAttribute("Hidden") and not player:GetAttribute("InSafeZone") and not protected(player)
		then
			local theirs = player:GetAttribute("SlimeSize") or 0
			if EconomyConfig.CanSlurpSlime(mySize, theirs) then
				show, text, color = true, "😋", Color3.fromRGB(80, 220, 110)
			elseif EconomyConfig.CanSlurpSlime(theirs, mySize) and not LocalPlayer:GetAttribute("InSafeZone") then
				show, text, color = true, "⚠️", Color3.fromRGB(255, 70, 90)
			end
		end
		t.Gui.Enabled = show
		if show then
			t.Label.Text = text
			t.Label.UIStroke.Color = color
			local character = player.Character
			local d = character and character:GetAttribute("PhysicalSize") or 3
			t.Gui.StudsOffsetWorldSpace = Vector3.new(0, d * 0.6 + 2.5, 0)
		end
	end
end

-- 🛡️ rings around each slurp-world's spawn pad
local function buildSafeZones()
	local worlds = workspace:WaitForChild("Worlds", 60)
	if not worlds then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "SafeZones"
	folder.Parent = workspace
	local function add(world: Instance)
		if not EconomyConfig.IsPvPWorld(world.Name) then
			return
		end
		local spawn = world:WaitForChild("SpawnLocation", 30) :: BasePart?
		if not spawn then
			return
		end
		local ring = Instance.new("Part")
		ring.Name = world.Name .. "SafeZone"
		ring.Shape = Enum.PartType.Cylinder
		ring.Anchored = true
		ring.CanCollide = false
		ring.CanQuery = false
		ring.CanTouch = false
		ring.CastShadow = false
		ring.Material = Enum.Material.ForceField
		ring.Color = Color3.fromRGB(120, 220, 255)
		ring.Transparency = 0.2
		ring.Size = Vector3.new(0.3, Cfg.SafeRadius * 2, Cfg.SafeRadius * 2)
		ring.CFrame = CFrame.new(spawn.Position.X, spawn.Position.Y - 0.3, spawn.Position.Z) * CFrame.Angles(0, 0, math.pi / 2)
		ring.Parent = folder
		local sign = Instance.new("BillboardGui")
		sign.Size = UDim2.fromOffset(200, 44)
		sign.StudsOffsetWorldSpace = Vector3.new(0, 9, 0)
		sign.MaxDistance = 140
		sign.LightInfluence = 0
		sign.Adornee = ring
		sign.Parent = ring
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Font = Enum.Font.FredokaOne
		label.TextScaled = true
		label.TextColor3 = Color3.new(1, 1, 1)
		label.Text = "🛡️ SAFE ZONE"
		label.Parent = sign
		local s = Instance.new("UIStroke")
		s.Color = Color3.fromRGB(40, 90, 160)
		s.Thickness = 3
		s.Parent = label
	end
	worlds.ChildAdded:Connect(add)
	for _, w in worlds:GetChildren() do
		task.spawn(add, w)
	end
end

local function onSlurped(eater: Player, victim: Player, at: Vector3, spilled: number)
	local color = victim:GetAttribute("SlimeColor") or EconomyConfig.Slime.DefaultColor
	local isMe = victim == LocalPlayer
	Effects.PlaySound("Gulp", at, if isMe or eater == LocalPlayer then 1 else 0.5)
	Effects.Splat(at, color, 3, 14)
	Effects.PopText(at + Vector3.new(0, 4, 0), "SLURP!", Color3.fromRGB(255, 120, 200), 1.4)
	if isMe and CameraController then
		CameraController.Shake(1, 0.4)
	end
end

function PvPController.Init(controllers)
	Effects = controllers.EffectsController
	CameraController = controllers.CameraController
end

function PvPController.Start()
	Players.PlayerAdded:Connect(watch)
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	Players.PlayerRemoving:Connect(function(p)
		local t = tags[p]
		if t then
			t.Gui:Destroy()
			tags[p] = nil
		end
	end)
	Remotes.Get("SlimeSlurped").OnClientEvent:Connect(onSlurped)
	task.spawn(buildSafeZones)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= 0.25 then
			acc = 0
			refreshTags()
		end
	end)
end

return PvPController
