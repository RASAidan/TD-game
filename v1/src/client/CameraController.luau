--!strict
-- Default Roblox camera = third person. Custom (Scriptable) only for tactical overview + blends.
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("V1"):WaitForChild("Config"))
local C = Config.CAMERA

local CameraController = {}
type Mode = "Third" | "ToTactical" | "Tactical" | "ToThird"
local mode: Mode = "Third"
local blend = 0
local from: CFrame = CFrame.new()
local focus = Vector3.zero
local started = false

local function root(): BasePart?
	local ch = Players.LocalPlayer.Character
	return ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function tacticalCF(f: Vector3): CFrame
	return CFrame.lookAt(f + C.tacticalOffset, f)
end

local function thirdPose(f: Vector3): CFrame
	return CFrame.lookAt(f + Vector3.new(0, 10, 18), f + Vector3.new(0, 2, 0))
end

function CameraController.isTactical(): boolean
	return mode == "Tactical" or mode == "ToTactical"
end

function CameraController.toggle()
	local cam = workspace.CurrentCamera
	if mode == "Third" then
		from, blend, mode = cam.CFrame, 0, "ToTactical"
		cam.CameraType = Enum.CameraType.Scriptable
	elseif mode == "Tactical" then
		from, blend, mode = cam.CFrame, 0, "ToThird"
	elseif mode == "ToTactical" then
		from, blend, mode = cam.CFrame, 0, "ToThird"
	elseif mode == "ToThird" then
		from, blend, mode = cam.CFrame, 0, "ToTactical"
	end
end

function CameraController.start()
	if started then return end
	started = true
	local player = Players.LocalPlayer
	player.CameraMinZoomDistance = C.thirdMinZoom
	player.CameraMaxZoomDistance = C.thirdMaxZoom
	RunService:BindToRenderStep("V1Camera", Enum.RenderPriority.Camera.Value + 1, function(dt)
		local cam = workspace.CurrentCamera
		if mode == "Third" then
			cam.FieldOfView += (C.thirdFov - cam.FieldOfView) * math.min(1, dt * 6)
			return
		end
		local r = root()
		local target = r and r.Position or focus
		focus = focus:Lerp(target, 1 - math.exp(-C.followSharpness * dt)) -- smooth follow
		if mode == "Tactical" then
			cam.CFrame = tacticalCF(focus)
			cam.FieldOfView = C.tacticalFov
			return
		end
		blend = math.min(1, blend + dt / C.blendSeconds)
		local a = blend * blend * (3 - 2 * blend) -- smoothstep
		local goal = if mode == "ToTactical" then tacticalCF(focus) else thirdPose(focus)
		cam.CFrame = from:Lerp(goal, a)
		cam.FieldOfView = (if mode == "ToTactical" then C.thirdFov else C.tacticalFov) * (1 - a)
			+ (if mode == "ToTactical" then C.tacticalFov else C.thirdFov) * a
		if blend >= 1 then
			if mode == "ToTactical" then
				mode = "Tactical"
			else
				mode = "Third"
				cam.CameraType = Enum.CameraType.Custom -- hand back to default controller
			end
		end
	end)
end

return CameraController
