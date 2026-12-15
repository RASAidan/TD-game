# Lanternfall V1 Closed Alpha - run guide

## LOCAL-ONLY MODE (current decision: no real publish)
Nothing is published. Run the alpha locally in Studio: open `v1\Battle.rbxlx` for the match, `v1\Kingdom.rbxlx` for menu/town (separate files, no teleport between them; Play (Solo) in the Kingdom just shows a local-test message). Feedback goes to the Studio output as `[V1Feedback]`; nothing saves (DataStore off), Studio gives 1000 test resources. Multi-player test: Studio > Test tab > Players: 2-4 > Start. Everything below this line is for a LATER real publish only.

# Publish + run guide (LATER, not now) (build "Lanternfall V1 closed alpha 0.1.0")

## What the alpha is
Full V1 loop as built: Kingdom (menu, town, build, daily reward) + Battle (10 waves, 3 tower families, hero/horse/wall, draft, Siege Warden, results). Closed: private experience, invite only, optional UserId allowlist, in-game Feedback button, telemetry. Scope = V1 locked spec only.

## Publish steps (owner does these in Studio; Claude never handles keys/accounts)
1. Studio > File > Publish to Roblox As... Create TWO experiences-places inside ONE experience: open `Kingdom.rbxlx`, publish as the new experience "Lanternfall (Alpha)". Open `Battle.rbxlx`, File > Publish to Roblox, choose the SAME experience, create a NEW place named "Lanternfall Battle".
2. Game Settings (both places): Security > Enable Studio Access to API Services = ON (needed for DataStore). Privacy = Private (or Friends), then add testers under the experience's access (Roblox: Creator Dashboard > experience > Permissions/Access).
3. Copy the two Place IDs into `v1/src/shared/Config.luau`: `C.PLACES = { kingdom = <id>, battle = <id>, enabled = true }`. Rebuild: `cd v1 && python tools/build_place.py`, then republish BOTH files (open each, File > Publish to Roblox, same place).
4. Upload `v1/assets/logo.webp` as a Decal/Image, paste its `rbxassetid://` into `C.ASSETS.logo` (optional).
5. Optional restrict: put tester UserIds in `C.ALPHA.allowUserIds`. Empty = anyone with access. Owner (CreatorId) always allowed.
6. Make the Kingdom place the experience's start place. Test with 2 clients: Local Server (Test > Start, 2 players) first, then the real private server.
7. Bump `C.ALPHA.build` text each time you republish so reports name the version.

## Tester flow
Join -> Kingdom main menu -> Play (Solo) -> Battle lobby -> Start Match. Feedback button (top-left in Battle) sends text to the server log and DataStore `V1Feedback`.

## Reading results
- Feedback: Studio > View > Developer Console > Server Log, search `[V1Feedback]`; or Creator Dashboard > Data Stores > `V1Feedback`.
- Match data: `[V1Telemetry]` lines and DataStore `V1MatchSummaries`.
- Player profiles: DataStore `V1Profiles` key `p_<UserId>` (resources, ledger, kingdom buildings, treasury).
- Studio-only red error box and free test resources do NOT appear in the published game.

## Go / no-go checklist before inviting testers
- [ ] Both places published, API access ON, IDs in Config, republished.
- [ ] Solo run Kingdom -> Battle -> win/lose -> back to Kingdom works with the real teleport.
- [ ] Reward appears in Kingdom after a match and survives rejoining (DataStore working).
- [ ] 2-4 player run: all share the match, host controls Start/Speed, draft votes count.
- [ ] Host leaves -> match ends, nobody is paid. Non-host rejoins within 90 s keeps slot.
- [ ] No red errors in the Server Log during a full 10-wave run.
- [ ] Mobile device run (needs real phone) - note frame rate with 40 enemies / 16 towers.
Known gaps: V1-FIX-AND-IDEAS.md section A. Do not promise: trading, co-op kingdom, extra heroes/towers (V2+).

## Tester brief (paste to testers)
"Closed alpha, may be broken and progress may reset. Play 3 full matches. Use the Feedback button for anything confusing, broken or boring (what you did, what happened). Don't share the link. Thanks!"
