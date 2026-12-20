-- The "you're this close" bar on the game over screen.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)
local UI = require(script.Parent.UI)

local rgb = Color3.fromRGB
local WIDTH = 440

local WORDS = {
	runs = "Play %d more runs",
	best = "Survive %d more seconds in one run",
	jumps = "Jump %d more times",
	close = "Get %d more near misses",
	total = "Survive %d more seconds in total",
	challenges = "Finish %d more daily challenges",
	streak = "Play %d more days in a row",
}
local KIND_NAMES = { color = "color", hat = "hat", trail = "trail" }

local NextUnlock = {}

-- the locked item the player is furthest along towards
local function closest(stats)
	local best, share = nil, -1
	for kind, items in Cosmetics.sets do
		for _, it in items do
			if WORDS[it.stat] then
				local have = stats[it.stat] or 0
				local done = have / it.target
				if done < 1 and (done > share or (done == share and it.name < best.it.name)) then
					best, share = { kind = kind, it = it, left = it.target - have }, done
				end
			end
		end
	end
	return best, share
end

function NextUnlock.build(screen)
	local text = UI.label(screen, "", 0, 458, 960, 22, 16)
	local bar = UI.frame(screen, (960 - WIDTH) / 2, 488, WIDTH, 12, rgb(30, 45, 100), 6)
	UI.corner(bar, 6)
	local fill = UI.frame(bar, 0, 0, 0, 12, rgb(255, 212, 94), 7)
	UI.corner(fill, 6)

	-- stats: the player's, or nil to hide the bar
	return function(stats)
		local next_, share
		if stats then
			next_, share = closest(stats)
		end
		bar.Visible = next_ ~= nil
		if not next_ then
			text.Text = ""
			return
		end
		local words = string.format(WORDS[next_.it.stat], math.ceil(next_.left))
		text.Text = `{words} to get the {next_.it.name} {KIND_NAMES[next_.kind]}!`
		fill.Size = UDim2.fromOffset(WIDTH * math.clamp(share, 0, 1), 12)
	end
end

return NextUnlock
