--!nonstrict
-- Shared team draft (§10): 3 options, majority vote, deterministic tie-break, 15 s, early end on majority / all voted.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.V1.Config)
local Telemetry = require(script.Parent.Telemetry)
local Mods = require(script.Parent.Modifiers)

local D = Config.DRAFT
local Draft = { active = false, taken = {} }
local st

function Draft.reset() Draft.active, Draft.taken, st = false, {}, nil end

function Draft.begin(seed: number, round: number, now: number)
	local pool = {}
	for _, o in D.pool do -- no duplicates; options for a switched-off hero skill (Config.HERO.disabled) are left out
		if not Draft.taken[o.id] and not (o.needs and Config.HERO.disabled[o.needs]) then table.insert(pool, o) end
	end
	local rng = Random.new(seed + round * 7919)
	for i = #pool, 2, -1 do local j = rng:NextInteger(1, i); pool[i], pool[j] = pool[j], pool[i] end
	local options = {}
	for i = 1, math.min(D.choices, #pool) do options[i] = pool[i] end
	st = { options = options, votes = {}, endsAt = now + D.seconds, seed = seed, round = round }
	Draft.active = true
end

function Draft.vote(uid: number, index)
	if not Draft.active or type(index) ~= "number" or index % 1 ~= 0 or index < 1 or index > #st.options then return end
	st.votes[uid] = index
end

local function counts()
	local c = table.create(#st.options, 0)
	for uid, idx in st.votes do if Players:GetPlayerByUserId(uid) then c[idx] += 1 end end -- leavers do not count
	return c
end

--- Returns the chosen option once resolved, else nil. Server owns the result.
function Draft.update(now: number)
	if not Draft.active then return nil end
	-- only still-connected players count; abstentions never create votes
	local eligible, voted = #Players:GetPlayers(), 0
	for uid in st.votes do if Players:GetPlayerByUserId(uid) then voted += 1 end end
	local c = counts()
	local majority = false
	for _, n in c do if n > eligible / 2 then majority = true end end
	if not (majority or (eligible > 0 and voted >= eligible) or now >= st.endsAt) then return nil end

	local top, tied = 0, {}
	for _, n in c do top = math.max(top, n) end
	for i, n in c do if n == top then table.insert(tied, i) end end -- top == 0 => all options tied
	local usedTiebreak = #tied > 1
	local pick = tied[1]
	if usedTiebreak then pick = tied[Random.new(st.seed + st.round * 31337):NextInteger(1, #tied)] end
	local opt = st.options[pick]
	Telemetry.event("draft", { round = st.round, eligible = eligible, votes = voted, abstained = eligible - voted,
		counts = c, tiebreak = usedTiebreak, picked = opt.id })
	Mods.apply(opt.mods)
	Draft.taken[opt.id] = true
	Draft.active = false
	return opt
end

function Draft.snapshot(now: number)
	if not Draft.active then return nil end
	local c, out = counts(), {}
	for i, o in st.options do out[i] = { name = o.name, text = o.text, cat = o.cat, votes = c[i] } end
	return { options = out, timeLeft = math.max(0, st.endsAt - now) }
end
return Draft
