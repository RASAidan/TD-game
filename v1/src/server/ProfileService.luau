--!nonstrict
-- Player profile (§ persistence): one DataStore key per player, session-locked via UpdateAsync, idempotent rewards
-- keyed by matchId, retry with backoff. Studio without API access: falls back to an in-memory profile (never errors).
local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Config = require(game:GetService("ReplicatedStorage").V1.Config)

local LOCK_SECONDS = 120 -- a lock older than this is treated as a dead server (live servers rewrite it every HEARTBEAT)
local HEARTBEAT = 60 -- autosave + lock refresh written to the store (was memory-only before 2026-12-15, so live locks looked dead)
local LOCK_WAIT, LOCK_POLL = 20, 2 -- on join, wait this long for another server (teleport handoff) to release before going temporary
local SCHEMA = 1
local Profile = { loaded = {} }
local okStore, store = pcall(function() return DataStoreService:GetDataStore("V1Profiles") end) -- unpublished places can throw here
if not okStore then store = nil end
local jobId = if game.JobId ~= "" then game.JobId else "studio-" .. HttpService:GenerateGUID(false)

local function default()
	local res = {}
	for _, r in Config.RESOURCES do res[r] = 0 end
	return { schema = SCHEMA, resources = res, matches = 0, wins = 0, bestEndlessWave = 0, recentMatchIds = {}, txIds = {}, ledger = {}, treasury = { claims = 0, lastDay = -1, history = {} },
		kingdom = { buildings = {}, lastSettle = 0, frac = {} }, daily = { day = -1, matches = 0 }, stats = { firstSeen = 0, lastSeen = 0, sessions = 0, days = 0 }, paidAt = {}, flags = {}, frozen = false, lock = nil,
		gear = { weapon = Config.GEAR.weapon.default, tack = Config.GEAR.tack.default }, -- Blacksmith/Stable picks (not economy; see Config.GEAR)
		seen = {}, intro = {}, -- enemies met (preview NEW tag) and intro cards shown (ART-61/62); not economy fields
		items = { secondWind = 0 }, milestones = {} } -- saved items (Second Wind) change only through Profile.item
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
	local ok, waited = false, 0
	while true do
		ok = retry(function()
			store:UpdateAsync(key, function(old)
				old = old or default()
				if old.lock and old.lock.job ~= jobId and os.time() - old.lock.t < LOCK_SECONDS then return nil end -- held elsewhere
				old.lock = { job = jobId, t = os.time() }
				got = old
				return old
			end)
		end)
		if got or not ok or waited >= LOCK_WAIT then break end
		task.wait(LOCK_POLL) -- live lock elsewhere (usually the server the player just left): poll until it releases
		waited += LOCK_POLL
	end
	if not ok or not got then
		got = default() -- storage unavailable or locked elsewhere: play on a temporary profile, never saved
		got.temporary = true
		if game:GetService("RunService"):IsStudio() then -- Studio only: free test resources so building can be tried without saving
			for _, r in Config.RESOURCES do got.resources[r] = 1000 end
		end
	end
	-- migration: old/new saves get every current field (schema bump hook for future features such as trading)
	local d = default()
	for k, v in d do if got[k] == nil then got[k] = v end end
	for _, r in Config.RESOURCES do if got.resources[r] == nil then got.resources[r] = 0 end end
	-- Town Hall tiers: every town starts with a free Town Hall (old saves at 0 are lifted; never lowered)
	if (got.kingdom.buildings.TownHall or 0) < Config.TOWNHALL_START then got.kingdom.buildings.TownHall = Config.TOWNHALL_START end
	if type(got.items) ~= "table" then got.items = { secondWind = 0 } end
	got.items.secondWind = got.items.secondWind or 0
	Profile.loaded[player.UserId] = got
	pcall(function() player:SetAttribute("SecondWind", got.items.secondWind) end)
	pcall(function() player:SetAttribute("Matches", got.matches or 0) end) -- client: show onboarding only to new players
	-- Left while we waited for the lock / storage: release now. Otherwise the autosave heartbeat would keep this server's lock
	-- alive for a player who is gone, and every other server would put them on a temporary (unsaved) profile.
	local here = false
	for _, pl in Players:GetPlayers() do if pl == player then here = true end end
	if not here then
		Profile.release(player)
		return nil
	end
	return got
end

