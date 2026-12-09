--[[
	TreasureConfig — rarities, their look, and which objects can become Treasures.

	A Treasure is a normal world object with a "Rarity" attribute. Its Value is
	the object's base Value * the rarity Multiplier. Each rarity is hard to get
	in its own way (Challenge):
	  Common     Normal    roll over it
	  Rare       Runaway   it grows legs and runs off
	  Epic       Runaway   runs off fast (faster than a Rare, keeps going longer)
	  Legendary  Heavy     stays put, but it's big: touch it and hold to slurp
	  Mythic     Runaway + Heavy   runs straight to the Guardian and hides by her feet;
	                       catch up and touch it and it stops: hold to slurp
	Epic, Legendary and Mythic only show up once in a while (Worlds.*.Spawning).

	Visual (client, TreasureController): Highlight outline, sparkles, a
	shimmering aura bubble, a pulsing ground ring, a floating label, and a light
	pillar for the top rarities. Rarer = more dramatic.
]]

local TreasureConfig = {}

TreasureConfig.Order = { "Common", "Rare", "Epic", "Legendary", "Mythic" }

TreasureConfig.Rarities = {
	Common = {
		Order = 1,
		DisplayName = "Common",
		Multiplier = 1,
		Challenge = "Normal",
		Color = Color3.fromRGB(235, 235, 245),
		-- no Visual: commons look like every other toy
	},
	Rare = {
		Order = 2,
		DisplayName = "Rare",
		Emoji = "💎",
		Multiplier = 3,
		Challenge = "Runaway",
		Color = Color3.fromRGB(70, 170, 255),
		Visual = {
			Sparkles = 4, -- particles per second
			AuraScale = 1.45, -- aura bubble size vs the object
			RingScale = 1.6, -- glowing floor ring size vs the object
			FillTransparency = 0.8, -- Highlight fill (1 = outline only)
			Pillar = 0, -- light pillar height in studs (0 = none)
			LabelRange = 70, -- label visible from this far
			SeeThroughWalls = false, -- outline shows through furniture
		},
	},
	Epic = {
		Order = 3,
		DisplayName = "Epic",
		Emoji = "🔮",
		Multiplier = 8,
		Challenge = "Runaway",
		Color = Color3.fromRGB(185, 90, 255),
		Visual = {
			Sparkles = 8,
			AuraScale = 1.6,
			RingScale = 1.9,
			FillTransparency = 0.7,
			Pillar = 0,
			LabelRange = 100,
			SeeThroughWalls = false,
		},
	},
	Legendary = {
		Order = 4,
		DisplayName = "Legendary",
		Emoji = "👑",
		Multiplier = 25,
		Challenge = "Heavy", -- stays put: touch it and hold Slurp
		Color = Color3.fromRGB(255, 196, 40),
		Visual = {
			Sparkles = 14,
			AuraScale = 1.75,
			RingScale = 2.2,
			FillTransparency = 0.6,
			Pillar = 40,
			LabelRange = 160,
			SeeThroughWalls = true,
		},
	},
	Mythic = {
		Order = 5,
		DisplayName = "Mythic",
		Emoji = "🌈",
		Multiplier = 80,
		Challenge = "Heavy", -- hold to slurp...
		Runs = true, -- ...but it runs away first: touch it and it stops running
		Color = Color3.fromRGB(255, 90, 200),
		Rainbow = true, -- colors cycle through the rainbow
		Visual = {
			Sparkles = 22,
			AuraScale = 1.9,
			RingScale = 2.6,
			FillTransparency = 0.5,
			Pillar = 70,
			LabelRange = 260,
			SeeThroughWalls = true,
		},
	},
}

-- Client effect limits (mobile friendly)
TreasureConfig.Effects = {
	MaxHighlights = 12, -- Roblox draws at most 31 Highlights; the nearest Treasures get one
	VisualRange = 240, -- effects only animate for Treasures this close to the camera
}

