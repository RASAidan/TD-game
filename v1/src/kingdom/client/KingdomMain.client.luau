--!nonstrict
-- Kingdom client: main menu, resource bar, building panel, daily reward, town visuals (drawn from this player's own data).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS:WaitForChild("V1"):WaitForChild("Config"))
local remotes = RS:WaitForChild("V1Kingdom")
local player = Players.LocalPlayer
require(script.Parent:WaitForChild("DebugOverlay")).start()
require(RS.V1:WaitForChild("Audio")).startKingdom() -- Kingdom theme + button clicks (silent until uploaded)

pcall(function() game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.Chat, false) end)
pcall(function() game:GetService("TextChatService").ChatWindowConfiguration.Enabled = false end)
local BG, FG = Color3.fromRGB(28, 36, 54), Color3.new(1, 1, 1)
local GOLD = Color3.fromRGB(255, 205, 70)
local ORDER = { "TownHall", "Housing", "Farm", "LumberMill", "Quarry", "Blacksmith", "Stable" }
local ICON = { wood = "Wood", stone = "Stone", iron = "Iron", gold = "Gold", food = "Food" }
local COLORS = { TownHall = Color3.fromRGB(190, 150, 90), Housing = Color3.fromRGB(180, 120, 100), Farm = Color3.fromRGB(190, 190, 90),
	LumberMill = Color3.fromRGB(130, 90, 60), Quarry = Color3.fromRGB(140, 140, 150), Blacksmith = Color3.fromRGB(90, 90, 110), Stable = Color3.fromRGB(160, 110, 70) }

local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn, gui.IgnoreGuiInset = "V1KingdomGui", false, true
gui.Parent = player:WaitForChild("PlayerGui")

local function corner(o) Instance.new("UICorner", o).CornerRadius = UDim.new(0, 8) end
local function label(parent, text, size, pos, ts)
	local l = Instance.new("TextLabel")
	l.Size, l.Position, l.BackgroundColor3, l.TextColor3, l.Text = size, pos, BG, FG, text
	l.Font, l.TextSize, l.BorderSizePixel = Enum.Font.GothamBold, ts or 16, 0
	l.Parent = parent
	corner(l)
	return l
end
local function button(parent, text, size, pos, cb, color)
	local b = Instance.new("TextButton")
	b.Size, b.Position, b.BackgroundColor3, b.TextColor3, b.Text = size, pos, color or BG, FG, text
	b.Font, b.TextSize, b.AutoButtonColor, b.BorderSizePixel = Enum.Font.GothamBold, 16, true, 0
	b.Parent = parent
	corner(b)
	b.Activated:Connect(cb)
	return b
end
local function send(t) remotes.Request:FireServer(t) end

-- ===== Resource bar =====
local bar = Instance.new("Frame")
bar.Size, bar.Position, bar.AnchorPoint, bar.BackgroundTransparency = UDim2.fromOffset(640, 40), UDim2.new(0.5, 0, 0, 6), Vector2.new(0.5, 0), 1
bar.Parent = gui
local resLabels = {}
for i, r in Config.RESOURCES do
	resLabels[r] = label(bar, "", UDim2.fromOffset(124, 40), UDim2.fromOffset((i - 1) * 129, 0), 14)
end

