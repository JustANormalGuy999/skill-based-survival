-- The game, ported from the web version's game.js.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local StarterGui = game:GetService("StarterGui")

local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)
local Canvas = require(ReplicatedStorage.Shared.Canvas)
local Art = require(ReplicatedStorage.Shared.Art)
local UI = require(script.Parent.UI)
local AdminPanel = require(script.Parent.AdminPanel)
local Loading = require(script.Parent.Loading)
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
local PLATFORMS = {
	{ x = 45, y = 420, w = 230 },
	{ x = 385, y = 300, w = 190 },
	{ x = 685, y = 420, w = 230 },
}
local GROUND = { x = -EDGE - 20, y = 540, w = W + EDGE * 2 + 40 }
local SURFACES = { GROUND, PLATFORMS[1], PLATFORMS[2], PLATFORMS[3] }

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

local profile = Loading.run(player:WaitForChild("PlayerGui"), function()
	return remotes.GetProfile:InvokeServer()
end)

---------- stage ----------
local gui = make("ScreenGui", {
	Name = "Game", IgnoreGuiInset = true, ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, player:WaitForChild("PlayerGui"))

local backdrop = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0 }, gui)
make("UIGradient", { Rotation = 90, Color = ColorSequence.new(hex("#0b2275"), hex("#1d55c9")) }, backdrop)

local stage = make("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(W, H), BackgroundTransparency = 1, ZIndex = 2,
}, gui)
local scale = make("UIScale", {}, stage)

-- grid, stars, platforms, then everything that moves
for x = -EDGE + 24, W + EDGE, 48 do
	frame(stage, x, -100, 1, H + 200, rgb(150, 190, 255), 1).BackgroundTransparency = 0.87
end
for y = 0, H, 48 do
	frame(stage, -EDGE, y, W + EDGE * 2, 1, rgb(150, 190, 255), 1).BackgroundTransparency = 0.87
end
local stars = {}
for _ = 1, 200 do
	local r = rand(0.6, 2)
	local dot = frame(stage, rand(-EDGE, W + EDGE), rand(0, H), r, r, hex("#9fb8ff"), 2)
	table.insert(stars, { dot = dot, phase = rand(0, 7) })
end
local disco = frame(stage, -EDGE, -300, W + EDGE * 2, H + 600, Color3.new(), 0)
disco.BackgroundTransparency = 0.6
disco.Visible = false

local ground = frame(stage, -EDGE, GROUND.y, W + EDGE * 2, H - GROUND.y + 300, hex("#081236"), 3)
frame(ground, 0, 0, W + EDGE * 2, 4, hex("#7fb0ff"), 3)
for _, p in PLATFORMS do
	for i = 3, 1, -1 do -- soft glow
		local glow = frame(stage, p.x - i * 4, p.y - i * 4, p.w + i * 8, 22 + i * 8, hex("#3d74ff"), 3)
		glow.BackgroundTransparency = 0.7 + i * 0.07
		corner(glow, 7 + i * 4)
	end
	local block = frame(stage, p.x, p.y, p.w, 22, hex("#081236"), 3)
	corner(block, 7)
	frame(block, 6, 0, p.w - 12, 4, hex("#5b92ff"), 3)
end

local function layer(z)
	local f = frame(stage, 0, 0, W, H, nil, z)
	f.BackgroundTransparency = 1
	return f
end
local warnLayer = layer(4)
local playLayer = layer(5)
local trailCanvas = Canvas.new(playLayer, 1)
local cubeHolder = frame(playLayer, 0, 0, 1, 1, nil, 3)
cubeHolder.BackgroundTransparency = 1
local cubeCanvas = Canvas.new(cubeHolder)
local function drawCube(x, y, size, look, face)
	cubeHolder.Position = UDim2.fromOffset(math.round(x), math.round(y))
	Art.drawAvatar(cubeCanvas, 0, 0, size, look, face)
end
local playCanvases = { trailCanvas, cubeCanvas }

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
local front = Canvas.new(stage, 7)
local particleLayer = layer(7)

local timerLabel = label(stage, "0.00", 0, 14, W, 50, 46)
local bestLabel = label(stage, "", 0, 62, W, 20, 14, UI.muted)
local liveLabel = label(stage, "", 0, H - 36, W, 24, 18, rgb(255, 138, 152))
local eventLabel = label(stage, "", 14, 60, 260, 22, 16, rgb(255, 212, 94))
for _, text in { timerLabel, bestLabel, liveLabel, eventLabel } do
	text.ZIndex = 8
