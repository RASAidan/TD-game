--!nonstrict
-- Client-only looks (presentation, no gameplay): shaped 3D towers and creatures built from parts, plus place / upgrade / sell sounds.
-- The server's plain blocks stay where they are (clicks, range rings and hit tests still use them); here they are only made
-- invisible on this client with LocalTransparencyModifier and dressed. Designs follow design/art-direction.md: warm lantern light
-- on chunky stone and wood towers, soft round fog creatures with big eyes. Turn off with Config.LOOK.enabled.
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS:WaitForChild("V1"):WaitForChild("Config"))

local Look = {}
local rgb = Color3.fromRGB
local C = {
	stone = rgb(201, 193, 180), stoneDark = rgb(142, 134, 122), wood = rgb(138, 90, 52), woodDark = rgb(94, 58, 30),
	roof = rgb(194, 69, 45), bronze = rgb(176, 122, 58), gold = rgb(242, 182, 48), iron = rgb(70, 74, 84), ironDark = rgb(46, 51, 61),
	ice = rgb(143, 211, 255), iceLight = rgb(227, 246, 255), lamp = rgb(255, 211, 92), eye = rgb(232, 246, 255), pupil = rgb(14, 22, 48),
	moss = rgb(74, 93, 58), mossLight = rgb(110, 140, 74), ember = rgb(255, 179, 71),
}
local M = Enum.Material
local UP = CFrame.Angles(0, 0, math.rad(90)) -- cylinders run along X; this stands them up

local function mk(parent, size: Vector3, cf: CFrame, color: Color3, mat, shape)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = true, false, false, false, true
	p.Size, p.CFrame, p.Color, p.Material = size, cf, color, mat or M.SmoothPlastic
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	if shape then p.Shape = shape end
	p.Parent = parent
	return p
end
local function wedge(parent, size: Vector3, cf: CFrame, color: Color3, mat)
	local p = Instance.new("WedgePart")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = true, false, false, false, true
	p.Size, p.CFrame, p.Color, p.Material = size, cf, color, mat or M.SmoothPlastic
	p.Parent = parent
	return p
end
local function blob(parent, size: Vector3, cf: CFrame, color: Color3, mat) -- ellipsoid without any uploaded mesh
	local p = mk(parent, size, cf, color, mat)
	local m = Instance.new("SpecialMesh")
	m.MeshType = Enum.MeshType.Sphere
	m.Parent = p
	return p
end
local function light(parent, color: Color3, range: number, brightness: number)
	if not Config.LOOK.towerLights then return end
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows = color, range, brightness, false
	l.Parent = parent
end

---------------------------------------------------------------- towers
local defByName = {}
for id, def in Config.TOWERS do defByName[def.name] = { id = id, def = def } end

-- Each builder gets the look folder, the ground CFrame under the tower, its def and level. Returns the lantern part, whose colour and
-- transparency mirror the server's Head (overdrive brightens it, a disrupted tower fades it).
local build = {}

local function plinth(f, g, w)
	mk(f, Vector3.new(w * 1.35, 1.2, w * 1.35), g * CFrame.new(0, 0.6, 0), C.stone, M.Slate)
	mk(f, Vector3.new(w * 1.45, 0.4, w * 1.45), g * CFrame.new(0, 0.2, 0), C.stoneDark, M.Slate)
end
local function trims(f, g, w, y, lv, accent)
	if lv >= 2 then mk(f, Vector3.new(w * 0.98, 0.45, w * 0.98), g * CFrame.new(0, y, 0), C.bronze, M.Metal) end
	if lv >= 3 then -- banner in the tower's light colour
		mk(f, Vector3.new(0.25, 3.2, 0.25), g * CFrame.new(w * 0.62, y + 1.4, w * 0.62), C.woodDark, M.Wood)
		mk(f, Vector3.new(0.12, 1.2, 1.6), g * CFrame.new(w * 0.62, y + 2.3, w * 0.62 - 0.85), accent, M.Fabric)
	end
