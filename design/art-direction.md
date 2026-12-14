# Lanternfall art direction and style guide (Dec 2026, v1)
Companion to `../world-and-story.md`, `../community-retention.md` (section 3) and `../player-psychology.md` (section 5). Machine-readable values: `design-tokens.json`. Visual board: `mockups.html`. Placeholder sprites: `assets/`.

## 1. Pillars
1. **Warm light, cold fog.** Every screen is a fight between gold/orange lantern light and blue-violet fog. Lit = safe and saturated. Fog = danger and desaturated. This is the signature and also the gameplay read.
2. **Chunky and readable at phone size.** Thick silhouettes, big heads and hands, rounded boxy shapes, 3 px dark outlines on UI and sprites. Every tower and creature must be identifiable by silhouette alone at 48 px.
3. **Cozy but brave.** Storybook village charm, a little spooky, never grim or gory. Ages 10+.
4. **Color means something.** The five House colors are only used for towers, beams and House items. Creatures, UI chrome and terrain never borrow them, so a color on screen always means "light of that House".
5. **Mythic scale (Age of Mythology feel, our own style).** Cozy chunky village beside colossal ancient things: Old Light statues, Wonders, Mythic towers, nightmare-twin titans, god-sized Light Power moments. See `mythic-layer.md`.
6. **Juice with restraint.** Bouncy pops, coin bursts and light bursts on kills, but never covering enemies, paths or numbers the player needs.

## 2. Camera and scale (for the prototype)
| Item | Value |
|---|---|
| Base resolution | **1280 x 720** landscape, scale to fit (Phaser `Scale.FIT`), render atlases at **2x** for retina |
| Camera | Top-down **3/4 oblique** on a square grid (not isometric diamonds). Sprites are drawn front-facing and stand up out of their tile |
| Tile | **64 x 64** px |
| Playfield | 18 x 9 tiles = 1152 x 576, centered; top HUD bar 64 px, bottom tray 80 px |
| Tower sprite | 64 w x 96 h, anchor (0.5, 0.9) on tile center. One tower per tile |
| Small creature | 40-48 px (Mistling, Skitter, Twinnie, Veiler) |
| Large creature | 64 px (Shellback, Murkwing) |
| Hollowbeast boss | 128 px; Dusk Lord 192-256 px (3x3 tiles) |
| Old Light silhouette (Light Power) | 320 x 400, drawn behind the playfield |
| Mythic tower | 128 x 192 on 2 x 2 tiles |
| Depth sort | y-sort all actors; flyers draw on a layer above towers with a ground shadow |
| Min touch target | 56 px at base resolution (about 44 pt on a phone) |

## 3. Core palette
**Night and fog** (enemies, unlit ground, backgrounds)
| Token | Hex | Use |
|---|---|---|
| fog.deep | `#0E1630` | Darkest background, vignette |
| fog.mid | `#1F2D57` | Fog body |
| fog.light | `#3B4F8A` | Fog edges, creature bodies |
| fog.mist | `#6E86C4` | Drifting wisps, creature rims |
| fog.glow | `#BFD4FF` | Creature eyes and rim light |

**Lantern light** (light, rewards, gold)
| Token | Hex | Use |
|---|---|---|
| lamp.core | `#FFF4C7` | Flame core, light center |
| lamp.glow | `#FFD35C` | Light pools, gold coins |
| lamp.amber | `#FFA62B` | Warm mid tones, highlights |
| lamp.ember | `#E86A1F` | Light falloff edge, flame tips |

**Ground and village** (lit values; in fog multiply by `#3B4F8A` at 70%)
| Token | Hex | Token | Hex |
|---|---|---|---|
| grass.lit | `#7CC44E` | path.lit | `#E2B77A` |
| grass.mid | `#4E9A3A` | path.edge | `#B98852` |
| stone | `#C9C1B4` | wood | `#8A5A34` |
| roof | `#C2452D` | plaster | `#F4E6C8` |

