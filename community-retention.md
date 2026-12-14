# Community, retention and art direction (Dec 2026)
Goal from Aidan: players take Lanternfall seriously and build a community like Clash of Clans, with a polished, chunky, colorful look. Our art and setting stay original; we learn from *why* it works, not copy it.

## 1. Why players stayed: the psychology
Three needs drive long-term play (self-determination theory): **competence** (I'm getting better), **autonomy** (my choices, my base), **relatedness** (my people). Clash of Clans and the classic TD maps hit all three.

| Driver | Clash of Clans | Classic WC3/SC2 TD maps | Psychology |
|---|---|---|---|
| **Clans / social obligation** | ~50-player clans; donating troops to clanmates every day; clan wars where your attacks count for the team | Co-op lanes with shared lives and bounty: a weak player hurts everyone | Belonging and duty. Not wanting to let your team down is a stronger pull than personal goals. But too much pressure or public failure drives people out |
| **Ownership** | Your village: you designed the layout, you upgraded every wall | Your maze, your element order | Endowment effect: we value what we built. Leaving means abandoning it |
| **Timers / appointment play** | Builder timers, troop training, resource collectors filling up | Interest ticks, wave timers | Short "come back at 6pm" loops plus a reason to return several times a day |
| **Progression and status** | Town Hall level is a visible badge; new levels unlock new *options*, not just bigger numbers | Rank ladders, beating harder modes | Competence; visible status others can see |
| **Competition** | Trophies, leagues, clan war leagues | Ranked ladders, 4v4 versus | Measurable mastery; rivalry |
| **Depth with simplicity** | Few actions, many strategies; no unit stays best forever | "Low micro, high macro": easy to learn, endless strategy | Keeps experts engaged without scaring new players |
| **Creators and esports** | Huge YouTube scene (base layouts, attack guides), official esports, creator codes | Players rehosted maps and grew them organically by word of mouth | Players teaching players: shared language and identity |
| **Live updates and events** | Steady big updates for 12+ years; seasonal events | New map versions, community-made remakes | Novelty and "what's new this month" |

**Sources:**
- Supercell's own design values (depth, playstyle diversity, simplicity, meaningful progression, social play): https://supercell.com/en/games/clashofclans/blog/news/fpo-clash-of-clans-design-values/
- Clan design and retention (activity feeds, donations, ~50-person clans, build clan events and chat first): https://naavik.co/f2p-mobile/building-clan-features/
- Clan belonging vs pressure: https://ambranava.github.io/Projects/Research-projects/Appendices/Player-behaviour-engagement-and-marketing-insights-in-Clash-of-Clans/Clan-dynamics.html
- Why players stay: https://jwittsf.design.blog/2020/04/20/why-do-players-stay , https://www.gamedeveloper.com/game-platforms/looking-back-on-10-years-of-clash-of-clans
- Legion TD grew by players rehosting games: https://pcgamer.com/legion-td-2s-creators-on-the-return-of-a-classic-warcraft-custom-game

## 2. Recommendations for Lanternfall
**A home base you own: the Village**
- Between nights you rebuild and grow **your lantern village**: workshops level towers, the Oil Press makes gold over time, the Lighthouse level is your status badge (like a rank everyone sees).
- Upgrades take real time (builders/timers). Gems skip timers, which is the main pay-to-win lever and proven in this genre.
- Each Lighthouse level unlocks a **new option** (tower, light color, map), not just stats.

**Clans: "Lantern Guilds" (phase 3)**
- Up to 30 players (smaller than 50 so each person matters more at our launch size).
- **Daily donation:** send a tower charge or spare oil to guild-mates; you get guild XP for giving.
- **Weekly Guild Siege:** a shared boss night with a guild health bar; every member's runs add damage. Rewards for everyone, bonus for top contributors. An activity feed shows who helped.
- **Co-op nights** (2–4 players): shared lives and kill gold, from the pacing doc.
- Avoid burnout: no penalties for missing a day, and a casual/competitive tag on each guild.

**Appointment play**
- 3–4 return reasons a day: Oil Press full (~4 h), builder done, daily night challenge, guild donation reset.
- Push notifications on mobile; on web, show the timers on the title screen.

**Status and competition**
- **Async "Fog Raids":** you design a defense layout on your village map; other players send fog waves at it (like attacking a base, but TD). Matchmaking by Lighthouse level and trophies; leagues reset each season.
- **Live 2v2 Fog Sending** (pacing doc) with **level-capped** towers for ranked, so skill decides it. Pay-to-win stays in progression, raids and PvE, where the research shows players tolerate it.
- Season leaderboards for endless "Long Night" and guild sieges.

**Creators and community**
- Shareable **layout codes** (copy a top player's defense) fuel guides and videos.
- Replay of your best night or raid defense, one-tap clip export.
- Creator codes (players support a creator when they buy) and a Discord from day one of soft launch.
- Monthly balance notes written for players; community votes on the next tower.

**Fairness rules (so people take it seriously)**
- Clear rules on what money buys. No random loot boxes. Ranked versus stays level-capped.
- Anti-cheat on server-side results before any ranked mode launches.

## 3. Art direction
Aim: the same *quality bar* as top mobile strategy games (chunky, colorful, instantly readable), in our own world.

- **Setting:** a cozy hillside lantern village at night. Warm gold/orange light against cool blue-violet fog. The contrast is our signature look and doubles as gameplay (lit = safe, fog = danger).
- **Shapes:** chunky, rounded, slightly boxy buildings and towers with thick silhouettes; big heads/hands on characters (keepers in hooded coats). Each tower readable by silhouette alone at phone size.
- **Materials:** stylized, rougher than real, simple base colors with soft gradients; light wear on edges and corners. Keep detail subtle so the screen stays readable.
- **Color by role:** each light color = a tower family (gold, red, blue, green, violet); fog creatures in cool desaturated tones with glowing eyes so they pop.
- **Upgrade visuals:** every level visibly changes a tower (bigger lantern, brass trim, more flames). This is a key status signal, as in Clash.
- **Juice:** bouncy build animations, coin bursts, satisfying light-burst on kills, strong sound for upgrades.
- **Tech:** to get the chunky 3D look in a small web build, use low-poly 3D models rendered in the browser or pre-rendered 3D sprites. This replaces the paper-cutout style from the driving game.
- Source of the stylized-material guidance: https://www.adobe.com/products/substance3d/magazine/supercell-helsinki-creating-stylized-content-for-clash-of-clans-and-clash-royale

## 4. Impact on the plan
- **MVP stays solo** (nights + simple village with timers + mock shop) to prove fun fast.
- **Accounts and a server are needed** for guilds, raids and ranked. That's the biggest cost jump; it lands in phase 3.
- **Roblox gives social for free** (friends, servers, groups). If community is the top priority, consider building on Roblox in phase 2 instead of phase 4.
- New KPIs: % of players in a guild by day 7 (target ≥40%), D30 retention ≥8% overall and ≥2x higher for guild members.
