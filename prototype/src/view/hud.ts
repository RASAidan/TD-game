/**
 * DOM HUD laid out per design/village-and-ui.md: top bar, bottom tray, tower panel, light pick,
 * start and dawn screens. It reads state every frame and only touches the DOM when text changes.
 */
import {
  BOONS,
  CALL_EARLY_GOLD_MAX,
  HEROES,
  STARTER_HEROES,
  xpForNext,
  KEEPER_CAP,
  KEEPER_COST_STEP,
  KEEPER_GOLD,
  LIGHT_NAMES,
  MAX_LEVEL,
  PICK_AFTER_WAVES,
  TICK_RATE,
  TILE,
  TOWERS,
  TOWER_FOR_COLOR,
  mixOf,
  type LightColor,
  type HeroId,
  type PickOption,
  type TargetMode,
  type TowerKind,
} from '../sim/index.ts';
import { ICONS, TOWER_TEX } from './assets.ts';
import type { Controller } from './controller.ts';
import { BEAM, BOARD_X, BOARD_Y, MIX_TEXT, TILE_PX } from './theme.ts';

const TOOL_ORDER: readonly TowerKind[] = ['beacon', 'ember', 'prism', 'lamp'];

function el<K extends keyof HTMLElementTagNameMap>(tag: K, cls = '', text = ''): HTMLElementTagNameMap[K] {
  const e = document.createElement(tag);
  if (cls) e.className = cls;
  if (text) e.textContent = text;
  return e;
}

/** "Aric Dawnmantle" -> "Aric", but "Old Mossa" stays whole. */
const shortName = (name: string): string => (name.startsWith('Old ') ? name : (name.split(' ')[0] ?? name));

/** Set text only when it changed (avoids layout work every frame). */
function setText(e: HTMLElement, text: string): void {
  if (e.textContent !== text) e.textContent = text;
}

function toggle(e: HTMLElement, cls: string, on: boolean): void {
  if (e.classList.contains(cls) !== on) e.classList.toggle(cls, on);
}

export class Hud {
  private readonly root: HTMLElement;
  private readonly lives = el('span', 'stat-value');
  private readonly waveText = el('span', 'wave-text');
  private readonly nextChip = el('span', 'next-chip');
  private readonly nightFill = el('div', 'night-fill');
  private readonly gold = el('span', 'stat-value');
  private readonly oil = el('span', 'oil-preview');
  private readonly speedBtn = el('button', 'btn small', '1x');
  private readonly pauseBtn = el('button', 'btn small', 'II');
  private readonly cards = new Map<TowerKind, { root: HTMLButtonElement; cost: HTMLElement; lock: HTMLElement }>();
  private readonly keeperBtn = el('button', 'btn keeper');
  private readonly heroBtn = el('button', 'hero-card');
  private readonly heroName = el('span', 'hero-name');
  private readonly heroHp = el('div', 'hero-hp-fill');
  private readonly heroLv = el('span', 'hero-lv');
  private readonly abilityBtn = el('button', 'btn ability');
  private readonly callBtn = el('button', 'btn go call');
  private readonly panel = el('div', 'tower-panel hidden');
  private readonly pick = el('div', 'modal pick hidden');
  private readonly start = el('div', 'modal start');
  private readonly end = el('div', 'modal end hidden');
  private readonly toasts = el('div', 'toasts');
  private readonly pausedBanner = el('div', 'paused-banner hidden', 'Paused');
  private pickShownFor = -1;
  private endShown = false;
  private panelFor = '';

  private readonly ctl: Controller;

  constructor(parent: HTMLElement, ctl: Controller) {
    this.ctl = ctl;
    this.root = el('div', 'hud');
    parent.appendChild(this.root);
    this.buildTop();
    this.buildTray();
    this.root.append(this.panel, this.pausedBanner, this.pick, this.start, this.end, this.toasts);
    this.buildStart();
    ctl.setToast((m, k) => {
      this.toast(m, k);
    });
    ctl.onReset(() => {
      this.pickShownFor = -1;
      this.endShown = false;
      this.end.classList.add('hidden');
      this.pick.classList.add('hidden');
    });
  }

  // ------------------------------------------------------------------ layout

