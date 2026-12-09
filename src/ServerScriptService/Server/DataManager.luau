--[[
	DataManager (server) — Step 6: saving. Everything a player earns is kept
	between visits, in a Roblox DataStore ("PlayerData_v1", key "u_<UserId>").

	Saved:
	  Money, unlocked worlds, the world you were last in, slime size + color,
	  every shop / training upgrade level (Up_*), 💪 Strength + 💨 Speed,
	  the toys on your pads, your Toy Box count (+ total it earned you),
	  the toys inside your slime, and every toy + rarity you've discovered.

	When:
	  • loads when you join (other systems set safe defaults first; the saved
	    values then replace them and each system re-applies them)
	  • autosaves every AutosaveInterval seconds
	  • saves when you leave, and for everyone when the server shuts down

	Safety:
	  • nothing is saved for a player whose data failed to load (so a hiccup can
	    never wipe a save with an empty profile)
	  • a session lock stops two servers writing the same player at once (a lock
	    older than LockTimeout is treated as stale: that server crashed)
	  • UpdateAsync with retries; saves are queued per player, never overlap

	Studio: needs Game Settings > Security > "Enable Studio Access to API
	Services". Without it the game still runs; progress just isn't kept, and
	a warning says so.

	Player attribute DataLoaded = true once the save is in (or "offline").
	All-time leaderboards: LeaderboardManager reads/writes its own ordered stores.
]]

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EconomyConfig = require(Shared.Config.EconomyConfig)

local Server = script.Parent
local SlimeManager = require(Server.SlimeManager)
local AbsorbManager = require(Server.AbsorbManager)
local LabManager = require(Server.LabManager)
local UpgradeManager = require(Server.UpgradeManager)
local TrainingManager = require(Server.TrainingManager)

local DataManager = {}

local STORE_NAME = "PlayerData_v1"
local VERSION = 1
local AUTOSAVE_INTERVAL = 90
local LOCK_TIMEOUT = 300 -- seconds: an older lock means that server died
local RETRIES = 4

local store: DataStore? = nil
local offline = false -- DataStores unavailable (Studio without API access)

local savedEvent = Instance.new("BindableEvent")
DataManager.Saved = savedEvent.Event -- (player, data) after every save; LeaderboardManager listens

local loaded: { [Player]: boolean } = {} -- true only after a successful load
local saving: { [Player]: boolean } = {}

local SIMPLE = {
	"Money", "UnlockedWorlds", "Strength", "SpeedStat", "BoxCount", "BoxEarned", "World", "Rebirths",
	-- Step 10: cosmetics, free rewards, boosts and the product receipts (ShopManager)
	"OwnedCosmetics", "SlimeSkin", "SlimeTrail", "DailyDay", "DailyStreak", "SizeBoostUntil", "AutoCashOff", "Receipts",
	-- Step 11: ⚙️ settings
	"Set_Music", "Set_Sounds", "Set_LowFx",
}
local UPGRADES = { "Up_Food", "Up_Roller" } -- plus every EconomyConfig.Upgrades.Order id

local function upgradeAttrs()
	local list = table.clone(UPGRADES)
	for _, id in EconomyConfig.Upgrades.Order do
		table.insert(list, "Up_" .. id)
	end
	return list
end

local function key(player: Player): string
	return "u_" .. player.UserId
end

local function retry(fn: () -> any): (boolean, any)
	local ok, result
	for attempt = 1, RETRIES do
		ok, result = pcall(fn)
		if ok then
			return true, result
		end
		if string.find(tostring(result), "StudioAccessToApisNotAllowed") or string.find(tostring(result), "403") then
			return false, result -- retrying won't help
		end
		task.wait(attempt * 1.5)
	end
	return false, result
end

-- ─── Snapshot: player -> table ───────────────────────────────────────────────

local function snapshot(player: Player)
	local data = { Version = VERSION, Upgrades = {} }
	for _, attr in SIMPLE do
		data[attr] = player:GetAttribute(attr)
	end
	for _, attr in upgradeAttrs() do
		data.Upgrades[attr] = player:GetAttribute(attr) or 0
	end
	data.SlimeSize = player:GetAttribute("SlimeSize")
	local color = player:GetAttribute("SlimeColor")
	if typeof(color) == "Color3" then
		data.SlimeColor = { math.floor(color.R * 255 + 0.5), math.floor(color.G * 255 + 0.5), math.floor(color.B * 255 + 0.5) }
	end
	data.Pads = LabManager.GetPadsForSave(player)
	data.Carried = {}
	for _, e in AbsorbManager.GetCarried(player) do
		table.insert(data.Carried, { Id = e.Id, World = e.World, Rarity = e.Rarity, Seed = e.Seed, Size = e.Size, Value = e.Value, Mega = e.Mega })
	end
	data.Discovered = AbsorbManager.GetDiscovered(player)
	data.SavedAt = os.time()
	return data
end

-- ─── Apply: table -> player ──────────────────────────────────────────────────

