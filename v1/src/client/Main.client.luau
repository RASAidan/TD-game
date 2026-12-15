--!nonstrict
-- Client: input state (placing / selecting / camera), placement ghost, beam fx. Server decides every outcome.
-- Input rule (§16.6): a tap only acts if the pointer barely moved (camera drag never places/selects) and the UI did not consume it.
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local ContextActionService = game:GetService("ContextActionService")
local Debris = game:GetService("Debris")
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.V1.Config)
local Net = require(RS.V1.Net)
local Placement = require(RS.V1.Placement)
local CameraController = require(script.Parent:WaitForChild("CameraController"))
local Hud = require(script.Parent:WaitForChild("Hud"))
local HeroControls = require(script.Parent:WaitForChild("HeroControls"))
local Juice = require(script.Parent:WaitForChild("Juice"))
local Signals = require(script.Parent:WaitForChild("Signals"))
require(script.Parent:WaitForChild("DebugOverlay")).start()
-- Declutter: the default chat window and backpack overlap the match HUD.
pcall(function() game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.Chat, false) end)
pcall(function() game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false) end)
pcall(function() game:GetService("TextChatService").ChatWindowConfiguration.Enabled = false end)

local remotes = Net.get()
local player = Players.LocalPlayer
CameraController.start()

local placing: string? = nil
local selected: Model? = nil
local ghostCell: Vector3? = nil
local battle = workspace:WaitForChild("V1Battle")

Juice.watchEnemies(battle:WaitForChild("Enemies"))
if Config.LOOK.enabled then -- shaped 3D towers and creatures, place/upgrade/sell sounds (client only)
	local Look = require(script.Parent:WaitForChild("Look"))
	Look.watchEnemies(battle:WaitForChild("Enemies"))
	Look.watchTowers(battle:WaitForChild("Towers"), Juice.sfx)
end
require(RS.V1:WaitForChild("Audio")).startBattle(battle, remotes.State) -- music + wave/victory/defeat stingers (silent until uploaded)

local function send(t) remotes.Request:FireServer(t) end
task.delay(2, function() -- device report (analytics only; server sanitises, never used for gameplay); delayed past the request rate limit
	local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.zero
	send({ type = "device", dev = { touch = UIS.TouchEnabled, kb = UIS.KeyboardEnabled, pad = UIS.GamepadEnabled, vr = UIS.VREnabled, w = vp.X, h = vp.Y } })
end)
local hud
local function setPlacing(id)
	placing = if id == placing then nil else id
	hud:setPlacing(placing)
	if placing then selected = nil; hud:select(nil) end
end

