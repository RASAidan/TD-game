--!strict
-- Step 0 client: camera toggle (Tab / DPadUp-ButtonY / on-screen button) + tap-to-select tower.
-- Input rule (§16.6): taps only select if the pointer barely moved (camera drag never selects),
-- and never when the UI consumed the input.
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS:WaitForChild("V1"):WaitForChild("Config"))
local CameraController = require(script.Parent:WaitForChild("CameraController"))

local player = Players.LocalPlayer
CameraController.start()

-- UI
local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn, gui.IgnoreGuiInset, gui.DisplayOrder = "Step0Gui", false, true, 1
gui.Parent = player:WaitForChild("PlayerGui")

local btn = Instance.new("TextButton")
btn.Size, btn.Position, btn.AnchorPoint = UDim2.fromOffset(120, 48), UDim2.new(1, -16, 1, -16), Vector2.new(1, 1)
btn.Text, btn.TextScaled, btn.BackgroundColor3, btn.TextColor3 = "Tactical (Tab)", true, Color3.fromRGB(30, 40, 60), Color3.new(1, 1, 1)
btn.Parent = gui
Instance.new("UICorner").Parent = btn

local panel = Instance.new("TextLabel")
panel.Size, panel.Position = UDim2.fromOffset(220, 90), UDim2.new(0, 16, 0.5, 0)
panel.AnchorPoint, panel.Visible, panel.TextWrapped = Vector2.new(0, 0.5), false, true
panel.BackgroundColor3, panel.TextColor3, panel.TextScaled = Color3.fromRGB(30, 40, 60), Color3.new(1, 1, 1), true
panel.Parent = gui
Instance.new("UICorner").Parent = panel

local function toggle()
	CameraController.toggle()
	btn.Text = CameraController.isTactical() and "Third person (Tab)" or "Tactical (Tab)"
end
btn.Activated:Connect(toggle)
ContextActionService:BindAction("V1ToggleCamera", function(_, state)
	if state == Enum.UserInputState.Begin then toggle() end
	return Enum.ContextActionResult.Sink
end, false, Enum.KeyCode.Tab, Enum.KeyCode.ButtonY)

-- Selection (client presentation only; no gameplay outcome depends on it)
local highlight = Instance.new("Highlight")
highlight.FillTransparency, highlight.OutlineColor = 0.7, Color3.fromRGB(255, 220, 90)
local ring = Instance.new("Part")
ring.Anchored, ring.CanCollide, ring.CanQuery, ring.CanTouch = true, false, false, false
ring.Shape, ring.Material, ring.Color, ring.Transparency = Enum.PartType.Cylinder, Enum.Material.Neon, Color3.fromRGB(255, 220, 90), 0.7
ring.Size = Vector3.new(0.2, Config.TOWER.range * 2, Config.TOWER.range * 2)

local function select(model: Model?)
	if model then
		highlight.Adornee, highlight.Parent = model, model
		local pos = (model.PrimaryPart :: BasePart).Position
		ring.CFrame = CFrame.new(pos.X, 0.15, pos.Z) * CFrame.Angles(0, 0, math.rad(90))
		ring.Parent = workspace
		panel.Text = `{model:GetAttribute("DisplayName")}\nRange {model:GetAttribute("Range")}`
		panel.Visible = true
	else
		highlight.Adornee, highlight.Parent, ring.Parent, panel.Visible = nil, nil, nil, false
	end
end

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
	local cam = workspace.CurrentCamera
	local ray = cam:ViewportPointToRay(input.Position.X, input.Position.Y)
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 500)
	local m = hit and hit.Instance:FindFirstAncestorOfClass("Model")
	select(if m and m:GetAttribute("IsTower") then m else nil)
end)
