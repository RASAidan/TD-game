--!nonstrict
-- Towers: server-validated placement, 8 Hz target evaluation, cooldown-gated attacks, config-driven behaviours.
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.V1.Config)
local Placement = require(RS.V1.Placement)
local EnemyService = require(script.Parent.EnemyService)
local Telemetry = require(script.Parent.Telemetry)
local Mods = require(script.Parent.Modifiers)

local TowerService = { towers = {}, fx = nil }
local folder, nextId = nil, 0

function TowerService.init(towersFolder, fxRemote)
	folder, TowerService.fx = towersFolder, fxRemote
end

local function positions()
	local out = {}
	for _, t in TowerService.towers do table.insert(out, t.pos) end
	return out
end

local function stat(t, key)
	local mult = 1
	if key == "damage" then mult = Config.UPGRADE.damageMult ^ (t.level - 1) * Mods.fam("dmg", t.def.family)
	elseif key == "range" then mult = Config.UPGRADE.rangeMult ^ (t.level - 1) * Mods.fam("range", t.def.family) * Mods.fam("range", "All") end
	return t.def[key] * mult
end

local function build(t)
	local v = t.def.visual
	local m = Instance.new("Model")
	m.Name = t.def.name
	local base = Instance.new("Part")
	base.Name, base.Size, base.Color, base.Anchored = "Base", v.size, v.color, true
	base.Position = t.pos + Vector3.new(0, v.size.Y / 2, 0)
	base.Parent = m
	local head = Instance.new("Part")
	head.Name, head.Size, head.Color, head.Anchored = "Head", Vector3.new(v.size.X * 0.7, 1.5, v.size.Z * 0.7), t.def.beam, true
	head.Material = Enum.Material.Neon
	head.Position = base.Position + Vector3.new(0, v.size.Y / 2 + 0.75, 0)
	head.Parent = m
	m.PrimaryPart = base
	m:SetAttribute("IsTower", true)
	m:SetAttribute("TowerId", t.id)
	m:SetAttribute("DisplayName", t.def.name)
	m:SetAttribute("OwnerUserId", t.ownerUserId)
	m.Parent = folder
	t.model = m
end

local function sync(t)
	local m = t.model
	m:SetAttribute("Level", t.level)
	m:SetAttribute("Range", math.round(stat(t, "range")))
	m:SetAttribute("Damage", math.round(stat(t, "damage")))
	m:SetAttribute("Targeting", t.targeting)
	m:SetAttribute("UpgradeCost", t.def.upgradeCost[t.level] or 0)
	m:SetAttribute("SellValue", math.floor(t.spent * (Config.MATCH.sellRefund + Mods.get().sell)))
end

--- Returns ok, reasonOrNil. `spend(amount)->bool` is the economy hook.
function TowerService.place(userId: number, defId: string, x: number, z: number, spend)
	local def = Config.TOWERS[defId]
	if not def then return false, "Unknown tower" end
	if typeof(x) ~= "number" or typeof(z) ~= "number" or x ~= x or z ~= z then return false, "Bad position" end
	x, z = Placement.snap(x), Placement.snap(z)
	if #TowerService.towers >= Config.MATCH.maxTowers then return false, "Tower limit reached" end
	local ok, why = Placement.validate(x, z, positions())
	if not ok then return false, why end
	if not spend(def.cost) then return false, "Not enough cash" end
	nextId += 1
	local t = { id = nextId, defId = defId, def = def, pos = Vector3.new(x, 0, z), level = 1, ownerUserId = userId,
		targeting = def.targeting or "First", nextShot = 0, spent = def.cost }
	build(t)
	sync(t)
	table.insert(TowerService.towers, t)
	Telemetry.built(defId, def.cost)
	return true, nil
end

local function find(id)
	for i, t in TowerService.towers do if t.id == id then return t, i end end
end

