-- A short hands-on lesson for new players. The game reports what the player does with Tutorial.event,
-- and Tutorial.update says when to fire a practice laser. Nothing can zap you here.
local UserInputService = game:GetService("UserInputService")

local UI = require(script.Parent.UI)
local Sounds = require(script.Parent.Sounds)

local rgb = Color3.fromRGB
local touch = UserInputService.TouchEnabled

local STEPS = {
	{ event = "move", need = 60, text = touch and "Hold < or > to move" or "Move with A and D, or the arrow keys" },
	{ event = "jump", need = 3, text = touch and "Tap ^ to jump. Try the platforms!" or "Jump with W or Space. Try the platforms!" },
	{ event = "dash", need = 2, text = touch and "Tap >> to dash. You can't be zapped mid-dash." or "Dash with Shift or left click. You can't be zapped mid-dash." },
	{ event = "slam", need = 2, text = touch and "Jump, then tap v to slam down" or "Jump, then press S to slam down" },
	{ event = "dodge", need = 3, laser = 1.5, text = "A faint red beam is a warning. Get out before it fires!" },
	{ event = "perfect", need = 1, laser = 1.6, mixed = true, tries = 6,
		text = "Pro move: dash THROUGH a laser just as it fires to recharge your dash" },
}

local Tutorial = {}
Tutorial.active = false

local panel, heading, message, counter, onDone
local index, progress, misses, wait, ending = 1, 0, 0, 0, nil

local function refresh()
	local step = STEPS[index]
	heading.Text = `HOW TO PLAY  {index}/{#STEPS}`
	message.Text = step.text
	counter.Text = (step.need > 1 and step.event ~= "move") and `{progress} / {step.need}` or ""
end

local function advance()
	Sounds.play("perfect", 0.9)
	index += 1
	progress, misses, wait = 0, 0, 1.2
	if STEPS[index] then
		refresh()
	else
		ending = 2.5
		heading.Text = "NICE!"
		message.Text = "You're ready. Survive as long as you can!"
		counter.Text = ""
	end
end

local function complete()
	Tutorial.stop()
	onDone()
end

-- done: called when the lesson is finished or skipped
function Tutorial.init(stage, done)
	onDone = done
	panel = UI.frame(stage, 180, 84, 600, 104, rgb(8, 18, 56), 9)
	panel.BackgroundTransparency = 0.1
	panel.Visible = false
	UI.corner(panel, 14)
	UI.make("UIStroke", { Color = rgb(111, 168, 255), Thickness = 2 }, panel)
	heading = UI.label(panel, "", 0, 8, 600, 20, 14, rgb(255, 212, 94))
	message = UI.label(panel, "", 20, 30, 560, 46, 19)
	counter = UI.label(panel, "", 0, 78, 600, 20, 14, UI.muted)
	UI.button(panel, "Skip", 530, 8, 60, 26, complete, 13)
end

function Tutorial.start()
	Tutorial.active = true
	index, progress, misses, wait, ending = 1, 0, 0, 0.8, nil
	panel.Visible = true
	refresh()
end

function Tutorial.stop()
	Tutorial.active = false
	if panel then
		panel.Visible = false
	end
end

function Tutorial.event(name)
	local step = STEPS[index]
	if not Tutorial.active or ending or not step then
		return
	end
	if name == step.event then
		progress += 1
		if progress >= step.need then
			advance()
		elseif step.event ~= "move" then
			refresh()
		end
	elseif name == "hit" and step.laser then
		counter.Text = "Zapped! In a real run that's game over."
		if step.tries then
			misses += 1
		end
	elseif name == "dodge" and step.tries then
		misses += 1
	end
	if step == STEPS[index] and step.tries and misses >= step.tries then
		advance() -- it's an advanced move; don't trap anyone here
	end
end

-- returns a practice laser to fire ({ kind, warn }) or nil
function Tutorial.update(dt)
	if not Tutorial.active then
		return nil
	end
	if ending then
		ending -= dt
		if ending <= 0 then
			complete()
		end
		return nil
	end
	local step = STEPS[index]
	wait -= dt
	if not step.laser or wait > 0 then
		return nil
	end
	wait = step.laser + 1.3
	local kind = (step.mixed or progress % 2 == 0) and "v" or "h"
	return { kind = kind, warn = step.laser }
end

return Tutorial
