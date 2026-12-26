# Iguana Run

100 iguana hatchlings, one mad dash. Dig out of the nest, sprint the beach past racer snakes and
hawks, then swim the surf channels past reef sharks, morays and sea lions to the feeding rock.
Around 5 to 10 make it.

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
| Freeze (snakes lose you) / dive under breakers | FREEZE / DIVE | F |

Rocks give cover from hawks.

## Layout

- `sim/`: the match, fixed 30 Hz, no rendering, so a headless server can run it.
- `view/`, `shaders/`: camera, crowd, world, HUD, sound.
- `tests/balance.gd`: bot matches: `godot --headless --path . -s tests/balance.gd -- 6 1`
- `tools/shot.sh`: scripted screenshots. `tools/pipeline/`: scripts that prepared the assets (reference only).
- Wave maths is duplicated in `sim/course.gd` and `shaders/waves.gdshaderinc`; change both together.

## Credits

Creature models from Sketchfab via Objaverse, listed there as CC BY, all modified (decimated, retinted, rebaked).
Confirm each licence on its page before a commercial release.

| Used as | Model | Author |
|---|---|---|
| Iguana | [Lizard](https://sketchfab.com/3d-models/2405fa5c4338474ebb646a21aaf81f2d) | Froggreen |
| Hawk | [White Eagle Animation Fast Fly](https://sketchfab.com/3d-models/30203bf39e5145f19c79e83c550139d3) | GremorySaiyan |
| Shark | [Model 9A Blacktip Shark](https://sketchfab.com/3d-models/3bdfcf9c47134d4b9dc9888963622be9) | DigitalLife3D |
| Moray | [Model 71A American Eel](https://sketchfab.com/3d-models/222b6b95698a438da7562d44766376c3) | DigitalLife3D |
| Snake | [Snake Animate](https://sketchfab.com/3d-models/b386cde691a5419b847b2730ac652371) | yaman.serhan |
| Sea lion | [Seal for my underwater scene](https://sketchfab.com/3d-models/dbbd4acc6cff45aca9821cf65ea06a90) | annclid |

Sky, ground, rocks and driftwood: Poly Haven (CC0). Font: Saira Condensed (OFL, `assets/fonts/OFL.txt`).
Sound is synthesised for this game.
