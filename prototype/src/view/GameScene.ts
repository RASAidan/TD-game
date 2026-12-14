/**
 * Phaser scene: draws the Sim and turns pointer/keyboard input into actions.
 * Runs the sim on a fixed 20 Hz step and interpolates positions for smooth 60 fps rendering.
 */
import Phaser from 'phaser';
import {
  ENEMIES,
  heroRange,
  ENEMY_KINDS,
  TICK_RATE,
  TILE,
  TOWERS,
  Tile,
  mixOf,
  type EnemyKind,
  type SimEvent,
  type Tower,
  type TowerKind,
} from '../sim/index.ts';
import { ENEMY_TEX, TOWER_TEX } from './assets.ts';
import { BASE_H, BASE_W, BEAM, BOARD_X, BOARD_Y, C, MIX_COLOR, MIX_TEXT, TILE_PX } from './theme.ts';
import type { Controller } from './controller.ts';

const STEP_MS = 1000 / TICK_RATE;
const MAX_STEPS_PER_FRAME = 12;
/** Sim units -> screen px. */
const U = TILE_PX / TILE;
const TOOL_KEYS: readonly TowerKind[] = ['beacon', 'ember', 'prism', 'lamp'];

export class GameScene extends Phaser.Scene {
  private ctl!: Controller;
  private acc = 0;
  private ground!: Phaser.GameObjects.Graphics;
  private tileFx!: Phaser.GameObjects.Graphics;
  private beams!: Phaser.GameObjects.Graphics;
  private bars!: Phaser.GameObjects.Graphics;
  private overlay!: Phaser.GameObjects.Graphics;
  private fogTex!: Phaser.Textures.CanvasTexture;
  private fogImg!: Phaser.GameObjects.Image;
  private towerSprites = new Map<number, Phaser.GameObjects.Image>();
  private enemySprites: (Phaser.GameObjects.Image | undefined)[] = [];
  private ghost!: Phaser.GameObjects.Image;
  private heroG!: Phaser.GameObjects.Graphics;
  private heroLevel!: Phaser.GameObjects.Text;
  private hoverTile: { x: number; y: number } | null = null;
  private lightVersion = '';
  private time0 = 0;

  constructor() {
    super('game');
  }

  init(data: { controller: Controller }): void {
    this.ctl = data.controller;
  }

  preload(): void {
    for (const t of Object.values(TOWER_TEX)) this.load.svg(t.key, t.url, { width: 128, height: 192 });
    const seen = new Set<string>();
    for (const e of Object.values(ENEMY_TEX)) {
      if (seen.has(e.key)) continue;
      seen.add(e.key);
      this.load.svg(e.key, e.url, { width: e.size * 2, height: e.size * 2 });
    }
    this.load.on('loaderror', (file: Phaser.Loader.File) => {
      console.error('Failed to load', file.key, file.src);
      this.ctl.toast(`Could not load art: ${file.key}`, 'error');
    });
  }

  create(): void {
    this.cameras.main.setBackgroundColor(C.fogDeep);
    this.ground = this.add.graphics().setDepth(0);
    this.tileFx = this.add.graphics().setDepth(1).setBlendMode(Phaser.BlendModes.ADD);
    this.overlay = this.add.graphics().setDepth(2);
    // Towers and creatures are y-sorted between depth 10 and 20.
    this.beams = this.add.graphics().setDepth(25).setBlendMode(Phaser.BlendModes.ADD);
    this.createFog();
    this.bars = this.add.graphics().setDepth(40);
    this.heroG = this.add.graphics();
    this.heroLevel = this.add
      .text(0, 0, '1', { fontFamily: 'Lilita One, Trebuchet MS, sans-serif', fontSize: '11px', color: '#1A1226' })
      .setOrigin(0.5);
    this.ghost = this.add.image(0, 0, TOWER_TEX.beacon.key).setDepth(45).setAlpha(0.6).setVisible(false);
    this.ghost.setDisplaySize(64, 96).setOrigin(0.5, 0.9);

    this.drawGround();
    this.setupInput();
    this.ctl.onReset(() => {
      this.resetView();
    });
  }

  private resetView(): void {
    for (const s of this.towerSprites.values()) s.destroy();
    this.towerSprites.clear();
    for (const s of this.enemySprites) s?.destroy();
    this.enemySprites = [];
    this.acc = 0;
    this.lightVersion = '';
    this.drawGround();
  }

