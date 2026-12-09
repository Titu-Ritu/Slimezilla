--[[
	LightingPresets — one look per world. Keep Atmosphere.Density low in the big
	worlds, or the far side of the map fades into the sky. LightingController tweens between them.
	Any property listed here is tweened; leave a property out to keep the current value.
	Sky.Textures (optional): { SkyboxBk=..., SkyboxDn=..., SkyboxFt=..., SkyboxLf=..., SkyboxRt=..., SkyboxUp=... }
]]

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local Presets = {}

Presets.Bedroom = { -- warm, sunny afternoon pouring in through the window
	Lighting = {
		ClockTime = 14.6, GeographicLatitude = 35, Brightness = 3.2, ExposureCompensation = 0.15,
		Ambient = rgb(150, 135, 165), OutdoorAmbient = rgb(190, 175, 205),
		ColorShift_Top = rgb(255, 236, 214), ColorShift_Bottom = rgb(220, 200, 255),
		EnvironmentDiffuseScale = 1, EnvironmentSpecularScale = 1, ShadowSoftness = 0.35,
	},
	Atmosphere = { Density = 0.22, Offset = 0.15, Color = rgb(255, 228, 240), Decay = rgb(255, 186, 214), Glare = 0.25, Haze = 1.1 },
	Bloom = { Intensity = 0.55, Size = 30, Threshold = 1.4 },
	ColorCorrection = { Brightness = 0.03, Contrast = 0.1, Saturation = 0.28, TintColor = rgb(255, 250, 246) },
	SunRays = { Intensity = 0.05, Spread = 0.55 },
	Sky = { StarCount = 0, SunAngularSize = 14, MoonAngularSize = 11 },
}

Presets.Backyard = { -- bright midday, grassy greens
	Lighting = {
		ClockTime = 13, GeographicLatitude = 30, Brightness = 3.4, ExposureCompensation = 0.1,
		Ambient = rgb(140, 150, 150), OutdoorAmbient = rgb(175, 190, 195),
		ColorShift_Top = rgb(255, 245, 220), ColorShift_Bottom = rgb(200, 235, 210),
		EnvironmentDiffuseScale = 1, EnvironmentSpecularScale = 1, ShadowSoftness = 0.3,
	},
	Atmosphere = { Density = 0.1, Offset = 0.2, Color = rgb(215, 238, 255), Decay = rgb(170, 220, 255), Glare = 0.3, Haze = 0.8 },
	Bloom = { Intensity = 0.5, Size = 28, Threshold = 1.5 },
	ColorCorrection = { Brightness = 0.02, Contrast = 0.08, Saturation = 0.3, TintColor = rgb(250, 255, 248) },
	SunRays = { Intensity = 0.08, Spread = 0.6 },
	Sky = { StarCount = 0, SunAngularSize = 16, MoonAngularSize = 11 },
}

Presets.Town = { -- golden late afternoon
	Lighting = {
		ClockTime = 16.2, GeographicLatitude = 25, Brightness = 3, ExposureCompensation = 0.15,
		Ambient = rgb(155, 135, 130), OutdoorAmbient = rgb(195, 170, 160),
		ColorShift_Top = rgb(255, 222, 180), ColorShift_Bottom = rgb(210, 200, 255),
		EnvironmentDiffuseScale = 1, EnvironmentSpecularScale = 1, ShadowSoftness = 0.3,
	},
	Atmosphere = { Density = 0.12, Offset = 0.2, Color = rgb(255, 225, 200), Decay = rgb(255, 170, 140), Glare = 0.4, Haze = 0.8 },
	Bloom = { Intensity = 0.6, Size = 30, Threshold = 1.4 },
	ColorCorrection = { Brightness = 0.02, Contrast = 0.1, Saturation = 0.25, TintColor = rgb(255, 246, 236) },
	SunRays = { Intensity = 0.1, Spread = 0.7 },
	Sky = { StarCount = 0, SunAngularSize = 18, MoonAngularSize = 11 },
}

Presets.City = { -- crisp, cool blue skyline
	Lighting = {
		ClockTime = 11.5, GeographicLatitude = 40, Brightness = 3.3, ExposureCompensation = 0.05,
		Ambient = rgb(130, 140, 165), OutdoorAmbient = rgb(165, 180, 210),
		ColorShift_Top = rgb(240, 245, 255), ColorShift_Bottom = rgb(190, 210, 255),
		EnvironmentDiffuseScale = 1, EnvironmentSpecularScale = 1, ShadowSoftness = 0.25,
	},
	Atmosphere = { Density = 0.14, Offset = 0.25, Color = rgb(205, 222, 255), Decay = rgb(150, 180, 255), Glare = 0.2, Haze = 0.8 },
	Bloom = { Intensity = 0.5, Size = 26, Threshold = 1.5 },
	ColorCorrection = { Brightness = 0.02, Contrast = 0.12, Saturation = 0.2, TintColor = rgb(245, 250, 255) },
	SunRays = { Intensity = 0.06, Spread = 0.5 },
	Sky = { StarCount = 0, SunAngularSize = 14, MoonAngularSize = 11 },
}

