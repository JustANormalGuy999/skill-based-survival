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

-- the sky behind the whole window, with darkened edges
function Scenery.backdrop(gui)
	local sky = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0 }, gui)
	make("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, hex("#030718")),
			ColorSequenceKeypoint.new(0.55, hex("#0c2270")),
			ColorSequenceKeypoint.new(1, hex("#2a6ae0")),
		}),
	}, sky)
	for _, side in { { 0, 0, 0 }, { 1, 0.82, 180 } } do
		local edge = make("Frame", {
			Position = UDim2.fromScale(side[2], 0), Size = UDim2.fromScale(0.18, 1),
			BackgroundColor3 = Color3.new(), BorderSizePixel = 0,
		}, gui)
		fade(edge, side[3], 0.45, 1)
	end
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

-- returns the stars (to twinkle) and the disco overlay
function Scenery.build(stage, W, H, EDGE, platforms, ground)
	local random = Random.new(7) -- the same city every time

	local disco = frame(stage, -EDGE, -300, W + EDGE * 2, H + 600, Color3.new(), 0)
	disco.BackgroundTransparency = 0.6
	disco.Visible = false

	for x = -EDGE + 24, W + EDGE, 48 do
		local line = frame(stage, x, -100, 1, H + 100, rgb(150, 190, 255), 1)
		fade(line, 90, 1, 0.86)
	end
	for y = 240, ground.y, 48 do
		frame(stage, -EDGE, y, W + EDGE * 2, 1, rgb(150, 190, 255), 1).BackgroundTransparency = 0.93
	end

	local stars = {}
	for i = 1, 150 do
		local r = i % 25 == 0 and 3.4 or random:NextNumber(0.8, 2.2)
		local dot = frame(stage, random:NextNumber(-EDGE, W + EDGE), random:NextNumber(-60, 420), r, r, hex("#cfdcff"), 2)
		corner(dot, 2)
		table.insert(stars, { dot = dot, phase = random:NextNumber(0, 7) })
	end

	-- moon
	for i = 5, 1, -1 do
		disc(stage, 800, 122, 40 + i * 17, hex("#6fa8ff"), 0.045, 2)
	end
	local moon = disc(stage, 800, 122, 40, Color3.new(1, 1, 1), 1, 2)
	shade(moon, 60, "#f2f7ff", "#9dbcf5")
	for _, c in { { 786, 108, 9 }, { 812, 134, 6 }, { 814, 104, 4 } } do
		disc(stage, c[1], c[2], c[3], hex("#7f9fe0"), 0.45, 2)
	end

	city(stage, random, -EDGE, W + EDGE, ground.y, "#12307f", 90, 230, 0.35)
	city(stage, random, -EDGE - 20, W + EDGE, ground.y, "#0a1b54", 40, 130, 0.6)

	local haze = frame(stage, -EDGE, ground.y - 110, W + EDGE * 2, 110, hex("#4c8dff"), 2)
	fade(haze, 90, 1, 0.55)

	-- ground
	local floor = frame(stage, -EDGE, ground.y, W + EDGE * 2, H - ground.y + 300, nil, 3)
	shade(floor, 90, "#112763", "#02040d")
	for x = 0, W + EDGE * 2, 80 do
		local stripe = frame(floor, x, 6, 2, 60, hex("#3d74ff"), 3)
		fade(stripe, 90, 0.5, 1)
	end
	for i = 3, 1, -1 do
		local glow = frame(stage, -EDGE, ground.y - i * 4, W + EDGE * 2, i * 8, hex("#4d8dff"), 3)
		glow.BackgroundTransparency = 0.68 + i * 0.07
	end
	frame(floor, 0, 0, W + EDGE * 2, 3, hex("#c3dcff"), 4)

	-- platforms
	for _, p in platforms do
		for i = 4, 1, -1 do
			local glow = frame(stage, p.x - i * 5, p.y - i * 5, p.w + i * 10, 22 + i * 10, hex("#3d7dff"), 3)
			glow.BackgroundTransparency = 0.8 + i * 0.038
			corner(glow, 7 + i * 5)
		end
		local beam = frame(stage, p.x + 24, p.y + 20, p.w - 48, 46, hex("#4d8dff"), 3) -- light underneath
		fade(beam, 90, 0.72, 1)
		local block = frame(stage, p.x, p.y, p.w, 22, nil, 3)
		shade(block, 90, "#2a4fb0", "#070f30")
		corner(block, 7)
		make("UIStroke", { Color = hex("#4d8dff"), Thickness = 1, Transparency = 0.35 }, block)
		local top = frame(stage, p.x + 5, p.y, p.w - 10, 3, hex("#d5e8ff"), 3)
		corner(top, 2)
		for x = p.x + 18, p.x + p.w - 22, 26 do
			local light = frame(stage, x, p.y + 11, 9, 3, hex("#6fb0ff"), 3)
			light.BackgroundTransparency = 0.25
			corner(light, 2)
		end
	end

	return stars, disco
end

return Scenery
