--!nonstrict
-- Match HUD (§16.3 subset): top bar, tower build bar, host button, selected-tower panel, toast.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.V1.Config)
local UiScale = require(script.Parent.UiScale)

local Hud = {}
local BG, FG = Color3.fromRGB(28, 36, 54), Color3.new(1, 1, 1)
local ORDER = { "archer_marksman", "archer_rapid", "siege_demolisher", "siege_cluster", "frost_deep", "frost_mark" }

local function corner(o) Instance.new("UICorner").Parent = o end
local function label(parent, text, size, pos)
	local l = Instance.new("TextLabel")
	l.Size, l.Position, l.Text, l.BackgroundColor3, l.TextColor3 = size, pos, text, BG, FG
	l.TextScaled, l.Font = true, Enum.Font.GothamBold
	l.Parent = parent
	Instance.new("UITextSizeConstraint", l).MaxTextSize = 22
	corner(l)
	return l
end
local function button(parent, text, size, pos, cb)
	local b = Instance.new("TextButton")
	b.Size, b.Position, b.Text, b.BackgroundColor3, b.TextColor3 = size, pos, text, BG, FG
	b.TextScaled, b.Font = true, Enum.Font.GothamBold
	Instance.new("UITextSizeConstraint", b).MaxTextSize = 22
	b.Parent = parent
	corner(b)
	b.Activated:Connect(cb)
	return b
end

