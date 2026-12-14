--!nonstrict
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local NAMES = { "Request", "State", "Fx" }
local Net = {}
function Net.get()
	local folder = RS:FindFirstChild("V1Remotes")
	if RunService:IsServer() and not folder then
		folder = Instance.new("Folder")
		folder.Name = "V1Remotes"
		for _, n in NAMES do
			local r = Instance.new("RemoteEvent")
			r.Name = n
			r.Parent = folder
		end
		folder.Parent = RS
	end
	folder = folder or RS:WaitForChild("V1Remotes")
	return { Request = folder:WaitForChild("Request"), State = folder:WaitForChild("State"), Fx = folder:WaitForChild("Fx") }
end
return Net
