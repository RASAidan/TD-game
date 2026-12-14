--!strict
--[[
	Theme.luau — colours for the Roblox view and HUD (from design/design-tokens.json).
	Roblox-only (uses Color3); the pure sim never requires it.
]]

local Colors = require(script.Parent.Colors)

local function hex(h: string): Color3
	return Color3.fromHex(h)
end

local Theme = {}

Theme.fog = {
	deep = hex("#0E1630"),
	mid = hex("#1F2D57"),
	light = hex("#3B4F8A"),
	mist = hex("#6E86C4"),
	glow = hex("#BFD4FF"),
}

Theme.ground = {
	grassLit = hex("#8BD455"), -- lit grass (warm, bright)
	grassDark = hex("#2F4C80"), -- grass under fog (cool blue)
	pathLit = hex("#F0C98A"),
	pathDark = hex("#5A6A9E"), -- path under fog
	stone = hex("#C9C1B4"),
	wood = hex("#8A5A34"),
	roof = hex("#C2452D"),
}

Theme.ui = {
	ink = hex("#1A1226"),
	textLight = hex("#FFF8E6"),
	parchment = hex("#FFF3DC"),
	wood = hex("#6B3F22"),
	night = hex("#22284A"),
	go = hex("#5BC83A"),
	info = hex("#3FA9F5"),
	warn = hex("#FF5A4E"),
	gold = hex("#FFD35C"),
	disabled = hex("#5A5A6E"),
}

--- Beam / single light colours, by Colors bit.
Theme.light = {
	[Colors.Gold] = hex("#FFD35C"),
	[Colors.Red] = hex("#FF5A3C"),
	[Colors.Blue] = hex("#3FA9F5"),
} :: { [number]: Color3 }

--- Mix colours (tile tint when 2-3 beams cross).
Theme.mix = {
	amber = hex("#FF9F1C"),
	violet = hex("#B84DFF"),
	green = hex("#7BE05A"),
	white = hex("#FFFFFF"),
} :: { [string]: Color3 }

Theme.enemy = {
	mistling = hex("#9FB4E8"),
	skitter = hex("#4FD1C5"),
	shellback = hex("#6E7F4A"),
	twinnie = hex("#FF8FC8"),
	twinlet = hex("#FFB5DD"),
	veiler = hex("#8E5CF0"),
	hollowbeast = hex("#2B2440"),
	cragmaw = hex("#5A1F2E"),
} :: { [string]: Color3 }

Theme.hero = hex("#FFF4C7")

return Theme
