/**
 * Visual constants from design/design-tokens.json (Lanternfall design hand-off, Dec 2026).
 * Colours are numbers for Phaser and strings for CSS.
 */
import { Light, type LightColor, type Mix } from '../sim/index.ts';

export const BASE_W = 1280;
export const BASE_H = 720;
export const TILE_PX = 64;
export const BOARD_X = 64;
export const BOARD_Y = 64;

export const C = {
  fogDeep: 0x0e1630,
  fogMid: 0x1f2d57,
  fogLight: 0x3b4f8a,
  fogMist: 0x6e86c4,
  fogGlow: 0xbfd4ff,
  lampCore: 0xfff4c7,
  lampGlow: 0xffd35c,
  lampAmber: 0xffa62b,
  lampEmber: 0xe86a1f,
  grassLit: 0x7cc44e,
  grassMid: 0x4e9a3a,
  pathLit: 0xe2b77a,
  pathEdge: 0xb98852,
  stone: 0xc9c1b4,
  wood: 0x8a5a34,
  roof: 0xc2452d,
  plaster: 0xf4e6c8,
  ink: 0x1a1226,
  night: 0x22284a,
  danger: 0xff4d4d,
  go: 0x5bc83a,
  textLight: 0xfff8e6,
} as const;

/** Beam colours: a bright core and a softer glow (art-direction.md section 4). */
export const BEAM: Readonly<Record<LightColor, { core: number; glow: number; css: string }>> = {
  [Light.Gold]: { core: 0xffe27a, glow: 0xf2b630, css: '#F2B630' },
  [Light.Red]: { core: 0xff8a5c, glow: 0xe0432f, css: '#E0432F' },
  [Light.Blue]: { core: 0x8fd3ff, glow: 0x2f8fe0, css: '#2F8FE0' },
};

export const MIX_COLOR: Readonly<Record<Exclude<Mix, 'none'>, number>> = {
  amber: 0xff9f1c,
  violet: 0xb84dff,
  green: 0x7be05a,
  white: 0xffffff,
};

export const MIX_TEXT: Readonly<Record<Exclude<Mix, 'none'>, string>> = {
  violet: 'Violet: slow + burn',
  amber: 'Amber: bursts on death',
  green: 'Green: breaks armour',
  white: 'White: reveal + stagger',
};

export const hex = (n: number): string => `#${n.toString(16).padStart(6, '0')}`;

export const tileToPx = (t: number): number => t * TILE_PX;
