# Player psychology, monetization and UX (Lanternfall)
Dec 2026. Academic and industry research behind retention, spending and UI choices. Companion to `research.md`, `product-plan.md`, `community-retention.md` (Clash-style community and TD pacing are covered there, not here).

**Bottom line:** keep non-payers happy because they are the content and the audience payers need. Sell competence, time and identity rather than exploiting compulsion. **Big new risk:** the EU's Digital Fairness Act proposal (11 Nov 2026) would **ban pay-to-win and pay-to-progress mechanics for children**. Our 10–30 target age means we need an age-aware design from day one (section 7).

---

## 1. Who pays, and why
**Spending is extremely concentrated.**
- Usually about 1–5% of players ever pay, and a small share of payers bring in most revenue. That pattern is stable across F2P studies and industry data.
  - Hanner & Zarnekow (2015), *Purchasing behavior in free to play games*, HICSS.
  - Sifa, Hadiji, Runge, Drachen, Kersting & Bauckhage (2015), *Predicting purchase decisions in mobile free-to-play games*, AIIDE.
- **Warning about whales:** among loot-box buyers, the highest spenders scored higher on problem gambling, not on income. So "whales" are not mainly rich hobbyists, and some are vulnerable.
  - Close, Spicer, Nicklin, Uther, Lloyd & Lloyd (2021), *Secondary analysis of loot box data: Are high-spending "whales" wealthy gamers or problem gamblers?*, Addictive Behaviors 117.

**Why people buy (motives that are safe to sell to):**
- A meta-analysis found that enjoyment, social influence, and how the item affects play predict buying intent. Perceived value for money and the item's usefulness also matter.
  - Hamari & Keronen (2017), *Why do people buy virtual goods: A meta-analysis*, Computers in Human Behavior 71.
- Concrete reasons players give include **unobstructed play** (removing waits and walls), **economic** reasons (a good deal), **social** reasons (gifting, showing off), and **indulging the hobby**. Of these, "unobstructed play" means that friction you build in becomes a reason to pay, but also a reason to quit.
  - Hamari, Alha, Järvelä, Kivikangas, Koivisto & Paavilainen (2017), *Why do players buy in-game content? An empirical study on concrete purchase motivations*, CHB 68.
- Item attributes that drive sales are **functional** (power, speed), **hedonic** (looks, beauty), and **social** (status, rarity, identity).
  - Lehdonvirta (2009), *Virtual item sales as a revenue model*, Electronic Commerce Research 9.

**For Lanternfall:** we have functional items (shards, boosts) and hedonic ones (skins). The gap is **social items**: guild banners, village decorations visible to friends, and beam effects other players see in co-op. These are status items that don't break balance.

## 2. Player segments
Use behavioral segments from data rather than personas alone. Plan for these five:

| Segment | Share (typical) | What they want | What keeps them |
|---|---|---|---|
| Non-payers, casual | 60–80% | Short fun runs | Fair free curve, daily reason to return, no forced ads |
| Non-payers, engaged | 15–30% | Mastery, endless, guild | Leaderboards, guild role, earnable everything |
| Minnows ($1–$10) | 1–3% | A good deal | Starter pack, battle pass, VIP |
| Dolphins ($10–$100) | <1% | Faster progress, collection | Early-access towers, shard bundles |
| Whales ($100+) | ~0.1–0.3% | Top rank, complete collection, status | Status items, recognition, new content to master |

- Segment by **progress speed, session pattern and social ties**, not only spend. Early behavior (first sessions) predicts later payment and churn well.
  - Drachen et al. (2016), *Rapid prediction of player retention in free-to-play mobile games*, AIIDE.
- Shares above are industry rules of thumb, not paper results.
- **Spending caps:** set a soft monthly cap with a check-in screen above it (e.g. $100). That protects vulnerable whales (see Close et al.) and is a selling point if the DFA passes.

## 3. How non-payers create value for payers
- **They are the content and the audience.** In PvP or ranked, they are the opponents; in guilds and co-op, they are teammates; in a status economy, they are the people who notice your rare skin.
  - Lin & Sun (2007), *Cash trade within the magic circle*, DiGRA. (Early study of why free players resent paying players, and why games need both.)
