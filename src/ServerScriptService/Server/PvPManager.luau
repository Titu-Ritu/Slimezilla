--[[
	PvPManager (server) — Step 8: slimes slurping slimes.

	In every world from the Kitchen on (EconomyConfig.PvP.FromWorld), a slime
	that touches a clearly smaller slime (smaller than SizeRatio of its size)
	slurps it:
	  • the small slime's unbanked toys spill on the floor around it (anyone,
	    including the big slime, can roll over them), then it pops back to its
	    Lab with ProtectTime seconds of protection
	  • the big slime gets an Attention spike (slurping a slime is loud!)
	Nobody can be slurped: in the Bedroom, at the Lab, inside a hiding spot,
	while protected (just arrived / just slurped), or in a world's SAFE ZONE
	(SafeRadius studs around the spawn pad; the client draws a ring there).
	Pads and money are never touched.

	Remote SlimeSlurped (all clients): eater, victim, position, spilled
	  -> PvPController plays the big GULP and the pop-up texts.
	Player attribute InSafeZone (client shows the 🛡️ hint).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EconomyConfig = require(Shared.Config.EconomyConfig)
local Remotes = require(Shared.Remotes)

local Server = script.Parent
local WorldManager = require(Server.WorldManager)
local LabManager = require(Server.LabManager)
local SpillManager = require(Server.SpillManager)
local AttentionManager = require(Server.AttentionManager)

local Cfg = EconomyConfig.PvP

local PvPManager = {}

local slurpedEvent: RemoteEvent
local notifyEvent: RemoteEvent

-- centre (in the air, at the middle of the slime) + diameter in studs
local function slime(player: Player): (Vector3?, number)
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

local function protected(player: Player): boolean
	return (player:GetAttribute("ProtectedUntil") or 0) > workspace:GetServerTimeNow()
end

function PvPManager.InSafeZone(player: Player): boolean
	local worldId = player:GetAttribute("World")
	local c = slime(player)
	if not c or not worldId then
		return false
	end
	local spawn = WorldManager.GetSpawnCFrame(worldId).Position
	return Vector3.new(c.X - spawn.X, 0, c.Z - spawn.Z).Magnitude < Cfg.SafeRadius
end

-- can this player be part of a slurp right now (as eater or victim)?
local function inPlay(player: Player): boolean
	return EconomyConfig.IsPvPWorld(player:GetAttribute("World"))
		and not player:GetAttribute("AtLab")
		and not player:GetAttribute("Grabbed")
		and not player:GetAttribute("Hidden")
		and player:GetAttribute("DataLoaded") ~= nil
end

local function slurp(eater: Player, victim: Player, at: Vector3)
	local now = workspace:GetServerTimeNow()
	victim:SetAttribute("ProtectedUntil", now + Cfg.ProtectTime)
	local spilled = SpillManager.SpillOnCatch(victim) -- unbanked toys hit the floor; victim shrinks
	slurpedEvent:FireAllClients(eater, victim, at, spilled)
	AttentionManager.Add(eater, Cfg.AttentionSpike)
	notifyEvent:FireClient(eater, string.format("😋 You slurped %s! Grab the toys they dropped!", victim.DisplayName), "good")
	notifyEvent:FireClient(victim, string.format("🫠 %s slurped you! %s", eater.DisplayName,
		if spilled > 0 then string.format("Your %d toy%s spilled — hurry back!", spilled, if spilled == 1 then "" else "s") else "Grow bigger and get revenge!"), "warn")
	task.delay(0.6, function() -- a moment for the gulp animation, then home you pop
		if victim.Parent then
			LabManager.SendHome(victim, 30)
			victim:SetAttribute("ProtectedUntil", workspace:GetServerTimeNow() + Cfg.ProtectTime)
		end
	end)
end

local function step()
	-- group everyone who's in play by world
	local byWorld: { [string]: { { Player: Player, Center: Vector3, D: number, Size: number, Safe: boolean } } } = {}
	for _, player in Players:GetPlayers() do
		local safe = PvPManager.InSafeZone(player)
		if player:GetAttribute("InSafeZone") ~= safe then
			player:SetAttribute("InSafeZone", safe)
		end
		if inPlay(player) then
			local c, d = slime(player)
			if c then
				local worldId = player:GetAttribute("World")
				byWorld[worldId] = byWorld[worldId] or {}
				table.insert(byWorld[worldId], {
					Player = player, Center = c, D = d, Size = player:GetAttribute("SlimeSize") or 0, Safe = safe,
				})
			end
		end
	end
	for _, list in byWorld do
		if #list < 2 then
			continue
		end
		-- biggest first, so the biggest slime gets first pick
		table.sort(list, function(a, b)
			return a.Size > b.Size
		end)
		local gone = {}
		for i, big in list do
			if gone[big.Player] or big.Safe or protected(big.Player) then
				continue
			end
			for j = i + 1, #list do
				local small = list[j]
				if not gone[small.Player] and not small.Safe and not protected(small.Player)
					and EconomyConfig.CanSlurpSlime(big.Size, small.Size)
				then
					local edge = (big.Center - small.Center).Magnitude - big.D / 2 - small.D / 2
					if edge <= Cfg.Reach then
						gone[small.Player] = true
						slurp(big.Player, small.Player, small.Center)
					end
				end
			end
		end
	end
end

function PvPManager.Init()
	slurpedEvent = Remotes.Get("SlimeSlurped")
	notifyEvent = Remotes.Get("Notify")
end

function PvPManager.Start()
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= Cfg.Tick then
			acc = 0
			step()
		end
	end)
	-- a heads-up the first time you enter a world where slimes can slurp each other
	Players.PlayerAdded:Connect(function(player)
		player:GetAttributeChangedSignal("World"):Connect(function()
			if EconomyConfig.IsPvPWorld(player:GetAttribute("World")) and not player:GetAttribute("PvPWarned") then
				player:SetAttribute("PvPWarned", true)
				task.delay(2, function()
					notifyEvent:FireClient(player, "⚠️ From here on, BIGGER slimes can slurp smaller ones! Stay in the safe zone or hide 🛡️", "warn")
				end)
			end
		end)
	end)
end

return PvPManager
