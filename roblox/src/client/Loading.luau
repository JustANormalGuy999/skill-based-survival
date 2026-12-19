-- The loading screen: a spinning square that tries on a new look, above a filling bar.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ContentProvider = game:GetService("ContentProvider")

local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)
local Canvas = require(ReplicatedStorage.Shared.Canvas)
local Art = require(ReplicatedStorage.Shared.Art)
local UI = require(script.Parent.UI)

local SWAP = 1 -- seconds between looks
local HOLD = 0.6 -- seconds the full bar stays on screen

local rgb = Color3.fromRGB
local make, corner, frame = UI.make, UI.corner, UI.frame

local Loading = {}
Loading.__index = Loading

local function pick(kind, previous)
	local items = Cosmetics.sets[kind]
	local id = previous
	while id == previous do
		id = items[math.random(#items)].id
	end
	return id
end

-- Puts the screen up and keeps it animating. The bar only moves when something has actually loaded.
function Loading.start(parent)
	local self = setmetatable({ target = 0, shown = 0, done = false }, Loading)
	local gui = make("ScreenGui", {
		Name = "Loading", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 10,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, parent)
	local backdrop = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0 }, gui)
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(rgb(0, 0, 0), rgb(13, 40, 130)) }, backdrop)

	local stage = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(960, 600), BackgroundTransparency = 1, ZIndex = 2,
	}, gui)
	local scale = make("UIScale", {}, stage)

	-- the square sits in the middle of its holder, so rotating the holder spins it in place
	local holder = frame(stage, 360, 110, 240, 240)
	holder.BackgroundTransparency = 1
	local square = Canvas.new(holder)

	local track = frame(stage, 230, 420, 500, 30, rgb(0, 0, 0))
	corner(track, 15)
	make("UIStroke", { Color = rgb(47, 123, 255), Thickness = 2 }, track)
	local fill = frame(track, 0, 0, 0, 30, rgb(125, 211, 252))
	corner(fill, 15)
	local text = UI.label(stage, "LOADING... 0%", 0, 466, 960, 30, 20)

	local look = { color = "blue", hat = "none", trail = "none" }
	local elapsed, nextSwap = 0, SWAP
	self.gui, self.text, self.label = gui, text, ""
	self.connection = RunService.RenderStepped:Connect(function(dt)
		elapsed += dt
		if elapsed >= nextSwap then
			nextSwap += SWAP
			look.color = pick("color", look.color)
			look.hat = pick("hat", look.hat)
		end
		local view = workspace.CurrentCamera.ViewportSize
		scale.Scale = math.min(view.X / 960, view.Y / 600)

		square:begin()
		Art.drawAvatar(square, 120, 120, 90, look, { t = elapsed })
		square:finish()
		holder.Rotation = (elapsed * 180) % 360

		-- glide to the real progress
		self.shown = math.min(self.target, self.shown + dt * 1.2)
		fill.Size = UDim2.fromOffset(500 * self.shown, 30)
		fill.Visible = self.shown > 0.03
		text.Text = self.shown >= 1 and "READY!" or `{string.upper(self.label)}... {math.floor(self.shown * 100)}%`
	end)
	return self
end

-- call just before doing a piece of work; `fraction` is how much is finished so far
function Loading:step(fraction, label)
	self.target, self.label = fraction, label
	RunService.RenderStepped:Wait()
end

-- downloads each asset, moving the bar from `from` to `to`
function Loading:assets(list, from, to, label)
	for i, item in list do
		self:step(from + (to - from) * (i - 1) / #list, label)
		pcall(ContentProvider.PreloadAsync, ContentProvider, { item })
	end
	self:step(to, label)
end

-- fills the bar, leaves it up long enough to see, then removes the screen
function Loading:finish()
	self.target = 1
	while self.shown < 1 do
		RunService.RenderStepped:Wait()
	end
	task.wait(HOLD)
	self.connection:Disconnect()
	self.gui:Destroy()
	self.done = true
end

return Loading
