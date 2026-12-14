--!nonstrict
-- SKELETON: non-host rejoin within Config.REJOIN.seconds. Holds the leaver's slot (towers stay, hero despawns).
-- TODO(deep): restore hero loadout/cooldowns, reclaim tower ownership, host-leaves => match ends rule, telemetry.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.V1.Config)
local Telemetry = require(script.Parent.Telemetry)

local Rejoin = { slots = {} } -- [userId] = { leftAt, expires }

function Rejoin.onLeave(player: Player, isHost: boolean)
	if isHost then return false end -- host leaving is handled by MatchService (ends match)
	Rejoin.slots[player.UserId] = { leftAt = os.clock(), expires = os.clock() + Config.REJOIN.seconds }
	Telemetry.event("playerLeft", { uid = player.UserId })
	return true
end

function Rejoin.canRejoin(userId: number): boolean
	local s = Rejoin.slots[userId]
	return s ~= nil and os.clock() < s.expires
end

function Rejoin.onJoin(player: Player): boolean
	local ok = Rejoin.canRejoin(player.UserId)
	if ok then
		Rejoin.slots[player.UserId] = nil
		Telemetry.event("playerRejoined", { uid = player.UserId })
	end
	return ok
end

return Rejoin
