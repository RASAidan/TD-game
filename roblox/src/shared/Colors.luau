--!strict
--[[
	Colors.luau — light colours and beam mixes (ported from prototype/src/sim/colors.ts).

	Each light colour is one bit, so a tile can hold several beams as a 3-bit mask:
	  Gold = 1, Red = 2, Blue = 4
	Two or three colours on the same tile make a "mix" that gives creatures standing there
	an extra effect (see Sim.fireTowers).
]]

local Colors = {}

Colors.Gold = 1
Colors.Red = 2
Colors.Blue = 4

Colors.ALL = { Colors.Gold, Colors.Red, Colors.Blue }

Colors.NAMES = {
	[1] = "Gold",
	[2] = "Red",
	[4] = "Blue",
} :: { [number]: string }

export type Mix = "none" | "violet" | "amber" | "green" | "white"

--- What a creature standing on a tile with this beam mask suffers.
function Colors.mixOf(mask: number): Mix
	local m = bit32.band(mask, 7)
	if m == 6 then -- Red + Blue
		return "violet" -- slow + damage over time
	elseif m == 3 then -- Red + Gold
		return "amber" -- kindled: bursts into flame on death
	elseif m == 5 then -- Blue + Gold
		return "green" -- armour shred
	elseif m == 7 then
		return "white" -- bonus damage, reveals Veilers, staggers bosses
	end
	return "none"
end

--- Higher = stronger mix. Used to fire a "mix" event only when a creature enters a stronger mix.
Colors.MIX_PRIORITY = {
	none = 0,
	violet = 1,
	amber = 1,
	green = 1,
	white = 2,
} :: { [string]: number }

return Colors