-- ===== Building panel =====
local panel = Instance.new("Frame")
panel.Size, panel.Position, panel.AnchorPoint, panel.BackgroundColor3 = UDim2.fromOffset(330, 420), UDim2.new(1, -12, 0, 56), Vector2.new(1, 0), BG
panel.BackgroundTransparency = 0.1
panel.Parent = gui
corner(panel)
label(panel, "Kingdom", UDim2.new(1, -12, 0, 30), UDim2.fromOffset(6, 6), 18)
local rows = {}
for i, id in ORDER do
	local row = Instance.new("Frame")
	row.Size, row.Position, row.BackgroundColor3 = UDim2.new(1, -12, 0, 50), UDim2.fromOffset(6, 42 + (i - 1) * 54), Color3.fromRGB(40, 50, 72)
	row.Parent = panel
	corner(row)
	local name = label(row, id, UDim2.new(1, -90, 0, 22), UDim2.fromOffset(4, 3), 13)
	name.BackgroundTransparency = 1
	name.TextXAlignment = Enum.TextXAlignment.Left
	local cost = label(row, "", UDim2.new(0, 220, 0, 22), UDim2.fromOffset(4, 25), 11)
	cost.BackgroundTransparency, cost.TextXAlignment = 1, Enum.TextXAlignment.Left
	local btn = button(row, "Build", UDim2.fromOffset(76, 36), UDim2.new(1, -82, 0.5, -18), function() send({ type = "build", id = id }) end, Color3.fromRGB(60, 110, 70))
	rows[id] = { name = name, cost = cost, btn = btn }
end

-- ===== Daily spin wheel (server picks the segment; this only animates it) =====
local TweenService = game:GetService("TweenService")
local wheelFrame = Instance.new("Frame")
wheelFrame.Size, wheelFrame.Position, wheelFrame.AnchorPoint, wheelFrame.BackgroundColor3 = UDim2.fromOffset(380, 440), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5), Color3.fromRGB(28, 36, 54)
wheelFrame.Visible, wheelFrame.ZIndex, wheelFrame.Parent = false, 20, gui
corner(wheelFrame)
local wheelTitle = label(wheelFrame, "Daily Spin", UDim2.new(1, -16, 0, 30), UDim2.fromOffset(8, 8), 20)
local disc = Instance.new("Frame")
disc.Size, disc.Position, disc.AnchorPoint, disc.BackgroundColor3 = UDim2.fromOffset(300, 300), UDim2.new(0.5, 0, 0, 52), Vector2.new(0.5, 0), Color3.fromRGB(60, 50, 90)
disc.Parent = wheelFrame
Instance.new("UICorner", disc).CornerRadius = UDim.new(1, 0)
local nSeg = #Config.WHEEL
for i, seg in Config.WHEEL do
	local a = math.rad((i - 0.5) * 360 / nSeg)
	local l = label(disc, `{seg.name}`, UDim2.fromOffset(84, 22), UDim2.fromOffset(150 + math.sin(a) * 100 - 42, 150 - math.cos(a) * 100 - 11), 11)
	l.BackgroundColor3 = Color3.fromHSV((i - 1) / nSeg, 0.45, 0.75)
	l.TextColor3 = Color3.new(0, 0, 0)
end
local pointer = label(wheelFrame, "v", UDim2.fromOffset(30, 24), UDim2.new(0.5, -15, 0, 42), 18)
pointer.BackgroundTransparency, pointer.TextColor3, pointer.ZIndex = 1, Color3.fromRGB(255, 220, 90), 22
local spinning = false
local spinBtn
spinBtn = button(wheelFrame, "SPIN", UDim2.fromOffset(150, 44), UDim2.new(0.5, -75, 1, -80), function()
	if not spinning then send({ type = "claim" }) end
end, Color3.fromRGB(110, 80, 150))
button(wheelFrame, "Close", UDim2.fromOffset(100, 28), UDim2.new(0.5, -50, 1, -32), function() if not spinning then wheelFrame.Visible = false end end, Color3.fromRGB(60, 60, 70))
local function animateSpin(idx)
	spinning = true
	disc.Rotation = disc.Rotation % 360
	local target = 360 * 4 - (idx - 0.5) * 360 / nSeg
	local tw = TweenService:Create(disc, TweenInfo.new(3.2, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Rotation = target })
	tw:Play()
	tw.Completed:Connect(function()
		spinning = false
		local give = {}
		for r, n in Config.WHEEL[idx].give do table.insert(give, `+{n} {r}`) end
		wheelTitle.Text = `{Config.WHEEL[idx].name}: {table.concat(give, ", ")}`
	end)
