/* Rules only: no drawing, no sound, no page. Runs in the browser and in Node. */
(function (root) {
  const { TUNE: T, STAGES, HORIZON, NODES, RIVALS, EVENTS, YEAR, MONEY_MAKERS: MM, POWER_MAKERS: PM } = root.CFG;

  const startOf = s => s === 0 ? T.firstRate : s === 6 ? T.startWatts : STAGES[s - 1].goal;
  /* What the tree is expected to have multiplied income by when a stage begins, within the same currency. */
  const treeBefore = s => NODES.filter(n => n.s < s && (n.s >= 6) === (s >= 6)).reduce((m, n) => m * (n.fx.all || 1), 1);

  const lastRate = s => s === 0 ? T.firstRate * T.firstRateStep ** 2 : STAGES[s].goal / T.goalCopies;

  const MAKERS = [];
  STAGES.forEach((st, s) => {
    const count = s < 6 ? MM / 6 : PM / 2;
    const below = s === 0 ? T.firstRate / T.firstRateStep : s === 6 ? T.startWatts / T.goalCopies : lastRate(s - 1);
    for (let k = 0; k < count; k++) {
      const paper = below * (lastRate(s) / below) ** ((k + 1) / count);
      MAKERS.push({ i: MAKERS.length, stage: s, rate: paper / treeBefore(s), cost: paper * T.payback[s] * T.paybackStep ** k, growth: T.costGrowth, power: s >= 6 });
    }
  });

  const round2 = n => { const p = 10 ** (Math.floor(Math.log10(n)) - 1); return Math.round(n / p) * p; };
  STAGES.forEach((st, s) => {
    const list = NODES.filter(n => n.s === s);
    const from = startOf(s) * (s === 0 ? 2 : 1);
    list.forEach((n, k) => { n.cost = round2(from * (st.goal / from) ** ((k + 0.6) / list.length) * T.nodeWait[s]); });
  });
  const nodeById = Object.fromEntries(NODES.map(n => [n.id, n]));

  const fresh = () => ({
    v: 1, epoch: 0, savedAt: 0, played: 0, run: 0, taps: 0, cash: 0, stage: 0,
    owned: Array(MM + PM).fill(0), nodes: {}, shelf: {}, rivals: 0, universes: 0,
    churn: 0, event: null, nextEvent: 60, offer: null, offerGap: 0, autoGap: 0, seenIntro: false
  });

  class Game {
    constructor(state, rng = Math.random) {
      this.s = Object.assign(fresh(), state || {});
      const o = this.s.owned; while (o.length < MM + PM) o.push(0);
      this.rng = rng; this.out = [];
      this.refresh();
    }
    emit(type, data) { this.out.push({ type, ...data }); }
    drain() { const o = this.out; this.out = []; return o; }
    get isPower() { return this.s.stage >= 6; }

    refresh() {
      const e = { all: T.universeBonus ** this.s.universes, tap: 1, share: 0, churn: 1, offline: T.offlineHours, good: 1, gen: {} };
      for (const id in this.s.nodes) {
        const f = nodeById[id]?.fx; if (!f) continue;
        if (f.all) e.all *= f.all;
        if (f.tap) e.tap *= f.tap;
        if (f.tapShare) e.share = T.tapShare;
        if (f.churn !== undefined) e.churn *= f.churn;
        if (f.offline) e.offline += f.offline;
        if (f.good) e.good *= f.good;
        if (f.gen) e.gen[f.gen[0]] = (e.gen[f.gen[0]] || 1) * f.gen[1];
      }
      this.fx = e;
      this.gross = this.isPower ? T.startWatts * e.all : 0;
      for (const m of MAKERS) if (!!m.power === this.isPower) this.gross += this.makerRate(m.i);
    }
    copies(n) { return n * 2 ** T.doubleAt.filter(d => n >= d).length; }
    makerRate(i, n = this.s.owned[i]) { return MAKERS[i].rate * this.copies(n) * (this.fx.gen[i] || 1) * this.fx.all; }

    /* income: what counts towards goals. flow: what lands right now, events included. */
    get income() { return this.gross * (1 - this.s.churn); }
    get flow() { return this.income * (this.s.event ? this.s.event.m : 1); }
    get tapValue() {
      const share = this.income * this.fx.share * (this.fx.tap > 1 ? 1 + (this.fx.tap - 1) * 0.15 : 1);
      return (this.isPower ? 0 : T.tapBase * this.fx.tap) + share;
    }

    cost(i, n = 1) {
      const m = MAKERS[i], g = m.growth;
      return m.cost * g ** this.s.owned[i] * (g ** n - 1) / (g - 1);
    }
    maxBuy(i) {
      const m = MAKERS[i], g = m.growth;
      return Math.max(0, Math.floor(Math.log(this.s.cash * (g - 1) / (m.cost * g ** this.s.owned[i]) + 1) / Math.log(g) + 1e-9));
    }
    nextDouble(i) { return T.doubleAt.find(d => d > this.s.owned[i]); }
    open(m) { return m.stage <= this.s.stage && !!m.power === this.isPower; }
    makers() { return MAKERS.filter(m => this.open(m)); }
    nodesOpen() { return NODES.filter(n => n.s <= this.s.stage && !this.s.nodes[n.id] && (n.s >= 6) === this.isPower); }

    buy(i, n = 1, by = 'you') {
      if (!this.open(MAKERS[i]) || n < 1) return false;
      const c = this.cost(i, n); if (c > this.s.cash) return false;
      const was = this.s.owned[i];
      this.s.cash -= c; this.s.owned[i] += n; this.s.shelf['m' + i] = 1;
      this.s.churn = Math.max(0, this.s.churn - T.churnPerPurchase);
      const doubled = T.doubleAt.some(d => was < d && this.s.owned[i] >= d);
      this.emit('buy', { i, n, by, first: !was, doubled });
      this.after(); return true;
    }
    buyNode(id, by = 'you') {
      const n = nodeById[id];
      if (!n || this.s.nodes[id] || n.s > this.s.stage || (n.s >= 6) !== this.isPower || n.cost > this.s.cash) return false;
      this.s.cash -= n.cost; this.s.nodes[id] = 1; this.s.shelf[id] = 1;
      this.emit('node', { id, by }); this.after(); return true;
    }
    after() { if (this.s.offer) this.s.offer = null; this.refresh(); this.check(); }

    check() {
      const perYear = this.isPower ? 0 : this.income * YEAR;
      while (this.s.rivals < RIVALS.length) {
        const r = RIVALS[this.s.rivals];
        if (r.y ? (this.isPower || perYear >= r.y) : (this.isPower && this.income >= r.w)) {
          this.s.rivals++; this.emit('rival', { id: r.id });
        } else break;
      }
      if (this.s.stage < 7 && this.income >= STAGES[this.s.stage].goal) {
        this.s.stage++;
        this.s.event = null; this.s.offer = null;
        if (this.s.stage === 6) { this.s.cash = 0; this.s.churn = 0; }
        this.refresh();
        this.emit('stage', { stage: this.s.stage });
      } else if (this.s.stage === 7 && this.income >= STAGES[7].goal && !this.s.ready) {
        this.s.ready = true; this.emit('ready', {});
      }
    }

    /* Cheapest route to more income: time to afford it plus time to pay it back. */
    best(affordable) {
      let top = null; const inc = Math.max(this.income, 0.5);
      const consider = (o, cost, gain) => {
        if (gain <= 0 || (affordable && cost > this.s.cash)) return;
        const score = Math.max(0, cost - this.s.cash) / inc + cost / gain;
        if (!top || score < top.score) top = { ...o, cost, score };
      };
      for (const m of this.makers()) {
        const own = this.s.owned[m.i], now = this.makerRate(m.i), next = this.nextDouble(m.i);
        for (const n of next ? [1, next - own] : [1]) consider({ kind: 'maker', i: m.i, n }, this.cost(m.i, n), this.makerRate(m.i, own + n) - now);
      }
      for (const n of this.nodesOpen()) {
        const f = n.fx;
        const gain = f.all ? inc * (f.all - 1) : f.gen ? this.makerRate(f.gen[0]) * (f.gen[1] - 1) : inc * 0.12;
        consider({ kind: 'node', id: n.id, n: 1 }, n.cost, gain);
      }
      return top;
    }
    take(b, by) { return b.kind === 'node' ? this.buyNode(b.id, by) : this.buy(b.i, b.n, by); }

    tap() {
      this.s.taps++;
      const e = this.s.event;
      let v = this.tapValue * (e && e.good ? Math.max(1, e.m) : 1);
      if (e && !e.good) { e.left -= T.tapShortensBadEvent; if (e.left <= 0) this.endEvent(); }
      this.s.cash += v; return v;
    }
    approve() { const o = this.s.offer; if (!o) return false; this.s.offer = null; return this.take(o, 'approved'); }
    refuse() { if (!this.s.offer) return; this.s.offer = null; this.s.offerGap = 12; this.emit('refused', {}); }

    startEvent(id) {
      const list = EVENTS.filter(e => id ? e.id === id : e.from <= this.s.stage && e.to >= this.s.stage);
      if (!list.length) return;
      const e = list[Math.floor(this.rng() * list.length)];
      const safe = e.layer && this.s.nodes[e.layer];
      const good = !!(e.good || safe);
      const secs = e.secs * (good && !e.gift ? this.fx.good : 1);
      if (e.gift) { const g = this.income * e.gift * this.fx.good; this.s.cash += g; }
      this.s.event = { id: e.id, safe: !!safe, good, m: safe ? e.ownedM : e.m, left: secs, secs, gift: e.gift ? this.income * e.gift * this.fx.good : 0 };
      this.emit('event', { id: e.id, safe: !!safe });
    }
    endEvent() { const e = this.s.event; this.s.event = null; this.emit('eventEnd', { id: e.id }); this.gap(); }
    gap() { const [a, b] = T.eventGap; this.s.nextEvent = a + this.rng() * (b - a); }

    tick(dt) {
      const s = this.s;
      s.played += dt; s.run += dt;
      s.cash += this.flow * dt;
      if (s.stage >= T.churnFromStage && !this.isPower) {
        s.churn = this.fx.churn === 0 ? 0 : Math.min(T.churnMax * Math.max(0.5, this.fx.churn), s.churn + T.churnPerSecond * this.fx.churn * dt);
      }
      if (s.event) { s.event.left -= dt; if (s.event.left <= 0) this.endEvent(); }
      else if (s.stage >= 1 && (s.nextEvent -= dt) <= 0) this.startEvent();
      this.runAI(dt);
      this.check();
    }
    runAI(dt) {
      const s = this.s;
      if (s.stage >= T.autoBuyStage && (s.autoGap -= dt) <= 0) {
        s.autoGap = T.autoBuyEvery;
        const share = s.stage >= T.promptsYouStage ? T.godBuyShare : T.autoBuyShare;
        const b = this.best(true);
        if (b && b.kind === 'maker' && b.cost <= s.cash * share) this.take(b, 'ai');
      }
      if (s.stage < T.approveStage) return;
      if (s.offer) {
        if ((s.offer.left -= dt) <= 0) { const o = s.offer; s.offer = null; this.take(o, 'silence'); }
      } else if ((s.offerGap -= dt) <= 0) {
        const b = this.best(false);
        if (b && b.cost <= s.cash && (b.kind === 'node' || b.cost > s.cash * T.autoBuyShare)) { s.offer = { ...b, left: T.approveWait }; s.offerGap = 1; this.emit('offer', {}); }
        else s.offerGap = 1;
      }
    }

    offline(seconds) {
      const secs = Math.min(seconds, this.fx.offline * 3600);
      if (secs < 60 || this.income <= 0) return null;
      const got = this.income * secs * T.offlineShare;
      this.s.cash += got; this.s.event = null; return { secs, got };
    }

    newUniverse() {
      if (!this.s.ready) return false;
      const k = this.s;
      this.s = Object.assign(fresh(), { epoch: k.epoch, played: k.played, taps: k.taps, shelf: k.shelf, universes: k.universes + 1, seenIntro: true });
      this.refresh(); this.emit('universe', { n: this.s.universes }); return true;
    }

    /* How long a job the AI can finish alone, in minutes: moves with the tree nodes you own. */
    get horizon() {
      let log = Math.log(HORIZON[0]);
      for (let s = 0; s < 8; s++) {
        const list = NODES.filter(n => n.s === s), have = s < this.s.stage && s !== this.s.stage ? list.length : list.filter(n => this.s.nodes[n.id]).length;
        log += Math.log(HORIZON[s + 1] / HORIZON[s]) * have / list.length;
      }
      return Math.exp(log);
    }
    get progress() {
      const s = this.s.stage, goal = STAGES[s].goal, from = s === 0 ? 0.8 : s === 6 ? T.startWatts : STAGES[s - 1].goal;
      return Math.max(0, Math.min(1, Math.log(Math.max(this.income, 1e-9) / from) / Math.log(goal / from)));
    }
  }
  root.GAME = { Game, MAKERS, nodeById, fresh };
})(typeof window !== 'undefined' ? window : globalThis);
