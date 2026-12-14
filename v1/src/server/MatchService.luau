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

local M = Config.MATCH
local Match = {}
local s = {}
local remotes

local function newState()
	s = { phase = "Lobby", wave = 0, cash = M.startCash, cores = M.cores, coresLost = 0, speed = 1, phaseEnd = 0,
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
		for i = 1, g[2] do table.insert(q, { type = g[1], gap = g[3] }) end
	end
	return q
end

local function enterPrep()
	s.phase = "Preparation"
	s.phaseEnd = os.clock() + M.prepSeconds / s.speed -- wave speed affects prep duration only
end

local function startWave()
	s.phase = "WaveActive"
	s.queue = buildQueue(s.wave)
	s.nextSpawn = os.clock() + 1
	Telemetry.waveStart(s.wave, s.cash, s.cores)
end

local function end_(phase, reason)
	s.phase, s.reason = phase, reason or ""
	Telemetry.waveEnd(s.cash, s.cores)
	Telemetry.endMatch(phase, s.reason)
end

local function onKill(e, uid, source)
	local bounty = e.def.bounty
	Telemetry.kill(source, bounty)
	s.cash += bounty
	if uid then
		local st = stat(uid)
		st.kills += 1
		st.cashEarned += bounty
	end
end

local function onLeak(e)
	-- Milestone 5 replaces this with Core Recovery (steal -> carry -> recover/lose).
	Telemetry.leak(e.type)
	s.cores = math.max(0, s.cores - 1)
	s.coresLost += 1
	if s.cores <= 0 and s.phase == "WaveActive" then end_("Defeat", "All cores lost") end
end

local function snapshot()
	local now = os.clock()
	return {
		phase = s.phase, wave = s.wave, waves = M.waves, cash = s.cash, cores = s.cores, maxCores = M.cores,
		speed = s.speed, timeLeft = if s.phase == "Preparation" then math.max(0, s.phaseEnd - now) else 0,
		hostId = s.hostId, enemies = EnemyService.count() + #s.queue, towers = #TowerService.towers,
		maxTowers = M.maxTowers, reason = s.reason, stats = s.stats,
	}
end

local function reset()
	EnemyService.clear()
	TowerService.clear()
	Hero.reset()
	NPC.reset()
	newState()
end

function Match.init(r)
	remotes = r
	newState()
	EnemyService.onKill, EnemyService.onLeak = onKill, onLeak
	local function claimHost()
		if not s.hostId or not Players:GetPlayerByUserId(s.hostId) then
			local first = Players:GetPlayers()[1]
			s.hostId = first and first.UserId or nil
		end
	end
	Players.PlayerAdded:Connect(claimHost)
	Players.PlayerRemoving:Connect(function(p)
		if p.UserId == s.hostId and s.phase ~= "Lobby" and s.phase ~= "Victory" and s.phase ~= "Defeat" then
			end_("Defeat", "Host left") -- no host migration in V1
		end
	end)
	claimHost()
end

function Match.tick(dt)
	local now = os.clock()
	if s.phase == "Preparation" then
		if now >= s.phaseEnd then startWave() end
	elseif s.phase == "WaveActive" then
		if #s.queue > 0 and now >= s.nextSpawn then
			local item = table.remove(s.queue, 1)
			EnemyService.spawn(item.type, s.hpMult)
			s.nextSpawn = now + item.gap / s.speed -- wave speed affects spawn interval only
		elseif #s.queue == 0 and EnemyService.count() == 0 then
			s.cash += M.waveClearBase + M.waveClearPerWave * s.wave
			Telemetry.waveEnd(s.cash, s.cores)
			if s.wave >= M.waves then
				end_("Victory", "")
			else
				s.wave += 1
				enterPrep() -- Draft sub-phase (waves 3/6/9) inserted here in milestone 5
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
	if t == "start" then
		if isHost(p) and s.phase == "Lobby" then
			s.wave = 1
			s.hpMult = M.partyHpMult[math.clamp(#Players:GetPlayers(), 1, 4)]
			Telemetry.beginMatch()
			Hero.reset()
			NPC.deploy()
			enterPrep()
		end
	elseif t == "nextWave" then
		if isHost(p) and s.phase == "Preparation" then startWave() end
	elseif t == "setSpeed" then
		if isHost(p) and s.phase == "WaveActive" and table.find(M.speeds, d.speed) then s.speed = d.speed end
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
	elseif building and (t == "attack" or t == "bash" or t == "cry" or t == "mode" or t == "mount" or t == "charge") then
		Hero.request(p, d)
	elseif t == "restart" then
		if isHost(p) and (s.phase == "Victory" or s.phase == "Defeat") then reset() end
	end
end
return Match
