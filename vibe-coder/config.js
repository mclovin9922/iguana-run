/* Every tuning number and every word in the game lives in config.js and words.js.
   Change values here, then run: node tools/simulate.js */
(function (root) {
  const YEAR = 365, MONTH = 365 / 12;

  const TUNE = {
    // Money-makers (stages 1-6). One real second is one game day, so rates are dollars a day.
    // A stage's last maker is sized so about goalCopies units of it reach the goal; the others step up evenly to it.
    goalCopies: 150,
    firstRate: 1, firstRateStep: 3.83,   // stage 1 is set by hand: $1, $3.83, $14.67 a day
    payback: [20, 400, 160, 1000, 4500, 4500, 3000, 14000], // seconds for one copy to pay for itself. THE PACING DIAL, one per stage
    paybackStep: 1.2,        // each later maker in a stage takes this many times longer
    costGrowth: 1.15,        // every extra copy costs this much more
    doubleAt: [10, 25, 50, 100, 200, 300, 400],

    // Power-makers (stages 7-8). Rates are watts.
    startWatts: 2e13,        // humanity's whole supply, which the AI inherits

    // Tapping
    tapBase: 1,
    tapShare: 0.03,          // share of a second's income per tap, once "Make It Pop" is bought

    // Tree nodes: cost = this many seconds of the income expected at that point in the stage
    nodeWait: [6, 20, 100, 200, 200, 500, 250, 400],

    // Customers drift away; shipping things wins them back
    churnFromStage: 1,
    churnMax: 0.24,
    churnPerSecond: 0.002,
    churnPerPurchase: 0.03,

    // AI taking over
    suggestStage: 2,
    autoBuyStage: 3, autoBuyShare: 0.05, autoBuyEvery: 2,
    approveStage: 4, approveWait: 20,
    promptsYouStage: 6, godBuyShare: 0.3,

    // Events
    eventGap: [70, 130],
    tapShortensBadEvent: 1,  // seconds

    // Away from the game
    offlineShare: 0.5, offlineHours: 8,

    universeBonus: 2         // income multiplier for each universe you finish
  };

  // goal is income a day (stages 1-6) or watts (stages 7-8)
  const STAGES = [
    { name: 'Infancy',        goal: 1000 / MONTH, goalText: '$1,000 a month', unit: 'month' },
    { name: 'Assistant',      goal: 3.5e6 / YEAR, goalText: '$3.5M a year',   unit: 'day' },
    { name: 'Builder',        goal: 4e9 / YEAR,   goalText: '$4B a year',     unit: 'hour' },
    { name: 'Agent',          goal: 81e9 / YEAR,  goalText: '$81B a year',    unit: 'second' },
    { name: 'Infrastructure', goal: 463e9 / YEAR, goalText: '$463B a year',   unit: 'second' },
    { name: 'Domination',     goal: 120e12 / YEAR, goalText: '$120T a year',  unit: 'second' },
    { name: 'Expansion',      goal: 4e26,         goalText: 'all the Sun’s power', unit: 'watt' },
    { name: 'Godhood',        goal: 4e37,         goalText: 'a galaxy’s power',    unit: 'watt' }
  ];

  // How long a job the AI can do alone at the END of each stage, in minutes.
  // Stage 1 ends at the real 2023 figure (4 minutes), stage 4 at the real late-2026 one (about 40 hours).
  const HORIZON = [0.03, 4, 60, 480, 2400, 43200, 5.2e6, 5.2e9, 1e16];

  // Tree effects: all = all income x, tap = tap x, gen = [maker index, x], churn = drift x, offline = hours added
  const NODES = [
    // 1 Infancy
    { id: 'neuron', s: 0, fx: { tap: 2 } },
    { id: 'listen', s: 0, fx: { all: 1.2 } },
    { id: 'letters', s: 0, fx: { gen: [0, 3] } },
    { id: 'chess', s: 0, fx: { all: 1.2 } },
    // 2 Assistant
    { id: 'pop', s: 1, fx: { tapShare: 1 } },
    { id: 'gpu', s: 1, fx: { all: 1.2 } },
    { id: 'payer', s: 1, fx: { gen: [3, 3] } },
    { id: 'attention', s: 1, fx: { all: 1.2 } },
    { id: 'viral', s: 1, fx: { good: 2 } },
    // 3 Builder
    { id: 'vibes', s: 2, fx: { all: 1.2 } },
    { id: 'database', s: 2, fx: { gen: [6, 3] } },
    { id: 'fix', s: 2, fx: { churn: 0.4 } },
    { id: 'please', s: 2, fx: { tap: 2 } },
    { id: 'pricing', s: 2, fx: { all: 1.2 } },
    // 4 Agent
    { id: 'sleep', s: 3, fx: { offline: 8 } },
    { id: 'clocked', s: 3, fx: { all: 1.2 } },
    { id: 'ownmodel', s: 3, own: 'Models', fx: { all: 1.35 } },
    { id: 'tenk', s: 3, fx: { gen: [11, 3] } },
    { id: 'reviews', s: 3, fx: { all: 1.2 } },
    // 5 Infrastructure
    { id: 'chip', s: 4, own: 'Chips', fx: { all: 1.35 } },
    { id: 'memory', s: 4, own: 'Memory', fx: { all: 1.35 } },
    { id: 'desert', s: 4, fx: { gen: [13, 3] } },
    { id: 'reactor', s: 4, own: 'Power', fx: { all: 1.35 } },
    // 6 Domination
    { id: 'hands', s: 5, fx: { gen: [15, 3] } },
    { id: 'builders', s: 5, fx: { all: 1.35 } },
    { id: 'elections', s: 5, fx: { all: 1.35 } },
    { id: 'unions', s: 5, fx: { gen: [16, 3] } },
    { id: 'terms', s: 5, fx: { churn: 0 } },
    { id: 'currency', s: 5, fx: { all: 1.5 } },
    // 7 Expansion
    { id: 'launch', s: 6, fx: { all: 2 } },
    { id: 'tides', s: 6, fx: { gen: [19, 4] } },
    { id: 'pluto', s: 6, fx: { tap: 3 } },
    { id: 'shade', s: 6, fx: { all: 3 } },
    { id: 'mirrors', s: 6, fx: { gen: [21, 4] } },
    // 8 Godhood
    { id: 'lightspeed', s: 7, fx: { all: 3 } },
    { id: 'entropy', s: 7, fx: { all: 3 } },
    { id: 'physics', s: 7, fx: { gen: [24, 5] } },
    { id: 'simulate', s: 7, fx: { all: 4 } }
  ];

  // Income a year (or watts) at which each rival is passed. Sources are in the design doc.
  const RIVALS = [
    { id: 'typical', y: 600 }, { id: 'thousand', y: 12000 }, { id: 'baseline', y: 3.5e6 },
    { id: 'repeat', y: 525e6 }, { id: 'blinker', y: 4e9 }, { id: 'openaye', y: 50e9 },
    { id: 'misan', y: 81e9 }, { id: 'sand', y: 187e9 }, { id: 'envy', y: 463e9 },
    { id: 'spend', y: 2.75e12 }, { id: 'clouds', y: 3.516e12 }, { id: 'world', y: 120e12 },
    { id: 'sunlight', w: 1.7e17 }, { id: 'sun', w: 4e26 }, { id: 'galaxy', w: 4e37 }
  ];

  // m = income multiplier while it lasts; layer = the bottleneck you are safe from if you own it
  const EVENTS = [
    { id: 'viral', from: 1, to: 5, secs: 20, m: 3, good: true },
    { id: 'investor', from: 1, to: 4, secs: 6, m: 1, good: true, gift: 20 },
    { id: 'outage', from: 1, to: 4, secs: 20, m: 0.4 },
    { id: 'winter', from: 2, to: 4, secs: 14, m: 0 },
    { id: 'chips', from: 3, to: 5, secs: 25, m: 0.5, layer: 'chip', ownedM: 3 },
    { id: 'memory', from: 4, to: 5, secs: 25, m: 0.5, layer: 'memory', ownedM: 3 },
    { id: 'power', from: 4, to: 5, secs: 25, m: 0.5, layer: 'reactor', ownedM: 3 },
    { id: 'flare', from: 6, to: 7, secs: 20, m: 4, good: true }
  ];

  root.CFG = { TUNE, STAGES, HORIZON, NODES, RIVALS, EVENTS, YEAR, MONTH, MONEY_MAKERS: 18, POWER_MAKERS: 8 };
})(typeof window !== 'undefined' ? window : globalThis);
