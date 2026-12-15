--!nonstrict
-- Hero: Mobile / Wall modes, basic attack, Shield Bash, War Cry, War Horse (separate HP). Server decides every outcome.
-- Character movement is client-owned (Roblox default); we validate speed and range, never damage claims.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.V1.Config)
local EnemyService = require(script.Parent.EnemyService)
local TowerService = require(script.Parent.TowerService)
local Telemetry = require(script.Parent.Telemetry)
local Mods = require(script.Parent.Modifiers)
local Profile = require(script.Parent.ProfileService)

local H, MT = Config.HERO, Config.MOUNT.horse
local Hero = { saved = {}, heroes = {}, wallCdEnd = 0, defeats = 0 }
local remotes

local function serverNow() return workspace:GetServerTimeNow() end

local function newHero(p)
	return { player = p, mode = "Mobile", hp = H.maxHpMobile * Mods.get().heroHp, maxHp = H.maxHpMobile * Mods.get().heroHp, defeatedUntil = 0,
		mounted = false, mountHp = MT.hp, mountReadyAt = 0, barrier = nil, horse = nil, switchTo = nil, switchAt = 0,
		cd = { attack = 0, bash = 0, cry = 0, mode = 0, charge = 0 }, lastPos = nil, lastT = 0, suspectUntil = 0, valor = 0, valorLv = 1 }
end

-- Hero Valor (Config.FUN.valor): in-match levels from kills near the hero. Level 1 = no bonus, so disabled = old numbers.
local V = Config.FUN.valor
local function hpMult(h) return Mods.get().heroHp * (if V.enabled then 1 + V.hpPerLevel * (h.valorLv - 1) else 1) end
local function dmgMult(h) return if V.enabled then 1 + V.dmgPerLevel * (h.valorLv - 1) else 1 end

local function root(p)
	local c = p.Character
	return c and c:FindFirstChild("HumanoidRootPart"), c and c:FindFirstChildOfClass("Humanoid")
end

local function setMove(p, walk: number, jump: number)
	local _, hum = root(p)
	if hum then hum.WalkSpeed, hum.JumpHeight = walk, jump end
end

-- Safe placement on the spawn pad. The character pivot is the HumanoidRootPart centre (~3 studs above the feet),
-- so it must sit well above the pad top (pad spans Y 0..1), or the legs start inside the floor and can be pushed through it.
local SAFE_LIFT = 4
local FALL_Y = -8 -- below the floor (top Y 0): rescue the character
local function placeSafe(p, h)
	local c = p.Character
	if not c then return end
	local r = c:FindFirstChild("HumanoidRootPart")
	if r then r.AssemblyLinearVelocity, r.AssemblyAngularVelocity = Vector3.zero, Vector3.zero end
	c:PivotTo(CFrame.new(Config.SPAWN_POINT + Vector3.new(0, SAFE_LIFT, 0)))
	if h then h.lastPos = nil end -- a teleport is not a speed hack
end

-- Kingdom gear (Config.GEAR): validated against the saved building levels every time, so it can never exceed what was built.
local function weapon(h) return (Config.gearFor(Profile.loaded[h.player.UserId], "weapon")) end
local function tack(h) return (Config.gearFor(Profile.loaded[h.player.UserId], "tack")) end
local function mountMax(h) return MT.hp * tack(h).hp end
local function mountSpeed(h) return MT.speedMult * tack(h).speed end
local function baseWalk(h) return 16 * (if h.mounted then mountSpeed(h) else 1) end

local function dismount(h)
	if not h.mounted then return end
	h.mounted = false
	if h.horse then h.horse:Destroy(); h.horse = nil end
	setMove(h.player, baseWalk(h), 7.2)
end

local function leaveWall(h)
	if h.barrier then h.barrier:Destroy(); h.barrier = nil end
	h.maxHp = H.maxHpMobile * hpMult(h)
	h.hp = math.min(h.hp, h.maxHp)
	setMove(h.player, baseWalk(h), 7.2)
end

local function countWalls()
	local n = 0
	for _, h in Hero.heroes do if h.mode == "Wall" or (h.mode == "Switching" and h.switchTo == "Wall") then n += 1 end end
	return n
end

local function defeat(h)
	h.defeatedUntil = os.clock() + H.respawnSeconds
	dismount(h)
	if h.mode == "Wall" or h.mode == "Switching" then leaveWall(h) end
	h.mode, h.switchTo = "Mobile", nil
	setMove(h.player, 0, 0)
	h.player:SetAttribute("Defeated", true)
	Hero.defeats += 1
	Telemetry.event("heroDefeated", { uid = h.player.UserId })
	Telemetry.contrib(h.player.UserId, "defeats", 1)
