-- Saves progress, keeps the global top 20 and runs the admin tools.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")
local MessagingService = game:GetService("MessagingService")
local TextService = game:GetService("TextService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local TextChatService = game:GetService("TextChatService")
local HttpService = game:GetService("HttpService")
local ServerStorage = game:GetService("ServerStorage")

local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)
local Challenges = require(ReplicatedStorage.Shared.Challenges)
local Maps = require(ReplicatedStorage.Shared.Maps)

Players.CharacterAutoLoads = false -- the game is drawn on screen

-- the only admin: one Roblox account, matched by its user ID (which never changes, unlike a username)
local ADMIN_ID = 7561074128
local function isAdminId(userId)
	return userId == ADMIN_ID
end
local function isAdmin(player)
	return isAdminId(player.UserId)
end

local profileStore, bestStore, globalStore
local storesOk, storesError = pcall(function()
	profileStore = DataStoreService:GetDataStore("profiles_v1")
	bestStore = DataStoreService:GetOrderedDataStore("best_v1")
	globalStore = DataStoreService:GetDataStore("global_v1")
end)
if not storesOk then
	warn("Saving is off until the game is published with API access on: " .. tostring(storesError))
end

local world = { epoch = 0, doubleUntil = 0 } -- shared by every server
pcall(function()
	local saved = globalStore:GetAsync("world")
	if saved then
		world = saved
	end
end)
local function saveWorld()
	pcall(function()
		globalStore:SetAsync("world", world)
	end)
end

---------- remotes ----------
local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
local function remote(class, name)
	local r = Instance.new(class)
	r.Name = name
	r.Parent = remotes
	return r
end
local getRemote = remote("RemoteFunction", "GetProfile")
local equipRemote = remote("RemoteFunction", "Equip")
local startRemote = remote("RemoteEvent", "StartRun")
local endRemote = remote("RemoteFunction", "EndRun")
local boardRemote = remote("RemoteFunction", "GetBoard")
local adminRemote = remote("RemoteFunction", "Admin")
local playersRemote = remote("RemoteFunction", "AdminPlayers")
local effectsRemote = remote("RemoteEvent", "Effects")
local announceRemote = remote("RemoteEvent", "Announce")
local changedRemote = remote("RemoteEvent", "ProfileChanged")
local framesRemote = remote("RemoteEvent", "Frames")
local tutorialRemote = remote("RemoteEvent", "TutorialDone")
remotes.Parent = ReplicatedStorage

---------- profiles ----------
local profiles, loaded, runs, names = {}, {}, {}, {}

local function defaults()
	return {
		color = "blue", hat = "none", trail = "none", tutorial = false, gifts = {}, banned = false, muted = false, epoch = world.epoch,
		stats = { runs = 0, best = 0, total = 0, jumps = 0, close = 0, bestRank = 0 },
	}
end

local function fillIn(profile)
	for key, value in defaults() do
		if profile[key] == nil then
			profile[key] = value
		end
	end
	if profile.epoch < world.epoch then -- the leaderboard was reset since they last played
		profile.stats.best, profile.mapBest, profile.weekBests = 0, {}, nil
		profile.epoch = world.epoch
	end
	-- times from before there were maps were all set in the city
	profile.mapBest = profile.mapBest or { city = profile.stats.best }
	return profile
end

local function getProfile(player)
	local id = player.UserId
	while loaded[id] == "loading" do
		task.wait()
	end
	if profiles[id] then
		return profiles[id]
	end
	loaded[id] = "loading"
	local profile = defaults()
	local ok, saved = pcall(function()
		return profileStore:GetAsync(tostring(id))
	end)
	if ok and saved then
		profile = fillIn(saved)
	end
	profiles[id] = profile
	loaded[id] = ok -- never save over data we failed to read
	return profile
end

local function save(userId)
	if loaded[userId] == true and profiles[userId] then
		pcall(function()
			profileStore:SetAsync(tostring(userId), profiles[userId])
		end)
	end
