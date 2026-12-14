# Lanternfall — Roblox MVP

Original light-and-fog tower defense. One map (Hollow Hills: Wickhall Gate), a 15-wave night,
3 towers (Gold Beacon, Ember Lens = red, Frost Prism = blue), beam colour mixing, fog, one hero per
player (your own avatar), lives, interest economy, wick-keepers, 1-of-3 picks, and stub Game Pass /
Developer Product hooks. Co-op: everyone on a server shares one night, each with their own hero.

## Open it (2 minutes, nothing to install)
1. In Roblox Studio: **File > Open from File...** and pick `D:\game\tower-defense\roblox\Lanternfall.rbxlx`.
2. Press **Play** (F5).
3. Save it as your own place: **File > Save to Roblox As...** (keep it Private until you're ready).

To test co-op: **Test tab > Clients and Servers > 2 Players > Start**.

## How to play
- **Move** your Keeper with WASD (or the thumbstick on mobile). Your lantern lifts the fog and you
  auto-attack the nearest creature in reach.
- **Build:** press 1/2/3 (or the bottom buttons), then click grass tiles. Q, right-click or Cancel stops building.
- **Select a tower** by clicking it: R upgrade, X sell, T targeting (first / last / strong).
- **G** calls the next wave (bonus gold for skipped build time). During a wave you can call the next one
  when **5 or fewer** creatures are left, or, from wave 11 on, once the current wave has run **5 minutes**.
- **F** game speed (1x, 2x, 3x; 3x needs the Swift Night pass).
- **Light is range.** Creatures in fog can't be targeted. Veilers need two lights (or white light).
- **Mixes:** beams paint the tiles they cross. Red+Blue = Violet (slow + burn), Red+Gold = Amber (burst
  on death), Blue+Gold = Green (armour break), all three = White (bonus damage, reveals Veilers, staggers bosses).
- Red and Blue unlock from the 1-of-3 picks after waves 3, 6, 9 and 12.

## Where things are (in Studio's Explorer)
| Explorer path | File in `src/` | What it does |
|---|---|---|
| ReplicatedStorage > Lanternfall > **Config** | shared/Config.luau | **Every balance number** (towers, waves, economy, shop ids) |
| ReplicatedStorage > Lanternfall > **Sim** | shared/Sim.luau | The game rules (pure Luau, no parts) |
| ReplicatedStorage > Lanternfall > Map / Fixed / Colors / Rng | shared/ | Flow field, units, colour mixes, seeded random |
| ReplicatedStorage > Lanternfall > Theme / Net | shared/ | Colours, RemoteEvents |
| ServerScriptService > LanternfallServer > **GameSession** | server/GameSession.luau | Runs the night, heroes, validates actions, sends HUD state |
| ServerScriptService > LanternfallServer > WorldView | server/WorldView.luau | Draws the board, towers, creatures, beams |
| ServerScriptService > LanternfallServer > Monetization | server/Monetization.luau | Game Pass / Developer Product stubs |
| StarterPlayer > StarterPlayerScripts > LanternfallClient | client/ | Camera, input, HUD |

## Debugging tips
- **View > Output** shows errors with the script name and line. Click a line to jump there.
- Set `DEBUG = true` at the top of **GameSession** to print every action and event.
- While playing, the board is in **Workspace > Lanternfall**. Tiles have TX/TY attributes; towers have TowerId.
- Change numbers in **Config**, stop, press Play again.
- Rules bug or visual bug? Rules live only in **Sim**; visuals only in **WorldView** / client scripts.

## Monetization (stubs)
`Config.SHOP` lists 2 passes (Lantern VIP: +50 gold per night; Swift Night: 3x speed) and 2 products
(Oil Flask: +100 gold; Second Gate: +5 lives). While an id is `0`, the Shop button grants it free **in
Studio only**, so you can test. To go live: Creator Dashboard > Monetization > Passes / Developer Products,
create them, paste the ids into `Config.SHOP`. Before launch, add DataStore receipt tracking (TODO in Monetization).

## Editing outside Studio (optional, later)
The `src/` folder is the source of truth for the `.rbxlx`. Two ways to keep them in sync:
- **Rebuild the place:** `python tools/build_place.py` writes a fresh `Lanternfall.rbxlx` from `src/`.
- **Rojo (live sync from VS Code):** install the Rojo Studio plugin and CLI (https://rojo.space/docs),
  run `rojo serve` in this folder, then click Connect in the Rojo plugin. Uses `default.project.json`.

If you edit scripts directly in Studio instead, that's fine too: just remember `src/` won't have those changes.

## Headless test (optional)
`python tests/bundle.py > build/headless.luau` then `luau build/headless.luau` (Luau CLI from
github.com/luau-lang/luau/releases) plays 5 nights with a bot and checks a few rules. Last run: all 5 won,
15 lives left, about 5 minutes of game time each with early calls.

## Known gaps (MVP)
- Creatures are coloured balls, towers are simple part models; no sound yet.
- Creatures can't hurt the hero yet; the hero has placeholder stats (systems/config/heroes.json pending).
- Picks: any player can choose for the team.
- No saving, no meta progression, no Wick Lamp tower, no mazing.
