--!nonstrict
-- Backend tracker: server-side only, no client trust. Collects per-match balance + performance data so
-- tuning decisions come from measurements (§15.3, §25.3), not feel. Summary is printed as one JSON line
-- ("[V1Telemetry] {...}") and saved once per match to DataStore "V1MatchSummaries" (idempotent by matchId).
local HttpService = game:GetService("HttpService")
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")

local Telemetry = {}
local EVENT_CAP = 400
local SLOW_MS = 10 -- server step slower than this is counted (spec: <10 ms avg target, 20 ms hard limit)

local m -- current match record

local function fresh()
	return {
		matchId = HttpService:GenerateGUID(false), startedAt = os.time(), t0 = os.clock(),
		partySize = #Players:GetPlayers(), waves = {}, events = {}, byTower = {}, players = {}, perf = {},
		cash = { earned = 0, spent = 0, refunded = 0 }, leaks = 0, peakEnemies = 0, curWave = nil,
	}
end
m = fresh()

local function tower(defId)
	local t = m.byTower[defId]
	if not t then t = { built = 0, upgrades = 0, sold = 0, damage = 0, kills = 0 }; m.byTower[defId] = t end
	return t
end

--- Per-player contribution (damage by source, wall seconds, rally buffs...). Results screen reads this.
function Telemetry.contrib(uid: number, key: string, amount: number)
	local p = m.players[uid]
	if not p then p = {}; m.players[uid] = p end
	p[key] = (p[key] or 0) + amount
end
function Telemetry.players() return m.players end

function Telemetry.beginMatch()
	m = fresh()
	Telemetry.event("matchStart", { party = m.partySize })
end

function Telemetry.event(name: string, data)
	if #m.events >= EVENT_CAP then table.remove(m.events, 1) end
	table.insert(m.events, { t = math.round((os.clock() - m.t0) * 10) / 10, e = name, d = data })
end

function Telemetry.waveStart(wave: number, cash: number, cores: number)
	m.curWave = { wave = wave, start = os.clock(), cashStart = cash, coresStart = cores, leaks = 0, kills = 0 }
	Telemetry.event("waveStart", { wave = wave, cash = cash, cores = cores })
end

function Telemetry.waveEnd(cash: number, cores: number)
	local w = m.curWave
	if not w then return end
	w.clearSeconds = math.round((os.clock() - w.start) * 10) / 10
	w.cashEnd, w.coresEnd, w.start = cash, cores, nil
	table.insert(m.waves, w)
	m.curWave = nil
	Telemetry.event("waveEnd", { wave = w.wave, seconds = w.clearSeconds, leaks = w.leaks })
end

function Telemetry.built(defId, cost) tower(defId).built += 1; m.cash.spent += cost end
function Telemetry.upgraded(defId, cost) tower(defId).upgrades += 1; m.cash.spent += cost end
function Telemetry.sold(defId, refund) tower(defId).sold += 1; m.cash.refunded += refund end
function Telemetry.damage(defId, amount) if defId then tower(defId).damage += amount end end
function Telemetry.kill(defId, bounty)
	if defId then tower(defId).kills += 1 end
	m.cash.earned += bounty
	if m.curWave then m.curWave.kills += 1 end
end
function Telemetry.leak(enemyType)
	m.leaks += 1
	if m.curWave then m.curWave.leaks += 1 end
	Telemetry.event("leak", { enemy = enemyType })
end
function Telemetry.enemyCount(n) if n > m.peakEnemies then m.peakEnemies = n end end

--- ms of server time spent in one scheduler step of task `name`.
function Telemetry.perf(name: string, ms: number)
	local p = m.perf[name]
	if not p then p = { n = 0, sum = 0, max = 0, slow = 0 }; m.perf[name] = p end
	p.n += 1
	p.sum += ms
	if ms > p.max then p.max = ms end
	if ms > SLOW_MS then p.slow += 1 end
end

local function summary(result: string, reason: string)
	local perf = {}
	for k, p in m.perf do
		perf[k] = { steps = p.n, avgMs = math.round(p.sum / math.max(1, p.n) * 1000) / 1000, maxMs = math.round(p.max * 100) / 100, slowSteps = p.slow }
	end
	return {
		matchId = m.matchId, startedAt = m.startedAt, durationSec = math.round(os.clock() - m.t0), partySize = m.partySize,
		result = result, reason = reason, wavesCleared = #m.waves, leaks = m.leaks, peakEnemies = m.peakEnemies,
		cash = m.cash, byTower = m.byTower, players = m.players, waves = m.waves, perf = perf, events = m.events,
	}
end

--- Called once when a match finishes. Prints, then saves (best-effort, never blocks gameplay).
function Telemetry.endMatch(result: string, reason: string)
	local s = summary(result, reason)
	local ok, json = pcall(HttpService.JSONEncode, HttpService, s)
	if not ok then warn("[V1Telemetry] encode failed", json); return end
	print("[V1Telemetry] " .. json)
	task.spawn(function()
		local okStore, store = pcall(DataStoreService.GetDataStore, DataStoreService, "V1MatchSummaries")
		if not okStore then return end
		for attempt = 1, 3 do
			local okSave, err = pcall(store.UpdateAsync, store, s.matchId, function(old)
				if old then return nil end -- idempotent: never overwrite an existing record
				return s
			end)
			if okSave then return end
			if attempt == 3 then warn("[V1Telemetry] save failed (non-fatal):", err) end
			task.wait(2 ^ attempt + math.random()) -- capped exponential backoff with jitter
		end
	end)
	Telemetry.last = s
end

function Telemetry.current() return summary("InProgress", "") end

return Telemetry