end

-- ===== Bottom actions =====
local claim = button(gui, "Daily Spin", UDim2.fromOffset(200, 48), UDim2.new(0, 12, 1, -60), function() wheelFrame.Visible = true end, Color3.fromRGB(110, 80, 150))
local play = button(gui, "PLAY (Solo)", UDim2.fromOffset(200, 48), UDim2.new(1, -12, 1, -60), function() send({ type = "play" }) end, Color3.fromRGB(60, 120, 70))
play.AnchorPoint = Vector2.new(1, 0)
-- ===== Party (co-op, this town only) and Rejoin =====
local partyFrame = Instance.new("Frame")
partyFrame.Size, partyFrame.Position, partyFrame.AnchorPoint, partyFrame.BackgroundColor3 = UDim2.fromOffset(240, 272), UDim2.new(1, -12, 1, -70), Vector2.new(1, 1), BG
partyFrame.BackgroundTransparency, partyFrame.Visible, partyFrame.Parent = 0.1, false, gui
corner(partyFrame)
local partyTitle = label(partyFrame, "Party", UDim2.new(1, -12, 0, 44), UDim2.fromOffset(6, 6), 13)
partyTitle.TextWrapped, partyTitle.BackgroundTransparency = true, 1
local partyMain = button(partyFrame, "Open a party", UDim2.new(1, -12, 0, 34), UDim2.fromOffset(6, 54), function() end, Color3.fromRGB(60, 90, 130))
local partyMode = "none"
partyMain.Activated:Connect(function() send({ type = if partyMode == "none" then "partyOpen" else "partyLeave" }) end)
local joinBtns = {}
for i = 1, 4 do
	local b = button(partyFrame, "", UDim2.new(1, -12, 0, 30), UDim2.fromOffset(6, 94 + (i - 1) * 34), function() end, Color3.fromRGB(50, 70, 100))
	b.TextSize, b.Visible = 13, false
	b.Activated:Connect(function() if b:GetAttribute("host") then send({ type = "partyJoin", host = b:GetAttribute("host") }) end end)
	joinBtns[i] = b
end
-- Invite friends (gap audit item 9): a Roblox game invite brings them into this same town, where they can join the party.
local invite = button(partyFrame, "Invite friends", UDim2.new(1, -12, 0, 34), UDim2.fromOffset(6, 232), function()
	local SocialService = game:GetService("SocialService")
	local okCan, can = pcall(function() return SocialService:CanSendGameInviteAsync(player) end)
	if okCan and can then pcall(function() SocialService:PromptGameInvite(player) end) end
end, Color3.fromRGB(70, 120, 80))
invite.TextSize = 14
local partyBtn = button(gui, "Party", UDim2.fromOffset(110, 48), UDim2.new(1, -220, 1, -60), function() partyFrame.Visible = not partyFrame.Visible end, Color3.fromRGB(60, 90, 130))
partyBtn.AnchorPoint = Vector2.new(1, 0)
local rejoinBtn = button(gui, "REJOIN BATTLE", UDim2.fromOffset(200, 48), UDim2.new(1, -12, 1, -114), function() send({ type = "rejoin" }) end, Color3.fromRGB(170, 110, 40))
rejoinBtn.AnchorPoint, rejoinBtn.Visible = Vector2.new(1, 0), false
local function renderParty(st)
	local pv = st.party or { open = {} }
	local mine = pv.mine
	partyMode = if mine == nil then "none" elseif mine.isHost then "host" else "member"
	if mine then
		partyTitle.Text = `{mine.hostName}'s party ({mine.n}/{st.maxParty or 4}): {table.concat(mine.names, ", ")}`
		partyMain.Text = if mine.isHost then "Close party" else "Leave party"
		play.Text = if mine.isHost then `PLAY (Party {mine.n}/{st.maxParty or 4})` else "Waiting for host..."
		partyBtn.Text = `Party {mine.n}`
	else
		partyTitle.Text = if #pv.open > 0 then "Join a party in this town, or open your own" else "No open parties here. Open one and friends in this town can join."
		partyMain.Text = "Open a party"
		play.Text = "PLAY (Solo)"
		partyBtn.Text = "Party"
	end
	for i, b in joinBtns do
		local o = if mine == nil then pv.open[i] else nil
		b.Visible = o ~= nil
		if o then b.Text = `Join {o.name} ({o.n}/{st.maxParty or 4})`; b:SetAttribute("host", o.hostId) end
	end
	rejoinBtn.Visible = st.canRejoin == true
