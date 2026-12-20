-- The daily challenges screen.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UI = require(script.Parent.UI)

local rgb = Color3.fromRGB

local Daily = {}

-- screen: the Frame to draw on. back: what the Back button does.
function Daily.build(screen, back)
	UI.label(screen, "DAILY CHALLENGES", 230, 20, 500, 40, 32)
	UI.button(screen, "Back", 830, 20, 100, 40, back)
	local resets = UI.label(screen, "", 0, 70, 960, 22, 15, UI.muted)

	local cards = {}
	for i = 1, 3 do
		local card = UI.frame(screen, 160, 112 + (i - 1) * 122, 640, 106, rgb(12, 22, 60), 5)
		UI.corner(card, 12)
		local tier = UI.label(card, "", 20, 12, 200, 20, 14, rgb(255, 212, 94))
		tier.TextXAlignment = Enum.TextXAlignment.Left
		local text = UI.label(card, "", 20, 36, 600, 26, 20)
		text.TextXAlignment = Enum.TextXAlignment.Left
		local bar = UI.frame(card, 20, 76, 480, 12, rgb(30, 45, 100), 6)
		UI.corner(bar, 6)
		local fill = UI.frame(bar, 0, 0, 0, 12, UI.primary, 7)
		UI.corner(fill, 6)
		local amount = UI.label(card, "", 510, 70, 110, 24, 15)
		cards[i] = { tier = tier, text = text, fill = fill, amount = amount }
	end

	local total = UI.label(screen, "", 0, 486, 960, 26, 18)
	UI.label(screen, "Challenges unlock cube colors. Playing days in a row unlocks streak rewards, from 2 days up to 25.", 0, 516, 960, 22, 15, UI.muted)

	-- today: profile.today from the server; done: how many ever completed
	return function(today, done)
		for i, card in cards do
			local challenge = today and today.list[i]
			card.tier.Text = challenge and challenge.tier or ""
			card.text.Text = challenge and challenge.text or "Loading..."
			local progress = challenge and challenge.progress or 0
			local share = challenge and math.clamp(progress / challenge.target, 0, 1) or 0
			card.fill.Size = UDim2.fromOffset(480 * share, 12)
			card.fill.BackgroundColor3 = share >= 1 and rgb(93, 255, 176) or UI.primary
			card.amount.Text = not challenge and "" or share >= 1 and "Done!"
				or `{math.floor(progress)} / {challenge.target}`
		end
		local left = today and today.secondsLeft
		resets.Text = left and string.format("New challenges in %dh %dm", left // 3600, left % 3600 // 60) or ""
		total.Text = `🔥 Daily streak: {today and today.streak or 0}    •    Challenges completed: {done or 0}`
	end
end

return Daily
