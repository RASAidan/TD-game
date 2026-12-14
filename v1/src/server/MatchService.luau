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
local Rejoin = require(script.Parent.RejoinService)
local HttpService = game:GetService("HttpService")

local M = Config.MATCH
local Match = {}
local s = {}
local remotes

local function newState()
	s = { matchId = HttpService:GenerateGUID(false), phase = "Lobby", wave = 0, cash = M.startCash, seed = math.random(1, 1000000), adj = 0, waveDefeats0 = 0, speed = 1, phaseEnd = 0,
		queue = {}, nextSpawn = 0, hpMult = 1, hostId = s.hostId, stats = {}, reason = "" }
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
	for _, g in Config.WAVES[wave] do
		local count = g[2]
		-- Director scales regular groups only; boss groups are never touched (fundamental mechanics stay fixed)
		if Config.DIRECTOR.enabled and not Config.ENEMIES[g[1]].boss then count = math.max(1, math.floor(count * (1 + s.adj) + 0.5)) end
		for i = 1, count do table.insert(q, { type = g[1], gap = g[3] }) end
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

local function enterPrep()
	s.phase = "Preparation"
	s.phaseEnd = os.clock() + M.prepSeconds / s.speed -- wave speed affects prep duration only
end

local function waveHasBoss(wave)
	for _, g in Config.WAVES[wave] do if Config.ENEMIES[g[1]].boss then return true end end
	return false
end

local function startWave()
	s.phase = "WaveActive"
	if waveHasBoss(s.wave) then s.speed = 1 end -- boss waves always run at normal speed
	s.queue = buildQueue(s.wave)
	s.nextSpawn = os.clock() + 1
	s.waveStart, s.waveLeaks, s.waveDefeats0 = os.clock(), 0, Hero.defeats
	Telemetry.waveStart(s.wave, s.cash, M.cores - Core.lost)
end

local function end_(phase, reason)
	s.phase, s.reason = phase, reason or ""
	if phase ~= "Victory" then Telemetry.waveEnd(s.cash, M.cores - Core.lost) end -- Victory already logged its wave end
	Telemetry.endMatch(phase, s.reason)
	s.clearEnemies = true -- cleared next tick (end_ can run inside the enemy tick loop)
	local won = phase == "Victory"
	if reason == "Host left" then return end -- abandoned matches pay nothing
	local scale = Config.DIFFICULTY[Config.MATCH_DIFFICULTY] * (if won then 1 else Config.PARTIAL_REWARD)
	for _, pl in Players:GetPlayers() do Profile.grant(pl.UserId, s.matchId, scale, won) end -- idempotent by matchId
end

local function onKill(e, uid, source)
	local bounty = math.floor(e.def.bounty * Mods.get().bounty)
	if e.carrier then bounty += Core.recovered(e, uid) end
	Telemetry.kill(source, bounty)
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
		if Core.lose(Config.CORE.bossLeakCores, nil, "boss") and s.phase == "WaveActive" then end_("Defeat", "All cores lost") end
		return false
	end
	return Core.trySteal(e, os.clock()) -- true => it becomes a carrier; false => no stealable core, it despawns
end

local function onCarrierEnd(e, how)
	if Core.lose(1, e, how) and s.phase == "WaveActive" then end_("Defeat", "All cores lost") end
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
	return { players = out, wavesCleared = math.max(0, s.wave - (if s.phase == "Victory" then 0 else 1)), coresLeft = M.cores - Core.lost,
		goal = Config.NEXT_GOAL }
end

local function snapshot()
	local now = os.clock()
	return {
		phase = s.phase, wave = s.wave, waves = M.waves, cash = s.cash, cores = M.cores - Core.lost, maxCores = M.cores,
		carriers = #Core.carriers, carrierLeft = Core.carrierLeft(now), draft = Draft.snapshot(now), adj = s.adj,
		speed = s.speed, timeLeft = if s.phase == "Preparation" then math.max(0, s.phaseEnd - now) else 0,
		hostId = s.hostId, enemies = EnemyService.count() + #s.queue, towers = #TowerService.towers,
		maxTowers = M.maxTowers, reason = s.reason,
		results = if s.phase == "Victory" or s.phase == "Defeat" then results() else nil,
	}
end