--- cb: onBuild(defId|nil), onHost(action), onSpeed(), onUpgrade(), onSell(), onTarget(), onCamera()
function Hud.new(cb)
	local g = Instance.new("ScreenGui")
	g.Name, g.ResetOnSpawn, g.IgnoreGuiInset, g.DisplayOrder = "MatchHudGui", false, true, 1
	pcall(function() g.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets end) -- keep clear of phone notches (ART-60 Q3)
	g.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local root = UiScale.root(g) -- phone scaling: every HUD element below lives in the scaled root (gap audit item 4)
	local self = { gui = g, root = root, last = nil, selected = nil, buttons = {} }
	g = root
	local lift = if UiScale.touchOnly() then 120 else 0 -- touch: keep Roblox's jump button corner (bottom right) clear

	-- Row 1: three plain stat pills. Row 2: one banner that always says what to do right now.
	local top = Instance.new("Frame")
	top.Size, top.Position, top.AnchorPoint, top.BackgroundTransparency = UDim2.fromOffset(540, 40), UDim2.new(0.5, 0, 0, 6), Vector2.new(0.5, 0), 1
	top.Parent = g
	local layout = Instance.new("UIListLayout")
	layout.FillDirection, layout.Padding, layout.HorizontalAlignment = Enum.FillDirection.Horizontal, UDim.new(0, 6), Enum.HorizontalAlignment.Center
	layout.Parent = top
	local function pill(w, color)
		local l = label(top, "", UDim2.fromOffset(w, 40), UDim2.new())
		l.TextScaled, l.TextSize, l.TextColor3 = false, 18, color
		return l
	end
	self.cores = pill(130, Color3.fromRGB(255, 130, 130))
	self.cash = pill(130, Color3.fromRGB(255, 215, 90))
	self.wave = pill(140, Color3.fromRGB(150, 200, 255))
	self.towers = pill(114, Color3.fromRGB(200, 230, 200))
	self.hint = label(g, "", UDim2.fromOffset(560, 34), UDim2.new(0.5, 0, 0, 52))
	self.hint.AnchorPoint, self.hint.TextScaled, self.hint.TextSize = Vector2.new(0.5, 0), false, 17
	self.hint.BackgroundTransparency = 0.25
	-- Next-wave preview (Preparation) and live combo counter (WaveActive), one small line under the banner
	self.sub = label(g, "", UDim2.fromOffset(560, 22), UDim2.new(0.5, 0, 0, 89))
	self.sub.AnchorPoint, self.sub.TextScaled, self.sub.TextSize, self.sub.BackgroundTransparency = Vector2.new(0.5, 0), false, 14, 0.45
	self.sub.Visible = false
	-- Combo burst: big centre text, animated in Hud:combo
	self.comboL = Instance.new("TextLabel")
	self.comboL.Size, self.comboL.Position, self.comboL.AnchorPoint = UDim2.fromOffset(420, 60), UDim2.fromScale(0.5, 0.3), Vector2.new(0.5, 0.5)
	self.comboL.BackgroundTransparency, self.comboL.Font, self.comboL.TextScaled = 1, Enum.Font.GothamBlack, true
	self.comboL.TextColor3, self.comboL.TextStrokeTransparency, self.comboL.Visible = Color3.fromRGB(255, 210, 80), 0.2, false
	self.comboL.Parent = g

	-- build bar, bottom centre, 56 px tall buttons (>= 44 px touch target)
	local bar = Instance.new("Frame")
	bar.Size, bar.Position, bar.AnchorPoint, bar.BackgroundTransparency = UDim2.fromOffset(6 * 104, 60), UDim2.new(0.5, 0, 1, -8), Vector2.new(0.5, 1), 1
	bar.Parent = g
	for i, id in ORDER do
		local def = Config.TOWERS[id]
		local b = button(bar, `{i} {def.name}\n{def.role or ""}\n{def.cost}`, UDim2.fromOffset(100, 56), UDim2.fromOffset((i - 1) * 104, 0), function() cb.onBuild(id) end)
		b.TextSize = 14
		local icon = Config.ASSETS.images and Config.ASSETS.images["tower_" .. id]
		if icon and icon ~= "" then -- tower picture on the left of the button once uploaded (AssetIds.luau)
			local pad = Instance.new("UIPadding")
			pad.PaddingLeft = UDim.new(0, 40)
			pad.Parent = b
			local im = Instance.new("ImageLabel")
			im.Name, im.Image, im.BackgroundTransparency, im.ScaleType = "Icon", icon, 1, Enum.ScaleType.Fit
			im.Size, im.Position = UDim2.fromOffset(40, 48), UDim2.new(0, -40, 0, 4)
			im.Parent = b
		end
		self.buttons[id] = b
		game:GetService("ContextActionService"):BindAction("V1Tower" .. i, function(_, st) -- number keys 1-6 pick a tower
			if st == Enum.UserInputState.Begin then cb.onBuild(id) end
			return Enum.ContextActionResult.Pass
		end, false, ({ Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four, Enum.KeyCode.Five, Enum.KeyCode.Six })[i])
	end

	self.host = button(g, "Start Match", UDim2.fromOffset(150, 52), UDim2.new(1, -12, 1, -80 - lift), function() cb.onHost() end)
	self.host.AnchorPoint = Vector2.new(1, 1)
	self.mode = button(g, "Mode", UDim2.fromOffset(230, 44), UDim2.new(1, -12, 1, -138 - lift), function() if cb.onMode then cb.onMode() end end)
	self.mode.AnchorPoint = Vector2.new(1, 1)
	-- Second Wind (lobby only): holders bring the team's one revive to the match
	self.swBtn = button(g, "Second Wind", UDim2.fromOffset(230, 44), UDim2.new(1, -12, 1, -308 - lift), function() if cb.onSecondWind then cb.onSecondWind() end end)
	self.swBtn.AnchorPoint, self.swBtn.Visible = Vector2.new(1, 1), false
	self.homeLobby = button(g, "Back to Kingdom", UDim2.fromOffset(230, 44), UDim2.new(1, -12, 1, -188 - lift), function() cb.onLeave() end)
	self.homeLobby.AnchorPoint, self.homeLobby.Visible = Vector2.new(1, 1), false
	self.speed = button(g, "Speed 1x", UDim2.fromOffset(110, 44), UDim2.new(1, -12, 1, -138 - lift), function() cb.onSpeed() end)
	self.speed.AnchorPoint = Vector2.new(1, 1)
	-- Wave Dare (Preparation only): host taps to accept/decline; others see the offer
	self.dare = button(g, "Dare", UDim2.fromOffset(300, 44), UDim2.new(1, -12, 1, -138 - lift), function() if cb.onDare then cb.onDare() end end)
	self.dare.AnchorPoint, self.dare.Visible = Vector2.new(1, 1), false
	self.dare.TextScaled, self.dare.TextSize, self.dare.TextWrapped = false, 14, true
	self.cam = button(g, "Camera (Tab)", UDim2.fromOffset(190, 44), UDim2.new(1, -12, 0, 8), function() cb.onCamera() end)
	self.cam.AnchorPoint = Vector2.new(1, 0)

	local panel = Instance.new("Frame")
	panel.Size, panel.Position, panel.AnchorPoint, panel.BackgroundColor3 = UDim2.fromOffset(210, 330), UDim2.new(0, 12, 0.5, 0), Vector2.new(0, 0.5), BG
	panel.Visible = false
	panel.Parent = g
	corner(panel)
	self.panel = panel
	self.pInfo = label(panel, "", UDim2.new(1, -12, 0, 130), UDim2.fromOffset(6, 6))
	self.pInfo.TextSize, self.pInfo.TextScaled = 13, false
	self.pInfo.TextWrapped = true
	self.pUp = button(panel, "Upgrade", UDim2.new(1, -12, 0, 44), UDim2.fromOffset(6, 140), function() cb.onUpgrade() end)
	self.pTarget = button(panel, "Target", UDim2.new(1, -12, 0, 44), UDim2.fromOffset(6, 186), function() cb.onTarget() end)
	self.pSell = button(panel, "Sell", UDim2.new(1, -12, 0, 44), UDim2.fromOffset(6, 232), function() cb.onSell() end)
	self.pOd = button(panel, "Overdrive (Q)", UDim2.new(1, -12, 0, 44), UDim2.fromOffset(6, 278), function() if cb.onOverdrive then cb.onOverdrive() end end)
	self.pOd.Visible = Config.FUN.overdrive.enabled

	-- perk pick card (opens from Upgrade when the tower has perk options)
	local pc = Instance.new("Frame")
	pc.Size, pc.Position, pc.AnchorPoint, pc.BackgroundColor3 = UDim2.fromOffset(300, 214), UDim2.new(0, 220, 0.5, 0), Vector2.new(0, 0.5), BG
	pc.Visible = false
	pc.Parent = g
	corner(pc)
	self.perkCard = pc
	local pt = label(pc, "Choose a perk", UDim2.new(1, -12, 0, 26), UDim2.fromOffset(6, 4))
	pt.TextScaled, pt.TextSize = false, 16
	self.perkBtns = {}
	for i = 1, 3 do
		local b = button(pc, "", UDim2.new(1, -12, 0, 56), UDim2.fromOffset(6, 32 + (i - 1) * 60), function()
			local f, id = self.perkPick, self.perkIds[i]
			pc.Visible = false
			if f and id then f(id) end
		end)
		b.TextWrapped, b.TextScaled, b.TextSize = true, false, 14
		self.perkBtns[i] = b
	end
	self.perkIds = {}

	self.toastL = label(g, "", UDim2.fromOffset(380, 36), UDim2.new(0.5, 0, 0, 116))
	self.toastL.AnchorPoint, self.toastL.Visible = Vector2.new(0.5, 0), false
	-- Top banner (ART-60 section 0): one at a time, priority 1 core stolen > 2 burst > 3 intro card; a lower one waits its turn
	local bn = label(g, "", UDim2.fromOffset(460, 44), UDim2.new(0.5, 0, 0, 156))
	bn.AnchorPoint, bn.Visible, bn.TextScaled = Vector2.new(0.5, 0), false, true
	Instance.new("UITextSizeConstraint", bn).MaxTextSize = 26
	self.bannerL = bn
	-- Wave preview card (ART-62): chip on phones (expanded in Preparation), always-open column on tablets
	local pv = Instance.new("TextButton")
	pv.Size, pv.Position, pv.AnchorPoint, pv.BackgroundColor3, pv.AutoButtonColor = UDim2.fromOffset(280, 60), UDim2.new(1, -12, 0, 56), Vector2.new(1, 0), BG, false
	pv.Text, pv.Visible = "", false
	pv.Parent = g
	corner(pv)
	self.preview = pv
	local pvt = Instance.new("TextLabel")
	pvt.Size, pvt.Position, pvt.BackgroundTransparency, pvt.TextColor3, pvt.Font = UDim2.new(1, -12, 0, 26), UDim2.fromOffset(8, 4), 1, FG, Enum.Font.GothamBlack
	pvt.TextScaled, pvt.TextXAlignment = true, Enum.TextXAlignment.Left
	pvt.Parent = pv
	self.previewTitle = pvt
	self.previewRows = {}
	for i = 1, 4 do
		local row = Instance.new("Frame")
		row.Size, row.Position, row.BackgroundTransparency = UDim2.new(1, -12, 0, 40), UDim2.fromOffset(6, 32 + (i - 1) * 44), 1
		row.Parent = pv
		local icon = Instance.new("Frame") -- placeholder head icon: the enemy's own colour (ART-15 silhouettes not made yet)
		icon.Name, icon.Size, icon.Position = "Icon", UDim2.fromOffset(36, 36), UDim2.fromOffset(0, 2)
		icon.Parent = row
		corner(icon)
		local tx = Instance.new("TextLabel")
		tx.Name, tx.Size, tx.Position, tx.BackgroundTransparency, tx.TextColor3 = "Text", UDim2.new(1, -44, 1, 0), UDim2.fromOffset(44, 0), 1, FG
		tx.Font, tx.TextScaled, tx.TextXAlignment, tx.RichText = Enum.Font.GothamBold, true, Enum.TextXAlignment.Left, true
		Instance.new("UITextSizeConstraint", tx).MaxTextSize = 20
		tx.Parent = row
		self.previewRows[i] = row
	end
	self.previewOpenUntil = 0
	pv.Activated:Connect(function() self.previewOpenUntil = if self.previewOpenUntil > os.clock() then 0 else os.clock() + 4; self:renderPreview() end)
	-- Last stand (ART-64): gold outline on the cores pill that pulses every 2 s
	local stroke = Instance.new("UIStroke")
	stroke.Color, stroke.Thickness, stroke.Enabled = Color3.fromRGB(255, 214, 120), 3, false
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border -- outline the pill, not the text
	stroke.Parent = self.cores
	self.coresStroke = stroke
	if Config.ASSETS.logo ~= "" then -- lobby/menu logo, shown only before the match starts
		local logo = Instance.new("ImageLabel")
		logo.Name, logo.Image, logo.BackgroundTransparency = "Logo", Config.ASSETS.logo, 1
		logo.Size, logo.Position, logo.AnchorPoint = UDim2.fromOffset(360, 240), UDim2.new(0.5, 0, 0.12, 0), Vector2.new(0.5, 0)
		logo.ScaleType = Enum.ScaleType.Fit
		logo.Parent = g
		self.logo = logo
	end
	-- Draft panel (§10): three options, live vote counts, 15 s timer
	local dp = Instance.new("Frame")
	dp.Size, dp.Position, dp.AnchorPoint, dp.BackgroundColor3 = UDim2.fromOffset(560, 230), UDim2.new(0.5, 0, 0.5, 0), Vector2.new(0.5, 0.5), BG
	dp.Visible = false
	dp.Parent = g
	corner(dp)
	self.draft = dp
	self.draftTitle = label(dp, "", UDim2.new(1, -12, 0, 36), UDim2.fromOffset(6, 6))
	self.draftBtns = {}
	for i = 1, 3 do
		local b = button(dp, "", UDim2.fromOffset(176, 170), UDim2.fromOffset(6 + (i - 1) * 184, 50), function() cb.onVote(i) end)
		b.TextSize, b.TextScaled, b.TextWrapped = 15, false, true
		self.draftBtns[i] = b
	end
	self.myVote = nil
	local rp = Instance.new("TextLabel")
	rp.Size, rp.Position, rp.AnchorPoint, rp.BackgroundColor3 = UDim2.fromOffset(600, 500), UDim2.new(0.5, 0, 0.5, 0), Vector2.new(0.5, 0.5), BG
	rp.TextWrapped = true
	rp.TextColor3, rp.TextSize, rp.Font, rp.RichText = FG, 16, Enum.Font.Gotham, true
	rp.TextXAlignment, rp.TextYAlignment, rp.Visible = Enum.TextXAlignment.Left, Enum.TextYAlignment.Top, false
	rp.Parent = g
	corner(rp)
	local pad = Instance.new("UIPadding", rp)
	pad.PaddingLeft, pad.PaddingRight, pad.PaddingTop = UDim.new(0, 14), UDim.new(0, 14), UDim.new(0, 92)
	self.results = rp
	-- Fit the results card on short phone screens (landscape ~375 pt tall): scale the whole card, never below 0.7
	local rs = Instance.new("UIScale")
	rs.Parent = rp
	rs.Scale = 1 -- the scaled root (UiScale) already fits the card on short phone screens
	-- ART-63 layout: outcome title, then the Next goal strip (the most important line), stats, buttons in the thumb zone
	local rt = Instance.new("TextLabel")
	rt.Size, rt.Position, rt.BackgroundTransparency, rt.Font, rt.TextScaled = UDim2.new(1, 0, 0, 40), UDim2.fromOffset(0, -84), 1, Enum.Font.GothamBlack, true
	rt.TextColor3 = FG
	rt.Parent = rp
	self.resTitle = rt
	local gs = Instance.new("TextLabel")
	gs.Size, gs.Position, gs.BackgroundColor3, gs.TextColor3 = UDim2.new(1, 0, 0, 34), UDim2.fromOffset(0, -40), Color3.fromRGB(255, 214, 120), Color3.fromRGB(40, 30, 10)
	gs.Font, gs.TextScaled = Enum.Font.GothamBold, true
	Instance.new("UITextSizeConstraint", gs).MaxTextSize = 22
	gs.Parent = rp
	corner(gs)
	self.resGoal = gs
	-- Warning when this player's progress cannot be saved (temporary profile). Hidden unless the server says so.
	local us = label(g, "PROGRESS NOT SAVED: saving is unavailable right now. Rewards from this match will not be kept.", UDim2.fromOffset(300, 48), UDim2.new(0, 12, 0, 146))
	us.BackgroundColor3, us.BackgroundTransparency, us.TextWrapped, us.Visible = Color3.fromRGB(150, 40, 40), 0.1, true, false
	self.unsavedL = us
	-- Alpha: build stamp + feedback box
	local stamp = label(g, "v" .. (string.match(Config.ALPHA.build, "%d+%.%d+%.%d+") or "?"), -- short version; the full build string stays in telemetry
	 UDim2.fromOffset(200, 22), UDim2.new(0, 12, 1, -28))
	stamp.TextScaled, stamp.TextSize, stamp.BackgroundTransparency, stamp.TextXAlignment = false, 10, 0.5, Enum.TextXAlignment.Left
	stamp.TextTransparency = 0.2
	local fbBtn = button(g, "Feedback", UDim2.fromOffset(110, 44), UDim2.new(0, 12, 0, 96), function() self.fb.Visible = not self.fb.Visible end)
	fbBtn.TextScaled, fbBtn.TextSize = false, 15
	-- Settings (accessibility, ART-60 section 0 / gap list 24): Reduce Effects and Vibration. Local player attributes, read by Signals.
	local lp = Players.LocalPlayer
	if lp:GetAttribute("ReduceEffects") == nil then lp:SetAttribute("ReduceEffects", Config.UI.reduceEffects) end
	if lp:GetAttribute("Vibration") == nil then lp:SetAttribute("Vibration", true) end
	local sp = Instance.new("Frame")
	sp.Size, sp.Position, sp.BackgroundColor3, sp.Visible = UDim2.fromOffset(240, 112), UDim2.new(0, 128, 0, 146), BG, false
	sp.ZIndex = 3 -- above the "not saved" warning that shares this corner
	sp.Parent = g
	corner(sp)
	local function toggle(y, name, attr)
		local b
		b = button(sp, "", UDim2.new(1, -12, 0, 48), UDim2.fromOffset(6, y), function()
			lp:SetAttribute(attr, not lp:GetAttribute(attr))
			b.Text = `{name}: {if lp:GetAttribute(attr) then "ON" else "OFF"}`
		end)
		b.Text, b.TextScaled, b.TextSize = `{name}: {if lp:GetAttribute(attr) then "ON" else "OFF"}`, false, 16
	end
	toggle(6, "Reduce effects", "ReduceEffects")
	toggle(58, "Vibration", "Vibration")
	local setBtn = button(g, "Settings", UDim2.fromOffset(110, 44), UDim2.new(0, 128, 0, 96), function() sp.Visible = not sp.Visible end)
	setBtn.TextScaled, setBtn.TextSize = false, 15
	local fb = Instance.new("Frame")
	fb.Size, fb.Position, fb.BackgroundColor3, fb.Visible = UDim2.fromOffset(340, 150), UDim2.new(0, 12, 0, 146), BG, false
	fb.ZIndex = 3 -- above the "not saved" warning
	fb.Parent = g
	corner(fb)
	self.fb = fb
	local box = Instance.new("TextBox")
	box.Size, box.Position, box.BackgroundColor3, box.TextColor3 = UDim2.new(1, -16, 0, 84), UDim2.fromOffset(8, 8), Color3.fromRGB(44, 54, 78), FG
	box.PlaceholderText, box.Text, box.ClearTextOnFocus, box.MultiLine, box.TextWrapped = "Bug, confusing bit or idea (max 500 chars)", "", false, true, true
	box.TextXAlignment, box.TextYAlignment, box.Font, box.TextSize = Enum.TextXAlignment.Left, Enum.TextYAlignment.Top, Enum.Font.Gotham, 14
	box.Parent = fb
	corner(box)
	button(fb, "Send", UDim2.fromOffset(140, 40), UDim2.fromOffset(8, 100), function()
		if box.Text ~= "" then cb.onFeedback(box.Text); box.Text = ""; fb.Visible = false end
	end).TextScaled = false
	-- Left: Kingdom (non-host, places live) or Lobby (host: change mode). Right: Play again (host) / Ready for rematch (others).
	self.leave = button(rp, "Back to Kingdom", UDim2.fromOffset(180, 56), UDim2.new(0, 0, 1, -16), function()
		if self.leaveIsLobby then cb.onLobby() else cb.onLeave() end
	end)
	self.leave.AnchorPoint = Vector2.new(0, 1)
	-- Host / solo: Lobby AND Back to Kingdom (gap audit item 1: a solo player is always the host)
	self.home = button(rp, "Kingdom", UDim2.fromOffset(160, 56), UDim2.new(0, 190, 1, -16), function() cb.onLeave() end)
	self.home.AnchorPoint, self.home.Visible = Vector2.new(0, 1), false
	self.again = button(rp, "Play again", UDim2.fromOffset(220, 64), UDim2.new(1, 0, 1, -16), function() cb.onAgain() end)
	self.again.AnchorPoint, self.again.BackgroundColor3 = Vector2.new(1, 1), Color3.fromRGB(60, 150, 80)
	self.cb = cb
	return setmetatable(self, { __index = Hud })
