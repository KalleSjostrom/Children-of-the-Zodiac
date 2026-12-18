# Handoff: state of the Godot port (2026-12-18, after steps 1–3, modernization phase 0, phases 1, 2, 3, 4.1, 4.2 and 4.4 done and closed, the particles phases P and P2 and the character sprite sheets; phase 4.4: the pilot (the battle's 2D top layer), its rollout's five parts (the battle's enemy, info panels, deck and hand, the texts among its 3D chunks, the card effects that are not particles) and its closing; phase 4.3 done: the input wrapper (closed), the `Game` autoload, audio and saves; step C of the battle: part 1, the battle log and the slides, part 2, the texts, parts 3 and 4, every other motion but the effects', part 5, the effects, part 6, the placement and the camera, and part 7, the logic's move: step C of the battle is done; phase 5's first part, the battle's drawing without the bridge, its second, the dungeons' 3D, and its third, the UI's order)

Conventions: legacy (ported) code follows `docs/PORTING.md`; new code
(scenes, resources, tools, bridge) follows `docs/ARCHITECTURE.md`. The
modernization plan is `docs/MODERNIZATION_PLAN.md`.

## Done

The entries below are in the order the work was done. The `--legacy=`
flags they name for phases 1 to 4.2 (and the particles phases' `particles`
and `dungeon_particles`), the converters and data checks, the `.vil` and
`.map` files and the bridge test are removed since those phases closed
(the modernization's entries "Closing phases 1 to 4.1" and "Closing phase
4.2"), and so are phase 4.4's and the battle effects' `battle_effects` and
`effect_waits` ("Closing phase 4.4"): no code asks for a flag now.

**Source decision.** The downloaded `Children-of-the-Zodiac-master` is an
unfinished refactor (its last commits say "THIS DOESN'T COMPILE"). The port
uses the first commit `a28bc8b` of github.com/KalleSjostrom/Children-of-the-Zodiac,
the last version that ran (OpenGL 2). Its Java source is in
`_java_reference/src/` (UTF-8, ignored by Godot); its assets are in `res/`,
data files in `maps/` (all imported, `file_index.txt` indexes them).

**Framework (hand written, tested):**
- `src/graphics/Graphics.gd` + `GLBackend.gd`: OpenGL 2 emulation (immediate
  mode, matrix stack, glColor/blend/alpha test/depth/cull, lights, fog, display
  lists, gluDisk/gluSphere, original text API with the game's TTF fonts).
  2D → ordered canvas items, 3D → SubViewports with gluPerspective(45, 4/3, 1, 75).
- `GameTexture`, `ImageHandler`, `GraphicHelp`, `ImageGraphics`, `JColor`,
  `Utils3D`, `Object2D`, `TimeHideable`, `battle/Hideable`, `src/organizer/*`,
  `src/input/*`, `src/sound/*`, `src/info/{Values, BattleValues, SoundMap}`,
  `src/story/Fadeable`, `src/util/*`, `src/main/{Main, AutoPlay}.gd`.

**Step 1, package ports: complete.** All 334 classes are ported; no file
starts with `## SKELETON`. Each unit's notes are in `docs/port_notes/<unit>.md`
(factories-landscape, particles-system, particles-bodies, villages, story,
menu, labyrinth, inventory-weather, battle-core, battle-parts, battle-actors,
cards-magic, cards-store; cheater-minigames was ported earlier without notes).

**Step 2, integration: complete.** `tools/check.sh` → `CHECKED 375 scripts,
0 failed`. Cross-unit call sites were checked with new static checks
(`tools/port/calllint.py`, `superinit.py`, `staticinit.py`, `constcheck.py`),
all at 0 issues. Details, fixes and two GDScript-vs-Java pitfalls
(constructors do not chain implicitly; static init runs at load) are in
`docs/port_notes/integration.md`.

**Step 3, runtime testing: main paths work.** Title → new game → story →
first labyrinth, villages, random battles with result screens, a boss battle,
world map, airship, all menu pages, all four building types, a village story,
the game over screen and save/load all run without script errors
(screenshots checked). The test
matrix and commands are in `docs/port_notes/integration.md`; the scripts are
in `tools/autoplay/`.

**Modernization phase 0 (groundwork): done** (`docs/MODERNIZATION_PLAN.md`
section 5; conventions and workflow in `docs/ARCHITECTURE.md`):
- Deterministic runs: `-- --seed=<n>` seeds `J`, every `JRandom` and Godot's
  global generator from one seed; `J.currentTimeMillis()`, `Scheduler`
  (`after`, `sleep`), `GameAction` (key repeat) and `GameCore.enterCheat`
  read a game clock advanced by Main's elapsed time; it implies
  `--fixed-step`; saves come only from the shipped files and go to
  `user://saves_deterministic/`. `--uncapped` drops the 60 FPS cap.
- Parity tool `tools/parity/parity.sh` (+ `diff_shots.gd`, `cases.txt`):
  record AutoPlay screenshot sets, compare them pixel by pixel and compare
  the AutoPlay state logs. Goldens of all 10 cases (176 shots) are in
  `tools/parity/out/golden` (git-ignored; machine specific). A second run
  (`golden2`) and the run after the bridge (`after`) are identical to them,
  shot for shot and log for log.
- Bridge: `main/Main.tscn` is `Main` (Node) → `World`, `LegacyLayer`
  (CanvasLayer 1) / `Canvas` (GLBackend's canvas items), `UI` (2),
  `Transition` (3). `GameMode.create_scene()` / `scene_root`; Main shows the
  current mode's scene under `World` while it is not loading, removes it
  (without freeing) when the mode is suspended or left, and `GameMode` frees
  it in `NOTIFICATION_PREDELETE`. `--legacy=<a,b>` + `Main.is_legacy()` are
  in place for later phases (since phase 4.4's closing no code asks for a
  flag).
- Bridge test (deleted when phase 4.1 closed, 2026-11-06): `--bridge-test`
  + `tools/autoplay/bridge_test.txt` (parity case `bridge_test`) showed
  `tools/bridge_test/BridgeTest.tscn` instead of the world map's background
  tiles (Alares until the phase 1 rollout), through fade-in, walking a road,
  the menu (thumbnail), entering a labyrinth and the menu there (the scene
  was freed at that mode switch).

**Modernization phase 1 (villages as scenes): steps A and B done** for all
63 places and 89 `.vil` variants: the pilot (Zazo, "Zazo - Miner's Home",
plan 6.7) and the rollout (the other 61 places, plan 6.8); conventions in
`docs/ARCHITECTURE.md` section 9. The legacy path is removed (plan 6.9):
the scenes are the village data, edited in Godot.
- Scenes: `scenes/villages/VillageScene.tscn` (layout), one folder per place
  in `scenes/villages/` (base + one inherited scene per `.vil`, stitched
  background PNGs), shared types in `scenes/common/`, SpriteFrames in
  `resources/sprite_frames/`. The converter that made them
  (`tools/import/vil_to_scene.sh`), the data check (`verify_villages.gd`),
  `docs/CONVERTING_VILLAGES.md` and the background tiles are removed (git
  history up to 1e0229df).
- Step A: `VillageLoader.load` builds every place from its scene
  (`VillageScene.load_into`); no `.vil` file is read.
- Step B: the scene draws the world (background, actors, top layer, night,
  particles via `LegacyParticles2D`), also in cutscenes (camera zoom, tint,
  under-actor images); emotions, dialogs, signs, fades and the over-actor
  cutscene images are phase 3's UI nodes. There is no legacy village
  drawing any more (`--legacy=villages` and `--legacy=village_top_layer`
  are gone). Parity against the legacy drawing was identical except
  cutscene zooms (tile seams, rounding) and the always-drawn top layer
  (decision 7); plan 6.8.
- Parity coverage: 117 cases (`tools/parity/cases.txt`): the 17 older ones,
  a tour of every variant a main.bank place reaches (`tour_*`), four
  particle cases and 24 cutscenes (`story_*`). `parity.sh --jobs=<n>` and
  case patterns make a full run about 40 minutes.
- The `.vil` files are deleted (decision 5, 2026-11-06); their names still
  name the variants. Plan 6.9 has what closing the phase removed.
- Dev options: `--start-time=night`, `--status=<name>:<value>`, AutoPlay
  `pos`, `heading`, `guard`, the relative buttons `AHEAD`/`BEHIND`/`ALEFT`/
  `ARIGHT`, `[zoom]` lines; parity `--ignore-world`, `--jobs`; `--seed` runs
  read no game pad; `tools/check.sh` also compiles `scenes/` and `tools/`.

**Modernization phase 2 (dungeons as scenes): steps A and B done** for all
80 floors of `maps/Labyrinth`: the pilot (Forest of Reil--Forest Path and
--Deep Forest, The Great Mine--Tunnel; plan 7.7) and the rollout (the other
77; plan 7.8); conventions in `docs/ARCHITECTURE.md` section 10, the
procedure in `docs/CONVERTING_DUNGEONS.md`:
- Scenes: `scenes/dungeons/DungeonScene.tscn` (layout: `Layout`
  (`DungeonFloor`, builds the walls and, on a floor with a sky, the `Sky`),
  `Environment`, `Objects`, `Weather`, `Rig/Camera`), one inherited scene
  per floor in `scenes/dungeons/<Area>/`, one scene per object kind in
  `scenes/dungeon_objects/`, layouts in `resources/dungeon_layouts/`, styles
  in `resources/dungeon_styles/` (20 area styles, 23 floors with their
  own), SpriteFrames in `resources/sprite_frames/labyrinth/`. Made by
  `tools/import/map_to_scene.sh --all` (deterministic; 134 warnings, none an
  error, among them 10 hinder door links with a NUL byte in their `.map`
  line).
- Step A: `MapLoader` builds every floor from its scene
  (`DungeonScene.load_into`), also for Load's saved floor maps;
  `verify_dungeons.gd --all` with "Slot 1" and "Start": 160 builds pass,
  `--meshes` 80. `--legacy=dungeon_drawing` (dev) checks step A on its own:
  identical to the golden.
- Step B: the scene draws the walls, objects, save point particles and the
  weather (the legacy simulation's quads); the 3D bridge
  (`GLBackend.scene_3d`) draws the labyrinth's legacy 3D (battles, the front
  weather pass over them, the minimap) into the scene's World3D.
  Legacy vs. scene on the 226 cases through floors: all logs identical,
  2,962 of 3,046 shots identical, the others within 1/255 (Godot's
  rounding where legacy drawing blends over the floor; plan 7.8).
  `--legacy=dungeons` keeps the old path.
- The look follows OpenGL 2 in both paths since the rollout: a lit vertex
  ignores glColor (no walls seen through walls in Deep Forest, Empyrian
  Temple--Dark's walls not black, objects not yellow) and renderSky's
  gradient fills the top of the view (the emulated display list records its
  glLoadIdentity). Still missing: the specular term.
- Fixed on the way: the Labyrinth game mode leaked (pilot); COTZ-010 had
  made every ladder unusable (rollout: a ladder is climbed from the cell
  before it again). Each floor left logs `Labyrinth: freed` and
  `DungeonScene: freed`.
- The weather bridge (`WeatherSystem.place_particles`) is about 20 %
  cheaper (rollout): Forest Path 33 → 36 FPS, Ice Cavern--Frozen Field 41
  → 47.
- Parity coverage: 336 cases at the end of phase 2 (`tools/parity/cases.txt`, 5,690 shots; 347 cases and 5,984 shots since the particles phase, 362 and 6,858 since P2): the
  205 new `dungeon_*` cases are a tour of every floor with both saves and 53
  hand-written cases (doors and floor changes, every object kind, riddles of
  every class, battles under snow and rain and with enemy colours, bosses,
  saving and loading on a floor, the console). Dev options: `--no-encounters`,
  `--start-node=<address>:<direction>`, AutoPlay `pos` in labyrinths and
  `loopuntil … dialog`, `tools/parity/contact_sheet.gd`.
- Closing the phase is prepared in plan 7.9 (what removing the legacy
  dungeon path deletes, and what keeps the exit criteria from being met).

**Modernization particles phase (village and cutscene particles on the
GPU): done** (plan 6.10, `docs/particles_prompt.md`; conventions in
`docs/ARCHITECTURE.md` section 9 "Particles", the procedure in
`docs/CONVERTING_PARTICLES.md`):
- Every system of `maps/ParticleSystems/particleSystems.info` is a generated
  `VillageParticles2D` scene (`scenes/common/particles/systems/`, 51 systems;
  `tools/import/particles_to_scenes.sh`, deterministic), whose particle
  shader runs its class's legacy laws as per-second rates at 30 steps a
  second (decision 6). The additive systems start softer (intensity 0.6;
  snow and stars 0.85); `intensity`, `size_scale` and `amount` are tunable
  per scene.
- Step B: the legacy `BodiesParticleSystem`s stay in charge but build no
  bodies and run no simulation (`gpu_path()`); `LegacyParticles2D`
  instances the scenes and hands them the legacy state every frame.
  `--legacy=particles` keeps the legacy simulation; `--hide-particles`
  (dev) hides the particles in both paths.
- The particles draw from their own generator (`BodiesParticleSystem.rand`,
  a port deviation), so seeded runs no longer shift when they change.
- Dellna's snow and wind are back. Normal runs, legacy -> GPU: Home of the
  Gods with all 12 god systems 8 -> 60 FPS, Dellna with snow 18 -> 60, the
  Menthu cutscene 18 -> 60; loading Home of the Gods 1.84 -> 0.60 s, Dellna
  1.67 -> 0.46 s (plan 6.10).
- Parity: with the particles hidden, every case is identical to the goldens
  recorded before the change (all 347 cases, logs too); the GPU path
  recorded twice is identical; `--legacy=particles` equals the unconverted
  drawing. Five new particle cases (`particles_*`).
- Prepared and done in P2 (below): the dungeon weather, the save points and
  the card and enemy effects.

**Modernization P2 (the dungeon weather, the save points and the card and
enemy effects on the GPU): done** (plan 6.12; conventions in
`docs/ARCHITECTURE.md` section 10 "Dungeon particles" and section 11, tuning
and checking in `docs/CONVERTING_PARTICLES.md` sections 4 and 5):
- The rain and snow (`WeatherParticles3D`: `Rain.tscn`, `Snow.tscn`, two
  passes) and the save points (`SaveParticles3D.tscn`) run the legacy laws
  in particle shaders at 60 steps a second as per-second rates; the card and
  enemy effects drawn as particles (`EffectParticles3D`, one per legacy
  system, in the frame's 3D chunk: `Graphics.show_node`) at 30 steps a
  second. The spheres, the image and slow systems and the enemy colour stay
  legacy.
- Step B: the legacy systems stay in charge without particles (the weather,
  the save points) or with a pool of at most 64 particles whose counts
  decide the battle's waits (the effects; within about 0.1 s of the legacy
  waits). `--legacy=dungeon_particles`, `--legacy=battle_effects` keep the
  legacy paths; `--legacy=effect_waits` (dev) the legacy waits on the GPU
  path; `--hide-particles` hides all particles.
- The rain's initial heights and the effects draw from their own generators
  (`WeatherParticle.rand`, `ParticleSystem.rand`; port deviations).
- Normal runs, legacy -> GPU: Forest Path (rain) 35 -> 60 FPS, Frozen Field
  (snow) 50 -> 60; Wind 3 7 -> 59 FPS at its worst, Tornado 3 25 -> 60;
  Menthu's Flame no longer stops the game for 10.5 s; a floor with a save
  point loads about 0.4 s faster (plan 6.12).
- Parity: with the particles hidden every case is identical to the goldens
  recorded before the change except battle shots that the effects' waits
  move (52 of 6,858); with `--legacy=effect_waits` the battles are identical
  too; the legacy paths equal the unconverted drawing; the GPU path recorded
  twice is identical. 15 new cases (`effects_*`, `particles_save_*`) and the
  console's `cast` (cards played on a party member's turn, `--casts=`).

**Modernization phase 3 (shared UI and transitions): steps A and B done**
for the overlays of villages, labyrinths and cutscenes: the pilot (plan 8.1)
and the rollout (plan 8.3); conventions in `docs/ARCHITECTURE.md` section 12,
the procedure in `docs/CONVERTING_UI.md`:
- The Theme (`resources/theme/game_theme.tres`): the game's two fonts with a
  size per role and `Text20` … `Text50`, the papers and the card info's menu
  piece as StyleBoxTextures; nothing restyled.
- Step B for the dialog family and the fade: `scenes/ui/Dialog.tscn` (the
  dialog box: papers, name, lines, questions and the hand, the input
  question, a shown image), `SignBox.tscn` (signs, loot and gift lines),
  `CardInfo.tscn` (the card info popup, also in the card store and on the
  menu's deck page) on the UI layer, `Fade.tscn` (the mode fade and a
  cutscene's own) on Transition; text through `BaselineLabel` (placed by its
  baseline, drawn with the legacy text's `draw_string`). The legacy Dialog,
  DialogSequence and Fadeable stay in charge; their draw methods hand the
  nodes what they drew (twins with the same state changes).
- A UI node takes its place in the legacy frame (`Graphics.show_ui`):
  GLBackend orders its canvas items and the nodes with one counter, and the
  legacy 2D drawn after a node goes to that node's layer, after it.
  `--legacy=dialog` and `--legacy=fades` keep the legacy drawing.
- Parity: legacy vs. node identical at tolerance 0 on every case, golden vs.
  node too (6,999 shots, logs identical; plan 8.1); nine new cases
  (`dialog_*`): 370 cases and `bridge_test` in all.
- Found on the way: the 1/255 of plan 7.8 comes from the minimap's batches in
  the floor's world (without the minimap those shots are identical); the
  labyrinth's and boss area's card info after the dialog never shows (nothing
  sets their `card`, as in the Java); no case reaches an image fade
  (`Menthu1/2.kill`).
- Rollout (plan 8.3), step B for the rest: the emotion bubbles (World: the
  village scene's `Emotions` layer, `scenes/common/EmotionBubble`, zoomed by
  the cutscene camera), the mission display (`scenes/ui/MissionDisplay`),
  "Paused" and "game pad lost" (`Paused`, `PadLost`, their dims Fade nodes),
  the cutscene images over the actors with the text back (`CutsceneImage`,
  under the zoom's modelview), the story texts and the credits (`StoryText`,
  `ScrollText`), the tutorials' top layer wherever it is drawn (`Tutorial`:
  trigger doors, battles, stores, the menu) and the minimap
  (`scenes/dungeons/MinimapPart`: the legacy `MapRenderer` still makes the
  geometry, captured instead of drawn, and each batch is a node in the
  frame's 3D chunk). Flags `--legacy=emotions`, `mission`, `pause`,
  `story_images`, `story_texts`, `tutorials`, `minimap`.
- Coverage: 12 new cases (382 and `bridge_test` in all, 7,225 shots): village
  emotions at night over treetops (the console's new dev-only `emotion`),
  "Paused" in a village, a labyrinth and a cutscene, "game pad lost" with
  its menu moved (the console's new dev-only `padlost`), the prison's
  "Time's up!", the tutorials of a trigger door, a battle, the stores and the
  menu paged through, the ending's black texts, an image fade (Menthu1's
  defeat). `tools/parity/probe.sh` and `probe_report.py` run the coverage
  probe.
- Parity (plan 8.3; tolerance 0, 382 cases and `bridge_test`, 7,225 shots):
  golden vs. nodes identical (logs too); `--legacy=<overlay>` vs. nodes on
  each overlay's cases identical; every phase 3 flag vs. nodes and vs. the
  golden identical; the bridge test passes. On the way: the credits' lines
  at the screen's edges were culled (`BaselineLabel` now clears its
  Control's culling rect), and the bubbles under a cutscene zoom rounded
  differently as nodes in `World` or under a Node2D transform (they draw the
  legacy quad now).
- Frame rate (normal runs): the credits 587–631 → 1,260–1,323 FPS uncapped;
  a cutscene with images and texts, the Sewers' mission and a village with
  bubbles within the noise; 60 capped everywhere.
- Left: the minimap is still the 3D bridge's batches. Its node
  (`--minimap-node`, dev: `MinimapPart`) draws every floor frame to the bit
  but changes later battle frames by 1/255 (41 shots), so it is not the
  default; the 1/255 of plan 7.8 stays as it was. Closing the phase is
  prepared in plan 8.4.

**Modernization phase 4.1 (the world map and the airship): steps A and B
done** (plan 9.1; conventions and how to convert a map again in
`docs/ARCHITECTURE.md` section 13):
- Scenes: `scenes/world_map/WorldMapScene.tscn` (layout: `Background`,
  `Roads` (`WorldMapRoad`, a Path2D per road with its `co` points and its
  move dots), `Nodes` (`WorldMapNode` / `AirshipNode`, Marker2D),
  `Player` (ActorView), `Overhead`, `Night`), one scene per `.map` file
  (`world0`–`world2`, `land1`, `land2`), the stitched backgrounds, and the
  node index `resources/world_map/place_index.tres`. Made by
  `tools/import/world_to_scene.sh --all` (deterministic); the stitching is
  `tools/import/tile_art.gd`, shared with the village converter.
- Step A: `LandscapeLoader` and `AirLandscapeLoader` build the maps from the
  scenes, `createMap` reads the index; `verify_world_map.gd` with "Slot 1"
  and "Start": 196 builds pass.
- Step B: the scene draws the map (tiles, visited roads' dots and nodes,
  Kin or the airship, top layer, the night layer when the map loaded at
  night); the name plate is the UI node `scenes/ui/NamePlate` (theme roles
  `NamePlate`, `NamePlateName`). The legacy objects keep the state, the
  input and the timing. `--legacy=world_map` and `--legacy=airship` keep
  the old path; `--bridge-test` implies `--legacy=world_map`.
- Port fix: the airship's map loader kept every airship mode alive (a
  reference cycle, as `LandscapeLoader`'s was); each map scene now logs
  `WorldMapScene: freed`.
- Parity (tolerance 0, 392 cases and `bridge_test`, 7,292 shots): golden vs.
  step A and vs. step B identical (logs too, with `--ignore-world` for the
  21 cases that show a map); legacy vs. scene on those 21 cases identical;
  the bridge test passes. Ten new cases (`world_*`, `airship_*`: each map
  by day, the first visit and closed roads, West at night, East at night
  (dev only), the airship's wraps, plate, menu, map page and landing);
  AutoPlay's `pos` covers the world map and the airship.
- Frame rate (normal runs, uncapped, legacy → scene): walking on West 424 →
  1,926 FPS, flying the airship 1,713 → 2,280; 60 capped either way.
- Quirks found (kept, `tickets/triage.md` W1–W4): SQUARE on a crossroad
  boards an airship with no node (script errors); East and North at night
  would need a missing image (no data goes there); a visited closed road
  keeps its dots; Empyrian Temple's airship node leads into the labyrinth.
- Closing the phase is prepared in plan 9.1 ("Closing phase 4.1").

**Modernization phase 4.2's pilot (the title, the game over, the menu
list): step B done** (plan 9.2; conventions in `docs/ARCHITECTURE.md`
section 14, the procedure for whole 2D modes in `docs/CONVERTING_UI.md`
section 5):
- Where a mode's nodes live when its whole frame is 2D: UI nodes in the
  frame's order (`Graphics.show_ui`), not the mode's scene under `World`
  (the stores and the menu pages draw legacy parts and phase 3's nodes
  between their own parts; `World` is under all of it).
- Nodes (`scenes/ui/`): `Title` (the background and the logo, its alpha the
  legacy fade-in's index), `MenuList` (a `MenuNode` list: choices and hand),
  `ShadowText` (`drawWithShadow`: the difficulty's description),
  `SlotDates` (the Continue list's dates), `GameOverScreen` (the party's
  image); theme roles `MenuChoice24`, `MenuChoice20`, `DifficultyInfo`,
  `SaveSlotDate`. The legacy `TitleScreen`, `GameOver` and `MenuNode` keep
  the state, the input and the timing; their draws run twins. The game pad
  lost overlay's menu is a `MenuList` too.
- Flags `--legacy=title`, `game_over`, `menu_list`; all three draw exactly
  as before.
- Dev only: seeded runs date a slot saved in the run by the game clock
  (`SaveSlots.note_saved`), so the Continue list with an autosave can be
  shot.
- Coverage: nine new cases (`title_*`, `game_over*`: 401 cases and
  `bridge_test` in all, 7,361 shots): the title's fade-in, logo, menus,
  description and dates, a new game and a load through the fade-out; the
  game over with each party's image, its fade-in, "Paused", CROSS and the
  22 s timeout.
- Parity (tolerance 0, 401 cases and `bridge_test`, 7,361 shots): golden
  vs. nodes identical (logs too); the legacy flags vs. nodes on the cases
  that show the title, the game over or the game pad lost menu identical,
  together and one by one; every flag on vs. the golden identical; the
  bridge test passes. Frame rate the same (60 capped; about 2,350 FPS
  uncapped on the title, 2,450 on the game over, either way).
- Prepared (plan 9.2): the rollout to the menu (two sessions), the stores
  (one or two; none of their sub-pages is covered by a case yet) and the
  mini-games (one; fix the riddle fade's port bug first, plan Appendix).
  None of them draws in 3D.

**Modernization phase 4.2's rollout, part 1 (the menu): step B done** (plan
9.2, "Results of the menu"; conventions in `docs/ARCHITECTURE.md` section
14, "The menu"; the procedure in `docs/CONVERTING_UI.md` section 5):
- `MainMenu` and its pages (start, equip, deck, map with the automap, help,
  tutorial) draw through UI nodes in the frame's order (`Graphics.show_ui`):
  `MenuBackground` (back.jpg and the layout's pieces), `MenuTitle`,
  `MenuInfo` (gold, steps, time), `MenuThumbnail`, `HelpLine` (the button
  icons and labels; the pages' `drawHelp` run against a `HelpLineCapture`),
  `MenuText`, `MenuBox` (the saving box), `MenuList` with its variants
  (numbers, equipment with `down`, price, the bounding box with its
  `PageScrollBar`, an active child's list as several nodes, the dimmed
  hand), `StatusLine`, `EquipStatus`, `EquipItem`, `DeckView` and
  `CardView` (also a flying card), `Automap` (`AutomapFloor`: the floor's
  names, its cells as TextureRects under a `Zoom` with the overview's
  modelview: exact). The legacy pages, `MenuNode`, `GameAction`, the
  deck page's `Animator` and the saving box's timers keep the state, the
  input and the timing; the twins keep every state change of the drawing.
- Built for the stores, not yet used by them: the pieces with a store's
  mask, the info lines, the price variant, the confirm box, the deck's card
  store branches (numbers, grey cards), `CardView` for the merge preview
  (plan 9.2's stores entry tells how each store shows them).
- Flags `--legacy=menu_frame`, `menu_list` (now also the menu's lists),
  `menu_text`, `status`, `deck`, `automap`; with the pilot's `title` and
  `game_over` the frame is drawn exactly as before phase 4.2.
- Dev only: the console's `give <item|equipment> <name> [number]` (more
  key items and equipment than the shipped saves have, for the lists that
  scroll).
- Coverage: six new cases (`menu_*`: the Save list before and after a save
  with the saving box, the character select moved, "Paused" over the menu,
  Key Items scrolled with numbers, the equip page's lists scrolled with the
  comparisons, both decks edited with cards flying both ways, the
  difficulty list with grey levels, the tutorial list scrolled): 407 cases
  and `bridge_test` in all, 7,447 shots.
- Parity (tolerance 0, 407 cases and `bridge_test`, 7,447 shots): golden
  vs. nodes identical (logs and error lines too); this task's flags vs.
  nodes on the 285 cases that draw the menu identical, each flag alone on
  its cases too; every phase 4.2 flag vs. the golden identical; the bridge
  test passes. Fixed on the way: a theme role lookup that cannot fail
  (`has_theme_font_size` is true for any type while the theme has a default
  size: the deck page's help line came out at 24; `MenuText.role`).
- Frame rate (normal runs): 60 capped either way; uncapped, legacy → nodes,
  the start page 759 → 1,608 FPS, the deck page while editing 345 → 839,
  the map page's five-floor overview 1,123 → 1,755.
- Prepared (plan 9.2): the stores (one or two sessions; their cases first),
  then the mini-games.

**Modernization phase 4.2's rollout, part 2 (the stores): step B done**
(plan 9.2, "Results of the stores"; conventions in `docs/ARCHITECTURE.md`
section 14, "The stores"; the procedure in `docs/CONVERTING_UI.md` section
5):
- The Weapon Store, the card store, the Inn and the Church draw through UI
  nodes in the frame's order: the menu's `MenuBackground` (the store's
  background; then the keeper and the masked pieces after the keeper's
  dialog), `MenuList` (every list: price, price + `down`, the bounding boxes
  of the sell and trade lists), `MenuTitle`, `MenuInfo` (the stores' own
  lines too), `EquipStatus`/`EquipItem`, `DeckView`/`CardView` (the stock,
  the merge deck with its numbers, the merge preview at the next level),
  `PageScrollBar`, `MenuText`, `MenuBox` (the confirm boxes), `SlotDates`,
  `HelpLine`; the confirm dim is the Fade node on the UI layer; new:
  `LevelBar` (`LevelUpBar`'s image parts, drawn as the legacy quads: an
  AtlasTexture region was up to 5/255 off), `BlessPage` and `BlessRow` (the Church's bless page: costs,
  bars, the two-colour markers, the help text's rows, the total). The
  stores keep the state, the input and the timing; the twins keep every
  state change of the drawing (the Church's `totalCost` and markers, the
  cursor fix-up, the dim's colour, the scroll bars' init).
- Flags: the menu's (`menu_frame`, `menu_list`, `menu_text`, `status`,
  `deck`) for the parts the stores share, and `--legacy=dim` (the confirm
  dims) and `bless` (the bless page); with every phase 4.2 flag the frame is
  drawn exactly as before phase 4.2.
- Dev only: the console's `gold [amount]` and `give card <card>[:<level>]
  [number]`.
- Coverage: eight new cases (`store_*`: the Weapon Store's buy and sell
  pages with their confirms, "Paused"; the card store's buy page scrolled
  with grey cards, the merge page scrolled with level 1 and 2 previews, the
  empty merge page; the Inn's rest, trade list, prize and night; the
  Church's save list before and after a save, its levels tutorial, the
  bless tutorial and page with the blessing); 417 cases in all, 7,817
  shots.
- Parity (tolerance 0; 417 cases, 7,817 shots; golden `st1gold`, nodes
  `st2node`): golden vs. nodes identical (logs and error lines too); the
  stores' flags vs. nodes on the 14 store cases (222 shots) identical, each
  flag alone too; every phase 4.2 flag vs. the golden identical; the new
  cases recorded twice identical; no new exit leak report. The first
  `LevelBar` (AtlasTexture regions) was the one difference on the way.
  Afterwards every older set was deleted (2026-11-07, about 285 GB):
  `tools/parity/out` keeps only `st2node` (and `_work`, the helper
  scripts); record a new baseline before the next change.
- Frame rate (normal runs): 60 capped either way; uncapped, legacy →
  nodes, the Weapon Store's weapons with the comparison 858 → 1,526 FPS,
  the card store's buy page 585 → 1,211, the Church's bless page 459 →
  863.
- Found: selling the last weapon of a sell list reads past the list's end
  (two script errors; the Java threw: plan Appendix); "Can't merge that
  card." is unreachable; project copies in the scratchpad lose their old
  files to Windows' temp cleanup when the disk is full (copy to
  `tools/parity/out/_<name>`, plan 12).
- Prepared (plan 9.2): the mini-games (one session, the fade's port bug
  first; `docs/phase4_2_minigames_prompt.md`).

**Modernization phase 4.2's rollout, part 3 (the mini-games): step B done**
(plan 9.2, "Results of the mini-games"; conventions in `docs/ARCHITECTURE.md`
section 14, "The riddles"; the procedure in `docs/CONVERTING_UI.md` section
5):
- First, its own change with new goldens: the riddle fade's port bug
  (`RiddleGame.update` steps the fade as the Java's 32-bit float,
  `_toFloat`: the fade-in ends at 1.0000001 after 10 updates, not 1.1 after
  11; the fade-out takes 9). It changed the 36 old shots that show a riddle
  (the dim at alpha .3 instead of .33: up to 8/255 lighter; translucent
  texels and Hate's digits at alpha 1.0000001 instead of 1.1: up to 23/255),
  nothing else.
- The eight riddle kinds draw through UI nodes after the labyrinth's dialog's
  slot: the dim is the Fade node on UI (as the stores' confirm dims), the
  scaled image a `LevelBar` (its legacy quad: as a TextureRect it was 1/255
  off on a few pixels), the tiles, markers and hands `MenuBackground`
  images, the texts `MenuText` lines (Aegis, Grivera, Hate's digits and
  code, Cesadur's words and letter pool), Cesadur's help a `HelpLine`. No
  new scene. The riddles keep the state, the input and the fade.
- Flags: `--legacy=riddle` (new), `dim` (the dim) and `menu_frame`
  (Cesadur's help); with every phase 4.2 flag the frame is drawn exactly as
  before phase 4.2.
- Coverage: ten new cases (`riddle_*`, 266 shots: every kind's fade-in and
  fade-out frame by frame, Aegis's and Grivera's pages, the puzzles' moves
  and both row-puzzle markers, the 4 × 4 magic square, Hate's code and
  Cesadur's four words solved with their doors' statuses printed (the
  console's `trigger`), the Silent Ruin's hint, "Paused" and "game pad
  lost" over a riddle); 427 cases in all, 8,083 shots. No dev hook needed.
- Parity (tolerance 0; golden `r1gold`, nodes `r3node`): golden vs. nodes
  identical on every case (logs and error lines too); `dim`, `riddle`,
  `menu_frame` alone and together vs. nodes and vs. the golden on the 19
  riddle cases identical; every phase 4.2 flag vs. the golden identical; no
  legacy text or quad in any riddle frame with the flags off.
- Frame rate (normal runs): 60 capped either way; uncapped, legacy → nodes,
  the 4 × 4 sliding puzzle 570 → 680 FPS, Cesadur's anagram 582 → 615.
- Found: the Java's `Puzzle` scrambles before setting its free slot (an
  original bug: solvable or not by chance), "Paused" stops nothing but the
  play time (as in the Java: a riddle fades in under it), the riddles
  inherit the alpha test of a floor's weather or save point (the dim's first
  frames dropped): plan Appendix and 9.2. Afterwards only `r3node` was kept
  in `tools/parity/out`.
- Prepared (plan 9.2, "Closing phase 4.2"): the closing of phase 4.2
  (`docs/phase4_2_close_prompt.md`).

**Closing phase 4.2 (2026-11-07): done** (plan 9.2, "Closing phase 4.2";
`docs/phase4_2_close_prompt.md`):
- Deleted (about 1,530 lines): the legacy drawing of the title, the game
  over, the menu, the stores and the riddles, their eleven flags (`title`,
  `game_over`, `menu_list`, `menu_frame`, `menu_text`, `status`, `deck`,
  `automap`, `dim`, `bless`, `riddle`), the wrappers that only chose a path
  (`AbstractPage.draw_list`, `StatusPage.draw_top`, `AbstractStore.draw_dim`,
  `RiddleGame.draw_dim`, `DeckPage._draw_deck`, `_draw_bar`: their call
  sites call the twins), the helpers only those paths reached (`MenuNode.draw`
  and its variants, `MenuHand.drawHand`, `MenuScrollBar.draw`, `Deck.drawDeck`,
  `AbstractCard.drawGrayCard`, `LabyrinthMap.draw`, `LevelUpBar.drawStatic`,
  `HelpText`'s and `Row`'s draws, `SaveSlots.draw_dates_*` …) and dead code:
  the unreachable status and bestiary pages (`BestiaryPage` deleted;
  `StatusPage` keeps only its twins), `CardStore.drawMergedCard`, the
  Church's "Resurrect" branch. The git history up to 9a9c2341 has them.
- The developer Cheater (the console's `cheater`) draws its list through
  `MenuNode.show_children` (a `MenuList`); a new case, `cheater_menu` (13
  shots), was recorded before the switch.
- Kept for the battles (phase 4.4): `Graphics.drawWithShadow`,
  `drawValueWithShadow`, `fadeOldSchool`, `fadeOldSchoolColorWhite`,
  `AbstractCard.drawCard`, `LevelUpBar.draw`; `Graphics`' API stays whole
  until phase 5. Left flags: `battle_effects`, `effect_waits`.
- Parity (tolerance 0; 428 cases, 8,096 shots): the baseline `c42base`
  equals `r3node` on its 427 cases; `c42after` vs. `c42base`: every shot,
  log and per-case error and leak line identical; the eleven removed names
  on 18 cases behave as no flag. `tools/check.sh`: 496 scripts, 0 failed.
  Only `c42after` is kept in `tools/parity/out`.
- Prepared (plan 9.3, 9.4): phases 4.3 and 4.4; recommended next: 4.4's
  pilot, the battle's 2D top layer (`docs/phase4_4_prompt.md`).

**Modernization: phase 5's UI part, the UI's order: done**
(2026-12-18; plan 10, "The facts of the UI part", "Results of phase 5's
UI part"; plan 12, "A switch's first frame"; conventions in
`docs/ARCHITECTURE.md` sections 4, 12 and 15, "Phase 5's UI part";
`docs/phase5_ui_order_prompt.md`):
- Decided (in the prompt): one helper owns the UI and Transition layers'
  order; the text state in a static class, the fade state with `Fade`;
  the order set again before the frame is drawn; a mode's drawing state
  from frame to frame; `BattleDrawState` → `DrawState`.
- Built: `UiOrder` (`scenes/ui/UiOrder.gd`: every `show_ui` caller and
  `BattleLayers`' canvases), `TextState` (`scenes/common/TextState.gd`),
  `Fade`'s statics, a floor's and a boss area's own `DrawState`
  (`GameMode.draw_state`), on which their 2D, the dialog family, the card
  info, the tutorial and the battle's top layer draw. Deleted:
  `GLBackend.show_ui`, `Graphics.show_ui`, `state_for_scene`,
  `state_from_scene`, `Graphics`' text and fade state and 46 members
  nothing called (`Graphics.gd` 1,480 → 956 lines).
- Found: a mode's own state alone changed a switch's first frame (159
  shots of 112 cases: the minimap's edges after the menu, a new floor):
  the legacy GL state was the game's, so a switch hands the state over
  (`DrawState.take`). The frames Godot's reset drew in creation order are
  frames before a shot's: no shot changed.
- Parity (tolerance 0; the GPU driver changed since `p5dafter`: a fresh
  baseline `uibase`, the 334 loop cases with `--battle-log` on 47e2f26e):
  the final run (`uiafter`, every case with `--battle-log`) has the same
  2,621 battle-log events as `p5dafter`, the same script, error and exit
  leak lines in every case (3, 2,421 and 16), the same logs but the Vulkan
  line, and 11,523 of 11,656 shots identical (133 of 19 particle cases
  1–4/255 apart: snowflake pixels, the driver); on the loop cases every
  shot equals `uibase`. `tools/check.sh`: 521 scripts, 0 failed. Kept in
  `tools/parity/out`: `uiafter` (and `a2alog`, `c42after`). Scripts:
  `out/_work/u_work.sh`, `u_final.sh`, the probe `u_probe*.{sh,py}`.
- Normal runs (`out/_work/p5_normal.sh`, `--verbose`, and
  `b_normal/ui_tour.txt`: a cutscene, the menu, a store): exit 0, no
  script error; the game-over leaks as before, and the same 7 objects in
  P5Acv when the cast cards kill the boss (the start commit too); the
  tour's Escape from the developer Cheater leaks the suspended floor's
  scene (178 objects; 175 on the start commit: pre-existing, dev only).
- Prepared: phase 5's 2D twins (`docs/phase5_2d_twins_prompt.md`), with
  three decisions to confirm (the modes' `draw(st)` and own state, the
  state between modes, a cutscene's zoom).

**Modernization: phase 5's dungeon part, the dungeons' 3D: done**
(2026-12-11; plan 10, "The facts of the dungeon part", "Results of phase
5's dungeon part"; conventions in `docs/ARCHITECTURE.md` sections 10 and
15, "Phase 5's dungeon part"; `docs/phase5_dungeons_prompt.md`):
- Decided (in the prompt): the minimap's parts set from a drawing state, no
  capture; the battle starts from the floor's and the boss area's drawing
  state; the floor's 2D (the mission, the dialog and card info, a door's
  tutorial) stays on `g` and `show_ui` until part 3.
- A floor's and a boss area's 3D carry a `BattleDrawState`: the walls'
  compile, the objects, the weather, the save points, the battle, the
  minimap (`MapRenderer.place`, `show_map`). The fog and light globals are
  `LegacyMaterials`' (set by a floor's first frame); the minimap's parts and
  the weather over a riddle go after the scene's instances
  (`DungeonScene.after_slot`, `show_after`). Deleted: `src/battleBacks/`,
  `BossBattleArea`'s weather, the bridge's 3D entry points (`use_scene_3d`,
  `reserve_scene_slot`, `show_node`, `begin_capture_3d`/`end_capture_3d`,
  the scene chunk), `Graphics`' lights, fog, material and GLU,
  `Utils3D.draw3D`.
- Found: the floor's 2D on `g` leaves state the next frame's 3D starts
  from, and a floor's first frame compiles its walls in the state the mode
  before it left: a frame still starts from `g`'s state
  (`Graphics.state_for_scene`) and hands it back at its 2D until part 3.
- Parity (tolerance 0; 446 cases; the baseline `p5dbase`, the 285 floor
  cases with `--battle-log` on c0bd07ba, equals `p5after`): the final run
  (`p5dafter`, every case with `--battle-log`) has every one of the 11,656
  shots identical to `p5after`, the same 2,621 battle-log events at the same
  game times with the same draws, the script, error and exit leak lines the
  same in every case (3, 2,421 and 16) and the same whole logs.
  `tools/check.sh`: 519 scripts, 0 failed. Kept in `tools/parity/out`:
  `p5dafter` (and `a2alog`, `c42after`). Scripts: `out/_work/p5d_work.sh`
  (the 285 floor cases, `lab_cases_close.txt`), `p5d_final.sh`, the probe
  `p5d_probe_patch.py` and `p5d_probe_report.py`.
- Normal runs (`out/_work/p5_normal.sh`, `--verbose`): P5A, P5B, P5Ac,
  P5Bc: exit 0, no script error, no node leaked; the B runs' exit leaks as
  part 7's (7 objects and 4 resources; 10 and 5 with the cards cast).
- Prepared: phase 5's UI part, the UI's order
  (`docs/phase5_ui_order_prompt.md`), with five decisions to confirm (where
  the order lives, the text and fade states' home, the frames the order's
  reset changes, the drawing state between frames and modes,
  `BattleDrawState`'s name).

**Modernization: phase 5's battle part, the battle's drawing: done**
(2026-12-09; plan 9.4, "The facts (phase 5's battle part)", "Results of
phase 5's battle part"; plan 10, "The facts", "The division"; conventions in
`docs/ARCHITECTURE.md` section 15, "Phase 5's battle part";
`docs/phase5_prompt.md`):
- Decided (in the prompt): the battle first, the rest of phase 5 divided by
  its facts (plan 10: six parts, each a prompt); the starter's drawing after
  the battle (the weather's front pass, the minimap) through the battle's
  scene; the info panels' texture (`GraphicHelp` into an Image) kept.
- The battle draws without `g`: its twins take a `BattleDrawState` (the
  state from part to part, the transforms as values) and set their nodes;
  `BattleLayers` places the canvas, the top layer (`show_top`: the result
  and spoils screens, the flash, the legend's icons, the tutorial) and the
  starter's 3D after the battle (`show_after`); `LegacyMaterials` holds the
  render state's materials. Deleted: the bridge's battle entry points
  (`scene_slot`, `continue_scene_chunk`, `continue_3d_in`, `show_canvas`,
  `OuterChunk`), eleven more `Graphics` helpers, `Utils3D.place_3d*`.
- Found: adding a node makes Godot reset its siblings' draw order at the
  end of the frame's processing; the battle's canvases set their order again
  in `frame_pre_draw` (plan 12).
- Parity (tolerance 0; 446 cases; the baseline `p5bblog` on 0bf5c9e2
  equals `c7after`): the final run (`p5after`, every case with
  `--battle-log`) has every one of the 11,656 shots identical to `c7after`,
  the same 2,621 battle-log events at the same game times with the same
  draws, the script, error and exit leak lines the same in every case (3,
  2,421 and 16) and the same whole logs. `tools/check.sh`: 523 scripts, 0
  failed. Kept in `tools/parity/out`: `p5after` (and `a2alog`, `c42after`).
- Normal runs (`out/_work/p5_normal.sh`, `--verbose`): P5A, P5B, P5Ac,
  P5Bc: exit 0, no script error, no node leaked; the B runs' error and exit
  leaks as part 7's (the console-cast cards'); P5Ac had none (the cast
  `Demolish`'s cycle is freed at exit when the battle still reaches it:
  the unseeded run's course).
- Prepared: phase 5's dungeon part (`docs/phase5_dungeons_prompt.md`), with
  three decisions to confirm (the minimap, the battle's boundary, the
  floor's 2D).

**Modernization: step C of the battle, part 7: done** (2026-12-07; plan 9.4,
"The facts (part 7, the logic's move)", "Results of step C's part 7";
conventions in `docs/ARCHITECTURE.md` section 15, "Step C", part 7;
`docs/phase4_4_stepc7_prompt.md`). Step C of the battle is done:
- Decided (in the prompt): the battle's update where it runs (the
  starter's, inside `Game.update`); the buttons on phase 4.3's wrapper, as
  `BattleManager.update` read them; the effects' waits as signals.
- `BattleScene` is the battle: `Battle`'s state, modes and update, the
  buttons, the battle's own waits on its timers (the open wound's sleeps
  after Main's frame, `process_priority` 1; a game over's and a boss's
  words' delays run first in the update). `Battle.gd` is deleted;
  `BattleManager` is a thin `GameMode` (the music, the starter's calls).
  `EffectPacket` emits `impact`, `ready_for_next` and `finished` in its
  step; `BattleAnimation` and `BattleEnemy` connect to them
  (`ParticleSystemPacket.startNode`). No battle code uses the `Scheduler`.
- Port fixes: `BossBattleArea.finishOff` drops its battle's reference back
  (a boss area, its battle and its scene stayed until the game quit; the
  game-over normal runs crashed at exit once the exit cleanup no longer
  reached them); Main keeps what the scenes it frees at exit held for
  `ExitCleanup` (`held_by`).
- Parity (tolerance 0; 446 cases; the baseline `c7bblog` on e70834aa
  equals `c6after`): the final run (`c7after`, every case with
  `--battle-log`) has every one of the 11,656 shots identical to `c6after`,
  the same 2,621 battle-log events at the same game times with the same
  draws, the script, error and exit leak lines the same in every case (3,
  2,421 and 16); the logs without the `[battle]` lines differ only in one
  warning's backtrace (`battle_panels`). `tools/check.sh`: 521 scripts, 0
  failed.
  Kept in `tools/parity/out`: `c7after` (and `a2alog`, `c42after`).
- Normal runs (`out/_work/c7_normal.sh`): A7, B7, A7c, B7c (part 6's four):
  exit 0, no script error, no node leaked (`--verbose`); the exit leaks are
  the console-cast cards'.
- Prepared (plan 9.4, "Prepared after part 7"): phase 5
  (`docs/phase5_prompt.md`): its facts and division, then the battle's
  drawing first, with three decisions to confirm (the order, the starter's
  drawing after the battle, the info texture).

**Modernization: step C of the battle, part 6: done** (2026-12-06; plan 9.4,
"The facts (part 6, the placement and the camera)", "Results of step C's
part 6"; conventions in `docs/ARCHITECTURE.md` section 15, "Step C", part 6;
`docs/phase4_4_stepc6_prompt.md`):
- Decided (in the prompt): decision 8's order kept, the battle's scene
  owning its layers; the weather's front pass under the battle; decision 2's
  spheres with their look, built once.
- Nodes (`scenes/battle/`): `BattleLayers` (the battle's scene places and
  orders its 3D nodes and texts: on a floor the first layer in the floor's
  world, the others SubViewports of its own, the texts and composites on
  the battle's canvas; the starter's 3D after the battle goes on in its last
  layer), `SphereView` (Demolish's spheres, each mesh built once) and
  `CameraShake` (−2: the floor camera's shake on the node's 50 ms timers;
  `Camera.shakeit` deleted). `Utils3D.show_quad`, `show_triangles`,
  `Graphics.batch_mark` and `gluSphere` are gone; the bridge keeps the
  minimap's `show_node`, `show_ui` for the top layer and four entry points
  for the battle's layers (`scene_slot`, `continue_scene_chunk`,
  `continue_3d_in`, `show_canvas`).
- Parity (tolerance 0; 446 cases; the baseline `c6bblog` on 26475fae
  equals `c5after`): the final run (`c6after`, every case with
  `--battle-log`) has every one of the 11,656 shots identical to `c5after`,
  the whole logs without the `[battle]` lines identical, the script, error
  and exit leak lines the same in every case (3, 2,421 and 16), and the
  same 2,621 battle-log events at the same game times with the same draws.
  `tools/check.sh`: 522 scripts, 0 failed. Kept in `tools/parity/out`:
  `c6after` (and `a2alog`, `c42after`).
- Normal runs (`out/_work/c6_normal.sh`): A6, B6 (part 5's two runs), A6c
  (Colliding and Demolish in Grivera's boss battle on its floor) and B6c
  (Demolish in Serphia's area): exit 0, no script error, no node leaked
  (`--verbose`); the exit leaks are the known ones (the music's exit cycle,
  the Crushing Saber's and Demolish's cards).
- Prepared (plan 9.4, "Prepared after part 6"): part 7, the logic's move
  (`docs/phase4_4_stepc7_prompt.md`), the last of step C, with three
  decisions to confirm (where the battle's update runs, the buttons, the
  effects' waits).

**Modernization: step C of the battle, part 5: done** (2026-12-05; plan 9.4,
"The facts (part 5, the effects)", "Results of step C's part 5"; conventions
in `docs/ARCHITECTURE.md` section 15, "Step C", part 5, "Timers in a node";
`docs/phase4_4_stepc5_prompt.md`):
- Decided (in the prompt): option C for the packets' steps; the waits on the
  effects (`isDestroyed`, `isReady`, `isDead`) kept as reads until the
  logic's move.
- Nodes (`scenes/battle/`): `EffectPacket` (a packet's delays, step time,
  GPU times and ready times; stepped by `ParticleSystemPacket.update` where
  the legacy stepped, in `BattleAnimation.update` and `BattleEnemy.update`)
  and `BattleEffects` (−2: the battle's effects, their packets' parent and
  their timers: the image and slow systems' and a magic card's sounds'
  sleeps; the next system and an offense card's delayed sound, run first in
  `Battle.update`). The battle's `Scheduler` calls left: its own waits and
  `Camera.shakeit`.
- Parity (tolerance 0; 446 cases; the baseline `c5bblog` on 5f1dbf9f equals
  `c3after`): the final run (`c5after`, every case with `--battle-log`) has
  every one of the 11,656 shots identical to `c3after`, the whole logs
  without the `[battle]` lines identical, the script, error and exit leak
  lines the same in every case (3, 2,421 and 16), and the same 2,621
  battle-log events at the same game times with the same draws.
  `tools/check.sh`: 519 scripts, 0 failed. Kept in `tools/parity/out`:
  `c5after` (and `a2alog`, `c42after`).
- Normal runs (`out/_work/c5_normal.sh`): A5 (a random battle, Grivera's
  boss) and B5 (Serphia: Slow, Destroyer, Crushing Saber and Fire 2 cast,
  then the game over): exit 0, no script error; no node leaked
  (`--verbose`). A long Serphia battle leaks a `CrushingSaber` card and its
  `HitElement` at exit, as the start commit does (`effects_offense_1`'s
  known leak lines).
- Prepared (plan 9.4, "Prepared after part 5"): part 6, the placement and
  the camera (`docs/phase4_4_stepc6_prompt.md`), with three decisions to
  confirm (the order of the battle's texts and 3D, the weather's front pass,
  Demolish's spheres); then part 7, the logic's move.

**Modernization: step C of the battle, parts 3 and 4: done** (2026-12-05;
plan 9.4, "The facts (parts 3 and 4)", "Results of step C's parts 3 and 4";
conventions in `docs/ARCHITECTURE.md` section 15, "Step C", parts 3 and 4,
"Timers in a node"; `docs/phase4_4_stepc3_prompt.md`):
- Decided (in the prompt, option C): a step the legacy took after its logic
  or in its draw stays there, as a call of the node's step. The tolerance of
  2026-12-05 (docs/PHASE_PROMPTS.md, plan 13 decision 6): what the logic
  waits on keeps its game times and order; what only the draw reads moves at
  per-second rates.
- Nodes (`scenes/battle/`): `Flip` (the weapon's slots and mode icon,
  stepped in `GLSlot.draw`), `MovingCard` (the current deck's cards, stepped
  by `updatePos` at the end of `Battle.update`), `NameSlide` (the attack
  name, stepped in `Attack.draw`), `EnemyMotion` (−2: the enemy's attack
  frames, shake, rise, colour and slice on its own game-clock timers; the
  slice stepped in the draw), `HideTimer` (a part's hide ends, read where
  the draw asks), `SpoilsSteps` (−1: the spoils' ticks). The legacy parts
  keep their API, read the nodes and take their state back when the scene
  lets go of them. No battle code uses the `Scheduler` for these any more.
- Parity (tolerance 0; 446 cases, 11,656 shots; the baseline `c3bblog` on
  74b644cd equals `c2blog`): the final run (`c3after`, every case with
  `--battle-log`) has every shot identical to `c2after`, the whole logs
  without the `[battle]` lines identical, script, error and exit leak lines
  the same in every case (3, 2,421 and 16), and the same 2,621 battle-log
  events at the same game times with the same draws as `c2blog`.
  `tools/check.sh`: 517 scripts, 0 failed. Kept in `tools/parity/out`:
  `c3after` (and `a2alog`, `c42after`).
- Normal runs (`out/_work/c3_normal.sh`): a random battle (flips, a discard,
  a save, an enemy turn, the spoils) and Grivera's boss, and Serphia's boss
  lost to the game over: exit 0, no script error, only the exit leaks of a
  run with the music; no node leaked (`--verbose`).
- Prepared (plan 9.4, "Prepared after parts 3 and 4"): the rest of step C
  in three prompts: part 5, the effects (`docs/phase4_4_stepc5_prompt.md`,
  with two decisions to confirm: option C for the packets' steps, the waits
  kept as reads), then the placement and the camera (decisions 8 and 2
  first) and the logic's move (its own decisions first), in either order.

**Modernization: step C of the battle, part 2: done** (2026-12-04; plan 9.4,
"The facts (part 2, the texts)", "Results of step C's part 2"; conventions in
`docs/ARCHITECTURE.md` section 15, "Step C", part 2;
`docs/phase4_4_stepc2_prompt.md`):
- The facts (plan 9.4): every text is added in `Game.update` (the impacts,
  the enemy's hits, a turn's text) or with the frame's timers (the open
  wound's coroutine), after the texts' step; the developer console adds
  none. Only ANIMATE's end reads them (`isDone`); TALKING draws none. A
  battle's `_init` and a boss area's next battle reset them. The battle is
  updated exactly while its scene is in the tree. The target layout's
  `AttackTexts` view cannot own a life (it is the drawing).
- `RisingText` (`scenes/battle/RisingText.gd`): a text's life, 1 to gone at
  0.48 a second on the game clock (`process_priority` −1; 0.48 × 1/60 is the
  legacy 0.008 exactly), `faded` the frame it runs out, `ended` with its
  life when it goes. `AttackText.add` makes it after the text (its
  `J.random()` stays put) and `BattleScene.hold_text` runs it; the text
  reads its life (`getLife`) and is dropped from the list when it fades;
  `reset` frees the nodes of the texts it drops. Deleted:
  `AttackText.update`, the text's `update` and `FADE`.
- Parity (tolerance 0; 446 cases, 11,656 shots; the baseline `c2base` on
  af8a2657 equals `c1after`, and `c2bblog` equals `c1blog`): the change
  (`c2after`, every case with `--mute`) has every shot and every log line
  identical, script, error and exit leak lines the same in every case (3,
  2,421 and 16); the battle log (`c2blog`, the 45 battle cases with
  `--battle-log`): the same 2,621 events at the same game times with the
  same draws. A probe of the texts frame by frame (`out/_work/c2_text_*`):
  the same in all 45 battle cases, and as many nodes as texts on every
  frame. `tools/check.sh`: 511 scripts, 0 failed. Kept in
  `tools/parity/out`: `c2after`, `c2blog` (and `a2alog`, `c42after`).
- Normal runs (`out/_work/c2_normal.sh`, `c2_normal_v.sh`): part 1's random
  battle and Grivera's boss, and Serphia's boss lost to the game over: exit
  0, no script error, the exit leaks of a run with the music only (as part
  1's), no node leaked (the engine's `--verbose`: `b_normal.sh` takes engine
  flags in `ENGINE_ARGS`, as its game arguments go after `--`).
- Prepared (plan 9.4, "Prepared after part 2"): part 3, the deck, the hand
  and the attack name (`docs/phase4_4_stepc3_prompt.md`), with a decision to
  confirm first: where in the frame their nodes step (recommended: C, each
  where the legacy part steps, called from there; a node at −1 or a signal
  after `Game.update` each shift about 80 shots in 32 battle cases).

**Modernization: step C of the battle, part 1: done** (2026-12-03; plan 9.4,
"Step C of the battle", "Results of step C's part 1"; conventions in
`docs/ARCHITECTURE.md` section 15, "Step C"; `docs/phase4_4_stepc_prompt.md`):
- Decided (plan 13, by the user): step C now, the battle first (3); today's
  speed as per-second rates (6: 0.1 an update is 6 a second); the legacy look
  (8).
- The facts (plan 9.4): the frame's order, the battle's update and modes,
  its input (18 `gameActions[…]` reads, all in `BattleManager.update`; no
  motion reads input), every motion with where it steps (first in the
  update, within it, at its end, in the draw, on the `Scheduler`) and what
  the logic waits on, the random draws, the music and sounds; the target
  layout (`BattleScene` with a node per part, the logic legacy) and the
  order of the parts.
- The battle log (dev): `--battle-log` prints every logic event of a battle
  on the game clock with the random draws so far (`main/BattleLog.gd`);
  `tools/parity/battle_log_compare.py <set a> <set b>` compares two sets.
  With it off every shot and log line is the baseline's.
- The pilot: `BattleScene` (`scenes/battle/BattleScene.gd`), in the tree
  while the battle is updated (under the floor's scene, or as a boss area's
  scene: AutoPlay's lines there say `world=Battle`), runs `Slide` nodes
  (`scenes/battle/Slide.gd`): the rows, the deck and its weapon slots, the
  legend, the enemy's card and the attack name's background move
  themselves at 6 a second on the game clock (`Main.frame_seconds`,
  `process_priority` −1). A part (`Hideable.startSlide`) makes its node when
  the battle (or a deck set) starts and reads it; the scene frees it, and
  the part takes back where it stopped (`Slide.ended`).
- Parity (tolerance 0; 446 cases, 11,656 shots; the baseline `b0base` on
  65b39541 equals `s1after`): the change (`c1after`, every case with
  `--mute`) has 11,585 shots identical; the other 71 are 8 battle cases'
  frames after a `console cast` or `kill` (the console runs before
  `Game.update`, after the slides' step: a slide starts a frame later, one
  that was moving takes one more step first; plan 12, "Where a node moves
  in the frame"). The logs differ in 9 cases only by `world=Battle`
  (identical with `--ignore-world`); script, error and exit leak lines the
  same in every case (3, 2,421 and 16). The battle log (`c1blog`, the 45
  battle cases with `--battle-log`): the baseline's 2,621 events at the same
  game times with the same draws. `tools/check.sh`: 510 scripts, 0 failed.
  Kept in `tools/parity/out`: `c1after`, `c1blog` (and `a2alog`, `c42after`).
- Normal runs (no `--seed`, the music on, an APPDATA of their own,
  `out/_work/b_normal.sh`): a random battle and Grivera's boss, and
  Serphia's boss lost to the game over and the title: exit 0, no script
  error, no node leaked (`--verbose`).
- Prepared (plan 9.4, "Prepared after part 1"): part 2, the texts
  (`docs/phase4_4_stepc2_prompt.md`); part 3 (the deck, the hand, the attack
  name) needs a decision on where in the frame a node steps after the logic
  (recommended: a signal of Main's frame between `Game.update` and
  `Game.draw`).

**Modernization phase 4.3, part 4 (saves): done** (2026-12-02; plan 9.3,
"How the saves worked before the schema" and "Results of the saves part";
the format in `docs/SAVES.md`, conventions in `docs/ARCHITECTURE.md` section
19; `docs/phase4_3_saves_prompt.md`):
- The format stays the original's text (the user's decision): `docs/SAVES.md`
  is its schema (every line kind, the order `Save` writes, what `Load`
  accepts besides, where slots are read from, who saves and loads, what a
  load resets and keeps, the 58 shipped and ticket saves). `Save` writes
  `version 1` after `start` and `labpos` (`Save.VERSION`); `Load` reads it
  (`Load.save_version`, 0 without the line, an assert for an unknown one).
  `Save.crypt` (uncalled) is deleted.
- The round trip (`tools/saves/roundtrip.sh <out dir> [file...]`, the tool
  `save_roundtrip.gd` a launcher of its job): each save loaded as `--load`
  does, saved again into the out dir and compared, then the written file
  loaded and saved once more (it must give the same bytes); one headless
  process per file, its own APPDATA, `Save` writing only into
  `user://saves_deterministic/`. On every shipped and ticket save: 7
  identical, 56 of 58 stable (`Hampus` and `testStart` have a broken
  `lastlab`), every difference explained by kind (SAVES.md section 8); with
  the version line every written file is the old text plus that one line.
- Parity (tolerance 0; 446 cases, 11,656 shots; the baseline `s0base` on
  2ff4cc0d equals `a2after`): the change (`s1after`, the set kept) identical
  to it, every shot, log and per-case script, error and leak line (3, 2,421
  and 16 in all). The four cases that save write `version 1`; their five
  files load by `--load` alone at their places and round-trip byte for byte.
  A normal run (no `--seed`) saved by the menu, the Church, the autosave and
  the keys 6 to 8 and loaded each slot from the title: exit 0, no script
  error; the keys in the menu or a store write no place (triage S8).
- Found (kept, `tickets/triage.md` S1 to S7): a game loaded after another in
  the same session keeps the first one's equipped flags (a backpack piece
  is lost at the next save), bestiary counters and last floor (the Java's);
  29 hand-made starts begin at a place main.bank no longer has; 12 give
  Borealis a missing equipment, 12 have decks past their size.
- Prepared (plan 9.3, "Prepared after the saves part"): step C of the
  battle next (`docs/phase4_4_stepc_prompt.md`, decisions 3, 6 and 8
  proposed there, to change before running it).

**Modernization phase 4.3, part 3 (audio): done** (2026-11-28; plan 9.3,
"How the music and sounds worked before the `Music` autoload" and "Results
of the audio part"; conventions in `docs/ARCHITECTURE.md` section 18;
`docs/phase4_3_audio_prompt.md`):
- The autoload `Music` (`main/Music.gd`) makes the tracks (`MusicTrack`,
  `main/MusicTrack.gd`), owns their players on the Music bus and steps their
  fades from `Main._process` (`tick`, where `OggStreamer.tickAll` was). A
  track plays its intro and then its loop part through an
  `AudioStreamInteractive` with a queued end-of-intro transition (within
  about 2 ms; no `finished` signal); the fades follow the original's law
  every frame on the game clock, with the old 100 ms steps' volumes and
  ends (so every wait on a fade down falls in the same frame). Buses
  (`default_bus_layout.tres`): Master, Music, SFX (0 dB each); `SoundPlayer`
  plays on SFX. The policy (continue, the same track, FAST, SLOW, the
  menu's fade to 0.36, the battle's starters, the cutscenes' tracks) stays
  in the legacy modes, calling the track's API.
- Deleted: `OggStreamer.gd` (243 lines; its callers use `Music.open` and the
  track: 4 `OggStreamer.new`, the mode's `oggPlayer`), its dead members, and
  `ClassRegistry`'s and the class map's six sound entries (the five
  classes Godot replaced); the git history up to 9fa23bba has them.
- The audio log (dev): `--audio-log` prints every music and sound call
  (`main/AudioLog.gd`); `parity.sh record … --music` records cases with the
  music on (Dummy driver, the log); `tools/parity/audio_log_compare.py`
  compares two such sets.
- Parity (tolerance 0; 446 cases, 11,656 shots; the baseline `a0base` on
  9fa23bba equals `g3game`): the change with `--mute` (`a2after`, the set
  kept) identical to it: every shot, every log, the per-case script, error
  and leak lines (3, 2,421 and 16 in all). With the music on (`--music`):
  the baseline's code (`a1alog`) and the change (`a2alog`, kept for the
  audio tickets) have the same shots and logs as `a0base`, and the same
  4,993 audio events at the same game times in every case; only the old
  code's three wall-clock `loop` events (the intro's end) are gone. Their
  exit leak lines vary from run to run (the audio server's playbacks at the
  quit, Dummy driver): compare leak lines between `--mute` sets only.
- Normal runs (no `--seed`, the music on, a real device; old and new code):
  the title to a new game and the prolog, the menu over the Forest of Reil,
  a battle's start and end, night Zazo's Inn and back, a cutscene that
  continues its village's music, 45 s of Forest Intro (its intro into the
  loop): the same audio events old and new, exit code 0 by Escape, no
  script error, no leak line. Found: a cutscene skipped with START leaves
  its own tracks playing (the prolog's "Intro" under everything after,
  until the game quits; the Java's too): very likely `TODO.md`'s two
  tracks at the Zodiac place. Kept, for the audio tickets.
- Prepared (plan 9.3, "Prepared after the audio part"): saves next
  (`docs/phase4_3_saves_prompt.md`, its decisions 9.3's recommended
  answers).

**Modernization phase 4.3, part 2 (the `Game` autoload): done** (2026-11-25;
plan 9.3, "How the Organizer worked before the autoload" and "Results of the
Game autoload"; conventions in `docs/ARCHITECTURE.md` section 17;
`docs/phase4_3_game_prompt.md`):
- The autoload `Game` (`main/Game.gd`) has the Organizer's state and rules:
  `current_mode`, `previous_mode`, `next_place` (AutoPlay's `place=`), the
  suspended stack, the loading gate, exit after the fade with `finishOff`
  first, `jump_to`, `open_cheater`, `update` and `draw` (Main calls them),
  and Main's start flags (`start`). main.bank's places are `PlaceRegistry`'s
  (`main/PlaceRegistry.gd`): read once at start through the legacy
  tokenizer, typed places, the prefixes (`land<node>`, `land::<music>::<node>`,
  `air<node>`), the run-time `startNode` and `nextPlace` as an overlay with
  today's effects. The 49 `Organizer.getOrganizer()` calls and the field
  reads go through `Game`.
- Deleted: `Organizer.gd`, `GameModeQueue.gd`, `BattleTest.gd`, the dead
  code (`getGameMode`, `continueMusic`, `setNext`, `enterCheat`, the
  Cheater's Battle and Landscape tests and `doCheat`, …) and the class map's
  and `ClassRegistry`'s ghost entries; the git history up to dbb27a2c has
  them. `GameCore` stays (the devices, the pause and pad lost overlays,
  `exitGame`, `setFullScreen`), no longer a base class. `Organizer.convert`,
  `convertKeepCase`, `convertBack` are `Values`'.
- Tools: a `--script` tool that names a game class is a launcher of its
  `<tool>_job.gd` (the autoload's name is unknown when the tool compiles);
  the ten of `tools/art`, `tools/import`, `tools/village_remake` are, with
  their command lines unchanged and identical outputs. `check.sh` compiles
  `main/` too. Every headless `--script` run starts about 2.4 s slower.
- Parity (tolerance 0; 446 cases, 11,656 shots; the baseline `g0base` on
  dbb27a2c equals `i2after`): the dead code (a 37-case smoke set), the
  registry (`g2reg`, every case) and the autoload (`g3game`, every case, the
  set kept) are identical to it: every shot, every log, the per-case script,
  error and leak lines (3, 2,421 and 16 in all), every run exiting with 0.
- A normal run (no `--seed`, the music on) through the title's New game and
  Continue, the prolog, a labyrinth, the menu, a village, the Cheater's
  store, the world map and the console's `goto`, `boss` and `cheater`: the
  same 19 mode switches as the old code, Escape quits with exit code 0 (in
  both, a pre-existing exit leak report of 861 objects with the music on).
  A debug export starts at a floor, a village, the world map and the title
  with no script or parse error.
- Prepared (plan 9.3, "Prepared after the Game autoload"): audio next
  (`docs/phase4_3_audio_prompt.md`, its decisions 9.3's recommended
  answers); saves after the answers to 9.3's questions.

**Modernization phase 4.3, part 1 (the input wrapper): done and closed**
(2026-11-22; plan 9.3, "Results of the input wrapper"; conventions in
`docs/ARCHITECTURE.md` section 16; `docs/phase4_3_prompt.md`):
- Every button the game reads is a Godot InputMap action (`project.godot`'s
  `[input]`: the 14 PlayStation-style buttons with today's keys, pad
  buttons, triggers and left stick; `quit`, `fullscreen`,
  `emergency_save_1` to `_3`). The devices feed the legacy `GameAction`s
  from them, each its own as before (the call sites depend on their OR): the
  keyboard (key events; a held key's button pressed again every frame, the
  repeat on the game clock, 483 ms then every 100 ms at 60 FPS; echo events
  ignored), the pad (its 40 ms poll of its actions' pad events; the lost pad
  as before), AutoPlay (`InputEventAction`s through
  `Input.parse_input_event`, flushed at once, into `FakeInputManager`: in the
  frame and order of the command, pressed once, as before). The 130
  `gameActions[…]` reads are unchanged. AutoPlay: new `keydown` and `keyup`
  (a held real key, the keyboard's path).
- The closing deleted `--legacy=input`, the keyboard's key map, the pad's
  fixed layout, `FakeInputManager.pressButton` and `releaseButton`, and the
  cheat input's dead members of `InputManager`; the git history up to
  e16bdb01 has them.
- Parity (tolerance 0; 446 cases, 11,656 shots; the baseline `i0base` on
  e16bdb01 equals `z2after`): the wrapper (`i1node`), `--legacy=input`
  (`i1leg`) and the closed code (`i2after`, the set kept) are identical to
  it: every shot, every log, the per-case script, error and leak lines (3,
  2,421 and 16 in all), every run exiting with 0.
- Normal runs (no `--seed`): a held Down key repeats in the menu (483 ms,
  then 100 ms); a held AutoPlay button presses once; the keys 1 and 3 held
  in a battle flee, before and after. No pad was connected: a headless
  check of the pad's layout through injected pad events (every button and
  axis) found no difference; the lost pad with a real unplug is not tried.
- Found: no case ever repeated a button (AutoPlay pressed once; a probe
  lists the 32 cases a repeating device would change); the keyboard's
  repeat was the OS's echo events; the pad is polled every 50 ms at 60 FPS;
  `Input.parse_input_event` hands an event over in the next frame unless
  flushed.
- Prepared (plan 9.3, "Prepared after the input wrapper"): the `Game`
  autoload (next prompt `docs/phase4_3_game_prompt.md`) and the questions
  for audio and saves.

**Closing phase 4.4 (2026-11-22): done** (plan 9.4, "Results of the
closing"; `docs/phase4_4_close_prompt.md`):
- The exit crash fixed (its own change): `Main._exit_tree` clears the
  Scheduler's pending tasks and deterministic timers first
  (`Scheduler.clear`); a lambda left there at quit (a party member's 150 ms
  hide after an enemy's hit) made Godot segfault at exit. The run that
  crashed 7 of 7 times (headless) and 3 of 3 (windowed) exits 0, with the
  same frames; every case of every later run exited 0.
- The minimap's node is the default: `Labyrinth.draw` calls
  `MapRenderer.show_map` (`MinimapPart` nodes); `--minimap-node` is gone
  (checked first: identical on every case). About 2 % fewer frames uncapped
  (0.03 ms a frame), nothing at the cap.
- The party's red screen is a node (`Character3D._show_red_screen`, a
  `PanelQuad`); the console's `crit <percent>` (dev) and the case
  `battle_crit` (an enemy's critical hits on the party, frame by frame).
- Deleted (about 1,100 lines): the fifteen flags (`battle_screens`,
  `battle_flash`, `battle_legend`, `battle_enemy`, `battle_panels`,
  `battle_deck`, `battle_legend_back`, `battle_attack_name`,
  `battle_deck_text`, `battle_legend_text`, `battle_attack_text`,
  `battle_enemy_quads`, `battle_effect_draw`, `battle_effects`,
  `effect_waits`) with the legacy drawing they kept (the legacy effects'
  quads and the Flame's pre-run too; `ParticleSystem.gpu_path()`), the
  helpers only they reached (`AbstractCard.drawCard`, `LevelUpBar.draw`,
  `BattleEnemy.drawSlice`, `AttackText.draw3DText`, `Object2D.drawTex`,
  `BattleProgressBar.draw`, `Utils3D.draw3DPart`, `draw3DBackside`, the
  effects' `drawParticle`s …) and dead code: `Clock` and its `TimeBar`,
  `BattleScrollBar`, `SwordBackground` with `SystemDrawable`. The git history
  up to 88bf7d76 has them. No code asks for a `--legacy=` flag now
  (`Main.is_legacy` stays for later phases); `Graphics`' API stays whole
  until phase 5.
- Parity (tolerance 0; 446 cases, 11,656 shots; the baseline `z0base` on
  88bf7d76 equals `p3node`): the final run `z2after` vs. the golden after the
  minimap's switch: every shot, log and per-case error and leak line
  identical (3 script errors, 2,421 errors, 16 exit leak lines); the removed
  names on the 45 battle cases behave as no flag; `--hide-particles` on them
  vs. a golden with it: identical. Only `z2after` is kept in
  `tools/parity/out`.
- Prepared (plan 9.4, "Prepared after the closing"): what is left before
  phase 5 and the recommendation: phase 4.3's input wrapper next
  (`docs/phase4_3_prompt.md`), step C of the battle once decisions 3, 6 and 8
  are made.

**Modernization phase 4.4's rollout, part 5 (the battle's 3D: the card
effects that are not particles): step B done** (2026-11-20; plan 9.4,
"Results of the rollout, part 5"; conventions in `docs/ARCHITECTURE.md`
section 15, "The card effects that are not particles";
`docs/phase4_4_rollout5_prompt.md`):
- Demolish's lit spheres, Death's image and Slow's clock and hands draw
  through `PanelQuad` (one per legacy batch, in its chunk and slot): the
  quads through `Particle.show_particle` (`Graphics.place_centered_current_2d`,
  `Utils3D.show_quad`), each sphere through `SphereParticle.show_particle`
  (`gluSphere` captured with `begin_capture_3d`, shown or merged by
  `Utils3D.show_triangles`: three spheres a batch, as the 60,000-vertex
  limit merged them; `PanelQuad.show_triangles`). The spheres keep
  GLBackend's look: lit by the light state the frame ends with (white discs
  on Berca's floor, near-black ones in Serphia's area). The legacy systems
  keep the particles, the coroutines (started in the first draw) and the
  waits. Flag `--legacy=battle_effect_draw`.
- Found: Salmonman's Chrono (his first attack; Memory Salmonman's too, and
  Menthu's "Salmonman's Distortion") plays Slow's clock from his attack frame
  in `BattleEnemy.draw`, in the floor's scene chunk. Quitting while a
  `Scheduler.after` callback is pending (the party's 150 ms hide after an
  enemy's hit) segfaults at exit: reproducible (7 of 7), gone with the tasks
  cleared at the start of `Main._exit_tree` (not applied: its own change,
  proposed in plan 9.4); part 4's unexplained crash fits it.
- Coverage: new cases `battle_effects_image` (Death 1, Slow 1),
  `battle_effects_demolish` (Demolish 1, 2, 3), `battle_effects_chrono`
  (Salmonman's Chrono), `battle_effects_area` (Demolish 1, Slow 1 in
  Serphia's area), each every frame through the effect; 1,681 shots; 445
  cases, 11,468 shots.
- Parity at tolerance 0: golden `p1gold` vs. node `p2node` and, on the final code, `p3node` 11,468 of
  11,468 shots, logs and per-case error lines identical; the new flag, all
  thirteen 4.4 flags, and with `battle_effects` added: identical (4,542
  battle shots; 11,468 for all flags on every case). No legacy triangle or
  quad left while the effects draw with the flag off (counters on the 44
  battle cases).
- Frame rate: Demolish 3 stalls in both paths (about 42 ms of GDScript
  sphere geometry a frame on a floor). Measured frame by frame (seeded,
  uncapped, windowed: identical frames), the node path costs the same since
  a merged node builds its mesh once a frame (`PanelQuad.queue_triangles`;
  rebuilding it per sphere had cost 6 ms): draw 42.5 vs. 42.4 ms, frame
  interval 52.2 vs. 52.0 ms. Normal runs: capped 60 → 60 at a turn and
  during Death and Slow; uncapped Death 286 → 311, Slow 280 → 301; the
  Demolish samples (one-second `fps=`) spread 10–259 in both paths.
- Afterwards `p3node` (445 cases, 11,468 shots, the final code) is the set
  to keep in `tools/parity/out`. Scripts in `out/_work`: `probe_fx_patch.py`
  (the effects probe, on HEAD 54221fca), `probe_fx_report.py`,
  `legacy_fx_patch.py` (the counters), `timing_fx_patch.py` (per-frame
  times of the effects' draw), `fps_fx.sh` with `fps/fps_fx*.txt`,
  `full_runs5.sh`, `final_runs5.sh`, `battle_cases5.txt` (44 battle cases).
- Prepared (plan 9.4, "Prepared after part 5"): the closing of phase 4.4
  (the exit-crash fix first, the minimap's node as the default, the party's
  red screen as decided, the flags and their legacy drawing); the next
  prompt is `docs/phase4_4_close_prompt.md`.

**Modernization phase 4.4's rollout, part 4 (the battle's 3D: the texts
among the chunks, the attack's background and the enemy's card): step B
done** (2026-11-20; plan 9.4, "Results of the rollout, part 4"; conventions
in `docs/ARCHITECTURE.md` section 15, "The texts among the chunks";
`docs/phase4_4_rollout4_prompt.md`):
- The attack name (two `ShadowText`s), the deck's lines and the legend's
  lines (a `MenuText` each) and the attack texts (`scenes/ui/AttackTexts`,
  each text at its projected point and pixel size) are UI nodes in the
  frame's 2D order where each was drawn (`Graphics.show_ui`); from the first
  of them on, the frame's later 3D chunks are composited on the UI layer
  (the same pixels). `AttackBackground` and `EnemyCard` (and their `initDraw`
  quads) are `PanelQuad`s (`Object2D.show_tex`). New bridges
  `Graphics.place_multi_string`, `place_multi_centered_text`,
  `AttackText.place_3d_text` (shared with the legacy `draw3DText`),
  `AttackTextText.place_text`. Flags `--legacy=battle_attack_name`,
  `battle_deck_text`, `battle_legend_text`, `battle_attack_text`,
  `battle_enemy_quads`.
- Coverage: new case `battle_texts` (a damage text from its first frame to
  its last; an Ogre's heal at 74 px after the console's `heal -700
  enemies`, every frame); 379 shots; 441 cases, 9,787 shots.
- Parity at tolerance 0: golden `t1gold` vs. node `t2node` 9,787 of 9,787
  shots, logs and per-case error lines identical; each new flag, all twelve
  4.4 flags, and with `battle_effects` added: identical. No legacy text or
  quad left with the flags off (counters on the 40 battle cases).
- Frame rate (normal runs, legacy → node): capped 60 → 60 on a floor and in
  Serphia's boss area; uncapped no difference beyond the spread between
  repeats (turn on the floor 312, 305, 306 → 325, 299, 324; in the boss area
  436, 353, 365 → 372, 430, 420). One boss-area node run segfaulted at exit
  after AutoPlay's `quit` (no output, no Windows event); 10 repeats each way
  and every parity run exited 0 (plan 9.4, "Found on the way").
- Afterwards `t2node` (441 cases, 9,787 shots) is the set to keep in
  `tools/parity/out`. Scripts in `out/_work`: `probe_text_patch.py` (on
  `probe_panels_patch_head.py`), `probe_text_report.py`, `probe_text_runs.py`,
  `legacy_text_patch.py`, `fps_texts.sh` with `fps/fps_texts*.txt`,
  `full_runs4.sh`, `battle_cases4.txt` (40 battle cases).
- Found: the GPU weather's front pass is under the battle in every frame
  with battle text since P2 (plan 9.4); `SwordBackground` is never drawn (as
  the Java); Demolish's spheres are lit by the light state their `end` pops
  back (GLBackend's lights are global shader parameters).
- Prepared (plan 9.4, "Prepared after part 4"): part 5, the effects that are
  not particles (Demolish's spheres, Death's and Slow's images); the next
  prompt is `docs/phase4_4_rollout5_prompt.md`.

**Modernization phase 4.4's rollout, part 3 (the battle's 3D: the deck,
the hand and the legend's gradient): step B done** (2026-11-18; plan 9.4,
"Results of the rollout, part 3"; conventions in `docs/ARCHITECTURE.md`
section 15, "The deck and the hand"; `docs/phase4_4_rollout3_prompt.md`):
- The weapon's mode icon and slots (one side each, turning), the weapon's
  cards, the hand's slots and the save slot, the shown cards, the pointer,
  the saved card and the pile's top card (each card's picture, balls and
  back), the deck's gradient, the target hand, the legend's gradient and
  `GLSlot.initDraw`'s stray quads draw through `PanelQuad` (one per legacy
  batch, in its chunk and slot, keyed `[instance id, part]`). Part 2's
  `CreatureRow.show_panel_quad` is the shared `Utils3D.show_quad` (merges:
  a card's balls, the hand's slots, weapon slots of one image, two gray
  cards' backs); new bridges `Utils3D.place_3d_backside`,
  `Object2D.show_tex`; twins in `GLSlot`, `AbstractDeck`, `GLCard`,
  `GLHand`, `GLDeck` and `Legend`. Flags `--legacy=battle_deck`,
  `battle_legend_back`.
- Coverage: new cases `battle_deck` (the slides, the dealt cards, the save
  slot, cards into the weapon, one still turning, a card turning gray, the
  hand on every creature, frame by frame), `battle_deck_three` (the hand on
  three enemies and the party) and `battle_deck_init` (a battle's first
  frames on Grivera, with `initDraw`'s quads in front of the eye: they
  show nothing); 364 shots; 440 cases, 9,408 shots.
- Parity (tolerance 0; golden `d1gold`, node `d2node`): golden vs. node,
  every case: every shot, log and per-case error and leak line identical;
  each new flag vs. node and vs. golden on the battle cases, all seven phase
  4.4 flags vs. golden on every case, and with `--legacy=battle_effects`
  added vs. a golden with it on the battle cases: identical. No legacy quad
  of the deck, the hand or the legend's gradient is emitted with the flags
  off. `tools/check.sh`: 0 failed.
- Frame rate (normal runs): capped 60 → 60; uncapped floor 318, 297, 290 →
  291, 286, 268, boss area 362, 411, 403 → 360, 322, 374 (legacy → node;
  likely a small cost of the ~25 meshes rebuilt per frame, near the runs'
  ±10 % spread).
- Afterwards `d2node` (440 cases, 9,408 shots) is the set to keep in
  `tools/parity/out`. Probe scripts in `out/_work`: `probe_panels_patch_head.py`
  (part 2's probe for code with the panels' twins) + `probe_deck_patch.py`,
  `probe_deck_report.py`, `chunk_layout.py`, `hand_trace.py`,
  `deck_batches.py`, `legacy3d_deck_patch.py` with `legacy3d_deck_runs.sh`,
  `fps_deck.sh`, `full_runs3.sh`, `battle_cases3.txt` (39 battle cases).
- Prepared (plan 9.4, "Prepared after part 3"): part 4, the texts among the
  chunks (the attack name, the deck's and the legend's lines, the attack
  texts) with `AttackBackground` and `EnemyCard`; the next prompt is
  `docs/phase4_4_rollout4_prompt.md`.

**Modernization phase 4.4's rollout, part 2 (the battle's 3D: the info
panels): step B done** (2026-11-13; plan 9.4, "Results of the rollout, part
2"; conventions in `docs/ARCHITECTURE.md` section 15, "The info panels";
`docs/phase4_4_rollout2_prompt.md`):
- The rows' gradients and each creature's portrait, progress bar (three
  quads), info texture (the legacy Image), element icon and boosts' cards
  draw through `PanelQuad` (`scenes/battle/PanelQuad.tscn`, a MeshInstance3D
  per legacy batch, in its chunk and slot through `Graphics.show_node`,
  keyed `[instance id, part]`; the enemy row's gradient joins the character
  row's node in the frames its batch merged into it). Twins
  `Creature3D._show_panel` and its parts, `BattleProgressBar.show_bar`, the
  rows' `drawBack`; bridge members `Graphics.place_quad`, `place_gradient`,
  `batch_mark`, `Utils3D.place_3d`, `place_3d_coords`, `place_3d_part`,
  `CreatureRow.show_panel_quad`. Flag `--legacy=battle_panels`. The party's
  red screen (never visible, no probed frame) stays a legacy batch.
- Coverage: two new cases (`battle_rows`: three Demon Goblins, the rows'
  slides, lives under 20 %, a dead party member, the info texture's
  rebuilds; `battle_rows_boss`: the rows sliding in and out around
  Salmonman's words; 126 shots); 437 cases, 9,044 shots.
- Parity (tolerance 0; golden `f1gold`, node `f2node`): golden vs. node, every
  case: every shot, log and per-case error and leak line identical (3 script
  errors, 2,421 errors, 12 exit leak lines in both); `--legacy=battle_panels`
  vs. node and vs. golden on the 36 battle cases (2,118 shots), all five
  phase 4.4 flags vs. golden on every case, and with `--legacy=battle_effects`
  added vs. a golden with it on the battle cases: identical. No legacy panel
  quad is emitted with the flag off (prints in `Graphics._emitTriangles`).
  `tools/check.sh`: 0 failed.
- Frame rate (normal runs): capped 60 → 60; uncapped floor 298, 299, 289 →
  266, 289, 291, boss area 336, 357, 399 → 321, 392, 325 (legacy → node; the
  runs spread by ±10 %).
- Afterwards `f2node` (437 cases, 9,044 shots) is the set to keep in
  `tools/parity/out`.
- Audio-device events (WASAPI "GetBufferSize error" and "output_device
  invalidated") appeared in some logs of every recording that day: they are
  the machine's audio output changing, not the change; `errcounts.py` counts
  them apart from the error lines.
- Prepared (plan 9.4, "Prepared after part 2"): part 3, the deck and the
  hand (with the legend's gradient); the next prompt is
  `docs/phase4_4_rollout3_prompt.md`.

**Modernization phase 4.4's rollout, part 1 (the battle's 3D: the enemy):
step B done** (2026-11-13; plan 9.4, "Results of the rollout, part 1";
conventions in `docs/ARCHITECTURE.md` section 15, "The battle's 3D";
`docs/phase4_4_rollout_prompt.md`):
- The enemy's frame and slice draw through `EnemyView`
  (`scenes/battle/EnemyView.tscn`, a MeshInstance3D: the legacy quads in eye
  space with GLBackend's material of the render state there) in the 3D
  chunk and batch slot of its batch (`Graphics.show_node`); twins
  `BattleEnemy._show_frame`, `_show_slice`; bridge members
  `Graphics.material_3d`, `eye_points`, `eye_normal`. Flag
  `--legacy=battle_enemy`. The rest of the battle's 3D is legacy.
- The floor's walls are drawn in a fixed order (`DungeonFloor.show_walls_in_order`:
  an instance per surface, `WALL_SORTING_STEP` apart, called by
  `DungeonScene.show_floor` after a prototype look's `floor_built`): as one
  instance their surfaces tied in Godot's transparent sort and a battle's
  instances reordered them (1/255 where two overlap; plan 8.3's 1/255 too).
  New goldens for it: 1,686 of 8,918 shots differ from the old ones, on
  floors only (1/255; 4 shots of Temple of Aegis 27–29/255).
- Coverage: three new cases (`battle_enemy`, `battle_panels`,
  `battle_enemy_rise`; 661 shots: the enemy's hide, shake and slice frame by
  frame, an Ogre's attack frames, the slots' flip, haste and slow bars,
  boosts, the shuffle, Menthu's rise); 435 cases, 8,918 shots.
- Parity (tolerance 0; golden `e2gold`, node `e2node`): identical on every
  case (logs and error lines too); the flag, all four phase 4.4 flags and
  `battle_effects` with them identical to the golden; no legacy quad while
  the enemy draws with the flag off; `--minimap-node` identical on the
  battle cases now.
- Frame rate (normal runs): unchanged (60 capped; uncapped within the
  spread, plan 9.4).
- Afterwards `e2node` (435 cases, 8,918 shots) is the set to keep in
  `tools/parity/out`.
- Prepared (plan 9.4, "Prepared after part 1"): part 2, the info panels;
  the next prompt is `docs/phase4_4_rollout2_prompt.md`.

**Modernization phase 4.4's pilot (the battle's 2D top layer): step B done**
(2026-11-11; plan 9.4, "Results of the pilot"; conventions in
`docs/ARCHITECTURE.md` section 15; `docs/phase4_4_prompt.md`):
- An enemy's red flash, the result screen, the spoils screen with its
  level-up bars and the legend's button icons draw through UI nodes in the
  battle's top layer (after the labyrinth's or boss area's dialog): the
  flash and the dims are Fade nodes on UI (`Graphics.show_fade_colour_white`,
  `show_fade`), the scaled background a `LevelBar` quad, the lines over their
  shadows `MenuText` entries (`ResultScreenBase.shadow_lines`,
  `value_lines`), the played cards `CardView`s, the bars `LevelBar` parts
  (`LevelUpBar.place`), the icons `MenuBackground` pieces. No new scene. The
  legacy battle keeps the state, the input and the timing.
- Flags: `--legacy=battle_screens`, `battle_flash`, `battle_legend`; with all
  three the top layer is drawn exactly as before.
- Coverage: four new cases (`battle_result`, `battle_spoils`,
  `battle_spoils_skip`, `battle_flash`; 161 shots: the result screens of one
  enemy, two, three cards and support, "Paused" over one, the legend's slide
  frame by frame, the spoils screen step by step with a level up into a
  class's last level, "Max level", a dead member, a dropped item, CROSS
  skipping ahead, two critical hits' flashes frame by frame); 432 cases in
  all, 8,257 shots. Dev only: the console's `exp` (experience level after
  level) and `drop` (drop data for the battle's enemies).
- Parity (tolerance 0; golden `c44gold`, nodes `c44node`): golden vs. nodes
  identical on every case (logs and error lines too); each flag alone and
  all three vs. nodes and vs. the golden identical; no legacy text or quad
  in any top-layer frame with the flags off.
- Frame rate (normal runs): 60 capped either way; uncapped the battle's 3D
  under the screens dominates (about 290 FPS on Berca's Ogres) and the
  change is within the run-to-run spread (plan 9.4).
- Afterwards `c44node` (432 cases, 8,257 shots) is the set to keep in
  `tools/parity/out`.
- Found: `Clock.draw` has no caller (no "Fleeing", no time bar: the plan was
  wrong), no enemy has drop data, "Level up!" shows without a level up when
  the experience exactly fills the bar, the party's red screen is drawn
  behind the near plane (all original: plan Appendix).
- Prepared (plan 9.4, "Prepared after the pilot"): the rollout of the
  battle's 3D, part by part, with its order and sizes; the next prompt is
  `docs/phase4_4_rollout_prompt.md`.

**Character sprite sheets (2026-11-03): plans A and B done**
(`docs/VILLAGER_SPRITES_PLAN.md`, "As built"; conventions in
`docs/ARCHITECTURE.md` section 9, "Character frames and sheets"):
- A: every frame of a walking character is 36×56 (106 sets of 36×55 padded
  at the bottom, the five sitting villagers at the right and bottom;
  `tools/art/pad_character_frames.gd`). The two unreferenced 128×192 sheets
  `Characters/Kin.png` and `Celis.png` are deleted.
- B: each of the 198 walking sets is one sheet `<Name>_sheet.png` (4×4
  cells of 36×56 at a 40×60 pitch, the gutter filled with the cells'
  extruded edges; `CharacterSheet`, `tools/art/pack_character_sheets.gd`);
  its 16 frame files and `.import` files are deleted (3,168 of each). The
  legacy code keeps its frame paths: `ImageHandler._loadTexture` turns a
  frame path without a file into an AtlasTexture of its sheet's cell
  (`CharacterSheet.frame_texture`), `ActorView` looks frames up by atlas
  and region, `GameTexture.getImageTexCoords` gives the legacy drawing the
  cell's coordinates. The 152 village SpriteFrames with such frames hold
  AtlasTexture sub-resources (`tools/art/rewrite_sprite_frames.gd`).
  Single frames (36×56 villagers, sitting villagers, zodiac images, `ball`,
  `Characters/Animation`, props) stay single images.
- Not `filter_clip` (as the plan had it): with it a cell's last row and
  column differ by up to 3/255 even unzoomed; the extruded gutter keeps a
  1:1 frame identical (plan B, "Layout").
- Coverage: two new cases, `sprites_villager_walk` (all 16 frames and two
  standing poses of Flog, 36×56, in Alares) and `sprites_party_walk` (all
  16 frames of Kin, Celis and Zalzi in Berca): 409 cases and `bridge_test`,
  7,685 shots. The other frames the change touches were already in cases
  (`tools/parity/cases.txt` says which).
- Parity (tolerance 0; sets `sbase` before, `spadA` after A, `spB`/`spB2`
  after B; machine-specific, in `tools/parity/out/`): same exit codes,
  shot counts and error lines throughout (apart from WASAPI audio device
  lines); B's self-diff identical. Only zoomed cutscene shots differ: A in
  106 shots (the padded edge of the 36×55 frames with pixels in their last
  row and of the sitting villagers, up to 65/255, and 1/255 rounding),
  B in 300 more (1–2/255 rounding with the sheet's size, 5 alpha-test
  flips). Every differing pixel is on a changed sprite (plan, "As built").
- Checks beyond parity: an export (a village and a cutscene run without
  errors), full screen (no frame edge shows), the editor's previews
  (identical), Parasne's first load about halved (512–632 → 254–397 ms).
- Content quirks found on the way: `tickets/triage.md` C1–C7 (two more
  invisible villagers, Storygroup's empty frames, KinSmall, the
  unreferenced and duplicate sets).

**Closing phases 1 to 4.1 (2026-11-06): done** (plan 6.9, 7.9, 8.4, 9.1;
decision 5 decided in plan section 13):
- Deleted: the 86 `.vil` and 85 `.map` files (80 floors, 5 world and
  airship maps), their parsers (`MapLoader`'s, `MenuMapLoader`,
  `PillarWalls`, the world map loaders' inner classes), the converters and
  data checks (`map_to_scene`, `world_to_scene`, `tile_art`,
  `verify_dungeons`, `verify_world_map`), `docs/CONVERTING_DUNGEONS.md`, the
  bridge test, the display lists and every legacy drawing those phases kept
  (the floor, the objects, the weather and save points, the village and
  cutscene particles, the dialog family, fades, emotions, mission, pause
  overlays, cutscene images and texts, tutorials, the world map and the
  airship), with their flags. The git history up to aab714c9 has them.
- The legacy code still names places by their `.vil` and `.map` names:
  `VillageScene.path_for` and `DungeonScene.path_for` resolve the scenes
  through `file_index.txt` without regard to case (`tools/gen_file_index.py`
  lists the village and dungeon scenes for it). The debug console reads the
  floors from the scenes; the remake tool's obstacle groups are in
  `tools/village_remake/obstacle_groups.json`. The scenes are edited by hand.
- Kept: the battle effects' `--legacy=battle_effects` and `effect_waits`
  (phase 4.4), phase 4.2's flags, the minimap on the 3D bridge (8.4).
- Parity (tolerance 0; sets `cbase` on aab714c9 and `cafter2`, 409 cases,
  7,674 shots): identical shots, logs and per-case error and leak lines;
  `cbase` also equals the leak cleanup's `leakfinal`. An export runs a
  village, a floor, the world map and a cutscene.
- The open tickets that name `.vil` or `.map` lines say where the data is now.

## Plan (what is left)

0. **Modernization:** phases 1 to 4.1 are closed (2026-11-06), phase 4.2
   too (2026-11-07); phase 4.4's pilot, the battle's 2D top layer, is done
   (2026-11-11), and the rollout's five parts, the enemy and the
   info panels (2026-11-13), the deck, the hand and the legend's gradient
   (2026-11-18), the texts among the chunks with the attack background
   and the enemy's card, and the card effects that are not particles
   (2026-11-20), and phase 4.4 is closed (2026-11-22): every mode is
   through step B and closed. Phase 4.3 is done: the input wrapper (done and
   closed, 2026-11-22), the `Game` autoload (2026-11-25), audio
   (2026-11-28) and saves (2026-12-02). Step C of the battle (decisions 3,
   6 and 8 decided, 2026-12-03): part 1, the facts, the battle log and the
   slides as nodes, is done (2026-12-03), part 2, the texts' lives as
   nodes (2026-12-04), and parts 3 and 4, the deck's cards and slots, the
   attack name, the enemy's motion, the hide timers and the spoils' ticks
   as nodes (2026-12-05), part 5, the effects' steps and timers as
   nodes (2026-12-05), part 6, the placement and the camera
   (2026-12-06), and part 7, the logic's move (2026-12-07): step C of the
   battle is done. Phase 5 (decided 2026-12-09: six parts, plan 10, "The
   division"): part 1, the battle's drawing without `g`, is done
   (2026-12-09), part 2, the dungeons' 3D (2026-12-11), and part 3, the
   UI's order (2026-12-18). Next part 4, the 2D twins
   (`docs/phase5_2d_twins_prompt.md`), once its three decisions are
   confirmed (the modes' `draw(st)` and own state, the state between
   modes, a cutscene's zoom). The other modes' step C is open. The audio tickets of
   `TODO.md` and the saves' quirks
   (`tickets/triage.md` S1 to S7, COTZ-045) at any time (checked with the
   audio log and the round trip). Record goldens
   before each change.

1. **Performance:** since P2 the labyrinths with rain or snow run at 60 FPS
   (Forest Path was 35, Ice Cavern--Frozen Field 50; plan 6.12), and since
   the particles phase every village measured (plan 6.10). The card effects
   no longer stall battles (Wind 3 dropped to 7 FPS, Menthu's Flame stopped
   the game for 10.5 s); the first effect of a battle compiles its shaders
   (one frame of about 0.1 s). Loading the largest floor takes ≈180 ms with
   the scene, 5 ms from its `.map` (plan 7.8); a save point no longer adds
   ≈0.4 s. Per-frame fades assume 60 FPS. Measure with the `fps=` value
   that AutoPlay prints with every `log`/`shot`, in normal runs.
2. **More runtime coverage:** the later chapters and
   their bosses (the riddles and the stores' buying, selling, merging and
   resting have cases since phase 4.2). Compare look and timing with the original
   logic.
3. **Polish (former step 4):** fades at 60 FPS, music transitions (the
   parity cases run `--mute`; `parity.sh record … --music` and the audio log
   check what plays, a person what is heard; `TODO.md`'s audio items),
   saves in `user://saves/`, export (install the 4.7 templates;
   `export_presets.cfg` already includes `maps/*`).

## Useful facts

- Godot: `C:\Users\c06ks\Work\Godot\Godot_v4.7-stable_win64_console.exe`.
- `tools/check.sh [paths]`: import pass + compile (default: `src/`, `scenes/`,
  `main/`, `tools/`, `proto/`), prints only errors (locked for concurrent use).
  Run Godot with `< /dev/null` from bash.
- The `Game` autoload (`main/Game.gd`, since phase 4.3) is instantiated in
  every run, `--script` tools too: about 2.4 s to start a headless tool. A
  `--script` tool that names a game class must be a launcher of a
  `<tool>_job.gd` loaded in `_initialize()` (the autoloads' names are
  registered after the tool is compiled: "Identifier not found: Game";
  ARCHITECTURE section 17, "Tools"); the tools of `tools/art`,
  `tools/import` and `tools/village_remake` are, with unchanged command
  lines. The `Music` autoload (`main/Music.gd`, since phase 4.3's audio
  part) is instantiated too, at no measurable cost (2.54 s either way).
- Audio: the music is the `Music` autoload's (tracks on the Music bus, the
  sound effects on SFX; ARCHITECTURE section 18). `--audio-log` prints
  every music and sound call; `tools/parity/parity.sh record <set> --music`
  records cases with the music on (Dummy driver, the log) and
  `tools/parity/audio_log_compare.py <a> <b>` compares two such sets. Godot
  mixes in wall-clock time, also with the Dummy driver: an intro's end and
  the exit leak lines of `--music` runs vary from run to run.
- Battles: `--battle-log` prints every logic event of a battle (turns,
  cards, hits, texts, spoils) on the game clock with the random draws so
  far (ARCHITECTURE section 15, "Step C"); `tools/parity/parity.sh record
  <set> --args="--battle-log" <case…>` records the battle cases with it
  (`tools/parity/out/_work/battle_cases_stepc.txt`: the 45) and
  `tools/parity/battle_log_compare.py <a> <b>` compares two such sets: step
  C's check that a battle stays the same.
- Run a test: `Godot --path . -- --mute [--load="Slot 1"] [--start=<place>]
  --autoplay=tools/autoplay/<script>.txt --shots=<dir>` (add `--headless` for
  a run without screenshots). AutoPlay prints `mode=<game mode> sub=<battle>
  battlemode=<n> enemies=<names> place=<place> fps=<n>` at every `log`/`shot`;
  scripts can loop (nested) with `mark` … `loopuntil [!]<text> <ms>` (see the
  header of `src/main/AutoPlay.gd` and `tools/autoplay/battle.txt`). Its
  buttons are pressed once (no repeat, as always); `keydown`/`keyup` hold a
  real key, which repeats as a player's does (the keyboard's path; there are
  no echo events for injected keys). A key sent right after a `shot` arrives
  late in a normal run (the shot's readback stalls the frame).
- Use the shipped `Slot 1` (or `Start`) save with `--start`; the saves in
  `maps/Banks/testStarts/` are from an older data version (they start at
  `The_Story_of_the_World`, which main.bank no longer has: always give
  `--start`). `--load` without `--start` starts at the save's place (at its
  `labpos` node in a labyrinth). Note that a normal
  run reads `user://saves/<slot>.sav` first when it exists (a slot you saved
  in the game shadows the shipped one); deterministic runs (`--seed`) read
  only the shipped saves. The format is `docs/SAVES.md`; after editing a
  save by hand, `tools/saves/roundtrip.sh <out dir> <file>` lists every
  line the game drops or changes (about 8 s a file, headless).
- Parity: `tools/parity/parity.sh record <set>` / `compare <a> <b>` /
  `ab "<args a>" "<args b>" [case…]`, see `docs/ARCHITECTURE.md` section 7.
  Runs are windowed (screenshots need a renderer); all 446 cases (11,656
  shots) take about 34 minutes with `--jobs=3` at about 5-6 GB free (the
  441 cases about 26 minutes with `--jobs=4` at 7.5 GB free; the 437
  cases about 30 with `--jobs=3` at 4.6 GB free; 19 with
  `--jobs=5` for 417 cases, 14-15 with `--jobs=8` when 10 GB are
  free at idle; check first: with 7 GB free, 8 jobs crashed runs) on 12
  logical cores (run nothing beside them, not even a headless compare:
  16 GB run out, plan 12); a compare of two full sets takes about 6
  minutes (441 cases; 7 for 446); a full set is about 8 GB (8.2 GB for 446; 6.9 GB for 441; the disk was 96% full
  once) since
  the particles run on the GPU (60-70 minutes before P2; `--uncapped`).
  Recording from a
  copy of the project (without `.git` and `tools/parity/out`, about 2.4 GB)
  keeps the tree free for edits meanwhile; move the set back into `out/`.
  The `fps=` values of parity runs are meaningless; measure performance in
  normal runs. Do not type while a recording runs (a new run's window takes
  the focus). Never edit a driver script while a background run executes
  it: bash resumes a running script at its old byte offset (a CRLF
  conversion shifts it too); give each stage its own file.
- The developer console (§ / ` / F1 in debug builds, README) jumps to any
  place (`goto`). It replaces the Cheater (formerly SELECT + DOWN, i.e.
  Space + Down), whose menu of places, stories and buildings its `cheater`
  command still opens; `tools/autoplay/stores.txt` shows how to drive it,
  and the case `cheater_menu` shoots it (its list is a `MenuList` node since
  phase 4.2's closing).
- Time units: `update(elapsedTime)` in **ms**; `draw(g)` per frame at 60 FPS.
- The original really ran at ≈30 FPS, not `Values.FPS = 60`: its
  `organizer/FPSAnimator` sleeps a fixed 23 ms after every vsynced frame.
  Anything that changes per update instead of per ms runs twice as fast in the
  port. The particles that fade per update but move per ms (village systems in
  `bodies/system/ParticleSystem.update`, card/enemy effects in
  `particleSystem/ParticleSystemPacket.update`) are stepped by
  `Values.originalFrameStep` for this reason (the card effects' legacy
  systems still step, with a smaller pool, for the waits; the village
  systems' legacy simulation is removed: the GPU systems run the same laws
  as per-second rates every frame).
  The purely per-frame ones (labyrinth weather, save points) run their laws
  as per-second rates at 60 steps a second since P2; the battle background
  snow (dead code) still runs at 60 updates per second.
- Positions from `Values.createNormalPoint(x, y)` are `[y, x]`.
- Content quirks met in phase 1 (kept; all of them, with the dungeons', are
  in `tickets/triage.md`): "Zazo at Night - 0" asserts (Java quit the game)
  unless its loot `Zazoname` is taken (equipment "2"); the Zazo night stores
  name images that do not exist (`inn.jpg`, `burt.png`); no story reaches
  Zazo, Pass to Zazo or Port of Zazo at night (`--start-time=night`);
  "Pensara - The North District - Farmer House" quit the game on entry
  until COTZ-023 (villager Dido's patrol was not closed; `Instructions.check`
  now has the villager assert instead); Berca - 1 named a villager Herman
  without a `.char` file and had a loot line without its directions (an
  unreachable draft, replaced by Berca - 2 in COTZ-027); Zazo - Tent has no
  villager images; Podd's image path (Civil House) cannot resolve;
  Alares - 1, Dellna - 2,
  Parasne - 2, Kin's Place, Zazo - Farl's House and several night variants
  have no obstacles (Zazonode2's timeline was commented out, restored
  in COTZ-016); Tutorial1, Dorma's Tranquility and Menthu Battle were
  reached by nothing (removed in COTZ-034). Saves:
  "Start demon1" has Kin and Celis, "Start demon2" adds Borealis, "Start
  Menthu1" and "Start d3" add Zalzi; "Slot 2" and "Slot 3" are an older
  data version (loading them asserts for each missing labyrinth node).
- Project copies for recordings: `robocopy <project>
  <project>\tools\parity\out\_gold /E /XD <project>\.git
  <project>\tools\parity\out /MT:16` (~20 s, 2.4 GB; exit code 1 means
  copied), then the copy's own `tools/parity/parity.sh`; move its sets into
  `out/`. Not in the session scratchpad (`%TEMP%`): Windows' temp cleanup
  deletes the copies' old files when the disk is full (2026-11-07: a
  recording failed half-way); `tar` keeps the old times too. Run the copy's
  own `tools/check.sh` (0 failed) before recording or probing from it: a
  probe copy whose patch broke a script made four headless runs allocate
  until Windows ran out of memory (two hard lock-ups, 2026-11-11/12). Beside
  multi-job runs keep `tools/parity/watchdog.ps1 <stop file>` running
  (powershell; it kills a Godot run from a copy under `out/_*` over 3 GB,
  or the largest below 1 GB free, and logs to `out/watchdog.log`; create
  the stop file to end it).
- The game's code never quits: Java's `System.exit` checks are `assert`s
  (the editor's debugger stops there; a console run prints a SCRIPT ERROR
  and goes on), and `GameCore.exitGame()` is only the player's Escape.
- GDScript gotchas met so far: unqualified calls to methods named like builtins
  (`load()`) hit the builtin → use `self.load()`; inner classes may not shadow
  global/native class names; overrides need ≥ parent parameter count with extras
  defaulted; never put NUL bytes in strings; subclass `_init` must call
  `super(...)`; static initializers must not read other classes' statics;
  functions typed `-> String`/`-> Dictionary` cannot return null.
