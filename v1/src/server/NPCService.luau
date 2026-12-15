--!nonstrict
-- Field Standard-Bearer: one per player. Lightweight state machine (no Humanoid, no pathfinding, no per-NPC script).
-- Rally Standard: +8% tower attack speed for 5 s every 18 s, one tower per effect, never stacks on the same tower.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.V1.Config)
local TowerService = require(script.Parent.TowerService)
local Telemetry = require(script.Parent.Telemetry)
local Mods = require(script.Parent.Modifiers)

local R = Config.NPC.rally
local NPC = { list = {}, registry = {}, active = false } -- registry: tower id -> {npc=uid, start, expiry}
local remotes

local function spawnFor(p)
	local part = Instance.new("Part")
	part.Name, part.Size, part.Color, part.Anchored = "StandardBearer", Vector3.new(1.5, 5, 1.5), Color3.fromRGB(220, 60, 60), true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
	part.Position = if r then r.Position + Vector3.new(-3, 2, -3) else Config.SPAWN_POINT
	part.Parent = workspace
	NPC.list[p.UserId] = { player = p, part = part, nextAt = os.clock() + R.interval, state = "Deployed" }
end

--- Called when a match starts: Assigned -> Selected -> Deployed for every player.
function NPC.deploy()
	NPC.reset()
	for _, p in Players:GetPlayers() do spawnFor(p) end
	NPC.active = true
end

function NPC.reset()
	for _, n in NPC.list do n.part:Destroy() end
	table.clear(NPC.list)
	table.clear(NPC.registry)
	NPC.active = false
end

function NPC.tick(dt: number)
	if not NPC.active then return end
	local now = os.clock()
	for uid, n in NPC.list do
		local r = n.player.Character and n.player.Character:FindFirstChild("HumanoidRootPart")
		if r then -- trail the hero loosely
			n.part.Position = n.part.Position:Lerp(r.Position + Vector3.new(-3, 2.5, -3), math.min(1, dt * 4))
		end
		if now >= n.nextAt then
			local best, bestD
			for _, t in TowerService.towers do
				local d = (Vector3.new(t.pos.X, 0, t.pos.Z) - Vector3.new(n.part.Position.X, 0, n.part.Position.Z)).Magnitude
				local reg = NPC.registry[t.id]
				local busy = reg and now < reg.expiry
				if d <= R.radius and not busy and (not bestD or d < bestD) then best, bestD = t, d end
			end
			if best then -- else: wait, retry next tick, interval not consumed
				best.rallyUntil = now + R.seconds
				NPC.registry[best.id] = { npc = uid, start = now, expiry = best.rallyUntil }
				n.nextAt = now + R.interval * Mods.get().rallyInterval
				Telemetry.contrib(uid, "rallyBuffs", 1)
				remotes.Fx:FireAllClients("shot", n.part.Position, best.model.Head.Position, Color3.fromRGB(255, 90, 90), 3)
			end
		end
	end
end

function NPC.init(r)
	remotes = r
	Players.PlayerAdded:Connect(function(p) -- rejoiner or late party member mid-match: their Standard-Bearer comes back (gap audit item 10)
		if NPC.active and not NPC.list[p.UserId] then
			task.delay(3, function() -- after the character spawns, so the bearer appears beside them
				if NPC.active and p.Parent and not NPC.list[p.UserId] then spawnFor(p) end
			end)
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		local n = NPC.list[p.UserId]
		if n then n.part:Destroy(); NPC.list[p.UserId] = nil end
	end)
end
return NPC
