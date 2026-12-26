# Iguana Run

100 iguana hatchlings, one mad dash. Dig out of the nest, sprint the beach past racer snakes and
hawks, squeeze through the gullies, cross open ground under a bow hunter, swim the surf past reef sharks, morays and
sea lions, then climb through rockfall and blowholes to the arch on the green summit. Around 5 to 10 make it.

Built in Godot 4.8. Currently one human plus 99 bots; online lobbies are not built yet.

## Run

- Open the folder in Godot 4.8 and press play.
- Web build: `godot --headless --path . --export-release Web build/web/index.html`
- iOS: the `iOS` export preset has a placeholder team ID and has never been exported or run.

## Controls

| | Touch | Keyboard |
|---|---|---|
| Dig out / fight free | tap | Space |
| Move | left stick | WASD |
| Sprint | SPRINT | Shift |
| Leap / dart (briefly untouchable) | LEAP / DART | Space |
| Freeze (snakes lose you) | hold FREEZE | hold F |
| Dive, and come back up (you never surface by yourself) | tap DIVE / SURFACE | F |

Rocks give cover from hawks.

## Layout

- `sim/`: the match, fixed 30 Hz, no rendering, so a headless server can run it.
- `sim/herd.gd`: the unnamed crowd that streams past one player. Not among the 100; each client would run its own.
- `view/`, `shaders/`: camera, crowd, world, HUD, sound.
- `tests/balance.gd`: bot matches: `godot --headless --path . -s tests/balance.gd -- 6 1`
- `tools/shot.sh`: scripted screenshots. `tools/pipeline/`: scripts that prepared the assets (reference only).
- Wave maths is duplicated in `sim/course.gd` and `shaders/waves.gdshaderinc`; change both together.

## Credits

Models from Sketchfab, CC BY unless marked CC0, all modified (resculpted, decimated, retinted, rebaked). Each licence was
read from Sketchfab on 2026-12-26 and allows commercial use; CC BY needs the author credited in the released game.

| Used as | Model | Author |
|---|---|---|
| Iguana | [Lizard](https://sketchfab.com/3d-models/2405fa5c4338474ebb646a21aaf81f2d) | Froggreen |
| Hawk | [White Eagle Animation Fast Fly](https://sketchfab.com/3d-models/30203bf39e5145f19c79e83c550139d3) | GremorySaiyan |
| Shark | [Indonesian Whaler Shark](https://sketchfab.com/3d-models/c8c0853a047e4fefa0ce98be353bcf6a) (CC0 scan) | ffishAsia-and-floraZia |
| Moray | [Brutal Moray, Gymnothorax kidako](https://sketchfab.com/3d-models/f7b2e7e06e454392bf7d7ab739658d57) (CC0 scan) | ffishAsia-and-floraZia |
| Bow hunter | [Cult Member](https://sketchfab.com/3d-models/0de7496d24ff4bef81a6937005ce34c1) | DivyeSh.PanchAl |
| Snake | [Snake Animate](https://sketchfab.com/3d-models/b386cde691a5419b847b2730ac652371) | yaman.serhan |
| Sea lion | [Seal for my underwater scene](https://sketchfab.com/3d-models/dbbd4acc6cff45aca9821cf65ea06a90) | annclid |

Sky, ground, rocks and driftwood: Poly Haven (CC0). Font: Saira Condensed (OFL, `assets/fonts/OFL.txt`).
Effects are synthesised for this game. Music was generated with ACE-Step 1.5 and voices with Bark, both MIT licensed.