end

local function damageHero(h, amount: number)
	if h.mounted then
		h.mountHp -= amount
		if h.mountHp <= 0 then
			h.mountHp = 0
			dismount(h)
			h.mountReadyAt = os.clock() + MT.recoverSeconds
			Telemetry.event("mountDefeated", { uid = h.player.UserId })
		end
	else
		h.hp -= amount
		if h.hp <= 0 then h.hp = 0; defeat(h) end
	end
end

local function flat(v: Vector3) return Vector3.new(v.X, 0, v.Z) end

--- Called by EnemyService per enemy per tick. Returns true if this enemy is held in place.
function Hero.contact(e, dt: number, now: number): boolean
	local held = false
	for _, h in Hero.heroes do
		if h.defeatedUntil <= now and (h.mode == "Wall" or h.mode == "Mobile") then
			local r = root(h.player)
			if r and (flat(r.Position) - flat(e.pos)).Magnitude <= H.contactRange then
				if h.mode == "Wall" then
					held = true
				elseif not e.def.boss and now >= e.bodyBlockReadyAt then
					e.blockedUntil = now + H.mobileBlockSeconds -- brief body-block, then it slips past
					e.bodyBlockReadyAt = e.blockedUntil + H.mobileBlockCd
				end
				if held or now < e.blockedUntil then
					damageHero(h, e.def.dps * dt)
					if h.mode == "Wall" and h.wallTick ~= now then -- once per hero per tick, not per enemy
						h.wallTick = now
						Telemetry.contrib(h.player.UserId, "wallSeconds", dt)
					end
				end
			end
		end
	end
	return held or now < e.blockedUntil
end

local function nearestInFront(r: BasePart, range: number, cone: number)
	local look, best, bestD = flat(r.CFrame.LookVector).Unit, nil, math.huge
	for _, e in EnemyService.active do
		if not e.dead then
			local rel = flat(e.pos) - flat(r.Position)
			local d = rel.Magnitude
			if d <= range and (d < 0.5 or rel.Unit:Dot(look) >= cone) and d < bestD then best, bestD = e, d end
		end
	end
	return best
end

local actions = {}

function actions.attack(h, r, now)
	if now < h.cd.attack or h.mode ~= "Mobile" then return end
	local w = weapon(h)
	local t = nearestInFront(r, H.attack.range * w.range, H.attack.cone)
	h.cd.attack = now + H.attack.cd * w.cd * Mods.get().heroCd
	if t then
		EnemyService.damage(t, H.attack.damage * w.dmg * dmgMult(h), h.player.UserId, "hero", r.Position)
		remotes.Fx:FireAllClients("shot", r.Position + Vector3.new(0, 1, 0), t.pos + Vector3.new(0, 2, 0), Color3.new(1, 1, 1), 0)
	end
end

function actions.bash(h, r, now)
	if now < h.cd.bash or h.mode == "Switching" then return end
	local w = weapon(h)
	h.cd.bash = now + H.bash.cd * w.bashCd * Mods.get().heroCd
	local look = flat(r.CFrame.LookVector).Unit
	local n = 0
	for _, e in EnemyService.active do
		if not e.dead then
			local rel = flat(e.pos) - flat(r.Position)
			if rel.Magnitude <= H.bash.range and (rel.Magnitude < 0.5 or rel.Unit:Dot(look) >= 0.3) then
				EnemyService.damage(e, H.bash.damage * dmgMult(h), h.player.UserId, "hero", r.Position)
				if e.def.boss and e.drumWindupEnd then e.drumSilenced = h.player.UserId end -- BossService cancels the war drums
				if EnemyService.stun(e, H.bash.stun * w.bashStun) then n += 1 end
			end
		end
	end
	if n > 0 then Telemetry.contrib(h.player.UserId, "stuns", n) end
	remotes.Fx:FireAllClients("shot", r.Position, r.Position + look * 6, Color3.fromRGB(255, 200, 80), H.bash.range * 0.5)
end

function actions.cry(h, r, now)
	if now < h.cd.cry or h.mode == "Switching" then return end
	h.cd.cry = now + H.cry.cd * Mods.get().heroCd
	local n = 0
	for _, t in TowerService.towers do
		if (flat(t.pos) - flat(r.Position)).Magnitude <= H.cry.radius * Mods.get().cryRadius then t.cryUntil = now + H.cry.seconds; n += 1 end
	end
	Telemetry.contrib(h.player.UserId, "warCryTowers", n)
	remotes.Fx:FireAllClients("shot", r.Position, r.Position + Vector3.new(0, 4, 0), Color3.fromRGB(255, 120, 80), H.cry.radius * 0.4)
