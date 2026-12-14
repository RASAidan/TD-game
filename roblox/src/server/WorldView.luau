--!strict
--[[
	WorldView.luau — draws the Sim into Workspace (server side, so every player sees the same).

	It only READS the sim. Layout under Workspace:
	  Lanternfall/
	    Board/    one Part per tile (attributes TX, TY), rocks, walls, spawn portal, village gate
	    Towers/   one Model per tower (every part has attributes TowerId, TX, TY)
	    Enemies/  one ball per creature, named by uid, with an hp bar
	    Beams/    neon beam parts for towers and heroes
	    Fx/       short-lived effects

	Coordinates: the board is centred on the world origin, ground top at Y = 0.
	Sim units -> studs: studs = units / 1024 * Config.TILE_STUDS.
]]

local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Lanternfall")
local Colors = require(Shared:WaitForChild("Colors"))
local Config = require(Shared:WaitForChild("Config"))
local Fixed = require(Shared:WaitForChild("Fixed"))
local Map = require(Shared:WaitForChild("Map"))
local Sim = require(Shared:WaitForChild("Sim"))
local Theme = require(Shared:WaitForChild("Theme"))

local S = Config.TILE_STUDS
local TILE = Fixed.TILE
local ENEMY_Y = 2.2 -- creature centre height above the ground
local BEAM_Y = 7 -- tower crystal height

local WorldView = {}
WorldView.__index = WorldView

type EnemyVisual = { part: Part, fill: Frame, lastHp: number, seen: boolean }
type TowerVisual = { model: Model, crystal: Part, light: PointLight, level: number, beam: Part }

type Fields = {
	sim: Sim.Sim,
	root: Folder,
	board: Folder,
	towersFolder: Folder,
	enemiesFolder: Folder,
	beamsFolder: Folder,
	fxFolder: Folder,
	tileParts: { [number]: Part },
	tileKey: { [number]: number },
	towerVisuals: { [number]: TowerVisual },
	enemyVisuals: { [number]: EnemyVisual },
	heroBeams: { [number]: Part },
	deepFogShown: boolean?,
}

export type WorldView = typeof(setmetatable({} :: Fields, WorldView))

-- ============================================================ coordinates

local function boardSize(sim: Sim.Sim): (number, number)
	return sim.map.width * S, sim.map.height * S
end

--- Sim units -> world position (Y given).
function WorldView.toWorld(sim: Sim.Sim, x: number, y: number, height: number): Vector3
	local w, h = boardSize(sim)
	return Vector3.new(x / TILE * S - w / 2, height, y / TILE * S - h / 2)
end

--- World position -> sim units (x, y). Used for hero avatars.
function WorldView.toUnits(sim: Sim.Sim, pos: Vector3): (number, number)
	local w, h = boardSize(sim)
	return (pos.X + w / 2) / S * TILE, (pos.Z + h / 2) / S * TILE
end

--- True if a world position is over the board.
function WorldView.onBoard(sim: Sim.Sim, pos: Vector3): boolean
	local w, h = boardSize(sim)
	return math.abs(pos.X) < w / 2 and math.abs(pos.Z) < h / 2
end

local function tileWorld(sim: Sim.Sim, tx: number, ty: number, height: number): Vector3
	return WorldView.toWorld(sim, Fixed.tileCenter(tx), Fixed.tileCenter(ty), height)
end

-- ============================================================ helpers