  // ------------------------------------------------------------------ loop

  override update(_time: number, delta: number): void {
    const { sim, ui } = this.ctl;
    this.time0 += delta;
    const halted = (): boolean => sim.isOver || sim.phase === 'pick';
    const running = ui.started && !ui.paused && !halted();
    if (running) {
      this.acc += Math.min(delta, 250) * ui.speed;
      let steps = 0;
      while (this.acc >= STEP_MS && steps < MAX_STEPS_PER_FRAME) {
        sim.step();
        this.handleEvents(sim.drainEvents());
        this.acc -= STEP_MS;
        steps++;
        if (halted()) break; // wait for the player
      }
      if (steps === MAX_STEPS_PER_FRAME) this.acc = 0; // too slow: drop time rather than spiral
    } else {
      this.handleEvents(sim.drainEvents());
    }
    const alpha = running ? this.acc / STEP_MS : 1;
    this.syncTowers();
    this.drawLightAndFog();
    this.drawEnemies(alpha);
    this.drawBeams(alpha);
    this.drawHero(alpha);
    this.drawOverlay();
  }

  // ------------------------------------------------------------------ ground

  private drawGround(): void {
    const { map } = this.ctl.sim;
    const g = this.ground;
    g.clear();
    g.fillStyle(C.night, 1).fillRect(0, 0, BASE_W, BASE_H);
    for (let y = 0; y < map.height; y++) {
      for (let x = 0; x < map.width; x++) {
        const t = map.tiles[y * map.width + x];
        const px = BOARD_X + x * TILE_PX;
        const py = BOARD_Y + y * TILE_PX;
        if (t === Tile.Path) {
          g.fillStyle(C.pathEdge, 1).fillRect(px, py, TILE_PX, TILE_PX);
          g.fillStyle(C.pathLit, 1).fillRect(px + 3, py + 3, TILE_PX - 6, TILE_PX - 6);
          // Connect to neighbouring path tiles so the lane reads as one road.
          const n = (dx: number, dy: number): boolean => map.tiles[(y + dy) * map.width + x + dx] === Tile.Path && x + dx >= 0 && x + dx < map.width;
          if (n(1, 0)) g.fillRect(px + TILE_PX - 3, py + 3, 6, TILE_PX - 6);
          if (n(-1, 0)) g.fillRect(px - 3, py + 3, 6, TILE_PX - 6);
          if (y > 0 && n(0, -1)) g.fillRect(px + 3, py - 3, TILE_PX - 6, 6);
          if (y < map.height - 1 && n(0, 1)) g.fillRect(px + 3, py + TILE_PX - 3, TILE_PX - 6, 6);
        } else {
          g.fillStyle((x + y) % 2 === 0 ? C.grassMid : 0x56a33f, 1).fillRect(px, py, TILE_PX, TILE_PX);
          // Little tufts so the grass doesn't look flat.
          g.fillStyle(C.grassLit, 0.5);
          const h = (x * 73 + y * 151) % 40;
          g.fillCircle(px + 12 + h, py + 16 + (h % 23), 3).fillCircle(px + 40 - (h % 17), py + 44, 2.5);
          if (t === Tile.Rock) {
            g.fillStyle(C.ink, 0.25).fillEllipse(px + 32, py + 50, 44, 12);
            g.fillStyle(C.stone, 1).lineStyle(3, C.ink, 1);
            g.fillRoundedRect(px + 12, py + 18, 40, 32, 12).strokeRoundedRect(px + 12, py + 18, 40, 32, 12);
          }
        }
      }
    }
    // Spawn: a swirl of fog. Exit: the village gate.
    const sx = BOARD_X + (map.spawn % map.width) * TILE_PX + 32;
    const sy = BOARD_Y + Math.floor(map.spawn / map.width) * TILE_PX + 32;
    g.fillStyle(C.fogMid, 0.9).fillCircle(sx - 20, sy, 30);
    g.fillStyle(C.fogLight, 0.8).fillCircle(sx - 20, sy, 18);
    const ex = BOARD_X + (map.exit % map.width) * TILE_PX + 32;
    const ey = BOARD_Y + Math.floor(map.exit / map.width) * TILE_PX + 32;
    g.fillStyle(C.ink, 0.3).fillEllipse(ex + 4, ey + 28, 70, 14);
    g.fillStyle(C.plaster, 1).lineStyle(3, C.ink, 1);
    g.fillRect(ex - 22, ey - 12, 44, 38).strokeRect(ex - 22, ey - 12, 44, 38);
    g.fillStyle(C.roof, 1).fillTriangle(ex - 30, ey - 10, ex + 30, ey - 10, ex, ey - 40);
    g.strokeTriangle(ex - 30, ey - 10, ex + 30, ey - 10, ex, ey - 40);
    g.fillStyle(C.wood, 1).fillRect(ex - 8, ey + 4, 16, 22);
    g.fillStyle(C.lampGlow, 1).fillCircle(ex, ey - 18, 5);
  }

