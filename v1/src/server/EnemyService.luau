--!nonstrict
-- Enemies: pooled parts, fixed-route movement at 20 Hz from the central scheduler, status by timestamp.
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.V1.Config)
local Route = require(RS.V1.Route)
local Telemetry = require(script.Parent.Telemetry)

local EnemyService = { active = {}, onKill = nil, onLeak = nil, contact = nil, onCarrierEnd = nil }
local pools, nextId, folder = {}, 0, nil

function EnemyService.init(enemiesFolder) folder = enemiesFolder end

local function acquire(typeName)
	local pool = pools[typeName]
	if not pool then pool = {}; pools[typeName] = pool end
	local p = table.remove(pool)
	if not p then
		local def = Config.ENEMIES[typeName]
		p = Instance.new("Part")
		p.Name, p.Size, p.Color, p.Anchored = typeName, def.size, def.color, true
		p.CanCollide, p.CanTouch = false, false
	end
	return p
end

local function release(e)
	for _, c in e.part:GetChildren() do if c.Name == "CoreOrb" then c:Destroy() end end
	e.part.Parent = nil
	e.part:SetAttribute("EnemyId", nil)
	table.insert(pools[e.type], e.part)
	e.part = nil
end

function EnemyService.spawn(typeName: string, hpMult: number)
	local def = Config.ENEMIES[typeName]
	nextId += 1
	local part = acquire(typeName)
	local pos, seg = Route.at(0)
	part.Position = pos + Vector3.new(0, def.size.Y / 2, 0)
	part:SetAttribute("EnemyId", nextId)
	part.Parent = folder
	local hp = def.hp * hpMult
	local e = { id = nextId, type = typeName, def = def, hp = hp, maxHp = hp, dist = 0, seg = seg, part = part,
		pos = pos, slowPct = 0, slowUntil = 0, markUntil = 0, dead = false,
		stunUntil = 0, stunImmuneUntil = 0, blockedUntil = 0, bodyBlockReadyAt = 0, carrier = false, carryExpires = 0 }
	table.insert(EnemyService.active, e)
	Telemetry.enemyCount(#EnemyService.active)
	return e
end

local function remove(index)
	local list = EnemyService.active
	local e = list[index]
	list[index] = list[#list] -- swap-remove
	list[#list] = nil
	release(e)
end

function EnemyService.tick(dt: number)
	local list, now = EnemyService.active, os.clock()
	local i = 1
	while i <= #list do
		local e = list[i]
		if e.dead then
			remove(i)
		else
			-- stun and hero contact (wall / body-block) stop movement; contact also deals enemy damage to heroes
			local blocked = now < e.stunUntil
			if EnemyService.contact and EnemyService.contact(e, dt, now) then blocked = true end
			local slow = if now < e.slowUntil then e.slowPct else 0
			local step = e.def.speed * (1 - slow) * (e.speedMult or 1) * dt
			if now < (e.holdUntil or 0) then blocked = true end
			if e.def.boss then
				local ahead = Route.at(math.min(e.dist + 2, Route.length))
				local f = Vector3.new(ahead.X - e.pos.X, 0, ahead.Z - e.pos.Z)
				if f.Magnitude > 0.01 then e.facing = f.Unit end
			end
			if not blocked then e.dist += if e.carrier then -step else step end
			if e.carrier and (e.dist <= 0 or now >= e.carryExpires) then
				-- carrier reached spawn, or the recovery timer ran out: the core is permanently lost
				local how = if e.dist <= 0 then "escaped" else "timeout"
				e.dead = true
				if EnemyService.onCarrierEnd then EnemyService.onCarrierEnd(e, how) end
				remove(i)
			elseif not e.carrier and e.dist >= Route.length then
				-- onLeak returns true if the enemy turned into a core carrier (it stays alive)
				local keep = EnemyService.onLeak and EnemyService.onLeak(e)
				if keep then
					e.dist = Route.length
					e.pos = Route.at(e.dist)
					e.part.Position = e.pos + Vector3.new(0, e.def.size.Y / 2, 0)
					i += 1
				else
					e.dead = true
					remove(i)
				end
			else
				e.pos, e.seg = Route.at(e.dist, if e.carrier then nil else e.seg)
				e.part.Position = e.pos + Vector3.new(0, e.def.size.Y / 2, 0)
				i += 1
			end
		end
	end
end

--- Turn an enemy into a core carrier: visible orb, walks the route backwards, timed.
function EnemyService.makeCarrier(e, seconds: number)
	e.carrier, e.carryExpires = true, os.clock() + seconds
	local orb = Instance.new("Part")
	orb.Name, orb.Shape, orb.Size, orb.Material = "CoreOrb", Enum.PartType.Ball, Vector3.one * 2.4, Enum.Material.Neon
	orb.Color, orb.CanCollide, orb.CanQuery, orb.Massless = Color3.fromRGB(255, 210, 80), false, false, true
	orb.CFrame = e.part.CFrame * CFrame.new(0, e.def.size.Y / 2 + 2, 0)
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1, w.Parent = e.part, orb, orb
	orb.Parent = e.part
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Parent = orb.Color, 14, orb
end

--- Single entry point for damage (armour, mark). Returns damage actually dealt.
function EnemyService.damage(e, amount: number, ownerUserId: number?, source: string?, fromPos: Vector3?): number
	if e.dead then return 0 end
	if os.clock() < e.markUntil then amount *= (1 + (e.markBonus or 0)) end
	if e.shielded and fromPos and e.facing then -- Warden P2: directional damage reduction
		local to = Vector3.new(fromPos.X - e.pos.X, 0, fromPos.Z - e.pos.Z)
		if to.Magnitude > 0.1 and to.Unit:Dot(e.facing) > Config.BOSS.shield.arcDot then amount *= (1 - Config.BOSS.shield.reduction) end
	end
	amount = math.max(1, amount - e.def.armour)
	e.hp -= amount
	Telemetry.damage(source, amount)
	if ownerUserId and source then
		Telemetry.contrib(ownerUserId, if source == "hero" or source == "mount" then source .. "Damage" else "towerDamage", amount)
	end
	if e.hp <= 0 then
		e.dead = true -- removed on next tick (no stale refs: towers check .dead)
		if EnemyService.onKill then EnemyService.onKill(e, ownerUserId, source) end
	end
	return amount
end

function EnemyService.applySlow(e, pct: number, seconds: number)
	if e.def.boss then pct *= (Config.TOWERS.frost_deep.bossSlowMult) end -- consistent control resistance
	if pct >= e.slowPct or os.clock() >= e.slowUntil then e.slowPct = pct end
	e.slowUntil = math.max(e.slowUntil, os.clock() + seconds)
end

--- Stun with consistent limits: bosses resist, and a stunned enemy is immune afterwards (no stun loops).
function EnemyService.stun(e, seconds: number): boolean
	local now = os.clock()
	if e.def.boss or now < e.stunImmuneUntil then return false end
	e.stunUntil = now + seconds
	e.stunImmuneUntil = e.stunUntil + Config.HERO.bash.stunImmune
	return true
end

function EnemyService.applyMark(e, bonus: number, seconds: number)
	e.markBonus, e.markUntil = bonus, os.clock() + seconds
end

function EnemyService.clear()
	for i = #EnemyService.active, 1, -1 do remove(i) end
end

function EnemyService.count(): number
	local n = 0
	for _, e in EnemyService.active do if not e.dead then n += 1 end end
	return n
end
return EnemyService
