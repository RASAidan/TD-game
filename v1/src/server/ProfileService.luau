--!nonstrict
-- Player profile (§ persistence): one DataStore key per player, session-locked via UpdateAsync, idempotent rewards
-- keyed by matchId, retry with backoff. Studio without API access: falls back to an in-memory profile (never errors).
local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Config = require(game:GetService("ReplicatedStorage").V1.Config)

local LOCK_SECONDS = 120 -- a lock older than this is treated as a dead server
local SCHEMA = 1
local Profile = { loaded = {} }
local store = DataStoreService:GetDataStore("V1Profiles")
local jobId = if game.JobId ~= "" then game.JobId else "studio-" .. HttpService:GenerateGUID(false)

local function default()
	local res = {}
	for _, r in Config.RESOURCES do res[r] = 0 end
	return { schema = SCHEMA, resources = res, matches = 0, wins = 0, recentMatchIds = {}, txIds = {}, ledger = {}, treasury = { claims = 0, lastDay = -1, history = {} }, lock = nil }
end

local function retry(fn)
	for i = 1, 4 do
		local ok, a, b = pcall(fn)
		if ok then return true, a, b end
		task.wait(0.5 * 2 ^ (i - 1) + math.random() * 0.25)
	end
	return false
end

--- Claim the session lock and load data. Returns the profile table (live, mutate via Profile.grant).
function Profile.load(player: Player)
	local key, got = "p_" .. player.UserId, nil
	local ok = retry(function()
		store:UpdateAsync(key, function(old)
			old = old or default()
			if old.lock and old.lock.job ~= jobId and os.time() - old.lock.t < LOCK_SECONDS then return nil end -- held elsewhere
			old.lock = { job = jobId, t = os.time() }
			got = old
			return old
		end)
	end)
	if not ok or not got then
		got = default() -- storage unavailable or locked elsewhere: play on a temporary profile, never saved
		got.temporary = true
	end
	-- migration: old/new saves get every current field (schema bump hook for future features such as trading)
	local d = default()
	for k, v in d do if got[k] == nil then got[k] = v end end
	for _, r in Config.RESOURCES do if got.resources[r] == nil then got.resources[r] = 0 end end
	Profile.loaded[player.UserId] = got
	return got
end

--- Idempotent reward: the same matchId can never pay twice, even across servers or retries.
--- THE single door for changing resources. Every grant, spend, claim (and any future trade) goes through here:
--- idempotent by txId, never negative, and journaled so economy bugs and exploits can be audited and rolled back.
--- delta = { wood = +5, gold = -20 }. Returns ok, reason.
function Profile.apply(userId: number, delta: { [string]: number }, reason: string, txId: string): (boolean, string?)
	local p = Profile.loaded[userId]
	if not p then return false, "No profile" end
	if table.find(p.txIds, txId) then return false, "Duplicate transaction" end
	for r, n in delta do
		if type(n) ~= "number" or n ~= n or not table.find(Config.RESOURCES, r) then return false, "Bad delta" end
		if (p.resources[r] or 0) + n < 0 then return false, "Insufficient " .. r end
	end
	for r, n in delta do p.resources[r] = (p.resources[r] or 0) + n end
	table.insert(p.txIds, txId)
	if #p.txIds > 200 then table.remove(p.txIds, 1) end
	table.insert(p.ledger, { t = os.time(), reason = reason, tx = txId, d = delta })
	if #p.ledger > 100 then table.remove(p.ledger, 1) end
	return true, nil
end

function Profile.grant(userId: number, matchId: string, scale: number, won: boolean)
	local p = Profile.loaded[userId]
	if not p or table.find(p.recentMatchIds, matchId) then return false end
	local bundle = {}
	for r, base in Config.BRU do bundle[r] = math.floor(base * scale + 0.5) end -- server-computed; scale = difficulty x result
	if not Profile.apply(userId, bundle, "match", "match:" .. matchId) then return false end
	p.matches += 1
	if won then p.wins += 1 end
	table.insert(p.recentMatchIds, matchId)
	if #p.recentMatchIds > 20 then table.remove(p.recentMatchIds, 1) end
	return true
end

--- Write now (used by claims so reward and claim state persist together, in one UpdateAsync).
function Profile.save(player: Player): boolean
	local p = Profile.loaded[player.UserId]
	if not p or p.temporary then return false end
	return (retry(function()
		store:UpdateAsync("p_" .. player.UserId, function(old)
			if old and old.lock and old.lock.job ~= jobId then return nil end
			p.lock = { job = jobId, t = os.time() }
			return p
		end)
	end))
end

function Profile.release(player: Player)
	local p = Profile.loaded[player.UserId]
	Profile.loaded[player.UserId] = nil
	if not p or p.temporary then return end
	retry(function()
		store:UpdateAsync("p_" .. player.UserId, function(old)
			old = old or default()
			if old.lock and old.lock.job ~= jobId then return nil end -- do not overwrite a newer session
			p.lock = nil
			return p
		end)
	end)
end

function Profile.init()
	Players.PlayerAdded:Connect(function(pl) task.spawn(Profile.load, pl) end)
	for _, pl in Players:GetPlayers() do task.spawn(Profile.load, pl) end
	Players.PlayerRemoving:Connect(Profile.release)
	game:BindToClose(function() for _, pl in Players:GetPlayers() do Profile.release(pl) end end)
	task.spawn(function() -- keep the lock fresh
		while true do
			task.wait(60)
			for uid, p in Profile.loaded do if not p.temporary then p.lock = { job = jobId, t = os.time() } end end
		end
	end)
end
return Profile
