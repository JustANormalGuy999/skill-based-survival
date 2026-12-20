-- The daily streak on the menu: a default cube on fire. The fire upgrades as the streak grows.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Canvas = require(ReplicatedStorage.Shared.Canvas)
local Art = require(ReplicatedStorage.Shared.Art)
local UI = require(script.Parent.UI)
local Sounds = require(script.Parent.Sounds)

local rgb = Color3.fromRGB
local PLAIN = { color = "blue", hat = "none", trail = "none" }
local TAU = math.pi * 2

-- from: days needed. halo: glow color. colors: { base, tip } of the outer, middle and core flames.
local function layers(a, b, c, d, e, f)
	return { { a, b }, { c, d }, { e, f } }
end
local TIERS = {
	{ from = 0, size = 0.9, glow = 0, halo = rgb(90, 100, 130),
		colors = layers(rgb(50, 55, 75), rgb(75, 80, 102), rgb(72, 78, 100), rgb(100, 106, 130), rgb(100, 108, 135), rgb(125, 132, 158)) },
	{ from = 1, size = 1, glow = 0.55, halo = rgb(255, 60, 20),
		colors = layers(rgb(200, 22, 18), rgb(255, 70, 30), rgb(255, 90, 20), rgb(255, 150, 30), rgb(255, 190, 60), rgb(255, 225, 110)) },
	{ from = 5, size = 1.1, glow = 0.8, halo = rgb(255, 190, 40),
		colors = layers(rgb(255, 140, 0), rgb(255, 200, 20), rgb(255, 215, 30), rgb(255, 240, 90), rgb(255, 250, 170), rgb(255, 255, 225)) },
	{ from = 10, size = 1.32, glow = 1, halo = rgb(255, 130, 10),
		colors = layers(rgb(235, 70, 0), rgb(255, 130, 0), rgb(255, 150, 0), rgb(255, 200, 20), rgb(255, 230, 70), rgb(255, 250, 170)) },
	{ from = 15, size = 1.38, glow = 1.1, halo = rgb(30, 120, 255), cutscene = "BLUE FLAME!",
		colors = layers(rgb(15, 50, 215), rgb(30, 110, 255), rgb(0, 150, 255), rgb(60, 205, 255), rgb(160, 240, 255), rgb(230, 255, 255)) },
	{ from = 25, size = 1.45, glow = 1.6, halo = rgb(170, 210, 255), ball = true, cutscene = "WHITE FIREBALL!", vanishes = true,
		colors = layers(rgb(120, 165, 255), rgb(175, 210, 255), rgb(205, 228, 255), rgb(235, 246, 255), rgb(255, 255, 255), rgb(255, 255, 255)) },
}

local function tierOf(streak)
	local found = 1
	for i, tier in TIERS do
		if streak >= tier.from then
			found = i
		end
	end
	return found
end

-- a canvas for the fire and one for the cube on top, both centred on the same point
local function newFire(parent, x, y, z)
	local root = UI.frame(parent, x, y, 0, 0, nil, z)
	root.BackgroundTransparency = 1
	return { flames = Canvas.new(root, 2), cube = Canvas.new(root, 3), drawn = -1 }
end

-- one flame: thin slices from a wide round bottom to a pointed tip, swaying more the higher they are
local function tongue(put, x, y, angle, length, width, colors, sway, phase, t, slices)
	local dx, dy = math.cos(angle), math.sin(angle)
	local lastX, lastY = x, y
	for i = 1, slices do
		local k = i / slices
		local off = sway * math.sin(k * 4.2 - t * 7 + phase) * k + sway * 0.6 * math.sin(phase * 1.7) * k * k
		local nextX, nextY = x + dx * length * k - dy * off, y + dy * length * k + dx * off
		local mid = (i - 0.5) / slices
		local wide = mid < 0.2 and width * math.sqrt(1 - ((0.2 - mid) / 0.2) ^ 2 * 0.75) or width * ((1 - mid) / 0.8) ^ 0.85
		local long = math.sqrt((nextX - lastX) ^ 2 + (nextY - lastY) ^ 2) + 1.6
		put((lastX + nextX) / 2, (lastY + nextY) / 2, long, math.max(wide, 0.8), colors[1]:Lerp(colors[2], mid), 1, 1.5,
			math.deg(math.atan2(nextY - lastY, nextX - lastX)))
		lastX, lastY = nextX, nextY
	end