**Ink and UI**
| Token | Hex | Use |
|---|---|---|
| ink | `#1A1226` | All outlines, text stroke |
| text.dark | `#2A1E2E` | Body text on parchment |
| text.light | `#FFF8E6` | Text on dark panels |
| panel.parchment | `#FFF3DC` | Cards, dialogs |
| panel.wood | `#6B3F22` | Frames, tabs |
| panel.night | `#22284A` | HUD bars, dark sheets |
| btn.go | `#5BC83A` / shade `#2E7D1E` | Primary action (start, confirm) |
| btn.info | `#3FA9F5` / shade `#1B6BB0` | Secondary |
| btn.warn | `#FF5A4E` / shade `#A82820` | Sell, cancel, danger |
| danger | `#FF4D4D` | Lives lost, leaks |

**Mythic** (monuments, patrons, bosses)
| Token | Hex | Use |
|---|---|---|
| myth.marble | `#E9E2D0` | Statues, temples |
| myth.marbleShade | `#B9AE96` | Carved shadow |
| myth.bronze | `#B07A3A` | Frames, boss bars, medallions |
| myth.verdigris | `#5FA79A` | Aged bronze patches |
| myth.halo | `#FFF7E0` | Patron inner glow, godrays |

**Currencies** (each has one fixed color and icon)
| Currency | Hex | Icon |
|---|---|---|
| Gold (in run) | `#FFD35C` | Round coin with a wick hole |
| Coins (meta) | `#F2B630` | Stacked coins |
| Gems (premium) | `#3FE0C5` | Teal glowstone. Always shown with a real-money price in the store |
| Ember Shards | `#FF7AA8` | Pink-gold spark |
| Lantern Oil | `#E8A33A` | Small amber jar |
| Glory (in run) | `#F6E7FF` | Halo ring with a star, violet-gold edge |

## 4. House colors and beam colors
Full identities are in `houses.md`. Each House has a 4-step ramp.
| House | Base | Light | Dark | Accent |
|---|---|---|---|---|
| Aldervane (gold) | `#F2B630` | `#FFE27A` | `#A8701A` | `#FFF8E6` white |
| Brannock (red) | `#E0432F` | `#FF8A5C` | `#8E1F1C` | `#2B2026` charcoal |
| Vantry (blue) | `#2F8FE0` | `#8FD3FF` | `#1A4E8E` | `#D8E3EE` silver |
| Thornwood (green) | `#3DBE6A` | `#9BF08A` | `#1E6B44` | `#6B4A2B` bark |
| Elsmere (violet) | `#8A4FE0` | `#C9A2FF` | `#4A2690` | `#F1E9FF` starlight |

**Beams** are drawn additively: a 6 px core in the Light value, a 20 px soft glow in the Base value at 40%.
**Combo tiles** (from `../physics-mechanics.md`) also get a pattern so they read without color vision:
| Combo | Tile tint | Pattern |
|---|---|---|
| Amber (red + gold) | `#FF9F1C` | Diagonal stripes |
| Violet (red + blue) | `#B84DFF` | Dots |
| Verdant (blue + gold) | `#7BE05A` | Crosshatch |
| White (all three) | `#FFFFFF` | Rays from tile center |

**Decided:** Thornwood (green) and Elsmere (violet) are the mixed-light Houses; their towers shoot already-mixed light. Their beams draw with a two-tone core (green = blue core + gold glow, violet = red core + blue glow) so players can see they are mixes.

## 5. Shapes, materials, outlines
- **Shape language.** Light side (towers, village) = rounded rectangles, domes, upward points, stacked chunky tiers. Fog side = soft blobs, drips, tatters, no hard corners except rusted Aurelan armor.
- **Proportions.** Characters 2.5 heads tall; hands and lanterns oversized. Towers have a base 1.3x wider than their top.
- **Materials.** Simple base color plus one soft gradient (light from the lantern above). Edge highlights on top-left, worn edges on corners. No noisy textures.
- **Outlines.** 3 px `ink` at 64 px scale on sprites and UI, rounded joins. Fog creatures use a 2 px `fog.deep` outline so they feel softer.
- **Lighting.** Light comes from each tower's lantern, not a global sun. Every lit object gets a warm rim on the side facing light and a cool rim (`fog.mist`) on the side facing fog.
- **Shadows.** Soft ellipse under every actor, `ink` at 25%.