end

function Hud:setVote(i) self.myVote = i end

function Hud:toast(text: string)
	self.toastL.Text, self.toastL.Visible = text, true
	local stamp = os.clock()
	self.toastStamp = stamp
	task.delay(2, function() if self.toastStamp == stamp then self.toastL.Visible = false end end)
end

--- Top banner with priority (1 = most important). A lower-priority banner never covers a higher one; it waits (one slot).
function Hud:banner(text: string, priority: number, seconds: number, colors)
	local now = os.clock()
	if self.bannerUntil and now < self.bannerUntil and priority > self.bannerPri then
		self.bannerQueued = { text, priority, seconds, colors }
		return
	end
	local l = self.bannerL
	l.Text, l.Visible = text, true
	l.BackgroundColor3 = colors and colors.bg or Color3.fromRGB(34, 40, 74)
	l.TextColor3 = colors and colors.fg or Color3.fromRGB(255, 248, 230)
	self.bannerPri, self.bannerUntil = priority, now + seconds
	local stamp = now
	self.bannerStamp = stamp
	task.delay(seconds, function()
		if self.bannerStamp ~= stamp then return end
		l.Visible, self.bannerUntil = false, nil
		local q = self.bannerQueued
		self.bannerQueued = nil
		if q then self:banner(q[1], q[2], q[3], q[4]) end
	end)