local function part(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		(p :: any)[k] = v
	end
	return p
end

local function folder(name: string, parent: Instance): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

-- ============================================================ setup

function WorldView.new(sim: Sim.Sim): WorldView
	local old = workspace:FindFirstChild("Lanternfall")
	if old then
		old:Destroy()
	end
	local root = folder("Lanternfall", workspace)
	local self = setmetatable({
		sim = sim,
		root = root,
		board = folder("Board", root),
		towersFolder = folder("Towers", root),
		enemiesFolder = folder("Enemies", root),
		beamsFolder = folder("Beams", root),
		fxFolder = folder("Fx", root),
		tileParts = {},
		tileKey = {},
		towerVisuals = {},
		enemyVisuals = {},
		heroBeams = {},
		deepFogShown = nil,
	} :: Fields, WorldView)
	self:setupLighting()
	self:buildBoard()
	return self
end

--[[
	Look: warm lantern light against cool blue fog (design/art-direction.md).
	  * Twilight sky + raised blue ambient, so the whole board stays readable on phones.
	  * Lit tiles are bright and warm (tile colour), fog tiles are blue (tile colour).
	  * Towers / hero lanterns / village gate use PointLights without shadows (cheap on mobile).
	  * Bloom makes Neon crystals and beams glow; ColorCorrection adds a slight cool grade.
	Lighting.Technology can't be set from a script: the place file sets it to Future.
]]
function WorldView.setupLighting(self: WorldView)
	Lighting.ClockTime = 19.6 -- just after sunset: blue sky, not pitch black
	Lighting.GeographicLatitude = 30
	Lighting.Brightness = 1.2
	Lighting.Ambient = Color3.fromRGB(78, 88, 130)
	Lighting.OutdoorAmbient = Color3.fromRGB(96, 110, 160)
	Lighting.EnvironmentDiffuseScale = 0.4
	Lighting.EnvironmentSpecularScale = 0.3
	Lighting.ExposureCompensation = 0.15
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = 0.4

	local function effect(className: string, name: string): any
		local e = Lighting:FindFirstChild(name) or Lighting:FindFirstChildOfClass(className)
		if not e then
			e = Instance.new(className)
			e.Name = name
			e.Parent = Lighting
		end
		return e
	end

	local atmo = effect("Atmosphere", "LanternfallAtmosphere")
	atmo.Density = 0.28
	atmo.Offset = 0.1
	atmo.Color = Theme.fog.light
	atmo.Decay = Theme.fog.mid
	atmo.Glare = 0
	atmo.Haze = 1.2

	local bloom = effect("BloomEffect", "LanternfallBloom")
	bloom.Intensity = 0.7
	bloom.Size = 28
	bloom.Threshold = 1.4

	local cc = effect("ColorCorrectionEffect", "LanternfallGrade")
	cc.Brightness = 0.02
	cc.Contrast = 0.12
	cc.Saturation = 0.2
	cc.TintColor = Color3.fromRGB(236, 240, 255)
end

function WorldView.buildBoard(self: WorldView)
	local sim = self.sim
	local m = sim.map
	local w, h = boardSize(sim)

	for ty = 0, m.height - 1 do
		for tx = 0, m.width - 1 do
			local i = ty * m.width + tx
			local kind = m.tiles[i]
			local tile = part({
				Name = `Tile_{tx}_{ty}`,
				Size = Vector3.new(S, 1, S),
				Position = tileWorld(sim, tx, ty, -0.5),
				Material = if kind == Map.Tile.Path then Enum.Material.Sand else Enum.Material.Grass,
				Color = Theme.ground.grassDark,
			})
			tile:SetAttribute("TX", tx)
			tile:SetAttribute("TY", ty)
			tile:SetAttribute("Buildable", kind == Map.Tile.Ground)
			tile.Parent = self.board
			self.tileParts[i] = tile
			self.tileKey[i] = -1

			if kind == Map.Tile.Rock then
				local rock = part({
					Name = "Rock",
					Shape = Enum.PartType.Ball,
					Size = Vector3.new(S * 0.8, S * 0.6, S * 0.8),
					Position = tileWorld(sim, tx, ty, 1.2),
					Material = Enum.Material.Slate,
					Color = Theme.ground.stone,
				})
				rock:SetAttribute("TX", tx)
				rock:SetAttribute("TY", ty)
				rock.Parent = self.board
			end
		end
	end

	-- Dark fog floor under and around the board, so the edge doesn't look like a cliff into nothing.
	part({
		Name = "FogFloor",
		Size = Vector3.new(w + 200, 1, h + 200),
		Position = Vector3.new(0, -2, 0),
		Material = Enum.Material.SmoothPlastic,
		Color = Theme.fog.deep,
		CanQuery = false,
	}).Parent = self.board

	-- Invisible walls keep heroes on the board.
	local wallH = 30
	local walls = {
		{ Vector3.new(w + 2, wallH, 1), Vector3.new(0, wallH / 2, -h / 2 - 0.5) },
		{ Vector3.new(w + 2, wallH, 1), Vector3.new(0, wallH / 2, h / 2 + 0.5) },
		{ Vector3.new(1, wallH, h + 2), Vector3.new(-w / 2 - 0.5, wallH / 2, 0) },
		{ Vector3.new(1, wallH, h + 2), Vector3.new(w / 2 + 0.5, wallH / 2, 0) },
	}
	for _, wall in walls do
		part({ Name = "Wall", Size = wall[1], Position = wall[2], Transparency = 1, CanQuery = false }).Parent = self.board
	end

	-- Spawn portal (where the fog creatures come from).
	local sx, sy = m.spawn % m.width, m.spawn // m.width
	part({
		Name = "SpawnPortal",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.6, S * 0.95, S * 0.95),
		CFrame = CFrame.new(tileWorld(sim, sx, sy, 0.3)) * CFrame.Angles(0, 0, math.rad(90)),
		Material = Enum.Material.Neon,
		Color = Theme.enemy.veiler,
		CanCollide = false,
		CanQuery = false,
	}).Parent = self.board

	-- Village gate = the main base. Creatures that reach it cost lives.
	local ex, ey = m.exit % m.width, m.exit // m.width
	local gate = Instance.new("Model")
	gate.Name = "VillageGate"
	local base = tileWorld(sim, ex, ey, 0)
	for _, dz in { -S * 0.4, S * 0.4 } do
		part({ Name = "Post", Size = Vector3.new(1.2, 8, 1.2), Position = base + Vector3.new(0, 4, dz), Material = Enum.Material.Wood, Color = Theme.ground.wood }).Parent = gate
	end
	part({ Name = "Roof", Size = Vector3.new(2.4, 1.4, S * 1.1), Position = base + Vector3.new(0, 8.4, 0), Material = Enum.Material.WoodPlanks, Color = Theme.ground.roof }).Parent = gate
	local lantern = part({ Name = "Lantern", Shape = Enum.PartType.Ball, Size = Vector3.new(1.4, 1.4, 1.4), Position = base + Vector3.new(0, 7, 0), Material = Enum.Material.Neon, Color = Theme.ui.gold, CanCollide = false })
	local pl = Instance.new("PointLight")
	pl.Range = 18
	pl.Brightness = 3
	pl.Color = Theme.ui.gold
	pl.Parent = lantern
	lantern.Parent = gate
	gate.Parent = self.board
