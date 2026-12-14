--!strict
--[[
	Fixed.luau — fixed-point units for the simulation (ported from prototype/src/sim/fixed.ts).

	The sim keeps all game state in whole numbers so it behaves the same on every machine:
	  * 1 tile   = 1024 "units"   (positions)
	  * hit points are stored x100  (HP_SCALE)
	  * 20 ticks per second         (TICK_RATE)

	Tile indexes are 0-based everywhere in the sim:  index = y * width + x
]]

local Fixed = {}

Fixed.TICK_RATE = 20
Fixed.TILE = 1024
Fixed.HALF_TILE = 512
Fixed.HP_SCALE = 100

--- Seconds -> ticks (rounded). Only for constant data.
function Fixed.secs(s: number): number
	return math.round(s * Fixed.TICK_RATE)
end

--- Tiles -> units (rounded). Only for constant data.
function Fixed.tiles(t: number): number
	return math.round(t * Fixed.TILE)
end

--- Tiles per second -> units per tick (rounded).
function Fixed.tilesPerSec(t: number): number
	return math.round((t * Fixed.TILE) / Fixed.TICK_RATE)
end

--- Integer percentage of a value, rounded down.
function Fixed.pct(value: number, percent: number): number
	return math.floor((value * percent) / 100)
end

--- Unit position of the centre of tile column/row `t`.
function Fixed.tileCenter(t: number): number
	return t * Fixed.TILE + Fixed.HALF_TILE
end

--- Tile column/row that contains unit position `u`.
function Fixed.toTile(u: number): number
	return math.floor(u / Fixed.TILE)
end

return Fixed
