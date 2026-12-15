--!nonstrict
-- Hero buttons + keys (E mode, V mount, F attack, Z bash, X war cry, C charge; pad L1 mode, R1 horse, X bash). Display only: server decides.
-- Cooldowns come from Player attributes (server time), so the buttons can never be used to skip them.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CAS = game:GetService("ContextActionService")
local player = Players.LocalPlayer
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("V1"):WaitForChild("Config"))
local UiScale = require(script.Parent.UiScale)
local UIS = game:GetService("UserInputService")

local HeroControls = {}
local BG = Color3.fromRGB(28, 36, 54)

local DEFS = {
	{ type = "mode",   key = Enum.KeyCode.E, pad = Enum.KeyCode.ButtonL1, label = "Wall/Mobile", cd = "CdMode" },
	{ type = "mount",  key = Enum.KeyCode.V, pad = Enum.KeyCode.ButtonR1, label = "Horse",      cd = "CdMount", toggle = true },
	{ type = "attack", key = Enum.KeyCode.F, label = "Attack",     cd = "CdAttack" },
	{ type = "bash",   key = Enum.KeyCode.Z, pad = Enum.KeyCode.ButtonX, label = "Bash",       cd = "CdBash" },
	{ type = "cry",    key = Enum.KeyCode.X, label = "War Cry",    cd = "CdCry" },
	{ type = "charge", key = Enum.KeyCode.C, label = "Charge",     cd = "CdCharge" },
}

function HeroControls.start(send)
	local g = Instance.new("ScreenGui")
	g.Name, g.ResetOnSpawn, g.IgnoreGuiInset, g.DisplayOrder = "HeroHudGui", false, true, 1
	g.Parent = player:WaitForChild("PlayerGui")
	pcall(function() g.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets end)
	g = UiScale.root(g) -- same scaled canvas as the match HUD (phone layout)
	local lift = if UiScale.touchOnly() then 120 else 0 -- clear of the jump button

	local info = Instance.new("TextLabel")
	info.Size, info.Position, info.BackgroundColor3, info.TextColor3 = UDim2.fromOffset(300, 32), UDim2.new(0, 12, 0, 52), BG, Color3.new(1, 1, 1)
	info.TextScaled, info.Font = true, Enum.Font.GothamBold
	info.Parent = g
	Instance.new("UITextSizeConstraint", info).MaxTextSize = 20
	Instance.new("UICorner").Parent = info

	local buttons = {}
	local shown = 0
	for _, d in DEFS do
		if Config.HERO.disabled[d.type] then continue end -- parked skills: no button, no key
		shown += 1
		local i = shown
		local b = Instance.new("TextButton")
		b.Size = UDim2.fromOffset(84, 52)
		b.Position = UDim2.new(1, -12 - ((i - 1) % 3) * 90, 1, -246 - lift - math.floor((i - 1) / 3) * 58)
		b.AnchorPoint, b.BackgroundColor3, b.TextColor3 = Vector2.new(1, 1), BG, Color3.new(1, 1, 1)
		b.TextScaled, b.Font, b.Text = true, Enum.Font.GothamBold, d.label
		Instance.new("UITextSizeConstraint", b).MaxTextSize = 20
		b.Parent = g
		Instance.new("UICorner").Parent = b
		b.Activated:Connect(function() send({ type = d.type }) end)
		buttons[d] = b
		CAS:BindAction("V1Hero_" .. d.type, function(_, st)
			if st == Enum.UserInputState.Begin then send({ type = d.type }) end
			return Enum.ContextActionResult.Pass
		end, false, d.key, d.pad) -- d.pad nil = keyboard only
	end

	RunService.RenderStepped:Connect(function()
		local now = workspace:GetServerTimeNow()
		local mode = player:GetAttribute("Mode") or "Mobile"
		local down = player:GetAttribute("Defeated")
		local mounted = player:GetAttribute("Mounted")
		info.Text = if down then "DEFEATED - respawning"
			else `{mode}  HP {player:GetAttribute("Hp") or 0}/{player:GetAttribute("MaxHp") or 0}`
				.. (if mounted then `  Horse {player:GetAttribute("MountHp")}` else "")
				.. (if player:GetAttribute("ValorLv") then `  Valor {player:GetAttribute("ValorLv")}` .. (if player:GetAttribute("ValorNext") then ` ({player:GetAttribute("Valor")}/{player:GetAttribute("ValorNext")})` else " MAX") else "")
		for d, b in buttons do
			local left = (player:GetAttribute(d.cd) or 0) - now
			local text = d.label
			if d.type == "mount" and mounted then text = "Dismount" end
			if d.type == "mode" then text = if mode == "Wall" then "Mobile" else "Wall" end
			if UIS.KeyboardEnabled then text ..= ` [{d.key.Name}]` end -- key hints only where there is a keyboard (not on phones)
			b.Text = if left > 0 and not (d.type == "mount" and mounted) then `{text}\n{math.ceil(left)}` else text
			b.BackgroundColor3 = if left > 0 or down then Color3.fromRGB(60, 60, 70) else BG
		end
	end)

	-- Charge dash (presentation; server already applied the hit)
	return function(kind, vec)
		if kind ~= "charge" then return end
		local c = player.Character
		local r = c and c:FindFirstChild("HumanoidRootPart")
		if r then r.AssemblyLinearVelocity = Vector3.new(vec.X, r.AssemblyLinearVelocity.Y, vec.Z) end
	end
end
return HeroControls