end

-- x of its base, height, width, lean, phase: the middle one is tallest
local TONGUES = {
	{ -22, 42, 22, -0.3, 0.4 }, { 22, 46, 22, 0.3, 2.9 }, { -11, 62, 28, -0.14, 1.7 }, { 12, 56, 27, 0.18, 4.4 }, { 0, 78, 34, 0, 5.6 },
}
local UP = -math.pi / 2

local function drawFire(fire, tier, t, scale)
	if t - fire.drawn < 1 / 30 and t >= fire.drawn then
		return -- thirty times a second is plenty, and much easier on the computer
	end
	fire.drawn = t

	local c = fire.flames
	c:begin()
	if scale > 0.05 then
		-- everything is designed at normal size, then grown or shrunk around the middle of the cube
		local function put(x, y, w, h, color, alpha, radius, rotation)
			c:put(x * scale, 4 + (y - 4) * scale, w * scale, h * scale, color, alpha, radius * scale, rotation)
		end
		local size = tier.size
		if tier.glow > 0 then -- soft halo
			for i = 7, 1, -1 do
				local r = (16 + i * 8) * size * (1 + 0.03 * math.sin(t * 4 + i))
				put(0, tier.ball and -2 or -6, r * 2, r * 2, tier.halo, 0.04 * tier.glow, r, 0)
			end
		end
		for layer, colors in tier.colors do
			if tier.ball then
				-- a round ball of fire: a solid orb with flames curling off it, all drawn upward by the heat
				local R = ({ 38, 33, 28 })[layer]
				local reach = ({ 1, 0.8, 0.58 })[layer]
				for i = 0, 12 do
					local a = UP + i / 13 * math.pi * 2 + t * 0.35
					local up = math.max(0, -math.sin(a))
					local length = (20 + 40 * up * up + 6 * math.sin(t * 8 + i * 2.4)) * reach
					local lean = math.atan2(math.sin(a) * 0.55 - 1, math.cos(a) * 0.55)
					tongue(put, math.cos(a) * R * 0.72, 2 + math.sin(a) * R * 0.72, lean, length, R * 0.62, colors, 6.5,
						i * 1.9 + layer - 1, t, 18)
				end
				put(0, 2, R * 2, R * 2, colors[1]:Lerp(colors[2], 0.5), 1, R, 0)
			else
				local thin = ({ 1, 0.72, 0.45 })[layer]
				local short = ({ 1, 0.74, 0.5 })[layer]
				local near = ({ 1, 0.85, 0.65 })[layer]
				local base = 24 * math.min(size, 1.2)
				for j, f in TONGUES do
					local height = f[2] * size * short * (1 + 0.11 * math.sin(t * (7 + j) + f[5] * 2))
					tongue(put, f[1] * size * near, base, UP + f[4], height, f[3] * size * thin, colors,
						(j == 5 and 5.5 or 4) * size * thin, f[5] + (layer - 1) * 0.8, t, 24)
				end
				put(0, base - 2 * size, 68 * size * thin, 34 * size * thin, colors[1]:Lerp(colors[2], 0.15), 1, 17 * size * thin, 0)
			end
		end
		for i = 0, math.floor(3 + tier.glow * 7) do -- embers floating up
			local k = (t * 0.55 + i * 0.618) % 1
			local x = math.sin(i * 12.7) * 38 * size + math.sin(t * 3 + i) * 6 * k
			local s = (1 - k) * 4.5 + 1
			put(x, 14 - k * 95 * size, s, s, tier.colors[2][2]:Lerp(Color3.new(1, 1, 1), 0.3),
				tier.glow > 0 and math.min(1, (1 - k) * 1.6) or 0, 1, 45)
		end
	end
	c:finish()

	fire.cube:begin()
	-- the cube stays its own size while the fire around it shrinks and grows
	Art.drawAvatar(fire.cube, 0, 4, 44 * math.max(1, scale), PLAIN, { t = t, blink = t % 3.4 < 0.12 })
	fire.cube:finish()
end

local StreakBadge = {}