- **Pay-to-win is self-limiting.** Its value rests on non-buyers. If the paid edge is too strong, non-buyers leave, the edge loses value, and profits can fall. **Moderate power** works best.
  - Harutyunyan & Koca (Imperial College Business School), pay-to-win add-ons model; summary: imperial.ac.uk/business-school/ib-knowledge/finance/when-winning-comes-price-the-business-pay-win-add-ons/
- **Social features help free games only when the player base is big.** In 9,700 Steam games, F2P games with many social features were ~49 points more likely to become hits on a large installed base, but ~26 points less likely on a small one (players feel the empty world).
  - Rietveld & Ploog (2022), *On top of the game?*, Strategic Management Journal 43(6).
  - **Implication:** launch guilds/co-op on web or Roblox only once there are enough players, or with bots/async play so the world never looks empty. This supports the async Fog Raids plan.
- **Word of mouth and virality** come mostly from non-payers, and free players drive ranking in store charts.
- **Practical rules:** never let a payer beat a free player head to head in fair modes; keep the level-capped ranked mode; give free players roles payers need (guild support, co-op healer/buff towers, raid scouting).

## 4. Motivation models
**Self-determination theory (SDT).** Games are enjoyed and kept when they meet three needs: **competence** (feeling skilled), **autonomy** (meaningful choice) and **relatedness** (connection). Need satisfaction predicts enjoyment and continued play better than genre does.
- Ryan, Rigby & Przybylski (2006), *The motivational pull of video games: A self-determination theory approach*, Motivation and Emotion 30.
- Przybylski, Rigby & Ryan (2010), *A motivational model of video game engagement*, Review of General Psychology 14.
- **For us:** placement puzzle and visible improvement = competence; roguelike 1-of-3 picks and tower loadouts = autonomy; guilds and co-op = relatedness. **Pay-to-skip that removes the puzzle hurts competence**, so sell boosts that make the puzzle easier, not ones that play it for you.

**Bartle's player types.** Achievers, Explorers, Socializers, Killers. A useful vocabulary but built from MUD players and not validated as a measurement tool.
- Bartle (1996), *Hearts, Clubs, Diamonds, Spades: Players who suit MUDs*, Journal of MUD Research 1(1).
- Yee (2006), *Motivations for play in online games*, CyberPsychology & Behavior 9(6): found motivations are separate factors (achievement, social, immersion), not types a player is "one of".

**Quantic Foundry Gamer Motivation Model.** Survey of 1M+ gamers: 12 motivations in 6 groups (Action, Social, Mastery, Achievement, Immersion, Creativity). Key findings: **Competition declines steeply with age**; **Completion and Strategy** stay high; women score higher on Completion and Fantasy on average.
- Yee & Ducheneaut, Quantic Foundry (quanticfoundry.com); Yee, GDC 2016, *Gamer Motivation Profiles: What we learned from 250,000 gamers*.
- **For us:** TD players skew to **Strategy, Completion, Power**. Feed Completion with tower collection and 3-star nights; Strategy with light mixing; Power with visible tower levels. Keep PvP optional since only part of the audience wants Competition.

## 5. UI and UX psychology
**Reward feedback ("juice").** Visual and audio flourishes (screen shake, particles, pops, sounds) raise perceived competence and enjoyment, especially for weaker players, but too much hides information.
- Hicks, Gerling, Dickinson & Vanden Abeele (2019), *Juicy game design: Understanding the impact of visual embellishments on player experience*, CHI PLAY.
- Juul & Begy (2016), *Good feedback for bad players?*, DiGRA/FDG workshop.
- Jonasson & Purho (2012), *Juice it or lose it*, GDC Europe talk.
- **Do:** big feedback for kills, combos and wave clears; numbers that pop on upgrades; dawn victory moment. **Don't:** make purchase screens louder than gameplay wins.

**Flow and difficulty.** Players stay when challenge matches skill. Adjust difficulty with hidden helpers for struggling players, and keep a fair free curve.
- Chen (2007), *Flow in games (and everything else)*, Communications of the ACM 50(4).
- Hunicke (2005), *The case for dynamic difficulty adjustment in games*, ACE.

