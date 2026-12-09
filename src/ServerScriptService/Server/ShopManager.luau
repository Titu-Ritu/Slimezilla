--[[
	ShopManager (server) — Step 10: Robux purchases, cosmetics and free rewards.
	Everything you can buy is in Shared.Config.MonetizationConfig.

	Game Passes   ownership is checked on join (UserOwnsGamePassAsync) and when a
	              purchase finishes (PromptGamePassPurchaseFinished). Player
	              attributes Pass_<Key> = true. Effects:
	                DoubleMoney  -> RebirthManager (MoneyMult x2)
	                FasterAbsorb -> UpgradeManager (StickinessMult x1.5)
	                ExtraPads    -> UpgradeManager (+3 pads)
	                AutoCashIn   -> LabManager (home = best toys on pads, rest in box)
	                VIP          -> golden Lab sign + pillars, ⭐ name/chat tag, Gold skin
	Products      ProcessReceipt is idempotent: each PurchaseId is remembered in
	              the player's save (attribute Receipts) and the save is written
	              BEFORE the purchase is confirmed. If the save fails Roblox asks
	              again later, and the remembered id stops a double grant.
	Cosmetics     colors (free / unlocked by playing), skins, trails. Attributes
	              SlimeColor, SlimeSkin, SlimeTrail, OwnedCosmetics.
	Free rewards  daily streak (DailyDay, DailyStreak) and timed gifts per visit.

	Remote StoreRequest (C->S): "Info" | "Buy", kind, key | "Equip", kind, id |
	  "ClaimDaily" | "ClaimGift", index | "Toggle", "AutoCashIn" |
	  "Setting", "Music"/"Sounds"/"LowFx", on  -> store state
	Studio: an item whose ID is 0 is granted straight away (a simulated purchase).
	The game's owner gets every pass and Robux skin/trail for free (giveCreatorEverything).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config.MonetizationConfig)
local Format = require(Shared.Format)
local Remotes = require(Shared.Remotes)

local Server = script.Parent
local LabManager = require(Server.LabManager)
local UpgradeManager = require(Server.UpgradeManager)
local TrainingManager = require(Server.TrainingManager)
local RebirthManager = require(Server.RebirthManager)
local EventManager = require(Server.EventManager)
local DataManager = require(Server.DataManager)

local ShopManager = {}

local IS_STUDIO = RunService:IsStudio()
local MAX_RECEIPTS = 40

local notifyEvent: RemoteEvent
local fxEvent: RemoteEvent
local joinedAt: { [Player]: number } = {}
local claimedGifts: { [Player]: { [number]: boolean } } = {}
local lastRequest: { [Player]: number } = {}
local boostTimers: { [Player]: thread } = {}

local function today(): number
	return math.floor(os.time() / 86400)
end

-- ─── Money rewards ───────────────────────────────────────────────────────────

-- "minutes of your income, but at least this share of your next world"
function ShopManager.RewardMoney(player: Player, minutes: number, share: number): number
	return Config.RewardMoney(player:GetAttribute("Income") or 0, player:GetAttribute("UnlockedWorlds"), minutes, share)
end

-- ─── Size boost ──────────────────────────────────────────────────────────────

local function refreshBoost(player: Player)
	TrainingManager.Apply(player) -- reads SizeBoostUntil
	if boostTimers[player] then
		pcall(task.cancel, boostTimers[player])
		boostTimers[player] = nil
	end
	local left = (player:GetAttribute("SizeBoostUntil") or 0) - workspace:GetServerTimeNow()
	if left > 0 then
		boostTimers[player] = task.delay(left + 0.1, function()
			boostTimers[player] = nil
			if player.Parent then
				TrainingManager.Apply(player)
				notifyEvent:FireClient(player, "🍄 Mega Size wore off", "info")
			end
		end)
	end
end

local function addSizeBoost(player: Player, seconds: number)
	local now = workspace:GetServerTimeNow()
	local from = math.max(now, player:GetAttribute("SizeBoostUntil") or 0) -- stacks: adds more time
	player:SetAttribute("SizeBoostUntil", from + seconds)
	refreshBoost(player)
end

-- ─── Granting things ─────────────────────────────────────────────────────────

local function ownCosmetic(player: Player, id: string): boolean
	local owned = {}
	for _, x in string.split(player:GetAttribute("OwnedCosmetics") or "", ",") do
		if x ~= "" then
			table.insert(owned, x)
		end
	end
	if table.find(owned, id) then
		return false
	end
	table.insert(owned, id)
	player:SetAttribute("OwnedCosmetics", table.concat(owned, ","))
	return true
end

local function giveReward(player: Player, reward): string
	local parts = {}
	if reward.Minutes then
		local amount = ShopManager.RewardMoney(player, reward.Minutes, reward.NextWorldShare or 0)
		LabManager.AddMoney(player, amount)
		table.insert(parts, "+" .. Format.Money(amount))
	end
	if reward.SizeBoost then
		addSizeBoost(player, reward.SizeBoost)
		table.insert(parts, string.format("🍄 Mega Size for %d min", math.floor(reward.SizeBoost / 60 + 0.5)))
	end
	if reward.Trail and ownCosmetic(player, reward.Trail) then
		table.insert(parts, "✨ " .. Config.Trails[reward.Trail].Name .. " trail!")
	end
	return table.concat(parts, "  ")
end

local function passes(player: Player): { [string]: boolean }
	local out = {}
	for key in Config.Passes do
		out[key] = player:GetAttribute("Pass_" .. key) == true
	end
	return out
end

-- VIP: a golden Lab (pillars with stars at the entrance + a golden sign)
local function decorateVIP(player: Player)
	local plot = LabManager.GetPlot(player)
	if not plot or plot.Folder:FindFirstChild("VIPDecor") then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "VIPDecor"
	local base = plot.SpawnCFrame * CFrame.new(0, 0, 13) -- the arch, at the floor
	for _, x in { -9.5, 9.5 } do
		local pillar = Instance.new("Part")
		pillar.Name = "GoldPillar"
		pillar.Shape = Enum.PartType.Cylinder
		pillar.Size = Vector3.new(9, 1.6, 1.6)
		pillar.CFrame = base * CFrame.new(x, 4.5, 0) * CFrame.Angles(0, 0, math.pi / 2)
		pillar.Color = Color3.fromRGB(255, 200, 60)
		pillar.Material = Enum.Material.SmoothPlastic
		pillar.Reflectance = 0.3
		pillar.Anchored = true
		pillar.CanCollide = false
		pillar.Parent = folder
		local star = Instance.new("Part")
		star.Name = "Star"
		star.Shape = Enum.PartType.Ball
		star.Size = Vector3.one * 2.4
		star.CFrame = base * CFrame.new(x, 10, 0)
		star.Color = Color3.fromRGB(255, 230, 90)
		star.Material = Enum.Material.Neon
		star.Anchored = true
		star.CanCollide = false
		star.Parent = folder
		local sparkle = Instance.new("Sparkles")
		sparkle.SparkleColor = Color3.fromRGB(255, 230, 120)
		sparkle.Parent = star
	end
	folder.Parent = plot.Folder
	if plot.SignLabel then
		plot.SignLabel.TextColor3 = Color3.fromRGB(255, 215, 80)
		if not string.find(plot.SignLabel.Text, "⭐") then
			plot.SignLabel.Text = "⭐ " .. plot.SignLabel.Text .. " ⭐"
		end
	end
end

local function applyPasses(player: Player)
	UpgradeManager.Apply(player) -- Fast Gulp + extra pads
	RebirthManager.Refresh(player) -- 2x money
	if player:GetAttribute("Pass_VIP") then
		decorateVIP(player)
	end
end

local function grantPass(player: Player, key: string, announce: boolean)
	if player:GetAttribute("Pass_" .. key) then
		return
	end
	player:SetAttribute("Pass_" .. key, true)
	applyPasses(player)
	if announce then
		local p = Config.Passes[key]
		fxEvent:FireClient(player, "Bought", p.Emoji, p.Name)
		notifyEvent:FireClient(player, p.Emoji .. " " .. p.Name .. " is yours forever! Thank you! 💖", "good")
	end
end

-- One product -> what it does. Returns false if it couldn't be granted right now.
local function grantProduct(player: Player, key: string): boolean
	local p = Config.Products[key]
	if p then
		if p.Minutes then
			local amount = ShopManager.RewardMoney(player, p.Minutes, p.NextWorldShare)
			LabManager.AddMoney(player, amount)
			fxEvent:FireClient(player, "Bought", p.Emoji, "+" .. Format.Money(amount))
		elseif key == "SizeBoost" then
			addSizeBoost(player, p.Seconds)
			fxEvent:FireClient(player, "Bought", p.Emoji, "Mega Size for 15 min!")
		elseif key == "MoneyRain" then
			EventManager.QueueMoneyRain()
			notifyEvent:FireAllClients(string.format("🌧️ %s made it RAIN for everyone! 💰", player.DisplayName), "good")
			fxEvent:FireClient(player, "Bought", p.Emoji, "Money Rain for everyone!")
		end
		return true
	end
	-- cosmetics bought with Robux: yours forever, put it on straight away
	local skin = Config.Skins[key]
	if skin then
		ownCosmetic(player, key)
		player:SetAttribute("SlimeSkin", key)
		fxEvent:FireClient(player, "Bought", skin.Emoji, skin.Name .. " skin!")
		return true
	end
	local trail = Config.Trails[key]
	if trail then
		ownCosmetic(player, key)
		player:SetAttribute("SlimeTrail", key)
		fxEvent:FireClient(player, "Bought", trail.Emoji, trail.Name .. " trail!")
		return true
	end
	return false
end

-- product id -> key (money packs, boosts, and the Robux skins/trails)
local productKeys: { [number]: string } = {}
for key, p in Config.Products do
	if p.Id ~= 0 then
		productKeys[p.Id] = key
	end
end
for key, s in Config.Skins do
	if s.ProductId and s.ProductId ~= 0 then
		productKeys[s.ProductId] = key
	end
end
for key, t in Config.Trails do
	if t.ProductId and t.ProductId ~= 0 then
		productKeys[t.ProductId] = key
	end
end
local passKeys: { [number]: string } = {}
for key, p in Config.Passes do
	if p.Id ~= 0 then
		passKeys[p.Id] = key
	end
end

-- ─── ProcessReceipt (idempotent) ─────────────────────────────────────────────

local function receipts(player: Player): { string }
	local s = player:GetAttribute("Receipts") or ""
	return if s == "" then {} else string.split(s, ",")
end

local function processReceipt(info)
	local player = Players:GetPlayerByUserId(info.PlayerId)
	local key = productKeys[info.ProductId]
	if not player or not key then
		return Enum.ProductPurchaseDecision.NotProcessedYet -- they left / unknown: Roblox asks again later
	end
	-- wait for their save to load, so the grant isn't overwritten by old data
	local t0 = os.clock()
	while player.Parent and player:GetAttribute("DataLoaded") == nil and os.clock() - t0 < 20 do
		task.wait(0.25)
	end
	if not player.Parent or player:GetAttribute("DataLoaded") == nil then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local id = tostring(info.PurchaseId)
	local list = receipts(player)
	if not table.find(list, id) then
		if not grantProduct(player, key) then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		table.insert(list, id)
		while #list > MAX_RECEIPTS do
			table.remove(list, 1)
		end
		player:SetAttribute("Receipts", table.concat(list, ","))
	end
	-- only confirm once it's safely saved (offline in Studio = nothing to save)
	local status = DataManager.SaveNow(player)
	if status == "failed" then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

-- ─── Ownership checks ────────────────────────────────────────────────────────

-- The game's owner gets every pass and every Robux skin/trail for free.
-- Everyone else only gets what they buy.
local function isCreator(player: Player): boolean
	if game.CreatorType == Enum.CreatorType.User then
		return player.UserId == game.CreatorId
	end
	local ok, rank = pcall(player.GetRankInGroup, player, game.CreatorId)
	return ok and rank == 255
end

local function giveCreatorEverything(player: Player)
	if not isCreator(player) then
		return
	end
	for key in Config.Passes do
		player:SetAttribute("Pass_" .. key, true)
	end
	for id, s in Config.Skins do
		if s.ProductId then
			ownCosmetic(player, id)
		end
	end
	for id, t in Config.Trails do
		if t.ProductId then
			ownCosmetic(player, id)
		end
	end
end

local function checkPasses(player: Player)
	for key, p in Config.Passes do
		if p.Id ~= 0 and not player:GetAttribute("Pass_" .. key) then
			local ok, owns = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, p.Id)
			if ok and owns then
				player:SetAttribute("Pass_" .. key, true)
			end
		end
	end
	applyPasses(player)
end

-- ─── Daily reward + timed gifts ──────────────────────────────────────────────

-- which day of the streak you'd claim today (1-7), or nil if already claimed today
local function dailyDue(player: Player): number?
	local last = player:GetAttribute("DailyDay") or 0
	if last >= today() then
		return nil
	end
	local streak = if last == today() - 1 then (player:GetAttribute("DailyStreak") or 0) else 0
	return streak % #Config.Daily + 1
end

local function refreshDaily(player: Player)
	player:SetAttribute("DailyReady", dailyDue(player) ~= nil)
end

local function playMinutes(player: Player): number
	return (os.clock() - (joinedAt[player] or os.clock())) / 60
end

-- ─── Store state for the client ──────────────────────────────────────────────

local function state(player: Player, err: string?, ok: boolean?)
	local due = dailyDue(player)
	local gifts = {}
	for i, g in Config.Gifts do
		gifts[i] = {
			Claimed = claimedGifts[player] and claimedGifts[player][i] == true,
			Left = math.max(0, math.ceil((g.Minutes - playMinutes(player)) * 60)),
		}
	end
	return {
		Ok = ok,
		Error = err,
		DailyDue = due,
		DailyStreak = player:GetAttribute("DailyStreak") or 0,
		Gifts = gifts,
		Studio = IS_STUDIO,
	}
end

local function onRequest(player: Player, action: any, a: any, b: any)
	local now = os.clock()
	if action ~= "Info" then
		if now - (lastRequest[player] or 0) < 0.25 then
			return state(player)
		end
		lastRequest[player] = now
	end
	if action == "Info" then
		return state(player)
	elseif action == "Buy" and type(a) == "string" and type(b) == "string" then
		-- Studio + ID 0: simulate the purchase. Otherwise the client shows Roblox's prompt.
		if a == "Pass" and Config.Passes[b] then
			local p = Config.Passes[b]
			if player:GetAttribute("Pass_" .. b) then
				return state(player, "You already own this! ⭐")
			end
			if p.Id == 0 then
				if not IS_STUDIO then
					return state(player, "Coming soon! 🛠️")
				end
				grantPass(player, b, true)
				return state(player, nil, true)
			end
			return { Prompt = "Pass", Id = p.Id }
		end
		local product = Config.Products[b] or Config.Skins[b] or Config.Trails[b]
		if product then
			local id = product.Id or product.ProductId
			if not id then
				return state(player, "That one can't be bought")
			end
			if (Config.Skins[b] or Config.Trails[b]) and table.find(string.split(player:GetAttribute("OwnedCosmetics") or "", ","), b) then
				return state(player, "You already own this! ⭐")
			end
			if id == 0 then
				if not IS_STUDIO then
					return state(player, "Coming soon! 🛠️")
				end
				grantProduct(player, b) -- Studio test purchase
				return state(player, nil, true)
			end
			return { Prompt = "Product", Id = id }
		end
	elseif action == "Equip" and type(a) == "string" and type(b) == "string" then
		local rebirths = player:GetAttribute("Rebirths") or 0
		local pages = player:GetAttribute("PagesDone") or 0
		if a == "Color" then
			local i = tonumber(b)
			local c = i and Config.Colors[i]
			if not c then
				return state(player)
			end
			if (c.Rebirths and rebirths < c.Rebirths) or (c.Pages and pages < c.Pages) then
				return state(player, "Not unlocked yet! 🔒")
			end
			player:SetAttribute("SlimeColor", c.Color)
			return state(player, nil, true)
		end
		local owned = player:GetAttribute("OwnedCosmetics")
		if (a == "Skin" or a == "Trail") and Config.HasCosmetic(a, b, owned, passes(player), rebirths, pages) then
			player:SetAttribute(if a == "Skin" then "SlimeSkin" else "SlimeTrail", b)
			return state(player, nil, true)
		end
		return state(player, "Not unlocked yet! 🔒")
	elseif action == "ClaimDaily" then
		local day = dailyDue(player)
		if not day then
			return state(player, "Come back tomorrow! 🌙")
		end
		player:SetAttribute("DailyDay", today())
		player:SetAttribute("DailyStreak", day)
		local text = giveReward(player, Config.Daily[day])
		refreshDaily(player)
		fxEvent:FireClient(player, "Gift", Config.Daily[day].Emoji, "Day " .. day .. "!  " .. text)
		return state(player, nil, true)
	elseif action == "ClaimGift" and type(a) == "number" then
		local i = math.floor(a)
		local g = Config.Gifts[i]
		claimedGifts[player] = claimedGifts[player] or {}
		if not g or claimedGifts[player][i] then
			return state(player)
		end
		if playMinutes(player) < g.Minutes then
			return state(player, "Not ready yet! ⏳")
		end
		claimedGifts[player][i] = true
		local text = giveReward(player, g.Reward)
		fxEvent:FireClient(player, "Gift", g.Emoji, text)
		return state(player, nil, true)
	elseif action == "Setting" and (a == "Music" or a == "Sounds" or a == "LowFx") and type(b) == "boolean" then
		player:SetAttribute("Set_" .. a, b) -- ⚙️ settings (saved with your data)
		return state(player, nil, true)
	elseif action == "Toggle" and a == "AutoCashIn" then
		player:SetAttribute("AutoCashOff", not player:GetAttribute("AutoCashOff"))
		return state(player, nil, true)
	end
	return state(player)
end

-- ─── Setup ───────────────────────────────────────────────────────────────────

function ShopManager.Init()
	notifyEvent = Remotes.Get("Notify")
	fxEvent = Remotes.Get("EventFx")
end

function ShopManager.Start()
	MarketplaceService.ProcessReceipt = processReceipt
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passId: number, purchased: boolean)
		local key = passKeys[passId]
		if purchased and key then
			grantPass(player, key, true)
		end
	end)
	Remotes.Get("StoreRequest").OnServerInvoke = onRequest

	local function onPlayer(player: Player)
		joinedAt[player] = os.clock()
		claimedGifts[player] = {}
		if player:GetAttribute("SlimeSkin") == nil then
			player:SetAttribute("SlimeSkin", "Classic")
		end
		if player:GetAttribute("SlimeTrail") == nil then
			player:SetAttribute("SlimeTrail", "None")
		end
		task.spawn(checkPasses, player)
		-- once the save is in: daily reward + any size boost that's still running
		local function afterLoad()
			giveCreatorEverything(player) -- after the save loads, so it isn't overwritten
			refreshDaily(player)
			refreshBoost(player)
			applyPasses(player)
		end
		if player:GetAttribute("DataLoaded") ~= nil then
			afterLoad()
		else
			player:GetAttributeChangedSignal("DataLoaded"):Once(afterLoad)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, p in Players:GetPlayers() do
		task.spawn(onPlayer, p)
	end
	Players.PlayerRemoving:Connect(function(player)
		joinedAt[player], claimedGifts[player], lastRequest[player] = nil, nil, nil
		if boostTimers[player] then
			pcall(task.cancel, boostTimers[player])
			boostTimers[player] = nil
		end
	end)
	-- the daily reward turns on at midnight (UTC) for people who stay online
	task.spawn(function()
		while true do
			task.wait(60)
			for _, p in Players:GetPlayers() do
				refreshDaily(p)
			end
		end
	end)
end

-- Studio test helpers (Main's dev commands)
function ShopManager.DevGrantPass(player: Player, key: string)
	if Config.Passes[key] then
		grantPass(player, key, true)
	end
end
function ShopManager.DevResetDaily(player: Player)
	player:SetAttribute("DailyDay", today() - 1)
	refreshDaily(player)
end
function ShopManager.DevGifts(player: Player)
	joinedAt[player] = os.clock() - 3600 -- pretend they've played an hour
end

return ShopManager
