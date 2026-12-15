# Lanternfall V1 - one-week playtest guide
Open `v1\Battle.rbxlx` (the match) or `v1\Kingdom.rbxlx` (menu + town) in Studio, close Studio fully before reopening after any rebuild, press Play (blue triangle). Rebuild with `python tools/build_place.py` in `v1`.

## Controls
- Click the HUD buttons with the mouse. Pick a tower in the bottom bar, then click green ground (green ghost = valid, red = invalid). Click a placed tower for Upgrade / Target / Sell.
- Tab (or the Camera button) = map view <-> walk view. In map view: right-mouse drag pans, wheel zooms.
- Hero buttons bottom-right: Wall / Mobile toggle, Horse, Bash. The hero auto-attacks nearby enemies.
- Red box bottom-left (Studio only) = a script error: copy its text to Claude.
- Tip: in Studio the first click after a window switch can be ignored; click again.

## Daily checklist (tick and write what you saw)
Battle
- [ ] Start Match -> prep countdown -> wave 1 spawns. Hint line under the top bar always says what to do.
- [ ] Place 2+ towers; cash drops; upgrade and sell work; towers shoot; enemies die; cash rises.
- [ ] Let an enemy through: core count drops; a glowing carrier appears with a timer; kill it to get the core back.
- [ ] Speed button cycles 1x/1.5x/2x (host only, during a wave).
- [ ] Hero: Wall mode blocks the lane and takes damage; Horse mount; Bash; auto-attack.
- [ ] Waves 3, 6, 9: team draft vote appears, picks apply.
- [ ] Wave 10: Siege Warden boss (always 1x). Shield, ground telegraph, phases.
- [ ] Win and lose both show the results screen.
- [ ] Anything confusing about the HUD: note which element.
Kingdom
- [ ] Menu shows; My Kingdom opens the town; Build/Upgrade deduct resources (Studio gives 1000 of each).
- [ ] Daily Reward button claims once.
- [ ] Note: nothing saves in Studio (DataStore off) - expected.

## Report format
One line per issue: place (Battle/Kingdom) | what you did | what happened | what you expected | red-box text if any.
Known not-built list: see V1-FIX-AND-IDEAS.md section A2. Not testable yet: teleport between places, rejoin, saving (need published places).
