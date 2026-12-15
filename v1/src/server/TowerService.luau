--!nonstrict
-- Towers: server-validated placement, 8 Hz target evaluation, cooldown-gated attacks, config-driven behaviours.
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.V1.Config)
local Placement = require(RS.V1.Placement)
local EnemyService = require(script.Parent.EnemyService)
local Telemetry = require(script.Parent.Telemetry)
local Mods = require(script.Parent.Modifiers)

local TowerService = { towers = {}, fx = nil, limit = Config.MATCH.maxTowers,
	rangeMult = 1, -- Wave Dare "Lantern Fog" (set by MatchService for the dared wave only)
	undoTag = nil, -- Free undo: the current Preparation's wave number, nil outside Preparation (set by MatchService)
} -- limit: team tower limit, set by MatchService (Config.towerLimit)
local folder, nextId = nil, 0

function TowerService.init(towersFolder, fxRemote)
	folder, TowerService.fx = towersFolder, fxRemote
end

local function positions()
	local out = {}
	for _, t in TowerService.towers do table.insert(out, t.pos) end
	return out
end

-- perk helpers: product of a multiplier field, sum of an additive field, first table-valued field
local function pmul(t, k) local m = 1; for _, p in t.perks or {} do if p[k] then m *= p[k] end end; return m end
local function padd(t, k) local v = 0; for _, p in t.perks or {} do if type(p[k]) == "number" then v += p[k] end end; return v end
local function pget(t, k) for _, p in t.perks or {} do if p[k] ~= nil then return p[k], p end end; return nil end

local VET = Config.FUN.veteran
local function vetMult(t) return if VET.enabled and (t.vet or 0) > 0 then 1 + VET.dmg[t.vet] else 1 end

local function stat(t, key)
	local mult = 1
	if key == "damage" then mult = Config.UPGRADE.damageMult ^ (t.level - 1) * Mods.fam("dmg", t.def.family) * pmul(t, "dmgMult") * vetMult(t)
	elseif key == "range" then mult = Config.UPGRADE.rangeMult ^ (t.level - 1) * Mods.fam("range", t.def.family) * Mods.fam("range", "All") * pmul(t, "rangeMult") * TowerService.rangeMult end
	return t.def[key] * mult
end

--- Sell value: normal refund, except money spent on this tower during the current Preparation comes back in full (free undo).
local function sellValue(t)
	local rate = Config.MATCH.sellRefund + Mods.get().sell
	local free = if Config.FUN.freeUndo.enabled and TowerService.undoTag ~= nil and t.undoTag == TowerService.undoTag then t.undoSpent or 0 else 0
	return math.floor((t.spent - free) * rate) + free
