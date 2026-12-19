-- Shared building blocks for menus.
local rgb = Color3.fromRGB

local UI = {}
UI.text = rgb(219, 230, 255)
UI.muted = rgb(180, 198, 245)
UI.buttonColor = rgb(16, 27, 66)
UI.primary = rgb(31, 85, 214)

function UI.make(class, props, parent)
	local object = Instance.new(class)
	for key, value in props do
		object[key] = value
	end
	object.Parent = parent
	return object
end

function UI.corner(object, px)
	UI.make("UICorner", { CornerRadius = UDim.new(0, px) }, object)
end

function UI.frame(parent, x, y, w, h, color, z)
	return UI.make("Frame", {
		Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = color or rgb(10, 18, 48), BorderSizePixel = 0, ZIndex = z or 1,
	}, parent)
end

function UI.label(parent, text, x, y, w, h, size, color)
	return UI.make("TextLabel", {
		Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold, TextSize = size, TextColor3 = color or UI.text,
		Text = text, TextWrapped = true, ZIndex = 5,
	}, parent)
end

function UI.button(parent, text, x, y, w, h, onClick, size)
	local b = UI.make("TextButton", {
		Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundColor3 = UI.buttonColor,
		Font = Enum.Font.GothamBold, TextSize = size or 17, TextColor3 = UI.text, Text = text,
		TextWrapped = true, ZIndex = 5,
		Selectable = false, -- so Space never presses a button
	}, parent)
	UI.corner(b, 10)
	UI.make("UIStroke", { Color = rgb(58, 92, 190), ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
	if onClick then
		b.Activated:Connect(onClick)
	end
	return b
end

function UI.input(parent, placeholder, x, y, w, h)
	local box = UI.make("TextBox", {
		Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundColor3 = rgb(10, 18, 48),
		Font = Enum.Font.Gotham, TextSize = 16, TextColor3 = Color3.new(1, 1, 1), PlaceholderText = placeholder,
		Text = "", ClearTextOnFocus = false, ZIndex = 5,
	}, parent)
	UI.corner(box, 8)
	return box
end

function UI.scroll(parent, x, y, w, h)
	return UI.make("ScrollingFrame", {
		Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundTransparency = 1,
		BorderSizePixel = 0, ScrollBarThickness = 8, CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 5,
	}, parent)
end

return UI
