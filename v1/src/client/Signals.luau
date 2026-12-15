--!nonstrict
-- First design pass signals (plan/ART-60-FIRST-PASS-SPECS.md). Presentation only: the server decides every event and its timing.
-- ART-60 burst warning (edge vignette, gate marker, banner, horn, haptic), ART-61 Shellback cue + name card + armoured hit numbers +
-- plate crack, ART-64 last-stand hero glow. Every item works with sound off (visual first). Reduce Effects keeps information and
-- drops pulses/particles (Config.UI.reduceEffects or the player attribute "ReduceEffects").
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.V1.Config)

local Signals = {}
local WARN = Color3.fromRGB(255, 90, 78) -- ui.warn
local INK = Color3.fromRGB(34, 40, 74) -- ui.night
local GLOW = Color3.fromRGB(255, 214, 120) -- lamp.glow
local MIST = Color3.fromRGB(170, 176, 190) -- fog.mist
local player = Players.LocalPlayer
local hud, juice, edges

local function reduced(): boolean
	return (Config.UI and Config.UI.reduceEffects) or player:GetAttribute("ReduceEffects") == true
end

local function plural(lore: string, n: number): string
	if n == 1 then return lore end
	return if string.sub(lore, -1) == "s" then lore .. "es" else lore .. "s"
end

--- Haptic pulse where the device supports it (never required for information). Settings: player attribute "Vibration" false = off.
local function haptic()
	if player:GetAttribute("Vibration") == false then return end
	pcall(function()
		local HS = game:GetService("HapticService")
		local input = Enum.UserInputType.Gamepad1
		if HS:IsVibrationSupported(input) and HS:IsMotorSupported(input, Enum.VibrationMotor.Small) then
			HS:SetMotor(input, Enum.VibrationMotor.Small, 0.6)
			task.delay(0.15, function() HS:SetMotor(input, Enum.VibrationMotor.Small, 0) end)
		end
	end)
end

local function buildEdges(gui)
	local f = {}
	local function edge(size, pos, anchor)
		local e = Instance.new("Frame")
		e.Size, e.Position, e.AnchorPoint = size, pos, anchor
		e.BackgroundColor3, e.BackgroundTransparency, e.BorderSizePixel, e.Visible = WARN, 1, 0, false
		local grad = Instance.new("UIGradient") -- soft inner edge
		grad.Transparency = NumberSequence.new(0, 1)
		grad.Parent = e
		e.Parent = gui
		table.insert(f, { frame = e, grad = grad })
		return grad
	end
	edge(UDim2.new(1, 0, 0, 48), UDim2.fromScale(0, 0), Vector2.zero).Rotation = 90
	edge(UDim2.new(1, 0, 0, 48), UDim2.fromScale(0, 1), Vector2.new(0, 1)).Rotation = -90
	edge(UDim2.new(0, 48, 1, 0), UDim2.fromScale(0, 0), Vector2.zero).Rotation = 0
	edge(UDim2.new(0, 48, 1, 0), UDim2.fromScale(1, 0), Vector2.new(1, 0)).Rotation = 180
	return f
end

local function setEdges(alpha: number, tween: number?)
	for _, e in edges do
		if tween then -- fade out first, hide when the fade ends (hiding first made the fade invisible)
			e.frame.Visible = true
			local tw = TweenService:Create(e.frame, TweenInfo.new(tween), { BackgroundTransparency = alpha })
			tw.Completed:Once(function() e.frame.Visible = e.frame.BackgroundTransparency < 1 end)
			tw:Play()
		else
			e.frame.BackgroundTransparency = alpha
			e.frame.Visible = alpha < 1
		end
	end
end

