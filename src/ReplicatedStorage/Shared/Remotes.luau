--[[
	Remotes — the one place RemoteEvents are declared.
	The server creates them; clients wait for them. Add new ones to NAMES.

	Absorbed (server -> all clients): player, uid, model?, objectId, seed, trueSize
	  Absorbing never needs a client -> server request: the server checks overlaps
	  itself, so exploiters can't absorb things remotely.
]]

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NAMES = {
	Absorbed = "RemoteEvent", -- S->C: player, uid, model?, objectId, seed, trueSize
	Spat = "RemoteEvent", -- S->C: player, uid, padIndex (<0 = toy leaving that pad), money, plotIndex, toBox, objectId, seed
	LabRequest = "RemoteFunction", -- C->S: "Info" | "Place", id, rarity | "Toss", padIndex | "Auto" | "Box"  -> lab state
	OpenWorlds = "RemoteEvent", -- S->C: (no args) you stepped into the Plaza portal: show the world picker
	TravelRequest = "RemoteFunction", -- C->S: worldId -> { Ok, Error, Unlocked = "Bedroom,Kitchen" }  (buys it first if needed)
	UpgradeRequest = "RemoteFunction", -- C->S: upgradeId -> { Ok, Error, Level }   (the 🛒 Shop)
	Discovered = "RemoteEvent", -- S->C: objectId, rarity, value, worldId   (first time you ever absorb that toy + rarity)
	SpitRequest = "RemoteEvent", -- C->S: (no args) at my lab: everything into the Toy Box; in a world: spit a few out
	GoHome = "RemoteEvent", -- C->S: (no args) teleport me to my lab
	Notify = "RemoteEvent", -- S->C: text, kind ("info" | "warn" | "good")
	SlurpRequest = "RemoteEvent", -- C->S: "Start", model | "Stop"   (hold-to-slurp Heavy Treasures)
	BigPopup = "RemoteEvent", -- S->C: kind ("Escaped" | "Safe"), guardianName
	Dropped = "RemoteEvent", -- S->C: player, count, kind ("Spill" | "Spit"), origin  (toys left a slime outside the Lab)
	SlimeSlurped = "RemoteEvent", -- S->C (all): eater, victim, position, spilled   (Step 8: a bigger slime slurped a smaller one)
	Hazard = "RemoteEvent", -- S->C (all): kind ("Meteor"), position, radius, impactTime   (warning circles for falling hazards)
	Merged = "RemoteEvent", -- S->C (all): player, plotIndex, fromPads {a,b,c}, toPad, objectId, tier   (3 toys merged on pads)
	BookRequest = "RemoteFunction", -- C->S: () -> { Found = { "Id|Rarity" }, Pages = n }   (the 📖 collection book)
	RebirthRequest = "RemoteFunction", -- C->S: () -> { Ok, Error, Rebirths }
	EventFx = "RemoteEvent", -- S->C: kind ("Coin" pos, amount | "PageDone" worldId | "Reborn" n | "Mega" worldId, objectId | "Bought"/"Gift" emoji, text)
	StopTraining = "RemoteEvent", -- C->S: (no args) jump off the Food Bowl / Roller you're locked onto
	StoreRequest = "RemoteFunction", -- C->S: "Info" | "Buy", kind, key | "Equip", kind, id | "ClaimDaily" | "ClaimGift", i | "Toggle", "AutoCashIn" -> state (or { Prompt, Id })
}

local Remotes = {}

local folder: Folder
if RunService:IsServer() then
	folder = ReplicatedStorage:FindFirstChild("Remotes") :: Folder
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Remotes"
		folder.Parent = ReplicatedStorage
	end
	for name, className in NAMES do
		if not folder:FindFirstChild(name) then
			local remote = Instance.new(className)
			remote.Name = name
			remote.Parent = folder
		end
	end
else
	folder = ReplicatedStorage:WaitForChild("Remotes") :: Folder
end

function Remotes.Get(name: string): any
	assert(NAMES[name], "Unknown remote " .. name)
	return folder:WaitForChild(name)
end

return Remotes
