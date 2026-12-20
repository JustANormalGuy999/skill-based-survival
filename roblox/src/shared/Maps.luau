-- The places you can play. Each has its own platforms, look and leaderboard.
-- laser: warning beam, warning line, outer glow, core, inner beam and sparks.
-- need: the best time (on any map) that unlocks it. move: how far a platform slides each way, and how fast.
local rgb = Color3.fromRGB

local Maps = {}

Maps.list = {
	{
		id = "city", name = "Neon City", need = 0,
		laser = { -- electric blue, bright enough to stand out from the blue city
			warn = rgb(0, 190, 255), thin = rgb(150, 235, 255), glow = rgb(0, 170, 255),
			core = rgb(0, 205, 255), mid = rgb(140, 235, 255), spark = rgb(160, 235, 255),
		},
		platforms = {
			{ x = 45, y = 420, w = 230 },
			{ x = 385, y = 300, w = 190 },
			{ x = 685, y = 420, w = 230 },
		},
	},
	{
		id = "lava", name = "Lava Peak", need = 20,
		laser = {
			warn = rgb(255, 20, 50), thin = rgb(255, 120, 135), glow = rgb(255, 20, 60),
			core = rgb(255, 31, 69), mid = rgb(255, 122, 140), spark = rgb(255, 138, 154),
		},
		platforms = {
			{ x = 50, y = 430, w = 160 },
			{ x = 265, y = 325, w = 130 },
			{ x = 565, y = 325, w = 130 },
			{ x = 750, y = 430, w = 160 },
		},
	},
	{
		id = "space", name = "Star Station", need = 30,
		laser = {
			warn = rgb(170, 50, 255), thin = rgb(215, 160, 255), glow = rgb(160, 40, 255),
			core = rgb(175, 60, 255), mid = rgb(215, 160, 255), spark = rgb(210, 160, 255),
		},
		platforms = {
			{ x = 80, y = 420, w = 200 },
			{ x = 390, y = 300, w = 180, move = 220, speed = 0.9 },
			{ x = 680, y = 420, w = 200 },
		},
	},
}

function Maps.get(id)
	for _, map in Maps.list do
		if map.id == id then
			return map
		end
	end
	return Maps.list[1]
end

return Maps