  // ------------------------------------------------------------------ fog & light

  private createFog(): void {
    const { width, height } = this.ctl.sim.map;
    // One pixel per tile plus a 1-tile border, scaled up with smoothing = soft fog edges.
    const tex = this.textures.createCanvas('fog', width + 2, height + 2);
    if (!tex) throw new Error('Could not create fog texture');
    tex.setFilter(Phaser.Textures.FilterMode.LINEAR);
    this.fogTex = tex;
    this.fogImg = this.add
      .image(BOARD_X - TILE_PX, BOARD_Y - TILE_PX, 'fog')
      .setOrigin(0, 0)
      .setDisplaySize((width + 2) * TILE_PX, (height + 2) * TILE_PX)
      .setDepth(30);
  }

  private drawLightAndFog(): void {
    const sim = this.ctl.sim;
    const { width, height } = sim.map;
    const deep = sim.deepFog;
    const key = `${sim.towers.length}:${sim.towers.map((t) => `${t.tx},${t.ty},${t.level}`).join('|')}:${deep}:${sim.boons.length}`;
    if (key !== this.lightVersion) {
      this.lightVersion = key;
      sim.ensureLight();
      const ctx = this.fogTex.getContext();
      const img = ctx.createImageData(width + 2, height + 2);
      const fogA = deep ? 245 : 222;
      const fr = (C.fogMid >> 16) & 255;
      const fgc = (C.fogMid >> 8) & 255;
      const fb = C.fogMid & 255;
      for (let y = 0; y < height + 2; y++) {
        for (let x = 0; x < width + 2; x++) {
          const o = (y * (width + 2) + x) * 4;
          const inside = x > 0 && y > 0 && x <= width && y <= height;
          const lit = inside && sim.isLit((y - 1) * width + (x - 1));
          img.data[o] = fr;
          img.data[o + 1] = fgc;
          img.data[o + 2] = fb;
          img.data[o + 3] = lit ? 0 : inside ? fogA : 255;
        }
      }
      ctx.putImageData(img, 0, 0);
      this.fogTex.refresh();
    }
    // Gentle breathing so the fog feels alive.
    this.fogImg.setAlpha(0.94 + Math.sin(this.time0 / 900) * 0.04);
  }

  // ------------------------------------------------------------------ towers

  private syncTowers(): void {
    const sim = this.ctl.sim;
    const alive = new Set<number>();
    for (const t of sim.towers) {
      alive.add(t.id);
      let s = this.towerSprites.get(t.id);
      if (!s) {
        s = this.add.image(0, 0, TOWER_TEX[t.kind].key).setOrigin(0.5, 0.9);
        const x = BOARD_X + t.tx * TILE_PX + 32;
        const y = BOARD_Y + t.ty * TILE_PX + 32 + 22;
        s.setPosition(x, y - 24).setDisplaySize(64, 96).setDepth(10 + y / 100);
        const sx = s.scaleX;
        const sy = s.scaleY;
        s.setScale(sx * 0.6, sy * 0.6);
        this.tweens.add({ targets: s, y, scaleX: sx, scaleY: sy, duration: 250, ease: 'Back.Out' });
        this.towerSprites.set(t.id, s);
        s.setData('level', 1);
      }
      if (s.getData('level') !== t.level) {
        s.setData('level', t.level);
        this.tweens.add({ targets: s, scaleX: s.scaleX * 1.1, scaleY: s.scaleY * 1.1, yoyo: true, duration: 120 });
        this.ring(BOARD_X + t.tx * TILE_PX + 32, BOARD_Y + t.ty * TILE_PX + 20, C.lampGlow);
      }
    }
    for (const [id, s] of this.towerSprites) {
      if (!alive.has(id)) {
        s.destroy();
        this.towerSprites.delete(id);
      }
    }
  }

