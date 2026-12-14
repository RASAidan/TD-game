--!nonstrict
-- Match HUD (§16.3 subset): top bar, tower build bar, host button, selected-tower panel, toast.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.V1.Config)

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
	g.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local self = { gui = g, last = nil, selected = nil, buttons = {} }

	local top = Instance.new("Frame")
	top.Size, top.Position, top.AnchorPoint, top.BackgroundTransparency = UDim2.fromOffset(700, 44), UDim2.new(0.5, 0, 0, 8), Vector2.new(0.5, 0), 1
	top.Parent = g
	local layout = Instance.new("UIListLayout")
	layout.FillDirection, layout.Padding = Enum.FillDirection.Horizontal, UDim.new(0, 6)
	layout.Parent = top
	self.cores = label(top, "", UDim2.fromOffset(270, 44), UDim2.new())
	self.cash = label(top, "", UDim2.fromOffset(130, 44), UDim2.new())
	self.wave = label(top, "", UDim2.fromOffset(150, 44), UDim2.new())
	self.timer = label(top, "", UDim2.fromOffset(130, 44), UDim2.new())

	-- build bar, bottom centre, 56 px tall buttons (>= 44 px touch target)
	local bar = Instance.new("Frame")
	bar.Size, bar.Position, bar.AnchorPoint, bar.BackgroundTransparency = UDim2.fromOffset(6 * 104, 60), UDim2.new(0.5, 0, 1, -8), Vector2.new(0.5, 1), 1
	bar.Parent = g
	for i, id in ORDER do
		local def = Config.TOWERS[id]
		local b = button(bar, `{def.name}\n{def.cost}`, UDim2.fromOffset(100, 56), UDim2.fromOffset((i - 1) * 104, 0), function() cb.onBuild(id) end)
		b.TextSize = 14
		self.buttons[id] = b
	end

	self.host = button(g, "Start Match", UDim2.fromOffset(150, 52), UDim2.new(1, -12, 1, -80), function() cb.onHost() end)
	self.host.AnchorPoint = Vector2.new(1, 1)
	self.speed = button(g, "Speed 1x", UDim2.fromOffset(110, 44), UDim2.new(1, -12, 1, -138), function() cb.onSpeed() end)
	self.speed.AnchorPoint = Vector2.new(1, 1)
	self.cam = button(g, "Tactical (Tab)", UDim2.fromOffset(150, 44), UDim2.new(1, -12, 0, 8), function() cb.onCamera() end)
	self.cam.AnchorPoint = Vector2.new(1, 0)

	local panel = Instance.new("Frame")
	panel.Size, panel.Position, panel.AnchorPoint, panel.BackgroundColor3 = UDim2.fromOffset(200, 230), UDim2.new(0, 12, 0.5, 0), Vector2.new(0, 0.5), BG
	panel.Visible = false
	panel.Parent = g
	corner(panel)
	self.panel = panel
	self.pInfo = label(panel, "", UDim2.new(1, -12, 0, 86), UDim2.fromOffset(6, 6))
	self.pInfo.TextSize, self.pInfo.TextScaled = 15, false
	self.pInfo.TextWrapped = true
	self.pUp = button(panel, "Upgrade", UDim2.new(1, -12, 0, 44), UDim2.fromOffset(6, 96), function() cb.onUpgrade() end)
	self.pTarget = button(panel, "Target", UDim2.new(1, -12, 0, 44), UDim2.fromOffset(6, 144), function() cb.onTarget() end)
	self.pSell = button(panel, "Sell", UDim2.new(1, -12, 0, 44), UDim2.fromOffset(6, 192), function() cb.onSell() end)

	self.toastL = label(g, "", UDim2.fromOffset(300, 36), UDim2.new(0.5, 0, 0, 64))
	self.toastL.AnchorPoint, self.toastL.Visible = Vector2.new(0.5, 0), false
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
	rp.Size, rp.Position, rp.AnchorPoint, rp.BackgroundColor3 = UDim2.fromOffset(520, 320), UDim2.new(0.5, 0, 0.5, 0), Vector2.new(0.5, 0.5), BG
	rp.TextColor3, rp.TextSize, rp.Font, rp.RichText = FG, 16, Enum.Font.Gotham, true
	rp.TextXAlignment, rp.TextYAlignment, rp.Visible = Enum.TextXAlignment.Left, Enum.TextYAlignment.Top, false
	rp.Parent = g
	corner(rp)
	Instance.new("UIPadding", rp).PaddingLeft = UDim.new(0, 14)
	self.results = rp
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

