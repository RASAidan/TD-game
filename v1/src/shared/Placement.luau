--!nonstrict
-- Used by the client (preview colour) and the server (authority). Server result always wins.
local Config = require(script.Parent.Config)
local Route = require(script.Parent.Route)
local Placement = {}

function Placement.snap(v: number): number
	return math.round(v / Config.GRID) * Config.GRID
end

--- towerPositions: array of Vector3. Returns ok, reason.
function Placement.validate(x: number, z: number, towerPositions): (boolean, string?)
	local lim = Config.ARENA.half - 6
	if math.abs(x) > lim or math.abs(z) > lim then return false, "Out of bounds" end
	local p = Vector3.new(x, 0, z)
	if Route.distanceTo(p) < Config.ROUTE_CLEARANCE then return false, "Too close to the route" end
	if (p - Config.GATE).Magnitude < 14 then return false, "Too close to the gate" end
	for _, o in Config.OBSTACLES do
		if math.abs(x - o.center.X) < o.size.X / 2 + 4 and math.abs(z - o.center.Z) < o.size.Z / 2 + 4 then
			return false, "Blocked"
		end
	end
	for _, t in towerPositions do
		if (Vector3.new(t.X, 0, t.Z) - p).Magnitude < Config.TOWER_SPACING then return false, "Too close to another tower" end
	end
	return true, nil
end

return Placement