end

-- reaching a 2 day streak: a shield at the start of every run, until they leave
local streakShield = {}

-- what a player's own screen needs
local function view(player)
	local profile = getProfile(player)
	profile.mapBest = profile.mapBest or {}
	local copy = table.clone(profile)
	local saved = Challenges.progress(profile)
	local today = { secondsLeft = Challenges.secondsLeft(), list = {} }
	for i, challenge in Challenges.forDay(saved.day) do
		today.list[i] = {
			tier = Challenges.tiers[i], text = challenge.text, target = challenge.target, progress = saved.progress[i],
		}
	end
	today.streak = (profile.lastDay or 0) >= Challenges.day() - 1 and profile.streak or 0
	copy.today = today
	copy.admin = isAdmin(player)
	copy.shield = streakShield[player.UserId]
	if copy.admin then
		copy.gifts = Cosmetics.gifts
	end
	return copy
end

local function refresh(player)
	changedRemote:FireClient(player, view(player))
end

---------- leaderboard ----------
local boardCache = {} -- name -> { rows, time }
local friendCache = {} -- userId -> { set, time }

-- a new board every Monday (UTC), and whenever the admin resets
local function weekName(map)
	local middle = map == "city" and "" or map .. "_"
	return `week_{middle}{math.floor((os.time() + 3 * 86400) / 604800)}_{world.epoch}`
end
local function weekStore(map)
	return DataStoreService:GetOrderedDataStore(weekName(map))
end
local function allStore(map)
	return map == "city" and bestStore or DataStoreService:GetOrderedDataStore(`best_{map}_v1`)
end
local function secondsToReset()
	return 604800 - (os.time() + 3 * 86400) % 604800
end

local function rowFor(userId, centiseconds)
	if not names[userId] then
		local found, name = pcall(Players.GetNameFromUserIdAsync, Players, userId)
		names[userId] = found and name or "Player"
	end
	local profile = profiles[userId]
	if not profile then
		local found, saved = pcall(function()
			return profileStore:GetAsync(tostring(userId))
		end)
		profile = found and saved or defaults()
	end
	return {
		userId = userId, name = names[userId], best = centiseconds / 100,
		color = profile.color, hat = profile.hat, admin = isAdminId(userId),
	}
end

-- the first 20 entries of an ordered store that `only` (a set of user IDs, or nil) allows
local function readTop(store, only)
	local list = {}
	local pages = store:GetSortedAsync(false, only and 100 or 20)
	for _ = 1, only and 5 or 1 do
		for _, entry in pages:GetCurrentPage() do
			local userId = tonumber(entry.key)
			if (not only or only[userId]) and #list < 20 then
				table.insert(list, rowFor(userId, entry.value))
			end
		end
		if #list >= 20 or pages.IsFinished then
			break
		end
		pages:AdvanceToNextPageAsync()
	end
	return list
end

local function cached(name, force, read)
	local entry = boardCache[name]
	if entry and not force and os.clock() - entry.time < 30 then
		return entry.rows
	end
	local ok, rows = pcall(read)
	if ok then
		boardCache[name] = { rows = rows, time = os.clock() }
		return rows
	end
	return entry and entry.rows or {}
end

local function topRows(map, force)
	return cached("all_" .. map, force, function()
		return readTop(allStore(map))
	end)
end

local function weekRows(map)
	return cached(weekName(map), false, function()
		return readTop(weekStore(map))
	end)
end

local function friendSet(userId)
	local entry = friendCache[userId]
	if entry and os.clock() - entry.time < 300 then
		return entry.set
	end
	local set = { [userId] = true }
	local ok = pcall(function()
		local pages = Players:GetFriendsAsync(userId)
		while true do
			for _, friend in pages:GetCurrentPage() do
				set[friend.Id] = true
			end
			if pages.IsFinished then
				break
			end
			pages:AdvanceToNextPageAsync()
		end
	end)
	if ok then
		friendCache[userId] = { set = set, time = os.clock() }
	end
	return set