  private buildTop(): void {
    const top = el('div', 'top-bar');
    const left = el('div', 'top-left');
    const lifeIcon = el('img', 'icon');
    lifeIcon.src = ICONS.life;
    lifeIcon.alt = 'Lives';
    left.append(lifeIcon, this.lives, this.waveText, this.nextChip);

    const center = el('div', 'night-bar');
    center.title = 'The night: moon to sunrise. Boss waves marked.';
    const track = el('div', 'night-track');
    track.append(this.nightFill);
    for (const w of [5, 10, 15]) {
      const m = el('span', 'boss-mark', '☠');
      m.style.left = `${((w - 0.5) / 15) * 100}%`;
      track.append(m);
    }
    center.append(el('span', 'moon', '☾'), track, el('span', 'sun', '☀'));

    const right = el('div', 'top-right');
    const goldIcon = el('img', 'icon');
    goldIcon.src = ICONS.gold;
    goldIcon.alt = 'Gold';
    this.oil.title = 'Lantern Oil: 5% interest on banked gold at the end of each wave';
    this.speedBtn.title = 'Speed (F)';
    this.pauseBtn.title = 'Pause (P)';
    this.speedBtn.onclick = () => {
      this.ctl.cycleSpeed();
    };
    this.pauseBtn.onclick = () => {
      this.ctl.togglePause();
    };
    const help = el('button', 'btn small', '?');
    help.title = 'How to play';
    help.onclick = () => {
      this.ctl.ui.paused = true;
      this.start.classList.remove('hidden');
    };
    right.append(goldIcon, this.gold, this.oil, this.speedBtn, this.pauseBtn, help);
    top.append(left, center, right);
    this.root.append(top);
  }

  private buildTray(): void {
    const tray = el('div', 'tray');
    const cards = el('div', 'cards');
    TOOL_ORDER.forEach((kind, i) => {
      const def = TOWERS[kind];
      const root = el('button', 'card');
      root.title = `${def.name} (${i + 1}): ${def.blurb}`;
      const img = el('img', 'card-art');
      img.src = TOWER_TEX[kind].url;
      img.alt = def.name;
      const strip = el('span', 'card-strip');
      strip.style.background = def.color !== null ? BEAM[def.color].css : '#3DBE6A';
      const name = el('span', 'card-name', def.name);
      const cost = el('span', 'card-cost');
      const lock = el('span', 'card-lock', '🔒 pick');
      const key = el('span', 'card-key', String(i + 1));
      root.append(strip, img, name, cost, lock, key);
      root.onclick = () => {
        this.ctl.selectTool(kind);
      };
      this.cards.set(kind, { root, cost, lock });
      cards.append(root);
    });
    this.keeperBtn.onclick = () => this.ctl.act({ type: 'hireKeeper' });
    this.callBtn.title = 'Call the next wave now for bonus gold (Space)';
    this.callBtn.onclick = () => this.ctl.act({ type: 'callWave' });
    this.heroBtn.title = 'Move your hero (H), then click the board. Right-click also sends the hero.';
    this.heroBtn.onclick = () => {
      this.ctl.toggleHeroMode();
    };
    const hpTrack = el('div', 'hero-hp');
    hpTrack.append(this.heroHp);
    this.heroBtn.append(this.heroLv, this.heroName, hpTrack);
    this.abilityBtn.onclick = () => {
      this.ctl.useAbility();
    };
    tray.append(cards, this.heroBtn, this.abilityBtn, this.keeperBtn, this.callBtn);
    this.root.append(tray);
  }

