-- The map on screen: its scenery, its platforms and how they move.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Maps = require(ReplicatedStorage.Shared.Maps)
local UI = require(script.Parent.UI)
local Scenery = require(script.Parent.Scenery)

local World = {}
World.__index = World

-- platforms and surfaces are the same two tables for good; loading a map refills them
function World.new(gui, stage, width, height, edge, ground)
	local sky = Scenery.backdrop(gui)
	return setmetatable({
		stage = stage, width = width, height = height, edge = edge, ground = ground, sky = sky,
		built = {}, platforms = {}, surfaces = {}, id = nil, stars = nil, disco = nil,
	}, World)
end

function World:load(id)
	local map = Maps.get(id)
	if self.id == map.id then
		return
	end
	if self.id then
		self.built[self.id].root.Visible = false
	end
	self.id = map.id

	local built = self.built[map.id]
	if not built then -- drawn the first time it's visited, then kept
		local root = UI.frame(self.stage, 0, 0, self.width, self.height, nil, 1)
		root.BackgroundTransparency = 1
		built = { root = root }
		built.stars, built.disco, built.holders =
			Scenery.build(root, self.width, self.height, self.edge, map.platforms, self.ground, map.id)
		self.built[map.id] = built
	end
	built.root.Visible = true
	self.stars, self.disco, self.holders = built.stars, built.disco, built.holders
	Scenery.paintSky(self.sky, map.id)

	table.clear(self.platforms)
	table.clear(self.surfaces)
	table.insert(self.surfaces, self.ground)
	for i, p in map.platforms do
		local copy = table.clone(p)
		copy.home, copy.index, copy.shift = p.x, i, 0
		table.insert(self.platforms, copy)
		table.insert(self.surfaces, copy)
	end
	self:move(0)
end

-- slide the moving platforms to where they are at time t; each one's .shift is how far it just went
function World:move(t)
	for _, p in self.platforms do
		if p.move then
			local x = p.home + math.sin(t * p.speed) * p.move
			p.shift, p.x = x - p.x, x
			self.holders[p.index].Position = UDim2.fromOffset(x - p.home, 0)
		end
	end
end

return World
