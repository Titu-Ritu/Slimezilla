--[[
	GuardianConfig — every number for the Guardian chase, Attention Meter and
	Drain Home. Tune freely.

	Attention (0–100) only exists outside the Lab, in worlds that have a Guardian.
	It fills while you move (more when you're big), spikes when you absorb
	(more for quick combos, big or rare objects), and drains when you sit still,
	sneak, or hide. At 100 that world's Guardian is alerted.
]]

local EconomyConfig = require(script.Parent.EconomyConfig)
local Difficulty = EconomyConfig.Difficulty

local GuardianConfig = {}

-- Which world has which Guardian (more fields are added piece by piece)
GuardianConfig.Guardians = {
	Bedroom = {
		DisplayName = "Mom",
		Emoji = "👩",
		Behavior = "Mom", -- module in ServerScriptService.Server.Guardians.Behaviors
		PatrolSpeed = 27, -- studs/sec while strolling between patrol points (big room, big mom)
		PatrolPause = 2, -- seconds she stops at each point to look around
		AlertTime = 0, -- seconds of "!" before a chase starts (0 = she charges the moment she spots you)
		LoseSightTime = 3, -- out of sight this long -> she starts Searching
		SearchTime = 4, -- searching this long without finding you -> she gives up
		GiveUpTime = 2.6, -- length of the funny "huh?" moment
		ChaseMaxTime = 18, -- a chase never lasts longer than this
		CaughtTime = 1.8, -- her little celebration after a catch
		SightRange = 200, -- how far she can (re)spot you while searching
		CatchReach = 2.5, -- studs between her vacuum nozzle and your slime's edge (small = fair)
		GraceTime = 5, -- after she loses or gives up on you, she won't re-notice you for this long
		AfterEscapeAttention = 55, -- your meter after escaping (still tense, not reset)
		VacuumRange = 28, -- the vacuum gently pulls slimes this close to the nozzle...
		VacuumPull = 3, -- ...at most this many studs/sec (always slower than you can roll)
		SpeedMult = 1, -- chase speed multiplier on top of the speed curve (later Guardians are faster)
		-- Seeing you: while she patrols and you're in front of her, closer than SpotRange
		-- and not hidden, your Attention fills by SpotFill per second (so sneak behind her)
		SpotRange = 30,
		SpotFill = 8,
	},
}

-- Every later world's Guardian: Mom's settings scaled up EXPONENTIALLY per world
-- (EconomyConfig.Difficulty), plus its own changes. SpeedMult multiplies the chase
-- speed curve: by the middle worlds an untrained slime can't outrun the Guardian,
-- so 💨 Speed training and hiding spots matter more and more.
local LATER = {
	{ "Kitchen", { DisplayName = "Chef Dad", Emoji = "👨‍🍳", Behavior = "ChefDad" } },
	{ "Backyard", { DisplayName = "The Big Dog", Emoji = "🐶", Behavior = "BigDog", CatchReach = 3 } },
	{ "ToyStore", { DisplayName = "Security Robot", Emoji = "🤖", Behavior = "SecurityRobot" } },
	{ "Town", { DisplayName = "The Garbage Truck", Emoji = "🚛", Behavior = "GarbageTruck", CatchReach = 3.5, PatrolPause = 1 } },
	{ "ThemePark", { DisplayName = "Giant Mascot Bear", Emoji = "🐻", Behavior = "MascotBear" } },
	{ "City", { DisplayName = "Slime Patrol Helicopter", Emoji = "🚁", Behavior = "Helicopter", CatchReach = 3.5, SightRange = 320 } },
	{ "DinoIsland", { DisplayName = "Mama T-Rex", Emoji = "🦖", Behavior = "MamaTRex", CatchReach = 3.5 } },
	{ "CandyPlanet", { DisplayName = "Gingerbread Giant", Emoji = "🍪", Behavior = "GingerbreadGiant" } },
	{ "Space", { DisplayName = "The Black Hole", Emoji = "🕳️", Behavior = "BlackHole", VacuumRange = 70, VacuumPull = 6, CatchReach = 4 } },
}
local function round(n: number, step: number): number
	return math.floor(n / step + 0.5) * step
end
for i, entry in LATER do
	local mom = GuardianConfig.Guardians.Bedroom
	local cfg = table.clone(mom)
	local speed, stamina, senses = Difficulty.GuardianSpeed ^ i, Difficulty.GuardianStamina ^ i, Difficulty.GuardianSenses ^ i
	cfg.SpeedMult = round(speed, 0.01) -- Kitchen 1.11x ... Space 2.56x
	cfg.PatrolSpeed = round(mom.PatrolSpeed * speed, 0.1)
	cfg.PatrolPause = round(mom.PatrolPause / stamina, 0.1) -- looks around for less time
	cfg.ChaseMaxTime = round(mom.ChaseMaxTime * stamina, 0.1) -- chases last longer (Space ~33 s)
	cfg.LoseSightTime = round(mom.LoseSightTime * stamina, 0.1)
	cfg.SearchTime = round(mom.SearchTime * stamina, 0.1)
	cfg.SightRange = round(240 * senses, 1)
	cfg.CatchReach = round(mom.CatchReach * senses, 0.1)
	cfg.GraceTime = round(mom.GraceTime / senses, 0.1) -- re-notices you sooner
	cfg.AfterEscapeAttention = math.min(80, round(mom.AfterEscapeAttention * stamina ^ 0.5, 1))
	cfg.VacuumRange = round(mom.VacuumRange * senses, 1)
	cfg.VacuumPull = round(mom.VacuumPull * speed, 0.1)
	cfg.SpotRange = round(Difficulty.SpotRange * senses, 1)
	cfg.SpotFill = round(Difficulty.SpotFill * Difficulty.Attention ^ i, 0.1)
	for k, v in entry[2] do
		-- a Guardian's own reach / range is its base, still scaled by the world
		if k == "CatchReach" or k == "SightRange" or k == "VacuumRange" then
			v = round(v * senses, 0.1)
		elseif k == "VacuumPull" then
			v = round(v * speed, 0.1)
		end
		cfg[k] = v
	end
	GuardianConfig.Guardians[entry[1]] = cfg
end

-- Shared chase tuning
GuardianConfig.Chase = {
	AITick = 0.1, -- the AI thinks 10x per second
	PathRecompute = 0.6, -- at most one pathfinding request per this many seconds
	DirectChaseRange = 80, -- with a clear line closer than this, skip pathfinding

	-- Guardian chase speed = target slime's BASE walk speed (without 💨 Speed
	-- training) * ratio. Guardians are faster than an untrained slime of any size:
	-- to get away you train 💨 Speed, duck into a hiding spot or drain home.
	-- Doublings = how many times the slime has doubled from its start size.
	SpeedCurve = {
		{ Doublings = 0, Ratio = 1.95 }, -- ~2x a brand-new slime's speed
		{ Doublings = 1, Ratio = 2.03 },
		{ Doublings = 2, Ratio = 2.1 },
		{ Doublings = 3, Ratio = 2.18 },
		{ Doublings = 4, Ratio = 2.25 },
	},
}

