--[[
	TrainingManager (server) — 💪 Strength and 💨 Speed training in your Lab.

	  • Roll into your Food Bowl: you eat and gain Strength every second.
	    Strength makes you start every world bigger (StartSizeMult).
	  • Roll onto your Roller: you run and gain Speed every second.
	    Speed makes you roll faster (SpeedMult).
	Both stations stand outside, in front of your Lab. How much per second
	depends on the station's tier: click the price button on the ⬆ UPGRADE sign
	in front of each station to buy the next tier (player attributes Up_Food,
	Up_Roller). The button turns green when you can afford it.
	Numbers live in EconomyConfig.Training.

	Lock-on: as soon as your slime touches a station (however big it is), it snaps
	onto it and is held there (an AlignPosition "TrainLock" in the root) so a giant
	slime keeps training instead of rolling off. Jump to get off (remote
	StopTraining): you're put down just off the yard. Any teleport (Home, worlds,
	catches) lets go first (LabManager).

	Player attributes:
	  Strength, SpeedStat   the trained stats (saved by DataManager)
	  Training              "Food" / "Roller" while you're on a station (client effects)
	  StartSizeMult, SpeedMult   pushed from the stats -> SlimeManager
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EconomyConfig = require(Shared.Config.EconomyConfig)
local MonetizationConfig = require(Shared.Config.MonetizationConfig)
local Format = require(Shared.Format)
local Remotes = require(Shared.Remotes)

local Server = script.Parent
local SlimeManager = require(Server.SlimeManager)
local LabManager = require(Server.LabManager)
local LabPlaza = require(Server.Worlds.LabPlaza)

local Cfg = EconomyConfig.Training

local TrainingManager = {}

local function tierOf(player: Player, kind: string): number
	local tiers = Cfg[kind].Tiers
	local level = player:GetAttribute(if kind == "Food" then "Up_Food" else "Up_Roller") or 0
	return math.clamp(level + 1, 1, #tiers)
end

local function levelOf(player: Player, kind: string): number
	return player:GetAttribute("Up_" .. kind) or 0
end

function TrainingManager.RefreshStations(player: Player)
	local plot = LabManager.GetPlot(player)
	if plot then
		LabPlaza.SetStations(plot, tierOf(player, "Food"), tierOf(player, "Roller"))
		local training = player:GetAttribute("Training")
		for name, kind in { FoodBowl = "Food", Roller = "Roller" } do
			local m = plot.Folder:FindFirstChild(name)
			if m then
				m:SetAttribute("Active", training == kind)
			end
		end
		TrainingManager.RefreshSigns(player)
	end
end

function TrainingManager.RefreshSigns(player: Player)
	local plot = LabManager.GetPlot(player)
	if plot then
		local money = LabManager.GetMoney(player)
		LabPlaza.SetUpgradeSign(plot, "Food", levelOf(player, "Food"), money)
		LabPlaza.SetUpgradeSign(plot, "Roller", levelOf(player, "Roller"), money)
	end
end

-- Clicked a ⬆ price button: buy the next tier if we can
local function tryBuy(player: Player, kind: string)
	local tiers = Cfg[kind].Tiers
	local level = levelOf(player, kind)
	if level + 1 >= #tiers then
		LabManager.Notify(player, "This is already the best one! ⭐", "info")
		return
	end
	local cost = EconomyConfig.TrainingUpgradeCost(level)
	if LabManager.GetMoney(player) < cost then
		LabManager.Notify(player, "You need " .. Format.Money(cost) .. " for that! 💰", "warn")
		return
	end
	LabManager.AddMoney(player, -cost)
	player:SetAttribute("Up_" .. kind, level + 1)
	local tier = tiers[level + 2]
	LabManager.Notify(player, string.format("%s %s%s! +%d %s/s", tier.Emoji, tier.Name, if kind == "Food" then " Bowl" else "", tier.Rate, if kind == "Food" then "💪" else "💨"), "good")
end

-- Push the stats onto the slime (size + walk speed)
function TrainingManager.Apply(player: Player)
	local sizeMult = EconomyConfig.StrengthSizeMult(player:GetAttribute("Strength") or 0)
	-- 🍄 Mega Size (a product / daily reward): bigger start for a while (ShopManager)
	if (player:GetAttribute("SizeBoostUntil") or 0) > workspace:GetServerTimeNow() then
		sizeMult *= MonetizationConfig.Products.SizeBoost.Mult
	end
	local speedMult = EconomyConfig.SpeedStatMult(player:GetAttribute("SpeedStat") or 0)
	local changed = false
	if math.abs((player:GetAttribute("StartSizeMult") or 1) - sizeMult) > 1e-6 then
		player:SetAttribute("StartSizeMult", sizeMult)
		SlimeManager.Rebase(player)
		changed = true
	end
	if math.abs((player:GetAttribute("SpeedMult") or 1) - speedMult) > 1e-6 then
		player:SetAttribute("SpeedMult", speedMult)
		changed = true
	end
	if changed then
		SlimeManager.SetSize(player, SlimeManager.GetSize(player)) -- re-applies walk speed
	end
end

function TrainingManager.AddStat(player: Player, kind: string, amount: number)
	local attr = if kind == "Food" then "Strength" else "SpeedStat"
	player:SetAttribute(attr, (player:GetAttribute(attr) or 0) + amount)
	TrainingManager.Apply(player)
end

local released: { [Player]: string } = {} -- jumped off this station: don't grab them again until they leave it

local function stationFor(player: Player): string?
	local plot = LabManager.GetPlot(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not plot or not root or player:GetAttribute("Grabbed") or player:GetAttribute("DrainEnd") then
		return nil
	end
	local d = character:GetAttribute("PhysicalSize") or 3
	local station = LabPlaza.StationAt(plot, root.Position, d / 2)
	if released[player] then
		if station == released[player] then
			return nil
		end
		released[player] = nil
	end
	return station
end

-- hold the slime on its station (or update the hold if it changed size)
local function lockOn(player: Player, station: string)
	local plot = LabManager.GetPlot(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not plot or not root then
		return
	end
	local d = character:GetAttribute("PhysicalSize") or 3
	local seat = LabPlaza.StationSeat(plot, station, d)
	local lock = root:FindFirstChild("TrainLock") :: AlignPosition?
	if not lock then
		local att = root:FindFirstChild("TrainLockAttachment") or Instance.new("Attachment")
		att.Name = "TrainLockAttachment"
		att.Parent = root
		lock = Instance.new("AlignPosition")
		lock.Name = "TrainLock"
		lock.Mode = Enum.PositionAlignmentMode.OneAttachment
		lock.Attachment0 = att
		lock.MaxForce = math.huge
		lock.MaxVelocity = 120
		lock.Responsiveness = 60
		lock.Parent = root
	end
	lock.Position = seat.Position
end

local function letGo(player: Player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local lock = root and root:FindFirstChild("TrainLock")
	if lock then
		lock:Destroy()
	end
end

-- jumped: let go and put the slime down just off the yard
local function stopTraining(player: Player)
	local station = player:GetAttribute("Training")
	local plot = LabManager.GetPlot(player)
	local character = player.Character
	letGo(player)
	if not station or not plot or not character then
		return
	end
	released[player] = station
	player:SetAttribute("Training", nil)
	local m = plot.Folder:FindFirstChild(if station == "Food" then "FoodBowl" else "Roller")
	if m then
		m:SetAttribute("Active", false)
	end
	local d = character:GetAttribute("PhysicalSize") or 3
	character:PivotTo(LabPlaza.StationExit(plot, station, d))
end

function TrainingManager.Init() end

function TrainingManager.Start()
	local function onPlayer(player: Player)
		for _, attr in { "Strength", "SpeedStat", "Up_Food", "Up_Roller" } do
			if player:GetAttribute(attr) == nil then
				player:SetAttribute(attr, 0) -- default; DataManager then loads the saved value
			end
		end
		player:GetAttributeChangedSignal("Up_Food"):Connect(function()
			TrainingManager.RefreshStations(player)
		end)
		player:GetAttributeChangedSignal("Up_Roller"):Connect(function()
			TrainingManager.RefreshStations(player)
		end)
		player:GetAttributeChangedSignal("Plot"):Connect(function()
			TrainingManager.RefreshStations(player)
		end)
		player:GetAttributeChangedSignal("Money"):Connect(function()
			TrainingManager.RefreshSigns(player)
		end)
		task.defer(function()
			TrainingManager.Apply(player)
			TrainingManager.RefreshStations(player)
		end)
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, p in Players:GetPlayers() do
		onPlayer(p)
	end

	-- ⬆ price buttons on every plot's signs
	local lastClick: { [Player]: number } = {}
	Players.PlayerRemoving:Connect(function(player)
		lastClick[player] = nil
		released[player] = nil
	end)
	local lastStop: { [Player]: number } = {}
	Remotes.Get("StopTraining").OnServerEvent:Connect(function(player: Player)
		local now = os.clock()
		if now - (lastStop[player] or 0) < 0.3 then
			return
		end
		lastStop[player] = now
		stopTraining(player)
	end)
	for _, plot in LabManager.GetPlots() do
		for kind, spot in plot.UpgradeSpots or {} do
			spot.Click.MouseClick:Connect(function(player: Player)
				local now = os.clock()
				if now - (lastClick[player] or 0) < 0.3 then
					return
				end
				lastClick[player] = now
				if plot.Owner ~= player then
					LabManager.Notify(player, "That's someone else's Lab! Use the signs at yours 🏠", "warn")
					return
				end
				tryBuy(player, kind)
			end)
		end
	end

	local checkAcc, gainAcc = 0, 0
	RunService.Heartbeat:Connect(function(dt)
		checkAcc += dt
		gainAcc += dt
		if checkAcc >= 0.2 then
			checkAcc = 0
			for _, player in Players:GetPlayers() do
				local station = stationFor(player)
				if station then
					lockOn(player, station) -- snap on (and follow size changes)
				else
					letGo(player)
				end
				if player:GetAttribute("Training") ~= station then
					player:SetAttribute("Training", station)
					local plot = LabManager.GetPlot(player)
					if plot then -- lets every client spin the roller / toss food
						for name, kind in { FoodBowl = "Food", Roller = "Roller" } do
							local m = plot.Folder:FindFirstChild(name)
							if m then
								m:SetAttribute("Active", station == kind)
							end
						end
					end
				end
			end
		end
		if gainAcc >= Cfg.Interval then
			gainAcc -= Cfg.Interval
			for _, player in Players:GetPlayers() do
				local station = player:GetAttribute("Training")
				if station then
					local rate = Cfg[station].Tiers[tierOf(player, station)].Rate
					TrainingManager.AddStat(player, station, rate)
				end
			end
		end
	end)
end

return TrainingManager
