-- Daily challenges. Hundreds are built from the goals below; everyone gets the same 3 each day.
local Challenges = {}

-- stat: which number from a run counts. single: it has to happen in one run.
-- from, to, step: every amount that becomes its own challenge.
local GOALS = {
	{ stat = "seconds", single = true, from = 5, to = 60, step = 1, text = "Survive %d seconds in one run" },
	{ stat = "seconds", from = 30, to = 600, step = 10, text = "Survive %d seconds in total" },
	{ stat = "runs", from = 3, to = 30, step = 1, text = "Play %d runs" },
	{ stat = "jumps", from = 20, to = 400, step = 5, text = "Jump %d times" },
	{ stat = "jumps", single = true, from = 8, to = 60, step = 2, text = "Jump %d times in one run" },
	{ stat = "dashes", from = 5, to = 80, step = 1, text = "Dash %d times" },
	{ stat = "dashes", single = true, from = 3, to = 20, step = 1, text = "Dash %d times in one run" },
	{ stat = "slams", from = 3, to = 50, step = 1, text = "Slam %d times" },
	{ stat = "slams", single = true, from = 2, to = 12, step = 1, text = "Slam %d times in one run" },
	{ stat = "perfects", from = 2, to = 25, step = 1, text = "Get %d perfect dashes" },
	{ stat = "perfects", single = true, from = 2, to = 7, step = 1, text = "Get %d perfect dashes in one run" },
	{ stat = "close", from = 3, to = 50, step = 1, text = "Get %d near misses" },
	{ stat = "close", single = true, from = 2, to = 13, step = 1, text = "Get %d near misses in one run" },
	{ stat = "nodash", single = true, from = 5, to = 30, step = 1, text = "Survive %d seconds without dashing" },
	{ stat = "noslam", single = true, from = 5, to = 35, step = 1, text = "Survive %d seconds without slamming" },
	{ stat = "nojump", single = true, from = 3, to = 14, step = 1, text = "Survive %d seconds without jumping" },
}

Challenges.tiers = { "Easy", "Medium", "Hard" }

Challenges.count = 0
for _, goal in GOALS do
	Challenges.count += (goal.to - goal.from) // goal.step + 1
end

-- days start at midnight UTC
function Challenges.day()
	return os.time() // 86400
end

function Challenges.secondsLeft()
	return 86400 - os.time() % 86400
end

-- easy, medium and hard, from three different kinds of goal
function Challenges.forDay(day)
	local random = Random.new(day)
	local list, used = {}, {}
	for tier = 1, 3 do
		local goal
		repeat
			goal = GOALS[random:NextInteger(1, #GOALS)]
		until not used[goal.stat]
		used[goal.stat] = true

		local amounts = (goal.to - goal.from) // goal.step + 1
		local first = amounts * (tier - 1) // 3
		local last = math.max(first, amounts * tier // 3 - 1)
		local target = goal.from + goal.step * random:NextInteger(first, last)
		table.insert(list, {
			stat = goal.stat, single = goal.single, target = target, text = string.format(goal.text, target),
		})
	end
	return list
end

-- today's saved progress in a profile, started fresh when the day changes
function Challenges.progress(profile)
	local day = Challenges.day()
	if not profile.daily or profile.daily.day ~= day then
		profile.daily = { day = day, progress = { 0, 0, 0 }, done = { false, false, false } }
	end
	return profile.daily
end

-- add one finished run; returns the text of every challenge it completed
function Challenges.add(profile, run)
	local saved, finished = Challenges.progress(profile), {}
	for i, challenge in Challenges.forDay(saved.day) do
		if not saved.done[i] then
			local amount = run[challenge.stat] or 0
			local total = challenge.single and math.max(saved.progress[i], amount) or saved.progress[i] + amount
			saved.progress[i] = math.min(total, challenge.target)
			if total >= challenge.target then
				saved.done[i] = true
				profile.stats.challenges = (profile.stats.challenges or 0) + 1
				table.insert(finished, challenge.text)
			end
		end
	end
	return finished
end

return Challenges
