/** Light colours are bits so a tile can hold a mix as a 3-bit mask. */
export const Light = {
  Gold: 1,
  Red: 2,
  Blue: 4,
} as const;
export type LightColor = (typeof Light)[keyof typeof Light];
export const ALL_LIGHTS: readonly LightColor[] = [Light.Gold, Light.Red, Light.Blue];

/** A mix is what an enemy standing on a multi-coloured tile suffers. Strongest mix wins. */
export type Mix = 'none' | 'violet' | 'amber' | 'green' | 'white';

export function mixOf(mask: number): Mix {
  switch (mask & 7) {
    case Light.Red | Light.Blue:
      return 'violet'; // slow + damage over time
    case Light.Red | Light.Gold:
      return 'amber'; // kindled: bursts into flame on death
    case Light.Blue | Light.Gold:
      return 'green'; // armour shred
    case 7:
      return 'white'; // bonus damage, reveals Veilers, staggers bosses
    default:
      return 'none';
  }
}

export const LIGHT_NAMES: Record<LightColor, string> = {
  [Light.Gold]: 'Gold',
  [Light.Red]: 'Red',
  [Light.Blue]: 'Blue',
};
