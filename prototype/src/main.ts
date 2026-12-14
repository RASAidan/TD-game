/**
 * Entry point: sets up the fixed 1280x720 stage (scaled to fit the window), the Phaser game,
 * the DOM HUD and a crash screen so errors are visible instead of a silent black page.
 */
import Phaser from 'phaser';
import { Controller } from './view/controller.ts';
import { GameScene } from './view/GameScene.ts';
import { Hud } from './view/hud.ts';
import { BASE_H, BASE_W } from './view/theme.ts';

function showFatal(err: unknown): void {
  const box = document.getElementById('fatal');
  if (!box) return;
  const msg = err instanceof Error ? `${err.name}: ${err.message}\n\n${err.stack ?? ''}` : String(err);
  box.textContent = `Lanternfall hit an error and stopped.\n\n${msg}`;
  box.classList.remove('hidden');
}

window.addEventListener('error', (e) => {
  showFatal(e.error ?? e.message);
});
window.addEventListener('unhandledrejection', (e) => {
  showFatal(e.reason);
});

function boot(): void {
  const stage = document.getElementById('stage');
  const mount = document.getElementById('game');
  if (!stage || !mount) throw new Error('Missing #stage or #game element');

  const controller = new Controller();
  const hud = new Hud(stage, controller);

  const game = new Phaser.Game({
    type: Phaser.AUTO,
    width: BASE_W,
    height: BASE_H,
    parent: mount,
    backgroundColor: '#0E1630',
    scale: { mode: Phaser.Scale.NONE },
    render: { antialias: true },
    banner: false,
  });
  game.scene.add('game', GameScene, true, { controller });
  game.events.on(Phaser.Core.Events.POST_STEP, () => {
    hud.update();
  });

  // Scale the whole stage (canvas + HUD) to fit the window, keeping 16:9.
  const fit = (): void => {
    const s = Math.min(window.innerWidth / BASE_W, window.innerHeight / BASE_H);
    stage.style.transform = `translate(-50%, -50%) scale(${s})`;
    game.scale.updateBounds();
  };
  window.addEventListener('resize', fit);
  fit();

  document.addEventListener('visibilitychange', () => {
    if (document.hidden && controller.ui.started && !controller.sim.isOver) controller.ui.paused = true;
  });

  // Handy for debugging in the browser console.
  (window as unknown as { lanternfall: Controller }).lanternfall = controller;
}

try {
  boot();
} catch (err) {
  showFatal(err);
  throw err;
}
