# Iguana Run

100 iguana hatchlings, one mad dash. Dig out of the nest, sprint the beach past racer snakes and
hawks, squeeze through the gullies, cross open ground under a bow hunter, swim the surf past reef sharks, morays and
sea lions, then climb through rockfall and blowholes to the arch on the green summit. Around 5 to 10 make it.

Built in Godot 4.8. Currently one human plus 99 bots; online lobbies are not built yet.

## Run

- Open the folder in Godot 4.8 and press play.
- Web build: `godot --headless --path . --export-release Web build/web/index.html && python3 tools/split_pack.py`
  (the second step lets a browser download only the texture format it can use)
- iOS: the `iOS` export preset has a placeholder team ID and has never been exported or run.

## Controls

| | Touch | Keyboard |
|---|---|---|
| Dig out / fight free | tap | Space |
| Move | left stick | WASD |
| Sprint | SPRINT | Shift |
| Leap / dart (briefly untouchable) | LEAP / DART | Space |
| Dig in (sand only; birds lose you, let go to burst out) | hold DIG | hold F |
| Bite and roll: pull a neighbour over you (button shows when one is in reach) | tap | E |
| Look around (you keep running the way you were; let go to swing back) | drag on the right, off the buttons | |
| Pause, start again or leave | pause button, top right | Esc or P |
| Look behind | hold the U-turn button | hold Q |
| Dive, and come back up (you never surface by yourself) | tap DIVE / SURFACE | F |

Rocks give cover from hawks.

## Layout

- `sim/`: the match, fixed 30 Hz, no rendering, so a headless server can run it.
- `view/relief.gd`: the lumps and craters on the sand, shared by the ground shader and by everything that stands on it.
- `view/rig.gd`: the one camera controller (following, looking round, framing a hunter, staying out of scenery). `view/inset.gd`: the round view through a shark's or sea lion's eyes.
- `docs/SOUNDS.md`: every sound, what it is for, and which are placeholders.
- `view/phys.gd`: limp bodies, clods and stones. Looks only; it never changes a result.
- `maps/beach/herd.gd`: the unnamed crowd that streams past one player. Not among the 100; each client would run its own.
- `view/`, `shaders/`: camera, crowd, world, HUD, sound.
- `view/grip.gd`, `shaders/grip.gdshaderinc`: how talons, coils and jaws fit a lizard, and how its body dents under them.
- `view/tracks.gd`: the sand height map that feet, tails, snakes and bodies press into.
- `view/scatter.gd`: rocks and cliffs in batches, each copy only as detailed as its size on screen needs.
- `tests/bench.gd`: cost of a simulation tick. `-- --shot=beach2 --load=1` prints what a scene costs to draw.
- `tests/grabs.gd`: the rules on being caught (third grab, outright killers and their warnings, bite and roll). `-- 3 1` for three matches, `-- 0 1` for the hand-made cases only
- `tests/balance.gd`: bot matches: `godot --headless --path . -s tests/balance.gd -- 6 1`
- `tools/shot.sh`: scripted screenshots. `tools/pipeline/`: scripts that prepared the assets (reference only).
- Wave maths is duplicated in `maps/beach/course.gd` and `shaders/waves.gdshaderinc`; change both together.

## iPhone builds

`.github/workflows/testflight.yml` builds the app on a GitHub Mac and sends it to TestFlight whenever
`tools/ios/release.txt` changes: put the version and a few words there. It needs four repository secrets:
`APPLE_TEAM_ID`, `APPLE_KEY_ID`, `APPLE_ISSUER_ID` and `APPLE_KEY_P8` (an App Store Connect API key with Admin access).
Without them it only checks that the app compiles. Shader colours are painted in sRGB and must end in `to_light()`
(`shaders/gamma.gdshaderinc`), or the phone shows them too bright.

## Maps

Each map is a folder in `maps/` with a `map.gd` that extends `GameMap`. The picker finds it by looking, so adding one changes nothing else. It supplies:

- `ground()`: a `Ground` (`sim/ground.gd`): heights, rocks, walls, slabs overhead, where you can dig, water, edges, deadly places, where the sun is. Numbers only.
- `rules()`: a `MatchSim` with who plays, where they start, what hunts them, hazards, how bots think, and a `Goal` (`sim/goal.gd`: reach, steal, hold or survive). Scoring, the hawk and the end card only ask the goal.
- `world()`: a `World` (`view/world.gd`): sky, light, models, weather, background sound.

