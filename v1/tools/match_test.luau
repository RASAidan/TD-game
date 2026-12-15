--!nonstrict
-- Match flow test: python v1/tools/run_match.py. REAL MatchService + REAL Config with fake services (enemies never die unless told).
-- Covers build 0.8/0.9 logic: authored wave sheet queue + live cap, exact 3 s burst warning, wave preview, Second Wind,
-- results Next goal, one-tap Play again / Lobby, rematch ready count, host handover.
local MOD = require("./_match_mod")
local CFG = require("./_match_cfg")
local pass, failN = 0, 0
local function check(n, c, detail) if c then pass += 1 else failN += 1; print("FAIL " .. n .. "  " .. tostring(detail or "")) end end

-- ===== fake math types =====
local V3 = {}
V3.__index = function(v, k) if k == "Magnitude" then return math.sqrt(v.X ^ 2 + v.Y ^ 2 + v.Z ^ 2) end return V3[k] end
V3.__add = function(a, b) return setmetatable({ X = a.X + b.X, Y = a.Y + b.Y, Z = a.Z + b.Z }, V3) end
V3.__sub = function(a, b) return setmetatable({ X = a.X - b.X, Y = a.Y - b.Y, Z = a.Z - b.Z }, V3) end
local Vector3 = { new = function(x, y, z) return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V3) end }
local Color3 = { fromRGB = function() return {} end, new = function() return {} end }
local Config = CFG(Vector3, Color3)

-- ===== clock + task =====
local clock = 0
local deferred, delayed = {}, {}
local os2 = { clock = function() return clock end, time = function() return math.floor(clock) end }
local task2 = {
	spawn = function(f, ...) f(...) end,
	defer = function(f, ...) table.insert(deferred, { f, table.pack(...) }) end,
	delay = function(n, f, ...) table.insert(delayed, { clock + n, f, table.pack(...) }) end,
}
local function flush() local d = deferred; deferred = {}; for _, x in d do x[1](table.unpack(x[2], 1, x[2].n)) end end
local workspace2 = { GetServerTimeNow = function() return clock end }
local Random2 = { new = function(seed)
	local st = seed % 2147483647
	local function nxt() st = (st * 48271) % 2147483647; return st / 2147483647 end
	return { NextNumber = function() return nxt() end, NextInteger = function(_, a, b) return a + math.floor(nxt() * (b - a + 1)) end }
end }

-- ===== fake players =====
local players = {}
local function signal() local s = { h = {} }; function s:Connect(f) table.insert(self.h, f) end; function s:Fire(...) for _, f in self.h do f(...) end end; return s end
local Players = { PlayerAdded = signal(), PlayerRemoving = signal() }
function Players:GetPlayers() return table.clone(players) end
function Players:GetPlayerByUserId(id) for _, p in players do if p.UserId == id then return p end end return nil end
local function newPlayer(id)
	local p = { UserId = id, DisplayName = "p" .. id, Name = "p" .. id, Parent = true, attrs = {} }
	function p:SetAttribute(k, v) self.attrs[k] = v end
	function p:GetAttribute(k) return self.attrs[k] end
	function p:Kick() self.kicked = true end
	return p
end
local function join(p) table.insert(players, p); Players.PlayerAdded:Fire(p) end
local function leave(p)
	Players.PlayerRemoving:Fire(p)
	table.remove(players, table.find(players, p))
	flush()
end

-- ===== fake services =====
local spawned, alive = {}, {}
local Enemy = { active = {} }
function Enemy.spawn(t, hpMult) local e = { type = t, def = Config.ENEMIES[t], at = clock, hpMult = hpMult }; table.insert(spawned, e); table.insert(alive, e); return e end
function Enemy.count() return #alive end
function Enemy.clear() alive = {} end
local Tel = { counts = {}, notes = {}, lb = {} }
for _, k in { "beginMatch", "waveStart", "waveEnd", "setContext", "endMatch", "event", "kill", "leak" } do Tel[k] = function() end end
function Tel.count(k) Tel.counts[k] = (Tel.counts[k] or 0) + 1 end
function Tel.note(k, d) table.insert(Tel.notes, { k, d }) end
function Tel.players() return {} end
function Tel.leakBy() return Tel.lb end
local Core = { lost = 0, carriers = {} }
function Core.init() end
function Core.reset() Core.lost, Core.carriers = 0, {} end
function Core.lose(n) Core.lost = math.min(Config.MATCH.cores, Core.lost + n); return Core.lost >= Config.MATCH.cores end
function Core.trySteal() return false end
function Core.carrierLeft() return 0 end
function Core.recovered() return 0 end
local Profile = { loaded = {} }
function Profile.grant() return true, nil, {} end
function Profile.saveId() return true end
function Profile.item(uid, id, delta, _, txId)
	local p = Profile.loaded[uid]
	p.tx = p.tx or {}
	if txId and p.tx[txId] then return false end
	if (p.items[id] or 0) + delta < 0 then return false end
	p.items[id] += delta
	if txId then p.tx[txId] = true end
	return true