end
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
	return (effects[kind] or 0) > os.clock()
end
local sharing, shareIn = false, 0
local watched, watchedTrail, watchedAt, beforeWatch = nil, {}, 0, "menu"

local function clearParticles()
	for _, p in particles do
		p.frame:Destroy()
	end
	table.clear(particles)
end

local function unlocked(it)
	return Cosmetics.isUnlocked(it, profile.stats, profile.gifts)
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
	return content
end

local pauseButton = button(stage, "II", W - 56, 14, 42, 42)
pauseButton.ZIndex = 9

local function releaseAll()
	keys.left, keys.right, keys.jump = false, false, false
end

local function setState(nextState)
	state = nextState
	for name, s in screens do
		s.Visible = name == nextState
	end
	local playing = nextState == "play" or nextState == "dying" or nextState == "pause"
	timerLabel.Visible = playing or nextState == "watch"
	bestLabel.Visible = playing
	pauseButton.Visible = nextState == "play"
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
local function spawnLaser(fake)
	local roll = random:NextNumber()
	local kind = roll < 0.36 and "h" or roll < 0.7 and "v" or "d"
	local aimed = random:NextNumber() < 0.75
	local x = aimed and body.x + rand(-30, 30) or rand(110 - pad, 850 + pad)
	local y = aimed and body.y + rand(-20, 20) or rand(190, 520)
	local angle = kind == "h" and 0 or kind == "v" and math.pi / 2
		or (random:NextNumber() < 0.5 and 1 or -1) * rand(0.6, 0.95)
	table.insert(lasers, {
		x = math.round(x), y = math.round(y), a = angle, age = 0, warn = math.max(0.4, 0.7 - time_ * 0.005),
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
	return {
		warnWide = beam(warnLayer, l, 1, rgb(255, 20, 50)),
		warnThin = beam(warnLayer, l, 2, rgb(255, 120, 135)),
		glow = beam(beamLayer, l, 1, rgb(255, 20, 60)),
		core = beam(beamLayer, l, 2, hex("#ff1f45")),
		mid = beam(beamLayer, l, 3, hex("#ff7a8c")),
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

startRun = function()
	tainted = false
	SIZE, HALF = BASE_SIZE, BASE_SIZE / 2
	time_, spawnIn, shake, jumps, close = 0, 0.5, 0, 0, 0
	table.clear(lasers)
	table.clear(trail)
	clearParticles()
	releaseAll()
	body = {
		x = W / 2, y = GROUND.y - HALF, vx = 0, vy = 0, grounded = true, coyote = 0, buffer = 0, squash = 0,
		dead = false, facing = 1, dashing = 0, safe = 0, cooldown = 0, slam = false, flash = 0, slamCooldown = 0, bars = {},
	}
	for code, k in { [Enum.KeyCode.A] = "left", [Enum.KeyCode.D] = "right", [Enum.KeyCode.Left] = "left", [Enum.KeyCode.Right] = "right" } do
		if UserInputService:IsKeyDown(code) then
			keys[k] = true
		end
	end
	bestLabel.Text = string.format("Best %.2fs", profile.stats.best)
	timerLabel.Text = "0.00"
	remotes.StartRun:FireServer()
	setState("play")
end

local function die()
	body.dead = true
	deathTimer = 0.9
	shake = 14
	for _ = 1, 40 do
		local a, s = rand(0, math.pi * 2), rand(80, 400)
		local color = profile.color == "rainbow" and Color3.new(1, 1, 1) or Art.fill(profile.color, clock)
		local piece = frame(particleLayer, body.x - 3, body.y - 3, 6, 6, color)
		table.insert(particles, { frame = piece, x = body.x, y = body.y, vx = math.cos(a) * s, vy = math.sin(a) * s - 150, life = rand(0.4, 1) })
	end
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
	return { inRun = inRun, x = body.x, y = body.y, size = SIZE, time = time_, dead = body.dead, face = faceOptions(), lasers = beams }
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
		p.vy += 900 * dt
		p.life -= dt
		if p.life <= 0 then
			p.frame:Destroy()
			table.remove(particles, i)
		else
			p.frame.Position = UDim2.fromOffset(p.x - 3, p.y - 3)
		end
	end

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
	local laserRate = has("fast") and 2 or 1

	time_ += dt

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
	end
	local g = ((body.vy < 0 and not keys.jump) and GRAVITY * 2.2 or GRAVITY) * (has("lowgrav") and 0.45 or 1)
	body.vy = math.min(body.vy + g * dt, 1100)
	if body.slam then
		body.vy = SLAM_SPEED
	end
	if body.dashing > 0 then
		body.dashing -= dt
		body.vy = 0
	end

	local prevBottom = body.y + HALF
	body.x = math.clamp(body.x + body.vx * dt, HALF - pad, W + pad - HALF)
	body.y += body.vy * dt
	local wasGrounded = body.grounded
	body.grounded = false
	for _, p in SURFACES do
		if body.x + HALF > p.x and body.x - HALF < p.x + p.w and body.vy >= 0 and prevBottom <= p.y + 0.5 and body.y + HALF >= p.y then
			body.y = p.y - HALF
			body.vy = 0
			body.grounded = true
			if not wasGrounded then
				body.squash = body.slam and 0.35 or 0.22
			end
			body.slam = false
		end
	end
	body.squash *= 0.001 ^ dt

	table.insert(trail, { body.x, body.y })
	if #trail > 30 then
		table.remove(trail, 1)
	end

	spawnIn -= dt * laserRate
	if has("nolasers") then
		table.clear(lasers)
	elseif spawnIn <= 0 then
		spawnLaser()
		if has("double") then
			spawnLaser()
		end
		if has("fake") then
			spawnLaser(true)
			spawnLaser(true)
		end
		if time_ > 8 and random:NextNumber() < math.min(0.5, time_ / 80) then
			spawnLaser()
		end
		spawnIn = math.max(0.3, 0.9 * math.exp(-time_ / 40))
	end
	for _, l in lasers do
		l.age += dt * laserRate
		if l.age < l.warn or l.fake then
			continue
		end
		if l.age < l.warn + STRIKE then
			if body.safe > 0 then
				-- perfect dash: going through a firing beam recharges the dash
				if not l.dodged and clearance(l) < 0 then
					l.dodged = true
					body.cooldown, body.flash = 0, FLASH_TIME
				end
				continue
			end
			local gap = clearance(l)
			if gap < 0 then
				die()
				return
			end
			l.closest = math.min(l.closest, gap)
		elseif not l.scored then
			l.scored = true
			if l.closest < 20 then
				close += 1
			end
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
local tellBox, adminButton

local function preview(c, w, h, size)
	c:begin()
	local cx = w * (profile.trail == "none" and 0.5 or 0.62)
	local cy = h * 0.66
	local points = {}
	for i = 0, 29 do
		table.insert(points, { cx - (29 - i) * w * 0.017, cy + math.sin((29 - i) * 0.22) * (29 - i) * 0.25 })
	end
	Art.drawTrail(c, points, size, profile, clock)
	Art.drawAvatar(c, cx, cy, size, profile, {
		t = clock, blink = clock % 3.4 < 0.12, lookX = math.sin(clock * 0.9), lookY = math.sin(clock * 0.53) * 0.5,
	})
	c:finish()
end

local openLocker, openBoard, renderAdmin

local function primary(b)
	b.BackgroundColor3 = UI.primary
	b.TextSize = 24
end

local menu = screen("menu", 0.18)
label(menu, 'SKILL BASED <font color="#4d8dff">SURVIVAL</font>', 0, 66, W, 60, 46).RichText = true
label(menu, "Dodge the lasers. Jump between platforms. Last as long as you can.", 0, 126, W, 24, 15, UI.muted)
menuPicture = picture(menu, W / 2 - 64, 158, 128, 128)
label(menu, player.DisplayName, 0, 284, W, 24, 18)
primary(button(menu, "PLAY", 360, 318, 240, 58, function()
	startRun()
end))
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
tellBox = UI.input(menu, "Private message to the admin (press Enter)", 300, 494, 360, 38)
tellBox.FocusLost:Connect(function(enter)
	if enter and tellBox.Text ~= "" then
		remotes.Tell:FireServer(string.sub(tellBox.Text, 1, 120))
		tellBox.Text = ""
		tellBox.PlaceholderText = "Sent!"
	end
end)
label(menu, "Move: A / D or arrows  •  Jump: W or Space  •  Slam: S or down  •  Dash: Shift or left click  •  Pause: P", 0, 548, W, 24, 14, UI.muted)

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
label(locker, "LOCKER ROOM", 30, 20, 300, 40, 32)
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
label(board, "TOP 20", 30, 20, 200, 40, 32)
backButton(board)
local boardNote = label(board, "", 0, 66, W, 20, 14, UI.muted)
local list = UI.scroll(board, 160, 96, 652, 484)

openBoard = function()
	returnTo = state
	setState("board")
	list:ClearAllChildren()
	boardNote.Text = "Loading..."
	local rows = remotes.GetBoard:InvokeServer()
	list:ClearAllChildren()
	boardNote.Text = #rows > 0 and "Global best survival times" or "No times yet: go set one!"
	for i, row in rows do
		local mine = row.userId == player.UserId
		local line = frame(list, 2, (i - 1) * 58, 636, 54, mine and rgb(19, 34, 86) or nil, 5)
		corner(line, 10)
		make("UIStroke", { Color = mine and hex("#4d8dff") or hex("#1c2c63") }, line)
		local placeColor = ({ rgb(255, 212, 94), rgb(213, 222, 238), rgb(224, 150, 90) })[i] or UI.text
		label(line, "#" .. i, 6, 0, 50, 54, 17, placeColor)
		local face = picture(line, 66, 2, 48, 50)
		face:begin()
		Art.drawAvatar(face, 24, 33, 24, mine and loadout() or row, { t = 1 })
		face:finish()
		local name = (row.admin and "👑 " or "") .. row.name .. (row.admin and " [ADMIN]" or "") .. (mine and " (you)" or "")
		label(line, name, 130, 0, 370, 54, 17).TextXAlignment = Enum.TextXAlignment.Left
		label(line, string.format("%.2fs", row.best), 510, 0, 110, 54, 17)
	end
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
	local before = {}
	for kind, items in Cosmetics.sets do
		for _, it in items do
			before[kind .. it.id] = unlocked(it)
		end
	end
	local seconds = math.floor(time_ * 100) / 100
	local newBest = seconds > profile.stats.best
	finalTime.Text = string.format("%.2fs", seconds)
	if tainted then
		finalNote.Text = "Admin effects were on, so this run doesn't count."
	else
		finalNote.Text = newBest and "New personal best!" or string.format("Best: %.2fs", profile.stats.best)
	end
	unlockNote.Text = ""
	table.clear(lasers)
	setState("over")

	local ok, updated, rank = pcall(function()
		return remotes.EndRun:InvokeServer(seconds, jumps, close)
	end)
	if not ok then
		finalNote.Text ..= "  •  Could not reach the leaderboard"
		return
	end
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
	unlockNote.Text = #fresh > 0 and "Unlocked: " .. table.concat(fresh, ", ") or ""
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
	if message.kind == "private" then
		table.insert(AdminPanel.inbox, message)
		if #AdminPanel.inbox > 30 then
			table.remove(AdminPanel.inbox, 1)
		end
		message = { kind = "private", from = `Private message from {message.from}`, text = message.text }
	end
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
			if state == "play" then
				tainted = true
				die()
			end
		end
	end
end)

local function stopWatching()
	watched = nil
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
		timerLabel.Text = f.inRun and string.format("%.2f", f.time) or "waiting for a run..."
		liveLabel.Text = `🔴 LIVE: you are watching {host.name}`
		if f.inRun then
			if not f.dead then
				Art.drawTrail(trailCanvas, watchedTrail, f.size, host, clock)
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
		Art.drawTrail(trailCanvas, trail, SIZE, profile, clock)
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

	for _, s in stars do
		s.dot.BackgroundTransparency = 0.75 - 0.25 * math.sin(clock * 1.5 + s.phase)
	end
	disco.Visible = has("disco")
	disco.BackgroundColor3 = Color3.fromHSV((clock * 240 / 360) % 1, 0.8, 1)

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
	particleLayer.Visible = state == "play" or state == "dying" or state == "pause"

	if state == "menu" then
		preview(menuPicture, 128, 128, 44)
		adminButton.Visible = profile.admin == true
		tellBox.Visible = not profile.admin
	elseif state == "locker" then
		preview(lockerPicture, 220, 220, 70)
	end
	stopButton.Visible = sharing

	local left = math.ceil((effects.double or 0) - os.clock())
	eventLabel.Text = left > 0 and string.format("⚡ DOUBLE LASERS %d:%02d", left // 60, left % 60) or ""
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
	if UserInputService:GetFocusedTextBox() then
		return
	end
	local k = keyMap[input.KeyCode]
	if input.KeyCode == Enum.KeyCode.P then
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
		startRun()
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

---------- loop ----------
local STEP = 1 / 120
local acc = 0
setState("menu")
RunService.RenderStepped:Connect(function(dt)
	acc += math.min(dt, 0.1)
	while acc >= STEP do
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
end)