function GuardianConfig.ChaseSpeedRatio(doublings: number): number
	local curve = GuardianConfig.Chase.SpeedCurve
	if doublings <= curve[1].Doublings then
		return curve[1].Ratio
	end
	for i = 2, #curve do
		local a, b = curve[i - 1], curve[i]
		if doublings <= b.Doublings then
			local t = (doublings - a.Doublings) / (b.Doublings - a.Doublings)
			return a.Ratio + (b.Ratio - a.Ratio) * t
		end
	end
	return curve[#curve].Ratio
end

GuardianConfig.Attention = {
	Max = 100,
	TickInterval = 0.2, -- server updates attention 5x per second
	SneakSpeedFraction = 0.35, -- moving slower than this share of your walk speed = sneaking
	LabDrainPerSecond = 40, -- attention melts away quickly once you're home
	ComboWindow = 1.2, -- absorbs closer together than this (seconds) build a combo
	ComboMax = 8,
	-- the closer you are to the Guardian, the louder everything you do is
	NearGuardianRange = 90, -- studs: inside this, noise ramps up...
	NearGuardianBoost = 2, -- ...up to (1 + this)x right next to her

	-- Default rates (per second unless noted). Worlds override any of these below.
	Defaults = {
		MoveFill = 3, -- while moving at full speed, at starting size
		SizeFillPerDoubling = 1.6, -- extra fill each time your size doubles
		StillDrain = 4, -- standing still (slow, so stopping helps but isn't a free reset)
		SneakDrain = 2, -- creeping slowly
		HiddenDrain = 12, -- inside a hiding spot (piece 4)
		AbsorbSpike = 2.5, -- every absorb (one-time)
		ComboSpike = 1, -- extra per chained absorb in a combo (one-time)
		BigObjectRatio = 0.7, -- objects at least this share of your size count as "big" (GULP-sized)
		BigSpike = 14, -- one-time spike for a big object
		RareSpike = 25, -- one-time spike for absorbing a Treasure (Rare and up)
	},

	-- Per-world changes on top of Defaults. Later worlds are also scaled by
	-- EconomyConfig.Difficulty.Attention in AttentionFor (noise up, draining down).
	Worlds = {
		Bedroom = { MoveFill = 2.5, SizeFillPerDoubling = 1.4 }, -- first world: the gentlest
	},
}

-- Drain Home: squish down the drain instead of teleporting instantly
GuardianConfig.Drain = {
	MinTime = 2, -- seconds to drain when tiny...
	MaxTime = 8, -- ...up to this when huge
	SmallSize = 3, -- physical size (studs) that gets MinTime
	HugeSize = 48, -- physical size that gets MaxTime (log curve in between)
	RequestCooldown = 0.5, -- spam protection on the Home button
	PipeRise = 0.35, -- the Goo Pipe pops up this fast before your slime starts sinking in
}

-- Feel: music, heartbeat, red vignette, popups, stomps (client side, FeelController)
GuardianConfig.Feel = {
	DangerDistance = 100, -- a hunting Guardian closer than this (while you're chased or draining) = heartbeat + red edges
	ChasedMinDanger = 0.25, -- a little heartbeat the whole time you're chased, even when she's far
	VignetteStrength = 0.55, -- how red the screen edges get at full danger (0-1)
	HeartbeatSpeedUp = 0.6, -- heartbeat plays up to 60% faster when she's right behind you
	ChaseMusicSpeed = 1.2, -- music plays this much faster during a chase
	MusicTween = 1.2, -- seconds to speed up / calm down
	CloseCallDistance = 70, -- a drain finishing with her this close (or still hunting you) = "SAFE!"
	StompDistance = 65, -- her footsteps shake your screen when she's chasing this close
	StompShake = 0.35,
}

-- Getting caught: grab, fling back to the Lab, drop some loot
GuardianConfig.Catch = {
	SpillFraction = 1, -- share of UNBANKED toys you lose; they spill on the floor for anyone (pads + money are never touched)
	MaxSpill = 150, -- at most this many land on the floor (lag guard); any extra are just lost
	GrabTime = 0.7, -- stuck on the vacuum nozzle, wiggling
	FlingTime = 0.55, -- then YEET into the sky...
	DropHeight = 30, -- ...and plop down from this high above your Lab
	ProtectTime = 5, -- spawn protection (no Attention, can't be caught) when you go back through the portal
}

-- Objects on the ground that came out of a slime (spilled when caught, or spat out)
GuardianConfig.Spill = {
	Lifetime = 60, -- seconds before they fade away
	BlinkTime = 10, -- they blink during the last seconds
	FlyTime = 0.7, -- arc out of the slime (nobody can grab them mid-air)
	ScatterMin = 4, -- catch spill lands this far from the slime's edge...
	ScatterMax = 16, -- ...up to this far
	MaxPerWorld = 300, -- oldest ones vanish early past this (lag guard)

	-- Spitting outside the Lab: a quick way to shrink and squeeze into a hiding spot
	SpitFraction = 0.2, -- biggest toys first, this share per press...
	SpitMax = 8, -- ...at most this many
	SpitCooldown = 0.45,
	SpitMin = 3, -- landing distance in front of you (plus your radius)
	SpitFar = 10,
	OwnerPickupDelay = 3, -- the slime that dropped them can't re-absorb them for this long
}

-- Attention settings for a world, or nil if that world has no Guardian
function GuardianConfig.AttentionFor(worldId: string?)
	if not worldId or not GuardianConfig.Guardians[worldId] then
		return nil
	end
	local out = table.clone(GuardianConfig.Attention.Defaults)
	for k, v in GuardianConfig.Attention.Worlds[worldId] or {} do
		out[k] = v
	end
	-- exponentially noisier worlds: fills faster, drains slower
	local loud = EconomyConfig.Hard(worldId, Difficulty.Attention)
	for _, k in { "MoveFill", "AbsorbSpike", "ComboSpike", "BigSpike", "RareSpike" } do
		out[k] *= loud
	end
	for _, k in { "StillDrain", "SneakDrain", "HiddenDrain" } do
		out[k] /= loud ^ 0.5
	end
	return out
end

return GuardianConfig