end

local function friendRows(userId, map)
	return cached(`friends_{map}_{userId}`, false, function()
		return readTop(allStore(map), friendSet(userId))
	end)
end

---------- admin effects ----------
local effects = {} -- { id, kind, target (userId or nil), ends }

local function effectsFor(player)
	local list = {}
	for _, e in effects do
		local forMe = e.target == nil or e.target == player.UserId
		if forMe and e.ends > os.time() then
			table.insert(list, { id = e.id, kind = e.kind, left = e.ends - os.time() })
		end
	end
	if world.doubleUntil > os.time() then
		table.insert(list, { id = "double", kind = "double", left = world.doubleUntil - os.time() })
	end
	return list
end

local function pushEffects()
	for _, player in Players:GetPlayers() do
		local list = effectsFor(player)
		if #list > 0 and runs[player.UserId] then
			runs[player.UserId].tainted = true
		end
		effectsRemote:FireClient(player, list)
	end
end

local function setMuted(player, muted)
	local channels = TextChatService:FindFirstChild("TextChannels")
	for _, channel in channels and channels:GetChildren() or {} do
		local source = channel:FindFirstChild(player.Name)
		if source and source:IsA("TextSource") then
			source.CanSend = not muted
		end
	end
end

-- one change to a saved profile; safe to apply twice
local function editProfile(profile, op, value)
	if op == "mute" then
		profile.muted = value
	elseif op == "ban" then
		profile.banned = value
	elseif op == "delete_time" then
		profile.stats.best, profile.weekBest, profile.mapBest, profile.weekBests = 0, 0, {}, nil
	elseif op == "gift" or op == "ungift" then
		local index = table.find(profile.gifts, value)
		if index then
			table.remove(profile.gifts, index)
		end
		if op == "gift" then
			table.insert(profile.gifts, value)
		else -- take it off if they are wearing it
			for _, kind in { "color", "hat", "trail" } do
				if profile[kind] == value then
					profile[kind] = kind == "color" and "blue" or "none"
				end
			end
		end
	end
end

-- if that player is in this server, change what's in memory too
local function applyToPlayer(userId, op, value)
	local player = Players:GetPlayerByUserId(userId)
	if not player then
		return
	end
	editProfile(getProfile(player), op, value)
	save(userId)
	if op == "ban" and value then
		player:Kick("You have been banned from this game.")
		return
	elseif op == "mute" then
		setMuted(player, value)
	end
	refresh(player)
end

-- Runs in every server. Messages come from admins in any server.
local function apply(message)
	if message.type == "effect" then
		table.insert(effects, { id = message.id, kind = message.kind, target = message.target, ends = message.ends })
		pushEffects()
	elseif message.type == "clear" then
		table.clear(effects)
		world.doubleUntil = 0
		pushEffects()
	elseif message.type == "double" then
		world.doubleUntil = message.ends
		pushEffects()
	elseif message.type == "profile" then
		applyToPlayer(message.userId, message.op, message.value)
	elseif message.type == "announce" then
		announceRemote:FireAllClients(message.data)
	elseif message.type == "reset" then
		world.epoch = message.epoch
		table.clear(boardCache)
		for _, player in Players:GetPlayers() do
			local profile = getProfile(player)
			profile.stats.best, profile.mapBest, profile.weekBests, profile.epoch = 0, {}, nil, world.epoch
			refresh(player)
		end
	end
end

local SERVER_ID = HttpService:GenerateGUID(false)

local function broadcast(message)
	apply(message) -- this server, right away
	message.origin = SERVER_ID
	task.spawn(pcall, function() -- every other server (fails until the game is published)
		MessagingService:PublishAsync("admin", message)
	end)
end

task.spawn(function()
	pcall(function()
		MessagingService:SubscribeAsync("admin", function(received)
			if received.Data.origin ~= SERVER_ID then
				apply(received.Data)
			end
		end)
	end)
end)

