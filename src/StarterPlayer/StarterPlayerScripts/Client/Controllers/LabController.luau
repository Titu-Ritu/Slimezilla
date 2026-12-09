--[[
	LabController (client) — makes the Slime Lab feel alive.

	  • Spat toys fly out of the slime in an arc onto their pad (the server's
	    pad copy stays hidden until the flying one lands) or into the Toy Box
	    with a "+$1" pop. Pad toys you toss hop off their pad into the box.
	  • Toys on pads gently bob and spin, with a "+$5/s" tag.
	  • Every income tick, coins pop from your own pads.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local Format = require(Shared.Format)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local TreasureConfig = require(Shared.Config.TreasureConfig)
local ObjectFactory = require(Shared.ObjectFactory)

local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

local GOLD = Color3.fromRGB(255, 214, 64)
local PAD_LOD = 170 -- pad toys farther than this from the camera don't animate
local BOX_FLIGHT = 0.45 -- matches LabManager
local MAX_STAND_INS = 30 -- toys not drawn inside the slime get a stand-in for their flight (up to this many at once)

local LabController = {}

local Effects
local SlimeVisual

local plaza: Instance?
local padItems = {} -- [model] = { Parts, Offsets, Base, Phase }
local flights = {}
local flightsByUid = {} -- [uid] = flight (so a pad model arriving mid-flight stays hidden)
local rng = Random.new()

local function setHidden(model: Model, hidden: boolean)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = if hidden then 1 else 0
		elseif d:IsA("SurfaceGui") or d:IsA("BillboardGui") then
			d.Enabled = not hidden
		end
	end
end

local function padTop(plotIndex: number, padIndex: number): Vector3?
	local plots = plaza and plaza:FindFirstChild("Plots")
	local plot = plots and plots:FindFirstChild("Plot" .. plotIndex)
	local pad = plot and plot:FindFirstChild("Pads") and plot.Pads:FindFirstChild("Pad" .. padIndex)
	return pad and pad:GetAttribute("Top")
end

-- ─── Pad toys ────────────────────────────────────────────────────────────────

local function makeIncomeTag(model: Model)
	local hitbox = model.PrimaryPart
	if not hitbox then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "IncomeTag"
	gui.Size = UDim2.fromOffset(110, 34)
	gui.StudsOffsetWorldSpace = Vector3.new(0, hitbox.Size.Y / 2 + 2.2, 0)
	gui.MaxDistance = 70
	gui.LightInfluence = 0
	gui.Adornee = hitbox
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(120, 255, 130)
	label.Text = "+" .. Format.Money(model:GetAttribute("Value") or 0) .. "/s"
	label.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2.5
	stroke.Color = Color3.fromRGB(30, 60, 30)
	stroke.Parent = label
	gui.Parent = model
end

local function registerPadModel(model: Instance)
	if not model:IsA("Model") or padItems[model] then
		return
	end
	local base = model:GetPivot()
	local parts, offsets = {}, {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "Hitbox" then
			table.insert(parts, d)
			table.insert(offsets, base:ToObjectSpace(d.CFrame))
		end
	end
	padItems[model] = { Parts = parts, Offsets = offsets, Base = base, Phase = rng:NextNumber(0, 10) }
	makeIncomeTag(model)

	-- if this toy is still flying toward its pad, hide the pad copy until it lands
	local flight = flightsByUid[model:GetAttribute("SpitUid") or -1]
	if flight and not flight.Landed then
		setHidden(model, true)
		flight.Target = model
	end
	model.AncestryChanged:Connect(function()
		if not model:IsDescendantOf(workspace) then
			padItems[model] = nil
		end
	end)
end

local function watchPlot(plot: Instance)
	local objects = plot:WaitForChild("PadObjects", 30)
	if not objects then
		return
	end
	objects.ChildAdded:Connect(registerPadModel)
	for _, m in objects:GetChildren() do
		registerPadModel(m)
	end
end

-- ─── Spitting ────────────────────────────────────────────────────────────────

local function plotFolder(plotIndex: number): Instance?
	local plots = plaza and plaza:FindFirstChild("Plots")
	return plots and plots:FindFirstChild("Plot" .. plotIndex)
end

-- A flying copy of a model (parts + offsets from its pivot)
local function flyItem(model: Model, color: Color3?)
	local base = model:GetPivot()
	local parts, offsets = {}, {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			if d.Name == "Hitbox" then
				d.Transparency = 1
			end
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.LocalTransparencyModifier = 0
			table.insert(parts, d)
			table.insert(offsets, base:ToObjectSpace(d.CFrame))
		elseif d:IsA("BillboardGui") or d:IsA("Highlight") or d:IsA("ParticleEmitter") then
			d:Destroy()
		end
	end
	local _, size = model:GetBoundingBox()
	model.Parent = Camera
	return { Model = model, Parts = parts, Offsets = offsets, CF = base, Radius = size.Magnitude / 3, Color = color or (parts[1] and parts[1].Color) or GOLD }
end

local standIns = 0
local lastBoxSound = 0

local function boxLanded(f)
	if not f.IsLocal then
		return
	end
	local color = if f.Rarity and TreasureConfig.IsTreasure(f.Rarity) then TreasureConfig.Get(f.Rarity).Color else GOLD
	local big = f.Amount >= 250
	Effects.PopText(f.To + Vector3.new(0, 2.5, 0), "+" .. Format.Money(f.Amount), color, if big then 1.4 else 0.75)
	Effects.Coins(f.To + Vector3.new(0, 1, 0), if big then 12 else 2, if big then 1 else 0.7)
	if big then
		Effects.Sparkle(f.To, 5, 20, color)
		Effects.PlaySound("Coin", f.To, 1)
	elseif os.clock() - lastBoxSound > 0.07 then
		lastBoxSound = os.clock()
		Effects.PlaySound("Coin", f.To, 0.45)
	end
end

local function onSpat(player: Player, uid: number, padIndex: number, amount: number, plotIndex: number, toBox: boolean?, objectId: string?, seed: number?)
	local isLocal = player == LocalPlayer
	local character = player.Character
	local bodyCF, bodySize = nil, nil
	if character and uid ~= 0 then
		bodyCF, bodySize = SlimeVisual.GetBodyCFrame(character)
		SlimeVisual.Spit(character)
	end
	if bodyCF and (padIndex > 0 or isLocal) then
		Effects.PlaySound("Spit", bodyCF.Position, if isLocal then 0.7 else 0.4)
	end
	local plot = plotFolder(plotIndex)
	local rarity: string? = nil

	local item
	if uid == 0 and padIndex < 0 then
		-- a toy hops off its pad into the box
		local objects = plot and plot:FindFirstChild("PadObjects")
		for _, m in (if objects then objects:GetChildren() else {}) do
			if m:GetAttribute("PadIndex") == -padIndex then
				rarity = m:GetAttribute("Rarity")
				item = flyItem(m:Clone())
				break
			end
		end
	else
		item = SlimeVisual.TakeItem(player, uid)
		if not item and toBox and objectId and bodyCF and standIns < MAX_STAND_INS and EconomyConfig.Objects[objectId] then
			local model = ObjectFactory.Create(objectId, 1, Random.new(seed or 1), 1.4)
			model:PivotTo(bodyCF)
			item = flyItem(model)
			item.StandIn = true
			standIns += 1
		end
	end

	local target: Vector3?
	if toBox then
		local top = plot and plot:GetAttribute("BoxTop")
		if top then
			target = top + Vector3.new(rng:NextNumber(-1.5, 1.5), 0.6, rng:NextNumber(-1.5, 1.5))
		end
	elseif padIndex > 0 then
		local top = padTop(plotIndex, padIndex)
		if top then
			target = top + Vector3.new(0, 0.6 + (if item then item.Radius * 0.8 else 1), 0)
		end
	end

	if not item or not target then
		if item then
			item.Model:Destroy()
			if item.StandIn then
				standIns -= 1
			end
		end
		if toBox and target and isLocal then
			boxLanded({ To = target, Amount = amount, IsLocal = true, Rarity = rarity })
		end
		return
	end

	local flight = {
		Item = item,
		From = item.CF,
		To = target,
		Start = os.clock(),
		Duration = if toBox then BOX_FLIGHT else 0.5,
		PadIndex = padIndex,
		ToBox = toBox == true,
		Uid = uid,
		Amount = amount,
		Rarity = rarity,
		IsLocal = isLocal,
		SpinAxis = Vector3.new(rng:NextNumber(-1, 1), 1, rng:NextNumber(-1, 1)).Unit,
	}
	table.insert(flights, flight)
	if uid ~= 0 then
		flightsByUid[uid] = flight
	end
end

local function land(f)
	f.Landed = true
	f.Item.Model:Destroy()
	if f.Item.StandIn then
		standIns -= 1
	end
	if f.ToBox then
		boxLanded(f)
	elseif f.PadIndex > 0 then
		Effects.Sparkle(f.To, 3, 8, f.Item.Color)
		Effects.PlaySound("Squish", f.To, if f.IsLocal then 0.8 else 0.4)
		if f.Target then
			setHidden(f.Target, false)
		end
	end
	task.delay(2, function()
		if flightsByUid[f.Uid] == f then
			flightsByUid[f.Uid] = nil
		end
	end)
end

-- ─── Per frame ───────────────────────────────────────────────────────────────

local bulkParts, bulkCFrames = {}, {}

local function step()
	local now = os.clock()
	table.clear(bulkParts)
	table.clear(bulkCFrames)

	for i = #flights, 1, -1 do
		local f = flights[i]
		local a = math.clamp((now - f.Start) / f.Duration, 0, 1)
		local e = a * a * (3 - 2 * a)
		local dist = (f.To - f.From.Position).Magnitude
		local pos = f.From.Position:Lerp(f.To, e) + Vector3.new(0, math.sin(a * math.pi) * (4 + dist * 0.25), 0)
		local cf = CFrame.new(pos) * f.From.Rotation * CFrame.fromAxisAngle(f.SpinAxis, a * math.pi * 2)
		for j, part in f.Item.Parts do
			table.insert(bulkParts, part)
			table.insert(bulkCFrames, cf * f.Item.Offsets[j])
		end
		if a >= 1 then
			table.remove(flights, i)
			land(f)
		end
	end

	local camPos = Camera.CFrame.Position
	for _, p in padItems do
		if (p.Base.Position - camPos).Magnitude < PAD_LOD then
			local cf = p.Base * CFrame.new(0, 0.35 + math.sin(now * 2 + p.Phase) * 0.35, 0) * CFrame.Angles(0, now * 0.9 + p.Phase, 0)
			for j, part in p.Parts do
				table.insert(bulkParts, part)
				table.insert(bulkCFrames, cf * p.Offsets[j])
			end
		end
	end

	if #bulkParts > 0 then
		workspace:BulkMoveTo(bulkParts, bulkCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- coins float up from your own pads every time they pay out
local function incomeTick()
	local plotIndex = LocalPlayer:GetAttribute("Plot")
	local plots = plaza and plaza:FindFirstChild("Plots")
	local plot = plotIndex and plots and plots:FindFirstChild("Plot" .. plotIndex)
	if not plot or not LocalPlayer:GetAttribute("AtLab") then
		return
	end
	local camPos = Camera.CFrame.Position
	local any = false
	for _, model in plot.PadObjects:GetChildren() do
		local p = padItems[model]
		if p and (p.Base.Position - camPos).Magnitude < PAD_LOD then
			Effects.Coins(p.Base.Position + Vector3.new(0, 1.5, 0), 1, 0.7)
			any = true
		end
	end
	if any then
		Effects.PlaySound("Coin", nil, 0.12)
	end
end

function LabController.Init(controllers)
	Effects = controllers.EffectsController
	SlimeVisual = controllers.SlimeVisualController
end

function LabController.Start()
	Remotes.Get("Spat").OnClientEvent:Connect(onSpat)
	RunService.RenderStepped:Connect(step)

	task.spawn(function()
		plaza = workspace:WaitForChild("LabPlaza", 60)
		if not plaza then
			return
		end
		local plots = plaza:WaitForChild("Plots")
		plots.ChildAdded:Connect(watchPlot)
		for _, plot in plots:GetChildren() do
			task.spawn(watchPlot, plot)
		end
	end)

	task.spawn(function()
		while true do
			task.wait(EconomyConfig.Lab.IncomeInterval)
			incomeTick()
		end
	end)
end

return LabController
