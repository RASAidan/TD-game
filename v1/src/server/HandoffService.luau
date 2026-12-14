--!nonstrict
-- SKELETON: Kingdom -> Battle handoff via reserved server + match ticket, and Battle -> Kingdom return.
-- Disabled until Config.PLACES ids are set. Real flow is marked TODO(deep).
local Players = game:GetService("Players")
local TeleportService = game:GetService("TeleportService")
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.V1.Config)

local Handoff = {}

-- Ticket = everything the Battle server needs; never trusts client-supplied values.
-- { matchId, hostUserId, partyUserIds, createdAt, version }
function Handoff.makeTicket(host: Player, party: { Player })
	local ids = {}
	for _, p in party do table.insert(ids, p.UserId) end
	return { matchId = game:GetService("HttpService"):GenerateGUID(false), hostUserId = host.UserId,
		partyUserIds = ids, createdAt = os.time(), version = 1 }
end

--- Kingdom side. TODO(deep): party validation, loadout snapshot from Profile, failure/retry UI, teleport-fail refund of nothing (no cost).
function Handoff.sendToBattle(host: Player, party: { Player }): boolean
	if not Config.PLACES.enabled or Config.PLACES.battle == 0 then return false end
	local ticket = Handoff.makeTicket(host, party)
	local code = TeleportService:ReserveServer(Config.PLACES.battle)
	local opts = Instance.new("TeleportOptions")
	opts.ReservedServerAccessCode = code
	opts:SetTeleportData(ticket)
	local ok = pcall(function() TeleportService:TeleportAsync(Config.PLACES.battle, party, opts) end)
	return ok
end

--- Battle side: read and validate the ticket on join. TODO(deep): reject unknown players, expired tickets, version mismatch.
function Handoff.readTicket(player: Player)
	local data = player:GetJoinData() and player:GetJoinData().TeleportData
	if type(data) ~= "table" or data.version ~= 1 then return nil end
	return data
end

--- Battle -> Kingdom after results. TODO(deep): per-player return, rewards already granted idempotently by matchId.
function Handoff.returnToKingdom(players: { Player })
	if not Config.PLACES.enabled or Config.PLACES.kingdom == 0 then return end
	pcall(function() TeleportService:TeleportAsync(Config.PLACES.kingdom, players) end)
end

return Handoff
