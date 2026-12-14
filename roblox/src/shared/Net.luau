--!strict
--[[
	Net.luau — the RemoteEvents between server and clients, in one place.

	  Action  client -> server   { type = "build" | "upgrade" | ... }   (server validates everything)
	  Shop    client -> server   itemKey: string                         (asks the server to prompt a purchase)
	  State   server -> client   HUD snapshot table, ~5 times per second
	  Toast   server -> client   (text: string, colorHex: string?)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FOLDER_NAME = "LanternfallRemotes"
local NAMES = { "Action", "Shop", "State", "Toast" }

export type Remotes = {
	Action: RemoteEvent,
	Shop: RemoteEvent,
	State: RemoteEvent,
	Toast: RemoteEvent,
}

local Net = {}

--- Server: creates the remotes (once). Client: waits for them.
function Net.get(): Remotes
	local folder: Instance
	if RunService:IsServer() then
		folder = ReplicatedStorage:FindFirstChild(FOLDER_NAME) or Instance.new("Folder")
		folder.Name = FOLDER_NAME
		for _, name in NAMES do
			if not folder:FindFirstChild(name) then
				local r = Instance.new("RemoteEvent")
				r.Name = name
				r.Parent = folder
			end
		end
		folder.Parent = ReplicatedStorage
	else
		folder = ReplicatedStorage:WaitForChild(FOLDER_NAME)
	end
	return {
		Action = folder:WaitForChild("Action") :: RemoteEvent,
		Shop = folder:WaitForChild("Shop") :: RemoteEvent,
		State = folder:WaitForChild("State") :: RemoteEvent,
		Toast = folder:WaitForChild("Toast") :: RemoteEvent,
	}
end

return Net
