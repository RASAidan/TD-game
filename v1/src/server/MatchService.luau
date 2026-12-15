--!nonstrict
-- Match state machine + pooled cash + core ledger. Server owns everything; clients only send requests.
-- Lobby -> Preparation -> WaveActive -> (WaveComplete) -> [Draft: milestone 5] -> Preparation ... -> Victory | Defeat
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.V1.Config)
local EnemyService = require(script.Parent.EnemyService)
local TowerService = require(script.Parent.TowerService)
local Telemetry = require(script.Parent.Telemetry)
local Hero = require(script.Parent.HeroService)
local NPC = require(script.Parent.NPCService)
local Core = require(script.Parent.CoreService)
local Draft = require(script.Parent.DraftService)
local Mods = require(script.Parent.Modifiers)
local Profile = require(script.Parent.ProfileService)
local Analytics = require(script.Parent.Analytics)
local devices = {} -- userId -> client-reported device; noted into each match record at match start
local Rejoin = require(script.Parent.RejoinService)
local Handoff = require(script.Parent.HandoffService)
local Alpha = require(script.Parent.AlphaService)
local HttpService = game:GetService("HttpService")
local Route = require(RS.V1.Route)
local lastEndAt = nil -- os.clock() of the last results screen (rematch timing, ART-63)

local M = Config.MATCH
local Match = {}
local payLine -- defined above end_
local missingMembers -- defined below isHost (used by the snapshot too)
local s = {}
local remotes