  private buildStart(): void {
    const box = el('div', 'sheet');
    const pip = el('img', 'pip');
    pip.src = ICONS.pip;
    pip.alt = '';
    box.append(
      pip,
      el('h1', '', 'Lanternfall'),
      el('p', 'sub', 'Hollow Hills: hold the Wickhall gate until dawn. 15 waves.'),
    );
    const ul = el('ul', 'howto');
    for (const line of [
      'Your hero fights on the field, blocks creatures, carries light and paints its House colour (it mixes with beams). Click the hero or press H, then click a tile; right-click also sends it. Q uses its ability. If it falls, it returns to the gate after a few seconds; no lives lost.',
      'Place light towers beside the road. Creatures in the blue fog can’t be hit: light is your range.',
      'Cross beams of different colours on the same tile to make combos (Red+Blue = Violet, Red+Gold = Amber, Blue+Gold = Green, all three = White).',
      'Veilers hide in fog: only tiles lit by two lights (or White light) reveal them. Wick Lamps help, and waves 11+ bring deep fog.',
      'Bank gold for Lantern Oil interest (5%, max 50), or hire wick-keepers. Pick a new light after waves 3, 6, 9 and 12. Call the next wave once 5 or fewer creatures are left for bonus gold.',
      'Keys: 1-4 towers, H hero, Q ability, Space call wave, U upgrade, S sell, T target mode, F speed, P pause, Esc cancel. Shift-click to keep building.',
    ]) {
      ul.append(el('li', '', line));
    }
    const pickRow = el('div', 'hero-pick');
    const picks = new Map<HeroId, HTMLButtonElement>();
    const choose = (id: HeroId): void => {
      this.ctl.ui.heroId = id;
      for (const [k, b] of picks) toggle(b, 'active', k === id);
    };
    for (const id of STARTER_HEROES) {
      const d = HEROES[id];
      const b = el('button', 'hero-opt');
      b.style.setProperty('--house', d.cssColor);
      b.title = `${d.passive.text}\nActive (Q): ${d.active.text}`;
      b.append(el('span', 'swatch'), el('strong', '', shortName(d.name)), el('small', '', `${d.role} · ${d.melee ? 'melee' : 'ranged'}`));
      b.onclick = () => {
        choose(id);
      };
      picks.set(id, b);
      pickRow.append(b);
    }
    choose(this.ctl.ui.heroId);
    const go = el('button', 'btn go big', 'Light the lanterns');
    go.onclick = () => {
      this.start.classList.add('hidden');
      if (!this.ctl.ui.started || this.ctl.sim.tick === 0) this.ctl.restart(this.ctl.sim.seed, this.ctl.ui.heroId);
      this.ctl.ui.started = true;
      this.ctl.ui.paused = false;
    };
    box.append(ul, el('p', 'sub', 'Choose your hero'), pickRow, go, el('p', 'seed', `Night seed ${this.ctl.sim.seed}`));
    this.start.append(box);
  }

  // ------------------------------------------------------------------ per-frame update

  update(): void {
    const { sim, ui } = this.ctl;
    setText(this.lives, String(sim.lives));
    setText(this.waveText, `Wave ${Math.max(1, sim.wave)}/${sim.totalWaves}`);
    const next = sim.phase === 'wave' ? sim.waves[sim.wave] : sim.upcomingWave;
    setText(this.nextChip, next ? `Next: ${next.theme}` : 'Dawn is near');
    const progress = (sim.wave - (sim.phase === 'wave' ? 0.5 : 0)) / sim.totalWaves;
    const w = `${Math.max(0, Math.min(1, progress)) * 100}%`;
    if (this.nightFill.style.width !== w) this.nightFill.style.width = w;
    setText(this.gold, String(sim.gold));
    setText(this.oil, `+${Math.min(Math.floor((sim.gold * 5) / 100), 50 + 40 * sim.boonCount('oilReserves'))} oil`);
    setText(this.speedBtn, `${ui.speed}x`);
    setText(this.pauseBtn, ui.paused ? '▶' : 'II');
    toggle(this.pausedBanner, 'hidden', !(ui.paused && ui.started && this.start.classList.contains('hidden')));

    for (const [kind, c] of this.cards) {
      const def = TOWERS[kind];
      const locked = def.color !== null && !sim.colors.includes(def.color);
      const cost = sim.buildCost(kind);
      setText(c.cost, String(cost));
      toggle(c.root, 'locked', locked);
      toggle(c.root, 'poor', !locked && sim.gold < cost);
      toggle(c.root, 'active', ui.tool === kind);
      toggle(c.lock, 'hidden', !locked);
    }
    const h = sim.hero;
    toggle(this.heroBtn, 'active', ui.heroMode);
    toggle(this.heroBtn, 'down', h.downedTicks > 0);
    this.heroBtn.style.setProperty('--house', h.def.cssColor);
    setText(this.heroName, h.downedTicks > 0 ? `Back in ${Math.ceil(h.downedTicks / TICK_RATE)}s` : shortName(h.def.name));
    setText(this.heroLv, String(h.level));
    this.heroLv.title = `Level ${h.level} · XP ${h.xp}/${xpForNext(h.level)}`;
    const hpW = `${Math.round((100 * h.hp) / Math.max(1, h.maxHp))}%`;
    if (this.heroHp.style.width !== hpW) this.heroHp.style.width = hpW;
    const cd = h.activeCd;
    setText(this.abilityBtn, cd > 0 ? `${Math.ceil(cd / TICK_RATE)}s` : 'Q');
    this.abilityBtn.title = `${h.def.active.id}: ${h.def.active.text}`;
    toggle(this.abilityBtn, 'disabled', cd > 0 || h.downedTicks > 0);
    toggle(this.abilityBtn, 'active', ui.aimMode);

    const kc = sim.keeperCost;
    setText(this.keeperBtn, `Keeper ${kc} · ${sim.keepers}/${KEEPER_CAP}`);
    this.keeperBtn.title = `Wick-keeper (K): ${kc} gold (each costs ${KEEPER_COST_STEP} more), +${KEEPER_GOLD} gold after every wave. Max ${KEEPER_CAP}.`;
    toggle(this.keeperBtn, 'poor', sim.gold < kc || sim.keepers >= KEEPER_CAP);
    const blocker = sim.callBlocker();
    if (sim.phase === 'build') {
      const secs = Math.ceil(sim.buildTicksLeft / TICK_RATE);
      setText(this.callBtn, `Call wave +${Math.min(CALL_EARLY_GOLD_MAX, Math.floor(sim.buildTicksLeft / TICK_RATE))} · ${secs}s`);
    } else if (sim.phase === 'wave') {
      setText(this.callBtn, blocker ? `${sim.enemies.aliveCount} left` : `Call next +${CALL_EARLY_GOLD_MAX}`);
    } else {
      setText(this.callBtn, '…');
    }
    this.callBtn.title = blocker ?? 'Call the next wave now for bonus gold (Space)';
    toggle(this.callBtn, 'disabled', blocker !== null);

    this.updatePanel();
    this.updatePick();
    this.updateEnd();
  }

