--[[
	EventManager (server) — Step 9 events (numbers in EconomyConfig.Events).

	💰 MONEY RAIN (whole server): every so often gold coins rain down around
	   every slime for a little while. Roll over a coin to grab it: each one pays
	   a few seconds of your income (never less than MinCoin x your best world).
	   workspace attribute MoneyRainUntil (server time) -> client banner + timer.
	   Step 10's "Money Rain" developer product calls EventManager.StartMoneyRain.

	⭐ DAILY MEGA OBJECT: each world has one toy of the day
	   (EconomyConfig.MegaToday, same for everyone, changes at midnight UTC).
	   Now and then a MEGA one shows up in that world: Legendary glow, hold to
	   slurp, worth Mega.Mult x a Legendary. Everyone hears when one appears.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EconomyConfig = require(Shared.Config.EconomyConfig)
local Remotes = require(Shared.Remotes)

local Server = script.Parent
local LabManager = require(Server.LabManager)
local WorldManager = require(Server.WorldManager)
local TreasureSpawner = require(Server.TreasureSpawner)

local Rain = EconomyConfig.Events.MoneyRain
local Mega = EconomyConfig.Events.Mega

local EventManager = {}

local rng = Random.new()
local notifyEvent: RemoteEvent
local fxEvent: RemoteEvent
local folder: Folder

-- ─── Money Rain ──────────────────────────────────────────────────────────────

local coins: { [BasePart]: number } = {} -- coin -> server time it disappears
local raining = false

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

-- what one coin is worth to this player
local function coinValue(player: Player): number
	local best = 1
	for id in string.gmatch(player:GetAttribute("UnlockedWorlds") or "Bedroom", "[^,]+") do
		local w = EconomyConfig.World(id)
		if w then
			best = math.max(best, w.ValueMult)
		end
	end
	local income = player:GetAttribute("Income") or 0
	return math.floor(math.max(income * Rain.CoinSeconds, Rain.MinCoin * best * (player:GetAttribute("MoneyMult") or 1)) + 0.5)
end

local function dropCoin(player: Player)
	local c, d = slime(player)
	if not c then
		return
	end
	local size = math.clamp(d * 0.55, 2, 10)
	local a = rng:NextNumber(0, math.pi * 2)
	local r = rng:NextNumber(d * 0.8 + 3, d * 1.5 + 18)
	local pos = c + Vector3.new(math.cos(a) * r, d + 18, math.sin(a) * r)
	local coin = Instance.new("Part")
	coin.Name = "RainCoin"
	coin.Shape = Enum.PartType.Cylinder
	coin.Size = Vector3.new(size * 0.3, size, size)
	coin.Color = Color3.fromRGB(255, 190, 30)
	coin.Material = Enum.Material.Neon -- glows, easy to spot on bright floors
	coin.CanQuery = false
	coin.CanTouch = false
	coin.CustomPhysicalProperties = PhysicalProperties.new(0.4, 0.6, 0.2)
	coin.CFrame = CFrame.new(pos) * CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0)
	coin:SetAttribute("Coin", true)
	coin.Parent = folder
	pcall(function()
		coin:SetNetworkOwner(nil) -- the server decides where it lands
	end)
	coins[coin] = workspace:GetServerTimeNow() + Rain.Lifetime
end

local function collectStep()
	local now = workspace:GetServerTimeNow()
	for coin, expires in coins do
		if not coin.Parent or now > expires then
			coins[coin] = nil
			coin:Destroy()
		end
	end
	if next(coins) == nil then
		return
	end
	for _, player in Players:GetPlayers() do
		local c, d = slime(player)
		if c then
			for coin in coins do
				if (coin.Position - c).Magnitude <= d / 2 + coin.Size.Y / 2 + 1 then
					coins[coin] = nil
					local value = coinValue(player)
					LabManager.AddMoney(player, value)
					fxEvent:FireClient(player, "Coin", coin.Position, value)
					coin:Destroy()
				end
			end
		end
	end
end

-- Someone bought a Money Rain: start now, or right after the one that's falling
local queued = 0
function EventManager.QueueMoneyRain()
	if not raining then
		EventManager.StartMoneyRain()
		return
	end
	queued += 1
end

function EventManager.StartMoneyRain(duration: number?)
	if raining then
		return
	end
	raining = true
	local length = duration or Rain.Duration
	workspace:SetAttribute("MoneyRainUntil", workspace:GetServerTimeNow() + length)
	notifyEvent:FireAllClients("💰 MONEY RAIN! Roll over the gold coins before they vanish!", "good")
	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < length do
			for _, player in Players:GetPlayers() do
				if not player:GetAttribute("Grabbed") then
					dropCoin(player)
				end
			end
			task.wait(1 / Rain.CoinsPerSecond)
		end
		raining = false
		workspace:SetAttribute("MoneyRainUntil", nil)
		if queued > 0 then
			queued -= 1
			task.wait(2)
			EventManager.StartMoneyRain()
		end
	end)
