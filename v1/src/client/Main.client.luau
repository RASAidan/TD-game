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

local remotes = Net.get()
local player = Players.LocalPlayer
CameraController.start()

local placing: string? = nil
local selected: Model? = nil
local ghostCell: Vector3? = nil
local battle = workspace:WaitForChild("V1Battle")

local function send(t) remotes.Request:FireServer(t) end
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
	onVote = function(i) hud:setVote(i); send({ type = "vote", index = i }) end,
	onHost = function()
		local p = hud.last and hud.last.phase
		send({ type = if p == "Lobby" then "start" elseif p == "Preparation" then "nextWave" else "restart" })
	end,
	onSpeed = function() send({ type = "setSpeed", speed = cycle(Config.MATCH.speeds, hud.last.speed) }) end,
	onUpgrade = function() if selected then send({ type = "upgrade", id = selected:GetAttribute("TowerId") }) end end,
	onSell = function() if selected then send({ type = "sell", id = selected:GetAttribute("TowerId") }) end end,
	onTarget = function()
		if selected then send({ type = "target", id = selected:GetAttribute("TowerId"), mode = cycle(Config.TARGETING, selected:GetAttribute("Targeting")) }) end
	end,
	onCamera = function() CameraController.toggle(); hud:setCameraText(CameraController.isTactical()) end,
})
local onHeroFx = HeroControls.start(send)
remotes.State.OnClientEvent:Connect(function(st) hud:setState(st) end)

ContextActionService:BindAction("V1ToggleCamera", function(_, state)
	if state == Enum.UserInputState.Begin then CameraController.toggle(); hud:setCameraText(CameraController.isTactical()) end
	return Enum.ContextActionResult.Sink
end, false, Enum.KeyCode.Tab, Enum.KeyCode.ButtonY)
ContextActionService:BindAction("V1Cancel", function(_, state)
	if state == Enum.UserInputState.Begin then setPlacing(placing) ; selected = nil; hud:select(nil) end
	return Enum.ContextActionResult.Pass
end, false, Enum.KeyCode.Q, Enum.KeyCode.ButtonB)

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
	if placing then
		local before = ghostCell
		moveGhost(input.Position.X, input.Position.Y)
		-- touch: first tap previews, second tap on the same cell confirms. Mouse: click confirms the hovered cell.
		if ghostCell and (UIS.MouseEnabled and not UIS.TouchEnabled or before == ghostCell) then
			send({ type = "place", id = placing, x = ghostCell.X, z = ghostCell.Z })
		end
		return
	end
	local ray = workspace.CurrentCamera:ViewportPointToRay(input.Position.X, input.Position.Y)
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 600)
	local m = hit and hit.Instance:FindFirstAncestorOfClass("Model")
	selected = if m and m:GetAttribute("IsTower") then m else nil
	hud:select(selected)
end)

-- Server effects (presentation only)
remotes.Fx.OnClientEvent:Connect(function(kind, a, b, color, radius)
	if kind == "toast" then hud:toast(a); return end
	if kind == "charge" then onHeroFx(kind, a); return end
	if kind == "telegraph" then -- boss attack warning: red ring that fills over the windup (a = pos, b = radius, color = seconds)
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