Presets.DinoIsland = { -- humid tropical haze
	Lighting = {
		ClockTime = 15, GeographicLatitude = 10, Brightness = 3.4, ExposureCompensation = 0.1,
		Ambient = rgb(150, 145, 120), OutdoorAmbient = rgb(190, 185, 150),
		ColorShift_Top = rgb(255, 235, 190), ColorShift_Bottom = rgb(200, 255, 210),
		EnvironmentDiffuseScale = 1, EnvironmentSpecularScale = 1, ShadowSoftness = 0.35,
	},
	Atmosphere = { Density = 0.16, Offset = 0.3, Color = rgb(255, 235, 200), Decay = rgb(255, 160, 100), Glare = 0.5, Haze = 0.8 },
	Bloom = { Intensity = 0.65, Size = 32, Threshold = 1.35 },
	ColorCorrection = { Brightness = 0.02, Contrast = 0.1, Saturation = 0.3, TintColor = rgb(255, 248, 232) },
	SunRays = { Intensity = 0.12, Spread = 0.8 },
	Sky = { StarCount = 0, SunAngularSize = 20, MoonAngularSize = 11 },
}

Presets.CandyPlanet = { -- pink sugary dream
	Lighting = {
		ClockTime = 15.5, GeographicLatitude = 20, Brightness = 3.2, ExposureCompensation = 0.2,
		Ambient = rgb(175, 140, 175), OutdoorAmbient = rgb(215, 175, 215),
		ColorShift_Top = rgb(255, 215, 240), ColorShift_Bottom = rgb(200, 220, 255),
		EnvironmentDiffuseScale = 1, EnvironmentSpecularScale = 1, ShadowSoftness = 0.4,
	},
	Atmosphere = { Density = 0.12, Offset = 0.25, Color = rgb(255, 205, 235), Decay = rgb(255, 150, 210), Glare = 0.4, Haze = 0.8 },
	Bloom = { Intensity = 0.75, Size = 34, Threshold = 1.3 },
	ColorCorrection = { Brightness = 0.03, Contrast = 0.08, Saturation = 0.4, TintColor = rgb(255, 240, 250) },
	SunRays = { Intensity = 0.1, Spread = 0.8 },
	Sky = { StarCount = 500, SunAngularSize = 22, MoonAngularSize = 14 },
}

Presets.Space = { -- deep purple starfield
	Lighting = {
		ClockTime = 0, GeographicLatitude = 0, Brightness = 2, ExposureCompensation = 0.3,
		Ambient = rgb(120, 100, 170), OutdoorAmbient = rgb(140, 120, 200),
		ColorShift_Top = rgb(200, 190, 255), ColorShift_Bottom = rgb(255, 160, 220),
		EnvironmentDiffuseScale = 1, EnvironmentSpecularScale = 1, ShadowSoftness = 0.5,
	},
	Atmosphere = { Density = 0, Offset = 0, Color = rgb(60, 40, 110), Decay = rgb(40, 20, 80), Glare = 0, Haze = 0 },
	Bloom = { Intensity = 0.9, Size = 36, Threshold = 1.1 },
	ColorCorrection = { Brightness = 0.02, Contrast = 0.15, Saturation = 0.35, TintColor = rgb(240, 235, 255) },
	SunRays = { Intensity = 0, Spread = 0.5 },
	Sky = { StarCount = 5000, SunAngularSize = 10, MoonAngularSize = 30 },
}

Presets.Lab = { -- the Slime Lab Plaza: clear, sunny and cheerful
	Lighting = {
		ClockTime = 13.5, GeographicLatitude = 30, Brightness = 3.3, ExposureCompensation = 0.1,
		Ambient = rgb(145, 150, 170), OutdoorAmbient = rgb(180, 190, 210),
		ColorShift_Top = rgb(255, 242, 220), ColorShift_Bottom = rgb(210, 230, 255),
		EnvironmentDiffuseScale = 1, EnvironmentSpecularScale = 1, ShadowSoftness = 0.3,
	},
	Atmosphere = { Density = 0.28, Offset = 0.2, Color = rgb(220, 236, 255), Decay = rgb(180, 210, 255), Glare = 0.3, Haze = 1.3 },
	Bloom = { Intensity = 0.55, Size = 28, Threshold = 1.45 },
	ColorCorrection = { Brightness = 0.02, Contrast = 0.09, Saturation = 0.3, TintColor = rgb(250, 252, 255) },
	SunRays = { Intensity = 0.08, Spread = 0.6 },
	Sky = { StarCount = 0, SunAngularSize = 16, MoonAngularSize = 11 },
}