end
-- ===== Gear (Blacksmith weapon / Stable horse tack): sidegrades, free to swap once the building level unlocks them =====
local gearFrame = Instance.new("Frame")
gearFrame.Size, gearFrame.Position, gearFrame.AnchorPoint, gearFrame.BackgroundColor3 = UDim2.fromOffset(360, 330), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5), BG
gearFrame.Visible, gearFrame.ZIndex, gearFrame.Parent = false, 15, gui
corner(gearFrame)
label(gearFrame, "Hero Gear (trade-offs, not upgrades)", UDim2.new(1, -16, 0, 28), UDim2.fromOffset(8, 6), 15)
local gearBtns = {}
local y = 40
for _, slot in { "weapon", "tack" } do
	local S = Config.GEAR[slot]
	local head = label(gearFrame, if slot == "weapon" then `Weapon ({S.building})` else `War Horse tack ({S.building})`, UDim2.new(1, -16, 0, 20), UDim2.fromOffset(8, y), 13)
	head.BackgroundTransparency, head.TextXAlignment = 1, Enum.TextXAlignment.Left
	y += 22
	for _, id in S.order do
		local b = button(gearFrame, "", UDim2.new(1, -16, 0, 38), UDim2.fromOffset(8, y), function() send({ type = "equip", slot = slot, id = id }) end)
		b.TextSize, b.TextWrapped = 12, true
		gearBtns[slot .. id] = { b = b, slot = slot, id = id }
		y += 42
	end
	y += 4
end
button(gearFrame, "Close", UDim2.fromOffset(100, 26), UDim2.new(0.5, -50, 1, -32), function() gearFrame.Visible = false end, Color3.fromRGB(60, 60, 70))
local gearOpen = button(gui, "Gear", UDim2.fromOffset(90, 36), UDim2.new(0, 108, 0, 56), function() gearFrame.Visible = not gearFrame.Visible end, Color3.fromRGB(90, 80, 60))
local function renderGear(st)
	local g = st.gear or {}
	for _, e in gearBtns do
		local S, def = Config.GEAR[e.slot], Config.GEAR[e.slot][e.id]
		local info = st.buildings[S.building]
		local lvl = info and info.level or 0
		local on = g[e.slot] == e.id
		e.b.Text = if on then `[EQUIPPED] {def.name}: {def.desc}` elseif lvl >= def.need then `{def.name}: {def.desc}` else `LOCKED {def.name} (needs {S.building} Lv {def.need}): {def.desc}`
		e.b.BackgroundColor3 = if on then Color3.fromRGB(60, 110, 70) elseif lvl >= def.need then Color3.fromRGB(50, 70, 100) else Color3.fromRGB(55, 55, 62)
	end
	gearOpen.Text = "Gear"
