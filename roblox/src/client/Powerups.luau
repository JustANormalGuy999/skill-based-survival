-- Power-ups that appear during a run: run into one to grab it.
local UI = require(script.Parent.UI)
local Sounds = require(script.Parent.Sounds)

local rgb = Color3.fromRGB

local FIRST, GAP, STAYS = 8, { 11, 16 }, 7 -- seconds: first one, between them, before it vanishes
local KINDS = {
	{ id = "shield", icon = "🛡️", name = "SHIELD", color = rgb(255, 205, 60) },
	{ id = "slow", icon = "⏱️", name = "SLOW-MO", color = rgb(140, 110, 255) },
	{ id = "dash", icon = "⚡", name = "SUPER DASH", color = rgb(60, 220, 140) },
}

local Powerups = {}
Powerups.__index = Powerups

-- stage: the game area. cube: the frame that moves with the square.
function Powerups.new(stage, cube, width)
	local orb = UI.frame(stage, 0, 0, 34, 34, rgb(255, 255, 255), 6)
	orb.AnchorPoint = Vector2.new(0.5, 0.5)
	orb.Visible = false
	UI.corner(orb, 17)
	UI.make("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 2 }, orb)
	local icon = UI.label(orb, "", 0, 0, 34, 34, 20)

	local ring = UI.frame(cube, 0, 0, 0, 0, nil, 1)
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.BackgroundTransparency = 1
	ring.Visible = false
	UI.corner(ring, 40)
	UI.make("UIStroke", { Color = KINDS[1].color, Thickness = 4 }, ring)

	local status = UI.label(stage, "", 0, 86, width, 22, 16, rgb(255, 255, 255))
	status.ZIndex = 8
	status.TextStrokeTransparency = 0.3

	local self = setmetatable({ orb = orb, icon = icon, ring = ring, status = status }, Powerups)
	self:reset()
	return self
end

function Powerups:reset()
	self.armor, self.grace, self.slow, self.dash = false, 0, 0, 0
	self.item, self.wait, self.time = nil, FIRST, 0
end

-- returns the name of a power-up the square just grabbed
function Powerups:update(dt, body, half, surfaces)
	self.time += dt
	self.grace -= dt
	self.slow -= dt
	self.dash -= dt
	if self.dash > 0 then
		body.cooldown = math.min(body.cooldown, 0.15)
	end

	local item = self.item
	if not item then
		self.wait -= dt
		if self.wait <= 0 then
			local place = surfaces[math.random(#surfaces)]
			local from, to = math.max(place.x + 25, 60), math.min(place.x + place.w - 25, 900)
			self.item = {
				kind = KINDS[math.random(#KINDS)], x = math.random(math.floor(from), math.floor(to)),
				y = place.y - 30, left = STAYS,
			}
		end
		return nil
	end

	item.left -= dt
	local taken = math.abs(body.x - item.x) < half + 17 and math.abs(body.y - item.y) < half + 17
	if not taken and item.left > 0 then
		return nil
	end
	self.item, self.wait = nil, math.random(GAP[1], GAP[2])
	if not taken then
		return nil
	end
	if item.kind.id == "shield" then
		self.armor = true
	elseif item.kind.id == "slow" then
		self.slow = 4
	else
		self.dash = 5
	end
	Sounds.play("perfect", 1.4)
	return item.kind.name
end

-- how fast lasers should run right now
function Powerups:rate()
	return self.slow > 0 and 0.5 or 1
end

-- call when a laser hits; true means the shield took it
function Powerups:absorb()
	if self.grace > 0 then
		return true
	end
	if self.armor then
		self.armor, self.grace = false, 0.7
		Sounds.play("thud")
		return true
	end
	return false
end

function Powerups:draw(playing, size)
	local item = playing and self.item
	if item then
		-- bobs up and down, and blinks when it is about to vanish
		self.orb.Position = UDim2.fromOffset(item.x, item.y + math.sin(self.time * 5) * 3)
		self.orb.BackgroundColor3 = item.kind.color
		self.icon.Text = item.kind.icon
		self.orb.Visible = item.left > 2 or item.left % 0.3 > 0.1
	else
		self.orb.Visible = false
	end
	self.ring.Size = UDim2.fromOffset(size * 1.6, size * 1.6)
	self.ring.Visible = playing and (self.armor or (self.grace > 0 and self.grace % 0.2 > 0.1))

	local words = {}
	if self.armor then
		table.insert(words, "🛡️ SHIELD")
	end
	if self.slow > 0 then
		table.insert(words, `⏱️ SLOW-MO {math.ceil(self.slow)}s`)
	end
	if self.dash > 0 then
		table.insert(words, `⚡ SUPER DASH {math.ceil(self.dash)}s`)
	end
	self.status.Text = playing and table.concat(words, "    ") or ""
end

return Powerups
