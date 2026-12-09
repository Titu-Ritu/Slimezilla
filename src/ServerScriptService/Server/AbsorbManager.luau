--[[
	AbsorbManager (server) — decides what each slime eats. Fully server-side:
	15 times a second it checks which object hitboxes overlap each slime, so a
	client can never absorb something far away or too big.

	Rules (numbers in EconomyConfig.Absorb):
	  • object true size < slime true size * SizeRatio
	  • within slime radius * Reach (+ magnet range)
	  • at most AbsorbsPerSecond (token bucket; Stickiness upgrade raises it)
	  • "heavy" worlds: you must keep touching a toy for EconomyConfig.PickupTime
	    seconds before it comes up (Bedroom = instant). Losing touch resets it.

	Absorbed objects become "carried" (unbanked) entries until Step 3's Lab.
	Player attributes (replicated): CarriedCount, CarriedValue,
	CarriedVisual = "uid:ObjectId:seed;..." (newest last) so every client can
	draw the items floating inside that slime.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EconomyConfig = require(Shared.Config.EconomyConfig)
local Remotes = require(Shared.Remotes)
local SlimeManager = require(script.Parent.SlimeManager)
local WorldManager = require(script.Parent.WorldManager)

local Cfg = EconomyConfig.Absorb
local TICK = 1 / 15

export type CarriedEntry = { Uid: number, Id: string, Seed: number, Size: number, Value: number, World: string, Rarity: string, Mega: boolean?, Merge: number? }

local AbsorbManager = {}

-- Fires (player, entry) after every absorb; AttentionManager listens to this
local absorbedSignal = Instance.new("BindableEvent")
AbsorbManager.Absorbed = absorbedSignal.Event

local states: { [Player]: { Carried: { CarriedEntry }, Tokens: number, NextUid: number, Contact: { [Model]: number }, Discovered: { [string]: boolean } } } = {}
local absorbedEvent: RemoteEvent
local discoveredEvent: RemoteEvent

local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Include

local function absorbRate(player: Player): number
	return Cfg.BaseAbsorbsPerSecond * (player:GetAttribute("StickinessMult") or 1)
end

local function magnetRange(player: Player): number
	return Cfg.BaseMagnetRange + (player:GetAttribute("MagnetRange") or 0)
end

local function publish(player: Player)
	local st = states[player]
	if not st then
		return
	end
	local total = 0
	for _, e in st.Carried do
		total += e.Value
	end
	local visual = {}
	for i = math.max(1, #st.Carried - Cfg.VisibleInside + 1), #st.Carried do
		local e = st.Carried[i]
		table.insert(visual, string.format("%d:%s:%d", e.Uid, e.Id, e.Seed))
	end
	player:SetAttribute("CarriedVisual", table.concat(visual, ";"))
	player:SetAttribute("CarriedCount", #st.Carried)
	player:SetAttribute("CarriedValue", total)
end

local function absorb(player: Player, model: Model)
	local st = states[player]
	model:SetAttribute("AbsorbedBy", player.UserId)
	local hitbox = model.PrimaryPart
	if hitbox then
		hitbox.CanCollide = false
		hitbox.CanQuery = false
		hitbox.CanTouch = false
	end

	st.NextUid += 1
	local entry: CarriedEntry = {
		Uid = st.NextUid,
		Id = model:GetAttribute("ObjectId"),
		Seed = model:GetAttribute("Seed") or 0,
		Size = model:GetAttribute("Size"),
		Value = model:GetAttribute("Value") or 0,
		World = model:GetAttribute("World") or "Bedroom",
		Rarity = model:GetAttribute("Rarity") or "Common", -- Treasures keep their rarity in spills + on pads
		Mega = model:GetAttribute("Mega") == true or nil, -- the Daily Mega Object (Step 9)
	}
	table.insert(st.Carried, entry)
	SlimeManager.ChangeVolume(player, entry.Size, 1)
	publish(player)

	absorbedEvent:FireAllClients(player, entry.Uid, model, entry.Id, entry.Seed, entry.Size)
	-- first time ever for this toy + rarity? (the "NEW!" popup; the collection book in Step 9)
	local key = entry.Id .. "|" .. entry.Rarity
	if not st.Discovered[key] then
		st.Discovered[key] = true
		player:SetAttribute("DiscoveredCount", (player:GetAttribute("DiscoveredCount") or 0) + 1)
		discoveredEvent:FireClient(player, entry.Id, entry.Rarity, entry.Value, entry.World)
	end
	absorbedSignal:Fire(player, entry)
	-- keep the model around briefly so clients can clone it for the slurp animation
	task.delay(1.5, function()
		model:Destroy()
	end)
end

-- Spilled / spat toys: nobody can grab them mid-air, and the slime that
-- dropped them has to wait a moment before it can re-absorb them
local function canPickUp(model: Model, player: Player, now: number): boolean
	if now < (model:GetAttribute("NoPickupUntil") or 0) then
		return false
	end
	return not (model:GetAttribute("OwnerId") == player.UserId and now < (model:GetAttribute("OwnerUntil") or 0))
end

local function stepPlayer(player: Player, dt: number)
	local st = states[player]
	local rate = absorbRate(player)
	st.Tokens = math.min(rate, st.Tokens + rate * dt) -- burst up to one second's worth
	if st.Tokens < 1 or #st.Carried >= Cfg.MaxCarried or player:GetAttribute("Grabbed") then
		return
	end

	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 then
		return
	end
	local world = WorldManager.GetWorld(player:GetAttribute("World") or "")
	if not world then
		return
	end

	local d = character:GetAttribute("PhysicalSize") or 3
	local ground = root.Position.Y - root.Size.Y / 2 - humanoid.HipHeight
	local center = Vector3.new(root.Position.X, ground + d / 2, root.Position.Z)
	overlap.FilterDescendantsInstances = { world.Objects }
	local hits = workspace:GetPartBoundsInRadius(center, d / 2 * Cfg.Reach + magnetRange(player), overlap)

	local mySize = SlimeManager.GetSize(player)
	local now = workspace:GetServerTimeNow()
	local worldId = player:GetAttribute("World")
	local stickiness = player:GetAttribute("StickinessMult")
	local touching = {}
	for _, part in hits do
		local model = part.Parent
		if model and model:IsA("Model") and part == model.PrimaryPart and not model:GetAttribute("AbsorbedBy")
			and not model:GetAttribute("Heavy") -- Heavy Treasures are hold-to-slurp (HeavySlurpManager)
			and canPickUp(model, player, now)
		then
			local size = model:GetAttribute("Size")
			local ready = false
			if size and size < mySize * Cfg.SizeRatio then
				local need = EconomyConfig.PickupTime(worldId, size, mySize, stickiness)
				if need <= 0 then
					ready = true
				else
					touching[model] = true
					local since = st.Contact[model]
					if not since then
						st.Contact[model] = now -- start lifting it
					elseif now - since >= need then
						ready = true
					end
				end
			end
			if ready then
				st.Contact[model] = nil
				absorb(player, model)
				mySize = SlimeManager.GetSize(player)
				st.Tokens -= 1
				if st.Tokens < 1 then
					break
				end
			end
		end
	end
	for model in st.Contact do
		if not touching[model] then
			st.Contact[model] = nil -- rolled off it: start over next time
		end
	end
end

-- Absorb a specific object right now (HeavySlurpManager calls this when a slurp completes)
function AbsorbManager.Absorb(player: Player, model: Model): boolean
	if not states[player] or model:GetAttribute("AbsorbedBy") or not model.Parent then
		return false
	end
	absorb(player, model)
	return true
end

function AbsorbManager.GetCarried(player: Player): { CarriedEntry }
	local st = states[player]
	return if st then st.Carried else {}
end

-- Used by Step 3 (spitting onto pads) and Step 8 (dropping loot)
function AbsorbManager.RemoveCarried(player: Player, uid: number): CarriedEntry?
	local st = states[player]
	if not st then
		return nil
	end
	for i, e in st.Carried do
		if e.Uid == uid then
			table.remove(st.Carried, i)
			SlimeManager.ChangeVolume(player, e.Size, -1)
			publish(player)
			return e
		end
	end
	return nil
end

-- ─── Saving (DataManager) ───────────────────────────────────────────────────

-- Every toy + rarity you've ever eaten, as "Id|Rarity" keys
function AbsorbManager.GetDiscovered(player: Player): { string }
	local st = states[player]
	local keys = {}
	for key in if st then st.Discovered else {} do
		table.insert(keys, key)
	end
	return keys
end

function AbsorbManager.SetDiscovered(player: Player, keys: { string })
	local st = states[player]
	if not st then
		return
	end
	for _, key in keys do
		st.Discovered[key] = true
	end
	local n = 0
	for _ in st.Discovered do
		n += 1
	end
	player:SetAttribute("DiscoveredCount", n)
end

-- Put saved toys back inside your slime (your saved size already includes them)
function AbsorbManager.RestoreCarried(player: Player, entries)
	local st = states[player]
	if not st then
		return
	end
	for _, e in entries do
		if EconomyConfig.Objects[e.Id] and #st.Carried < Cfg.MaxCarried then
			st.NextUid += 1
			table.insert(st.Carried, {
				Uid = st.NextUid,
				Id = e.Id,
				Seed = e.Seed or 0,
				Size = e.Size or EconomyConfig.Objects[e.Id].Size,
				Value = e.Value or EconomyConfig.Objects[e.Id].Value,
				World = e.World or EconomyConfig.Objects[e.Id].World,
				Rarity = e.Rarity or "Common",
				Mega = e.Mega == true or nil,
			})
		end
	end
	publish(player)
end

-- Rebirth: everything inside you is gone (the caller resets your size)
function AbsorbManager.ClearCarried(player: Player)
	local st = states[player]
	if st then
		table.clear(st.Carried)
		publish(player)
	end
end

function AbsorbManager.Init()
	absorbedEvent = Remotes.Get("Absorbed")
	discoveredEvent = Remotes.Get("Discovered")
end

function AbsorbManager.Start()
	local function onPlayer(player: Player)
		states[player] = { Carried = {}, Tokens = 0, NextUid = 0, Contact = {}, Discovered = {} } -- DataManager restores Discovered + Carried
		publish(player)
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, p in Players:GetPlayers() do
		onPlayer(p)
	end
	Players.PlayerRemoving:Connect(function(player)
		task.defer(function() -- after DataManager has read it for the final save
			states[player] = nil
		end)
	end)

	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < TICK then
			return
		end
		local step = acc
		acc = 0
		for player in states do
			stepPlayer(player, step)
		end
	end)
end

return AbsorbManager