--- ART-60. pos = enemy spawn point; info = { enemy, lore, count, spawnAt (server time) }.
function Signals.burst(pos: Vector3, info)
	local lead = math.max(0.5, info.spawnAt - workspace:GetServerTimeNow())
	local n = info.count or 0
	local text = `{n} {string.upper(plural(info.lore, n))}: INCOMING`
	hud:banner(text, 2, math.min(lead, 3), { bg = INK, fg = WARN })
	juice.sfx("horn")
	haptic()
	task.delay(lead, haptic)
	-- 1. edge flash: two 0.25 s pulses at 35%, then held at 15% until the spawn, then a 0.4 s fade (max 2 flashes/s: WCAG 2.3.1)
	task.spawn(function()
		if reduced() then
			setEdges(0.8)
		else
			for _ = 1, 2 do setEdges(0.65); task.wait(0.25); setEdges(1); task.wait(0.25) end
			setEdges(0.85)
		end
		task.wait(math.max(0, lead - (if reduced() then 0 else 1)))
		setEdges(1, 0.4)
	end)
	-- 2. world marker on the spawn gate: horn badge, count, a ring that empties over the warning
	local anchor = Instance.new("Part")
	anchor.Anchored, anchor.CanCollide, anchor.CanQuery, anchor.CanTouch, anchor.Transparency, anchor.Size = true, false, false, false, 1, Vector3.one
	anchor.Position = pos + Vector3.new(0, 10, 0)
	local g = Instance.new("BillboardGui")
	g.Size, g.AlwaysOnTop, g.MaxDistance = UDim2.fromOffset(120, 64), true, 1000
	local badge = Instance.new("TextLabel")
	badge.Size, badge.BackgroundColor3, badge.Text, badge.TextColor3 = UDim2.fromOffset(56, 56), WARN, "!", Color3.new(1, 1, 1)
	badge.Font, badge.TextScaled = Enum.Font.GothamBlack, true
	Instance.new("UICorner", badge).CornerRadius = UDim.new(1, 0)
	local ink = Instance.new("UIStroke")
	ink.Thickness, ink.Color, ink.ApplyStrokeMode = 4, Color3.fromRGB(20, 20, 28), Enum.ApplyStrokeMode.Border
	ink.Parent = badge
	badge.Parent = g
	local cnt = Instance.new("TextLabel")
	cnt.Size, cnt.Position, cnt.BackgroundTransparency, cnt.Text = UDim2.fromOffset(60, 56), UDim2.fromOffset(60, 0), 1, `x{n}`
	cnt.TextColor3, cnt.TextStrokeTransparency, cnt.Font, cnt.TextScaled = Color3.new(1, 1, 1), 0, Enum.Font.GothamBlack, true
	cnt.Parent = g
	g.Parent = anchor
	anchor.Parent = workspace
	if not reduced() then TweenService:Create(ink, TweenInfo.new(lead), { Thickness = 0 }):Play() end -- "ring empties" placeholder
	Debris:AddItem(anchor, lead + 1)
	-- edge arrow when the gate is off screen (clamped inside the safe area)
	local arrow = Instance.new("TextLabel")
	arrow.Size, arrow.AnchorPoint, arrow.BackgroundColor3, arrow.Text = UDim2.fromOffset(56, 56), Vector2.new(0.5, 0.5), WARN, "!"
	arrow.TextColor3, arrow.Font, arrow.TextScaled, arrow.Visible = Color3.new(1, 1, 1), Enum.Font.GothamBlack, true, false
	Instance.new("UICorner", arrow).CornerRadius = UDim.new(1, 0)
	arrow.Parent = hud.gui
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local cam = workspace.CurrentCamera
		if not anchor.Parent or not cam then conn:Disconnect(); arrow:Destroy(); return end
		local sp, onScreen = cam:WorldToViewportPoint(anchor.Position)
		local vs = cam.ViewportSize
		if onScreen and sp.X > 0 and sp.X < vs.X and sp.Y > 0 and sp.Y < vs.Y then arrow.Visible = false; return end
		local c = vs / 2
		local d = Vector2.new(sp.X, sp.Y) - c
		if sp.Z < 0 then d = -d end
		if d.Magnitude < 1 then d = Vector2.new(0, -1) end
		local m = 44
		local k = math.min((c.X - m) / math.max(math.abs(d.X), 1e-3), (c.Y - m) / math.max(math.abs(d.Y), 1e-3))
		local at = c + d * k
		arrow.Position, arrow.Visible = UDim2.fromOffset(at.X, at.Y), true
	end)
	task.delay(lead + 1, function() if conn.Connected then conn:Disconnect() end; arrow:Destroy() end)
end

--- ART-61 first Shellback of the match: its own audio cue (always) and the name card (first matches only; text nil = audio only).
function Signals.intro(enemyId: string, text: string?)
	juice.sfx("clang")
	task.delay(0.35, function() juice.sfx("clang2") end)
	if text then hud:banner(text, 3, 2.5, { bg = Color3.fromRGB(240, 226, 190), fg = Color3.fromRGB(40, 30, 20) }) end