end

--- Removes everything this view created.
function WorldView.destroy(self: WorldView)
	self.root:Destroy()
end

-- ============================================================ per tick

--- Call after every sim:step(): syncs tiles, towers, creatures and beams.
function WorldView.onTick(self: WorldView)
	self:syncTiles()
	self:syncTowers()
	self:syncEnemies()
	self:syncHeroBeams()
end

local function mixColor(mask: number): Color3?
	if mask == 0 then
		return nil
	end
	local mix = Colors.mixOf(mask)
	if mix ~= "none" then
		return Theme.mix[mix]
	end
	return Theme.light[mask]
end

function WorldView.syncTiles(self: WorldView)
	local sim = self.sim
	sim:ensureLight()
	local m = sim.map
	for i, tile in self.tileParts do
		local lit = sim.lightCount[i] > 0
		local mask = sim.beamMask[i]
		local key = (if lit then 8 else 0) + mask
		if key ~= self.tileKey[i] then
			self.tileKey[i] = key
			local isPath = m.tiles[i] == Map.Tile.Path
			local c = if isPath
				then (if lit then Theme.ground.pathLit else Theme.ground.pathDark)
				else (if lit then Theme.ground.grassLit else Theme.ground.grassDark)
			local tint = mixColor(mask)
			if tint then
				c = c:Lerp(tint, 0.55)
			end
			tile.Color = c
		end
	end
end

