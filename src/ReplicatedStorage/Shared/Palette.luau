-- Palette — one shared set of colors so every model and UI feels like one game.

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local Palette = {}

Palette.Candy = {
	Red = rgb(255, 82, 102),
	Orange = rgb(255, 154, 61),
	Yellow = rgb(255, 214, 64),
	Lime = rgb(140, 226, 72),
	Mint = rgb(72, 222, 168),
	Sky = rgb(72, 182, 255),
	Blue = rgb(84, 120, 255),
	Purple = rgb(170, 104, 255),
	Pink = rgb(255, 120, 196),
}
Palette.CandyList = {
	Palette.Candy.Red, Palette.Candy.Orange, Palette.Candy.Yellow, Palette.Candy.Lime,
	Palette.Candy.Mint, Palette.Candy.Sky, Palette.Candy.Blue, Palette.Candy.Purple, Palette.Candy.Pink,
}

Palette.Pastel = {
	Pink = rgb(255, 190, 215),
	Peach = rgb(255, 210, 180),
	Lemon = rgb(255, 238, 150),
	Mint = rgb(185, 240, 215),
	Sky = rgb(170, 220, 255),
	Lilac = rgb(205, 188, 255),
}

Palette.Neutral = {
	White = rgb(255, 255, 255),
	Cream = rgb(255, 246, 228),
	Ink = rgb(40, 30, 60), -- "black" for eyes, outlines, tyres (pure black looks harsh)
	Wood = rgb(232, 178, 120),
	WoodDark = rgb(160, 104, 66),
}

function Palette.Darken(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(0, 0, 0), amount)
end

function Palette.Lighten(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(1, 1, 1), amount)
end

function Palette.Pick(list: { Color3 }, rng: Random?): Color3
	local r = rng or Random.new()
	return list[r:NextInteger(1, #list)]
end

return Palette