**Onboarding and FTUE.** Tutorials help mainly in complex games; **just-in-time, context-sensitive hints** beat front-loaded instruction, and letting players act right away matters most.
- Andersen, O'Rourke, Liu, Snider, Lowdermilk, Truong, Cook & Popović (2012), *The impact of tutorials on games of varying complexity*, CHI.
- **For us:** first tower placed within 10 seconds; teach light mixing at wave 3 by giving the colors, not by a text screen; first win guaranteed; no shop pop-up before the first night ends; first purchase prompt after the player has felt a need (D2–D3), not in minute one.

**Progress psychology.**
- **Endowed progress:** a progress bar that starts partly filled gets completed more often. Use for battle pass and collection.
  - Nunes & Drèze (2006), *The endowed progress effect*, Journal of Consumer Research 32(4).
- **Goal gradient:** people speed up near a goal. Show "2 shards to next level".
  - Kivetz, Urminsky & Zheng (2006), *The goal-gradient hypothesis resurrected*, Journal of Marketing Research 43(1).
- **Variable rewards** (random drops) drive strong, persistent behavior; the same mechanism makes loot boxes risky. Keep randomness in free gameplay (run picks), never in paid items.
  - Ferster & Skinner (1957), *Schedules of Reinforcement*.

**Store layout and pricing.**
- **Anchoring:** the first price seen sets the reference. Put the best-value bundle next to a large anchor.
  - Tversky & Kahneman (1974), *Judgment under uncertainty: Heuristics and biases*, Science 185.
- **Decoy effect:** a slightly worse option makes the target option look better (the classic 3-tier store).
  - Huber, Payne & Puto (1982), *Adding asymmetrically dominated alternatives*, Journal of Consumer Research 9(1).
- **Premium currency lowers the "pain of paying"** because players stop thinking in money. It works, and that is why regulators now require real-money prices (section 7).
  - Prelec & Loewenstein (1998), *The red and the black: Mental accounting of savings and debt*, Marketing Science 17(1).
- **Fair store layout for Lanternfall:** 3 tiers per item type with a "best value" label; **show the real-money price beside every gem price**; one-tap buy only with a confirm step; no countdown timers on core items; offers based on progress ("You just unlocked Prism, here is a Prism bundle"), not on frustration ("you lost, pay now").

## 6. Dark patterns to avoid
Catalogs of unfair game design and monetization:
- Zagal, Björk & Lewis (2013), *Dark patterns in the design of games*, FDG.
- King & Delfabbro (2018), *Predatory monetization schemes in video games (e.g. "loot boxes") and internet gaming disorder*, Addiction 113(11).
- King, Delfabbro, Gainsbury, Dreier, Greer & Billieux (2019), *Unfair play? Video games as exploitative monetized services*, CHB 101.
- Petrovskaya & Zendle (2022), *Predatory monetisation? A categorisation of unfair, misleading and aggressive monetisation techniques in digital games from the player perspective*, Journal of Business Ethics 181.
- Loot boxes and problem gambling: Zendle & Cairns (2018), PLOS ONE 13(11); Zendle, Meyer & Over (2019), *Adolescents and loot boxes*, Royal Society Open Science; Garea et al. (2021) meta-analysis, International Gambling Studies 21(3).

| Pattern | Why bad | Lanternfall status |
|---|---|---|
| Paid random rewards (loot boxes, gacha) | Linked to problem gambling; restricted/rated | **Avoided.** But **paid rerolls of upgrade picks (gems) would count**. Keep rerolls free/ad-only |
| Hidden real price behind gems | Regulators require real-money price | Show $ beside gems |
| Fake urgency, "last chance" timers | Pressure, unfair practice | Limit timers to real events; items return later |
| Pay walls disguised as difficulty | DFA recital; top player complaint | Free curve tuned first; every night clearable free |
| Pop-up offers after a loss | Exploits frustration | Offers only on progress moments |
| Grinding until you pay ("illusory free progress") | DFA recital | Track free time-to-progress; cap at ~1.5x payer time |
| Social pressure (guild shaming for not spending) | Targets relatedness need | Guild score from play, not spend |
| Forced or freezing ads | Top complaint | Rewarded only |
| Missing-forever exclusives | FOMO; complaint | Early access then earnable; skins can return |

