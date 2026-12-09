--[[
	MonetizationConfig — Step 10: everything you can buy, wear or get for free.

	IDs: create each Game Pass and Developer Product on the Creator Dashboard
	(Creations > your experience > Monetization), then paste its ID here.
	While an ID is 0:
	  • in Studio, buying it is SIMULATED (granted straight away) so you can test
	  • in a live game it shows "Coming soon" and can't be bought
	Prices here are only what the store shows; the real price is the one you set
	on the dashboard, so keep them the same.

	Fair-play rules (kids 6–12):
	  • nothing random is ever sold (no loot boxes), so no odds to show
	  • every boost is also reachable for free (training, rebirths, the book,
	    daily rewards, Money Rain), paid ones just get you there sooner
	  • cosmetics only change how you look
]]

local MonetizationConfig = {}

-- ─── Game Passes (bought once, kept forever) ────────────────────────────────
MonetizationConfig.PassOrder = { "DoubleMoney", "FasterAbsorb", "ExtraPads", "AutoCashIn", "VIP" }
MonetizationConfig.Passes = {
	DoubleMoney = {
		Id = 2052714224, Price = 299, Name = "2x Money", Emoji = "💰",
		Description = "Every pad and the Toy Box pay double, forever!",
		Color = Color3.fromRGB(255, 200, 50),
	},
	FasterAbsorb = {
		Id = 2052564293, Price = 149, Name = "Fast Gulp", Emoji = "⚡",
		Description = "Gulp toys 50% faster and lift heavy ones quicker",
		Color = Color3.fromRGB(255, 140, 60),
		Stickiness = 1.5,
	},
	ExtraPads = {
		Id = 2053566235, Price = 199, Name = "+3 Pads", Emoji = "🧪",
		Description = "3 extra display pads, forever",
		Color = Color3.fromRGB(190, 140, 255),
		Pads = 3,
	},
	AutoCashIn = {
		Id = 2053740328, Price = 99, Name = "Auto Cash-In", Emoji = "🤖",
		Description = "Your best toys hop onto your pads by themselves",
		Color = Color3.fromRGB(110, 200, 255),
	},
	VIP = {
		Id = 2053374282, Price = 249, Name = "VIP", Emoji = "⭐",
		Description = "⭐ VIP chat tag + name tag, a golden Lab and the Gold slime skin",
		Color = Color3.fromRGB(255, 215, 80),
	},
}