end
local function lantern(f, cf, s, color)
	mk(f, Vector3.new(1.9, 0.35, 1.9) * s, cf * CFrame.new(0, -0.95 * s, 0), C.woodDark, M.Wood)
	local core = mk(f, Vector3.new(1.3, 1.5, 1.3) * s, cf, color, M.Neon)
	mk(f, Vector3.new(1.9, 0.35, 1.9) * s, cf * CFrame.new(0, 0.95 * s, 0), C.woodDark, M.Wood)
	mk(f, Vector3.new(0.5, 0.5, 0.5) * s, cf * CFrame.new(0, 1.35 * s, 0), C.gold, M.Metal, Enum.PartType.Ball)
	light(core, color, 14, 1.4)
	return core
end

function build.Archer(f, g, def, lv)
	local v = def.visual.size
	local w, h = v.X, v.Y + (lv - 1) * 0.8
	plinth(f, g, w)
	mk(f, Vector3.new(w * 0.9, h - 2.2, w * 0.9), g * CFrame.new(0, 1.2 + (h - 2.2) / 2, 0), C.wood, M.WoodPlanks)
	for _, sx in { -1, 1 } do for _, sz in { -1, 1 } do
		mk(f, Vector3.new(0.55, h - 1, 0.55), g * CFrame.new(sx * w * 0.47, 1.2 + (h - 1) / 2 - 0.1, sz * w * 0.47), C.woodDark, M.Wood)
		mk(f, Vector3.new(0.8, 0.9, 0.8), g * CFrame.new(sx * w * 0.6, h + 0.75, sz * w * 0.6), C.stone, M.Slate) -- crenels
	end end
	mk(f, Vector3.new(w * 1.4, 0.6, w * 1.4), g * CFrame.new(0, h + 0.1, 0), C.woodDark, M.WoodPlanks)
	-- roof over the lantern
	local rf = g * CFrame.new(0, h + 3.4, 0)
	wedge(f, Vector3.new(w * 1.25, 1.2, w * 0.65), rf * CFrame.new(0, 0, -w * 0.31), C.roof)
	wedge(f, Vector3.new(w * 1.25, 1.2, w * 0.65), rf * CFrame.Angles(0, math.pi, 0) * CFrame.new(0, 0, -w * 0.31), C.roof)
	for _, sx in { -1, 1 } do mk(f, Vector3.new(0.35, 2.4, 0.35), g * CFrame.new(sx * w * 0.5, h + 1.7, 0), C.woodDark, M.Wood) end
	if def.name == "Marksman" then -- big crossbow on the front face
		local cb = g * CFrame.new(0, h * 0.62, -w * 0.5 - 0.35)
		mk(f, Vector3.new(w * 1.7, 0.35, 0.35), cb, C.bronze, M.Metal)
		mk(f, Vector3.new(0.35, 0.35, 2.2), cb * CFrame.new(0, 0, -0.6), C.woodDark, M.Wood)
		mk(f, Vector3.new(0.2, 0.2, 2.6), cb * CFrame.new(0, 0.3, -0.9), C.stone, M.Metal)
	else -- Rapid Volley: arrow racks on two sides
		for _, sx in { -1, 1 } do
			local r = g * CFrame.new(sx * (w * 0.5 + 0.3), h * 0.5, 0)
			mk(f, Vector3.new(0.3, 1.6, w * 0.7), r, C.woodDark, M.Wood)
			for k = -1, 1 do mk(f, Vector3.new(0.15, 1.8, 0.15), r * CFrame.new(sx * 0.2, 0.6, k * 0.6), C.iceLight, M.SmoothPlastic) end
		end
	end
	trims(f, g, w, h * 0.45, lv, def.beam)
	return lantern(f, g * CFrame.new(0, h + 1.5, 0), 1 + 0.1 * (lv - 1), def.beam)
end

