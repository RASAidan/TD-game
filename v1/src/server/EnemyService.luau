--!nonstrict
-- Enemies: pooled parts, fixed-route movement at 20 Hz from the central scheduler, status by timestamp.
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.V1.Config)
local Route = require(RS.V1.Route)
local Telemetry = require(script.Parent.Telemetry)

local EnemyService = { active = {}, onKill = nil, onLeak = nil, contact = nil, onCarrierEnd = nil }
local pools, nextId, folder, fx = {}, 0, nil, nil

--- fxRemote (optional): the Fx RemoteEvent, for plate-crack and armoured hit numbers (presentation only).
function EnemyService.init(enemiesFolder, fxRemote) folder = enemiesFolder; fx = fxRemote end

--- Armour right now: base (with plate crack, Config.armourOf) plus Wave Dare armour. Every damage path must use this.
function EnemyService.armour(e): number
	return Config.armourOf(e.def, e.cracked) + (e.armourAdd or 0)
end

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
	for _, c in e.part:GetChildren() do if c.Name == "CoreOrb" or c.Name == "Gild" then c:Destroy() end end
	e.part:SetAttribute("Gilded", nil)
	e.part:SetAttribute("Cracked", nil)
	e.part.Parent = nil
	e.part:SetAttribute("EnemyId", nil)
	table.insert(pools[e.type], e.part)
	e.part = nil
end

--- gilded: Config.FUN.gilded variant (same enemy type, gold, faster, tougher, bigger bounty). Decided by MatchService.
--- dare: optional { speed, armour } from the accepted Wave Dare (Config.FUN.dare).
function EnemyService.spawn(typeName: string, hpMult: number, gilded: boolean?, dare)
	local def = Config.ENEMIES[typeName]
	local G = Config.FUN.gilded
	nextId += 1
	local part = acquire(typeName)
	part.Color, part.Material = if gilded then G.color else def.color, if gilded then Enum.Material.Neon else Enum.Material.Plastic
	if gilded then
		part:SetAttribute("Gilded", true)
		local light = Instance.new("PointLight")
		light.Name, light.Color, light.Range, light.Brightness = "Gild", G.color, 12, 2
		light.Parent = part
		hpMult *= G.hpMult
	end
	local pos, seg = Route.at(0)
	part.Position = pos + Vector3.new(0, def.size.Y / 2, 0)
	part:SetAttribute("EnemyId", nextId)
	part:SetAttribute("Hp", 1)
	part.Parent = folder
	local hp = def.hp * hpMult
	local e = { id = nextId, type = typeName, def = def, hp = hp, maxHp = hp, dist = 0, seg = seg, part = part,
		pos = pos, slowPct = 0, slowUntil = 0, markUntil = 0, dead = false,
		stunUntil = 0, stunImmuneUntil = 0, blockedUntil = 0, bodyBlockReadyAt = 0, carrier = false, carryExpires = 0,
		chillUntil = 0, gilded = gilded or false, gildSpeed = (if gilded then G.speedMult else 1) * (dare and dare.speed or 1), armourAdd = dare and dare.armour or 0 } -- own field: BossService drums reset speedMult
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
			local step = e.def.speed * (1 - slow) * (e.speedMult or 1) * (e.gildSpeed or 1) * dt
			local held = now < (e.holdUntil or 0) -- boss's own windup stance
			if held then blocked = true end
			if e.def.boss then
				local st = Config.BOSS.stuck
				if st and blocked and not held then -- stuck detection (hero wall): no progress for st.seconds -> shoulder forward
					e.stuckSince = e.stuckSince or now
					if now - e.stuckSince >= st.seconds then
						e.dist = math.min(e.dist + st.push, Route.length - 0.5)
						e.stuckSince, e.shoved = nil, true -- BossService toasts it
					end
				else
					e.stuckSince = nil
				end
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
				if keep == "restart" then
					-- Second Wind revived the team on a boss leak: the boss walks the route again (it is not deleted)
					e.dist, e.seg, e.stuckSince = 0, nil, nil
					e.pos = Route.at(0)
					e.part.Position = e.pos + Vector3.new(0, e.def.size.Y / 2, 0)
					i += 1
				elseif keep then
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
	local armour = EnemyService.armour(e)
	local raw = amount
	amount = math.max(1, amount - armour)
	e.hp -= amount
	-- Plate crack (ART-61, DECIDED): the server decides the moment HP first drops to the threshold; armour drops for good.
	if not e.cracked and Config.shouldCrack(e.def, e.hp, e.maxHp) then
		e.cracked = true
		e.part:SetAttribute("Cracked", true)
		Telemetry.count("plateCrack")
		if fx then fx:FireAllClients("crack", e.pos + Vector3.new(0, e.def.size.Y, 0), e.id) end
	end
	-- Armoured hit numbers (ART-61): only for armoured enemies, at most one per enemy per minGap (keeps traffic low)
	local HN = Config.HITNUM
	if fx and HN.enabled and Config.armourOf(e.def, e.cracked) > 0 and not e.def.boss then -- base armour only (a Dare's +armour on every enemy would flood the remote)
		local now = os.clock()
		if now >= (e.nextHitNum or 0) then
			e.nextHitNum = now + HN.minGap
			local blocked = math.min(raw, armour)
			fx:FireAllClients("hit", e.pos + Vector3.new(0, e.def.size.Y, 0), math.floor(amount + 0.5), amount <= 2 * blocked)
		end
	end
	e.part:SetAttribute("Hp", math.floor(math.max(0, e.hp) / e.maxHp * 20) / 20) -- 5% steps keep replication light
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

--- frost = true only when a Frost tower applies it (Shatter synergy reads chillUntil).
function EnemyService.applySlow(e, pct: number, seconds: number, frost: boolean?)
	if frost then e.chillUntil = math.max(e.chillUntil, os.clock() + seconds) end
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

--- A weaker mark never overwrites a stronger active one (it only extends the time, like slows).
function EnemyService.applyMark(e, bonus: number, seconds: number)
	local now = os.clock()
	if now >= e.markUntil or bonus >= (e.markBonus or 0) then e.markBonus = bonus end
	e.markUntil = math.max(e.markUntil, now + seconds)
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
