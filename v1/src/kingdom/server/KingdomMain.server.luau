--!nonstrict
-- Kingdom place entry (persistent town). Server authority: profile, production, building, daily claim, battle handoff.
-- Ground first, so players never fall even if a later require fails (the red debug overlay shows the error).
-- Ground + spawn only; building visuals are drawn per player on the client (each kingdom differs).
local floor = Instance.new("Part")
floor.Name, floor.Size, floor.Position, floor.Anchored = "TownGround", Vector3.new(220, 2, 220), Vector3.new(0, -1, 0), true
floor.Color, floor.Material = Color3.fromRGB(96, 132, 78), Enum.Material.Grass
floor.Parent = workspace
local spawn = Instance.new("SpawnLocation")
spawn.Name, spawn.Size, spawn.Position, spawn.Anchored, spawn.Neutral, spawn.Transparency = "TownSpawn", Vector3.new(10, 1, 10), Vector3.new(0, 0.5, 30), true, true, 1
spawn.Parent = workspace

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.V1.Config)
local Profile = require(script.Parent.ProfileService)
local Kingdom = require(script.Parent.KingdomService)
local Treasury = require(script.Parent.TreasuryService)
local Handoff = require(script.Parent.HandoffService)
local Analytics = require(script.Parent.Analytics)
require(script.Parent.DebugLog).init()
require(script.Parent.AlphaService).init()

local remotes = Instance.new("Folder")
remotes.Name = "V1Kingdom"
local request, state = Instance.new("RemoteEvent"), Instance.new("RemoteEvent")
request.Name, state.Name = "Request", "State"
request.Parent, state.Parent = remotes, remotes
remotes.Parent = RS

Profile.init(true)
Kingdom.init()
Analytics.init("kingdom")
local deviceSeen = {}

-- ===== Co-op parties (this Kingdom server only; max Config.MATCH_MAX_PLAYERS). The host starts the battle for everyone. =====
local parties = {} -- [hostUserId] = { host = Player, members = { Player } }
local memberOf = {} -- [userId] = hostUserId
local rejoinOk = {} -- [userId] = true while a live match can be rejoined (refreshed from MemoryStore)

