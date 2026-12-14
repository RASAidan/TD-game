--!nonstrict
-- Siege Warden phases (8 Hz). P1 Advance (>66% HP) / P2 Shield Formation (front-arc reduction, cycling stance) /
-- P3 Siege Breaker (telegraphed, disrupts towers temporarily, boss holds still = hero/mount window).
-- Always normal simulation speed: nothing here reads wave speed.
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.V1.Config)
local EnemyService = require(script.Parent.EnemyService)
local TowerService = require(script.Parent.TowerService)
local Telemetry = require(script.Parent.Telemetry)

local B = Config.BOSS
local Boss = {}
local remotes
function Boss.init(r) remotes = r end

function Boss.tick(dt: number)
	local now = os.clock()
	for _, e in EnemyService.active do -- expire war-drum haste on escorts
		if e.drumUntil and now >= e.drumUntil then e.drumUntil, e.speedMult = nil, nil end
	end
	for _, e in EnemyService.active do
		if e.def.boss and not e.dead then
			local frac = e.hp / e.maxHp
			local phase = if frac > B.phase2 then 1 elseif frac > B.phase3 then 2 else 3
			if phase ~= e.phase then
				e.phase = phase
				e.stanceStart = now
				Telemetry.event("bossPhase", { phase = phase })
				remotes.Fx:FireAllClients("toast", if phase == 2 then `{Config.ENEMIES.SiegeWarden.lore} raises its shield!` else `{Config.ENEMIES.SiegeWarden.lore}: SIEGE BREAKER!`)
			end
			if phase == 1 then -- Advance: periodic war drums haste nearby escorts (pressure, then relief when the drums stop)
				e.nextDrum = e.nextDrum or (now + B.advance.interval * 0.5)
				if now >= e.nextDrum then
					e.nextDrum = now + B.advance.interval
					local n = 0
					for _, o in EnemyService.active do
						if o ~= e and not o.dead and not o.def.boss and (o.pos - e.pos).Magnitude <= B.advance.radius then
							o.speedMult, o.drumUntil = B.advance.speedMult, now + B.advance.seconds
							n += 1
						end
					end
					if n > 0 then remotes.Fx:FireAllClients("toast", "War drums! The horde surges forward") end
				end
			end
			if phase == 2 then
				e.shielded = (now - e.stanceStart) % (B.shield.up + B.shield.down) < B.shield.up
			else
				e.shielded = false
			end
			e.speedMult = if e.shielded then B.shield.speedMult else 1
			e.part.Color = if e.shielded then B.shield.color else e.def.color
			e.part:SetAttribute("Shielded", e.shielded)
			if phase == 3 then
				e.breakAt = e.breakAt or (now + B.breaker.cd * 0.5)
				if e.windupEnd then
					if now >= e.windupEnd then
						local n = 0
						for _, t in TowerService.towers do
							if (Vector3.new(t.pos.X, 0, t.pos.Z) - Vector3.new(e.pos.X, 0, e.pos.Z)).Magnitude <= B.breaker.radius then
								t.disruptedUntil = now + B.breaker.disrupt
								n += 1
							end
						end
						Telemetry.event("siegeBreaker", { towersDisrupted = n })
						e.windupEnd, e.breakAt = nil, now + B.breaker.cd
					end
				elseif now >= e.breakAt then
					e.windupEnd = now + B.breaker.telegraph
					e.holdUntil = e.windupEnd -- stands still while winding up: counterplay window
					remotes.Fx:FireAllClients("telegraph", e.pos, B.breaker.radius, B.breaker.telegraph)
				end
			end
		end
	end
end
return Boss
