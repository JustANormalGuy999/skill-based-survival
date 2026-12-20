-- Trails. Every piece keeps its own frame for as long as that trail is worn and only moves,
-- so one shape can never flash into another.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Canvas = require(ReplicatedStorage.Shared.Canvas)
local Art = require(ReplicatedStorage.Shared.Art)
local UI = require(script.Parent.UI)

local rgb = Color3.fromRGB
local hex = Color3.fromHex
local WHITE = Color3.new(1, 1, 1)
local SHAPE = 20 -- hearts and stars are drawn once at this size, then scaled

local LINES = { rainbow = true, lightning = true, royal = true }

local Trail = {}
Trail.__index = Trail

function Trail.new(parent, z)
	local root = UI.frame(parent, 0, 0, 0, 0, nil, z)
	root.BackgroundTransparency = 1
	root.Visible = false
	return setmetatable({ root = root, slots = {}, key = nil, used = false }, Trail)
end

local function block(holder, z, round)
	local f = UI.frame(holder, 0, 0, 0, 0, WHITE, z)
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Visible = false
	local corner = UI.make("UICorner", {}, f)
	if round then
		corner.CornerRadius = UDim.new(1, 0)
	end
	return f, corner
end

-- a heart or star: built once, then only moved and resized
local function shape(holder, z, draw)
	local f = UI.frame(holder, 0, 0, 0, 0, nil, z)
	f.BackgroundTransparency = 1
	f.Visible = false
	local scale = UI.make("UIScale", {}, f)
	local canvas = Canvas.new(f)
	canvas:begin()
	draw(canvas)
	canvas:finish()
	return f, scale
end

local function place(f, x, y, w, h, color, alpha)
	f.Position = UDim2.fromOffset(x, y)
	f.Size = UDim2.fromOffset(w, h)
	f.BackgroundColor3 = color
	f.BackgroundTransparency = 1 - alpha
	f.Visible = true
end

-- one slot for every piece of this trail; slot i always is the same piece
function Trail:build(id, length)
	for _, slot in self.slots do
		for _, part in slot.parts do
			part:Destroy()
		end
	end
	self.slots = {}

	local lines = LINES[id]
	local first, last, step = 0, length - 2, id == "fade" and 3 or 2
	if lines then
		first, last, step = 1, length - 1, 1
	end
	for i = first, last, step do
		local slot = { i = i, k = lines and i / length or (i + 1) / length, parts = {} }
		local z = i + 1
		if id == "hearts" or id == "stars" then
			local alpha = slot.k * 0.8
			slot.main, slot.scale = shape(self.root, z, function(c)
				if id == "hearts" then
					Art.heart(c, 0, 0, SHAPE, alpha)
				else
					Art.star(c, 0, 0, SHAPE, i % 4 ~= 0 and WHITE or hex("#ffd83d"), alpha)
				end
			end)
			table.insert(slot.parts, slot.main)
		else
			local round = lines or id == "dots" or id == "fire" or id == "snow" or id == "comet"
			slot.main, slot.corner = block(self.root, z, round)
			table.insert(slot.parts, slot.main)
			if id == "comet" then
				slot.head = block(self.root, z, true)
				table.insert(slot.parts, slot.head)
			end
		end
		if id == "royal" and i % 3 == 0 then
			slot.star, slot.scale = shape(self.root, z, function(c)
				Art.star(c, 0, 0, SHAPE, hex("#fff3bd"), slot.k * 0.85)
			end)
			table.insert(slot.parts, slot.star)
		end
		table.insert(self.slots, slot)
	end
end

local function hide(slot)
	for _, part in slot.parts do
		part.Visible = false
	end
end

