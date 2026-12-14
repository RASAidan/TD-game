/**
 * Placeholder art from design/assets (SVG), bundled as text and turned into base64 data URIs.
 * Phaser's loader decodes data URIs with atob, so plain URL-encoded SVG data URIs fail.
 * Bundling also means the game works from a single file with no asset server.
 */
import type { EnemyKind, TowerKind } from '../sim/index.ts';

function svgUri(svg: string): string {
  const bytes = new TextEncoder().encode(svg);
  let bin = '';
  for (const b of bytes) bin += String.fromCharCode(b);
  return `data:image/svg+xml;base64,${btoa(bin)}`;
}
import beaconSvg from '../assets/tower_beacon_l1.svg?raw';
import flareSvg from '../assets/tower_flare_l1.svg?raw';
import prismSvg from '../assets/tower_prism_l1.svg?raw';
import bellowsSvg from '../assets/tower_bellows_l1.svg?raw';
import mistlingSvg from '../assets/creature_mistling.svg?raw';
import skitterSvg from '../assets/creature_skitter.svg?raw';
import shellbackSvg from '../assets/creature_shellback.svg?raw';
import twinnieSvg from '../assets/creature_twinnie.svg?raw';
import veilerSvg from '../assets/creature_veiler.svg?raw';
import cragmawSvg from '../assets/creature_cragmaw.svg?raw';
import iconGoldSvg from '../assets/icon_gold.svg?raw';
import iconLifeSvg from '../assets/icon_life.svg?raw';
import iconOilSvg from '../assets/icon_oil.svg?raw';
import pipSvg from '../assets/mascot_pip.svg?raw';

const [beacon, flare, prism, bellows, mistling, skitter, shellback, twinnie, veiler, cragmaw, iconGold, iconLife, iconOil, pip] = [beaconSvg, flareSvg, prismSvg, bellowsSvg, mistlingSvg, skitterSvg, shellbackSvg, twinnieSvg, veilerSvg, cragmawSvg, iconGoldSvg, iconLifeSvg, iconOilSvg, pipSvg].map(svgUri) as [string, string, string, string, string, string, string, string, string, string, string, string, string, string];

export const TOWER_TEX: Readonly<Record<TowerKind, { key: string; url: string }>> = {
  beacon: { key: 'tower-beacon', url: beacon },
  ember: { key: 'tower-ember', url: flare },
  prism: { key: 'tower-prism', url: prism },
  lamp: { key: 'tower-lamp', url: bellows },
};

/** Texture and on-screen size (px) per creature. Twinlets and Hollowbeasts reuse art at another size. */
export const ENEMY_TEX: Readonly<Record<EnemyKind, { key: string; url: string; size: number }>> = {
  mistling: { key: 'cr-mistling', url: mistling, size: 44 },
  skitter: { key: 'cr-skitter', url: skitter, size: 44 },
  shellback: { key: 'cr-shellback', url: shellback, size: 60 },
  twinnie: { key: 'cr-twinnie', url: twinnie, size: 48 },
  twinlet: { key: 'cr-twinnie', url: twinnie, size: 32 },
  veiler: { key: 'cr-veiler', url: veiler, size: 44 },
  hollowbeast: { key: 'cr-hollowbeast', url: cragmaw, size: 104 },
  cragmaw: { key: 'cr-cragmaw', url: cragmaw, size: 168 },
};

export const ICONS = { gold: iconGold, life: iconLife, oil: iconOil, pip } as const;
