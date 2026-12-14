--!strict
--[[
	CameraRig.luau — a tilted top-down camera over the board that gently follows your hero.
	Mouse wheel zooms. Tune the numbers below.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local OFFSET = Vector3.new(0, 78, 46) -- camera position relative to the point it looks at
local FOLLOW = 0.3 -- 0 = fixed on board centre, 1 = locked on hero
local ZOOM_MIN, ZOOM_MAX = 0.55, 1.4
local FOV = 55

local CameraRig = {}

function CameraRig.start()
	local camera = workspace.CurrentCamera
	local zoom = 1
	local focus = Vector3.zero

	UserInputService.InputChanged:Connect(function(input, processed)
		if not processed and input.UserInputType == Enum.UserInputType.MouseWheel then
			zoom = math.clamp(zoom - input.Position.Z * 0.08, ZOOM_MIN, ZOOM_MAX)
		end
	end)

	RunService:BindToRenderStep("LanternfallCamera", Enum.RenderPriority.Camera.Value + 1, function(dt)
		camera = workspace.CurrentCamera
		camera.CameraType = Enum.CameraType.Scriptable
		camera.FieldOfView = FOV
		local character = Players.LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local target = Vector3.zero
		if root then
			target = Vector3.new(root.Position.X, 0, root.Position.Z) * FOLLOW
		end
		focus = focus:Lerp(target, math.min(1, dt * 4))
		camera.CFrame = CFrame.lookAt(focus + OFFSET * zoom, focus)
	end)
end

return CameraRig
