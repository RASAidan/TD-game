--!nonstrict
-- ALL tuning lives here (server-side authority; clients read for presentation only).
-- Every number is class 3 "provisional prototype tuning" unless noted. Core count 10 is OWNER-SET (provisional).
local V = Vector3.new
local C = {}

C.CAMERA = {
	thirdMinZoom = 8, thirdMaxZoom = 40,
	tacticalOffset = V(0, 70, 34), tacticalFov = 60, thirdFov = 70,
	blendSeconds = 0.4, followSharpness = 8, tapMaxMovePx = 10,
}

-- Roblox needs uploaded asset ids (rbxassetid://...). Paste them in AssetIds.luau (steps: v1/assets/UPLOAD.md).
-- pcall: the headless tools (tools/run_*.py) load Config.luau on its own, without Roblox's `script`.
local okIds, AssetIds = pcall(function() return require(script.Parent:WaitForChild("AssetIds")) end)
if not okIds then AssetIds = { SFX = {}, MUSIC = {}, IMAGES = { logo = "" } } end
C.ASSETS = { logo = AssetIds.IMAGES.logo, images = AssetIds.IMAGES }

C.SCHED = { enemyHz = 20, towerHz = 8, hudHz = 5, maxCatchup = 3 }

C.MATCH = {
	cores = 10, prepSeconds = 18, waves = 10, simWaves = 10, -- default = Normal (launch mode, owner 2026-12-15). Per-mode wave count and drafts live in C.MODES
	draftWaves = { [3] = true, [6] = true, [9] = true }, -- Normal drafts; Endless uses C.MODES.Endless.draftWaves
	waitForPartySeconds = 30, -- Start waits up to this long for party members on the Kingdom ticket who are still loading
	maxTowers = 20, -- owner playtest 2026-12-15: 16 too strict. Base for a solo player; the team limit grows with party size and wave, see C.towerLimit
	towersPerExtraPlayer = 2, towersPer10Waves = 2, towerCap = 40, speeds = { 1, 1.5, 2 }, sellRefund = 0.7,
	startCash = 500, waveClearBase = 60, waveClearPerWave = 10,
	partyHpMult = { 1.3, 2.0, 2.7, 3.4 }, -- owner playtest: solo was "kinda easy" (10/10 cores, 747 unspent), +30%. solo..4 players, not linear (§9.6), untested
	partyIncomeMult = { 1, 1.6, 2.2, 2.8 }, -- start cash, kill bounty and wave-clear pay scale with party size; sim showed HP scaling alone made 2-4p unwinnable (tools/sim.luau)
	requestMinInterval = 0.08, -- per-player remote rate limit (seconds)
}

C.ARENA = { half = 80 }
C.GATE = V(60, 0, 68)
C.SPAWN_POINT = V(-60, 0.5, 60)
-- Fixed waypoints (no PathfindingService). Last point = base gate.
C.ROUTE = { V(-70, 0, -60), V(40, 0, -60), V(40, 0, -10), V(-40, 0, -10), V(-40, 0, 40), V(60, 0, 40), V(60, 0, 68) }
C.ROUTE_CLEARANCE = 8 -- min tower distance from route
C.GRID = 4
C.LOS = { enabled = true } -- towers cannot shoot through obstacles (arena walls)
C.TOWER_SPACING = 7
C.OBSTACLES = { { center = V(0, 5, -35), size = V(4, 10, 20) }, { center = V(0, 5, 15), size = V(20, 10, 4) } }

-- ids stay Grunt/Runner/Brute/SiegeWarden (code, sim, saves). `lore` = in-world name (world-and-story.md section 9): Mistling, Skitter, Shellback; the boss is the Hollowbeast Old Cragmaw (Siege Warden is its mechanics name).
C.ENEMIES = {
	Grunt  = { lore = "Mistling", hp = 100,  speed = 10, armour = 0, bounty = 8, dps = 10,   size = V(3, 4, 3),   color = Color3.fromRGB(190, 80, 70) },
	Runner = { lore = "Skitter", hp = 55,   speed = 17, armour = 0, bounty = 6, dps = 6,   size = V(2, 4, 2),   color = Color3.fromRGB(230, 170, 60) },
	Brute  = { lore = "Shellback", hp = 420,  speed = 7,  armour = 4, bounty = 30, dps = 30,  size = V(5, 6, 5),   color = Color3.fromRGB(110, 60, 120),
		crack = { atHp = 0.5, armour = 2 } }, -- DECIDED (owner 2026-12-15, ART-61): plates crack at 50% HP, armour 4 -> 2 (server decides)
	SiegeWarden = { lore = "Old Cragmaw", hp = 4000, speed = 6, armour = 6, bounty = 250, dps = 60, size = V(8, 10, 8), color = Color3.fromRGB(40, 40, 50), boss = true },
}

--- Current base armour of an enemy (before Wave Dare armour). Plate crack (ART-61): once HP first drops to atHp of max, armour
--- drops for good. `cracked` is the enemy's own flag (set by the server the moment it happens), so a heal could never re-armour it.
function C.armourOf(def, cracked: boolean?): number
	if cracked and def.crack then return def.crack.armour end
	return def.armour
end
function C.shouldCrack(def, hp: number, maxHp: number): boolean
	return def.crack ~= nil and maxHp > 0 and hp > 0 and hp / maxHp <= def.crack.atHp
end

-- {enemy, count, gapSeconds} groups run in sequence. Fixed templates = Wave Director fallback.
C.WAVES = {
	{ { "Grunt", 6, 1.5 } },
	{ { "Grunt", 8, 1.3 } },
	{ { "Grunt", 8, 1.2 }, { "Runner", 4, 1.0 } },
	{ { "Grunt", 10, 1.0 }, { "Runner", 6, 0.9 } },
	{ { "Brute", 2, 3.0 }, { "Grunt", 10, 1.0 } },
	{ { "Runner", 10, 0.7 }, { "Grunt", 10, 1.0 } },
	{ { "Brute", 4, 2.5 }, { "Grunt", 12, 0.9 } },
	{ { "Runner", 12, 0.6 }, { "Brute", 4, 2.5 }, { "Grunt", 10, 0.9 } },
	{ { "Brute", 6, 2.2 }, { "Runner", 12, 0.6 }, { "Grunt", 14, 0.8 } },
	{ { "SiegeWarden", 1, 2.0 }, { "Brute", 4, 2.5 }, { "Grunt", 16, 0.8 } },
}

-- Authored wave sheet for waves 1-5 (plan/DES-20-WAVES-1-5.md, waves-1-5.json): exact spawn times, a live-enemy cap, authored bursts,
-- own prep times. The Director never touches these waves. ON (design decision 2026-12-15, V1-DESIGN-DECISIONS.md D1): the sheet was
-- written against master HP 60/40/200; we keep Config HP (owner found Normal easy). Waves 6+ use C.WAVES. enabled=false = old waves 1-5.
C.WAVE_SHEET = { enabled = true, firstPrepSeconds = 30, prepSeconds = { [2] = 20, [3] = 20, [4] = 20, [5] = 35 }, waves = {
	[1] = { cap = 4, burstAt = nil, spawns = { { 0, "Grunt" }, { 2.0, "Grunt" }, { 4.0, "Grunt" }, { 6.0, "Grunt" }, { 11.0, "Grunt" }, { 13.0, "Grunt" }, { 15.0, "Grunt" }, { 20.0, "Grunt" }, { 22.0, "Grunt" }, { 24.0, "Grunt" } } },
	[2] = { cap = 6, burstAt = 27.6, spawns = { { 0, "Grunt" }, { 1.8, "Grunt" }, { 3.6, "Grunt" }, { 5.4, "Grunt" }, { 10.4, "Grunt" }, { 12.2, "Grunt" }, { 14.0, "Grunt" }, { 19.0, "Grunt" }, { 20.8, "Grunt" }, { 22.6, "Grunt" }, { 27.6, "Grunt" }, { 28.1, "Grunt" }, { 28.6, "Grunt" } } },
	[3] = { cap = 8, burstAt = 30.8, spawns = { { 0, "Grunt" }, { 1.6, "Grunt" }, { 3.2, "Grunt" }, { 4.8, "Grunt" }, { 8.8, "Runner" }, { 12.8, "Grunt" }, { 14.3, "Grunt" }, { 15.8, "Grunt" }, { 17.3, "Grunt" }, { 22.3, "Grunt" }, { 23.8, "Grunt" }, { 25.3, "Grunt" }, { 26.8, "Grunt" }, { 30.8, "Runner" }, { 31.1, "Runner" }, { 31.4, "Runner" }, { 31.7, "Runner" }, { 32.0, "Runner" } } },
	[4] = { cap = 10, burstAt = nil, spawns = { { 0, "Brute" }, { 5.0, "Brute" }, { 13.0, "Brute" }, { 18.0, "Brute" } } },
	[5] = { cap = 12, burstAt = 28.4, spawns = { { 0, "Brute" }, { 5, "Grunt" }, { 6.4, "Grunt" }, { 7.8, "Grunt" }, { 9.2, "Grunt" }, { 14.2, "Brute" }, { 19.2, "Grunt" }, { 20.6, "Grunt" }, { 22.0, "Grunt" }, { 23.4, "Grunt" }, { 28.4, "Runner" }, { 28.7, "Runner" }, { 29.0, "Runner" }, { 29.3, "Runner" }, { 29.6, "Runner" }, { 29.9, "Runner" }, { 30.2, "Runner" } } },
} }

--- The authored sheet entry for a wave, or nil (sheet off, or a wave it does not cover).
function C.sheetWave(n: number)
	return if C.WAVE_SHEET.enabled then C.WAVE_SHEET.waves[n] else nil
end
--- Preparation seconds before wave n (sheet times when the sheet is on).
function C.prepSeconds(n: number): number
	local SH = C.WAVE_SHEET
	if SH.enabled then
		if n == 1 then return SH.firstPrepSeconds end
		if SH.prepSeconds[n] then return SH.prepSeconds[n] end
	end
	return C.MATCH.prepSeconds
end

-- Endless extension (waves 11-100): counts grow 3.5%/wave, gaps tighten, enemy HP x1.09 per wave (compounding), a Siege Warden every 10th wave
-- (a second one from wave 40, a third from 70). Provisional "as hard as it goes" design; nothing here is balanced.
function C.waveGroups(n)
	if C.WAVES[n] then return C.WAVES[n] end
	local k = n - 10
	local grow = 1 + 0.035 * k
	local gap = math.max(0.25, 0.8 - 0.005 * k)
	local function cnt(base) return math.min(60, math.floor(base * grow + 0.5)) end
	local g = {}
	if n % 10 == 0 then table.insert(g, { "SiegeWarden", 1 + (if n >= 40 then 1 else 0) + (if n >= 70 then 1 else 0), 3.0 }) end
	table.insert(g, { "Brute", cnt(5), math.max(0.8, 2.2 - 0.02 * k) })
	table.insert(g, { "Runner", cnt(12), gap * 0.75 })
	table.insert(g, { "Grunt", cnt(16), gap })
	return g
end
-- Match modes (owner 2026-12-15: launch with 10-wave Normal, Endless kept as a separate mode). The host picks in the lobby.
-- Waves 1-10 are identical in both modes. Endless reward (PROVISIONAL): clearing 10+ waves pays like a Normal win, +0.1 per further 10 waves, max x1.5;
-- fewer than 10 pays like a Normal loss. So Endless is never a better farm than Normal per minute.
C.MODES = {
	Normal = { waves = 10, draftWaves = { [3] = true, [6] = true, [9] = true }, label = "Normal: 10 waves" },
	Endless = { waves = 100, draftWaves = { [3] = true, [6] = true, [9] = true, [15] = true, [20] = true, [30] = true, [40] = true, [50] = true, [60] = true, [70] = true, [80] = true, [90] = true }, -- 12 drafts = the 12-option pool
		label = "Endless: up to 100 waves", winAtWave = 10, bonusPer10 = 0.1, maxScale = 1.5 },
}
C.MODE_ORDER = { "Normal", "Endless" }
C.DEFAULT_MODE = "Normal"
-- Team tower limit (shared by the whole party). Solo waves 1-10 = maxTowers, so the 10-wave sim is unchanged by the scaling terms.
function C.towerLimit(wave: number, party: number): number
	local M = C.MATCH
	local n = M.maxTowers + M.towersPerExtraPlayer * (math.clamp(party or 1, 1, 4) - 1) + M.towersPer10Waves * math.floor(math.max((wave or 1) - 1, 0) / 10)
	return math.min(n, M.towerCap)
end
function C.waveHp(n) return if n <= 10 then 1 else 1.09 ^ (n - 10) end

C.TARGETING = { "First", "Last", "Strongest", "Weakest", "Closest" }

-- First design pass (ART-60..64, plan/ART-60-FIRST-PASS-SPECS.md). PROVISIONAL presentation rules; gameplay is unchanged except the
-- 3 s burst pause below.
-- Burst warning (ART-60): a group whose spawn gap is <= maxGap and count >= minCount is a "burst". The server warns warnSeconds before
-- its first spawn and holds that spawn until the warning has run its full time (DES-21: L = 3 s). Timing is server time only.
C.BURST = { enabled = true, warnSeconds = 3, maxGap = 0.75, minCount = 5, sheetWindow = 3.5 } -- sheetWindow: authored burst = spawns within 3.5 s of burstAt
-- Shellback intro (ART-61): name card shown in a player's first `cards` matches that contain a Shellback (profile counter), then audio only.
C.INTRO = { enabled = true, enemy = "Brute", cards = 3, text = "SHELLBACK: armoured. Heavy hits crack it." }
-- Armoured hit numbers (ART-61): grey when armour cut the hit, white when the hit did > 2x what armour removed. One number per enemy per minGap.
C.HITNUM = { enabled = true, minGap = 0.25 }
-- Last stand (ART-64): client-only glow when cores <= this during a wave. Art only, no stat.
C.LAST_STAND = { enabled = true, cores = 2 }
-- Rematch (ART-63): non-hosts can mark ready; the match restarts when the host taps Play again or everyone is ready.
C.REMATCH = { allReady = true }

-- 3 families x 2 specialisations. Chosen at build time (assumption: spec does not define the unlock point).
C.TOWERS = {
	archer_marksman = { role = "Big hits, beats armour", family = "Archer", name = "Marksman", behaviour = "SingleTarget", cost = 150, upgradeCost = { 80, 120 },
		range = 36, damage = 30, cooldown = 1.4, highHpBonus = 1.6, highHpThreshold = 300, targeting = "Strongest",
		visual = { size = V(4, 10, 4), color = Color3.fromRGB(139, 95, 60) }, beam = Color3.fromRGB(255, 230, 150) },
	archer_rapid = { role = "Fast, weak vs armour", family = "Archer", name = "Rapid Volley", behaviour = "SingleTarget", cost = 150, upgradeCost = { 80, 120 },
		range = 30, damage = 9, cooldown = 0.35, targeting = "First",
		visual = { size = V(4, 8, 4), color = Color3.fromRGB(170, 120, 70) }, beam = Color3.fromRGB(255, 200, 90) },
	siege_demolisher = { role = "Heavy splash", family = "Siege", name = "Demolisher", behaviour = "Splash", cost = 200, upgradeCost = { 110, 160 },
		range = 34, damage = 60, cooldown = 2.4, splashRadius = 6, targeting = "First",
		visual = { size = V(8, 5, 8), color = Color3.fromRGB(95, 95, 105) }, beam = Color3.fromRGB(255, 120, 60) },
	siege_cluster = { role = "Wide splash, packs", family = "Siege", name = "Cluster Shot", behaviour = "Splash", cost = 200, upgradeCost = { 110, 160 },
		range = 32, damage = 28, cooldown = 2.0, splashRadius = 11, targeting = "First",
		visual = { size = V(8, 4, 8), color = Color3.fromRGB(120, 110, 95) }, beam = Color3.fromRGB(255, 160, 90) },
	frost_deep = { role = "Strong slow", family = "Frost", name = "Deep Freeze", behaviour = "Control", cost = 175, upgradeCost = { 90, 130 },
		range = 28, damage = 6, cooldown = 1.0, slowPct = 0.45, slowSeconds = 2.5, bossSlowMult = 0.3, targeting = "First",
		visual = { size = V(5, 9, 5), color = Color3.fromRGB(120, 200, 235) }, beam = Color3.fromRGB(150, 230, 255) },
	frost_mark = { role = "Slow + damage mark", family = "Frost", name = "Frost Mark", behaviour = "Control", cost = 175, upgradeCost = { 90, 130 },
		range = 30, damage = 4, cooldown = 1.0, slowPct = 0.2, slowSeconds = 2.0, bossSlowMult = 0.3,
		markBonus = 0.2, markSeconds = 4, targeting = "First",
		visual = { size = V(4, 7, 4), color = Color3.fromRGB(170, 190, 255) }, beam = Color3.fromRGB(190, 200, 255) },
}
C.BUFF_CAP = 1.25 -- max combined attack-speed multiplier on one tower

-- Hero / mount / NPC (provisional; owner has not specified values, §6.7 says tune in implementation)
C.HERO = {
	maxHpMobile = 300, maxHpWall = 600, respawnSeconds = 12, contactRange = 4.5,
	attack = { cd = 0.7, damage = 14, range = 9, cone = 0.2 },
	bash = { cd = 8, damage = 10, range = 8, stun = 0.8, stunImmune = 2 },
	cry = { cd = 20, radius = 25, seconds = 6, attackSpeed = 0.10 },
	mode = { cd = 2, windup = 0.8, wallTeamCd = 30, maxWalls = 2, endClearance = 12 },
	mobileBlockSeconds = 1.5, mobileBlockCd = 4,
	autoAttack = true, -- hero attacks the nearest enemy in range by itself (tuning of the skill set comes later)
	disabled = { attack = true, cry = true, charge = true }, -- skills hidden from UI and refused by the server for now (code kept)
	maxSpeed = 70, -- studs/s; faster => flagged as suspect and actions refused 2s
}
-- Kingdom gear (Blacksmith / Stable sinks). SIDEGRADES, not power: each option trades one strength for another so a
-- built-up kingdom never out-stats a fresh player (plan 18: no random rolls, no paid gear, parity band). `need` = building level.
-- Picked in the Kingdom (free swap any time), re-validated by the Battle server against building levels. Numbers PROVISIONAL.
C.GEAR = {
	weapon = { building = "Blacksmith", default = "longsword", order = { "longsword", "hammer", "spear" },
		longsword = { name = "Longsword", desc = "Balanced (starter)", need = 0, dmg = 1, cd = 1, range = 1, bashStun = 1, bashCd = 1 },
		hammer = { name = "War Hammer", desc = "x1.5 hit, slower swings, Bash stuns 50% longer", need = 1, dmg = 1.5, cd = 1.45, range = 1, bashStun = 1.5, bashCd = 1.25 },
		spear = { name = "Spear", desc = "x1.4 reach, lighter hits", need = 2, dmg = 0.85, cd = 1, range = 1.4, bashStun = 1, bashCd = 1 },
	},
	tack = { building = "Stable", default = "saddle", order = { "saddle", "barding", "courser" },
		saddle = { name = "Riding Saddle", desc = "Balanced (starter)", need = 0, hp = 1, speed = 1 },
		barding = { name = "Barding", desc = "+40% horse HP, 10% slower", need = 1, hp = 1.4, speed = 0.9 },
		courser = { name = "Courser Tack", desc = "15% faster, -30% horse HP", need = 2, hp = 0.7, speed = 1.15 },
	},
}
--- Validated gear for a profile: falls back to the default if the id is unknown or the building level is too low.
function C.gearFor(profile, slot: string)
	local S = C.GEAR[slot]
	local id = profile and profile.gear and profile.gear[slot]
	local def = type(id) == "string" and id ~= "order" and id ~= "building" and id ~= "default" and S[id] or nil
	local lvl = profile and profile.kingdom and profile.kingdom.buildings[S.building] or 0
	if type(def) == "table" and lvl >= def.need then return def, id end
	return S[S.default], S.default
end
C.MOUNT = {
	horse = { name = "War Horse", hp = 300, speedMult = 1.35, recoverSeconds = 25,
		charge = { cd = 10, damage = 40, length = 16, halfWidth = 4, slowPct = 0.5, slowSeconds = 1.5, dash = 70 } },
}
C.NPC = { rally = { interval = 18, seconds = 5, attackSpeed = 0.08, radius = 24 } }

-- Core Recovery (§11). Locked: 2 carriers, 45 s. Provisional: immunity, cash, boss leak cost.
C.CORE = { maxCarriers = 2, carrierSeconds = 45, stealImmuneSeconds = 10, recoverCash = 40, bossLeakCores = 3,
	overflowLeakCores = 1 } -- 2026-12-15 fix: a leaker that cannot steal (2 carriers out / nothing stealable) used to vanish for free; now costs this many cores (0 = old rule)

-- Wave Director (§9.5): bounded +/-5%, evaluated between waves, never reads spending. enabled=false => fixed templates.
C.DIRECTOR = { enabled = true, maxAdj = 0.05, slowClearSeconds = 110, fastClearSeconds = 70 }

-- Draft (§10): 12-option pool. Modifier keys are consumed by Modifiers.luau users.
C.DRAFT = {
	seconds = 15, choices = 3,
	pool = {
		{ id = "archer_focus", cat = "Offence", name = "Marksman's Oath", text = "Archers deal +25% to high-HP targets but fire 15% slower.", mods = { priority = 1.25, cd = { Archer = 1.15 } } },
		{ id = "siege_breaker", cat = "Offence", name = "Wall Breakers", text = "Siege deals +40% to bosses but blast radius -15%.", mods = { bossSiege = 1.4, splash = 0.85 } },
		{ id = "frost_vuln", cat = "Offence", name = "Brittle Cold", text = "Frost towers also mark enemies: +10% damage taken for 3s.", mods = { frostMark = 0.10 } },
		{ id = "long_sight", cat = "Offence", name = "Long Sight", text = "All towers +8% range.", mods = { range = { All = 1.08 } } },
		{ id = "iron_will", cat = "Defence", name = "Iron Will", text = "Hero max health +30%.", mods = { heroHp = 1.30 } },
		{ id = "swift_wardens", cat = "Defence", name = "Warded Vault", text = "Carriers need +10s longer to escape.", mods = { carrierSeconds = 10 } },
		{ id = "quick_hands", cat = "Hero and Mount", name = "Quick Hands", text = "Hero abilities recharge 20% faster, max health -15%.", mods = { heroCd = 0.8, heroHp = 0.85 } },
		{ id = "heavy_charge", cat = "Hero and Mount", name = "Heavy Charge", text = "Horse charge +50% damage, 30% longer recovery.", mods = { chargeDmg = 1.5, chargeCd = 1.3 }, needs = "charge" }, -- left out while Charge is off
		{ id = "banner_drill", cat = "NPC Support", name = "Banner Drill", text = "Rally Standard activates 20% more often.", mods = { rallyInterval = 0.8 } },
		{ id = "bounty_hunt", cat = "Economy", name = "Bounty Hunt", text = "Kill rewards +15%, wave clear bonus -10%.", mods = { bounty = 1.15, clearBonus = 0.9 } },
		{ id = "salvage", cat = "Economy", name = "Salvage", text = "Selling towers refunds +15% more.", mods = { sell = 0.15 } },
		{ id = "steady_vault", cat = "Special", name = "Steady Vault", text = "Recovered cores are safe for +10s and recovery pays +25.", mods = { coreImmune = 10, recoverCash = 25 } },
	},
}

-- Siege Warden (§8.4). Runs at normal sim speed always. Provisional values.
C.BOSS = {
	phase2 = 0.66, phase3 = 0.33,
	shield = { reduction = 0.6, arcDot = 0.3, up = 8, down = 4, speedMult = 0.6, color = Color3.fromRGB(70, 120, 220) },
	advance = { interval = 14, seconds = 4, speedMult = 1.25, radius = 30, -- P1: war drums push nearby escorts forward
		windup = 2, silenceable = true }, -- 2 s telegraphed windup; a hero Bash on the boss during it silences the drums (counterplay)
	stuck = { seconds = 5, push = 5 }, -- spec SRV-51: held by hero contact (wall) 5 s -> boss shoulders 5 studs on. Its own windup holds never count
	breaker = { cd = 20, telegraph = 3, radius = 14, disrupt = 6 }, -- disrupts (never destroys) towers
}

-- Results screen contribution weights (damage-equivalent). Lets a builder and a brawler both read as contributing.
C.CONTRIB = { rallyBuff = 150, wallSecond = 10, coreRecovered = 250, stun = 20, warCryTower = 40, chargeHit = 30 }
-- Rewards are server-granted after a valid result only; never sold, never Robux-linked.
-- Kingdom resources (handout §2-3). One Battle Reward Unit (BRU) = one completed Normal battle. Provisional, configurable.
C.RESOURCES = { "wood", "stone", "iron", "gold", "food" }
C.BRU = { wood = 100, stone = 50, iron = 15, gold = 75, food = 20 }
-- reward = BRU multiplier. hp / startCash = enemy HP and opening cash multipliers. Hard/Nightmare stat values are an UNTESTED first candidate
-- from V1-DIFFICULTY-TEST-PLAN.md (family: HP x1.3/1.65); they are not offered to players until Track A/B confirm Normal.
C.DIFFICULTY = {
	Normal = { reward = 1.00, hp = 1.00, startCash = 1.00 },
	Hard = { reward = 1.30, hp = 1.30, startCash = 1.00 },
	Nightmare = { reward = 1.65, hp = 1.65, startCash = 0.80 },
}
C.MATCH_DIFFICULTY = "Normal"
C.PARTIAL_REWARD = 0.25 -- fraction of a BRU for a valid lost match (provisional; abandoned = 0)
-- Two-place flow (skeleton). Place ids are 0 until the owner publishes the places; handoff stays disabled while 0.
C.PLACES = { kingdom = 0, battle = 0, enabled = false }
C.MATCH_MAX_PLAYERS = 4 -- locked V1: max 4 per match (Kingdom party cap; partyHpMult has 4 entries)
C.REJOIN = { seconds = 90, hostRejoinsAsHost = false } -- non-host only; host leaving ends the match (provisional)
-- Royal Treasury (handout §4): 7 fixed claims, one per UTC day, missed days never reset the cycle. Provisional values from the handout.
C.TREASURY = {
	{ wood = 5, stone = 2, iron = 1, gold = 5, food = 1 },
	{ wood = 5, stone = 2, iron = 1, gold = 5, food = 1 },
	{ wood = 5, stone = 3, iron = 1, gold = 5, food = 1 },
	{ wood = 5, stone = 3, iron = 1, gold = 5, food = 1 },
	{ wood = 5, stone = 3, iron = 1, gold = 5, food = 1 },
	{ wood = 10, stone = 5, iron = 1, gold = 7, food = 2 },
	{ wood = 15, stone = 7, iron = 2, gold = 6, food = 3 }, -- day 7: Royal Supply Chest (fixed bundle)
}
-- Daily spin wheel (replaces the 7-day login chest). One spin per UTC day, server picks by weight (never the client), never sold.
-- Provisional: expected value is set near the old 7-day average (wood ~8.6, stone ~3.6, iron ~1.1, gold ~5.6, food ~1.6) so the economy sim is unchanged.
C.WHEEL = {
	{ name = "Timber", w = 22, give = { wood = 12 } },
	{ name = "Quarry", w = 18, give = { stone = 8 } },
	{ name = "Gold purse", w = 18, give = { gold = 10 } },
	{ name = "Harvest", w = 14, give = { wood = 4, food = 4 } },
	{ name = "Supplies", w = 16, give = { wood = 6, stone = 3, iron = 1, gold = 5, food = 1 } },
	{ name = "Iron ore", w = 6, give = { iron = 3 } },
	{ name = "Big haul", w = 5, give = { wood = 15, stone = 7, iron = 2, gold = 8, food = 3 } },
	{ name = "Royal chest", w = 1, give = { wood = 20, stone = 10, iron = 4, gold = 12, food = 5 } },
}
-- Kingdom economy (handout §5-6). ALL PROVISIONAL and configurable; to be simulated before any lock.
C.PRODUCTION = {
	offlineCapHours = 8,
	-- Output over a FULL 8 h at the developed level, per building (sums match the handout benchmark: wood 15, stone 8, iron 2, gold 11, food 3).
	levelFactor = { 0.5, 1.0 }, -- level 1 = fresh (50% of developed), level 2 = developed
}
C.STORAGE = { base = { wood = 400, stone = 300, iron = 100, gold = 400, food = 150 }, perHousingLevel = 0.5, perTownHallLevel = 0.25 } -- fraction of base added per Housing level
C.COST_GROWTH = 1.5 -- upgrade cost multiplier per level (provisional; avoid exponential inflation)
-- Town Hall tiers (plan 16: Town Hall/Housing T1, Farm/LumberMill/Quarry T2, Blacksmith/Stable T3). Every town starts with
-- a free Town Hall Lv TOWNHALL_START. Rule: a building's level n needs Town Hall >= n + (tier 3 ? 1 : 0). So all T1/T2
-- buildings are open from day 1, Lv2 upgrades and Blacksmith/Stable need Town Hall 2, Stable/Blacksmith Lv2 need Town Hall 3.
C.TOWNHALL_START = 1
function C.townHallNeed(id: string, level: number): number
	local def = C.BUILDINGS[id]
	if not def or id == "TownHall" then return 0 end
	return level + (if def.tier == 3 then 1 else 0)
end
C.BUILDINGS = {
	Housing     = { cost = { wood = 100, stone = 100, iron = 0,  gold = 75,  food = 30 }, maxLevel = 2, tier = 1 },
	Farm        = { cost = { wood = 100, stone = 40,  iron = 0,  gold = 50,  food = 30 }, maxLevel = 2, output8h = { food = 3 }, tier = 2 },
	LumberMill  = { cost = { wood = 120, stone = 60,  iron = 5,  gold = 75,  food = 10 }, maxLevel = 2, output8h = { wood = 15, gold = 4 }, tier = 2 },
	Quarry      = { cost = { wood = 80,  stone = 120, iron = 5,  gold = 75,  food = 10 }, maxLevel = 2, output8h = { stone = 8, gold = 4 }, tier = 2 },
	Blacksmith  = { cost = { wood = 100, stone = 100, iron = 25, gold = 150, food = 0  }, maxLevel = 2, output8h = { iron = 2, gold = 3 }, tier = 3 },
	Stable      = { cost = { wood = 150, stone = 100, iron = 20, gold = 150, food = 20 }, maxLevel = 2, tier = 3 },
	TownHall    = { cost = { wood = 400, stone = 250, iron = 75, gold = 400, food = 100 }, maxLevel = 3, tier = 1 }, -- starts at Lv TOWNHALL_START (free); each level unlocks the next building level, +storage
}
-- Closed alpha (provisional). allowUserIds empty = anyone who can open the private experience; add UserIds to restrict.
C.ALPHA = { enabled = true, build = "Lanternfall V1 closed alpha 0.9.5 onboarding roles invite rescale sounds-looks gapfix audit wavesheet1-5 secondwind fxbudget firstpass(burst,crack,preview,goal,laststand)+hardening handoff+party bossdrums gear hallTiers keys fun(valor,combo,shatter,gilded,earlycall,dare,overdrive,veteran,undo,sfx) perks towers20 (solo hp1.3)", allowUserIds = {}, feedbackMaxChars = 500, feedbackCooldown = 8, feedbackPerSession = 25 }
-- Anti-exploit economy rules (provisional). Rewards need a VALID match and real participation; everything else is capped.
C.ECON = {
	minWavesForLossPay = 3,   -- a lost match pays only if at least this many waves were cleared (stops lose-fast farming)
	minSecondsForPay = 90,    -- no payout for matches shorter than this (wins included)
	dailyFullMatches = 10,    -- per UTC day; further matches pay overCapScale of a normal reward
	overCapScale = 0.25,
	maxPaidPerHour = 12,      -- more than this in 60 min is refused and flagged
	hardCapMult = 4,          -- absolute ceiling per resource = STORAGE.base x this (battle rewards ignore storage caps, nothing ignores this)
	minContribution = 300,    -- damage-equivalent a player must contribute to be paid (one token tower then AFK is not enough)
	flagFreezeAt = 5,         -- this many flags freezes the account's rewards until the owner clears it
}
C.NEXT_GOAL = "Next goal: spend your rewards in the Kingdom, then try a new tower mix."

-- Fun mechanics pass (build 0.5.0, 2026-12-15). Each block has its own switch; enabled=false restores the old behaviour exactly.
-- ALL NUMBERS PROVISIONAL and untested in play; the sim models none of them (it stays a guide only).
C.FUN = {
	-- Host starts the wave early from Preparation: team gets cash for each unused prep second (x party income). Risk for reward.
	earlyCall = { enabled = true, perSecond = 2 },
	-- Hero Valor: every enemy that dies within `radius` of a standing hero gives 1 valor. Levels raise hero damage/HP and the
	-- Inspire aura: towers within `auraRadius` of the hero (on foot, not defeated) fire faster (shares Config.BUFF_CAP with Rally).
	valor = { enabled = true, radius = 22, levels = { 0, 10, 25, 45, 75 }, dmgPerLevel = 0.2, hpPerLevel = 0.1,
		auraRadius = 18, auraBase = 0.05, auraPerLevel = 0.03 },
	-- Team kill combo: kills less than `window` s apart chain. Every `step` kills pays step bonus x tier (x party income).
	combo = { enabled = true, window = 2.0, step = 10, cashPerTier = 12, maxTier = 5 },
	-- Shatter: Siege splash deals extra damage to enemies chilled by a FROST tower (other slows do not count). Rewards mixing families.
	shatter = { enabled = true, bonus = 0.25 },
	-- Gilded: from `fromWave`, a wave may turn one regular enemy gold: faster, tougher, pays bounty x `bountyMult`. Same 4 enemy types
	-- (a variant flag, not a new enemy); owner to confirm it fits the locked "exactly 4 enemies" rule, else set enabled=false.
	gilded = { enabled = true, fromWave = 2, chance = 0.4, hpMult = 1.6, speedMult = 1.3, bountyMult = 5, color = Color3.fromRGB(255, 200, 40) },
}
-- Build 0.6.0 additions (same rules: switch each off with enabled=false; provisional; not in the sim).
-- Wave Dare: each Preparation (not boss waves) the server rolls one dare (seeded). The host may accept it for the coming wave:
-- the wave gets harder, its clear pay is x payMult, and x(1 + flawlessBonus) more if nothing leaks. A voluntary difficulty lever
-- for teams who find Normal easy; declining changes nothing.
C.FUN.dare = { enabled = true, fromWave = 2, payMult = 2.0, flawlessBonus = 0.5,
	list = {
		{ id = "swift", name = "Swift Foes", desc = "Enemies move 20% faster", speed = 1.2 },
		{ id = "thick", name = "Thick Hides", desc = "Enemies have 35% more health", hp = 1.35 },
		{ id = "fog", name = "Lantern Fog", desc = "Towers have 15% less range", range = 0.85 },
		{ id = "iron", name = "Iron Skins", desc = "Enemies get +3 armour", armour = 3 },
	} }
-- Overdrive: during a wave any player can tap a tower (panel button or Q) to make it fire `boost` x faster for `seconds`.
-- Each player has one charge with its own cooldown. Does not count against BUFF_CAP (it is the player's active choice).
C.FUN.overdrive = { enabled = true, seconds = 6, boost = 2.0, cooldown = 40 }
-- Veterancy: towers that score kills earn stars (shown on the tag), each star adds damage. Rewards keeping towers alive and placed well.
C.FUN.veteran = { enabled = true, kills = { 25, 75 }, dmg = { 0.10, 0.20 } }
-- Free undo: a tower bought (or upgraded) in the current Preparation sells back at 100% until the wave starts. QoL for misplacements.
C.FUN.freeUndo = { enabled = true }
-- Placeholder sounds: only files that ship with Roblox (content/sounds, checked on disk 2026-12-15). Replace with uploaded rbxassetid:// ids.
C.SFX = {
	enabled = true, volume = 0.5,
	blast = { id = "rbxasset://sounds/impact_explosion_03.mp3", vol = 0.25, pitch = 1.3, gap = 0.15 },
	frost = { id = "rbxasset://sounds/impact_water.mp3", vol = 0.2, pitch = 1.8, gap = 0.2 },
	kill = { id = "rbxasset://sounds/volume_slider.ogg", vol = 0.35, pitch = 1.4, gap = 0.06 },
	reward = { id = "rbxasset://sounds/volume_slider.ogg", vol = 0.8, pitch = 2.0, gap = 0.1 },
	alarm = { id = "rbxasset://sounds/action_jump_land.mp3", vol = 1.0, pitch = 0.5, gap = 0.5 },
	boom = { id = "rbxasset://sounds/impact_explosion_03.mp3", vol = 0.8, pitch = 0.7, gap = 0.3 },
	-- ART-60/61 placeholders (real horn / plate clangs need uploads): burst horn, Shellback cue (2 clangs), plate crack
	horn = { id = "rbxasset://sounds/action_get_up.mp3", vol = 1.0, pitch = 0.75, gap = 1.0 },
	clang = { id = "rbxasset://sounds/impact_explosion_03.mp3", vol = 0.5, pitch = 2.4, gap = 0.2 },
	clang2 = { id = "rbxasset://sounds/impact_explosion_03.mp3", vol = 0.8, pitch = 2.0, gap = 0.2 },
	crack = { id = "rbxasset://sounds/impact_explosion_03.mp3", vol = 0.6, pitch = 2.8, gap = 0.15 },
}
-- Lanternfall's own sounds (v1/assets/audio, made for this game). Each one replaces the placeholder above as soon as its id is
-- filled in AssetIds.luau; new cues (place, upgrade, sell, ui_click, wave_start, victory, defeat) stay silent until uploaded.
-- vol = level relative to SFX.volume; the files are mixed at their final pitch, so pitch is 1.
C.SFX_OWN = {
	blast = { vol = 0.45, gap = 0.15 }, frost = { vol = 0.35, gap = 0.2 }, kill = { vol = 0.4, gap = 0.06 }, reward = { vol = 0.7, gap = 0.1 },
	alarm = { vol = 0.9, gap = 0.5 }, boom = { vol = 0.8, gap = 0.3 }, horn = { vol = 1.0, gap = 1.0 }, clang = { vol = 0.7, gap = 0.2 },
	clang2 = { vol = 0.9, gap = 0.2 }, crack = { vol = 0.9, gap = 0.15 }, place = { vol = 0.7, gap = 0.12 }, upgrade = { vol = 0.8, gap = 0.12 },
	sell = { vol = 0.7, gap = 0.12 }, ui_click = { vol = 0.45, gap = 0.05 }, wave_start = { vol = 0.9, gap = 1.0 },
	victory = { vol = 1.0, gap = 2.0 }, defeat = { vol = 1.0, gap = 2.0 },
}
for name, o in C.SFX_OWN do
	local id = AssetIds.SFX[name]
	if id and id ~= "" then C.SFX[name] = { id = id, vol = o.vol, pitch = 1, gap = o.gap } end
end
-- Music (Audio.luau): Kingdom theme; in Battle prep (Lobby/Preparation), battle (WaveActive), boss (boss on the field). Silent until uploaded.
-- A player can mute music with the "MusicOff" player attribute (no settings toggle yet).
C.MUSIC = { enabled = true, volume = 0.35, fade = 1.5, trackVol = { kingdom = 1, prep = 0.9, battle = 1, boss = 1.1 } }
-- Look.luau (client only): towers and enemies get shaped 3D bodies built from parts; the server's plain blocks stay for clicks and hit tests.
C.LOOK = { enabled = true, towerLights = true, enemyFaces = true }
-- Accessibility (ART-60 section 0): Reduce Effects keeps all information and drops pulses, shake, particles and flashes.
-- Per player it is the "ReduceEffects" attribute (set by the in-match Settings toggle); this is the default.
C.UI = { reduceEffects = false }
-- Onboarding (gap audit item 6): the wave 1 steps and one-time tips show only while a player has finished fewer matches than this.
C.TUTORIAL = { matches = 3 }
-- Client effect budget (handover rule: gameplay identical everywhere, only client cost drops). Per second, per client. Over budget,
-- cosmetic effects are skipped (beams, hit numbers, bursts); toasts, warnings and kill cash pops are never dropped.
C.FX_BUDGET = { beams = 40, hitNums = 12, bursts = 10 }
-- Second Wind (plan/15 section 7, owner idea, DECIDED to exist; numbers PROVISIONAL): an ultra-rare saved item. Armed in the LOBBY by a
-- holder (never offered after a defeat or mid-match); if the team runs out of cores on a BOSS wave, it is used once: the match goes on
-- with `restoreCores`. One per team per match. Earned only by milestones (no random drops, no timers); not for sale in V1.
-- Earn: first win at each difficulty, first flawless win (all cores), then every `everyWins` wins (~1 per 15-25 matches at 80% wins).
C.SECOND_WIND = { enabled = true, cap = 3, restoreCores = 3, everyWins = 20 }
function C.valorLevel(v: number): number
	local lv = 1
	for i, need in C.FUN.valor.levels do if v >= need then lv = i end end
	return lv
end

C.UPGRADE = { damageMult = 1.15, rangeMult = 1.05, maxLevel = 3 } -- per level. Was x1.3; perks now carry the rest of an upgrade's value (PROVISIONAL)

-- Tower perks (owner request 2026-12-15: upgrades must be real choices). Each upgrade (to Lv2, to Lv3) the owner of the tower picks ONE perk
-- of its spec that it does not have yet, so a max tower has 2 of 3. All numbers PROVISIONAL and untested; the sim does not model perks.
-- Fields: dmgMult/rangeMult/cdMult/radiusMult multiply; pierce = share of damage to the nearest other enemy within pierceRadius of the target;
-- execute = kill non-boss below this HP share; rampPer/rampMax = bonus per consecutive hit on one target; extraTargets/extraShare = more targets;
-- shred = splash marks targets (bonus, seconds); splashSlow = {pct, seconds}; stunEvery = every Nth shot stuns non-boss (stunSeconds);
-- aoe = control effects (slow/mark) also hit enemies within this radius of the target; slowAdd/markAdd/markSecAdd add to the spec values.
C.PERKS = {
	archer_marksman = {
		{ id = "pierce", name = "Piercing Bolt", desc = "Also hits the enemy behind for 60%", pierce = 0.6, pierceRadius = 8 },
		{ id = "execute", name = "Execute", desc = "Finishes non-boss enemies under 20% HP", execute = 0.2 },
		{ id = "longshot", name = "Long Shot", desc = "+25% range", rangeMult = 1.25 },
	},
	archer_rapid = {
		{ id = "ramp", name = "Ramping Fire", desc = "+8% damage per hit on the same enemy (max +60%)", rampPer = 0.08, rampMax = 0.6 },
		{ id = "split", name = "Split Volley", desc = "Also shoots a second enemy for 70%", extraTargets = 1, extraShare = 0.7 },
		{ id = "quick", name = "Quick Draw", desc = "Fires 20% faster", cdMult = 0.8 },
	},
	siege_demolisher = {
		{ id = "shred", name = "Armour Shred", desc = "Hit enemies take +15% damage for 3 s", shred = { 0.15, 3 } },
		{ id = "bigblast", name = "Big Blast", desc = "+50% blast radius", radiusMult = 1.5 },
		{ id = "heavy", name = "Heavy Shells", desc = "+35% damage, fires 15% slower", dmgMult = 1.35, cdMult = 1.15 },
	},
	siege_cluster = {
		{ id = "concuss", name = "Concussion", desc = "Blasts slow enemies 25% for 1.5 s", splashSlow = { 0.25, 1.5 } },
		{ id = "wide", name = "Wide Spread", desc = "+30% blast radius", radiusMult = 1.3 },
		{ id = "shrapnel", name = "Shrapnel", desc = "+25% damage", dmgMult = 1.25 },
	},
	frost_deep = {
		{ id = "freeze", name = "Flash Freeze", desc = "Every 4th shot freezes a non-boss enemy for 0.8 s", stunEvery = 4, stunSeconds = 0.8 },
		{ id = "chill", name = "Chill Wave", desc = "Slow also hits enemies near the target", aoe = 6 },
		{ id = "deepcold", name = "Deep Cold", desc = "Slow is 15 points stronger", slowAdd = 0.15 },
	},
	frost_mark = {
		{ id = "spread", name = "Spreading Mark", desc = "Mark also hits enemies near the target", aoe = 6 },
		{ id = "sharpen", name = "Sharpened Mark", desc = "Marked enemies take +10% more damage", markAdd = 0.1 },
		{ id = "linger", name = "Lingering Mark", desc = "Mark lasts 3 s longer", markSecAdd = 3 },
	},
}

return C
