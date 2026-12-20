-- The game, ported from the web version's game.js.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local StarterGui = game:GetService("StarterGui")

local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)
local Canvas = require(ReplicatedStorage.Shared.Canvas)
local Art = require(ReplicatedStorage.Shared.Art)
local UI = require(script.Parent.UI)
local AdminPanel = require(script.Parent.AdminPanel)
local Loading = require(script.Parent.Loading)
local Sounds = require(script.Parent.Sounds)
local World = require(script.Parent.World)
local Maps = require(ReplicatedStorage.Shared.Maps)
local Tutorial = require(script.Parent.Tutorial)
local Daily = require(script.Parent.Daily)
local Bot = require(script.Parent.Bot)
local Trail = require(script.Parent.Trail)
local Fireballs = require(script.Parent.Fireballs)
local BlackHole = require(script.Parent.BlackHole)
local Versus = require(script.Parent.Versus)
local Powerups = require(script.Parent.Powerups)
local NextUnlock = require(script.Parent.NextUnlock)
local StreakBadge = require(script.Parent.StreakBadge)
local remotes = ReplicatedStorage:WaitForChild("Remotes")

local player = Players.LocalPlayer
local rgb = Color3.fromRGB
local hex = Color3.fromHex
local make, corner, frame, label, button = UI.make, UI.corner, UI.frame, UI.label, UI.button
local random = Random.new()
local function rand(a, b)
	return random:NextNumber(a, b)
end

local W, H = 960, 600
-- Menus and platforms sit in a 960 wide middle. The arena stretches `pad` further on each side to fill the screen.
local EDGE = 600
local pad = 0
local BASE_SIZE = 34
local SIZE, HALF = BASE_SIZE, BASE_SIZE / 2
local GRAVITY, JUMP, SPEED = 2000, 760, 300
local DASH_SPEED, DASH_TIME, DASH_COOLDOWN, DASH_SAFE = 1000, 0.14, 0.8, 0.25
local BEAM, STRIKE = 34, 0.22
local SLAM_SPEED, SLAM_COOLDOWN, FLASH_TIME = 1600, 1.2, 0.25
-- HARD MODE: after this many seconds, four lasers at once. Every few seconds the lasers jump up a speed level.
local HARD = { at = 60, every = 0.55, warn = 0.4, level = 10, boost = 0.2, most = 4 }
function HARD.levelAt(seconds)
	return math.clamp((seconds - HARD.at) // HARD.level, 0, HARD.most)
end
local GROUND = { x = -EDGE - 20, y = 540, w = W + EDGE * 2 + 40 }

task.spawn(function()
	for _ = 1, 10 do
		local ok = pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.EmotesMenu, false)
		end)
		if ok then
			break
		end
		task.wait(1)
	end
end)

local loading = Loading.start(player:WaitForChild("PlayerGui"))
loading:step(0.1, "Joining the game")
if not game:IsLoaded() then
	game.Loaded:Wait()
end
loading:step(0.2, "Loading your save")
local profile = remotes.GetProfile:InvokeServer()
loading:assets(Sounds.instances(), 0.3, 0.6, "Loading sounds")
loading:step(0.65, "Building the arena")

---------- stage ----------
local gui = make("ScreenGui", {
	Name = "Game", IgnoreGuiInset = true, ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, player:WaitForChild("PlayerGui"))


local stage = make("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(W, H), BackgroundTransparency = 1, ZIndex = 2,
}, gui)
local scale = make("UIScale", {}, stage)

-- the map, then everything that moves
local world = World.new(gui, stage, W, H, EDGE, GROUND)
local PLATFORMS, SURFACES = world.platforms, world.surfaces
local mapId = "city" -- the one picked on the menu
world:load(mapId)

local function layer(z)
	local f = frame(stage, 0, 0, W, H, nil, z)
	f.BackgroundTransparency = 1
	return f
end
local warnLayer = layer(4)
local playLayer = layer(5)
local trailDraw = Trail.new(playLayer, 1)
local cubeHolder = frame(playLayer, 0, 0, 1, 1, nil, 3)
cubeHolder.BackgroundTransparency = 1
local cubeCanvas = Canvas.new(cubeHolder)
local glows = {}
for i = 1, 3 do
	local glow = frame(cubeHolder, 0, 0, 0, 0, nil, 0)
	glow.AnchorPoint = Vector2.new(0.5, 0.5)
	glow.BackgroundTransparency = 0.78 + i * 0.055
	make("UICorner", { CornerRadius = UDim.new(0.3, 0) }, glow)
	glows[i] = glow
end
local function drawCube(x, y, size, look, face)
	cubeHolder.Position = UDim2.fromOffset(math.round(x), math.round(y))
	local color = Art.fill(look.color, face.t or 0)
	for i, glow in glows do
		glow.Size = UDim2.fromOffset(size * (1 + i * 0.22), size * (1 + i * 0.22))
		glow.BackgroundColor3 = color
	end
	Art.drawAvatar(cubeCanvas, 0, 0, size, look, face)
end
local playCanvases = { trailDraw, cubeCanvas }

local function round(f)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, f)
	return f
end
local shadow = round(frame(playLayer, 0, 0, 0, 0, Color3.new(), 0))
shadow.AnchorPoint = Vector2.new(0.5, 0.5)

-- the shield and perfect dash effects are fixed to the cube, so they can't drift away from it
local function ring(z, color, thickness)
	local f = frame(cubeHolder, 0, 0, 0, 0, color, z)
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.BackgroundTransparency = 1
	f.Visible = false
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, f)
	local stroke = make("UIStroke", { Color = color, Thickness = thickness }, f)
	return f, stroke
end
local shield = ring(0, hex("#8ff0ff"), 3)
local burst, burstStroke = ring(2, Color3.new(1, 1, 1), 4)
local whiteout = frame(cubeHolder, 0, 0, 0, 0, Color3.new(1, 1, 1), 3)
whiteout.AnchorPoint = Vector2.new(0.5, 0.5)
corner(whiteout, 6)

-- the cooldown bars keep their own frames too
local function newBar(color)
	local back = frame(cubeHolder, 0, 0, 0, 4, rgb(0, 0, 30), 5)
	back.BackgroundTransparency = 0.4
	back.Visible = false
	local fill = frame(cubeHolder, 0, 0, 0, 4, color, 6)
	fill.Visible = false
	return { back = back, fill = fill }
end
local barFrames = { dash = newBar(hex("#8ff0ff")), slam = newBar(hex("#ffd83d")) }
local beamLayer = layer(6)
local powers = Powerups.new(stage, cubeHolder, W)
local fireballs = Fireballs.new(layer(6))
local blackHole = BlackHole.new(layer(4))
local front = Canvas.new(stage, 7)
local particleLayer = layer(7)
local shockwave, shockStroke -- only exists while a slam ring is spreading
local shockAge = 1
local function newShockwave(x, y)
	if shockwave then
		shockwave:Destroy()
	end
	shockwave = round(frame(particleLayer, x, y, 0, 0, nil, 1))
	shockwave.AnchorPoint = Vector2.new(0.5, 0.5)
	shockwave.BackgroundTransparency = 1
	shockStroke = make("UIStroke", { Color = hex("#d5e8ff"), Thickness = 3 }, shockwave)
	shockAge = 0
end

local timerLabel = label(stage, "0.00", 0, 14, W, 50, 46)
local bestLabel = label(stage, "", 0, 62, W, 20, 14, UI.muted)
local liveLabel = label(stage, "", 0, H - 36, W, 24, 18, rgb(255, 138, 152))
local eventLabel = label(stage, "", 14, 60, 260, 22, 16, rgb(255, 212, 94))
for _, text in { timerLabel, bestLabel, liveLabel, eventLabel } do
	text.ZIndex = 8
	text.TextStrokeColor3 = rgb(5, 12, 40)
	text.TextStrokeTransparency = 0.35