- `maps/beach`: the gauntlet, as a lizard or as the hawk.
- `maps/resort`: teams of two fill a stash in their own burrow, and rob the others (`Tune.RESORT_TEAMS`, 2 to 8). As a lizard, or as the hawk. `resort_sim.gd` is the rules, `resort_bots.gd` the bots, `resort_world.gd` what is drawn. Test: `tests/resort.gd`.
- `maps/hill`: king of the hill, on a volcano. Hold a tilting slab of rock on the lava, alone, for 40 seconds in all. `crater_ground.gd` is the shape and where the lava is, `hill_sim.gd` the rules and the bots, `crater_world.gd` what is drawn. The ring round the slab and the light over it say whose it is: beating gold is free, steady gold is you, orange somebody else, red contested. `zone()` in the sim tells `view/rig.gd` when to use the camera for holding it. The sky and stone come from `tools/pipeline/fire_sky.py` and Poly Haven, the blows from `tools/pipeline/snd9.py`. The score is worn as burning spines (`assets/creatures/crest.res`, made by `tools/pipeline/crest.gd`). `tests/hill.gd` checks every rule; `tests/hill.gd -- play <matches> <seed>` plays whole matches and prints how long each took, how long the winner held on, and what settled it. The game writes the same line to `user://king_of_the_hill.jsonl` after every match.
- `maps/bones`: infection. One of ten is a snake; whoever is eaten comes back as another, out of a hole. The last lizard wins, or all of them if the sun comes up. `bones_ground.gd` is the walls, cracks only a snake fits through, holes, loose bones and what caves in; `infect_sim.gd` the rules, what a snake can sense (`senses`, the same for bots and players) and the bots; `bones_world.gd` what is drawn. `sim/snake_body.gd` dresses a seat as a snake. `tests/bones.gd` checks every rule; `-- play <rounds> <seed>` plays whole ones.

Each finished round adds a line to `user://infection.jsonl`: length, how it ended, escapes, pile-ons, rescues, trips through the holes, blocks.

The last three share `sim/arena_sim.gd` (bots that find their way round anything) and `view/arena_world.gd` (props, ground, the light going). `tests/arena.gd -- <map> <matches> <seed> [hunt]` plays whole matches with nobody at the controls; `tools/else_trap.py` finds an `else` that hangs on the wrong `if`.

One map is loaded at a time; `-- --shot=maps` swaps them and prints what memory is left. `--map=<folder>` starts on one.

## Weather
Each match rolls a sky from its map's `skies`. What it does to the match is in `Tune.WEATHER` and `sim/weather.gd`; how it looks is in `view/gale.gd`.
`-- --sky=STORM` forces one (CLEAR, STORM, THUNDER, DUST, FOG, HEAT, EMBERS). Tests: `WX=STORM gd --headless --path . -s tests/balance.gd -- 2 1`.

Loose things to kick about are `litter` in a map's `map.gd` and are only for show (`view/loose.gd`).

## Replays

`view/tape.gd` keeps the last seconds as numbers. `view/replay.gd` puts them into an empty match and films that from the hunter's side; the real match is never touched. `tests/replay.gd` compares the two tick by tick. `view/film.gd` draws the replay again off screen for sharing and `tools/ios/share/share.mm` turns it into a video on the phone. Everything to tune starts with `REPLAY_` or `CLIP_`.

## Flying the hawk
On the beach birds and lizards are in the same match: 100 lizards, 6 birds flown by players (bots for now) and a few wild hawks. ANY on the title screen puts you in as whatever comes up, never more than three lizards in a row; LIZARD and HAWK are for testing. On the other maps pick HAWK. The stick turns; hold the lower button to dive and let go to pull up; hold the upper one to flap; drag on the right to look, or hold the U-turn to look behind. Keyboard: A/D, Space, Shift, Q. Grab a lizard in a dive, then climb until it is finished. Diving into the sand costs two seconds on the ground.

- `sim/driver.gd` is who controls an animal: it only fills in an `input`. No driver means a person does.
- `sim/pred_body.gd` is what a driven predator can do; `sim/hawk_body.gd` is the first. A predator without a body runs its old routine in `match_sim.gd`, so lizard mode is untouched.
- `sim/hawk_bot.gd` flies a hawk with the same controls a person has.
- `tests/hawk.gd` flies whole rounds three ways (blind, clumsy, careful). `tests/same.gd` prints fingerprints of lizard matches: they must not change unless lizard mode is meant to.
- `sim/gunner.gd` is the men on the cliffs who shoot at birds: two shotguns and a bow. They aim ahead of you, so holding your course gets you hit and swerving or dropping gets you clear. `tests/guns.gd` measures that.
- Hold a dive over deep water and the bird goes under. Sharks and sea lions near the splash come for it: `_after_bird` in `sim/match_sim.gd`.
- `tests/lobby.gd` plays whole matches with everybody in them. When the birds eat too well, snakes and sea hunters get short-sighted (`KEEN_LEAST`), so 5 to 10 lizards still make it.
- Everything to tune starts with `GUN_`, `LOBBY_`, `BIRD_` or `FEAR_` in `sim/tune.gd`.