## 7. Regulation (check with a lawyer before real payments)
**EU Digital Fairness Act (proposal, 11 Nov 2026, not law yet).** Would replace the Unfair Commercial Practices Directive with a directly applicable regulation. Feedback open through January.
- Real-money value must be shown for virtual currency and items.
- Paid random rewards (loot boxes, card packs, wheels): show odds and let players turn them off; disabled for children.
- **Pay-to-win and pay-to-progress banned for children.** Applies if the game targets children or the trader knows "with reasonable certainty" children play. Recitals name artificial difficulty barriers, illusory free progress and spending that decides competition.
- Paid currency off by default for children; parent must enable it.
  - pinsentmasons.com/out-law/analysis/digital-fairness-act-proposal-puts-video-game-monetisation-models-in-focus
  - chambers.com/articles/the-proposed-digital-fairness-act-what-video-game-companies-should-watch-out-for
- Already in force: **CPC Network key principles on in-game virtual currencies (March 2024)**: show real-money prices, no pressure selling, children's vulnerability considered. EU authorities opened coordinated action against nine games including Clash of Clans (30 Sep 2026).
  - commission.europa.eu (coordinated actions: social media, online games and search engines)

**Australia.** Since 22 Sep 2024, games with **paid chance-based items** get a minimum **M** rating; **simulated gambling** (casino-style) gets **R18+**. Applies to mobile and online games.
- classification.gov.au/classification-ratings/new-classifications-for-gambling-content-video-games
- **For us:** with no paid randomness and no casino mini-games, we avoid both. Don't add a paid "lucky wheel".

**US.** FTC actions: **Epic Games** ($245M refunds for dark-pattern purchases plus $275M for children's privacy, 2022); **HoYoverse/Genshin Impact** ($20M, Jan 2025) for selling loot boxes to under-16s without parental consent and obscuring real costs. COPPA applies if we collect data from under-13s.
- ftc.gov/business-guidance/blog/2025/01/level-tips-businesses-ftcs-settlement-genshin-impact-developer-hoyoverse

**Elsewhere.** Belgium treats paid loot boxes as illegal gambling. UK relies on industry principles (odds disclosure, parental controls for loot boxes). Platform rules (Apple, Google, Roblox) require odds disclosure for paid random items.

**What to do (Lanternfall):**
1. **Age gate at first launch.** Under-18 (or under-16) players get a "Youth mode": no paid power, no paid boosts, no early access; skins and battle pass cosmetics only, with parental approval for any purchase. This keeps the game legal if the DFA passes as proposed.
2. Adult mode keeps the P2W catalog, with real-money prices shown.
3. No paid randomness anywhere, including rerolls.
4. Monthly spend check-in and self-set limits.
5. Refund path for accidental purchases (Epic lesson); confirm step on every buy.
6. Keep ranked PvP level-capped so spending never decides competitive results.
7. Watch the DFA through 2027; re-check before EU launch.

## 8. Sustainable vs exploitative (summary)
| Sustainable | Exploitative |
|---|---|
| Sell time, convenience, collection and looks | Sell relief from frustration you built |
| Fair, clear prices in real money | Currency fog, bundle maths players can't do |
| Fixed, shown contents | Paid randomness |
| Offers at progress moments | Offers after losses |
| Free players matter and are protected | Free players as bait |
| Spending caps and age-aware design | Chasing whales without limits |

Research links this to long-term revenue: players who feel a game is unfair or predatory leave and post reviews (Petrovskaya & Zendle 2022), and pay-to-win too strong reduces profit (Harutyunyan & Koca).

## 9. Changes this suggests to `product-plan.md`
- Add **Youth mode** and an age gate to MVP scope.
- Change "reroll upgrade picks" to **free/ad only**, never gems.
- Add **social status items** (guild banners, village decorations, visible beam effects).
- Add **real-money price display**, buy confirmation, and monthly spend check-in to the shop.
- Add KPI: **free time-to-clear vs payer time-to-clear** (target ≤1.5x).
- Delay guilds/co-op until the player base is big enough, or rely on async play (Rietveld & Ploog).
