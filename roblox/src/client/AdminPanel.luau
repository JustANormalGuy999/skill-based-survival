-- The admin screen: trolling, players, gifts and messages.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UI = require(script.Parent.UI)

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local rgb = Color3.fromRGB

local TROLLS = {
	{ "fast", "2x laser speed" }, { "halfspeed", "Half movement" }, { "nodash", "Disable dash" }, { "nolasers", "Delete lasers" },
	{ "endrun", "End runs" }, { "lowgrav", "Low gravity" }, { "bouncy", "Super bounce" }, { "flip", "Flip controls" },
	{ "upsidedown", "Upside down" }, { "blackout", "Blackout" }, { "fake", "Fake lasers" }, { "tiny", "Tiny square" },
	{ "giant", "Giant square" }, { "disco", "Disco" },
}
local GIFTS = {
	{ "wings", "Golden Wings" }, { "jester", "Jester Hat" }, { "vip", "VIP Shades" },
	{ "tiara", "Diamond Tiara" }, { "galaxy", "Galaxy color" }, { "confetti", "Confetti trail" },
}
local DURATIONS = { 10, 30, 60, 300 }

local AdminPanel = {}
AdminPanel.inbox = {} -- private messages sent to the admin
AdminPanel.chat = {} -- chat from every server, since you joined
local onChat

remotes:WaitForChild("ChatLog").OnClientEvent:Connect(function(message)
	table.insert(AdminPanel.chat, message)
	if #AdminPanel.chat > 100 then
		table.remove(AdminPanel.chat, 1)
	end
	if onChat then
		onChat()
	end
end)

