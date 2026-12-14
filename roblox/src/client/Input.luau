--!strict
--[[
	Input.luau — mouse, touch and keyboard for building and selecting towers.

	  * pick a tower type (HUD button or keys 1-3), then click/tap a grass tile to build it.
	    Build mode stays on so you can place several; Q, right-click or Cancel ends it.
	  * click/tap a tower to select it (panel on the right).
	  * R upgrade, X sell, T targeting, G call wave, F speed.
	  * WASD / thumbstick moves your Keeper (normal Roblox controls).

	A see-through ghost with a range ring follows the mouse in build mode (PC only).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Lanternfall")
local Config = require(Shared:WaitForChild("Config"))
local Fixed = require(Shared:WaitForChild("Fixed"))
local Theme = require(Shared:WaitForChild("Theme"))

local Input = {}

export type Callbacks = {
	action: (payload: { [string]: any }) -> (),
	changed: () -> (), -- UI state changed (refresh HUD)
}

local S = Config.TILE_STUDS

function Input.new(cb: Callbacks)
	local state = {
		buildKind = nil :: string?,
		selectedTowerId = nil :: number?,
	}
	local latest: { [string]: any }? = nil -- last server snapshot

	-- -------------------------------------------------- ghost preview
	local ghost = Instance.new("Part")
	ghost.Name = "LanternfallGhost"
	ghost.Anchored = true
	ghost.CanCollide = false
	ghost.CanQuery = false
	ghost.CanTouch = false
	ghost.Material = Enum.Material.ForceField
	ghost.Size = Vector3.new(S * 0.8, 6, S * 0.8)
	ghost.Transparency = 1
	ghost.Parent = workspace

	local ring = Instance.new("Part")
	ring.Name = "LanternfallRange"
	ring.Shape = Enum.PartType.Cylinder
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.Material = Enum.Material.SmoothPlastic
	ring.Transparency = 1
	ring.Parent = workspace

	-- -------------------------------------------------- helpers

	local function board(): Instance?
		local root = workspace:FindFirstChild("Lanternfall")
		return root
	end

	--- Raycasts from a screen point onto the board. Returns tile x, y and the tower id if any.
	local function pick(screenPos: Vector2, viewport: boolean): (number?, number?, number?, BasePart?)
		local root = board()
		if not root then
			return nil, nil, nil, nil
		end
		local cam = workspace.CurrentCamera
		local ray = if viewport then cam:ViewportPointToRay(screenPos.X, screenPos.Y) else cam:ScreenPointToRay(screenPos.X, screenPos.Y)
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { root:FindFirstChild("Board") :: Instance, root:FindFirstChild("Towers") :: Instance }
		local hit = workspace:Raycast(ray.Origin, ray.Direction * 1000, params)
		if not hit then
			return nil, nil, nil, nil
		end
		local p = hit.Instance
		local tx = p:GetAttribute("TX") :: number?
		local ty = p:GetAttribute("TY") :: number?
		local towerId = p:GetAttribute("TowerId") :: number?
		if tx and ty and not towerId and latest then
			for _, t in latest.towers do
				if t.tx == tx and t.ty == ty then
					towerId = t.id
				end
			end
		end
		return tx, ty, towerId, p :: BasePart
	end

	local function selectBuild(kind: string?)
		if kind and latest then
			local def = Config.TOWERS[kind]
			if not table.find(latest.colors, def.color) then
				return -- locked
			end
		end
		state.buildKind = if state.buildKind == kind then nil else kind
		if state.buildKind then
			state.selectedTowerId = nil
		end
		cb.changed()
	end

	local function deselect()
		state.buildKind = nil
		state.selectedTowerId = nil
		cb.changed()
	end

	local function click(screenPos: Vector2)
		local tx, ty, towerId = pick(screenPos, false)
		if tx == nil or ty == nil then
			return
		end
		if towerId then
			state.buildKind = nil
			state.selectedTowerId = towerId
			cb.changed()
		elseif state.buildKind then
			cb.action({ type = "build", kind = state.buildKind, x = tx, y = ty })
		else
			state.selectedTowerId = nil
			cb.changed()
		end
	end

	-- -------------------------------------------------- input events

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
			click(Vector2.new(input.Position.X, input.Position.Y))
		elseif t == Enum.UserInputType.MouseButton2 then
			deselect()
		elseif t == Enum.UserInputType.Keyboard then
			local k = input.KeyCode
			local sel = state.selectedTowerId
			if k == Enum.KeyCode.One then
				selectBuild(Config.TOWER_ORDER[1])
			elseif k == Enum.KeyCode.Two then
				selectBuild(Config.TOWER_ORDER[2])
			elseif k == Enum.KeyCode.Three then
				selectBuild(Config.TOWER_ORDER[3])
			elseif k == Enum.KeyCode.Q then
				deselect()
			elseif k == Enum.KeyCode.G then
				cb.action({ type = "callWave" })
			elseif k == Enum.KeyCode.F and latest then
				local i = table.find(Config.SPEEDS, latest.speed) or 1
				cb.action({ type = "setSpeed", speed = Config.SPEEDS[i % #Config.SPEEDS + 1] })
			elseif k == Enum.KeyCode.R and sel then
				cb.action({ type = "upgrade", towerId = sel })
			elseif k == Enum.KeyCode.X and sel then
				cb.action({ type = "sell", towerId = sel })
				deselect()
			elseif k == Enum.KeyCode.T and sel and latest then
				for _, tw in latest.towers do
					if tw.id == sel then
						local order = { "first", "last", "strong" }
						local i = table.find(order, tw.targeting) or 1
						cb.action({ type = "setTargeting", towerId = sel, mode = order[i % 3 + 1] })
					end
				end
			end
		end
	end)

	-- Ghost + range ring follow the mouse in build mode; ring also shows the selected tower's range.
	RunService.RenderStepped:Connect(function()
		ghost.Transparency = 1
		ring.Transparency = 1
		if not latest then
			return
		end
		local tx, ty, rangeUnits, color
		if state.buildKind and UserInputService.MouseEnabled then
			local mtx, mty, towerId, partHit = pick(UserInputService:GetMouseLocation(), true)
			if mtx and mty and not towerId and partHit then
				local def = Config.TOWERS[state.buildKind]
				tx, ty, rangeUnits = mtx, mty, def.range
				local buildable = partHit:GetAttribute("Buildable") == true
				color = Theme.light[def.color]
				ghost.Color = if buildable then color else Theme.ui.warn
				ghost.Transparency = 0.4
			end
		elseif state.selectedTowerId then
			for _, t in latest.towers do
				if t.id == state.selectedTowerId then
					tx, ty, rangeUnits = t.tx, t.ty, t.range
					color = Theme.light[Config.TOWERS[t.kind].color]
				end
			end
		end
		if tx and ty and rangeUnits then
			local w, h = Config.MAP.rows[1]:len() * S, #Config.MAP.rows * S
			local pos = Vector3.new((tx + 0.5) * S - w / 2, 0, (ty + 0.5) * S - h / 2)
			ghost.Position = pos + Vector3.new(0, 3, 0)
			local d = rangeUnits / Fixed.TILE * S * 2
			ring.Size = Vector3.new(0.05, d, d)
			ring.CFrame = CFrame.new(pos + Vector3.new(0, 0.05, 0)) * CFrame.Angles(0, 0, math.rad(90))
			ring.Color = color or Theme.ui.textLight
			ring.Transparency = 0.88
		end
	end)

	local api = {}
	api.state = state
	api.selectBuild = selectBuild
	api.deselect = deselect
	function api.setLatest(s: { [string]: any })
		latest = s
		-- Drop the selection if that tower was sold.
		if state.selectedTowerId then
			local found = false
			for _, t in s.towers do
				if t.id == state.selectedTowerId then
					found = true
				end
			end
			if not found then
				state.selectedTowerId = nil
			end
		end
	end
	return api
end

return Input