local function apply(player: Player, data)
	-- rebirths + upgrades first (pad count = 3 + rebirths, stickiness...), then
	-- stats, then the world/size, then the pad toys
	if type(data.Rebirths) == "number" then
		player:SetAttribute("Rebirths", data.Rebirths)
	end
	for attr, level in data.Upgrades or {} do
		if type(level) == "number" then
			player:SetAttribute(attr, level)
		end
	end
	UpgradeManager.Apply(player)
	for _, attr in SIMPLE do
		if data[attr] ~= nil and attr ~= "World" then
			player:SetAttribute(attr, data[attr])
		end
	end
	if type(data.SlimeColor) == "table" then
		player:SetAttribute("SlimeColor", Color3.fromRGB(data.SlimeColor[1] or 102, data.SlimeColor[2] or 224, data.SlimeColor[3] or 120))
	end
	TrainingManager.Apply(player)
	TrainingManager.RefreshStations(player)
	if type(data.World) == "string" and EconomyConfig.World(data.World) then
		player:SetAttribute("World", data.World) -- rebases your empty size for that world
	end
	AbsorbManager.SetDiscovered(player, data.Discovered or {})
	AbsorbManager.RestoreCarried(player, data.Carried or {})
	if type(data.SlimeSize) == "number" then
		SlimeManager.SetSize(player, data.SlimeSize)
	end
	LabManager.RestoreLab(player, data.Pads or {}, data.BoxCount)
end

-- ─── Load / save ─────────────────────────────────────────────────────────────

local function load(player: Player)
	if offline or not store then
		player:SetAttribute("DataLoaded", "offline")
		return
	end
	local data = nil
	local jobId = game.JobId
	for attempt = 1, 6 do
		local stolen = false
		local ok, result = retry(function()
			return (store :: DataStore):UpdateAsync(key(player), function(old)
				old = old or {}
				local lock = old.Lock
				if lock and lock.Job ~= jobId and os.time() - (lock.Time or 0) < LOCK_TIMEOUT and attempt < 6 then
					stolen = true
					return nil -- still open on another server: don't touch it, wait and retry
				end
				old.Lock = { Job = jobId, Time = os.time() }
				return old
			end)
		end)
		if not ok then
			warn("DataManager: couldn't load " .. player.Name .. "'s data: " .. tostring(result))
			local msg = tostring(result)
			if string.find(msg, "StudioAccessToApisNotAllowed") or string.find(msg, "API access is not enabled") or string.find(msg, "^403") then
				offline = true
				warn("DataManager: turn on Game Settings > Security > Enable Studio Access to API Services to test saving in Studio")
				player:SetAttribute("DataLoaded", "offline")
			end
			return
		end
		if not stolen then
			data = result
			break
		end
		task.wait(5) -- the other server is still saving them; give it a moment
	end
	if not player.Parent then
		return
	end
	if data and data.Version then
		local ok, err = pcall(apply, player, data)
		if not ok then
			warn("DataManager: couldn't apply " .. player.Name .. "'s save: " .. tostring(err))
		end
	end
	loaded[player] = true
	player:SetAttribute("DataLoaded", true)
end

-- release = true when they're leaving (drop the session lock)
-- returns "ok", "offline" (nothing to save to, e.g. Studio without API access) or "failed"
local function save(player: Player, release: boolean?): string
	if offline or not store then
		return "offline"
	end
	if not loaded[player] then
		return "failed"
	end
	-- read everything NOW (when leaving, other systems clean up a frame later)
	local ok, data = pcall(snapshot, player)
	if not ok then
		warn("DataManager: snapshot failed for " .. player.Name .. ": " .. tostring(data))
		return "failed"
	end
	if saving[player] then
		repeat
			task.wait(0.2)
		until not saving[player]
	end
	saving[player] = true
	local jobId = game.JobId
	data.Lock = if release then nil else { Job = jobId, Time = os.time() }
	local done, err = retry(function()
		return (store :: DataStore):UpdateAsync(key(player), function(old)
			if old and old.Lock and old.Lock.Job ~= jobId and os.time() - (old.Lock.Time or 0) < LOCK_TIMEOUT then
				return nil -- another server owns this player now: never overwrite it
			end
			return data
		end)
	end)
	if not done then
		warn("DataManager: couldn't save " .. player.Name .. ": " .. tostring(err))
	end
	saving[player] = nil
	savedEvent:Fire(player, data)
	return if done then "ok" else "failed"
end

-- Save right now and say how it went (ShopManager confirms purchases only after this)
function DataManager.SaveNow(player: Player): string
	return save(player)
end

-- Studio tests only: swap in a pretend store ({ UpdateAsync = function(self, key, fn) }),
-- then save / reload a player to check the whole round trip without real DataStores
function DataManager._TestSetStore(fake)
	store = fake
	offline = false
end
function DataManager._TestSave(player: Player)
	save(player)
end
function DataManager._TestLoad(player: Player)
	loaded[player] = nil
	load(player)
end

function DataManager.IsLoaded(player: Player): boolean
	return loaded[player] == true
end

function DataManager.Save(player: Player)
	save(player)
end

function DataManager.Init()
	local ok, result = pcall(DataStoreService.GetDataStore, DataStoreService, STORE_NAME)
	if ok then
		store = result
	else
		offline = true
		warn("DataManager: DataStores unavailable (" .. tostring(result) .. "); progress won't be saved this session")
	end
end

function DataManager.Start()
	-- other systems set defaults in their own PlayerAdded first; this yields, so it lands after
	Players.PlayerAdded:Connect(load)
	for _, p in Players:GetPlayers() do
		task.spawn(load, p)
	end
	Players.PlayerRemoving:Connect(function(player)
		-- read everything right away (other systems clean up a frame later), then save
		save(player, true)
		loaded[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(AUTOSAVE_INTERVAL)
			for _, player in Players:GetPlayers() do
				task.spawn(save, player)
			end
		end
	end)
	game:BindToClose(function()
		local pending = 0
		for _, player in Players:GetPlayers() do
			pending += 1
			task.spawn(function()
				save(player, true)
				pending -= 1
			end)
		end
		local t0 = os.clock()
		while pending > 0 and os.clock() - t0 < 25 do
			task.wait(0.1)
		end
	end)
end

return DataManager
