--!strict
-- Step 0 camera test place. Provisional tuning values (class 3). Server/client both read this.
return {
	ARENA = { size = Vector3.new(160, 1, 160) },
	ENEMY = { speed = 10, tickHz = 20, waypoints = { Vector3.new(-60, 3, -40), Vector3.new(60, 3, -40), Vector3.new(60, 3, 40), Vector3.new(-60, 3, 40) } },
	TOWER = { position = Vector3.new(0, 0.5, 0), range = 32 },
	CAMERA = {
		thirdMinZoom = 8,
		thirdMaxZoom = 40,
		tacticalOffset = Vector3.new(0, 70, 34), -- relative to focus point
		tacticalFov = 60,
		thirdFov = 70,
		blendSeconds = 0.4,
		followSharpness = 8,
		tapMaxMovePx = 10, -- more movement than this = camera drag, not a tap
	},
}
