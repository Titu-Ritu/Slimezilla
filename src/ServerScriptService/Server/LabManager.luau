--[[
	LabManager (server) — Slime Labs, display pads, spitting and income.

	  • Every player gets a lab plot on the Plaza (Player attribute "Plot").
	  • Spit OUTSIDE the Lab (in a world): SpillManager spits a few of your
	    biggest toys onto the floor so you shrink (anyone can pick them up).
	  • At your own lab, SPIT opens the pad picker (client). LabRequest lets you
	    put chosen toys on pads ("Place"), toss pad toys into the Toy Box
	    ("Toss"), fill pads with your best ("Auto"), or spit the rest into the
	    box ("Box", same as SpitRequest at the lab). Each toy into the box pays
	    once by rarity (EconomyConfig.Box.Pay) and the heap in the box grows.
	    Each spat toy shrinks you.
	  • Every IncomeInterval, each player earns the sum of their pad values.
	  • MERGING (Step 9): 3 of the same toy on your pads squish into one Giant
	    (x5), 3 Giants into a Colossal (x25) — EconomyConfig.Merge. Remote Merged.
	  • SendHome teleports you to your lab (DrainManager calls it after a drain,
	    Guardians after a catch). The Plaza portal opens the world picker;
	    TravelRequest buys a world (once) and sends you there.

	Player attributes: Money, Income (per second), PadCount, Plot, AtLab, BoxCount, BoxEarned.
	Pads and labs can never be touched by other players: only the owner's own
	SpitRequest ever changes them.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EconomyConfig = require(Shared.Config.EconomyConfig)
local GuardianConfig = require(Shared.Config.GuardianConfig)
local TreasureConfig = require(Shared.Config.TreasureConfig)
local ObjectFactory = require(Shared.ObjectFactory)
local Format = require(Shared.Format)
local Remotes = require(Shared.Remotes)
local AbsorbManager = require(script.Parent.AbsorbManager)
local WorldManager = require(script.Parent.WorldManager)
local SpillManager = require(script.Parent.SpillManager)
local LabPlaza = require(script.Parent.Worlds.LabPlaza)

local Cfg = EconomyConfig.Lab
local BoxCfg = EconomyConfig.Box

local LabManager = {}

local ensureBoxLabel

local plaza
local playerPlot: { [Player]: any } = {}
local spitting: { [Player]: boolean } = {}
local lastSpit: { [Player]: number } = {}
local lastTeleport: { [Player]: number } = {}

local spatEvent: RemoteEvent
local notifyEvent: RemoteEvent
local mergedEvent: RemoteEvent
local MergeCfg = EconomyConfig.Merge

local function notify(player: Player, text: string, kind: string?)
	notifyEvent:FireClient(player, text, kind or "info")
end

local function worldScale(worldId: string): number
	local def = WorldManager.GetDef(worldId)
	return if def then def.Scale else 1
end

-- ─── Money ───────────────────────────────────────────────────────────────────

function LabManager.Notify(player: Player, text: string, kind: string?)
	notify(player, text, kind)
end

function LabManager.GetMoney(player: Player): number
	return player:GetAttribute("Money") or 0
end

function LabManager.AddMoney(player: Player, amount: number)
	player:SetAttribute("Money", LabManager.GetMoney(player) + amount)
end

local function recomputeIncome(player: Player)
	local plot = playerPlot[player]
	local total = 0
	if plot then
		for i = 1, plot.PadCount do
			local e = plot.Pads[i]
			if e then
				total += e.Value
			end
		end
	end
	player:SetAttribute("Income", total * (player:GetAttribute("MoneyMult") or 1))
end

function LabManager.RecomputeIncome(player: Player)
	recomputeIncome(player)
end

-- x5 for a Giant, x25 for a Colossal
local function mergeMult(tier: number?): number
	local t = EconomyConfig.MergeTier(tier)
	return if t then t.Mult else 1
end

-- ─── Pads ────────────────────────────────────────────────────────────────────

local function setPadObject(plot, index: number, entry)
	local old = plot.PadModels[index]
	if old then
		old:Destroy()
		plot.PadModels[index] = nil
	end
	plot.Pads[index] = entry or false
	if not entry then
		return
	end
	local physical = EconomyConfig.Objects[entry.Id].Size / worldScale(entry.World)
	local display = math.clamp(physical, Cfg.PadDisplayMin, Cfg.PadDisplayMax)
	local tier = EconomyConfig.MergeTier(entry.Merge)
	if tier then
		display *= tier.Scale -- merged toys stand taller on their pad
	end
	local model = ObjectFactory.Create(entry.Id, worldScale(entry.World), Random.new(entry.Seed), display)
	local hitbox = model.PrimaryPart
	if hitbox then
		hitbox.CanCollide = false
		hitbox.CanQuery = false
		hitbox.CanTouch = false
	end
	model:PivotTo(plot.Slots[index] * CFrame.new(0, 0.6, 0) * CFrame.Angles(0, math.random() * math.pi * 2, 0))
	model:SetAttribute("PadIndex", index)
	model:SetAttribute("SpitUid", entry.Uid)
	model:SetAttribute("Value", entry.Value)
	if entry.Rarity and entry.Rarity ~= "Common" then
		model:SetAttribute("Rarity", entry.Rarity) -- Treasures keep glowing on your pads
	end
	if entry.Merge then
		model:SetAttribute("Merge", entry.Merge)
	end
	if entry.Mega then
		model:SetAttribute("Mega", true)
	end
	model.Parent = plot.ObjectsFolder
	plot.PadModels[index] = model
end

-- Grow or shrink how many pads a player owns (Step 5's shop calls this)
function LabManager.SetPadCount(player: Player, count: number)
	local plot = playerPlot[player]
	count = math.clamp(count, 0, Cfg.MaxPads)
	player:SetAttribute("PadCount", count)
	if not plot then
		return
	end
	for i = 1, Cfg.MaxPads do
		LabPlaza.SetPedestal(plot, i, i <= count)
		if i > count and plot.Pads[i] then
			setPadObject(plot, i, nil)
		end
	end
	plot.PadCount = count
	recomputeIncome(player)
end

-- ─── Toy Box ─────────────────────────────────────────────────────────────────

local function boxPay(entry, player: Player?): number
	local world = EconomyConfig.World(entry.World)
	local mult = (if world then world.ValueMult else 1) * mergeMult(entry.Merge)
	if entry.Mega then
		mult *= EconomyConfig.Events.Mega.Mult
	end
	if player then
		mult *= (player:GetAttribute("MoneyMult") or 1) * (player:GetAttribute("BoxMult") or 1) -- rebirths + book pages, 📦 Box Bonus
	end
	return (BoxCfg.Pay[entry.Rarity or "Common"] or BoxCfg.Pay.Common) * mult
end

-- Heap height above the box floor: reaches the rim at RimCount toys, then grows slowly
local HEAP_RIM = LabPlaza.BOX_SIZE.Y - LabPlaza.BOX_WALL
local HEAP_K = -BoxCfg.RimCount / math.log(1 - (HEAP_RIM - 0.5) / (BoxCfg.MaxHeight - 0.5))
local function heapHeight(count: number): number
	if count <= 0 then
		return 0
	end
	return 0.5 + (BoxCfg.MaxHeight - 0.5) * (1 - math.exp(-count / HEAP_K))
end

-- The heap always fits INSIDE the box walls: it only ever grows upward
local HEAP_INNER = LabPlaza.BOX_SIZE.X - 2 * LabPlaza.BOX_WALL - 0.3
local DOME_MIN = 0.7 -- a gentle mound on top even before the heap reaches the rim

-- fill = flat-topped part inside the box (up to the rim), dome = rounded top above it
local function heapShape(h: number): (number, number)
	local fill = math.max(0, math.min(h, HEAP_RIM) - DOME_MIN)
	return fill, h - fill
end

local HEAP_COLOR = Color3.fromRGB(186, 150, 196)

local function heapPart(plot, name: string, sphere: boolean): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Material = Enum.Material.SmoothPlastic
	part.Color = HEAP_COLOR
	if sphere then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
	end
	part.Parent = plot.PileFolder
	return part
end

local function refreshHeap(plot)
	local h = heapHeight(plot.BoxCount)
	local fill, dome = heapShape(h)
	local floor = plot.BoxFloor
	if h > 0 and not plot.Mound then
		plot.Mound = heapPart(plot, "HeapDome", true)
		plot.HeapFill = heapPart(plot, "HeapFill", false)
	end
	if plot.Mound then
		-- the dome's widest point sits at the top of the fill, which is inside the walls,
		-- so nothing ever pokes out of the sides, only out of the top
		plot.Mound.Size = Vector3.new(HEAP_INNER, math.max(dome, 0.05) * 2, HEAP_INNER)
		plot.Mound.CFrame = floor * CFrame.new(0, fill, 0)
		plot.Mound.Transparency = if h > 0 then 0 else 1
		plot.HeapFill.Size = Vector3.new(HEAP_INNER, math.max(fill, 0.05), HEAP_INNER)
		plot.HeapFill.CFrame = floor * CFrame.new(0, math.max(fill, 0.05) / 2, 0)
		plot.HeapFill.Transparency = if fill > 0 then 0 else 1
	end
	plot.Folder:SetAttribute("BoxCount", plot.BoxCount)
	plot.Folder:SetAttribute("BoxTop", (floor * CFrame.new(0, h, 0)).Position)
	if plot.BoxLabel then
		plot.BoxLabel.Text = "📦 " .. plot.BoxCount .. (if plot.BoxCount == 1 then " toy" else " toys")
		-- the counter floats just above the top of the toy mountain
		local anchor = plot.BoxLabel.Parent and plot.BoxLabel.Parent.Parent
		if anchor and anchor:IsA("BasePart") then
			anchor.CFrame = floor * CFrame.new(0, math.max(LabPlaza.BOX_SIZE.Y, h) + 4, 0)
		end
	end
end

-- A toy sits on top of the heap (older ones get buried as the heap grows)
local function addPileModel(plot, entry)
	if not plot.Owner then
		return
	end
	local h = heapHeight(plot.BoxCount)
	local fill, dome = heapShape(h)
	local half = HEAP_INNER / 2
	local physical = EconomyConfig.Objects[entry.Id].Size / worldScale(entry.World)
	local display = math.clamp(physical, 1.6, 3.4)
	local model = ObjectFactory.Create(entry.Id, worldScale(entry.World), Random.new(entry.Seed), display)
	if model.PrimaryPart then
		model.PrimaryPart.CanCollide = false
		model.PrimaryPart.CanQuery = false
		model.PrimaryPart.CanTouch = false
	end
	-- keep the whole toy inside the walls: its centre stays a toy-radius away from them
	local r = math.random() * math.max(0, half - display * 0.6)
	local a = math.random() * math.pi * 2
	local y = fill + dome * math.sqrt(math.max(0, 1 - (r / half) ^ 2)) - display * 0.25
	model:PivotTo(plot.BoxFloor * CFrame.new(math.cos(a) * r, y, math.sin(a) * r)
		* CFrame.Angles(math.random() - 0.5, math.random() * math.pi * 2, math.random() - 0.5))
	model.Parent = plot.PileFolder
	table.insert(plot.PileModels, model)
	if #plot.PileModels > BoxCfg.PileModels then
		table.remove(plot.PileModels, 1):Destroy()
	end
end

local function clearBox(plot)
	for _, m in plot.PileModels or {} do
		m:Destroy()
	end
	plot.PileModels = {}
	if plot.HeapFill then
		plot.HeapFill:Destroy()
		plot.HeapFill = nil
	end
	if plot.Mound then
		plot.Mound:Destroy()
		plot.Mound = nil
	end
	plot.BoxCount = 0
	refreshHeap(plot)
end

-- One toy into the box: pay out, grow the heap. Returns the payout.
local function putInBox(player: Player, plot, entry, flightTime: number): number
	local pay = boxPay(entry, player)
	LabManager.AddMoney(player, pay)
	plot.BoxCount += 1
	player:SetAttribute("BoxCount", plot.BoxCount)
	player:SetAttribute("BoxEarned", (player:GetAttribute("BoxEarned") or 0) + pay)
	task.delay(flightTime, function()
		if playerPlot[player] == plot then
			refreshHeap(plot)
			addPileModel(plot, entry)
		end
	end)
	return pay
end

-- ─── Spitting ────────────────────────────────────────────────────────────────

local BOX_FLIGHT = 0.45 -- matches the client's flight time into the box

local function horizontalDistance(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

-- server-checked, so it can't be faked
local function inOwnLab(player: Player): boolean
	local plot = playerPlot[player]
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not plot or not root then
		return false
	end
	return horizontalDistance(root.Position, plot.Center) <= LabPlaza.PLOT_HALF + 4
		and math.abs(root.Position.Y - plot.Center.Y) <= 60
end

local function fireSpat(player: Player, plot, uid: number, padIndex: number, amount: number, toBox: boolean, entry)
	spatEvent:FireAllClients(player, uid, padIndex, amount, plot.Index, toBox, entry.Id, entry.Seed)
end

-- carried toy -> pad (fire BEFORE changing state so clients can grab the floating item first)
local function placeOnPad(player: Player, plot, entry, padIndex: number)
	fireSpat(player, plot, entry.Uid, padIndex, 0, false, entry)
	AbsorbManager.RemoveCarried(player, entry.Uid) -- shrinks the slime
	setPadObject(plot, padIndex, entry)
	recomputeIncome(player)
end

-- pad toy -> box
local function tossFromPad(player: Player, plot, padIndex: number)
	local entry = plot.Pads[padIndex]
	if not entry then
		return
	end
	fireSpat(player, plot, 0, -padIndex, boxPay(entry, player), true, entry)
	setPadObject(plot, padIndex, nil)
	putInBox(player, plot, entry, BOX_FLIGHT)
	recomputeIncome(player)
end

-- carried toy -> box
local function boxCarried(player: Player, plot, entry)
	fireSpat(player, plot, entry.Uid, 0, boxPay(entry, player), true, entry)
	AbsorbManager.RemoveCarried(player, entry.Uid)
	putInBox(player, plot, entry, BOX_FLIGHT)
end

local function freePad(plot): number?
	for i = 1, plot.PadCount do
		if not plot.Pads[i] then
			return i
		end
	end
	return nil
end

-- ─── Merging ─────────────────────────────────────────────────────────────────

-- toys merge with exact twins only (same toy, rarity, world and size tier)
local function mergeKey(e): string?
	if not e or e.Mega or (e.Merge or 0) >= #MergeCfg.Tiers then
		return nil
	end
	return e.Id .. "|" .. (e.Rarity or "Common") .. "|" .. e.World .. "|" .. (e.Merge or 0)
end

-- Any 3 twins on the pads become one bigger toy on the first of their pads.
-- Keeps going (3 Giants -> Colossal). Returns how many merges happened.
local function tryMerge(player: Player, plot): number
	local merges = 0
	local again = true
	while again do
		again = false
		local groups = {}
		for i = 1, plot.PadCount do
			local k = mergeKey(plot.Pads[i])
			if k then
				groups[k] = groups[k] or {}
				table.insert(groups[k], i)
				if #groups[k] >= MergeCfg.Count then
					local pads = groups[k]
					local base = plot.Pads[pads[1]]
					local tier = (base.Merge or 0) + 1
					local merged = table.clone(base)
					merged.Merge = tier
					merged.Value = base.Value / mergeMult(base.Merge) * mergeMult(tier)
					mergedEvent:FireAllClients(player, plot.Index, pads, pads[1], base.Id, tier)
					for j = 2, #pads do
						setPadObject(plot, pads[j], nil)
					end
					setPadObject(plot, pads[1], merged)
					merges += 1
					again = true
					break
				end
			end
		end
	end
	if merges > 0 then
		recomputeIncome(player)
		local t = EconomyConfig.MergeTier(math.min(merges, #MergeCfg.Tiers))
		notify(player, string.format("%s MERGE! 3 toys became one %s toy — 2 pads are free again!", t.Emoji, string.upper(t.Name)), "good")
	end
	return merges
end

-- Pads full, but 2 twins of this toy are already on them? It merges straight in.
local function mergeInto(player: Player, plot, entry): boolean
	local key = mergeKey(entry)
	if not key then
		return false
	end
	local twins = {}
	for i = 1, plot.PadCount do
		if mergeKey(plot.Pads[i]) == key then
			table.insert(twins, i)
		end
	end
	if #twins < MergeCfg.Count - 1 then
		return false
	end
	local target = twins[1]
	fireSpat(player, plot, entry.Uid, target, 0, false, entry)
	AbsorbManager.RemoveCarried(player, entry.Uid)
	local base = plot.Pads[target]
	local tier = (base.Merge or 0) + 1
	local merged = table.clone(base)
	merged.Merge = tier
	merged.Value = base.Value / mergeMult(base.Merge) * mergeMult(tier)
	local used = { target }
	for j = 2, MergeCfg.Count - 1 do
		table.insert(used, twins[j])
	end
	mergedEvent:FireAllClients(player, plot.Index, used, target, base.Id, tier)
	for j = 2, #used do
		setPadObject(plot, used[j], nil)
	end
	setPadObject(plot, target, merged)
	local t = EconomyConfig.MergeTier(tier)
	notify(player, string.format("%s MERGE! 3 toys became one %s toy — pads are free again!", t.Emoji, string.upper(t.Name)), "good")
	tryMerge(player, plot) -- maybe 3 Giants now
	recomputeIncome(player)
	return true
end

-- Everything still inside you streams into the box (pa-pa-pa-pa!)
local function boxAll(player: Player)
	local plot = playerPlot[player]
	local carried = table.clone(AbsorbManager.GetCarried(player))
	if #carried == 0 then
		notify(player, "Your slime is empty! Go eat some toys 🍭", "warn")
		return
	end
	table.sort(carried, function(a, b)
		return boxPay(a) < boxPay(b) -- best for last
	end)
	local interval = math.clamp(BoxCfg.SpitTime / #carried, BoxCfg.MinInterval, Cfg.SpitInterval)
	spitting[player] = true
	task.spawn(function()
		local total = 0
		for _, e in carried do
			if not player.Parent or playerPlot[player] ~= plot then
				break
			end
			boxCarried(player, plot, e)
			total += boxPay(e, player)
			task.wait(interval)
		end
		if player.Parent and total > 0 then
			notify(player, string.format("📦 %d toys into the box! +%s", #carried, Format.Money(total)), "good")
		end
		spitting[player] = nil
	end)
end

-- "Best on pads": your best toys go on your pads (weaker pad toys go into the box).
-- The rest stay inside you.
local function autoPick(player: Player)
	local plot = playerPlot[player]
	local candidates = {}
	for _, e in AbsorbManager.GetCarried(player) do
		table.insert(candidates, { Entry = e, Carried = true })
	end
	for i = 1, plot.PadCount do
		local e = plot.Pads[i]
		if e then
			table.insert(candidates, { Entry = e, Carried = false, Pad = i })
		end
	end
	table.sort(candidates, function(a, b)
		if a.Entry.Value ~= b.Entry.Value then
			return a.Entry.Value > b.Entry.Value
		end
		return (not a.Carried) and b.Carried -- ties keep what's already on a pad
	end)
	local keep = {}
	for i = 1, math.min(plot.PadCount, #candidates) do
		keep[candidates[i]] = true
	end
	spitting[player] = true
	for _, c in candidates do
		if not c.Carried and not keep[c] then
			tossFromPad(player, plot, c.Pad)
			task.wait(Cfg.SpitInterval)
		end
	end
	for _, c in candidates do
		if c.Carried and keep[c] and player.Parent then
			local pad = freePad(plot)
			if not pad then
				break
			end
			placeOnPad(player, plot, c.Entry, pad)
			task.wait(Cfg.SpitInterval)
			if tryMerge(player, plot) > 0 then
				task.wait(0.5) -- let the merge play before the next toy lands
			end
		end
	end
	spitting[player] = nil
end

-- What the pad picker shows
local function labState(player: Player, err: string?)
	local plot = playerPlot[player]
	local groups, order = {}, {}
	for _, e in AbsorbManager.GetCarried(player) do
		local key = e.Id .. "|" .. (e.Rarity or "Common") .. "|" .. e.World .. (if e.Mega then "|Mega" else "")
		local g = groups[key]
		if not g then
			local def = EconomyConfig.Objects[e.Id]
			g = {
				Id = e.Id,
				Rarity = e.Rarity or "Common",
				Name = EconomyConfig.SizeName(TreasureConfig.FullName(def and def.DisplayName or e.Id, e.Rarity), nil, e.Mega),
				Mega = e.Mega,
				Value = e.Value,
				BoxPay = boxPay(e, player),
				Seed = e.Seed,
				Count = 0,
			}
			groups[key] = g
			table.insert(order, g)
		end
		g.Count += 1
		g.Value = math.max(g.Value, e.Value)
	end
	table.sort(order, function(a, b)
		if a.Value ~= b.Value then
			return a.Value > b.Value
		end
		return a.Name < b.Name
	end)
	local pads = {}
	for i = 1, (plot and plot.PadCount or 0) do
		local e = plot.Pads[i]
		if e then
			local def = EconomyConfig.Objects[e.Id]
			pads[i] = {
				Id = e.Id,
				Rarity = e.Rarity or "Common",
				Name = EconomyConfig.SizeName(TreasureConfig.FullName(def and def.DisplayName or e.Id, e.Rarity), e.Merge, e.Mega),
				Merge = e.Merge,
				Mega = e.Mega,
				Value = e.Value,
				BoxPay = boxPay(e, player),
				Seed = e.Seed,
			}
		else
			pads[i] = false
		end
	end
	return {
		Carried = order,
		Pads = pads,
		PadCount = plot and plot.PadCount or 0,
		BoxCount = plot and plot.BoxCount or 0,
		MoneyMult = player:GetAttribute("MoneyMult") or 1,
		Busy = spitting[player] == true,
		Error = err,
	}
end

local lastRequest: { [Player]: number } = {}

local function onLabRequest(player: Player, action: any, a: any, b: any)
	local now = os.clock()
	if action ~= "Info" then
		if now - (lastRequest[player] or 0) < 0.12 then
			return labState(player, nil) -- spam protection (looking is always free)
		end
		lastRequest[player] = now
	end
	local plot = playerPlot[player]
	if not plot or not inOwnLab(player) then
		return labState(player, "Go to your Lab first! 🏠")
	end
	if action == "Info" then
		return labState(player, nil)
	end
	if spitting[player] then
		return labState(player, nil)
	end
	if action == "Place" and type(a) == "string" and type(b) == "string" then
		local pad = freePad(plot)
		local best
		for _, e in AbsorbManager.GetCarried(player) do
			if e.Id == a and (e.Rarity or "Common") == b and (not best or e.Value > best.Value) then
				best = e
			end
		end
		if not pad then
			if best and mergeInto(player, plot, best) then
				return labState(player, nil)
			end
			return labState(player, "Your pads are full! Tap a pad toy to put it in the box 📦")
		end
		if best then
			placeOnPad(player, plot, best, pad)
			tryMerge(player, plot)
		end
	elseif action == "Toss" and type(a) == "number" then
		local i = math.floor(a)
		if i >= 1 and i <= plot.PadCount and plot.Pads[i] then
			tossFromPad(player, plot, i)
		end
	elseif action == "Auto" then
		autoPick(player)
	elseif action == "Box" then
		boxAll(player)
	end
	return labState(player, nil)
end

local function onSpitRequest(player: Player)
	if not playerPlot[player] or not player.Character then
		return
	end
	if not inOwnLab(player) then
		if not player:GetAttribute("AtLab") and WorldManager.GetWorld(player:GetAttribute("World") or "") then
			SpillManager.SpitOut(player) -- out in a world: drop a few toys to shrink
		else
			notify(player, "Go to your Lab to spit! 🏠", "warn")
		end
		return
	end
	local now = os.clock()
	if spitting[player] or now - (lastSpit[player] or 0) < Cfg.SpitCooldown then
		return
	end
	lastSpit[player] = now
	boxAll(player)
end

-- ─── Teleports ───────────────────────────────────────────────────────────────

local function teleport(player: Player, cf: CFrame)
	local character = player.Character
	if not character then
		return
	end
	local d = character:GetAttribute("PhysicalSize") or 3
	local target = cf + Vector3.new(0, d * 0.65 + 1, 0)
	-- let go of a training station first, or it would pull you straight back
	local root = character:FindFirstChild("HumanoidRootPart")
	local lock = root and root:FindFirstChild("TrainLock")
	if lock then
		lock:Destroy()
	end
	pcall(function()
		player:RequestStreamAroundAsync(target.Position) -- load the area first so we don't fall
	end)
	character:PivotTo(target)
end

-- ─── World travel ────────────────────────────────────────────────────────────
-- The Plaza portal opens the world picker (client). Worlds are bought once with
-- money (EconomyConfig.Worlds[i].UnlockCost); the list lives in the player
-- attribute "UnlockedWorlds" ("Bedroom,Kitchen,..."), saved by DataManager.

local function unlockedSet(player: Player): { [string]: boolean }
	local set = { Bedroom = true }
	for id in string.gmatch(player:GetAttribute("UnlockedWorlds") or "", "[^,]+") do
		set[id] = true
	end
	return set
end

function LabManager.IsUnlocked(player: Player, worldId: string): boolean
	return unlockedSet(player)[worldId] == true
end

function LabManager.Unlock(player: Player, worldId: string)
	local set = unlockedSet(player)
	set[worldId] = true
	local list = {}
	for _, def in EconomyConfig.Worlds do
		if set[def.Id] then
			table.insert(list, def.Id)
		end
	end
	player:SetAttribute("UnlockedWorlds", table.concat(list, ","))
end

-- Send a player into a world (spawn protection, their size rebases to that world)
function LabManager.TravelTo(player: Player, worldId: string)
	player:SetAttribute("World", worldId)
	player:SetAttribute("AtLab", false)
	-- spawn protection: a few seconds where Attention can't fill and Guardians can't grab you
	player:SetAttribute("ProtectedUntil", workspace:GetServerTimeNow() + GuardianConfig.Catch.ProtectTime)
	teleport(player, WorldManager.GetSpawnCFrame(worldId))
end

local function onTravelRequest(player: Player, worldId: any)
	local unlocked = player:GetAttribute("UnlockedWorlds") or "Bedroom"
	if type(worldId) ~= "string" then
		return { Ok = false, Unlocked = unlocked }
	end
	local def = EconomyConfig.World(worldId)
	if not def or not WorldManager.GetWorld(worldId) then
		return { Ok = false, Error = "That world isn't open yet! 🚧", Unlocked = unlocked }
	end
	if not player:GetAttribute("AtLab") then
		return { Ok = false, Error = "Go to the Plaza portal first! 🌍", Unlocked = unlocked }
	end
	local now = os.clock()
	if now - (lastTeleport[player] or 0) < 1 then
		return { Ok = false, Unlocked = unlocked }
	end
	if not LabManager.IsUnlocked(player, worldId) then
		local prev = EconomyConfig.PreviousWorld(worldId)
		if prev and not LabManager.IsUnlocked(player, prev.Id) then
			return { Ok = false, Error = string.format("Unlock the %s %s first! 🔒", prev.Emoji or "", prev.DisplayName), Unlocked = unlocked }
		end
		local cost = def.UnlockCost or 0
		if LabManager.GetMoney(player) < cost then
			return { Ok = false, Error = string.format("You need %s to unlock the %s! 💰", Format.Money(cost), def.DisplayName), Unlocked = unlocked }
		end
		LabManager.AddMoney(player, -cost)
		LabManager.Unlock(player, worldId)
		notify(player, string.format("%s %s unlocked! Off you go! 🎉", def.Emoji or "", def.DisplayName), "good")
	end
	lastTeleport[player] = now
	LabManager.TravelTo(player, worldId)
	return { Ok = true, Unlocked = player:GetAttribute("UnlockedWorlds") or "Bedroom" }
end

local openWorldsEvent: RemoteEvent
local lastPortalOpen: { [Player]: number } = {}

local function onPortalTouched(hit: BasePart)
	local character = hit:FindFirstAncestorOfClass("Model")
	local player = character and Players:GetPlayerFromCharacter(character)
	if not player then
		return
	end
	local now = os.clock()
	if now - (lastPortalOpen[player] or 0) < 2.5 then
		return
	end
	lastPortalOpen[player] = now
	openWorldsEvent:FireClient(player)
end

-- ─── Players ─────────────────────────────────────────────────────────────────

-- floating "📦 12 toys" counter above the box
ensureBoxLabel = function(plot)
	if plot.BoxLabel then
		return
	end
	local anchor = Instance.new("Part")
	anchor.Name = "BoxLabelAnchor"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one * 0.2
	anchor.CFrame = plot.BoxFloor * CFrame.new(0, LabPlaza.BOX_SIZE.Y + 4, 0)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(150, 40)
	gui.MaxDistance = 90
	gui.LightInfluence = 0
	gui.StudsOffsetWorldSpace = Vector3.new(0, 0, 0)
	gui.Parent = anchor
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(255, 236, 190)
	label.Text = "📦 0 toys"
	label.Parent = gui
	local st = Instance.new("UIStroke")
	st.Thickness = 2.5
	st.Color = Color3.fromRGB(90, 56, 26)
	st.Parent = label
	anchor.Parent = plot.Folder
	plot.BoxLabel = label
end

local function assignPlot(player: Player)
	for _, plot in plaza.Plots do
		if not plot.Owner then
			plot.Owner = player
			plot.Pads = {}
			plot.PadModels = {}
			plot.PadCount = 0
			plot.PileModels = {}
			plot.BoxCount = player:GetAttribute("BoxCount") or 0 -- DataManager restores the saved count (LabManager.RestoreLab)
			playerPlot[player] = plot
			ensureBoxLabel(plot)
			refreshHeap(plot)
			player:SetAttribute("Plot", plot.Index)
			plot.Folder:SetAttribute("OwnerId", player.UserId)
			LabPlaza.SetOwnerName(plot, player.DisplayName)
			LabManager.SetPadCount(player, player:GetAttribute("PadCount") or Cfg.StartPads)
			LabPlaza.SetStations(plot, 1 + (player:GetAttribute("Up_Food") or 0), 1 + (player:GetAttribute("Up_Roller") or 0))
			return
		end
	end
	warn("No free lab plot for " .. player.Name .. " — raise EconomyConfig.Lab.MaxPlots or lower Max Players")
end

local function releasePlot(player: Player)
	local plot = playerPlot[player]
	playerPlot[player] = nil
	if not plot then
		return
	end
	for i = 1, Cfg.MaxPads do
		if plot.Pads[i] then
			setPadObject(plot, i, nil)
		end
		LabPlaza.SetPedestal(plot, i, false)
	end
	clearBox(plot)
	LabPlaza.SetStations(plot, 1, 1)
	for _, kind in { "Food", "Roller" } do
		LabPlaza.SetUpgradeSign(plot, kind, 0, nil)
	end
	for _, name in { "FoodBowl", "Roller" } do
		local m = plot.Folder:FindFirstChild(name)
		if m then
			m:SetAttribute("Active", false)
		end
	end
	plot.Owner = nil
	plot.Folder:SetAttribute("OwnerId", nil)
	LabPlaza.SetOwnerName(plot, nil)
end

-- Send a player straight to their lab (Drain Home, Guardian catches).
-- dropHeight > 0 = plop down from the sky (after being flung by a Guardian)
function LabManager.SendHome(player: Player, dropHeight: number?)
	local plot = playerPlot[player]
	if plot then
		teleport(player, plot.SpawnCFrame + Vector3.new(0, dropHeight or 0, 0))
		player:SetAttribute("AtLab", true)
	end
end

-- Studio test helper (/box N): drop N random Bedroom toys into your Toy Box
function LabManager.DevFillBox(player: Player, count: number)
	local plot = playerPlot[player]
	if not plot then
		return
	end
	local ids = {}
	for id, def in EconomyConfig.Objects do
		if def.World == "Bedroom" and (def.SpawnWeight or 0) > 0 then
			table.insert(ids, id)
		end
	end
	for i = 1, count do
		putInBox(player, plot, { Id = ids[math.random(#ids)], World = "Bedroom", Seed = math.random(1, 1e6) }, 0)
	end
end

-- ─── Saving (DataManager) ───────────────────────────────────────────────────

-- The toys on your pads, for saving: { { Index, Id, World, Rarity, Seed, Size, Value } }
function LabManager.GetPadsForSave(player: Player)
	local plot = playerPlot[player]
	local out = {}
	if plot then
		for i = 1, plot.PadCount do
			local e = plot.Pads[i]
			if e then
				table.insert(out, { Index = i, Id = e.Id, World = e.World, Rarity = e.Rarity, Seed = e.Seed, Size = e.Size, Value = e.Value, Merge = e.Merge, Mega = e.Mega })
			end
		end
	end
	return out
end

-- Put your saved pad toys and Toy Box heap back (PadCount must be set first)
function LabManager.RestoreLab(player: Player, pads, boxCount: number?)
	local plot = playerPlot[player]
	if not plot then
		return
	end
	if boxCount then
		plot.BoxCount = boxCount
		player:SetAttribute("BoxCount", boxCount)
		refreshHeap(plot)
		for _ = 1, math.min(boxCount, BoxCfg.PileModels) do
			local ids = {}
			for id, def in EconomyConfig.Objects do
				if def.World == "Bedroom" and (def.SpawnWeight or 0) > 0 then
					table.insert(ids, id)
				end
			end
			addPileModel(plot, { Id = ids[math.random(#ids)], World = "Bedroom", Seed = math.random(1, 1e6) })
		end
	end
	for _, p in pads or {} do
		local def = EconomyConfig.Objects[p.Id]
		if def and p.Index and p.Index >= 1 and p.Index <= plot.PadCount then
			setPadObject(plot, p.Index, {
				Uid = -p.Index, -- saved toys get their own ids (never clash with toys you eat)
				Id = p.Id,
				World = p.World or def.World,
				Rarity = p.Rarity or "Common",
				Seed = p.Seed or 0,
				Size = p.Size or def.Size,
				Value = p.Value or def.Value,
				Merge = if type(p.Merge) == "number" and EconomyConfig.MergeTier(p.Merge) then p.Merge else nil,
				Mega = p.Mega == true or nil,
			})
		end
	end
	recomputeIncome(player)
	tryMerge(player, plot)
end

-- Rebirth: every pad toy is gone (the shop reset then shrinks the pad count)
function LabManager.ClearPads(player: Player)
	local plot = playerPlot[player]
	if not plot then
		return
	end
	for i = 1, Cfg.MaxPads do
		if plot.Pads[i] then
			setPadObject(plot, i, nil)
		end
	end
	recomputeIncome(player)
end

function LabManager.GetPlots()
	return plaza.Plots
end

function LabManager.GetPlot(player: Player)
	return playerPlot[player]
end

function LabManager.Init()
	spatEvent = Remotes.Get("Spat")
	openWorldsEvent = Remotes.Get("OpenWorlds")
	notifyEvent = Remotes.Get("Notify")
	mergedEvent = Remotes.Get("Merged")
	plaza = LabPlaza.Build(workspace)
end

function LabManager.Start()
	local function onPlayer(player: Player)
		if player:GetAttribute("Money") == nil then
			player:SetAttribute("Money", 0) -- default; DataManager then loads the saved value
		end
		if player:GetAttribute("UnlockedWorlds") == nil then
			player:SetAttribute("UnlockedWorlds", "Bedroom")
		end
		player:SetAttribute("AtLab", false)
		assignPlot(player)

		-- every slime starts (and respawns) at home, in front of its Lab house
		local function spawnHome(character: Model)
			local root = character:WaitForChild("HumanoidRootPart", 10)
			local t0 = os.clock()
			while character.Parent and character:GetAttribute("PhysicalSize") == nil and os.clock() - t0 < 5 do
				task.wait(0.05) -- SlimeManager sizes the slime first
			end
			if root and character.Parent and character == player.Character then
				LabManager.SendHome(player)
			end
		end
		player.CharacterAdded:Connect(spawnHome)
		if player.Character then
			task.spawn(spawnHome, player.Character)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, p in Players:GetPlayers() do
		task.spawn(onPlayer, p)
	end

	-- Fell off the map (Plaza or any world)? Straight back home to your Lab.
	task.spawn(function()
		while true do
			task.wait(0.25)
			for _, player in Players:GetPlayers() do
				local character = player.Character
				local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if root and playerPlot[player] then
					local def = not player:GetAttribute("AtLab") and WorldManager.GetDef(player:GetAttribute("World") or "")
					local floorY = if def then def.Origin.Y else LabPlaza.ORIGIN.Y
					if root.Position.Y < floorY - 40 then
						root.AssemblyLinearVelocity = Vector3.zero
						LabManager.SendHome(player)
					end
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		task.defer(releasePlot, player) -- after DataManager has saved the pads
		spitting[player], lastSpit[player], lastTeleport[player], lastRequest[player] = nil, nil, nil, nil
		lastPortalOpen[player] = nil
	end)

	Remotes.Get("SpitRequest").OnServerEvent:Connect(onSpitRequest)
	Remotes.Get("LabRequest").OnServerInvoke = onLabRequest
	for _, trigger in plaza.PortalTriggers do
		trigger.Touched:Connect(onPortalTouched)
	end
	Remotes.Get("TravelRequest").OnServerInvoke = onTravelRequest

	-- 🤖 Auto Cash-In pass: walk into your Lab and your best toys hop onto your pads,
	-- the rest go into the Toy Box (unless you switched it off in the store)
	local lastAuto: { [Player]: number } = {}
	local function autoCashIn(player: Player)
		if not player:GetAttribute("Pass_AutoCashIn") or player:GetAttribute("AutoCashOff") or spitting[player]
			or #AbsorbManager.GetCarried(player) == 0 or os.clock() - (lastAuto[player] or 0) < 5 or not inOwnLab(player)
		then
			return
		end
		lastAuto[player] = os.clock()
		task.spawn(function()
			task.wait(0.6) -- let them land first
			if not inOwnLab(player) or spitting[player] then
				return
			end
			notify(player, "🤖 Auto Cash-In!", "good")
			autoPick(player)
			if player.Parent and #AbsorbManager.GetCarried(player) > 0 and inOwnLab(player) then
				boxAll(player)
			end
		end)
	end
	Players.PlayerRemoving:Connect(function(player)
		lastAuto[player] = nil
	end)

	-- income + "am I at the plaza?" checks
	local incomeAcc, zoneAcc = 0, 0
	RunService.Heartbeat:Connect(function(dt)
		incomeAcc += dt
		zoneAcc += dt
		if incomeAcc >= Cfg.IncomeInterval then
			incomeAcc -= Cfg.IncomeInterval
			for player in playerPlot do
				local income = player:GetAttribute("Income") or 0
				if income > 0 then
					LabManager.AddMoney(player, income * Cfg.IncomeInterval)
				end
			end
		end
		if zoneAcc >= 0.5 then
			zoneAcc = 0
			for _, player in Players:GetPlayers() do
				local character = player.Character
				local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if root then
					local atLab = horizontalDistance(root.Position, plaza.Center) < LabPlaza.RADIUS + 20
					if player:GetAttribute("AtLab") ~= atLab then
						player:SetAttribute("AtLab", atLab)
					end
					if atLab then
						autoCashIn(player)
					end
				end
			end
		end
	end)
end

return LabManager