local function partyView(p: Player)
	local view = { open = {} }
	local hid = memberOf[p.UserId]
	local my = hid and parties[hid]
	if my then
		local names = {}
		for _, m in my.members do table.insert(names, m.DisplayName) end
		view.mine = { hostName = my.host.DisplayName, isHost = my.host == p, names = names, n = #my.members }
	end
	for id, party in parties do
		if id ~= hid and #party.members < Config.MATCH_MAX_PLAYERS and #view.open < 6 then
			table.insert(view.open, { hostId = id, name = party.host.DisplayName, n = #party.members })
		end
	end
	return view
end

local function push(p: Player, msg: string?, spin: number?)
	local snap = Kingdom.snapshot(p)
	if not snap then return end
	snap.treasury = Treasury.status(p)
	snap.msg = msg
	snap.spin = spin
	snap.party = partyView(p)
	snap.maxParty = Config.MATCH_MAX_PLAYERS
	snap.canRejoin = rejoinOk[p.UserId] == true
	state:FireClient(p, snap)
end
local function pushAll(skip: Player?)
	for _, q in Players:GetPlayers() do if q ~= skip then push(q) end end
end

local function leaveParty(p: Player): string?
	local hid = memberOf[p.UserId]
	local party = hid and parties[hid]
	if not party then return nil end
	if party.host == p then -- host leaves = party disbands
		for _, m in party.members do memberOf[m.UserId] = nil end
		parties[hid] = nil
		for _, m in party.members do if m ~= p then push(m, p.DisplayName .. " closed the party") end end
		return "Party closed"
	end
	local i = table.find(party.members, p)
	if i then table.remove(party.members, i) end
	memberOf[p.UserId] = nil
	for _, m in party.members do push(m, p.DisplayName .. " left the party") end
	return "Left the party"
end
Handoff.onFailed = function(p, msg) push(p, msg) end

local last = {}
local function handle(p, d)
	if type(d) ~= "table" or type(d.type) ~= "string" then return end
	local now = os.clock()
	if now - (last[p] or 0) < 0.15 then return end -- rate limit
	last[p] = now
	if d.type == "build" and type(d.id) == "string" then
		local ok, why = Kingdom.build(p, d.id)
		if ok then
			local prof = Profile.loaded[p.UserId]
			Analytics.event(p, "build", { id = d.id, lvl = prof and prof.kingdom.buildings[d.id] })
		end
		local unlock = (d.id == Config.GEAR.weapon.building or d.id == Config.GEAR.tack.building) and " - new hero gear: tap Gear" or ""
		push(p, if ok then d.id .. " built" .. unlock else why)
	elseif d.type == "claim" then
		local ok, why, seg = Treasury.claim(p)
		if ok then Analytics.event(p, "spin", { seg = seg, name = Config.WHEEL[seg].name }) end
		push(p, if ok then "Daily spin: " .. Config.WHEEL[seg].name else why, if ok then seg else nil)
	elseif d.type == "play" then
		local hid = memberOf[p.UserId]
		local party = hid and parties[hid]
		if party and party.host ~= p then push(p, "Only the party host can start the battle"); return end
		local group = if party then table.clone(party.members) else { p }
		local ok, msg = Handoff.sendToBattle(p, group)
		for _, m in group do push(m, if ok and m ~= p then p.DisplayName .. " started the battle..." else msg) end
		if ok then Analytics.event(p, "play", { party = #group }) end
	elseif d.type == "partyOpen" then
		if memberOf[p.UserId] then push(p, "You are already in a party"); return end
		parties[p.UserId] = { host = p, members = { p } }
		memberOf[p.UserId] = p.UserId
		push(p, "Party open: friends in this town can join you")
		pushAll(p)
	elseif d.type == "partyJoin" and type(d.host) == "number" then
		local party = parties[d.host]
		if memberOf[p.UserId] then push(p, "Leave your party first"); return end
		if not party then push(p, "That party is gone"); return end
		if #party.members >= Config.MATCH_MAX_PLAYERS then push(p, "That party is full"); return end
		table.insert(party.members, p)
		memberOf[p.UserId] = d.host
		for _, m in party.members do push(m, if m == p then "Joined " .. party.host.DisplayName .. "'s party" else p.DisplayName .. " joined the party") end
		pushAll()
	elseif d.type == "partyLeave" then
		local msg = leaveParty(p)
		push(p, msg or "You are not in a party")
		pushAll(p)
	elseif d.type == "equip" and type(d.slot) == "string" and type(d.id) == "string" then
		local ok, msg = Kingdom.equip(p, d.slot, d.id)
		if ok then Analytics.event(p, "equip", { slot = d.slot, id = d.id }) end
		push(p, msg)
	elseif d.type == "rejoin" then
		local ok, msg = Handoff.rejoin(p)
		if not ok then rejoinOk[p.UserId] = nil end
		push(p, msg)
	elseif d.type == "device" then -- client-reported device (analytics only, once per join)
		local dev = Analytics.cleanDevice(d.dev)
		if dev and not deviceSeen[p.UserId] then deviceSeen[p.UserId] = true; Analytics.event(p, "device", dev) end
	elseif d.type == "sync" then
		Kingdom.settle(p)
		push(p)
	end
end
request.OnServerEvent:Connect(function(p, d) -- every request runs guarded: one bad request never breaks the town for others
	local ok, err = xpcall(handle, debug.traceback, p, d)
	if not ok then
		warn("[V1] kingdom request failed: " .. tostring(err))
		push(p, if game:GetService("RunService"):IsStudio() then "SERVER ERROR: " .. string.sub(tostring(err), 1, 160) else "Something went wrong. Please try again.")
	end
end)
Players.PlayerRemoving:Connect(function(p)
	last[p] = nil; deviceSeen[p.UserId] = nil; rejoinOk[p.UserId] = nil
	if leaveParty(p) then pushAll(p) end
end)

-- Rejoin check (MemoryStore; no-op until Config.PLACES is live): on join and every 15 s.
local function checkRejoin(p: Player)
	if not Handoff.live() then return end
	local was = rejoinOk[p.UserId] == true
	local now = Handoff.rejoinInfo(p.UserId) ~= nil
	rejoinOk[p.UserId] = now or nil
	if now ~= was and p.Parent then push(p, if now then "Your battle is still running: tap Rejoin" else nil) end
end
Players.PlayerAdded:Connect(function(p) task.spawn(checkRejoin, p) end)
task.spawn(function()
	while true do
		task.wait(15)
		for _, p in Players:GetPlayers() do task.spawn(checkRejoin, p) end
	end
end)

task.spawn(function()
	while true do
		task.wait(5)
		for _, p in Players:GetPlayers() do push(p) end
	end
end)