  /** Screen position of a tower's lantern (beam origin). */
  private lanternPos(t: Tower): { x: number; y: number } {
    return { x: BOARD_X + t.tx * TILE_PX + 32, y: BOARD_Y + t.ty * TILE_PX + 32 + 22 - 60 };
  }

  // ------------------------------------------------------------------ enemies

  private drawEnemies(alpha: number): void {
    const sim = this.ctl.sim;
    const e = sim.enemies;
    const bars = this.bars;
    bars.clear();
    for (let s = 0; s < e.used; s++) {
      let sp = this.enemySprites[s];
      if (e.alive[s] !== 1) {
        if (sp?.visible) sp.setVisible(false);
        continue;
      }
      const kind = ENEMY_KINDS[e.kind[s] ?? 0] as EnemyKind;
      const tex = ENEMY_TEX[kind];
      if (!sp) {
        sp = this.add.image(0, 0, tex.key).setOrigin(0.5, 0.85);
        this.enemySprites[s] = sp;
      }
      if (sp.texture.key !== tex.key || sp.getData('uid') !== e.uid[s]) {
        sp.setTexture(tex.key).setDisplaySize(tex.size, tex.size);
        sp.setData('uid', e.uid[s]);
      }
      const x = BOARD_X + ((e.px[s] ?? 0) + ((e.x[s] ?? 0) - (e.px[s] ?? 0)) * alpha) * U;
      const y = BOARD_Y + ((e.py[s] ?? 0) + ((e.y[s] ?? 0) - (e.py[s] ?? 0)) * alpha) * U;
      // Small sideways offset per creature so crowds don't stack into one sprite.
      const uid = e.uid[s] ?? 0;
      const off = ((uid * 37) % 15) - 7;
      const bob = Math.sin(this.time0 / 120 + uid) * 1.5;
      sp.setVisible(true).setPosition(x + off, y + 14 + off * 0.5 + bob).setDepth(10 + (y + 14) / 100);
      const def = ENEMIES[kind];
      if (def.hidden) sp.setAlpha(e.seen[s] === 1 ? 1 : 0.28);
      else sp.setAlpha(1);
      if ((e.hitTicks[s] ?? 0) > 0) sp.setTint(0xffffff).setTintMode(Phaser.TintModes.ADD);
      else if ((e.slowTicks[s] ?? 0) > 0) sp.setTint(0x9fd8ff).setTintMode(Phaser.TintModes.MULTIPLY);
      else sp.clearTint();

      // Health bar (only once damaged).
      const hp = e.hp[s] ?? 0;
      const max = e.maxHp[s] ?? 1;
      if (hp < max && e.seen[s] === 1) {
        const w = def.boss ? 64 : 32;
        const bx = x + off - w / 2;
        const by = y + off * 0.5 - tex.size * 0.75;
        bars.fillStyle(C.ink, 0.85).fillRect(bx - 1, by - 1, w + 2, 7);
        bars.fillStyle(hp / max > 0.35 ? C.go : C.danger, 1).fillRect(bx, by, Math.max(1, (w * hp) / max), 5);
      }
    }
  }

  private drawBeams(alpha: number): void {
    const sim = this.ctl.sim;
    const e = sim.enemies;
    const g = this.beams;
    const fx = this.tileFx;
    g.clear();
    fx.clear();
    // Coloured light on the tiles beams cross; mixes glow stronger.
    const { width } = sim.map;
    for (let i = 0; i < sim.beamMask.length; i++) {
      const m = sim.beamMask[i] ?? 0;
      if (m === 0) continue;
      const mix = mixOf(m);
      const color = mix === 'none' ? BEAM[m as 1 | 2 | 4].glow : MIX_COLOR[mix];
      const px = BOARD_X + (i % width) * TILE_PX;
      const py = BOARD_Y + Math.floor(i / width) * TILE_PX;
      fx.fillStyle(color, mix === 'none' ? 0.16 : 0.45).fillRect(px + 2, py + 2, TILE_PX - 4, TILE_PX - 4);
    }
    if (sim.phase !== 'wave' && e.aliveCount === 0) return;
    const flicker = 0.85 + Math.sin(this.time0 / 40) * 0.15;
    for (const t of sim.towers) {
      if (t.target < 0 || e.alive[t.target] !== 1) continue;
      const color = TOWERS[t.kind].color;
      if (color === null) continue;
      const b = BEAM[color];
      const from = this.lanternPos(t);
      const s = t.target;
      const tx = BOARD_X + ((e.px[s] ?? 0) + ((e.x[s] ?? 0) - (e.px[s] ?? 0)) * alpha) * U;
      const ty = BOARD_Y + ((e.py[s] ?? 0) + ((e.y[s] ?? 0) - (e.py[s] ?? 0)) * alpha) * U;
      g.lineStyle(20, b.glow, 0.4 * flicker).lineBetween(from.x, from.y, tx, ty);
      g.lineStyle(6, b.core, 1).lineBetween(from.x, from.y, tx, ty);
      g.fillStyle(b.core, 0.9).fillCircle(tx, ty, 7 * flicker);
      g.fillStyle(0xffffff, 0.9).fillCircle(from.x, from.y, 5);
    }
  }

