/* Plays the game with a sensible active player and prints the pacing: node tools/simulate.js
   Try other values: node tools/simulate.js paybackStep=1.5 payback=15,40,100,200,300,400,300,300 */
require('../config.js');
for (const a of process.argv.slice(2)) { const [k, v] = a.split('='); CFG.TUNE[k] = v.includes(',') ? v.split(',').map(Number) : +v; }
require('../game.js');
let seed = 7; const rng = () => (seed = (seed * 16807) % 2147483647) / 2147483647;
const g = new GAME.Game(null, rng), dt = 0.5;
let last = 0, start = 0, worst = 0, buys = 0, tapDebt = 0;
const f = s => s < 90 ? s.toFixed(0) + 's' : s < 5400 ? (s / 60).toFixed(1) + ' min' : (s / 3600).toFixed(2) + ' h';
for (let t = 0; t < 3600 * 200; t += dt) {
  g.tick(dt);
  const tapsPerSec = t < 600 ? 3 : 0.5; // busy at first, then relaxed
  tapDebt += tapsPerSec * dt; while (tapDebt >= 1) { tapDebt--; g.tap(); }
  const b = g.best(false);
  if (b && b.cost <= g.s.cash) g.take(b);
  for (const e of g.drain()) {
    if (e.type === 'buy' || e.type === 'node') { worst = Math.max(worst, t - last); last = t; buys++; }
    if (e.type === 'stage' || e.type === 'ready') {
      const s = e.type === 'ready' ? 8 : e.stage;
      console.log(`${CFG.STAGES[s - 1].name.padEnd(15)} done at ${f(t).padEnd(9)} took ${f(t - start).padEnd(9)} longest wait ${f(worst).padEnd(8)} ${buys} buys, nodes left ${CFG.NODES.filter(n => n.s === s - 1 && !g.s.nodes[n.id]).length}`);
      start = t; worst = 0; buys = 0;
      if (s === 8) { console.log('makers', g.s.owned.join(' ')); process.exit(); }
    }
  }
}
console.log('did not finish; stage', g.s.stage, 'income', g.income.toExponential(2), g.s.owned.join(' ')); process.exit(1);