local function cycle(list, cur)
	return list[(table.find(list, cur) or 0) % #list + 1]
end

hud = Hud.new({
	onBuild = setPlacing,
	onLeave = function() send({ type = "leave" }) end,
	onFeedback = function(text) send({ type = "feedback", text = text }) end,
	onTut = function(step) send({ type = "tut", step = step }) end,
	onFelt = function(v, at) send({ type = "felt", v = v, at = at }) end,
	onVote = function(i) hud:setVote(i); send({ type = "vote", index = i }) end,
	onHost = function()
		local p = hud.last and hud.last.phase
		send({ type = if p == "Lobby" then "start" elseif p == "Preparation" then "nextWave" else "restart" })
	end,
	onAgain = function() -- ART-63: host = one-tap new match; others = toggle "Ready for rematch"
		local st = hud.last
		if st and st.hostId == player.UserId then send({ type = "restart" })
		else hud.readySent = not hud.readySent; send({ type = "ready" }) end
	end,
	onLobby = function() send({ type = "restart", lobby = true }) end,
	onSecondWind = function() send({ type = "secondWind" }) end,
	onMode = function()
		local cur = hud.last and hud.last.mode or Config.DEFAULT_MODE
		local i = table.find(Config.MODE_ORDER, cur) or 1
		send({ type = "setMode", mode = Config.MODE_ORDER[i % #Config.MODE_ORDER + 1] })
	end,
	onSpeed = function() send({ type = "setSpeed", speed = cycle(Config.MATCH.speeds, hud.last.speed) }) end,
	onUpgrade = function()
		if not selected then return end
		local id, opts = selected:GetAttribute("TowerId"), selected:GetAttribute("PerkOptions") or ""
		if opts == "" then send({ type = "upgrade", id = id }); return end
		hud.perkFor = selected
		hud:showPerks(opts, function(perk) send({ type = "upgrade", id = id, perk = perk }) end)
	end,
	onSell = function() if selected then send({ type = "sell", id = selected:GetAttribute("TowerId") }) end end,
	onTarget = function()
		if selected then send({ type = "target", id = selected:GetAttribute("TowerId"), mode = cycle(Config.TARGETING, selected:GetAttribute("Targeting")) }) end
	end,
	onCamera = function() CameraController.toggle(); hud:setCameraText(CameraController.isTactical()) end,
	onDare = function() send({ type = "dare" }) end,
	onOverdrive = function() if selected then send({ type = "overdrive", id = selected:GetAttribute("TowerId") }) end end,
})
-- Q = Overdrive the selected tower (Config.FUN.overdrive)
ContextActionService:BindAction("V1Overdrive", function(_, st)
	if st == Enum.UserInputState.Begin and selected then send({ type = "overdrive", id = selected:GetAttribute("TowerId") }) end
	return Enum.ContextActionResult.Pass
end, false, Enum.KeyCode.Q)
local onHeroFx = HeroControls.start(send)
Signals.start(hud, Juice)
remotes.State.OnClientEvent:Connect(function(st)
	hud:setState(st)
	Signals.lastStand(Config.LAST_STAND.enabled and st.phase == "WaveActive" and st.cores <= Config.LAST_STAND.cores)
end)

ContextActionService:BindAction("V1ToggleCamera", function(_, state)
	if state == Enum.UserInputState.Begin then CameraController.toggle(); hud:setCameraText(CameraController.isTactical()) end
	return Enum.ContextActionResult.Sink
end, false, Enum.KeyCode.Tab, Enum.KeyCode.ButtonY)
ContextActionService:BindAction("V1Cancel", function(_, state)
	if state == Enum.UserInputState.Begin then setPlacing(placing) ; selected = nil; hud:select(nil) end
	return Enum.ContextActionResult.Pass
end, false, Enum.KeyCode.Escape, Enum.KeyCode.ButtonB) -- not Q: Q is Overdrive, and Cancel (bound later, runs first) cleared the selection so Overdrive on Q never fired

-- Ghost + range ring (presentation)
local ghost = Instance.new("Part")
ghost.Anchored, ghost.CanCollide, ghost.CanQuery, ghost.CanTouch, ghost.Transparency = true, false, false, false, 0.5
ghost.Size = Vector3.new(6, 6, 6)
local ring = Instance.new("Part")
ring.Anchored, ring.CanCollide, ring.CanQuery, ring.CanTouch = true, false, false, false
ring.Shape, ring.Material, ring.Transparency = Enum.PartType.Cylinder, Enum.Material.Neon, 0.8

local function showRing(pos: Vector3, range: number, color: Color3)
	ring.Size = Vector3.new(0.2, range * 2, range * 2)
	ring.Color = color
	ring.CFrame = CFrame.new(pos.X, 0.15, pos.Z) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = workspace
end

local function towerPositions()
	local out = {}
	for _, m in battle.Towers:GetChildren() do if m.PrimaryPart then table.insert(out, m.PrimaryPart.Position) end end
	return out
end

-- Input.Position excludes the top-bar inset, ViewportPointToRay includes it: the old code placed ~36px off from the ghost.
local GuiService = game:GetService("GuiService")
local function viewportPos(input: InputObject): Vector2
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.MouseMovement then
		return UIS:GetMouseLocation()
	end
	return Vector2.new(input.Position.X, input.Position.Y) + GuiService:GetGuiInset()
end

local function floorPoint(x: number, y: number): Vector3?
	local ray = workspace.CurrentCamera:ViewportPointToRay(x, y)
	if ray.Direction.Y >= -1e-3 then return nil end
	return ray.Origin + ray.Direction * (-ray.Origin.Y / ray.Direction.Y)
end

local function moveGhost(x: number, y: number)
	local p = floorPoint(x, y)
	if not p then return end
	ghostCell = Vector3.new(Placement.snap(p.X), 0, Placement.snap(p.Z))
end

RunService.RenderStepped:Connect(function()
	if placing then
		if UIS.MouseEnabled and not UIS.TouchEnabled then
			local m = UIS:GetMouseLocation()
			moveGhost(m.X, m.Y)
		end
		if ghostCell then
			local def = Config.TOWERS[placing]
			local ok = Placement.validate(ghostCell.X, ghostCell.Z, towerPositions())
			local col = if ok then Color3.fromRGB(90, 220, 110) else Color3.fromRGB(230, 80, 80)
			ghost.Color, ghost.Size = col, def.visual.size
			ghost.Position = ghostCell + Vector3.new(0, def.visual.size.Y / 2, 0)
			ghost.Parent = workspace
			showRing(ghostCell, def.range, col)
		end
	else
		ghost.Parent = nil
		if selected and selected.Parent then
			showRing(selected.PrimaryPart.Position, selected:GetAttribute("Range"), Color3.fromRGB(255, 220, 90))
		else
			ring.Parent = nil
		end
	end
end)

-- Tap handling
local downPos: Vector2? = nil
UIS.InputBegan:Connect(function(input, processed)
	if processed then return end
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		downPos = Vector2.new(input.Position.X, input.Position.Y)
	end
end)
UIS.InputEnded:Connect(function(input)
	if not downPos then return end
	local d = (Vector2.new(input.Position.X, input.Position.Y) - downPos).Magnitude
	downPos = nil
	if d > Config.CAMERA.tapMaxMovePx then return end
	if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then return end
	local vp = viewportPos(input)
	local ray = workspace.CurrentCamera:ViewportPointToRay(vp.X, vp.Y)
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 600)
	local m = hit and hit.Instance:FindFirstAncestorOfClass("Model")
	local towerHit = if m and m:GetAttribute("IsTower") then m else nil
	-- Tapping an existing tower always works: it leaves placement mode and selects that tower (no need to cancel first).
	if placing and not towerHit then
		local before = ghostCell
		moveGhost(vp.X, vp.Y)
		-- touch: first tap previews, second tap on the same cell confirms. Mouse: click confirms the hovered cell.
		if ghostCell and (UIS.MouseEnabled and not UIS.TouchEnabled or before == ghostCell) then
			local ok = Placement.validate(ghostCell.X, ghostCell.Z, towerPositions())
			send({ type = "place", id = placing, x = ghostCell.X, z = ghostCell.Z })
			-- After a valid placement, leave placement mode so the next tap selects or builds something else.
			-- Hold Shift (mouse) to keep placing the same tower. An invalid tap stays armed so the player can retry.
			if ok and not UIS:IsKeyDown(Enum.KeyCode.LeftShift) then
				ghostCell = nil
				setPlacing(placing)
			end
		end
		return
	end
	if placing then setPlacing(placing) end
	selected = towerHit
	hud:select(selected)
end)

-- Server effects (presentation only)
remotes.Fx.OnClientEvent:Connect(function(kind, a, b, color, radius)
	if kind == "toast" then
		hud:toast(a)
		local low = string.lower(a)
		if string.find(low, "stolen") then hud:banner(string.upper(a), 1, 3, { bg = Color3.fromRGB(150, 40, 40) }) end -- priority 1
		if string.find(low, "stolen") or string.find(low, "core lost") or string.find(low, "boss wave") or string.find(low, "siege breaker") then Juice.sfx("alarm")
		elseif string.find(low, "cleared") or string.find(low, "gilded") or string.find(low, "recovered") or string.find(low, "early call") or string.find(low, "dare accepted") then Juice.sfx("reward") end
		return
	end
	if kind == "burstWarn" then Signals.burst(a, b); return end -- a = spawn point, b = { enemy, lore, count, spawnAt }
	if kind == "intro" then Signals.intro(a, b); return end -- a = enemy id, b = name card text or nil
	if kind == "hit" then Signals.hit(a, b, color); return end -- a = pos, b = damage, color = true when armour cut it
	if kind == "crack" then Signals.crack(a); return end
	if kind == "combo" then hud:combo(a, b); Juice.sfx("reward"); return end -- a = combo count, b = cash bonus
	if kind == "pop" then -- kill: a = position, b = text, color = tint, radius = burst size
		Juice.sfx(if string.sub(b, 1, 1) == "+" then "kill" elseif b == "SHATTER" then "frost" else "reward")
		Juice.pop(a, b, color)
		if radius and radius > 0 then Juice.burst(a, color, radius) end
		return
	end
	if kind == "charge" then onHeroFx(kind, a); return end
	if kind == "telegraph" then -- boss attack warning: red ring that fills over the windup (a = pos, b = radius, color = seconds)
		Juice.sfx("boom")
		local r, secs = b, color
		local ringT = Instance.new("Part")
		ringT.Anchored, ringT.CanCollide, ringT.CanQuery, ringT.CanTouch = true, false, false, false
		ringT.Shape, ringT.Material, ringT.Color, ringT.Transparency = Enum.PartType.Cylinder, Enum.Material.Neon, Color3.fromRGB(255, 60, 60), 0.75
		ringT.Size = Vector3.new(0.3, r * 2, r * 2)
		ringT.CFrame = CFrame.new(a.X, 0.2, a.Z) * CFrame.Angles(0, 0, math.rad(90))
		ringT.Parent = workspace
		game:GetService("TweenService"):Create(ringT, TweenInfo.new(secs), { Transparency = 0.3 }):Play()
		Debris:AddItem(ringT, secs + 0.2)
		return
	end
	if kind ~= "shot" then return end
	if not Juice.allow("beams") then return end -- phone budget: drop cosmetic beams, never gameplay
	if radius and radius > 0 then Juice.sfx("blast")
	elseif color == Config.TOWERS.frost_deep.beam or color == Config.TOWERS.frost_mark.beam then Juice.sfx("frost") end
	local len = (b - a).Magnitude
	local beam = Instance.new("Part")
	beam.Anchored, beam.CanCollide, beam.CanQuery, beam.CanTouch = true, false, false, false
	beam.Material, beam.Color, beam.Size = Enum.Material.Neon, color, Vector3.new(0.3, 0.3, len)
	beam.CFrame = CFrame.lookAt(a, b) * CFrame.new(0, 0, -len / 2)
	beam.Parent = workspace
	Debris:AddItem(beam, 0.1)
	if radius and radius > 0 then
		local blast = Instance.new("Part")
		blast.Anchored, blast.CanCollide, blast.CanQuery, blast.CanTouch = true, false, false, false
		blast.Shape, blast.Material, blast.Color, blast.Transparency = Enum.PartType.Ball, Enum.Material.Neon, color, 0.5
		blast.Size, blast.Position = Vector3.one * radius * 2, b
		blast.Parent = workspace
		Debris:AddItem(blast, 0.15)
	end
end)

-- Hero Inspire aura ring (Config.FUN.valor): faint gold disc under the local hero showing which towers it speeds up.
do
	local auraRing
	RunService.RenderStepped:Connect(function()
		local rad = player:GetAttribute("AuraRadius") or 0
		local c = player.Character
		local r = c and c:FindFirstChild("HumanoidRootPart")
		if rad <= 0 or not r then
			if auraRing then auraRing.Transparency = 1 end
			return
		end
		if not auraRing then
			auraRing = Instance.new("Part")
			auraRing.Name, auraRing.Anchored, auraRing.CanCollide, auraRing.CanQuery, auraRing.CanTouch = "AuraRing", true, false, false, false
			auraRing.Shape, auraRing.Material, auraRing.Color, auraRing.CastShadow = Enum.PartType.Cylinder, Enum.Material.Neon, Color3.fromRGB(255, 215, 90), false
			auraRing.Parent = workspace
		end
		auraRing.Size = Vector3.new(0.1, rad * 2, rad * 2)
		auraRing.Transparency = 0.85
		auraRing.CFrame = CFrame.new(r.Position.X, 0.15, r.Position.Z) * CFrame.Angles(0, 0, math.rad(90))
	end)
end