local function newState()
	s = { matchId = HttpService:GenerateGUID(false), phase = "Lobby", wave = 0, cash = M.startCash, seed = math.random(1, 1000000), adj = 0, waveDefeats0 = 0, speed = 1, phaseEnd = 0,
		queue = {}, nextSpawn = 0, hpMult = 1, hostId = s.hostId, stats = {}, reason = "",
		combo = 0, comboLast = 0, bestCombo = 0, comboCash = 0, earlyCash = 0, gildedKills = 0,
		dareOffer = nil, dareAccepted = false, dare = nil, daresTaken = 0, daresFlawless = 0, odReady = {},
		preview = nil, introDone = {}, ready = {}, swBy = nil, swUsed = false, pay = {},
		expected = s.expected, arrived = s.arrived or {}, expectSince = s.expectSince, -- party ticket: survives rematches
		mode = s.mode or Config.DEFAULT_MODE } -- mode survives restart (host's last pick)
end

local function stat(uid)
	local t = s.stats[uid]
	if not t then t = { kills = 0, cashEarned = 0, towersBuilt = 0 }; s.stats[uid] = t end
	return t
end

local function spend(amount) -- economy authority
	if s.cash < amount then return false end
	s.cash -= amount
	return true
end

local function buildQueue(wave)
	local q = {}
	local SH = Config.sheetWave(wave)
	if SH then -- authored wave (DES-20): exact times, authored burst, no Director
		local sp = SH.spawns
		for i, e in sp do
			local burst = nil
			if SH.burstAt and e[1] == SH.burstAt then
				burst = 0
				for _, o in sp do if o[1] >= SH.burstAt and o[1] < SH.burstAt + Config.BURST.sheetWindow then burst += 1 end end
			end
			table.insert(q, { type = e[2], gap = if sp[i + 1] then sp[i + 1][1] - e[1] else 0, burst = burst })
		end
	end
	for _, g in (if SH then {} else Config.waveGroups(wave)) do
		local count = g[2]
		-- Director scales regular groups only; boss groups are never touched (fundamental mechanics stay fixed)
		if Config.DIRECTOR.enabled and not Config.ENEMIES[g[1]].boss then count = math.max(1, math.floor(count * (1 + s.adj) + 0.5)) end
		local B = Config.BURST -- ART-60: a fast, big group is a burst; its first item carries the warning
		local burst = B.enabled and g[3] <= B.maxGap and count >= B.minCount
		for i = 1, count do table.insert(q, { type = g[1], gap = g[3], burst = if burst and i == 1 then count else nil }) end
	end
	local G = Config.FUN.gilded -- maybe turn one regular enemy gold (seeded per match and wave: the same for everyone, replayable)
	local rng = Random.new(s.seed + wave * 7919)
	if G.enabled and wave >= G.fromWave and rng:NextNumber() < G.chance then
		local regular = {}
		for i, item in q do if not Config.ENEMIES[item.type].boss then table.insert(regular, i) end end
		if #regular > 0 then q[regular[rng:NextInteger(1, #regular)]].gilded = true end
	end
	return q
end

--- Between waves only. Inputs: leaks, hero defeats, clear time of the wave just played. Never reads spending/Robux.
local function directorEval(wave: number, clearSeconds: number, leaks: number)
	local D = Config.DIRECTOR
	local defeats = Hero.defeats - s.waveDefeats0
	local stress = leaks * 0.5 + defeats * 0.5 + (if clearSeconds > D.slowClearSeconds then 0.5 else 0)
	local adj = 0
	if stress >= 1 then adj = -D.maxAdj elseif stress == 0 and clearSeconds < D.fastClearSeconds then adj = D.maxAdj end
	s.adj = math.clamp(adj, -D.maxAdj, D.maxAdj)
	Telemetry.event("director", { afterWave = wave, adj = s.adj, stress = stress, enabled = D.enabled })
end

local function waveHasBoss(wave)
	for _, g in Config.waveGroups(wave) do if Config.ENEMIES[g[1]].boss then return true end end
	return false
end

--- Wave preview card (ART-62): the rolled counts for a wave (Director adjustment as it stands now), grouped by enemy in order.
local function previewOf(wave)
	if wave < 1 or wave > Config.MODES[s.mode].waves then return nil end
	local rows, byType = {}, {}
	for _, item in buildQueue(wave) do
		local r = byType[item.type]
		if not r then
			r = { type = item.type, count = 0, burst = false, boss = Config.ENEMIES[item.type].boss == true }
			byType[item.type] = r
			table.insert(rows, r)
		end
		r.count += 1
		if item.burst then r.burst = true end
	end
	return { wave = wave, rows = rows, boss = waveHasBoss(wave) }
end

--- Enemies a profile has met (NEW tag on the preview card). Mirrored to a player attribute for the client.
local function syncSeen(pl)
	local prof = Profile.loaded[pl.UserId]
	if not prof then return end
	prof.seen = prof.seen or {}
	local names = {}
	for k in prof.seen do table.insert(names, k) end
	pl:SetAttribute("SeenEnemies", table.concat(names, ","))
end

--- First spawn of an enemy type this match: mark it seen; the intro enemy (Shellback) gets its cue + name card (ART-61).
local function firstSpawn(typeName)
	if s.introDone[typeName] then return end
	s.introDone[typeName] = true
	local IN = Config.INTRO
	for _, pl in Players:GetPlayers() do
		local prof = Profile.loaded[pl.UserId]
		if prof then
			prof.seen = prof.seen or {}
			prof.intro = prof.intro or {}
			if IN.enabled and typeName == IN.enemy then
				local n = prof.intro[typeName] or 0
				remotes.Fx:FireClient(pl, "intro", typeName, if n < IN.cards then IN.text else nil)
				prof.intro[typeName] = n + 1
			end
			prof.seen[typeName] = true
			syncSeen(pl)
		elseif IN.enabled and typeName == IN.enemy then
			remotes.Fx:FireClient(pl, "intro", typeName, IN.text)
		end
	end
end

--- Burst warning (ART-60): tell everyone `lead` seconds ahead. The spawn waits for the full warning (server time decides).
local function warnBurst(item, lead)
	local def = Config.ENEMIES[item.type]
	remotes.Fx:FireAllClients("burstWarn", Route.at(0), { enemy = item.type, lore = def.lore or item.type, count = item.burst,
		spawnAt = workspace:GetServerTimeNow() + lead, wave = s.wave })
	Telemetry.count("burstWarn")
end

--- Next item is a burst: warn exactly warnSeconds before it spawns; if the gap is shorter, hold the spawn so the warning runs in full.
local function planWarn(nxt, now)
	if not nxt or not nxt.burst then return end
	local W = Config.BURST.warnSeconds
	if s.nextSpawn - now < W then s.nextSpawn = now + W end
	s.warnItem, s.warnAt = nxt, s.nextSpawn - W
end

local function enterPrep()
	TowerService.limit = Config.towerLimit(s.wave, s.party or 1)
	s.phase = "Preparation"
	-- Wave Dare offer for the coming wave (seeded: same offer for everyone, replayable). Never on boss waves.
	local DR = Config.FUN.dare
	s.dare, s.dareAccepted, s.dareOffer = nil, false, nil
	TowerService.rangeMult = 1
	if DR.enabled and s.wave >= DR.fromWave and not waveHasBoss(s.wave) then
		s.dareOffer = DR.list[Random.new(s.seed + s.wave * 104729):NextInteger(1, #DR.list)]
	end
	TowerService.undoTag = s.wave -- free undo window opens
	TowerService.resync()
	s.phaseEnd = os.clock() + Config.prepSeconds(s.wave) / s.speed -- wave speed affects prep duration only
	s.preview = previewOf(s.wave)
end

local function startWave()
	s.phase = "WaveActive"
	if waveHasBoss(s.wave) then s.speed = 1 end -- boss waves always run at normal speed
	s.queue = buildQueue(s.wave)
	s.dare = if s.dareAccepted then s.dareOffer else nil
	TowerService.rangeMult = if s.dare then s.dare.range or 1 else 1
	TowerService.undoTag = nil -- free undo window closes
	TowerService.resync()
	if s.dare then
		s.daresTaken += 1
		Telemetry.count("dareAccepted")
		Telemetry.note("dare", { id = s.dare.id, wave = s.wave })
	end
	s.nextSpawn = os.clock() + 1
	s.cap = (Config.sheetWave(s.wave) or {}).cap -- authored live-enemy cap (SRV-12): a weak defence stretches the wave, never floods it
	s.warnItem = nil
	planWarn(s.queue[1], os.clock())
	s.preview = previewOf(s.wave + 1) -- one wave ahead during the wave (Director may still move counts by ~5%)
	s.waveStart, s.waveLeaks, s.waveDefeats0 = os.clock(), 0, Hero.defeats
	Telemetry.waveStart(s.wave, s.cash, M.cores - Core.lost)
	local names, seen = {}, {}
	for _, it in s.queue do if not seen[it.type] then seen[it.type] = true; table.insert(names, Config.ENEMIES[it.type].lore or it.type) end end -- what really spawns (sheet or groups), lore names
	remotes.Fx:FireAllClients("toast", (if waveHasBoss(s.wave) then "BOSS WAVE " else "Wave ") .. s.wave .. ": " .. table.concat(names, ", ") .. " incoming")
end

--- One plain results line per player: what they earned, or why nothing was paid (gap audit item 3).
local REFUSED = {
	["no participation"] = "No reward: you need to help more (build, fight or guard) to be paid.",
	["too short"] = `No reward: matches under {Config.ECON.minSecondsForPay} seconds do not pay.`,
	["lost too early"] = `No reward: a loss pays only after clearing {Config.ECON.minWavesForLossPay} waves.`,
	["hourly cap"] = "No reward: too many paid matches this hour. Take a short break.",
	frozen = "No reward: rewards are paused on this account. Contact the game owner.",
	duplicate = "Reward already paid for this match.",
}
payLine = function(ok, why, paid, _info)
	if not ok then return REFUSED[why or ""] or "No reward this time (saving was unavailable)." end
	local parts = {}
	for _, r in Config.RESOURCES do
		local n = paid and paid.bundle[r]
		if n and n > 0 then table.insert(parts, `+{n} {string.lower(r)}`) end
	end
	local line = if #parts > 0 then "Earned " .. table.concat(parts, "  ") else "No resources this time."
	if paid and paid.reduced then line ..= `  (over {Config.ECON.dailyFullMatches} matches today: reduced pay)` end
	return line
end

local function end_(phase, reason)
	s.phase, s.reason = phase, reason or ""
	s.preview, s.ready = nil, {}
	lastEndAt = os.clock()
	if phase ~= "Victory" then Telemetry.waveEnd(s.cash, M.cores - Core.lost) end -- Victory already logged its wave end
	Telemetry.setContext({ coresLeft = M.cores - Core.lost, cashLeft = s.cash, towersAlive = #TowerService.towers,
		bestCombo = s.bestCombo, comboCash = s.comboCash, earlyCash = s.earlyCash, gildedKills = s.gildedKills,
		daresTaken = s.daresTaken, daresFlawless = s.daresFlawless })
	Telemetry.endMatch(phase, s.reason)
	for uid in Rejoin.slots do Handoff.clearRejoin(uid) end -- match over: nothing left to rejoin
	Rejoin.slots = {}
	s.clearEnemies = true -- cleared next tick (end_ can run inside the enemy tick loop)
	local won = phase == "Victory"
	if reason == "Host left" then return end -- abandoned matches pay nothing
	local cleared = if won then s.wave else math.max(s.wave - 1, 0)
	local mult = if won then 1 else Config.PARTIAL_REWARD
	local MD = Config.MODES[s.mode]
	if MD.winAtWave then -- Endless: judged by waves cleared, not by surviving to wave 100
		won = cleared >= MD.winAtWave
		mult = if won then math.min(MD.maxScale, 1 + MD.bonusPer10 * ((cleared - MD.winAtWave) // 10)) else Config.PARTIAL_REWARD
	end
	local scale = Config.DIFFICULTY[Config.MATCH_DIFFICULTY].reward * mult
	local info = { seconds = os.clock() - (s.startedAt or os.clock()), wavesCleared = cleared, mode = s.mode }
	for _, pl in Players:GetPlayers() do
		local st = s.stats[pl.UserId]
		local tp = Telemetry.players()[pl.UserId] or {}
		local score = (tp.towerDamage or 0) + (tp.heroDamage or 0) + (tp.mountDamage or 0) + (tp.wallSeconds or 0) * Config.CONTRIB.wallSecond + (tp.rallyBuffs or 0) * Config.CONTRIB.rallyBuff
		info.participated = st ~= nil and score >= Config.ECON.minContribution -- AFK / token-effort players are never paid
		info.flawless = won and M.cores - Core.lost >= M.cores
		info.difficulty = Config.MATCH_DIFFICULTY
		local ok, why, earned, paid = Profile.grant(pl.UserId, s.matchId, scale, won, info) -- idempotent by matchId
		if not ok then print(`[V1Econ] no pay user={pl.UserId}: {why}`) end
		s.pay[tostring(pl.UserId)] = payLine(ok, why, paid, info)
		if earned and #earned > 0 then
			Telemetry.note("secondWindEarned", { uid = pl.UserId, why = earned })
			remotes.Fx:FireClient(pl, "toast", "You earned a SECOND WIND! Bring it to a boss fight from the lobby.")
		end
	end
end

--- Team kill combo (Config.FUN.combo): kills close together chain; every `step` kills pays a growing bonus.
local function comboKill(pos)
	local CB = Config.FUN.combo
	if not CB.enabled then return end
	local now = os.clock()
	s.combo = if now - s.comboLast <= CB.window then s.combo + 1 else 1
	s.comboLast = now
	s.bestCombo = math.max(s.bestCombo, s.combo)
	if s.combo % CB.step == 0 then
		local tier = math.min(s.combo // CB.step, CB.maxTier)
		local bonus = math.floor(CB.cashPerTier * tier * (s.incomeMult or 1))
		s.cash += bonus
		s.comboCash += bonus
		Telemetry.count("comboBonus")
		remotes.Fx:FireAllClients("combo", s.combo, bonus)
	end
end

--- All cores gone. On a boss wave with an armed Second Wind, it is used once instead (plan/15 section 7). Else: defeat.
local function coresGone()
	if s.phase ~= "WaveActive" then return end
	local SW = Config.SECOND_WIND
	if SW.enabled and s.swBy and not s.swUsed and waveHasBoss(s.wave) and Players:GetPlayerByUserId(s.swBy) then
		if Profile.item(s.swBy, "secondWind", -1, "used", "swUse:" .. s.matchId) then
			s.swUsed = true
			Core.lost = M.cores - SW.restoreCores
			Telemetry.count("secondWindUsed")
			Telemetry.note("secondWind", { uid = s.swBy, wave = s.wave })
			remotes.Fx:FireAllClients("toast", `SECOND WIND! {SW.restoreCores} cores restored. Hold the line!`)
			task.spawn(Profile.saveId, s.swBy)
			return true
		end
	end
	end_("Defeat", "All cores lost")
	return false
end

local function onKill(e, uid, source)
	local bounty = math.floor(e.def.bounty * Mods.get().bounty * (s.incomeMult or 1) * (if e.gilded then Config.FUN.gilded.bountyMult else 1))
	if e.gilded then
		s.gildedKills += 1
		Telemetry.count("gildedKill")
		remotes.Fx:FireAllClients("toast", `Gilded {e.def.lore or e.type} caught! +{bounty}`)
	end
	comboKill(e.pos)
	Hero.onKill(e.pos)
	if e.carrier then bounty += Core.recovered(e, uid) end
	Telemetry.kill(source, bounty)
	remotes.Fx:FireAllClients("pop", e.pos, "+" .. bounty, if e.carrier then Color3.fromRGB(255, 220, 90) else Color3.fromRGB(255, 205, 70), if e.def.boss then 14 else 5)
	s.cash += bounty
	if uid then
		local st = stat(uid)
		st.kills += 1
		st.cashEarned += bounty
	end
end

local function onLeak(e)
	Telemetry.leak(e.type)
	s.waveLeaks += 1
	if e.def.boss then -- the Warden never carries; reaching the gate costs cores outright
		if Core.lose(Config.CORE.bossLeakCores, nil, "boss") and coresGone() then return "restart" end
		return false
	end
	if Core.trySteal(e, os.clock()) then return true end -- it becomes a carrier
	-- could not steal (2 carriers out, or nothing stealable): the leak still costs (was free before 2026-12-15)
	local n = Config.CORE.overflowLeakCores or 0
	if n > 0 and Core.lose(n, nil, "leak") then coresGone() end
	return false
end

local function onCarrierEnd(e, how)
	if Core.lose(1, e, how) then coresGone() end
end

--- One plain "what went wrong / what to try" line from measured leaks, tower mix and unspent cash (handout section 9).
local function coachTip(won)
	local lb, mix = Telemetry.leakBy(), {}
	for _, t in TowerService.towers do
		local fam = Config.TOWERS[t.defId] and Config.TOWERS[t.defId].family
		if fam then mix[fam] = (mix[fam] or 0) + 1 end
	end
	local worst, n = nil, 0
	for k, v in lb do if v > n then worst, n = k, v end end
	if s.cash >= 300 and not won then return `You ended with {s.cash} unspent cash. Spend it on towers or upgrades before the next wave.` end
	local marks = 0
	for _, t in TowerService.towers do if t.defId == "archer_marksman" then marks += 1 end end
	local L = function(id) return Config.ENEMIES[id].lore or id end
	if worst == "SiegeWarden" then -- counters from the real numbers: Marksman x1.6 vs high HP; Frost slows the boss only 30%
		if marks == 0 then return `{L("SiegeWarden")} got through. Marksman towers hit it hardest; build two near the gate before wave 10.` end
		return `{L("SiegeWarden")} got through. Upgrade your Marksmen, and Bash it when it raises the war drums. Frost barely slows it.`
	end
	if worst == "Brute" and (mix.Siege or 0) == 0 and marks == 0 then return `{L("Brute")}s (armoured) leaked. Big hits beat armour: add a Marksman or a Demolisher.` end
	if worst == "Runner" and (mix.Frost or 0) == 0 then return `{L("Runner")}s got past. A Frost tower slows them, or Rapid Volley covers the start of the road.` end
	if worst == "Grunt" then return `{L("Grunt")}s leaked in numbers. Splash (Cluster Shot) clears packs; spread towers along the whole road.` end
	if won and M.cores - Core.lost >= M.cores then return "Perfect defence. Try a different tower mix or fewer towers for a harder run." end
	if #TowerService.towers < TowerService.limit - 4 then return `You used {#TowerService.towers} of {TowerService.limit} tower slots. More towers means more coverage.` end
	return "Upgrade towers near the gate and keep the hero on the busiest stretch."
end

--- Results "Next goal" line (ART-63): the nearest reachable goal; first rule that matches wins. Max 60 characters.
local function nextGoal(won)
	local MD = Config.MODES[s.mode]
	local cores, maxC = M.cores - Core.lost, M.cores
	if MD.winAtWave then return nil end -- Endless: per player (their own best), see goalsFor
	if won then
		if cores < maxC then return `Next goal: win with all {maxC} cores. You kept {cores}.` end
		return "Next goal: try Endless. How far past wave 10?"
	end
	if s.reason == "Host left" then return "Next goal: finish a match. The host left this one." end
	local n = math.max(s.wave, 1)
	if n < 5 then return `Next goal: reach wave 5. You got to wave {n}.` end
	local lb, worst, most = Telemetry.leakBy(), nil, 0
	for k, v in lb do if v > most then worst, most = k, v end end
	if worst == "Brute" then return `Next goal: beat wave {n}. Siege cracks Shellbacks.` end
	if worst == "Runner" then return `Next goal: beat wave {n}. Guard the first bend vs Skitters.` end
	return `Next goal: beat wave {n}. You were {math.max(cores, 0)} cores away.`
end

--- Endless next goal per player: pass their own best (profile bestEndlessWave, already updated by this match's grant).
local function goalsFor()
	if not Config.MODES[s.mode].winAtWave then return nil end
	local out = {}
	for _, pl in Players:GetPlayers() do
		local prof = Profile.loaded[pl.UserId]
		local best = (prof and prof.bestEndlessWave) or 0
		out[tostring(pl.UserId)] = `Next goal: pass wave {best + 1} (best: {best}).`
	end
	return out
end

local function results()
	local W, out = Config.CONTRIB, {}
	local total = 0
	for uid, p in Telemetry.players() do
		local pl = Players:GetPlayerByUserId(uid)
		local score = (p.towerDamage or 0) + (p.heroDamage or 0) + (p.mountDamage or 0)
			+ (p.rallyBuffs or 0) * W.rallyBuff + (p.wallSeconds or 0) * W.wallSecond + (p.coresRecovered or 0) * W.coreRecovered
			+ (p.stuns or 0) * W.stun + (p.warCryTowers or 0) * W.warCryTower + (p.chargeHits or 0) * W.chargeHit
		total += score
		table.insert(out, { name = if pl then pl.DisplayName else tostring(uid), score = math.floor(score),
			towerDamage = math.floor(p.towerDamage or 0), heroDamage = math.floor(p.heroDamage or 0), mountDamage = math.floor(p.mountDamage or 0),
			rally = p.rallyBuffs or 0, wall = math.floor(p.wallSeconds or 0), recovered = p.coresRecovered or 0,
			kills = (s.stats[uid] and s.stats[uid].kills) or 0, towers = (s.stats[uid] and s.stats[uid].towersBuilt) or 0 })
	end
	for _, r in out do r.share = if total > 0 then math.round(r.score / total * 100) else 0 end
	return { daresTaken = s.daresTaken, daresFlawless = s.daresFlawless, bestCombo = s.bestCombo, comboCash = s.comboCash, earlyCash = s.earlyCash, gildedKills = s.gildedKills, players = out, wavesCleared = math.max(0, s.wave - (if s.phase == "Victory" then 0 else 1)), coresLeft = M.cores - Core.lost,
		tip = coachTip(s.phase == "Victory"), goal = nextGoal(s.phase == "Victory") or Config.NEXT_GOAL, goals = goalsFor(), pay = s.pay }
end

--- userIds playing on a temporary (never saved) profile: storage down, or the previous server held the save > 20 s. Shown as a warning.
local function unsavedIds()
	local out = {}
	for _, pl in Players:GetPlayers() do
		local p = Profile.loaded[pl.UserId]
		if p and p.temporary then table.insert(out, pl.UserId) end
	end
	return out
end

--- Rematch votes (ART-63): non-hosts who tapped "Ready for rematch" and are still here, out of all non-hosts.
local function readyCount()
	if s.phase ~= "Victory" and s.phase ~= "Defeat" then return nil end
	local n, of = 0, 0
	for _, pl in Players:GetPlayers() do
		if pl.UserId ~= s.hostId then
			of += 1
			if s.ready[pl.UserId] then n += 1 end
		end
	end
	return { n = n, of = of }
end

local function snapshot()
	local now = os.clock()
	return {
		phase = s.phase, wave = s.wave, waves = Config.MODES[s.mode].waves, mode = s.mode, cash = s.cash, cores = M.cores - Core.lost, maxCores = M.cores,
		carriers = #Core.carriers, carrierLeft = Core.carrierLeft(now), draft = Draft.snapshot(now), adj = s.adj,
		speed = s.speed, timeLeft = if s.phase == "Preparation" then math.max(0, s.phaseEnd - now) else 0,
		hostId = s.hostId, enemies = EnemyService.count() + #s.queue, towers = #TowerService.towers, bossWave = s.wave > 0 and waveHasBoss(s.wave),
		waiting = if s.phase == "Lobby" then (function() local n, left = missingMembers(); return if n > 0 and left > 0 then { n = n, of = #s.expected, left = math.ceil(left) } else nil end)() else nil,
		maxTowers = TowerService.limit, reason = s.reason, unsaved = unsavedIds(),
		dare = if s.dareOffer and s.phase == "Preparation" then { name = s.dareOffer.name, desc = s.dareOffer.desc, accepted = s.dareAccepted, pay = Config.FUN.dare.payMult } else nil,
		daring = if s.dare and s.phase == "WaveActive" then s.dare.name else nil,
		combo = if now - s.comboLast <= Config.FUN.combo.window then s.combo else 0, bestCombo = s.bestCombo,
		earlyBonus = if Config.FUN.earlyCall.enabled and s.phase == "Preparation" then math.floor(math.max(0, s.phaseEnd - now) * s.speed * Config.FUN.earlyCall.perSecond * (s.incomeMult or 1)) else 0,
		results = if s.phase == "Victory" or s.phase == "Defeat" then results() else nil,
		preview = s.preview, ready = readyCount(),
		sw = if s.swBy then { by = s.swBy, used = s.swUsed } else nil,
	}
end

local function reset()
	EnemyService.clear()
	Core.reset()
	Draft.reset()
	Mods.reset()
	TowerService.clear()
	TowerService.rangeMult, TowerService.undoTag = 1, nil
	Hero.reset()
	NPC.reset()
	newState()
end

function Match.init(r)
	remotes = r
	newState()
	EnemyService.onKill, EnemyService.onLeak, EnemyService.onCarrierEnd = onKill, onLeak, onCarrierEnd
	Core.init(r)
	local function claimHost()
		if not s.hostId or not Players:GetPlayerByUserId(s.hostId) then
			local first = Players:GetPlayers()[1]
			s.hostId = first and first.UserId or nil
		end
	end
	Handoff.onFailed = function(p, msg) remotes.Fx:FireClient(p, "toast", msg) end
	task.spawn(Handoff.loadServerTicket) -- reserved Battle server: party ticket from MemoryStore (no-op in Studio)
	Players.PlayerAdded:Connect(function(p)
		local live = s.phase ~= "Lobby" and s.phase ~= "Victory" and s.phase ~= "Defeat"
		local verdict, ticket = Handoff.checkJoin(p, live and Rejoin.canRejoin(p.UserId)) -- may wait briefly for the ticket
		if not p.Parent then return end
		if verdict == "kingdom" then
			Handoff.returnToKingdom({ p }) -- arrived without a reserved server: battles start from the Kingdom
			task.delay(20, function() if p.Parent then p:Kick("Battles start from the Kingdom. Please rejoin the game.") end end)
			return
		elseif verdict == "reject" then
			p:Kick("This battle belongs to another party.")
			return
		end
		live = s.phase ~= "Lobby" and s.phase ~= "Victory" and s.phase ~= "Defeat" -- phase may have moved while waiting
		-- A party member on the ticket who loaded after Start is let in like a rejoiner (gap audit item 2).
		local late = live and s.expected ~= nil and table.find(s.expected, p.UserId) ~= nil and not s.arrived[p.UserId]
		if live and not Rejoin.onJoin(p) and not late then
			p:Kick("Match in progress. Join the next one.") -- only slot holders may enter a live match
			return
		end
		if late then Telemetry.event("lateJoin", { uid = p.UserId, wave = s.wave }); task.defer(Match.rescaleParty, "late") end
		if live then Handoff.clearRejoin(p.UserId) end
		s.arrived[p.UserId] = true
		if ticket and type(ticket.partyUserIds) == "table" and not s.expected then -- who the Kingdom sent: Start waits for them
			s.expected = {}
			for _, id in ticket.partyUserIds do if type(id) == "number" then table.insert(s.expected, id) end end
			s.expectSince = os.clock()
		end
		if ticket and s.phase == "Lobby" then -- Kingdom handoff: the ticket names the host and the mode
			if Players:GetPlayerByUserId(ticket.hostUserId) then s.hostId = ticket.hostUserId end
			if type(ticket.mode) == "string" and Config.MODES[ticket.mode] then s.mode = ticket.mode end
		end
		claimHost()
	end)
	Players.PlayerRemoving:Connect(function(p)
		local live = s.phase ~= "Lobby" and s.phase ~= "Victory" and s.phase ~= "Defeat"
		if live then
			-- Anyone who leaves a live match (host included) keeps a rejoin slot; the match goes on (gap audit item 5).
			Rejoin.onLeave(p, false) -- slot held REJOIN.seconds; towers keep their owner id
			Handoff.markRejoin(p.UserId) -- lets the Kingdom offer "Rejoin battle" for the same window
		end
		if p.UserId == s.swBy and s.phase == "Lobby" then s.swBy = nil end -- their Second Wind leaves with them
		-- Host left (lobby, live match or results): hand the host role to the next player. Deferred: p is still listed now.
		if p.UserId == s.hostId then
			task.defer(function()
				s.hostId = nil
				claimHost()
				s.ready = {}
				local h = s.hostId and Players:GetPlayerByUserId(s.hostId)
				if h then remotes.Fx:FireAllClients("toast", `{p.DisplayName} left. {h.DisplayName} is now the host.`) end
				if h and live then Telemetry.count("hostMigrated") end
			end)
		end
	end)
	claimHost()
end

function Match.tick(dt)
	local now = os.clock()
	if s.clearEnemies then s.clearEnemies = false; EnemyService.clear() end
	if s.phase ~= "Lobby" and s.phase ~= "Victory" and s.phase ~= "Defeat" then -- a leaver's rejoin slot ran out: they are gone for good
		local expired = false
		for uid, slot in Rejoin.slots do
			if now >= slot.expires then Rejoin.slots[uid] = nil; expired = true end
		end
		if expired then Match.rescaleParty("left") end
	end
	if s.phase == "Preparation" then
		if now >= s.phaseEnd then startWave() end
	elseif s.phase == "Draft" then
		if Draft.update(now) then
			TowerService.resync()
			Hero.refreshHp()
			s.wave += 1
			enterPrep()
		end
	elseif s.phase == "WaveActive" then
		if s.warnItem and now >= s.warnAt then -- burst warning exactly warnSeconds before its spawn
			warnBurst(s.warnItem, math.max(0, s.nextSpawn - now))
			s.warnItem = nil
		end
		if #s.queue > 0 and now >= s.nextSpawn and s.cap and EnemyService.count() >= s.cap and not s.queue[1].burst then
			s.nextSpawn = now + 0.25 -- at the live cap: wait (bursts are authored and never held back)
		elseif #s.queue > 0 and now >= s.nextSpawn then
			local item = table.remove(s.queue, 1)
			EnemyService.spawn(item.type, s.hpMult * Config.waveHp(s.wave) * (if s.dare then s.dare.hp or 1 else 1), item.gilded, s.dare)
			firstSpawn(item.type)
			if item.gilded then
				Telemetry.count("gildedSpawn")
				remotes.Fx:FireAllClients("toast", `A GILDED {Config.ENEMIES[item.type].lore or item.type} appeared! Kill it for x{Config.FUN.gilded.bountyMult} cash`)
			end
			-- wave speed affects spawn interval only. Scheduled from the planned time (not the tick time) so authored timings do not
			-- drift ~1 tick per spawn; bounded so a lagging server never fires a catch-up burst.
			s.nextSpawn = math.max(s.nextSpawn, now - 0.1) + item.gap / s.speed
			planWarn(s.queue[1], now)
		elseif #s.queue == 0 and EnemyService.count() == 0 then
			local DR = Config.FUN.dare
			local flawless = s.waveLeaks == 0
			local dareMult = if s.dare then DR.payMult * (if flawless then 1 + DR.flawlessBonus else 1) else 1
			local pay = math.floor((M.waveClearBase + M.waveClearPerWave * s.wave) * Mods.get().clearBonus * (s.incomeMult or 1) * dareMult)
			s.cash += pay
			if s.dare and flawless then s.daresFlawless += 1; Telemetry.count("dareFlawless") end
			remotes.Fx:FireAllClients("toast", `Wave {s.wave} cleared! +{pay} cash` .. (if s.dare then `  (Dare: {s.dare.name} x{dareMult})` else "") .. (if flawless then "  FLAWLESS" else ""))
			s.dare = nil
			TowerService.rangeMult = 1
			Telemetry.waveEnd(s.cash, M.cores - Core.lost)
			if s.wave >= Config.MODES[s.mode].waves then
				end_("Victory", "")
			else
				directorEval(s.wave, now - s.waveStart, s.waveLeaks)
				if Config.MODES[s.mode].draftWaves[s.wave] then
					s.phase = "Draft" -- separate sub-phase; does not consume the preparation window
					Draft.begin(s.seed, s.wave, now)
				else
					s.wave += 1
					enterPrep()
				end
			end
		end
	end
end

function Match.broadcast()
	remotes.State:FireAllClients(snapshot())
end

local function isHost(p) return p.UserId == s.hostId end

--- Party members on the ticket who have not arrived yet, and how long Start still waits for them.
missingMembers = function(): (number, number)
	if not s.expected then return 0, 0 end
	local n = 0
	for _, id in s.expected do if not s.arrived[id] then n += 1 end end
	return n, math.max(0, (s.expectSince or 0) + Config.MATCH.waitForPartySeconds - os.clock())
end

local function towerOwnerOrHost(p, id)
	for _, t in TowerService.towers do
		if t.id == id then return t.ownerUserId == p.UserId or isHost(p) end
	end
	return false
end

local function reply(p, ok, msg)
	if not ok and msg then remotes.Fx:FireClient(p, "toast", msg) end
end

--- Enemy HP follows who is really playing (gap audit item 10): when a leaver's rejoin slot runs out, or a late party
-- member arrives, enemies spawned from now on use the current party size. Cash, tower limit and enemies already out stay.
local function rescaleParty(why: string)
	local n = math.clamp(#Players:GetPlayers(), 1, 4)
	local hp = M.partyHpMult[n] * Config.DIFFICULTY[Config.MATCH_DIFFICULTY].hp
	if math.abs(hp - (s.hpMult or 0)) < 1e-6 then return end
	s.hpMult = hp
	Telemetry.note("partyRescale", { why = why, players = n, hpMult = hp, wave = s.wave })
	if why == "left" then remotes.Fx:FireAllClients("toast", `A teammate left for good. Enemies now scale for {n} player{if n == 1 then "" else "s"}.`) end
end
Match.rescaleParty = rescaleParty

--- Lobby -> Preparation. Party size, difficulty and start cash are fixed here for the whole match.
local function startMatch()
	s.wave = 1
	s.startedAt = os.clock()
	local D = Config.DIFFICULTY[Config.MATCH_DIFFICULTY]
	s.hpMult = M.partyHpMult[math.clamp(#Players:GetPlayers(), 1, 4)] * D.hp
	s.incomeMult = M.partyIncomeMult[math.clamp(#Players:GetPlayers(), 1, 4)]
	s.party = math.clamp(#Players:GetPlayers(), 1, 4)
	s.cash = math.floor(M.startCash * s.incomeMult * D.startCash)
	Telemetry.beginMatch()
	for _, pl in Players:GetPlayers() do if devices[pl.UserId] then Telemetry.note("device", devices[pl.UserId]) end end
	for _, pl in Players:GetPlayers() do -- Kingdom gear in use (Blacksmith/Stable sidegrades), for balance checks
		local prof = Profile.loaded[pl.UserId]
		local _, w = Config.gearFor(prof, "weapon")
		local _, tk = Config.gearFor(prof, "tack")
		Telemetry.note("gear", { uid = pl.UserId, w = w, t = tk })
	end
	Telemetry.setContext({ build = Config.ALPHA.build, difficulty = Config.MATCH_DIFFICULTY, hpMult = s.hpMult, incomeMult = s.incomeMult, startCash = s.cash, maxTowers = Config.towerLimit(1, s.party), mode = s.mode })
	Mods.reset()
	Core.reset()
	Draft.reset()
	Hero.reset()
	NPC.deploy()
	enterPrep()
	for _, pl in Players:GetPlayers() do syncSeen(pl) end
	if lastEndAt then Telemetry.note("rematch", { gap = math.floor(os.clock() - lastEndAt) }); lastEndAt = nil end -- ART-63: results -> next match time
end

--- p: Player, d: untrusted payload table
function Match.request(p, d)
	if type(d) ~= "table" or type(d.type) ~= "string" then return end
	local t = d.type
	local building = s.phase == "Preparation" or s.phase == "WaveActive"
	local heroOk = building or s.phase == "Lobby" -- hero keys/buttons also work in the lobby for practice
	if t == "start" then
		if isHost(p) and s.phase == "Lobby" then
			local missing, waitLeft = missingMembers()
			if missing > 0 and waitLeft > 0 then
				reply(p, false, `Waiting for {missing} party member(s) to load ({math.ceil(waitLeft)}s)`)
			else
				startMatch()
			end
		end
	elseif t == "nextWave" then
		if isHost(p) and s.phase == "Preparation" then
			local EC = Config.FUN.earlyCall -- unused prep time (in game seconds) becomes team cash
			local bonus = if EC.enabled then math.floor(math.max(0, s.phaseEnd - os.clock()) * s.speed * EC.perSecond * (s.incomeMult or 1)) else 0
			if bonus > 0 then
				s.cash += bonus
				s.earlyCash += bonus
				Telemetry.count("earlyCall")
				remotes.Fx:FireAllClients("toast", `Early call! +{bonus} cash`)
			end
			startWave()
		end
	elseif t == "dare" then -- host toggles the offered Wave Dare during Preparation
		if isHost(p) and s.phase == "Preparation" and s.dareOffer then
			s.dareAccepted = not s.dareAccepted
			remotes.Fx:FireAllClients("toast", if s.dareAccepted then `Dare accepted: {s.dareOffer.name}. Wave pay x{Config.FUN.dare.payMult}` else "Dare declined")
		end
	elseif t == "overdrive" then -- any player, one charge each, during a wave
		local OD = Config.FUN.overdrive
		if OD.enabled and s.phase == "WaveActive" and type(d.id) == "number" then
			local now = os.clock()
			if now < (s.odReady[p.UserId] or 0) then
				reply(p, false, `Overdrive recharging: {math.ceil(s.odReady[p.UserId] - now)}s`)
			elseif TowerService.overdrive(d.id) then
				s.odReady[p.UserId] = now + OD.cooldown
				p:SetAttribute("CdOverdrive", workspace:GetServerTimeNow() + OD.cooldown)
				Telemetry.count("overdrive")
			end
		elseif OD.enabled and s.phase ~= "WaveActive" then
			reply(p, false, "Overdrive works during a wave")
		end
	elseif t == "vote" then
		if s.phase == "Draft" then Draft.vote(p.UserId, d.index) end
	elseif t == "setSpeed" then
		if isHost(p) and s.phase == "WaveActive" and table.find(M.speeds, d.speed) and not waveHasBoss(s.wave) then s.speed = d.speed end
	elseif t == "place" and building then
		if type(d.id) == "string" then
			local ok, why = TowerService.place(p.UserId, d.id, d.x, d.z, spend)
			if ok then
				stat(p.UserId).towersBuilt += 1
				Telemetry.count("towersPlaced")
				Telemetry.note("towerPlaced", { id = d.id, wave = s.wave, n = #TowerService.towers, cash = s.cash })
			end
			reply(p, ok, why)
		end
	elseif t == "place" and s.phase == "Lobby" then
		remotes.Fx:FireClient(p, "toast", "Press START MATCH first, then place towers")
	elseif t == "upgrade" and building and type(d.id) == "number" then
		reply(p, TowerService.upgrade(p.UserId, d.id, spend, if type(d.perk) == "string" then d.perk else nil))
	elseif t == "sell" and building and type(d.id) == "number" then
		if towerOwnerOrHost(p, d.id) then
			TowerService.sell(d.id, function(v) s.cash += v end)
		end
	elseif t == "target" and building and type(d.id) == "number" and type(d.mode) == "string" then
		if towerOwnerOrHost(p, d.id) then TowerService.setTargeting(d.id, d.mode) end
	elseif heroOk and (t == "attack" or t == "bash" or t == "cry" or t == "mode" or t == "mount" or t == "charge") then
		Hero.request(p, d)
	elseif t == "admin" then
		local _ok, msg = Profile.admin(p, d.cmd, d.userId)
		remotes.Fx:FireClient(p, "toast", msg)
	elseif t == "felt" then -- one-tap "how did that feel" survey (data collector)
		if table.find({ "bored", "right", "stressed", "unfair" }, d.v) and type(d.at) == "string" then
			Telemetry.note("felt", { v = d.v, at = string.sub(d.at, 1, 12), wave = s.wave, cores = M.cores - Core.lost, cash = s.cash, uid = p.UserId })
		end
	elseif t == "tut" then -- tutorial step reached (client-reported, analytics only, never trusted for rewards)
		if type(d.step) == "string" then Telemetry.note("tut", { step = string.sub(d.step, 1, 24), wave = s.wave, uid = p.UserId }) end
	elseif t == "device" then -- client-reported device (analytics only, once per join)
		local dev = Analytics.cleanDevice(d.dev)
		if dev and not devices[p.UserId] then dev.uid = p.UserId; devices[p.UserId] = dev end
	elseif t == "feedback" then
		local _ok, msg = Alpha.feedback(p, d.text, { phase = s.phase, wave = s.wave, cores = M.cores - Core.lost, cash = s.cash })
		remotes.Fx:FireClient(p, "toast", msg)
	elseif t == "leave" then -- results screen or the Battle lobby (solo players and hosts too: gap audit item 1)
		if s.phase == "Victory" or s.phase == "Defeat" or s.phase == "Lobby" then
			if Handoff.returnToKingdom({ p }) then remotes.Fx:FireClient(p, "toast", "Returning to the Kingdom...")
			elseif not Handoff.live() then remotes.Fx:FireClient(p, "toast", "Local test: the Kingdom is a separate file (Kingdom.rbxlx)") end
		end
	elseif t == "secondWind" then -- a holder arms (or disarms) the team's one Second Wind, lobby only
		local prof = Profile.loaded[p.UserId]
		if s.phase ~= "Lobby" or not Config.SECOND_WIND.enabled then
			reply(p, false, "Second Wind can only be brought from the lobby")
		elseif s.swBy == p.UserId then
			s.swBy = nil
		elseif s.swBy then
			reply(p, false, "Your team already brings a Second Wind")
		elseif not prof or (prof.items.secondWind or 0) < 1 then
			reply(p, false, "You have no Second Wind")
		else
			s.swBy = p.UserId
			remotes.Fx:FireAllClients("toast", `{p.DisplayName} brings a Second Wind (used only if the boss would win)`)
		end
	elseif t == "setMode" then
		if isHost(p) and s.phase == "Lobby" and type(d.mode) == "string" and Config.MODES[d.mode] then s.mode = d.mode end
	elseif t == "restart" then -- host: Play again = one tap to a new match (new wave roll); lobby = true goes back to the lobby (change mode)
		if isHost(p) and (s.phase == "Victory" or s.phase == "Defeat") then
			reset()
			if d.lobby ~= true then startMatch() end
		end
	elseif t == "ready" then -- non-host: "Ready for rematch" (shown to the host as n/m ready)
		if not isHost(p) and (s.phase == "Victory" or s.phase == "Defeat") then s.ready[p.UserId] = not s.ready[p.UserId] end
	end
end
return Match