function TowerService.upgrade(userId: number, id: number, spend)
	local t = find(id)
	if not t then return false, "No tower" end
	if t.level >= Config.UPGRADE.maxLevel then return false, "Max level" end
	local cost = t.def.upgradeCost[t.level]
	if not spend(cost) then return false, "Not enough cash" end
	t.level += 1
	t.spent += cost
	Telemetry.upgraded(t.defId, cost)
	sync(t)
	return true, nil
end

function TowerService.sell(id: number, refund)
	local t, i = find(id)
	if not t then return false, "No tower" end
	local value = math.floor(t.spent * (Config.MATCH.sellRefund + Mods.get().sell))
	refund(value)
	Telemetry.sold(t.defId, value)
	t.model:Destroy()
	table.remove(TowerService.towers, i)
	return true, nil
end

function TowerService.setTargeting(id: number, mode: string)
	local t = find(id)
	if not t or not table.find(Config.TARGETING, mode) then return false end
	t.targeting = mode
	sync(t)
	return true
end

local function pick(t, range)
	local best, bestScore
	for _, e in EnemyService.active do
		if not e.dead then
			local d = (e.pos - t.pos).Magnitude
			if d <= range then
				local score
				local m = t.targeting
				if m == "First" then score = e.dist
				elseif m == "Last" then score = -e.dist
				elseif m == "Strongest" then score = e.hp
				elseif m == "Weakest" then score = -e.hp
				else score = -d end
				if not bestScore or score > bestScore then best, bestScore = e, score end
			end
		end
	end
	return best
end

local function origin(t)
	return t.model.Head.Position
end

local function fire(t, target, now)
	local def = t.def
	local dmg = stat(t, "damage")
	local uid = t.ownerUserId
	local data = Mods.get()
	if def.family == "Siege" and target.def.boss then dmg *= data.bossSiege end
	local radius = (def.splashRadius or 0) * data.splash
	if def.behaviour == "SingleTarget" then
		if def.highHpBonus and target.maxHp >= def.highHpThreshold then dmg *= def.highHpBonus * data.priority end
		EnemyService.damage(target, dmg, uid, t.defId, t.pos)
	elseif def.behaviour == "Splash" then
		local c = target.pos
		for _, e in EnemyService.active do
			if not e.dead and (e.pos - c).Magnitude <= radius then EnemyService.damage(e, dmg, uid, t.defId, t.pos) end
		end
	elseif def.behaviour == "Control" then
		EnemyService.applySlow(target, def.slowPct, def.slowSeconds)
		if def.markBonus then EnemyService.applyMark(target, def.markBonus, def.markSeconds) end
		if def.family == "Frost" and data.frostMark > 0 and not def.markBonus then EnemyService.applyMark(target, data.frostMark, 3) end
		EnemyService.damage(target, dmg, uid, t.defId, t.pos)
	end
	local mult = 1
	if now < (t.rallyUntil or 0) then mult += Config.NPC.rally.attackSpeed end
	if now < (t.cryUntil or 0) then mult += Config.HERO.cry.attackSpeed end
	t.nextShot = now + def.cooldown * Mods.fam("cd", def.family) / math.min(mult, Config.BUFF_CAP)
	-- presentation only: clients draw the beam
	TowerService.fx:FireAllClients("shot", origin(t), target.pos + Vector3.new(0, target.def.size.Y / 2, 0), def.beam, radius)
end

function TowerService.tick(dt: number)
	local now = os.clock()
	for _, t in TowerService.towers do
		local dis = now < (t.disruptedUntil or 0) -- Siege Breaker: temporary, never permanent
		if dis ~= t.wasDisrupted then
			t.wasDisrupted = dis
			t.model:SetAttribute("Disrupted", dis)
			t.model.Head.Transparency = if dis then 0.8 else 0
		end
		if not dis and now >= t.nextShot then
			local target = pick(t, stat(t, "range"))
			if target then fire(t, target, now) end
		end
	end
end

function TowerService.resync()
	for _, t in TowerService.towers do sync(t) end
end

function TowerService.clear()
	for _, t in TowerService.towers do t.model:Destroy() end
	table.clear(TowerService.towers)
end
return TowerService
