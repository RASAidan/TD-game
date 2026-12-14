# Lanternfall enemies: the Hushborn roster (draft 1, 14 Dec 2026)
Config: `config/creatures-v3.json` (a patch over `systems/config/creatures.json` v2; the systems thread merges it). Silhouette sheet and cards: `mockups.html`.

## 1. Design rules
1. **One silhouette family each.** Blob, stilts, shell, wings, peanut, hood, flock, ring-mouth, puddle, vase, bell-jelly, eyelid-crab... Every creature must read as a solid black shape at 48 px (the mockup has the ink test).
2. **Every creature asks one question about light, colour, walls or the hero.** No pure stat creatures ("fast", "tanky") without a light rule.
3. **The counter is visible.** Tints show on the belly band, shadows and smoke are drawn, the Wickthief's jar glows the stolen colour.
4. **Dream, not gore.** Soft fog bodies, big eyes, they pop into light and float up (`design/towers-and-creatures.md`).

## 2. Core 12 (rework + new names for the 6 placeholders)
| Creature | Silhouette | The question it asks |
|---|---|---|
| Mistling | round blob, stub feet | baseline |
| Skitter | pea on 4 stilts | **NEW:** lit at level 2+ it panics: +30% speed but x1.25 damage taken |
| Shellback | blob under rusted Aurelan plates | **NEW:** plates have a colour (shown ahead); only that colour or Sunburst cracks them |
| Murkwing | ragged cloud-bat | **NEW:** dives at the *brightest* tower, so a decoy lantern pulls it |
| Twinnie | two-faced peanut | **NEW:** halves split along the beam's direction |
| Veiler | hooded wisp | **NEW:** leaves glowing footprints on lit tiles |
| **Sootflock** (was Mothswarm) | 8 soot flakes in a V | flies over walls and hero, dims beam range as it passes. Renamed because Mothfolk are friendly in the lore |
| **Grubjaw** (was Gnawler) | fat grub, ring-mouth of stone teeth | wall-breaker; leaves a rubble hole until the build phase |
| **Seepling** (was Slipshade) | puddle with one eye-stalk | seeps under the hero or a wall once; light 2+ dries it so it can't |
| **Glumspout** (was Spitter) | tall vase with a spout | spits at the hero from 2 tiles, each glob thickens the fog at your hold |
| **Lullmother** (was Hushmender) | floating bell-jelly, ribbon tendrils | heals the queue; stops humming when lit |
| **Lidback** (was Bulwark) | crab legs under a giant eyelid shield | shield faces forward; the lid opens while it's blocked |

## 3. Regional creatures (2 per region; they then stay in the wheel)
| Region | Creature | Silhouette | Rule (short) | Why it's ours |
|---|---|---|---|---|
| 1 Hills | **Wickthief** | tiny imp holding a jam jar overhead | steals a tower's Wickling (tower off) and carries it down the path; kill it to free it | threatens your build, not your lives |
| 1 Hills | **Hillroller** | mossy boulder with eyes in a crack | speeds up on straights, resets at bends; slams the hero/walls at max speed | the map shape is the difficulty |
| 2 Marsh | **Glimmerkoi** | koi with lantern whiskers | swims water tiles, untargetable unless the water shines | your beam path is the counter |
| 2 Marsh | **Reedwraith** | tall reed figure, heron head | casts a 3-tile shadow away from the brightest light; creatures in it take no damage from that tower | crossfire beats it |
| 3 Woods | **Ashgrub** | 4-segment ash caterpillar | eats ash and burnt trees to grow segments | the gimmick's leftovers bite back |
| 3 Woods | **Smoulderkin** | chimney-pot body with a smoke plume | smoke behind it halves beams; light 3 burns smoke off | line of sight matters |
| 4 Peaks | **Rimeskater** | seal on blade-runners | slides straight on ice at 2x, bounces off the hero like a bumper | the hero becomes a pinball flipper |
| 4 Peaks | **Bellhusher** | round body in a quilted bell-cosy | mutes bells and turns off stun/slow nearby | counters its own region |
| 5 Aurelan | **Gildling** | fog body in an oversized gold breastplate | reflects GOLD beams until red/blue tarnish it | colour *order* matters |
| 5 Aurelan | **Lampwight** | lamplighter ghost with a cold-flame pole | relights ruined lamps cold-blue (heal); **attracted** to light | the one creature you herd inverted |
| 6 Crater | **Prismite** | crystal hedgehog | takes the colour of the last beam that hit it | Hush Learns, inside one creature |
| 6 Crater | **Starling Echo** | star bird with an afterimage | replays its last 3 s as a ghost when killed (not on violet/white) | *where* it dies matters |
| 7 Hush | **Tidewalker** | stilt figure carrying an upturned fog-bowl | pours fog (density 3) and speeds creatures in it | undoes your Glow farming |
| 7 Hush | **Dreamcalf** | baby sun-whale of fog, eyes closed | harmless while lit, enraged in the dark; always Wakeable for Glory | the lore pays off: dreams can be soothed |

