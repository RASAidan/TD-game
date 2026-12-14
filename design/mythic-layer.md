# Mythic layer (v2): the Age of Mythology feel, in our own style
Lined up with `../world-and-story.md` draft 3, section 5b (Old Lights, Lesser Lights, Glory, mythic towers, nightmare twins). We borrow the *feel* of Age of Mythology (monumental architecture, god-sized moments, legendary creatures), never its names, gods, art or UI. Gameplay numbers belong to the mechanics thread; this file covers looks and UI.

## 1. The feel, and our version
| Feeling | Our version |
|---|---|
| Gods you choose | **Old Lights**: five huge sky-spirits, children of Morrow. Pick one at the start of a night |
| Age-up minor gods | **Lesser Lights** picked at waves 3, 6, 9, 12 (the light picks): new color, a blessing, a second Light Power |
| God powers | **Light Powers**: once-per-night, screen-stopping moments with the Old Light rising from the fog |
| Myth units paid with favor | **Mythic towers** paid with **Glory** (max 1-2 per night) |
| Epic monsters | **Nightmare twins** of each Old Light as region bosses and Guild Siege titans |
| Monumental architecture | **Shrines and Wonders**: carved Old Light statues and stepped temples dwarfing the cozy village |

## 2. Style rules
- **Scale contrast is the trick.** Village and towers stay chunky and toy-like; mythic things are 3-6x bigger, carved and a little more detailed.
- **Materials:** weathered marble `#E9E2D0`, aged bronze `#B07A3A` with verdigris `#5FA79A`, gold leaf. Moss, cracks and lantern niches carved into stone.
- **Old Aurelan glyphs:** our own simple line-glyphs (circles, rays, waves) on every monument; they glow House color when active.
- **Divine light:** Old Lights glow from inside with `myth.halo` `#FFF7E0`, plus 5-7 soft godrays in their House Light color at 30%.
- **Readable:** mythic effects dim the board 35%, last under 2 s and never hide creatures once control returns.

## 3. The Old Lights
Always shown first as a giant silhouette in fog with glowing features. Placeholders: `assets/patron_*.svg` (320 x 400).
| Old Light | House | Look | Silhouette key (must read at 64 px) | Light Power visual |
|---|---|---|---|---|
| **Solenne, the First Dawn** | Aldervane gold | Towering stag, a sunrise held in its antlers | Huge branching antlers with a sun disc | **Daybreak:** white-gold flash sweeps left to right, every creature gets a stun star |
| **Vharak, the Forge-Heart** | Brannock red | Great salamander wrapped in molten chains | Long low body, curling tail, glowing chain loops | **Emberfall:** fire rain falls down one lane, scorch marks left on tiles |
| **Ilyth, the Still Mirror** | Vantry blue | Heron of ice and glass | Long neck, spear beak, wings spread like lenses | **Frozen Hour:** frost spreads from screen edges, creatures turn to glass statues |
| **Bramm, the Old Root** | Thornwood green | Moss-covered bear the size of a hill, trees on its back | Massive hump with a little forest on top | **Wildbloom:** vines burst up the path, flowers pop, 5 life lanterns relight |
| **Oruun, the Watcher Between** | Elsmere violet | Many-eyed owl-moth of starlight | Broad moth wings covered in eyes, tufted head | **Starfall:** one meteor streaks down onto the boss and shatters its shield |

## 4. Light Power UI
- **Medallion:** carved marble disc in a bronze ring with the Old Light's face glyph, bottom right above Call wave. Fills with House light like a clock. A Lesser Light adds a **second, smaller medallion** beside it.
- **Ready:** medallion glows with slow godrays and a soft hum. No popup.
- **Use:** tap, aim if needed (ring follows finger), tap to confirm.
- **Moment (1.6 s, skippable after the first time):** board dims 35%, fog rolls back, the Old Light rises huge behind the board, the power name drops in carved letters, effect lands with a bass hit and House-color flash.
- **Reduce motion:** silhouette fades in place, no shake.
- **Fairness:** Light Powers are earned in the run, never charged by gems or ads.

