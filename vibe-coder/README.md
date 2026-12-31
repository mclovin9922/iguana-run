# Vibe coder simulator

An idle game about an AI that grows from one old monitor to a galaxy. Open `index.html` in a browser; there is no build step.

| File | What it holds |
| --- | --- |
| `config.js` | Every tuning number: prices, pacing, events, stage goals |
| `words.js` | Every joke, name and real-world story, parody company names included |
| `game.js` | The rules. No drawing or sound, so it also runs in Node |
| `scene.js` | The eight places and the zoom between them |
| `icons.js` | The money-maker pictures |
| `ui.js`, `style.css` | The page, sound and saving |

`node tools/simulate.js` plays the game with a sensible player and prints how long each stage takes.
Pacing is set by `payback` in `config.js`, one number per stage. Try values without editing:

    node tools/simulate.js payback=20,400,160,1000,4500,9000,3000,14000