local function makeTowerModel(self: WorldView, t: Sim.Tower): TowerVisual
	local sim = self.sim
	local def = Config.TOWERS[t.kind]
	local color = Theme.light[def.color]
	local base = tileWorld(sim, t.tx, t.ty, 0)
	local model = Instance.new("Model")
	model.Name = `Tower_{t.id}`

	local plinth = part({ Name = "Plinth", Size = Vector3.new(S * 0.8, 1.6, S * 0.8), Position = base + Vector3.new(0, 0.8, 0), Material = Enum.Material.Cobblestone, Color = Theme.ground.stone })
	local pillar = part({ Name = "Pillar", Size = Vector3.new(1.6, 4.2, 1.6), Position = base + Vector3.new(0, 3.7, 0), Material = Enum.Material.Wood, Color = Theme.ground.wood })
	local crystal = part({
		Name = "Crystal",
		Size = Vector3.new(1.8, 2.4, 1.8),
		CFrame = CFrame.new(base + Vector3.new(0, BEAM_Y, 0)) * CFrame.Angles(0, math.rad(45), 0),
		Material = Enum.Material.Neon,
		Color = color,
		CanCollide = false,
	})
	local light = Instance.new("PointLight")
	light.Color = color
	light.Brightness = 2.2
	light.Shadows = false -- shadows from many lights are expensive on mobile
	light.Parent = crystal

	for _, p in { plinth, pillar, crystal } do
		p:SetAttribute("TowerId", t.id)
		p:SetAttribute("TX", t.tx)
		p:SetAttribute("TY", t.ty)
		p.Parent = model
	end
	model.PrimaryPart = plinth
	model.Parent = self.towersFolder

	local beam = part({ Name = `Beam_{t.id}`, Size = Vector3.new(0.35, 0.35, 1), Material = Enum.Material.Neon, Color = color, CanCollide = false, CanQuery = false, CanTouch = false, Transparency = 1 })
	beam.Parent = self.beamsFolder

	return { model = model, crystal = crystal, light = light, level = 0, beam = beam }
end

function WorldView.syncTowers(self: WorldView)
	local sim = self.sim
	local present: { [number]: boolean } = {}
	for _, t in sim.towers do
		present[t.id] = true
		local v = self.towerVisuals[t.id]
		if not v then
			v = makeTowerModel(self, t)
			self.towerVisuals[t.id] = v
		end
		if v.level ~= t.level then
			v.level = t.level
			local s = 1 + (t.level - 1) * 0.3
			v.crystal.Size = Vector3.new(1.8 * s, 2.4 * s, 1.8 * s)
			v.model:SetAttribute("Level", t.level)
		end
		v.light.Range = math.min(60, sim:lightRadius(t) / TILE * S + 4)

		-- Beam: a neon bar from the crystal to the target.
		local target = t.target
		if target and target.alive then
			local from = tileWorld(sim, t.tx, t.ty, BEAM_Y)
			local to = WorldView.toWorld(sim, target.x, target.y, ENEMY_Y)
			local len = (to - from).Magnitude
			v.beam.Size = Vector3.new(0.25 + 0.1 * t.level, 0.25 + 0.1 * t.level, len)
			v.beam.CFrame = CFrame.lookAt(from:Lerp(to, 0.5), to)
			v.beam.Transparency = 0.15
		else
			v.beam.Transparency = 1
		end
	end
	for id, v in self.towerVisuals do
		if not present[id] then
			v.model:Destroy()
			v.beam:Destroy()
			self.towerVisuals[id] = nil
		end
	end
end

local function makeEnemy(self: WorldView, e: Sim.Enemy): EnemyVisual
	local size = e.def.size * S
	local p = part({
		Name = `{e.kind}_{e.uid}`,
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(size, size, size),
		Material = if e.def.boss then Enum.Material.Slate else Enum.Material.SmoothPlastic,
		Color = Theme.enemy[e.kind] or Color3.new(1, 1, 1),
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	})
	-- Glowing eyes so creatures read in the dark.
	local eyes = Instance.new("PointLight")
	eyes.Range = size * 0.9
	eyes.Brightness = 0.8
	eyes.Color = Theme.fog.glow
	eyes.Parent = p

	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(40, 6)
	gui.StudsOffset = Vector3.new(0, size / 2 + 1, 0)
	gui.AlwaysOnTop = true
	gui.Parent = p
	local back = Instance.new("Frame")
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = Theme.ui.ink
	back.BorderSizePixel = 0
	back.Parent = gui
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = if e.def.boss then Theme.ui.warn else Theme.ui.go
	fill.BorderSizePixel = 0
	fill.Parent = back

	p.Position = WorldView.toWorld(self.sim, e.x, e.y, ENEMY_Y)
	p.Parent = self.enemiesFolder
	return { part = p, fill = fill, lastHp = -1, seen = true }