end
local function noteSpend(t, amount)
	if TowerService.undoTag == nil then return end
	if t.undoTag ~= TowerService.undoTag then t.undoTag, t.undoSpent = TowerService.undoTag, 0 end
	t.undoSpent += amount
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
	local bb = Instance.new("BillboardGui") -- name tag under the tower
	bb.Name, bb.Size, bb.StudsOffsetWorldSpace, bb.AlwaysOnTop, bb.MaxDistance = "Tag", UDim2.fromOffset(150, 24), Vector3.new(0, -1.2, 0), true, 220
	bb.Adornee = base
	local tag = Instance.new("TextLabel")
	tag.Name, tag.Size, tag.BackgroundTransparency, tag.TextColor3, tag.TextStrokeTransparency = "Text", UDim2.fromScale(1, 1), 1, Color3.new(1, 1, 1), 0.3
	tag.Font, tag.TextSize, tag.Text = Enum.Font.GothamBold, 14, t.def.name
	tag.Parent = bb
	bb.Parent = m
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
	local tg = m:FindFirstChild("Tag")
	if tg then tg.Text.Text = `{t.def.name}  Lv {t.level}{string.rep(" ★", t.vet or 0)}` end
	if t.level < Config.UPGRADE.maxLevel then -- preview of the next upgrade for the panel
		m:SetAttribute("NextDamage", math.round(t.def.damage * Config.UPGRADE.damageMult ^ t.level * Mods.fam("dmg", t.def.family) * pmul(t, "dmgMult")))
		m:SetAttribute("NextRange", math.round(t.def.range * Config.UPGRADE.rangeMult ^ t.level * Mods.fam("range", t.def.family) * Mods.fam("range", "All")))
	else
		m:SetAttribute("NextDamage", nil); m:SetAttribute("NextRange", nil)
	end
	local head, base = m:FindFirstChild("Head"), m:FindFirstChild("Base")
	if head and base then -- upgrades are visible: taller, wider glowing head per level
		local lv = t.level - 1
		local v = t.def.visual
		head.Size = Vector3.new(v.size.X * 0.7 + 0.35 * lv, 1.5 + 0.7 * lv, v.size.Z * 0.7 + 0.35 * lv)
		head.Position = base.Position + Vector3.new(0, v.size.Y / 2 + head.Size.Y / 2, 0)
	end
	m:SetAttribute("Range", math.round(stat(t, "range")))
	m:SetAttribute("Damage", math.round(stat(t, "damage")))
	m:SetAttribute("Cooldown", t.def.cooldown * Mods.fam("cd", t.def.family) * pmul(t, "cdMult")) -- panel shows damage per second
	m:SetAttribute("DefId", t.defId)
	m:SetAttribute("Targeting", t.targeting)
	m:SetAttribute("Synergy", if not Config.FUN.shatter.enabled then nil
		elseif t.def.family == "Siege" then `Shatter: +{math.round(Config.FUN.shatter.bonus * 100)}% vs enemies chilled by Frost`
		elseif t.def.family == "Frost" then `Chilled enemies take +{math.round(Config.FUN.shatter.bonus * 100)}% from Siege` else nil)
	m:SetAttribute("UpgradeCost", t.def.upgradeCost[t.level] or 0)
	m:SetAttribute("SellValue", sellValue(t))
	m:SetAttribute("Vet", t.vet or 0)
	m:SetAttribute("Kills", t.kills or 0)
	-- perks: taken (names) and the options for the next upgrade ("id|Name|desc;..."), for the client panel
	local names, opts = {}, {}
	for _, p in t.perks do table.insert(names, p.name) end
	if t.level < Config.UPGRADE.maxLevel then
		for _, p in Config.PERKS[t.defId] or {} do
			if not table.find(t.perks, p) then table.insert(opts, `{p.id}|{p.name}|{p.desc}`) end
		end
	end
	m:SetAttribute("Perks", table.concat(names, ", "))
	m:SetAttribute("PerkOptions", table.concat(opts, ";"))
end

--- Returns ok, reasonOrNil. `spend(amount)->bool` is the economy hook.
function TowerService.place(userId: number, defId: string, x: number, z: number, spend)
	local def = Config.TOWERS[defId]
	if not def then return false, "Unknown tower" end
	if typeof(x) ~= "number" or typeof(z) ~= "number" or x ~= x or z ~= z then return false, "Bad position" end
	x, z = Placement.snap(x), Placement.snap(z)
	if #TowerService.towers >= TowerService.limit then
		return false, `Tower limit reached ({TowerService.limit}). Sell or upgrade a tower; more slots every 10 waves and per extra player`
	end
	local ok, why = Placement.validate(x, z, positions())
	if not ok then return false, why end
	if not spend(def.cost) then return false, "Not enough cash" end
	nextId += 1
	local t = { id = nextId, defId = defId, def = def, pos = Vector3.new(x, 0, z), level = 1, ownerUserId = userId,
		targeting = def.targeting or "First", nextShot = 0, spent = def.cost, perks = {}, shots = 0, kills = 0, vet = 0 }
	noteSpend(t, def.cost)
	build(t)
	sync(t)
	table.insert(TowerService.towers, t)
	Telemetry.built(defId, def.cost)
	return true, nil
