--[[
	HazardManager (server) — things in the worlds that knock toys out of you.

	Touch hazards (CollectionService tags, any part — WorldKit.Hazard):
	  Lava      Dino Island lava rivers: you keep spitting toys and shrinking
	  HotPlate  Kitchen stove burners: ouch! a few toys pop out
	  Car       Town + City traffic (built and driven here): BUMP — a few toys
	            pop out and you're knocked away from the car
	Falling hazards:
	  Meteor    Space: every few seconds a meteor aims near a slime. A red
	            warning circle shows where it lands (Hazard remote -> clients),
	            then BOOM: everyone inside spits toys and gets knocked away.
	(Mud in the Backyard and chocolate on Candy Planet slow you down: that's the
	client's HazardController, because each player's client moves its own slime.)

	Nobody is hurt at the Lab, while grabbed, while hiding, or while protected
	(just arrived / just caught). An empty slime just gets the warning.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local ModelKit = require(Shared.ModelKit)
local Palette = require(Shared.Palette)

local Server = script.Parent
local SpillManager = require(Server.SpillManager)
local AbsorbManager = require(Server.AbsorbManager)
local WorldManager = require(Server.WorldManager)

local TICK = 0.2
local WARN_EVERY = 3

-- touch hazards: message + whether it knocks you back
local TOUCH = {
	Lava = { Msg = "🔥 Hot hot HOT! Lava makes you shrink — get out!", Every = 0 },
	HotPlate = { Msg = "🔥 Ouch, a hot stove! Some toys popped out!", Every = 1.2, Bump = 30 },
	Car = { Msg = "🚗 BEEP BEEP! Watch out for traffic!", Every = 1.5, Bump = 70 },
}

-- traffic lanes per world, in world space relative to the world's Origin:
-- { from, to } — a car drives from -> to and back, forever
local TRAFFIC = {
	Town = { Speed = 26, Lanes = {
		{ Vector3.new(-220, 0, 10), Vector3.new(220, 0, 10) },
		{ Vector3.new(220, 0, -10), Vector3.new(-220, 0, -10) },
		{ Vector3.new(10, 0, -220), Vector3.new(10, 0, 220) },
		{ Vector3.new(-10, 0, 220), Vector3.new(-10, 0, -220) },
	} },
	City = { Speed = 32, Lanes = {
		{ Vector3.new(-250, 0, -121), Vector3.new(250, 0, -121) },
		{ Vector3.new(250, 0, 9), Vector3.new(-250, 0, 9) },
		{ Vector3.new(-250, 0, 139), Vector3.new(250, 0, 139) },
		{ Vector3.new(-139, 0, 250), Vector3.new(-139, 0, -250) },
		{ Vector3.new(-9, 0, -250), Vector3.new(-9, 0, 250) },
		{ Vector3.new(121, 0, 250), Vector3.new(121, 0, -250) },
	} },
}

local METEOR = {
	World = "Space",
	Every = { 5, 9 }, -- seconds between meteors (while someone is in Space)
	Radius = 13, -- blast radius in studs
	Warning = 2.2, -- seconds the red circle shows before it lands
	Bump = 90,
}

local HazardManager = {}

local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Include
local lastHit: { [Player]: { [string]: number } } = {}
local lastWarn: { [Player]: number } = {}
local notifyEvent: RemoteEvent
local hazardEvent: RemoteEvent

local function slime(player: Player): (Vector3?, number)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid then
		return nil, 0
	end
	local d = character:GetAttribute("PhysicalSize") or 3
	local ground = root.Position.Y - root.Size.Y / 2 - humanoid.HipHeight
	return Vector3.new(root.Position.X, ground, root.Position.Z), d
end

local function exposed(player: Player): boolean
	return not player:GetAttribute("AtLab")
		and not player:GetAttribute("Grabbed")
		and not player:GetAttribute("Hidden")
		and (player:GetAttribute("ProtectedUntil") or 0) <= workspace:GetServerTimeNow()
end

-- knock toys out (+ push away from `from`), with a per-hazard cooldown and a warning
local function hit(player: Player, kind: string, from: Vector3?)
	local cfg = TOUCH[kind] or { Msg = "☄️ METEOR! Some toys flew out!", Every = 0, Bump = METEOR.Bump }
	local now = os.clock()
	lastHit[player] = lastHit[player] or {}
	if now - (lastHit[player][kind] or 0) < (cfg.Every or 0) then
		return
	end
	lastHit[player][kind] = now
	if #AbsorbManager.GetCarried(player) > 0 then
		SpillManager.SpitOut(player) -- PTOO! a few toys pop out and you shrink
	end
	if cfg.Bump and from then
		local c = slime(player)
		if c then
			local away = Vector3.new(c.X - from.X, 0, c.Z - from.Z)
			away = if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis
			hazardEvent:FireClient(player, "Bump", away * cfg.Bump + Vector3.new(0, cfg.Bump * 0.45, 0))
		end
	end
	if now - (lastWarn[player] or 0) > WARN_EVERY then
		lastWarn[player] = now
		notifyEvent:FireClient(player, cfg.Msg, "warn")
	end
end

-- ─── Touch hazards ───────────────────────────────────────────────────────────

local function touchStep()
	for kind in TOUCH do
		local parts = CollectionService:GetTagged(kind)
		if #parts == 0 then
			continue
		end
		overlap.FilterDescendantsInstances = parts
		for _, player in Players:GetPlayers() do
			if exposed(player) then
				local ground, d = slime(player)
				if ground then
					local box = CFrame.new(ground + Vector3.new(0, d / 2, 0))
					local touching = workspace:GetPartBoundsInBox(box, Vector3.new(d * 0.8, d * 0.9, d * 0.8), overlap)
					if #touching > 0 then
						hit(player, kind, touching[1].Position)
					end
				end
			end
		end
	end
end

-- ─── Traffic ─────────────────────────────────────────────────────────────────

local CAR_COLORS = { Palette.Candy.Red, Palette.Candy.Sky, Palette.Candy.Yellow, Palette.Candy.Mint, Palette.Candy.Pink, Palette.Candy.Orange }

local function buildCar(i: number): (Model, BasePart)
	local N = Palette.Neutral
	local kit = ModelKit.new("TrafficCar" .. i, 1, false, CFrame.identity)
	local color = CAR_COLORS[(i - 1) % #CAR_COLORS + 1]
	local body = kit:Box(Vector3.new(9, 4.5, 18), Vector3.new(0, 3.4, 0), color, { Name = "Body" })
	kit:Box(Vector3.new(8, 3.6, 9), Vector3.new(0, 7.2, 1), Palette.Lighten(color, 0.25))
	kit:Box(Vector3.new(7.4, 2.6, 0.3), Vector3.new(0, 7.4, -3.6), Color3.fromRGB(170, 220, 255), { Material = Enum.Material.Glass })
	for _, x in { -4.6, 4.6 } do
		for _, z in { -5.5, 5.5 } do
			kit:Cyl(1.6, 4, Vector3.new(x, 2, z), N.Ink)
		end
	end
	for _, x in { -2.8, 2.8 } do
		kit:Ball(1.4, Vector3.new(x, 3.6, -9), Color3.fromRGB(255, 250, 200), { Material = Enum.Material.Neon })
	end
	-- a cartoon face on the grille
	kit:Box(Vector3.new(4, 0.6, 0.2), Vector3.new(0, 2.4, -9.05), N.Ink)
	for _, p in kit.Model:GetDescendants() do
		if p:IsA("BasePart") then
			p.CanCollide = false
			p.CanQuery = p == body
			p.CanTouch = false
		end
	end
	CollectionService:AddTag(body, "Car")
	return kit.Model, body
end

local cars = {} -- { Model, From, To, T, Speed, Dir }

local function startTraffic(worldId: string)
	local def = EconomyConfig.World(worldId)
	local cfg = TRAFFIC[worldId]
	local world = WorldManager.GetWorld(worldId)
	if not def or not cfg or not world then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "Traffic"
	folder.Parent = world.Folder
	-- cars drive ON the road: the model's pivot is its middle, so lift it by the
	-- distance from the pivot down to the bottom of the wheels, above the road
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { world.Map }
	local function road(p: Vector3): number
		local hit = workspace:Raycast(p + Vector3.new(0, 80, 0), Vector3.new(0, -200, 0), params)
		return if hit then hit.Position.Y else p.Y
	end
	for i, lane in cfg.Lanes do
		local model = buildCar(i)
		local cf, size = model:GetBoundingBox()
		local lift = model:GetPivot().Position.Y - (cf.Position.Y - size.Y / 2)
		model.Parent = folder
		local from, to = def.Origin + lane[1], def.Origin + lane[2]
		from = Vector3.new(from.X, road(from) + lift, from.Z)
		to = Vector3.new(to.X, road(to) + lift, to.Z)
		table.insert(cars, { Model = model, From = from, To = to, T = math.random(), Len = (to - from).Magnitude, Speed = cfg.Speed, Dir = 1 })
	end
end

local function trafficStep(dt: number)
	for _, car in cars do
		car.T += car.Dir * dt * car.Speed / car.Len
		if car.T >= 1 then
			car.T, car.Dir = 1, -1
		elseif car.T <= 0 then
			car.T, car.Dir = 0, 1
		end
		local pos = car.From:Lerp(car.To, car.T)
		local ahead = if car.Dir > 0 then car.To else car.From
		car.Model:PivotTo(CFrame.lookAt(pos, Vector3.new(ahead.X, pos.Y, ahead.Z)))
	end
end

-- ─── Meteors ─────────────────────────────────────────────────────────────────

local function meteorLoop()
	while true do
		task.wait(math.random(METEOR.Every[1] * 10, METEOR.Every[2] * 10) / 10)
		local targets = {}
		for _, player in Players:GetPlayers() do
			if player:GetAttribute("World") == METEOR.World and exposed(player) and not player:GetAttribute("InSafeZone") then
				table.insert(targets, player)
			end
		end
		if #targets == 0 then
			continue
		end
		local victim = targets[math.random(#targets)]
		local ground = slime(victim)
		if not ground then
			continue
		end
		-- land somewhere near them (sometimes right on top, so you have to move!)
		local a, r = math.random() * math.pi * 2, math.random() * 18
		local spot = ground + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		local impact = workspace:GetServerTimeNow() + METEOR.Warning
		hazardEvent:FireAllClients("Meteor", spot, METEOR.Radius, impact)
		task.delay(METEOR.Warning, function()
			for _, player in Players:GetPlayers() do
				if player:GetAttribute("World") == METEOR.World and exposed(player) then
					local g, d = slime(player)
					if g and Vector3.new(g.X - spot.X, 0, g.Z - spot.Z).Magnitude < METEOR.Radius + d / 2 then
						hit(player, "Meteor", spot)
					end
				end
			end
		end)
	end
end

function HazardManager.Init()
	notifyEvent = Remotes.Get("Notify")
	hazardEvent = Remotes.Get("Hazard")
end

function HazardManager.Start()
	for worldId in TRAFFIC do
		task.spawn(startTraffic, worldId)
	end
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		trafficStep(dt)
		acc += dt
		if acc >= TICK then
			acc = 0
			touchStep()
		end
	end)
	task.spawn(meteorLoop)
	Players.PlayerRemoving:Connect(function(player)
		lastWarn[player] = nil
		lastHit[player] = nil
	end)
end

return HazardManager