## 5. Picks: Old Light at night start, Lesser Lights at waves 3/6/9/12
- **Night start (loadout screen):** five Old Light shrines in a half-circle; tap one and its silhouette rises behind your tower loadout. Default is your House's Light.
- **Lesser Light pick (replaces the plain color orbs):** three cards drawn from your Old Light's set. Each card shows the spirit portrait (small, cute-mythic, 96 px), its **color gem** at the top, the blessing, and the second Light Power icon. Example cards: *Kestra of the Wind* (Blue), *Old Brannigan of the Bells* (Gold), *Tilly Glowcap* (Red).
- Lesser Lights are drawn in the same chunky style as Pip: small spirits, big heads, one clear prop.

## 6. Glory and Mythic towers
- **Glory** is a third in-run resource (perfect waves, boss kills). Color `#F6E7FF` with a violet-gold edge; icon is a small **halo ring with a star**. Shown in the HUD next to gold only once the player has any.
- **Mythic towers** take a **2 x 2 tile** plot and are 128 x 192 px, twice a normal tower, carved and gilded, with a slow idle animation. Build button sits in the tower tray as a fifth, wider card with a bronze frame and a Glory cost.
| Mythic tower | Old Light | Look |
|---|---|---|
| **Dawn Colossus** | Solenne | Golden giant with a stag-antler helm; leaves its plinth and walks the path |
| **Cinder Drake** | Vharak | Dragon-lizard perched on a forge rock, chains glowing, breathes fire cones |
| **Glass Sphinx** | Ilyth | Seated crystal sphinx with a lens face; beams bounce between creatures |
| **Elder Treant** | Bramm | Huge mossy tree-giant that steps onto the path to block it |
| **Star Oracle** | Oruun | Floating hooded figure inside a turning star-ring; marks creatures with an eye glyph |

## 7. Nightmare twins (mythic Hushborn)
Dark mirrors of the Old Lights, made of Morrow's nightmares. Same silhouettes as their Old Light, so players recognize them instantly, but built from fog, cracks and cold light. Used as region bosses and Guild Siege titans (192-256 px, 3 x 3 tiles).
| Twin | Of | Look |
|---|---|---|
| **The Antlered Dark** | Solenne | Stag of black fog, antlers like dead branches holding a pale eclipse |
| **The Ashwyrm** | Vharak | Grey ash serpent, cold blue embers where fire should be, broken chains |
| **The Hollow Heron** | Ilyth | Heron of cracked dark glass, empty lens eyes |
| **The Rotbear** | Bramm | Hill-sized bear of mud and dead moss, fungus that glows sickly blue |
| **The Thousand-Eyed Night** | Oruun | Owl-moth of night sky whose stars are all eyes, slowly blinking |
Presentation: carved stone name card, bronze-framed top health bar, a slow walk out of the fog edge to show scale.
Note: the story also keeps **Dusk Lords** as region finales; the story thread should say which bosses each region uses. Art-wise both share this titan presentation.

## 8. Shrines and Wonders (village)
- Each village has a small **shrine** to your House's Old Light from the start (status badge, glows when a Light Power was used today).
- At Lighthouse 8+ the shrine can grow into a **Wonder**: the Old Light as a colossal statue on a stepped temple, 4 x 4 tiles, 256 x 384 px, built in 5 visible stages. Looks and a cosmetic aura only, no power.
- Guilds can grow their Watchfire into a guild Wonder together.

## 9. Monetization notes (from the story doc, design view)
New Lesser Lights and Mythic tower skins are season content with gem early access, then earnable. In the store they show as fixed items (no randomness) with the real-money price. In Youth mode early access is hidden; skins only with parent approval.

## 10. New assets
| Asset | Size |
|---|---|
| 5 Old Light silhouettes (placeholders in `assets/patron_*.svg`) | 320 x 400 |
| 5 Old Light medallions (placeholders `assets/medallion_*.svg`) | 96 |
| 12 Lesser Light portraits | 96 |
| 5 Mythic towers, idle + attack | 128 x 192 (2 x 2 tiles) |
| 5 nightmare twins | 192-256 |
| 5 shrines and 5 Wonders (5 stages) | 128 / 256 x 384 |
| Glory icon, godray overlay, glyph ring, stone name card, bronze boss bar | various |
