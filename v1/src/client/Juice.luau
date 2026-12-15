--!nonstrict
-- Game feel (presentation only): enemy health bars, kill pops (+cash), death bursts. No gameplay authority here.
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")

local Juice = {}

--- Per-second token budget for cosmetic effects (Config.FX_BUDGET). Returns false when this kind is over budget right now.
local buckets = {}
function Juice.allow(kind: string): boolean
	local cap = require(game:GetService("ReplicatedStorage").V1.Config).FX_BUDGET[kind]
	if not cap then return true end
	local now = os.clock()
	local b = buckets[kind]
	if not b then b = { tokens = cap, t = now }; buckets[kind] = b end
	b.tokens = math.min(cap, b.tokens + (now - b.t) * cap)
	b.t = now
	if b.tokens < 1 then return false end
	b.tokens -= 1
	return true
end

local function makeBar(part: BasePart)
	if part:FindFirstChild("HpBar") then return end
	local boss = part.Size.Y >= 9
	local g = Instance.new("BillboardGui")
	g.Name, g.Size, g.StudsOffsetWorldSpace, g.AlwaysOnTop = "HpBar", UDim2.fromOffset(if boss then 160 else 56, if boss then 12 else 7), Vector3.new(0, part.Size.Y / 2 + 2.5, 0), true
	g.MaxDistance = if boss then 400 else 140
	local back = Instance.new("Frame")
	back.Size, back.BackgroundColor3, back.BorderSizePixel = UDim2.fromScale(1, 1), Color3.fromRGB(20, 20, 20), 0
	back.Parent = g
	local fill = Instance.new("Frame")
	fill.Name, fill.Size, fill.BorderSizePixel = "Fill", UDim2.fromScale(1, 1), 0
	fill.BackgroundColor3 = if boss then Color3.fromRGB(220, 60, 60) else Color3.fromRGB(90, 220, 90)
	fill.Parent = back
	g.Enabled = boss -- regular enemies show the bar only once damaged
	g.Parent = part
	local function refresh()
		local f = math.clamp(part:GetAttribute("Hp") or 1, 0, 1)
		fill.Size = UDim2.fromScale(f, 1)
		if not boss then
			g.Enabled = f < 0.999
			fill.BackgroundColor3 = Color3.fromHSV(0.33 * f, 0.7, 0.9) -- green -> red
		end
	end
	part:GetAttributeChangedSignal("Hp"):Connect(refresh)
	refresh()
end

function Juice.watchEnemies(folder: Instance)
	for _, p in folder:GetChildren() do makeBar(p) end
	folder.ChildAdded:Connect(function(p) task.defer(makeBar, p) end)
end

--- Floating text that rises and fades (kill bounty, alerts).
function Juice.pop(pos: Vector3, text: string, color: Color3)
	local anchor = Instance.new("Part")
	anchor.Anchored, anchor.CanCollide, anchor.CanQuery, anchor.CanTouch, anchor.Transparency, anchor.Size = true, false, false, false, 1, Vector3.one
	anchor.Position = pos + Vector3.new(0, 4, 0)
	local g = Instance.new("BillboardGui")
	g.Size, g.AlwaysOnTop = UDim2.fromOffset(90, 26), true
	local l = Instance.new("TextLabel")
	l.Size, l.BackgroundTransparency, l.Text, l.TextColor3 = UDim2.fromScale(1, 1), 1, text, color
	l.TextStrokeTransparency, l.Font, l.TextScaled = 0.3, Enum.Font.GothamBold, true
	l.Parent = g
	g.Parent = anchor
	anchor.Parent = workspace
	TweenService:Create(anchor, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = anchor.Position + Vector3.new(0, 5, 0) }):Play()
	TweenService:Create(l, TweenInfo.new(0.9), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	Debris:AddItem(anchor, 1)
end

--- Quick expanding ring where something died.
function Juice.burst(pos: Vector3, color: Color3, size: number)
	if not Juice.allow("bursts") then return end
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.Shape, p.Material, p.Color, p.Transparency = Enum.PartType.Ball, Enum.Material.Neon, color, 0.2
	p.Size, p.Position = Vector3.one * 1.5, pos + Vector3.new(0, 2, 0)
	p.Parent = workspace
	TweenService:Create(p, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.one * size, Transparency = 1 }):Play()
	Debris:AddItem(p, 0.4)
end

--- Placeholder sound (Config.SFX). 2D, throttled per sound so rapid towers do not stack into noise.
local lastPlay = {}
function Juice.sfx(name: string)
	local SF = require(game:GetService("ReplicatedStorage").V1.Config).SFX
	local d = SF.enabled and SF[name]
	if not d or d.id == "" then return end
	local now = os.clock()
	if now - (lastPlay[name] or 0) < (d.gap or 0) then return end
	lastPlay[name] = now
	local snd = Instance.new("Sound")
	snd.SoundId, snd.Volume, snd.PlaybackSpeed = d.id, (d.vol or 1) * SF.volume, d.pitch or 1
	snd.Parent = game:GetService("SoundService")
	snd:Play()
	Debris:AddItem(snd, 4)
end

return Juice
