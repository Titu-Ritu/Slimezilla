--[[
	EconomyConfig — every balance number in the game lives here.
	Tune freely; no other script hard-codes these values.

	A note on SIZE:
	Sizes here are "true" sizes (think centimetres). Every world has a Scale, and
	the slime's physical size in studs = trueSize / world.Scale. This lets values
	grow ~10x per world while every map stays a sensible size in studs
	(Roblox physics breaks down with parts thousands of studs wide).
]]

local EconomyConfig = {}

-- ─── Slime body ──────────────────────────────────────────────────────────────
EconomyConfig.Slime = {
	StartSize = 3, -- true size a brand-new player starts with
	MinSize = 2, -- you can never shrink below this
	DefaultColor = Color3.fromRGB(102, 224, 120),

	-- Physical size limits in studs (keeps physics and camera sane in any world)
	MinPhysicalSize = 1.5,
	MaxPhysicalSize = 60,

	-- Movement scales gently with physical size so big slimes don't feel sluggish
	BaseWalkSpeed = 18,
	WalkSpeedPerDoubling = 3.5, -- +studs/sec each time you double in size
	MinJumpHeight = 5, -- studs
	JumpHeightPerSize = 1.15, -- jump height = max(MinJumpHeight, size * this)
}

-- ─── Absorbing ───────────────────────────────────────────────────────────────
-- Growth is volume-based: newSize³ = size³ + GrowthMultiplier * objectSize³.
-- Because volume grows with the cube, each object adds less as you get bigger.
EconomyConfig.Absorb = {
	SizeRatio = 0.8, -- can absorb objects whose size < slimeSize * SizeRatio
	GrowthMultiplier = 2.5, -- >1 makes growth feel fast and rewarding (objects aren't solid cubes)
	Reach = 1.15, -- server absorb radius = slime radius * Reach (a little generous to forgive lag)
	BaseAbsorbsPerSecond = 8, -- Stickiness upgrade multiplies this
	BaseMagnetRange = 0, -- extra studs of reach; Magnet upgrade adds to this
	MaxCarried = 500, -- unbanked objects you can hold at once
	VisibleInside = 14, -- how many carried objects float visibly inside a slime
	GulpRatio = 0.45, -- objects at least this fraction of your size get the big GULP!
}

-- ─── Physics ─────────────────────────────────────────────────────────────────
EconomyConfig.Physics = {
	Gravity = 150, -- a bit lower than Roblox's 196.2 = floatier, bouncier jumps
}

-- ─── Worlds ──────────────────────────────────────────────────────────────────
-- Scale       how much bigger everything is than in the Bedroom. Your slime starts
--             each world at Slime.StartSize * Scale (so you feel small again), and
--             objects' true sizes are their studs * Scale.
-- Origin      where the map is built. Worlds sit far apart on one server.
-- UnlockCost  one-time price at the Plaza portal (worked out below; Bedroom is free).
-- ValueMult   Toy Box payouts are multiplied by this (a Common Kitchen toy = $10).
-- PickupTime  "heaviness": seconds of touching before a toy is absorbed, set by
--             Difficulty below (scaled by the toy's size vs yours; Bedroom = instant).
-- Gravity     optional: lower = floatier jumps in that world.
EconomyConfig.Worlds = {
	{ Id = "Bedroom", DisplayName = "Bedroom", Emoji = "🛏️", Scale = 1, Origin = Vector3.new(0, 0, 0), ValueMult = 1 },
	{ Id = "Kitchen", DisplayName = "Kitchen", Emoji = "🍳", Scale = 1.5, Origin = Vector3.new(3000, 0, 0), ValueMult = 10 },
	{ Id = "Backyard", DisplayName = "Backyard", Emoji = "🌳", Scale = 2.5, Origin = Vector3.new(6000, 0, 0), ValueMult = 100 },
	{ Id = "ToyStore", DisplayName = "Toy Store", Emoji = "🧸", Scale = 4, Origin = Vector3.new(9000, 0, 0), ValueMult = 1e3 },
	{ Id = "Town", DisplayName = "Town", Emoji = "🏘️", Scale = 7, Origin = Vector3.new(12000, 0, 0), ValueMult = 1e4 },
	{ Id = "ThemePark", DisplayName = "Theme Park", Emoji = "🎡", Scale = 10, Origin = Vector3.new(15000, 0, 0), ValueMult = 1e5 },
	{ Id = "City", DisplayName = "City", Emoji = "🏙️", Scale = 15, Origin = Vector3.new(18000, 0, 0), ValueMult = 1e6 },
	{ Id = "DinoIsland", DisplayName = "Dino Island", Emoji = "🦖", Scale = 25, Origin = Vector3.new(21000, 0, 0), ValueMult = 1e7 },
	{ Id = "CandyPlanet", DisplayName = "Candy Planet", Emoji = "🍭", Scale = 40, Origin = Vector3.new(24000, 0, 0), ValueMult = 1e8 },
	{ Id = "Space", DisplayName = "Space", Emoji = "🪐", Scale = 60, Origin = Vector3.new(27000, 0, 0), ValueMult = 1e9, Gravity = 55 },
}

-- Unlock prices are set by TIME, so progression is exponential: every world takes
-- about UnlockGrowth x longer to save up for than the one before.
--   cost(n) = UnlockBase * UnlockGrowth^(n-2) * TopValue(n-1)
-- TopValue = the average $/s of the 3 best toys of the previous world, so the price
-- follows what you can actually earn there. UnlockBase = "seconds of earning with one
-- of those toys on a pad". Worlds must also be unlocked in order.
-- tools/economy_sim.py plays an average player through these numbers and prints the
-- time each world takes (worked out after Objects, at the bottom of this file).
EconomyConfig.UnlockBase = 5000
EconomyConfig.UnlockGrowth = 3

-- ─── Difficulty ──────────────────────────────────────────────────────────────
-- Every world is harder than the last, exponentially: each number below is
-- multiplied in once per world after the Bedroom (Space = 9 steps).
-- Training is what keeps up with it: 💪 Strength makes up for StartSmaller,
-- 💨 Speed makes up for GuardianSpeed / TreasureSpeed.
EconomyConfig.Difficulty = {
	StartSmaller = 1.25, -- you start each world this much smaller (Space: 7.5x) unless Strength makes up for it
	Growth = 0.88, -- each toy grows you this much less (Space: 0.32x)
	PickupBase = 0.2, -- Kitchen toys take 0.2 s of touching to lift...
	PickupGrowth = 1.3, -- ...x1.3 heavier every world (Space: 1.6 s)
	GuardianSpeed = 1.14, -- chase + patrol speed (Space: 3.3x)
	GuardianStamina = 1.07, -- chases last longer, she searches longer (Space: 1.8x)
	GuardianSenses = 1.06, -- sees further, catches from further, re-notices you sooner (Space: 1.7x)
	Attention = 1.12, -- noise from moving and eating fills the meter faster (Space: 2.8x)
	SpotFill = 22, -- Kitchen+: Attention/sec while the Guardian SEES you (x Attention per world)
	SpotRange = 45, -- ...within this many studs, in front of her (x GuardianSenses per world)
	TreasureSpeed = 1.07, -- runaway Treasures run faster and notice you sooner (Space: 1.8x)
	SlurpTime = 1.12, -- Legendaries take longer to slurp (Space: 2.8x)
}

local worldById = {}
for i, w in EconomyConfig.Worlds do
	w.Index = i
	worldById[w.Id] = w
	w.PickupTime = if i == 1 then 0 else EconomyConfig.Difficulty.PickupBase * EconomyConfig.Difficulty.PickupGrowth ^ (i - 2)
end

-- How many worlds after the Bedroom this is (Bedroom 0 ... Space 9)
function EconomyConfig.WorldStep(worldId: string?): number
	local w = worldById[worldId or ""]
	return if w then w.Index - 1 else 0
end

-- factor ^ WorldStep: e.g. Hard("Town", Difficulty.GuardianSpeed) = 1.11^4
function EconomyConfig.Hard(worldId: string?, factor: number): number
	return factor ^ EconomyConfig.WorldStep(worldId)
end

-- The world you must own before you can buy this one (nil for the Bedroom)
function EconomyConfig.PreviousWorld(worldId: string?)
	local w = worldById[worldId or ""]
	return if w and w.Index > 1 then EconomyConfig.Worlds[w.Index - 1] else nil
end

function EconomyConfig.World(worldId: string?)
	return worldById[worldId or ""]
end

-- Your slime's starting (empty) true size in a world. Later worlds start you smaller
-- (Difficulty.StartSmaller) and 💪 Strength (startSizeMult) makes up for it. You're
-- always at least big enough to eat that world's smallest toys, so nobody gets stuck.
local smallestToy = {}
function EconomyConfig.BaseSize(worldId: string?, startSizeMult: number?): number
	local w = worldById[worldId or ""]
	local size = EconomyConfig.Slime.StartSize * (if w then w.Scale else 1) * (startSizeMult or 1)
		/ EconomyConfig.Hard(worldId, EconomyConfig.Difficulty.StartSmaller)
	if w then
		if not smallestToy[w.Id] then
			local s = math.huge
			for _, def in EconomyConfig.Objects do
				if def.World == w.Id and (def.SpawnWeight or 0) > 0 then
					s = math.min(s, def.Size)
				end
			end
			smallestToy[w.Id] = s
		end
		size = math.max(size, smallestToy[w.Id] / EconomyConfig.Absorb.SizeRatio * 1.1)
	end
	return size
end

-- How much one toy's volume grows you in this world (less in later worlds)
function EconomyConfig.GrowthFor(worldId: string?): number
	return EconomyConfig.Absorb.GrowthMultiplier * EconomyConfig.Hard(worldId, EconomyConfig.Difficulty.Growth)
end

-- Seconds of touching before a toy is absorbed: heavier worlds and bigger toys take longer.
-- Stickiness (an upgrade) makes it faster.
function EconomyConfig.PickupTime(worldId: string?, objectSize: number, slimeSize: number, stickiness: number?): number
	local w = worldById[worldId or ""]
	local base = if w then w.PickupTime else 0
	if base <= 0 then
		return 0
	end
	local ratio = math.clamp(objectSize / math.max(slimeSize * EconomyConfig.Absorb.SizeRatio, 0.01), 0, 1)
	return base * (0.5 + ratio) / (stickiness or 1)
end

-- ─── Objects ─────────────────────────────────────────────────────────────────
-- Size  = true size (largest dimension). Value = base money/sec on a display pad.
-- SpawnWeight = how common it is in its world.
EconomyConfig.Objects = {
	-- Size = TRUE size (studs in that world * its Scale). Value = $/sec on a pad.
	-- Signature = one-of-a-kind Mythic of that world (SpawnWeight 0: it only appears as a Treasure)

	-- Bedroom (Scale 1)
	Marble = { World = "Bedroom", DisplayName = "Marble", Size = 0.8, Value = 1, SpawnWeight = 14 },
	Crayon = { World = "Bedroom", DisplayName = "Crayon", Size = 1.4, Value = 1, SpawnWeight = 18 },
	LegoBrick = { World = "Bedroom", DisplayName = "Lego Brick", Size = 1.2, Value = 2, SpawnWeight = 16 },
	Sock = { World = "Bedroom", DisplayName = "Sock", Size = 2.0, Value = 3, SpawnWeight = 12 },
	RubberDuck = { World = "Bedroom", DisplayName = "Rubber Duck", Size = 2.2, Value = 5, SpawnWeight = 9 },
	ToyCar = { World = "Bedroom", DisplayName = "Toy Car", Size = 2.6, Value = 8, SpawnWeight = 8 },
	ABCBlock = { World = "Bedroom", DisplayName = "ABC Block", Size = 3.0, Value = 12, SpawnWeight = 7 },
	Book = { World = "Bedroom", DisplayName = "Storybook", Size = 3.6, Value = 18, SpawnWeight = 5 },
	BeachBall = { World = "Bedroom", DisplayName = "Beach Ball", Size = 4.5, Value = 30, SpawnWeight = 4 },
	TeddyBear = { World = "Bedroom", DisplayName = "Teddy Bear", Size = 6.5, Value = 60, SpawnWeight = 3 },
	Pillow = { World = "Bedroom", DisplayName = "Fluffy Pillow", Size = 9, Value = 110, SpawnWeight = 2 },

	-- Kitchen (Scale 1.5)
	Spoon = { World = "Kitchen", DisplayName = "Spoon", Size = 2.1, Value = 10, SpawnWeight = 18 },
	Apple = { World = "Kitchen", DisplayName = "Apple", Size = 2.7, Value = 15, SpawnWeight = 16 },
	Cupcake = { World = "Kitchen", DisplayName = "Cupcake", Size = 3.3, Value = 30, SpawnWeight = 12 },
	CerealBox = { World = "Kitchen", DisplayName = "Cereal Box", Size = 5.4, Value = 70, SpawnWeight = 9 },
	Teapot = { World = "Kitchen", DisplayName = "Teapot", Size = 6.75, Value = 140, SpawnWeight = 6 },
	Toaster = { World = "Kitchen", DisplayName = "Toaster", Size = 9, Value = 260, SpawnWeight = 4 },
	Fridge = { World = "Kitchen", DisplayName = "Fridge", Size = 18, Value = 600, SpawnWeight = 1.5 },
	DiamondCookieJar = { World = "Kitchen", DisplayName = "Diamond Cookie Jar", Size = 7.5, Value = 400, SpawnWeight = 0, Signature = true },

	-- Backyard (Scale 2.5)
	Acorn = { World = "Backyard", DisplayName = "Acorn", Size = 3.25, Value = 100, SpawnWeight = 18 },
	Flower = { World = "Backyard", DisplayName = "Flower", Size = 4.5, Value = 150, SpawnWeight = 16 },
	Frisbee = { World = "Backyard", DisplayName = "Frisbee", Size = 6.5, Value = 250, SpawnWeight = 12 },
	GardenGnome = { World = "Backyard", DisplayName = "Garden Gnome", Size = 7.5, Value = 300, SpawnWeight = 9 },
	WateringCan = { World = "Backyard", DisplayName = "Watering Can", Size = 10, Value = 500, SpawnWeight = 6 },
	Lawnmower = { World = "Backyard", DisplayName = "Lawnmower", Size = 20, Value = 1200, SpawnWeight = 3 },
	Doghouse = { World = "Backyard", DisplayName = "Doghouse", Size = 30, Value = 2000, SpawnWeight = 1.5 },
	GoldenBone = { World = "Backyard", DisplayName = "Golden Bone", Size = 10, Value = 1500, SpawnWeight = 0, Signature = true },

	-- Toy Store (Scale 4)
	ActionFigure = { World = "ToyStore", DisplayName = "Action Figure", Size = 6.4, Value = 1000, SpawnWeight = 18 },
	Yoyo = { World = "ToyStore", DisplayName = "Yo-Yo", Size = 5.6, Value = 1200, SpawnWeight = 16 },
	RobotToy = { World = "ToyStore", DisplayName = "Robot Toy", Size = 10.4, Value = 2500, SpawnWeight = 12 },
	Kite = { World = "ToyStore", DisplayName = "Kite", Size = 13.6, Value = 3500, SpawnWeight = 9 },
	ToyTrain = { World = "ToyStore", DisplayName = "Toy Train", Size = 16, Value = 5000, SpawnWeight = 6 },
	Bike = { World = "ToyStore", DisplayName = "Bike", Size = 24, Value = 8000, SpawnWeight = 3 },
	StuffedGiraffe = { World = "ToyStore", DisplayName = "Stuffed Giraffe", Size = 44, Value = 20000, SpawnWeight = 1.5 },
	RainbowRockingHorse = { World = "ToyStore", DisplayName = "Rainbow Rocking Horse", Size = 24, Value = 15000, SpawnWeight = 0, Signature = true },

	-- Town (Scale 7)
	FireHydrant = { World = "Town", DisplayName = "Fire Hydrant", Size = 11.2, Value = 10000, SpawnWeight = 18 },
	TrafficCone = { World = "Town", DisplayName = "Traffic Cone", Size = 12.6, Value = 15000, SpawnWeight = 16 },
	Mailbox = { World = "Town", DisplayName = "Mailbox", Size = 18.2, Value = 25000, SpawnWeight = 12 },
	ParkBench = { World = "Town", DisplayName = "Park Bench", Size = 28, Value = 40000, SpawnWeight = 9 },
	StreetLamp = { World = "Town", DisplayName = "Street Lamp", Size = 42, Value = 60000, SpawnWeight = 6 },
	Car = { World = "Town", DisplayName = "Car", Size = 49, Value = 90000, SpawnWeight = 4 },
	SchoolBus = { World = "Town", DisplayName = "School Bus", Size = 84, Value = 200000, SpawnWeight = 1.5 },
	GoldenIceCreamTruck = { World = "Town", DisplayName = "Golden Ice Cream Truck", Size = 56, Value = 150000, SpawnWeight = 0, Signature = true },

	-- Theme Park (Scale 10)
	CottonCandy = { World = "ThemePark", DisplayName = "Cotton Candy", Size = 16, Value = 100000, SpawnWeight = 18 },
	Balloon = { World = "ThemePark", DisplayName = "Balloon", Size = 20, Value = 150000, SpawnWeight = 16 },
	Popcorn = { World = "ThemePark", DisplayName = "Popcorn", Size = 24, Value = 200000, SpawnWeight = 12 },
	BumperCar = { World = "ThemePark", DisplayName = "Bumper Car", Size = 50, Value = 600000, SpawnWeight = 6 },
	TeacupRide = { World = "ThemePark", DisplayName = "Teacup Ride", Size = 80, Value = 1000000, SpawnWeight = 3 },
	FerrisWheel = { World = "ThemePark", DisplayName = "Ferris Wheel", Size = 140, Value = 2000000, SpawnWeight = 1.5 },
	CrystalCarousel = { World = "ThemePark", DisplayName = "Crystal Carousel", Size = 100, Value = 1500000, SpawnWeight = 0, Signature = true },

	-- City (Scale 15)
	Pigeon = { World = "City", DisplayName = "Pigeon", Size = 21, Value = 1000000, SpawnWeight = 18 },
	PhoneBooth = { World = "City", DisplayName = "Phone Booth", Size = 48, Value = 2000000, SpawnWeight = 14 },
	HotDogCart = { World = "City", DisplayName = "Hot Dog Cart", Size = 60, Value = 3000000, SpawnWeight = 10 },
	Taxi = { World = "City", DisplayName = "Taxi", Size = 90, Value = 6000000, SpawnWeight = 6 },
	Billboard = { World = "City", DisplayName = "Billboard", Size = 120, Value = 10000000, SpawnWeight = 3 },
	WaterTower = { World = "City", DisplayName = "Water Tower", Size = 135, Value = 12000000, SpawnWeight = 2 },
	Skyscraper = { World = "City", DisplayName = "Skyscraper", Size = 240, Value = 20000000, SpawnWeight = 1 },
	GoldenSkyscraper = { World = "City", DisplayName = "Golden Skyscraper", Size = 210, Value = 15000000, SpawnWeight = 0, Signature = true },

	-- Dino Island (Scale 25)
	Fern = { World = "DinoIsland", DisplayName = "Fern", Size = 40, Value = 10000000, SpawnWeight = 18 },
	DinoEgg = { World = "DinoIsland", DisplayName = "Dino Egg", Size = 50, Value = 15000000, SpawnWeight = 14 },
	Fossil = { World = "DinoIsland", DisplayName = "Fossil", Size = 75, Value = 30000000, SpawnWeight = 10 },
	PalmTree = { World = "DinoIsland", DisplayName = "Palm Tree", Size = 175, Value = 80000000, SpawnWeight = 5 },
	Triceratops = { World = "DinoIsland", DisplayName = "Triceratops", Size = 225, Value = 120000000, SpawnWeight = 3 },
	LongNeck = { World = "DinoIsland", DisplayName = "Long Neck Dino", Size = 350, Value = 200000000, SpawnWeight = 1.5 },
	DiamondDinoEgg = { World = "DinoIsland", DisplayName = "Diamond Dino Egg", Size = 100, Value = 150000000, SpawnWeight = 0, Signature = true },

	-- Candy Planet (Scale 40)
	Gumdrop = { World = "CandyPlanet", DisplayName = "Gumdrop", Size = 56, Value = 100000000, SpawnWeight = 18 },
	Lollipop = { World = "CandyPlanet", DisplayName = "Lollipop", Size = 96, Value = 200000000, SpawnWeight = 14 },
	CandyCane = { World = "CandyPlanet", DisplayName = "Candy Cane", Size = 128, Value = 350000000, SpawnWeight = 10 },
	GumdropHouse = { World = "CandyPlanet", DisplayName = "Gumdrop House", Size = 320, Value = 1000000000, SpawnWeight = 3 },
	LollipopTree = { World = "CandyPlanet", DisplayName = "Lollipop Tree", Size = 400, Value = 1400000000, SpawnWeight = 2 },
	CandyCastle = { World = "CandyPlanet", DisplayName = "Candy Castle", Size = 600, Value = 2000000000, SpawnWeight = 1 },
	ChocolateVolcano = { World = "CandyPlanet", DisplayName = "Chocolate Volcano", Size = 480, Value = 1500000000, SpawnWeight = 0, Signature = true },

	-- Space (Scale 60)
	SpaceRock = { World = "Space", DisplayName = "Space Rock", Size = 84, Value = 1000000000, SpawnWeight = 18 },
	Asteroid = { World = "Space", DisplayName = "Asteroid", Size = 120, Value = 1500000000, SpawnWeight = 14 },
	Satellite = { World = "Space", DisplayName = "Satellite", Size = 240, Value = 3000000000, SpawnWeight = 8 },
	Rocket = { World = "Space", DisplayName = "Rocket", Size = 360, Value = 5000000000, SpawnWeight = 5 },
	Moon = { World = "Space", DisplayName = "Moon", Size = 600, Value = 10000000000, SpawnWeight = 2 },
	RingedPlanet = { World = "Space", DisplayName = "Ringed Planet", Size = 840, Value = 20000000000, SpawnWeight = 1 },
	TheSun = { World = "Space", DisplayName = "The Sun", Size = 840, Value = 15000000000, SpawnWeight = 0, Signature = true },
}

-- Average $/s of the 3 best spawning toys in a world
function EconomyConfig.TopValue(worldId: string): number
	local values = {}
	for _, def in EconomyConfig.Objects do
		if def.World == worldId and (def.SpawnWeight or 0) > 0 then
			table.insert(values, def.Value)
		end
	end
	table.sort(values, function(a, b)
		return a > b
	end)
	local sum, n = 0, math.min(3, #values)
	for k = 1, n do
		sum += values[k]
	end
	return if n > 0 then sum / n else 1
end

-- Round to 2 significant figures so prices look tidy ($48K, $1.3M)
local function tidy(n: number): number
	if n < 100 then
		return math.floor(n + 0.5)
	end
	local p = 10 ^ (math.floor(math.log10(n)) - 1)
	return math.floor(n / p + 0.5) * p
end

for i, w in EconomyConfig.Worlds do
	if i == 1 then
		w.UnlockCost = 0
	else
		local prev = EconomyConfig.Worlds[i - 1]
		w.UnlockCost = tidy(EconomyConfig.UnlockBase * EconomyConfig.UnlockGrowth ^ (i - 2) * EconomyConfig.TopValue(prev.Id))
	end
end

-- ─── Slime vs slime (Step 8) ─────────────────────────────────────────────────
-- From the Kitchen on, a slime that's clearly bigger slurps a smaller one by
-- touching it: the small one's unbanked toys spill on the floor and it pops back
-- to its Lab (with a few seconds of protection). The Bedroom is always safe.
EconomyConfig.PvP = {
	FromWorld = 2, -- world index where slurping other slimes starts (2 = Kitchen)
	SizeRatio = 0.75, -- you can slurp a slime smaller than 75% of your size
	Reach = 0.6, -- studs between the two slimes' edges
	SafeRadius = 28, -- studs around each world's spawn pad where nobody can be slurped
	ProtectTime = 8, -- seconds of protection after being slurped (or arriving)
	AttentionSpike = 20, -- slurping a slime is loud
	Tick = 0.15,
}

function EconomyConfig.IsPvPWorld(worldId: string?): boolean
	local w = worldById[worldId or ""]
	return w ~= nil and w.Index >= EconomyConfig.PvP.FromWorld
end

-- Can a slime of size `eater` slurp one of size `victim`?
function EconomyConfig.CanSlurpSlime(eater: number, victim: number): boolean
	return victim < eater * EconomyConfig.PvP.SizeRatio
end

-- ─── Slime Lab ───────────────────────────────────────────────────────────────
EconomyConfig.Lab = {
	MaxPlots = 8, -- one lab per player; set Game Settings > Max Players to 8
	StartPads = 3, -- display pads every new player gets
	MaxPads = 24,
	SpitInterval = 0.12, -- seconds between each spat toy (the "pa-pa-pa" rhythm)
	SpitCooldown = 1,
	HomeCooldown = 3,
	IncomeInterval = 1, -- pads pay out every this many seconds
	PadDisplayMin = 3.2, -- toys on pads are shown at least this big (studs)...
	PadDisplayMax = 6.5, -- ...and at most this big, so every pad looks like a showcase
}

-- ─── Training (in your Lab) ─────────────────────────────────────────────────
-- 💪 Strength: stand in your Food Bowl and eat. Strength makes you start every
--    world bigger (StartSizeMult).
-- 💨 Speed: roll on your Roller. Speed makes you roll faster (SpeedMult).
-- Each station has tiers, bought at the ⬆ UPGRADE sign + button next to it
-- (player attributes Up_Food / Up_Roller); a better tier gives more per second.
local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end
EconomyConfig.Training = {
	Interval = 1, -- you gain your tier's Rate every this many seconds
	-- next tier costs UpgradeBaseCost * UpgradeGrowth^level: steep, so tier k lands
	-- around world k (tier 7 ≈ $6B ~ Town, tier 10 ≈ $160T ~ Dino Island)
	UpgradeBaseCost = 250,
	UpgradeGrowth = 30,
	Food = {
		Tiers = {
			{ Name = "Cookie", Emoji = "🍪", Rate = 1, Color = rgb(214, 160, 90), Accent = rgb(110, 60, 30), Shape = "Disc" },
			{ Name = "Apple", Emoji = "🍎", Rate = 3, Color = rgb(235, 60, 60), Accent = rgb(90, 180, 70), Shape = "Ball" },
			{ Name = "Donut", Emoji = "🍩", Rate = 8, Color = rgb(255, 150, 200), Accent = rgb(200, 140, 80), Shape = "Ring" },
			{ Name = "Pizza", Emoji = "🍕", Rate = 20, Color = rgb(255, 205, 90), Accent = rgb(220, 60, 50), Shape = "Disc" },
			{ Name = "Burger", Emoji = "🍔", Rate = 50, Color = rgb(225, 165, 80), Accent = rgb(120, 70, 40), Shape = "Stack" },
			{ Name = "Cake", Emoji = "🎂", Rate = 120, Color = rgb(255, 240, 245), Accent = rgb(255, 110, 160), Shape = "Stack" },
			{ Name = "Ice Cream", Emoji = "🍦", Rate = 300, Color = rgb(170, 230, 255), Accent = rgb(240, 200, 140), Shape = "Ball" },
			{ Name = "Golden Cookie", Emoji = "🌟", Rate = 750, Color = rgb(255, 210, 60), Accent = rgb(255, 245, 170), Shape = "Disc", Neon = true },
			{ Name = "Rainbow Cake", Emoji = "🌈", Rate = 1800, Color = rgb(190, 140, 255), Accent = rgb(110, 230, 160), Shape = "Stack", Neon = true },
			{ Name = "Galaxy Jelly", Emoji = "🌌", Rate = 4500, Color = rgb(90, 70, 220), Accent = rgb(255, 120, 230), Shape = "Ball", Neon = true },
		},
	},
	Roller = {
		Tiers = {
			{ Name = "Wooden Roller", Emoji = "🌲", Rate = 1, Color = rgb(190, 140, 90), Accent = rgb(130, 90, 55) },
			{ Name = "Rubber Roller", Emoji = "⚫", Rate = 3, Color = rgb(70, 70, 80), Accent = rgb(255, 200, 60) },
			{ Name = "Candy Roller", Emoji = "🍬", Rate = 8, Color = rgb(255, 130, 180), Accent = rgb(255, 255, 255) },
			{ Name = "Metal Roller", Emoji = "⚙️", Rate = 20, Color = rgb(180, 190, 205), Accent = rgb(90, 100, 120) },
			{ Name = "Turbo Roller", Emoji = "🔥", Rate = 50, Color = rgb(255, 120, 40), Accent = rgb(255, 220, 60) },
			{ Name = "Jelly Roller", Emoji = "💚", Rate = 120, Color = rgb(110, 230, 140), Accent = rgb(220, 255, 230) },
			{ Name = "Lightning Roller", Emoji = "⚡", Rate = 300, Color = rgb(255, 230, 70), Accent = rgb(80, 150, 255), Neon = true },
			{ Name = "Rainbow Roller", Emoji = "🌈", Rate = 750, Color = rgb(190, 140, 255), Accent = rgb(110, 230, 160), Neon = true },
			{ Name = "Rocket Roller", Emoji = "🚀", Rate = 1800, Color = rgb(235, 240, 250), Accent = rgb(255, 80, 80), Neon = true },
			{ Name = "Galaxy Roller", Emoji = "🌌", Rate = 4500, Color = rgb(90, 70, 220), Accent = rgb(255, 120, 230), Neon = true },
		},
	},
}

function EconomyConfig.TrainingUpgradeCost(level: number): number
	local t = EconomyConfig.Training
	return math.floor(t.UpgradeBaseCost * t.UpgradeGrowth ^ level + 0.5)
end

-- Strength -> start size multiplier. 100 = x1.5, 1K = x2.7, 10K = x4.3, 1M = x7.6
function EconomyConfig.StrengthSizeMult(strength: number): number
	return 1 + 0.5 * math.log(1 + math.max(0, strength) / 100, 2)
end

-- Speed -> walk speed multiplier: +0.25x every time your Speed doubles (from 100),
-- up to 4.5x. 100 = x1.25, 1K = x1.86, 10K = x2.66, 100K = x3.49, ~1.6M = x4.5 (max).
-- From City on, Guardians can't be outrun at all: hide or drain home.
EconomyConfig.SpeedCap = 4.5
function EconomyConfig.SpeedStatMult(speed: number): number
	return math.min(EconomyConfig.SpeedCap, 1 + 0.25 * math.log(1 + math.max(0, speed) / 100, 2))
end

-- ─── Upgrades (the 🛒 Shop) ─────────────────────────────────────────────────
-- Cost of the next level = BaseCost * CostGrowth^level. Effect at a level = Effect(level).
-- Costs grow exponentially while effects grow in even steps, so every level takes
-- longer to afford than the last (the late levels line up with the late worlds).
EconomyConfig.Upgrades = {
	-- (Food Bowl / Roller tiers are bought at their signs in the Lab, not here;
	-- pads come from rebirths: +1 pad per rebirth)
	Order = { "Stickiness", "Magnet", "Stealth", "Bounce", "BoxBonus" },
	Stickiness = {
		DisplayName = "Sticky", Emoji = "🍯", Color = Color3.fromRGB(255, 200, 80),
		Description = "Gulp things faster, lift heavy toys quicker",
		BaseCost = 100, CostGrowth = 5, MaxLevel = 15,
		Effect = function(level) return 1 + 0.15 * level end, -- StickinessMult
		Format = function(v) return string.format("x%.2f sticky", v) end,
	},
	Magnet = {
		DisplayName = "Magnet", Emoji = "🧲", Color = Color3.fromRGB(255, 110, 140),
		Description = "Grab toys from further away",
		BaseCost = 150, CostGrowth = 7, MaxLevel = 10,
		Effect = function(level) return 1.2 * level end, -- extra reach in studs
		Format = function(v) return string.format("+%.1f reach", v) end,
	},
	Stealth = {
		DisplayName = "Stealth", Emoji = "🙈", Color = Color3.fromRGB(140, 120, 230),
		Description = "Guardians notice you slower",
		BaseCost = 300, CostGrowth = 6, MaxLevel = 10,
		Effect = function(level) return 1 - 0.06 * level end, -- StealthMult: Attention fills at this share (min 40%)
		Format = function(v) return string.format("%d%% noise", math.floor(v * 100 + 0.5)) end,
	},
	Bounce = {
		DisplayName = "Bounce", Emoji = "🦘", Color = Color3.fromRGB(90, 210, 160),
		Description = "Jump higher over furniture and hazards",
		BaseCost = 120, CostGrowth = 4, MaxLevel = 10,
		Effect = function(level) return 1 + 0.1 * level end, -- JumpMult
		Format = function(v) return string.format("x%.1f jump", v) end,
	},
	BoxBonus = {
		DisplayName = "Box Bonus", Emoji = "📦", Color = Color3.fromRGB(230, 170, 100),
		Description = "The Toy Box pays more for every toy",
		BaseCost = 250, CostGrowth = 5, MaxLevel = 15,
		Effect = function(level) return 1 + 0.2 * level end, -- BoxMult
		Format = function(v) return string.format("x%.1f box", v) end,
	},
}

function EconomyConfig.UpgradeCost(id: string, level: number): number
	local u = EconomyConfig.Upgrades[id]
	return math.floor(u.BaseCost * u.CostGrowth ^ level + 0.5)
end

-- ─── Toy Box ─────────────────────────────────────────────────────────────────
-- At your Lab you pick which toys go on your pads. Everything else you spit
-- goes into the big cardboard Toy Box and pays once, by rarity.
EconomyConfig.Box = {
	Pay = { Common = 1, Rare = 25, Epic = 250, Legendary = 1000, Mythic = 5000 }, -- times the toy's world ValueMult
	SpitTime = 3, -- "rest into the box" streams every toy in about this many seconds...
	MinInterval = 0.03, -- ...but never faster than this between toys
	PileModels = 20, -- how many toys you can see sitting on top of the heap
	RimCount = 60, -- the heap reaches the top of the box at about this many toys...
	MaxHeight = 11.5, -- ...and keeps growing slowly up to this many studs high (a round mound on top, never wider than the box)
}

-- ─── Spawning ────────────────────────────────────────────────────────────────
EconomyConfig.Spawning = {
	Bedroom = { MaxObjects = 150, RespawnInterval = 0.6, SpawnPerTick = 2 }, -- the room is 1.5x bigger now
	-- fewer, bigger, more valuable things in every world after
	Kitchen = { MaxObjects = 220, RespawnInterval = 0.6, SpawnPerTick = 2 },
	Backyard = { MaxObjects = 160, RespawnInterval = 0.8, SpawnPerTick = 2 },
	ToyStore = { MaxObjects = 120, RespawnInterval = 1, SpawnPerTick = 1 },
	Town = { MaxObjects = 90, RespawnInterval = 1.2, SpawnPerTick = 1 },
	ThemePark = { MaxObjects = 70, RespawnInterval = 1.5, SpawnPerTick = 1 },
	City = { MaxObjects = 55, RespawnInterval = 1.8, SpawnPerTick = 1 },
	DinoIsland = { MaxObjects = 40, RespawnInterval = 2.2, SpawnPerTick = 1 },
	CandyPlanet = { MaxObjects = 30, RespawnInterval = 2.6, SpawnPerTick = 1 },
	Space = { MaxObjects = 20, RespawnInterval = 3, SpawnPerTick = 1 },
}

-- ─── Merging (Step 9) ───────────────────────────────────────────────────────
-- 3 of the SAME toy (same rarity, same size tier) on your pads squish together
-- into one bigger version worth Mult x one of them, freeing 2 pads.
-- 3 Giants make a Colossal. Mega toys (Daily Mega Object) don't merge.
EconomyConfig.Merge = {
	Count = 3,
	Tiers = {
		{ Name = "Giant", Emoji = "🔶", Mult = 5, Scale = 1.3, Color = Color3.fromRGB(255, 160, 60) },
		{ Name = "Colossal", Emoji = "🔷", Mult = 25, Scale = 1.6, Color = Color3.fromRGB(80, 170, 255) },
	},
}

function EconomyConfig.MergeTier(tier: number?)
	return EconomyConfig.Merge.Tiers[tier or 0]
end

-- "Giant Teddy Bear", "⭐ Mega Teddy Bear"
function EconomyConfig.SizeName(name: string, tier: number?, mega: boolean?): string
	local t = EconomyConfig.MergeTier(tier)
	if t then
		name = t.Name .. " " .. name
	end
	if mega then
		name = "⭐ Mega " .. name
	end
	return name
end

-- ─── Rebirth (Step 9) ───────────────────────────────────────────────────────
-- Start over for a permanent money boost. Resets: money, worlds, pads + their toys,
-- the toys inside you, the 🛒 Shop upgrades, 💪 Strength (start size), 💨 Speed and
-- the Food Bowl / Roller tiers. Keeps: the Toy Box, the collection book and leaderboards.
-- Gives: +50% money forever and +1 display pad forever (Lab.StartPads + rebirths).
EconomyConfig.Rebirth = {
	BaseCost = 25e6, -- money you need for the first rebirth (about when you can afford the Toy Store)...
	CostGrowth = 3, -- ...x3 for each one after
	MoneyBonus = 0.5, -- +50% money (pads AND the Toy Box) per rebirth, forever
	PadsPerRebirth = 1, -- +1 display pad per rebirth, forever (up to Lab.MaxPads)
}

function EconomyConfig.RebirthCost(rebirths: number): number
	local r = EconomyConfig.Rebirth
	return r.BaseCost * r.CostGrowth ^ (rebirths or 0)
end

-- ─── Collection book (Step 9) ───────────────────────────────────────────────
-- Find every toy of a world (any rarity) to complete its page: +PageBonus money forever.
EconomyConfig.Book = {
	PageBonus = 0.1,
}

-- Every toy that belongs on a world's page (spawning toys + its Signature Mythic), sorted by value
local pages = {}
function EconomyConfig.BookPage(worldId: string): { string }
	if not pages[worldId] then
		local list = {}
		for id, def in EconomyConfig.Objects do
			if def.World == worldId and ((def.SpawnWeight or 0) > 0 or def.Signature) then
				table.insert(list, id)
			end
		end
		table.sort(list, function(a, b)
			local da, db = EconomyConfig.Objects[a], EconomyConfig.Objects[b]
			if da.Value ~= db.Value then
				return da.Value < db.Value
			end
			return a < b
		end)
		pages[worldId] = list
	end
	return pages[worldId]
end

-- Total money multiplier from rebirths and finished book pages
function EconomyConfig.MoneyMult(rebirths: number, pagesDone: number): number
	return (1 + EconomyConfig.Rebirth.MoneyBonus * (rebirths or 0)) * (1 + EconomyConfig.Book.PageBonus * (pagesDone or 0))
end

-- ─── Events (Step 9) ────────────────────────────────────────────────────────
EconomyConfig.Events = {
	MoneyRain = {
		Every = 20 * 60, -- seconds between Money Rains (first one FirstDelay after the server starts)
		FirstDelay = 6 * 60,
		Duration = 40,
		CoinsPerSecond = 2, -- per player, falling around them
		CoinSeconds = 6, -- each coin pays this many seconds of your income...
		MinCoin = 25, -- ...but at least this x your best world's ValueMult
		Lifetime = 15, -- coins on the floor disappear after this long
	},
	Mega = {
		-- The Daily Mega Object: every day each world picks one of its toys. A MEGA
		-- one (Legendary glow, hold to slurp) shows up there now and then.
		Mult = 4, -- times a Legendary of that toy (Legendary is already x25)
		Scale = 2.2, -- it's this much bigger than the normal toy (so you need to be bigger to slurp it)
		Every = 8 * 60, -- seconds after one is taken before the next appears
		FirstDelay = 90, -- seconds after someone arrives in a world
	},
}

-- Today's Mega toy for a world (the same for everyone all day, UTC)
function EconomyConfig.MegaToday(worldId: string, day: number?): string?
	local list = {}
	for _, id in EconomyConfig.BookPage(worldId) do
		if (EconomyConfig.Objects[id].SpawnWeight or 0) > 0 then
			table.insert(list, id)
		end
	end
	if #list == 0 then
		return nil
	end
	local d = day or math.floor(os.time() / 86400)
	local w = EconomyConfig.World(worldId)
	return list[Random.new(d * 31 + (if w then w.Index else 0)):NextInteger(1, #list)]
end

return EconomyConfig
