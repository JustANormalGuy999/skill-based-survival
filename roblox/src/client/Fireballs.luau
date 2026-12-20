-- Lava Peak's extra danger: fireballs drop from the sky. A mark shows where, then down it comes.
-- Platforms block them, so you can hide underneath.
local UI = require(script.Parent.UI)

local rgb = Color3.fromRGB

local WARN = 0.8 -- seconds of warning before it drops
local TOP, SPEED, PULL = -20, 150, 500 -- where it starts, how fast, and how much faster it gets
local RADIUS = 22

local Fireballs = {}
Fireballs.__index = Fireballs

function Fireballs.new(layer)
	return setmetatable({ layer = layer, list = {}, views = {}, wait = 3, count = 0, time = 0 }, Fireballs)
end

function Fireballs:reset()
	table.clear(self.list)
	self.wait = 3
end

-- how high up a fireball of this age is
function Fireballs.heightAt(age)
	local falling = math.max(0, age - WARN)
	return TOP + SPEED * falling + PULL / 2 * falling * falling
end

-- time: how long the run has lasted. surfaces: what they smash into.
-- Returns the fireball touching the square (if any) and the list of ones that just landed.
function Fireballs:update(dt, time, body, half, surfaces)
	self.wait -= dt
	if self.wait <= 0 then
		self.wait = math.max(1.1, 2.6 - time * 0.03)
		self.count += 1
		local x = math.random() < 0.6 and body.x + math.random(-60, 60) or math.random(60, 900)
		table.insert(self.list, { id = self.count, x = math.clamp(x, 20, 940), y = TOP, age = 0 })
	end

	local hit, landed = nil, {}
	for i = #self.list, 1, -1 do
		local f = self.list[i]
		f.age += dt
		local before = f.y
		f.y = Fireballs.heightAt(f.age)
		if f.age < WARN then
			continue
		end
		local dx = math.max(math.abs(body.x - f.x) - half, 0)
		local dy = math.max(math.abs(body.y - f.y) - half, 0)
		if dx * dx + dy * dy < (RADIUS - 3) ^ 2 then -- a little forgiving
			hit = f
		end
		for _, p in surfaces do
			if f.x > p.x and f.x < p.x + p.w and before + RADIUS <= p.y and f.y + RADIUS >= p.y then
				table.insert(landed, { x = f.x, y = p.y })
				table.remove(self.list, i)
				break
			end
		end
	end
	return hit, landed
end

function Fireballs:remove(fireball)
	local i = table.find(self.list, fireball)
	if i then
		table.remove(self.list, i)
	end
end

-- a copy for someone watching this run
function Fireballs:snapshot()
	local copy = {}
	for _, f in self.list do
		table.insert(copy, { id = f.id, x = f.x, y = f.y, age = f.age })
	end
	return copy
end

local function ball(parent, x, y, r, color, alpha, z)
	local f = UI.frame(parent, 0, 0, r * 2, r * 2, color, z)
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromOffset(x, y)
	f.BackgroundTransparency = 1 - alpha
	UI.make("UICorner", { CornerRadius = UDim.new(1, 0) }, f)
	return f
end

-- every fireball keeps its own frames, and they just move
function Fireballs:view()
	local mark = UI.frame(self.layer, 0, 0, 0, 0, nil, 1)
	mark.BackgroundTransparency = 1
	local lane = UI.frame(mark, -2, 0, 4, 540, rgb(255, 130, 20), 1) -- where it will fall
	local sign = ball(mark, 0, 96, 13, rgb(255, 120, 20), 1, 2)
	local bang = UI.label(sign, "!", 0, 0, 26, 26, 20, Color3.new(1, 1, 1))
	bang.Font = Enum.Font.GothamBlack

	local rock = UI.frame(self.layer, 0, 0, 0, 0, nil, 3)
	rock.BackgroundTransparency = 1
	for i = 4, 1, -1 do -- tail
		ball(rock, 0, -i * 18, RADIUS - i * 3.5, rgb(255, 90 + i * 8, 20), 0.75 - i * 0.13, 1)
	end
	ball(rock, 0, 0, RADIUS + 10, rgb(255, 90, 20), 0.28, 2)
	ball(rock, 0, 0, RADIUS, rgb(255, 80, 10), 1, 3)
	ball(rock, 0, 3, RADIUS - 6, rgb(255, 170, 20), 1, 4)
	ball(rock, 0, 7, RADIUS - 13, rgb(255, 240, 150), 1, 5)
	return { mark = mark, lane = lane, rock = rock }
end

-- show these fireballs (nil or empty shows none)
function Fireballs:draw(list)
	local seen = {}
	for _, f in list or {} do
		seen[f.id] = true
		local view = self.views[f.id]
		if not view then
			view = self:view()
			self.views[f.id] = view
		end
		local waiting = f.age < WARN
		view.mark.Position = UDim2.fromOffset(f.x, 0)
		view.lane.BackgroundTransparency = math.floor(f.age * 10) % 2 == 0 and 0.7 or 0.85
		view.mark.Visible = waiting
		view.rock.Position = UDim2.fromOffset(f.x, f.y)
		view.rock.Visible = not waiting
	end
	for id, view in self.views do
		if not seen[id] then
			view.mark:Destroy()
			view.rock:Destroy()
			self.views[id] = nil
		end
	end
end

return Fireballs