--- Idempotent reward: the same matchId can never pay twice, even across servers or retries.
--- THE single door for changing resources. Every grant, spend, claim (and any future trade) goes through here:
--- idempotent by txId, never negative, and journaled so economy bugs and exploits can be audited and rolled back.
--- delta = { wood = +5, gold = -20 }. Returns ok, reason.
--- txId nil = not idempotent (internal, e.g. production ticks): journaled but not kept in txIds, so it never evicts a real key.
function Profile.apply(userId: number, delta: { [string]: number }, reason: string, txId: string?): (boolean, string?)
	local p = Profile.loaded[userId]
	if not p then return false, "No profile" end
	if txId and table.find(p.txIds, txId) then return false, "Duplicate transaction" end
	for r, n in delta do
		if type(n) ~= "number" or n ~= n or not table.find(Config.RESOURCES, r) then return false, "Bad delta" end
		if (p.resources[r] or 0) + n < 0 then return false, "Insufficient " .. r end
	end
	local applied = {}
	for r, n in delta do
		local ceiling = Config.STORAGE.base[r] * Config.ECON.hardCapMult -- nothing can push stock past the hard ceiling
		local new = math.min((p.resources[r] or 0) + n, math.max(ceiling, p.resources[r] or 0))
		applied[r] = new - (p.resources[r] or 0)
		p.resources[r] = new
	end
	delta = applied
	if txId then
		table.insert(p.txIds, txId)
		if #p.txIds > 200 then table.remove(p.txIds, 1) end
	end
	table.insert(p.ledger, { t = os.time(), reason = reason, tx = txId, d = delta })
	if #p.ledger > 100 then table.remove(p.ledger, 1) end
	return true, nil
end

--- The single door for saved items (Second Wind). Idempotent by txId, clamped to [0, cap], journaled like resources.
--- Returns ok, reason. Mirrors the count to the player's "SecondWind" attribute (display only).
function Profile.item(userId: number, id: string, delta: number, reason: string, txId: string?): (boolean, string?)
	local p = Profile.loaded[userId]
	if not p then return false, "No profile" end
	if id ~= "secondWind" or type(delta) ~= "number" or delta ~= delta or delta % 1 ~= 0 then return false, "Bad item" end
	if txId and table.find(p.txIds, txId) then return false, "Duplicate transaction" end
	local have = p.items[id] or 0
	if have + delta < 0 then return false, "None left" end
	local new = math.min(have + delta, Config.SECOND_WIND.cap)
	if new == have then return false, "At cap" end
	p.items[id] = new
	if txId then
		table.insert(p.txIds, txId)
		if #p.txIds > 200 then table.remove(p.txIds, 1) end
	end
	table.insert(p.ledger, { t = os.time(), reason = reason, tx = txId, item = id, n = new - have })
	if #p.ledger > 100 then table.remove(p.ledger, 1) end
	for _, pl in Players:GetPlayers() do
		if pl.UserId == userId then pcall(function() pl:SetAttribute("SecondWind", new) end) end
	end
	return true, nil
end

--- Milestone check after a paid win (Second Wind earn rules). Returns the list of milestone names that paid out.
local function milestones(userId: number, p, info): { string }
	local SW, out = Config.SECOND_WIND, {}
	if not SW.enabled then return out end
	local function try(key)
		if p.milestones[key] then return end
		if Profile.item(userId, "secondWind", 1, "milestone " .. key, "sw:" .. key) then table.insert(out, key) end
		p.milestones[key] = true -- even at cap: a milestone pays once, ever
	end
	try("firstWin_" .. tostring(info.difficulty or Config.MATCH_DIFFICULTY))
	if info.flawless then try("firstFlawless") end
	if SW.everyWins > 0 and p.wins % SW.everyWins == 0 then try("wins" .. p.wins) end
	return out
end

--- Exact undo of one applied tx (used when the save that should persist it fails). Removes exactly what was APPLIED
--- (after hard-cap clamping), drops its ledger entry and txId so a retry works. No new txId, so repeated failures stay exact.
function Profile.undo(userId: number, txId: string): boolean
	local p = Profile.loaded[userId]
	if not p then return false end
	for i = #p.ledger, 1, -1 do
		local e = p.ledger[i]
		if e.tx == txId then
			if e.d then for r, n in e.d do p.resources[r] = math.max(0, (p.resources[r] or 0) - n) end end
			if e.item then p.items[e.item] = math.max(0, (p.items[e.item] or 0) - e.n) end
			table.remove(p.ledger, i)
			local ti = table.find(p.txIds, txId)
			if ti then table.remove(p.txIds, ti) end
			return true
		end
	end
	return false
end

--- Record a suspicious event on the profile (audit trail). Enough flags freeze rewards for review.
function Profile.flag(userId: number, why: string)
	local p = Profile.loaded[userId]
	if not p then return end
	table.insert(p.flags, { t = os.time(), why = why })
	if #p.flags > 20 then table.remove(p.flags, 1) end
	if #p.flags >= Config.ECON.flagFreezeAt then p.frozen = true end
	print(`[V1Econ] flag user={userId} {why}`)
end

