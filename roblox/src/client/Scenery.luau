-- Everything that stands still: sky, moon, city, platforms and ground.
local UI = require(script.Parent.UI)

local rgb = Color3.fromRGB
local hex = Color3.fromHex
local make, corner, frame = UI.make, UI.corner, UI.frame

local Scenery = {}

local function fade(object, rotation, from, to)
	make("UIGradient", { Rotation = rotation, Transparency = NumberSequence.new(from, to) }, object)
end

local function shade(object, rotation, top, bottom)
	object.BackgroundColor3 = Color3.new(1, 1, 1)
	make("UIGradient", { Rotation = rotation, Color = ColorSequence.new(hex(top), hex(bottom)) }, object)
end

local function disc(parent, x, y, r, color, alpha, z)
	local f = frame(parent, x - r, y - r, r * 2, r * 2, color, z)
	f.BackgroundTransparency = 1 - alpha
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, f)
	return f
end

-- the colors of each map
local THEMES = {
	city = {
		sky = { "#030718", "#0c2270", "#2a6ae0" }, lines = rgb(150, 190, 255), star = "#cfdcff", accent = "#4d8dff",
		moon = { "#f2f7ff", "#9dbcf5", "#7f9fe0", "#6fa8ff" }, haze = "#4c8dff", floor = { "#112763", "#02040d" },
		stripe = "#3d74ff", edge = "#c3dcff", block = { "#2a4fb0", "#070f30" }, top = "#d5e8ff", light = "#6fb0ff",
	},
	lava = {
		sky = { "#140303", "#4a0c0c", "#d8501a" }, lines = rgb(255, 160, 110), star = "#ffb27a", accent = "#ff6a2a",
		moon = { "#ffd9a0", "#ff7a3a", "#d8541f", "#ff6a2a" }, haze = "#ff5a1a", floor = { "#8a2408", "#1a0502" },
		stripe = "#ffa02a", edge = "#ffd36a", block = { "#5a241c", "#1c0806" }, top = "#ffb04a", light = "#ff6a2a",
	},
	space = {
		sky = { "#02010a", "#140a34", "#3a1f73" }, lines = rgb(190, 160, 255), star = "#ffffff", accent = "#a678ff",
		moon = { "#e8d8ff", "#8a5cf0", "#7448d8", "#a678ff" }, haze = "#8a5cf0", floor = { "#2b2350", "#07050f" },
		stripe = "#7ff0ff", edge = "#d8c8ff", block = { "#5a5f7a", "#161826" }, top = "#7ff0ff", light = "#7ff0ff",
	},
}

-- the sky behind the whole window, with darkened edges
function Scenery.backdrop(gui)
	local sky = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0 }, gui)
	local gradient = make("UIGradient", { Rotation = 90 }, sky)
	for _, side in { { 0, 0, 0 }, { 1, 0.82, 180 } } do
		local edge = make("Frame", {
			Position = UDim2.fromScale(side[2], 0), Size = UDim2.fromScale(0.18, 1),
			BackgroundColor3 = Color3.new(), BorderSizePixel = 0,
		}, gui)
		fade(edge, side[3], 0.45, 1)
	end
	return gradient
end

function Scenery.paintSky(gradient, id)
	local sky = THEMES[id].sky
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, hex(sky[1])),
		ColorSequenceKeypoint.new(0.55, hex(sky[2])),
		ColorSequenceKeypoint.new(1, hex(sky[3])),
	})
end