  // ------------------------------------------------------------------ hero

  private heroScreen(alpha: number): { x: number; y: number } {
    const h = this.ctl.sim.hero;
    return { x: BOARD_X + (h.px + (h.x - h.px) * alpha) * U, y: BOARD_Y + (h.py + (h.y - h.py) * alpha) * U };
  }

  /** Placeholder hero: a hooded figure in its House colour with a lantern, drawn with shapes. */
  private drawHero(alpha: number): void {
    const sim = this.ctl.sim;
    const h = sim.hero;
    const g = this.heroG;
    g.clear();
    const cloak = Phaser.Display.Color.HexStringToColor(h.def.cssColor).color;
    if (h.downedTicks > 0) {
      // Downed: a ghost at the gate with the respawn countdown.
      const hx = BOARD_X + h.x * U;
      const hy = BOARD_Y + h.y * U;
      g.setDepth(10 + hy / 100);
      g.fillStyle(cloak, 0.25).fillCircle(hx, hy, 18);
      g.lineStyle(3, C.textLight, 0.6).beginPath().arc(hx, hy, 22, -Math.PI / 2, -Math.PI / 2 + (Math.PI * 2 * (h.downedTicks % 20)) / 20).strokePath();
      return;
    }
    const { x, y } = this.heroScreen(alpha);
    const w = sim.map.width;
    const destX = BOARD_X + ((h.dest % w) * TILE + TILE / 2) * U;
    const destY = BOARD_Y + (Math.floor(h.dest / w) * TILE + TILE / 2) * U;
    const moving = h.x !== h.px || h.y !== h.py;
    const bob = moving ? Math.abs(Math.sin(this.time0 / 90)) * 4 : Math.sin(this.time0 / 400) * 1.5;
    const lunge = h.swing > 0 ? 3 : 0;
    const by = y + 18 - bob;
    g.setDepth(10 + (y + 18) / 100);
    if (this.ctl.ui.heroMode || this.ctl.ui.aimMode) {
      g.lineStyle(3, C.lampCore, 0.9).strokeCircle(x, y + 14, 26);
      g.lineStyle(2, C.lampCore, 0.35).strokeCircle(x, y, heroRange(sim, h) * U);
    }
    g.fillStyle(C.ink, 0.3).fillEllipse(x, y + 20, 34, 10);
    // Cloak in the House colour, hood, face.
    g.fillStyle(cloak, 1).lineStyle(3, C.ink, 1);
    g.fillTriangle(x - 16, by, x + 16, by, x + lunge, by - 40).strokeTriangle(x - 16, by, x + 16, by, x + lunge, by - 40);
    g.fillStyle(0x2f3d7a, 1).fillCircle(x + lunge, by - 38, 11).strokeCircle(x + lunge, by - 38, 11);
    g.fillStyle(C.plaster, 1).fillCircle(x + 2 + lunge, by - 37, 6);
    g.fillStyle(C.ink, 1).fillCircle(x + 4 + lunge, by - 38, 1.5);
    // Weapon: spear for melee, lantern-staff for ranged.
    g.lineStyle(3, C.wood, 1).lineBetween(x + 14, by + 2, x + 18 + lunge * 2, by - 46);
    const flick = 0.8 + Math.sin(this.time0 / 50) * 0.2;
    g.fillStyle(cloak, 0.35 * flick).fillCircle(x + 18, by - 46, 16);
    g.fillStyle(C.lampCore, 1).lineStyle(2, C.ink, 1).fillRect(x + 13, by - 52, 10, 11).strokeRect(x + 13, by - 52, 10, 11);
    // HP bar and level pip.
    const frac = h.maxHp > 0 ? h.hp / h.maxHp : 0;
    g.fillStyle(C.ink, 0.85).fillRect(x - 21, by - 62, 42, 7);
    g.fillStyle(frac > 0.35 ? C.go : C.danger, 1).fillRect(x - 20, by - 61, 40 * frac, 5);
    g.fillStyle(C.lampGlow, 1).lineStyle(2, C.ink, 1).fillCircle(x - 26, by - 58, 7).strokeCircle(x - 26, by - 58, 7);
    // Destination marker.
    if (h.dest !== h.waypoint || moving) g.lineStyle(2, C.lampCore, 0.7).strokeCircle(destX, destY, 10 + Math.sin(this.time0 / 120) * 2);
    // Hits this tick: a flash of House light on each creature struck.
    const e = sim.enemies;
    if (h.swing > 0) {
      for (const s of h.hitSlots) {
        if (e.alive[s] !== 1) continue;
        const tx = BOARD_X + ((e.px[s] ?? 0) + ((e.x[s] ?? 0) - (e.px[s] ?? 0)) * alpha) * U;
        const ty = BOARD_Y + ((e.py[s] ?? 0) + ((e.y[s] ?? 0) - (e.py[s] ?? 0)) * alpha) * U;
        if (!h.def.melee) {
          this.beams.lineStyle(6, cloak, 0.5).lineBetween(x + 18, by - 46, tx, ty);
          this.beams.lineStyle(2, C.lampCore, 0.95).lineBetween(x + 18, by - 46, tx, ty);
        }
        this.beams.fillStyle(cloak, 0.8).fillCircle(tx, ty, 9);
      }
    }
    for (const s of h.blocking) {
      if (e.alive[s] !== 1) continue;
      g.lineStyle(2, C.textLight, 0.6).strokeCircle(BOARD_X + (e.x[s] ?? 0) * U, BOARD_Y + (e.y[s] ?? 0) * U, 16);
    }
    // Village lantern shot.
    const lt = sim.lanternTarget;
    if (lt >= 0 && e.alive[lt] === 1) {
      const gx = BOARD_X + ((sim.map.exit % w) * TILE + TILE / 2) * U;
      const gy = BOARD_Y + (Math.floor(sim.map.exit / w) * TILE + TILE / 2) * U - 18;
      this.beams.lineStyle(4, C.lampGlow, 0.8).lineBetween(gx, gy, BOARD_X + (e.x[lt] ?? 0) * U, BOARD_Y + (e.y[lt] ?? 0) * U);
    }
    // Level text.
    this.heroLevel.setText(String(h.level)).setPosition(x - 26, by - 58).setDepth(g.depth + 0.001);
  }