-- ─── Developer Products (can be bought again) ───────────────────────────────
-- Money packs pay "minutes of your income", but never less than a share of what
-- your next world costs (so they're worth it even with empty pads).
MonetizationConfig.ProductOrder = { "MoneySmall", "MoneyMedium", "MoneyLarge", "SizeBoost", "MoneyRain" }
MonetizationConfig.Products = {
	MoneySmall = {
		Id = 0, Price = 25, Name = "Pile of Cash", Emoji = "💵",
		Minutes = 15, NextWorldShare = 0.03,
		Color = Color3.fromRGB(120, 220, 120),
	},
	MoneyMedium = {
		Id = 3722340899, Price = 75, Name = "Bag of Cash", Emoji = "💰",
		Minutes = 60, NextWorldShare = 0.1,
		Color = Color3.fromRGB(80, 200, 100),
	},
	MoneyLarge = {
		Id = 3722341018, Price = 199, Name = "Vault of Cash", Emoji = "🏦",
		Minutes = 240, NextWorldShare = 0.3,
		Color = Color3.fromRGB(40, 170, 90),
	},
	SizeBoost = {
		Id = 3722341152, Price = 39, Name = "Mega Size", Emoji = "🍄",
		Description = "Start every world 2x bigger for 15 minutes",
		Mult = 2, Seconds = 15 * 60,
		Color = Color3.fromRGB(255, 120, 120),
	},
	MoneyRain = {
		Id = 3722341249, Price = 49, Name = "Money Rain", Emoji = "🌧️",
		Description = "Make it rain coins for EVERYONE in the server!",
		Color = Color3.fromRGB(255, 210, 60),
	},
}

-- ─── Cosmetics (only change how you look) ───────────────────────────────────
-- Colors: free. Some unlock by playing (Rebirths / book pages).
MonetizationConfig.Colors = {
	{ Name = "Lime", Color = Color3.fromRGB(102, 224, 120) },
	{ Name = "Bubblegum", Color = Color3.fromRGB(255, 130, 190) },
	{ Name = "Sky", Color = Color3.fromRGB(110, 190, 255) },
	{ Name = "Grape", Color = Color3.fromRGB(170, 120, 255) },
	{ Name = "Lemon", Color = Color3.fromRGB(255, 225, 80) },
	{ Name = "Tangerine", Color = Color3.fromRGB(255, 160, 70) },
	{ Name = "Cherry", Color = Color3.fromRGB(255, 90, 100) },
	{ Name = "Mint", Color = Color3.fromRGB(130, 240, 210) },
	{ Name = "Snow", Color = Color3.fromRGB(245, 245, 255), Rebirths = 1 },
	{ Name = "Midnight", Color = Color3.fromRGB(70, 70, 140), Rebirths = 2 },
	{ Name = "Coral", Color = Color3.fromRGB(255, 120, 140), Pages = 3 },
	{ Name = "Ocean", Color = Color3.fromRGB(40, 140, 200), Pages = 6 },
}

-- Skins: a whole new look for the jelly. Robux ones are one-time Developer
-- Products (you own them forever after buying once).
MonetizationConfig.SkinOrder = { "Classic", "Gold", "Glitter", "Lava", "Galaxy", "Rainbow" }
MonetizationConfig.Skins = {
	Classic = { Name = "Classic", Emoji = "🟢", Free = true },
	Gold = { Name = "Gold", Emoji = "👑", Pass = "VIP" }, -- comes with VIP
	Glitter = { Name = "Glitter", Emoji = "✨", ProductId = 3722341368, Price = 99 },
	Lava = { Name = "Lava", Emoji = "🌋", ProductId = 3722341491, Price = 149 },
	Galaxy = { Name = "Galaxy", Emoji = "🌌", ProductId = 3722341583, Price = 199 },
	Rainbow = { Name = "Rainbow", Emoji = "🌈", ProductId = 3722341657, Price = 199 },
}

-- Trails: a ribbon behind your slime when you roll
MonetizationConfig.TrailOrder = { "None", "Sparkle", "Hearts", "Fire", "RainbowTrail" }
MonetizationConfig.Trails = {
	None = { Name = "No trail", Emoji = "🚫", Free = true },
	Sparkle = { Name = "Sparkle", Emoji = "✨", Daily = true, Color = Color3.fromRGB(255, 245, 170) }, -- day 7 daily reward
	Hearts = { Name = "Hearts", Emoji = "💖", Pages = 3, Color = Color3.fromRGB(255, 130, 180) }, -- 3 book pages
	Fire = { Name = "Fire", Emoji = "🔥", ProductId = 3722341741, Price = 79, Color = Color3.fromRGB(255, 140, 40) },
	RainbowTrail = { Name = "Rainbow", Emoji = "🌈", ProductId = 3722341818, Price = 99, Color = Color3.fromRGB(255, 120, 220) },
}

-- ─── Free rewards ───────────────────────────────────────────────────────────
-- Daily reward: come back on the next day (UTC) to keep your streak. Missing a day
-- starts again at day 1. After day 7 it loops (day 7 gives the Sparkle trail once).
-- Money = minutes of your income, but at least NextWorldShare of your next world.
MonetizationConfig.Daily = {
	{ Emoji = "💵", Minutes = 5, NextWorldShare = 0.01 },
	{ Emoji = "💵", Minutes = 10, NextWorldShare = 0.02 },
	{ Emoji = "🍄", SizeBoost = 10 * 60 }, -- day 3: Mega Size for 10 minutes
	{ Emoji = "💰", Minutes = 20, NextWorldShare = 0.04 },
	{ Emoji = "💰", Minutes = 30, NextWorldShare = 0.06 },
	{ Emoji = "🍄", SizeBoost = 20 * 60 },
	{ Emoji = "🏆", Minutes = 60, NextWorldShare = 0.1, Trail = "Sparkle" },
}

-- Timed gifts: free presents for playing this long in one visit
MonetizationConfig.Gifts = {
	{ Minutes = 3, Emoji = "🎁", Reward = { Minutes = 2, NextWorldShare = 0.005 } },
	{ Minutes = 8, Emoji = "🎁", Reward = { Minutes = 4, NextWorldShare = 0.01 } },
	{ Minutes = 15, Emoji = "🍄", Reward = { SizeBoost = 5 * 60 } },
	{ Minutes = 25, Emoji = "🎁", Reward = { Minutes = 8, NextWorldShare = 0.02 } },
	{ Minutes = 40, Emoji = "💰", Reward = { Minutes = 12, NextWorldShare = 0.03 } },
	{ Minutes = 60, Emoji = "🏆", Reward = { Minutes = 20, NextWorldShare = 0.05 } },
}

-- Money for a pack / reward: "minutes of your income, but at least this share of
-- your next world" (the last world's price once you own them all). Shared so the
-- store can show the exact amount before you buy.
function MonetizationConfig.RewardMoney(income: number, unlockedWorlds: string?, minutes: number, share: number): number
	local EconomyConfig = require(script.Parent.EconomyConfig)
	local unlocked = string.split(unlockedWorlds or "Bedroom", ",")
	local nextCost = EconomyConfig.Worlds[#EconomyConfig.Worlds].UnlockCost
	for _, w in EconomyConfig.Worlds do
		if w.UnlockCost > 0 and not table.find(unlocked, w.Id) then
			nextCost = w.UnlockCost
			break
		end
	end
	local amount = math.max((income or 0) * 60 * minutes, share * nextCost, 50)
	if amount >= 1000 then
		local p = 10 ^ (math.floor(math.log10(amount)) - 1)
		amount = math.floor(amount / p + 0.5) * p -- tidy: $48K, not $47,913
	end
	return math.floor(amount)
end

-- Is a cosmetic yours? (owned = "Glitter,Fire,..." from the player attribute OwnedCosmetics)
function MonetizationConfig.HasCosmetic(kind: string, id: string, owned: string?, passes: { [string]: boolean }, rebirths: number, pages: number): boolean
	local def = (if kind == "Skin" then MonetizationConfig.Skins else MonetizationConfig.Trails)[id]
	if not def then
		return false
	end
	if def.Free then
		return true
	end
	if def.Pass then
		return passes[def.Pass] == true
	end
	if def.Pages and pages >= def.Pages then
		return true
	end
	if def.Rebirths and rebirths >= def.Rebirths then
		return true
	end
	return table.find(string.split(owned or "", ","), id) ~= nil
end

return MonetizationConfig