end

--- Phone vs tablet by the absolute screen size (ART-62: short side >= 600 = tablet column).
function Hud:isTablet(): boolean
	local vs = self.gui.AbsoluteSize
	return math.min(vs.X, vs.Y) >= 600
end

function Hud:renderPreview()
	local st, pv = self.last, self.preview
	local data = st and st.preview
	local p = st and st.phase
	if not data or not (p == "Preparation" or p == "WaveActive") then pv.Visible = false; return end
	pv.Visible = true
	local seen = {}
	for k in string.gmatch(Players.LocalPlayer:GetAttribute("SeenEnemies") or "", "[^,]+") do seen[k] = true end
	local open = self:isTablet() or p == "Preparation" or os.clock() < self.previewOpenUntil
	local rows = data.rows
	self.previewTitle.Text = if open then `NEXT: WAVE {data.wave}` .. (if data.boss then "  (BOSS)" else "") else `NEXT ▸`
	for i, row in self.previewRows do
		local r = rows[i]
		row.Visible = open and r ~= nil
		if r and open then
			local def = Config.ENEMIES[r.type]
			row.Icon.BackgroundColor3 = def.color
			row.Icon.Size = if r.boss then UDim2.fromOffset(40, 40) else UDim2.fromOffset(36, 36)
			local tags = (if not seen[r.type] then "  <font color=\"#FFD678\"><b>NEW</b></font>" else "") .. (if r.burst then "  <font color=\"#FF5A4E\"><b>BURST</b></font>" else "") .. (if r.boss then "  <font color=\"#FF5A4E\"><b>BOSS</b></font>" else "")
			row.Text.Text = `{def.lore or r.type}  x{r.count}{tags}`
		end
	end
	local shown = math.min(#rows, 4)
	if open and #rows > 4 then self.previewTitle.Text ..= `  (+{#rows - 4} more)` end
	if not open then -- collapsed chip: counts only
		local parts = {}
		for i = 1, math.min(#rows, 4) do table.insert(parts, `{rows[i].count} {Config.ENEMIES[rows[i].type].lore or rows[i].type}`) end
		self.previewTitle.Text = "NEXT: " .. table.concat(parts, ", ")
	end
	pv.Size = if open then UDim2.fromOffset(280, 36 + shown * 44) else UDim2.fromOffset(280, 44)
	pv.Position = UDim2.new(1, -12, 0, 56)
end

--- ART-64: cores pill outline pulse while the last stand lasts.
function Hud:lastStand(on: boolean)
	local sk = self.coresStroke
	if on == (self.lastStandOn == true) then return end
	self.lastStandOn = on
	sk.Enabled = on
	if on then
		task.spawn(function()
			while self.lastStandOn do
				sk.Transparency = 0
				game:GetService("TweenService"):Create(sk, TweenInfo.new(2), { Transparency = 0.8 }):Play()
				task.wait(2)
			end
		end)
	end
end

function Hud:setPlacing(defId)
	for id, b in self.buttons do b.BackgroundColor3 = if id == defId then Color3.fromRGB(70, 110, 60) else BG end
end

function Hud:setCameraText(tactical: boolean)
	self.cam.Text = if tactical then "Walk view (Tab)" else "Map view (Tab)"
end

function Hud:select(model)
	self.selected = model
	self:refreshPanel()
end

--- opts: "id|Name|desc;..." from the tower's PerkOptions attribute. onPick(id) sends the upgrade.
function Hud:showPerks(opts: string, onPick)
	self.perkIds, self.perkPick = {}, onPick
	local i = 0
	for entry in string.gmatch(opts, "[^;]+") do
		local id, name, desc = string.match(entry, "^([^|]*)|([^|]*)|(.*)$")
		if id and i < 3 then
			i += 1
			self.perkIds[i] = id
			self.perkBtns[i].Text = `{name}: {desc}`
		end
	end
	for k = 1, 3 do self.perkBtns[k].Visible = k <= i end
	self.perkCard.Size = UDim2.fromOffset(300, 36 + i * 60)
	self.perkCard.Visible = i > 0
end

function Hud:refreshPanel()
	local m = self.selected
	if self.perkCard and self.perkCard.Visible and m ~= self.perkFor then self.perkCard.Visible = false end
	if not m or not m.Parent then self.panel.Visible = false; self.selected = nil; return end
	self.panel.Visible = true
	local lvl = m:GetAttribute("Level")
	local nd, nr = m:GetAttribute("NextDamage"), m:GetAttribute("NextRange")
	local perks = m:GetAttribute("Perks") or ""
	local def = Config.TOWERS[m:GetAttribute("DefId") or ""]
	local cd = m:GetAttribute("Cooldown")
	local dps = if cd and cd > 0 then ` ({math.round(m:GetAttribute("Damage") / cd)}/s)` else ""
	local extra = if not def then "" -- what the tower is for, from the real numbers (gap audit item 7)
		elseif def.highHpBonus then `\nx{def.highHpBonus} vs big enemies ({def.highHpThreshold}+ HP)`
		elseif def.splashRadius then `\nSplash radius {def.splashRadius}`
		elseif def.slowPct then `\nSlows {math.round(def.slowPct * 100)}% for {def.slowSeconds}s` .. (if def.markBonus then `, +{math.round(def.markBonus * 100)}% dmg taken` else "")
		else ""
	self.pInfo.Text = `{m:GetAttribute("DisplayName")}  Lv {lvl}` .. (if def and def.role then `  ({def.role})` else "") .. `\nDmg {m:GetAttribute("Damage")}{dps}  Range {m:GetAttribute("Range")}` .. extra .. (if nd then `\nNext: Dmg {nd}  Range {nr} + a perk` else "\nMax level") .. (if perks ~= "" then `\nPerks: {perks}` else "")
	local cost = m:GetAttribute("UpgradeCost")
	self.pUp.Text = if cost > 0 then `Upgrade ({cost})` else "Max level"
	self.pTarget.Text = `Target: {m:GetAttribute("Targeting")}`
	self.pSell.Text = `Sell (+{m:GetAttribute("SellValue")})`
	local vet, kills = m:GetAttribute("Vet") or 0, m:GetAttribute("Kills") or 0
	local VK = Config.FUN.veteran.kills
	if Config.FUN.veteran.enabled then
		self.pInfo.Text ..= `\nKills {kills}` .. (if vet > 0 then `  {if vet == 1 then "Veteran" else "Elite"} +{math.round(Config.FUN.veteran.dmg[vet] * 100)}% dmg` else "") .. (if VK[vet + 1] then `  (next star {VK[vet + 1]})` else "")
	end
	local odLeft = (Players.LocalPlayer:GetAttribute("CdOverdrive") or 0) - workspace:GetServerTimeNow()
	self.pOd.Text = if m:GetAttribute("Overdrive") then "OVERDRIVE!" elseif odLeft > 0 then `Overdrive {math.ceil(odLeft)}s` else "Overdrive (Q)"
	self.pOd.BackgroundColor3 = if odLeft > 0 then Color3.fromRGB(60, 60, 70) else Color3.fromRGB(150, 90, 30)
	local syn = m:GetAttribute("Synergy")
	if syn then self.pInfo.Text ..= `\n{syn}` end
end

--- Team combo milestone: pop the centre text, then fade.
function Hud:combo(n: number, bonus: number)
	local l = self.comboL
	l.Text, l.Visible, l.TextTransparency, l.TextStrokeTransparency = `COMBO x{n}!  +{bonus}`, true, 0, 0.2
	l.Size = UDim2.fromOffset(300, 44)
	local TS = game:GetService("TweenService")
	TS:Create(l, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = UDim2.fromOffset(460, 66) }):Play()
	local stamp = os.clock()
	self.comboStamp = stamp
	task.delay(1.1, function()
		if self.comboStamp ~= stamp then return end
		TS:Create(l, TweenInfo.new(0.4), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	end)
end

--- Tower name tags turn gold with an arrow when the team can afford that tower's next upgrade (client-side colour only).
function Hud:markUpgradable(cash: number)
	local battle = workspace:FindFirstChild("V1Battle")
	local folder = battle and battle:FindFirstChild("Towers")
	if not folder then return end
	for _, m in folder:GetChildren() do
		local tag = m:FindFirstChild("Tag")
		local txt = tag and tag:FindFirstChild("Text")
		if txt then
			local cost = m:GetAttribute("UpgradeCost") or 0
			local ok = cost > 0 and cash >= cost
			txt.TextColor3 = if ok then Color3.fromRGB(255, 215, 90) else Color3.new(1, 1, 1)
			local base = `{m:GetAttribute("DisplayName")}  Lv {m:GetAttribute("Level")}{string.rep(" ★", m:GetAttribute("Vet") or 0)}`
			txt.Text = if ok then base .. "  ▲" else base
		end
	end
end

function Hud:setState(st)
	self.last = st
	if self.logo then self.logo.Visible = st.phase == "Lobby" end
	self.cores.Text = `Cores {st.cores}/{st.maxCores}` .. (if st.sw and not st.sw.used and st.phase ~= "Lobby" and st.bossWave then " +SW" else "")
	local mySw = Players.LocalPlayer:GetAttribute("SecondWind") or 0
	local swBy = st.sw and st.sw.by
	self.swBtn.Visible = Config.SECOND_WIND.enabled and st.phase == "Lobby" and (mySw > 0 or swBy ~= nil)
	if swBy == Players.LocalPlayer.UserId then
		self.swBtn.Text, self.swBtn.BackgroundColor3 = "Second Wind: BROUGHT (tap to keep it)", Color3.fromRGB(150, 110, 40)
	elseif swBy then
		local who = Players:GetPlayerByUserId(swBy)
		self.swBtn.Text, self.swBtn.BackgroundColor3 = `Second Wind brought by {who and who.DisplayName or "a teammate"}`, BG
	else
		self.swBtn.Text, self.swBtn.BackgroundColor3 = `Bring Second Wind ({mySw})`, BG
	end
	self.cash.Text = `Cash {st.cash}`
	self.towers.Text = `Towers {st.towers}/{st.maxTowers}`
	self.towers.TextColor3 = if st.towers >= st.maxTowers then Color3.fromRGB(255, 120, 120) else Color3.fromRGB(200, 230, 200)
	self.wave.Text = if st.wave > 0 then `Wave {st.wave}/{st.waves}` else "Not started"
	local isHost = st.hostId == Players.LocalPlayer.UserId
	local p = st.phase
	for id, b in self.buttons do -- dim towers you cannot afford
		b.TextTransparency = if st.cash < Config.TOWERS[id].cost then 0.55 else 0
	end
	self.hint.Text = if st.carriers > 0 then `A CORE WAS STOLEN! Kill the glowing enemy within {math.ceil(st.carrierLeft)}s`
		elseif p == "Lobby" then (if isHost then "FIRST: press START MATCH (bottom of the screen). Towers can only be built after it starts" else "Waiting for the host to start")
		elseif p == "Preparation" then `PREPARE: pick a tower below, tap the ground. Wave in {math.ceil(st.timeLeft)}s`
		elseif p == "WaveActive" then `WAVE {st.wave}: {st.enemies} enemies left. Don't let them reach the gate`
		elseif p == "Draft" then "Vote for a team upgrade"
		elseif p == "Victory" then "Victory!" else "Defeat"
	self.hint.BackgroundColor3 = if st.carriers > 0 then Color3.fromRGB(150, 40, 40) else BG
	self:renderPreview() -- ART-62 card replaces the old one-line "Next:" preview (server sends the rolled counts)
	self:lastStand(Config.LAST_STAND.enabled and p == "WaveActive" and st.cores <= Config.LAST_STAND.cores)
	if p == "WaveActive" and st.daring and (st.combo or 0) < 3 then
		self.sub.Text, self.sub.Visible = `DARE ACTIVE: {st.daring}`, true
		self.sub.TextColor3 = Color3.fromRGB(255, 150, 90)
	elseif p == "WaveActive" and (st.combo or 0) >= 3 then
		self.sub.Text, self.sub.Visible = `Combo x{st.combo}  (best {st.bestCombo or 0})`, true
		self.sub.TextColor3 = Color3.fromRGB(255, 210, 80)
	else
		self.sub.Visible = false
	end
	self:markUpgradable(st.cash)
	self:tutorial(st)
	self:coach(st)
	self:feltCheck(st)
	self.host.Visible = isHost and (p == "Lobby" or p == "Preparation") -- results have their own Play again button (ART-63)
	self.host.Text = if p == "Lobby" then "Start Match" else (if (st.earlyBonus or 0) > 0 then `Start Wave (+{st.earlyBonus})` else "Start Wave")
	local md = Config.MODES[st.mode or Config.DEFAULT_MODE]
	self.mode.Visible = p == "Lobby"
	self.homeLobby.Visible = p == "Lobby"
	local wt = st.waiting -- party members still loading: Start waits for them (gap audit item 2)
	if isHost and p == "Lobby" and wt then self.host.Text = `Waiting {wt.of - wt.n}/{wt.of} ({wt.left}s)` end
	self.mode.Text = if isHost then `{md.label}  (tap to change)` else md.label
	self.speed.Visible = isHost and p == "WaveActive"
	local dr = st.dare
	self.dare.Visible = dr ~= nil
	if dr then
		self.dare.Text = `DARE: {dr.name} ({dr.desc}). Wave pay x{dr.pay}, more if no leaks. ` .. (if dr.accepted then "ACCEPTED" .. (if isHost then " (tap to cancel)" else "") elseif isHost then "Tap to accept" else "Host decides")
		self.dare.BackgroundColor3 = if dr.accepted then Color3.fromRGB(150, 60, 30) else BG
	end
	self.speed.Text = `Speed {st.speed}x`
	self:refreshPanel()
	local d = st.draft
	self.draft.Visible = p == "Draft" and d ~= nil
	if d then
		self.draftTitle.Text = `Team draft - vote ({math.ceil(d.timeLeft)}s)`
		for i, b in self.draftBtns do
			local o = d.options[i]
			b.Visible = o ~= nil
			if o then
				b.Text = `{o.name}\n[{o.cat}]\n\n{o.text}\n\nVotes: {o.votes}`
				b.BackgroundColor3 = if self.myVote == i then Color3.fromRGB(70, 110, 60) else BG
			end
		end
	else
		self.myVote = nil
	end
	local unsaved = st.unsaved ~= nil and table.find(st.unsaved, Players.LocalPlayer.UserId) ~= nil
	local r = st.results
	self.unsavedL.Visible = unsaved and r == nil
	self.results.Visible = r ~= nil
	if r then
		self.resTitle.Text = if st.mode == "Endless" then `ENDLESS: reached wave {r.wavesCleared}` elseif p == "Victory" then "VICTORY" else "DEFEAT" .. (if st.reason ~= "" then ": " .. st.reason else "")
		self.resTitle.TextColor3 = if p == "Victory" or (st.mode == "Endless" and r.wavesCleared >= 10) then Color3.fromRGB(120, 230, 140) else Color3.fromRGB(255, 90, 78)
		self.resGoal.Text = (r.goals and r.goals[tostring(Players.LocalPlayer.UserId)]) or r.goal or ""
		local rd = st.ready
		if isHost then
			self.again.Text = if rd and rd.of > 0 then `Play again ({rd.n}/{rd.of} ready)` else "Play again"
		else
			self.again.Text = if self.readySent then "Ready! Waiting for host" else "Ready for rematch"
		end
		self.leaveIsLobby = isHost
		self.leave.Text = if isHost then "Lobby" else "Back to Kingdom"
		self.leave.Visible = true
		self.home.Visible = isHost
		local lines = { `Waves cleared {r.wavesCleared}/{st.waves}   Cores left {r.coresLeft}/{st.maxCores}`, "" }
		local payL = r.pay and r.pay[tostring(Players.LocalPlayer.UserId)] -- what this player earned, or why nothing (gap audit item 3)
		if payL then table.insert(lines, `<font color="#ffd75a"><b>{payL}</b></font>`); table.insert(lines, "") end
		if unsaved then table.insert(lines, `<font color="#ff7070"><b>NOT SAVED:</b> saving was unavailable, so your rewards from this match will not be kept.</font>`); table.insert(lines, "") end
		for _, pl in r.players do
			table.insert(lines, `<b>{pl.name}</b>  {pl.share}% contribution`)
			table.insert(lines, `  Towers {pl.towerDamage} dmg ({pl.towers} built)  Hero {pl.heroDamage}` .. (if pl.mountDamage > 0 then `  Horse {pl.mountDamage}` else ""))
			table.insert(lines, `  Rally buffs {pl.rally}  Wall {pl.wall}s  Cores recovered {pl.recovered}  Kills {pl.kills}`)
		end
		table.insert(lines, "")
		if r.bestCombo then table.insert(lines, `Best combo x{r.bestCombo} (+{r.comboCash} cash)   Early calls +{r.earlyCash}   Gilded caught {r.gildedKills}   Dares {r.daresTaken or 0} ({r.daresFlawless or 0} flawless)`); table.insert(lines, "") end
		if st.sw and st.sw.used then table.insert(lines, "Second Wind was used this match."); table.insert(lines, "") end
		if r.tip then table.insert(lines, "Tip: " .. r.tip); table.insert(lines, "") end
		self.results.Text = table.concat(lines, "\n")
	else
		self.readySent = nil
	end
	if r then self.toastL.Visible = false end
end

-- Guided first match (wave 1 only, no popups): override the banner with 3 plain steps; report each step once for analytics.
--- First matches only (Config.TUTORIAL.matches): veterans keep the wave 1 banner free (gap audit item 6).
local function newPlayer(): boolean
	local n = Players.LocalPlayer:GetAttribute("Matches")
	return n == nil or n < Config.TUTORIAL.matches
end

-- One-time tips the first time each thing happens in a new player's match (the Shellback card already works this way).
function Hud:coach(st)
	if not newPlayer() then return end
	self.coachSeen = self.coachSeen or {}
	local function once(key, text)
		if self.coachSeen[key] then return end
		self.coachSeen[key] = true
		self:banner(text, 4, 7)
		if self.cb.onTut then self.cb.onTut("tip_" .. key) end
	end
	if st.carriers > 0 then once("stolen", "A CORE WAS STOLEN! The carrier walks back to the spawn. Hit it with your hero or towers to win the core back") end
	if st.phase == "Draft" then once("draft", "TEAM DRAFT: everyone votes for one bonus. The top pick lasts for the rest of the match") end
	if st.phase == "WaveActive" and st.wave == 2 and not Config.HERO.disabled.mode then once("wall", "TIP: tap Wall (E) and your hero becomes a barrier that holds enemies back. Tap again to move") end
	if st.phase == "Preparation" and st.wave == 3 and Config.FUN.overdrive.enabled then once("overdrive", "TIP: select a tower and tap Overdrive (Q) for a short burst of fast fire") end
	if st.phase == "Preparation" and st.wave == 2 then once("perk", "TIP: upgrading a tower lets you pick a perk. Each perk changes how that tower fights") end
end

function Hud:tutorial(st)
	if not newPlayer() then return end
	if st.wave ~= 1 or st.carriers > 0 or (st.phase ~= "Preparation" and st.phase ~= "WaveActive") then return end
	self.tutSeen = self.tutSeen or {}
	local step, text
	if st.phase == "Preparation" then
		if st.towers == 0 then
			step, text = "1_place", "STEP 1/4: tap a tower below, then tap the ground to build it. Towers shoot by themselves"
		elseif st.towers == 1 then
			step, text = "2_second", "STEP 2/4: nice! Build a second tower. Hold WASD or the stick later to move your hero"
		else
			step, text = "3_start", "STEP 3/4: tap a tower to upgrade it and pick a perk. Press START WAVE when ready"
		end
	else
		step, text = "4_fight", "STEP 4/4: enemies follow the road to the gate. Stand in their way with your hero. Don't let them through"
	end
	self.hint.Text = text
	if not self.tutSeen[step] then
		self.tutSeen[step] = true
		if self.cb.onTut then self.cb.onTut(step) end
	end
end

-- One-tap "how did that feel?" after waves 2 and 5 and at the end of the match. Feeds the data collector.
function Hud:feltCheck(st)
	local tag = if st.phase == "Preparation" and st.wave == 3 then "w2" elseif st.phase == "Preparation" and st.wave == 6 then "w5"
		elseif st.phase == "Victory" or st.phase == "Defeat" then "end" else nil
	self.feltDone = self.feltDone or {}
	if not tag or self.feltDone[tag .. (st.phase)] then
		if not tag and self.feltFrame then self.feltFrame.Visible = false end
		return
	end
	self.feltDone[tag .. st.phase] = true
	if not self.feltFrame then
		local f = Instance.new("Frame")
		f.Size, f.Position, f.AnchorPoint, f.BackgroundColor3, f.BackgroundTransparency = UDim2.fromOffset(330, 78), UDim2.new(0, 12, 1, -150), Vector2.new(0, 1), BG, 0.2
		f.Parent = self.root
		corner(f)
		self.feltFrame = f
		self.feltTitle = label(f, "", UDim2.new(1, -8, 0, 28), UDim2.fromOffset(4, 4))
		for i, v in { "bored", "right", "stressed", "unfair" } do
			button(f, v, UDim2.fromOffset(76, 34), UDim2.fromOffset(4 + (i - 1) * 80, 38), function()
				if self.cb.onFelt then self.cb.onFelt(v, self.feltTag) end
				f.Visible = false
			end)
		end
	end
	self.feltTag = tag
	self.feltTitle.Text = if tag == "end" then "How did the whole match feel?" else `How did waves 1-{if tag == "w2" then 2 else 5} feel?`
	self.feltFrame.Visible = true
	task.delay(15, function() if self.feltTag == tag and self.feltFrame then self.feltFrame.Visible = false end end)
end
return Hud
