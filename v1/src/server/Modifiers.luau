--!nonstrict
-- Draft effects for the current match. Reset at match start; every consumer reads through here (config-driven).
local ADDITIVE = { sell = true, carrierSeconds = true, coreImmune = true, recoverCash = true, frostMark = true }
local Mods = {}
local data

local function fresh()
	return { dmg = {}, cd = {}, range = {}, splash = 1, bossSiege = 1, frostMark = 0, heroCd = 1, heroHp = 1, chargeDmg = 1,
		chargeCd = 1, bounty = 1, clearBonus = 1, sell = 0, carrierSeconds = 0, rallyInterval = 1, cryRadius = 1,
		coreImmune = 0, recoverCash = 0, priority = 1 }
end
data = fresh()

function Mods.reset() data = fresh() end
function Mods.get() return data end
function Mods.fam(key: string, family: string): number return data[key][family] or 1 end

function Mods.apply(mods)
	for k, v in mods do
		if type(v) == "table" then
			for fam, x in v do data[k][fam] = (data[k][fam] or 1) * x end
		elseif ADDITIVE[k] then
			data[k] += v
		else
			data[k] *= v
		end
	end
end
return Mods