-- screen: the admin Frame. context: { back, isSharing, setSharing }
function AdminPanel.build(screen, context)
	UI.label(screen, "ADMIN PANEL", 330, 16, 300, 40, 32)
	UI.button(screen, "Back", 830, 16, 100, 40, context.back)
	local note = UI.label(screen, "", 30, 108, 660, 22, 14, UI.muted)
	local body = UI.scroll(screen, 30, 136, 660, 448)
	local search = UI.input(screen, "Any username + Enter", 710, 108, 206, 34)
	search.TextSize = 13
	local side = UI.scroll(screen, 710, 148, 220, 436)
	UI.make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, side)

	local target, targetName, tab, duration, players = nil, "Everyone", "troll", 2, {}
	local found -- someone looked up by name
	local log
	local render

	local function act(action, value, who)
		note.Text = "..."
		note.Text = remotes.Admin:InvokeServer(action, who or target, value)
		render()
	end

	local function renderTargets()
		for _, child in side:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		local function choice(order, text, userId, name)
			local b = UI.button(side, text, 0, 0, 206, 40, function()
				target, targetName = userId, name
				renderTargets()
			end, 13)
			b.LayoutOrder = order
			if userId == target then
				b.BackgroundColor3 = UI.primary
			end
		end
		choice(0, "Target: Everyone", nil, "Everyone")
		if found then
			choice(1, `{found.name} (by name)`, found.userId, found.name)
		end
		local filter = string.lower(search.Text)
		local shown = 0
		for i, p in players do
			if shown < 100 and (filter == "" or string.find(string.lower(p.name), filter, 1, true)) then
				shown += 1
				choice(i + 1, `{p.name}{p.playing and " (playing)" or ""}{p.muted and " (muted)" or ""}`, p.userId, p.name)
			end
		end
	end

	search:GetPropertyChangedSignal("Text"):Connect(renderTargets)
	search.FocusLost:Connect(function(enter)
		if not enter or search.Text == "" then
			return
		end
		note.Text = "Looking..."
		local result, userId, name = remotes.Admin:InvokeServer("find", nil, search.Text)
		if userId then
			found = { userId = userId, name = name }
			target, targetName = userId, name
			search.Text = ""
			note.Text = `Target: {name}`
		else
			note.Text = result
		end
		renderTargets()
	end)

	local function renderLog()
		if not log or not log.Parent then
			return
		end
		log:ClearAllChildren()
		local rows = 0
		local function line(text, color)
			local label = UI.label(log, text, 0, rows * 36, 640, 34, 13, color)
			label.TextXAlignment = Enum.TextXAlignment.Left
			rows += 1
		end
		for i = #AdminPanel.inbox, 1, -1 do
			local m = AdminPanel.inbox[i]
			line(`PRIVATE  {m.from}: {m.text}`, rgb(255, 212, 94))
		end
		for i = #AdminPanel.chat, 1, -1 do
			local m = AdminPanel.chat[i]
			line(`{m.from}: {m.text}`)
		end
		if rows == 0 then
			line("Nothing yet. Chat from every server shows up here.", UI.muted)
		end
	end
	onChat = function()
		if tab == "chat" then
			renderLog()
		end
	end

	local function grid(items)
		for i, entry in items do
			local x, y = (i - 1) % 3 * 216, math.floor((i - 1) / 3) * 50
			local b = UI.button(body, entry[1], x, y, 208, 42, entry[2], 15)
			if entry[3] then
				b.BackgroundColor3 = rgb(120, 22, 45)
			end
		end
		return math.ceil(#items / 3) * 50
	end

	-- destructive actions need a second click
	local function sure(label, run)
		local armed = 0
		local entry
		entry = { label, function()
			if os.clock() - armed < 4 then
				run()
			else
				armed = os.clock()
				note.Text = "Click again to confirm: " .. label
			end
		end, true }
		return entry
	end

	render = function()
		body:ClearAllChildren()
		players = remotes.AdminPlayers:InvokeServer()
		renderTargets()
		if tab == "troll" then
			local items = {
				{ `Lasts: {DURATIONS[duration]}s (change)`, function()
					duration = duration % #DURATIONS + 1
					render()
				end },
			}
			for _, troll in TROLLS do
				table.insert(items, { troll[2], function()
					act("effect", { kind = troll[1], seconds = troll[1] == "endrun" and 5 or DURATIONS[duration] })
				end })
			end
			table.insert(items, { context.isSharing() and "Stop making them watch" or "MAKE EVERYONE WATCH ME", function()
				context.setSharing(not context.isSharing())
				render()
			end })
			table.insert(items, sure("EVENT: Double Laser Hour", function()
				act("double")
			end))
			table.insert(items, { "Stop all effects", function()
				act("clear")
			end, true })
			grid(items)
		elseif tab == "players" then
			local height = grid({
				{ "Shoutout", function() act("shoutout") end },
				{ "Mute", function() act("mute") end },
				{ "Unmute", function() act("unmute") end },
				sure("Delete their time", function() act("delete_time") end),
				sure("Ban", function() act("ban") end),
				sure("RESET LEADERBOARD", function() act("reset_board") end),
			})
			local name = UI.input(body, "Roblox username to unban", 0, height + 8, 424, 40)
			UI.button(body, "Unban", 432, height + 8, 208, 40, function()
				act("unban", name.Text)
			end)
			UI.label(body, `{#players} online across all servers`, 0, height + 56, 640, 22, 15).TextXAlignment = Enum.TextXAlignment.Left
			for i, p in players do
				if i > 100 then
					break
				end
				local row = string.format("%s  -  best %.2fs  -  %s  -  %s", p.name, p.best,
					p.playing and "playing" or "in menu", p.here and "your server" or "another server")
				UI.label(body, row, 0, height + 56 + i * 24, 640, 22, 14).TextXAlignment = Enum.TextXAlignment.Left
			end
		elseif tab == "gifts" then
			local items = {}
			for _, gift in GIFTS do
				table.insert(items, { "Give " .. gift[2], function() act("gift", gift[1]) end })
				table.insert(items, { "Take " .. gift[2], function() act("ungift", gift[1]) end })
			end
			grid(items)
		else
			local box = UI.input(body, "Type message here", 0, 0, 500, 40)
			UI.button(body, "Broadcast", 508, 0, 132, 40, function()
				if box.Text ~= "" then
					act("broadcast", box.Text)
				end
			end)
			UI.label(body, "Chat from all servers (newest first)", 0, 48, 640, 22, 15)
			log = UI.scroll(body, 0, 76, 650, 364)
			renderLog()
		end
	end

	for i, entry in { { "troll", "Trolling" }, { "players", "Players" }, { "gifts", "Gifts" }, { "chat", "Chat" } } do
		UI.button(screen, entry[2], 30 + (i - 1) * 150, 62, 142, 38, function()
			tab = entry[1]
			note.Text = `Target: {targetName}`
			render()
		end)
	end

	return render
end

return AdminPanel
