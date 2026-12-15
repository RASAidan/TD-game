# Lanternfall sounds and images: what to upload to Roblox

Everything in `v1/assets/audio` and `v1/assets/images` was made for this game from scratch: the sounds and music are synthesized
by `v1/assets/tools/*.py` (plain math, no samples) and the pictures are drawn as SVG by `gen_images.py`. Nothing is copied from
another game, so you own them and can upload them under your account. A copy of every file is also in
`D:\game\tower-defense\roblox-uploads\` so you can upload without switching branches.

The game already works before you upload anything: until an id is filled in, sounds fall back to Roblox's built-in placeholders
(or stay silent for the new cues and music) and buttons stay text-only. The new 3D tower and creature shapes need no upload at all.

## Steps
1. Open Roblox Studio with the Battle place, then **View > Asset Manager > Import** (or Creator Hub > Creations > Development Items).
   Select all files of one folder at once; Studio imports them in bulk. If the game belongs to a group, import as the group.
2. Wait for moderation (audio can take a few minutes). Right-click each asset > **Copy Asset ID**.
3. Paste each id into `v1/src/shared/AssetIds.luau` as `"rbxassetid://1234567890"` under the key in the tables below.
4. Rebuild the places (`python tools/build_place.py` in `v1/`) or sync with Rojo, then playtest.
5. Do the same in the Kingdom place: it uses the same AssetIds module, so the ids only need pasting once.

Limits (Roblox docs, Dec 2026): audio must be .ogg/.mp3/.wav/.flac, under 7 minutes and 20 MB. Free audio imports per 30 days:
100 without ID verification, 2,000 with it. These 21 audio files fit either way.

## Sound effects (17) -> `AssetIds.SFX`
| File | Key | When it plays |
|---|---|---|
| sfx_blast.ogg | blast | Siege tower shell lands (replaces placeholder) |
| sfx_frost.ogg | frost | Frost tower hit, Shatter (replaces placeholder) |
| sfx_kill.ogg | kill | Enemy defeated, cash pop (replaces placeholder) |
| sfx_reward.ogg | reward | Wave cleared, combo, gilded, core recovered (replaces placeholder) |
| sfx_alarm.ogg | alarm | Core stolen / lost, boss wave, Siege Breaker (replaces placeholder) |
| sfx_boom.ogg | boom | Boss attack telegraph (replaces placeholder) |
| sfx_horn.ogg | horn | Burst warning horn (replaces placeholder) |
| sfx_clang.ogg | clang | Shellback intro cue, first clang (replaces placeholder) |
| sfx_clang2.ogg | clang2 | Shellback intro cue, second clang (replaces placeholder) |
| sfx_crack.ogg | crack | Shellback plates crack at 50% HP (replaces placeholder) |
| sfx_place.ogg | place | A tower is built (new) |
| sfx_upgrade.ogg | upgrade | A tower is upgraded (new) |
| sfx_sell.ogg | sell | A tower is sold (new) |
| sfx_ui_click.ogg | ui_click | Any UI button press, both places (new) |
| sfx_wave_start.ogg | wave_start | A wave starts (new) |
| sfx_victory.ogg | victory | Match won (new) |
| sfx_defeat.ogg | defeat | Match lost (new) |
Volumes per cue are in `Config.SFX_OWN`; master level is `Config.SFX.volume`.

## Music loops (4) -> `AssetIds.MUSIC`
| File | Key | Plays | Length |
|---|---|---|---|
| music_kingdom.ogg | kingdom | Kingdom place | 46 s loop, 84 BPM, D major, warm |
| music_prep.ogg | prep | Battle lobby and Preparation | 40 s loop, 96 BPM, D dorian |
| music_battle.ogg | battle | While a wave is running | 48 s loop, 120 BPM, D minor, drums |
| music_boss.ogg | boss | While Old Cragmaw is on the field | 44 s loop, 132 BPM, war drums |
Music level and crossfade: `Config.MUSIC`. A player attribute `MusicOff = true` mutes it (hook a settings toggle to it later).

## In-game images -> `AssetIds.IMAGES`
| File | Key | Used now |
|---|---|---|
| icon_tower_archer_marksman.png ... icon_tower_frost_mark.png (6) | tower_<tower id> | Yes: picture on each build button |
| icon_enemy_*.png (4) | enemy_<file name> | Not yet (ready for the wave preview / intro card) |
| icon_res_wood/stone/iron/gold/food.png (5) | res_<name> | Not yet (ready for the Kingdom resource bar) |
| icon_hud_cash.png, icon_hud_core.png | hud_cash, hud_core | Not yet (ready for the match top bar) |
| ../logo.webp | logo | Yes: lobby logo (was already wired) |
Upload these as **Images** (Decals also work; then use the image id, not the decal id).

## Store page (Creator Hub > your experience > Places / Thumbnails), no code needed
| File | Where |
|---|---|
| game_icon_512.png | Experience icon (512 x 512) |
| thumbnail_1_1920x1080.png | Thumbnail 1, key art |
| thumbnail_2_1920x1080.png | Thumbnail 2, boss |
| thumbnail_3_1920x1080.png | Thumbnail 3, towers / co-op |

## Optional badges (512 x 512)
badge_first_win.png, badge_flawless.png, badge_boss_slayer.png. Badges are not in the code yet; create them in Creator Hub if
you want them and they can be awarded later from MatchService.

## Remaking or changing the assets
`python3 v1/assets/tools/gen_sfx.py <outdir>` and `gen_music.py <outdir> [kingdom prep battle boss]` need numpy and ffmpeg.
`gen_images.py <outdir>` needs cairosvg (and the free Lilita One font for thumbnail text). Change a number, rerun, re-upload.
