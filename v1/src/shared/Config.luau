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

-- Roblox needs uploaded asset ids (rbxassetid://...). Upload v1/assets/logo.webp as a Decal/Image, paste id here.
C.ASSETS = { logo = "" }

C.SCHED = { enemyHz = 20, towerHz = 8, hudHz = 5, maxCatchup = 3 }

C.MATCH = {
	cores = 10, prepSeconds = 18, waves = 10, draftWaves = { [3] = true, [6] = true, [9] = true },
	maxTowers = 16, speeds = { 1, 1.5, 2 }, sellRefund = 0.7,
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
	Brute  = { lore = "Shellback", hp = 420,  speed = 7,  armour = 4, bounty = 30, dps = 30,  size = V(5, 6, 5),   color = Color3.fromRGB(110, 60, 120) },
	SiegeWarden = { lore = "Old Cragmaw", hp = 4000, speed = 6, armour = 6, bounty = 250, dps = 60, size = V(8, 10, 8), color = Color3.fromRGB(40, 40, 50), boss = true },
}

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

C.TARGETING = { "First", "Last", "Strongest", "Weakest", "Closest" }

-- 3 families x 2 specialisations. Chosen at build time (assumption: spec does not define the unlock point).
C.TOWERS = {
	archer_marksman = { family = "Archer", name = "Marksman", behaviour = "SingleTarget", cost = 150, upgradeCost = { 80, 120 },
		range = 36, damage = 30, cooldown = 1.4, highHpBonus = 1.6, highHpThreshold = 300, targeting = "Strongest",
		visual = { size = V(4, 10, 4), color = Color3.fromRGB(139, 95, 60) }, beam = Color3.fromRGB(255, 230, 150) },
	archer_rapid = { family = "Archer", name = "Rapid Volley", behaviour = "SingleTarget", cost = 150, upgradeCost = { 80, 120 },
		range = 30, damage = 9, cooldown = 0.35, targeting = "First",
		visual = { size = V(4, 8, 4), color = Color3.fromRGB(170, 120, 70) }, beam = Color3.fromRGB(255, 200, 90) },
	siege_demolisher = { family = "Siege", name = "Demolisher", behaviour = "Splash", cost = 200, upgradeCost = { 110, 160 },
		range = 34, damage = 60, cooldown = 2.4, splashRadius = 6, targeting = "First",
		visual = { size = V(8, 5, 8), color = Color3.fromRGB(95, 95, 105) }, beam = Color3.fromRGB(255, 120, 60) },
	siege_cluster = { family = "Siege", name = "Cluster Shot", behaviour = "Splash", cost = 200, upgradeCost = { 110, 160 },
		range = 32, damage = 28, cooldown = 2.0, splashRadius = 11, targeting = "First",
		visual = { size = V(8, 4, 8), color = Color3.fromRGB(120, 110, 95) }, beam = Color3.fromRGB(255, 160, 90) },
	frost_deep = { family = "Frost", name = "Deep Freeze", behaviour = "Control", cost = 175, upgradeCost = { 90, 130 },
		range = 28, damage = 6, cooldown = 1.0, slowPct = 0.45, slowSeconds = 2.5, bossSlowMult = 0.3, targeting = "First",
		visual = { size = V(5, 9, 5), color = Color3.fromRGB(120, 200, 235) }, beam = Color3.fromRGB(150, 230, 255) },
	frost_mark = { family = "Frost", name = "Frost Mark", behaviour = "Control", cost = 175, upgradeCost = { 90, 130 },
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
C.MOUNT = {
	horse = { name = "War Horse", hp = 300, speedMult = 1.35, recoverSeconds = 25,
		charge = { cd = 10, damage = 40, length = 16, halfWidth = 4, slowPct = 0.5, slowSeconds = 1.5, dash = 70 } },
}
C.NPC = { rally = { interval = 18, seconds = 5, attackSpeed = 0.08, radius = 24 } }

-- Core Recovery (§11). Locked: 2 carriers, 45 s. Provisional: immunity, cash, boss leak cost.
C.CORE = { maxCarriers = 2, carrierSeconds = 45, stealImmuneSeconds = 10, recoverCash = 40, bossLeakCores = 3 }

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
		{ id = "heavy_charge", cat = "Hero and Mount", name = "Heavy Charge", text = "Horse charge +50% damage, 30% longer recovery.", mods = { chargeDmg = 1.5, chargeCd = 1.3 } },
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
	advance = { interval = 14, seconds = 4, speedMult = 1.25, radius = 30 }, -- P1: war drums push nearby escorts forward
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
-- Kingdom economy (handout §5-6). ALL PROVISIONAL and configurable; to be simulated before any lock.
C.PRODUCTION = {
	offlineCapHours = 8,
	-- Output over a FULL 8 h at the developed level, per building (sums match the handout benchmark: wood 15, stone 8, iron 2, gold 11, food 3).
	levelFactor = { 0.5, 1.0 }, -- level 1 = fresh (50% of developed), level 2 = developed
}
C.STORAGE = { base = { wood = 400, stone = 300, iron = 100, gold = 400, food = 150 }, perHousingLevel = 0.5, perTownHallLevel = 0.25 } -- fraction of base added per Housing level
C.COST_GROWTH = 1.5 -- upgrade cost multiplier per level (provisional; avoid exponential inflation)
C.BUILDINGS = {
	Housing     = { cost = { wood = 100, stone = 100, iron = 0,  gold = 75,  food = 30 }, maxLevel = 2 },
	Farm        = { cost = { wood = 100, stone = 40,  iron = 0,  gold = 50,  food = 30 }, maxLevel = 2, output8h = { food = 3 } },
	LumberMill  = { cost = { wood = 120, stone = 60,  iron = 5,  gold = 75,  food = 10 }, maxLevel = 2, output8h = { wood = 15, gold = 4 } },
	Quarry      = { cost = { wood = 80,  stone = 120, iron = 5,  gold = 75,  food = 10 }, maxLevel = 2, output8h = { stone = 8, gold = 4 } },
	Blacksmith  = { cost = { wood = 100, stone = 100, iron = 25, gold = 150, food = 0  }, maxLevel = 2, output8h = { iron = 2, gold = 3 } },
	Stable      = { cost = { wood = 150, stone = 100, iron = 20, gold = 150, food = 20 }, maxLevel = 2 },
	TownHall    = { cost = { wood = 400, stone = 250, iron = 75, gold = 400, food = 100 }, maxLevel = 3 }, -- tier upgrades
}
-- Closed alpha (provisional). allowUserIds empty = anyone who can open the private experience; add UserIds to restrict.
C.ALPHA = { enabled = true, build = "Lanternfall V1 closed alpha 0.1.0", allowUserIds = {}, feedbackMaxChars = 500, feedbackCooldown = 8, feedbackPerSession = 25 }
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
C.NEXT_GOAL = "Next goal: Kingdom progression arrives in Phase 3. Try a harder composition next run."

C.UPGRADE = { damageMult = 1.3, rangeMult = 1.05, maxLevel = 3 } -- per level

return C