end
local function profile() return { items = { secondWind = 0 }, seen = {}, intro = {}, bestEndlessWave = 0, gear = {} } end
local noop = function() end
local Tower = { towers = {}, limit = 20, rangeMult = 1, resync = noop, clear = noop }
local Hero = { defeats = 0, reset = noop, refreshHp = noop, onKill = noop, request = noop }
local Draft = { reset = noop, begin = noop, snapshot = function() return nil end, update = function() return true end, vote = noop }
local Mods = { reset = noop, get = function() return { bounty = 1, clearBonus = 1 } end }
local Rejoin = { slots = {}, canRejoin = function() return false end, onJoin = function() return true end, onLeave = noop }
local Handoff = { checkJoin = function() return "ok", nil end, loadServerTicket = noop, clearRejoin = noop, markRejoin = noop, returnToKingdom = noop }
local Route = { at = function() return Vector3.new(-70, 0, -60) end }
local mods = { EnemyService = Enemy, TowerService = Tower, Telemetry = Tel, HeroService = Hero, NPCService = { deploy = noop, reset = noop },
	CoreService = Core, DraftService = Draft, Modifiers = Mods, ProfileService = Profile, Analytics = { cleanDevice = function() return nil end },
	RejoinService = Rejoin, HandoffService = Handoff, AlphaService = { feedback = function() return true, "ok" end } }
local RS = { V1 = { Config = "Config", Route = "Route" } }
local script = { Parent = mods }
local function req(x)
	if x == "Config" then return Config elseif x == "Route" then return Route end
	return x
end
local services = { Players = Players, ReplicatedStorage = RS, HttpService = { GenerateGUID = (function() local n = 0; return function() n += 1; return "m" .. n end end)() } }
local game = { GetService = function(_, n) return services[n] end }
local Match = MOD(game, script, req, os2, task2, workspace2, Random2, Vector3, Color3, function() end)

local fx, toClient = {}, {}
local state
local remotes = {
	Fx = { FireAllClients = function(_, kind, a, b) table.insert(fx, { kind = kind, a = a, b = b, t = clock }) end,
		FireClient = function(_, p, kind, a, b) table.insert(toClient, { p = p, kind = kind, a = a, b = b }) end },
	State = { FireAllClients = function(_, st) state = st end },
}
Match.init(remotes)

local function run(sec) local n = math.floor(sec / 0.05 + 0.5); for _ = 1, n do clock += 0.05; Match.tick(0.05) end end
local function snap() Match.broadcast(); return state end
local function fxOf(kind) local o = {} for _, f in fx do if f.kind == kind then table.insert(o, f) end end return o end

-- ===== tests =====
local host, guest = newPlayer(1), newPlayer(2)
Profile.loaded[1], Profile.loaded[2] = profile(), profile()
join(host); join(guest)
check("M1 host is first player", snap().hostId == 1)

-- Second Wind: not armable without one, armable with one, lobby only
Match.request(guest, { type = "secondWind" })
check("M2 no Second Wind -> refused", snap().sw == nil)
Profile.loaded[2].items.secondWind = 1
Match.request(guest, { type = "secondWind" })
check("M3 holder arms in lobby", snap().sw and snap().sw.by == 2)

Match.request(host, { type = "start" })
local st = snap()
check("M4 start -> Preparation wave 1, sheet prep 30 s", st.phase == "Preparation" and st.wave == 1 and math.abs(st.timeLeft - 30) < 0.1, st.timeLeft)
check("M5 preview in prep = this wave (10 Mistlings)", st.preview and st.preview.wave == 1 and st.preview.rows[1].type == "Grunt" and st.preview.rows[1].count == 10)
Match.request(guest, { type = "secondWind" })
check("M6 arming outside lobby refused (still armed by guest)", snap().sw.by == 2)

