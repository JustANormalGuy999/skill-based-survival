-- drawAvatar and drawTrail, ported from the web game's cosmetics.js.
local Cosmetics = require(script.Parent.Cosmetics)

local rgb = Color3.fromRGB
local hex = Color3.fromHex
local PI, TAU = math.pi, math.pi * 2
local WHITE, DARK = Color3.new(1, 1, 1), rgb(11, 15, 30)

local Art = {}

-- the web game used HSL; Roblox takes HSV
local function hsl(h, s, l)
	local v = l + s * math.min(l, 1 - l)
	return Color3.fromHSV((h % 360) / 360, v == 0 and 0 or 2 * (1 - l / v), v)
end

function Art.fill(id, t)
	if id == "galaxy" then
		return hsl(255 + math.sin(t * 1.7) * 45, 0.8, 0.48)
	elseif id == "rainbow" then
		return hsl(t * 80, 0.9, 0.6)
	elseif id == "bluefire" then
		return hsl(208 + math.sin(t * 5) * 16 + math.sin(t * 13) * 6, 1, 0.55 + math.sin(t * 9) * 0.07)
	end
	return Cosmetics.find("color", id).color
end

local function dome(c, x, y, rx, ry, color)
	local points = {}
	for i = 0, 16 do
		local a = PI + PI * i / 16
		table.insert(points, { x + math.cos(a) * rx, y + math.sin(a) * ry })
	end
	c:poly(points, color)
end

local function star(c, x, y, r, color, alpha)
	local points = {}
	for i = 0, 9 do
		local a = -PI / 2 + i * PI / 5
		local d = i % 2 == 1 and r * 0.45 or r
		table.insert(points, { x + math.cos(a) * d, y + math.sin(a) * d })
	end
	c:poly(points, color, alpha)
end

local function crown(c, fill, edge, gem)
	c:poly({ { -0.38, -0.48 }, { -0.44, -0.86 }, { -0.2, -0.66 }, { 0, -0.96 }, { 0.2, -0.66 }, { 0.44, -0.86 }, { 0.38, -0.48 } }, fill, 1, edge)
	c:rect(-0.39, -0.54, 0.78, 0.1, edge, 1, 0.03)
	c:circle(0, -0.65, 0.065, gem)
	for _, p in { { -0.44, -0.86 }, { 0, -0.96 }, { 0.44, -0.86 } } do
		c:circle(p[1], p[2], 0.055, fill)
	end
end

-- a small pointed flame standing on (x, y)
local function flame(c, x, y, w, h, lean, outer, inner)
	c:poly({ { x - w, y }, { x - w * 0.7, y - h * 0.45 }, { x + lean, y - h }, { x + w * 0.75, y - h * 0.4 }, { x + w, y },
		{ x, y + w * 0.5 } }, outer)
	c:poly({ { x - w * 0.5, y }, { x + lean * 0.5, y - h * 0.55 }, { x + w * 0.5, y }, { x, y + w * 0.25 } }, inner)
end

