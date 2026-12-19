-- Sound effects, made from the sounds that ship with Roblox by changing their pitch and volume.
local SoundService = game:GetService("SoundService")

local Sounds = {}
Sounds.muted = false

local list = {
	jump = { "action_jump.mp3", 0.5, 1.15 },
	land = { "action_jump_land.mp3", 0.35, 1.2 },
	dash = { "action_get_up.mp3", 0.7, 2.2 },
	slam = { "action_swim.mp3", 0.5, 1.8 },
	thud = { "action_jump_land.mp3", 1, 0.6 },
	warn = { "volume_slider.ogg", 0.25, 0.7 },
	fire = { "impact_explosion_03.mp3", 0.16, 2.4 },
	perfect = { "volume_slider.ogg", 0.9, 1.5 },
	die = { "oof.ogg", 0.8, 1 },
	best = { "volume_slider.ogg", 0.8, 1 },
	click = { "volume_slider.ogg", 0.4, 1.2 },
}

local sounds, last = {}, {}
for name, spec in list do
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = "rbxasset://sounds/" .. spec[1]
	sound.Volume = spec[2]
	sound.Parent = SoundService
	sounds[name] = sound
end

function Sounds.instances()
	local all = {}
	for _, sound in sounds do
		table.insert(all, sound)
	end
	return all
end

-- pitch multiplies the sound's usual speed
function Sounds.play(name, pitch)
	if Sounds.muted or os.clock() - (last[name] or 0) < 0.06 then
		return
	end
	last[name] = os.clock()
	local sound = sounds[name]
	sound.PlaybackSpeed = list[name][3] * (pitch or 1)
	SoundService:PlayLocalSound(sound)
end

-- three rising notes
function Sounds.fanfare()
	for i, pitch in { 1, 1.26, 1.5 } do
		task.delay((i - 1) * 0.11, Sounds.play, "best", pitch)
	end
end

return Sounds