end
local _menuBtn
local toast = label(gui, "", UDim2.fromOffset(420, 36), UDim2.new(0.5, 0, 1, -110), 16)
toast.AnchorPoint, toast.Visible = Vector2.new(0.5, 0), false
local toastStamp = 0
-- Persistent warning (was a toast every 5 s that hid other messages) when this profile cannot be saved.
local unsavedBanner = label(gui, "PROGRESS NOT SAVED: saving is unavailable right now. Anything you build or collect will not be kept.", UDim2.fromOffset(560, 32), UDim2.new(0.5, 0, 0, 50), 14)
unsavedBanner.AnchorPoint, unsavedBanner.BackgroundColor3, unsavedBanner.TextWrapped, unsavedBanner.Visible = Vector2.new(0.5, 0), Color3.fromRGB(150, 40, 40), true, false
local function showToast(text)
	toast.Text, toast.Visible = text, true
	toastStamp += 1
	local my = toastStamp
	task.delay(3, function() if my == toastStamp then toast.Visible = false end end)
end

-- ===== Main menu (first screen) =====
local menu = Instance.new("Frame")
menu.Size, menu.BackgroundColor3, menu.ZIndex = UDim2.fromScale(1, 1), Color3.fromRGB(16, 18, 40), 10
menu.Parent = gui
if Config.ASSETS.logo ~= "" then
	local logo = Instance.new("ImageLabel")
	logo.Size, logo.Position, logo.AnchorPoint, logo.BackgroundTransparency = UDim2.fromOffset(420, 240), UDim2.new(0.5, 0, 0.12, 0), Vector2.new(0.5, 0), 1
	logo.Image, logo.ScaleType, logo.ZIndex = Config.ASSETS.logo, Enum.ScaleType.Fit, 11
	logo.Parent = menu
end
local title = label(menu, "LANTERNFALL", UDim2.fromOffset(520, 80), UDim2.new(0.5, 0, 0.18, 0), 48)
title.AnchorPoint, title.BackgroundTransparency, title.TextColor3, title.ZIndex = Vector2.new(0.5, 0), 1, GOLD, 11
local function menuButton(text, y, cb, color)
	local b = button(menu, text, UDim2.fromOffset(280, 54), UDim2.new(0.5, 0, y, 0), cb, color)
	b.AnchorPoint, b.ZIndex, b.TextSize = Vector2.new(0.5, 0), 11, 20
	return b
end
menuButton("Play (Solo)", 0.42, function() send({ type = "play" }) end, Color3.fromRGB(60, 120, 70))
menuButton("My Kingdom", 0.52, function() menu.Visible = false end)
menuButton("Daily Spin", 0.62, function() wheelFrame.Visible = true end, Color3.fromRGB(110, 80, 150))
local sub = label(menu, "Co-op: tap Party to invite friends or join a party in this town", UDim2.fromOffset(420, 24), UDim2.new(0.5, 0, 0.74, 0), 13)
sub.AnchorPoint, sub.BackgroundTransparency, sub.ZIndex, sub.TextColor3 = Vector2.new(0.5, 0), 1, 11, Color3.fromRGB(170, 180, 200)

_menuBtn = button(gui, "Menu", UDim2.fromOffset(90, 36), UDim2.new(0, 12, 0, 56), function() menu.Visible = true end)

-- ===== Town visuals (client-only parts, per player) =====
local town = Instance.new("Folder")
town.Name = "MyTown"
town.Parent = workspace
local pads = {}
for i, id in ORDER do
	local ang = (i - 1) / #ORDER * math.pi * 2
	local pos = if id == "TownHall" then Vector3.new(0, 0, 0) else Vector3.new(math.cos(ang) * 40, 0, math.sin(ang) * 40)
	local part = Instance.new("Part")
	part.Name, part.Anchored, part.Size, part.Position = id, true, Vector3.new(14, 2, 14), pos + Vector3.new(0, 1, 0)
	part.Color, part.Transparency, part.Material = Color3.fromRGB(110, 110, 110), 0.4, Enum.Material.Slate
	part.Parent = town
	local tag = Instance.new("BillboardGui")
	tag.Size, tag.StudsOffsetWorldSpace, tag.AlwaysOnTop, tag.MaxDistance = UDim2.fromOffset(150, 28), Vector3.new(0, 14, 0), true, 220
	local t = Instance.new("TextLabel")
	t.Size, t.BackgroundTransparency, t.TextColor3, t.TextStrokeTransparency, t.Font, t.TextSize = UDim2.fromScale(1, 1), 1, FG, 0.3, Enum.Font.GothamBold, 14
	t.Parent = tag
	tag.Parent = part
	local body = Instance.new("Part")
	body.Anchored, body.CanCollide, body.Size, body.Position, body.Color = true, false, Vector3.new(10, 8, 10), pos + Vector3.new(0, 6, 0), COLORS[id]
	body.Transparency, body.Parent = 1, town
	pads[id] = { pad = part, body = body, text = t }
