--!nonstrict
-- Client presentation only: background music and match stingers (wave start, victory, defeat), plus a soft click on every UI button.
-- Battle: Lobby/Preparation -> "prep", WaveActive -> "battle", boss on the field -> "boss", Victory/Defeat -> stinger, music off.
-- Kingdom: "kingdom". Every track and cue is silent until its id is filled in AssetIds.luau, so this is safe before uploading.
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")
local Config = require(script.Parent:WaitForChild("Config"))
local AssetIds = require(script.Parent:WaitForChild("AssetIds"))

local Audio = {}
local tracks = {} -- name -> Sound | false (not uploaded)
local current: string? = nil
local lastPlay = {}

local function track(name: string)
	if tracks[name] ~= nil then return tracks[name] or nil end
	local id = AssetIds.MUSIC[name]
	if not id or id == "" then tracks[name] = false; return nil end
	local s = Instance.new("Sound")
	s.Name, s.SoundId, s.Looped, s.Volume = "Music_" .. name, id, true, 0
	s.Parent = SoundService
	tracks[name] = s
	return s
end

local function musicOff(): boolean
	local p = Players.LocalPlayer
	return not Config.MUSIC.enabled or (p ~= nil and p:GetAttribute("MusicOff") == true)
end

--- Crossfade to a track (nil = silence). Paused tracks resume where they stopped, so loops do not restart on every wave.
function Audio.music(name: string?)
	if name == current then return end
	local M = Config.MUSIC
	if current then
		local old = track(current)
		if old then
			local tw = TweenService:Create(old, TweenInfo.new(M.fade), { Volume = 0 })
			tw:Play()
			tw.Completed:Once(function() if old.Volume < 0.01 then old:Pause() end end)
		end
	end
	current = name
	if not name or musicOff() then return end
	local s = track(name)
	if not s then return end
	if s.IsPaused then s:Resume() elseif not s.IsPlaying then s:Play() end
	TweenService:Create(s, TweenInfo.new(M.fade), { Volume = M.volume * (M.trackVol[name] or 1) }):Play()
end

--- One-shot cue from Config.SFX (same table Juice.sfx uses), 2D, throttled per cue.
function Audio.sfx(name: string)
	local SF = Config.SFX
	local d = SF.enabled and SF[name]
	if not d or d.id == "" then return end
	local now = os.clock()
	if now - (lastPlay[name] or 0) < (d.gap or 0) then return end
	lastPlay[name] = now
	local snd = Instance.new("Sound")
	snd.SoundId, snd.Volume, snd.PlaybackSpeed = d.id, (d.vol or 1) * SF.volume, d.pitch or 1
	snd.Parent = SoundService
	snd:Play()
	snd.Ended:Once(function() snd:Destroy() end)
	task.delay(8, function() if snd.Parent then snd:Destroy() end end)
end

--- Soft click on every button in this player's UI (present and future). No-op until ui_click is uploaded.
function Audio.clicks()
	if not (Config.SFX.ui_click) then return end
	local pg = Players.LocalPlayer:WaitForChild("PlayerGui")
	local function hook(o)
		if o:IsA("GuiButton") then o.Activated:Connect(function() Audio.sfx("ui_click") end) end
	end
	for _, o in pg:GetDescendants() do hook(o) end
	pg.DescendantAdded:Connect(hook)
end

--- Battle place: follow the match phase from the State remote; boss music while the boss is on the field.
function Audio.startBattle(battle: Instance, stateRemote: RemoteEvent)
	local phase = nil
	local enemies = battle:WaitForChild("Enemies")
	local function bossOnField(): boolean
		for _, e in enemies:GetChildren() do
			local def = Config.ENEMIES[e.Name]
			if def and def.boss then return true end
		end
		return false
	end
	local function pick()
		if phase == "WaveActive" then Audio.music(if bossOnField() then "boss" else "battle")
		elseif phase == "Victory" or phase == "Defeat" then Audio.music(nil)
		else Audio.music("prep") end
	end
	stateRemote.OnClientEvent:Connect(function(st)
		if type(st) ~= "table" or st.phase == phase then return end
		local prev = phase
		phase = st.phase
		if phase == "WaveActive" then Audio.sfx("wave_start")
		elseif phase == "Victory" then Audio.sfx("victory")
		elseif phase == "Defeat" then Audio.sfx("defeat") end
		if prev ~= nil or phase ~= nil then pick() end
	end)
	enemies.ChildAdded:Connect(function() if phase == "WaveActive" then pick() end end)
	enemies.ChildRemoved:Connect(function() if phase == "WaveActive" then task.defer(pick) end end)
	Players.LocalPlayer:GetAttributeChangedSignal("MusicOff"):Connect(function()
		local was = current
		Audio.music(nil); current = nil
		if not musicOff() then Audio.music(was) end
	end)
	Audio.music("prep")
	Audio.clicks()
end

--- Kingdom place.
function Audio.startKingdom()
	Audio.music("kingdom")
	Audio.clicks()
	Players.LocalPlayer:GetAttributeChangedSignal("MusicOff"):Connect(function()
		Audio.music(nil); current = nil
		if not musicOff() then Audio.music("kingdom") end
	end)
end

return Audio
