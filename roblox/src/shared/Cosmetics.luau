-- Every color, hat and trail, and how each one is unlocked.
local rgb = Color3.fromRGB

local function item(id, name, stat, target, color)
	return { id = id, name = name, stat = stat, target = target, color = color }
end

local Cosmetics = {}

Cosmetics.gifts = { "wings", "jester", "vip", "tiara", "galaxy", "confetti" }

Cosmetics.sets = {
	color = {
		item("blue", "Classic Blue", nil, nil, rgb(47, 123, 255)),
		item("cyan", "Ice", "runs", 1, rgb(53, 214, 245)),
		item("green", "Lime", "best", 5, rgb(70, 217, 107)),
		item("orange", "Tangerine", "best", 10, rgb(255, 150, 51)),
		item("purple", "Grape", "best", 15, rgb(154, 92, 255)),
		item("pink", "Bubblegum", "runs", 10, rgb(255, 111, 181)),
		item("yellow", "Lemon", "jumps", 100, rgb(255, 216, 61)),
		item("white", "Ghost", "best", 25, rgb(232, 238, 252)),
		item("red", "Danger", "close", 15, rgb(255, 68, 89)),
		item("shadow", "Shadow", "total", 300, rgb(42, 47, 69)),
		item("rainbow", "Rainbow", "best", 35), -- cycles
		item("gold", "Solid Gold", "rank", 1, rgb(245, 185, 33)),
		item("galaxy", "Galaxy", "gift", "galaxy"), -- cycles
		item("flameorange", "Flame Orange", "streak", 5, rgb(255, 98, 20)),
		item("bluefire", "Blue Fire", "streak", 15, rgb(30, 150, 255)), -- flickers
		item("mint", "Mint", "challenges", 1, rgb(150, 255, 205)),
		item("peach", "Peach", "challenges", 10, rgb(255, 184, 150)),
		item("crimson", "Crimson", "challenges", 25, rgb(170, 20, 60)),
		item("navy", "Deep Sea", "challenges", 50, rgb(16, 110, 130)),
		item("magenta", "Magenta", "challenges", 100, rgb(235, 40, 210)),
		item("victory", "Victory Lime", "wins", 5, rgb(190, 235, 50)),
	},
	hat = {
		item("none", "No Hat"),
		item("cap", "Ball Cap", "runs", 1),
		item("beanie", "Beanie", "best", 5),
		item("headband", "Headband", "best", 10),
		item("party", "Party Hat", "best", 15),
		item("phones", "Headphones", "best", 20),
		item("glasses", "Smart Specs", "runs", 10),
		item("bow", "Bow", "runs", 25),
		item("propeller", "Propeller", "jumps", 250),
		item("tophat", "Top Hat", "best", 25),
		item("horns", "Little Horns", "close", 30),
		item("wizard", "Wizard Hat", "best", 30),
		item("viking", "Viking Helm", "best", 35),
		item("halo", "Halo", "best", 40),
		item("antenna", "Antenna", "total", 600),
		item("chef", "Chef Hat", "runs", 50),
		item("star", "Top 20 Star", "rank", 20),
		item("bronze", "Bronze Crown", "rank", 3),
		item("silver", "Silver Crown", "rank", 2),
		item("crown", "Champion Crown", "rank", 1),
		item("wings", "Golden Wings", "gift", "wings"),
		item("jester", "Jester Hat", "gift", "jester"),
		item("embercrown", "Ember Crown", "streak", 10),
		item("flamehalo", "Flaming Halo", "streak", 25),
		item("laurel", "Victor's Laurel", "wins", 1),
		item("trophy", "Trophy Hat", "wins", 3),
		item("arena", "Arena Helmet", "wins", 10),
		item("vip", "VIP Shades", "gift", "vip"),
		item("tiara", "Diamond Tiara", "gift", "tiara"),
	},
	trail = {
		item("none", "No Trail"),
		item("fade", "Afterimage", "runs", 1),
		item("dots", "Bubbles", "best", 5),
		item("spark", "Sparks", "best", 15),
		item("fire", "Fire", "best", 20),
		item("snow", "Snow", "runs", 25),
		item("pixel", "Pixels", "jumps", 500),
		item("hearts", "Hearts", "total", 300),
		item("rainbow", "Rainbow", "best", 30),
		item("lightning", "Lightning", "best", 45),
		item("stars", "Stardust", "rank", 20),
		item("royal", "Royal Gold", "rank", 1),
		item("comet", "Comet", "streak", 3),
		item("aurora", "Aurora", "streak", 7),
		item("confetti", "Confetti", "gift", "confetti"),
	},
}

function Cosmetics.find(kind, id)
	for _, it in Cosmetics.sets[kind] do
		if it.id == id then
			return it
		end
	end
	return Cosmetics.sets[kind][1]
end

-- stats.bestRank is 0 until the player has been in the top 20
function Cosmetics.isUnlocked(it, stats, gifts)
	if not it.stat then
		return true
	end
	if it.stat == "gift" then
		return gifts ~= nil and table.find(gifts, it.target) ~= nil
	end
	if it.stat == "rank" then
		return stats.bestRank > 0 and stats.bestRank <= it.target
	end
	return (stats[it.stat] or 0) >= it.target
end

function Cosmetics.describe(it)
	local n = it.target
	if not it.stat then
		return "Free"
	elseif it.stat == "gift" then
		return "Admin gift only"
	elseif it.stat == "streak" then
		return `Play {n} days in a row`
	elseif it.stat == "challenges" then
		return n == 1 and "Finish a daily challenge" or `Finish {n} daily challenges`
	elseif it.stat == "wins" then
		return n == 1 and "Win a Last Cube Standing match" or `Win {n} Last Cube Standing matches`
	elseif it.stat == "runs" then
		return n == 1 and "Play your first run" or `Play {n} runs`
	elseif it.stat == "best" then
		return `Survive {n} seconds`
	elseif it.stat == "jumps" then
		return `Jump {n} times`
	elseif it.stat == "close" then
		return `Get {n} near misses`
	elseif it.stat == "total" then
		return `Survive {n / 60} minutes in total`
	elseif n == 20 then
		return "Reach the global top 20"
	end
	return `Reach {({ "1st", "2nd", "3rd" })[n]} place globally`
end

return Cosmetics
