--[[
	HeavySlurpManager (server) — Heavy Treasures (Legendary) are hold-to-slurp.

	The client only says "I'm holding Slurp on this one" (SlurpRequest "Start")
	and "I let go" ("Stop"). The server checks everything and owns the timer:
	  • the Treasure is Heavy, in your world, not taken, and small enough for you
	  • you're touching it (edge distance <= Heavy.Reach), not at the Lab,
	    not grabbed, not being chased, and not full
	While slurping: your Attention fills fast (it's loud!).
	It breaks if you let go, drift away, get grabbed, or a Guardian starts chasing you.
	Done: AbsorbManager.Absorb -> the normal absorb (with a big GULP on clients).

	Attributes: Player SlurpStart / SlurpEnd (server time), Model SlurpedBy (UserId).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TreasureConfig = require(Shared.Config.TreasureConfig)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local Remotes = require(Shared.Remotes)

local Server = script.Parent
local SlimeManager = require(Server.SlimeManager)
local AbsorbManager = require(Server.AbsorbManager)
local AttentionManager = require(Server.AttentionManager)
local GuardianAI = require(Server.Guardians.GuardianAI)

local Cfg = TreasureConfig.Heavy
local TICK = 0.1

local HeavySlurpManager = {}

local slurps: { [Player]: { Model: Model, End: number } } = {}
local lastStart: { [Player]: number } = {}
local notifyEvent: RemoteEvent

local function notify(player: Player, text: string, kind: string?)
	notifyEvent:FireClient(player, text, kind or "warn")
end

local function slimeCenter(player: Player): (Vector3?, number)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid then
		return nil, 0
	end
	local d = character:GetAttribute("PhysicalSize") or 3
	local ground = root.Position.Y - root.Size.Y / 2 - humanoid.HipHeight
	return Vector3.new(root.Position.X, ground + d / 2, root.Position.Z), d
end

-- Gap between the slime's surface and the Treasure's box (0 = touching)
local function edgeDistance(player: Player, model: Model): number
	local center, d = slimeCenter(player)
	local hitbox = model.PrimaryPart
	if not center or not hitbox then
		return math.huge
	end
	local p = hitbox.CFrame:PointToObjectSpace(center)
	local h = hitbox.Size / 2
	local closest = Vector3.new(math.clamp(p.X, -h.X, h.X), math.clamp(p.Y, -h.Y, h.Y), math.clamp(p.Z, -h.Z, h.Z))
	return math.max(0, (p - closest).Magnitude - d / 2)
end

-- Can this player slurp this model right now? (ok, reason-for-the-kid)
local function check(player: Player, model: Model): (boolean, string?)
	if typeof(model) ~= "Instance" or not model:IsA("Model") or not model:GetAttribute("Heavy") then
		return false, nil
	end
	local worldId = player:GetAttribute("World")
	if model:GetAttribute("World") ~= worldId or not model:IsDescendantOf(workspace) or model:GetAttribute("AbsorbedBy") then
		return false, nil
	end
	local by = model:GetAttribute("SlurpedBy")
	if by and by ~= player.UserId then
		return false, "Someone else is slurping that one! 👅"
	end
	if player:GetAttribute("AtLab") or player:GetAttribute("Grabbed") then
		return false, nil
	end
	if GuardianAI.IsChased(player) then
		return false, "You're being chased! Lose them first! 🏃"
	end
	local size = model:GetAttribute("Size") or math.huge
	if size >= SlimeManager.GetSize(player) * EconomyConfig.Absorb.SizeRatio then
		return false, "Too big to slurp! Grow a bit more 💪"
	end
	if #AbsorbManager.GetCarried(player) >= EconomyConfig.Absorb.MaxCarried then
		return false, "You're full! Go home and spit 🏠"
	end
	if edgeDistance(player, model) > Cfg.Reach then
		return false, nil
	end
	return true, nil
end

local function stop(player: Player, reason: string?)
	local s = slurps[player]
	if not s then
		return
	end
	slurps[player] = nil
	player:SetAttribute("SlurpStart", nil)
	player:SetAttribute("SlurpEnd", nil)
	if s.Model:GetAttribute("SlurpedBy") == player.UserId then
		s.Model:SetAttribute("SlurpedBy", nil)
	end
	if reason then
		notify(player, reason)
	end
end

local function start(player: Player, model: Model)
	local now = workspace:GetServerTimeNow()
	local duration = TreasureConfig.SlurpTime(model:GetAttribute("PhysicalSize") or 3, player:GetAttribute("StickinessMult"), player:GetAttribute("World"))
	slurps[player] = { Model = model, End = now + duration }
	model:SetAttribute("SlurpedBy", player.UserId)
	player:SetAttribute("SlurpStart", now)
	player:SetAttribute("SlurpEnd", now + duration)
end

local function onRequest(player: Player, action: any, model: any)
	if action == "Stop" then
		stop(player)
		return
	end
	if action ~= "Start" or slurps[player] then
		return
	end
	local now = os.clock()
	if now - (lastStart[player] or 0) < Cfg.StartCooldown then
		return
	end
	lastStart[player] = now
	local ok, reason = check(player, model)
	if ok then
		start(player, model)
	elseif reason then
		notify(player, reason)
	end
end

local function step(dt: number)
	local now = workspace:GetServerTimeNow()
	for player, s in slurps do
		local model = s.Model
		if not player.Parent or not model.Parent or model:GetAttribute("AbsorbedBy") then
			stop(player)
		elseif player:GetAttribute("Grabbed") or player:GetAttribute("AtLab") then
			stop(player)
		elseif GuardianAI.IsChased(player) then
			stop(player, "Slurp broken! Run! 🏃")
		elseif edgeDistance(player, model) > Cfg.BreakDistance then
			stop(player, "Too far away! Stay touching it 👅")
		elseif now >= s.End then
			stop(player)
			AbsorbManager.Absorb(player, model) -- GULP!
		else
			AttentionManager.Add(player, Cfg.AttentionPerSecond * dt * AttentionManager.NoiseMult(player)) -- slurping is loud (louder near the Guardian)
		end
	end
end

function HeavySlurpManager.IsSlurping(player: Player): boolean
	return slurps[player] ~= nil
end

function HeavySlurpManager.Init()
	notifyEvent = Remotes.Get("Notify")
end

function HeavySlurpManager.Start()
	Remotes.Get("SlurpRequest").OnServerEvent:Connect(onRequest)
	Players.PlayerRemoving:Connect(function(player)
		stop(player)
		lastStart[player] = nil
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= TICK then
			local stepDt = acc
			acc = 0
			step(stepDt)
		end
	end)
end

return HeavySlurpManager