end

-- ===== State =====
local function render(st)
	for r, l in resLabels do
		l.Text = `{ICON[r]} {st.resources[r] or 0}/{st.caps[r]}`
	end
	for id, info in st.buildings do
		local row, pad = rows[id], pads[id]
		if row then
			local prod = ""
			if info.output8h then
				local parts = {}
				for _, r in Config.RESOURCES do
					local n = info.output8h[r]
					if n then table.insert(parts, `+{n}{string.lower(string.sub(ICON[r], 1, 1))}`) end
				end
				prod = "  (" .. table.concat(parts, " ") .. " /8h)"
			end
			row.name.Text = `{id}  Lv {info.level}/{info.max}{prod}`
			local afford = info.cost ~= nil
			local costText = "MAX"
			if info.cost then
				local parts = {}
				for _, r in Config.RESOURCES do
					local n = info.cost[r]
					if n and n > 0 then
						table.insert(parts, `{n} {string.lower(string.sub(ICON[r], 1, 1))}`) -- w/s/i/g/f
						if (st.resources[r] or 0) < n then afford = false end
					end
				end
				costText = table.concat(parts, "  ")
			end
			if info.needHall then afford = false; costText = `Needs Town Hall Lv {info.needHall}  ({costText})` end
			row.cost.Text = costText
			row.btn.Text = if info.cost == nil then "MAX" elseif info.needHall then "Locked" elseif info.level == 0 then "Build" else "Upgrade"
			row.btn.BackgroundColor3 = if afford then Color3.fromRGB(60, 110, 70) else Color3.fromRGB(70, 70, 80)
		end
		if pad then
			pad.body.Transparency = if info.level > 0 then 0 else 1
			pad.body.Size = Vector3.new(10, 6 + info.level * 3, 10)
			pad.body.Position = pad.pad.Position + Vector3.new(0, 1 + (6 + info.level * 3) / 2, 0)
			pad.pad.Transparency = if info.level > 0 then 0 else 0.4
			pad.text.Text = `{id}{if info.level > 0 then " Lv " .. info.level else " (empty)"}`
		end
	end
	local t = st.treasury
	if t then
		claim.Text = if t.canClaim then "Daily Spin: ready!" else "Spun today"
		spinBtn.Text = if t.canClaim then "SPIN" else "Come back tomorrow"
		if not spinning and t.canClaim then wheelTitle.Text = "Daily Spin" end
		claim.BackgroundColor3 = if t.canClaim then Color3.fromRGB(110, 80, 150) else Color3.fromRGB(60, 60, 70)
	end
	unsavedBanner.Visible = st.temporary == true
	renderParty(st)
	renderGear(st)
	if st.spin and not spinning then wheelFrame.Visible = true; animateSpin(st.spin) end
	if st.msg and not st.spin then showToast(st.msg) end
end
remotes.State.OnClientEvent:Connect(render)
send({ type = "sync" })
task.delay(2, function() -- device report (analytics only; server sanitises); delayed past the request rate limit
	local UIS = game:GetService("UserInputService")
	local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.zero
	send({ type = "device", dev = { touch = UIS.TouchEnabled, kb = UIS.KeyboardEnabled, pad = UIS.GamepadEnabled, vr = UIS.VREnabled, w = vp.X, h = vp.Y } })
end)
