--[[
	LeaderboardManager (server) — three big leaderboards in the Lab Plaza, around
	the fountain, each with the top 10 slimes in this server:
	  💰 RICHEST      player attribute Money
	  📦 TOY BOX      player attribute BoxCount (toys spat into your Toy Box)
	  🟢 BIGGEST      player attribute SlimeSize (true size)
	They refresh every few seconds; the top 3 get 🥇🥈🥉 and gold / silver /
	bronze rows. The same three stats also show in Roblox's player list
	(leaderstats: Money, Box, Size).

	ALL TIME: every save (DataManager.Saved) also writes the three stats to
	OrderedDataStores (LB_Money_v1, LB_Box_v1, LB_Size_v1); the boards read the
	top 10 from them every minute and mix in everyone online right now (so your
	number is always live). Money and size are stored on a log scale (they get
	far too big for whole numbers). If DataStores aren't available (Studio
	without API access) the boards just show this server.

	The game's owner never shows on the boards: their scores aren't saved, and an
	old saved score is deleted the next time the boards read it.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ModelKit = require(Shared.ModelKit)
local Palette = require(Shared.Palette)
local Format = require(Shared.Format)

local LabPlaza = require(script.Parent.Worlds.LabPlaza)
local DataManager = require(script.Parent.DataManager)
local DataStoreService = game:GetService("DataStoreService")

local N = Palette.Neutral

local LeaderboardManager = {}

local ROWS = 10
local REFRESH = 3

local BOARDS = {
	{
		Id = "Money", Title = "💰 RICHEST", Attr = "Money", Log = true,
		Color = Color3.fromRGB(255, 196, 50), Dark = Color3.fromRGB(200, 140, 20),
		Format = function(v) return Format.Money(v) end,
	},
	{
		Id = "Box", Title = "📦 TOY BOX", Attr = "BoxCount",
		Color = Color3.fromRGB(214, 160, 100), Dark = Color3.fromRGB(150, 100, 55),
		Format = function(v) return Format.Short(v) .. " toys" end,
	},
	{
		Id = "Size", Title = "🟢 BIGGEST", Attr = "SlimeSize", Log = true,
		Color = Color3.fromRGB(110, 220, 130), Dark = Color3.fromRGB(50, 160, 80),
		Format = function(v) return "Size " .. Format.Size(v) end,
	},
}

local MEDALS = { "🥇", "🥈", "🥉" }
local ROW_COLORS = {
	Color3.fromRGB(255, 236, 160), -- gold
	Color3.fromRGB(230, 236, 246), -- silver
	Color3.fromRGB(246, 214, 186), -- bronze
}

local function text(parent: Instance, props)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.FredokaOne
	l.TextScaled = true
	l.TextColor3 = N.Ink
	for k, v in props do
		l[k] = v
	end
	l.Parent = parent
	return l
end

-- One board: posts, a rounded frame and a SurfaceGui list (both sides readable)
local function buildBoard(board, cf: CFrame, parent: Instance)
	local kit = ModelKit.new("Leaderboard_" .. board.Id, 1, true, cf)
	local W, H = 16, 20
	for _, x in { -W / 2 - 0.9, W / 2 + 0.9 } do -- posts outside the board, so they don't cover it
		kit:CylY(H + 4, 1, Vector3.new(x, (H + 4) / 2, 0), N.White)
		kit:Ball(1.8, Vector3.new(x, H + 4.4, 0), board.Color)
	end
	kit:Box(Vector3.new(W + 0.8, H + 0.8, 0.6), Vector3.new(0, H / 2 + 4, 0), board.Dark)
	local screen = kit:Box(Vector3.new(W, H, 0.8), Vector3.new(0, H / 2 + 4, 0), N.White, { Name = "Screen" })
	local rows = {}
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 30
		gui.LightInfluence = 0.2
		gui.Parent = screen
		local header = Instance.new("Frame")
		header.BackgroundColor3 = board.Color
		header.Size = UDim2.fromScale(1, 0.13)
		header.Parent = gui
		text(header, { Text = board.Title, TextColor3 = N.White, Size = UDim2.fromScale(0.9, 0.8), Position = UDim2.fromScale(0.05, 0.1) })
		local stroke = Instance.new("UIStroke")
		stroke.Color = N.Ink
		stroke.Thickness = 4
		stroke.Parent = header:FindFirstChildOfClass("TextLabel")
		local sub = text(gui, { Name = "Sub", Text = "this server", TextColor3 = Color3.fromRGB(130, 130, 150), Size = UDim2.fromScale(0.9, 0.04), Position = UDim2.fromScale(0.05, 0.135) })
		local list = { Sub = sub }
		for i = 1, ROWS do
			local y = 0.185 + (i - 1) * 0.08
			local row = Instance.new("Frame")
			row.BackgroundColor3 = ROW_COLORS[i] or (if i % 2 == 0 then Color3.fromRGB(244, 244, 250) else N.White)
			row.Size = UDim2.fromScale(0.94, 0.072)
			row.Position = UDim2.fromScale(0.03, y)
			row.Parent = gui
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(0.3, 0)
			c.Parent = row
			local rank = text(row, { Text = MEDALS[i] or ("#" .. i), Size = UDim2.fromScale(0.13, 0.8), Position = UDim2.fromScale(0.01, 0.1) })
			local name = text(row, { Text = "", TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.fromScale(0.5, 0.7), Position = UDim2.fromScale(0.16, 0.15) })
			local value = text(row, { Text = "", TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = board.Dark, Size = UDim2.fromScale(0.32, 0.7), Position = UDim2.fromScale(0.66, 0.15) })
			list[i] = { Row = row, Rank = rank, Name = name, Value = value }
		end
		table.insert(rows, list)
	end
	kit.Model.Parent = parent
	return rows
end

local boards = {} -- { Board, Rows (one list per face), Global = { {UserId, Value} } | nil }

-- ─── All-time (OrderedDataStores) ────────────────────────────────────────────

local stores = {}
local nameCache: { [number]: string } = {}

-- ordered stores only hold whole numbers: big stats go on a log scale
local function encode(board, v: number): number
	if board.Log then
		return math.floor(math.log10(math.max(v, 0) + 1) * 1e6)
	end
	return math.floor(math.max(v, 0))
end

local function decode(board, n: number): number
	if board.Log then
		return 10 ^ (n / 1e6) - 1
	end
	return n
end

local function nameOf(userId: number): string
	if nameCache[userId] then
		return nameCache[userId]
	end
	local p = Players:GetPlayerByUserId(userId)
	if p then
		return p.DisplayName
	end
	local ok, name = pcall(Players.GetNameFromUserIdAsync, Players, userId)
	nameCache[userId] = if ok and name then name else "Slime #" .. userId
	return nameCache[userId]
end

local studioBlocked = false -- Studio with API access off: stop asking (and spamming the Output)

-- The game's owner is never on the boards (they own every pass for free)
local function isOwner(userId: number): boolean
	return game.CreatorType == Enum.CreatorType.User and userId == game.CreatorId
end

local function writeStats(player: Player, data)
	if studioBlocked or isOwner(player.UserId) then
		return
	end
	for _, b in boards do
		local store = stores[b.Board.Id]
		local v = if b.Board.Attr == "SlimeSize" then data.SlimeSize else data[b.Board.Attr]
		if store and type(v) == "number" then
			pcall(store.SetAsync, store, tostring(player.UserId), encode(b.Board, v))
		end
	end
end

local function readGlobal()
	if studioBlocked then
		return
	end
	for _, b in boards do
		local store = stores[b.Board.Id]
		if store then
			local ok, pages = pcall(store.GetSortedAsync, store, false, ROWS)
			local msg = tostring(pages)
			if not ok and (string.find(msg, "StudioAccess") or string.find(msg, "not allowed") or string.find(msg, "403")) then
				studioBlocked = true
				return
			end
			if ok and pages then
				local list = {}
				for _, item in pages:GetCurrentPage() do
					local id = tonumber(item.key)
					if id and isOwner(id) then
						pcall(store.RemoveAsync, store, item.key) -- clear the owner's old score
					elseif id then
						table.insert(list, { UserId = id, Value = decode(b.Board, item.value) })
					end
				end
				b.Global = list
			end
		end
	end
end

local function refresh()
	for _, b in boards do
		-- all-time list (if we have one), with everyone online overriding their own entry
		local byId = {}
		for _, e in b.Global or {} do
			byId[e.UserId] = e.Value
		end
		for _, player in Players:GetPlayers() do
			local v = player:GetAttribute(b.Board.Attr)
			if type(v) == "number" and not isOwner(player.UserId) then
				byId[player.UserId] = v -- online: always your live number
			end
		end
		local entries = {}
		for id, v in byId do
			table.insert(entries, { UserId = id, Value = v })
		end
		table.sort(entries, function(x, y)
			return x.Value > y.Value
		end)
		for i = 1, math.min(#entries, ROWS) do
			entries[i].Name = nameOf(entries[i].UserId)
		end
		for _, list in b.Rows do
			list.Sub.Text = if b.Global then "all time" else "this server"
			for i = 1, ROWS do
				local e, r = entries[i], list[i]
				r.Name.Text = if e then e.Name else "—"
				r.Value.Text = if e then b.Board.Format(e.Value) else ""
				r.Row.BackgroundTransparency = if e then 0 else 0.5
			end
		end
	end
end

-- Roblox's own player list (top-right): Money, Box, Size
local function leaderstats(player: Player)
	local folder = Instance.new("Folder")
	folder.Name = "leaderstats"
	local values = {}
	for _, b in BOARDS do
		local s = Instance.new("StringValue")
		s.Name = b.Id
		s.Parent = folder
		values[b.Attr] = { Value = s, Board = b }
	end
	folder.Parent = player
	local function update(attr: string)
		local v = player:GetAttribute(attr)
		local entry = values[attr]
		if entry then
			entry.Value.Value = if type(v) == "number" then (if attr == "Money" then Format.Money(v) elseif attr == "SlimeSize" then Format.Size(v) else Format.Short(v)) else "0"
		end
	end
	for attr in values do
		update(attr)
		player:GetAttributeChangedSignal(attr):Connect(function()
			update(attr)
		end)
	end
end

function LeaderboardManager.Init() end

function LeaderboardManager.Start()
	local plaza = workspace:WaitForChild("LabPlaza")
	local folder = Instance.new("Folder")
	folder.Name = "Leaderboards"
	folder.Parent = plaza
	-- three boards around the fountain, between the portals, facing outward (toward the labs)
	local origin = CFrame.new(LabPlaza.ORIGIN)
	for i, board in BOARDS do
		local a = math.rad(67.5 + (i - 1) * 90)
		local pos = Vector3.new(math.sin(a) * 62, 0, math.cos(a) * 62)
		local cf = origin * CFrame.lookAt(pos, pos * 2) -- front face looks away from the fountain
		table.insert(boards, { Board = board, Rows = buildBoard(board, cf, folder) })
	end

	-- all-time boards
	for _, b in BOARDS do
		local ok, store = pcall(DataStoreService.GetOrderedDataStore, DataStoreService, "LB_" .. b.Id .. "_v1")
		if ok then
			stores[b.Id] = store
		end
	end
	DataManager.Saved:Connect(function(player, data)
		task.spawn(writeStats, player, data)
	end)
	task.spawn(function()
		while true do
			readGlobal()
			task.wait(60)
		end
	end)

	Players.PlayerAdded:Connect(leaderstats)
	for _, p in Players:GetPlayers() do
		task.spawn(leaderstats, p)
	end
	Players.PlayerRemoving:Connect(function()
		task.defer(refresh)
	end)
	task.spawn(function()
		while true do
			refresh()
			task.wait(REFRESH)
		end
	end)
end

return LeaderboardManager
