--!nonstrict
-- Hero: Mobile / Wall modes, basic attack, Shield Bash, War Cry, War Horse (separate HP). Server decides every outcome.
-- Character movement is client-owned (Roblox default); we validate speed and range, never damage claims.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.V1.Config)
local Route = require(RS.V1.Route)
local EnemyService = require(script.Parent.EnemyService)
local TowerService = require(script.Parent.TowerService)
local Telemetry = require(script.Parent.Telemetry)
local Mods = require(script.Parent.Modifiers)

local H, MT = Config.HERO, Config.MOUNT.horse
local Hero = { saved = {}, heroes = {}, wallCdEnd = 0, defeats = 0 }
local remotes

local function serverNow() return workspace:GetServerTimeNow() end

local function newHero(p)
	return { player = p, mode = "Mobile", hp = H.maxHpMobile * Mods.get().heroHp, maxHp = H.maxHpMobile * Mods.get().heroHp, defeatedUntil = 0,
		mounted = false, mountHp = MT.hp, mountReadyAt = 0, barrier = nil, horse = nil, switchTo = nil, switchAt = 0,
		cd = { attack = 0, bash = 0, cry = 0, mode = 0, charge = 0 }, lastPos = nil, lastT = 0, suspectUntil = 0 }
end

local function root(p)
	local c = p.Character
	return c and c:FindFirstChild("HumanoidRootPart"), c and c:FindFirstChildOfClass("Humanoid")
end

local function setMove(p, walk: number, jump: number)
	local _, hum = root(p)
	if hum then hum.WalkSpeed, hum.JumpHeight = walk, jump end
end

local function baseWalk(h) return 16 * (if h.mounted then MT.speedMult else 1) end

local function dismount(h)
	if not h.mounted then return end
	h.mounted = false
	if h.horse then h.horse:Destroy(); h.horse = nil end
	setMove(h.player, baseWalk(h), 7.2)
end

local function leaveWall(h)
	if h.barrier then h.barrier:Destroy(); h.barrier = nil end
	h.maxHp = H.maxHpMobile * Mods.get().heroHp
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
	if now < e.blockedUntil then
		-- keep damaging whoever is holding it
	end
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
					if h.mode == "Wall" then Telemetry.contrib(h.player.UserId, "wallSeconds", dt) end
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
	local t = nearestInFront(r, H.attack.range, H.attack.cone)
	h.cd.attack = now + H.attack.cd * Mods.get().heroCd
	if t then
		EnemyService.damage(t, H.attack.damage, h.player.UserId, "hero", r.Position)
		remotes.Fx:FireAllClients("shot", r.Position + Vector3.new(0, 1, 0), t.pos + Vector3.new(0, 2, 0), Color3.new(1, 1, 1), 0)
	end
end

function actions.bash(h, r, now)
	if now < h.cd.bash or h.mode == "Switching" then return end
	h.cd.bash = now + H.bash.cd * Mods.get().heroCd
	local look = flat(r.CFrame.LookVector).Unit
	local n = 0
	for _, e in EnemyService.active do
		if not e.dead then
			local rel = flat(e.pos) - flat(r.Position)
			if rel.Magnitude <= H.bash.range and (rel.Magnitude < 0.5 or rel.Unit:Dot(look) >= 0.3) then
				EnemyService.damage(e, H.bash.damage, h.player.UserId, "hero", r.Position)
				if EnemyService.stun(e, H.bash.stun) then n += 1 end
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
	if h.mountHp <= 0 then h.mountHp = MT.hp end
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
	Telemetry.contrib(h.player.UserId, "chargeHits", hits)
	remotes.Fx:FireClient(h.player, "charge", look * C.dash)
end

function Hero.request(p, d)
	local h = Hero.heroes[p.UserId]
	local now = os.clock()
	if not h or h.defeatedUntil > now or now < h.suspectUntil then return end
	local act = actions[d.type]
	local r = root(p)
	if act and r then act(h, r, now) end
end

function Hero.tick(dt: number)
	local now = os.clock()
	for uid, h in Hero.heroes do
		local p = h.player
		local r = root(p)
		if h.defeatedUntil > 0 and now >= h.defeatedUntil then
			h.defeatedUntil = 0
			h.hp = h.maxHp
			p:SetAttribute("Defeated", false)
			if r then p.Character:PivotTo(CFrame.new(Config.SPAWN_POINT)) end
			setMove(p, 16, 7.2)
		end
		if h.mode == "Switching" and now >= h.switchAt then
			local ratio = h.hp / h.maxHp
			h.mode = h.switchTo
			if h.mode == "Wall" and r then
				h.maxHp, h.hp = H.maxHpWall * Mods.get().heroHp, H.maxHpWall * Mods.get().heroHp * ratio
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
		if r then
			-- speed validation (client owns movement): flag teleports/speed hacks, refuse actions briefly
			if h.lastPos and now > h.lastT then
				local v = (r.Position - h.lastPos).Magnitude / (now - h.lastT)
				if v > H.maxSpeed * (if h.mounted then MT.speedMult else 1) and h.defeatedUntil == 0 then
					h.suspectUntil = now + 2
					Telemetry.event("suspectMove", { uid = uid, v = math.round(v) })
				end
			end
			h.lastPos, h.lastT = r.Position, now
		end
		-- replicate state to the owner's HUD
		p:SetAttribute("Mode", h.mode)
		p:SetAttribute("Mounted", h.mounted)
		p:SetAttribute("Hp", math.round(h.hp))
		p:SetAttribute("MaxHp", h.maxHp)
		p:SetAttribute("MountHp", math.round(h.mountHp))
		p:SetAttribute("MountMax", MT.hp)
		local off = serverNow() - now -- convert os.clock deadlines to server time
		p:SetAttribute("CdAttack", h.cd.attack + off)
		p:SetAttribute("CdBash", h.cd.bash + off)
		p:SetAttribute("CdCry", h.cd.cry + off)
		p:SetAttribute("CdMode", math.max(h.cd.mode + off, Hero.wallCdEnd * (if h.mode == "Mobile" then 1 else 0)))
		p:SetAttribute("CdCharge", h.cd.charge + off)
		p:SetAttribute("CdMount", h.mountReadyAt + off)
	end
end

--- After a draft changes max HP: rescale each hero keeping its health ratio.
function Hero.refreshHp()
	for _, h in Hero.heroes do
		local ratio = h.hp / h.maxHp
		h.maxHp = (if h.mode == "Wall" then H.maxHpWall else H.maxHpMobile) * Mods.get().heroHp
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
		local sv = Hero.saved[p.UserId] -- rejoin within the slot window: cooldowns carry over (absolute timestamps), HP/mount reset
		Hero.saved[p.UserId] = nil
		if sv and os.clock() < sv.expires then
			local h = Hero.heroes[p.UserId]
			h.cd, h.mountReadyAt = sv.cd, sv.mountReadyAt
		end
		p.CharacterAdded:Connect(function() local h = Hero.heroes[p.UserId]; if h then h.lastPos = nil end end)
	end
	Players.PlayerAdded:Connect(add)
	for _, p in Players:GetPlayers() do add(p) end
	Players.PlayerRemoving:Connect(function(p)
		local h = Hero.heroes[p.UserId]
		if h then
			Hero.saved[p.UserId] = { cd = h.cd, mountReadyAt = h.mountReadyAt, expires = os.clock() + Config.REJOIN.seconds }
			if h.barrier then h.barrier:Destroy() end
			if h.horse then h.horse:Destroy() end
			Hero.heroes[p.UserId] = nil
		end
	end)
	EnemyService.contact = Hero.contact
end
return Hero