end

local function find(id)
	for i, t in TowerService.towers do if t.id == id then return t, i end end
	return nil, nil
end

function TowerService.upgrade(userId: number, id: number, spend, perkId)
	local t = find(id)
	if not t then return false, "No tower" end
	if t.level >= Config.UPGRADE.maxLevel then return false, "Max level" end
	local list, perk = Config.PERKS[t.defId], nil
	if list then -- every upgrade is a perk pick; perkId is untrusted
		for _, p in list do if p.id == perkId then perk = p end end
		if not perk then return false, "Pick a perk" end
		if table.find(t.perks, perk) then return false, "Perk already taken" end
	end
	local cost = t.def.upgradeCost[t.level]
	if not spend(cost) then return false, "Not enough cash" end
	t.level += 1
	t.spent += cost
	noteSpend(t, cost)
	if perk then table.insert(t.perks, perk); Telemetry.note("perk", { tower = t.defId, perk = perk.id, lvl = t.level, uid = userId }) end
	Telemetry.upgraded(t.defId, cost)
	sync(t)
	return true, nil
end

function TowerService.sell(id: number, refund)
	local t, i = find(id)
	if not t then return false, "No tower" end
	local value = sellValue(t)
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
			if d <= range and not Placement.blocked(t.pos, e.pos) then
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

--- Every tower hit goes through here so kills can be credited to the tower (veterancy).
local function hit(t, e, amount)
	local alive = not e.dead
	local d = EnemyService.damage(e, amount, t.ownerUserId, t.defId, t.pos)
	if alive and e.dead and VET.enabled then
		t.kills += 1
		local rank = 0
		for i, need in VET.kills do if t.kills >= need then rank = i end end
		if rank > t.vet then
			t.vet = rank
			sync(t)
			Telemetry.count("vetUp")
			TowerService.fx:FireAllClients("pop", t.pos + Vector3.new(0, t.def.visual.size.Y + 2, 0), if rank == 1 then "VETERAN" else "ELITE", Color3.fromRGB(255, 225, 120), 8)
		end
	elseif alive and e.dead then
		t.kills += 1
	end
	return d
end