function build.Siege(f, g, def, lv)
	local v = def.visual.size
	local w = v.X
	mk(f, Vector3.new(1.6, w * 1.15, w * 1.15), g * CFrame.new(0, 0.8, 0) * UP, C.stone, M.Slate, Enum.PartType.Cylinder)
	mk(f, Vector3.new(0.5, w * 1.25, w * 1.25), g * CFrame.new(0, 0.25, 0) * UP, C.stoneDark, M.Slate, Enum.PartType.Cylinder)
	mk(f, Vector3.new(w * 0.62, 1.3, w * 0.5), g * CFrame.new(0, 2.2, 0.4), C.wood, M.WoodPlanks)
	local tilt = CFrame.Angles(math.rad(38), 0, 0) -- barrels point up and toward -Z
	if def.name == "Demolisher" then
		local len, dia = w * 0.85 + (lv - 1) * 0.4, 2.3 + (lv - 1) * 0.15
		local b = g * CFrame.new(0, 3.3, 0) * tilt
		mk(f, Vector3.new(len, dia, dia), b * CFrame.new(0, 0, -len * 0.3) * CFrame.Angles(0, math.rad(90), 0), C.iron, M.Metal, Enum.PartType.Cylinder)
		mk(f, Vector3.new(0.6, dia + 0.6, dia + 0.6), b * CFrame.new(0, 0, -len * 0.8) * CFrame.Angles(0, math.rad(90), 0), C.ironDark, M.Metal, Enum.PartType.Cylinder)
		mk(f, Vector3.new(0.5, dia + 0.3, dia + 0.3), b * CFrame.new(0, 0, -len * 0.3) * CFrame.Angles(0, math.rad(90), 0), C.bronze, M.Metal, Enum.PartType.Cylinder)
		for _, sx in { -1, 1 } do
			mk(f, Vector3.new(0.6, 2.8, 2.8), g * CFrame.new(sx * w * 0.36, 2.6, 0.4), C.wood, M.Wood, Enum.PartType.Cylinder)
			mk(f, Vector3.new(0.7, 0.8, 0.8), g * CFrame.new(sx * w * 0.36, 2.6, 0.4), C.ironDark, M.Metal, Enum.PartType.Cylinder)
		end
	else -- Cluster Shot: three short mortars fanned out
		for i, yaw in { -22, 0, 22 } do
			local len, dia = w * 0.5 + (lv - 1) * 0.25, 1.35
			local b = g * CFrame.new((i - 2) * 1.6, 3.0, 0.2) * CFrame.Angles(0, math.rad(yaw), 0) * CFrame.Angles(math.rad(55), 0, 0)
			mk(f, Vector3.new(len, dia, dia), b * CFrame.new(0, 0, -len * 0.4) * CFrame.Angles(0, math.rad(90), 0), C.iron, M.Metal, Enum.PartType.Cylinder)
			mk(f, Vector3.new(0.4, dia + 0.4, dia + 0.4), b * CFrame.new(0, 0, -len * 0.85) * CFrame.Angles(0, math.rad(90), 0), C.bronze, M.Metal, Enum.PartType.Cylinder)
		end
	end
	trims(f, g, w * 0.7, 1.7, lv, def.beam)
	mk(f, Vector3.new(0.4, 4.2, 0.4), g * CFrame.new(w * 0.45, 2.1 + 1.6, w * 0.45), C.woodDark, M.Wood)
	return lantern(f, g * CFrame.new(w * 0.45, 6.4, w * 0.45), 0.9 + 0.1 * (lv - 1), def.beam)
end

function build.Frost(f, g, def, lv)
	local v = def.visual.size
	local w, h = v.X, v.Y + (lv - 1) * 0.9
	plinth(f, g, w)
	mk(f, Vector3.new(w * 0.7, 1.6, w * 0.7), g * CFrame.new(0, 2.0, 0), C.stone, M.Slate)
	local function shard(cf, sx, sy)
		local p = mk(f, Vector3.new(sx, sy, sx), cf * CFrame.Angles(0, math.rad(45), 0), C.ice, M.Glass)
		p.Transparency, p.Reflectance = 0.15, 0.15
		mk(f, Vector3.new(sx * 0.72, sx * 0.72, sx * 0.72), cf * CFrame.new(0, sy / 2, 0) * CFrame.Angles(math.rad(45), math.rad(45), 0), C.ice, M.Glass).Transparency = 0.15
		return p
	end
	local top
	if def.name == "Deep Freeze" then
		shard(g * CFrame.new(0, 2.8 + (h - 3) / 2, 0), w * 0.42, h - 3)
		shard(g * CFrame.new(-w * 0.42, 2.4, 0.4) * CFrame.Angles(0, 0, math.rad(18)) * CFrame.new(0, 1.4, 0), w * 0.24, 2.8)
		shard(g * CFrame.new(w * 0.4, 2.4, -0.3) * CFrame.Angles(0, 0, math.rad(-16)) * CFrame.new(0, 1.2, 0), w * 0.22, 2.4)
		top = mk(f, Vector3.new(0.9, 0.9, 0.9), g * CFrame.new(0, h + 0.4, 0) * CFrame.Angles(math.rad(45), math.rad(45), 0), def.beam, M.Neon)
	else -- Frost Mark: crystal held inside a floating ring of rune stones
		shard(g * CFrame.new(0, 2.8 + (h - 3.5) / 2, 0), w * 0.36, h - 3.5)
		local ringY = h * 0.72
		for k = 0, 7 do
			local a = k * math.pi / 4
			mk(f, Vector3.new(0.7, 0.7, 0.7), g * CFrame.new(math.cos(a) * w * 0.62, ringY, math.sin(a) * w * 0.62) * CFrame.Angles(0, -a, math.rad(45)), C.iceLight, M.Neon)
		end
		top = mk(f, Vector3.new(0.8, 0.8, 0.8), g * CFrame.new(0, h - 0.1, 0) * CFrame.Angles(math.rad(45), math.rad(45), 0), def.beam, M.Neon)
	end
	trims(f, g, w * 0.72, 2.0, lv, def.beam)
	light(top, C.ice, 16, 1.6)
	return top
