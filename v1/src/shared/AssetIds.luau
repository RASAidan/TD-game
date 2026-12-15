--!strict
-- Uploaded Roblox asset ids for Lanternfall's own sounds and images (files in v1/assets, upload steps in v1/assets/UPLOAD.md).
-- After uploading a file, paste its id here as "rbxassetid://1234567890". An empty string means "not uploaded yet":
-- sounds then fall back to the Roblox built-in placeholder in Config.SFX (or stay silent), images fall back to text-only UI.
local A = {}

-- Sound effects: v1/assets/audio/sfx_<name>.ogg
A.SFX = {
	blast = "", frost = "", kill = "", reward = "", alarm = "", boom = "", horn = "", clang = "", clang2 = "", crack = "",
	place = "", upgrade = "", sell = "", ui_click = "", wave_start = "", victory = "", defeat = "",
}
-- Music loops: v1/assets/audio/music_<name>.ogg
A.MUSIC = { kingdom = "", prep = "", battle = "", boss = "" }

-- Images: v1/assets/images/icon_<name>.png (logo = v1/assets/logo.webp)
A.IMAGES = {
	logo = "",
	tower_archer_marksman = "", tower_archer_rapid = "", tower_siege_demolisher = "", tower_siege_cluster = "",
	tower_frost_deep = "", tower_frost_mark = "",
	enemy_grunt_mistling = "", enemy_runner_skitter = "", enemy_brute_shellback = "", enemy_boss_cragmaw = "",
	res_wood = "", res_stone = "", res_iron = "", res_gold = "", res_food = "",
	hud_cash = "", hud_core = "",
}
return A