Presets.Kitchen = { -- bright morning, clean whites and warm wood
	Lighting = {
		ClockTime = 9.5, GeographicLatitude = 35, Brightness = 3.4, ExposureCompensation = 0.15,
		Ambient = rgb(160, 150, 145), OutdoorAmbient = rgb(200, 190, 185),
		ColorShift_Top = rgb(255, 244, 225), ColorShift_Bottom = rgb(215, 230, 255),
		EnvironmentDiffuseScale = 1, EnvironmentSpecularScale = 1, ShadowSoftness = 0.3,
	},
	Atmosphere = { Density = 0.1, Offset = 0.15, Color = rgb(255, 244, 230), Decay = rgb(255, 214, 180), Glare = 0.2, Haze = 1 },
	Bloom = { Intensity = 0.5, Size = 28, Threshold = 1.45 },
	ColorCorrection = { Brightness = 0.03, Contrast = 0.08, Saturation = 0.25, TintColor = rgb(255, 252, 246) },
	SunRays = { Intensity = 0.06, Spread = 0.5 },
	Sky = { StarCount = 0, SunAngularSize = 14, MoonAngularSize = 11 },
}

Presets.ToyStore = { -- shiny shop lights, extra colorful
	Lighting = {
		ClockTime = 12, GeographicLatitude = 30, Brightness = 3, ExposureCompensation = 0.2,
		Ambient = rgb(170, 160, 185), OutdoorAmbient = rgb(205, 195, 220),
		ColorShift_Top = rgb(255, 250, 240), ColorShift_Bottom = rgb(220, 210, 255),
		EnvironmentDiffuseScale = 1, EnvironmentSpecularScale = 1, ShadowSoftness = 0.4,
	},
	Atmosphere = { Density = 0.06, Offset = 0.1, Color = rgb(250, 240, 255), Decay = rgb(230, 200, 255), Glare = 0.1, Haze = 0.8 },
	Bloom = { Intensity = 0.6, Size = 30, Threshold = 1.35 },
	ColorCorrection = { Brightness = 0.03, Contrast = 0.1, Saturation = 0.38, TintColor = rgb(255, 250, 255) },
	SunRays = { Intensity = 0.04, Spread = 0.5 },
	Sky = { StarCount = 0, SunAngularSize = 14, MoonAngularSize = 11 },
}

Presets.ThemePark = { -- sunny fair day, candy colors
	Lighting = {
		ClockTime = 14, GeographicLatitude = 25, Brightness = 3.4, ExposureCompensation = 0.12,
		Ambient = rgb(150, 145, 160), OutdoorAmbient = rgb(190, 185, 205),
		ColorShift_Top = rgb(255, 238, 215), ColorShift_Bottom = rgb(215, 215, 255),
		EnvironmentDiffuseScale = 1, EnvironmentSpecularScale = 1, ShadowSoftness = 0.3,
	},
	Atmosphere = { Density = 0.1, Offset = 0.2, Color = rgb(235, 228, 255), Decay = rgb(255, 190, 230), Glare = 0.35, Haze = 0.8 },
	Bloom = { Intensity = 0.65, Size = 30, Threshold = 1.35 },
	ColorCorrection = { Brightness = 0.02, Contrast = 0.1, Saturation = 0.35, TintColor = rgb(255, 250, 250) },
	SunRays = { Intensity = 0.1, Spread = 0.7 },
	Sky = { StarCount = 0, SunAngularSize = 18, MoonAngularSize = 11 },
}

-- No sun glare anywhere: the rooms have no ceiling (big slimes and the zoomed-out
-- camera need the space), so the sun shone straight in and blinded the screen.
-- A small sun, no sun rays and no atmosphere glare keep the sky soft.
for _, p in Presets do
	if p.SunRays then
		p.SunRays.Intensity = 0
	end
	if p.Atmosphere then
		p.Atmosphere.Glare = 0
	end
	if p.Sky then
		p.Sky.SunAngularSize = math.min(p.Sky.SunAngularSize or 8, 8)
	end
end

Presets.Default = Presets.Bedroom

return Presets
