-- Last Cube Standing, on this player's screen: waiting for a match, the other cubes, and who won.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Art = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Art"))
local UI = require(script.Parent.UI)

local rgb = Color3.fromRGB

local Versus = {}
Versus.__index = Versus

-- game: stage, width, menu (the menu screen), screen(name, dim), setState(name), getState(),
-- color() (this player's cube color), start(seed), finished()
function Versus.new(game_)
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Versus")
	local self = setmetatable({ game = game_, remote = remote, ghosts = {}, waiting = false, match = false, left = 0, send = 0 }, Versus)
	local W = game_.width

	self.menuButton = UI.button(game_.menu, "⚔️ VERSUS", 612, 323, 150, 48, function()
		self:join()
	end, 15)

	local waitScreen = game_.screen("queue", 0.15)
	UI.label(waitScreen, "⚔️ LAST CUBE STANDING", 0, 130, W, 50, 34)
	UI.label(waitScreen, "2 to 8 players, same lasers for everyone. The last one alive wins.", 0, 190, W, 24, 15, UI.muted)
	self.status = UI.label(waitScreen, "", 0, 244, W, 70, 24)
	UI.button(waitScreen, "Cancel", 390, 350, 180, 48, function()
		self:quit()
	end)

	local result = game_.screen("versus", 0.18)
	self.title = UI.label(result, "", 0, 140, W, 60, 46)
	self.note = UI.label(result, "", 0, 220, W, 50, 20)
	self.again = UI.button(result, "PLAY VERSUS AGAIN", 340, 310, 280, 58, function()
		self:join()
	end)
	UI.button(result, "Menu", 390, 384, 180, 44, function()
		self:quit()
	end)

	self.counter = UI.label(game_.stage, "", 0, 86, W, 22, 18, rgb(255, 255, 255))
	self.counter.ZIndex = 8
	self.counter.TextStrokeTransparency = 0.3
	self.counter.Visible = false

	remote.OnClientEvent:Connect(function(what, ...)
		self:hear(what, ...)
	end)
	return self
end

function Versus:join()
	self:clear()
	self.waiting = true
	self.status.Text = "Searching for players..."
	self.game.setState("queue")
	self.remote:FireServer("join", self.game.color())
end

function Versus:quit()
	self.waiting = false
	self:clear()
	self.remote:FireServer("leave")
	self.game.setState("menu")
end

function Versus:clear()
	self.match = false
	for _, ghost in self.ghosts do
		ghost.cube:Destroy()
	end
	table.clear(self.ghosts)
end

function Versus:ghost(info)
	local cube = UI.frame(self.game.stage, -100, -100, 34, 34, Art.fill(info.color, 0), 6)
	cube.AnchorPoint = Vector2.new(0.5, 0.5)
	cube.BackgroundTransparency = 0.35
	cube.Visible = false
	UI.corner(cube, 6)
	for _, x in { 7, 21 } do
		local eye = UI.frame(cube, x, 9, 7, 9, rgb(10, 14, 40), 7)
		UI.corner(eye, 3)
	end
	local name = UI.label(cube, info.name, -50, -20, 134, 16, 13, rgb(255, 255, 255))
	name.TextStrokeTransparency = 0.3
	return { cube = cube, color = info.color }
end

function Versus:hear(what, ...)
	if what == "queue" then
		local count, seconds, busy = ...
		self.menuButton.Text = count > 0 and `⚔️ VERSUS\n{count} waiting!` or "⚔️ VERSUS"
		if self.waiting then
			if count < 2 then
				self.status.Text = `Searching for players...  {count}/8`
			elseif busy then
				self.status.Text = `{count}/8 ready. Waiting for the match now playing to end...`
			else
				self.status.Text = `{count}/8 players!\nStarting in {seconds or 15}...`
			end
		end
	elseif what == "start" then
		local seed, list = ...
		if not self.waiting then
			self.remote:FireServer("leave")
			return
		end
		self.waiting = false
		self:clear()
		self.match, self.left, self.total = true, #list, #list
		self.title.Text = ""
		local me = game:GetService("Players").LocalPlayer.UserId
		for _, info in list do
			if info.id ~= me then
				self.ghosts[info.id] = self:ghost(info)
			end
		end
		self.game.start(seed)
	elseif not self.match then
		return
	elseif what == "pos" then
		local id, x, y = ...
		local ghost = self.ghosts[id]
		if ghost then
			ghost.x, ghost.y = x, y
		end
	elseif what == "out" then
		local id, left = ...
		self.left = left
		if self.ghosts[id] then
			self.ghosts[id].cube:Destroy()
			self.ghosts[id] = nil
		end
		if self.dead then
			self.note.Text = `{left} cubes still going. Waiting for a winner...`
		end
	elseif what == "end" then
		local winner, won = ...
		self:clear()
		self.title.Text = won and "🏆 YOU WIN! 🏆" or "ZAPPED"
		self.title.TextColor3 = won and rgb(255, 212, 94) or rgb(255, 68, 89)
		self.note.Text = won and "Last cube standing!" or `{winner} won the match.`
		self.again.Visible = true
		self.dead = false
		self.game.finished()
		if won then
			task.spawn(self.game.reward)
		end
	end
end

-- a new match is starting on this screen
-- adds a line under the result
function Versus:addNote(text)
	self.note.Text ..= "\n" .. text
end

function Versus:begin()
	self.dead = false
end

-- this player's cube just got hit
function Versus:died()
	if not self.match then
		return
	end
	self.dead = true
	self.title.Text = "ZAPPED"
	self.title.TextColor3 = rgb(255, 68, 89)
	self.note.Text = "Waiting for a winner..."
	self.again.Visible = false
	self.remote:FireServer("dead")
end

-- every frame: tell the others where we are, and move their cubes
function Versus:update(dt, body)
	local state = self.game.getState()
	local playing = self.match and (state == "play" or state == "dying")
	self.counter.Visible = playing == true
	if playing then
		self.counter.Text = `⚔️ {self.left} of {self.total} cubes left`
		self.send -= dt
		if state == "play" and not body.dead and self.send <= 0 then
			self.send = 1 / 12
			self.remote:FireServer("pos", math.round(body.x), math.round(body.y))
		end
	end
	for _, ghost in self.ghosts do
		ghost.cube.Visible = playing == true and ghost.x ~= nil
		if ghost.x then
			-- glide towards the latest spot we heard about
			local k = math.min(1, dt * 18)
			ghost.sx = ghost.sx and ghost.sx + (ghost.x - ghost.sx) * k or ghost.x
			ghost.sy = ghost.sy and ghost.sy + (ghost.y - ghost.sy) * k or ghost.y
			ghost.cube.Position = UDim2.fromOffset(ghost.sx, ghost.sy)
		end
	end
end

return Versus
