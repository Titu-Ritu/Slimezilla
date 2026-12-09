--[[
	FeelController (client) — the chase atmosphere.

	  • Music: every world has its own song (SoundConfig.WorldMusic; "Lab" at the
	    Plaza). Travelling crossfades to the new one, and each song picks up
	    where it left off. The song speeds up while you're chased and eases back
	    after you escape. Music plays in the "Music" SoundGroup (⚙️ settings).
	  • Danger (0–1): how close a hunting Guardian is while you're chased or
	    draining. It drives a heartbeat (louder + faster when she's close) and a
	    red vignette around the screen edges that pulses with the heartbeat.
	  • Big popups: "ESCAPED!" / "SAFE!" (server -> BigPopup remote: kind, guardianName).

	Numbers: GuardianConfig.Feel. Sounds: SoundConfig (Music, Heartbeat, Fanfare).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GuardianConfig = require(Shared.Config.GuardianConfig)
local SoundConfig = require(Shared.Config.SoundConfig)
local Remotes = require(Shared.Remotes)

local Cfg = GuardianConfig.Feel
local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

local FONT = Enum.Font.FredokaOne
local INK = Color3.fromRGB(40, 30, 60)
local HUNTING = { Alerted = true, Chasing = true, Searching = true }

local POPUPS = {
	Escaped = { Color = Color3.fromRGB(120, 235, 120), Sub = "%s lost you! 🎉" },
	Safe = { Color = Color3.fromRGB(120, 200, 255), Sub = "Phew! Home just in time 🏠" },
}

local FeelController = {}

local Effects
local CameraController
local music: Sound
local heartbeat: Sound
local vignette = {} -- the four edge frames
local popup: Frame
local popupTitle: TextLabel
local popupSub: TextLabel
local popupScale: UIScale
local danger = 0
local musicChased = false

local function make(className: string, props: { [string]: any }, children: { Instance }?): any
	local inst: any = Instance.new(className)
	for k, val in props do
		if k ~= "Parent" then
			inst[k] = val
		end
	end
	for _, child in children or {} do
		child.Parent = inst
	end
	if props.Parent then
		inst.Parent = props.Parent
	end
	return inst
end

local function loopSound(name: string): Sound
	local cfg = SoundConfig[name]
	return make("Sound", {
		Name = "Feel_" .. name,
		SoundId = cfg and cfg.Id or "",
		Volume = 0,
		Looped = true,
		SoundGroup = Effects.Group("SFX"),
		Parent = SoundService,
	})
end

-- ─── Music: one song per place, crossfading ──────────────────────────────────

local WM = SoundConfig.WorldMusic or {}
local tracks: { [string]: Sound } = {}
local currentKey: string? = nil
local fadeTweens: { [Sound]: Tween } = {}

local function musicKey(): string
	local world = LocalPlayer:GetAttribute("World")
	if LocalPlayer:GetAttribute("AtLab") or not world then
		return "Lab"
	end
	return if WM[world] then world else "Lab"
end

local function track(key: string): Sound
	if not tracks[key] then
		local id = WM[key] or (SoundConfig.Music and SoundConfig.Music.Id) or ""
		tracks[key] = make("Sound", {
			Name = "Music_" .. key,
			SoundId = id,
			Volume = 0,
			Looped = true,
			SoundGroup = Effects.Group("Music"),
			Parent = SoundService,
		})
	end
	return tracks[key]
end

local function fadeTo(sound: Sound, volume: number, after: (() -> ())?)
	if fadeTweens[sound] then
		fadeTweens[sound]:Cancel()
	end
	local t = TweenService:Create(sound, TweenInfo.new(WM.Fade or 1.5, Enum.EasingStyle.Sine), { Volume = volume })
	fadeTweens[sound] = t
	t.Completed:Once(function(state)
		if state == Enum.PlaybackState.Completed and after then
			after()
		end
	end)
	t:Play()
end

local function switchMusic()
	local key = musicKey()
	if key == currentKey then
		return
	end
	local old = if currentKey then tracks[currentKey] else nil
	currentKey = key
	local new = track(key)
	if new.SoundId == "" then
		return
	end
	new.PlaybackSpeed = if musicChased then Cfg.ChaseMusicSpeed else 1
	if new.IsPaused then
		new:Resume() -- picks up where it left off
	elseif not new.IsPlaying then
		new:Play()
	end
	fadeTo(new, WM.Volume or 0.3)
	if old and old ~= new then
		fadeTo(old, 0, function()
			if currentKey ~= nil and tracks[currentKey] ~= old then
				old:Pause()
			end
		end)
	end
	music = new
end

-- ─── Danger: is a hunting Guardian close while I'm chased or draining? ───────

local function targetDanger(): number
	local chased = LocalPlayer:GetAttribute("Chased") == true
	local draining = LocalPlayer:GetAttribute("DrainEnd") ~= nil
	if not (chased or draining) or LocalPlayer:GetAttribute("AtLab") then
		return 0
	end
	local character = LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local folder = workspace:FindFirstChild("Guardians")
	if not root or not folder then
		return 0
	end
	local world = LocalPlayer:GetAttribute("World")
	local best = 0
	for _, g in folder:GetChildren() do
		local gRoot = g:IsA("Model") and g.PrimaryPart
		if gRoot and g:GetAttribute("World") == world and (chased or HUNTING[g:GetAttribute("State") or ""]) then
			local d = Vector3.new(gRoot.Position.X - root.Position.X, 0, gRoot.Position.Z - root.Position.Z).Magnitude
			best = math.max(best, 1 - d / Cfg.DangerDistance)
		end
	end
	if chased then
		best = math.max(best, Cfg.ChasedMinDanger) -- always a little tense while chased
	end
	return math.clamp(best, 0, 1)
end

local function step(dt: number)
	local target = targetDanger()
	-- rise fast, settle slowly (the calm comes back gently after an escape)
	local rate = if target > danger then 4 else 1.2
	danger += (target - danger) * math.min(1, dt * rate)
	if danger < 0.005 then
		danger = 0
	end

	-- heartbeat: louder and faster as she gets closer
	local hbCfg = SoundConfig.Heartbeat
	heartbeat.Volume = (hbCfg and hbCfg.Volume or 0.8) * danger
	heartbeat.PlaybackSpeed = 1 + danger * Cfg.HeartbeatSpeedUp
	if danger > 0 and not heartbeat.IsPlaying then
		heartbeat:Play()
	elseif danger == 0 and heartbeat.IsPlaying then
		heartbeat:Stop()
	end

	-- red vignette that thumps with the heartbeat
	local beat = 0.5 + 0.5 * math.abs(math.sin(os.clock() * math.pi * (1.2 + danger * Cfg.HeartbeatSpeedUp)))
	local alpha = danger * Cfg.VignetteStrength * (0.65 + 0.35 * beat)
	for _, frame in vignette do
		frame.BackgroundTransparency = 1 - alpha
		frame.Visible = alpha > 0.01
	end

	-- music speeds up during a chase, eases back after
	local chased = LocalPlayer:GetAttribute("Chased") == true
	if chased ~= musicChased then
		musicChased = chased
		if music then
			TweenService:Create(music, TweenInfo.new(Cfg.MusicTween, Enum.EasingStyle.Sine), {
				PlaybackSpeed = if chased then Cfg.ChaseMusicSpeed else 1,
			}):Play()
		end
	end
end

-- ─── Big popups ──────────────────────────────────────────────────────────────

local popupToken = 0

local function showPopup(kind: string, guardianName: string?)
	local p = POPUPS[kind] or POPUPS.Escaped
	popupToken += 1
	local token = popupToken
	popupTitle.Text = if kind == "Safe" then "SAFE!" else "ESCAPED!"
	popupTitle.TextColor3 = p.Color
	popupSub.Text = string.format(p.Sub, guardianName or "She")
	popup.Visible = true
	popupScale.Scale = 0.2
	popup.Rotation = -8
	TweenService:Create(popupScale, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	TweenService:Create(popup, TweenInfo.new(0.6, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out), { Rotation = 0 }):Play()
	Effects.PlaySound("Fanfare")
	CameraController.Punch(-6)

	local character = LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		Effects.Sparkle(root.Position + Vector3.new(0, 3, 0), 5, 24, p.Color)
	end

	task.delay(1.8, function()
		if token ~= popupToken then
			return
		end
		local t = TweenService:Create(popupScale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Scale = 0 })
		t.Completed:Connect(function()
			if token == popupToken then
				popup.Visible = false
			end
		end)
		t:Play()
	end)
end

-- ─── Setup ───────────────────────────────────────────────────────────────────

local function buildGui()
	local gui = make("ScreenGui", {
		Name = "FeelFX",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 4,
		Parent = LocalPlayer:WaitForChild("PlayerGui"),
	})

	-- vignette: four soft red edges (gradients fade toward the middle)
	local RED = Color3.fromRGB(255, 40, 70)
	local edges = {
		{ Size = UDim2.fromScale(1, 0.28), Pos = UDim2.fromScale(0, 0), Rot = 90 }, -- top
		{ Size = UDim2.fromScale(1, 0.28), Pos = UDim2.fromScale(0, 0.72), Rot = -90 }, -- bottom
		{ Size = UDim2.fromScale(0.22, 1), Pos = UDim2.fromScale(0, 0), Rot = 0 }, -- left
		{ Size = UDim2.fromScale(0.22, 1), Pos = UDim2.fromScale(0.78, 0), Rot = 180 }, -- right
	}
	for _, e in edges do
		local frame = make("Frame", {
			BackgroundColor3 = RED,
			BorderSizePixel = 0,
			BackgroundTransparency = 1,
			Size = e.Size,
			Position = e.Pos,
			Visible = false,
			Active = false,
			Parent = gui,
		}, {
			make("UIGradient", {
				Rotation = e.Rot,
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0),
					NumberSequenceKeypoint.new(0.45, 0.65),
					NumberSequenceKeypoint.new(1, 1),
				}),
			}),
		})
		table.insert(vignette, frame)
	end

	-- big center popup
	popup = make("Frame", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5), -- below the HIDDEN badge
		Size = UDim2.fromOffset(520, 170),
		Visible = false,
		Parent = gui,
	})
	popupScale = make("UIScale", { Parent = popup })
	local fit = make("UIScale", {}) -- screen-size fit lives on a wrapper so the bounce scale stays clean
	local wrap = make("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = popup }, { fit })
	local function refreshFit()
		fit.Scale = math.clamp(Camera.ViewportSize.X / 900, 0.6, 1.2)
	end
	refreshFit()
	Camera:GetPropertyChangedSignal("ViewportSize"):Connect(refreshFit)

	popupTitle = make("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 0.7),
		Font = FONT,
		TextScaled = true,
		Text = "ESCAPED!",
		Parent = wrap,
	}, { make("UIStroke", { Thickness = 7, Color = INK }) })
	popupSub = make("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromScale(0.1, 0.68),
		Size = UDim2.fromScale(0.8, 0.28),
		Font = FONT,
		TextScaled = true,
		TextColor3 = Color3.new(1, 1, 1),
		Parent = wrap,
	}, { make("UIStroke", { Thickness = 4, Color = INK }) })
end

function FeelController.Init(controllers)
	Effects = controllers.EffectsController
	CameraController = controllers.CameraController
end

function FeelController.Start()
	buildGui()

	switchMusic()
	-- AtLab flickers for a moment while you travel: wait until it settles
	local pending = false
	local function queueSwitch()
		if pending then
			return
		end
		pending = true
		task.delay(0.4, function()
			pending = false
			switchMusic()
		end)
	end
	LocalPlayer:GetAttributeChangedSignal("World"):Connect(queueSwitch)
	LocalPlayer:GetAttributeChangedSignal("AtLab"):Connect(queueSwitch)
	heartbeat = loopSound("Heartbeat")

	Remotes.Get("BigPopup").OnClientEvent:Connect(showPopup)
	RunService.RenderStepped:Connect(step)
end

-- Debug/test helper: FeelController.Popup("Safe")
FeelController.Popup = showPopup

return FeelController