local function reset()
	EnemyService.clear()
	Core.reset()
	Draft.reset()
	Mods.reset()
	TowerService.clear()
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
	Players.PlayerAdded:Connect(function(p)
		local live = s.phase ~= "Lobby" and s.phase ~= "Victory" and s.phase ~= "Defeat"
		if live and not Rejoin.onJoin(p) then
			p:Kick("Match in progress. Join the next one.") -- only slot holders may enter a live match
			return
		end
		claimHost()
	end)
	Players.PlayerRemoving:Connect(function(p)
		if p.UserId == s.hostId and s.phase ~= "Lobby" and s.phase ~= "Victory" and s.phase ~= "Defeat" then
			end_("Defeat", "Host left") -- no host migration in V1
		elseif s.phase ~= "Lobby" and s.phase ~= "Victory" and s.phase ~= "Defeat" then
			Rejoin.onLeave(p, false) -- non-host: slot held 90 s; towers keep their owner id
		end
	end)
	claimHost()
end

function Match.tick(dt)
	local now = os.clock()
	if s.clearEnemies then s.clearEnemies = false; EnemyService.clear() end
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
		if #s.queue > 0 and now >= s.nextSpawn then
			local item = table.remove(s.queue, 1)
			EnemyService.spawn(item.type, s.hpMult)
			s.nextSpawn = now + item.gap / s.speed -- wave speed affects spawn interval only
		elseif #s.queue == 0 and EnemyService.count() == 0 then
			s.cash += math.floor((M.waveClearBase + M.waveClearPerWave * s.wave) * Mods.get().clearBonus)
			Telemetry.waveEnd(s.cash, M.cores - Core.lost)
			if s.wave >= M.waves then
				end_("Victory", "")
			else
				directorEval(s.wave, now - s.waveStart, s.waveLeaks)
				if M.draftWaves[s.wave] then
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

local function towerOwnerOrHost(p, id)
	for _, t in TowerService.towers do
		if t.id == id then return t.ownerUserId == p.UserId or isHost(p) end
	end
	return false
end

local function reply(p, ok, msg)
	if not ok and msg then remotes.Fx:FireClient(p, "toast", msg) end
end

--- p: Player, d: untrusted payload table
function Match.request(p, d)
	if type(d) ~= "table" or type(d.type) ~= "string" then return end
	local t = d.type
	local building = s.phase == "Preparation" or s.phase == "WaveActive"
	local heroOk = building or s.phase == "Lobby" -- hero keys/buttons also work in the lobby for practice
	if t == "start" then
		if isHost(p) and s.phase == "Lobby" then
			s.wave = 1
			s.hpMult = M.partyHpMult[math.clamp(#Players:GetPlayers(), 1, 4)]
			Telemetry.beginMatch()
			Mods.reset()
			Core.reset()
			Draft.reset()
			Hero.reset()
			NPC.deploy()
			enterPrep()
		end
	elseif t == "nextWave" then
		if isHost(p) and s.phase == "Preparation" then startWave() end
	elseif t == "vote" then
		if s.phase == "Draft" then Draft.vote(p.UserId, d.index) end
	elseif t == "setSpeed" then
		if isHost(p) and s.phase == "WaveActive" and table.find(M.speeds, d.speed) and not waveHasBoss(s.wave) then s.speed = d.speed end
	elseif t == "place" and building then
		if type(d.id) == "string" then
			local ok, why = TowerService.place(p.UserId, d.id, d.x, d.z, spend)
			if ok then stat(p.UserId).towersBuilt += 1 end
			reply(p, ok, why)
		end
	elseif t == "upgrade" and building and type(d.id) == "number" then
		reply(p, TowerService.upgrade(p.UserId, d.id, spend))
	elseif t == "sell" and building and type(d.id) == "number" then
		if towerOwnerOrHost(p, d.id) then
			TowerService.sell(d.id, function(v) s.cash += v end)
		end
	elseif t == "target" and building and type(d.id) == "number" and type(d.mode) == "string" then
		if towerOwnerOrHost(p, d.id) then TowerService.setTargeting(d.id, d.mode) end
	elseif heroOk and (t == "attack" or t == "bash" or t == "cry" or t == "mode" or t == "mount" or t == "charge") then
		Hero.request(p, d)
	elseif t == "restart" then
		if isHost(p) and (s.phase == "Victory" or s.phase == "Defeat") then reset() end
	end
end
return Match
