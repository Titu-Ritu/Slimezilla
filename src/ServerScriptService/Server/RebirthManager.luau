--[[
	RebirthManager (server) — Step 9: rebirths, the 📖 collection book's
	rewards, and the money multiplier they make together.

	  • Rebirth (RebirthRequest): costs EconomyConfig.RebirthCost(n) money. Resets
	    money, worlds, pad toys, toys inside you, the 🛒 Shop upgrades, your
	    trained 💪 Strength (start size) + 💨 Speed and the Food Bowl / Roller
	    tiers, then sends you home to the Bedroom. Keeps the Toy Box, the book and
	    leaderboards. Each rebirth = +50% money AND +1 display pad, forever.
	  • Book (BookRequest): every toy + rarity you've ever eaten (AbsorbManager's
	    Discovered list). Finding every toy of a world (any rarity) completes its
	    page: +10% money forever.
	  • MoneyMult = rebirth bonus x page bonus. LabManager uses it for pad income
	    and Toy Box payouts.
	  • Catching a Mythic or a Mega toy is announced to the whole server.

	Player attributes: Rebirths (saved), PagesDone, MoneyMult.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EconomyConfig = require(Shared.Config.EconomyConfig)
local TreasureConfig = require(Shared.Config.TreasureConfig)
local Format = require(Shared.Format)
local Remotes = require(Shared.Remotes)

local Server = script.Parent
local LabManager = require(Server.LabManager)
local AbsorbManager = require(Server.AbsorbManager)
local SlimeManager = require(Server.SlimeManager)
local UpgradeManager = require(Server.UpgradeManager)
local TrainingManager = require(Server.TrainingManager)

local RebirthManager = {}

local notifyEvent: RemoteEvent
local fxEvent: RemoteEvent
local lastRequest: { [Player]: number } = {}
local busy: { [Player]: boolean } = {}

-- Which worlds' pages are complete (any rarity of every toy found)
local function pagesDone(player: Player): { string }
	local found = {}
	for _, key in AbsorbManager.GetDiscovered(player) do
		local id = string.match(key, "^([^|]+)")
		if id then
			found[id] = true
		end
	end
	local done = {}
	for _, w in EconomyConfig.Worlds do
		local page = EconomyConfig.BookPage(w.Id)
		local complete = #page > 0
		for _, id in page do
			if not found[id] then
				complete = false
				break
			end
		end
		if complete then
			table.insert(done, w.Id)
		end
	end
	return done
end

function RebirthManager.Refresh(player: Player)
	local done = pagesDone(player)
	local before = player:GetAttribute("PagesDone")
	player:SetAttribute("PagesDone", #done)
	local pass = if player:GetAttribute("Pass_DoubleMoney") then 2 else 1 -- Step 10: 2x Money pass
	player:SetAttribute("MoneyMult", EconomyConfig.MoneyMult(player:GetAttribute("Rebirths") or 0, #done) * pass)
	LabManager.RecomputeIncome(player)
	-- a page was just finished (not just loaded from your save)
	if before and #done > before and player:GetAttribute("DataLoaded") ~= nil then
		local worldId = done[#done]
		local w = EconomyConfig.World(worldId)
		fxEvent:FireClient(player, "PageDone", worldId)
		notifyEvent:FireClient(player, string.format("📖 %s page COMPLETE! +%d%% money forever!",
			w and w.DisplayName or worldId, math.floor(EconomyConfig.Book.PageBonus * 100 + 0.5)), "good")
	end
end

local function onBookRequest(player: Player)
	return { Found = AbsorbManager.GetDiscovered(player), Pages = player:GetAttribute("PagesDone") or 0 }
end

local function doRebirth(player: Player)
	local n = player:GetAttribute("Rebirths") or 0
	-- the Lab and the slime
	LabManager.ClearPads(player)
	AbsorbManager.ClearCarried(player)
	for _, id in EconomyConfig.Upgrades.Order do
		player:SetAttribute("Up_" .. id, 0)
	end
	UpgradeManager.Apply(player) -- back to 3 pads, normal stickiness/magnet
	player:SetAttribute("Money", 0)
	-- trained stats AND the Food Bowl / Roller tiers start over too
	player:SetAttribute("Strength", 0)
	player:SetAttribute("SpeedStat", 0)
	player:SetAttribute("Up_Food", 0)
	player:SetAttribute("Up_Roller", 0)
	TrainingManager.Apply(player) -- back to normal start size + rolling speed
	TrainingManager.RefreshStations(player)
	TrainingManager.RefreshSigns(player)
	player:SetAttribute("UnlockedWorlds", "Bedroom")
	player:SetAttribute("World", "Bedroom") -- rebases your empty size
	SlimeManager.SetSize(player, player:GetAttribute("BaseSize") or EconomyConfig.Slime.StartSize)
	player:SetAttribute("Rebirths", n + 1)
	UpgradeManager.Apply(player) -- +1 pad for this rebirth
	RebirthManager.Refresh(player)
	LabManager.SendHome(player, 30)
	fxEvent:FireClient(player, "Reborn", n + 1)
	notifyEvent:FireAllClients(string.format("🔁 %s was REBORN! (Rebirth %d)", player.DisplayName, n + 1), "good")
end

local function onRebirthRequest(player: Player)
	local now = os.clock()
	if busy[player] or now - (lastRequest[player] or 0) < 1 then
		return { Ok = false }
	end
	lastRequest[player] = now
	if player:GetAttribute("Grabbed") or player:GetAttribute("DrainEnd") then
		return { Ok = false, Error = "Not right now — get safe first!" }
	end
	local n = player:GetAttribute("Rebirths") or 0
	local cost = EconomyConfig.RebirthCost(n)
	if (player:GetAttribute("Money") or 0) < cost then
		return { Ok = false, Error = "You need " .. Format.Money(cost) .. " to rebirth! 💰", Rebirths = n }
	end
	busy[player] = true
	local ok, err = pcall(doRebirth, player)
	busy[player] = nil
	if not ok then
		warn("RebirthManager: rebirth failed for " .. player.Name .. ": " .. tostring(err))
		return { Ok = false, Error = "Oops, try again!" }
	end
	return { Ok = true, Rebirths = n + 1 }
end

-- the whole server hears about the big catches
local function onAbsorbed(player: Player, entry)
	local def = EconomyConfig.Objects[entry.Id]
	local name = EconomyConfig.SizeName(TreasureConfig.FullName(def and def.DisplayName or entry.Id, entry.Rarity), nil, entry.Mega)
	if entry.Mega then
		notifyEvent:FireAllClients(string.format("⭐ %s slurped today's %s!", player.DisplayName, name), "good")
	elseif entry.Rarity == "Mythic" then
		notifyEvent:FireAllClients(string.format("🌈 %s caught the %s!", player.DisplayName, name), "good")
	end
end

-- Studio test: rebirth without paying
function RebirthManager.DevRebirth(player: Player)
	doRebirth(player)
end

function RebirthManager.Init()
	notifyEvent = Remotes.Get("Notify")
	fxEvent = Remotes.Get("EventFx")
end

function RebirthManager.Start()
	Remotes.Get("BookRequest").OnServerInvoke = onBookRequest
	Remotes.Get("RebirthRequest").OnServerInvoke = onRebirthRequest
	AbsorbManager.Absorbed:Connect(onAbsorbed)
	local function onPlayer(player: Player)
		if player:GetAttribute("Rebirths") == nil then
			player:SetAttribute("Rebirths", 0) -- default; DataManager then loads the saved count
		end
		player:GetAttributeChangedSignal("DiscoveredCount"):Connect(function()
			RebirthManager.Refresh(player)
		end)
		player:GetAttributeChangedSignal("Rebirths"):Connect(function()
			RebirthManager.Refresh(player)
			UpgradeManager.Apply(player) -- pads come from rebirths
		end)
		task.defer(RebirthManager.Refresh, player)
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, p in Players:GetPlayers() do
		task.spawn(onPlayer, p)
	end
	Players.PlayerRemoving:Connect(function(player)
		lastRequest[player], busy[player] = nil, nil
	end)
end

return RebirthManager
