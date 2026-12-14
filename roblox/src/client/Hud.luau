--!strict
--[[
	Hud.luau — the on-screen interface, built in code (no hand-made GUI needed).

	  Top bar     wave, theme, gold, lives, oil (interest), keepers, timer
	  Bottom bar  tower buttons (1/2/3), hire keeper, call wave, speed, shop
	  Right panel the selected tower: upgrade / sell / targeting
	  Centre      1-of-3 pick cards, end-of-night panel, shop
	  Toasts      short messages from the server

	The HUD never changes the game itself. Buttons call the handlers given to Hud.new,
	which send actions to the server.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Lanternfall")
local Config = require(Shared:WaitForChild("Config"))
local Theme = require(Shared:WaitForChild("Theme"))

export type Handlers = {
	action: (payload: { [string]: any }) -> (),
	selectBuild: (kind: string?) -> (),
	deselect: () -> (),
	shop: (key: string) -> (),
}

export type UiState = { buildKind: string?, selectedTowerId: number? }

local Hud = {}

local FONT = Enum.Font.GothamBold
local FONT_BODY = Enum.Font.Gotham

-- ============================================================ tiny GUI helpers

local function make(className: string, props: { [string]: any }, children: { Instance }?): any
	local inst = Instance.new(className)
	for k, v in props do
		if k ~= "Parent" then
			(inst :: any)[k] = v
		end
	end
	for _, c in children or {} do
		c.Parent = inst
	end
	if props.Parent then
		inst.Parent = props.Parent
	end
	return inst
end

local function corner(px: number): UICorner
	return make("UICorner", { CornerRadius = UDim.new(0, px) })
end

local function stroke(color: Color3, thickness: number): UIStroke
	return make("UIStroke", { Color = color, Thickness = thickness, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end

local function label(props: { [string]: any }): TextLabel
	local base: { [string]: any } = { BackgroundTransparency = 1, Font = FONT, TextColor3 = Theme.ui.textLight, TextScaled = true, Size = UDim2.fromOffset(100, 24) }
	for k, v in props do
		base[k] = v
	end
	return make("TextLabel", base)
end

local function button(text: string, color: Color3, size: UDim2, onClick: () -> ()): TextButton
	local b = make("TextButton", {
		Text = text,
		Size = size,
		BackgroundColor3 = color,
		Font = FONT,
		TextColor3 = Theme.ui.textLight,
		TextScaled = true,
		AutoButtonColor = true,
	}, {
		corner(8),
		stroke(Theme.ui.ink, 2),
		make("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4) }),
	})
	b.Activated:Connect(onClick)
	return b
end

local function panel(props: { [string]: any }): Frame
	local base: { [string]: any } = { BackgroundColor3 = Theme.ui.night, BackgroundTransparency = 0.1 }
	for k, v in props do
		base[k] = v
	end
	return make("Frame", base, { corner(10), stroke(Theme.ui.ink, 3) })
end

local function list(dir: Enum.FillDirection, padding: number, align: Enum.HorizontalAlignment?): UIListLayout
	return make("UIListLayout", {
		FillDirection = dir,
		Padding = UDim.new(0, padding),
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = align or Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
	})
end

-- ============================================================ build

function Hud.new(h: Handlers)
	local gui = make("ScreenGui", {
		Name = "LanternfallHud",
		ResetOnSpawn = false,
		IgnoreGuiInset = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	})
	-- Scale everything with screen height so phones and PCs both fit.
	local scale = make("UIScale", { Parent = gui })
	local function rescale()
		local cam = workspace.CurrentCamera
		scale.Scale = math.clamp(cam.ViewportSize.Y / 720, 0.55, 1.25)
	end
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	rescale()

	-- ---------------------------------------------------- top bar
	local top = panel({ Name = "TopBar", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 6), Size = UDim2.fromOffset(820, 44), Parent = gui })
	list(Enum.FillDirection.Horizontal, 14).Parent = top
	local waveL = label({ Size = UDim2.fromOffset(120, 30), LayoutOrder = 1, Parent = top })
	local themeL = label({ Size = UDim2.fromOffset(230, 26), LayoutOrder = 2, TextColor3 = Theme.fog.glow, Font = FONT_BODY, Parent = top })
	local goldL = label({ Size = UDim2.fromOffset(90, 30), LayoutOrder = 3, TextColor3 = Theme.ui.gold, Parent = top })
	local livesL = label({ Size = UDim2.fromOffset(80, 30), LayoutOrder = 4, TextColor3 = Theme.ui.warn, Parent = top })
	local oilL = label({ Size = UDim2.fromOffset(90, 26), LayoutOrder = 5, TextColor3 = Color3.fromHex("#E8A33A"), Parent = top })
	local timerL = label({ Size = UDim2.fromOffset(110, 26), LayoutOrder = 6, Parent = top })

	-- ---------------------------------------------------- toasts
	local toastBox = make("Frame", { Name = "Toasts", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 58), Size = UDim2.fromOffset(600, 160), Parent = gui })
	make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center, Parent = toastBox })

	-- ---------------------------------------------------- bottom bar
	local bottom = panel({ Name = "BottomBar", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -8), Size = UDim2.fromOffset(930, 70), Parent = gui })
	list(Enum.FillDirection.Horizontal, 8).Parent = bottom

	local towerButtons: { [string]: TextButton } = {}
	for i, kind in Config.TOWER_ORDER do
		local def = Config.TOWERS[kind]
		local b = button("", Theme.light[def.color]:Lerp(Theme.ui.ink, 0.35), UDim2.fromOffset(140, 56), function()
			h.selectBuild(kind)
		end)
		b.LayoutOrder = i
		b.Parent = bottom
		towerButtons[kind] = b
	end
	local keeperB = button("", Theme.ui.wood, UDim2.fromOffset(130, 56), function()
		h.action({ type = "hireKeeper" })
	end)
	keeperB.LayoutOrder = 10
	keeperB.Parent = bottom
	local callB = button("", Theme.ui.go, UDim2.fromOffset(150, 56), function()
		h.action({ type = "callWave" })
	end)
	callB.LayoutOrder = 11
	callB.Parent = bottom
	local currentSpeed = 1
	local speedB = button("1x", Theme.ui.info, UDim2.fromOffset(60, 56), function()
		local i = table.find(Config.SPEEDS, currentSpeed) or 1
		h.action({ type = "setSpeed", speed = Config.SPEEDS[i % #Config.SPEEDS + 1] })
	end)
	speedB.LayoutOrder = 12
	speedB.Parent = bottom
	local shopOpen = false
	local shopPanel: Frame
	local shopB = button("Shop", Color3.fromHex("#FF7AA8"), UDim2.fromOffset(80, 56), function()
		shopOpen = not shopOpen
		shopPanel.Visible = shopOpen
	end)
	shopB.LayoutOrder = 13
	shopB.Parent = bottom

	-- Build-mode hint + cancel (above the bottom bar).
	local buildHint = panel({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -86), Size = UDim2.fromOffset(460, 36), Visible = false, Parent = gui })
	list(Enum.FillDirection.Horizontal, 8).Parent = buildHint
	local buildHintL = label({ Size = UDim2.fromOffset(330, 24), Font = FONT_BODY, Parent = buildHint })
	button("Cancel", Theme.ui.warn, UDim2.fromOffset(90, 28), function()
		h.selectBuild(nil)
	end).Parent = buildHint

	-- ---------------------------------------------------- selected tower panel
	local towerPanel = panel({ Name = "TowerPanel", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(220, 230), Visible = false, Parent = gui })
	list(Enum.FillDirection.Vertical, 8).Parent = towerPanel
	local tpName = label({ Size = UDim2.fromOffset(200, 28), LayoutOrder = 1, Parent = towerPanel })
	local tpInfo = label({ Size = UDim2.fromOffset(200, 20), LayoutOrder = 2, Font = FONT_BODY, Parent = towerPanel })
	local selectedId: number? = nil
	local selectedTargeting = "first"
	local upB = button("Upgrade", Theme.ui.go, UDim2.fromOffset(200, 40), function()
		if selectedId then
			h.action({ type = "upgrade", towerId = selectedId })
		end
	end)
	upB.LayoutOrder = 3
	upB.Parent = towerPanel
	local tgB = button("Target: First", Theme.ui.info, UDim2.fromOffset(200, 36), function()
		if selectedId then
			local order = { "first", "last", "strong" }
			local i = table.find(order, selectedTargeting) or 1
			h.action({ type = "setTargeting", towerId = selectedId, mode = order[i % 3 + 1] })
		end
	end)
	tgB.LayoutOrder = 4
	tgB.Parent = towerPanel
	local sellB = button("Sell", Theme.ui.warn, UDim2.fromOffset(200, 36), function()
		if selectedId then
			h.action({ type = "sell", towerId = selectedId })
			h.deselect()
		end
	end)
	sellB.LayoutOrder = 5
	sellB.Parent = towerPanel
	local closeB = button("Close", Theme.ui.disabled, UDim2.fromOffset(200, 30), function()
		h.deselect()
	end)
	closeB.LayoutOrder = 6
	closeB.Parent = towerPanel

	-- ---------------------------------------------------- pick cards
	local pickPanel = panel({ Name = "Picks", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromOffset(720, 250), Visible = false, Parent = gui })
	label({ Text = "Choose one", Size = UDim2.new(1, 0, 0, 34), Position = UDim2.fromOffset(0, 8), Parent = pickPanel })
	local pickRow = make("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 50), Size = UDim2.new(1, 0, 1, -60), Parent = pickPanel })
	list(Enum.FillDirection.Horizontal, 12).Parent = pickRow
	local pickCards: { TextButton } = {}
	for i = 1, 3 do
		local b = button("", Theme.ui.wood, UDim2.fromOffset(220, 180), function()
			h.action({ type = "pick", index = i })
		end)
		b.TextScaled = false
		b.TextSize = 18
		b.TextWrapped = true
		b.LayoutOrder = i
		b.Parent = pickRow
		pickCards[i] = b
	end

	-- ---------------------------------------------------- end panel
	local endPanel = panel({ Name = "EndPanel", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromOffset(460, 200), Visible = false, Parent = gui })
	list(Enum.FillDirection.Vertical, 12).Parent = endPanel
	local endTitle = label({ Size = UDim2.fromOffset(420, 44), LayoutOrder = 1, Parent = endPanel })
	local endInfo = label({ Size = UDim2.fromOffset(420, 26), LayoutOrder = 2, Font = FONT_BODY, Parent = endPanel })
	local againB = button("Play again", Theme.ui.go, UDim2.fromOffset(200, 50), function()
		h.action({ type = "restart" })
	end)
	againB.LayoutOrder = 3
	againB.Parent = endPanel

	-- ---------------------------------------------------- shop
	shopPanel = panel({ Name = "Shop", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromOffset(520, 330), Visible = false, Parent = gui })
	list(Enum.FillDirection.Vertical, 8).Parent = shopPanel
	label({ Text = "Lantern Shop", Size = UDim2.fromOffset(480, 34), LayoutOrder = 0, Parent = shopPanel })
	local shopButtons: { [string]: TextButton } = {}
	for i, it in Config.SHOP do
		local row = make("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(490, 50), LayoutOrder = i, Parent = shopPanel })
		label({ Text = `{it.name}  ({if it.kind == "pass" then "pass" else "item"})`, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.fromOffset(340, 24), Parent = row })
		label({ Text = it.text, TextXAlignment = Enum.TextXAlignment.Left, Font = FONT_BODY, TextColor3 = Theme.fog.glow, Position = UDim2.fromOffset(0, 26), Size = UDim2.fromOffset(340, 20), Parent = row })
		local b = button(`R$ {it.priceHint}`, Theme.ui.go, UDim2.fromOffset(130, 44), function()
			h.shop(it.key)
		end)
		b.Position = UDim2.fromOffset(355, 3)
		b.Parent = row
		shopButtons[it.key] = b
	end
	local shopClose = button("Close", Theme.ui.disabled, UDim2.fromOffset(160, 34), function()
		shopOpen = false
		shopPanel.Visible = false
	end)
	shopClose.LayoutOrder = 99
	shopClose.Parent = shopPanel

	-- ---------------------------------------------------- controls hint (PC)
	label({
		Text = "WASD move your Keeper | 1-3 build | click tower to select | R upgrade | X sell | T target | G call wave | F speed | Q cancel",
		Font = FONT_BODY,
		TextScaled = false,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Theme.fog.mist,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 10, 1, -84),
		Size = UDim2.fromOffset(700, 16),
		Parent = gui,
	})

	-- ============================================================ API

	local api = {}
	local toastCount = 0

	--- Refreshes everything from the latest server snapshot.
	function api.update(state: { [string]: any }, ui: UiState)
		local over = state.phase == "won" or state.phase == "lost"
		waveL.Text = `Wave {state.wave}/{state.totalWaves}`
		themeL.Text = if state.phase == "build" then `Next: {state.theme}` else state.theme
		goldL.Text = `{state.gold} gold`
		livesL.Text = `{state.lives} lives`
		oilL.Text = `+{state.interest} oil`
		if state.phase == "build" then
			timerL.Text = `Build {state.buildSecs}s`
		elseif state.phase == "wave" then
			timerL.Text = `{state.enemiesLeft} left`
		else
			timerL.Text = ""
		end
		timerL.TextColor3 = if state.deepFog then Theme.fog.mist else Theme.ui.textLight

		for _, kind in Config.TOWER_ORDER do
			local def = Config.TOWERS[kind]
			local b = towerButtons[kind]
			local unlocked = table.find(state.colors, def.color) ~= nil
			local cost = state.costs[kind]
			local key = table.find(Config.TOWER_ORDER, kind)
			b.Text = if unlocked then `[{key}] {def.name}\n{cost} gold` else `{def.name}\nlocked`
			b.BackgroundColor3 = if not unlocked
				then Theme.ui.disabled
				elseif ui.buildKind == kind then Theme.light[def.color]
				else Theme.light[def.color]:Lerp(Theme.ui.ink, 0.35)
			b.TextTransparency = if unlocked and state.gold >= cost then 0 else 0.45
		end
		keeperB.Text = `Keeper {state.keepers}/{Config.KEEPER_CAP}\n{Config.KEEPER_COST} gold`
		if state.phase == "build" then
			callB.Text = `[G] Call wave\n+{state.callBonus} gold`
		else
			callB.Text = if state.canCall then "[G] Next wave\nnow" else "[G] Next wave\nnot yet"
		end
		callB.BackgroundColor3 = if state.canCall then Theme.ui.go else Theme.ui.disabled
		currentSpeed = state.speed
		speedB.Text = `{state.speed}x`

		for key, b in shopButtons do
			if state.owned[key] then
				b.Text = "Owned"
				b.BackgroundColor3 = Theme.ui.disabled
			end
		end

		buildHint.Visible = ui.buildKind ~= nil
		if ui.buildKind then
			buildHintL.Text = `Click a grass tile to build {Config.TOWERS[ui.buildKind].name}`
		end

		-- Selected tower panel.
		local sel = nil
		for _, t in state.towers do
			if t.id == ui.selectedTowerId then
				sel = t
			end
		end
		selectedId = if sel then sel.id else nil
		towerPanel.Visible = sel ~= nil
		if sel then
			local def = Config.TOWERS[sel.kind]
			selectedTargeting = sel.targeting
			tpName.Text = `{def.name}  L{sel.level}`
			tpInfo.Text = def.blurb
			upB.Text = if sel.upgradeCost then `[R] Upgrade ({sel.upgradeCost})` else "Max level"
			upB.BackgroundColor3 = if sel.upgradeCost and state.gold >= sel.upgradeCost then Theme.ui.go else Theme.ui.disabled
			tgB.Text = `[T] Target: {sel.targeting}`
			sellB.Text = `[X] Sell (+{sel.sellValue})`
		end

		-- Picks.
		pickPanel.Visible = #state.picks > 0 and not over
		for i, card in pickCards do
			local p = state.picks[i]
			card.Visible = p ~= nil
			if p then
				card.Text = `{p.title}\n\n{p.text}`
				card.BackgroundColor3 = if p.color then Theme.light[p.color]:Lerp(Theme.ui.ink, 0.3) else Theme.ui.wood
			end
		end

		-- End of night.
		endPanel.Visible = over
		if over then
			endTitle.Text = if state.phase == "won" then "Dawn breaks. You held the gate!" else "The fog took the gate"
			endTitle.TextColor3 = if state.phase == "won" then Theme.ui.go else Theme.ui.warn
			endInfo.Text = `Waves {state.wave}/{state.totalWaves}  |  Creatures {state.kills}  |  Lives {state.lives}`
		end
	end

	--- Shows a short message that fades after a few seconds.
	function api.toast(text: string, colorHex: string?)
		toastCount += 1
		local t = label({
			LayoutOrder = toastCount,
			Text = text,
			Size = UDim2.fromOffset(580, 26),
			BackgroundTransparency = 0.25,
			BackgroundColor3 = Theme.ui.ink,
			TextColor3 = if colorHex then Color3.fromHex(colorHex) else Theme.ui.textLight,
			Font = FONT,
			Parent = toastBox,
		})
		corner(6).Parent = t
		local kids = toastBox:GetChildren()
		if #kids > 6 then -- keep at most 5 toasts
			for _, k in kids do
				if k:IsA("TextLabel") and k ~= t then
					k:Destroy()
					break
				end
			end
		end
		task.delay(3, function()
			if t.Parent then
				TweenService:Create(t, TweenInfo.new(0.5), { TextTransparency = 1, BackgroundTransparency = 1 }):Play()
				task.wait(0.6)
				t:Destroy()
			end
		end)
	end

	return api
end

export type Hud = typeof(Hud.new(({} :: any) :: Handlers))

return Hud
