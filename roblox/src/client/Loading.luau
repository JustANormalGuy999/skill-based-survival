-- The loading screen: a spinning square that tries on a new look, above a filling bar.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)
local Canvas = require(ReplicatedStorage.Shared.Canvas)
local Art = require(ReplicatedStorage.Shared.Art)
local UI = require(script.Parent.UI)

local DURATION = 6 -- seconds the bar takes to fill
local SWAP = 1.5 -- seconds between looks

local rgb = Color3.fromRGB
local make, corner, frame = UI.make, UI.corner, UI.frame

local Loading = {}

local function pick(kind, previous)
	local items = Cosmetics.sets[kind]
	local id = previous
	while id == previous do
		id = items[math.random(#items)].id
	end
	return id
end

-- Shows the screen until the bar is full and `fetch` has returned, then returns its result.
function Loading.run(parent, fetch)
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
	UI.label(stage, "LOADING...", 0, 466, 960, 30, 20)

	local result
	task.spawn(function()
		result = fetch()
	end)

	local look = { color = "blue", hat = "none", trail = "none" }
	local elapsed, nextSwap = 0, SWAP
	while elapsed < DURATION or result == nil do
		elapsed += RunService.RenderStepped:Wait()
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

		-- if the server is slow, wait just short of full
		local done = math.min(elapsed / DURATION, result == nil and 0.95 or 1)
		fill.Size = UDim2.fromOffset(500 * done, 30)
		fill.Visible = done > 0.03
	end

	gui:Destroy()
	return result
end

return Loading
