-- A small drawing surface made of pooled UI frames, so the web game's drawing code can be ported.
-- Call begin(), draw shapes (later shapes are on top), then finish().
local Canvas = {}
Canvas.__index = Canvas

function Canvas.new(parent, z)
	local root = Instance.new("Frame")
	root.Name = "Canvas"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.ZIndex = z or 1
	root.Parent = parent
	return setmetatable({
		root = root, pool = {}, used = 0, shown = 0, groups = {}, groupsUsed = 0,
		tx = 0, ty = 0, sx = 1, sy = 1, alpha = 1,
	}, Canvas)
end

function Canvas:group()
	self.used += 1
	self.groupsUsed += 1
	local slot = self.pool[self.used]
	if slot then
		slot.frame.Visible = false
	end
	local group = self.groups[self.groupsUsed]
	if not group then
		group = Canvas.new(self.root)
		self.groups[self.groupsUsed] = group
	end
	group.root.ZIndex = self.used
	group.root.Visible = true
	group:begin()
	group.alpha = self.alpha
	return group
end

function Canvas:begin()
	self.used, self.groupsUsed = 0, 0
	self.tx, self.ty, self.sx, self.sy, self.alpha = 0, 0, 1, 1, 1
end

function Canvas:finish()
	for i = self.used + 1, self.shown do
		if self.pool[i] then
			self.pool[i].frame.Visible = false
		end
	end
	for i = self.groupsUsed + 1, #self.groups do
		self.groups[i].root.Visible = false
	end
	self.shown = self.used
end

function Canvas:push(x, y, sx, sy)
	local old = { self.tx, self.ty, self.sx, self.sy }
	self.tx += x * self.sx
	self.ty += y * self.sy
	self.sx *= sx
	self.sy *= sy
	return old
end

function Canvas:pop(old)
	self.tx, self.ty, self.sx, self.sy = old[1], old[2], old[3], old[4]
end

-- one frame, in screen units, centred on (cx, cy)
function Canvas:put(cx, cy, w, h, color, alpha, radius, rotation)
	self.used += 1
	local i = self.used
	local item = self.pool[i]
	if not item then
		local frame = Instance.new("Frame")
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.BorderSizePixel = 0
		frame.ZIndex = i
		local corner = Instance.new("UICorner")
		corner.Parent = frame
		local stroke = Instance.new("UIStroke")
		stroke.Enabled = false
		stroke.Parent = frame
		frame.Parent = self.root
		item = { frame = frame, corner = corner, stroke = stroke }
		self.pool[i] = item
	end
	local frame = item.frame
	frame.Position = UDim2.fromOffset(cx, cy)
	frame.Size = UDim2.fromOffset(w, h)
	frame.Rotation = rotation or 0
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = 1 - alpha * self.alpha
	item.corner.CornerRadius = UDim.new(0, radius or 0)
	item.stroke.Enabled = false
	frame.Visible = true
	return item
end

function Canvas:rect(x, y, w, h, color, alpha, radius)
	self:put(self.tx + (x + w / 2) * self.sx, self.ty + (y + h / 2) * self.sy, w * self.sx, h * self.sy,
		color, alpha or 1, (radius or 0) * math.min(self.sx, self.sy))
end

function Canvas:ellipse(x, y, rx, ry, color, alpha)
	self:rect(x - rx, y - ry, rx * 2, ry * 2, color, alpha, math.min(rx, ry))
end

function Canvas:circle(x, y, r, color, alpha)
	self:ellipse(x, y, r, r, color, alpha)
end

function Canvas:outline(x, y, w, h, radius, color, width, alpha)
	local s = math.min(self.sx, self.sy)
	local item = self:put(self.tx + (x + w / 2) * self.sx, self.ty + (y + h / 2) * self.sy,
		w * self.sx, h * self.sy, color, 0, radius * s)
	item.stroke.Enabled = true
	item.stroke.Color = color
	item.stroke.Thickness = width * s
	item.stroke.Transparency = 1 - (alpha or 1) * self.alpha
end

function Canvas:line(x1, y1, x2, y2, width, color, alpha)
	local ax, ay = self.tx + x1 * self.sx, self.ty + y1 * self.sy
	local bx, by = self.tx + x2 * self.sx, self.ty + y2 * self.sy
	local w = width * math.min(self.sx, self.sy)
	local length = math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
	self:put((ax + bx) / 2, (ay + by) / 2, length + w * 0.8, w, color, alpha or 1, w / 2,
		math.deg(math.atan2(by - ay, bx - ax)))
end

-- filled polygon, built from thin horizontal strips
function Canvas:poly(points, color, alpha, edge, edgeWidth)
	local screen, top, bottom = {}, math.huge, -math.huge
	for i, p in points do
		local y = self.ty + p[2] * self.sy
		screen[i] = { self.tx + p[1] * self.sx, y }
		top, bottom = math.min(top, y), math.max(bottom, y)
	end
	local rows = math.clamp(math.ceil((bottom - top) / 1.5), 1, 40)
	local step = (bottom - top) / rows
	local group = self:group()
	for row = 0, rows - 1 do
		local y = top + (row + 0.5) * step
		local hits = {}
		for i, a in screen do
			local b = screen[i % #screen + 1]
			if (a[2] <= y and b[2] > y) or (b[2] <= y and a[2] > y) then
				table.insert(hits, a[1] + (y - a[2]) / (b[2] - a[2]) * (b[1] - a[1]))
			end
		end
		table.sort(hits)
		for i = 1, #hits - 1, 2 do
			local w = hits[i + 1] - hits[i]
			if w > 0.2 then
				group:put(hits[i] + w / 2, y, w, step + 0.35, color, alpha or 1)
			end
		end
	end
	group:finish()
	if edge then
		for i, a in points do
			local b = points[i % #points + 1]
			self:line(a[1], a[2], b[1], b[2], edgeWidth or 0.04, edge, alpha)
		end
	end
end

function Canvas:arc(x, y, rx, ry, a0, a1, color, width, alpha)
	local steps = 14
	for i = 0, steps - 1 do
		local p, q = a0 + (a1 - a0) * i / steps, a0 + (a1 - a0) * (i + 1) / steps
		self:line(x + math.cos(p) * rx, y + math.sin(p) * ry, x + math.cos(q) * rx, y + math.sin(q) * ry, width, color, alpha)
	end
end

return Canvas