-- Roblox requires all player-written text to be filtered before others see it
local function filtered(text, fromId, toId)
	local ok, result = pcall(function()
		local object = TextService:FilterStringAsync(text, fromId)
		if toId then
			return object:GetNonChatStringForUserAsync(toId)
		end
		return object:GetNonChatStringForBroadcastAsync()
	end)
	return ok and result or nil
end

---------- player requests ----------
getRemote.OnServerInvoke = view

equipRemote.OnServerInvoke = function(player, kind, itemId)
	local profile = getProfile(player)
	if type(kind) == "string" and Cosmetics.sets[kind] then
		local it = Cosmetics.find(kind, itemId)
		if it.id == itemId and (isAdmin(player) or Cosmetics.isUnlocked(it, profile.stats, view(player).gifts)) then
			profile[kind] = itemId
			table.clear(boardCache)
		end
	end
	return view(player)
end

-- Versus.server.luau tells us who won a Last Cube Standing match
local wonMatch = Instance.new("BindableEvent")
wonMatch.Name = "VersusWon"
wonMatch.Parent = ServerStorage
wonMatch.Event:Connect(function(player)
	if player.Parent then
		local stats = getProfile(player).stats
		stats.wins = (stats.wins or 0) + 1
		save(player.UserId)
		refresh(player)
	end
end)

tutorialRemote.OnServerEvent:Connect(function(player)
	getProfile(player).tutorial = true
	save(player.UserId)
end)