end

--- ART-61 armoured hit number: grey with a shield mark when armour cut it, white when the hit clearly got through.
function Signals.hit(pos: Vector3, amount: number, armoured: boolean)
	if not juice.allow("hitNums") then return end
	local anchor = Instance.new("Part")
	anchor.Anchored, anchor.CanCollide, anchor.CanQuery, anchor.CanTouch, anchor.Transparency, anchor.Size = true, false, false, false, 1, Vector3.one
	anchor.Position = pos + Vector3.new(math.random() * 2 - 1, 1, math.random() * 2 - 1)
	local g = Instance.new("BillboardGui")
	g.Size, g.AlwaysOnTop, g.MaxDistance = UDim2.fromOffset(64, 22), true, 160
	local l = Instance.new("TextLabel")
	l.Size, l.BackgroundTransparency = UDim2.fromScale(1, 1), 1
	l.Text = if armoured then `◈{amount}` else tostring(amount) -- shield glyph = "armour ate most of it"
	l.TextColor3 = if armoured then MIST else Color3.new(1, 1, 1)
	l.TextStrokeTransparency, l.Font, l.TextScaled = 0.4, Enum.Font.GothamBold, true
	l.Parent = g
	g.Parent = anchor
	anchor.Parent = workspace
	TweenService:Create(anchor, TweenInfo.new(0.6), { Position = anchor.Position + Vector3.new(0, 3, 0) }):Play()
	TweenService:Create(l, TweenInfo.new(0.6), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	Debris:AddItem(anchor, 0.7)
end

--- ART-61 plate crack: 3 shards fly off with one clang (shards, not a light burst, so it never reads as a death).
function Signals.crack(pos: Vector3)
	juice.sfx("crack")
	juice.pop(pos, "CRACK!", GLOW)
	if reduced() then return end
	for i = 1, 3 do
		local s = Instance.new("Part")
		s.Size, s.Color, s.Material = Vector3.new(1.6, 0.4, 1.2), Color3.fromRGB(176, 140, 60), Enum.Material.Metal
		s.Anchored, s.CanCollide, s.CanQuery, s.CanTouch = true, false, false, false
		s.CFrame = CFrame.new(pos) * CFrame.Angles(0, i * 2.1, 0.4)
		s.Parent = workspace
		local dir = Vector3.new(math.cos(i * 2.1), 0, math.sin(i * 2.1))
		TweenService:Create(s, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ CFrame = CFrame.new(pos + dir * 5 + Vector3.new(0, -2, 0)) * CFrame.Angles(1.5, i, 0), Transparency = 1 }):Play()
		Debris:AddItem(s, 0.7)
	end
end

--- ART-64 last stand: hero light +50% brightness, +4 range, breathing; a few rising sparks. Client-only; no stat.
local glow = { on = false }
local function heroLight(char)
	local r = char and char:FindFirstChild("HumanoidRootPart")
	if not r then return nil end
	local l = r:FindFirstChild("LastStandLight")
	if not l then
		l = Instance.new("PointLight")
		l.Name, l.Color, l.Brightness, l.Range, l.Enabled = "LastStandLight", GLOW, 0, 10, false
		l.Parent = r
	end
	return l
end
function Signals.lastStand(on: boolean)
	if on == glow.on then return end
	glow.on = on
	if not on then
		for _, pl in Players:GetPlayers() do
			local l = heroLight(pl.Character)
			if l then l.Enabled = false end
		end
		return
	end
	task.spawn(function()
		local t = 0
		while glow.on do
			for _, pl in Players:GetPlayers() do
				local l = heroLight(pl.Character)
				if l then
					l.Enabled = true
					l.Range = 14
					l.Brightness = if reduced() then 1.5 else 1.5 + 0.5 * math.sin(t * math.pi) -- 2 s breathing
					if not reduced() and math.random() < 0.15 then juice.burst(l.Parent.Position + Vector3.new(0, 2, 0), GLOW, 1.2) end
				end
			end
			t += 0.1
			task.wait(0.1)
		end
	end)
end

function Signals.start(h, j)
	hud, juice = h, j
	edges = buildEdges(h.gui)
end

return Signals
