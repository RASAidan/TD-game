--!strict
--[[
	Map.luau — map parsing and the flow field (ported from prototype/src/sim/map.ts).

	Legend: S spawn, E exit (village gate), '.' path, '#' buildable ground, '~' rocks.

	Creatures never path-find. One breadth-first search from the exit gives every path tile
	its distance to the exit and the next tile to step to. A creature just reads its tile.
	(Later, for mazing: rebuild the field when towers block tiles.)

	All tile indexes are 0-based: index = y * width + x.
]]

local Map = {}

Map.Tile = {
	Ground = 0,
	Path = 1,
	Rock = 2,
}

export type MapDef = { id: string, name: string, rows: { string } }

export type FlowField = {
	dist: { [number]: number }, -- steps to the exit, or -1 if unreachable
	nextTile: { [number]: number }, -- index of the next tile toward the exit, or -1
}

export type GameMap = {
	id: string,
	name: string,
	width: number,
	height: number,
	tiles: { [number]: number }, -- Map.Tile value per tile index
	spawn: number,
	exit: number,
	flow: FlowField,
}

--- BFS from the exit over walkable tiles. Neighbour order is fixed (up, right, down, left).
function Map.buildFlowField(width: number, height: number, walkable: (number) -> boolean, exit: number): FlowField
	local n = width * height
	local dist: { [number]: number } = {}
	local nextTile: { [number]: number } = {}
	for i = 0, n - 1 do
		dist[i] = -1
		nextTile[i] = -1
	end

	local queue: { number } = { exit }
	local head = 1
	dist[exit] = 0
	while head <= #queue do
		local cur = queue[head]
		head += 1
		local cx = cur % width
		local cy = (cur - cx) // width
		local d = dist[cur] + 1
		local neighbours = {
			if cy > 0 then cur - width else -1,
			if cx < width - 1 then cur + 1 else -1,
			if cy < height - 1 then cur + width else -1,
			if cx > 0 then cur - 1 else -1,
		}
		for _, nb in neighbours do
			if nb >= 0 and dist[nb] == -1 and walkable(nb) then
				dist[nb] = d
				nextTile[nb] = cur
				table.insert(queue, nb)
			end
		end
	end
	return { dist = dist, nextTile = nextTile }
end

--- Turns a MapDef (rows of characters) into a GameMap. Errors with a clear message on bad maps.
function Map.parse(def: MapDef): GameMap
	local height = #def.rows
	assert(height > 0, `Map {def.id}: no rows`)
	local width = #def.rows[1]
	assert(width > 0, `Map {def.id}: empty first row`)

	local tiles: { [number]: number } = {}
	local spawn = -1
	local exit = -1

	for y = 0, height - 1 do
		local row = def.rows[y + 1]
		assert(#row == width, `Map {def.id}: row {y} is {#row} wide, expected {width}`)
		for x = 0, width - 1 do
			local i = y * width + x
			local ch = string.sub(row, x + 1, x + 1)
			if ch == "#" then
				tiles[i] = Map.Tile.Ground
			elseif ch == "~" then
				tiles[i] = Map.Tile.Rock
			elseif ch == "." then
				tiles[i] = Map.Tile.Path
			elseif ch == "S" then
				assert(spawn < 0, `Map {def.id}: more than one spawn`)
				spawn = i
				tiles[i] = Map.Tile.Path
			elseif ch == "E" then
				assert(exit < 0, `Map {def.id}: more than one exit`)
				exit = i
				tiles[i] = Map.Tile.Path
			else
				error(`Map {def.id}: unknown tile '{ch}' at {x},{y}`)
			end
		end
	end

	assert(spawn >= 0, `Map {def.id}: no spawn (S)`)
	assert(exit >= 0, `Map {def.id}: no exit (E)`)

	local flow = Map.buildFlowField(width, height, function(i: number): boolean
		return tiles[i] == Map.Tile.Path
	end, exit)
	assert(flow.dist[spawn] >= 0, `Map {def.id}: spawn cannot reach the exit`)

	return { id = def.id, name = def.name, width = width, height = height, tiles = tiles, spawn = spawn, exit = exit, flow = flow }
end

return Map
