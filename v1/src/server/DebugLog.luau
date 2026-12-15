--!nonstrict
-- Studio-only: mirrors server errors/warnings into a StringValue so the in-game overlay can show them (Output is not always visible).
local LogService = game:GetService("LogService")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")

local Debug = {}
function Debug.init()
	if not RunService:IsStudio() then return end
	local v = Instance.new("StringValue")
	v.Name = "V1DebugServer"
	v.Parent = RS
	local lines = {}
	LogService.MessageOut:Connect(function(msg, kind)
		if kind == Enum.MessageType.MessageError or kind == Enum.MessageType.MessageWarning then
			table.insert(lines, (if kind == Enum.MessageType.MessageError then "E " else "W ") .. string.sub(msg, 1, 220))
			if #lines > 12 then table.remove(lines, 1) end
			v.Value = table.concat(lines, "\n")
		end
	end)
end
return Debug