end

function actions.mode(h, r, now)
	if h.mode == "Switching" or now < h.cd.mode then return end
	if h.mode == "Wall" then
		Telemetry.count("heroToMobile")
		h.mode, h.switchTo, h.switchAt = "Switching", "Mobile", now + H.mode.windup
		h.cd.mode = now + H.mode.cd
		return
	end
	-- to Wall: blocked while in contact with an enemy, at spawn/gate, over the wall limit or on team cooldown
	for _, e in EnemyService.active do
		if not e.dead and (flat(e.pos) - flat(r.Position)).Magnitude <= H.contactRange + 2 then
			remotes.Fx:FireClient(h.player, "toast", "Can't switch while in contact with an enemy")
			return
		end
	end
	local p = flat(r.Position)
	if (p - flat(Config.ROUTE[1])).Magnitude < H.mode.endClearance or (p - flat(Config.GATE)).Magnitude < H.mode.endClearance then
		remotes.Fx:FireClient(h.player, "toast", "Too close to the spawn or gate")
		return
	end
	if countWalls() >= H.mode.maxWalls then
		remotes.Fx:FireClient(h.player, "toast", "Wall limit reached")
		return
	end
	if serverNow() < Hero.wallCdEnd then
		remotes.Fx:FireClient(h.player, "toast", "Wall on team cooldown")
		return
	end
	Telemetry.count("heroToWall")
	dismount(h)
	h.mode, h.switchTo, h.switchAt = "Switching", "Wall", now + H.mode.windup
	h.cd.mode = now + H.mode.cd
	setMove(h.player, 0, 0)
end

function actions.mount(h, r, now)
	if h.mounted then dismount(h); return end
	if h.mode ~= "Mobile" or now < h.mountReadyAt then
		remotes.Fx:FireClient(h.player, "toast", if now < h.mountReadyAt then "Horse is recovering" else "Mobile mode only")
		return
	end
	if h.mountHp <= 0 then h.mountHp = mountMax(h) end
	Telemetry.count("horseMounts")
	h.mounted = true
	local horse = Instance.new("Part")
	horse.Name, horse.Size, horse.Color = "WarHorse", Vector3.new(2, 2.5, 5), Color3.fromRGB(110, 75, 45)
	horse.CanCollide, horse.CanQuery, horse.Massless = false, false, true
	horse.CFrame = r.CFrame * CFrame.new(0, -1.6, 0)
	horse.Parent = r.Parent
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1, w.Parent = r, horse, horse
	h.horse = horse
	setMove(h.player, baseWalk(h), 7.2)
end

function actions.charge(h, r, now)
	local C = MT.charge
	if not h.mounted or now < h.cd.charge then return end
	h.cd.charge = now + C.cd * Mods.get().chargeCd
	local look = flat(r.CFrame.LookVector).Unit
	local right = look:Cross(Vector3.yAxis)
	local hits = 0
	for _, e in EnemyService.active do -- one evaluation = one hit event per enemy (no double damage)
		if not e.dead then
			local rel = flat(e.pos) - flat(r.Position)
			local along, lateral = rel:Dot(look), math.abs(rel:Dot(right))
			if along >= -1 and along <= C.length and lateral <= C.halfWidth then
				EnemyService.damage(e, C.damage * Mods.get().chargeDmg, h.player.UserId, "mount", r.Position)
				EnemyService.applySlow(e, C.slowPct, C.slowSeconds)
				hits += 1
			end
		end
	end
	Telemetry.count("horseCharges")
	Telemetry.contrib(h.player.UserId, "chargeHits", hits)
	remotes.Fx:FireClient(h.player, "charge", look * C.dash)
end

function Hero.request(p, d)
	if H.disabled[d.type] then return end -- parked skills (see Config.HERO.disabled)
	local h = Hero.heroes[p.UserId]
	local now = os.clock()
	if not h or h.defeatedUntil > now or now < h.suspectUntil then return end
	local act = actions[d.type]
	local r = root(p)
	if act and r then
		local cd0 = h.cd[d.type]
		act(h, r, now)
		if cd0 ~= nil and h.cd[d.type] ~= cd0 then Telemetry.count("heroUse_" .. d.type) end -- ability really fired (cooldown started); mode/mount have own counters
	end
end