## Credits

Models from Sketchfab, CC BY unless marked CC0, all modified (resculpted, decimated, retinted, rebaked). Each licence was
read from Sketchfab on 2026-12-26 and allows commercial use; CC BY needs the author credited in the released game.

| Used as | Model | Author |
|---|---|---|
| Iguana | Rebuilt on our own mesh and rig from the scan [Spiny-tailed Iguana](https://sketchfab.com/3d-models/none-a0c89ae010d044e0b1d4a6ae3ceafd12) | RISDNaturelab |
| Hawk | Our own model, built feather by feather in `tools/pipeline/hawk.py` | - |
| Shark | [Indonesian Whaler Shark](https://sketchfab.com/3d-models/c8c0853a047e4fefa0ce98be353bcf6a) (CC0 scan) | ffishAsia-and-floraZia |
| Moray | [Brutal Moray, Gymnothorax kidako](https://sketchfab.com/3d-models/f7b2e7e06e454392bf7d7ab739658d57) (CC0 scan) | ffishAsia-and-floraZia |
| Bow hunter | [Cult Member](https://sketchfab.com/3d-models/0de7496d24ff4bef81a6937005ce34c1) | DivyeSh.PanchAl |
| Snake | Our own model, `tools/pipeline/racer.py` | - |
| Sea lion | Our own model, `tools/pipeline/sealion.py` | - |
| Resort: cat | [Somali Cat Animated](https://sketchfab.com/3d-models/e185c3fd92b64c32b4515a32b29252fc) | DreamNoms |
| Resort: staff | [Man Woman Walk](https://sketchfab.com/3d-models/bbaa566445074509a32ef5059a9d0bc2) | iko.gazette |
| Resort: parasol | [Parasol](https://sketchfab.com/3d-models/6f799e5d14dd4ca28976c79e40b53fd6) | kceefer2006 |
| Resort: lounger | [Sun lounger 3D](https://sketchfab.com/3d-models/974e74f55bbd4dc9a85c4a48fc987a18) | rodestrela |
| Resort: lobster | [Lobster](https://sketchfab.com/3d-models/lobster-3ab14e5ce84141cda62c3405d8086157) (CC BY 4.0) | Ant Gregory (MrRat) |
| Resort: broom | [ATOM RPG Low-poly broom](https://sketchfab.com/3d-models/atom-rpg-low-poly-broom-2661b18596534962ac08879972721c00) (CC BY 4.0) | KIFIR |
| Boneyard: small skeleton | [Horse Skeleton](https://sketchfab.com/3d-models/eaca504567604e879b8ab2cf2763025e) | diegoluga |
| Boneyard: whale | [Skeleton - North Atlantic Right Whale](https://sketchfab.com/3d-models/5c8664c56f9a4cf3ae6d9b8ec33b8dba) | technoscience3d |
| Boneyard: tombstones | [Old Tomb Stone](https://sketchfab.com/3d-models/61efa3d7ae784337b28f1c2bc8db3d52) | myvirtualworld |
| Boneyard: skull (CC0) | [T. rex skull](https://sketchfab.com/3d-models/cf48487de55d454b8adc92dce2840a0d) | DigitalAtlasOfAncientLife |

Skies, ground, cliffs, rocks, driftwood, the boneyard's statues, and the resort's food, planters, chairs, cart and paving: Poly Haven (CC0). Font: Saira Condensed (OFL, `assets/fonts/OFL.txt`).
Effects are synthesised for this game. Music was generated with ACE-Step 1.5 (MIT licensed).
The screams are real people, recorded and released as CC0 on Freesound, taken from the FSD50K set:
ids 257691, 243376, 149825, 178313, 132828, 391362, 131709, 396799, 243380, 249791, 345450, 343965, 203594,
345933, 343891, 336538, 344047, 220311, 68136, 241591, 336537, 344416, 344415, 344407, 344417, 234335.
`tools/pipeline/screams.py` trims and treats them. The spoken lines, grunts, cheers and laughs come from the same place, all CC0:
ids 321230, 166154, 353086, 343915, 343954, 343948, 345463, 345466, 172080, 256603, 319104, 399626, 332451, 67627, 346869,
45603, 45604, 162263, 161967, 134696, 241581, 161340, 333360, 395828, 421690, 241578, 241583, 353104, 343872, 343887, 242628,
242629, 241549, 241495, 343952, 241577, 351598, 241484, 218893, 218895, 343957, 343877, 353103, 242636, 345423, 345424,
155892, 340363, 274510, 343878, 343909, 318078, 166135, 166138, 343964, 343969, 343967, 242645, 241471.
`tools/pipeline/speech.py` treats those.
