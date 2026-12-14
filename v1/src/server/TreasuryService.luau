--!nonstrict
-- Royal Treasury: server-authoritative daily claim. Client time is never used. Kingdom place only (enforced by caller).
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.V1.Config)
local Profile = require(script.Parent.ProfileService)

local Treasury = {}

local function utcDay(): number return os.time() // 86400 end

--- Next reward index (1..7) and whether today's claim is still available.
function Treasury.status(player: Player)
	local p = Profile.loaded[player.UserId]
	if not p then return nil end
	return { nextIndex = p.treasury.claims % #Config.TREASURY + 1, canClaim = p.treasury.lastDay ~= utcDay() }
end

function Treasury.claim(player: Player): (boolean, string?)
	local p = Profile.loaded[player.UserId]
	if not p then return false, "Profile not loaded" end
	if p.temporary then return false, "Saving unavailable" end -- never grant what cannot be saved
	local day = utcDay()
	if p.treasury.lastDay == day then return false, "Already claimed today" end
	local idx = p.treasury.claims % #Config.TREASURY + 1
	for r, n in Config.TREASURY[idx] do p.resources[r] = (p.resources[r] or 0) + n end
	p.treasury.claims += 1
	p.treasury.lastDay = day
	table.insert(p.treasury.history, { day = day, index = idx })
	if #p.treasury.history > 30 then table.remove(p.treasury.history, 1) end
	if not Profile.save(player) then -- roll back so a failed save cannot duplicate or lose a claim
		for r, n in Config.TREASURY[idx] do p.resources[r] -= n end
		p.treasury.claims -= 1
		p.treasury.lastDay = day - 1
		table.remove(p.treasury.history)
		return false, "Could not save, try again"
	end
	return true, nil
end
return Treasury