end

function WorldView.syncEnemies(self: WorldView)
	local present: { [number]: boolean } = {}
	for _, e in self.sim.enemies do
		if not e.alive then
			continue
		end
		present[e.uid] = true
		local v = self.enemyVisuals[e.uid]
		if not v then
			v = makeEnemy(self, e)
			self.enemyVisuals[e.uid] = v
		end
		if v.lastHp ~= e.hp then
			v.lastHp = e.hp
			v.fill.Size = UDim2.fromScale(math.clamp(e.hp / e.maxHp, 0, 1), 1)
		end
		if v.seen ~= e.seen then
			v.seen = e.seen
			-- Creatures hidden in fog are faint ghosts: the towers can't see them.
			v.part.Transparency = if e.seen then 0 else 0.45
		end
	end
	for uid, v in self.enemyVisuals do
		if not present[uid] then
			v.part:Destroy()
			self.enemyVisuals[uid] = nil
		end
	end
end

function WorldView.syncHeroBeams(self: WorldView)
	local sim = self.sim
	for userId, h in sim.heroes do
		local beam = self.heroBeams[userId]
		if not beam then
			beam = part({ Name = `HeroStrike_{userId}`, Size = Vector3.new(0.3, 0.3, 1), Material = Enum.Material.Neon, Color = Theme.hero, CanCollide = false, CanQuery = false, CanTouch = false, Transparency = 1 })
			beam.Parent = self.beamsFolder
			self.heroBeams[userId] = beam
		end
		local target = h.target
		if h.active and target and target.alive then
			local from = WorldView.toWorld(sim, h.x, h.y, 3)
			local to = WorldView.toWorld(sim, target.x, target.y, ENEMY_Y)
			beam.Size = Vector3.new(0.3, 0.3, (to - from).Magnitude)
			beam.CFrame = CFrame.lookAt(from:Lerp(to, 0.5), to)
			beam.Transparency = 0.25
		else
			beam.Transparency = 1
		end
	end
	for userId, beam in self.heroBeams do
		if not sim.heroes[userId] then
			beam:Destroy()
			self.heroBeams[userId] = nil
		end
	end
end

-- ============================================================ per frame

--- Smoothly moves creature balls between sim ticks. alpha = 0..1 through the current tick.
function WorldView.render(self: WorldView, alpha: number)
	local sim = self.sim
	for _, e in sim.enemies do
		local v = self.enemyVisuals[e.uid]
		if v and e.alive then
			local x = e.px + (e.x - e.px) * alpha
			local y = e.py + (e.y - e.py) * alpha
			v.part.Position = WorldView.toWorld(sim, x, y, ENEMY_Y)
		end
	end
end

-- ============================================================ effects

--- A quick glowing ball that grows and fades. Used for kills, amber bursts, staggers.
function WorldView.flash(self: WorldView, x: number, y: number, color: Color3, size: number)
	local p = part({
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(1, 1, 1),
		Position = WorldView.toWorld(self.sim, x, y, ENEMY_Y),
		Material = Enum.Material.Neon,
		Color = color,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		Transparency = 0.2,
	})
	p.Parent = self.fxFolder
	TweenService:Create(p, TweenInfo.new(0.35), { Size = Vector3.new(size, size, size), Transparency = 1 }):Play()
	Debris:AddItem(p, 0.4)
end

--- Draws effects for sim events (called by GameSession with each tick's events).
function WorldView.onEvents(self: WorldView, events: { Sim.SimEvent })
	for _, ev in events do
		if ev.type == "kill" and ev.x and ev.y then
			self:flash(ev.x, ev.y, Theme.ui.gold, 3)
		elseif ev.type == "burst" and ev.x and ev.y then
			self:flash(ev.x, ev.y, Theme.mix.amber, Config.AMBER_BURST_RADIUS / TILE * S * 2)
		elseif ev.type == "stagger" and ev.x and ev.y then
			self:flash(ev.x, ev.y, Theme.mix.white, 6)
		end
	end
end

return WorldView
