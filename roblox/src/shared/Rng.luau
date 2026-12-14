--!strict
--[[
	Rng.luau — seeded random numbers (mulberry32, ported from prototype/src/sim/rng.ts).

	Never use math.random inside the sim: a seed must always give the same night.
	Only 32-bit integer maths is used, via bit32.
]]

local Rng = {}
Rng.__index = Rng

export type Rng = typeof(setmetatable({} :: { state: number }, Rng))

--- 32-bit multiply that keeps only the low 32 bits (like JavaScript's Math.imul, unsigned result).
local function imul(a: number, b: number): number
	local aHi = bit32.rshift(a, 16)
	local aLo = bit32.band(a, 0xFFFF)
	local bHi = bit32.rshift(b, 16)
	local bLo = bit32.band(b, 0xFFFF)
	local high = bit32.lshift(bit32.band(aHi * bLo + aLo * bHi, 0xFFFF), 16)
	return bit32.band(aLo * bLo + high, 0xFFFFFFFF)
end

function Rng.new(seed: number): Rng
	assert(seed == math.floor(seed), "Rng seed must be a whole number")
	return setmetatable({ state = bit32.band(seed, 0xFFFFFFFF) }, Rng)
end

--- Next unsigned 32-bit integer.
function Rng.nextU32(self: Rng): number
	self.state = bit32.band(self.state + 0x6D2B79F5, 0xFFFFFFFF)
	local t = self.state
	t = imul(bit32.bxor(t, bit32.rshift(t, 15)), bit32.bor(t, 1))
	t = bit32.bxor(t, bit32.band(t + imul(bit32.bxor(t, bit32.rshift(t, 7)), bit32.bor(t, 61)), 0xFFFFFFFF))
	return bit32.bxor(t, bit32.rshift(t, 14))
end

--- Whole number in [0, n).
function Rng.int(self: Rng, n: number): number
	assert(n > 0 and n == math.floor(n), "Rng.int needs a positive whole number")
	return self:nextU32() % n
end

--- Shuffles the array in place (deterministic) and returns it.
function Rng.shuffle<T>(self: Rng, arr: { T }): { T }
	for i = #arr, 2, -1 do
		local j = self:int(i) + 1
		arr[i], arr[j] = arr[j], arr[i]
	end
	return arr
end

return Rng
