--!nonstrict
-- Player-level analytics (retention handout 13.2), used by BOTH places. Match data stays in Telemetry.
-- Prints short lines the collector reads: [V1Session] once per join (return cohort: day N since first seen, gap since last),
-- [V1Event] for town actions (build, offline collection, daily spin) and client-reported device info.
-- Analytics only: never read for rewards or game logic. Lines stay under 900 chars (Studio log cut, see Telemetry).
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local Profile = require(script.Parent.ProfileService)

local A = { place = "?" }
local DAY = 86400

local function line(tag: string, t)
	local ok, json = pcall(HttpService.JSONEncode, HttpService, t)
	if ok then print("[" .. tag .. "] " .. string.sub(json, 1, 900)) end
end

--- One town/session event. data must be small (ids, counts).
function A.event(player: Player, kind: string, data)
	line("V1Event", { u = player.UserId, p = A.place, t = os.time(), k = kind, d = data })
end

--- Updates profile.stats (first/last seen, sessions, distinct days) and logs the return cohort.
--- dN = UTC days since first seen (0 = first day; 1 = D1 return, 7 = D7). gap = days since the last session.
function A.session(player: Player, p)
	local s, now = p.stats, os.time()
	local today = now // DAY
	local isNew = s.firstSeen == 0
	if isNew then s.firstSeen = now end
	local gap = if isNew then -1 else today - s.lastSeen // DAY
	if isNew or gap > 0 then s.days += 1 end
	s.sessions += 1
	s.lastSeen = now
	line("V1Session", { u = player.UserId, p = A.place, t = now, new = isNew, n = s.sessions, days = s.days,
		dN = today - s.firstSeen // DAY, gap = gap, matches = p.matches, temp = p.temporary == true })
end

--- Client-reported device (untrusted, analytics only). Returns a clean table or nil.
function A.cleanDevice(d)
	if type(d) ~= "table" then return nil end
	local function b(v) return v == true end
	local w, h = tonumber(d.w), tonumber(d.h)
	return { touch = b(d.touch), kb = b(d.kb), pad = b(d.pad), vr = b(d.vr),
		w = if w then math.clamp(math.floor(w), 0, 10000) else nil, h = if h then math.clamp(math.floor(h), 0, 10000) else nil }
end

function A.init(place: string)
	A.place = place
	local function onJoin(pl: Player)
		for _ = 1, 120 do if Profile.loaded[pl.UserId] then break end; task.wait(0.25) end
		local p = Profile.loaded[pl.UserId]
		if p then A.session(pl, p) end
	end
	Players.PlayerAdded:Connect(function(pl) task.spawn(onJoin, pl) end)
	for _, pl in Players:GetPlayers() do task.spawn(onJoin, pl) end
end

return A
