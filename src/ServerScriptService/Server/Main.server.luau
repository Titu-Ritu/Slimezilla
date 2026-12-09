--[[
	Server entry point. Loads every server module, then starts them.
	Init = set things up (no yielding on other modules). Start = begin running.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")

local EconomyConfig = require(ReplicatedStorage:WaitForChild("Shared").Config.EconomyConfig)

workspace.Gravity = EconomyConfig.Physics.Gravity

local Server = script.Parent
local WorldManager = require(Server.WorldManager)
local SlimeManager = require(Server.SlimeManager)
local AbsorbManager = require(Server.AbsorbManager)
local LabManager = require(Server.LabManager)
local AttentionManager = require(Server.AttentionManager)
local GuardianAI = require(Server.Guardians.GuardianAI)
local DrainManager = require(Server.DrainManager)
local HideSpotManager = require(Server.HideSpotManager)
local SpillManager = require(Server.SpillManager)
local TreasureSpawner = require(Server.TreasureSpawner)
local RunawayController = require(Server.RunawayController)
local HeavySlurpManager = require(Server.HeavySlurpManager)
local HazardManager = require(Server.HazardManager)
local UpgradeManager = require(Server.UpgradeManager)
local TrainingManager = require(Server.TrainingManager)
local LeaderboardManager = require(Server.LeaderboardManager)
local DataManager = require(Server.DataManager)
local PvPManager = require(Server.PvPManager)
local RebirthManager = require(Server.RebirthManager)
local EventManager = require(Server.EventManager)
local ShopManager = require(Server.ShopManager)

local modules = { WorldManager, SlimeManager, AbsorbManager, SpillManager, TreasureSpawner, RunawayController, LabManager, AttentionManager, GuardianAI, DrainManager, HideSpotManager, HeavySlurpManager, HazardManager, UpgradeManager, TrainingManager, LeaderboardManager, PvPManager, RebirthManager, EventManager, ShopManager, DataManager }

for _, m in modules do
	m.Init()
end
for _, m in modules do
	if m.Start then
		m.Start()
	end
end

-- ─── Studio-only test commands ───────────────────────────────────────────────
-- Type in chat while play-testing:  /size 12    /color 255 120 196    /attention 80    /catch
--                                   /treasure Rare   (or Epic, Legendary, Mythic, all)
--                                   /money 1e6   /unlockall   /world Kitchen
--                                   /strength 1000   /speed 1000   (adds trained stats)
--                                   /box 200   (drops 200 toys into your Toy Box)
--                                   /carry 20  (puts 20 toys of your world inside your slime)
--                                   /merge Sock 3  (puts 3 of that toy inside you: place them on pads to merge)
--                                   /rebirth   (rebirth for free)   /rain   (start a Money Rain)
--                                   /mega      (today's Mega toy in front of you)   /book   (discover every toy)
--                                   /pass VIP  (any Game Pass key)   /daily  (daily reward ready again)
--                                   /gifts     (every timed gift ready)
if RunService:IsStudio() then
	local function handle(player: Player, text: string)
		local cmd, a, b, c = string.match(text, "^/(%a+)%s*(%S*)%s*(%S*)%s*(%S*)")
		if cmd == "pass" then
			ShopManager.DevGrantPass(player, a)
		elseif cmd == "daily" then
			ShopManager.DevResetDaily(player)
		elseif cmd == "gifts" then
			ShopManager.DevGifts(player)
		elseif cmd == "merge" and EconomyConfig.Objects[a] then
			local list = {}
			for _ = 1, tonumber(b) or 3 do
				table.insert(list, { Id = a, Seed = 7 })
			end
			AbsorbManager.RestoreCarried(player, list)
		elseif cmd == "rebirth" then
			RebirthManager.DevRebirth(player)
		elseif cmd == "rain" then
			EventManager.StartMoneyRain(tonumber(a))
		elseif cmd == "book" then
			local keys = AbsorbManager.GetDiscovered(player)
			for id in EconomyConfig.Objects do
				table.insert(keys, id .. "|Common")
			end
			AbsorbManager.SetDiscovered(player, keys)
		elseif cmd == "mega" then
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			local worldId = player:GetAttribute("World") or ""
			if root and humanoid and not player:GetAttribute("AtLab") then
				local d = player.Character:GetAttribute("PhysicalSize") or 3
				local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z).Unit
				local ground = root.Position - Vector3.new(0, root.Size.Y / 2 + humanoid.HipHeight, 0)
				EventManager.SpawnMega(worldId, CFrame.new(ground + look * (d + 10)))
			end
		elseif cmd == "carry" and tonumber(a) then
			local ids = {}
			for id, def in EconomyConfig.Objects do
				if def.World == (player:GetAttribute("World") or "Bedroom") and (def.SpawnWeight or 0) > 0 then
					table.insert(ids, id)
				end
			end
			local list = {}
			for _ = 1, tonumber(a) :: number do
				table.insert(list, { Id = ids[math.random(#ids)], Seed = math.random(1, 1e6) })
			end
			AbsorbManager.RestoreCarried(player, list)
		elseif cmd == "box" and tonumber(a) then
			LabManager.DevFillBox(player, tonumber(a) :: number)
		elseif cmd == "strength" and tonumber(a) then
			TrainingManager.AddStat(player, "Food", tonumber(a) :: number)
		elseif cmd == "speed" and tonumber(a) then
			TrainingManager.AddStat(player, "Roller", tonumber(a) :: number)
		elseif cmd == "size" and tonumber(a) then
			SlimeManager.SetSize(player, tonumber(a) :: number)
		elseif cmd == "color" and tonumber(a) and tonumber(b) and tonumber(c) then
			player:SetAttribute("SlimeColor", Color3.fromRGB(tonumber(a) :: number, tonumber(b) :: number, tonumber(c) :: number))
		elseif cmd == "attention" and tonumber(a) then
			AttentionManager.Add(player, (tonumber(a) :: number) - AttentionManager.Get(player))
		elseif cmd == "catch" then
			local guardian = GuardianAI.GetGuardian(player:GetAttribute("World") or "")
			if guardian and not player:GetAttribute("AtLab") then
				guardian:Catch(player) -- test the grab + spill without a chase
			end
		elseif cmd == "money" and tonumber(a) then
			player:SetAttribute("Money", tonumber(a))
		elseif cmd == "unlockall" then
			for _, def in EconomyConfig.Worlds do
				LabManager.Unlock(player, def.Id)
			end
		elseif cmd == "world" and EconomyConfig.World(a) and WorldManager.GetWorld(a) then
			LabManager.Unlock(player, a)
			LabManager.TravelTo(player, a)
		elseif cmd == "treasure" then
			-- spawn Treasures in a row in front of you (they absorb normally until their challenges exist)
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			local worldId = player:GetAttribute("World") or ""
			if root and humanoid and not player:GetAttribute("AtLab") then
				local list = if string.lower(a) == "all" then { "Rare", "Epic", "Legendary", "Mythic" } else { a }
				local d = player.Character:GetAttribute("PhysicalSize") or 3
				local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z).Unit
				local side = look:Cross(Vector3.yAxis)
				local ground = root.Position - Vector3.new(0, root.Size.Y / 2 + humanoid.HipHeight, 0)
				for i, rarity in list do
					local pos = ground + look * (d + 10) + side * (i - (#list + 1) / 2) * 9
					TreasureSpawner.Spawn(worldId, rarity, CFrame.new(pos))
				end
			end
		end
	end

	-- Lets the Command Bar / test tools run the same commands on the live game:
	-- game.ServerStorage.DevCommand:Invoke("/attention 80")
	local dev = Instance.new("BindableFunction")
	dev.Name = "DevCommand"
	dev.OnInvoke = function(text: string)
		local player = Players:GetPlayers()[1]
		if player then
			handle(player, text)
		end
		return true
	end
	dev.Parent = game:GetService("ServerStorage")

	if TextChatService.ChatVersion == Enum.ChatVersion.TextChatService then
		for _, name in { "size", "color", "attention", "catch", "treasure", "money", "unlockall", "world", "merge", "rebirth", "rain", "mega", "book", "pass", "daily", "gifts", "carry", "box", "strength", "speed" } do
			local command = Instance.new("TextChatCommand")
			command.Name = "Dev_" .. name
			command.PrimaryAlias = "/" .. name
			command.Triggered:Connect(function(source: TextSource, text: string)
				local player = Players:GetPlayerByUserId(source.UserId)
				if player then
					handle(player, text)
				end
			end)
			command.Parent = TextChatService
		end
	else
		local function hook(player: Player)
			player.Chatted:Connect(function(msg)
				handle(player, msg)
			end)
		end
		Players.PlayerAdded:Connect(hook)
		for _, p in Players:GetPlayers() do
			hook(p)
		end
	end
end
