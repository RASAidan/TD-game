--!nonstrict
-- Phone HUD scaling (gap audit item 4). Every HUD element is laid out for a desktop-sized "virtual" screen inside
-- a root Frame; one UIScale shrinks the whole root to the real screen. Offsets, sizes and gaps all scale together,
-- so the desktop layout (already overlap-free at >= 1220 x 620) keeps its spacing on an 800 x 360 phone.
local UserInputService = game:GetService("UserInputService")
local UiScale = {}

local DESIGN_W, DESIGN_H = 1220, 620 -- the smallest screen the fixed-pixel layout was checked against

--- Is this a touch device with no keyboard (phone/tablet)? Used to keep Roblox's jump button corner clear.
function UiScale.touchOnly(): boolean
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

--- Wrap a ScreenGui: returns the root Frame to parent HUD elements to, and a function giving the current scale.
function UiScale.root(gui: ScreenGui)
	local root = Instance.new("Frame")
	root.Name, root.BackgroundTransparency, root.BorderSizePixel = "Root", 1, 0
	local sc = Instance.new("UIScale")
	sc.Parent = root
	root.Parent = gui
	local function fit()
		local vs = gui.AbsoluteSize
		if vs.X <= 0 or vs.Y <= 0 then return end
		local s = math.clamp(math.min(vs.X / DESIGN_W, vs.Y / DESIGN_H), 0.45, 1)
		sc.Scale = s
		root.Size = UDim2.fromOffset(vs.X / s, vs.Y / s) -- virtual canvas: scaled back down by the UIScale it fills the screen
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	return root, function() return sc.Scale end
end
return UiScale