-- points are oldest to newest cube centres. length: how many points the full trail has.
function Trail:draw(points, size, loadout, t, length)
	local id = loadout.trail
	local n = #points
	if id == "none" or n < 2 then
		return
	end
	length = length or 30
	local key = id .. length
	if key ~= self.key then
		self.key = key
		self:build(id, length)
	end
	self.used = true

	for _, slot in self.slots do
		local i, k = slot.i, slot.k
		local index = n - length + i + (LINES[id] and 0 or 1)
		if index < 1 then
			hide(slot)
			continue
		end

		if LINES[id] then
			local a, b = points[index], points[index + 1]
			local from, to = 0, 0
			if id == "lightning" then
				from = math.sin((i - 1) * 12.9 + t * 30) * size * 0.3
				to = math.sin(i * 12.9 + t * 30) * size * 0.3
			end
			local color = id == "rainbow" and Art.hsl(i * 16 + t * 120, 0.95, 0.62)
				or id == "royal" and hex("#ffd43b") or hex("#9fe8ff")
			local width = id == "lightning" and 1 + k * 3 or size * k * 0.7
			local dx, dy = b[1] - a[1], (b[2] + to) - (a[2] + from)
			place(slot.main, a[1] + dx / 2, a[2] + from + dy / 2, math.sqrt(dx * dx + dy * dy) + width * 0.8, width,
				color, k * 0.85)
			slot.main.Rotation = math.deg(math.atan2(dy, dx))
			if slot.star then
				slot.star.Position = UDim2.fromOffset(b[1], b[2] + math.sin(i * 7 + t * 9) * size * 0.4)
				slot.scale.Scale = (2 + k * 4) / SHAPE
				slot.star.Visible = true
			end
			continue
		end

		local p = points[index]
		local x, y = p[1], p[2]
		local wob = math.sin(i * 7.3 + t * 6) * size * 0.28
		local alpha = k * 0.8
		local f = slot.main
		if id == "hearts" or id == "stars" then
			if id == "hearts" then
				f.Position = UDim2.fromOffset(x + wob * 0.5, y + wob * 0.5)
				slot.scale.Scale = size * (0.12 + k * 0.14) / SHAPE
			else
				f.Position = UDim2.fromOffset(x + wob, y - wob * 0.5)
				slot.scale.Scale = (3 + k * 6) / SHAPE
			end
			f.Visible = true
		elseif id == "fade" then
			local s = size * (0.5 + k * 0.45)
			slot.corner.CornerRadius = UDim.new(0, s * 0.16)
			place(f, x, y, s, s, Art.fill(loadout.color, t), alpha)
		elseif id == "comet" then
			local outer, inner = size * 0.84 * k, size * 0.44 * k
			place(f, x + wob * 0.15, y + wob * 0.15, outer, outer, hex("#6fd8ff"), alpha * 0.55)
			place(slot.head, x, y, inner, inner, WHITE, alpha)
		elseif id == "aurora" then
			slot.corner.CornerRadius = UDim.new(0, size * 0.12)
			place(f, x, y + wob * 0.4, size * 0.24, size * 0.7 * k,
				Art.hsl(140 + math.sin(i * 0.5 + t * 2) * 90, 0.9, 0.62), alpha * 0.7)
		elseif id == "dots" then
			local d = (size * 0.16 * k + 1) * 2
			place(f, x + wob * 0.4, y + wob, d, d, hex("#8fd3ff"), alpha)
		elseif id == "spark" then
			slot.corner.CornerRadius = UDim.new(0, 1)
			local s = 3 + k * 4
			place(f, x + wob + s / 2, y - wob * 0.6 + s / 2, s, s, i % 4 ~= 0 and hex("#ffe066") or WHITE, alpha)
		elseif id == "fire" then
			local color = k > 0.7 and hex("#ffd83d") or k > 0.4 and hex("#ff8a2a") or hex("#e5383b")
			local d = size * 0.68 * k
			place(f, x + wob * 0.3, y - (1 - k) * size * 0.7, d, d, color, alpha)
		elseif id == "snow" then
			local d = (1.5 + k * 3) * 2
			place(f, x + wob, y + (1 - k) * size * 0.6, d, d, hex("#f4f9ff"), alpha)
		elseif id == "pixel" then
			slot.corner.CornerRadius = UDim.new(0, 0)
			local s = size * 0.28
			place(f, math.round((x + wob) / s) * s + s / 2, math.round(y / s) * s + s / 2, s, s,
				Art.hsl(200 + (i % 5) * 18, 0.95, 0.62), alpha)
		elseif id == "confetti" then
			slot.corner.CornerRadius = UDim.new(0, 1)
			place(f, x + wob, y - wob * 0.7, 3 + k * 4, 2 + k * 2, Art.hsl(i * 67, 0.95, 0.62), alpha)
		end
	end
end

-- so it can be handled like a canvas: nothing shows unless draw is called in between
function Trail:begin()
	self.used = false
end

function Trail:finish()
	self.root.Visible = self.used
end

return Trail
