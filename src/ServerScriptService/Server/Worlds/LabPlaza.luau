--[[
	LabPlaza — builds the Slime Lab Plaza: a floating grass island with a
	fountain in the middle, a portal back to the Bedroom, and 8 lab plots in a
	ring. Each plot faces the fountain; its entrance (local -Z) has an arch with
	the owner's name.

	Workspace.LabPlaza
	  Map                     scenery
	  Portal1..Portal4        world portals around the fountain; stepping into any
	                          "PortalTrigger" opens the world picker
	  Plots/Plot1..8 (Folder) Attributes: Index, Center (Vector3)
	    Map                   plot platform, fence, arch, sign
	    Pads                  one pedestal model per owned pad ("Pad1".."PadN", attribute Top)
	    PadObjects            toys sitting on pads (server-placed)
	    BoxPile               the Toy Box heap + the toys on top (server-placed)
	    FoodBowl, Roller      training stations on two yards OUTSIDE, in front of the Lab
	                          (rebuilt by SetStations when the tier changes)
	    FoodUpgrade, RollerUpgrade   small ⬆ UPGRADE sign on the Lab's front edge, facing its
	                          station; click its price button (ClickDetector) to buy the next tier
	  Plot attributes BoxTop (Vector3, top of the heap) and BoxCount are kept by LabManager.
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local ModelKit = require(Shared.ModelKit)
local Palette = require(Shared.Palette)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local Format = require(Shared.Format)

local C, P, N = Palette.Candy, Palette.Pastel, Palette.Neutral
local NEON, GRASS, FABRIC = Enum.Material.Neon, Enum.Material.Grass, Enum.Material.Fabric

local LabPlaza = {}

LabPlaza.ORIGIN = Vector3.new(0, 0, 6000) -- 6,000+ studs from every world, so no world streams in or shows from the Labs
LabPlaza.RADIUS = 300 -- island radius; inside this you're "AtLab"
LabPlaza.PLOT_DISTANCE = 175
LabPlaza.PLOT_HALF = 32 -- plots are 64 x 64
LabPlaza.FLOOR = 1.8 -- plot floor height above the island
LabPlaza.PAD_TOP = LabPlaza.FLOOR + 1.5 -- top of a pad pedestal
LabPlaza.BOX_POS = Vector3.new(24.3, 0, -6) -- Toy Box centre in plot space (right of the pads)
LabPlaza.BOX_SIZE = Vector3.new(12.4, 7, 12.4) -- outside size of the cardboard box
LabPlaza.BOX_WALL = 0.6
-- Training stations stand OUTSIDE the Lab, in front of it: one each side of the
-- path to the entrance, each on its own little "yard" platform (plot space).
LabPlaza.YARD_TOP = 0.5 -- yard platform height above the grass
LabPlaza.YARD = { Food = Vector3.new(-20, 0, -43), Roller = Vector3.new(20, 0, -43) } -- yard centres
LabPlaza.YARD_SIZE = Vector2.new(15, 14)
LabPlaza.FOOD_POS = Vector3.new(-20, 0, -43) -- 💪 Food Bowl centre
LabPlaza.FOOD_RADIUS = 5
LabPlaza.ROLLER_POS = Vector3.new(20, 0, -43) -- 💨 Roller centre
LabPlaza.ROLLER_HALF = Vector3.new(4.4, 0, 4.6) -- half width (X) / half length (Z)
LabPlaza.SIGN_POS = { Food = Vector3.new(-20, 0, -30.6), Roller = Vector3.new(20, 0, -30.6) } -- ⬆ signs: on the Lab's front edge, facing each station

local THEMES = {
	P.Mint, P.Sky, P.Pink, P.Lemon, P.Lilac, P.Peach,
	Color3.fromRGB(190, 240, 170), Color3.fromRGB(255, 205, 235),
}

local function v(x, y, z)
	return Vector3.new(x, y, z)
end

-- ─── Island + centre ─────────────────────────────────────────────────────────

local function buildIsland(kit)
	local grass = Color3.fromRGB(128, 218, 112)
	kit:CylY(14, 612, v(0, -9, 0), Color3.fromRGB(176, 124, 84)) -- dirt rim
	kit:CylY(10, 600, v(0, -5, 0), grass, { Material = GRASS })
	-- stone path ring + spokes to every plot
	local stone = Color3.fromRGB(244, 234, 214)
	kit:CylY(0.3, 280, v(0, 0.15, 0), stone)
	kit:CylY(0.34, 236, v(0, 0.17, 0), grass, { Material = GRASS })
	kit:CylY(0.38, 64, v(0, 0.19, 0), stone)
	for i = 0, EconomyConfig.Lab.MaxPlots - 1 do
		local a = i * math.pi * 2 / EconomyConfig.Lab.MaxPlots
		local mid = (LabPlaza.PLOT_DISTANCE - LabPlaza.PLOT_HALF + 118) / 2
		local len = LabPlaza.PLOT_DISTANCE - LabPlaza.PLOT_HALF - 118 + 4
		kit:Box(v(14, 0.3, len), CFrame.Angles(0, a, 0) * CFrame.new(0, 0.15, mid), stone)
	end
end

local function buildFountain(kit)
	local stone = Color3.fromRGB(236, 228, 255)
	kit:CylY(3, 34, v(0, 1.5, 0), stone)
	kit:CylY(0.6, 30, v(0, 2.8, 0), Color3.fromRGB(110, 210, 255), { Material = Enum.Material.Glass, Transparency = 0.3, Collide = false })
	kit:CylY(12, 4, v(0, 6, 0), stone)
	kit:CylY(1.4, 14, v(0, 12.5, 0), stone)
	kit:CylY(0.4, 12, v(0, 13.3, 0), Color3.fromRGB(110, 210, 255), { Material = Enum.Material.Glass, Transparency = 0.3, Collide = false })
	-- a giant friendly slime statue on top
	kit:Ellipsoid(v(8, 7, 8), v(0, 16.8, 0), C.Mint, { Transparency = 0.15, Reflectance = 0.15 })
	kit:Ellipsoid(v(1, 1.5, 0.6), v(-1.4, 17.8, -3.7), N.Ink, { Collide = false })
	kit:Ellipsoid(v(1, 1.5, 0.6), v(1.4, 17.8, -3.7), N.Ink, { Collide = false })
	kit:Ellipsoid(v(2.2, 1.1, 0.5), v(0, 20.2, -2.6), N.White, { Material = NEON, Transparency = 0.3, Collide = false })
end

local function buildTrees(kit)
	local n = EconomyConfig.Lab.MaxPlots
	for i = 0, n - 1 do
		local a = (i + 0.5) * math.pi * 2 / n
		local base = CFrame.Angles(0, a, 0) * CFrame.new(0, 0, 182)
		local s = 20 + (i % 3) * 4
		kit:CylY(s * 0.8, s * 0.18, base * CFrame.new(0, s * 0.4, 0), N.WoodDark)
		kit:Ball(s, base * CFrame.new(0, s * 0.95, 0), Color3.fromRGB(100, 204, 104))
		kit:Ball(s * 0.65, base * CFrame.new(s * 0.3, s * 1.2, 0), Color3.fromRGB(126, 222, 112), { Collide = false })
		-- flower ring
		for f = 0, 5 do
			local fa = f * math.pi / 3
			local pos = base * CFrame.new(math.cos(fa) * s * 0.7, 0.6, math.sin(fa) * s * 0.7)
			kit:Ball(1.6, pos, Palette.CandyList[(i + f) % #Palette.CandyList + 1], { Collide = false })
		end
	end
end

-- index 1..4: portals sit a quarter turn apart, between the paths to the plots
local function buildPortal(parent: Instance, origin: CFrame, index: number)
	local a = math.pi * 2 / EconomyConfig.Lab.MaxPlots * 0.5 + (index - 1) * math.pi / 2
	local pos = v(math.sin(a) * 105, 0, math.cos(a) * 105)
	local cf = origin * CFrame.lookAt(pos, Vector3.zero)
	local kit = ModelKit.new("Portal", 1, true, cf)
	kit:Box(v(26, 2, 8), v(0, 1, 0), N.White)
	kit:CylZ(2.4, 26, v(0, 14, 0), N.White) -- frame ring
	local disc = kit:CylZ(2.6, 21, v(0, 14, 0), Color3.fromRGB(150, 220, 255), { Material = NEON, Transparency = 0.25, Collide = false })
	kit:Ball(3, v(-13, 2.5, 0), C.Pink)
	kit:Ball(3, v(13, 2.5, 0), C.Pink)

	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparkle.Rate = 12
	sparkle.Lifetime = NumberRange.new(0.8, 1.4)
	sparkle.Speed = NumberRange.new(1, 3)
	sparkle.SpreadAngle = Vector2.new(180, 180)
	sparkle.Size = NumberSequence.new(1.2, 0)
	sparkle.LightEmission = 1
	sparkle.Parent = disc

	local sign = kit:Box(v(18, 4, 1), v(0, 28.5, 0), C.Purple)
	ModelKit.Label(sign, Enum.NormalId.Front, "🌍 WORLDS", N.White, Palette.Darken(C.Purple, 0.4), 16)
	ModelKit.Label(sign, Enum.NormalId.Back, "🌍 WORLDS", N.White, Palette.Darken(C.Purple, 0.4), 16)

	local trigger = kit:Box(v(18, 20, 4), v(0, 12, 0), N.White, { Transparency = 1, Collide = false, CastShadow = false })
	trigger.Name = "PortalTrigger"
	trigger.CanTouch = true
	trigger:SetAttribute("TargetWorld", "Bedroom")
	kit.Model.Parent = parent
	return kit.Model, trigger
end

-- ─── Toy Box ─────────────────────────────────────────────────────────────────

local CARDBOARD = Color3.fromRGB(206, 162, 108)
local CARDBOARD_IN = Color3.fromRGB(160, 118, 74)
local TAPE = Color3.fromRGB(236, 214, 160)

-- A big open cardboard box with its four flaps folded out
local function buildBox(kit)
	local F, S, W = LabPlaza.FLOOR, LabPlaza.BOX_SIZE, LabPlaza.BOX_WALL
	local c = CFrame.new(LabPlaza.BOX_POS.X, F, LabPlaza.BOX_POS.Z)
	local opts = { Material = Enum.Material.Cardboard }
	local hx, hz, h = S.X / 2, S.Z / 2, S.Y
	kit:Box(v(S.X, W, S.Z), c * CFrame.new(0, W / 2, 0), CARDBOARD_IN, opts)
	local front = kit:Box(v(W, h, S.Z), c * CFrame.new(-hx + W / 2, h / 2, 0), CARDBOARD, opts) -- faces the pads (-X)
	kit:Box(v(W, h, S.Z), c * CFrame.new(hx - W / 2, h / 2, 0), CARDBOARD, opts)
	kit:Box(v(S.X - 2 * W, h, W), c * CFrame.new(0, h / 2, -hz + W / 2), CARDBOARD, opts)
	kit:Box(v(S.X - 2 * W, h, W), c * CFrame.new(0, h / 2, hz - W / 2), CARDBOARD, opts)
	-- darker inside walls
	kit:Box(v(0.05, h - W, S.Z - 2 * W), c * CFrame.new(-hx + W + 0.03, W + (h - W) / 2, 0), CARDBOARD_IN, { Material = Enum.Material.Cardboard, Collide = false })
	kit:Box(v(0.05, h - W, S.Z - 2 * W), c * CFrame.new(hx - W - 0.03, W + (h - W) / 2, 0), CARDBOARD_IN, { Material = Enum.Material.Cardboard, Collide = false })
	-- flaps, leaning out ~35 degrees
	local lean, flap = math.rad(35), 3.6
	local s, k = math.sin(lean) * flap / 2, math.cos(lean) * flap / 2
	local flapOpts = { Material = Enum.Material.Cardboard, Collide = false }
	kit:Box(v(0.25, flap, S.Z), c * CFrame.new(-hx - s, h + k, 0) * CFrame.Angles(0, 0, lean), CARDBOARD, flapOpts)
	kit:Box(v(0.25, flap, S.Z), c * CFrame.new(hx + s, h + k, 0) * CFrame.Angles(0, 0, -lean), CARDBOARD, flapOpts)
	kit:Box(v(S.X, flap, 0.25), c * CFrame.new(0, h + k, -hz - s) * CFrame.Angles(-lean, 0, 0), CARDBOARD, flapOpts)
	kit:Box(v(S.X, flap, 0.25), c * CFrame.new(0, h + k, hz + s) * CFrame.Angles(lean, 0, 0), CARDBOARD, flapOpts)
	-- packing tape down the sides + the label on the front
	kit:Box(v(1.4, h, 0.06), c * CFrame.new(0, h / 2, -hz - 0.03), TAPE, { Collide = false })
	kit:Box(v(1.4, h, 0.06), c * CFrame.new(0, h / 2, hz + 0.03), TAPE, { Collide = false })
	ModelKit.Label(front, Enum.NormalId.Left, "📦 TOY BOX", Color3.fromRGB(110, 70, 36), nil, 14)
end

-- ─── Plots ───────────────────────────────────────────────────────────────────

-- Pad positions in plot space, nearest the entrance first (so new pads fill the front)
local function padSlots(): { Vector3 }
	local slots = {}
	for _, x in { -20.5, -9.5, 1.5, 12.5 } do -- shifted left to make room for the Toy Box
		for _, z in { -12, -3.5, 5, 13.5, 22, 30 } do
			table.insert(slots, v(x, 0, z - 2))
		end
	end
	table.sort(slots, function(a, b)
		local da = math.abs(a.X + 4) * 0.6 + (a.Z + 14)
		local db = math.abs(b.X + 4) * 0.6 + (b.Z + 14)
		return da < db
	end)
	return slots
end

local SLOTS = padSlots()

local function buildPlot(index: number, plotsFolder: Instance, origin: CFrame)
	local n = EconomyConfig.Lab.MaxPlots
	local a = (index - 1) * math.pi * 2 / n
	local center = v(math.sin(a) * LabPlaza.PLOT_DISTANCE, 0, math.cos(a) * LabPlaza.PLOT_DISTANCE)
	local plotCF = origin * CFrame.lookAt(center, Vector3.zero) -- local -Z points at the fountain
	local theme = THEMES[(index - 1) % #THEMES + 1]
	local dark = Palette.Darken(theme, 0.25)
	local H = LabPlaza.PLOT_HALF
	local F = LabPlaza.FLOOR

	local folder = Instance.new("Folder")
	folder.Name = "Plot" .. index
	folder:SetAttribute("Index", index)
	folder:SetAttribute("Center", plotCF.Position)

	local kit = ModelKit.new("Map", 1, true, plotCF)
	kit:RoundedBox(v(H * 2, F, H * 2), v(0, F / 2, 0), dark, 6)
	kit:RoundedBox(v(H * 2 - 4, 0.2, H * 2 - 4), v(0, F + 0.1, 0), theme, 5, { Material = FABRIC })

	-- fence on three sides; the front (-Z) is open except the corners
	local fence = N.White
	for i = -4, 4 do
		local o = i * 7.5
		kit:CylY(3.2, 1, v(o, F + 1.6, H - 1), fence)
		kit:CylY(3.2, 1, v(-H + 1, F + 1.6, o), fence)
		kit:CylY(3.2, 1, v(H - 1, F + 1.6, o), fence)
		kit:Ball(1.4, v(o, F + 3.3, H - 1), C.Yellow, { Collide = false })
		kit:Ball(1.4, v(-H + 1, F + 3.3, o), C.Yellow, { Collide = false })
		kit:Ball(1.4, v(H - 1, F + 3.3, o), C.Yellow, { Collide = false })
	end
	kit:Box(v(H * 2 - 2, 0.6, 0.6), v(0, F + 2.4, H - 1), fence)
	kit:Box(v(0.6, 0.6, H * 2 - 2), v(-H + 1, F + 2.4, 0), fence)
	kit:Box(v(0.6, 0.6, H * 2 - 2), v(H - 1, F + 2.4, 0), fence)

	-- entrance arch with the owner's name. No collision, so a slime of any size
	-- rolls straight through; it fades out while your slime overlaps it (client:
	-- TrainingController, parts named "Arch").
	local arch = { Collide = false }
	local archParts = {
		kit:CylY(12, 2.6, v(-11, F + 6, -H + 1), N.White, arch),
		kit:CylY(12, 2.6, v(11, F + 6, -H + 1), N.White, arch),
		kit:Ball(3.4, v(-11, F + 12.6, -H + 1), theme, arch),
		kit:Ball(3.4, v(11, F + 12.6, -H + 1), theme, arch),
	}
	local sign = kit:Box(v(24, 4.6, 1.2), v(0, F + 11.5, -H + 1), dark, arch)
	table.insert(archParts, sign)
	for _, part in archParts do
		part.Name = "Arch"
	end
	local gui = ModelKit.Label(sign, Enum.NormalId.Front, "Free Lab", N.White, N.Ink, 14)
	ModelKit.Label(sign, Enum.NormalId.Back, "🧪 Slime Lab", N.White, N.Ink, 14)
	-- a little lab decoration: bubbling beakers in the back corners
	for _, x in { -H + 5, H - 5 } do
		kit:CylY(5, 3.6, v(x, F + 2.5, H - 5), Color3.fromRGB(200, 255, 230), { Material = Enum.Material.Glass, Transparency = 0.35 })
		kit:Ball(3.2, v(x, F + 3.2, H - 5), C.Lime, { Material = NEON, Transparency = 0.35, Collide = false })
	end
	buildBox(kit)
	-- the two training yards out front (Food Bowl left, Roller right)
	for _, c in LabPlaza.YARD do
		kit:RoundedBox(v(LabPlaza.YARD_SIZE.X, LabPlaza.YARD_TOP, LabPlaza.YARD_SIZE.Y), v(c.X, LabPlaza.YARD_TOP / 2, c.Z), dark, 4)
		kit:RoundedBox(v(LabPlaza.YARD_SIZE.X - 2, 0.12, LabPlaza.YARD_SIZE.Y - 2), v(c.X, LabPlaza.YARD_TOP + 0.06, c.Z), theme, 3, { Material = FABRIC })
	end
	kit.Model.Parent = folder

	local pads = Instance.new("Folder")
	pads.Name = "Pads"
	pads.Parent = folder
	local objects = Instance.new("Folder")
	objects.Name = "PadObjects"
	objects.Parent = folder

	local pile = Instance.new("Folder")
	pile.Name = "BoxPile"
	pile.Parent = folder

	folder.Parent = plotsFolder

	local slots = {}
	for i, s in SLOTS do
		slots[i] = plotCF * CFrame.new(s.X, LabPlaza.PAD_TOP, s.Z)
	end

	return {
		Index = index,
		Folder = folder,
		CFrame = plotCF,
		Center = plotCF.Position,
		Theme = theme,
		SignLabel = gui:FindFirstChildOfClass("TextLabel"),
		Slots = slots, -- CFrames at each pedestal's top centre
		SpawnCFrame = plotCF * CFrame.new(0, F, -H + 15) * CFrame.Angles(0, math.pi, 0), -- inside the arch, facing the pads
		PadsFolder = pads,
		ObjectsFolder = objects,
		PileFolder = pile,
		BoxFloor = plotCF * CFrame.new(LabPlaza.BOX_POS.X, F + LabPlaza.BOX_WALL, LabPlaza.BOX_POS.Z), -- inside floor centre
	}
end

-- ─── Training stations ───────────────────────────────────────────────────────

local function sign(kit, at: Vector3, title: string, sub: string, color: Color3)
	local anchor = kit:Box(v(0.2, 0.2, 0.2), at, N.White, { Name = "SignAnchor", Transparency = 1, Collide = false, CastShadow = false })
	local bb = Instance.new("BillboardGui")
	bb.Name = "Sign"
	bb.Adornee = anchor
	bb.Size = UDim2.new(7, 0, 2.3, 0)
	bb.MaxDistance = 140
	bb.LightInfluence = 0
	bb.Parent = anchor
	local function line(text, y, h, textColor)
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Size = UDim2.fromScale(1, h)
		l.Position = UDim2.fromScale(0, y)
		l.Font = Enum.Font.FredokaOne
		l.TextScaled = true
		l.Text = text
		l.TextColor3 = textColor
		local s = Instance.new("UIStroke")
		s.Color = N.Ink
		s.Thickness = 3
		s.Parent = l
		l.Parent = bb
	end
	line(title, 0, 0.58, N.White)
	line(sub, 0.6, 0.4, color)
end

local function foodItem(kit, tier, at: CFrame)
	local mat = if tier.Neon then NEON else Enum.Material.SmoothPlastic
	local o = { Collide = false }
	local oa = { Collide = false, Material = mat }
	if tier.Shape == "Ball" then
		kit:Ball(1.9, at * CFrame.new(0, 0.95, 0), tier.Color, o)
		kit:CylY(0.6, 0.25, at * CFrame.new(0, 2, 0), Color3.fromRGB(110, 70, 40), o)
		kit:Ellipsoid(v(0.8, 0.25, 0.45), at * CFrame.new(0.4, 2.1, 0) * CFrame.Angles(0, 0, 0.4), tier.Accent, oa)
	elseif tier.Shape == "Ring" then
		kit:CylY(0.7, 2.3, at * CFrame.new(0, 0.35, 0), tier.Accent, o)
		kit:CylY(0.25, 2.1, at * CFrame.new(0, 0.8, 0), tier.Color, oa)
		kit:CylY(0.95, 0.8, at * CFrame.new(0, 0.5, 0), Color3.fromRGB(90, 60, 40), o)
	elseif tier.Shape == "Stack" then
		kit:CylY(0.55, 2.3, at * CFrame.new(0, 0.28, 0), tier.Accent, o)
		kit:CylY(0.7, 2.1, at * CFrame.new(0, 0.9, 0), tier.Color, oa)
		kit:CylY(0.5, 2.3, at * CFrame.new(0, 1.5, 0), tier.Accent, o)
		kit:Ball(0.6, at * CFrame.new(0, 1.9, 0), Color3.fromRGB(255, 70, 90), o)
	else -- Disc
		kit:CylY(0.5, 2.4, at * CFrame.new(0, 0.25, 0), tier.Color, oa)
		for i = 0, 3 do
			local a = i * math.pi / 2 + 0.4
			kit:Ball(0.45, at * CFrame.new(math.cos(a) * 0.6, 0.55, math.sin(a) * 0.6), tier.Accent, o)
		end
	end
end

local function buildFoodBowl(plot, tierIndex: number)
	local tier = EconomyConfig.Training.Food.Tiers[tierIndex]
	local F, R = LabPlaza.YARD_TOP, LabPlaza.FOOD_RADIUS
	local kit = ModelKit.new("FoodBowl", 1, true, plot.CFrame * CFrame.new(LabPlaza.FOOD_POS.X, F, LabPlaza.FOOD_POS.Z))
	-- a big pet bowl you can roll right into (only the floor of it is solid)
	local bowlColor = Palette.Darken(plot.Theme, 0.15)
	kit:CylY(0.3, R * 2, v(0, 0.15, 0), Color3.fromRGB(255, 255, 255))
	kit:CylY(1.3, R * 2 + 0.6, v(0, 0.65, 0), bowlColor, { Collide = false, Transparency = 0.15 })
	kit:CylY(1.32, R * 2 - 0.8, v(0, 0.66, 0), Palette.Lighten(bowlColor, 0.4), { Collide = false })
	kit:CylY(0.1, R * 2 - 1, v(0, 1.33, 0), tier.Color:Lerp(Color3.new(1, 1, 1), 0.55), { Collide = false })
	-- food heaped around the edge
	for i = 0, 6 do
		local a = i * math.pi * 2 / 7
		foodItem(kit, tier, CFrame.new(math.cos(a) * (R - 1.6), 1.2, math.sin(a) * (R - 1.6)) * CFrame.Angles(0, a, 0))
	end
	sign(kit, v(0, 4.6, 0), tier.Emoji .. " " .. tier.Name .. " Bowl", "+" .. tier.Rate .. " 💪 Strength/s", Color3.fromRGB(140, 255, 150))
	kit.Model:SetAttribute("Tier", tierIndex)
	kit.Model:SetAttribute("Station", "Food")
	kit.Model:SetAttribute("Origin", kit.Origin)
	return kit.Model
end

local function buildRoller(plot, tierIndex: number)
	local tier = EconomyConfig.Training.Roller.Tiers[tierIndex]
	local F, H = LabPlaza.YARD_TOP, LabPlaza.ROLLER_HALF
	local kit = ModelKit.new("Roller", 1, true, plot.CFrame * CFrame.new(LabPlaza.ROLLER_POS.X, F, LabPlaza.ROLLER_POS.Z))
	local mat = if tier.Neon then NEON else Enum.Material.SmoothPlastic
	-- frame + side rails
	kit:Box(v(H.X * 2 + 1.2, 0.3, H.Z * 2 + 0.6), v(0, 0.15, 0), tier.Accent)
	kit:Box(v(0.6, 1.1, H.Z * 2 + 0.6), v(-H.X - 0.3, 0.55, 0), tier.Color, { Material = mat })
	kit:Box(v(0.6, 1.1, H.Z * 2 + 0.6), v(H.X + 0.3, 0.55, 0), tier.Color, { Material = mat })
	-- the rollers you roll on (the client spins the ones named "Spin" while someone trains)
	local n = 8
	for i = 0, n - 1 do
		local z = -H.Z + 0.55 + i * (H.Z * 2 - 1.1) / (n - 1)
		local roller = kit:Cyl(H.X * 2 - 0.2, 1.1, v(0, 0.55, z), if i % 2 == 0 then tier.Color else tier.Color:Lerp(Color3.new(1, 1, 1), 0.35), { Name = "Spin", Material = mat })
		roller:SetAttribute("Axis", "X")
	end
	-- belt stripes riding on the rollers (the client scrolls them backwards)
	for i = 0, 7 do
		kit:Box(v(H.X * 2 - 0.6, 0.08, 0.35), v(0, 1.14, -H.Z + 0.6 + i * (H.Z * 2 - 1.2) / 8), tier.Accent, { Name = "Stripe", Collide = false, Material = mat })
	end
	-- handle bar + dashboard at the back
	for _, x in { -H.X - 0.3, H.X + 0.3 } do
		kit:CylY(4, 0.5, v(x, 2.6, H.Z), Color3.fromRGB(240, 240, 250))
	end
	kit:Cyl(H.X * 2 + 1.1, 0.5, v(0, 4.6, H.Z), Color3.fromRGB(240, 240, 250))
	local dash = kit:Box(v(4.2, 1.6, 0.4), CFrame.new(0, 4.6, H.Z + 0.1) * CFrame.Angles(math.rad(-20), 0, 0), tier.Accent, { Material = mat })
	ModelKit.Label(dash, Enum.NormalId.Front, tier.Emoji, Color3.new(1, 1, 1), nil, 20)
	-- big spinning gears on both sides (the client turns them)
	for _, x in { -H.X - 0.75, H.X + 0.75 } do
		kit:Cyl(0.3, 3.2, v(x, 1.7, -H.Z + 2), tier.Accent, { Name = "Gear", Material = mat })
		for k = 0, 5 do
			local a = k * math.pi / 3
			kit:Box(v(0.32, 0.7, 0.7), CFrame.new(x, 1.7 + math.cos(a) * 1.7, -H.Z + 2 + math.sin(a) * 1.7) * CFrame.Angles(a, 0, 0), tier.Color, { Name = "Gear", Collide = false, Material = mat })
		end
		kit:Ball(0.9, v(x + (if x > 0 then 0.2 else -0.2), 1.7, -H.Z + 2), Color3.fromRGB(240, 240, 250), { Name = "Gear", Collide = false })
	end
	kit.Model:SetAttribute("Origin", kit.Origin)
	kit.Model:SetAttribute("BeltLength", H.Z * 2 - 1.2)
	kit.Model:SetAttribute("BeltStart", -H.Z + 0.6)
	kit.Model:SetAttribute("GearCenter", Vector2.new(1.7, -H.Z + 2)) -- (Y, Z) in roller space
	sign(kit, v(0, 6.6, LabPlaza.ROLLER_HALF.Z), tier.Emoji .. " " .. tier.Name, "+" .. tier.Rate .. " 💨 Speed/s", Color3.fromRGB(150, 220, 255))
	kit.Model:SetAttribute("Tier", tierIndex)
	kit.Model:SetAttribute("Station", "Roller")
	return kit.Model
end

-- Show the plot's Food Bowl and Roller at these tiers (rebuilds only what changed)
function LabPlaza.SetStations(plot, foodTier: number, rollerTier: number)
	for name, info in { FoodBowl = { foodTier, buildFoodBowl }, Roller = { rollerTier, buildRoller } } do
		local old = plot.Folder:FindFirstChild(name)
		if not old or old:GetAttribute("Tier") ~= info[1] then
			if old then
				old:Destroy()
			end
			info[2](plot, info[1]).Parent = plot.Folder
		end
	end
end

-- ─── ⬆ Upgrade signs ─────────────────────────────────────────────────────────

local SIGN_FACES = { Enum.NormalId.Front, Enum.NormalId.Back }

local function signLabel(parent: Instance, name: string, y: number, h: number, color: Color3)
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(0.9, h)
	l.Position = UDim2.fromScale(0.05, y)
	l.Font = Enum.Font.FredokaOne
	l.TextScaled = true
	l.TextColor3 = color
	l.Text = ""
	l.Parent = parent
	return l
end

local function surface(part: BasePart, face: Enum.NormalId)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 50
	gui.LightInfluence = 0.3
	gui.Parent = part
	return gui
end

-- The ⬆ UPGRADE sign in front of a station: next tier + a big price button you click
local function buildUpgradeSpot(plot, kind: string)
	local s = LabPlaza.SIGN_POS[kind]
	local kit = ModelKit.new(kind .. "Upgrade", 1, true, plot.CFrame * CFrame.new(s.X, LabPlaza.FLOOR, s.Z))
	local trim = if kind == "Food" then Color3.fromRGB(240, 120, 60) else Color3.fromRGB(80, 160, 245)
	for _, x in { -2.3, 2.3 } do
		kit:CylY(5.6, 0.4, v(x, 2.8, 0), N.White)
	end
	local board = kit:Box(v(5.2, 3.8, 0.35), v(0, 3.7, 0), Color3.fromRGB(255, 255, 255), { Name = "Board" })
	kit:Box(v(5.6, 4.2, 0.25), v(0, 3.7, 0), trim)
	for _, face in SIGN_FACES do
		local gui = surface(board, face)
		signLabel(gui, "Title", 0.04, 0.2, trim)
		signLabel(gui, "Next", 0.25, 0.22, N.Ink)
		signLabel(gui, "Rate", 0.48, 0.15, Color3.fromRGB(70, 170, 80))
	end
	-- the price button sticks out of both sides of the board: click it to buy
	local button = kit:Box(v(3.8, 1.05, 0.65), v(0, 2.42, 0), Color3.fromRGB(170, 170, 185), { Name = "PriceButton" })
	for _, face in SIGN_FACES do
		local gui = surface(button, face)
		local price = signLabel(gui, "Price", 0.1, 0.8, N.White)
		local stroke = Instance.new("UIStroke")
		stroke.Color = N.Ink
		stroke.Thickness = 2.5
		stroke.Parent = price
	end
	local click = Instance.new("ClickDetector")
	click.MaxActivationDistance = 80
	click.Parent = button
	kit.Model.Parent = plot.Folder
	plot.UpgradeSpots = plot.UpgradeSpots or {}
	plot.UpgradeSpots[kind] = { Model = kit.Model, Button = button, Board = board, Click = click }
end

local STATE_COLORS = {
	buy = Color3.fromRGB(80, 210, 100),
	poor = Color3.fromRGB(170, 170, 185),
	max = Color3.fromRGB(255, 200, 50),
}

-- Show what the next tier is, what it costs, and whether the owner can afford it.
-- level = current Up_<kind> (0 = first tier), money = owner's money (nil = no owner)
function LabPlaza.SetUpgradeSign(plot, kind: string, level: number, money: number?)
	local spot = plot.UpgradeSpots and plot.UpgradeSpots[kind]
	if not spot then
		return
	end
	local tiers = EconomyConfig.Training[kind].Tiers
	local now, nxt = tiers[level + 1], tiers[level + 2]
	local cost = EconomyConfig.TrainingUpgradeCost(level)
	local state = if not nxt then "max" elseif money and money >= cost then "buy" else "poor"
	local unit = if kind == "Food" then " 💪/s" else " 💨/s"
	for _, gui in spot.Board:GetChildren() do
		if gui:IsA("SurfaceGui") then
			gui.Title.Text = if kind == "Food" then "⬆ BETTER FOOD" else "⬆ BETTER ROLLER"
			gui.Next.Text = if nxt then nxt.Emoji .. " " .. nxt.Name else now.Emoji .. " " .. now.Name
			gui.Rate.Text = if nxt then "+" .. now.Rate .. "  →  +" .. nxt.Rate .. unit else "+" .. now.Rate .. unit
		end
	end
	for _, gui in spot.Button:GetChildren() do
		if gui:IsA("SurfaceGui") then
			gui.Price.Text = if state == "max" then "MAX! ⭐" else "⬆ " .. Format.Money(cost)
		end
	end
	spot.Button.Color = STATE_COLORS[state]
	spot.Model:SetAttribute("State", state)
end

-- Which station (if any) a slime is touching, for this plot. radius = the
-- slime's radius, so even a giant slime counts as soon as its edge reaches one.
function LabPlaza.StationAt(plot, position: Vector3, radius: number?): string?
	local r0 = radius or 0
	local p = plot.CFrame:PointToObjectSpace(position)
	if p.Y > 16 + r0 then
		return nil
	end
	local f = LabPlaza.FOOD_POS
	local food = Vector2.new(p.X - f.X, p.Z - f.Z).Magnitude - LabPlaza.FOOD_RADIUS
	local r, h = LabPlaza.ROLLER_POS, LabPlaza.ROLLER_HALF
	local dx = math.max(0, math.abs(p.X - r.X) - h.X)
	local dz = math.max(0, math.abs(p.Z - r.Z) - h.Z)
	local roller = Vector2.new(dx, dz).Magnitude
	local reach = r0 -- seen from above, the slime overlaps the station
	local onFood = food < 0 or food < reach
	local onRoller = roller <= 0 or roller < reach
	if onFood and onRoller then
		return if food <= roller then "Food" else "Roller" -- huge slime touching both: the nearer one
	end
	return if onFood then "Food" elseif onRoller then "Roller" else nil
end

-- Where a slime of diameter d sits while locked onto a station (world CFrame)
function LabPlaza.StationSeat(plot, station: string, d: number): CFrame
	local c = if station == "Food" then LabPlaza.FOOD_POS else LabPlaza.ROLLER_POS
	return plot.CFrame * CFrame.new(c.X, LabPlaza.YARD_TOP + d / 2 + 0.3, c.Z)
end

-- Where a slime of diameter d is put down when it stops training (just off the yard)
function LabPlaza.StationExit(plot, station: string, d: number): CFrame
	local c = if station == "Food" then LabPlaza.FOOD_POS else LabPlaza.ROLLER_POS
	local back = LabPlaza.YARD_SIZE.Y / 2 + d / 2 + 2
	return plot.CFrame * CFrame.new(c.X, LabPlaza.YARD_TOP + d / 2 + 0.5, c.Z - back)
end

function LabPlaza.SetOwnerName(plot, name: string?)
	plot.SignLabel.Text = if name then name .. "'s Lab" else "Free Lab"
end

-- Build (or remove) the pedestal for one pad slot
function LabPlaza.SetPedestal(plot, index: number, present: boolean)
	local name = "Pad" .. index
	local existing = plot.PadsFolder:FindFirstChild(name)
	if not present then
		if existing then
			existing:Destroy()
		end
		return
	end
	if existing then
		return
	end
	local top = plot.Slots[index]
	local kit = ModelKit.new(name, 1, true, top * CFrame.new(0, -1.5, 0))
	kit:CylY(1.2, 7.6, v(0, 0.6, 0), N.White)
	kit:CylY(0.3, 6.6, v(0, 1.35, 0), Palette.Darken(plot.Theme, 0.3))
	kit:CylY(0.32, 4.4, v(0, 1.36, 0), Palette.Lighten(plot.Theme, 0.35), { Material = NEON, Transparency = 0.25, Collide = false })
	kit.Model:SetAttribute("Top", top.Position)
	kit.Model:SetAttribute("PadIndex", index)
	kit.Model.Parent = plot.PadsFolder
end

function LabPlaza.Build(parent: Instance)
	local origin = CFrame.new(LabPlaza.ORIGIN)
	local folder = Instance.new("Folder")
	folder.Name = "LabPlaza"

	local kit = ModelKit.new("Map", 1, true, origin)
	buildIsland(kit)
	buildFountain(kit)
	buildTrees(kit)
	kit.Model.Parent = folder

	local triggers = {}
	for i = 1, 4 do
		local model, trigger = buildPortal(folder, origin, i)
		model.Name = "Portal" .. i
		table.insert(triggers, trigger)
	end

	local plotsFolder = Instance.new("Folder")
	plotsFolder.Name = "Plots"
	plotsFolder.Parent = folder
	folder.Parent = parent

	local plots = {}
	for i = 1, EconomyConfig.Lab.MaxPlots do
		plots[i] = buildPlot(i, plotsFolder, origin)
		LabPlaza.SetStations(plots[i], 1, 1)
		buildUpgradeSpot(plots[i], "Food")
		buildUpgradeSpot(plots[i], "Roller")
		LabPlaza.SetUpgradeSign(plots[i], "Food", 0, nil)
		LabPlaza.SetUpgradeSign(plots[i], "Roller", 0, nil)
		task.wait() -- spread the build over a few frames
	end

	return {
		Folder = folder,
		Center = LabPlaza.ORIGIN,
		Plots = plots,
		PortalTriggers = triggers,
	}
end

return LabPlaza
