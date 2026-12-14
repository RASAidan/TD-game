# Towers and creatures (v1)
Gameplay roles: `../product-plan.md` and `../pacing.md`. Placeholder SVGs: `assets/tower_*.svg`, `assets/creature_*.svg`. Sizes and palette: `art-direction.md`.

## Towers
Every tower is a lantern with a Wickling inside. Light comes from the lantern head, so the head is the brightest and largest readable shape.

| Tower | House | Role | Silhouette (must read at 48 px) | Attack visual |
|---|---|---|---|---|
| **Beacon** | Aldervane gold | Single target | Tall slim lighthouse, round lantern head, pointed roof | Thin straight gold beam, steady hum |
| **Sunburst** | Aldervane gold | Anti-armor | Squat dome with a ring of 8 mirror petals | Petals flash in turn, short heavy pulse that cracks armor plates |
| **Flare** | Brannock red | Splash | Wide anvil base, iron brazier bowl, open flame on top | Lobs a red fireball in an arc; burst ring on impact |
| **Prism** | Vantry blue | Slow and color mixing | Brass tripod holding a big triangular crystal | Blue fan-shaped beam; slowed creatures get frost sparkles |
| **Bellows** | Thornwood green | Pushes fog, reveals hidden | Giant mushroom cap over accordion bellows | Puffs of green glowing spores that clear fog in a cone |
| **Spark Coil** | Elsmere violet | Chain | Copper spiral coil topped with a star orb, motes orbit | Violet lightning jumping between up to 4 creatures |

**Levels (same silhouette, more stuff)**
| Level | Look |
|---|---|
| L1 | Wood, rope and canvas. Small flame |
| L2 | Stone base, brass fittings. Bigger flame, House-color flag |
| L3 | House metal (gold, iron, glass, living wood, copper), full banner, Wickling visible in the lantern, light radius ring glows |
Max-level and skins add parts (finials, glass color, Wickling hats), never change the silhouette, so towers stay readable in co-op.

**Combo towers** (unlocked through light mixing)
| Combo | Look |
|---|---|
| Amber Kiln (red + gold) | Brick kiln with gold chimney, molten amber glow |
| Twilight Lens (red + blue) | Tall lens tower, violet glass, dusky gradient |
| Verdant Lamp (blue + gold) | Glass greenhouse lantern full of glowing plants |
| Dawnheart (all three) | White marble spire with a small sun inside, rays |

**Range and selection**
- Range: thin dashed ring in the tower's Light color plus a soft fill at 10%.
- While placing, tiles the beam would paint glow faintly; existing combo tiles show their pattern so players plan overlaps.
- Selected tower: bouncy outline in `lamp.core`, panel appears (see `village-and-ui.md`).

## Creatures (the Hushborn)
Body: translucent `fog.light` to `fog.mid` gradient, `fog.glow` rim, big glowing eyes. Soft blob shapes so they feel like dreams, not monsters. Resistance color shows as eye tint plus a belly band and a small icon above the health bar.

| Creature | Role | Size | Silhouette | Movement |
|---|---|---|---|---|
| **Mistling** | Crawler | 40 | Round blob, two big eyes, tiny feet | Hops, squash and stretch |
| **Skitter** | Runner | 48 | Small body on 4 long thin legs, leaning forward | Fast scuttle, giggle wisps trail behind |
| **Shellback** | Armored | 64 | Wide blob carrying rusted gold Aurelan armor plates and a helmet | Slow stomp; plates crack off at 50% HP |
| **Murkwing** | Flyer | 64 | Ragged cloud-bat, wings wider than body | Flaps above path, shadow on ground |
| **Twinnie** | Splitter | 48 then 2 x 28 | Peanut shape with two faces | Wobbles; splits into two sulking halves |
| **Veiler** | Hidden | 48 | Hooded wisp with long sleeves | Shimmer only in fog; full body when lit |
| **Old Cragmaw** | Hollowbeast boss | 128 | Mossy hill with a stone jaw and old lanterns stuck in its back | Heavy steps shake the screen lightly (off in Reduce motion) |

**Mythic tier:** Glory-funded Mythic towers (Dawn Colossus, Cinder Drake, Glass Sphinx, Elder Treant, Star Oracle; 2 x 2 tiles) and nightmare-twin titans (Antlered Dark, Ashwyrm, Hollow Heron, Rotbear, Thousand-Eyed Night): see `mythic-layer.md` sections 6-7.

**Health bars:** 32 px wide, 5 px tall, above head. Fill `#FF5A4E`, armor overlay `stone`, ink outline. Bosses get a top-of-screen bar instead.

**When defeated:** the creature lights up from inside, pops into a light burst and leaves a small sleepy wisp that floats up as an Ember Shard. This matches the lore (light wakes them) and keeps it kid-friendly.

## Mascots
- **Pip:** teardrop flame, 2 stubby arms, huge eyes, rosy cheeks. Colors `lamp.core` center to `lamp.amber` edge. 96 x 96.
- **Smudge:** a Mistling who woke up warm; same blob shape but with a lantern glow in its belly and pink cheeks, showing the creatures can be saved.
