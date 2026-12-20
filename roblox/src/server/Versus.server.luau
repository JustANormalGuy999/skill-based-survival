-- Last Cube Standing: players who want a match wait in a queue. Two can start one, up to eight can join.
-- Everyone gets the same lasers (from one seed), and the last cube alive wins.
-- Matches are between players in the same server.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Cosmetics = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Cosmetics"))

local MIN, MAX = 2, 8
local WAIT, FULL_WAIT = 15, 3 -- seconds to let more join once two are waiting, and once it is full
local QUIET = 8 -- someone we haven't heard from this long is out

local remote = Instance.new("RemoteEvent")
remote.Name = "Versus"
remote.Parent = ReplicatedStorage:WaitForChild("Remotes")

local won = ServerStorage:WaitForChild("VersusWon")
local queue, colors = {}, {}
local startAt, match = nil, nil

local function tellQueue()
	local seconds = startAt and math.max(0, math.ceil(startAt - os.clock()))
	for _, player in Players:GetPlayers() do
		remote:FireClient(player, "queue", #queue, seconds, match ~= nil)
	end
end

local function tellMatch(players, ...)
	for _, player in players do
		if player.Parent then
			remote:FireClient(player, ...)
		end
	end
end

local function out(player)
	if not match or not match.alive[player] then
		return
	end
	match.alive[player] = nil
	match.count -= 1
	tellMatch(match.players, "out", player.UserId, match.count)
	if match.count <= 1 then
		local winner = next(match.alive) or player
		-- a win only counts if the match really got going
		if os.clock() - match.began > 8 and winner.Parent then
			won:Fire(winner)
		end
		for _, other in match.players do
			if other.Parent then
				remote:FireClient(other, "end", winner.DisplayName, other == winner)
			end
		end
		match = nil
		tellQueue()
	end
end

local function leave(player)
	local i = table.find(queue, player)
	if i then
		table.remove(queue, i)
		tellQueue()
	end
	if match then
		out(player)
		if match then
			local at = table.find(match.players, player)
			if at then
				table.remove(match.players, at)
			end
		end
	end
end

local function begin()
	local players = {}
	while #queue > 0 and #players < MAX do
		table.insert(players, table.remove(queue, 1))
	end
	startAt = nil
	match = { players = players, alive = {}, count = #players, seen = {}, began = os.clock() }
	local seed = math.random(1, 2 ^ 30)
	local list = {}
	for _, player in players do
		match.alive[player] = true
		match.seen[player] = os.clock() + 4 -- the countdown
		table.insert(list, { id = player.UserId, name = player.DisplayName, color = colors[player] })
	end
	tellMatch(players, "start", seed, list)
	tellQueue()
end

remote.OnServerEvent:Connect(function(player, what, a, b)
	if what == "join" then
		if table.find(queue, player) or (match and match.alive[player]) then
			return
		end
		colors[player] = type(a) == "string" and Cosmetics.find("color", a).id or "blue"
		table.insert(queue, player)
		tellQueue()
	elseif what == "leave" then
		leave(player)
	elseif what == "dead" then
		out(player)
	elseif what == "pos" and match and match.alive[player] then
		if type(a) ~= "number" or type(b) ~= "number" or a ~= a or b ~= b then
			return
		end
		local now = os.clock()
		if now - match.seen[player] < 0.05 then
			return
		end
		match.seen[player] = now
		for _, other in match.players do
			if other ~= player and other.Parent then
				remote:FireClient(other, "pos", player.UserId, a, b)
			end
		end
	end
end)

Players.PlayerRemoving:Connect(function(player)
	leave(player)
	colors[player] = nil
end)

while true do
	task.wait(0.5)
	if match then
		for _, player in table.clone(match.players) do
			if match and match.alive[player] and os.clock() - match.seen[player] > QUIET then
				out(player)
			end
		end
	elseif #queue >= MIN then
		startAt = startAt or os.clock() + WAIT
		if #queue >= MAX then
			startAt = math.min(startAt, os.clock() + FULL_WAIT)
		end
		if os.clock() >= startAt then
			begin()
		else
			tellQueue()
		end
	elseif startAt then
		startAt = nil
		tellQueue()
	end
end
