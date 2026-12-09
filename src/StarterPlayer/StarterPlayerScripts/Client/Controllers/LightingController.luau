--[[
	LightingController (client) — gives each world its own look.
	Lighting changes made on the client only affect this player, so two players
	in different worlds each see their own world's lighting.

	Note: Lighting.Technology can't be set by scripts. Set it to Future in Studio
	(Lighting > Technology) — see README.
]]

local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Presets = require(ReplicatedStorage:WaitForChild("Shared").Config.LightingPresets)
local EconomyConfig = require(ReplicatedStorage:WaitForChild("Shared").Config.EconomyConfig)

local LocalPlayer = Players.LocalPlayer

local LightingController = {}

local effects = {} -- section name -> instance
local activeTweens: { Tween } = {}
local currentWorld: string? = nil

-- Reuse the place's existing instance of a class if there is one (Studio adds some by default)
local function ensure(className: string, name: string): Instance
	local inst = Lighting:FindFirstChildOfClass(className)
	if not inst then
		inst = Instance.new(className)
		inst.Name = name
		inst.Parent = Lighting
	end
	return inst
end

local function tweenProps(target: Instance, props: { [string]: any }, info: TweenInfo, instant: boolean)
	if instant then
		local t: any = target
		for k, v in props do
			t[k] = v
		end
		return
	end
	local tween = TweenService:Create(target, info, props)
	table.insert(activeTweens, tween)
	tween:Play()
end

function LightingController.Apply(worldId: string, instant: boolean?)
	local preset = Presets[worldId] or Presets.Default
	currentWorld = worldId
	for _, t in activeTweens do
		t:Cancel()
	end
	table.clear(activeTweens)

	local info = TweenInfo.new(2.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	local now = instant == true
	-- no shadows in ⚙️ Low Effects (SettingsController)
	Lighting.GlobalShadows = game:GetService("Players").LocalPlayer:GetAttribute("Set_LowFx") ~= true

	if preset.Lighting then
		tweenProps(Lighting, preset.Lighting, info, now)
	end
	for section, inst in effects do
		local props = preset[section]
		if props then
			local copy = table.clone(props)
			if section == "Sky" and copy.Textures then
				for face, id in copy.Textures do
					inst[face] = id -- textures can't tween; swap them
				end
				copy.Textures = nil
			end
			tweenProps(inst, copy, info, now)
		end
	end
end

function LightingController.GetWorld(): string?
	return currentWorld
end

function LightingController.Init()
	effects.Atmosphere = ensure("Atmosphere", "Atmosphere")
	effects.Sky = ensure("Sky", "Sky")
	effects.Bloom = ensure("BloomEffect", "Bloom")
	effects.ColorCorrection = ensure("ColorCorrectionEffect", "ColorCorrection")
	effects.SunRays = ensure("SunRaysEffect", "SunRays")
	-- Default Studio places include a DepthOfField; it blurs tiny objects, so turn it off
	local dof = Lighting:FindFirstChildOfClass("DepthOfFieldEffect")
	if dof then
		dof.Enabled = false
	end
end

-- At the Lab Plaza we use the "Lab" look; otherwise the current world's
local function wantedPreset(): string
	if LocalPlayer:GetAttribute("AtLab") then
		return "Lab"
	end
	return LocalPlayer:GetAttribute("World") or "Bedroom"
end

function LightingController.Start()
	LightingController.Apply(wantedPreset(), true)
	local function refresh()
		local preset = wantedPreset()
		if preset ~= currentWorld then
			LightingController.Apply(preset, false)
		end
	end
	LocalPlayer:GetAttributeChangedSignal("World"):Connect(refresh)
	LocalPlayer:GetAttributeChangedSignal("AtLab"):Connect(refresh)

	-- some worlds have their own gravity (Space is floaty). Your slime's physics run
	-- on your own client, so setting it here changes how you jump and fall.
	local function refreshGravity()
		local world = EconomyConfig.World(LocalPlayer:GetAttribute("World"))
		local g = if world and world.Gravity and not LocalPlayer:GetAttribute("AtLab") then world.Gravity else EconomyConfig.Physics.Gravity
		workspace.Gravity = g
	end
	refreshGravity()
	LocalPlayer:GetAttributeChangedSignal("World"):Connect(refreshGravity)
	LocalPlayer:GetAttributeChangedSignal("AtLab"):Connect(refreshGravity)
end

return LightingController
