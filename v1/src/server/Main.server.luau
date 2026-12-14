--!strict
-- Step 0: builds the test arena (floor, spawn, one tower, one dummy enemy). Server owns the enemy.
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("V1"):WaitForChild("Config"))

local function part(name: string, size: Vector3, pos: Vector3, color: Color3, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.Position, p.Color = name, size, pos, color
	p.Anchored = true
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local world = Instance.new("Folder")
world.Name = "CameraTestWorld"
world.Parent = workspace

part("Floor", Config.ARENA.size, Vector3.new(0, -0.5, 0), Color3.fromRGB(86, 120, 72), world)

local spawn = Instance.new("SpawnLocation")
spawn.Size, spawn.Position, spawn.Anchored = Vector3.new(8, 1, 8), Vector3.new(0, 0.5, 30), true
spawn.Neutral, spawn.Duration = true, 0
spawn.Parent = world

-- A few obstacles so camera collision/obstruction can be judged by eye.
for i, p in { Vector3.new(-25, 5, 10), Vector3.new(25, 5, -10), Vector3.new(0, 5, -25) } do
	part("Wall" .. i, Vector3.new(4, 10, 20), p, Color3.fromRGB(120, 110, 100), world)
end

-- One tower (selectable on the client via the Tower tag attribute).
local tower = Instance.new("Model")
tower.Name = "ArcherTower"
tower:SetAttribute("IsTower", true)
tower:SetAttribute("Range", Config.TOWER.range)
tower:SetAttribute("DisplayName", "Archer (test)")
local base = part("Base", Vector3.new(8, 6, 8), Config.TOWER.position + Vector3.new(0, 3, 0), Color3.fromRGB(150, 140, 125), tower)
part("Top", Vector3.new(5, 3, 5), Config.TOWER.position + Vector3.new(0, 7.5, 0), Color3.fromRGB(110, 70, 50), tower)
tower.PrimaryPart = base
tower.Parent = world

-- Dummy enemy: fixed waypoints, central 20 Hz accumulator (no per-enemy loops, no pathfinding).
local enemy = part("DummyEnemy", Vector3.new(3, 5, 3), Config.ENEMY.waypoints[1], Color3.fromRGB(190, 60, 60), world)
enemy:SetAttribute("IsEnemy", true)
local wp, acc = 1, 0
local dt = 1 / Config.ENEMY.tickHz
RunService.Heartbeat:Connect(function(frame)
	acc = math.min(acc + frame, dt * 3) -- bounded catch-up
	while acc >= dt do
		acc -= dt
		local target = Config.ENEMY.waypoints[wp % #Config.ENEMY.waypoints + 1]
		local to = target - enemy.Position
		local step = Config.ENEMY.speed * dt
		if to.Magnitude <= step then
			enemy.Position = target
			wp = wp % #Config.ENEMY.waypoints + 1
		else
			enemy.Position += to.Unit * step
		end
	end
end)