end
timerLabel.Font = Enum.Font.GothamBlack
local popup = label(stage, "", 0, 0, 240, 28, 20, hex("#fff3a8"))
popup.AnchorPoint = Vector2.new(0.5, 1)
popup.Font = Enum.Font.GothamBlack
popup.TextStrokeTransparency = 0.2
popup.ZIndex = 8
popup.Visible = false
local popupLeft = 0
local countLabel = label(stage, "", 0, 130, W, 100, 80, rgb(255, 68, 89))
countLabel.Font, countLabel.ZIndex, countLabel.TextStrokeTransparency = Enum.Font.GothamBlack, 8, 0.2
countLabel.Visible = false
eventLabel.TextXAlignment = Enum.TextXAlignment.Left

---------- state ----------
local state, returnTo = "menu", "menu"
local time_, clock, spawnIn, deathTimer, shake = 0, 0, 0, 0, 0
local lasers, trail, particles = {}, {}, {}
local body = { x = W / 2, y = GROUND.y - HALF, vy = 0, squash = 0, safe = 0, cooldown = 0, dead = false }
local jumps, close = 0, 0
local keys = { left = false, right = false, jump = false }
local effects, seenEnds, tainted = {}, {}, false
local function has(kind)
	return not (body and body.versus) and (effects[kind] or 0) > os.clock()
end
local sharing, shareIn = false, 0
local watched, watchedTrail, watchedAt, beforeWatch = nil, {}, 0, "menu"

local function clearParticles()
	for _, p in particles do
		p.frame:Destroy()
	end
	table.clear(particles)
end

local function emit(x, y, count, o)
	for _ = 1, count do
		if #particles >= 220 then
			return
		end
		local angle = o.angle and rand(o.angle[1], o.angle[2]) or rand(0, math.pi * 2)
		local speed = rand(o.speed * 0.3, o.speed)
		local size = rand(o.size * 0.6, o.size * 1.2)
		local piece = frame(particleLayer, x - size / 2, y - size / 2, size, size, o.color, 2)
		corner(piece, 2)
		table.insert(particles, {
			frame = piece, x = x, y = y, size = size, vx = math.cos(angle) * speed, vy = math.sin(angle) * speed - (o.lift or 0),
			gravity = o.gravity or 900, life = rand(o.life * 0.5, o.life),
		})
	end
end

local function dust(x, y, count)
	emit(x, y, count, { color = hex("#a9c8ff"), size = 5, speed = 150, angle = { -math.pi, 0 }, gravity = 300, life = 0.4 })
end

local function unlocked(it)
	-- the creator gets everything
	return profile.admin == true or Cosmetics.isUnlocked(it, profile.stats, profile.gifts)
end

---------- screens ----------
local screens = {}
local function screen(name, dim)
	local shade = make("Frame", {
		Position = UDim2.fromOffset(-EDGE, -300), Size = UDim2.fromOffset(W + EDGE * 2, H + 600),
		BackgroundColor3 = rgb(9, 28, 96), BackgroundTransparency = dim,
		BorderSizePixel = 0, Visible = false, ZIndex = 10,
	}, stage)
	screens[name] = shade
	local content = frame(shade, EDGE, 300, W, H)
	content.BackgroundTransparency = 1
	content.Name = "Content"
	return content
end

local pauseButton = button(stage, "II", W - 56, 14, 42, 42)
pauseButton.ZIndex = 9

local function releaseAll()
	keys.left, keys.right, keys.jump = false, false, false
end

local function setState(nextState)
	if nextState == "pause" and body and body.versus then
		return
	end
	local changed = state ~= nextState
	state = nextState
	for name, s in screens do
		s.Visible = name == nextState
		local content = s:FindFirstChild("Content")
		if changed and s.Visible and content then -- slide the menu up into place
			content.Position = UDim2.fromOffset(EDGE, 322)
			TweenService:Create(content, TweenInfo.new(0.22, Enum.EasingStyle.Quad), { Position = UDim2.fromOffset(EDGE, 300) }):Play()
		end
	end
	local playing = nextState == "play" or nextState == "dying" or nextState == "pause"
	if nextState == "menu" then
		Tutorial.stop()
	end
	timerLabel.Visible = (playing and not Tutorial.active) or nextState == "watch"
	bestLabel.Visible = playing and not Tutorial.active
	pauseButton.Visible = nextState == "play" and not (body and body.versus)
	liveLabel.Visible = nextState == "watch"
	if nextState ~= "play" then
		releaseAll()
	end
end

local function loadout(extra)
	local look = { color = profile.color, hat = profile.hat, trail = profile.trail }
	for key, value in extra or {} do
		look[key] = value
	end
	return look
end

-- a canvas of its own, for previews and leaderboard faces
local function picture(parent, x, y, w, h)
	local holder = frame(parent, x, y, w, h, nil, 5)
	holder.BackgroundTransparency = 1
	local c = Canvas.new(holder, 5)
	return c
end

