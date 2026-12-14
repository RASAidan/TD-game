--!nonstrict
local Config = require(script.Parent.Config)
local pts = Config.ROUTE
local cum = { 0 }
for i = 2, #pts do cum[i] = cum[i - 1] + (pts[i] - pts[i - 1]).Magnitude end
local Route = { length = cum[#pts], points = pts }

--- Position at distance d along the route. `hint` = last segment index (distance only grows) for O(1).
function Route.at(d: number, hint: number?): (Vector3, number)
	d = math.clamp(d, 0, Route.length)
	local i = hint or 1
	while i < #pts - 1 and d > cum[i + 1] do i += 1 end
	local a, b = pts[i], pts[i + 1]
	return a:Lerp(b, (d - cum[i]) / (cum[i + 1] - cum[i])), i
end

--- Shortest XZ distance from a point to the route polyline.
function Route.distanceTo(p: Vector3): number
	local best = math.huge
	local px, pz = p.X, p.Z
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		local abx, abz = b.X - a.X, b.Z - a.Z
		local t = math.clamp(((px - a.X) * abx + (pz - a.Z) * abz) / (abx * abx + abz * abz), 0, 1)
		local dx, dz = px - (a.X + abx * t), pz - (a.Z + abz * t)
		best = math.min(best, math.sqrt(dx * dx + dz * dz))
	end
	return best
end

return Route
