# Home village and UI/UX (v1)
Rules come from `../player-psychology.md` (sections 5-7) and `../community-retention.md`. Visuals in `mockups.html`.

## 1. Home village
A hilltop plateau ringed with lantern posts. Inside the ring is warm and lit; outside, the Hush laps at the cliffs. As the Lighthouse levels up, the ring grows and pushes the fog back, so progress is visible at a glance.

| Building | Who | Purpose | Visual growth |
|---|---|---|---|
| **Lighthouse** (center) | You | Status level everyone sees; unlocks towers, colors, maps | L1 timber tower to L10 white-and-gold beacon flying your House banner |
| **Oil Press** | Old Gloam (tortoise) | Makes coins over time (about 4 h to fill) | Jar on the roof fills with glowing oil; shows a "full" bubble |
| **Workshop** | Tobble Brasswick | Tower upgrades with timers | More chimneys, cogs and goggles hanging outside |
| **Moth Caravan** | Madame Lumen | Shop | Striped tent with moth-wing awning, lanterns on strings |
| **House Hall** | Your House master | House quests, House Cup | Built in your House's architecture style |
| **Watchfire** | Your guild | Guild screen, sieges | Big brazier with your guild banner |
| **Hall of Lamps** | | Season monuments, top players | Row of named lamps |
| **Smudge's Nook** | Smudge | Rescued creature pets | Cozy burrow with tiny lanterns |
| **Shrine / Wonder** (Wonder at Lighthouse 8+) | Your Old Light | Multi-stage monument, biggest status item, looks only | Scaffold to colossal glowing Old Light statue on a 4x4 plot (see `mythic-layer.md`) |
| **Defense ring** | | Fog Raid layout (phase 3) | Tile grid around the village edge where you place raid defenses |

**Rules**
- Builder/timer progress shows as a wooden sign with a clock and a Wickling hammering. Gem skip shows gems **and** the real-money value.
- Every building has one clear "ready" state (bubble with icon) so return reasons read in one look.
- Decorations from regions and the House Cup are free-placed on a 32 px sub-grid; these are the visible status items friends see.

## 2. In-run HUD (1280 x 720)
```
+----------------------------------------------------------------------+
| [lantern 20]  Wave 7/15 [next: Armored icon] | moon ----*---- sun |  [gold 340] (+12 oil) [1x/2x] [||] |
|                                                                      |
|                         PLAYFIELD 18 x 9 tiles                       |
|                                                                      |
|                                                        (LIGHT POWER)  |
| [Beacon 50] [Flare 75] [Prism 60] [Coil 90]   [+Keeper 50]   [CALL WAVE +15] |
+----------------------------------------------------------------------+
```
| Zone | Content |
|---|---|
| Top left | Lives as a lantern icon with count (shakes on leak); wave counter; **next wave chip** with creature-type icon and name, shown one wave ahead |
| Top center | **Night bar**: moon on the left to sunrise on the right. Boss markers at waves 5, 10, 15. Dawn color creeps in as you progress |
| Top right | Gold; Lantern Oil preview ("+12 at wave end", pulses near the cap); speed toggle; pause |
| Bottom tray | 4 tower cards from your loadout (icon, House color strip, cost; greyed if unaffordable, never hidden). Keeper button with count "3/8". **Call wave** button big on the right with its bonus |
| Tower panel | Tap a tower: small panel beside it with Upgrade (cost + what changes), Sell (shows 100% or 70%), target mode (First, Strong, Close). Panel never covers the path the tower guards; it flips sides |
| Light pick | Waves 3/6/9/12 (see below) |
| Light Powers | Carved marble medallion of your Old Light, bottom right above Call wave (a second smaller one after a Lesser Light pick). Ready = godrays + hum. Tap, aim, tap. 1.6 s Old Light moment (`mythic-layer.md`). Never sold or ad-refilled |
| Glory | Halo-ring counter beside gold, appears once earned. Mythic tower card (wider, bronze frame) is the 5th card in the tray |
- Thumbs: all actions in the bottom 80 px and the top corners; nothing important in the middle of the board.
- No ads, offers or popups during a wave, ever.