## 4. Elites and affixes (random swarms)
- **Crowned:** from wave 11 the theme creature can roll Crowned: x6 HP, x1.6 size, crown of dead lanterns, 1-2 affixes. Same silhouette, so the counter is already known; the crown says "this one matters".
- **Roaming elites reworked:** Gloamhound *hunts your brightest lane*, Hushwyrm *surfaces on lit tiles*, Mirefaced Colossus *breaks walls by stepping on them*.
- **8 new affixes** join the 8 in `waves.json`: Lightdrinker, Mirrored, Tidebringer, Dimming, Colorshift, Bonded, Herald and **Drowsy**, a *gift* affix (easier Waking, cheaper so the wave has more creatures). Every affix has a visual read (`read` field) so it is visible in the preview card.

## 5. Bosses
**Hollowbeasts (waves 5 and 10):** Old Cragmaw (lanterns fall off its back and light the path), **Old Gulp** (swallows your strongest beam and spits tinted fog), **Sootmother** (smoke trail, puts out burning trees), **Whitehorn** (avalanches close a bend), **Tollshell** (its bell relights your unrepaired lamps cold), **Gloamcarapace** (its crystal bends your beams into your towers), **Drift Leviathan Calf** (dives and resurfaces on the darkest lane).

**Dusk Lords (3 phases each; each breaks its own region's rule):**
| Dusk Lord | Silhouette | Phases (100% / 60% / 30%) |
|---|---|---|
| Nerissa of the Reeds | tall lady of reeds with a twin reflection | only the lit one (body or reflection) can be hit / raises both boardwalks / floods 6 build tiles |
| The Charred Stag | black stag, antlers of cold blue fire | lights trees with healing cold flame / antler sweep knocks the hero back / re-lit warm trees stun it |
| Old Hoarfrost | ice giant with a cracked bell for a head | spreads ice / tolls a freeze line through your towers / only slush lets damage through |
| Castor the Gilded | hollow golden emperor with a Lantern shard | steals your top colour / summons Gildlings / light attracts for 6 s |
| The Shepherd | faceless fog giant with a crook | all creatures follow its lane / drags the hero / **light attracts all creatures** |
| Morrow, dreaming | the sun-whale's eye under the fog | not a kill: fill the Dream bar by Waking and burning fog |

## 6. Visual briefs (for the art pass)
- **Body:** `fog.light` to `fog.mid` gradient, `fog.glow` rim; the region tints the rim (violet in Cinderpine, teal in Glasswater).
- **Props carry the story:** Aurelan armour (Shellback, Gildling), lanterns (Cragmaw, Gloamhound, Crowned), bells (Bellhusher, Hoarfrost), jars and poles (Wickthief, Lampwight).
- **State reads:** tint = belly band + eye colour; lit = rim brightens; shadow/smoke/footprints drawn on tiles; Crowned = crown + gold health-bar edge.
- **Sizes (px at 1280x720):** small 40-48, medium 56-64, Crowned x1.6, Hollowbeasts 128, Dusk Lords 192.
