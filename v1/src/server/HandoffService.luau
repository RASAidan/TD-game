--!nonstrict
-- Kingdom <-> Battle handoff (used by both places). Disabled until Config.PLACES ids are set and enabled = true.
-- Security model (Roblox docs: TeleportData is sent through the client, unencrypted, and is sometimes nil on arrival):
--   * The reserved server itself is the gate: only our server code holds its access code.
--   * The real ticket lives server-side in MemoryStore, keyed by the reserved server's PrivateServerId. TeleportData only
--     carries a copy for Studio/local tests and as a fallback; it is never trusted for anything that pays.
--   * Battle rejects players the ticket does not name (unless they hold a rejoin slot) and players who arrive without a
--     reserved server (sent back to the Kingdom).
-- Rejoin across places: when a non-host leaves a live match, Battle writes "u_<userId>" -> psid (TTL = REJOIN.seconds).
-- The Kingdom shows a "Rejoin battle" button while that key exists and teleports with the stored access code.
local TeleportService = game:GetService("TeleportService")
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.V1.Config)

local VERSION = 1
local TICKET_TTL = 3 * 3600 -- longer than any match (Normal ~17 min, Endless can run long)
local GUARD_SECONDS = 30 -- a player mid-teleport cannot start another
local RETRIES = 3

local Handoff = { onFailed = nil :: ((Player, string) -> ())?, serverTicket = nil, ticketLoaded = false, teleporting = {} }

local map -- MemoryStore hash map; nil in Studio / when the service is unavailable
local function store()
	if map == nil then
		local ok, m = pcall(function() return game:GetService("MemoryStoreService"):GetHashMap("V1Tickets") end)
		map = if ok then m else false
	end
	return map or nil
end
local function memSet(key, value, ttl)
	local m = store()
	if not m then return false end
	for i = 1, 3 do
		if pcall(m.SetAsync, m, key, value, ttl) then return true end
		task.wait(i)
	end
	return false
end
local function memGet(key)
	local m = store()
	if not m then return nil end
	for i = 1, 3 do
		local ok, v = pcall(m.GetAsync, m, key)
		if ok then return v end
		task.wait(i)
	end
	return nil
end
local function memRemove(key)
	local m = store()
	if m then pcall(m.RemoveAsync, m, key) end
end

function Handoff.live(): boolean
	return Config.PLACES.enabled and Config.PLACES.battle ~= 0 and Config.PLACES.kingdom ~= 0
end

local function fail(p: Player, msg: string)
	Handoff.teleporting[p.UserId] = nil
	if Handoff.onFailed then Handoff.onFailed(p, msg) end
end

-- Retry teleports that fail at the last moment (docs: TeleportInitFailed passes the original options).
local RETRYABLE = { [Enum.TeleportResult.Flooded] = true, [Enum.TeleportResult.Failure] = true }
local tries = {} -- [userId] = n
TeleportService.TeleportInitFailed:Connect(function(p, result, msg, placeId, opts)
	local n = (tries[p.UserId] or 0) + 1
	tries[p.UserId] = n
	if RETRYABLE[result] and n <= RETRIES and p.Parent then
		task.wait(2 * n)
		if p.Parent and pcall(function() TeleportService:TeleportAsync(placeId, { p }, opts) end) then return end
	end
	tries[p.UserId] = nil
	fail(p, "Teleport failed (" .. tostring(result.Name) .. "). Please try again.")
end)

--- Kingdom side: is this party allowed to leave together? (all present, unique, host included, within the player cap)
function Handoff.validateParty(host: Player, party: { Player }): (boolean, string?)
	if #party < 1 or #party > Config.MATCH_MAX_PLAYERS then return false, "A party is 1 to " .. Config.MATCH_MAX_PLAYERS .. " players" end
	local seen, hasHost = {}, false
	local now = os.clock()
	for _, p in party do
		if typeof(p) ~= "Instance" or not p:IsA("Player") or p.Parent ~= Players then return false, "A party member left" end
		if seen[p.UserId] then return false, "Duplicate party member" end
		seen[p.UserId] = true
		if p == host then hasHost = true end
		local g = Handoff.teleporting[p.UserId]
		if g and now < g then return false, p.DisplayName .. " is already travelling" end
	end
	if not hasHost then return false, "The host must be in the party" end
	return true
end

function Handoff.makeTicket(host: Player, party: { Player }, mode: string?)
	local ids = {}
	for _, p in party do table.insert(ids, p.UserId) end
	return { matchId = HttpService:GenerateGUID(false), hostUserId = host.UserId, partyUserIds = ids,
		createdAt = os.time(), version = VERSION, mode = mode }
end