  // ------------------------------------------------------------------ overlay (ghost, range)

  private drawOverlay(): void {
    const sim = this.ctl.sim;
    const { ui } = this.ctl;
    const o = this.overlay;
    o.clear();
    this.ghost.setVisible(false);
    const showRange = (cx: number, cy: number, range: number, light: number, ok: boolean): void => {
      o.fillStyle(ok ? C.lampGlow : C.danger, 0.1).fillCircle(cx, cy, light * U);
      o.lineStyle(2, ok ? C.lampCore : C.danger, 0.8).strokeCircle(cx, cy, range * U);
    };
    if (ui.tool && this.hoverTile) {
      const { x, y } = this.hoverTile;
      const ok = sim.canBuildOn(x, y);
      const cx = BOARD_X + x * TILE_PX + 32;
      const cy = BOARD_Y + y * TILE_PX + 32;
      const def = TOWERS[ui.tool];
      const fake: Tower = { id: -1, kind: ui.tool, tx: x, ty: y, level: 1, targeting: 'first', target: -1, invested: 0 };
      showRange(cx, cy, sim.towerRange(fake), sim.lightRadius(fake), ok);
      o.lineStyle(3, ok ? C.lampCore : C.danger, 1).strokeRect(cx - 32, cy - 32, 64, 64);
      this.ghost.setTexture(TOWER_TEX[def.kind].key).setDisplaySize(64, 96).setPosition(cx, cy + 22).setVisible(true);
      if (ok) this.ghost.clearTint();
      else this.ghost.setTint(C.danger).setTintMode(Phaser.TintModes.MULTIPLY);
    }
    if (ui.selected !== null) {
      const t = sim.tower(ui.selected);
      if (!t) ui.selected = null;
      else {
        const cx = BOARD_X + t.tx * TILE_PX + 32;
        const cy = BOARD_Y + t.ty * TILE_PX + 32;
        showRange(cx, cy, sim.towerRange(t), sim.lightRadius(t), true);
        o.lineStyle(3, C.lampCore, 1).strokeRoundedRect(cx - 32, cy - 32, 64, 64, 8);
      }
    }
  }

