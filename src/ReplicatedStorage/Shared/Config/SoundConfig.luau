--[[
	SoundConfig — every sound the game plays.
	Paste Creator Store sound IDs as "rbxassetid://123456". An empty Id = silent
	(the game still works). The two rbxasset:// sounds ship with Roblox.
	Pitch = random range for variety, so repeated sounds never feel robotic.
]]

return {
	Land = { Id = "rbxasset://sounds/action_jump_land.mp3", Volume = 0.45, Pitch = { 1.25, 1.5 } },
	Jump = { Id = "rbxasset://sounds/action_jump.mp3", Volume = 0.35, Pitch = { 1.4, 1.6 } },
	Splat = { Id = "rbxassetid://128710847750782", Volume = 0.5, Pitch = { 0.9, 1.15 } }, -- "SLIME SQUISHY 2"
	Squish = { Id = "rbxassetid://87295773843957", Volume = 0.55, Pitch = { 1.0, 1.35 } }, -- "SLIME SQUISHY 1"
	Slurp = { Id = "rbxassetid://130119587466421", Volume = 0.45, Pitch = { 1.05, 1.3 } }, -- "Slurp - Sound Effect (HD)"
	Gulp = { Id = "rbxassetid://9114688489", Volume = 0.8, Pitch = { 0.9, 1.05 } }, -- Pro Sound Effects gulp
	Coin = { Id = "rbxassetid://135483737426662", Volume = 0.35, Pitch = { 0.95, 1.15 } }, -- "Coin Collect"
	Click = { Id = "rbxassetid://88442833509532", Volume = 0.5, Pitch = { 0.95, 1.05 } }, -- "ui-simple-button-click"
	Whoosh = { Id = "rbxassetid://123796710194563", Volume = 0.5, Pitch = { 0.9, 1.1 } }, -- teleports
	Spit = { Id = "rbxassetid://128710847750782", Volume = 0.45, Pitch = { 1.4, 1.7 } }, -- squishy, pitched up
	Siren = { Id = "rbxassetid://140730279753959", Volume = 0.35, Pitch = { 1.05, 1.15 } }, -- "Finnish Police Siren (HiLo)", short + cartoony when pitched up
	Vacuum = { Id = "rbxassetid://9120361051", Volume = 0.5, Pitch = { 1, 1 } }, -- Pro Sound Effects vacuum (looped while chasing)
	Huh = { Id = "rbxassetid://128480718630024", Volume = 0.8, Pitch = { 1, 1.1 } }, -- "Female Huh" (Mom gives up)
	Boing = { Id = "rbxassetid://2772396665", Volume = 0.6, Pitch = { 0.95, 1.1 } }, -- "Cartoon Jump Sound - BOING" (caught!)
	Pop = { Id = "rbxassetid://109359226723492", Volume = 0.3, Pitch = { 1.1, 1.4 } }, -- "cartoon bubble pop"
	Stomp = { Id = "rbxasset://sounds/action_jump_land.mp3", Volume = 0.6, Pitch = { 0.42, 0.52 } }, -- Guardian footsteps (pitched way down)
	Giggle = { Id = "rbxassetid://9125368273", Volume = 0.7, Pitch = { 1.35, 1.6 } }, -- Pro Sound Effects baby giggle, pitched up: runaway Treasures
	Fanfare = { Id = "rbxassetid://9038314266", Volume = 0.6, Pitch = { 1, 1 } }, -- APM "Funfair Fun (sting)": ESCAPED! / SAFE!

	Nope = { Id = "rbxassetid://2772396665", Volume = 0.4, Pitch = { 0.55, 0.65 } }, -- the BOING pitched down: "can't do that"
	Chime = { Id = "rbxassetid://109359226723492", Volume = 0.5, Pitch = { 0.7, 0.8 } }, -- the bubble pop, deeper: a gift is ready

	-- Loops (FeelController)
	Music = { Id = "rbxassetid://1841885938", Volume = 0.3, Pitch = { 1, 1 } }, -- APM "Whistle While You Quirk" (fallback)
	Heartbeat = { Id = "rbxassetid://139481207162657", Volume = 0.9, Pitch = { 1, 1 } }, -- "Heartbeat"

	-- Step 11: every place has its own song (free APM tracks), crossfading when you
	-- travel. "Lab" plays at the Plaza. Missing ones fall back to Music above.
	WorldMusic = {
		Volume = 0.3,
		Fade = 1.6, -- seconds of crossfade
		Lab = "rbxassetid://1839153331", -- "Fun Kidz"
		Bedroom = "rbxassetid://1835450413", -- "Little Toys"
		Kitchen = "rbxassetid://1842214009", -- "Plenty Funny"
		Backyard = "rbxassetid://1845617474", -- "For Happy Children"
		ToyStore = "rbxassetid://1835450912", -- "Crazy Games"
		Town = "rbxassetid://1837589421", -- "Cheekie Chappy"
		ThemePark = "rbxassetid://1838894453", -- "Happy Clown"
		City = "rbxassetid://1846743962", -- "It's Party Time (D)"
		DinoIsland = "rbxassetid://1839304028", -- "Maui Baby"
		CandyPlanet = "rbxassetid://1836039989", -- "Bouncy Way"
		Space = "rbxassetid://1836297941", -- "Whizz"
	},
}