## 3. Between-wave picks
**Run upgrade pick (1 of 3):**
- Board dims to 60% but stays visible. Three tall parchment cards slide up.
- Card frame shows rarity: wood (common), silver (rare), House color with glow (epic). Icon, name, one-line effect with the number in bold.
- Reroll: one free reroll per run. In adult mode a second reroll by **optional** rewarded ad, labelled "Watch ad (optional)". No paid rerolls (per the psychology doc).
- 15 s soft timer only in co-op; solo waits forever.

**Lesser Light pick (waves 3/6/9/12):**
- Three Lesser Light cards from your Old Light's set: spirit portrait, color gem (Gold, Red or Blue), blessing, second Light Power. Green and violet come from Thornwood and Elsmere towers, which shoot already-mixed light.
- The card previews combos the new color unlocks with what you have ("Blue + your Gold = Verdant").
- First pick at wave 3 is the light-mixing tutorial: Pip points at the overlap, no text wall.
- **Night start:** pick your Old Light from five shrines on the loadout screen (default: your House's).

## 4. End of night (Dawn screen)
- Sunrise sweeps across, Morrow silhouette faint in the sky.
- 3 stars pop one by one, then rewards fly into counters (coins, Ember Shards, House Cup points).
- Buttons: Next night (big, green), Replay, Village. One optional "2x coins (watch ad)" in adult mode. No store offer after a loss.

## 5. Guild screens (Lantern Guilds, phase 3)
| Screen | Content |
|---|---|
| **Watchfire (home)** | Guild banner big at top, guild level, House allegiance, siege boss bar with days left, "Requests" list (donate tower charge or oil), activity feed ("Mira dealt 1,240 to the Siege") |
| **Members** | Avatar, name, Lighthouse level, role, **contribution from play only** (stars, siege damage, donations). No spend shown anywhere |
| **Banner editor** | Field color, division (plain, split, quartered, chevron), charge (sigil parts, House charges unlocked by House), border. Live preview. Banners are a status item |
| **Siege** | Shared boss health bar, your best run, top contributors podium, rewards track everyone earns |
| **Chat** | Basic chat with quick phrases; Youth mode gets quick phrases only |
- Guild tag shows "Casual" or "Competitive" so players pick the pace. No penalty for missing days.

## 6. Store (Moth Caravan)
Madame Lumen behind a counter; items sit on shelves as real objects (gem jars, tower crates, skin outfits).

| Rule | How it shows |
|---|---|
| Real money beside gems | Every gem price: `120 gems (about $1.20)` |
| Honest best value | "Best value" label only on the tier with the lowest cost per gem, computed, never manual |
| No fake urgency | Countdowns only on real events, with "returns later" text |
| No randomness | Every bundle lists exactly what is inside; no mystery boxes |
| Confirm every buy | Bottom sheet with item, price in money, "Buy" and "Cancel" equal size |
| Spend check-in | Monthly notice: "You spent $X this month" with a link to limits |
| Offers by progress, not frustration | Example: "You unlocked Prism: Prism shard bundle". Never after a loss |
| Tabs | Featured, Towers, Gems, Looks (skins, banners, decorations), Pass |

**Youth mode** (age gate at first launch): power items, boosts and early access are hidden, not greyed. Looks and Pass only, each with "Ask a parent" approval. The store header reads "Youth mode" with a lock icon so it is obvious.

## 7. Onboarding flow
1. Wickhall at night, Pip lights the first lantern (tap to place it). First tower placed within 10 s.
2. Waves 1-2 guided by Pip; wave 3 light pick teaches mixing.
3. First night is a guaranteed win; Dawn screen.
4. The Kindling (House sorting).
5. Village unlocks. Store appears only after the first night, first purchase prompt after D2.

## 8. Shared UI components
| Component | Spec |
|---|---|
| Chunky button | Radius 14, 3 px ink border, 6 px bottom shade in darker tone, Lilita One 22-28 px with ink stroke. Min 56 px tall |
| Panel | Parchment fill, 4 px wood frame, inner 2 px light line, radius 18 |
| Card | 160 x 220 at base resolution, rarity frame, icon area top 55% |
| Counter pill | Night panel fill, icon overlaps left edge, value in Lilita One |
| Tooltip | Night panel, text.light, small arrow, auto-flip |
| Toast | Slides from top, 2 s, never during combat except leaks |
