--!nonstrict
-- Core Recovery ledger (§11). One authoritative life model: cores not Lost = lives; defeat when all 10 are Lost.
-- States per core: Available -> Stolen/Carried -> Recovered (back to Available, brief immunity) | Lost.
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.V1.Config)
local EnemyService = require(script.Parent.EnemyService)
local Telemetry = require(script.Parent.Telemetry)
local Mods = require(script.Parent.Modifiers)

local K = Config.CORE
local Core = { lost = 0, carriers = {}, immune = {} }
local remotes

function Core.init(r) remotes = r end
function Core.reset() Core.lost, Core.carriers, Core.immune = 0, {}, {} end

local function alert(text) remotes.Fx:FireAllClients("toast", text) end

--- Cores that can still be stolen right now.
function Core.stealable(now: number): number
	local immune = 0
	for _, t in Core.immune do if t > now then immune += 1 end end
	return Config.MATCH.cores - Core.lost - #Core.carriers - immune
end

--- Enemy reached the gate: tries to steal. True = it is now a carrier.
function Core.trySteal(e, now: number): boolean
	if #Core.carriers >= K.maxCarriers or Core.stealable(now) <= 0 then return false end
	EnemyService.makeCarrier(e, K.carrierSeconds + Mods.get().carrierSeconds)
	table.insert(Core.carriers, e)
	alert("A core was stolen! Kill the carrier!")
	Telemetry.event("coreStolen", { enemy = e.type })
	return true
end

local function drop(e)
	local i = table.find(Core.carriers, e)
	if i then table.remove(Core.carriers, i) end
end

--- Carrier killed. Returns recovery cash bonus.
function Core.recovered(e, uid): number
	drop(e)
	table.insert(Core.immune, os.clock() + K.stealImmuneSeconds + Mods.get().coreImmune)
	if uid then Telemetry.contrib(uid, "coresRecovered", 1) end
	Telemetry.event("coreRecovered", { uid = uid })
	alert("Core recovered!")
	return K.recoverCash + Mods.get().recoverCash
end

--- Carrier escaped or timed out; also used for boss leaks. Returns true if that was the last core.
function Core.lose(n: number, e, how: string?): boolean
	if e then drop(e) end
	Core.lost = math.min(Config.MATCH.cores, Core.lost + n)
	Telemetry.event("coreLost", { n = n, how = how })
	alert(if how == "timeout" then "Core lost: time ran out" elseif how == "escaped" then "Core lost: carrier escaped" else "Cores lost!")
	return Core.lost >= Config.MATCH.cores
end

function Core.carrierLeft(now: number): number
	local best = 0
	for _, e in Core.carriers do
		local left = e.carryExpires - now
		if best == 0 or left < best then best = left end
	end
	return math.max(0, best)
end
return Core
