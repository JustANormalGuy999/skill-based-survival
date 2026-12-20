-- Star Station's extra danger: a black hole that slowly pulls the square in. Don't touch the middle!
-- It grows for a moment before it starts pulling, and moves to a new spot every few seconds.
local UI = require(script.Parent.UI)

local rgb = Color3.fromRGB

local FIRST, GAP = 3, 2.5 -- seconds: before the first one, and between them
local GROW, STAYS = 1.4, 9 -- warning time, then how long it lasts
local PULL = 230 -- pixels a second (running is 300, so you can still get away, just slowly)
local CORE = 30
local REACH = 240 -- this close, it can lift you off the floor or drag you down through platforms
-- it takes turns: up in the sky, then down low
local SKY = { { 190, 190 }, { 330, 215 }, { 480, 150 }, { 630, 215 }, { 770, 190 } }
local LOW = { { 180, 485 }, { 330, 490 }, { 480, 465 }, { 630, 490 }, { 780, 485 } }

local BlackHole = {}
BlackHole.__index = BlackHole
BlackHole.core = CORE

function BlackHole.new(layer)
	local root = UI.frame(layer, 0, 0, 0, 0, nil, 1)
	root.BackgroundTransparency = 1
	root.Visible = false

	local function circle(r, color, alpha, z)
		local f = UI.frame(root, 0, 0, r * 2, r * 2, color, z)
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromOffset(0, 0)
		f.BackgroundTransparency = 1 - alpha
		UI.make("UICorner", { CornerRadius = UDim.new(1, 0) }, f)
		return f
	end

	circle(CORE + 40, rgb(120, 40, 220), 0.25, 1)
	circle(CORE + 18, rgb(190, 90, 255), 0.5, 2)
	local ring = circle(CORE + 5, rgb(255, 170, 90), 1, 3)
	circle(CORE, rgb(5, 0, 12), 1, 4)
	local dots = {} -- stuff spiralling in
	for i = 1, 18 do
		dots[i] = circle(4, i % 3 == 0 and rgb(255, 190, 120) or rgb(205, 160, 255), 1, 5)
	end
	local scale = UI.make("UIScale", {}, root)

	return setmetatable({ root = root, ring = ring, dots = dots, scale = scale, hole = nil, wait = FIRST, count = 0 }, BlackHole)
end

function BlackHole:reset()
	self.hole, self.wait, self.count = nil, FIRST, 0
end

-- how hard this hole tugs on something at x, y (pixels a second, each way)
function BlackHole.pull(hole, x, y)
	if not hole or hole.age < GROW then
		return 0, 0
	end
	local dx, dy = hole.x - x, hole.y - y
	local d = math.max(math.sqrt(dx * dx + dy * dy), 1)
	local fade = math.clamp(math.min((hole.age - GROW) / 0.8, (GROW + STAYS - hole.age) / 0.8), 0, 1) -- no sudden jerks
	local strength = PULL * fade * math.clamp(1 - d / 1200, 0.65, 1)
	return dx / d * strength, dy / d * strength
end

-- What the hole does to a moving square this step. vy is its fall speed before gravity.
-- Returns: push sideways, push up or down, a new fall speed (when it is sucking you up),
-- and a height below which platforms can't hold you (when it is dragging you down).
function BlackHole.tug(hole, x, y, vy, dt)
	local px, py = BlackHole.pull(hole, x, y)
	if px == 0 and py == 0 then
		return 0, 0
	end
	if (hole.x - x) ^ 2 + (hole.y - y) ^ 2 < REACH * REACH then
		if py < -80 then -- it's above: you float up into it instead of falling
			return px, 0, vy + (py - vy) * math.min(1, 4 * dt)
		elseif py > 80 and hole.y > y + 10 then -- it's below
			return px, py, nil, hole.y - CORE
		end
	end
	return px, py
end

local function touching(hole, body, half)
	local dx = math.max(math.abs(body.x - hole.x) - half, 0)
	local dy = math.max(math.abs(body.y - hole.y) - half, 0)
	return dx * dx + dy * dy < (CORE - 4) ^ 2 -- a little forgiving
end

-- returns true if the square is in the middle of it
function BlackHole:update(dt, body, half)
	local hole = self.hole
	if not hole then
		self.wait -= dt
		if self.wait <= 0 then
			-- never right on top of the square
			local free = {}
			self.count += 1
			for _, spot in self.count % 2 == 1 and SKY or LOW do
				if math.abs(spot[1] - body.x) > 170 then
					table.insert(free, spot)
				end
			end
			local spot = free[math.random(#free)]
			self.hole = { x = spot[1], y = spot[2], age = 0 }
		end
		return false
	end
	hole.age += dt
	if hole.age > GROW + STAYS then
		self:collapse()
		return false
	end
	return hole.age >= GROW and touching(hole, body, half)
end

function BlackHole:collapse()
	self.hole, self.wait = nil, GAP
end

-- a copy for someone watching this run
function BlackHole:snapshot()
	return self.hole and table.clone(self.hole) or nil
end

-- show this hole (nil shows none)
function BlackHole:draw(hole)
	self.root.Visible = hole ~= nil
	if not hole then
		return
	end
	self.root.Position = UDim2.fromOffset(hole.x, hole.y)
	local left = GROW + STAYS - hole.age
	self.scale.Scale = math.clamp(math.min(hole.age / GROW, left / 0.4), 0.05, 1)
	self.ring.BackgroundColor3 = hole.age < GROW and hole.age % 0.25 < 0.12 and rgb(255, 255, 255) or rgb(255, 170, 90)
	for i, dot in self.dots do
		local way = (i / #self.dots + hole.age * 0.55) % 1 -- 0 far out, 1 swallowed
		local r = CORE + 120 * (1 - way)
		local a = i * 2.4 + hole.age * 1.5 + way * 4
		dot.Position = UDim2.fromOffset(math.cos(a) * r, math.sin(a) * r * 0.8)
		dot.BackgroundTransparency = math.clamp(1 - way * 1.5, 0, 1)
	end
end

return BlackHole