function Hero.tick(dt: number)
	local now = os.clock()
	if H.autoAttack then -- auto attack: nearest enemy in range, any direction, on foot only
		for _, h in Hero.heroes do
			local p = h.player
			local r = root(p)
			if r and (h.mode == "Mobile" or h.mode == "Wall") and h.defeatedUntil <= now and now >= h.suspectUntil and now >= h.cd.attack and not p:GetAttribute("Mounted") then
				local w = weapon(h)
				local t = nearestInFront(r, H.attack.range * w.range, -1)
				if t then
					h.cd.attack = now + H.attack.cd * w.cd * Mods.get().heroCd
					EnemyService.damage(t, H.attack.damage * w.dmg * dmgMult(h), p.UserId, "hero", r.Position)
					remotes.Fx:FireAllClients("shot", r.Position + Vector3.new(0, 1, 0), t.pos + Vector3.new(0, 2, 0), Color3.new(1, 1, 1), 0)
				end
			end
		end
	end
	for uid, h in Hero.heroes do
		local p = h.player
		local r = root(p)
		if h.defeatedUntil > 0 and now >= h.defeatedUntil then
			h.defeatedUntil = 0
			h.hp = h.maxHp
			p:SetAttribute("Defeated", false)
			if r then placeSafe(p, h) end
			setMove(p, 16, 7.2)
		end
		if h.mode == "Switching" and now >= h.switchAt then
			local ratio = h.hp / h.maxHp
			h.mode = h.switchTo
			if h.mode == "Wall" and r then
				h.maxHp, h.hp = H.maxHpWall * hpMult(h), H.maxHpWall * hpMult(h) * ratio
				Hero.wallCdEnd = serverNow() + H.mode.wallTeamCd -- shared team cooldown
				local b = Instance.new("Part")
				b.Name, b.Size, b.Color, b.Anchored, b.Material = "HeroWall", Vector3.new(7, 6, 1.5), Color3.fromRGB(150, 150, 170), true, Enum.Material.Metal
				b.CFrame = r.CFrame * CFrame.new(0, 0, -3)
				b.CanCollide = false
				b.Parent = workspace
				h.barrier = b
				setMove(p, 0, 0)
			else
				leaveWall(h)
			end
		end
		if r and r.Position.Y < FALL_Y then
			placeSafe(p, h)
			Telemetry.event("fallRescue", { uid = uid })
		end
		if r then
			-- speed validation (client owns movement): flag teleports/speed hacks, refuse actions briefly
			if h.lastPos and now > h.lastT then
				local d = r.Position - h.lastPos
				local v = Vector3.new(d.X, 0, d.Z).Magnitude / (now - h.lastT) -- horizontal only: falling/jumping is not a speed hack
				if v > H.maxSpeed * (if h.mounted then mountSpeed(h) else 1) and h.defeatedUntil == 0 then
					h.suspectUntil = now + 2
					Telemetry.event("suspectMove", { uid = uid, v = math.round(v) })
				end
			end
			h.lastPos, h.lastT = r.Position, now
		end
		-- Inspire aura: towers near a standing hero fire faster (refreshed every hero tick, expires on its own)
		if V.enabled and r and h.defeatedUntil == 0 and not h.mounted then
			local pct = V.auraBase + V.auraPerLevel * (h.valorLv - 1)
			for _, t in TowerService.towers do
				if (t.pos - flat(r.Position)).Magnitude <= V.auraRadius then
					if now >= (t.inspireUntil or 0) or pct > (t.inspirePct or 0) then t.inspirePct = pct end
					t.inspireUntil = now + 0.5
				end
			end
		end
		-- replicate state to the owner's HUD
		p:SetAttribute("ValorLv", if V.enabled then h.valorLv else nil)
		p:SetAttribute("Valor", if V.enabled then h.valor else nil)
		p:SetAttribute("ValorNext", if V.enabled then V.levels[h.valorLv + 1] else nil)
		p:SetAttribute("AuraRadius", if V.enabled and h.defeatedUntil == 0 and not h.mounted then V.auraRadius else 0)
		p:SetAttribute("Mode", h.mode)
		p:SetAttribute("Mounted", h.mounted)
		p:SetAttribute("Hp", math.round(h.hp))
		p:SetAttribute("MaxHp", h.maxHp)
		p:SetAttribute("MountHp", math.round(h.mountHp))
		p:SetAttribute("MountMax", mountMax(h))
		local off = serverNow() - now -- convert os.clock deadlines to server time
		p:SetAttribute("CdAttack", h.cd.attack + off)
		p:SetAttribute("CdBash", h.cd.bash + off)
		p:SetAttribute("CdCry", h.cd.cry + off)
		p:SetAttribute("CdMode", math.max(h.cd.mode + off, Hero.wallCdEnd * (if h.mode == "Mobile" then 1 else 0)))
		p:SetAttribute("CdCharge", h.cd.charge + off)
		p:SetAttribute("CdMount", h.mountReadyAt + off)
	end
