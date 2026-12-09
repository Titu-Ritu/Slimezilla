--[[
	AttentionManager (server) — owns every player's Attention Meter (0–100).

	Player attributes (replicate to the HUD):
	  Attention       number 0–100
	  AttentionAlert  true once the meter hit 100 (cleared by the Guardian / Lab)

	API:
	  AttentionManager.Alerted:Connect(function(player) end)  -- meter just hit 100
	  AttentionManager.Get(player) / Add(player, amount) / Reset(player)
	  AttentionManager.SetGrace(player, seconds)  -- ignore all fills for a while
	  AttentionManager.ClearAlert(player)
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GuardianConfig = require(Shared.Config.GuardianConfig)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local SlimeManager = require(script.Parent.SlimeManager)
local AbsorbManager = require(script.Parent.AbsorbManager)

local Cfg = GuardianConfig.Attention

local AttentionManager = {}

local alertedEvent = Instance.new("BindableEvent")
AttentionManager.Alerted = alertedEvent.Event

type State = { Value: number, Published: number, Combo: number, LastAbsorb: number, Alert: boolean, GraceUntil: number, History: { { T: number, P: Vector3 } } }

local SPEED_WINDOW = 0.6 -- seconds of movement history used to measure speed
local states: { [Player]: State } = {}

local function publish(player: Player, st: State)
	-- only send meaningful changes over the network
	if math.abs(st.Value - st.Published) >= 0.25 or (st.Value == 0 and st.Published ~= 0) or (st.Value >= Cfg.Max and st.Published < Cfg.Max) then
		st.Published = st.Value
		player:SetAttribute("Attention", math.floor(st.Value * 10 + 0.5) / 10)
	end
	if player:GetAttribute("AttentionAlert") ~= st.Alert then
		player:SetAttribute("AttentionAlert", st.Alert)
	end
end

local function setValue(player: Player, st: State, value: number)
	st.Value = math.clamp(value, 0, Cfg.Max)
	if not st.Alert and st.Value >= Cfg.Max then
		st.Alert = true
		alertedEvent:Fire(player)
	end
	publish(player, st)
end

function AttentionManager.Get(player: Player): number
	local st = states[player]
	return if st then st.Value else 0
end

-- Spawn protection (Player attribute ProtectedUntil, server time): no filling
local function isProtected(player: Player): boolean
	return (player:GetAttribute("ProtectedUntil") or 0) > workspace:GetServerTimeNow()
end

function AttentionManager.Add(player: Player, amount: number)
	local st = states[player]
	if st and (amount < 0 or (os.clock() >= st.GraceUntil and not isProtected(player))) then
		setValue(player, st, st.Value + amount)
	end
end

function AttentionManager.Reset(player: Player)
	local st = states[player]
	if st then
		st.Alert = false
		st.Combo = 0
		setValue(player, st, 0)
	end
end

function AttentionManager.ClearAlert(player: Player)
	local st = states[player]
	if st then
		st.Alert = false
		publish(player, st)
	end
end

-- Grace window: the meter can't fill (used after escaping a Guardian)
function AttentionManager.SetGrace(player: Player, seconds: number)
	local st = states[player]
	if st then
		st.GraceUntil = os.clock() + seconds
	end
end

-- Noise multiplier: 1 far from the Guardian, up to 1 + NearGuardianBoost right next to her
local function nearGuardianMult(player: Player): number
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local folder = workspace:FindFirstChild("Guardians")
	if not root or not folder then
		return 1
	end
	local world = player:GetAttribute("World")
	local best = math.huge
	for _, g in folder:GetChildren() do
		local gRoot = g:IsA("Model") and g.PrimaryPart
		if gRoot and g:GetAttribute("World") == world then
			local d = Vector3.new(gRoot.Position.X - root.Position.X, 0, gRoot.Position.Z - root.Position.Z).Magnitude
			best = math.min(best, d)
		end
	end
	local closeness = math.clamp(1 - best / Cfg.NearGuardianRange, 0, 1)
	-- 🥷 Stealth upgrade: every bit of noise counts less
	return (1 + Cfg.NearGuardianBoost * closeness) * (player:GetAttribute("StealthMult") or 1)
end

-- other systems (runaway chases, slurping) use this so their noise also grows near the Guardian
function AttentionManager.NoiseMult(player: Player): number
	return nearGuardianMult(player)
end

-- One-time spikes when absorbing: base + combo + big/rare bonuses (louder near the Guardian)
local function onAbsorbed(player: Player, entry)
	local st = states[player]
	if not st or player:GetAttribute("AtLab") then
		return
	end
	local cfg = GuardianConfig.AttentionFor(player:GetAttribute("World"))
	if not cfg then
		return
	end
	local now = os.clock()
	st.Combo = if now - st.LastAbsorb <= Cfg.ComboWindow then math.min(st.Combo + 1, Cfg.ComboMax) else 0
	st.LastAbsorb = now

	local amount = cfg.AbsorbSpike + cfg.ComboSpike * st.Combo
	if entry.Size / SlimeManager.GetSize(player) >= cfg.BigObjectRatio then
		amount += cfg.BigSpike
	end
	if entry.Rarity and entry.Rarity ~= "Common" then
		amount += cfg.RareSpike
	end
	AttentionManager.Add(player, amount * nearGuardianMult(player))
end

local function tick(dt: number)
	for player, st in states do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local cfg = GuardianConfig.AttentionFor(player:GetAttribute("World"))

		local delta
		if player:GetAttribute("AtLab") or not cfg or not root or not humanoid then
			table.clear(st.History)
			delta = -Cfg.LabDrainPerSecond
			if st.Alert and st.Value <= 0 then
				st.Alert = false -- safely home: the alert is over
			end
		else
			-- Speed from real movement over a short window. The server's copy of a
			-- client-owned velocity is unreliable, and positions arrive in uneven
			-- bursts, so single ticks can wrongly read "standing still".
			local now = os.clock()
			local pos = Vector3.new(root.Position.X, 0, root.Position.Z)
			local h = st.History
			if #h > 0 and (pos - h[#h].P).Magnitude > 40 then
				table.clear(h) -- a teleport, not movement
			end
			table.insert(h, { T = now, P = pos })
			while #h > 2 and now - h[2].T >= SPEED_WINDOW do
				table.remove(h, 1)
			end
			local elapsed = now - h[1].T
			local speed = if elapsed > 0.1 then (pos - h[1].P).Magnitude / elapsed else 0
			local walk = math.max(humanoid.WalkSpeed, 1)
			if player:GetAttribute("Hidden") then
				delta = -cfg.HiddenDrain
			elseif speed < 0.5 then
				delta = -cfg.StillDrain
			elseif speed < walk * Cfg.SneakSpeedFraction then
				delta = -cfg.SneakDrain
			elseif os.clock() < st.GraceUntil or isProtected(player) then
				delta = 0
			else
				local d = character:GetAttribute("PhysicalSize") or EconomyConfig.Slime.StartSize
				local doublings = math.max(0, math.log(d / EconomyConfig.Slime.StartSize, 2))
				local fill = cfg.MoveFill + cfg.SizeFillPerDoubling * doublings
				delta = fill * math.clamp(speed / walk, 0, 1.3) * nearGuardianMult(player)
			end
		end
		if delta ~= 0 then
			setValue(player, st, st.Value + delta * dt)
		else
			publish(player, st)
		end
	end
end

function AttentionManager.Init() end

function AttentionManager.Start()
	local function onPlayer(player: Player)
		states[player] = { Value = 0, Published = -1, Combo = 0, LastAbsorb = 0, Alert = false, GraceUntil = 0, History = {} }
		publish(player, states[player])
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, p in Players:GetPlayers() do
		onPlayer(p)
	end
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
	end)

	AbsorbManager.Absorbed:Connect(onAbsorbed)

	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= Cfg.TickInterval then
			tick(acc)
			acc = 0
		end
	end)
end

return AttentionManager