-- volcanoes are squares stood on a corner, so the ground hides their bottom half
local function mountains(stage, random, from, to, base, color, small, big, lava)
	local x = from
	while x < to do
		local side = random:NextInteger(small, big)
		local rock = frame(stage, x - side / 2, base - side / 2, side, side, hex(color), 2)
		rock.Rotation = 45
		if lava and random:NextNumber() < 0.45 then
			local tip = base - side * 0.707
			local cap = frame(stage, x - 11, tip + 5, 22, 22, hex("#ff8a2a"), 2)
			cap.Rotation = 45
			for i = 3, 1, -1 do
				disc(stage, x, tip + 4, 6 + i * 8, hex("#ff5a1a"), 0.09, 2)
			end
		end
		x += random:NextInteger(side // 2, side)
	end
end

local function planet(stage, x, y, r, color, ring)
	disc(stage, x, y, r, hex(color), 1, 2)
	local band = frame(stage, x - r * 1.8, y - r * 0.14, r * 3.6, r * 0.28, hex(ring), 2)
	band.Rotation = -18
	band.BackgroundTransparency = 0.25
	corner(band, r)
end

local function city(stage, random, from, to, base, color, minH, maxH, windowAlpha)
	local x = from
	while x < to do
		local w, h = random:NextInteger(34, 84), random:NextInteger(minH, maxH)
		local tower = frame(stage, x, base - h, w, h, hex(color), 2)
		if random:NextNumber() < 0.3 then
			frame(tower, w / 2 - 1, -14, 2, 14, hex(color), 2)
			disc(tower, w / 2, -15, 2, hex("#ff5c7a"), 0.9, 2)
		end
		for wy = 10, h - 12, 16 do
			for wx = 7, w - 10, 13 do
				if random:NextNumber() < 0.16 then
					local lit = frame(tower, wx, wy, 4, 6, hex(random:NextNumber() < 0.8 and "#8fc4ff" or "#ffd98a"), 2)
					lit.BackgroundTransparency = 1 - windowAlpha
				end
			end
		end
		x += w + random:NextInteger(2, 14)
	end
end

-- returns the stars (to twinkle), the disco overlay and one holder per platform (so they can move)
function Scenery.build(stage, W, H, EDGE, platforms, ground, id)
	local theme = THEMES[id]
	local random = Random.new(7) -- the same scenery every time

	local disco = frame(stage, -EDGE, -300, W + EDGE * 2, H + 600, Color3.new(), 0)
	disco.BackgroundTransparency = 0.6
	disco.Visible = false

	for x = -EDGE + 24, W + EDGE, 48 do
		local line = frame(stage, x, -100, 1, H + 100, theme.lines, 1)
		fade(line, 90, 1, 0.86)
	end
	for y = 240, ground.y, 48 do
		frame(stage, -EDGE, y, W + EDGE * 2, 1, theme.lines, 1).BackgroundTransparency = 0.93
	end

	local stars = {}
	for i = 1, id == "space" and 260 or 150 do
		local r = i % 25 == 0 and 3.4 or random:NextNumber(0.8, 2.2)
		local dot = frame(stage, random:NextNumber(-EDGE, W + EDGE), random:NextNumber(-60, 420), r, r, hex(theme.star), 2)
		corner(dot, 2)
		table.insert(stars, { dot = dot, phase = random:NextNumber(0, 7) })
	end

	-- moon
	for i = 5, 1, -1 do
		disc(stage, 800, 122, 40 + i * 17, hex(theme.moon[4]), 0.045, 2)
	end
	local moon = disc(stage, 800, 122, 40, Color3.new(1, 1, 1), 1, 2)
	shade(moon, 60, theme.moon[1], theme.moon[2])
	for _, c in { { 786, 108, 9 }, { 812, 134, 6 }, { 814, 104, 4 } } do
		disc(stage, c[1], c[2], c[3], hex(theme.moon[3]), 0.45, 2)
	end

	if id == "city" then
		city(stage, random, -EDGE, W + EDGE, ground.y, "#12307f", 90, 230, 0.35)
		city(stage, random, -EDGE - 20, W + EDGE, ground.y, "#0a1b54", 40, 130, 0.6)
	elseif id == "lava" then
		mountains(stage, random, -EDGE, W + EDGE, ground.y, "#4a120c", 170, 300, true)
		mountains(stage, random, -EDGE, W + EDGE, ground.y, "#240806", 80, 170, false)
	else
		planet(stage, 170, 200, 54, "#ff8a5c", "#ffd9a0")
		planet(stage, 1150, 300, 34, "#5cd0ff", "#d8f4ff")
		planet(stage, -260, 120, 26, "#8affb0", "#e0ffe8")
	end

	local haze = frame(stage, -EDGE, ground.y - 110, W + EDGE * 2, 110, hex(theme.haze), 2)
	fade(haze, 90, 1, 0.55)

	-- ground
	local floor = frame(stage, -EDGE, ground.y, W + EDGE * 2, H - ground.y + 300, nil, 3)
	shade(floor, 90, theme.floor[1], theme.floor[2])
	for x = 0, W + EDGE * 2, 80 do
		local stripe = frame(floor, x, 6, 2, 60, hex(theme.stripe), 3)
		fade(stripe, 90, 0.5, 1)
	end
	for i = 3, 1, -1 do
		local glow = frame(stage, -EDGE, ground.y - i * 4, W + EDGE * 2, i * 8, hex(theme.accent), 3)
		glow.BackgroundTransparency = 0.68 + i * 0.07
	end
	frame(floor, 0, 0, W + EDGE * 2, 3, hex(theme.edge), 4)

	-- platforms
	local holders = {}
	for index, p in platforms do
		local holder = frame(stage, 0, 0, W, H, nil, 3)
		holder.BackgroundTransparency = 1
		holders[index] = holder
		for i = 4, 1, -1 do
			local glow = frame(holder, p.x - i * 5, p.y - i * 5, p.w + i * 10, 22 + i * 10, hex(theme.accent), 3)
			glow.BackgroundTransparency = 0.8 + i * 0.038
			corner(glow, 7 + i * 5)
		end
		local beam = frame(holder, p.x + 24, p.y + 20, p.w - 48, 46, hex(theme.accent), 3) -- light underneath
		fade(beam, 90, 0.72, 1)
		local block = frame(holder, p.x, p.y, p.w, 22, nil, 3)
		shade(block, 90, theme.block[1], theme.block[2])
		corner(block, 7)
		make("UIStroke", { Color = hex(theme.accent), Thickness = 1, Transparency = 0.35 }, block)
		local top = frame(holder, p.x + 5, p.y, p.w - 10, 3, hex(theme.top), 3)
		corner(top, 2)
		for x = p.x + 18, p.x + p.w - 22, 26 do
			local light = frame(holder, x, p.y + 11, 9, 3, hex(theme.light), 3)
			light.BackgroundTransparency = 0.25
			corner(light, 2)
		end
	end

	return stars, disco, holders
end

return Scenery
