--!nonstrict
-- Boss Advance test: python v1/tools/run_boss.py. Real BossService + Config numbers, fake services.
local MOD = require("./_boss_mod")
local clock = 0
local pass, failN = 0, 0
local function check(n, c) if c then pass += 1 else failN += 1; print("FAIL " .. n) end end
local V3 = {}
V3.__index = V3
V3.__sub = function(a, b) return setmetatable({ X = a.X - b.X, Y = a.Y - b.Y, Z = a.Z - b.Z }, V3) end
V3.__add = function(a, b) return setmetatable({ X = a.X + b.X, Y = a.Y + b.Y, Z = a.Z + b.Z }, V3) end
V3.__index = function(v, k) if k == "Magnitude" then return math.sqrt(v.X ^ 2 + v.Y ^ 2 + v.Z ^ 2) end end
local Vector3 = { new = function(x, y, z) return setmetatable({ X = x, Y = y, Z = z }, V3) end }
local Color3 = { fromRGB = function() return {} end }
local B = { advance = { interval = 14, seconds = 4, speedMult = 1.25, radius = 30, windup = 2, silenceable = true },
	phase2 = 0.66, phase3 = 0.33, shield = { up = 8, down = 4, speedMult = 0.6 }, breaker = { cd = 20, telegraph = 3, radius = 14, disrupt = 6 } }
local Config = { BOSS = B, ENEMIES = { SiegeWarden = { lore = "Old Cragmaw" } } }
local counts, contrib, fx = {}, {}, {}
local Enemy = { active = {} }
local Tel = { event = function() end, count = function(k) counts[k] = (counts[k] or 0) + 1 end, contrib = function(u, k, n) contrib[u] = (contrib[u] or 0) + n end }
local part = { SetAttribute = function() end }
local function req(x) return x end
local script = { Parent = { EnemyService = Enemy, TowerService = { towers = {} }, Telemetry = Tel } }
local game = { GetService = function() return { V1 = { Config = Config } } end }
local Boss = MOD(game, script, req, { clock = function() return clock end }, Vector3, Color3)
Boss.init({ Fx = { FireAllClients = function(_, kind, a, b) table.insert(fx, { kind, a, b }) end } })
local boss = { def = { boss = true, color = {} }, hp = 900, maxHp = 1000, pos = Vector3.new(0, 0, 0), part = part }
local esc = { def = {}, pos = Vector3.new(10, 0, 0) }
local far = { def = {}, pos = Vector3.new(100, 0, 0) }
Enemy.active = { boss, esc, far }
local function run(sec) for _ = 1, sec * 8 do clock += 0.125; Boss.tick(0.125) end end
run(6.9)
check("1 no windup before interval/2", boss.drumWindupEnd == nil)
run(0.3)
check("2 windup raised at 7 s", boss.drumWindupEnd ~= nil and counts.drumRaised == 1)
boss.drumSilenced = 42 -- hero 42 bashes during windup
run(0.25)
check("3 silenced: no haste", esc.speedMult == nil and counts.drumSilenced == 1 and contrib[42] == 2)
run(14)
check("4 next windup after interval", counts.drumRaised == 2)
run(2.1)
check("5 unsilenced drums haste near escort", esc.speedMult == 1.25 and far.speedMult == nil)
run(4.1)
check("6 haste expires", esc.speedMult == nil)
boss.drumWindupEnd = clock + 1; boss.hp = 500
run(0.25)
check("7 phase 2 clears windup", boss.drumWindupEnd == nil and boss.phase == 2)
boss.shoved = true
run(0.25)
check("8 shove toast + count", counts.bossShove == 1 and boss.shoved == false)
print(string.format("boss test: %d passed, %d failed", pass, failN))
if failN > 0 then error("boss test failed") end