local hats = {
	laurel = function(c, t)
		for _, side in { -1, 1 } do
			for i = 0, 5 do
				local a = PI * (0.08 + i * 0.075)
				local x, y = side * math.cos(a) * 0.5, -0.4 - math.sin(a) * 0.42
				c:poly({ { x, y - 0.1 }, { x + side * 0.1, y }, { x, y + 0.1 }, { x - side * 0.05, y } }, i % 2 == 0 and hex("#3fae4a") or hex("#2c8a39"))
			end
			c:circle(side * 0.5, -0.4, 0.045, hex("#f5b921"))
		end
		c:circle(0, -0.84 + math.sin(t * 4) * 0.01, 0.045, hex("#f5b921"))
	end,
	trophy = function(c, t)
		local gold, dark = hex("#f5b921"), hex("#c98a10")
		c:circle(-0.2, -0.76, 0.07, dark)
		c:circle(0.2, -0.76, 0.07, dark)
		c:poly({ { -0.18, -0.9 }, { 0.18, -0.9 }, { 0.12, -0.68 }, { -0.12, -0.68 } }, gold)
		c:rect(-0.04, -0.68, 0.08, 0.1, dark, 1, 0.01)
		c:rect(-0.15, -0.58, 0.3, 0.07, gold, 1, 0.02)
		c:circle(-0.07, -0.82, 0.03, WHITE)
		local glint = (math.sin(t * 5) + 1) / 2
		star(c, 0.2, -0.95, 0.07 * glint, WHITE, glint)
	end,
	arena = function(c, t)
		dome(c, 0, -0.45, 0.43, 0.36, hex("#a7b0c4"))
		c:rect(-0.45, -0.52, 0.9, 0.09, hex("#4c566e"), 1, 0.02)
		c:rect(-0.03, -0.48, 0.06, 0.2, hex("#4c566e"), 1, 0.01)
		local w = math.sin(t * 6) * 0.04
		c:poly({ { -0.32, -0.72 }, { -0.12, -1.0 + w }, { 0.12, -1.0 - w }, { 0.32, -0.72 } }, hex("#e5383b"))
		c:poly({ { -0.2, -0.74 }, { 0, -0.92 }, { 0.2, -0.74 } }, hex("#ff7a85"))
	end,
	embercrown = function(c, t)
		for i, x in { -0.3, 0, 0.3 } do
			local h = (i == 2 and 0.46 or 0.32) + math.sin(t * 9 + i * 2) * 0.05
			flame(c, x, -0.6, 0.11, h, math.sin(t * 7 + i) * 0.06, hex("#ff5a14"), hex("#ffd83d"))
		end
		c:poly({ { -0.42, -0.48 }, { -0.46, -0.7 }, { -0.22, -0.6 }, { 0, -0.74 }, { 0.22, -0.6 }, { 0.46, -0.7 }, { 0.42, -0.48 } },
			hex("#3a1410"), 1, hex("#ff8a2a"))
		c:circle(0, -0.57, 0.06, hex("#ffd83d"))
	end,
	flamehalo = function(c, t)
		local y = -0.82 + math.sin(t * 3) * 0.04
		for i = 0, 6 do
			local a = PI * i / 6
			local h = 0.2 + math.sin(t * 10 + i * 1.9) * 0.06
			flame(c, -math.cos(a) * 0.4, y - math.sin(a) * 0.1, 0.075, h, math.sin(t * 6 + i) * 0.05, hex("#9fc6ff"), WHITE)
		end
		c:arc(0, y, 0.42, 0.13, 0, TAU, rgb(190, 220, 255), 0.17, 0.35)
		c:arc(0, y, 0.42, 0.13, 0, TAU, WHITE, 0.07)
	end,
	cap = function(c)
		dome(c, 0, -0.47, 0.38, 0.3, hex("#e5383b"))
		c:rect(0.1, -0.54, 0.56, 0.1, hex("#b21e2b"), 1, 0.05)
		c:circle(0, -0.77, 0.05, WHITE)
	end,
	beanie = function(c)
		dome(c, 0, -0.46, 0.46, 0.4, hex("#2fb8a6"))
		c:rect(-0.5, -0.55, 1, 0.16, hex("#1e8577"), 1, 0.06)
		c:circle(0, -0.88, 0.11, hex("#eafffb"))
	end,
	headband = function(c, t)
		c:rect(-0.52, -0.42, 1.04, 0.13, hex("#ff4459"), 1, 0.03)
		local w = math.sin(t * 8) * 0.05
		c:poly({ { -0.5, -0.4 }, { -0.82, -0.5 + w }, { -0.76, -0.37 + w } }, hex("#ff4459"))
		c:poly({ { -0.5, -0.34 }, { -0.8, -0.24 - w }, { -0.7, -0.14 - w } }, hex("#d92c43"))
	end,
	party = function(c)
		c:poly({ { -0.3, -0.48 }, { 0, -1.08 }, { 0.3, -0.48 } }, hex("#9a5cff"))
		c:poly({ { -0.2, -0.68 }, { -0.14, -0.8 }, { 0.14, -0.8 }, { 0.2, -0.68 } }, hex("#ffd83d"))
		c:circle(0, -1.08, 0.09, hex("#ff6fb5"))
	end,
	phones = function(c)
		c:arc(0, -0.12, 0.57, 0.54, PI, TAU, hex("#c9d4f2"), 0.09)
		c:rect(-0.68, -0.25, 0.22, 0.42, hex("#ff6fb5"), 1, 0.09)
		c:rect(0.46, -0.25, 0.22, 0.42, hex("#ff6fb5"), 1, 0.09)
	end,
	glasses = function(c)
		for _, x in { -0.2, 0.2 } do
			c:rect(x - 0.17, -0.25, 0.34, 0.32, rgb(170, 220, 255), 0.18, 0.09)
			c:outline(x - 0.17, -0.25, 0.34, 0.32, 0.09, DARK, 0.055)
		end
		c:rect(-0.04, -0.14, 0.08, 0.05, DARK, 1, 0.02)
	end,
	bow = function(c)
		c:poly({ { 0, -0.56 }, { -0.36, -0.76 }, { -0.36, -0.38 } }, hex("#ff4f9a"))
		c:poly({ { 0, -0.56 }, { 0.36, -0.76 }, { 0.36, -0.38 } }, hex("#ff4f9a"))
		c:circle(0, -0.56, 0.1, hex("#ffa6cd"))
	end,
	propeller = function(c, t)
		dome(c, 0, -0.47, 0.36, 0.24, hex("#ffd83d"))
		c:rect(-0.03, -0.86, 0.06, 0.18, hex("#c9d4f2"), 1, 0.02)
		local w = 0.08 + math.abs(math.cos(t * 14)) * 0.3
		c:ellipse(-w, -0.86, w, 0.07, hex("#ff4459"))
		c:ellipse(w, -0.86, w, 0.07, hex("#46d96b"))
	end,
	tophat = function(c)
		c:rect(-0.3, -1.05, 0.6, 0.56, hex("#141827"), 1, 0.05)
		c:rect(-0.3, -0.66, 0.6, 0.11, hex("#c22b45"))
		c:rect(-0.48, -0.55, 0.96, 0.1, hex("#141827"), 1, 0.05)
		c:rect(-0.23, -0.99, 0.06, 0.3, hex("#3b4468"), 1, 0.03)
	end,
	horns = function(c)
		c:poly({ { -0.44, -0.48 }, { -0.46, -0.82 }, { -0.18, -0.48 } }, hex("#ff4459"))
		c:poly({ { 0.44, -0.48 }, { 0.46, -0.82 }, { 0.18, -0.48 } }, hex("#ff4459"))
	end,
	wizard = function(c)
		c:poly({ { -0.4, -0.5 }, { 0.04, -1.16 }, { 0.22, -1.06 }, { 0.12, -0.98 }, { 0.4, -0.5 } }, hex("#3a3fbf"))
		c:rect(-0.56, -0.56, 1.12, 0.11, hex("#2b2f96"), 1, 0.055)
		star(c, -0.08, -0.7, 0.11, hex("#ffd83d"))
		star(c, 0.12, -0.86, 0.06, hex("#ffd83d"))
	end,
	viking = function(c)
		c:poly({ { -0.4, -0.6 }, { -0.74, -0.7 }, { -0.72, -1.02 }, { -0.56, -0.8 }, { -0.36, -0.76 } }, hex("#f3ead2"))
		c:poly({ { 0.4, -0.6 }, { 0.74, -0.7 }, { 0.72, -1.02 }, { 0.56, -0.8 }, { 0.36, -0.76 } }, hex("#f3ead2"))
		dome(c, 0, -0.46, 0.48, 0.38, hex("#8d99b3"))
		c:rect(-0.5, -0.53, 1, 0.12, hex("#5d6884"), 1, 0.03)
		for _, x in { -0.3, 0, 0.3 } do
			c:circle(x, -0.47, 0.035, hex("#e4e9f5"))
		end
	end,
	halo = function(c, t)
		local y = -0.82 + math.sin(t * 3) * 0.04
		c:arc(0, y, 0.38, 0.11, 0, TAU, rgb(255, 221, 90), 0.17, 0.35)
		c:arc(0, y, 0.38, 0.11, 0, TAU, hex("#ffe27a"), 0.07)
	end,
	antenna = function(c, t)
		local x = math.sin(t * 5) * 0.08
		local px, py = 0, -0.5
		for i = 1, 6 do
			local k = i / 6
			local nx, ny = k * k * x, (1 - k) ^ 2 * -0.5 + 2 * (1 - k) * k * -0.72 + k * k * -0.9
			c:line(px, py, nx, ny, 0.06, hex("#c9d4f2"))
			px, py = nx, ny
		end
		c:circle(x, -0.93, 0.11, hex("#5dffb0"))
	end,
	chef = function(c)
		local white = hex("#f4f7ff")
		c:circle(-0.22, -0.82, 0.19, white)
		c:circle(0.22, -0.82, 0.19, white)
		c:circle(0, -0.9, 0.23, white)
		c:rect(-0.32, -0.82, 0.64, 0.36, white, 1, 0.04)
		c:rect(-0.32, -0.57, 0.64, 0.05, hex("#c3cce3"))
	end,
	star = function(c, t)
		local y = -0.82 + math.sin(t * 3) * 0.05
		c:circle(0, y, 0.24, hex("#ffd83d"), 0.2)
		star(c, 0, y, 0.22, hex("#ffd83d"))
	end,
	wings = function(c, t)
		local flap = math.sin(t * 6) * 0.08
		for _, s in { -1, 1 } do
			c:poly({ { s * 0.48, -0.1 }, { s * 0.98, -0.5 - flap }, { s * 0.86, -0.16 }, { s, -0.1 - flap },
				{ s * 0.78, 0.06 }, { s * 0.86, 0.2 }, { s * 0.48, 0.16 } }, hex("#ffd43b"), 1, hex("#c78a05"))
		end
	end,
	jester = function(c)
		c:poly({ { -0.42, -0.48 }, { -0.74, -0.86 }, { -0.14, -0.74 }, { 0, -0.48 } }, hex("#9a5cff"))
		c:poly({ { 0, -0.48 }, { 0.14, -0.74 }, { 0.74, -0.86 }, { 0.42, -0.48 } }, hex("#46d96b"))
		c:poly({ { -0.2, -0.48 }, { 0, -1.04 }, { 0.2, -0.48 } }, hex("#ff4459"))
		for _, p in { { -0.74, -0.86 }, { 0, -1.04 }, { 0.74, -0.86 } } do
			c:circle(p[1], p[2], 0.08, hex("#ffd83d"))
		end
		c:rect(-0.46, -0.55, 0.92, 0.1, hex("#ffd83d"), 1, 0.04)
	end,
	vip = function(c)
		c:rect(-0.44, -0.23, 0.88, 0.08, hex("#ffd43b"), 1, 0.03)
		for _, x in { -0.21, 0.21 } do
			c:rect(x - 0.17, -0.23, 0.34, 0.27, hex("#14151f"), 1, 0.1)
			c:rect(x - 0.1, -0.18, 0.1, 0.05, WHITE, 1, 0.02)
		end
	end,
	tiara = function(c, t)
		c:arc(0, -0.34, 0.4, 0.22, PI * 1.1, PI * 1.9, hex("#e4efff"), 0.07)
		for _, p in { { -0.24, -0.6, 0.07 }, { 0, -0.68, 0.11 }, { 0.24, -0.6, 0.07 } } do
			local x, y, r = p[1], p[2], p[3]
			c:poly({ { x, y - r }, { x + r, y }, { x, y + r }, { x - r, y } }, hex("#7fe3ff"), 1, WHITE)
		end
		star(c, 0.12, -0.8, 0.05 + math.abs(math.sin(t * 4)) * 0.04, WHITE)
	end,
	bronze = function(c)
		crown(c, hex("#d08447"), hex("#8f5126"), hex("#7fe3ff"))
	end,
	silver = function(c)
		crown(c, hex("#dbe4f4"), hex("#8c99b5"), hex("#4d8dff"))
	end,
	crown = function(c)
		crown(c, hex("#ffd43b"), hex("#c78a05"), hex("#ff3355"))
	end,
}

