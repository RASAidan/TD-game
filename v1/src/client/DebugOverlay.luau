--!nonstrict
-- Studio-only error overlay (server + client errors). Hidden outside Studio.
local LogService = game:GetService("LogService")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")

local Overlay = {}
function Overlay.start()
	if not RunService:IsStudio() then return end
	local g = Instance.new("ScreenGui")
	g.Name, g.ResetOnSpawn, g.DisplayOrder = "V1Debug", false, 100
	g.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local l = Instance.new("TextLabel")
	l.Size, l.Position, l.AnchorPoint = UDim2.fromOffset(640, 150), UDim2.new(0, 8, 1, -8), Vector2.new(0, 1)
	l.BackgroundColor3, l.BackgroundTransparency, l.TextColor3 = Color3.new(0, 0, 0), 0.35, Color3.fromRGB(255, 120, 120)
	l.TextSize, l.Font, l.TextXAlignment, l.TextYAlignment, l.TextWrapped = 12, Enum.Font.Code, Enum.TextXAlignment.Left, Enum.TextYAlignment.Top, true
	l.Text, l.Visible = "", false
	l.Parent = g
	local client = {}
	local function render()
		local sv = RS:FindFirstChild("V1DebugServer")
		local text = (if sv and sv.Value ~= "" then "SERVER\n" .. sv.Value .. "\n" else "") .. (if #client > 0 then "CLIENT\n" .. table.concat(client, "\n") else "")
		l.Text, l.Visible = text, text ~= ""
	end
	LogService.MessageOut:Connect(function(msg, kind)
		if kind == Enum.MessageType.MessageError then
			table.insert(client, string.sub(msg, 1, 200))
			if #client > 6 then table.remove(client, 1) end
			render()
		end
	end)
	task.spawn(function()
		local sv = RS:WaitForChild("V1DebugServer", 10)
		if sv then sv:GetPropertyChangedSignal("Value"):Connect(render) end
	end)
end
return Overlay