## 6. Fog rendering
- Fog is a low-res texture (1 px per tile) smoothed and tinted `fog.mid` at 85% over unlit tiles, with drifting noise wisps in `fog.mist` at 20%.
- Light radius cuts the fog with a soft 1-tile feather. Light pools on the ground in `lamp.glow` at 25%, additive.
- Hidden creatures (Veilers) render as a faint shimmer distortion inside fog; fully shown once lit.

## 7. Typography (free, OFL licensed)
| Role | Font | Size at 1280 x 720 | Style |
|---|---|---|---|
| Display, numbers, buttons | **Lilita One** | 28-48 px | `text.light` with 4 px `ink` stroke and 3 px drop shadow |
| Body, descriptions | **Nunito** ExtraBold/Bold | 16-20 px | `text.dark` on parchment |
| Floating damage | Lilita One | 18 px | Colored by beam, ink stroke, rises 24 px in 600 ms |
Never go below 14 px. Numbers use tabular figures where possible.

## 8. Motion and juice
| Event | Animation |
|---|---|
| Place tower | Drop from 24 px, scale 0.6 to 1.15 to 1.0, 250 ms back-out, dust puff, lantern flickers on |
| Upgrade | Squash 0.9 then pop 1.1, ring of light, new parts snap on, chime |
| Idle tower | Flame flicker (3 frames, 8 fps), 2 s gentle bob on the lantern only |
| Creature walk | 6 frames at 10 fps; blobs squash and stretch |
| Creature hit | 80 ms white flash plus small knockback toward path |
| Creature "woken" (killed) | Pops into a light burst (12 particles), an Ember Shard spark floats up. No gore, no corpses |
| Coin gain | Coins arc to the gold counter, counter bumps 1.2x |
| Combo first time | 0.2 s slow-mo, color burst, combo name banner |
| Leak | Gate lantern dims, red edge flash 150 ms, lives icon shakes |
| UI buttons | Press: move down 4 px (shadow shrinks), 80 ms |
Motion respects a **Reduce motion** setting: no shake, no slow-mo, fewer particles.

## 9. Accessibility
- Every color signal has a second cue: combo patterns, creature resistance icons, wave-type icons.
- Colorblind palettes swap the beam Light values only (provided later); shapes and patterns stay.
- Contrast: text 4.5:1 minimum. Lit vs fog brightness difference at least 3:1.

## 10. Asset list for the MVP (naming for atlases)
Naming: `category_name_variant_frame`, lowercase, e.g. `tower_beacon_l2`, `creature_mistling_walk_03`.
| Group | Assets | Size |
|---|---|---|
| Towers (6) | Beacon, Sunburst, Flare, Prism, Bellows, Spark Coil; levels l1, l2, l3; idle flicker 3 frames | 64 x 96 |
| Combo towers (3) | Amber Kiln, Twilight Lens, Verdant Lamp (plus Dawnheart white later) | 64 x 96 |
| Creatures (6 + boss) | Mistling, Skitter, Shellback, Murkwing, Twinnie (and half), Veiler; walk 6 frames, hit 1, pop 4 | 48 or 64 |
| Boss | Old Cragmaw: walk 6, roar 4 | 128 |
| Mascots | Pip (idle, cheer, worry, point), Smudge (idle, happy) | 96 x 96 |
| Tiles | grass 4 variants, path straight/corner/T/end, cliff edge, buildable marker, gate | 64 x 64 |
| Props | fences, cottages, lamp posts, trees, rocks | 64-128 |
| FX | beam core strip, glow, light burst, ember spark, dust puff, combo patterns 4 | 32-128 |
| Icons | gold, coin, gem, shard, oil, life lantern, star, 6 creature types, 5 sigils | 32 and 64 |
| UI | 9-slice panel parchment, panel night, buttons go/info/warn, card frames common/rare/epic | 9-slice 48 px corners |
`assets/` already holds SVG placeholders for towers, creatures, sigils, mascots and icons at these sizes, ready for the prototype until final art exists.

## 11. Production path
- **Prototype:** use the SVG placeholders (Phaser loads SVG at a set size) or rasterize to PNG atlases.
- **MVP:** low-poly 3D models (Blender) rendered to 2x sprite sheets from a fixed 3/4 camera with a warm key light and blue fill. This gets the chunky 3D look without a 3D engine.
- **Concept art test first:** Pip, Smudge, a Mistling, Beacon tower and the Aldervane banner, then review before making the rest.
