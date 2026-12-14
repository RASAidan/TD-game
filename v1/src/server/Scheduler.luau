--!nonstrict
-- One central Heartbeat accumulator. Each task runs at its own configured Hz; catch-up is bounded.
local RunService = game:GetService("RunService")
local Config = require(game:GetService("ReplicatedStorage").V1.Config)
local Telemetry = require(script.Parent.Telemetry)
local Scheduler = {}
local tasks = {}

function Scheduler.add(name: string, hz: number, fn: (dt: number) -> ())
	table.insert(tasks, { name = name, dt = 1 / hz, acc = 0, fn = fn })
end

function Scheduler.start()
	RunService.Heartbeat:Connect(function(frame)
		for _, t in tasks do
			t.acc = math.min(t.acc + frame, t.dt * Config.SCHED.maxCatchup) -- drop backlog beyond N steps
			while t.acc >= t.dt do
				t.acc -= t.dt
				local t0 = os.clock()
				t.fn(t.dt)
				Telemetry.perf(t.name, (os.clock() - t0) * 1000)
			end
		end
	end)
end
return Scheduler