-- Runaway Treasures (Rare, Epic, Mythic): sprout legs and run when a slime gets close.
-- These are the Rare settings; RunawayByRarity below changes some of them.
TreasureConfig.Runaway = {
	TriggerDistance = 16, -- studs from the slime's edge that startle it
	ChaseDistance = 34, -- a slime this close keeps it running (and makes noise)
	CalmTime = 5, -- nobody chasing for this long -> it sits down again
	SpeedRatio = 0.9, -- run speed vs a start-size slime's walk speed (Rares are a bit slower than you)
	TiredAfter = 12, -- after running this long it gets tired...
	TiredTime = 4, -- ...and runs at TiredSpeed for this long (always catchable!)
	TiredSpeed = 0.55,
	Zigzag = 0.55, -- radians of side-to-side weave
	ZigzagRate = 3.2, -- weaves per second-ish
	HopHeight = 3.5, -- can hop over things this tall
	CoverPull = 0.7, -- how much it prefers running toward cover (hiding spots it can reach)
	CoverMinSize = 5, -- only hiding spots at least this roomy count as cover (so slimes can follow)
	NoisePerSecond = 6, -- extra Attention per second for each slime chasing within ChaseDistance
	Tick = 1 / 15, -- server steering rate
}

TreasureConfig.RunawayByRarity = {
	Epic = {
		TriggerDistance = 22, -- notices you from further away
		SpeedRatio = 1.2, -- faster than a start-size slime: grow (or train Speed) to catch it
		TiredAfter = 14, -- runs longer before tiring...
		TiredSpeed = 0.5, -- ...but still always gets tired and catchable
		Zigzag = 0.65,
	},
	Mythic = {
		Mode = "ToGuardian", -- runs to the world's Guardian and stays close to her
		TriggerDistance = 22,
		SpeedRatio = 1.3, -- as fast as a Legendary
		TiredAfter = 14,
		GuardianStay = 16, -- once this close to the Guardian it dodges around her instead
		Zigzag = 0.4,
	},
}

