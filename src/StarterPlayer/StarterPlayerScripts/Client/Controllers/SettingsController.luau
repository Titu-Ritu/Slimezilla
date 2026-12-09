--[[
	SettingsController (client) — Step 11: the ⚙️ button (top-right corner) and its
	small panel with three big switches, saved with your data:
	  🎵 Music        the "Music" SoundGroup on/off
	  🔊 Sounds       the "SFX" SoundGroup on/off (everything that isn't music)
	  ⚡ Low Effects  fewer particles and no shadows: smoother on phones
	If the game runs slowly (under ~25 FPS for 10 s) and you never touched the
	switch, Low Effects turns itself on once and tells you (not in Studio).
	Player attributes Set_Music / Set_Sounds / Set_LowFx (nil = default).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local UIKit = require(script.Parent.Parent:WaitForChild("UIKit"))

local LocalPlayer = Players.LocalPlayer
local make, text, corner, stroke, tween = UIKit.make, UIKit.text, UIKit.corner, UIKit.stroke, UIKit.tween
local INK, WHITE = UIKit.INK, UIKit.WHITE

local SettingsController = {}

local Effects
local UI
local remote: RemoteFunction
local panel: Frame
local panelPop: UIScale
local isOpen = false
local switches = {}

local ROWS = {
	{ Key = "Music", Emoji = "🎵", Name = "Music", Default = true },
	{ Key = "Sounds", Emoji = "🔊", Name = "Sounds", Default = true },
	{ Key = "LowFx", Emoji = "⚡", Name = "Low Effects", Sub = "Smoother on phones", Default = false },
}

local function get(key: string): boolean
	local v = LocalPlayer:GetAttribute("Set_" .. key)
	if v == nil then
		for _, r in ROWS do
			if r.Key == key then
				return r.Default
			end
		end
	end
	return v == true
end

local function apply()
	Effects.Group("Music").Volume = if get("Music") then 1 else 0
	Effects.Group("SFX").Volume = if get("Sounds") then 1 else 0
	local low = get("LowFx")
	Effects.FxScale = if low then 0.35 else 1
	Lighting.GlobalShadows = not low -- LightingController keeps this when you change worlds
	for key, s in switches do
		local on = get(key)
		s.Label.Text = if on then "ON" else "OFF"
		s.Label.Position = if on then UDim2.fromOffset(8, 9) else UDim2.fromOffset(44, 9) -- beside the knob, never under it
		s.Button.UIGradient.Color = if on
			then ColorSequence.new(Color3.fromRGB(140, 240, 120), Color3.fromRGB(40, 190, 90))
			else ColorSequence.new(Color3.fromRGB(205, 205, 220), Color3.fromRGB(165, 165, 185))
		tween(s.Knob, 0.2, { Position = if on then UDim2.new(1, -40, 0.5, 0) else UDim2.new(0, 4, 0.5, 0) }, Enum.EasingStyle.Back)
	end
end

local function set(key: string, value: boolean)
	LocalPlayer:SetAttribute("Set_" .. key, value) -- feels instant; the server saves it
	apply()
	task.spawn(function()
		pcall(remote.InvokeServer, remote, "Setting", key, value)
	end)
end

function SettingsController.Toggle()
	isOpen = not isOpen
	if isOpen then
		UIKit.Opened("Settings", function()
			if isOpen then
				SettingsController.Toggle()
			end
		end)
		panel.Visible = true
		panelPop.Scale = 0.6
		tween(panelPop, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
		Effects.PlaySound("Whoosh", nil, 0.5)
	else
		UIKit.Closed("Settings")
		tween(panelPop, 0.15, { Scale = 0.7 }).Completed:Once(function()
			if not isOpen then
				panel.Visible = false
			end
		end)
	end
end

local function build()
	local gui = make("ScreenGui", { Name = "Settings", ResetOnSpawn = false, DisplayOrder = 4, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = LocalPlayer:WaitForChild("PlayerGui") })
	-- a small ⚙️ alone in the top-right corner
	local corner_ = make("Frame", {
		Name = "Corner",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 12),
		Size = UDim2.fromOffset(54, 54),
		Parent = gui,
	})
	UIKit.fit(corner_, UIKit.HUD_HEIGHT)
	local gear, gearFace = UIKit.chunky({
		Name = "GearButton",
		Size = UDim2.new(1, 0, 1, 6),
		Top = Color3.fromRGB(235, 238, 248),
		Bottom = Color3.fromRGB(150, 160, 185),
		Parent = corner_,
	})
	UIKit.icon("settings", { Size = UDim2.fromScale(0.8, 0.8), Position = UDim2.fromScale(0.1, 0.1), Parent = gearFace })
	UIKit.squishy(gear, SettingsController.Toggle, Effects)

	local holder = make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(420, 350), ZIndex = 10, Parent = gui })
	UIKit.fit(holder, 500, 480)
	local P = UIKit.panel(holder, {
		Title = "SETTINGS",
		Icon = "settings",
		Top = Color3.fromRGB(175, 185, 210),
		Bottom = Color3.fromRGB(95, 105, 140),
		OnClose = SettingsController.Toggle,
		Effects = Effects,
	})
	panel, panelPop = P.Panel, P.Pop
	for i, r in ROWS do
		local y = 86 + (i - 1) * 84
		local rowFrame = make("Frame", { BackgroundColor3 = WHITE, Position = UDim2.fromOffset(20, y), Size = UDim2.new(1, -40, 0, 72), Parent = panel }, { corner(20), stroke(INK, 3), UIKit.gradient(WHITE, Color3.fromRGB(232, 238, 252)) })
		text({ Text = r.Emoji, Size = UDim2.fromOffset(44, 44), Position = UDim2.fromOffset(14, 14), Parent = rowFrame })
		text({ Text = string.upper(r.Name), TextColor3 = WHITE, Outline = 2.5, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.fromOffset(180, if r.Sub then 28 else 34), Position = UDim2.fromOffset(68, if r.Sub then 9 else 19), Parent = rowFrame })
		if r.Sub then
			text({ Text = r.Sub, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(120, 110, 150), Size = UDim2.fromOffset(170, 18), Position = UDim2.fromOffset(66, 40), Parent = rowFrame })
		end
		local button = make("TextButton", {
			Name = r.Key .. "Switch", Text = "", AutoButtonColor = false, BackgroundColor3 = WHITE,
			AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(96, 44), Parent = rowFrame,
		}, { corner(), stroke(INK, 2.5), UIKit.gradient(Color3.fromRGB(140, 240, 120), Color3.fromRGB(40, 190, 90)) })
		local label = text({ Text = "ON", TextColor3 = WHITE, Outline = 2, Size = UDim2.fromOffset(44, 26), Position = UDim2.fromOffset(8, 9), Parent = button })
		local knob = make("Frame", { BackgroundColor3 = WHITE, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(1, -40, 0.5, 0), Size = UDim2.fromOffset(36, 36), Parent = button }, { corner(), stroke(INK, 2) })
		switches[r.Key] = { Button = button, Label = label, Knob = knob }
		UIKit.squishy(button, function()
			set(r.Key, not get(r.Key))
		end, Effects)
	end
end

-- slow device? turn Low Effects on once (only if the player never chose)
local function watchFps()
	if RunService:IsStudio() then
		return
	end
	local frames, slow = 0, 0
	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		frames += 1
		local dt = os.clock() - t0
		if dt >= 2 then
			local fps = frames / dt
			frames, t0 = 0, os.clock()
			slow = if fps < 25 then slow + 1 else 0
			if LocalPlayer:GetAttribute("Set_LowFx") ~= nil then
				conn:Disconnect() -- they chose themselves
			elseif slow >= 5 then
				conn:Disconnect()
				set("LowFx", true)
				UI.Toast("⚡ Low Effects is on for smoother play (⚙️ to change)", "info")
			end
		end
	end)
end

function SettingsController.Init(controllers)
	Effects = controllers.EffectsController
	UI = controllers.UIController
end

function SettingsController.Start()
	remote = Remotes.Get("StoreRequest")
	build()
	apply()
	for _, r in ROWS do
		LocalPlayer:GetAttributeChangedSignal("Set_" .. r.Key):Connect(apply)
	end
	task.delay(20, watchFps) -- give the world time to load first
end

return SettingsController