startRemote.OnServerEvent:Connect(function(player, mapId)
	local map = Maps.get(mapId)
	if not isAdmin(player) and getProfile(player).stats.best < map.need then
		map = Maps.list[1]
	end
	runs[player.UserId] = { started = os.clock(), tainted = #effectsFor(player) > 0, map = map.id }
end)

local function whole(n, limit)
	if type(n) ~= "number" or n ~= n then
		return 0
	end
	return math.clamp(math.floor(n), 0, math.floor(limit))
end

endRemote.OnServerInvoke = function(player, seconds, jumps, close, moves)
	local id = player.UserId
	local profile = getProfile(player)
	local run = runs[id]
	runs[id] = nil
	-- a run can't be longer than the time since the server saw it start, and trolled runs don't count
	if not run or run.tainted or type(seconds) ~= "number" or seconds ~= seconds or seconds < 0
		or seconds > os.clock() - run.started + 2 then
		return view(player), 0
	end

	local stats = profile.stats
	local map = run.map
	profile.mapBest = profile.mapBest or {}
	local newBest = seconds > (profile.mapBest[map] or 0)
	stats.runs += 1
	stats.total += seconds
	stats.jumps += whole(jumps, seconds * 4 + 5)
	stats.close += whole(close, seconds * 6 + 5)

	moves = type(moves) == "table" and moves or {}
	local dashes = whole(moves.dashes, seconds * 8 + 5)
	local slams = whole(moves.slams, seconds * 3 + 5)
	-- daily streak: days in a row with at least one run
	local day = Challenges.day()
	if profile.lastDay ~= day then
		profile.streak = profile.lastDay == day - 1 and (profile.streak or 0) + 1 or 1
		profile.lastDay = day
		stats.streak = math.max(stats.streak or 0, profile.streak)
		if profile.streak == 2 then
			streakShield[id] = true
		end
	end

	local finished = Challenges.add(profile, {
		seconds = seconds, runs = 1,
		jumps = whole(jumps, seconds * 4 + 5), close = whole(close, seconds * 6 + 5),
		dashes = dashes, slams = slams, perfects = whole(moves.perfects, dashes),
		nodash = dashes == 0 and seconds or 0,
		noslam = slams == 0 and seconds or 0,
		nojump = whole(jumps, seconds * 4 + 5) == 0 and seconds or 0,
	})
	if newBest then
		profile.mapBest[map] = math.floor(seconds * 100) / 100
		stats.best = math.max(stats.best, profile.mapBest[map])
		pcall(function()
			allStore(map):SetAsync(tostring(id), math.floor(seconds * 100))
		end)
	end

	local week = weekName("city")
	if profile.week ~= week or not profile.weekBests then
		profile.weekBests = { city = profile.week == week and profile.weekBest or 0 }
		profile.week = week
	end
	if seconds > (profile.weekBests[map] or 0) then
		profile.weekBests[map] = math.floor(seconds * 100) / 100
		pcall(function()
			weekStore(map):SetAsync(tostring(id), math.floor(seconds * 100))
		end)
		boardCache[weekName(map)] = nil
	end

	local rank = 0
	for place, row in topRows(map, newBest) do
		if row.userId == id then
			rank = place
		end
	end
	if map == "city" and rank > 0 and (stats.bestRank == 0 or rank < stats.bestRank) then -- rank rewards are city only
		stats.bestRank = rank
	end
	task.spawn(save, id)
	return view(player), rank, finished
end

boardRemote.OnServerInvoke = function(player, kind, mapId)
	local map = Maps.get(mapId).id
	if kind == "week" then
		return weekRows(map), secondsToReset()
	elseif kind == "friends" then
		return friendRows(player.UserId, map)
	end
	return topRows(map, false)
end

-- the admin's run, shown to everyone else in this server
framesRemote.OnServerEvent:Connect(function(player, frame)
	if not isAdmin(player) then
		return
	end
	local profile = getProfile(player)
	local host = { name = player.DisplayName, color = profile.color, hat = profile.hat, trail = profile.trail }
	for _, other in Players:GetPlayers() do
		if other ~= player then
			framesRemote:FireClient(other, frame, host)
		end
	end
end)

---------- admin requests ----------
---------- who is online, across every server ----------
local ONLINE_FOR = 90 -- seconds an entry lasts unless its server refreshes it
local onlineMap
pcall(function()
	onlineMap = MemoryStoreService:GetSortedMap("online_v1")
end)

local function describe(player)
	local profile = getProfile(player)
	return {
		userId = player.UserId, name = player.Name, best = profile.stats.best,
		muted = profile.muted, playing = runs[player.UserId] ~= nil,
	}
end

task.spawn(function()
	while true do
		for _, player in Players:GetPlayers() do
			pcall(function()
				onlineMap:SetAsync(tostring(player.UserId), describe(player), ONLINE_FOR)
			end)
		end
		task.wait(30)
	end
end)

Players.PlayerRemoving:Connect(function(player)
	pcall(function()
		onlineMap:RemoveAsync(tostring(player.UserId))
	end)
end)

playersRemote.OnServerInvoke = function(admin)
	if not isAdmin(admin) then
		return {}
	end
	local list, here = {}, {}
	for _, player in Players:GetPlayers() do -- this server, up to the second
		here[player.UserId] = true
		local entry = describe(player)
		entry.here = true
		table.insert(list, entry)
	end
	pcall(function() -- everyone else
		local after
		for _ = 1, 5 do
			local items = onlineMap:GetRangeAsync(Enum.SortDirection.Ascending, 200, after)
			for _, item in items do
				if not here[item.value.userId] then
					table.insert(list, item.value)
				end
			end
			if #items < 200 then
				break
			end
			after = { key = items[#items].key }
		end
	end)
	return list
end

local function change(userId, op, value)
	if not Players:GetPlayerByUserId(userId) then -- offline, or in another server
		pcall(function()
			profileStore:UpdateAsync(tostring(userId), function(saved)
				saved = saved and fillIn(saved) or defaults()
				editProfile(saved, op, value)
				return saved
			end)
		end)
	end
	broadcast({ type = "profile", userId = userId, op = op, value = value })
end

local function removeTime(userId)
	for _, map in Maps.list do
		pcall(function()
			allStore(map.id):RemoveAsync(tostring(userId))
		end)
		pcall(function()
			weekStore(map.id):RemoveAsync(tostring(userId))
		end)
	end
	change(userId, "delete_time")
	table.clear(boardCache)
end

local function usernameOf(userId)
	local ok, name = pcall(Players.GetNameFromUserIdAsync, Players, userId)
	return ok and name or nil
end

adminRemote.OnServerInvoke = function(admin, action, target, value)
	if not isAdmin(admin) then
		return "Not allowed."
	end
	local targetId = type(target) == "number" and target or nil
	local mine = getProfile(admin)

	if action == "find" and type(value) == "string" then -- look up anyone by username
		local ok, userId = pcall(Players.GetUserIdFromNameAsync, Players, value)
		if not ok then
			return "No Roblox user has that name."
		end
		return "Found.", userId, usernameOf(userId) or value
	elseif action == "effect" and type(value) == "table" then
		broadcast({
			type = "effect", id = HttpService:GenerateGUID(false), kind = tostring(value.kind), target = targetId,
			ends = os.time() + math.clamp(tonumber(value.seconds) or 30, 1, 3600),
		})
	elseif action == "double" then
		world.doubleUntil = os.time() + 3600
		saveWorld()
		broadcast({ type = "double", ends = world.doubleUntil })
	elseif action == "clear" then
		world.doubleUntil = 0
		saveWorld()
		broadcast({ type = "clear" })
	elseif action == "broadcast" and type(value) == "string" then
		local clean = filtered(string.sub(value, 1, 120), admin.UserId)
		if not clean then
			return "The message could not be filtered, so it was not sent."
		end
		broadcast({ type = "announce", data = {
			kind = "broadcast", from = admin.DisplayName, text = clean, color = mine.color, hat = mine.hat,
		} })
	elseif action == "reset_board" then
		world.epoch += 1
		saveWorld()
		for _, map in Maps.list do
			pcall(function()
				local store = allStore(map.id)
				for _ = 1, 10 do
					local page = store:GetSortedAsync(false, 100):GetCurrentPage()
					if #page == 0 then
						break
					end
					for _, entry in page do
						store:RemoveAsync(entry.key)
					end
				end
			end)
		end
		table.clear(boardCache)
		broadcast({ type = "reset", epoch = world.epoch })
	elseif action == "unban" and type(value) == "string" then
		local ok, userId = pcall(Players.GetUserIdFromNameAsync, Players, value)
		if not ok then
			return "No Roblox user has that name."
		end
		change(userId, "ban", false)
	elseif not targetId then
		return "Pick a player or type a username first."
	elseif action == "shoutout" then
		local name = usernameOf(targetId)
		if not name then
			return "Could not find that player's name."
		end
		broadcast({ type = "announce", data = { kind = "shoutout", from = admin.DisplayName, text = name } })
		return "Shoutout sent to everyone."
	elseif action == "delete_time" then
		removeTime(targetId)
	elseif (action == "gift" or action == "ungift") and table.find(Cosmetics.gifts, value) then
		change(targetId, action, value)
	elseif isAdminId(targetId) then
		return "You can't do that to yourself."
	elseif action == "mute" or action == "unmute" then
		change(targetId, "mute", action == "mute")
	elseif action == "ban" then
		removeTime(targetId)
		change(targetId, "ban", true)
	else
		return "Unknown action."
	end
	return "Done."
end

---------- joining and leaving ----------
local function joined(player)
	local profile = getProfile(player)
	if profile.banned then
		player:Kick("You have been banned from this game.")
		return
	end
	task.wait(1)
	if player.Parent then
		if profile.muted then
			setMuted(player, true)
		end
		effectsRemote:FireClient(player, effectsFor(player))
	end
end
Players.PlayerAdded:Connect(joined)
for _, player in Players:GetPlayers() do
	task.spawn(joined, player)
end

Players.PlayerRemoving:Connect(function(player)
	local id = player.UserId
	save(id)
	profiles[id], loaded[id], runs[id], streakShield[id] = nil, nil, nil, nil
end)

game:BindToClose(function()
	for userId in profiles do
		save(userId)
	end
end)