-- screen: the menu. x, y: the top left corner of the badge
function StreakBadge.build(screen, x, y)
	local badge = newFire(screen, x + 55, y + 64, 5)
	local number = UI.label(screen, "0", x, y + 98, 110, 28, 24)
	number.Font = Enum.Font.GothamBlack
	number.TextStrokeTransparency = 0.3
	UI.label(screen, "DAY STREAK", x, y + 123, 110, 14, 11, UI.muted)
	local hint = UI.label(screen, "", x - 20, y + 139, 220, 30, 13, rgb(255, 212, 94))
	hint.TextXAlignment = Enum.TextXAlignment.Left

	-- the cutscene covers the whole menu; a click skips it
	local shade = UI.make("TextButton", {
		Position = UDim2.fromOffset(-600, -300), Size = UDim2.fromOffset(2160, 1200), Text = "",
		AutoButtonColor = false, BackgroundColor3 = rgb(3, 6, 20), BackgroundTransparency = 0.08,
		BorderSizePixel = 0, ZIndex = 30, Visible = false, Selectable = false,
	}, screen)
	local big = newFire(shade, 600 + 480, 300 + 300, 2)
	local ring = UI.frame(shade, 600 + 480, 300 + 300, 0, 0, nil, 4)
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.BackgroundTransparency = 1
	UI.corner(ring, 2000)
	local ringStroke = UI.make("UIStroke", { Thickness = 10 }, ring)
	local title = UI.label(shade, "", 600, 300 + 470, 960, 60, 46)
	title.Font = Enum.Font.GothamBlack
	local days = UI.label(shade, "", 600, 300 + 530, 960, 30, 20, UI.muted)

	local seen -- the streak last drawn
	local cut -- the cutscene being played: { from, to, start, streak, burst }
	shade.Activated:Connect(function()
		if cut and cut.burst then
			cut = nil
		end
	end)

	local self = {}

	-- play the cutscene for reaching `streak`, coming from a streak of `before`
	local function celebrate(before, streak, t)
		big.drawn = -1
		cut = { from = TIERS[tierOf(before)], to = TIERS[tierOf(streak)], start = t, streak = streak }
	end

	-- call every frame while the menu is up
	function self.draw(streak, t)
		if seen and streak > seen and tierOf(streak) > tierOf(seen) and TIERS[tierOf(streak)].cutscene then
			celebrate(seen, streak, t)
		end
		seen = streak

		local index = tierOf(streak)
		if not cut then
			drawFire(badge, TIERS[index], t, 1)
		end
		number.Text = tostring(streak)
		number.TextColor3 = index == 1 and UI.muted or TIERS[index].halo
		local after = TIERS[index + 1]
		hint.Text = after and `{after.from - streak} more to upgrade your flame!` or "MAX FLAME! 🔥"

		shade.Visible = cut ~= nil
		if not cut then
			return
		end
		local age = t - cut.start
		-- a white fireball goes out completely and waits a moment before it bursts
		local burstAt = cut.to.vanishes and 1.6 or 1
		if age < burstAt then
			local smallest = cut.to.vanishes and 0 or 0.2
			drawFire(big, cut.from, t, math.max(smallest, 2.2 * (1 - age)))
			title.Text, days.Text = "", ""
			ring.Visible = false
		else
			if not cut.burst then
				cut.burst = true
				Sounds.play("thud")
				Sounds.fanfare()
			end
			local k = age - burstAt
			-- shoots out past its size, then settles
			local grow = k < 0.25 and k / 0.25 * 2.9 or math.max(2.2, 2.9 - (k - 0.25) * 2)
			drawFire(big, cut.to, t, grow)
			ring.Visible = k < 0.6
			ring.Size = UDim2.fromOffset(40 + k * 1500, 40 + k * 1500)
			ringStroke.Color = cut.to.halo
			ringStroke.Transparency = math.clamp(k / 0.6, 0, 1)
			title.Text = cut.to.cutscene
			title.TextColor3 = cut.to.halo
			days.Text = `{cut.streak} day streak!  (click to close)`
			if k > 4 then
				cut = nil
			end
		end
	end

	-- for the admin: show each flame in turn, cutscenes included
	local shown = 0
	local PREVIEW = { 1, 5, 10, 15, 25 }
	function self.preview(t)
		shown = (shown + 1) % (#PREVIEW + 1)
		local streak = PREVIEW[shown]
		if not streak then -- after the last one, go back to the real streak
			seen, cut = nil, nil
			return nil
		end
		if TIERS[tierOf(streak)].cutscene then
			celebrate(PREVIEW[shown - 1] or 0, streak, t)
		end
		seen = streak
		badge.drawn = -1
		return streak
	end

	return self
end

return StreakBadge