function Hud:setPlacing(defId)
	for id, b in self.buttons do b.BackgroundColor3 = if id == defId then Color3.fromRGB(70, 110, 60) else BG end
end

function Hud:setCameraText(tactical: boolean)
	self.cam.Text = if tactical then "Third person (Tab)" else "Tactical (Tab)"
end

function Hud:select(model)
	self.selected = model
	self:refreshPanel()
end

function Hud:refreshPanel()
	local m = self.selected
	if not m or not m.Parent then self.panel.Visible = false; self.selected = nil; return end
	self.panel.Visible = true
	local lvl = m:GetAttribute("Level")
	self.pInfo.Text = `{m:GetAttribute("DisplayName")}  Lv {lvl}\nDmg {m:GetAttribute("Damage")}  Range {m:GetAttribute("Range")}`
	local cost = m:GetAttribute("UpgradeCost")
	self.pUp.Text = if cost > 0 then `Upgrade ({cost})` else "Max level"
	self.pTarget.Text = `Target: {m:GetAttribute("Targeting")}`
	self.pSell.Text = `Sell (+{m:GetAttribute("SellValue")})`
end

function Hud:setState(st)
	self.last = st
	if self.logo then self.logo.Visible = st.phase == "Lobby" end
	self.cores.Text = `Cores {st.cores}/{st.maxCores}` .. (if st.carriers > 0 then `  STOLEN {st.carriers} ({math.ceil(st.carrierLeft)}s)` else "")
	self.cash.Text = `Cash {st.cash}`
	self.wave.Text = if st.wave > 0 then `Wave {st.wave}/{st.waves}` else "Lobby"
	local isHost = st.hostId == Players.LocalPlayer.UserId
	local p = st.phase
	self.timer.Text = if p == "Preparation" then `Prep {math.ceil(st.timeLeft)}s`
		elseif p == "WaveActive" then `Enemies {st.enemies}` else p
	self.host.Visible = isHost and (p == "Lobby" or p == "Preparation" or p == "Victory" or p == "Defeat")
	self.host.Text = if p == "Lobby" then "Start Match" elseif p == "Preparation" then "Start Wave" else "Restart"
	self.speed.Visible = isHost and p == "WaveActive"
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
	local r = st.results
	self.results.Visible = r ~= nil
	if r then
		local lines = { `<b>{if p == "Victory" then "VICTORY" else "DEFEAT: " .. st.reason}</b>   Waves cleared {r.wavesCleared}/{st.waves}   Cores left {r.coresLeft}/{st.maxCores}`, "" }
		for _, pl in r.players do
			table.insert(lines, `<b>{pl.name}</b>  {pl.share}% contribution`)
			table.insert(lines, `  Towers {pl.towerDamage} dmg ({pl.towers} built)  Hero {pl.heroDamage}  Horse {pl.mountDamage}`)
			table.insert(lines, `  Rally buffs {pl.rally}  Wall {pl.wall}s  Cores recovered {pl.recovered}  Kills {pl.kills}`)
		end
		table.insert(lines, "")
		table.insert(lines, r.goal)
		self.results.Text = table.concat(lines, "\n")
	end
	if r then self.toastL.Visible = false end
end
return Hud