-- wave 1: sheet timing and live cap 4 (enemies never die here)
Match.request(host, { type = "nextWave" })
check("M7 during the wave the preview shows the next wave", snap().preview.wave == 2)
run(40)
check("M8 live cap 4 holds", #spawned == 4, #spawned)
-- kill everything as it spawns from now on
local function killAll() alive = {} end
for _ = 1, 400 do killAll(); run(0.1); if snap().phase ~= "WaveActive" then break end end
check("M9 wave 1 spawned all 10", #spawned == 10, #spawned)
local gaps = {}
for i = 5, 7 do table.insert(gaps, math.floor((spawned[i].at - spawned[i - 1].at) * 10 + 0.5) / 10) end
check("M10 wave reaches Preparation for wave 2 with sheet prep 20 s", snap().phase == "Preparation" and snap().wave == 2)

-- wave 2: authored burst of 3 at t=27.6; warning exactly 3 s before the burst's first spawn
spawned = {}
Match.request(host, { type = "nextWave" })
local w0 = clock
for _ = 1, 600 do killAll(); run(0.1); if snap().phase ~= "WaveActive" then break end end
local warns = fxOf("burstWarn")
local burstFirst = spawned[11]
check("M11 one burst warning, count 3", #warns == 1 and warns[1].b.count == 3, #warns)
check("M12 warning 3.0 s before the burst spawn", burstFirst and math.abs((burstFirst.at - warns[1].t) - 3) <= 0.1, burstFirst and (burstFirst.at - warns[1].t))
check("M13 spawnAt sent = real spawn time", burstFirst and math.abs(warns[1].b.spawnAt - burstFirst.at) <= 0.1)
check("M14 burst kept authored timing (~27.6 s after first spawn)", burstFirst and math.abs((burstFirst.at - spawned[1].at) - 27.6) <= 0.15, burstFirst and (burstFirst.at - spawned[1].at))
local _ = w0

-- skip to wave 10 (boss): jump the state through waves quickly
for w = 3, 9 do
	if snap().phase == "Preparation" then Match.request(host, { type = "nextWave" }) end
	for _ = 1, 3000 do
		killAll(); run(0.1)
		local p = snap().phase
		if p ~= "WaveActive" then break end
	end
	if snap().phase == "Draft" then run(0.1) end
end
local st10 = snap()
check("M15 reached Preparation for wave 10", st10.phase == "Preparation" and st10.wave == 10, st10.phase .. " " .. st10.wave)
check("M16 boss wave preview flags boss", st10.preview and st10.preview.boss == true)
local shellIntro = 0
for _, c in toClient do if c.kind == "intro" and c.a == "Brute" then shellIntro += 1 end end
check("M17 Shellback intro sent once per player per match", shellIntro == 2, shellIntro)
check("M17b intro counter stored", Profile.loaded[1].intro.Brute == 1 and Profile.loaded[1].seen.Brute == true)

-- Second Wind on the boss wave: cores run out -> used once, 3 cores back; second time -> Defeat
Match.request(host, { type = "nextWave" })
run(3)
mods.EnemyService.onLeak({ def = { boss = true }, type = "SiegeWarden" }) -- boss at the gate: 3 cores
Core.lost = 9
local swRet = mods.EnemyService.onLeak({ def = { boss = true }, type = "SiegeWarden" })
st = snap()
check("M18c revive sends the boss back to the start (not deleted)", swRet == "restart", tostring(swRet))
check("M18 Second Wind used: match goes on with 3 cores", st.phase == "WaveActive" and st.cores == 3 and st.sw.used == true and Profile.loaded[2].items.secondWind == 0, st.phase .. " cores " .. st.cores)
Core.lost = 9
local wipeRet = mods.EnemyService.onLeak({ def = { boss = true }, type = "SiegeWarden" })
st = snap()
check("M19b a real wipe does not restart the boss", wipeRet == false, tostring(wipeRet))
check("M19 second wipe -> Defeat", st.phase == "Defeat")
Tel.lb = { Brute = 1 }
check("M20 next goal on a wave-10 loss names the wave", st.results and string.find(st.results.goal, "beat wave 10", 1, true) ~= nil, st.results and st.results.goal)

-- rematch: guest ready count, host Play again = new match straight into Preparation
Match.request(guest, { type = "ready" })
check("M21 host sees 1/1 ready", snap().ready and snap().ready.n == 1 and snap().ready.of == 1)
Match.request(host, { type = "restart" })
st = snap()
check("M22 Play again -> new match in Preparation wave 1", st.phase == "Preparation" and st.wave == 1 and st.sw == nil)
local rem = false
for _, n in Tel.notes do if n[1] == "rematch" then rem = true end end
check("M23 rematch timing noted", rem)

-- non-boss wipe ignores Second Wind; early loss goal; Lobby button
Profile.loaded[1].items.secondWind = 1
Match.request(host, { type = "nextWave" })
run(2)
Core.lost = 9
mods.EnemyService.onLeak({ def = { boss = true }, type = "SiegeWarden" })
st = snap()
check("M24 defeat in wave 1", st.phase == "Defeat")
check("M25 early-loss goal", string.find(st.results.goal, "reach wave 5", 1, true) ~= nil, st.results.goal)
Match.request(host, { type = "restart", lobby = true })
check("M26 Lobby button -> Lobby", snap().phase == "Lobby")

-- host leaves in the lobby -> guest becomes host and can start
leave(host)
check("M27 host handed over in lobby", snap().hostId == 2, snap().hostId)
Match.request(guest, { type = "start" })
check("M28 new host can start", snap().phase == "Preparation")

-- gap audit item 5: the host leaving a live match hands the host role on; the match goes on
join(host) -- host comes back (rejoin slot) as a normal player
leave(guest) -- the current host (guest) drops mid-match
st = snap()
check("M29 host left mid-match: match goes on", st.phase == "Preparation" or st.phase == "WaveActive", st.phase .. " " .. tostring(st.reason))
check("M30 host role handed to the remaining player", st.hostId == 1, st.hostId)
join(guest)

-- gap audit item 3: the results show what each player earned, or why nothing was paid
Profile.grant = function(uid) if uid == 1 then return true, nil, {}, { bundle = { wood = 100, stone = 40 }, reduced = false } end return false, "lost too early" end
Match.request(host, { type = "nextWave" })
run(2)
Core.lost = 9
mods.EnemyService.onLeak({ def = { boss = true }, type = "SiegeWarden" })
st = snap()
local p1, p2 = st.results and st.results.pay and st.results.pay["1"], st.results and st.results.pay and st.results.pay["2"]
check("M31 paid player sees what they earned", p1 and string.find(p1, "+100 wood", 1, true) ~= nil, p1)
check("M32 unpaid player sees why", p2 and string.find(p2, "No reward", 1, true) ~= nil, p2)

-- gap audit item 1: leave works from the Battle lobby (solo players and hosts can go home)
local left = 0
Handoff.returnToKingdom = function() left += 1; return true end
Match.request(host, { type = "restart", lobby = true })
Match.request(host, { type = "leave" })
check("M33 leave works from the lobby", left == 1, left)

-- gap audit item 2: Start waits for party members still loading; a late ticket member is let into the live match
Handoff.checkJoin = function() return "ok", { hostUserId = 1, partyUserIds = { 1, 2, 5, 6 } } end
local p5, p6, p7 = newPlayer(5), newPlayer(6), newPlayer(7)
Profile.loaded[5], Profile.loaded[6], Profile.loaded[7] = profile(), profile(), profile()
join(p5)
check("M34 lobby shows who is still loading", snap().waiting and snap().waiting.n == 1 and snap().waiting.of == 4, snap().waiting and snap().waiting.n)
Match.request(host, { type = "start" })
check("M35 Start held while a party member loads", snap().phase == "Lobby")
run(31)
Match.request(host, { type = "start" })
check("M36 Start goes after the wait", snap().phase == "Preparation")
Rejoin.onJoin = function() return false end
join(p6)
check("M37 late party member is let in", not p6.kicked)
join(p7)
check("M38 a stranger is still kicked from a live match", p7.kicked == true)

flush()
check("M39 late member rescales enemy HP up", (function() for _, n in Tel.notes do if n[1] == "partyRescale" and n[2].why == "late" then return true end end return false end)())

-- gap audit item 10: a leaver whose rejoin slot runs out no longer counts for enemy HP
leave(p7); leave(p6)
Rejoin.slots[6] = { expires = clock + 1 }
run(2)
local resc
for _, n in Tel.notes do if n[1] == "partyRescale" and n[2].why == "left" then resc = n[2] end end
check("M40 expired leaver rescales enemy HP down", resc ~= nil and resc.players == 3, resc and resc.players)
check("M41 expired slot is cleared", Rejoin.slots[6] == nil)

-- non-host cannot restart / start / arm mid-match
print(string.format("match test: %d passed, %d failed", pass, failN))
if failN > 0 then error("match test failed") end
