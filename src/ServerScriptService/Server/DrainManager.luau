--[[
	DrainManager (server) — the Home button. Instead of teleporting instantly,
	your slime squishes down a drain for a few seconds (longer when you're big).

	  • Can't start while a Guardian is chasing you (Player attribute "Chased").
	  • You stand still while draining; press Home again to stop.
	  • If a Guardian catches you mid-drain, the catch wins (drain cancelled).
	  • On success you pop out at your Lab with every unbanked toy still inside.

	Player attributes for clients: DrainStart, DrainEnd (server time), set only
	while draining.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GuardianConfig = require(Shared.Config.GuardianConfig)
local Remotes = require(Shared.Remotes)

local Server = script.Parent
local SlimeManager = require(Server.SlimeManager)
local LabManager = require(Server.LabManager)
local GuardianAI = require(Server.Guardians.GuardianAI)

local Cfg = GuardianConfig.Drain

local DrainManager = {}

local draining: { [Player]: { Start: number, End: number } } = {}
local lastRequest: { [Player]: number } = {}
local notifyEvent: RemoteEvent
local popupEvent: RemoteEvent

-- Drained home while a Guardian was close (or still hunting you)? That's a "SAFE!" moment.
local function wasCloseCall(player: Player): string?
	local guardian = GuardianAI.GetGuardian(player:GetAttribute("World") or "")
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not guardian or not root then
		return nil
	end
	local offset = guardian.Root.Position - root.Position
	local near = Vector3.new(offset.X, 0, offset.Z).Magnitude < GuardianConfig.Feel.CloseCallDistance
	local hunting = guardian.State == "Alerted" or guardian.State == "Chasing" or guardian.State == "Searching"
	return if near or hunting then guardian.Cfg.DisplayName else nil
end

-- About 2 s when tiny, up to about 8 s when huge (log scale, so it feels even)
function DrainManager.DurationFor(physicalSize: number): number
	local t = math.log(math.max(physicalSize, Cfg.SmallSize) / Cfg.SmallSize) / math.log(Cfg.HugeSize / Cfg.SmallSize)
	return Cfg.MinTime + (Cfg.MaxTime - Cfg.MinTime) * math.clamp(t, 0, 1)
end

function DrainManager.IsDraining(player: Player): boolean
	return draining[player] ~= nil
end

local function stop(player: Player, keepFrozen: boolean?)
	draining[player] = nil
	player:SetAttribute("DrainStart", nil)
	player:SetAttribute("DrainEnd", nil)
	if not keepFrozen then
		SlimeManager.SetSize(player, SlimeManager.GetSize(player)) -- restores walk speed + jump
	end
end

local function start(player: Player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	local now = workspace:GetServerTimeNow()
	local duration = DrainManager.DurationFor(character:GetAttribute("PhysicalSize") or 3)
	draining[player] = { Start = now, End = now + duration }
	player:SetAttribute("DrainStart", now)
	player:SetAttribute("DrainEnd", now + duration)
	humanoid.WalkSpeed = 0 -- stay put while you drain
	humanoid.JumpPower = 0
end

local function onRequest(player: Player)
	local now = os.clock()
	if now - (lastRequest[player] or 0) < Cfg.RequestCooldown then
		return
	end
	lastRequest[player] = now

	if draining[player] then
		stop(player) -- pressing Home again cancels
		return
	end
	if player:GetAttribute("AtLab") then
		notifyEvent:FireClient(player, "You're already home! 🏠", "info")
		return
	end
	if player:GetAttribute("Grabbed") then
		return
	end
	if GuardianAI.IsChased(player) then
		notifyEvent:FireClient(player, "You're being chased! Lose them first! 🏃", "warn")
		return
	end
	start(player)
end

function DrainManager.Init()
	notifyEvent = Remotes.Get("Notify")
	popupEvent = Remotes.Get("BigPopup")
end

function DrainManager.Start()
	Remotes.Get("GoHome").OnServerEvent:Connect(onRequest)
	Players.PlayerRemoving:Connect(function(player)
		draining[player] = nil
		lastRequest[player] = nil
	end)

	RunService.Heartbeat:Connect(function()
		local now = workspace:GetServerTimeNow()
		for player, d in draining do
			local character = player.Character
			if player:GetAttribute("Grabbed") then
				stop(player, true) -- a Guardian grabbed you: the catch wins (it un-freezes you itself)
			elseif not character or not character.Parent or player:GetAttribute("AtLab") then
				stop(player) -- sent home, respawned, or left
			elseif now >= d.End then
				local closeCall = wasCloseCall(player)
				stop(player)
				LabManager.SendHome(player) -- unbanked toys come along
				if closeCall then
					popupEvent:FireClient(player, "Safe", closeCall)
				end
			end
		end
	end)
end

return DrainManager
