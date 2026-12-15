--!nonstrict
-- Closed alpha support: optional allowlist, in-game feedback capture (printed + saved best-effort), build stamp lives in Config.ALPHA.
local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local Config = require(game:GetService("ReplicatedStorage").V1.Config)

local Alpha = {}
local lastAt, count = {}, {}

--- True if this player may be in the alpha. Empty allowlist = everyone who can reach the (private) experience.
function Alpha.allowed(p: Player): boolean
	local a = Config.ALPHA
	if not a.enabled or RunService:IsStudio() then return true end
	if #a.allowUserIds == 0 then return true end
	return p.UserId == game.CreatorId or table.find(a.allowUserIds, p.UserId) ~= nil
end

--- text is untrusted. Returns ok, message for the player.
function Alpha.feedback(p: Player, text, ctx): (boolean, string)
	if type(text) ~= "string" then return false, "Empty feedback" end
	text = string.sub(text, 1, Config.ALPHA.feedbackMaxChars)
	if #string.gsub(text, "%s", "") == 0 then return false, "Empty feedback" end
	local now = os.clock()
	if now - (lastAt[p] or -1e9) < Config.ALPHA.feedbackCooldown then return false, "Wait a few seconds before sending more" end
	if (count[p] or 0) >= Config.ALPHA.feedbackPerSession then return false, "Feedback limit reached this session" end
	lastAt[p], count[p] = now, (count[p] or 0) + 1
	local rec = { build = Config.ALPHA.build, userId = p.UserId, name = p.Name, t = os.time(), text = text, ctx = ctx, place = game.PlaceId, job = game.JobId }
	local ok, json = pcall(HttpService.JSONEncode, HttpService, rec)
	if ok then print("[V1Feedback] " .. json) end
	task.spawn(function()
		local okS, store = pcall(DataStoreService.GetDataStore, DataStoreService, "V1Feedback")
		if not okS then return end
		pcall(store.SetAsync, store, `{rec.t}_{p.UserId}_{count[p]}`, rec)
	end)
	return true, "Thanks! Feedback sent"
end

function Alpha.init()
	Players.PlayerRemoving:Connect(function(p) lastAt[p], count[p] = nil, nil end)
	Players.PlayerAdded:Connect(function(p)
		if not Alpha.allowed(p) then p:Kick("This is a closed alpha. You are not on the tester list.") end
	end)
end

return Alpha