-- x, y is the cube centre. opts: lookX, lookY, blink, dead, scared, t, sx, sy
function Art.drawAvatar(c, x, y, size, loadout, opts)
	opts = opts or {}
	local t = opts.t or 0
	local lookX, lookY = opts.lookX or 0, opts.lookY or 0
	local old = c:push(x, y, size * (opts.sx or 1), size * (opts.sy or 1))

	c:rect(-0.5, -0.5, 1, 1, Art.fill(loadout.color, t), 1, 0.16)
	c:rect(-0.5, 0.22, 1, 0.28, rgb(0, 0, 20), 0.18, 0.14)
	c:rect(-0.4, -0.43, 0.8, 0.09, WHITE, 0.28, 0.045)
	c:outline(-0.5, -0.5, 1, 1, 0.16, WHITE, 0.04, 0.8)

	for _, ex in { -0.2, 0.2 } do
		local ey = -0.09
		if opts.dead then
			c:line(ex - 0.09, ey - 0.09, ex + 0.09, ey + 0.09, 0.065, DARK)
			c:line(ex + 0.09, ey - 0.09, ex - 0.09, ey + 0.09, 0.065, DARK)
			c:rect(ex, ey, 0, 0, DARK, 0)
		elseif opts.blink then
			c:rect(ex - 0.12, ey - 0.025, 0.24, 0.05, DARK, 1, 0.025)
			c:rect(ex, ey, 0, 0, DARK, 0)
			c:rect(ex, ey, 0, 0, DARK, 0)
		else
			c:circle(ex, ey, opts.scared and 0.165 or 0.145, WHITE)
			c:circle(ex + lookX * 0.06, ey + lookY * 0.06, opts.scared and 0.055 or 0.078, DARK)
			c:circle(ex + lookX * 0.06 - 0.025, ey + lookY * 0.06 - 0.03, 0.025, WHITE)
		end
	end

	local hat = hats[loadout.hat]
	if hat then
		hat(c, t)
	end
	c:pop(old)
