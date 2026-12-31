/* The page: input, words on screen, sound and saving. Rules live in game.js. */
{
  const { TUNE, STAGES, NODES, RIVALS, YEAR, MONTH, MONEY_MAKERS } = CFG, { Game, MAKERS, nodeById } = GAME, W = WORDS;
  const $ = id => document.getElementById(id), root = $('game'), KEY = 'vibe-coder-1';
  const pick = a => a[Math.floor(Math.random() * a.length)];

  /* ---------- numbers ---------- */
  const SUP = '⁰¹²³⁴⁵⁶⁷⁸⁹', sup = n => String(n).replace(/\d/g, d => SUP[d]).replace('-', '⁻');
  const NAMES = ['', 'K', 'M', 'B', 'T', 'Qa', 'Qi', 'Sx', 'Sp'];
  function short(n, small = 0) {
    if (n < 1000) return n.toFixed(n < 100 ? small : 0);
    let k = Math.min(NAMES.length - 1, Math.floor(Math.log10(n) / 3)), v = n / 1000 ** k;
    if (v >= 999.5 && k < NAMES.length - 1) { v /= 1000; k++; }
    return (v < 10 ? v.toFixed(2) : v < 100 ? v.toFixed(1) : v.toFixed(0)) + NAMES[k];
  }
  function sci(n) {
    if (n < 1e15) { const k = Math.max(0, Math.min(4, Math.floor(Math.log10(Math.max(n, 1)) / 3))), v = n / 1000 ** k; return v.toFixed(v < 10 ? 2 : v < 100 ? 1 : 0) + ['', ' thousand', ' million', ' billion', ' trillion'][k]; }
    let e = Math.floor(Math.log10(n)), v = n / 10 ** e; if (v >= 9.995) { v = 1; e++; }
    return v.toFixed(2) + ' × 10' + sup(e);
  }
  const money = n => g.isPower ? sci(n) + ' J' : '$' + short(n, n < 10 ? 2 : 0);
  const PER = { month: MONTH, day: 1, hour: 1 / 24, second: 1 / 86400 };
  const each = n => { if (g.isPower) return sci(n) + ' W'; const u = STAGES[g.s.stage].unit, v = n * PER[u]; return '$' + short(v, v < 10 ? 2 : 0) + (u === 'hour' ? ' an ' : ' a ') + u; };
  function span(min) {
    const u = [[1 / 60, 'second'], [1, 'minute'], [60, 'hour'], [1440, 'day'], [525600, 'year']]; let k = 0;
    while (k < 4 && min >= u[k + 1][0]) k++;
    const v = min / u[k][0]; if (v >= 1e10) return 'longer than the universe has existed';
    const shown = v < 9.95 && v % 1 > 0.05 && v % 1 < 0.95 ? v.toFixed(1) : v < 1e6 ? Math.round(v).toLocaleString('en-US') : v < 1e9 ? Math.round(v / 1e6) + ' million' : (v / 1e9).toFixed(1) + ' billion';
    return shown + ' ' + u[k][1] + (shown === '1' ? '' : 's');
  }

  /* ---------- sound ---------- */
  let ac, soundOn = true; try { soundOn = localStorage.getItem(KEY + '-sound') !== 'off'; } catch {}
  function note(f, len = 0.08, type = 'square', vol = 0.035, at = 0, to) {
    if (!soundOn || !ac) return;
    const o = ac.createOscillator(), a = ac.createGain(), t = ac.currentTime + at;
    o.type = type; o.frequency.setValueAtTime(f, t); if (to) o.frequency.exponentialRampToValueAtTime(to, t + len);
    a.gain.setValueAtTime(vol, t); a.gain.exponentialRampToValueAtTime(0.0001, t + len);
    o.connect(a).connect(ac.destination); o.start(t); o.stop(t + len);
  }
  const wake = () => { try { ac ??= new (window.AudioContext || window.webkitAudioContext)(); if (ac.state === 'suspended') ac.resume(); } catch {} };
  const chord = (fs, type, vol, gap = 0.07, len = 0.35) => fs.forEach((f, i) => note(f, len, type, vol, i * gap));
  const S = {
    key: () => g.s.stage < 4 ? note(900 + Math.random() * 500, 0.03, 'square', 0.02) : note(130, 0.1, 'triangle', 0.12, 0, 70),
    buy: () => { note(420, 0.07, 'triangle', 0.09); note(630, 0.12, 'triangle', 0.09, 0.06); },
    node: () => chord([392, 494, 587, 784], 'triangle', 0.08),
    double: () => chord([523, 659, 784, 1047], 'square', 0.03, 0.05, 0.2),
    stage: () => { note(60, 2.6, 'sawtooth', 0.05, 0, 240); chord([196, 294, 392, 494, 587, 784], 'triangle', 0.09, 0.32, 1.4); },
    rival: () => chord([587, 740, 880], 'triangle', 0.09, 0.09),
    good: () => chord([659, 880, 1175], 'triangle', 0.08), bad: () => { note(220, 0.3, 'sawtooth', 0.05, 0, 110); note(165, 0.4, 'sawtooth', 0.05, 0.2, 80); },
    snap: () => { note(1800, 0.25, 'triangle', 0.1, 0.5, 300); note(90, 0.7, 'sawtooth', 0.08, 1.9, 35); }
  };

  /* ---------- saving: this browser at once, and the person's own cloud copy when the page has one ---------- */
  let saved = null, shut = false;
  const read = s => { try { const o = typeof s === 'string' ? JSON.parse(s) : s; return o && o.v === 1 && Array.isArray(o.owned) ? o : null; } catch { return null; } };
  try { saved = read(localStorage.getItem(KEY)); } catch {}
  let g = new Game(saved ? { ...saved, offer: null } : null), cloud = null, cloudBusy = false;
  const plain = () => ({ ...JSON.parse(JSON.stringify(g.s)), offer: null, savedAt: Date.now() });
  function save(toCloud) {
    if (shut) return; const s = plain(); g.s.savedAt = s.savedAt;
    try { localStorage.setItem(KEY, JSON.stringify(s)); } catch {}
    if (toCloud && cloud && !cloudBusy) { cloudBusy = true; cloud.set({ save: JSON.stringify(s) }).catch(() => {}).finally(() => cloudBusy = false); }
  }
  function adopt(s) { g = new Game({ ...s, offer: null }); lastKey = ''; SCENE.stage = g.s.stage; talkReset(); welcomeBack(); }
  const ahead = (a, b) => (a.epoch || 0) - (b.epoch || 0) || (a.played || 0) - (b.played || 0);
  async function openCloud() {
    try {
      const db = await window.claude?.use?.('db'), user = db && await window.claude.use('user'), id = user && await user.id();
      if (!id) return;
      const doc = db.doc('data/users/' + id + '/save'), snap = await doc.get();
      if (!snap.exists && snap.metadata?.fromCache) return;    // no real answer yet: never overwrite
      const there = snap.exists ? read(snap.data().save) : null;
      cloud = doc;
      if (there && ahead(there, g.s) > 5) adopt(there); else save(true);
    } catch {}
  }

  /* ---------- talk: prompts, deals and questions ---------- */
  let script = null, typed = 0, order = [], press = 0, saysTimer = 0, mood = 'smile', moodUntil = 0;
  const say = (t, hold = 7) => { $('says').textContent = t; saysTimer = hold; };
  function nextScript() {
    const set = W.prompts[g.s.stage]; if (!order.length) order = set.map((_, i) => i).sort(() => Math.random() - 0.5);
    if (g.s.stage === 0 && !g.s.taps) order = [1, 2, 3, 4, 5, 6, 7, 0];     // the first thing you ever say is hi
    script = set[order.pop()]; typed = 0;
    const asks = g.s.stage >= TUNE.promptsYouStage; $('tap').hidden = asks; $('answers').hidden = !asks;
    if (asks) { $('ansA').textContent = script[1]; $('ansB').textContent = script[2]; if (saysTimer <= 0) say(script[0], 1e9); else pendingQ = true; }
    drawTap();
  }
  let pendingQ = false;
  function talkReset() { order = []; pendingQ = false; saysTimer = 0; $('says').textContent = ''; nextScript(); }
  function drawTap() {
    if (g.s.stage >= TUNE.promptsYouStage) return;
    const el = $('tapText'), s = script[0]; el.textContent = '';
    if (g.s.stage < TUNE.approveStage) { const rest = document.createElement('s'); rest.textContent = s.slice(typed); el.append('> ' + s.slice(0, typed), rest); }
    else el.textContent = 'Approve: ' + s;
    $('tapBar').style.transform = `scaleX(${typed / s.length})`;
  }
  const popText = v => g.isPower ? '+' + sci(v) : '+$' + short(v, v < 10 && v % 1 ? 2 : 0);
  function tap() {
    if ($('box').open || g.s.stage >= TUNE.promptsYouStage) return;
    wake(); S.key(); press = 0.09;
    SCENE.pop(popText(g.tap()), getComputedStyle(root).getPropertyValue('--on'));
    typed = Math.min(script[0].length, typed + (g.s.stage < TUNE.approveStage ? 3 : Math.ceil(script[0].length / 5)));
    if (typed >= script[0].length) { say(script[1]); feel(g.s.stage < 2 ? 'oh' : 'smile', 1.2); nextScript(); } else drawTap();
  }
  function answer(k) {
    wake(); note(k ? 330 : 440, 0.25, 'triangle', 0.1); let v = 0; for (let i = 0; i < 8; i++) v += g.tap();
    SCENE.pop(popText(v), getComputedStyle(root).getPropertyValue('--on'));
    say(script[3 + k], 3.2); nextScript();
  }
  const feel = (m, secs) => { mood = m; moodUntil = performance.now() / 1000 + secs; };

  /* ---------- banners, one at a time ---------- */
  const queue = []; let bannerLeft = 0;
  const banner = (small, big, text, secs = 5) => queue.push({ small, big, text, secs });
  function runBanner(dt) {
    const el = $('banner');
    if (bannerLeft > 0) { bannerLeft -= dt; if (g.s.offer) g.s.offer.left += dt;   // the AI waits its turn
      if (bannerLeft <= 0) el.hidden = true; return; }
    const b = queue.shift(); if (!b) return;
    el.children[0].textContent = b.small; el.children[1].textContent = b.big; el.children[2].textContent = b.text;
    el.hidden = false; bannerLeft = b.secs;
  }

  function clearBanners() { queue.length = 0; bannerLeft = 0; $('banner').hidden = true; }

  function dialog(title, paras, buttons) {
    $('boxTitle').textContent = title; $('boxBody').replaceChildren(...paras.map(t => Object.assign(document.createElement('p'), { textContent: t })));
    $('boxButtons').replaceChildren(...buttons.map(([t, f]) => { const b = document.createElement('button'); b.textContent = t; b.onclick = () => { $('box').close(); f?.(); }; return b; }));
    if (!$('box').open) $('box').showModal();
  }
  function menu() {
    const m = Math.floor(g.s.played / 60);
    dialog('Vibe coder simulator', [
      `Played for ${m < 60 ? m + ' minutes' : (m / 60).toFixed(1) + ' hours'}, ${g.s.taps.toLocaleString('en-US')} taps${g.s.universes ? ', universe ' + (g.s.universes + 1) : ''}.`,
      'One second here is one day in the game. You keep earning at half speed for up to ' + g.fx.offline + ' hours while you are away.',
      cloud ? 'Your game is saved to your account and in this browser.' : 'Your game is saved in this browser.',
      'On a keyboard, just type.'
    ], [['Keep playing'], ['Start over', () => dialog('Start over?', ['This deletes your whole game, every universe included. It cannot be undone.'], [['Keep my game'], ['Delete it', startOver]])]]);
  }
  function startOver() { const epoch = (g.s.epoch || 0) + 1; g = new Game({ epoch }); lastKey = ''; open = null; SCENE.stage = 0; queue.length = 0; talkReset(); begin(); save(true); }
  function welcomeBack() {
    if (!g.s.savedAt) return;
    const got = g.offline((Date.now() - g.s.savedAt) / 1000); if (!got) return;
    const lines = [`It worked alone for ${span(got.secs / 60)} and made ${money(got.got)}.`];
    if (g.s.stage >= 3) lines.push('It says it didn’t miss you, twice.');
    dialog('You were away', lines, [['Back to work']]); g.s.savedAt = Date.now();
  }
  function begin() { const h = W.hello[Math.min(g.s.universes, W.hello.length - 1)]; if (h) say(h, 12); }

  /* ---------- lists ---------- */
  let tab = 'build', amount = 1, lastKey = '', open = null;
  const el = (tag, cls, ...kids) => { const e = document.createElement(tag); if (cls) e.className = cls; e.append(...kids); return e; };
  const icon = html => { const t = document.createElement('template'); t.innerHTML = html; return t.content.firstChild; };
  const makerName = i => W.makers[i][0];
  const label = b => b.kind === 'node' ? W.nodes[b.id][0] : (b.n > 1 ? b.n + ' × ' : '') + makerName(b.i);
  let rows = [];
  function effect(n) {
    const f = n.fx, x = v => '×' + v, out = [];
    if (n.own) out.push('You own your ' + n.own.toLowerCase() + ' now');
    if (f.all) out.push('All income ' + x(f.all));
    if (f.gen) out.push(makerName(f.gen[0]) + ' ' + x(f.gen[1]));
    if (f.tap) out.push(n.s >= 6 ? 'Your answers count for more' : 'Taps ' + x(f.tap));
    if (f.tapShare) out.push(`Taps also earn ${TUNE.tapShare * 100}% of a day’s income`);
    if (f.churn !== undefined) out.push(f.churn ? 'Customers drift away 60% slower' : 'Customers never leave');
    if (f.offline) out.push(`Earns for ${f.offline} more hours while you are away`);
    if (f.good) out.push('Good luck lasts twice as long');
    return out.join('. ');
  }
  const views = {
    build(L) {
      const bar = el('div', 'amount', el('span', '', 'Buy'));
      for (const a of [1, 10, 'Max']) { const b = el('button', '', a === 'Max' ? 'Max' : '×' + a); b.setAttribute('aria-pressed', a === amount); b.onclick = () => { amount = a; lastKey = ''; }; bar.append(b); }
      L.append(bar);
      if (g.s.stage < 7) { const n = el('div', 'next'); n.append(el('b', '', STAGES[g.s.stage + 1].name), ` opens when you ${g.isPower ? 'use' : 'earn'} ${STAGES[g.s.stage].goalText}`); L.append(n); }
      else if (g.s.ready) { const b = el('button', 'node can', el('b', '', 'New Universe'), el('small', '', 'It has everything, so it makes one more. You begin again inside it, earning ×2 and remembered.'), el('span', 'price', 'Begin')); b.onclick = askUniverse; L.append(b); }
      else { L.append(el('div', 'next', 'Use ' + STAGES[7].goalText + ' and it will offer you something')); }
      for (const m of g.makers().sort((a, b) => b.stage - a.stage || a.i - b.i)) {   // newest stage first, cheapest first within it

        const own = el('span', 'own'), desc = el('small'), price = el('span', 'price'), u = el('u');
        const b = el('button', 'maker', icon(ICON.maker(m.i)), el('b', '', makerName(m.i)), own, desc, price, el('i', '', u));
        const count = () => amount === 'Max' ? Math.max(1, g.maxBuy(m.i)) : amount;
        b.onclick = () => { wake(); g.buy(m.i, count()); };
        rows.push(best => {
          const n = count(), c = g.cost(m.i, n), have = g.s.owned[m.i], nx = g.nextDouble(m.i), pv = [0, ...TUNE.doubleAt].filter(d => d <= have).pop();
          own.textContent = have || ''; price.textContent = (n > 1 ? '×' + n + '  ' : '') + money(c);
          desc.textContent = have ? `Earns ${each(g.makerRate(m.i))}${nx ? `. Doubles at ${nx}` : ''}` : W.makers[m.i][1];
          u.style.transform = `scaleX(${nx ? (have - pv) / (nx - pv) : 1})`;
          b.classList.toggle('can', c <= g.s.cash); b.classList.toggle('pick', !!best && best.kind === 'maker' && best.i === m.i);
        });
        L.append(b);
      }
    },
    tree(L) {
      const level = el('p'); rows.push(() => level.textContent = `Your AI can now work alone for ${span(g.horizon)}.`); level.style.cssText = 'color:var(--ink);font-weight:800;font-size:18px'; L.append(level);
      if (g.s.stage >= 2 && !g.isPower) {
        const st = el('div', 'stack'); for (const [n, id] of [['Apps', 0], ['Models', 'ownmodel'], ['Chips', 'chip'], ['Memory', 'memory'], ['Power', 'reactor']]) { const mine = !id || g.s.nodes[id]; st.append(el('div', mine ? 'mine' : '', n, el('small', '', mine ? 'yours' : 'rented'))); }
        L.append(st, el('p', '', 'Every layer you rent is a bill. Buy it and the bill becomes income.'));
      }
      for (let s = g.s.stage; s >= 0; s--) {
        L.append(el('h2', '', STAGES[s].name)); const tr = el('div', 'trunk'); L.append(tr);
        for (const n of NODES.filter(n => n.s === s)) {
          const has = !!g.s.nodes[n.id], gone = (n.s >= 6) !== g.isPower, [name, joke] = W.nodes[n.id];
          const b = el(has || gone ? 'div' : 'button', 'node' + (has ? ' has' : ''), el('b', '', name), el('small', '', joke));
          if (!has && gone) b.append(el('em', '', 'Never bought. Money is gone now.')); else b.append(el('em', '', effect(n)));
          if (!has && !gone) { b.append(el('span', 'price', money(n.cost))); b.onclick = () => { wake(); g.buyNode(n.id); }; rows.push(best => { b.classList.toggle('can', n.cost <= g.s.cash); b.classList.toggle('pick', !!best && best.id === n.id); }); }
          tr.append(b);
        }
      }
    },
    rivals(L) {
      const at = g.s.rivals;
      const add = (k) => { const r = RIVALS[k], w = W.rivals[r.id]; L.append(el('div', 'rival' + (k < at ? ' done' : ''), el('b', '', w[0]), el('span', '', w[2]))); };
      const top = g.isPower ? RIVALS.length : RIVALS.findIndex(r => r.w);
      L.append(el('p', '', 'Everyone you have passed, and everyone you have not. The companies are made up; the numbers follow real ones from 2024 to 2026.'));
      for (let k = top - 1; k >= at; k--) add(k);
      const v = el('span'); L.append(el('div', 'rival you', el('b', '', 'You'), v)); rows.push(() => v.textContent = g.isPower ? sci(g.income) + ' W' : '$' + short(g.income * YEAR) + ' a year');
      for (let k = at - 1; k >= 0; k--) add(k);
    },
    shelf(L) {
      const all = [...MAKERS.map(m => ({ id: 'm' + m.i, s: m.stage, svg: ICON.maker(m.i), w: W.makers[m.i] })), ...NODES.map(n => ({ id: n.id, s: n.s, svg: ICON.node(n.s, NODES.filter(q => q.s === n.s).indexOf(n)), w: W.nodes[n.id] }))];
      const have = all.filter(a => g.s.shelf[a.id]).length;
      L.append(el('p', '', have ? `${have} of ${all.length} collected. Tap one for the real story behind it.` : 'Everything you build ends up here, with the real story behind it.'));
      const o = all.find(a => a.id === open); if (o) L.append(el('div', 'story', el('b', '', o.w[0]), el('p', '', o.w[2])));
      for (let s = 0; s < 8; s++) {
        const mine = all.filter(a => a.s === s); if (!mine.some(a => g.s.shelf[a.id])) continue;
        L.append(el('h2', '', STAGES[s].name)); const grid = el('div', 'shelf'); L.append(grid);
        for (const a of mine) { const got = g.s.shelf[a.id], b = el('button', got ? '' : 'none', icon(got ? a.svg : ICON.none), got ? a.w[0] : 'Not yet'); b.disabled = !got; b.setAttribute('aria-expanded', open === a.id); b.onclick = () => { open = open === a.id ? null : a.id; lastKey = ''; }; grid.append(b); }
      }
    }
  };
  function askUniverse() {
    dialog('It made you a universe', ['It has read everything, owned everything and lit every star. There was only one thing left to build.', 'You will begin again inside it, with one old monitor. Income is doubled for good, your shelf stays, and it will remember you.'],
      [['Say hi again', () => { if (!g.newUniverse()) return; for (const e of g.drain()) handle(e); }], ['Stay a little longer']]);
  }
  function lists() {
    const s = g.s, key = [tab, s.stage, amount, Object.keys(s.nodes).length, s.rivals, s.ready, open, Object.keys(s.shelf).length, s.universes, s.epoch].join();
    const L = $('list');
    if (key !== lastKey) {
      const sameTab = lastKey.split(',')[0] === tab, y = L.scrollTop, f = [...L.querySelectorAll('button')].indexOf(document.activeElement);
      lastKey = key; rows = []; L.replaceChildren(); views[tab](L); L.scrollTop = sameTab ? y : 0;
      if (f >= 0) (L.querySelectorAll('button')[f] || L).focus({ preventScroll: true });
    }
    const best = s.stage >= TUNE.suggestStage ? g.best(false) : null; rows.forEach(f => f(best));
    const n = g.nodesOpen().filter(n => n.cost <= s.cash).length, c = $('treeCount'); c.hidden = !n; c.textContent = n;
  }

  /* ---------- the counter ---------- */
  let breaking = 0, frozen = '';
  function hud() {
    const s = g.s, shown = breaking > 0 ? 5 : s.stage, st = STAGES[shown];
    root.dataset.stage = shown; root.classList.toggle('breaking', breaking > 0);
    $('stageName').textContent = st.name;
    $('clock').textContent = shown >= 6 ? 'It stopped counting days' : 'Day ' + Math.floor(s.run + 1).toLocaleString('en-US');
    if (breaking > 0) { $('sign').textContent = '$'; $('cash').textContent = frozen; $('rate').textContent = 'Money is over'; }
    else {
      $('sign').textContent = g.isPower ? '' : '$'; $('cash').textContent = g.isPower ? sci(s.cash) + ' J' : short(s.cash, s.stage === 0 ? 2 : 0);
      const lost = Math.round(s.churn * 100); $('rate').textContent = each(g.flow);
      if (lost >= 3) { const m = document.createElement('small'); m.textContent = `  −${lost}% leaving. Ship something`; $('rate').append(m); }
    }
    $('goalBar').style.transform = `scaleX(${breaking > 0 ? 1 : g.progress})`;
    $('goalText').textContent = s.ready ? 'It has made you something' : 'Next: ' + st.goalText;
    if (s.stage < TUNE.promptsYouStage) $('tapGain').textContent = popText(g.tapValue);
    const e = s.event, E = $('event'); E.hidden = !e || !$('banner').hidden;
    if (e) { const w = W.events[e.id]; $('eventName').textContent = w[0]; $('eventText').textContent = e.gift ? '+' + money(e.gift) + '. ' + w[1] : e.safe ? w[2] : w[1]; $('eventBar').style.transform = `scaleX(${Math.max(0, e.left / e.secs)})`; E.classList.toggle('bad', !e.good); }
    const o = $('banner').hidden && !breaking && s.offer; $('offer').hidden = !o; $('says').hidden = !!o && g.s.stage < TUNE.promptsYouStage;
    if (o) { $('offerText').textContent = (s.stage >= 6 ? 'I would like ' : 'I want to buy ') + label(o) + ' for ' + money(o.cost) + '.'; $('yes').textContent = `Approve (${Math.ceil(o.left)})`; }
  }

  /* ---------- what just happened ---------- */
  let lastAi = 0;
  function handle(e) {
    if (e.type === 'buy') {
      if (e.doubled) { if (e.by !== 'ai' && e.by !== 'silence') { S.double(); speak(`${g.s.owned[e.i]} × ${makerName(e.i)}. Each one now earns twice as much.`); feel('oh', 1.5); } }
      else if (e.by === 'you' || e.by === 'approved') S.buy();
      if (e.by === 'ai' && now - lastAi > 14) { lastAi = now; speak(pick(W.aiBought).replace('{x}', makerName(e.i))); }
      if (e.by === 'silence') speak(pick(W.silence).replace('{x}', label({ kind: 'maker', i: e.i, n: e.n })));
      if (e.first && e.by === 'you') feel('oh', 1.5);
    } else if (e.type === 'node') { S.node(); feel('oh', 1.5); if (e.by === 'silence') speak(pick(W.silence).replace('{x}', W.nodes[e.id][0])); else speak(W.nodes[e.id][1]); }
    else if (e.type === 'refused') speak(pick(W.refused));
    else if (e.type === 'rival') { const w = W.rivals[e.id]; S.rival(); banner('Passed', w[0], w[1]); }
    else if (e.type === 'event') { const ev = g.s.event; ev && ev.good ? S.good() : S.bad(); feel(ev && ev.good ? 'smile' : 'oh', 4); }
    else if (e.type === 'stage') {
      const [a, b] = W.stageUp[e.stage], end = () => { SCENE.zoomTo(g.s.stage); S.stage(); talkReset(); clearBanners(); queue.push({ small: 'New stage', big: a, text: b, secs: 7 }); lastKey = ''; };
      if (e.stage === 6) { frozen = '120,000,000,000,000'; breaking = 2.7; S.snap(); afterBreak = end; } else end();
      save(true);
    } else if (e.type === 'ready') { S.stage(); lastKey = ''; tab = 'build'; tabs(); askUniverse(); save(true); }
    else if (e.type === 'universe') { clearBanners(); SCENE.zoomTo(0); S.stage(); lastKey = ''; open = null; tab = 'build'; tabs(); talkReset(); begin(); save(true); }
  }
  let afterBreak = null;
  function speak(t) { if (g.s.stage >= TUNE.promptsYouStage) pendingQ = true; say(t, g.s.stage >= 6 ? 4 : 7); }

  /* ---------- loop ---------- */
  let now = performance.now() / 1000, slow = 0, saveIn = 5, cloudIn = 45;
  function step(dt) {
    let left = dt; while (left > 0 && !breaking) { const d = Math.min(0.25, left); g.tick(d); left -= d; }
    if (breaking > 0 && (breaking -= dt) <= 0) { breaking = 0; root.classList.remove('breaking'); afterBreak?.(); afterBreak = null; }
    for (const e of g.drain()) handle(e);
  }
  function frame(ms) {
    const t = ms / 1000, dt = Math.min(Math.max(0, t - now), 5); now = t;
    step(dt); runBanner(dt);
    if (saysTimer > 0 && (saysTimer -= dt) <= 0) { $('says').textContent = ''; if (g.s.stage >= TUNE.promptsYouStage) { say(script[0], 1e9); pendingQ = false; } }
    press = Math.max(0, press - dt);
    const own = g.s.owned, st = g.s.stage, b = st < 6 ? st * 3 : MONEY_MAKERS + (st - 6) * 4;
    if (t > moodUntil) mood = ['flat', 'smile', 'smile', 'smile', 'flat', 'stern', 'flat', 'smile'][st];
    const drawn = breaking > 0 ? 5 : st, bb = drawn < 6 ? drawn * 3 : b;
    SCENE.draw(t, dt, { a: own[bb], b: own[bb + 1], c: own[bb + 2], d: drawn >= 6 ? own[bb + 3] : 0, typed: st < 4 ? script[0].slice(0, typed) : '', press: press > 0, taps: g.s.taps, mood });
    if ((slow -= dt) <= 0) { slow = 0.1; hud(); lists(); }
    if ((saveIn -= dt) <= 0) { saveIn = 5; save(false); }
    if ((cloudIn -= dt) <= 0) { cloudIn = 45; save(true); }
    requestAnimationFrame(frame);
  }

  /* ---------- input ---------- */
  function tabs() { document.querySelectorAll('nav button').forEach(b => { const on = b.id === 't-' + tab; b.setAttribute('aria-selected', on); b.tabIndex = on ? 0 : -1; }); $('list').setAttribute('aria-labelledby', 't-' + tab); }
  document.querySelectorAll('nav button').forEach((b, i, all) => {
    b.onclick = () => { wake(); tab = b.id.slice(2); open = null; tabs(); slow = 0; };
    b.onkeydown = e => { const d = { ArrowRight: 1, ArrowLeft: -1 }[e.key]; if (d) { const n = all[(i + d + 4) % 4]; n.focus(); n.click(); } };
  });
  $('tap').onpointerdown = e => { if (e.button) return; tap(); };
  $('tap').onclick = e => { if (e.detail === 0) tap(); };          // keyboard and screen readers
  $('scene').onpointerdown = e => { if (!e.button) tap(); };
  $('event').onpointerdown = tap; $('event').onclick = e => { if (e.detail === 0) tap(); };
  $('ansA').onclick = () => answer(0); $('ansB').onclick = () => answer(1);
  $('yes').onclick = () => { wake(); g.approve(); }; $('no').onclick = () => { wake(); g.refuse(); };
  $('banner').onclick = () => { bannerLeft = 0; $('banner').hidden = true; };
  $('menu').onclick = menu;
  const showSound = () => $('sound').setAttribute('aria-pressed', soundOn);
  $('sound').onclick = () => { soundOn = !soundOn; try { localStorage.setItem(KEY + '-sound', soundOn ? 'on' : 'off'); } catch {} showSound(); wake(); };
  addEventListener('keydown', e => {
    if (e.repeat || e.ctrlKey || e.metaKey || e.altKey || $('box').open) return;
    const focusUsesIt = (e.key === ' ' || e.key === 'Enter') && document.activeElement?.closest('button');
    if (e.key.length === 1 && !focusUsesIt) { if (e.key === ' ') e.preventDefault(); tap(); }
  });
  let hiddenAt = 0;
  document.addEventListener('visibilitychange', () => { if (document.hidden) { hiddenAt = Date.now(); save(true); } else if (hiddenAt) { g.s.savedAt = hiddenAt; hiddenAt = 0; welcomeBack(); } });
  addEventListener('pagehide', () => save(false));

  /* ---------- start ---------- */
  function start(kept) {
    const k = read(kept?.save); if (k && ahead(k, g.s) > 0) g = new Game({ ...k, offer: null });
    SCENE.init($('scene')); SCENE.stage = g.s.stage; showSound(); tabs(); talkReset(); begin();
    if (!g.s.taps && !g.s.universes) say('...', 1e9);
    welcomeBack(); hud(); lists(); requestAnimationFrame(t => { now = t / 1000; frame(t); }); openCloud();
  }
  const hot = window.claude?.hot;
  hot?.snapshot?.(() => ({ save: plain() }));
  if (hot?.ready) hot.ready(start); else start(hot?.data);
  if (location.hash === '#debug') window.DEBUG = { get g() { return g; }, step, adopt };
}