  private updatePanel(): void {
    const { sim, ui } = this.ctl;
    const t = ui.selected !== null ? sim.tower(ui.selected) : undefined;
    if (!t) {
      toggle(this.panel, 'hidden', true);
      this.panelFor = '';
      return;
    }
    const def = TOWERS[t.kind];
    const up = sim.upgradeCost(t);
    const key = `${t.id}:${t.level}:${t.targeting}:${sim.phase}:${sim.gold >= (up ?? Infinity)}:${sim.boons.length}`;
    toggle(this.panel, 'hidden', false);
    // Place beside the tower, flipping sides so it never covers the tower itself.
    const px = BOARD_X + t.tx * TILE_PX;
    const left = t.tx > 9 ? px - 236 : px + TILE_PX + 12;
    const top = Math.min(Math.max(BOARD_Y + t.ty * TILE_PX - 40, 70), 720 - 80 - 230);
    this.panel.style.left = `${left}px`;
    this.panel.style.top = `${top}px`;
    if (key === this.panelFor) return;
    this.panelFor = key;

    this.panel.replaceChildren();
    this.panel.append(el('div', 'panel-title', `${def.name}  ${'★'.repeat(t.level)}${'☆'.repeat(MAX_LEVEL - t.level)}`));
    const stats = el('div', 'panel-stats');
    if (def.color !== null) {
      stats.append(el('div', '', `Damage ${((sim.towerDamage(t) * TICK_RATE) / 100).toFixed(0)}/s`));
    }
    stats.append(el('div', '', `Range ${(sim.towerRange(t) / TILE).toFixed(1)} · Light ${(sim.lightRadius(t) / TILE).toFixed(1)} tiles`));
    if (def.slow) stats.append(el('div', '', `Slows ${def.slow}%`));
    if (def.armorPierce) stats.append(el('div', '', `Ignores ${def.armorPierce}% armour`));
    this.panel.append(stats);

    const row = el('div', 'panel-row');
    const upBtn = el('button', 'btn info', up === null ? 'Max level' : `Upgrade ${up}`);
    toggle(upBtn, 'disabled', up === null || sim.gold < up);
    upBtn.onclick = () => this.ctl.act({ type: 'upgrade', towerId: t.id });
    const sellPct = sim.phase === 'wave' ? '70%' : '100%';
    const sellBtn = el('button', 'btn warn', `Sell ${sim.sellValue(t)} (${sellPct})`);
    sellBtn.onclick = () => this.ctl.act({ type: 'sell', towerId: t.id });
    row.append(upBtn, sellBtn);
    this.panel.append(row);

    if (def.color !== null) {
      const modes = el('div', 'panel-row modes');
      for (const m of ['first', 'last', 'strong'] as const satisfies readonly TargetMode[]) {
        const b = el('button', `btn small${t.targeting === m ? ' active' : ''}`, m.charAt(0).toUpperCase() + m.slice(1));
        b.onclick = () => this.ctl.act({ type: 'setTargeting', towerId: t.id, mode: m });
        modes.append(b);
      }
      this.panel.append(modes);
    }
  }