-- Runaway settings for a rarity (defaults + that rarity's changes), sped up
-- exponentially in later worlds (EconomyConfig.Difficulty.TreasureSpeed)
function TreasureConfig.RunawayFor(rarity: string?, worldId: string?)
	local out = table.clone(TreasureConfig.Runaway)
	for k, v in TreasureConfig.RunawayByRarity[rarity or ""] or {} do
		out[k] = v
	end
	local EconomyConfig = require(script.Parent.EconomyConfig)
	local hard = EconomyConfig.Hard(worldId, EconomyConfig.Difficulty.TreasureSpeed)
	out.SpeedRatio *= hard
	out.TriggerDistance *= hard
	out.TiredAfter *= hard
	return out
end

-- Heavy Treasures (Epic): touch one, then HOLD the Slurp button until the circle fills
TreasureConfig.Heavy = {
	BaseTime = 2, -- seconds of holding for a tiny Treasure...
	TimePerStud = 0.4, -- ...plus this much per stud of its size
	MinTime = 1.5,
	MaxTime = 9,
	StickinessPower = 1, -- hold time is divided by StickinessMult ^ this (the Stickiness upgrade)
	Reach = 1.5, -- studs between your slime's edge and the Treasure to start
	BreakDistance = 4, -- drift this far away and the slurp breaks
	AttentionPerSecond = 14, -- slurping is LOUD
	StartCooldown = 0.4, -- spam protection on the remote
}

function TreasureConfig.SlurpTime(physicalSize: number, stickinessMult: number?, worldId: string?): number
	local h = TreasureConfig.Heavy
	local EconomyConfig = require(script.Parent.EconomyConfig)
	local t = math.clamp(h.BaseTime + physicalSize * h.TimePerStud, h.MinTime, h.MaxTime)
		* EconomyConfig.Hard(worldId, EconomyConfig.Difficulty.SlurpTime)
	return t / ((stickinessMult or 1) ^ h.StickinessPower)
end

-- Which objects can show up as each rarity, per world (filled in by later steps)
TreasureConfig.Worlds = {
	Bedroom = {
		-- automatic spawning per rarity: at most Max alive, one more every Interval seconds
		-- (only while someone is in the world). The big ones are rare on purpose.
		Spawning = {
			Rare = { Max = 3, Interval = 30 },
			-- FirstDelay = seconds after someone arrives before the first one can show up
			Epic = { Max = 1, Interval = 180, FirstDelay = 60 }, -- one every 3 minutes
			Legendary = { Max = 1, Interval = 420, FirstDelay = 150, Announce = true }, -- every 7 minutes
			Mythic = { Max = 1, Interval = 900, FirstDelay = 300, Announce = true }, -- every 15 minutes
		},
		Rare = { "RubberDuck", "ToyCar", "LegoBrick" }, -- small and quick: they run away
		Epic = { "RubberDuck", "LegoBrick", "ToyCar", "ABCBlock", "Book" }, -- fast runners (some small enough for a brand-new slime)
		Legendary = { "TeddyBear", "BeachBall" }, -- big and heavy: hold to slurp
		Mythic = { "ToyCar", "BeachBall", "TeddyBear" }, -- they run to Mom!
	},
}

-- Later worlds: same spawn rhythm as the Bedroom; their Mythic is the world's
-- one-of-a-kind Signature Treasure (it runs to that world's Guardian).
local LATER = {
	Kitchen = { Rare = { "Spoon", "Apple", "Cupcake" }, Epic = { "Apple", "Cupcake", "CerealBox" }, Legendary = { "Teapot", "Toaster" }, Mythic = { "DiamondCookieJar" } },
	Backyard = { Rare = { "Acorn", "Flower", "Frisbee" }, Epic = { "Flower", "Frisbee", "GardenGnome" }, Legendary = { "WateringCan", "Lawnmower" }, Mythic = { "GoldenBone" } },
	ToyStore = { Rare = { "ActionFigure", "Yoyo", "RobotToy" }, Epic = { "Yoyo", "RobotToy", "Kite" }, Legendary = { "ToyTrain", "Bike" }, Mythic = { "RainbowRockingHorse" } },
	Town = { Rare = { "FireHydrant", "TrafficCone", "Mailbox" }, Epic = { "TrafficCone", "Mailbox", "ParkBench" }, Legendary = { "StreetLamp", "Car" }, Mythic = { "GoldenIceCreamTruck" } },
	ThemePark = { Rare = { "CottonCandy", "Balloon", "Popcorn" }, Epic = { "Balloon", "Popcorn", "BumperCar" }, Legendary = { "BumperCar", "TeacupRide" }, Mythic = { "CrystalCarousel" } },
	City = { Rare = { "Pigeon", "PhoneBooth", "HotDogCart" }, Epic = { "Pigeon", "PhoneBooth", "HotDogCart" }, Legendary = { "Taxi", "Billboard" }, Mythic = { "GoldenSkyscraper" } },
	DinoIsland = { Rare = { "Fern", "DinoEgg", "Fossil" }, Epic = { "DinoEgg", "Fossil" }, Legendary = { "PalmTree", "Triceratops" }, Mythic = { "DiamondDinoEgg" } },
	CandyPlanet = { Rare = { "Gumdrop", "Lollipop", "CandyCane" }, Epic = { "Lollipop", "CandyCane" }, Legendary = { "GumdropHouse", "LollipopTree" }, Mythic = { "ChocolateVolcano" } },
	Space = { Rare = { "SpaceRock", "Asteroid", "Satellite" }, Epic = { "Asteroid", "Satellite" }, Legendary = { "Rocket", "Moon" }, Mythic = { "TheSun" } },
}
for worldId, pools in LATER do
	pools.Spawning = TreasureConfig.Worlds.Bedroom.Spawning
	TreasureConfig.Worlds[worldId] = pools
end

function TreasureConfig.Get(rarity: string?)
	return TreasureConfig.Rarities[rarity or "Common"] or TreasureConfig.Rarities.Common
end

function TreasureConfig.IsTreasure(rarity: string?): boolean
	return rarity ~= nil and rarity ~= "Common" and TreasureConfig.Rarities[rarity] ~= nil
end

-- Turn an object model (from ObjectFactory) into a Treasure of this rarity.
-- Sets the Rarity attribute and multiplies its Value.
function TreasureConfig.Apply(model: Model, rarity: string?)
	if not TreasureConfig.IsTreasure(rarity) then
		return
	end
	local r = TreasureConfig.Rarities[rarity :: string]
	model:SetAttribute("Rarity", rarity)
	model:SetAttribute("Value", (model:GetAttribute("Value") or 0) * r.Multiplier)
end

-- "Rare Rubber Duck"
function TreasureConfig.FullName(displayName: string, rarity: string?): string
	if not TreasureConfig.IsTreasure(rarity) then
		return displayName
	end
	return TreasureConfig.Rarities[rarity :: string].DisplayName .. " " .. displayName
end

-- Rainbow color for Mythic effects at time t
function TreasureConfig.RainbowAt(t: number): Color3
	return Color3.fromHSV((t * 0.25) % 1, 0.55, 1)
end

return TreasureConfig
