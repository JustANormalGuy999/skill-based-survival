-- A bot that plays the game, for the admin to watch. Many times a second it tries pairs of moves
-- in its head (this now, then that), looks one second ahead and picks the safest.
local Bot = {}

Bot.EVERY = 0.05 -- seconds between decisions
local REACT = 0.05 -- it doesn't notice a laser until it is this old
local LOOK, STEP = 1, 1 / 40
local THEN = 0.2 -- when the second move of a pair starts
local SPARE = 3 -- how many pixels of room it insists on

local function clearance(rules, b, l)
	local nx, ny = -math.sin(l.a), math.cos(l.a)
	local size = rules.size
	local halfW, halfH = size / 2 * (1 + b.squash * 0.6), size / 2 * (1 - b.squash * 0.6)
	local radius = size * 0.16
	local distance = math.abs((b.x - l.x) * nx + (b.y + size / 2 - halfH - l.y) * ny)
	return distance - rules.beam / 2 - ((halfW - radius) * math.abs(nx) + (halfH - radius) * math.abs(ny) + radius)
end

-- the same movement as the real game
local function step(rules, b, move, hold)
	local half = rules.size / 2
	if b.dashing <= 0 and move ~= 0 then
		b.facing = move
	end
	b.safe -= STEP
	local vx = b.dashing > 0 and b.facing * rules.dashSpeed or move * rules.speed
	b.buffer -= STEP
	b.coyote = b.grounded and 0.09 or b.coyote - STEP
	if b.buffer > 0 and b.coyote > 0 then
		b.vy, b.buffer, b.coyote, b.grounded, b.squash = -rules.jump, 0, 0, false, -0.2
	end
	local fallSpeed = b.vy
	local g = (b.vy < 0 and not hold) and rules.gravity * 2.2 or rules.gravity
	b.vy = math.min(b.vy + g * STEP, 1100)
	if b.slam then
		b.vy = rules.slamSpeed
	end
	if b.dashing > 0 then
		b.dashing -= STEP
		b.vy = 0
	end
	local bottom = b.y + half
	local pullX, pullY, suck, under = 0, 0, nil, nil
	if rules.hole then
		pullX, pullY, suck, under = rules.holeTug(rules.hole, b.x, b.y, fallSpeed, STEP)
		if suck and not b.slam and b.dashing <= 0 then
			b.vy = suck
		end
	end
	b.x = math.clamp(b.x + (vx + pullX) * STEP, half - rules.pad, rules.width + rules.pad - half)
	b.y += (b.vy + (b.grounded and 0 or pullY)) * STEP
	local was = b.grounded
	b.grounded = false
	for _, p in rules.surfaces do
		if b.x + half > p.x and b.x - half < p.x + p.w and b.vy >= 0 and bottom <= p.y + 0.5 and b.y + half >= p.y
			and not (under and p.y < rules.floor and p.y < under) then
			b.y, b.vy, b.grounded = p.y - half, 0, true
			if not was then
				b.squash = b.slam and 0.35 or 0.22
			end
			b.slam = false
		end
	end
	b.squash *= 0.001 ^ STEP
end

local function start(rules, b, option)
	if option.jump then
		b.buffer = 0.12
	end
	if option.dash then
		b.facing, b.dashing, b.safe, b.squash, b.slam = option.move, rules.dashTime, rules.dashSafe, 0.25, false
	end
	if option.slam then
		if b.grounded then
			b.y += 2
			b.grounded, b.coyote = false, 0
		end
		b.slam = true
	end
end

-- what it might do a moment later
local LATER = {
	{ move = 0 }, { move = -1 }, { move = 1 },
	{ move = 0, jump = true }, { move = -1, jump = true }, { move = 1, jump = true },
	{ move = -1, dash = true }, { move = 1, dash = true },
}

-- how long this pair of moves survives, and the closest a laser comes
local function try(rules, body, seen, first, second)
	local b = table.clone(body)
	start(rules, b, first)
	local t, room, move, hold, switched = 0, 30, first.move, first.jump, false
	while t < LOOK do
		if not switched and t >= THEN then
			switched, move, hold = true, second.move, second.jump
			start(rules, b, second)
		end
		step(rules, b, move, hold)
		t += STEP
		if b.safe <= 0 then
			local hole = rules.hole -- stay out of the black hole
			if hole then
				local gap = math.sqrt((b.x - hole.x) ^ 2 + (b.y - hole.y) ^ 2) - rules.size / 2 - rules.holeCore
				if gap < 0 then
					return t, gap, b.x
				end
				room = math.min(room, gap)
			end
			for _, l in seen do
				local age = l.age + t * rules.laserSpeed
				if age >= l.warn and age < l.warn + rules.strike then
					local gap = clearance(rules, b, l) - SPARE
					if gap < 0 then
						return t, gap, b.x
					end
					room = math.min(room, gap)
				end
			end
			-- and keep out from under the fireballs
			for _, f in rules.fireballs do
				local y = rules.fireballHeight(f.age + t * rules.laserSpeed)
				local gap = math.max(math.abs(b.x - f.x), math.abs(b.y - y)) - rules.size / 2 - 23
				if gap < 0 then
					return t, gap, b.x
				end
				room = math.min(room, gap)
			end
		end
	end
	return 9, room, b.x
end

-- returns { move = -1, 0 or 1, jump, dash, slam }
function Bot.plan(rules, body, lasers)
	local options = {
		{ move = 0 }, { move = -1 }, { move = 1 },
		{ move = 0, jump = true }, { move = -1, jump = true }, { move = 1, jump = true },
	}
	if body.cooldown <= 0 then
		table.insert(options, { move = -1, dash = true })
		table.insert(options, { move = 1, dash = true })
	end
	if body.slamCooldown <= 0 and (not body.grounded or body.y + rules.size / 2 < rules.floor - 1) then
		table.insert(options, { move = 0, slam = true })
	end

	local seen = {}
	for _, l in lasers do
		if l.age >= REACT * rules.laserSpeed and not l.fake then
			table.insert(seen, l)
		end
	end

	local best, bestTime, bestRoom = options[1], -1, -math.huge
	for _, first in options do
		for _, second in LATER do
			-- only one dash is ready at a time
			if second.dash and (first.dash or body.cooldown > THEN) then
				continue
			end
			local survived, room, x = try(rules, body, seen, first, second)
			-- survive longest, then keep the most room without wasting abilities or hugging the edges
			room -= (first.dash and 12 or second.dash and 4 or 0) + (first.slam and 6 or 0)
				+ (first.jump and body.grounded and 3 or 0) + math.abs(x - rules.width / 2) / 120
			if survived > bestTime or (survived == bestTime and room > bestRoom) then
				best, bestTime, bestRoom = first, survived, room
			end
		end
	end
	return best
end

return Bot