  private updatePick(): void {
    const { sim } = this.ctl;
    if (sim.phase !== 'pick') {
      toggle(this.pick, 'hidden', true);
      return;
    }
    if (this.pickShownFor === sim.wave) return;
    this.pickShownFor = sim.wave;
    this.ctl.ui.tool = null;
    this.pick.replaceChildren();
    const box = el('div', 'pick-box');
    const n = PICK_AFTER_WAVES.indexOf(sim.wave) + 1;
    box.append(el('h2', '', `Choose a light (${n}/${PICK_AFTER_WAVES.length})`));
    const row = el('div', 'pick-row');
    sim.pickOptions.forEach((opt, i) => {
      row.append(this.pickCard(opt, i));
    });
    box.append(row);
    this.pick.append(box);
    toggle(this.pick, 'hidden', false);
  }

  private pickCard(opt: PickOption, index: number): HTMLElement {
    const { sim } = this.ctl;
    const card = el('button', 'pick-card');
    if (opt.kind === 'color') {
      const c: LightColor = opt.color;
      const orb = el('div', 'orb');
      orb.style.background = `radial-gradient(circle at 40% 35%, #fff8e6, ${BEAM[c].css} 60%)`;
      orb.style.boxShadow = `0 0 30px ${BEAM[c].css}`;
      const def = TOWERS[TOWER_FOR_COLOR[c]];
      card.append(orb, el('h3', '', `${LIGHT_NAMES[c]} light`), el('p', '', `Unlocks ${def.name}: ${def.blurb}`));
      const combos = el('ul', 'combos');
      for (const have of sim.colors) {
        const mix = mixOf(have | c);
        if (mix !== 'none') combos.append(el('li', '', `${LIGHT_NAMES[have]} + ${LIGHT_NAMES[c]} = ${MIX_TEXT[mix]}`));
      }
      if (sim.colors.length === 2) combos.append(el('li', '', `All three = ${MIX_TEXT.white}`));
      card.append(combos);
      card.classList.add('color');
    } else {
      const b = BOONS[opt.boon];
      card.append(el('div', 'boon-icon', '✦'), el('h3', '', b.name), el('p', '', b.text));
    }
    card.onclick = () => {
      if (this.ctl.act({ type: 'pick', index }).ok) toggle(this.pick, 'hidden', true);
    };
    return card;
  }

  private updateEnd(): void {
    const { sim } = this.ctl;
    if (!sim.isOver || this.endShown) return;
    this.endShown = true;
    const won = sim.phase === 'won';
    const v = this.ctl.verify();
    const box = el('div', 'sheet');
    box.append(
      el('h1', '', won ? 'Dawn breaks!' : 'The Hush took the gate'),
      el('p', 'sub', won ? `You held the Wickhall gate with ${sim.lives} lives left.` : `You reached wave ${sim.wave} of ${sim.totalWaves}.`),
    );
    const mins = Math.floor(sim.tick / TICK_RATE / 60);
    const secs = Math.floor(sim.tick / TICK_RATE) % 60;
    const stats = el('ul', 'howto');
    stats.append(
      el('li', '', `Creatures woken: ${sim.kills} · Hero: ${sim.hero.def.name}, level ${sim.hero.level}`),
      el('li', '', `Night length: ${mins}m ${String(secs).padStart(2, '0')}s (game time)`),
      el('li', '', `Lights: ${sim.colors.map((c) => LIGHT_NAMES[c]).join(', ')}${sim.boons.length ? ` · Boons: ${sim.boons.map((b) => BOONS[b].name).join(', ')}` : ''}`),
      el('li', v.ok ? 'ok' : 'bad', v.ok
          ? `Replay verified: ${sim.log.length} inputs re-simulated to the same result (${v.actual}).`
          : `Replay check failed: ${v.error ?? `expected ${v.expected}, got ${v.actual}`}`),
    );
    const row = el('div', 'panel-row');
    const again = el('button', 'btn go big', 'New night');
    again.onclick = () => {
      this.ctl.restart();
    };
    const same = el('button', 'btn info', 'Same seed');
    same.onclick = () => {
      this.ctl.restart(sim.seed);
    };
    const dl = el('button', 'btn small', 'Download replay');
    dl.onclick = () => {
      this.ctl.downloadReplay();
    };
    row.append(again, same, dl);
    box.append(stats, row);
    this.end.replaceChildren(box);
    toggle(this.end, 'hidden', false);
  }

  toast(msg: string, kind: 'error' | 'info' = 'info'): void {
    const t = el('div', `toast ${kind}`, msg);
    this.toasts.append(t);
    while (this.toasts.children.length > 3) this.toasts.firstChild?.remove();
    setTimeout(() => {
      t.classList.add('fade');
    }, 1800);
    setTimeout(() => {
      t.remove();
    }, 2300);
  }
}