local function fire(t, target, now)
	local def = t.def
	local dmg = stat(t, "damage")
	local data = Mods.get()
	if def.family == "Siege" and target.def.boss then dmg *= data.bossSiege end
	local radius = (def.splashRadius or 0) * data.splash * pmul(t, "radiusMult")
	t.shots += 1
	local function near(c, r, skip) -- live enemies within r of c, nearest first
		local out = {}
		for _, e in EnemyService.active do
			if not e.dead and e ~= skip and (e.pos - c).Magnitude <= r then table.insert(out, e) end
		end
		table.sort(out, function(a, b) return (a.pos - c).Magnitude < (b.pos - c).Magnitude end)
		return out
	end
	if def.behaviour == "SingleTarget" then
		if def.highHpBonus and target.maxHp >= def.highHpThreshold then dmg *= def.highHpBonus * data.priority end
		local rampPer, rp = pget(t, "rampPer")
		if rampPer then
			if t.rampTarget == target then t.rampN = math.min((t.rampN or 0) + 1, math.floor(rp.rampMax / rampPer + 0.5)) else t.rampTarget, t.rampN = target, 0 end
			dmg *= 1 + rampPer * t.rampN
		end
		hit(t, target, dmg)
		local exec = pget(t, "execute")
		if exec and not target.dead and not target.def.boss and target.hp / target.maxHp < exec then
			hit(t, target, target.hp + EnemyService.armour(target) + 1)
		end
		local pierce, pp = pget(t, "pierce")
		if pierce then
			local behind = near(target.pos, pp.pierceRadius, target)[1]
			if behind then hit(t, behind, dmg * pierce) end
		end
		local extra, px = pget(t, "extraTargets")
		if extra then
			local n = 0
			for _, e in near(t.pos, stat(t, "range"), target) do
				if n >= extra then break end
				if not Placement.blocked(t.pos, e.pos) then hit(t, e, dmg * px.extraShare); n += 1 end
			end
		end
	elseif def.behaviour == "Splash" then
		local shred, slow = pget(t, "shred"), pget(t, "splashSlow")
		local SH = Config.FUN.shatter
		local shattered = 0
		for _, e in near(target.pos, radius) do
			local d = dmg
			if SH.enabled and now < e.chillUntil then d *= 1 + SH.bonus; shattered += 1 end -- Frost + Siege synergy
			hit(t, e, d)
			if shred and not e.dead then EnemyService.applyMark(e, shred[1], shred[2]) end
			if slow and not e.dead then EnemyService.applySlow(e, slow[1], slow[2]) end
		end
		if shattered > 0 then
			Telemetry.count("shatterHits", shattered)
			if now >= (t.shatterPopAt or 0) then -- one pop per tower per 1.5 s keeps the screen readable
				t.shatterPopAt = now + 1.5
				TowerService.fx:FireAllClients("pop", target.pos, "SHATTER", Color3.fromRGB(160, 230, 255), 0)
			end
		end
	elseif def.behaviour == "Control" then
		local aoe = pget(t, "aoe")
		local hit = if aoe then near(target.pos, aoe) else { target }
		local slowPct = math.min(def.slowPct + padd(t, "slowAdd"), 0.8)
		for _, e in hit do
			EnemyService.applySlow(e, slowPct, def.slowSeconds, true)
			if def.markBonus then EnemyService.applyMark(e, def.markBonus + padd(t, "markAdd"), def.markSeconds + padd(t, "markSecAdd")) end
			if def.family == "Frost" and data.frostMark > 0 and not def.markBonus then EnemyService.applyMark(e, data.frostMark, 3) end
		end
		local every, ps = pget(t, "stunEvery")
		if every and t.shots % every == 0 then EnemyService.stun(target, ps.stunSeconds) end
		hit(t, target, dmg)
	end
	local mult = 1
	if now < (t.rallyUntil or 0) then mult += Config.NPC.rally.attackSpeed end
	if now < (t.cryUntil or 0) then mult += Config.HERO.cry.attackSpeed end
	if now < (t.inspireUntil or 0) then mult += t.inspirePct or 0 end -- hero Inspire aura (Config.FUN.valor), set by HeroService
	local od = if now < (t.odUntil or 0) then Config.FUN.overdrive.boost else 1 -- player's active Overdrive, outside BUFF_CAP
	t.nextShot = now + def.cooldown * Mods.fam("cd", def.family) * pmul(t, "cdMult") / math.min(mult, Config.BUFF_CAP) / od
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
		local odOn = now < (t.odUntil or 0)
		if odOn ~= (t.wasOd or false) then
			t.wasOd = odOn
			t.model:SetAttribute("Overdrive", odOn)
			t.model.Head.Color = if odOn then Color3.fromRGB(255, 255, 230) else t.def.beam
		end
		if not dis and now >= t.nextShot then
			local target = pick(t, stat(t, "range"))
			if target then fire(t, target, now) end
		end
	end
end

--- Overdrive (Config.FUN.overdrive). Caller (MatchService) checks the player's cooldown and phase. Starts firing at once.
function TowerService.overdrive(id: number): boolean
	local t = find(id)
	if not t then return false end
	local now = os.clock()
	t.odUntil = now + Config.FUN.overdrive.seconds
	t.nextShot = math.min(t.nextShot, now)
	return true
end

function TowerService.resync()
	for _, t in TowerService.towers do sync(t) end
end

function TowerService.clear()
	for _, t in TowerService.towers do t.model:Destroy() end
	table.clear(TowerService.towers)
end
return TowerService
