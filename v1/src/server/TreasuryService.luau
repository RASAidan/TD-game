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
	return { canClaim = p.treasury.lastDay ~= utcDay(), lastSpin = p.treasury.lastSpin, spins = p.treasury.claims }
end

local rng = Random.new()
local function pick(): number -- weighted, server-side only
	local total = 0
	for _, seg in Config.WHEEL do total += seg.w end
	local r = rng:NextNumber() * total
	for i, seg in Config.WHEEL do
		r -= seg.w
		if r <= 0 then return i end
	end
	return #Config.WHEEL
end

--- Daily spin: returns ok, errorMessage, segmentIndex.
function Treasury.claim(player: Player): (boolean, string?, number?)
	local p = Profile.loaded[player.UserId]
	if not p then return false, "Profile not loaded" end
	if p.temporary then return false, "Saving unavailable" end -- never grant what cannot be saved
	local day = utcDay()
	if p.treasury.lastDay == day then return false, "Already claimed today" end
	local idx = pick()
	local txId = `treasury:{day}`
	local ok = Profile.apply(player.UserId, Config.WHEEL[idx].give, "treasury", txId)
	if not ok then return false, "Already claimed today" end
	p.treasury.claims += 1
	p.treasury.lastDay = day
	p.treasury.lastSpin = idx
	table.insert(p.treasury.history, { day = day, index = idx })
	if #p.treasury.history > 30 then table.remove(p.treasury.history, 1) end
	if not Profile.save(player) then -- roll back so a failed save cannot duplicate or lose a claim
		Profile.undo(player.UserId, txId) -- exact: removes what was applied (after clamping), frees the txId for a retry
		p.treasury.claims -= 1
		p.treasury.lastDay = day - 1
		table.remove(p.treasury.history)
		return false, "Could not save, try again"
	end
	return true, nil, idx
end
return Treasury