end

local function dressTower(m: Model, isNew: boolean)
	local info = defByName[m:GetAttribute("DisplayName") or m.Name]
	local base, head = m:FindFirstChild("Base"), m:FindFirstChild("Head")
	if not info or not base or not head then return end
	local old = m:FindFirstChild("Look")
	if old then old:Destroy() end
	local f = Instance.new("Model")
	f.Name = "Look"
	local lv = m:GetAttribute("Level") or 1
	local g = CFrame.new(base.Position - Vector3.new(0, base.Size.Y / 2, 0))
	local maker = build[info.def.family]
	if not maker then return end
	local lamp = maker(f, g, info.def, lv)
	base.LocalTransparencyModifier, head.LocalTransparencyModifier = 1, 1
	local function mirror() lamp.Color = head.Color; lamp.Transparency = head.Transparency end
	mirror()
	local c1 = head:GetPropertyChangedSignal("Color"):Connect(mirror)
	local c2 = head:GetPropertyChangedSignal("Transparency"):Connect(mirror)
	f.Destroying:Connect(function() c1:Disconnect(); c2:Disconnect() end)
	f.Parent = m
	if isNew then -- small drop-in (ART section 8), skipped under Reduce Effects
		local p = Players.LocalPlayer
		if not (p and p:GetAttribute("ReduceEffects")) then
			local target = f:GetPivot()
			local t0 = os.clock()
			f:PivotTo(target * CFrame.new(0, 3, 0))
			local conn
			conn = RunService.RenderStepped:Connect(function()
				local k = math.min(1, (os.clock() - t0) / 0.25)
				local ease = 1 - (1 - k) ^ 3
				if f.Parent then f:PivotTo(target * CFrame.new(0, 3 * (1 - ease), 0)) end
				if k >= 1 or not f.Parent then conn:Disconnect() end
			end)
		end
	end
end

function Look.watchTowers(folder: Instance, sfx: (string) -> ())
	local ready = false
	local function add(m)
		if not m:IsA("Model") then return end
		task.defer(function()
			if not m.Parent then return end
			dressTower(m, ready)
			if ready then sfx("place") end
			local known = m:GetAttribute("Level") or 1
			m:GetAttributeChangedSignal("Level"):Connect(function()
				local lv = m:GetAttribute("Level") or 1
				dressTower(m, false)
				if lv > known then sfx("upgrade") end
				known = lv
			end)
		end)
	end
	for _, m in folder:GetChildren() do add(m) end
	ready = true
	local removedThisFrame = 0
	folder.ChildAdded:Connect(add)
	folder.ChildRemoved:Connect(function()
		removedThisFrame += 1
		if removedThisFrame == 1 then
			task.defer(function()
				if removedThisFrame == 1 then sfx("sell") end -- several at once = match reset, stay quiet
				removedThisFrame = 0
			end)
		end
	end)
end

---------------------------------------------------------------- creatures
-- Each enemy part gets a set of decoration parts that follow it every frame (one BulkMoveTo for all), face the way it walks
-- and bob/hop. Decorations are parked (not destroyed) when the server pools the part, and reused when it comes back.
local dressed = {} -- part -> { parts = {}, offs = {}, body = {}, last = Vector3, yaw = number, hop = number, plates = {} }
local active = {}

