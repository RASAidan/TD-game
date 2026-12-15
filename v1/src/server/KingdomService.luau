--!nonstrict
-- Kingdom economy core (handout §5-6, 8): timestamp production, storage caps, building purchase/upgrade.
-- Production = rate x effective elapsed time. Offline accrual capped at 8 h. Full storage stops production (no hidden overflow).
-- No decay, no upkeep, no mandatory collection, no premium multipliers. All numbers in Config (provisional).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.V1.Config)
local Profile = require(script.Parent.ProfileService)
local Analytics = require(script.Parent.Analytics)

local K = {}
local P = Config.PRODUCTION

--- Storage cap per resource for this profile (base + Housing levels).
function K.cap(p, resource: string): number
	local b = p.kingdom.buildings
	return math.floor(Config.STORAGE.base[resource] * (1 + Config.STORAGE.perHousingLevel * (b.Housing or 0) + Config.STORAGE.perTownHallLevel * (b.TownHall or 0)))
end

--- Resources per second from all producing buildings. Unbuilt buildings produce nothing.
function K.rates(p): { [string]: number }
	local out = {}
	for id, level in p.kingdom.buildings do
		local def = Config.BUILDINGS[id]
		if def and def.output8h and level > 0 then
			local f = P.levelFactor[math.min(level, #P.levelFactor)]
			for r, n in def.output8h do out[r] = (out[r] or 0) + n * f / (P.offlineCapHours * 3600) end
		end
	end
	return out
end

--- Credit production for the time since the last settle (capped), clamped by storage. Returns what was added.
function K.settle(player: Player, now: number?): { [string]: number }
	local p = Profile.loaded[player.UserId]
	if not p then return {} end
	now = now or os.time() -- server UTC; client time is never used
	local k = p.kingdom
	if k.lastSettle == 0 then k.lastSettle = now; return {} end
	if now <= k.lastSettle then return {} end -- this server's clock is behind the last settle: never rewind (rewinding paid skew twice)
	local elapsed = math.min(now - k.lastSettle, P.offlineCapHours * 3600) -- no production beyond the cap
	k.lastSettle = now
	local delta, added = {}, {}
	for r, rate in K.rates(p) do
		local total = (k.frac[r] or 0) + rate * elapsed
		local whole = math.floor(total)
		local room = math.max(0, K.cap(p, r) - (p.resources[r] or 0))
		local give = math.min(whole, room)
		k.frac[r] = if give < whole then 0 else total - whole -- full storage: surplus is discarded, not hidden
		if give > 0 then delta[r], added[r] = give, give end
	end
	if next(delta) then Profile.apply(player.UserId, delta, "production", nil) end
	return added
end

local function levelCost(def, nextLevel: number)
	local mult = Config.COST_GROWTH ^ (nextLevel - 1)
	local c = {}
	for r, n in def.cost do c[r] = -math.floor(n * mult + 0.5) end -- negative = spend
	return c
end

--- Build (level 0 -> 1) or upgrade. Settles first so the new rate only applies from now on.
function K.build(player: Player, id: string): (boolean, string?)
	local p = Profile.loaded[player.UserId]
	local def = Config.BUILDINGS[id]
	if not p or not def then return false, "Unknown building" end
	local level = p.kingdom.buildings[id] or 0
	if level >= def.maxLevel then return false, "Max level" end
	local need = Config.townHallNeed(id, level + 1)
	if (p.kingdom.buildings.TownHall or 0) < need then return false, `Needs Town Hall Lv {need}` end
	K.settle(player)
	local ok, why = Profile.apply(player.UserId, levelCost(def, level + 1), "build:" .. id, nil)
	if not ok then return false, why end
	p.kingdom.buildings[id] = level + 1
	Profile.save(player)
	return true, nil
end

--- Equip a gear option (Blacksmith weapon / Stable tack). Free; needs the building level. Not an economy change.
function K.equip(player: Player, slot: string, id: string): (boolean, string?)
	local p = Profile.loaded[player.UserId]
	local S = Config.GEAR[slot]
	if not p or not S or type(id) ~= "string" or not table.find(S.order, id) then return false, "Unknown gear" end
	local def = S[id]
	if (p.kingdom.buildings[S.building] or 0) < def.need then return false, `Needs {S.building} Lv {def.need}` end
	p.gear = p.gear or {}
	p.gear[slot] = id
	return true, def.name .. " equipped"
end

function K.snapshot(player: Player)
	local p = Profile.loaded[player.UserId]
	if not p then return nil end
	local caps, info = {}, {}
	for _, r in Config.RESOURCES do caps[r] = K.cap(p, r) end
	for id, def in Config.BUILDINGS do
		local level = p.kingdom.buildings[id] or 0
		local cost = {}
		for r, n in levelCost(def, level + 1) do cost[r] = -n end -- positive for display
		local out
		if def.output8h and level > 0 then
			out = {}
			for r, n in def.output8h do out[r] = n * (Config.PRODUCTION.levelFactor[level] or 1) end
		end
		local need = if level < def.maxLevel then Config.townHallNeed(id, level + 1) else 0
		info[id] = { level = level, max = def.maxLevel, cost = if level < def.maxLevel then cost else nil, produces = def.output8h ~= nil, output8h = out,
			needHall = if (p.kingdom.buildings.TownHall or 0) < need then need else nil }
	end
	local _, w = Config.gearFor(p, "weapon")
	local _, t = Config.gearFor(p, "tack")
	return { resources = p.resources, buildings = info, caps = caps, temporary = p.temporary == true, gear = { weapon = w, tack = t } }
end

function K.init()
	-- online players accrue by actual elapsed time (settle every minute); joining settles the offline gap
	task.spawn(function()
		while true do
			task.wait(60)
			for _, pl in Players:GetPlayers() do K.settle(pl) end
		end
	end)
	Players.PlayerAdded:Connect(function(pl)
		for _ = 1, 120 do if Profile.loaded[pl.UserId] then break end; task.wait(0.25) end -- load may wait up to 20 s for a handoff lock
		local p = Profile.loaded[pl.UserId]
		local last = if p then p.kingdom.lastSettle else 0
		local added = K.settle(pl) -- offline collection (handout 13.2 idle_reward_collected)
		if p and last > 0 then
			local away = os.time() - last
			Analytics.event(pl, "idleCollected", { awayH = math.round(away / 360) / 10, capped = away > P.offlineCapHours * 3600, got = added })
		end
	end)
	Players.PlayerRemoving:Connect(function(pl)
		K.settle(pl) -- credit the session, then release (Profile.init(true) leaves release to us)
		Profile.release(pl)
	end)
end
return K
