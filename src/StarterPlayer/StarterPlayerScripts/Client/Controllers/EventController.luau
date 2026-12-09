--[[
	EventController (client) — Step 9 effects and banners.

	  • MERGE on pads (remote Merged): the two twin toys fly into the third in
	    glowing orbs, POOF, the bigger toy pops up, "GIANT!" text. Your own merge
	    also gets a big popup.
	  • 💰 Money Rain: a gold banner with a countdown at the top while it lasts
	    (workspace attribute MoneyRainUntil); coins you grab ding and pop "+$".
	  • ⭐ Mega Object / 📖 page complete / 🔁 rebirth: big popups (remote EventFx).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EconomyConfig = require(Shared.Config.EconomyConfig)
local Format = require(Shared.Format)
local Remotes = require(Shared.Remotes)
local UIKit = require(script.Parent.Parent:WaitForChild("UIKit"))

local LocalPlayer = Players.LocalPlayer
local make, text, corner, stroke, tween = UIKit.make, UIKit.text, UIKit.corner, UIKit.stroke, UIKit.tween
local INK, WHITE = UIKit.INK, UIKit.WHITE

local EventController = {}

local Effects
local Popups
local CameraController

local function padTop(plotIndex: number, padIndex: number): Vector3?
	local plaza = workspace:FindFirstChild("LabPlaza")
	local plots = plaza and plaza:FindFirstChild("Plots")
	local plot = plots and plots:FindFirstChild("Plot" .. plotIndex)
	local pad = plot and plot:FindFirstChild("Pads") and plot.Pads:FindFirstChild("Pad" .. padIndex)
	return pad and pad:GetAttribute("Top")
end

-- ─── Merge ───────────────────────────────────────────────────────────────────

local function orb(from: Vector3, to: Vector3, color: Color3, delay: number)
	local ball = Instance.new("Part")
	ball.Shape = Enum.PartType.Ball
	ball.Size = Vector3.one * 2.4
	ball.Material = Enum.Material.Neon
	ball.Color = color
	ball.Anchored = true
	ball.CanCollide = false
	ball.CanQuery = false
	ball.CanTouch = false
	ball.CastShadow = false
	ball.Position = from
	ball.Parent = workspace
	task.delay(delay, function()
		-- an arc: up, then down into the target pad
		local mid = (from + to) / 2 + Vector3.new(0, 7, 0)
		local t0 = os.clock()
		local conn
		conn = RunService.RenderStepped:Connect(function()
			local t = math.min((os.clock() - t0) / 0.45, 1)
			local a = from:Lerp(mid, t)
			local b = mid:Lerp(to, t)
			ball.Position = a:Lerp(b, t)
			ball.Size = Vector3.one * (2.4 - t * 1.2)
			if t >= 1 then
				conn:Disconnect()
				ball:Destroy()
			end
		end)
	end)
end

local function onMerged(player: Player, plotIndex: number, fromPads: { number }, toPad: number, objectId: string, tier: number)
	local t = EconomyConfig.MergeTier(tier)
	local to = padTop(plotIndex, toPad)
	if not t or not to then
		return
	end
	local isMe = player == LocalPlayer
	for i, idx in fromPads do
		local from = padTop(plotIndex, idx)
		if from and idx ~= toPad then
			orb(from + Vector3.new(0, 2, 0), to + Vector3.new(0, 2, 0), t.Color, (i - 1) * 0.08)
		end
	end
	task.delay(0.55, function()
		Effects.PlaySound("Pop", to, 1)
		Effects.PlaySound("Gulp", to, if isMe then 1 else 0.5)
		Effects.Sparkle(to + Vector3.new(0, 3, 0), 6, 30, t.Color)
		Effects.Splat(to + Vector3.new(0, 1, 0), t.Color, 3, 16)
		Effects.PopText(to + Vector3.new(0, 8, 0), t.Emoji .. " " .. string.upper(t.Name) .. "!", t.Color, 1.6)
		if isMe then
			Effects.PlaySound("Fanfare", nil, 0.7)
			local def = EconomyConfig.Objects[objectId]
			Popups.Big({
				Title = t.Emoji .. " " .. string.upper(t.Name) .. " MERGE!",
				Subtitle = EconomyConfig.SizeName(def and def.DisplayName or objectId, tier) .. "  •  x" .. t.Mult .. " money!",
				Color = t.Color,
				ObjectId = objectId,
			})
		end
	end)
end

-- ─── Money Rain banner ───────────────────────────────────────────────────────

local banner: Frame
local bannerText: TextLabel
local bannerPop: UIScale

local function buildBanner()
	local gui = make("ScreenGui", { Name = "EventBanner", ResetOnSpawn = false, DisplayOrder = 3, Parent = LocalPlayer:WaitForChild("PlayerGui") })
	local holder = make("Frame", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 120),
		Size = UDim2.fromOffset(330, 50),
		Parent = gui,
	})
	UIKit.fit(holder, UIKit.HUD_HEIGHT)
	banner = make("Frame", {
		BackgroundColor3 = WHITE,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		Parent = holder,
	}, { corner(), stroke(INK, 3.5), UIKit.gradient(Color3.fromRGB(255, 235, 110), Color3.fromRGB(255, 175, 30)) })
	bannerPop = make("UIScale", { Parent = banner })
	bannerText = text({ Text = "", TextColor3 = WHITE, Outline = 2.5, Size = UDim2.new(1, -20, 1, -12), Position = UDim2.fromOffset(10, 6), Parent = banner })