local function eyes(d, add, y, z, x, r)
	if not Config.LOOK.enemyFaces then return end
	for _, sx in { -1, 1 } do
		add(blob(d.model, Vector3.new(r, r * 1.2, r * 0.7), CFrame.new(), C.eye), CFrame.new(sx * x, y, z))
		add(mk(d.model, Vector3.one * r * 0.5, CFrame.new(), C.pupil, M.SmoothPlastic, Enum.PartType.Ball), CFrame.new(sx * x, y - r * 0.08, z - r * 0.3))
	end
end

local designs = {}
function designs.Grunt(d, add, s, color) -- Mistling: round hopping blob
	d.hopH = 0.7
	table.insert(d.body, add(blob(d.model, Vector3.new(s.X * 1.15, s.Y * 0.85, s.X * 1.15), CFrame.new(), color), CFrame.new(0, -s.Y * 0.08, 0)))
	eyes(d, add, s.Y * 0.08, -s.X * 0.5, s.X * 0.2, 0.95)
end
function designs.Runner(d, add, s, color) -- Skitter: small body on four long legs, leaning forward
	d.hopH = 0.25
	table.insert(d.body, add(blob(d.model, Vector3.new(s.X * 1.2, s.X * 0.95, s.X * 1.5), CFrame.new(), color), CFrame.new(0, s.Y * 0.12, 0) * CFrame.Angles(math.rad(-12), 0, 0)))
	for _, sx in { -1, 1 } do for _, sz in { -0.6, 0.6 } do
		add(mk(d.model, Vector3.new(0.22, s.Y * 0.62, 0.22), CFrame.new(), C.pupil), CFrame.new(sx * s.X * 0.55, -s.Y * 0.2, sz * s.X * 0.5) * CFrame.Angles(sz * 0.4, 0, sx * 0.45))
	end end
	eyes(d, add, s.Y * 0.2, -s.X * 0.72, s.X * 0.22, 0.6)
end
function designs.Brute(d, add, s, color) -- Shellback: wide blob under old bronze plates and a helmet; plates crack off at 50% HP
	d.hopH = 0.15
	table.insert(d.body, add(blob(d.model, Vector3.new(s.X * 1.15, s.Y * 0.8, s.X * 1.15), CFrame.new(), color), CFrame.new(0, -s.Y * 0.1, 0)))
	for k = 0, 3 do
		local a = k * math.pi / 2 + math.pi / 4
		table.insert(d.plates, add(mk(d.model, Vector3.new(s.X * 0.55, 0.45, s.X * 0.4), CFrame.new(), C.bronze, M.Metal),
			CFrame.new(math.cos(a) * s.X * 0.28, s.Y * 0.22, math.sin(a) * s.X * 0.28) * CFrame.Angles(0, -a, math.rad(-28))))
	end
	add(blob(d.model, Vector3.new(s.X * 0.55, s.Y * 0.3, s.X * 0.55), CFrame.new(), rgb(156, 110, 48), M.Metal), CFrame.new(0, s.Y * 0.36, 0))
	add(mk(d.model, Vector3.one * 0.6, CFrame.new(), C.gold, M.Metal, Enum.PartType.Ball), CFrame.new(0, s.Y * 0.52, 0))
	eyes(d, add, -s.Y * 0.02, -s.X * 0.52, s.X * 0.18, 1.0)
