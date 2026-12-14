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
	startCash = 400, waveClearBase = 60, waveClearPerWave = 10,
	partyHpMult = { 1, 1.6, 2.2, 2.8 }, -- solo..4 players, not linear (§9.6), untested
	requestMinInterval = 0.08, -- per-player remote rate limit (seconds)
}

C.ARENA = { half = 80 }
C.GATE = V(60, 0, 68)
C.SPAWN_POINT = V(-60, 0.5, 60)
-- Fixed waypoints (no PathfindingService). Last point = base gate.
C.ROUTE = { V(-70, 0, -60), V(40, 0, -60), V(40, 0, -10), V(-40, 0, -10), V(-40, 0, 40), V(60, 0, 40), V(60, 0, 68) }
C.ROUTE_CLEARANCE = 8 -- min tower distance from route
C.GRID = 4
C.TOWER_SPACING = 7
C.OBSTACLES = { { center = V(0, 5, -35), size = V(4, 10, 20) }, { center = V(0, 5, 15), size = V(20, 10, 4) } }

C.ENEMIES = {
	Grunt  = { hp = 100,  speed = 10, armour = 0, bounty = 8, dps = 10,   size = V(3, 4, 3),   color = Color3.fromRGB(190, 80, 70) },
	Runner = { hp = 55,   speed = 17, armour = 0, bounty = 6, dps = 6,   size = V(2, 4, 2),   color = Color3.fromRGB(230, 170, 60) },
	Brute  = { hp = 420,  speed = 7,  armour = 4, bounty = 30, dps = 30,  size = V(5, 6, 5),   color = Color3.fromRGB(110, 60, 120) },
	SiegeWarden = { hp = 4000, speed = 6, armour = 6, bounty = 250, dps = 60, size = V(8, 10, 8), color = Color3.fromRGB(40, 40, 50), boss = true },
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
	maxSpeed = 70, -- studs/s; faster => flagged as suspect and actions refused 2s
}
C.MOUNT = {
	horse = { name = "War Horse", hp = 300, speedMult = 1.35, recoverSeconds = 25,
		charge = { cd = 10, damage = 40, length = 16, halfWidth = 4, slowPct = 0.5, slowSeconds = 1.5, dash = 70 } },
}
C.NPC = { rally = { interval = 18, seconds = 5, attackSpeed = 0.08, radius = 24 } }

C.UPGRADE = { damageMult = 1.3, rangeMult = 1.05, maxLevel = 3 } -- per level

return C