end

-- ─── Daily Mega Object ───────────────────────────────────────────────────────

local mega: { [string]: Model } = {} -- world -> the live Mega toy
local nextMega: { [string]: number } = {} -- world -> os.clock() the next one may appear

function EventManager.SpawnMega(worldId: string, at: CFrame?): Model?
	local id = EconomyConfig.MegaToday(worldId)
	local pos = if at then at.Position else WorldManager.RandomFloorPoint(worldId, true)
	if not id or not pos then
		return nil
	end
	local model = TreasureSpawner.Spawn(worldId, "Legendary", CFrame.new(pos) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0), id, function(m)
		m:SetAttribute("Mega", true) -- TreasureController shows "⭐ MEGA OF THE DAY" over it
		m:SetAttribute("Value", (m:GetAttribute("Value") or 0) * Mega.Mult)
		-- it really is MEGA: bigger to look at, and you need to be bigger to slurp it
		local pivot = m:GetPivot()
		m:ScaleTo(Mega.Scale)
		m:PivotTo(pivot + Vector3.new(0, m:GetExtentsSize().Y * (1 - 1 / Mega.Scale) / 2, 0))
		m:SetAttribute("Size", (m:GetAttribute("Size") or 1) * Mega.Scale)
	end)
	if not model then
		return nil
	end
	mega[worldId] = model
	local def = EconomyConfig.Objects[id]
	local w = EconomyConfig.World(worldId)
	notifyEvent:FireAllClients(string.format("⭐ Today's MEGA %s appeared in the %s! Find it and hold to slurp!",
		def and def.DisplayName or id, w and w.DisplayName or worldId), "good")
	fxEvent:FireAllClients("Mega", worldId, id)
	return model
end

local function hasPlayers(worldId: string): boolean
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("World") == worldId and not player:GetAttribute("AtLab") then
			return true
		end
	end
	return false
end

local function megaStep()
	local now = os.clock()
	for _, w in EconomyConfig.Worlds do
		local live = mega[w.Id]
		if live and (not live.Parent or live:GetAttribute("AbsorbedBy")) then
			mega[w.Id] = nil
			nextMega[w.Id] = now + Mega.Every
			live = nil
		end
		if not live and WorldManager.GetWorld(w.Id) then
			if hasPlayers(w.Id) then
				nextMega[w.Id] = nextMega[w.Id] or now + Mega.FirstDelay
				if now >= nextMega[w.Id] then
					if not EventManager.SpawnMega(w.Id) then
						nextMega[w.Id] = now + 10 -- no floor spot yet; try again soon
					end
				end
			end
		end
	end
end

function EventManager.Init()
	notifyEvent = Remotes.Get("Notify")
	fxEvent = Remotes.Get("EventFx")
	folder = Instance.new("Folder")
	folder.Name = "EventCoins"
	folder.Parent = workspace
end

function EventManager.Start()
	local acc, megaAcc = 0, 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		megaAcc += dt
		if acc >= 0.1 then
			acc = 0
			collectStep()
		end
		if megaAcc >= 1 then
			megaAcc = 0
			megaStep()
		end
	end)
	task.spawn(function()
		task.wait(Rain.FirstDelay)
		while true do
			if #Players:GetPlayers() > 0 then
				EventManager.StartMoneyRain()
			end
			task.wait(Rain.Every)
		end
	end)
end

return EventManager