end
function designs.SiegeWarden(d, add, s, _color) -- Old Cragmaw: mossy hill with a stone jaw and old lanterns on its back
	d.hopH = 0.1
	add(blob(d.model, Vector3.new(s.X * 1.2, s.Y * 0.95, s.X * 1.25), CFrame.new(), C.moss, M.Grass), CFrame.new(0, -s.Y * 0.05, 0))
	add(blob(d.model, Vector3.new(s.X * 0.5, s.Y * 0.3, s.X * 0.6), CFrame.new(), C.mossLight, M.Grass), CFrame.new(-s.X * 0.25, s.Y * 0.32, s.X * 0.1))
	add(mk(d.model, Vector3.new(s.X * 0.85, s.Y * 0.28, s.X * 0.35), CFrame.new(), C.stone, M.Slate), CFrame.new(0, -s.Y * 0.3, -s.X * 0.45))
	for k = -2, 2 do
		local t = wedge(d.model, Vector3.new(0.6, 0.9, 0.5), CFrame.new(), rgb(244, 230, 200))
		add(t, CFrame.new(k * s.X * 0.15, -s.Y * 0.12, -s.X * 0.62) * CFrame.Angles(math.pi, 0, 0))
	end
	for _, sx in { -1, 1 } do
		local e = add(mk(d.model, Vector3.new(1.2, 0.9, 0.4), CFrame.new(), C.ember, M.Neon), CFrame.new(sx * s.X * 0.2, s.Y * 0.05, -s.X * 0.58))
		if sx == 1 then light(e, C.ember, 10, 1) end
	end
	for k = -1, 1 do
		add(mk(d.model, Vector3.new(0.35, 2.2, 0.35), CFrame.new(), C.woodDark, M.Wood), CFrame.new(k * s.X * 0.28, s.Y * 0.5, s.X * 0.2 + math.abs(k) * 0.8))
		local l = add(mk(d.model, Vector3.new(0.9, 1.0, 0.9), CFrame.new(), C.lamp, M.Neon), CFrame.new(k * s.X * 0.28, s.Y * 0.5 + 1.4, s.X * 0.2 + math.abs(k) * 0.8))
		if k == 0 then light(l, C.lamp, 18, 1.5) end
	end
end

local function dressEnemy(p: BasePart)
	local d = dressed[p]
	if not d then
		local design = designs[p.Name]
		if not design then return end
		d = { model = Instance.new("Model"), parts = {}, offs = {}, body = {}, plates = {}, last = p.Position, yaw = 0, hop = math.random() * 6, hopH = 0.3 }
		d.model.Name = "Look_" .. p.Name
		local function add(part, off) table.insert(d.parts, part); table.insert(d.offs, off); return part end
		design(d, add, p.Size, p.Color)
		local function recolor() for _, b in d.body do b.Color, b.Material = p.Color, p.Material end end
		p:GetPropertyChangedSignal("Color"):Connect(recolor)
		p:GetPropertyChangedSignal("Material"):Connect(recolor)
		recolor()
		p:GetAttributeChangedSignal("Cracked"):Connect(function()
			local cracked = p:GetAttribute("Cracked") == true
			for i, pl in d.plates do pl.Transparency = if cracked and i % 2 == 1 then 1 else 0 end
		end)
		dressed[p] = d
	end
	for i, pl in d.plates do pl.Transparency = if p:GetAttribute("Cracked") and i % 2 == 1 then 1 else 0 end
	d.last = p.Position
	p.LocalTransparencyModifier = 1
	d.model.Parent = workspace
	active[p] = d
end

function Look.watchEnemies(folder: Instance)
	for _, p in folder:GetChildren() do if p:IsA("BasePart") then dressEnemy(p) end end
	folder.ChildAdded:Connect(function(p) if p:IsA("BasePart") then task.defer(dressEnemy, p) end end)
	folder.ChildRemoved:Connect(function(p)
		-- Server pools enemy parts, but a part parented to nil reaches the client again as a NEW instance:
		-- keeping the old look would leak one model per enemy, so drop it (rebuilt on the next spawn).
		local d = active[p] or dressed[p]
		active[p], dressed[p] = nil, nil
		if d then d.model:Destroy() end
	end)
	local parts, cfs = {}, {}
	RunService.RenderStepped:Connect(function(dt)
		table.clear(parts); table.clear(cfs)
		local reduce = Players.LocalPlayer:GetAttribute("ReduceEffects")
		for p, d in active do
			local pos = p.Position
			local mv = pos - d.last
			d.last = pos
			local flat = Vector3.new(mv.X, 0, mv.Z)
			local moving = flat.Magnitude > 0.01
			if moving then
				local want = math.atan2(-flat.X, -flat.Z) -- face the direction of travel (-Z is front)
				local diff = (want - d.yaw + math.pi) % (2 * math.pi) - math.pi
				d.yaw += diff * math.min(1, dt * 10)
				d.hop += dt * 9
			end
			local bob = if reduce or not moving then 0 else math.abs(math.sin(d.hop)) * d.hopH
			local root = CFrame.new(pos + Vector3.new(0, bob, 0)) * CFrame.Angles(0, d.yaw, 0)
			for i, part in d.parts do
				table.insert(parts, part)
				table.insert(cfs, root * d.offs[i])
			end
		end
		if #parts > 0 then workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged) end
	end)
end

return Look
