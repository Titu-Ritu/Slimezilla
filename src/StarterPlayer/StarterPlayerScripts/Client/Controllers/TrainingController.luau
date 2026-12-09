--[[
	TrainingController (client) — makes Lab training feel alive.

	  • Rollers are a little treadmill: the rollers spin, the belt stripes scroll
	    backwards and the side gears turn — slowly when nobody's on it, fast
	    while their owner runs on it (model attribute Active). Your slime runs in
	    place (SlimeVisualController) with dust puffs behind it.
	  • Buying a new tier at a ⬆ sign: sparkles, a fanfare and "UPGRADED!".
	  • Food bowls toss little food bits into the slime that's eating.
	  • Every second of training: "+3 💪" / "+3 💨" pops over your slime with a
	    chomp or whoosh sound.
	  • Touching a station locks your slime onto it (server); jump to get off.
	Server: TrainingManager (attributes Training, Strength, SpeedStat).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EconomyConfig = require(Shared.Config.EconomyConfig)
local Format = require(Shared.Format)
local Remotes = require(Shared.Remotes)
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

local IDLE_SPEED, RUN_SPEED = 0.12, 1 -- roller animation speed (1 = full)
local rollerSpeed: { [Model]: number } = {}

local TrainingController = {}

local Effects
local UI
local last = { Strength = nil, SpeedStat = nil }

local function root(): BasePart?
	local c = LocalPlayer.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- a little food bit hops out of the bowl into the slime
local function tossBit(bowl: Model, target: BasePart)
	local tier = EconomyConfig.Training.Food.Tiers[bowl:GetAttribute("Tier") or 1]
	local from = (bowl:GetAttribute("Origin") or bowl:GetPivot()).Position + Vector3.new(math.random(-30, 30) / 10, 1.6, math.random(-30, 30) / 10)
	local bit = Instance.new("Part")
	bit.Shape = if math.random() < 0.5 then Enum.PartType.Ball else Enum.PartType.Cylinder
	bit.Size = Vector3.new(0.5, 0.9, 0.9)
	bit.Color = if math.random() < 0.6 then tier.Color else tier.Accent
	bit.Material = if tier.Neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	bit.Anchored, bit.CanCollide, bit.CanQuery, bit.CanTouch, bit.CastShadow = true, false, false, false, false
	bit.CFrame = CFrame.new(from)
	bit.Parent = workspace
	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local a = math.min((os.clock() - t0) / 0.45, 1)
		local to = target.Position
		local p = from:Lerp(to, a) + Vector3.new(0, math.sin(a * math.pi) * 3, 0)
		bit.CFrame = CFrame.new(p) * CFrame.Angles(a * 6, a * 4, 0)
		bit.Size = Vector3.new(0.5, 0.9, 0.9) * (1 - a * 0.7)
		if a >= 1 then
			conn:Disconnect()
			bit:Destroy()
		end
	end)
end

local function onStat(attr: string)
	local n = LocalPlayer:GetAttribute(attr) or 0
	local before = last[attr]
	last[attr] = n
	local training = LocalPlayer:GetAttribute("Training")
	local r = root()
	if not before or n <= before or not training or not r then
		return
	end
	local isFood = attr == "Strength"
	local d = (r.Parent and r.Parent:GetAttribute("PhysicalSize")) or 3
	Effects.PopText(r.Position + Vector3.new(0, d * 0.6 + 1, 0), "+" .. Format.Short(n - before) .. (if isFood then " 💪" else " 💨"), if isFood then Color3.fromRGB(255, 170, 90) else Color3.fromRGB(120, 200, 255), 0.8)
	if isFood then
		Effects.PlaySound("Gulp", nil, 0.5)
	else
		Effects.PlaySound("Whoosh", nil, 0.25)
		Effects.Dust(r.Position - Vector3.new(0, d * 0.45, 0), d, 4)
	end
end

function TrainingController.Init(controllers)
	Effects = controllers.EffectsController
	UI = controllers.UIController
end

function TrainingController.Start()
	-- locked onto a station: jump to get off
	local stopRemote = Remotes.Get("StopTraining")
	local hinted = false
	UserInputService.JumpRequest:Connect(function()
		if LocalPlayer:GetAttribute("Training") then
			stopRemote:FireServer()
		end
	end)
	LocalPlayer:GetAttributeChangedSignal("Training"):Connect(function()
		if LocalPlayer:GetAttribute("Training") and not hinted and UI then
			hinted = true
			local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
			UI.Toast(if touch then "Training! Tap jump to get off ⬆" else "Training! Press Space to get off ⬆", "info")
		end
	end)
	for _, attr in { "Strength", "SpeedStat" } do
		last[attr] = LocalPlayer:GetAttribute(attr)
		LocalPlayer:GetAttributeChangedSignal(attr):Connect(function()
			onStat(attr)
		end)
	end

	local plaza = workspace:WaitForChild("LabPlaza", 60)
	local plots = plaza and plaza:WaitForChild("Plots", 30)
	if not plots then
		return
	end
	-- celebrate a new Food Bowl / Roller tier
	for _, kind in { "Food", "Roller" } do
		local lastLevel = LocalPlayer:GetAttribute("Up_" .. kind)
		LocalPlayer:GetAttributeChangedSignal("Up_" .. kind):Connect(function()
			local level = LocalPlayer:GetAttribute("Up_" .. kind) or 0
			if lastLevel and level > lastLevel then
				task.wait(0.1) -- the server rebuilds the station first
				local plot = plots:FindFirstChild("Plot" .. tostring(LocalPlayer:GetAttribute("Plot")))
				local station = plot and plot:FindFirstChild(if kind == "Food" then "FoodBowl" else "Roller")
				if station then
					local pos = (station:GetAttribute("Origin") or station:GetPivot()).Position
					Effects.Sparkle(pos + Vector3.new(0, 2, 0), 6, 30, Color3.fromRGB(255, 230, 120))
					Effects.PopText(pos + Vector3.new(0, 6, 0), "UPGRADED! ⬆", Color3.fromRGB(255, 220, 80), 1.4)
				end
				Effects.PlaySound("Fanfare", nil, 0.7)
			end
			lastLevel = level
		end)
	end

	-- the entrance arch over each Lab fades while your slime is inside it, so a big
	-- slime never looks cut by the sign
	local archAcc = 0
	local faded: { [BasePart]: boolean } = {}
	RunService.Heartbeat:Connect(function(dt)
		archAcc += dt
		if archAcc < 0.1 then
			return
		end
		archAcc = 0
		local character = LocalPlayer.Character
		local r = root()
		local radius = ((character and character:GetAttribute("PhysicalSize")) or 3) / 2
		for _, plot in plots:GetChildren() do
			local map = plot:FindFirstChild("Map")
			if map then
				for _, part in map:GetChildren() do
					if part.Name == "Arch" and part:IsA("BasePart") then
						local inside = false
						if r then
							local p = part.CFrame:PointToObjectSpace(r.Position)
							local h = part.Size / 2 + Vector3.one * radius
							inside = math.abs(p.X) < h.X and math.abs(p.Y) < h.Y and math.abs(p.Z) < h.Z
						end
						if inside ~= (faded[part] == true) then
							faded[part] = inside or nil
							part.LocalTransparencyModifier = if inside then 0.8 else 0
							for _, g in part:GetChildren() do
								if g:IsA("SurfaceGui") then
									g.Enabled = not inside
								end
							end
						end
					end
				end
			end
		end
	end)

	local bitAcc = 0
	RunService.RenderStepped:Connect(function(dt)
		bitAcc += dt
		local tossNow = bitAcc >= 0.18
		if tossNow then
			bitAcc = 0
		end
		local camPos = Camera.CFrame.Position
		for _, plot in plots:GetChildren() do
			local roller = plot:FindFirstChild("Roller")
			local origin: CFrame? = roller and roller:GetAttribute("Origin")
			if roller and origin and (origin.Position - camPos).Magnitude < 260 then
				-- ease between idle and full speed
				local target = if roller:GetAttribute("Active") then RUN_SPEED else IDLE_SPEED
				local s = rollerSpeed[roller] or IDLE_SPEED
				s += (target - s) * math.min(1, dt * 4)
				rollerSpeed[roller] = s
				local beltStart = roller:GetAttribute("BeltStart") or -4
				local beltLen = roller:GetAttribute("BeltLength") or 8
				local gear: Vector2 = roller:GetAttribute("GearCenter") or Vector2.new(1.7, -2.6)
				local spin = dt * 16 * s
				for _, part in roller:GetChildren() do
					if not part:IsA("BasePart") then
						continue
					end
					if part.Name == "Spin" then
						part.CFrame *= CFrame.Angles(spin, 0, 0)
					elseif part.Name == "Stripe" then
						local lp = origin:ToObjectSpace(part.CFrame)
						local z = lp.Z - dt * 9 * s -- belt runs backwards under the slime
						if z < beltStart then
							z += beltLen
						end
						part.CFrame = origin * CFrame.new(lp.X, lp.Y, z)
					elseif part.Name == "Gear" then
						local lp = origin:PointToObjectSpace(part.Position)
						local pivot = origin * CFrame.new(lp.X, gear.X, gear.Y)
						part.CFrame = pivot * CFrame.Angles(spin * 0.7, 0, 0) * pivot:ToObjectSpace(part.CFrame)
					end
				end
				-- dust puffs behind the runner
				if tossNow and s > 0.6 and math.random() < 0.5 then
					Effects.Dust((origin * CFrame.new(math.random(-20, 20) / 10, 1.3, beltStart + 0.5)).Position, 2, 2)
				end
			end
			local bowl = plot:FindFirstChild("FoodBowl")
			if tossNow and bowl and bowl:GetAttribute("Active") then
				local owner = Players:GetPlayerByUserId(plot:GetAttribute("OwnerId") or 0)
				local c = owner and owner.Character
				local target = c and c:FindFirstChild("HumanoidRootPart")
				if target then
					tossBit(bowl, target)
				end
			end
		end
	end)
end

return TrainingController