  // ------------------------------------------------------------------ input

  private tileAt(px: number, py: number): { x: number; y: number } | null {
    const { width, height } = this.ctl.sim.map;
    const x = Math.floor((px - BOARD_X) / TILE_PX);
    const y = Math.floor((py - BOARD_Y) / TILE_PX);
    if (x < 0 || y < 0 || x >= width || y >= height) return null;
    return { x, y };
  }

  private setupInput(): void {
    this.input.mouse?.disableContextMenu();
    this.input.on('pointermove', (p: Phaser.Input.Pointer) => {
      this.hoverTile = this.tileAt(p.x, p.y);
    });
    this.input.on('pointerdown', (p: Phaser.Input.Pointer) => {
      const { ui, sim } = this.ctl;
      if (!ui.started) return;
      const tile = this.tileAt(p.x, p.y);
      this.hoverTile = tile;
      if (p.rightButtonDown()) {
        // Right-click cancels a tool, otherwise sends the hero.
        if (ui.tool || ui.selected !== null || ui.aimMode) {
          ui.tool = null;
          ui.selected = null;
          ui.aimMode = false;
        } else if (tile) this.ctl.act({ type: 'moveHero', x: tile.x, y: tile.y });
        return;
      }
      if (!tile) {
        ui.selected = null;
        ui.heroMode = false;
        return;
      }
      if (ui.aimMode) {
        this.ctl.act({ type: 'heroAbility', x: tile.x, y: tile.y });
        ui.aimMode = false;
        return;
      }
      if (ui.heroMode) {
        this.ctl.act({ type: 'moveHero', x: tile.x, y: tile.y });
        ui.heroMode = false;
        return;
      }
      const hs = this.heroScreen(1);
      if (!ui.tool && Math.abs(p.x - hs.x) < 22 && p.y > hs.y - 40 && p.y < hs.y + 24) {
        this.ctl.toggleHeroMode();
        return;
      }
      const id = sim.towerAt[tile.y * sim.map.width + tile.x] ?? -1;
      if (ui.tool) {
        if (id >= 0) {
          ui.tool = null;
          ui.selected = id;
          return;
        }
        const res = this.ctl.act({ type: 'build', kind: ui.tool, x: tile.x, y: tile.y });
        if (res.ok && !p.event.shiftKey && sim.gold < sim.buildCost(ui.tool)) ui.tool = null;
        return;
      }
      ui.selected = id >= 0 ? id : null;
    });

    const kb = this.input.keyboard;
    if (!kb) return;
    kb.on('keydown', (ev: KeyboardEvent) => {
      const { ui, sim } = this.ctl;
      if (!ui.started) return;
      const n = Number(ev.key);
      if (n >= 1 && n <= TOOL_KEYS.length) {
        this.ctl.selectTool(TOOL_KEYS[n - 1] ?? null);
        return;
      }
      switch (ev.key.toLowerCase()) {
        case 'escape':
          ui.tool = null;
          ui.selected = null;
          ui.heroMode = false;
          ui.aimMode = false;
          break;
        case 'h':
          this.ctl.toggleHeroMode();
          break;
        case 'q':
          this.ctl.useAbility();
          break;
        case ' ':
          ev.preventDefault();
          this.ctl.act({ type: 'callWave' });
          break;
        case 'p':
          this.ctl.togglePause();
          break;
        case 'f':
          this.ctl.cycleSpeed();
          break;
        case 'k':
          this.ctl.act({ type: 'hireKeeper' });
          break;
        case 'u':
          if (ui.selected !== null) this.ctl.act({ type: 'upgrade', towerId: ui.selected });
          break;
        case 's':
          if (ui.selected !== null) this.ctl.act({ type: 'sell', towerId: ui.selected });
          break;
        case 't': {
          const t = ui.selected !== null ? sim.tower(ui.selected) : undefined;
          if (t) {
            const modes = ['first', 'last', 'strong'] as const;
            this.ctl.act({ type: 'setTargeting', towerId: t.id, mode: modes[(modes.indexOf(t.targeting) + 1) % modes.length] ?? 'first' });
          }
          break;
        }
        default:
          break;
      }
    });
  }

