--[[
	UpgradeManager (server) — the 🛒 Shop's upgrades.

	The client asks to buy one (UpgradeRequest RemoteFunction, upgrade id); the
	server checks it exists, isn't maxed, and that you can afford it, takes
	the money, raises the level and applies the effect. Numbers live in
	EconomyConfig.Upgrades.

	Player attributes:
	  Up_<Id>          the level of each upgrade (saved by DataManager)
	  Up_Food / Up_Roller  training station tiers -> TrainingManager (Strength / Speed per second)
	  StickinessMult   Sticky        -> AbsorbManager (absorb rate, heavy pickups), slurp time
	  MagnetRange      Magnet        -> AbsorbManager + ObjectController reach
	  StealthMult      Stealth       -> AttentionManager (Attention fills slower)
	  JumpMult         Bounce        -> SlimeManager (jump power)
	  BoxMult          Box Bonus     -> LabManager (Toy Box payouts)
	  PadCount         3 + 1 per rebirth (+3 pass) -> LabManager.SetPadCount
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EconomyConfig = require(Shared.Config.EconomyConfig)
local MonetizationConfig = require(Shared.Config.MonetizationConfig)
local Remotes = require(Shared.Remotes)
local Format = require(Shared.Format)

local Server = script.Parent
local LabManager = require(Server.LabManager)
local SlimeManager = require(Server.SlimeManager)

local Upgrades = EconomyConfig.Upgrades

local UpgradeManager = {}

local lastBuy: { [Player]: number } = {}

function UpgradeManager.GetLevel(player: Player, id: string): number
	return player:GetAttribute("Up_" .. id) or 0
end

-- Push every upgrade's effect onto the player (on join, and after each purchase)
function UpgradeManager.Apply(player: Player)
	local function level(id)
		return UpgradeManager.GetLevel(player, id)
	end
	local passes = MonetizationConfig.Passes
	local fastGulp = if player:GetAttribute("Pass_FasterAbsorb") then passes.FasterAbsorb.Stickiness else 1
	player:SetAttribute("StickinessMult", Upgrades.Stickiness.Effect(level("Stickiness")) * fastGulp)
	player:SetAttribute("MagnetRange", Upgrades.Magnet.Effect(level("Magnet")))
	player:SetAttribute("StealthMult", math.max(0.4, Upgrades.Stealth.Effect(level("Stealth"))))
	player:SetAttribute("BoxMult", Upgrades.BoxBonus.Effect(level("BoxBonus")))
	local jump = Upgrades.Bounce.Effect(level("Bounce"))
	if player:GetAttribute("JumpMult") ~= jump then
		player:SetAttribute("JumpMult", jump)
		SlimeManager.SetSize(player, SlimeManager.GetSize(player)) -- re-applies jump power
	end
	-- pads: 3 to start, +1 per rebirth, +3 with the pass
	local extra = if player:GetAttribute("Pass_ExtraPads") then passes.ExtraPads.Pads else 0
	local fromRebirths = (player:GetAttribute("Rebirths") or 0) * EconomyConfig.Rebirth.PadsPerRebirth
	local pads = math.min(EconomyConfig.Lab.StartPads + fromRebirths + extra, EconomyConfig.Lab.MaxPads)
	if (player:GetAttribute("PadCount") or 0) ~= pads then
		LabManager.SetPadCount(player, pads)
	end
end

local function onRequest(player: Player, id: any)
	local u = type(id) == "string" and Upgrades[id]
	if not u or type(u) ~= "table" or not u.Effect then
		return { Ok = false }
	end
	local now = os.clock()
	if now - (lastBuy[player] or 0) < 0.2 then
		return { Ok = false, Level = UpgradeManager.GetLevel(player, id) }
	end
	lastBuy[player] = now
	local level = UpgradeManager.GetLevel(player, id)
	if level >= u.MaxLevel then
		return { Ok = false, Error = u.DisplayName .. " is maxed out! ⭐", Level = level }
	end
	local cost = EconomyConfig.UpgradeCost(id, level)
	if LabManager.GetMoney(player) < cost then
		return { Ok = false, Error = "You need " .. Format.Money(cost) .. " for that! 💰", Level = level }
	end
	LabManager.AddMoney(player, -cost)
	player:SetAttribute("Up_" .. id, level + 1)
	UpgradeManager.Apply(player)
	return { Ok = true, Level = level + 1 }
end

function UpgradeManager.Init() end

function UpgradeManager.Start()
	Remotes.Get("UpgradeRequest").OnServerInvoke = onRequest
	local function onPlayer(player: Player)
		for _, id in Upgrades.Order do
			if player:GetAttribute("Up_" .. id) == nil then
				player:SetAttribute("Up_" .. id, 0) -- default; DataManager then loads the saved level
			end
		end
		task.defer(UpgradeManager.Apply, player)
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, p in Players:GetPlayers() do
		onPlayer(p)
	end
	Players.PlayerRemoving:Connect(function(player)
		lastBuy[player] = nil
	end)
end

return UpgradeManager
