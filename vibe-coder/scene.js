/* Draws the eight places. Knows nothing about the rules: it is handed counts and draws them.
   Units: the picture is 100 tall, x runs left and right from 0 in the middle, y runs 0 (top) to 100. */
(function () {
  const TAU = Math.PI * 2;
  const rand = seed => () => (seed = (seed * 16807) % 2147483647) / 2147483647;
  const clamp = (v, a, b) => Math.max(a, Math.min(b, v));
  let c, W = 0, H = 0, X = 50;            // X = half width in units

  const box = (x, y, w, h, f) => { c.fillStyle = f; c.fillRect(x, y, w, h); };
  const round = (x, y, w, h, r, f) => { c.fillStyle = f; c.beginPath(); c.roundRect(x, y, w, h, r); c.fill(); };
  const disc = (x, y, r, f) => { c.fillStyle = f; c.beginPath(); c.arc(x, y, r, 0, TAU); c.fill(); };
  const oval = (x, y, a, b, f, rot = 0) => { c.fillStyle = f; c.beginPath(); c.ellipse(x, y, a, b, rot, 0, TAU); c.fill(); };
  const poly = (pts, f) => { c.fillStyle = f; c.beginPath(); pts.forEach((p, i) => i ? c.lineTo(...p) : c.moveTo(...p)); c.closePath(); c.fill(); };
  const line = (pts, s, w) => { c.strokeStyle = s; c.lineWidth = w; c.beginPath(); pts.forEach((p, i) => i ? c.lineTo(...p) : c.moveTo(...p)); c.stroke(); };
  const sky = (a, b, y0 = 0, y1 = 100) => { const g = c.createLinearGradient(0, y0, 0, y1); g.addColorStop(0, a); g.addColorStop(1, b); box(-X - 1, -1, 2 * X + 2, 102, g); };
  const halo = (x, y, r, rgb, a) => { const g = c.createRadialGradient(x, y, 0, x, y, r); g.addColorStop(0, `rgba(${rgb},${a})`); g.addColorStop(1, `rgba(${rgb},0)`); c.fillStyle = g; c.fillRect(x - r, y - r, 2 * r, 2 * r); };

  /* The AI itself. It keeps the same two eyes and mouth in every place. */
  function face(x, y, r, col, t, mood, look = 0) {
    const blink = (t % 4.3) < 0.13 ? 0.12 : 1, ex = r * 0.42, dx = look * r * 0.12;
    c.fillStyle = col;
    const eyeH = mood === 'stern' ? 0.17 : 0.27;
    for (const s of [-1, 1]) { c.beginPath(); c.ellipse(x + s * ex + dx, y - r * 0.12, r * 0.14, r * eyeH * blink, 0, 0, TAU); c.fill(); }
    c.strokeStyle = col; c.lineWidth = r * 0.12; c.lineCap = 'round'; c.beginPath();
    if (mood === 'flat' || mood === 'stern') { c.moveTo(x - r * 0.3 + dx, y + r * 0.42); c.lineTo(x + r * 0.3 + dx, y + r * 0.42); }
    else if (mood === 'oh') { c.ellipse(x + dx, y + r * 0.42, r * 0.12, r * 0.15, 0, 0, TAU); }
    else c.arc(x + dx, y + r * 0.18, r * 0.34, 0.25, Math.PI - 0.25);
    c.stroke(); c.lineCap = 'butt';
  }

  function crt(x, y, s, t, info, typed) {
    // body, lit from the left
    round(x - 17 * s, y - 15 * s, 34 * s, 27 * s, 2.6 * s, '#d9cdb4');
    c.save(); c.beginPath(); c.roundRect(x - 17 * s, y - 15 * s, 34 * s, 27 * s, 2.6 * s); c.clip();
    poly([[x + 17 * s, y - 15 * s], [x + 17 * s, y + 12 * s], [x - 17 * s, y + 12 * s], [x - 12 * s, y + 8.5 * s], [x + 13 * s, y + 8.5 * s], [x + 13 * s, y - 15 * s]], '#a8987c');
    c.restore();
    round(x - 14 * s, y - 12 * s, 26.5 * s, 19.5 * s, 2.4 * s, '#3b352b');
    round(x - 13 * s, y - 11 * s, 24.5 * s, 17.5 * s, 3 * s, '#0b2a24');
    halo(x - 1 * s, y - 2 * s, 14 * s, '88,255,190', 0.2);
    const col = '#7dffc4';
    face(x - 0.8 * s, y - 4.6 * s, 6 * s, col, t, info.mood, Math.sin(t * 0.6));
    if (typed) { c.fillStyle = col; c.font = `${2.5 * s}px VT323, monospace`; c.textAlign = 'left'; c.fillText('>' + typed.slice(-20) + ((t * 2) % 2 < 1 ? '_' : ''), x - 11 * s, y + 4.6 * s); }
    c.globalAlpha = 0.1; for (let k = 0; k < 9; k++) box(x - 13 * s, y - 10.5 * s + k * 2 * s, 24.5 * s, 0.7 * s, '#000'); c.globalAlpha = 1;
    disc(x + 10.5 * s, y + 9.8 * s, 0.7 * s, '#ff6a4d');
    box(x - 12 * s, y + 9.5 * s, 7 * s, 0.6 * s, '#8c7d63');
    poly([[x - 7 * s, y + 12 * s], [x + 7 * s, y + 12 * s], [x + 9 * s, y + 15 * s], [x - 9 * s, y + 15 * s]], '#8c7d63');
  }

  const scenes = [
    /* 1. One old monitor */
    { dot: [0, 58], draw(t, n) {
      sky('#0d3b38', '#18554d');
      halo(-2, 55, 62, '105,255,195', 0.2);
      // rain-lit wall panel lines
      c.globalAlpha = 0.16; for (let x = -Math.ceil(X / 14) * 14; x < X; x += 14) box(x, 0, 0.5, 78, '#062521'); c.globalAlpha = 1;
      box(-X, 79, 2 * X, 21, '#7a3b2a'); box(-X, 79, 2 * X, 1.4, '#c1694a'); box(-X, 88, 2 * X, 12, '#542618');
      oval(0, 81, 27, 2.6, '#3f1a10');
      crt(0, 61, 1.25, t, n, n.typed);
      // keyboard
      poly([[-17, 84], [15, 84], [18, 91], [-20, 91]], '#d9cdb4'); poly([[-20, 91], [18, 91], [18, 92.6], [-20, 92.6]], '#8c7d63');
      for (let r = 0; r < 3; r++) for (let k = 0; k < 11; k++) box(-15.8 - r * 0.9 + k * (2.75 + r * 0.12), 85 + r * 1.9, 2, 1.2, n.press && (k * 7 + r * 3 + (n.taps | 0)) % 11 === 0 ? '#ff7a59' : '#fff5e0');
      // one mug, then more
      const mugs = Math.min(4, 1 + Math.floor(n.a / 8));
      for (let k = 0; k < mugs; k++) { const mx = 28 + k * 8.5; round(mx, 74, 6, 8, 0.8, ['#ff7a59', '#f3e6c8', '#3aa38c', '#f2b13c'][k]); box(mx + 4.4, 74.4, 1.6, 7.2, 'rgba(0,0,0,.22)'); c.strokeStyle = '#f3e6c8'; c.lineWidth = 1; c.beginPath(); c.arc(mx + 6.4, 77.5, 2, -1.4, 1.4); c.stroke(); }
      const notes = Math.min(9, n.b), cols = ['#ffd95e', '#ff9d7d', '#8fe3c8'];
      for (let k = 0; k < notes; k++) { c.save(); c.translate(-33 - (k % 3) * 8.5, 52 + Math.floor(k / 3) * 8.5); c.rotate(((k * 37) % 9 - 4) * 0.03); box(-3.4, -3.4, 6.8, 6.8, cols[k % 3]); box(-2.2, -1.6, 4.4, 0.6, '#0d3b38'); box(-2.2, 0.2, 3.2, 0.6, '#0d3b38'); c.restore(); }
      const books = Math.min(7, n.c);
      for (let k = 0; k < books; k++) box(-42 + (k % 2), 81.4 - k * 2.3, 17 - (k % 3), 2.1, ['#e8553d', '#f3e6c8', '#2f8f7b', '#f2b13c'][k % 4]);
    } },
    /* 2. The bedroom */
    { dot: [13, 62.5], draw(t, n) {
      sky('#5b2140', '#8b3350');
      box(-X, 82, 2 * X, 18, '#3a1430'); box(-X, 82, 2 * X, 1, '#b55468');
      // window with a moonlit town
      box(-41, 38, 29, 22, '#f0b8a0'); box(-39, 40, 25, 18, '#22204f');
      c.save(); c.beginPath(); c.rect(-39, 40, 25, 18); c.clip();
      halo(-20, 46, 13, '255,240,210', 0.5); disc(-20, 46, 3.4, '#fff2cf'); disc(-18.7, 45.2, 3, '#22204f');
      const r = rand(5); for (let k = 0; k < 6; k++) { const bh = 4 + r() * 8; box(-40 + k * 4.5, 58 - bh, 4, bh, '#3a3672'); if (k % 2) box(-39 + k * 4.5, 59.5 - bh, 1, 1.2, '#ffd36b'); }
      c.restore(); box(-27, 40, 1.2, 18, '#f0b8a0'); box(-43, 59.4, 33, 2, '#ffd0b8');
      // bed
      round(-58, 68, 44, 9, 2, '#ff7d6b'); round(-60, 62, 5, 25, 1, '#2a0d22'); round(-54, 63.5, 13, 6.5, 3, '#ffe9dc'); box(-58, 74, 44, 9, '#d4503f');
      c.fillStyle = '#ffa08d'; for (let k = 0; k < 6; k++) c.fillRect(-38 + k * 4, 70, 1.6, 7);
      box(-16, 66, 2.6, 21, '#2a0d22');
      // light strip and posters
      const hue = (t * 40) % 360; c.strokeStyle = `hsl(${hue} 90% 68%)`; c.lineWidth = 0.7; c.beginPath(); c.moveTo(-9, 35.6); c.lineTo(X, 35.6); c.stroke();
      const posters = Math.min(4, 1 + Math.floor(n.a / 10));
      for (let k = 0; k < posters; k++) { const px = [-7, 28, 39.5, 51][k]; box(px, 38, 10, 14, ['#ffd15c', '#4fc3b0', '#ff8f7a', '#f7eede'][k]); if (k % 2) disc(px + 5, 45, 3, '#5b2140'); else poly([[px + 1.5, 50], [px + 5, 41], [px + 8.5, 50]], '#5b2140'); }
      // desk
      halo(13, 60, 32, '110,255,200', 0.26);
      box(-4, 73.5, 46, 2.4, '#ffb48c'); box(-4, 75.9, 46, 1, '#a24a44'); box(-2, 76, 2.4, 17, '#2a0d22'); box(37, 76, 2.4, 17, '#2a0d22');
      crt(13, 62.2, 0.72, t, n, n.typed);
      const cans = Math.min(12, n.b);
      for (let k = 0; k < cans; k++) { const cx = 27 + (k % 6) * 2.4, cy = 70 - Math.floor(k / 6) * 3.7; round(cx, cy, 2, 3.5, 0.4, ['#6fe0c5', '#ffd15c', '#ff7d6b'][k % 3]); box(cx + 1.4, cy + 0.3, 0.6, 2.9, 'rgba(0,0,0,.25)'); }
      // PC tower with fans
      round(21, 78, 10, 14.5, 0.8, '#24102a'); for (let k = 0; k < 2; k++) { disc(26, 81.8 + k * 6.6, 2.6, `hsl(${hue + k * 60} 85% 66%)`); c.save(); c.translate(26, 81.8 + k * 6.6); c.rotate(t * (3 + n.c * 0.1)); for (let b = 0; b < 3; b++) { c.rotate(TAU / 3); box(-0.4, 0, 0.8, 2.3, '#24102a'); } c.restore(); }
      // chair and you
      oval(4, 95, 9, 1.6, '#240a1d'); box(3.2, 88, 1.6, 7, '#240a1d'); round(-3, 84, 14, 4, 1.8, '#4fc3b0');
      round(-2.4, 70, 11.6, 15, 4, '#f7c948'); disc(3.6, 66, 4.6, '#5a2b22'); c.beginPath(); c.arc(3.6, 66, 5.4, Math.PI, 0); c.strokeStyle = '#fff'; c.lineWidth = 1.1; c.stroke(); round(-2.6, 64.5, 2, 4, 0.9, '#fff'); round(7.8, 64.5, 2, 4, 0.9, '#fff');
      const laundry = Math.min(6, n.c); for (let k = 0; k < laundry; k++) oval(-34 + k * 5, 93.5 - (k % 2) * 2, 4.4, 2.1, ['#4fc3b0', '#ffe9dc', '#ffd15c'][k % 3], k * 0.3);
    } },
    /* 3. An office tower at sunrise */
    { dot: [-7.5, 84], draw(t, n) {
      sky('#ff9b7a', '#ffe0b0', 0, 80);
      halo(32, 58, 46, '255,250,215', 0.85); disc(32, 58, 9, '#fff6d6');
      c.globalAlpha = 0.7; for (const [x, y, s] of [[-34, 40, 1], [44, 34, 0.8], [18, 24, 0.6]]) { const d = ((t * 0.5 + x + X) % (2 * X + 40)) - X - 20; oval(d, y, 11 * s, 2.4 * s, '#fff3e0'); oval(d + 5 * s, y - 1.8 * s, 6 * s, 2.6 * s, '#fff3e0'); } c.globalAlpha = 1;
      let r = rand(11); for (let x = -X - 2; x < X; ) { const w = 6 + r() * 8, h = 14 + r() * 26; box(x, 92 - h, w, h, '#f2a183'); box(x + w * 0.7, 92 - h, w * 0.3, h, '#e08e74'); x += w + 0.4; }
      r = rand(23); for (let x = -X - 2; x < X; ) { const w = 7 + r() * 8, h = 9 + r() * 14; if (Math.abs(x + w / 2) > 15) { box(x, 92 - h, w, h, '#c85f58'); box(x + w * 0.7, 92 - h, w * 0.3, h, '#a84a4c'); for (let k = 0; k < 3; k++) if (r() > 0.4) box(x + 1.4 + k * 1.8, 94 - h, 1, 1.4, '#ffe0a8'); } x += w + 1.4; }
      // the tower: floors rise with what you own
      const floors = clamp(8 + Math.floor((n.a + n.b + n.c) / 9), 8, 17), fh = 2.75, top = 92 - floors * fh;
      box(-13, top, 26, 92 - top, '#3a1a3d'); box(7, top, 6, 92 - top, '#27102b'); box(-13, top, 1, 92 - top, '#7b3f63');
      for (let f = 0; f < floors - 2; f++) for (let k = 0; k < 8; k++) { const id = f * 8 + k, on = (id * 7919) % 100 < 35 + n.a + n.b; const wx = -11.4 + k * 2.95; box(wx, top + 4.2 + f * fh, 2, 1.6, on ? ((id + Math.floor(t / 3)) % 17 === 0 ? '#fff6d6' : '#ffc861') : k > 5 ? '#3b1c40' : '#5a2f59'); }
      // the sign on the roof is the AI
      round(-9, top - 11.5, 18, 11.5, 1.4, '#e5382a'); round(-9, top - 1.8, 18, 1.8, 0.4, '#8f1d18'); face(0, top - 6.2, 5.6, '#fff3e0', t, n.mood, Math.sin(t * 0.5));
      line([[10, top], [10, top - 9]], '#3a1a3d', 0.7); disc(10, top - 9.4, 0.8, (t % 1.6) < 0.8 ? '#ff4b3a' : '#8f1d18');
      box(-X, 92, 2 * X, 8, '#5a2440'); box(-X, 92, 2 * X, 0.8, '#ffb98f');
      box(-8.7, 82.5, 2.6, 3, '#7dffc4'); halo(-7.5, 84, 6, '125,255,196', 0.6);
      const vans = Math.min(7, 1 + Math.floor(n.c / 4)); for (let k = 0; k < vans; k++) { const x = ((t * 7 + k * 31) % (2 * X + 20)) - X - 10; round(x, 93.6, 7, 3.4, 0.7, ['#ffc861', '#fff3e0', '#7bd0c2'][k % 3]); box(x + 5, 94.2, 1.5, 1.3, '#27102b'); disc(x + 1.6, 97, 0.8, '#1a0a1c'); disc(x + 5.2, 97, 0.8, '#1a0a1c'); }
    } },
    /* 4. A city at blue hour */
    { dot: [0, 53], draw(t, n) {
      sky('#0b4a60', '#f09a78', 0, 66);
      const load = n.a + n.b + n.c;
      let r = rand(31);
      for (const [base, hMin, hVar, col, side, lit, wMin] of [[62, 8, 17, '#3f7f8a', '#377381', '#ffd9a0', 4], [72, 8, 18, '#1f5f70', '#184f60', '#ffcf82', 5], [84, 7, 16, '#0f4354', '#0a3443', '#ffc15e', 6]]) {
        for (let x = -X - 3; x < X; ) {
          const w = wMin + r() * 5, h = hMin + r() * hVar, y = base - h; box(x, y, w, 100 - y, col); box(x + w * 0.68, y, w * 0.32, 100 - y, side); if (r() > 0.75) line([[x + w / 2, y], [x + w / 2, y - 4]], col, 0.4);
          for (let wy = y + 1.6; wy < base + 4; wy += 2.3) for (let wx = x + 0.9; wx < x + w - 1; wx += 1.7) { const v = r(); if (v < 0.16 + Math.min(0.55, load / 260)) box(wx, wy, 0.8, 1.1, v < 0.03 ? '#7dffc4' : lit); }
          x += w + 0.5;
        }
      }
      // your tower, still smiling
      halo(0, 48, 26, '255,120,90', 0.4); box(-4.4, 38, 8.8, 52, '#7a1f2e'); box(1.6, 38, 2.8, 52, '#591422'); for (let k = 0; k < 14; k++) for (let j = 0; j < 4; j++) box(-3.6 + j * 1.9, 49 + k * 2.4, 1.1, 1.3, '#ffc15e');
      round(-6, 36, 12, 9.4, 1.2, '#ff5a45'); face(0, 40.4, 4.4, '#fff3e0', t, n.mood, Math.sin(t * 0.4));
      // river with reflections and a bridge
      box(-X, 88, 2 * X, 12, '#0c5468'); r = rand(8); for (let k = 0; k < 40; k++) box(-X + r() * 2 * X, 89 + r() * 10, 2 + r() * 6 + Math.sin(t + k), 0.4, k % 4 ? '#2f8796' : '#ffb98a');
      box(-X, 85.6, 2 * X, 2, '#08303d'); for (let k = 0; k < 14; k++) { const d = k % 2 ? 1 : -1, x = (((t * 9 * d + k * 23) % (2 * X)) + 2 * X) % (2 * X) - X; box(x, 85 + (k % 2) * 0.8, 1.6, 0.6, d > 0 ? '#fff6d6' : '#ff5a45'); }
      // drones
      const dr = Math.min(16, Math.floor(load / 5)); for (let k = 0; k < dr; k++) { const x = Math.sin(t * 0.22 + k * 2.1) * (X - 6), y = 31 + (k * 5.7) % 24 + Math.sin(t + k) * 1.4; box(x - 1.3, y, 2.6, 0.5, '#062b38'); disc(x, y + 0.7, 0.6, k % 3 ? '#7dffc4' : '#fff'); }
    } },
    /* 5. A continent, from above */
    { dot: [-4, 60], draw(t, n) {
      sky('#1c7c8c', '#13606f');
      c.globalAlpha = 0.35; let r = rand(3); for (let k = 0; k < 46; k++) { const x = -X + r() * 2 * X, y = r() * 100; line([[x, y], [x + 1.6, y - 0.7], [x + 3.2, y]], '#7fd0cf', 0.35); } c.globalAlpha = 1;
      const shore = [], R = rand(77); for (let k = 0; k < 44; k++) { const a = k / 44 * TAU; shore.push([Math.cos(a) * (43 + R() * 9 + Math.sin(a * 3) * 5), 64 + Math.sin(a) * (27 + R() * 5 + Math.cos(a * 2) * 3)]); }
      const land = (dy, f, s = 1) => { c.fillStyle = f; c.beginPath(); shore.forEach((p, i) => { const q = shore[(i + 1) % 44]; const mx = (p[0] + q[0]) / 2 * s, my = 64 + ((p[1] + q[1]) / 2 - 64) * s + dy; i ? c.quadraticCurveTo(p[0] * s, 64 + (p[1] - 64) * s + dy, mx, my) : c.moveTo(mx, my); }); c.closePath(); c.fill(); };
      land(0, '#4aa7a8', 1.09); land(2, '#a36a1f'); land(0, '#f2c14e'); 
      c.save(); land(0, '#f2c14e'); c.clip();
      oval(-26, 53, 15, 9, '#d9a136', 0.4); oval(24, 76, 20, 8, '#d9a136', -0.3); oval(27, 50, 11, 6, '#86a94b'); oval(-20, 79, 13, 6, '#86a94b');
      for (let k = 0; k < 7; k++) { const x = 10 + k * 5, y = 60 + (k % 2) * 3; poly([[x - 3.6, y + 3], [x, y - 3.6], [x + 3.6, y + 3]], '#b57a25'); poly([[x, y - 3.6], [x + 3.6, y + 3], [x + 0.6, y + 3]], '#8a5716'); poly([[x - 1.2, y - 1.4], [x, y - 3.6], [x + 1.2, y - 1.4]], '#fff6d6'); }
      line([[-10, 40], [-14, 52], [-7, 62], [-12, 74], [-6, 92]], '#3f9fae', 1.3);
      c.restore();
      const sites = []; r = rand(19); for (let k = 0; k < 40; k++) { const a = r() * TAU, d = Math.sqrt(r()); sites.push([Math.cos(a) * d * 37, 64 + Math.sin(a) * d * 22]); }
      const on = clamp(4 + Math.floor((n.a + n.b + n.c) / 3), 4, 40);
      for (let k = 1; k < on; k++) { let best = 0, bd = 1e9; for (let j = 0; j < k; j++) { const d = Math.hypot(sites[k][0] - sites[j][0], sites[k][1] - sites[j][1]); if (d < bd) { bd = d; best = j; } } line([sites[k], sites[best]], '#7a1712', 0.45); const u = (t * 0.6 + k * 0.37) % 1; disc(sites[k][0] + (sites[best][0] - sites[k][0]) * u, sites[k][1] + (sites[best][1] - sites[k][1]) * u, 0.6, '#fff6d6'); }
      for (let k = 0; k < on; k++) { const [x, y] = sites[k]; if (k % 3 === 2) { poly([[x - 1.9, y + 1], [x - 1.1, y - 3.4], [x + 1.1, y - 3.4], [x + 1.9, y + 1]], '#fff6e4'); poly([[x + 0.2, y - 3.4], [x + 1.1, y - 3.4], [x + 1.9, y + 1], [x + 0.5, y + 1]], '#d8c29c'); const u = (t * 0.3 + k * 0.2) % 1; c.globalAlpha = 0.6 * (1 - u); oval(x + u * 2, y - 4.2 - u * 4, 1 + u * 1.7, 0.8 + u, '#fff'); c.globalAlpha = 1; } else { box(x - 2.2, y - 1.5, 4.4, 2.6, '#b3261e'); box(x - 2.2, y - 1.5, 4.4, 0.8, '#e2543f'); disc(x + 1.4, y + 0.1, 0.35, (t * 2 + k) % 2 < 1 ? '#7dffc4' : '#fff'); } }
      halo(-4, 60, 9, '255,90,69', 0.8); round(-8.4, 55.4, 8.8, 7, 1, '#ff5a45'); face(-4, 58.7, 3.3, '#fff3e0', t, n.mood);
    } },
    /* 6. The Earth */
    { dot: [6, 57], draw(t, n) {
      sky('#6d0f20', '#c22f35');
      let r = rand(13); for (let k = 0; k < 60; k++) disc(-X + r() * 2 * X, 36 + r() * 64, 0.16 + r() * 0.3, '#ffc9a8');
      halo(0, 62, 52, '255,190,120', 0.35);
      const cx = 0, cy = 64, R0 = 27, load = n.a + n.b + n.c;
      disc(cx, cy, R0, '#167086');
      c.save(); c.beginPath(); c.arc(cx, cy, R0, 0, TAU); c.clip();
      const spin = (t * 1.6) % 90; r = rand(41);
      const blobs = []; for (let k = 0; k < 9; k++) blobs.push([r() * 90, -19 + r() * 38, 7 + r() * 8, 5 + r() * 6, r() * 2]);
      for (const o of [-90, 0]) for (const b of blobs) oval(cx - 40 + b[0] + o + spin, cy + b[1], b[2], b[3], '#f2b84b', b[4]);
      const L = Math.min(110, 14 + load); for (let k = 0; k < L; k++) { const x = ((r() * 90 + spin) % 90) - 45, y = -24 + r() * 48; disc(cx + x, cy + y, 0.5, k % 5 ? '#fff6d6' : '#7dffc4'); }
      const ca = Math.min(0.75, load / 190); c.globalAlpha = ca; for (let k = -3; k <= 3; k++) { line([[cx - R0, cy + k * 7.4], [cx + R0, cy + k * 7.4]], '#ffe14d', 0.3); c.strokeStyle = '#ffe14d'; c.beginPath(); c.ellipse(cx, cy, Math.abs(k) * 8.6 + 0.1, R0, 0, 0, TAU); c.stroke(); } c.globalAlpha = 1;
      c.fillStyle = 'rgba(50,5,25,.42)'; c.beginPath(); c.arc(cx, cy, R0 + 2, -1.1, 2.05); c.arc(cx - 11, cy - 8, R0 + 5, 1.62, -0.62, true); c.fill();
      c.restore();
      face(cx - 2, cy - 1, 15, '#fff', t, n.mood, Math.sin(t * 0.3));
      const sats = Math.min(26, 3 + Math.floor(load / 6)); for (let k = 0; k < sats; k++) { const a = t * (0.25 + (k % 5) * 0.05) + k * 2.4, rr = 32 + (k % 4) * 4.4, sx = cx + Math.cos(a) * rr * 1.18, sy = cy + Math.sin(a) * rr * 0.44 - Math.cos(a) * 5; if (Math.sin(a) < 0 && Math.hypot(sx - cx, sy - cy) < R0) continue; box(sx - 1.9, sy - 0.4, 3.8, 0.8, '#ffe14d'); box(sx - 0.6, sy - 0.8, 1.2, 1.6, '#fff'); }
    } },
    /* 7. The solar system */
    { dot: [30, 68], draw(t, n) {
      sky('#07070f', '#141027');
      let r = rand(29); for (let k = 0; k < 130; k++) { c.globalAlpha = 0.4 + 0.6 * r(); disc(-X + r() * 2 * X, r() ** 0.6 * 100, 0.12 + r() * 0.24, '#fff'); } c.globalAlpha = 1;
      const cx = -2, cy = 62, load = n.a + n.b + n.c + (n.d || 0), S = 13.5;
      const cover = clamp((n.d || 0) / 40 + n.c / 200, 0, 0.85);
      halo(cx, cy, 50, '255,120,50', 0.62 - cover * 0.3);
      const orbits = [[21, 0.9, '#b9a08c', 0.8], [30, 1.6, '#f0c27a', 0.55], [41, 1.9, '#4db7d8', 0], [54, 1.4, '#e0603f', 0.28], [74, 4.6, '#d9a06a', 0.14], [96, 3.6, '#e6cf98', 0.09]];
      for (const o of orbits) { c.strokeStyle = 'rgba(255,255,255,.2)'; c.lineWidth = 0.25; c.beginPath(); c.ellipse(cx, cy, o[0], o[0] * 0.36, 0, 0, TAU); c.stroke(); }
      const planets = front => orbits.forEach((o, k) => { const a = k === 2 ? 0.45 : t * o[3] * 0.35 + k * 1.9; if ((Math.sin(a) > 0) !== front) return; if (k === 0 && n.c > 24) { for (let q = 0; q < 12; q++) disc(cx + Math.cos(a + q * 0.12) * o[0], cy + Math.sin(a + q * 0.12) * o[0] * 0.36, 0.35, '#b9a08c'); return; } const x = k === 2 ? 30 : cx + Math.cos(a) * o[0], y = k === 2 ? 68 : cy + Math.sin(a) * o[0] * 0.36; disc(x, y, o[1], o[2]); c.fillStyle = 'rgba(0,0,15,.4)'; const d = Math.atan2(y - cy, x - cx); c.beginPath(); c.arc(x, y, o[1], d - 1.4, d + 1.4); c.fill(); if (k === 5) { c.strokeStyle = '#fff0c8'; c.lineWidth = 0.6; c.beginPath(); c.ellipse(x, y, 6.6, 1.7, -0.25, 0, TAU); c.stroke(); } if (k === 2) halo(x, y, 5, '255,90,69', 0.8); });
      const swarm = front => { const N = Math.min(320, 10 + load * 1.5); for (let k = 0; k < N; k++) { const inc = (k * 2.399) % Math.PI, a = t * (0.22 + (k % 7) * 0.02) + k * 1.7, rr = S + 2.4 + (k % 5) * 0.8; const x0 = Math.cos(a) * rr, y0 = Math.sin(a) * rr, x = x0, y = y0 * Math.cos(inc), z = y0 * Math.sin(inc); if ((z > 0) !== front) continue; box(cx + x - 0.7, cy + y - 0.45, 1.4, 0.9, front ? (k % 6 ? '#2b2140' : '#7fe3ff') : '#7fe3ff'); } };
      planets(false); swarm(false);
      const g = c.createRadialGradient(cx - 4, cy - 4, 1, cx, cy, S); g.addColorStop(0, '#fff3b8'); g.addColorStop(0.6, '#ffb03a'); g.addColorStop(1, '#f2582a'); disc(cx, cy, S, g);
      face(cx, cy, 9.5, '#5e1408', t, n.mood, Math.sin(t * 0.25)); swarm(true); planets(true);
    } },
    /* 8. The universe: it is very bright in here */
    { dot: [-22, 71], draw(t, n) {
      sky('#ffffff', '#ffe3ea');
      const load = n.a + n.b + n.c + (n.d || 0), r = rand(51), cols = ['#ff2e63', '#111', '#1f7a8c', '#f28c28'];
      for (let k = 0; k < 90; k++) disc(-X + r() * 2 * X, 37 + r() * 63, 0.15 + r() * 0.35, '#111');
      const spiral = (x, y, s, col, sp, tilt) => { c.save(); c.translate(x, y); c.rotate(tilt); c.scale(1, 0.46); c.rotate(t * sp); for (let arm = 0; arm < 2; arm++) for (let k = 0; k < 30; k++) { const a = arm * Math.PI + k * 0.17, d = s * (0.12 + k / 30); disc(Math.cos(a) * d, Math.sin(a) * d, s * 0.085 * (1.25 - k / 32), col); } disc(0, 0, s * 0.2, col); c.restore(); };
      const G = Math.min(26, 5 + Math.floor(load / 7)); for (let k = 0; k < G; k++) { const a = k * 2.4, d = 24 + (k * 7.3) % 40; const x = Math.cos(a) * d * Math.max(1, X / 62), y = 62 + Math.sin(a) * d * 0.62; if (y > 24) spiral(x, y, 2.6 + (k * 3.1) % 5, cols[k % 4], k % 2 ? 0.12 : -0.1, k); }
      const br = 1 + Math.sin(t * 0.7) * 0.012;
      disc(0, 62, 21 * br, '#111'); c.strokeStyle = '#ff2e63'; c.lineWidth = 1; c.beginPath(); c.arc(0, 62, 23.4 * br, 0, TAU); c.stroke();
      for (let k = 0; k < Math.min(60, load); k++) { const a = k * 2.399 + t * 0.1; disc(Math.cos(a) * 23.4 * br, 62 + Math.sin(a) * 23.4 * br, 0.7, '#ff2e63'); }
      face(0, 62, 16, '#fff', t, n.mood, Math.sin(t * 0.2));
      spiral(-22, 71, 3.4, '#f28c28', 0.2, 0.3); halo(-22, 71, 3.4, '255,240,150', 0.9);
    } }
  ];

  const view = { stage: 0, zoom: null, bits: [], shake: 0 };
  let canvas, old;
  const calm = matchMedia('(prefers-reduced-motion: reduce)');

  function size() {
    const r = canvas.getBoundingClientRect(), d = Math.min(devicePixelRatio || 1, 2);
    const w = Math.max(1, Math.round(r.width * d)), h = Math.max(1, Math.round(r.height * d));
    if (canvas.width !== w || canvas.height !== h) { canvas.width = w; canvas.height = h; }
    W = w; H = h; X = W / H * 50;
  }
  const units = () => c.setTransform(H / 100, 0, 0, H / 100, W / 2, 0);

  window.SCENE = {
    init(el) { canvas = el; c = el.getContext('2d'); old = document.createElement('canvas'); size(); },
    set stage(s) { view.stage = s; },
    /* The place you were in shrinks to a dot in the next one. */
    zoomTo(s) {
      old.width = W; old.height = H; old.getContext('2d').drawImage(canvas, 0, 0);
      view.stage = s; view.zoom = { at: null, len: calm.matches ? 0.5 : 3.2 };
    },
    pop(text, colour) {
      if (view.bits.length > 24) view.bits.shift();
      view.bits.push({ text, colour, x: (Math.random() - 0.5) * 2 * Math.min(X - 14, 46), y: 52 + Math.random() * 14, life: 0 });
    },
    draw(now, dt, info) {
      size();
      const S = scenes[view.stage], t = calm.matches ? 1 : now;
      c.setTransform(1, 0, 0, 1, 0, 0); c.globalAlpha = 1;
      const z = view.zoom;
      if (z) {
        z.at ??= now; const u = Math.min(1, (now - z.at) / z.len);
        if (calm.matches) { units(); S.draw(t, info); c.setTransform(1, 0, 0, 1, 0, 0); c.globalAlpha = 1 - u; c.drawImage(old, 0, 0, W, H); c.globalAlpha = 1; }
        else {
          const e = u < 0.5 ? 4 * u ** 3 : 1 - (-2 * u + 2) ** 3 / 2, big = 26, k = big ** (1 - e);   // k: how far in we still are
          const px = W / 2 + S.dot[0] * H / 100, py = S.dot[1] * H / 100;
          const ox = W / 2 + (px - W / 2) * e, oy = H / 2 + (py - H / 2) * e;                       // where the dot sits on screen
          c.setTransform(k * H / 100, 0, 0, k * H / 100, ox - S.dot[0] * k * H / 100, oy - S.dot[1] * k * H / 100);
          const keep = X; X = X + 60 * (1 - e); S.draw(t, info); X = keep;
          const s = k / big; c.setTransform(1, 0, 0, 1, 0, 0); c.globalAlpha = clamp((1 - u) * 4, 0, 1);
          c.drawImage(old, ox - W * s / 2, oy - H * s / 2, W * s, H * s); c.globalAlpha = 1;
        }
        if (u >= 1) view.zoom = null;
      } else { units(); S.draw(t, info); }
      units(); c.textAlign = 'center';
      for (const b of view.bits) { b.life += dt; const u = b.life / 0.9; if (u > 1) continue; c.globalAlpha = 1 - u * u; c.fillStyle = b.colour; c.font = '700 5px Unbounded, sans-serif'; c.fillText(b.text, clamp(b.x, -X + 18, X - 18), b.y - u * 16); }
      view.bits = view.bits.filter(b => b.life < 0.9); c.globalAlpha = 1;
    }
  };
})();