--- Kingdom side. Returns ok, message. Costs nothing, so a failed teleport needs no refund.
function Handoff.sendToBattle(host: Player, party: { Player }, mode: string?): (boolean, string?)
	if not Handoff.live() then return false, "Local test: Battle is a separate file. Stop, then open Battle.rbxlx" end
	local ok, why = Handoff.validateParty(host, party)
	if not ok then return false, why end
	local okR, code, psid = pcall(function() return TeleportService:ReserveServer(Config.PLACES.battle) end)
	if not okR or type(code) ~= "string" then return false, "Could not open a battle server. Try again in a moment." end
	local ticket = Handoff.makeTicket(host, party, mode)
	ticket.psid = psid
	-- Server-side copy (with the access code, for rejoin). Best effort: TeleportData is the fallback.
	local stored = table.clone(ticket)
	stored.code = code
	memSet("t_" .. tostring(psid), stored, TICKET_TTL)
	local opts = Instance.new("TeleportOptions")
	opts.ReservedServerAccessCode = code
	opts:SetTeleportData(ticket) -- no access code in here: it passes through the client
	local until_ = os.clock() + GUARD_SECONDS
	for _, p in party do Handoff.teleporting[p.UserId] = until_; tries[p.UserId] = 0 end
	local okT, err = pcall(function() TeleportService:TeleportAsync(Config.PLACES.battle, party, opts) end)
	if not okT then
		for _, p in party do Handoff.teleporting[p.UserId] = nil end
		warn("[V1Handoff] TeleportAsync failed: " .. tostring(err))
		return false, "Teleport failed. Please try again."
	end
	return true, "Travelling to battle..."
end

--- Kingdom side: rejoin a live match this player left less than Config.REJOIN.seconds ago.
function Handoff.rejoinInfo(userId: number)
	if not Handoff.live() then return nil end
	local psid = memGet("u_" .. userId)
	if type(psid) ~= "string" then return nil end
	local t = memGet("t_" .. psid)
	if type(t) ~= "table" or type(t.code) ~= "string" then return nil end
	return t
end
function Handoff.rejoin(p: Player): (boolean, string?)
	local t = Handoff.rejoinInfo(p.UserId)
	if not t then return false, "No battle to rejoin" end
	local g = Handoff.teleporting[p.UserId]
	if g and os.clock() < g then return false, "Already travelling" end
	local opts = Instance.new("TeleportOptions")
	opts.ReservedServerAccessCode = t.code
	opts:SetTeleportData({ version = VERSION, matchId = t.matchId, psid = t.psid, rejoin = true })
	Handoff.teleporting[p.UserId] = os.clock() + GUARD_SECONDS
	tries[p.UserId] = 0
	local ok = pcall(function() TeleportService:TeleportAsync(Config.PLACES.battle, { p }, opts) end)
	if not ok then Handoff.teleporting[p.UserId] = nil; return false, "Teleport failed. Please try again." end
	return true, "Rejoining battle..."
end

--- Battle side: load this reserved server's ticket once at start (yields; call from a task).
function Handoff.loadServerTicket()
	if not Handoff.live() or game.PrivateServerId == "" then return nil end
	local t = memGet("t_" .. game.PrivateServerId)
	if type(t) == "table" and t.version == VERSION then
		t.code = nil -- never needed in Battle
		Handoff.serverTicket = t
	end
	Handoff.ticketLoaded = true
	return Handoff.serverTicket
end

local function joinData(player: Player)
	local ok, jd = pcall(function() return player:GetJoinData() end)
	local data = ok and jd and jd.TeleportData
	if type(data) ~= "table" or data.version ~= VERSION then return nil end
	return data
end

--- Battle side: who may enter? Returns verdict "ok" | "kingdom" (no reserved server) | "reject", plus the ticket used.
-- holdsSlot = the player has a live rejoin slot in this match.
function Handoff.checkJoin(player: Player, holdsSlot: boolean): (string, any)
	local td = joinData(player)
	if not Handoff.live() then return "ok", td end -- Studio / local: anything goes
	if game.PrivateServerId == "" then return "kingdom", nil end -- public Battle server: matches start from the Kingdom
	local waitUntil = os.clock() + 10
	while not Handoff.ticketLoaded and os.clock() < waitUntil do task.wait(0.25) end
	local t = Handoff.serverTicket
	if t then
		if holdsSlot or table.find(t.partyUserIds, player.UserId) then return "ok", t end
		return "reject", t
	end
	-- No server-side ticket (MemoryStore down): the reserved server code is still the gate; use TeleportData for the host only.
	if td and td.psid ~= nil and td.psid ~= game.PrivateServerId then return "reject", nil end
	return "ok", td
end

--- Battle side: mark/clear a cross-place rejoin slot (non-host left a live match).
function Handoff.markRejoin(userId: number)
	if Handoff.live() and game.PrivateServerId ~= "" then
		task.spawn(memSet, "u_" .. userId, game.PrivateServerId, Config.REJOIN.seconds)
	end
end
function Handoff.clearRejoin(userId: number)
	if Handoff.live() then task.spawn(memRemove, "u_" .. userId) end
end

--- Battle -> Kingdom (results screen "Back to Kingdom", or a player who should not be here).
function Handoff.returnToKingdom(players: { Player }): boolean
	if not Handoff.live() then return false end
	local list = {}
	local now = os.clock()
	for _, p in players do
		local g = Handoff.teleporting[p.UserId]
		if p.Parent == Players and not (g and now < g) then
			Handoff.teleporting[p.UserId] = now + GUARD_SECONDS
			tries[p.UserId] = 0
			table.insert(list, p)
		end
	end
	if #list == 0 then return false end
	local ok, err = pcall(function() TeleportService:TeleportAsync(Config.PLACES.kingdom, list) end)
	if not ok then
		warn("[V1Handoff] return failed: " .. tostring(err))
		for _, p in list do fail(p, "Could not reach the Kingdom. Please try again.") end
	end
	return ok
end

Players.PlayerRemoving:Connect(function(p) Handoff.teleporting[p.UserId] = nil; tries[p.UserId] = nil end)

return Handoff
