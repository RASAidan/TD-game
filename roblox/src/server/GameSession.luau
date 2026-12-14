--!strict
--[[
	GameSession.luau — runs one shared co-op night on this server.

	  * owns the Sim and the WorldView
	  * steps the sim at 20 ticks/s x game speed (fixed step, from Heartbeat)
	  * feeds every player's avatar position into their hero
	  * validates player actions coming from the client (never trust the client!)
	  * sends a HUD snapshot to each player ~5 times a second, plus toasts for events

	Debug tip: set DEBUG = true to print every action and sim event in the Output window.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Lanternfall")
local Colors = require(Shared:WaitForChild("Colors"))
local Config = require(Shared:WaitForChild("Config"))
local Fixed = require(Shared:WaitForChild("Fixed"))
local Net = require(Shared:WaitForChild("Net"))
local Sim = require(Shared:WaitForChild("Sim"))

local Monetization = require(script.Parent:WaitForChild("Monetization"))
local WorldView = require(script.Parent:WaitForChild("WorldView"))

local DEBUG = false
local TICK_DT = 1 / Fixed.TICK_RATE
local MAX_STEPS_PER_FRAME = 12

local GameSession = {}

local remotes: Net.Remotes
local sim: Sim.Sim
local view: WorldView.WorldView
local speed = 1
local accumulator = 0
local stateTimer = 0
local vipPaid: { [number]: boolean } = {} -- VIP night bonus already paid this night, by userId
local actionBudget: { [number]: { count: number, t: number } } = {}

-- ============================================================ helpers

local function toast(text: string, colorHex: string?, player: Player?)
	if player then
		remotes.Toast:FireClient(player, text, colorHex)
	else
		remotes.Toast:FireAllClients(text, colorHex)
	end
end

local function isInt(v: any): boolean
	return type(v) == "number" and v == v and v == math.floor(v) and math.abs(v) < 1e6
end

--- Pays the VIP bonus once per player per night.
local function payVip(player: Player)
	if Monetization.owns(player, "vip") and not vipPaid[player.UserId] and not sim:isOver() then
		vipPaid[player.UserId] = true
		sim:grantGold(Config.VIP_NIGHT_GOLD)
		toast(`{player.DisplayName}'s Lantern VIP: +{Config.VIP_NIGHT_GOLD} gold`, "#FFD35C")
	end
end

-- ============================================================ night lifecycle

function GameSession.newNight()
	if view then
		view:destroy()
	end
	sim = Sim.new(Random.new():NextInteger(1, 2 ^ 31 - 1))
	view = WorldView.new(sim)
	speed = 1
	accumulator = 0
	table.clear(vipPaid)
	for _, p in Players:GetPlayers() do
		sim:addHero(p.UserId)
		payVip(p)
	end
	if DEBUG then
		print(`[Lanternfall] New night, seed {sim.seed}`)
	end
	toast(`A new night falls on {sim.map.name}. Build before the fog arrives!`, "#BFD4FF")
end

-- ============================================================ heroes (player avatars)

local function heroStartPosition(): Vector3
	-- Open ground next to the village gate.
	local m = sim.map
	local ex, ey = m.exit % m.width, m.exit // m.width
	return WorldView.toWorld(sim, Fixed.tileCenter(ex - 1), Fixed.tileCenter(ey - 1), 4)
end

local function onCharacter(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	local root = character:WaitForChild("HumanoidRootPart") :: BasePart
	humanoid.WalkSpeed = Config.HERO.walkSpeedStuds
	-- The Keeper's lantern: real light so the player can see the fog lift around them.
	local lantern = Instance.new("PointLight")
	lantern.Name = "KeeperLantern"
	lantern.Color = Color3.fromHex("#FFD35C")
	lantern.Brightness = 3
	lantern.Shadows = false
	lantern.Range = Config.HERO.light / Fixed.TILE * Config.TILE_STUDS + 6
	lantern.Parent = root
	task.defer(function()
		character:PivotTo(CFrame.new(heroStartPosition()))
	end)
end

--- Copies every avatar's position into its hero before each sim step.
local function syncHeroes()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local active = root ~= nil and humanoid ~= nil and humanoid.Health > 0 and WorldView.onBoard(sim, root.Position)
		if root and active then
			local x, y = WorldView.toUnits(sim, root.Position)
			sim:setHeroPosition(player.UserId, x, y, true)
		else
			sim:setHeroPosition(player.UserId, 0, 0, false)
		end
	end
end

-- ============================================================ actions from clients

local function rateLimited(player: Player): boolean
	local now = os.clock()
	local b = actionBudget[player.UserId]
	if not b or now - b.t >= 1 then
		actionBudget[player.UserId] = { count = 1, t = now }
		return false
	end
	b.count += 1
	return b.count > Config.MAX_ACTIONS_PER_SECOND
end

--- Turns an untrusted client table into a typed Sim.Action, or nil if malformed.
local function parseAction(raw: any): Sim.Action?
	if type(raw) ~= "table" or type(raw.type) ~= "string" then
		return nil
	end
	local t = raw.type
	if t == "build" and type(raw.kind) == "string" and isInt(raw.x) and isInt(raw.y) then
		return { type = "build", kind = raw.kind, x = raw.x, y = raw.y }
	elseif (t == "upgrade" or t == "sell") and isInt(raw.towerId) then
		return { type = t, towerId = raw.towerId } :: any
	elseif t == "setTargeting" and isInt(raw.towerId) and type(raw.mode) == "string" then
		return { type = "setTargeting", towerId = raw.towerId, mode = raw.mode }
	elseif t == "hireKeeper" or t == "callWave" then
		return { type = t } :: any
	elseif t == "pick" and isInt(raw.index) then
		return { type = "pick", index = raw.index }
	end
	return nil
end

local function onAction(player: Player, raw: any)
	if rateLimited(player) then
		return
	end
	if DEBUG then
		print(`[Lanternfall] {player.Name} action`, raw)
	end
	-- Session-level actions (not part of the sim rules).
	if type(raw) == "table" and raw.type == "setSpeed" then
		local want = raw.speed
		if not table.find(Config.SPEEDS, want) then
			return
		end
		if want == 3 and not Monetization.owns(player, "swift") then
			toast("3x speed needs the Swift Night pass", "#FF5A4E", player)
			-- Wrap back to 1x so the cycle button never gets stuck at 2x.
			speed = 1
			return
		end
		speed = want
		toast(`{player.DisplayName} set speed to {speed}x`)
		return
	elseif type(raw) == "table" and raw.type == "restart" then
		if sim:isOver() then
			GameSession.newNight()
		end
		return
	end

	local action = parseAction(raw)
	if not action then
		return
	end
	local ok, err = sim:apply(action)
	if not ok and err then
		toast(err, "#FF5A4E", player)
	end
	view:onTick() -- show builds/sells immediately, even mid-tick
end

-- ============================================================ sim events -> toasts

local function handleEvents()
	local events = sim:drainEvents()
	view:onEvents(events)
	for _, ev in events do
		if DEBUG and ev.type ~= "kill" and ev.type ~= "mix" then
			print("[Lanternfall] event", ev)
		end
		if ev.type == "waveStart" then
			local def = sim.waves[ev.wave :: number]
			toast(`Wave {ev.wave}/{#sim.waves}: {def.theme}`, "#BFD4FF")
			if ev.wave == Config.DEEP_FOG_FROM_WAVE then
				toast("Deep fog! Every light shrinks by one tile.", "#6E86C4")
			end
		elseif ev.type == "waveEnd" then
			toast(`Wave {ev.wave} cleared: +{ev.bonus} bonus, +{ev.interest} oil, +{ev.keepers} keepers`, "#FFD35C")
		elseif ev.type == "leak" then
			toast(`A {ev.kind} reached the gate! -{ev.lives} lives`, "#FF5A4E")
		elseif ev.type == "boss" then
			toast(`{Config.ENEMIES[ev.kind :: string].name} approaches!`, "#FF5A4E")
		elseif ev.type == "pickReady" then
			toast("Choose a new light or boon!", "#FFD35C")
		elseif ev.type == "won" then
			toast("Dawn! The village is safe.", "#5BC83A")
		elseif ev.type == "lost" then
			toast("The fog took the gate...", "#FF5A4E")
		end
	end
end

-- ============================================================ HUD snapshot

local function snapshot(player: Player): { [string]: any }
	local towers = {}
	for _, t in sim.towers do
		table.insert(towers, {
			id = t.id,
			kind = t.kind,
			tx = t.tx,
			ty = t.ty,
			level = t.level,
			targeting = t.targeting,
			upgradeCost = sim:upgradeCost(t),
			sellValue = sim:sellValue(t),
			range = sim:towerRange(t),
		})
	end
	local picks = {}
	for _, opt in sim.pickOptions do
		if opt.kind == "color" then
			local tk = Config.TOWER_FOR_COLOR[opt.color]
			table.insert(picks, { title = `Unlock {Colors.NAMES[opt.color]} light`, text = `{Config.TOWERS[tk].name}: {Config.TOWERS[tk].blurb}`, color = opt.color })
		else
			local b = Config.BOONS[opt.boon]
			table.insert(picks, { title = b.name, text = b.text })
		end
	end
	local costs = {}
	for _, k in Config.TOWER_ORDER do
		costs[k] = sim:buildCost(k)
	end
	local canCall, callReason = sim:canCallWave()
	local upcoming = sim:upcomingWave()
	local nextWave = sim.waves[sim.wave + 1]
	return {
		phase = sim.phase,
		wave = sim.wave,
		totalWaves = #sim.waves,
		theme = if upcoming then upcoming.theme else "",
		nextTheme = if nextWave then nextWave.theme else nil,
		gold = sim.gold,
		lives = sim.lives,
		kills = sim.kills,
		keepers = sim.keepers,
		interest = sim:interestPreview(),
		buildSecs = math.ceil(sim.buildTicksLeft / Fixed.TICK_RATE),
		callBonus = if sim.phase == "build" then (sim.buildTicksLeft // Fixed.TICK_RATE) * Config.CALL_EARLY_GOLD_PER_SEC else 0,
		canCall = canCall,
		callReason = callReason,
		enemiesLeft = sim:enemiesLeft(),
		deepFog = sim:deepFog(),
		speed = speed,
		colors = sim.colors,
		costs = costs,
		towers = towers,
		picks = picks,
		owned = Monetization.ownedKeys(player),
	}
end

local function sendState()
	for _, p in Players:GetPlayers() do
		remotes.State:FireClient(p, snapshot(p))
	end
end

-- ============================================================ main loop

local function heartbeat(dt: number)
	if #Players:GetPlayers() == 0 then
		return
	end
	accumulator += dt * speed
	local steps = 0
	while accumulator >= TICK_DT and steps < MAX_STEPS_PER_FRAME do
		syncHeroes()
		sim:step()
		handleEvents()
		view:onTick()
		accumulator -= TICK_DT
		steps += 1
	end
	if steps == MAX_STEPS_PER_FRAME then
		accumulator = 0 -- server is behind; drop time rather than spiral
	end
	view:render(accumulator / TICK_DT)

	stateTimer += dt
	if stateTimer >= Config.STATE_SEND_INTERVAL then
		stateTimer = 0
		sendState()
	end
end

-- ============================================================ start

function GameSession.start()
	remotes = Net.get()

	Monetization.onProduct = function(player: Player, key: string): boolean
		if sim:isOver() then
			return false
		end
		if key == "oilFlask" then
			sim:grantGold(Config.OIL_FLASK_GOLD)
			toast(`{player.DisplayName} bought an Oil Flask: +{Config.OIL_FLASK_GOLD} gold`, "#FFD35C")
			return true
		elseif key == "secondGate" then
			sim:grantLives(Config.SECOND_GATE_LIVES)
			toast(`{player.DisplayName} raised a Second Gate: +{Config.SECOND_GATE_LIVES} lives`, "#5BC83A")
			return true
		end
		return false
	end
	Monetization.onPass = function(player: Player, key: string)
		if key == "vip" then
			payVip(player)
		end
		toast("Pass unlocked! Thank you.", "#5BC83A", player)
	end
	Monetization.init()

	GameSession.newNight()

	local function onPlayer(player: Player)
		sim:addHero(player.UserId)
		player.CharacterAdded:Connect(function(c)
			onCharacter(player, c)
		end)
		if player.Character then
			onCharacter(player, player.Character)
		end
		task.spawn(Monetization.loadPlayer, player)
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, p in Players:GetPlayers() do
		onPlayer(p)
	end
	Players.PlayerRemoving:Connect(function(player)
		sim:removeHero(player.UserId)
		Monetization.unloadPlayer(player)
		actionBudget[player.UserId] = nil
	end)

	remotes.Action.OnServerEvent:Connect(onAction)
	remotes.Shop.OnServerEvent:Connect(function(player: Player, key: any)
		if type(key) == "string" then
			Monetization.prompt(player, key)
		end
	end)

	RunService.Heartbeat:Connect(heartbeat)
	print("[Lanternfall] Server started")
end

return GameSession