---------- lasers ----------
local VERSUS_SPOTS = { { 160, 403 }, { 480, 283 }, { 800, 403 }, { 300, 523 }, { 660, 523 } }
local function spawnLaser(fake)
	local rng = body.rng -- in a match, everyone's is seeded the same
	local roll = rng:NextNumber()
	local kind = roll < 0.36 and "h" or roll < 0.7 and "v" or "d"
	local aimed = rng:NextNumber() < 0.75
	local x, y
	if body.versus then
		-- aimed at places people stand, not at any one player
		local spot = aimed and VERSUS_SPOTS[rng:NextInteger(1, #VERSUS_SPOTS)]
		x = spot and spot[1] + rng:NextNumber(-60, 60) or rng:NextNumber(110, 850)
		y = spot and spot[2] + rng:NextNumber(-20, 20) or rng:NextNumber(190, 520)
	else
		x = aimed and body.x + rng:NextNumber(-30, 30) or rng:NextNumber(110 - pad, 850 + pad)
		y = aimed and body.y + rng:NextNumber(-20, 20) or rng:NextNumber(190, 520)
	end
	local angle = kind == "h" and 0 or kind == "v" and math.pi / 2
		or (rng:NextNumber() < 0.5 and 1 or -1) * rng:NextNumber(0.6, 0.95)
	table.insert(lasers, {
		x = math.round(x), y = math.round(y), a = angle, age = 0, warn = time_ >= HARD.at and HARD.warn or math.max(0.4, 0.7 - time_ * 0.005),
		closest = math.huge, scored = false, fake = fake,
	})
end

-- Gap between the solid beam and the square exactly as drawn (rounded corners and squash included).
-- Below zero means they are touching.
local function clearance(l)
	local nx, ny = -math.sin(l.a), math.cos(l.a)
	local halfW, halfH = HALF * (1 + body.squash * 0.6), HALF * (1 - body.squash * 0.6)
	local radius = SIZE * 0.16
	local centreY = body.y + HALF - halfH -- squashing keeps the feet in place
	local distance = math.abs((body.x - l.x) * nx + (centreY - l.y) * ny)
	local reach = (halfW - radius) * math.abs(nx) + (halfH - radius) * math.abs(ny) + radius
	return distance - BEAM / 2 - reach
end

local views = {}

local function beam(parent, l, z, color)
	local f = frame(parent, 0, 0, 0, 0, color, z)
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromOffset(l.x, l.y)
	f.Rotation = math.deg(l.a)
	f.Visible = false
	return f
end

local function show(f, width, alpha)
	f.Size = UDim2.fromOffset(2800, width)
	f.BackgroundTransparency = 1 - alpha
	f.Visible = true
end

local function newView(l)
	local color = Maps.get(world.id).laser
	return {
		warnWide = beam(warnLayer, l, 1, color.warn),
		warnThin = beam(warnLayer, l, 2, color.thin),
		glow = beam(beamLayer, l, 1, color.glow),
		core = beam(beamLayer, l, 2, color.core),
		mid = beam(beamLayer, l, 3, color.mid),
		hot = beam(beamLayer, l, 4, Color3.new(1, 1, 1)),
	}
end

local function drawLasers(list)
	local seen = {}
	for _, l in list do
		local key = string.format("%.2f %.2f %.4f", l.x, l.y, l.a)
		seen[key] = true
		local v = views[key]
		if not v then
			v = newView(l)
			views[key] = v
		end
		if l.age < l.warn then
			local k = l.age / l.warn
			local on = math.sin(k * k * 36) > -0.2
			show(v.warnWide, BEAM, on and 0.5 or 0.22)
			show(v.warnThin, 3, on and 1 or 0.6)
		else
			v.warnWide.Visible, v.warnThin.Visible = false, false
			local w = BEAM * (1 - math.max(0, (l.age - l.warn - STRIKE) / 0.15))
			if w > 0 then
				show(v.glow, w + 18, 0.22)
				show(v.core, w, 1)
				show(v.mid, w * 0.55, 1)
				show(v.hot, w * 0.22, 1)
			else
				v.glow.Visible, v.core.Visible, v.mid.Visible, v.hot.Visible = false, false, false, false
			end
		end
	end
	for key, v in views do
		if not seen[key] then
			for _, f in v do
				f:Destroy()
			end
			views[key] = nil
		end
	end
end

local function faceOptions()
	local threat
	for i = #lasers, 1, -1 do
		if lasers[i].age < lasers[i].warn + STRIKE then
			threat = lasers[i]
			break
		end
	end
	local lx, ly = (body.vx or 0) / SPEED, body.vy / 700
	if threat then
		local nx, ny = -math.sin(threat.a), math.cos(threat.a)
		local side = (threat.x - body.x) * nx + (threat.y - body.y) * ny < 0 and -1 or 1
		lx, ly = nx * side, ny * side
	end
	local scared = false
	for _, l in lasers do
		if l.age < l.warn and clearance(l) < 0 then
			scared = true
		end
	end
	return {
		t = clock, lookX = math.clamp(lx, -1, 1), lookY = math.clamp(ly, -1, 1), blink = clock % 3.4 < 0.12,
		scared = scared, sx = 1 + body.squash * 0.6, sy = 1 - body.squash * 0.6,
	}
end

---------- run ----------
local startRun, finish
local versus -- Last Cube Standing
local versusBefore -- what was unlocked when the match began

startRun = function(seed) -- a seed means it is a versus match
	if seed then
		mapId = "city"
	end
	Tutorial.stop()
	tainted = false
	SIZE, HALF = BASE_SIZE, BASE_SIZE / 2
	time_, spawnIn, shake, jumps, close = 0, 0.5, 0, 0, 0
	table.clear(lasers)
	table.clear(trail)
	clearParticles()
	powers:reset()
	fireballs:reset()
	blackHole:reset()
	powers.armor = profile.shield == true -- the 2 day streak reward
	shockAge, popupLeft = 1, 0
	releaseAll()
	body = {
		x = W / 2, y = GROUND.y - HALF, vx = 0, vy = 0, grounded = true, coyote = 0, buffer = 0, squash = 0,
		dead = false, facing = 1, dashing = 0, safe = 0, cooldown = 0, slam = false, flash = 0, slamCooldown = 0, bars = {},
		moves = { dashes = 0, slams = 0, perfects = 0 }, -- counted for the daily challenges
		versus = seed ~= nil, rng = seed and Random.new(seed) or random,
	}
	if seed then -- same for everyone: no shields, and a countdown to start together
		powers.armor, body.countdown = false, 3
		versus:begin()
	end
	for code, k in { [Enum.KeyCode.A] = "left", [Enum.KeyCode.D] = "right", [Enum.KeyCode.Left] = "left", [Enum.KeyCode.Right] = "right" } do
		if UserInputService:IsKeyDown(code) then
			keys[k] = true
		end
	end
	world:load(mapId)
	bestLabel.Text = string.format("Best %.2fs", profile.mapBest[mapId] or 0)
	timerLabel.Text = "0.00"
	if not seed then
		remotes.StartRun:FireServer(mapId)
	end
	setState("play")
end

local function die()
	body.dead = true
	if body.versus then
		versus:died()
	end
	deathTimer = 0.9
	shake = 14
	local color = profile.color == "rainbow" and Color3.new(1, 1, 1) or Art.fill(profile.color, clock)
	emit(body.x, body.y, 40, { color = color, size = 8, speed = 400, lift = 150, life = 1 })
	emit(body.x, body.y, 14, { color = Color3.new(1, 1, 1), size = 5, speed = 520, gravity = 100, life = 0.45 })
	Sounds.play("die")
	setState("dying")
end

local function snapshot()
	local inRun = state == "play" or state == "dying"
	local beams = {}
	if inRun then
		for _, l in lasers do
			table.insert(beams, { x = l.x, y = l.y, a = l.a, age = l.age, warn = l.warn })
		end
	end
	return { map = world.id, hole = inRun and blackHole:snapshot() or nil, fireballs = inRun and fireballs:snapshot() or nil, inRun = inRun, x = body.x, y = body.y, size = SIZE, time = time_, dead = body.dead, face = faceOptions(), lasers = beams }
end

local function update(dt)
	clock += dt
	shareIn -= dt
	if sharing and shareIn <= 0 then
		shareIn = 1 / 16
		remotes.Frames:FireServer(snapshot())
	end
	shake = math.max(0, shake - dt * 30)
	for i = #particles, 1, -1 do
		local p = particles[i]
		p.x += p.vx * dt
		p.y += p.vy * dt
		p.vy += p.gravity * dt
		p.life -= dt
		if p.life <= 0 then
			p.frame:Destroy()
			table.remove(particles, i)
		else
			p.frame.Position = UDim2.fromOffset(p.x - p.size / 2, p.y - p.size / 2)
			p.frame.BackgroundTransparency = 1 - math.min(1, p.life / 0.25)
		end
	end

	shockAge += dt
	popupLeft -= dt
	if state == "dying" then
		deathTimer -= dt
		for _, l in lasers do
			l.age += dt
		end
		if deathTimer <= 0 then
			state = "ending"
			task.spawn(finish)
		end
		return
	end
	if state ~= "play" then
		return
	end

	for kind in effects do
		if has(kind) then
			tainted = true
		end
	end
	local size = BASE_SIZE * (has("tiny") and 0.55 or has("giant") and 1.8 or 1)
	if size ~= SIZE then
		body.y += (SIZE - size) / 2
		SIZE, HALF = size, size / 2
	end
	local laserRate = (has("fast") and 2 or 1) * (1 + HARD.levelAt(time_) * HARD.boost) * powers:rate()

	-- reaching HARD MODE stops the clock and clears the lasers for a countdown
	body.go = (body.go or 0) - dt
	if body.countdown then
		local before = math.ceil(body.countdown)
		body.countdown -= dt
		if body.countdown <= 0 then
			body.countdown, body.go, spawnIn = nil, 1, 0.2
			Sounds.fanfare()
		elseif math.ceil(body.countdown) ~= before then
			Sounds.play("warn", 1.3)
		end
	else
		time_ += dt
		if time_ >= HARD.at and not body.counted and not Tutorial.active then
			time_, body.counted, body.countdown, shake = HARD.at, true, 6, 14 -- one second of title, then 5 to 1
			table.clear(lasers)
			Sounds.fanfare()
		end
		if HARD.levelAt(time_) > HARD.levelAt(time_ - dt) then
			popup.Text = "SPEED UP!"
			popupLeft, shake = 0.8, 10
			Sounds.play("perfect", 0.7)
		end
	end

	local move = (keys.right and 1 or 0) - (keys.left and 1 or 0)
	local steer = has("flip") and -move or move
	if body.dashing <= 0 and steer ~= 0 then
		body.facing = steer
	end
	body.cooldown -= dt
	body.safe -= dt
	body.flash -= dt
	body.slamCooldown -= dt
	body.vx = body.dashing > 0 and body.facing * DASH_SPEED or steer * SPEED * (has("halfspeed") and 0.5 or 1)
	body.buffer -= dt
	body.coyote = body.grounded and 0.09 or body.coyote - dt
	if body.buffer > 0 and body.coyote > 0 then
		body.vy = -JUMP * (has("bouncy") and 1.3 or 1)
		body.buffer, body.coyote = 0, 0
		body.grounded = false
		body.squash = -0.2
		jumps += 1
		Sounds.play("jump", rand(0.95, 1.08))
		Tutorial.event("jump")
		dust(body.x, body.y + HALF, 6)
	end
	local fallSpeed = body.vy
	local g = ((body.vy < 0 and not keys.jump) and GRAVITY * 2.2 or GRAVITY) * (has("lowgrav") and 0.45 or 1)
	body.vy = math.min(body.vy + g * dt, 1100)
	if body.slam then
		body.vy = SLAM_SPEED
	end
	if body.dashing > 0 then
		body.dashing -= dt
		body.vy = 0
	end

	world:move(time_)
	if body.grounded and body.on and body.on.move then
		body.x += body.on.shift
	end

	local prevBottom = body.y + HALF
	-- the black hole: a slam or dash still beats it
	local rate = powers:rate()
	local edge = body.versus and 0 or pad
	local pullX, pullY, suck, under = BlackHole.tug(blackHole.hole, body.x, body.y, fallSpeed, dt * rate)
	if suck and not body.slam and body.dashing <= 0 then
		body.vy = suck
	end
	body.x = math.clamp(body.x + (body.vx + pullX * rate) * dt, HALF - edge, W + edge - HALF)
	body.y += (body.vy + (body.grounded and 0 or pullY * rate)) * dt
	local wasGrounded = body.grounded
	body.grounded = false
	for _, p in SURFACES do
		if body.x + HALF > p.x and body.x - HALF < p.x + p.w and body.vy >= 0 and prevBottom <= p.y + 0.5 and body.y + HALF >= p.y
			and not (under and p ~= GROUND and p.y < under) then
			body.y = p.y - HALF
			body.vy = 0
			body.grounded, body.on = true, p
			if not wasGrounded then
				body.squash = body.slam and 0.35 or 0.22
				dust(body.x, p.y, body.slam and 20 or 7)
				if body.slam then
					newShockwave(body.x, p.y)
					Sounds.play("thud")
				else
					Sounds.play("land", rand(0.9, 1.1))
				end
			end
			body.slam = false
		end
	end
	body.squash *= 0.001 ^ dt
	if move ~= 0 then
		Tutorial.event("move")
	end
	if body.dashing > 0 or body.slam then
		emit(body.x + rand(-HALF, HALF), body.y + rand(-HALF, HALF), 1, { color = hex("#bfefff"), size = 6, speed = 40, gravity = 0, life = 0.25 })
	end

	table.insert(trail, { body.x, body.y })
	if #trail > 30 then
		table.remove(trail, 1)
	end

	if not Tutorial.active and not body.countdown then
		local got = not body.versus and powers:update(dt, body, HALF, SURFACES)
		if got then
			popup.Text, popupLeft = got .. "!", 0.8
		end
	end

	spawnIn -= dt * laserRate
	local practice = Tutorial.update(dt)
	if practice then
		table.insert(lasers, {
			x = math.round(body.x), y = math.round(body.y), a = practice.kind == "h" and 0 or math.pi / 2,
			age = 0, warn = practice.warn, closest = math.huge, scored = false,
		})
		Sounds.play("warn")
	end
	if Tutorial.active then
		spawnIn = 1
	elseif has("nolasers") then
		table.clear(lasers)
	elseif body.countdown then
		spawnIn = 0.2
	elseif spawnIn <= 0 then
		spawnLaser()
		if has("double") then
			spawnLaser()
		end
		if has("fake") then
			spawnLaser(true)
			spawnLaser(true)
		end
		if time_ >= HARD.at then
			spawnLaser()
			spawnLaser()
			spawnLaser()
			spawnIn = HARD.every
		else
			if time_ > 8 and body.rng:NextNumber() < math.min(0.5, time_ / 80) then
				spawnLaser()
			end
			spawnIn = math.max(0.3, 0.9 * math.exp(-time_ / 40))
		end
		Sounds.play("warn", rand(0.95, 1.05))
	end
	for _, l in lasers do
		l.age += dt * laserRate
		if l.age < l.warn or l.fake then
			continue
		end
		if not l.fired then
			l.fired = true
			Sounds.play("fire", rand(0.9, 1.1))
			local dx, dy = math.cos(l.a), math.sin(l.a)
			for _ = 1, 5 do
				local along = rand(-420, 420)
				emit(l.x + dx * along, l.y + dy * along, 2, { color = Maps.get(mapId).laser.spark, size = 5, speed = 220, gravity = 500, life = 0.35 })
			end
		end
		if l.age < l.warn + STRIKE then
			if body.safe > 0 then
				-- perfect dash: going through a firing beam recharges the dash
				if not l.dodged and clearance(l) < 0 then
					l.dodged = true
					body.cooldown, body.flash = 0, FLASH_TIME
					body.chain = (time_ - (body.chainAt or -10) < 2) and body.chain + 1 or 1
					body.chainAt = time_
					popup.Text = body.chain > 1 and `PERFECT x{body.chain}` or "PERFECT!"
					popupLeft = 0.8
					body.moves.perfects += 1
					Sounds.play("perfect", 1 + math.min(body.chain - 1, 6) * 0.12)
					Tutorial.event("perfect")
				end
				continue
			end
			if l.dodged then -- you already dashed through this one, so it can't hurt you or use up a shield
				continue
			end
			local gap = clearance(l)
			if gap < 0 then
				if not Tutorial.active then
					if not powers:absorb() then
						die()
						return
					end
				elseif not l.scored then
					l.scored = true
					Tutorial.event("hit")
				end
			end
			l.closest = math.min(l.closest, gap)
		elseif not l.scored then
			l.scored = true
			if l.closest < 20 then
				close += 1
			end
			Tutorial.event("dodge")
		end
	end
	-- Lava Peak also drops fireballs
	if world.id == "lava" and not Tutorial.active then
		if body.countdown or has("nolasers") then
			fireballs:reset()
		else
			local struck, landed = fireballs:update(dt * laserRate, time_, body, HALF, SURFACES)
			for _, at in landed do
				emit(at.x, at.y, 10, { color = hex("#ff9a2a"), size = 6, speed = 220, lift = 100, life = 0.4 })
			end
			if struck and body.safe <= 0 then
				if not powers:absorb() then
					die()
					return
				end
				fireballs:remove(struck)
			end
		end
	end

	-- Star Station has a black hole
	if world.id == "space" and not Tutorial.active then
		if body.countdown or has("nolasers") then
			blackHole:reset()
		elseif blackHole:update(dt * laserRate, body, HALF) and body.safe <= 0 then
			if not powers:absorb() then
				die()
				return
			end
			blackHole:collapse()
		end
	end

	for i = #lasers, 1, -1 do
		local l = lasers[i]
		if l.age >= (l.fake and l.warn or l.warn + STRIKE + 0.15) then
			table.remove(lasers, i)
		end
	end
end

---------- menus ----------
local menuPicture, lockerPicture
local adminButton, soundButton

local function toggleSound()
	Sounds.muted = not Sounds.muted
	soundButton.Text = Sounds.muted and "Sound: Off (M)" or "Sound: On (M)"
end

local previewTrails = {} -- preview canvas -> its trail, which sits behind it
local function preview(c, w, h, size)
	local behind = previewTrails[c]
	if not behind then
		behind = Trail.new(c.root.Parent, 4)
		previewTrails[c] = behind
	end
	c:begin()
	behind:begin()
	local cx = w * (profile.trail == "none" and 0.5 or 0.62)
	local cy = h * 0.66
	local points = {}
	for i = 0, 29 do
		table.insert(points, { cx - (29 - i) * w * 0.017, cy + math.sin((29 - i) * 0.22) * (29 - i) * 0.25 })
	end
	behind:draw(points, size, profile, clock)
	behind:finish()
	Art.drawAvatar(c, cx, cy, size, profile, {
		t = clock, blink = clock % 3.4 < 0.12, lookX = math.sin(clock * 0.9), lookY = math.sin(clock * 0.53) * 0.5,
	})
	c:finish()
end

local openLocker, openBoard, renderAdmin

local function open(map)
	return profile.admin == true or profile.stats.best >= map.need
end

local function primary(b)
	b.BackgroundColor3 = UI.primary
	b.TextSize = 24
end

local menu = screen("menu", 0.18)
local title = label(menu, 'UNTITLED <font color="#5fa0ff">SURVIVAL</font>', 0, 62, W, 64, 52)
title.RichText = true
title.Font = Enum.Font.GothamBlack
make("UIStroke", { Color = hex("#06103a"), Thickness = 3 }, title)
label(menu, "Dodge the lasers. Jump between platforms. Last as long as you can.", 0, 126, W, 24, 15, UI.muted)
menuPicture = picture(menu, W / 2 - 64, 158, 128, 128)
label(menu, player.DisplayName, 0, 284, W, 24, 18)
-- someone who hasn't finished (or skipped) the tutorial learns the moves before meeting real lasers
local function play()
	if not profile.tutorial and profile.stats.runs == 0 then
		Tutorial.play()
	else
		startRun()
	end
end
primary(button(menu, "PLAY", 360, 318, 240, 58, play))
button(menu, "Locker Room", 322, 388, 152, 42, function()
	openLocker()
end)
button(menu, "Leaderboard", 486, 388, 152, 42, function()
	openBoard()
end)
adminButton = button(menu, "Admin Panel", 404, 440, 152, 42, function()
	returnTo = state
	setState("admin")
	renderAdmin()
end)
local mapButton
local function showMap()
	local index = table.find(Maps.list, Maps.get(mapId))
	local following = Maps.list[index + 1]
	local hint = following and not open(following) and `\nSurvive {following.need}s to unlock {following.name}` or ""
	mapButton.Text = `🗺️ Map: {Maps.get(mapId).name}  ▶{hint}`
end
mapButton = button(menu, "", 330, 488, 300, 48, function()
	-- the next unlocked map, going round
	local index = table.find(Maps.list, Maps.get(mapId))
	for step = 1, #Maps.list do
		local map = Maps.list[(index - 1 + step) % #Maps.list + 1]
		if open(map) then
			mapId = map.id
			break
		end
	end
	world:load(mapId)
	showMap()
end, 14)
showMap()

function Tutorial.play()
	mapId = "city"
	startRun()
	Tutorial.start()
	timerLabel.Visible, bestLabel.Visible = false, false
end
Tutorial.init(stage, function()
	profile.tutorial = true
	remotes.TutorialDone:FireServer()
	setState("menu")
end)
button(menu, "How to Play", 790, 66, 150, 38, Tutorial.play, 14)
soundButton = button(menu, "Sound: On (M)", 790, 20, 150, 38, toggleSound, 14)
label(menu, "Move: A / D or arrows  •  Jump: W or Space  •  Slam: S or down  •  Dash: Shift or left click  •  Pause: P", 0, 548, W, 24, 14, UI.muted)


local flame = StreakBadge.build(menu, 24, 354)
local flamePreview -- the streak the admin is previewing, instead of the real one

local over = screen("over", 0.18)
label(over, "ZAPPED", 0, 108, W, 50, 36, rgb(255, 68, 89))
local finalTime = label(over, "", 0, 170, W, 70, 64)
local finalNote = label(over, "", 0, 244, W, 24, 17)
local unlockNote = label(over, "", 80, 272, W - 160, 44, 15, rgb(255, 212, 94))
primary(button(over, "PLAY AGAIN", 360, 328, 240, 58, function()
	startRun()
end))
button(over, "Locker Room", 240, 400, 152, 42, function()
	openLocker()
end)
button(over, "Leaderboard", 404, 400, 152, 42, function()
	openBoard()
end)
button(over, "Menu", 568, 400, 152, 42, function()
	setState("menu")
end)

local showNext = NextUnlock.build(over)

local pause = screen("pause", 0.35)
label(pause, "PAUSED", 0, 190, W, 50, 36)
primary(button(pause, "RESUME", 360, 270, 240, 58, function()
	setState("play")
end))
button(pause, "Quit to menu", 404, 344, 152, 42, function()
	setState("menu")
end)
pauseButton.Activated:Connect(function()
	if state == "play" then
		setState("pause")
	end
end)

local function backButton(parent)
	button(parent, "Back", 830, 20, 100, 40, function()
		setState(returnTo)
	end)
end

-- locker room
local locker = screen("locker", 0.03)
label(locker, "LOCKER ROOM", 330, 20, 300, 40, 32)
backButton(locker)
local panel = frame(locker, 30, 80, 240, 494, nil, 5)
corner(panel, 14)
lockerPicture = picture(panel, 10, 30, 220, 220)
label(panel, player.DisplayName, 0, 270, 240, 26, 18)
local itemInfo = label(panel, "Pick an item. Locked items show how to earn them.", 14, 304, 212, 90, 13, UI.muted)
local itemGrid = UI.scroll(locker, 288, 132, 650, 444)
make("UIGridLayout", { CellSize = UDim2.fromOffset(152, 132), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder }, itemGrid)

local tab = "color"
local tabButtons = {}
local function renderLocker()
	for name, b in tabButtons do
		b.BackgroundColor3 = name == tab and UI.primary or UI.buttonColor
	end
	for _, child in itemGrid:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	for order, it in Cosmetics.sets[tab] do
		local open = unlocked(it)
		local card = button(itemGrid, "", 0, 0, 152, 132)
		card.LayoutOrder = order
		card.BackgroundColor3 = open and UI.buttonColor or rgb(9, 14, 34)
		if profile[tab] == it.id then
			card.UIStroke.Color = rgb(93, 255, 176)
			card.UIStroke.Thickness = 3
		end
		local icon = picture(card, 28, 4, 96, 80)
		local look = loadout({ [tab] = it.id })
		icon:begin()
		if tab == "trail" then
			local points = {}
			for i = 0, 29 do
				table.insert(points, { 8 + i * 2.1, 46 })
			end
			Art.drawTrail(icon, points, 26, look, 1)
			look.hat = "none"
			Art.drawAvatar(icon, 72, 46, 26, look, { t = 1 })
		else
			if tab == "color" then
				look.hat = "none"
			end
			Art.drawAvatar(icon, 48, 52, 36, look, { t = 1 })
		end
		icon:finish()
		if not open then -- dim locked items
			local shade = frame(card, 28, 4, 96, 80, rgb(9, 14, 34), 6)
			shade.BackgroundTransparency = 0.4
		end
		label(card, it.name, 4, 86, 144, 18, 13)
		local status = profile[tab] == it.id and "Equipped" or open and "Unlocked" or "Locked: " .. Cosmetics.describe(it)
		label(card, status, 4, 103, 144, 27, 11, rgb(127, 149, 201))
		card.Activated:Connect(function()
			if not open then
				itemInfo.Text = `{it.name}: {Cosmetics.describe(it)}.`
				return
			end
			profile = remotes.Equip:InvokeServer(tab, it.id)
			itemInfo.Text = it.name .. " equipped."
			renderLocker()
		end)
	end
end

for i, entry in { { "color", "Cube Color" }, { "hat", "Hats & Accessories" }, { "trail", "Trails" } } do
	tabButtons[entry[1]] = button(locker, entry[2], 288 + (i - 1) * 180, 80, 170, 42, function()
		tab = entry[1]
		itemGrid.CanvasPosition = Vector2.zero
		renderLocker()
	end)
end

openLocker = function()
	returnTo = state
	setState("locker")
	renderLocker()
end

-- leaderboard
local board = screen("board", 0.03)
label(board, "LEADERBOARD", 330, 20, 300, 40, 32)
backButton(board)
local boardNote = label(board, "", 0, 114, W, 20, 14, UI.muted)
local list = UI.scroll(board, 160, 140, 652, 444)
local boardKind, boardRequest = "all", 0
local boardTabs = {}
local boardMap, boardMapButton = "city", nil

local function showBoard()
	for kind, b in boardTabs do
		b.BackgroundColor3 = kind == boardKind and UI.primary or UI.buttonColor
	end
	boardRequest += 1
	local request = boardRequest
	list:ClearAllChildren()
	list.CanvasPosition = Vector2.zero
	boardNote.Text = "Loading..."
	local rows, resetsIn = remotes.GetBoard:InvokeServer(boardKind, boardMap)
	if request ~= boardRequest then -- another tab was picked while this one loaded
		return
	end
	if boardKind == "week" then
		boardNote.Text = string.format("This week's best  •  resets in %dd %dh", resetsIn // 86400, resetsIn % 86400 // 3600)
	elseif boardKind == "friends" then
		boardNote.Text = "You and your Roblox friends, all time"
	else
		boardNote.Text = "Global best survival times"
	end
	if #rows == 0 then
		boardNote.Text ..= "  •  no times yet: go set one!"
	end
	for i, row in rows do
		local mine = row.userId == player.UserId
		local line = frame(list, 2, (i - 1) * 58, 636, 54, mine and rgb(32, 58, 140) or rgb(12, 22, 60), 5)
		corner(line, 10)
		local placeColor = ({ rgb(255, 212, 94), rgb(213, 222, 238), rgb(224, 150, 90) })[i] or UI.text
		make("UIStroke", { Color = i <= 3 and placeColor or mine and hex("#6fa8ff") or hex("#24386f") }, line)
		label(line, "#" .. i, 6, 0, 50, 54, 18, placeColor)
		local face = picture(line, 66, 2, 48, 50)
		face:begin()
		Art.drawAvatar(face, 24, 33, 24, mine and loadout() or row, { t = 1 })
		face:finish()
		local name = (row.admin and "👑 " or "") .. row.name .. (row.admin and " [ADMIN]" or "") .. (mine and " (you)" or "")
		label(line, name, 130, 0, 370, 54, 17).TextXAlignment = Enum.TextXAlignment.Left
		label(line, string.format("%.2fs", row.best), 510, 0, 110, 54, 17)
	end
end

for i, entry in { { "all", "All time" }, { "week", "This week" }, { "friends", "Friends" } } do
	boardTabs[entry[1]] = button(board, entry[2], 209 + (i - 1) * 184, 68, 174, 40, function()
		boardKind = entry[1]
		showBoard()
	end)
end

boardMapButton = button(board, "", 20, 68, 176, 40, function()
	boardMap = Maps.list[table.find(Maps.list, Maps.get(boardMap)) % #Maps.list + 1].id
	boardMapButton.Text = `🗺️ {Maps.get(boardMap).name} ▶`
	showBoard()
end, 14)

openBoard = function()
	returnTo = state
	setState("board")
	boardMap = mapId
	boardMapButton.Text = `🗺️ {Maps.get(boardMap).name} ▶`
	showBoard()
end

-- daily challenges
do
	local showDaily = Daily.build(screen("daily", 0.03), function()
		setState("menu")
	end)
	local open = button(menu, "Daily Challenges", 790, 112, 150, 38, function()
		setState("daily")
		showDaily(profile.today, profile.stats.challenges)
		profile = remotes.GetProfile:InvokeServer() -- in case a new day started
		showDaily(profile.today, profile.stats.challenges)
	end, 14)
	open.BackgroundColor3 = rgb(150, 100, 0)
end

-- admin
local function setSharing(on)
	sharing = on
	if not on then
		remotes.Frames:FireServer(nil)
	end
end
local admin = screen("admin", 0.03)
renderAdmin = AdminPanel.build(admin, {
	previewFlame = function()
		flamePreview = flame.preview(clock)
		setState("menu")
	end,
	-- from: the time on the clock the bot starts at
	watchBot = function(from)
		startRun()
		body.bot = { think = 0 }
		time_ = from
		bestLabel.Text = "🤖 BOT PLAYING"
	end,
	back = function()
		setState(returnTo)
	end,
	isSharing = function()
		return sharing
	end,
	setSharing = setSharing,
})
local stopButton = button(stage, "Everyone is watching - STOP", W - 290, 62, 276, 36, function()
	setSharing(false)
end, 14)
stopButton.BackgroundColor3 = rgb(179, 18, 47)
stopButton.ZIndex = 20

finish = function()
	if body.versus then
		table.clear(lasers)
		setState("versus")
		return
	end
	local before = {}
	for kind, items in Cosmetics.sets do
		for _, it in items do
			before[kind .. it.id] = unlocked(it)
		end
	end
	local seconds = math.floor(time_ * 100) / 100
	local best = profile.mapBest[mapId] or 0
	local newBest = not body.bot and seconds > best
	finalTime.Text = string.format("%.2fs", seconds)
	if tainted then
		finalNote.Text = "Admin effects were on, so this run doesn't count."
	else
		finalNote.Text = newBest and "New best on this map!" or string.format("Best on this map: %.2fs", best)
	end
	unlockNote.Text = ""
	showNext(nil)
	table.clear(lasers)
	setState("over")
	if newBest and not tainted then
		Sounds.fanfare()
	end

	if body.bot then -- a bot's run is just for watching: it never reaches the server
		finalNote.Text = "That was the bot, so this run doesn't count."
		return
	end

	local ok, updated, rank, completed = pcall(function()
		return remotes.EndRun:InvokeServer(seconds, jumps, close, body.moves)
	end)
	if not ok then
		finalNote.Text ..= "  •  Could not reach the leaderboard"
		return
	end
	local newShield = updated.shield and not profile.shield
	profile = updated
	if rank > 0 then
		finalNote.Text ..= `  •  Global rank #{rank}`
	end
	local fresh = {}
	for kind, items in Cosmetics.sets do
		for _, it in items do
			if not before[kind .. it.id] and unlocked(it) then
				table.insert(fresh, it.name)
			end
		end
	end
	local news = {}
	if newShield then
		table.insert(news, "2 day streak! Every run starts with a shield until you leave.")
	end
	if completed and #completed > 0 then
		table.insert(news, #completed == 1 and "Challenge done: " .. completed[1] or `{#completed} daily challenges done!`)
		Sounds.fanfare()
	end
	if #fresh > 0 then
		table.insert(news, "Unlocked: " .. table.concat(fresh, ", "))
	end
	unlockNote.Text = table.concat(news, "\n")
	showNext(profile.stats)
end

---------- announcements ----------
local banner = frame(stage, W / 2, 130, 600, 90, hex("#1f55d6"), 25)
banner.AnchorPoint = Vector2.new(0.5, 0.5)
banner.Visible = false
corner(banner, 14)
make("UIStroke", { Color = hex("#9fc0ff"), Thickness = 2 }, banner)
local bannerFrom = label(banner, "", 100, 10, 400, 20, 14)
local bannerText = label(banner, "", 90, 30, 420, 52, 22)
local bannerFace = picture(banner, 10, 9, 72, 72)
local bannerCount = 0

remotes.Announce.OnClientEvent:Connect(function(message)
	local shout = message.kind == "shoutout"
	bannerFrom.Text = shout and `{message.from} says` or message.from
	bannerText.Text = shout and `📣 SHOUTOUT TO {message.text}! 📣` or message.text
	banner.BackgroundColor3 = shout and hex("#c98a00") or hex("#1f55d6")
	bannerFace:begin()
	if message.kind == "broadcast" then -- only broadcasts show the avatar
		Art.drawAvatar(bannerFace, 36, 44, 34, message, { t = 1 })
	end
	bannerFace:finish()
	banner.Visible = true
	bannerCount += 1
	local mine = bannerCount
	task.delay(6, function()
		if mine == bannerCount then
			banner.Visible = false
		end
	end)
end)

---------- server updates ----------
remotes.ProfileChanged.OnClientEvent:Connect(function(updated)
	profile = updated
	if state == "locker" then
		renderLocker()
	end
end)

remotes.Effects.OnClientEvent:Connect(function(incoming)
	table.clear(effects)
	for _, e in incoming do
		if e.kind ~= "endrun" then
			effects[e.kind] = os.clock() + e.left
		elseif not seenEnds[e.id] then
			seenEnds[e.id] = true
			if state == "play" and not Tutorial.active then
				tainted = true
				die()
			end
		end
	end
end)

local function stopWatching()
	watched = nil
	world:load(mapId)
	if state == "watch" then
		setState(beforeWatch)
	end
end

remotes.Frames.OnClientEvent:Connect(function(data, host)
	if not data then
		stopWatching()
		return
	end
	if state ~= "watch" then
		beforeWatch = (state == "play" or state == "pause") and "pause" or (state == "dying" or state == "ending") and "menu" or state
		table.clear(watchedTrail)
		setState("watch")
	end
	table.insert(watchedTrail, { data.x, data.y })
	if #watchedTrail > 8 then
		table.remove(watchedTrail, 1)
	end
	watched = { frame = data, host = host }
	watchedAt = os.clock()
end)

---------- drawing ----------
local function drawWorld(top)
	if state == "watch" then
		local f, host = watched.frame, watched.host
		world:load(f.map)
		world:move(f.time)
		timerLabel.Text = f.inRun and string.format("%.2f", f.time) or "waiting for a run..."
		liveLabel.Text = `🔴 LIVE: you are watching {host.name}`
		if f.inRun then
			if not f.dead then
				trailDraw:draw(watchedTrail, f.size, host, clock, 8)
				drawCube(f.x, f.y + (f.size / 2) * (1 - f.face.sy), f.size, host, f.face)
			end
		end
		return
	end
	if not (state == "play" or state == "dying" or state == "pause") then
		return
	end

	timerLabel.Text = string.format("%.2f", time_)
	if not body.dead then
		trailDraw:draw(trail, SIZE, profile, clock)
		local face = faceOptions()
		if body.safe > 0 then
			shield.Size = UDim2.fromOffset(SIZE * 1.9, SIZE * 1.9)
			shield.Visible = true
		end
		drawCube(body.x, body.y + HALF * (1 - face.sy), SIZE, profile, face)
		if body.flash > 0 then
			local k = body.flash / FLASH_TIME
			local r = SIZE * (1.7 - 0.8 * k)
			burst.Size = UDim2.fromOffset(r * 2, r * 2)
			burstStroke.Transparency = 1 - k
			whiteout.Size = UDim2.fromOffset(SIZE, SIZE)
			whiteout.BackgroundTransparency = 1 - 0.8 * k
			burst.Visible, whiteout.Visible = true, true
		end
		-- cooldown bars: the newest goes underneath, and they move up as the ones above finish
		local barY = math.round(HALF * face.sy + 7) -- measured from the cube's centre, just under its feet
		for _, name in body.bars do
			local left, total = body.cooldown, DASH_COOLDOWN
			if name == "slam" then
				left, total = body.slamCooldown, SLAM_COOLDOWN
			end
			if left > 0 then
				local bar = barFrames[name]
				bar.back.Position = UDim2.fromOffset(-math.floor(HALF), barY)
				bar.back.Size = UDim2.fromOffset(SIZE, 4)
				bar.fill.Position = bar.back.Position
				bar.fill.Size = UDim2.fromOffset(SIZE * (1 - left / total), 4)
				bar.back.Visible, bar.fill.Visible = true, true
				barY += 7
			end
		end
	end
	if has("blackout") then
		local dark = rgb(0, 0, 8)
		local function hole(radius, alpha)
			for y = -300, H + 300, 10 do
				local dy = y + 5 - body.y
				local half = math.abs(dy) < radius and math.sqrt(radius * radius - dy * dy) or 0
				top:rect(-EDGE, y, body.x - half + EDGE, 10, dark, alpha)
				top:rect(body.x + half, y, W + EDGE - body.x - half, 10, dark, alpha)
			end
		end
		hole(80, 0.6)
		hole(140, 0.95)
	end
end

local touchButtons = {}

local function draw()
	local view = workspace.CurrentCamera.ViewportSize
	scale.Scale = math.min(view.X / W, view.Y / H)
	pad = math.clamp((view.X / scale.Scale - W) / 2, 0, EDGE)
	pauseButton.Position = UDim2.fromOffset(W + pad - 56, 14)
	stopButton.Position = UDim2.fromOffset(W + pad - 290, 62)
	eventLabel.Position = UDim2.fromOffset(14 - pad, 60)
	for _, b in touchButtons do
		b.Position = UDim2.fromOffset(b:GetAttribute("x") + (b:GetAttribute("x") < W / 2 and -pad or pad), 505)
	end
	local jitter = state ~= "pause" and shake or 0
	stage.Position = UDim2.new(0.5, (math.random() - 0.5) * jitter, 0.5, (math.random() - 0.5) * jitter)
	stage.Rotation = (has("upsidedown") and state == "play") and 180 or 0

	for _, s in world.stars do
		s.dot.BackgroundTransparency = 0.45 - 0.35 * math.sin(clock * 1.5 + s.phase)
	end
	world.disco.Visible = has("disco")
	world.disco.BackgroundColor3 = Color3.fromHSV((clock * 240 / 360) % 1, 0.8, 1)

	for _, c in playCanvases do
		c:begin()
	end
	local alive = (state == "play" or state == "dying" or state == "pause") and not body.dead
	cubeHolder.Visible = alive or (state == "watch" and watched.frame.inRun and not watched.frame.dead) or false
	if not (alive and body.safe > 0) then
		shield.Visible = false
	end
	if not (alive and body.flash > 0) then
		burst.Visible, whiteout.Visible = false, false
	end
	if not (alive and body.cooldown > 0) then
		barFrames.dash.back.Visible, barFrames.dash.fill.Visible = false, false
	end
	if not (alive and body.slamCooldown > 0) then
		barFrames.slam.back.Visible, barFrames.slam.fill.Visible = false, false
	end
	shadow.Visible = alive
	if alive then -- on whatever is under the square
		local floor = GROUND.y
		for _, p in PLATFORMS do
			if body.x + HALF > p.x and body.x - HALF < p.x + p.w and p.y >= body.y + HALF - 2 then
				floor = math.min(floor, p.y)
			end
		end
		local near = math.clamp(1 - (floor - body.y - HALF) / 300, 0.25, 1)
		shadow.Position = UDim2.fromOffset(body.x, floor + 3)
		shadow.Size = UDim2.fromOffset(SIZE * 1.3 * near, 7 * near)
		shadow.BackgroundTransparency = 1 - 0.5 * near
	end
	if shockwave and shockAge >= 0.3 then
		shockwave:Destroy()
		shockwave = nil
	elseif shockwave then
		local k = shockAge / 0.3
		shockwave.Size = UDim2.fromOffset(30 + 190 * k, 8 + 26 * k)
		shockStroke.Transparency = k
	end
	if alive and popupLeft > 0 then
		popup.Position = UDim2.fromOffset(body.x, body.y - HALF - 14 - (0.8 - popupLeft) * 30)
		popup.Visible = true
	else
		popup.Visible = false
	end
	front:begin()
	drawWorld(front)
	for _, c in playCanvases do
		c:finish()
	end
	front:finish()

	local beams = {}
	if state == "watch" then
		beams = watched.frame.inRun and watched.frame.lasers or beams
	elseif state == "play" or state == "dying" or state == "pause" then
		beams = lasers
	end
	drawLasers(beams)
	if state == "watch" then
		fireballs:draw(watched.frame.fireballs)
	elseif (state == "play" or state == "dying" or state == "pause") and world.id == "lava" then
		fireballs:draw(fireballs.list)
	else
		fireballs:draw(nil)
	end
	if state == "watch" then
		blackHole:draw(watched.frame.hole)
	elseif (state == "play" or state == "dying" or state == "pause") and world.id == "space" then
		blackHole:draw(blackHole.hole)
	else
		blackHole:draw(nil)
	end
	particleLayer.Visible = state == "play" or state == "dying" or state == "pause"

	if state == "menu" then
		preview(menuPicture, 128, 128, 44)
		flame.draw(flamePreview or profile.today and profile.today.streak or 0, clock)
		adminButton.Visible = profile.admin == true
		showMap()
		world:load(mapId)
	elseif state == "locker" then
		preview(lockerPicture, 220, 220, 70)
	end
	stopButton.Visible = sharing
	powers:draw(state == "play" or state == "dying" or state == "pause", SIZE)

	local counting = (state == "play" or state == "pause") and (body.countdown ~= nil or (body.go or 0) > 0)
	countLabel.Visible = counting and state == "play"
	if counting then
		local n = body.countdown
		countLabel.Text = not n and "GO!" or n > 5 and "HARD MODE" or tostring(math.ceil(n))
	end

	local left = math.ceil((effects.double or 0) - os.clock())
	local hard = time_ >= HARD.at and (state == "play" or state == "dying" or state == "pause")
	timerLabel.TextColor3 = hard and rgb(255, 68, 89) or UI.text
	eventLabel.Text = left > 0 and string.format("⚡ DOUBLE LASERS %d:%02d", left // 60, left % 60)
		or hard and `🔥 HARD MODE  •  SPEED {1 + HARD.levelAt(time_)}` or ""
end

---------- input ----------
local function addBar(name)
	local index = table.find(body.bars, name)
	if index then
		table.remove(body.bars, index)
	end
	table.insert(body.bars, name)
end

local function dash()
	if state ~= "play" or body.cooldown > 0 or has("nodash") then
		return
	end
	local move = (keys.right and 1 or 0) - (keys.left and 1 or 0)
	if move ~= 0 then
		body.facing = has("flip") and -move or move -- dash the way you're actually moving
	end
	body.dashing, body.safe, body.cooldown, body.squash = DASH_TIME, DASH_SAFE, DASH_COOLDOWN, 0.25
	body.slam = false
	addBar("dash")
	body.moves.dashes += 1
	Sounds.play("dash", rand(0.95, 1.05))
	Tutorial.event("dash")
end

local function press(k)
	if k == "jump" and not keys.jump then
		body.buffer = 0.12
	elseif k == "slam" and state == "play" and body.slamCooldown <= 0 then
		if not body.grounded then
			body.slam = true
		elseif body.y + HALF < GROUND.y - 1 then -- standing on a platform: drop through it
			body.y += 2 -- just below its top, so it no longer catches you
			body.grounded, body.coyote, body.slam = false, 0, true
		end
		if body.slam then
			body.slamCooldown = SLAM_COOLDOWN
			addBar("slam")
			body.moves.slams += 1
			Sounds.play("slam")
			Tutorial.event("slam")
		end
	end
	keys[k] = true
end

local keyMap = {
	[Enum.KeyCode.A] = "left", [Enum.KeyCode.Left] = "left",
	[Enum.KeyCode.D] = "right", [Enum.KeyCode.Right] = "right",
	[Enum.KeyCode.S] = "slam", [Enum.KeyCode.Down] = "slam",
	[Enum.KeyCode.W] = "jump", [Enum.KeyCode.Up] = "jump", [Enum.KeyCode.Space] = "jump",
}

UserInputService.InputBegan:Connect(function(input, processed)
	if not loading.done then
		return
	end
	if UserInputService:GetFocusedTextBox() then
		return
	end
	local k = keyMap[input.KeyCode]
	if input.KeyCode == Enum.KeyCode.M then
		toggleSound()
	elseif input.KeyCode == Enum.KeyCode.P then
		if state == "play" then
			setState("pause")
		elseif state == "pause" then
			setState("play")
		end
	elseif input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.RightShift then
		dash()
	elseif k and (state == "play" or state == "dying") then
		press(k)
	elseif input.KeyCode == Enum.KeyCode.Space and (state == "over" or state == "menu") then
		play()
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 and not processed then
		dash()
	end
end)

UserInputService.InputEnded:Connect(function(input)
	local k = keyMap[input.KeyCode]
	if k then
		keys[k] = false
	end
end)

UserInputService.WindowFocusReleased:Connect(function()
	releaseAll()
	if state == "play" then
		setState("pause")
	end
end)

if UserInputService.TouchEnabled then
	for _, spec in { { "left", "<", 20 }, { "right", ">", 130 }, { "slam", "v", 620 }, { "dash", ">>", 730 }, { "jump", "^", 840 } } do
		local k = spec[1]
		local b = button(stage, spec[2], spec[3], 505, 100, 80, nil, 28)
		b.BackgroundTransparency = 0.4
		b.ZIndex = 9
		b:SetAttribute("x", spec[3])
		table.insert(touchButtons, b)
		b.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch then
				if k == "dash" then
					dash()
				else
					press(k)
				end
			end
		end)
		b.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch and k ~= "dash" then
				keys[k] = false
			end
		end)
	end
end

---------- bot ----------
-- presses the same controls a player would
local function driveBot(dt)
	body.bot.think -= dt
	if body.bot.think > 0 then
		return
	end
	body.bot.think = Bot.EVERY
	local act = Bot.plan({
		size = SIZE, pad = pad, width = W, floor = GROUND.y, surfaces = SURFACES, beam = BEAM, strike = STRIKE,
		gravity = GRAVITY, jump = JUMP, speed = SPEED, slamSpeed = SLAM_SPEED,
		dashSpeed = DASH_SPEED, dashTime = DASH_TIME, dashSafe = DASH_SAFE,
		fireballs = world.id == "lava" and fireballs.list or {}, fireballHeight = Fireballs.heightAt,
		hole = blackHole.hole, holeTug = BlackHole.tug, holeCore = BlackHole.core,
		laserSpeed = (1 + HARD.levelAt(time_) * HARD.boost) * powers:rate(),
	}, body, lasers)
	keys.left, keys.right = act.move < 0, act.move > 0
	if act.jump then
		body.buffer = 0.12
	end
	keys.jump = act.jump == true
	if act.dash then
		dash()
	elseif act.slam then
		press("slam")
	end
end

versus = Versus.new({
	stage = stage, width = W, menu = menu, screen = screen, setState = setState,
	getState = function()
		return state
	end,
	color = function()
		return profile.color
	end,
	start = function(seed)
		versusBefore = {}
		for kind, items in Cosmetics.sets do
			for _, it in items do
				versusBefore[kind .. it.id] = unlocked(it)
			end
		end
		startRun(seed)
	end,
	-- what a win just unlocked (the server's answer arrives a moment later)
	reward = function()
		task.wait(1.5)
		local fresh = {}
		for kind, items in Cosmetics.sets do
			for _, it in items do
				if versusBefore and not versusBefore[kind .. it.id] and unlocked(it) then
					table.insert(fresh, it.name)
				end
			end
		end
		versus:addNote(`🏆 Wins: {profile.stats.wins or 0}`)
		if #fresh > 0 then
			versus:addNote("Unlocked: " .. table.concat(fresh, ", "))
			Sounds.fanfare()
		end
	end,
	-- the match is over: the winner is still playing, so stop their run
	finished = function()
		if state == "play" then
			table.clear(lasers)
			setState("versus")
		end
	end,
})

---------- loop ----------
local STEP = 1 / 120
local acc = 0
setState("menu")
RunService.RenderStepped:Connect(function(dt)
	acc += math.min(dt, 0.1)
	while acc >= STEP do
		if state == "play" and body.bot then
			driveBot(STEP)
		end
		if state ~= "pause" then
			update(STEP)
		end
		acc -= STEP
	end
	if state == "watch" and os.clock() - watchedAt > 3 then
		stopWatching()
	end
	for _, b in touchButtons do
		b.Visible = state == "play"
	end
	draw()
	versus:update(math.min(dt, 0.1), body)
end)

-- the game is built and drawing behind the loading screen; fetch the rest before showing it
for i, kind in { "all", "week", "friends" } do
	loading:step(0.65 + i * 0.08, "Loading leaderboards")
	pcall(remotes.GetBoard.InvokeServer, remotes.GetBoard, kind, "city")
end
loading:assets({ gui }, 0.9, 0.98, "Loading graphics")
loading:finish()
if not profile.tutorial and profile.stats.runs == 0 then
	Tutorial.play()
end