end

local function heart(c, hx, hy, s, alpha)
	local points = {}
	local function curve(a, b, d, e)
		for i = 0, 7 do
			local k = i / 7
			local u = 1 - k
			table.insert(points, {
				u ^ 3 * a[1] + 3 * u * u * k * b[1] + 3 * u * k * k * d[1] + k ^ 3 * e[1],
				u ^ 3 * a[2] + 3 * u * u * k * b[2] + 3 * u * k * k * d[2] + k ^ 3 * e[2],
			})
		end
	end
	curve({ hx, hy + s }, { hx - s * 1.8, hy - s * 0.2 }, { hx - s * 0.6, hy - s * 1.4 }, { hx, hy - s * 0.4 })
	curve({ hx, hy - s * 0.4 }, { hx + s * 0.6, hy - s * 1.4 }, { hx + s * 1.8, hy - s * 0.2 }, { hx, hy + s })
	c:poly(points, hex("#ff5c93"), alpha)
end

Art.hsl, Art.heart, Art.star = hsl, heart, star

-- still pictures of trails (the locker cards); moving trails are drawn by the client's Trail module
-- points are oldest to newest cube centres, each {x, y}
function Art.drawTrail(c, points, size, loadout, t)
	local id = loadout.trail
	local n = #points
	if id == "none" or n < 2 then
		return
	end

	if id == "rainbow" or id == "lightning" or id == "royal" then
		for i = 1, n - 1 do
			local a, b, k = points[i], points[i + 1], i / n
			local j, j0 = 0, 0
			if id == "lightning" then
				j = math.sin(i * 12.9 + t * 30) * size * 0.3
				j0 = math.sin((i - 1) * 12.9 + t * 30) * size * 0.3
			end
			local color = id == "rainbow" and hsl(i * 16 + t * 120, 0.95, 0.62) or id == "royal" and hex("#ffd43b") or hex("#9fe8ff")
			local width = id == "lightning" and 1 + k * 3 or size * k * 0.7
			c:line(a[1], a[2] + j0, b[1], b[2] + j, width, color, k * 0.85)
			if id == "royal" and i % 3 == 0 then
				star(c, b[1], b[2] + math.sin(i * 7 + t * 9) * size * 0.4, 2 + k * 4, hex("#fff3bd"), k * 0.85)
			end
		end
		return
	end

	for i = 0, n - 2, id == "fade" and 3 or 2 do
		local p, k = points[i + 1], (i + 1) / n
		local wob = math.sin(i * 7.3 + t * 6) * size * 0.28
		local alpha = k * 0.8
		local x, y = p[1], p[2]
		if id == "fade" then
			local s = size * (0.5 + k * 0.45)
			c:rect(x - s / 2, y - s / 2, s, s, Art.fill(loadout.color, t), alpha, s * 0.16)
		elseif id == "comet" then
			c:circle(x + wob * 0.15, y + wob * 0.15, size * 0.42 * k, hex("#6fd8ff"), alpha * 0.55)
			c:circle(x, y, size * 0.22 * k, WHITE, alpha)
		elseif id == "aurora" then
			c:rect(x - size * 0.12, y - size * 0.35 * k + wob * 0.4, size * 0.24, size * 0.7 * k, hsl(140 + math.sin(i * 0.5 + t * 2) * 90, 0.9, 0.62), alpha * 0.7, size * 0.12)
		elseif id == "dots" then
			c:circle(x + wob * 0.4, y + wob, size * 0.16 * k + 1, hex("#8fd3ff"), alpha)
		elseif id == "spark" then
			c:rect(x + wob, y - wob * 0.6, 3 + k * 4, 3 + k * 4, i % 4 ~= 0 and hex("#ffe066") or WHITE, alpha, 1)
		elseif id == "fire" then
			local color = k > 0.7 and hex("#ffd83d") or k > 0.4 and hex("#ff8a2a") or hex("#e5383b")
			c:circle(x + wob * 0.3, y - (1 - k) * size * 0.7, size * 0.34 * k, color, alpha)
		elseif id == "snow" then
			c:circle(x + wob, y + (1 - k) * size * 0.6, 1.5 + k * 3, hex("#f4f9ff"), alpha)
		elseif id == "pixel" then
			local s = size * 0.28
			c:rect(math.round((x + wob) / s) * s, math.round(y / s) * s, s, s, hsl(200 + (i % 5) * 18, 0.95, 0.62), alpha)
		elseif id == "hearts" then
			heart(c, x + wob * 0.5, y + wob * 0.5, size * (0.12 + k * 0.14), alpha)
		elseif id == "confetti" then
			c:rect(x + wob, y - wob * 0.7, 3 + k * 4, 2 + k * 2, hsl(i * 67, 0.95, 0.62), alpha, 1)
		elseif id == "stars" then
			star(c, x + wob, y - wob * 0.5, 3 + k * 6, i % 4 ~= 0 and WHITE or hex("#ffd83d"), alpha)
		end
	end
end

return Art
