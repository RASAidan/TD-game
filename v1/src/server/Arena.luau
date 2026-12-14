--!nonstrict
local Config = require(game:GetService("ReplicatedStorage").V1.Config)
local Arena = {}

local function part(name, size, pos, color, parent, collide)
	local p = Instance.new("Part")
	p.Name, p.Size, p.Position, p.Color, p.Anchored = name, size, pos, color, true
	p.CanCollide = collide ~= false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

function Arena.build(): Folder
	local world = Instance.new("Folder")
	world.Name = "V1Battle"
	world.Parent = workspace
	local h = Config.ARENA.half
	part("Floor", Vector3.new(h * 2, 1, h * 2), Vector3.new(0, -0.5, 0), Color3.fromRGB(86, 120, 72), world)
	-- visible route strips (non-colliding)
	for i = 1, #Config.ROUTE - 1 do
		local a, b = Config.ROUTE[i], Config.ROUTE[i + 1]
		local len = (b - a).Magnitude
		local p = part("Path" .. i, Vector3.new(6, 0.2, len + 6), (a + b) / 2 + Vector3.new(0, 0.1, 0), Color3.fromRGB(150, 125, 90), world, false)
		p.CFrame = CFrame.lookAt(p.Position, Vector3.new(b.X, 0.1, b.Z))
	end
	local gate = part("Gate", Vector3.new(14, 12, 3), Config.GATE + Vector3.new(0, 6, 3), Color3.fromRGB(200, 170, 70), world)
	gate:SetAttribute("IsGate", true)
	for i, o in Config.OBSTACLES do part("Rock" .. i, o.size, o.center, Color3.fromRGB(120, 110, 100), world) end
	local spawn = Instance.new("SpawnLocation")
	spawn.Size, spawn.Position, spawn.Anchored, spawn.Neutral, spawn.Duration = Vector3.new(8, 1, 8), Config.SPAWN_POINT, true, true, 0
	spawn.Parent = world
	Instance.new("Folder", world).Name = "Towers"
	Instance.new("Folder", world).Name = "Enemies"
	return world
end
return Arena
