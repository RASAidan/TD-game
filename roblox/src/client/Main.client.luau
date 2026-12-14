--!strict
-- Entry point for each player. Wires the camera, input and HUD to the server's remotes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Lanternfall")
local Net = require(Shared:WaitForChild("Net"))

local CameraRig = require(script.Parent:WaitForChild("CameraRig"))
local Hud = require(script.Parent:WaitForChild("Hud"))
local Input = require(script.Parent:WaitForChild("Input"))

local remotes = Net.get()
local latest: { [string]: any }? = nil

local hud: any
local input: any

local function refresh()
	if latest then
		hud.update(latest, input.state)
	end
end

local function sendAction(payload: { [string]: any })
	remotes.Action:FireServer(payload)
end

input = Input.new({ action = sendAction, changed = refresh })
hud = Hud.new({
	action = sendAction,
	selectBuild = input.selectBuild,
	deselect = input.deselect,
	shop = function(key: string)
		remotes.Shop:FireServer(key)
	end,
})

remotes.State.OnClientEvent:Connect(function(state)
	latest = state
	input.setLatest(state)
	refresh()
end)

remotes.Toast.OnClientEvent:Connect(function(text: string, colorHex: string?)
	hud.toast(text, colorHex)
end)

CameraRig.start()