  // ------------------------------------------------------------------ juice

  private handleEvents(events: SimEvent[]): void {
    let mixShown = 0;
    for (const ev of events) {
      switch (ev.type) {
        case 'kill':
          this.floatText(BOARD_X + ev.x * U, BOARD_Y + ev.y * U - 20, `+${ev.gold}`, '#FFD35C');
          this.puff(BOARD_X + ev.x * U, BOARD_Y + ev.y * U, ENEMIES[ev.kind].boss ? 26 : 10);
          if (ENEMIES[ev.kind].boss) this.cameras.main.shake(180, 0.006);
          break;
        case 'leak':
          this.cameras.main.flash(150, 255, 60, 60, false);
          if (ev.lives >= 5) this.cameras.main.shake(200, 0.008);
          break;
        case 'burst':
          this.ring(BOARD_X + ev.x * U, BOARD_Y + ev.y * U, MIX_COLOR.amber, 96);
          break;
        case 'mix':
          if (mixShown++ < 2 && ev.mix !== 'none') {
            this.ring(BOARD_X + ev.x * U, BOARD_Y + ev.y * U, MIX_COLOR[ev.mix], 40);
            if (!this.seenMixes.has(ev.mix)) {
              this.seenMixes.add(ev.mix);
              this.ctl.toast(`New combo! ${MIX_TEXT[ev.mix]}`, 'info');
            }
          }
          break;
        case 'stagger':
          this.floatText(BOARD_X + ev.x * U, BOARD_Y + ev.y * U - 60, 'STAGGER', '#FFFFFF');
          break;
        case 'boss':
          this.ctl.toast(`${ENEMIES[ev.kind].name} approaches!`, 'error');
          break;
        case 'heroDowned':
          this.ctl.toast(`${this.ctl.sim.hero.def.name} is down! Back in ${Math.ceil(ev.ticks / TICK_RATE)} s`, 'error');
          break;
        case 'heroBack':
          this.ctl.toast(`${this.ctl.sim.hero.def.name} is back at the gate`, 'info');
          break;
        case 'heroLevel': {
          const hs = this.heroScreen(1);
          this.floatText(hs.x, hs.y - 70, `Level ${ev.level}!`, '#FFE27A');
          break;
        }
        case 'heroActive':
          this.ring(BOARD_X + ev.x * U, BOARD_Y + ev.y * U, C.lampCore, 110);
          break;
        case 'lanternShot':
        case 'waveStart':
        case 'waveEnd':
        case 'pickReady':
        case 'won':
        case 'lost':
          break;
      }
    }
  }

  private seenMixes = new Set<string>();

  private floatText(x: number, y: number, text: string, color: string): void {
    const t = this.add
      .text(x, y, text, { fontFamily: 'Lilita One, Trebuchet MS, sans-serif', fontSize: '18px', color, stroke: '#1A1226', strokeThickness: 4 })
      .setOrigin(0.5)
      .setDepth(50);
    this.tweens.add({ targets: t, y: y - 24, alpha: 0, duration: 600, onComplete: () => {
        t.destroy();
      } });
  }

  private ring(x: number, y: number, color: number, radius = 48): void {
    const c = this.add.circle(x, y, 8, color, 0).setStrokeStyle(4, color, 1).setDepth(26).setBlendMode(Phaser.BlendModes.ADD);
    this.tweens.add({ targets: c, radius, alpha: 0, duration: 350, onComplete: () => {
        c.destroy();
      } });
  }

  private puff(x: number, y: number, n: number): void {
    for (let i = 0; i < n; i++) {
      const a = (i / n) * Math.PI * 2;
      const p = this.add.circle(x, y, 4, i % 2 ? C.lampGlow : C.fogGlow, 1).setDepth(26).setBlendMode(Phaser.BlendModes.ADD);
      this.tweens.add({ targets: p, x: x + Math.cos(a) * 28, y: y + Math.sin(a) * 28 - 10, alpha: 0, scale: 0.3, duration: 380, onComplete: () => {
        p.destroy();
      } });
    }
  }
}
