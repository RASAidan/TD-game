--!nonstrict
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Config = require(RS.V1.Config)
local Net = require(RS.V1.Net)
local Arena = require(script.Parent.Arena)
local Scheduler = require(script.Parent.Scheduler)
local EnemyService = require(script.Parent.EnemyService)
local TowerService = require(script.Parent.TowerService)
local Hero = require(script.Parent.HeroService)
local NPC = require(script.Parent.NPCService)
local Boss = require(script.Parent.BossService)
local Match = require(script.Parent.MatchService)
require(script.Parent.ProfileService).init()

local remotes = Net.get()
local world = Arena.build()
EnemyService.init(world.Enemies)
TowerService.init(world.Towers, remotes.Fx)
Hero.init(remotes)
NPC.init(remotes)
Boss.init(remotes)
Match.init(remotes)

-- Per-player rate limit on every client request (§19: validate everything).
local last = {}
remotes.Request.OnServerEvent:Connect(function(player, payload)
	local now = os.clock()
	if now - (last[player] or 0) < Config.MATCH.requestMinInterval then return end
	last[player] = now
	Match.request(player, payload)
end)
Players.PlayerRemoving:Connect(function(p) last[p] = nil end)

Scheduler.add("enemies", Config.SCHED.enemyHz, EnemyService.tick)
Scheduler.add("match", Config.SCHED.enemyHz, Match.tick)
Scheduler.add("towers", Config.SCHED.towerHz, TowerService.tick)
Scheduler.add("hero", Config.SCHED.towerHz, Hero.tick)
Scheduler.add("boss", Config.SCHED.towerHz, Boss.tick)
Scheduler.add("npc", Config.SCHED.towerHz, NPC.tick)
Scheduler.add("hud", Config.SCHED.hudHz, Match.broadcast)
Scheduler.start()