end

local function refreshBanner()
	local untilT = workspace:GetAttribute("MoneyRainUntil")
	local left = if untilT then untilT - workspace:GetServerTimeNow() else 0
	if left > 0 then
		if not banner.Visible then
			banner.Visible = true
			bannerPop.Scale = 0.4
			tween(bannerPop, 0.4, { Scale = 1 }, Enum.EasingStyle.Back)
			Effects.PlaySound("Fanfare", nil, 0.6)
		end
		bannerText.Text = string.format("💰 MONEY RAIN!  %ds", math.ceil(left))
	elseif banner.Visible then
		tween(bannerPop, 0.2, { Scale = 0.5 }).Completed:Once(function()
			if not workspace:GetAttribute("MoneyRainUntil") then
				banner.Visible = false
			end
		end)
	end
end

-- ─── EventFx ─────────────────────────────────────────────────────────────────

local function onFx(kind: string, a: any, b: any)
	if kind == "Coin" and typeof(a) == "Vector3" then
		Effects.PlaySound("Coin", nil, 1)
		Effects.Coins(a, 4, 1)
		Effects.PopText(a + Vector3.new(0, 3, 0), "+" .. Format.Money(b or 0), Color3.fromRGB(255, 210, 60), 1.1)
	elseif kind == "PageDone" then
		local w = EconomyConfig.World(a)
		Effects.PlaySound("Fanfare", nil, 0.8)
		Popups.Big({
			Title = "📖 PAGE COMPLETE!",
			Subtitle = string.format("You found every %s toy!  +%d%% money forever",
				w and w.DisplayName or tostring(a), math.floor(EconomyConfig.Book.PageBonus * 100 + 0.5)),
			Color = Color3.fromRGB(120, 200, 255),
			Emoji = w and w.Emoji or "📖",
		})
	elseif kind == "Reborn" then
		Effects.PlaySound("Fanfare", nil, 1)
		if CameraController then
			CameraController.Shake(1.2, 0.5)
		end
		Popups.Big({
			Title = "🔁 REBORN!",
			Subtitle = string.format("Rebirth %d  •  x%.2f money forever!", a or 1, LocalPlayer:GetAttribute("MoneyMult") or 1),
			Color = Color3.fromRGB(190, 120, 255),
			Emoji = "🔁",
		})
	elseif kind == "Bought" or kind == "Gift" then
		Effects.PlaySound("Fanfare", nil, 0.8)
		Effects.PlaySound("Coin", nil, 1)
		Popups.Big({
			Title = if kind == "Bought" then (tostring(a) .. " THANK YOU!") else (tostring(a) .. " FREE GIFT!"),
			Subtitle = tostring(b or ""),
			Color = if kind == "Bought" then Color3.fromRGB(120, 200, 255) else Color3.fromRGB(120, 220, 140),
			Emoji = tostring(a),
		})
	elseif kind == "Mega" and LocalPlayer:GetAttribute("World") == a and not LocalPlayer:GetAttribute("AtLab") then
		Effects.PlaySound("Fanfare", nil, 0.5) -- it's in YOUR world: go get it!
	end
end

function EventController.Init(controllers)
	Effects = controllers.EffectsController
	Popups = controllers.PopupController
	CameraController = controllers.CameraController
end

function EventController.Start()
	buildBanner()
	Remotes.Get("Merged").OnClientEvent:Connect(onMerged)
	Remotes.Get("EventFx").OnClientEvent:Connect(onFx)
	workspace:GetAttributeChangedSignal("MoneyRainUntil"):Connect(refreshBanner)
	task.spawn(function()
		while true do
			task.wait(0.25)
			refreshBanner()
		end
	end)
	-- coins sparkle so they're easy to spot
	local coins = workspace:WaitForChild("EventCoins", 30)
	if coins then
		coins.ChildAdded:Connect(function(coin)
			if coin:IsA("BasePart") then
				local s = Instance.new("Sparkles")
				s.SparkleColor = Color3.fromRGB(255, 230, 120)
				s.Parent = coin
			end
		end)
	end
end

return EventController