end

--- Any enemy death: heroes standing within V.radius gain valor (kill credit not needed: holding the busy spot is the point).
function Hero.onKill(pos: Vector3)
	if not V.enabled then return end
	for _, h in Hero.heroes do
		local r = root(h.player)
		if r and h.defeatedUntil == 0 and (flat(r.Position) - flat(pos)).Magnitude <= V.radius then
			h.valor += 1
			local lv = Config.valorLevel(h.valor)
			if lv > h.valorLv then
				local ratio = h.hp / h.maxHp
				h.valorLv = lv
				h.maxHp = (if h.mode == "Wall" then H.maxHpWall else H.maxHpMobile) * hpMult(h)
				h.hp = math.min(h.maxHp, h.maxHp * ratio + h.maxHp * 0.25) -- level up also heals a quarter
				Telemetry.count("valorUp")
				Telemetry.note("valor", { lv = lv, uid = h.player.UserId })
				remotes.Fx:FireAllClients("pop", r.Position, `VALOR {lv}!`, Color3.fromRGB(255, 225, 120), 10)
				remotes.Fx:FireClient(h.player, "toast", `Valor level {lv}: hero +{math.round(V.dmgPerLevel * (lv - 1) * 100)}% damage, towers near you fire {math.round((V.auraBase + V.auraPerLevel * (lv - 1)) * 100)}% faster`)
			end
		end
	end
end

--- After a draft changes max HP: rescale each hero keeping its health ratio.
function Hero.refreshHp()
	for _, h in Hero.heroes do
		local ratio = h.hp / h.maxHp
		h.maxHp = (if h.mode == "Wall" then H.maxHpWall else H.maxHpMobile) * hpMult(h)
		h.hp = h.maxHp * ratio
	end
end

function Hero.reset()
	Hero.wallCdEnd = 0
	Hero.saved = {}
	for _, h in Hero.heroes do
		if h.barrier then h.barrier:Destroy() end
		if h.horse then h.horse:Destroy() end
		local p = h.player
		Hero.heroes[p.UserId] = newHero(p)
		p:SetAttribute("Defeated", false)
		setMove(p, 16, 7.2)
	end
end

function Hero.init(r)
	remotes = r
	local function add(p)
		Hero.heroes[p.UserId] = newHero(p)
		task.spawn(function() -- the profile (and its Stable tack) may load after the hero exists: size the horse once it does
			for _ = 1, 80 do if Profile.loaded[p.UserId] then break end; task.wait(0.25) end
			local h = Hero.heroes[p.UserId]
			if h and not h.mounted and Profile.loaded[p.UserId] then h.mountHp = mountMax(h) end
		end)
		local sv = Hero.saved[p.UserId] -- rejoin within the slot window: cooldowns, valor, HP ratio and defeat timer carry over
		Hero.saved[p.UserId] = nil -- (HP is kept so leaving and rejoining is never a free heal); mode resets to Mobile, horse despawned
		if sv and os.clock() < sv.expires then
			local h = Hero.heroes[p.UserId]
			h.cd, h.mountReadyAt = sv.cd, sv.mountReadyAt
			h.valor, h.valorLv, h.defeatedUntil = sv.valor or 0, sv.valorLv or 1, sv.defeatedUntil or 0
			h.maxHp = H.maxHpMobile * hpMult(h)
			h.hp = h.maxHp * math.clamp(sv.hpRatio or 1, 0, 1)
		end
		p.CharacterAdded:Connect(function(c)
			local h = Hero.heroes[p.UserId]
			if h then h.lastPos = nil end
			if c:WaitForChild("HumanoidRootPart", 5) then
				task.defer(placeSafe, p, Hero.heroes[p.UserId])
			end
		end)
	end
	Players.PlayerAdded:Connect(add)
	for _, p in Players:GetPlayers() do add(p) end
	Players.PlayerRemoving:Connect(function(p)
		local h = Hero.heroes[p.UserId]
		if h then
			Hero.saved[p.UserId] = { cd = h.cd, mountReadyAt = h.mountReadyAt, expires = os.clock() + Config.REJOIN.seconds,
				hpRatio = if h.maxHp > 0 then h.hp / h.maxHp else 1, valor = h.valor, valorLv = h.valorLv, defeatedUntil = h.defeatedUntil }
			if h.barrier then h.barrier:Destroy() end
			if h.horse then h.horse:Destroy() end
			Hero.heroes[p.UserId] = nil
		end
	end)
	EnemyService.contact = Hero.contact
end
return Hero