--- Owner-only economy admin (Creator or Studio). cmd: "unfreeze" clears flags, "audit" prints ledger+flags to the server log.
function Profile.admin(caller: Player, cmd, userId): (boolean, string)
	if not (caller.UserId == game.CreatorId or game:GetService("RunService"):IsStudio()) then return false, "Not allowed" end
	local p = Profile.loaded[type(userId) == "number" and userId or caller.UserId]
	if not p then return false, "Profile not on this server" end
	if cmd == "unfreeze" then p.frozen, p.flags = false, {}; return true, "Account unfrozen"
	elseif cmd == "audit" then
		print("[V1Econ] audit " .. game:GetService("HttpService"):JSONEncode({ resources = p.resources, flags = p.flags, frozen = p.frozen, daily = p.daily, ledger = p.ledger }))
		return true, "Audit printed to server log"
	end
	return false, "Unknown command"
end

--- Reward gate: valid match + participation + daily/hourly caps. Returns ok, reason.
function Profile.grant(userId: number, matchId: string, scale: number, won: boolean, info)
	local p = Profile.loaded[userId]
	if not p or table.find(p.recentMatchIds, matchId) then return false, "duplicate" end
	local E = Config.ECON
	if p.frozen then return false, "frozen" end
	if info then
		if not info.participated then return false, "no participation" end
		if info.seconds < E.minSecondsForPay then return false, "too short" end
		if not won and info.wavesCleared < E.minWavesForLossPay then return false, "lost too early" end
	end
	local now = os.time()
	local fresh = {}
	for _, t in p.paidAt do if now - t < 3600 then table.insert(fresh, t) end end
	p.paidAt = fresh
	if #fresh >= E.maxPaidPerHour then Profile.flag(userId, "paid-matches/hour exceeded"); return false, "hourly cap" end
	local day = now // 86400
	if p.daily.day ~= day then p.daily.day, p.daily.matches = day, 0 end
	local reduced = p.daily.matches >= E.dailyFullMatches
	if reduced then scale *= E.overCapScale end
	p.daily.matches += 1
	table.insert(p.paidAt, now)
	local bundle = {}
	for r, base in Config.BRU do bundle[r] = math.floor(base * scale + 0.5) end -- server-computed; scale = difficulty x result
	if not Profile.apply(userId, bundle, "match", "match:" .. matchId) then return false end
	p.matches += 1
	for _, pl in Players:GetPlayers() do if pl.UserId == userId then pcall(function() pl:SetAttribute("Matches", p.matches) end) end end
	local earned = {}
	if won then
		p.wins += 1
		p.milestones = p.milestones or {}
		earned = milestones(userId, p, info or {})
	end
	if info and info.mode == "Endless" then p.bestEndlessWave = math.max(p.bestEndlessWave or 0, info.wavesCleared or 0) end
	table.insert(p.recentMatchIds, matchId)
	if #p.recentMatchIds > 100 then table.remove(p.recentMatchIds, 1) end
	task.spawn(Profile.saveId, userId) -- persist now: a server crash after paying must not lose the reward
	return true, nil, earned, { bundle = bundle, reduced = reduced } -- 4th: what was paid, for the results screen
end

--- Write now (used by claims so reward and claim state persist together, in one UpdateAsync).
--- Returns true only if the store really took the write (false when another server holds the lock or storage fails).
function Profile.saveId(userId: number): boolean
	local p = Profile.loaded[userId]
	if not p or p.temporary then return false end
	local wrote = false
	local ok = retry(function()
		wrote = false
		store:UpdateAsync("p_" .. userId, function(old)
			if old and old.lock and old.lock.job ~= jobId then return nil end -- lost the lock: never overwrite the owner
			p.lock = { job = jobId, t = os.time() }
			wrote = true
			return p
		end)
	end)
	if ok and not wrote then print(`[V1Econ] save refused user={userId}: lock held by another server`) end
	return ok and wrote
end
function Profile.save(player: Player): boolean return Profile.saveId(player.UserId) end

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

function Profile.init(manualRelease: boolean?)
	Players.PlayerAdded:Connect(function(pl) task.spawn(Profile.load, pl) end)
	for _, pl in Players:GetPlayers() do task.spawn(Profile.load, pl) end
	if not manualRelease then Players.PlayerRemoving:Connect(Profile.release) end -- Kingdom releases itself after settling
	game:BindToClose(function() -- release everyone in parallel: shutdown gives ~30 s, and each release may retry with backoff
		local left = 0
		for _, pl in Players:GetPlayers() do
			left += 1
			task.spawn(function() pcall(Profile.release, pl); left -= 1 end)
		end
		local waited = 0
		while left > 0 and waited < 25 do task.wait(0.5); waited += 0.5 end
	end)
	task.spawn(function() -- heartbeat: autosave, which also rewrites the lock time IN THE STORE so other servers see this one is alive
		while true do
			task.wait(HEARTBEAT)
			for uid, p in Profile.loaded do if not p.temporary then task.spawn(Profile.saveId, uid) end end
		end
	end)
end
return Profile
