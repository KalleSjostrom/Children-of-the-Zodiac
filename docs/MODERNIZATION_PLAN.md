# Modernization plan: from the GL emulation to Godot scenes

Status: **phase 0 done** (2026-10-16); **phases 1, 2, 3, 4.1 and 4.2 done
and closed** through step B, their legacy paths, `--legacy=` flags and the
`.vil` and `.map` files removed (decision 5, 2026-11-06): the villages (63
places, 86 variants; pilot 6.7, rollout 6.8, closing 6.9), the dungeons (80
floors; 7.7, 7.8, closing 7.9), the shared UI and transitions (8.1, 8.3,
closing 8.4), the world map and the airship (9.1 and its closing), the
title, the game over, the menu, the stores and the mini-games (9.2: the
pilot, three rollout parts and the closing, 2026-11-07); **the particles
phases P and P2 done** (6.10, 6.12; the village and dungeon legacy paths
closed with phases 1 and 2, the battle effects' stay until 4.4); 4.3 and
4.4 are prepared (9.3, 9.4: 4.4's top layer recommended next); the rest of
phases 4–5 are proposals. The plan
assumes the state described in `docs/HANDOFF.md` (all classes ported, main
paths run). Conventions for new code: `docs/ARCHITECTURE.md`.

## 1. Goal

Today the game is a faithful file-by-file port of the Java/JOGL original.
Every object draws itself every frame through `src/graphics/Graphics.gd` +
`GLBackend.gd`, an emulation of OpenGL 2 immediate mode. Villages and dungeons
exist only as text files (`maps/Village/**/*.vil`, `maps/Labyrinth/*.map`) that
code turns into draw calls. `main/Main.tscn` is a single `Node2D`. Nothing about
a village or dungeon can be seen or edited in the Godot editor.

**Goal:** game content becomes Godot scenes (`.tscn`) and resources (`.tres`)
that can be opened and edited in the editor. Godot nodes render them
(`Sprite2D`, `Camera2D`, `AnimatedSprite2D`, `MeshInstance3D`, `GPUParticles*`,
`Control`), and the GL emulation is eventually deleted.

**Non-goals** (for this plan): changing gameplay, story or balance; new art;
widescreen (see section 13); rewriting the cutscene language.

## 2. Findings: how the game renders today

### 2.1 The frame

* `src/main/Main.gd` `_process`: input → `Scheduler`/music →
  `Organizer.update(ms)` → `backend.begin_frame()` →
  `organizer.testDraw(graphics)` → `backend.end_frame()`.
* `GLBackend` splits each frame into chunks in draw order. 2D chunks become
  pooled `RenderingServer` canvas items. 3D chunks become pooled `SubViewport`s,
  each with its own `World3D` and camera. Every 3D batch is rebuilt as an
  `ArrayMesh` every frame (`Viewport3D.end_frame`) and composited back as a
  texture rect. Only display lists (`compileDrawList`) survive between frames.
* Materials are generated from GL state keys (blend, depth, cull, alpha
  function, fog, lighting). A custom spatial shader emulates fixed-function
  lighting and fog through global shader uniforms.
* **Consequences:**
  * Nothing is visible in the editor.
  * The engine does no culling or batching, and none of Godot's lighting
    is used.
  * GDScript cost grows with everything drawn: weather runs at 20–30 FPS
    (HANDOFF, "Performance").
  * There are ordering artefacts: TODO "Some walls are seen through others".
    All 3D batches go through the transparent pipeline, ordered by
    `sorting_offset`.
  * Timing is tied to frames (`Values.originalFrameStep` workarounds).
* **Size:** ≈46,400 lines of GDScript in 375 scripts. 142 files define a
  `draw(...)` method. Raw GL calls (`glVertex*`, `beginQuads`, `callList`, …)
  are concentrated in `graphics`, `labyrinth`, `particleSystem` and `weather`.
  High-level `Graphics` calls (`drawImage`, `drawString`, …) are mostly in
  `menu`, `battle`, `store` and `villages`.

### 2.2 Villages (89 `.vil` files, 63 places)

* **Which file loads:** `maps/Village/<Place>/<Place>[ at Night] - <status>.vil`.
  `VillageLoader.load` chooses it from `Database.getStatusFor(place)` and the
  `time=night` flag. The variants are real content forks:
  * `Zazo - 0` vs `Zazo - 1` differ in villagers and door signs.
  * Zazo day vs night differ in doors, buildings, shopkeepers and villagers,
    while their obstacles differ by only 8 lines.
* **Commands** (`VillageLoaderMapLoader.executeCommand`, removed in 6.9):
  * `background`, `back w h [as=w:h | extra]`, `offset`, `inside`, `music`,
    `landname`, `villagerFolder`.
  * `start<N> x y dir`.
  * `o x1 y1 x2 y2`: 3,530 obstacle rectangles in 70 files.
  * `door` / `holeDoor` (+ `doorSignFl/Sl`) and `building`.
  * `sign` / `signL`, `loot` / `lootLine`.
  * `villager <name> [statuses]`, `animObj`.
  * `particlesystem name[:layer:active:status]`, `wind`.
* **Art:**
  * The background ships pre-cut into 256×256 tiles
    (`res/Village/<Place>/<Place>folder/xNyM.jpg`), up to 2820×1442 px.
    *Found in the rollout:* three places have one JPEG and no tile folder
    (Menthu Battle, Zazo - Farl's House, Pensara - The Trade District -
    Tower Prison; `DoubleBackground.cutImage2` cuts them in memory), Home
    of the Gods and No Place have PNG tiles with alpha, No Place's
    `as=1:1` draws one 1×1 tile, and Dorma's Tranquility had no art
    (Menthu Battle and Dorma's Tranquility were removed in COTZ-034).
  * The "top" pieces (roofs, treetops) are in `top/`, positioned by
    `top/top.info` (`name:x:y`).
  * Night overlay: `<Place> at Night - 1.png` or `standardOvernight.png`.
  * Animated objects use `animobj/` frame series.
  * The sibling folders `../originals` and `../Children-of-the-Zodiac-master`
    contain no uncut versions, so the tiles are the source art.
* **Rendering** (`DoubleBackground`, `Village.drawBottom/drawTop`):
  1. Draw the visible tiles at the scroll offset.
  2. Draw the sprites sorted by `y`.
  3. Redraw each top piece only if a sprite overlaps it, with alpha test 0.9.
     This is a hand-made occlusion trick.
  4. Draw the night layer, upper and weather particle systems, emotions and
     dialogs.
* **Scrolling:** the background scrolls while the player is inside the
  middle band (`ObstacleHandler.boundingLines/isInMiddle/getBackPos`,
  `BACK_POS`). That is exactly what a `Camera2D` with limits does.
* **Collision:** the player's anchor point is tested against obstacle
  rectangles. The rectangles are inflated by the player size at load
  (`ObstacleHandler.addObstacle`), and each step looks ahead (`Player.canGo`:
  ×1.5 vertically, ×2.5 horizontally). Villager collision is distance based
  (`Player.checkCollision`, < 30 px).
* **Movement** is a fixed step per update
  (`LOGIC_INTERVAL * VELOCITY * speed`), not per ms. This is related to the
  village speed items in `TODO.md`.
* **Villagers:** each villager has a `maps/Village/<Place>/villagers/<Name>.char`
  file with the image, start position, patrol instructions
  (`in angle distance stopped`), dialogs and triggers. Its frames are
  `res/Village/<Place>/villagers/<Name>/<Name>1..16.png`: 4 directions ×
  4 frames (`Sprite._moveImpl`: `ia[i + dir * size]`), 150 ms per frame,
  36×56 standard size. The position is the sprite's top-left corner, and the
  y sort uses it.
* **Cutscenes:** `maps/Story/Sequences/**/*.seq` is a timeline language
  (`actor name=… pos=x;y;dir`, `ins kind=dist|stop|emotion|screenzoom|music …`,
  `dialogsingle`, `dialogpacket`). It addresses actors in village pixel
  coordinates. **Constraint: the village coordinate space must not change.**

### 2.3 Dungeons (80 `.map` files)

* **Structure:** a first-person grid crawler. A floor is a graph of cells,
  numbered row by row on a 16-wide grid (`LabyrinthNode._init`:
  `address / 16`, `address % 16`). The links are given as
  `dir <from> <direction> <to>` (3,963 lines).
* **Geometry:**
  * Every cell is a 4×4×4 cube (`DISTANCE 4`, floor −2, roof +2).
  * There is a wall wherever a cell has no neighbour.
  * Textures are chosen per cell (`wall`, `floor`, `roof`, `normal` ranges;
    `wallTex/floorTex/roofTex` and the `S*` variants).
  * Special geometry: carpet floors (`Horizontal`) and pillar walls
    (`PillarWalls`).
* **Look per floor:** `light0`/`light1`, `material`, `invMaterial`, `fog`,
  `sky` (a gradient quad), `useSnow/useRain/useFire`, `enemyColor`,
  `battleMusic`, `steps`, `mission`. `light0 position=0;0;0;1` is set while
  the modelview is the identity, so it acts as a light at the camera.
* **Objects** ("inventory"): 564 `inv` lines of 25 kinds (counting the
  `--up/--down` variants):
  * `door` 137, `chest` 129, `hinderDoor` 88, `ladderDoor` 35, `button` 31,
    `save` 26, `riddle` 21.
  * Also `floorButton`, `iceButton`, `boss`, `villager`, `triggerDoor`,
    `missionChest`, `bomb` and others.
  * Each one is a flat textured quad facing one direction
    (`Inventory.draw` → `glVertex3f`).
* **Rendering:**
  * Walls, floors and roofs of all cells (no culling) are compiled once into
    a display list (`Labyrinth.init3D` → `LabyrinthRenderer.draw`).
  * Objects, weather (10,000 particles stepped in GDScript) and the minimap
    (`MapRenderer`, drawn in 3D) are resubmitted every frame.
  * The HUD and dialogs are drawn in 2D after `set2DNow`.
* **Movement:** `LabyrinthPlayer.moveTo/turnYTo` interpolates the camera
  between cells.
* **State:** `Database.getMap` → `LabyrinthInfo`/`LabyrinthMap` keeps the
  visited and seen cells and the inventory status, across visits and in
  saves. The keys are cell addresses and inventory database names, e.g.
  `The_Great_Mine--Tunnel.maphinderDoor51`. Buttons link to doors by these
  names, also across floors.

### 2.4 Other subsystems

| Subsystem | Files / lines | How it draws today | Data | Natural replacement |
|---|---|---|---|---|
| Organizer, game modes | 10 / 2,677 (Cheater 1,528) | fade quad, loading gate | `maps/Main/main.bank` (795 lines: 452 dungeon places, 84 story, 56 village, 6 boss, 3 world) | `Game` autoload with a place registry |
| Battle | 50 / 6,357 | camera-space 3D overlay inside the dungeon frame (eye-space z −2, enemies at their `depth`) | 44 `.enemy`, 10 `.script`, 193 enemy frames | `Battle.tscn`: AnimatedSprite3D enemies, card quads, Label3D, Control result screens |
| Cards + settings | 56 / 4,631 | 2D card pictures. Effects are built in code from `AnimationSettingsFactory` presets (no data files) | code only | `CardView.tscn`; one effect scene per card |
| Card/enemy particles | 31 / 1,952 | CPU simulation, additive quads, lit `gluSphere`s | 53 textures | GPUParticles3D / CPUParticles3D |
| Village particles (`bodies`, `commands`) | 32 / 1,975 | one 2D quad per body | `maps/ParticleSystems/particleSystems.info` (54 systems) | generated GPUParticles2D |
| Weather | 6 / 376 | 10,000 quads per frame, CPU view-cone test, extra "front" pass over battles | map flags | one GPUParticles3D |
| Sprites | 5 / 646 | `drawImage` of the current frame | `.char` files + frames | AnimatedSprite2D + SpriteFrames |
| World map + airship | 10 / 1,030 (+ `DoubleBackground` 505) | tiles + top layer like villages, road dots | 5 `.map` files (`node`, `road` + `co x y` points) | Node2D scene, Path2D roads |
| Menu | 21 / 3,024 | images + text at hard-coded 1024×768 positions | `Load`/`Database`; 10 tutorial files | Control pages + Theme; `.tut` → BBCode |
| Stores | 7 / 2,081 | 2D, menu pieces chosen by bitmask | `building` lines, `stores.bank`, `cardStores.bank` | one store scene template |
| Story texts, timelines | 6 / 1,219 (+ `villageStory` 5 files) | see 6.4 | 85 `.seq` (8,541 lines) | keep the parser; the runner drives nodes |
| Title, game over | 2 / 168 (209 with the port's additions) | images + fades | — | Control + Tween (*4.2:* UI nodes in step B; the Tweens are step C) |
| Mini-games | 12 / 1,253 | 2D, started by dungeon `riddle` objects | 20 files in `maps/MiniGames` | Control scenes |
| Input | 6 / 584 | — | — | InputMap + a wrapper for the press-once/repeat behaviours |
| Sound | 3 / 335 | — | 179 `.wav`, 157 `.ogg` (intro + loop) | Music autoload, Music/SFX buses |
| Save/Load | 2 / 670 | — | line-based text (`Slot 1.sav`: 3,562 lines) | JSON or a Resource, plus a reader for the old format |

Couplings that matter for the plan:

* **Battles are not Organizer modes in dungeons.** `Labyrinth.enterBattle`
  makes `BattleManager` the `labDrawable`. The frame is then:
  1. walls;
  2. the weather back pass;
  3. the battle, in 3D, with the dungeon fog still on;
  4. the weather front pass;
  5. 2D result screens.

  Riddles are nested the same way.
* **Game logic waits on effects.** Damage is applied when a particle packet
  `isDestroyed()`, and the next card starts on `isReady()`
  (`battle/Animation.gd:154-163`). Enemy attacks are coroutines that walk
  their frames with `Scheduler.sleep`.
* **Several `draw()` methods change state:** `GLSlot.draw`,
  `BattleEnemy.draw`, `EnemySystem.draw`, `Creature3D.draw`, the
  `SlowParticleSystem`/`ImageParticleSystem` coroutines, and `drawEmotions`.
  Moving drawing to nodes must move these updates into `update`.
  *Found in phase 1:* the village drawing changes state too: the y-sort of
  `Village.elements` (Godot's sort is unstable, so its history matters),
  `Villager.drawX`/`drawY`, the emotion bubble positions (`drawSprite`),
  `ParticleSystem.position` and its texture init, `SmokeParticle.modifySize`
  (clamps the particle's life while drawing), `PartyMember.getMemberPos`
  in `DoubleBackground.drawTop`'s overlap test, the timeline's
  `elements` sort, and the GL state (colour, alpha test) the next drawing
  inherits. "Into `update`" is not equivalent while the frame order stays
  legacy: in the frame in which the Organizer leaves a mode, its `update`
  runs but its `draw` does not. Phase 1 therefore keeps these changes at
  draw time (`Village.update_draw_state`, docs/ARCHITECTURE.md section 9).
* **Saves store cards by Java class name** (`card cards.offense.BattleCard 2
  true`). The `ClassRegistry` names stay the stable IDs.

### 2.5 Time base

`update(ms)` passes milliseconds, but many systems step once per update or
once per draw, using the constant `LOGIC_INTERVAL = 1000/60`. The original
really ran at about 30 updates/s, so these run about twice as fast as
intended:

* `Fadeable` (0.03 per draw);
* the title logo, `AirShip`, `RiddleGame`, the Church blessing,
  `ScrollableTexts`;
* `DoubleBackground` camera moves and the village player step;
* `Hideable`, `FlatObj`, `GLCard`, `AttackText`, the enemy slice;
* weather and the save point particles.

Only the village/story particles and the card effects are corrected
(`Values.originalFrameStep`). Converting any motion to Godot nodes means
choosing per-second rates, so the target time base must be fixed first
(section 13).

## 3. Principles

1. **Strangler, not rewrite.** The game stays playable after every step.
   Legacy (`draw(g)`) modes and scene-backed modes coexist, and one game
   mode is converted at a time, villages first.
2. **Data → presentation → logic.** Each subsystem goes through three steps,
   each verifiable on its own:
   * **A (data):** move the content into scenes and resources. The
     unchanged legacy logic reads from them.
   * **B (presentation):** replace `draw(g)` with nodes that mirror the
     legacy state.
   * **C (logic):** only then make the logic idiomatic (physics, signals,
     `_process(delta)`).
3. **Keep the coordinate systems.** Village scenes use original pixels
   (1 unit = 1 px, origin at the background's top-left, y down). Dungeon
   scenes use the original units (4 per cell, same axes). Then `.seq`
   cutscenes, `.char` villagers, saves, Cheater jumps and AutoPlay scripts keep
   working unchanged.
4. **Scenes become the source of truth.** A converter (`.vil` → `.tscn`,
   `.map` → `.tscn`) runs once per place. When the place is verified, its text
   file is deleted (git keeps it). No round-tripping between formats.
5. **Measure parity.** Every conversion is checked in two ways:
   * AutoPlay screenshots, legacy renderer vs. scene renderer.
   * A data check that the scene yields the same obstacles, doors, signs, …
     as the old loader.
6. **New rules for new code.** `docs/PORTING.md` ("faithful, do not
   Godot-ify") stays valid for legacy files. New code follows a new
   `docs/ARCHITECTURE.md` (written in phase 0): typed GDScript, snake_case,
   one scene per concept, signals for events, no `J.*` helpers.

## 4. Target architecture

```
Main.tscn (Node)
├── World (Node)                    the active mode's scene: Village / Dungeon / Battle …
├── LegacyLayer (CanvasLayer 1)     GLBackend canvas items (under its Canvas Node2D) while legacy draw code remains
├── UI (CanvasLayer 2)              Dialog, SignBox, HUD, menu pages (Control + Theme)
└── Transition (CanvasLayer 3)      fades (ColorRect + Tween)

Autoloads (end state): Game (mode/scene switching; replaces Organizer +
GameModeQueue), GameState (Database + Load/party), Audio (music and effects
on buses), SaveSystem. Input through InputMap actions.
```

A `Camera2D` in a village scene moves the default canvas only. The
`CanvasLayer`s keep the legacy overlay, the UI and the fades fixed on screen.
Dungeon scenes render through the main viewport's own `Camera3D`, not through
GLBackend's per-chunk `SubViewport`s.

Folder layout:

```
scenes/
  common/                 Door.tscn, Sign.tscn, Loot.tscn, ActorView.tscn, particles/*.tscn
  villages/<Place>/       <Place>.tscn (shared base) + one inherited scene per .vil variant
  dungeons/<Area>/        <Floor>.tscn
  dungeon_objects/        Chest.tscn, Door.tscn, HinderDoor.tscn, Lever.tscn, SavePoint.tscn …
  ui/                     Dialog.tscn, SignBox.tscn, menu pages
resources/
  sprite_frames/<Name>.tres   (SpriteFrames, generated)
  dungeon_layouts/*.tres      (DungeonLayout, generated)
  dungeon_styles/*.tres       (textures, materials, light, fog per area)
  theme/game_theme.tres
src/                      legacy code (shrinks over time) + new scripts beside their scenes
tools/import/             converters (headless `--script`)
tools/parity/             screenshot comparison
```

## 5. Phase 0: groundwork

1. **Bridge: let a game mode own a scene.**
   * `GameMode` gets `var scene_root: Node` and
     `func create_scene() -> Node` (returns `null` for legacy modes).
   * When the Organizer activates a mode with a scene, Main adds it under
     `World`. When the mode is suspended (village → store/battle), it is
     removed from the tree but kept, so its state survives. When the mode is
     deleted, it is freed.
   * *As built:* Main creates the scene (`GameMode.ensure_scene()`) and
     shows it only once the mode is current and not loading, syncing at the
     end of every frame (the loading flag drops inside `Organizer.draw`).
     Modes are `RefCounted` and never freed explicitly, so "deleted" means
     the last reference went: a mode stays alive as
     `Organizer.previousGameMode` until the *next* mode switch, and its scene
     is freed then (`NOTIFICATION_PREDELETE`). Main also resets the
     viewport's canvas transform when the shown scene changes, because a
     `Camera2D` leaving the tree leaves its scroll behind.
   * GLBackend parents its canvas items to a `Node2D` under `LegacyLayer`
     instead of to Main. Legacy drawing (dialogs, fades, menus, HUD) then
     appears on top of the scene and is not moved by a scene's `Camera2D`.
   * For a scene-backed mode, `draw(g)` keeps only the overlays.
   * **Organizer semantics stay as they are** in this phase. The bridge
     only adds and removes nodes. The things it must not disturb:
     * The loading gate: no `update`/`draw` until `ImageHandler.load` is
       done and the mode sets `logicLoading = false`.
     * Exits are completed by the fade. `_fadeOutGameMode` advances inside
       `draw`, and `checkExit` fires on the next update. Entering the menu
       skips the fade.
     * The suspended-mode stack and the previous/current pair. The pair is
       used for music reuse, the menu thumbnail, `resumedFromMenu` and the
       save key.
     * Nested sub-modes that the Organizer never sees: `Labyrinth.labDrawable`
       runs battles and riddles inside the dungeon mode.
   * Fades and the pause overlay work unchanged, because the legacy
     full-screen fade quad (`GameMode.draw` → `fadeOldSchool`) is drawn on
     `LegacyLayer`, above the scene.
   * Frame captures need no change. `Graphics.copyFrame` (used by
     `enterMenu()` for the menu thumbnail) already reads the main viewport
     texture, so it includes scene content.
2. **Parity tooling** (`tools/parity/`).
   * Run an AutoPlay script twice, with `--legacy=<subsystem>` and without,
     then diff the screenshots with a tolerance and write diff images.
   * Golden runs are recorded before each phase.
   * First test: a self-diff of the current renderer must be 0.
   * *As built:* a self-diff is only 0 in a deterministic run
     (`--seed=<n>`, see `docs/ARCHITECTURE.md` section 7). Besides the
     seeds, it needed a game clock for `Scheduler` (its `sleep()` used
     SceneTree timers, i.e. real time), `GameAction` key repeat and
     `J.currentTimeMillis()`, and saves isolated from the player's: with
     `--load`, a slot saved in `user://saves/` shadows the shipped one.
     The tool also compares the AutoPlay state logs, and passes the engine
     option `--fixed-fps 60` so node `delta`, timers and Tweens are fixed too.
3. **Conventions.** Write `docs/ARCHITECTURE.md`. Point `PORTING.md` and
   `HANDOFF.md` to it.
4. **Pilot choice.** Zazo exercises almost everything: four variants
   (day/night × two statuses), particles, doors, signs, loot and cutscenes.
   Add one small interior next to it (e.g. `Zazo - Teo's House`).
   *As built:* the pilot interior is "Zazo - Miner's Home".

**Exit:** a test mode with a scene renders under the legacy overlays and
fades; the parity tool works.

## 6. Phase 1: villages as scenes

### 6.1 Scene layout (per place)

```
Zazo.tscn (Node2D, VillageScene.gd)   @export place_name, music, land_name, inside, wind, size, actual_size, offset
├── Background (Sprite2D, centered=false)   one texture stitched from the 256 px tiles (night: its own texture)
├── Ground (Node2D)                         bottom-layer particle systems
├── Actors (Node2D, y_sort_enabled)         villagers, animated objects, villager-layer particles; party added at runtime
├── Overhead (Node2D, z_index 10)           one Sprite2D per top.info piece (alpha scissor 0.9)
├── Night (Sprite2D)                        night overlay, when present
├── Effects (Node2D, z_index 20)            upper/weather-layer particle systems
├── Obstacles (StaticBody2D)                CollisionShape2D + RectangleShape2D per `o` line (original, un-inflated)
├── Spawns (Node2D)                         Marker2D start0, start1, … (facing as metadata)
├── Doors (Node2D)                          Door.tscn (Area2D): kind, target, rect, locked, fade, to_pos, sign lines, is_hole
├── Signs (Node2D)                          Sign.tscn (Area2D): lines, facing directions, width
├── Loot (Node2D)                           Loot.tscn: content, amount, statuses, lines
└── (buildings)                             Array[BuildingInfo] exported on the root
```

* **Variants.** `Zazo.tscn` holds what all variants share: the art, the top
  layer, and the obstacles they all agree on. Each `.vil` becomes an inherited
  scene (`Zazo - 1.tscn`, `Zazo at Night - 1.tscn`) that adds its own doors,
  villagers, signs, buildings, particles and extra obstacles.
  `VillageLoader.load` keeps its file-choice logic; it only points at a
  `.tscn` instead of a `.vil`. The alternative is one scene with a
  `statuses` filter per node; see section 13.
* **Order matters.** The converter keeps child order = file order. Doors and
  signs are searched in order, and the first one in range wins.
* **Top layer.** Always draw the pieces above the actors with alpha
  scissor 0.9. This matches the original: where no sprite overlaps a piece,
  the piece is identical to the background under it. A later improvement is
  to give the pieces a y-sort origin, so that actors can walk in front of
  their lower parts.
* **Actors.** An `ActorView` (`AnimatedSprite2D`, `centered = false`) has its
  origin at the legacy `pos` (top-left), so Godot's y sort orders actors
  exactly as `Village.drawBottom` does.
* *As built (pilot):* every place scene inherits a template,
  `scenes/villages/VillageScene.tscn`, so there are three levels (template,
  `<Place>.tscn`, variant). `Ground` comes before `Background`: the legacy
  code draws the bottom-layer systems before the tiles. The scene types are
  `VillageDoor`, `VillageSign`, `VillageLoot`, `VillageSpawn` (the plain
  names are legacy classes); buildings are `VillageBuilding` resources.
  Godot's y sort is *not* the legacy order: ties (party members stand on one
  spot; the legacy sort is unstable), the sort keys of particle systems
  (`-(emitter.y + 56)`) and cutscene props (±10000), and a cutscene draws its
  actors after the village's own sprites. Step B therefore orders the
  `Actors` children explicitly; y sort stays on for the editor.
* *As built:* **the top layer claim is wrong for Zazo.** The PNG pieces are
  not identical to the JPEG tiles under them (darker, crisper, up to 90/255
  per channel). In the original a treetop visibly changes when a sprite
  walks under it. Drawing the pieces always, as planned, makes them look the
  same everywhere, but no longer pixel-identical to the legacy picture where
  no sprite overlaps them; `--legacy=village_top_layer` keeps the legacy
  rule for parity runs. 43 of the 3,530 `o` rectangles have zero width or
  height; none are inverted.

### 6.2 Converter `tools/import/vil_to_scene.gd`

*Removed when phase 1 closed (6.9), with its workflow document; see the git
history up to 1e0229df. The scenes are now edited by hand.*

* Runs headless (`Godot --headless --script …`). It reads the `.vil` with
  the same `AbstractMapLoader` tokenizer and maps each command's tokens to
  typed, exported node properties.
* Stitches the tiles of each background (and night background) into one PNG.
  Import it lossless without mipmaps.
* Computes the base/variant split across a place's `.vil` files.
* Generates one `SpriteFrames` resource per villager image set (4 directions
  × 4 frames, 150 ms) and per `animObj` series.
* Writes scenes with `PackedScene.pack()` + `ResourceSaver.save()`. Every
  created node needs `owner = root`, or it is silently left out.
* *As built:* `pack()` cannot start an inherited scene by itself (the
  inherited state is only set when a scene that already inherits is
  instanced with an edit state): the converter writes a three-line bootstrap
  file naming the base, instances it with `GEN_EDIT_STATE_MAIN`, adds the
  nodes and packs. Godot 4.7 gives every node a random `unique_id`; the
  converter removes them so that converting twice writes the same files. It
  runs in two stages with Godot's `--import` between them (the scenes need
  the stitched PNGs imported). Each `particlesystem` line gets one
  `SystemLoader` (the legacy loader shares its settings objects between the
  systems of a line; Home of the Gods depends on it). Workflow:
  `docs/CONVERTING_VILLAGES.md` (removed in 6.9).

### 6.3 Step A: data from scenes, logic unchanged

* If `scenes/villages/<Place>/<file>.tscn` exists, `VillageLoader`
  instantiates it and builds the legacy objects from the nodes instead of
  parsing the `.vil`:
  * obstacles → `ObstacleHandler.addObstacle`, with the same inflation;
  * doors → `StoreDoor`; signs → `Sign`; loot → `Loot`;
  * villagers → `Villager`; particle names → `SystemLoader`.
* Gameplay is identical by construction.
* `tools/import/verify_villages.gd` builds every variant both ways and
  compares the resulting objects field by field.
* *As built:* the builder replays the commands in the order every `.vil`
  file has (background, back, offset, start, o, wind, particlesystem, then
  the rest; checked for all 89), so the Database writes, the random numbers
  of the particle warm-up and the sprite map order match. Quirks are data:
  a two-line sign is listed twice, a taken loot's `lootLine`s go to the
  previous loot, unknown commands (`doorSignFL`, `sigin`, stray text) are
  ignored. A dry run of all 89 files (data only) passes: 240 builds (every
  start position, saves "Slot 1" and "Start"). "Zazo at Night - 0" names an
  equipment "2" as loot, for which the original exits the game unless the
  loot is already taken.

### 6.4 Step B: nodes draw the village

* `VillageScene` is shown under `World`.
* A `Camera2D` mirrors the legacy scroll offset (`-DoubleBackground.pos`)
  every frame.
  * The legacy scroll logic stays in charge during step B: `BACK_POS`,
    `setDrawPos`, and the cutscene moves `moveTo/moveScreen/stopScreen`.
    Legacy overlays that are still drawn with that offset (emotion bubbles)
    therefore stay aligned with the scene.
  * The cutscene zoom (`screenzoom`) sets the camera zoom.
  * In step C, the `Camera2D` with limits = background size and following
    the player takes over. That is what the middle-band logic does today.
* `ActorView` nodes mirror each legacy sprite's position, direction and
  animation frame every frame. The legacy `Villager`, `PartyMember` and
  `AnimatedObjects` objects stay the logic.
* `Village.draw` keeps only emotions, dialogs and signs (legacy overlay)
  until phase 3.
* **Cutscenes switch in the same step.** `VillageStoryTimeLine` (815 lines)
  draws the village itself: bottom → actors sorted by y → top → emotions →
  dialog → fade → texts.
  * Its actors become `ActorView`s in the same `Actors` node.
  * Its image modes (backflash, translucent over/under actor, cover-all,
    story image; `VillageStoryTimeLine.gd:601-674`) become a `StoryImage`
    node placed under, inside or over the `Actors` layer.
  * Its zoom (`time / LOGIC_INTERVAL` steps per update) drives the
    `Camera2D` zoom.
  * The `.seq` parser and timeline stay as they are. Converting 85
    sequences (8,541 lines) to `AnimationPlayer` would be a poor fit: events
    wait for input, actor arrival and Database triggers.
* **Particles.** The 54 village and story systems in
  `maps/ParticleSystems/particleSystems.info` (+ `particles.var`, parsed by
  `SystemLoader`) are converted by a generator into `GPUParticles2D` scenes
  in `scenes/common/particles/`. The mapping:
  * Emitter shapes: line → thin rotated box, box → box, circle → ring,
    image → emission points baked from the alpha.
  * Forces: force → gravity or initial velocity; shared wind → turbulence.
  * Lifetime and size: fade → lifetime; smoke growth → scale curve.
  * Behaviour: master/slave (fire spawns smoke) → sub-emitter at end of
    life; `warmUp` → `preprocess`.
  * Drawing: additive → `CanvasItemMaterial` ADD; layer → which layer node
    the system goes in.

  The size and fade laws of the five particle classes need hand tuning
  against parity shots. Until a preset matches, an interim
  `LegacyParticles2D` node runs the legacy simulation and draws its quads in
  `_draw()`.

  *As built (particles phase, 6.10):* not ParticleProcessMaterial presets
  but one particle shader per class that runs the legacy laws as per-second
  rates (so no hand tuning of curves); the wind is the legacy's shared
  vector, read every frame; `warmUp` is `preprocess`; a warm-up shape is a
  `preprocess` to the steady state (snow) or a one-shot emission (stars);
  master/slave is a child system fed at the legacy rate, not a
  sub-emitter (not deterministic). `LegacyParticles2D` stays as the slot that
  instances the generated system.
* `--legacy=villages` keeps the old path available for parity runs until
  the phase ends.
* *As built (pilot):* the village hands the scene what its legacy drawing
  would have drawn, at the point where it drew (in `draw`, see 2.4), with
  the GL colour and alpha test of each part: the sprites' soft edges are
  alpha tested (0.1 after the particle systems), so mirroring positions and
  frames alone is not pixel-exact. `LegacyParticles2D` draws the quads the
  legacy particle draw computes (it does not run the simulation, so no time
  base is needed). `StoryImage` only takes the image modes drawn under the
  actors (backflash, translucent under actor): the others are drawn over the
  emotion bubbles, which stay legacy until phase 3, so those images stay in
  the legacy overlay too. A cutscene shows its village's scene through
  `GameMode.shown_scene()`; the village keeps owning it. Details:
  docs/ARCHITECTURE.md section 9.

### 6.5 Step C: logic (optional, later)

* The player becomes a `CharacterBody2D` with a small foot collider against
  the un-inflated rectangles, moved with `move_and_slide()` per delta. This
  also fixes the fixed-step and diagonal speed issues in `TODO.md`.
* Doors, signs and loot use `Area2D` signals.
* Villagers become nodes that own their instruction follower.
* This changes how movement feels, so it needs playtesting. It is a separate
  decision (section 13).

### 6.6 Order and exit

* Order: Zazo (all four variants) → interiors (small, mostly one file each)
  → the remaining towns.
* Delete each `.vil` after its parity and data checks pass. The village
  paths in `DoubleBackground` go away with the last place; the world map still
  uses it (phase 4).
* **Exit:** all 89 variants load from scenes; `tools/autoplay/village*.txt`
  and the story scripts pass parity; `Village`/`VillageLoader` contain no
  world drawing.
* *As built:* the pilot did Zazo; the rollout converted the 36 interiors,
  then the 25 other places, in one session each (the converter is fast:
  about 20 s per batch). Steps A and B are done for all 89 variants (6.8).
  No `.vil` file is deleted (decision 5 is open), so `--legacy=villages`
  and the data check still work. What closing the phase needs is in 6.9.

### 6.7 Pilot results (Zazo, Zazo - Miner's Home)

* **Coverage:** six parity cases (`zazo_0`, `zazo_1`, `zazo_night_0`,
  `zazo_night_1`, `zazo_story_node1`, `zazo_story_gerbias`; 113 shots),
  recorded on unconverted code with the ten older cases (goldens of all 16);
  a second recording of the new cases is identical.
* **Step A:** golden vs. after step A: all 289 shots and all 16 logs
  identical. `verify_villages.gd`: the pilot (20 builds: 5 variants × their
  start positions × saves "Slot 1" and "Start") and a data-only dry run of
  all 89 `.vil` files (240 builds) pass.
* **Step B, other cases:** golden vs. after: 176 shots identical, logs
  identical. The bridge test (Alares, unconverted) is identical to its
  phase 0 recording.
* **Step B, Zazo, legacy vs. scene with `--legacy=village_top_layer`:** 100
  of 113 shots identical, logs identical. The 13 others are the frames of
  Zazonode1's zoom (2× around 512,768): the legacy code magnifies each
  256 px tile on its own, so its tile seams show; the stitched background
  has none (322–914 pixels per frame over 4/255, all on the seams), and the
  bilinear filtering of the magnified textures rounds differently (≤ 4/255,
  mostly 1, on 1–3 % of the pixels).
* **Step B, Zazo, default (top layer always drawn):** in addition, every
  village frame differs inside the top layer pieces that no sprite overlaps
  (the PNG pieces over the JPEG background, up to 90/255, 10–22 % of a
  frame); cutscene frames are identical except the zoom.
* **Frame rate** (normal runs, Zazo, `zazo_0` route): 60 FPS either way when
  capped; uncapped about 240–255 FPS legacy and 400–485 FPS with the scene.
* **Still legacy:** Village draws the emotion bubbles, dialogs, signs (and
  their card info), the fade and the menu thumbnail capture;
  VillageStoryTimeLine the emotions, dialogs, texts, scroll texts, fades and
  the cover-all, story, village and translucent-over-actor images. The
  `.vil` files stay (decision 5); the converter, the data check and
  `--legacy=villages` read them.

### 6.8 Rollout results (the other 61 places)

* **Baseline** (on the commit after the tickets COTZ-001 to 011): goldens of
  the 17 existing cases; a second recording of the six Zazo cases is
  identical (113 shots); the pilot's check (`ab "--legacy=villages"
  "--legacy=village_top_layer"` on the Zazo cases) gives exactly 6.7's
  result: 100 of 113 shots identical, the 13 others the frames of
  Zazonode1's zoom, with the same pixel counts. `story_long` no longer
  reached the opening story (its first CROSS came before the title menu
  took input, so it loaded a save into Menthu's Lair); fixed (first wait
  4 s), it shows the Prolog for 3 minutes.
* **Coverage:** 101 new cases (`tools/parity/cases.txt`), recorded on
  unconverted code: a tour of each of the 72 variants a main.bank place
  reaches (`tour_*`, one script for all: `village_tour.txt`), four particle
  cases (`particles_*`: Home of the Gods with every god system active,
  Dellna's snow and four smokes, Pensara North's wind -10 and turbulence 1,
  the Pass to Zazo fire sorted with the sprites) and 24 cutscenes
  (`story_*`: backflash, translucent under actor with the village
  background swap, colour tints, props on the bottom and top layers,
  cover-all and story images, scroll text, zooms, Circle held, and every
  place only cutscenes reach). A second recording of the 101 is identical
  (2,487 shots, logs identical). Two findings on the way: a game pad that
  connects during a deterministic run releases AutoPlay's buttons (fixed:
  `--seed` runs read no pad), and the world map mode leaked (fixed, 8).
* **Not reachable:** "Pensara - The North District - Farmer House" (quits
  the game on entry: a villager's patrol is not closed): data check and
  preview only. Dorma's Tranquility and Menthu Battle (no place, story, door
  or world map node names them) and Tutorial1 (no main.bank entry) were
  removed in COTZ-034.
  `fadeparticlesystem` and the rain/sand particles never run (appendix).
* **Converter:** the pilot's converter handled one-image backgrounds,
  PNG tiles with alpha, `as=1:1` and own night images already; the
  rollout added the base/variant split of the art (the background most
  variants draw goes into the base, the others override it; the top layer
  is shared on its own), stitching a background shared by two places once,
  `animObj` SpriteFrames (an untyped array broke them; the pilot had no
  `animObj`) and warnings for tokens that are no integers. Converting twice
  changes none of the 455 files; the pilot's scenes are unchanged.
* **Step A:** `verify_villages.gd --all` with the saves "Slot 1" and
  "Start": 240 builds (89 variants × their start positions × 2 saves), all
  pass.
* **Step B, legacy vs. scene with `--legacy=village_top_layer`** (the 113
  cases that show villages, 2,639 shots, `--ignore-world`): all logs
  identical; 2,213 shots identical: every tour, the particle cases, the
  Alares cases (`village`, `village_walk`, `stores`, `menu_pages`), the
  Prolog cases (`story_long`, `title_start`, `newgame_to_forest`) and every
  cutscene frame without a zoom. The 426 others:
  * 334 frames of cutscene zooms in nine stories and `zazo_story_node1`
    (each one confirmed by AutoPlay's `[zoom]` line): the legacy tile seams
    and the bilinear rounding of 6.7, up to 75/255 on 0.01–5 % of a frame.
    After a zoom out the timeline's scale stays at 1.00007 (its velocity sum
    is 79.994/80) and `scaling` is never reset, so every later frame of the
    cutscene is resampled too, with differences of 1–3/255.
  * 92 frames of "Ending - Part 3": its credit images are drawn at size
    0.65 under the actors (image mode 0, backflash); 1/255 on at most 212
    pixels (resampling rounding), after the fix below.
* **Step B, legacy vs. scene, default** (the top layer always drawn,
  decision 7): in addition, 1,090 shots differ, and exactly where the two
  scene runs differ (`compare stop sdef`): inside the roofs and treetops no
  sprite overlaps. No cutscene frame changes (the legacy cutscene draws
  every piece); the 24 such shots of story cases are taken in the village
  after the story.
* **Fixed in the bridge** (both in code the pilot never ran): a cutscene
  prop added to the village's layers is drawn twice by the legacy code
  (among the village sprites and again as an actor), so `show_actors` gives
  a repeated key a second view ("Arrival at the Port Town of Parasne");
  a scaled under-actor image covers the legacy's whole-pixel rectangle
  (`GameTexture.drawPart` truncates its far corner), so
  `VillageStoryTimeLine.image_entry` scales it per axis.
* **Cases that stay legacy** (`battle`, `boss`, `landscape`,
  `bridge_test`): golden vs. after differs in 51 of 131 shots, all from the
  game pad: golden was recorded while a DualSense was connected (PlayStation
  button hints in the battle help panel, the floor message's state in the
  bridge test's menu thumbnail), the runs after the pad fix show keyboard
  hints. The same cases recorded with `--legacy=villages` are identical to
  the run without it (131 of 131), so the conversion does not touch them.
  Likewise golden vs. the legacy run after the conversion
  (`--legacy=villages`): 2,516 of 2,526 shots identical; the others are the
  pad (9 `menu_pages` shots) and Zazo (already a scene in golden).
* **Frame rate** (normal runs, windowed, the tour or particle route; the
  median of the village frames, legacy (`--legacy=villages`) → scene):

  | Place | Capped | Uncapped |
  |---|---|---|
  | Alares | 60 → 60 | 401 → 738 |
  | Pensara - The Trade District | 60 → 60 | 292 → 471 |
  | Home of the Gods (stars, door systems) | 60 → 60 | 258 → 434 |
  | Home of the Gods, all 12 god systems active | 6 → 6–7 | 6 → 6 |
  | Dellna - 0 (snow) | 12 → 18 | 12 → 18 |

  The last two are bound by the particle simulation in GDScript (6,000 snow
  particles; 12 × 3,000 god particles), in both paths: the drawing is not
  the bottleneck there. This contradicts HANDOFF's "everything else runs
  at 60 FPS": Dellna's snow runs at 12 FPS in normal play. A GPU preset
  (6.4, after decision 6) is the way to remove it.

### 6.9 Closing phase 1 (done on 2026-11-03; decision 5 on 2026-11-06)

Removing the legacy village path deletes or changes (line counts as of the
rollout, including doc comments; as built below the table):

| Part | Lines | Still used by |
|---|---|---|
| `.vil` loading: `VillageLoader.VillageLoaderMapLoader` (inner class) | 244 | `--legacy=villages`, `tools/import/verify_villages.gd` |
| `Door.getDoor` (a door line), `Loot.getLoot` (a loot line) | 40 + 25 | only `VillageLoaderMapLoader` |
| `VillageLoader.village_scene_for`'s `--legacy` check, `load`'s `.vil` branch | ~5 | — |
| `Village.drawBottom`, `drawTop` and the legacy branch of `draw` | 18 + 5 + 3 | `--legacy=villages`; `sortSprites` (15) and `drawOverlays` (15) stay (the scene path and the overlays use them) |
| `VillageStoryTimeLine.draw`'s legacy branch | ~25 of 47 | `--legacy=villages`; `draw_scene`, `sortActors`, `drawTop` (overlays) stay |
| `DoubleBackground`: `loadImages` (village tiles), `init`, `putextra` (dead while `USE_CUT`) | 24 + 19 + 2 | the scene path still builds a `DoubleBackground` per village (`load_into` → `loadImages`), for its scroll logic, particle system lists and top-layer list: it also loads the tile textures the scene does not draw (wasted texture memory until the scroll moves to the camera, step C) |
| `DoubleBackground`: `doit`, `cutImage`, `cutImage2`, `generateNames`, `doTopLayer`, `drawBottom`, `drawBottomLayer`, `drawTop`, `drawSystem` | 29+14+40+14+19+5+22+42+4 | stay: the world map and the airship (`setLandscapeImages`, `drawBottom`, `drawTop(g, false, null)`) until phase 4.1. *After 4.1 (9.1):* the map scenes' path still builds a `DoubleBackground` per map (`setLandscapeImages` → `doit`, `cutImage` → `generateNames`, `doTopLayer`) for the state its twins read (the tiles' names, the top layer, `nightTop`); `drawBottom`, `drawBottomLayer`, `drawTop` and `drawSystem` are then only `--legacy=villages`, `--legacy=world_map` and `--legacy=airship`; `cutImage2` stays (three villages' one-image backgrounds, scene path) |
| `DoubleBackground.overlapped_pieces` | 33 | stays while `PartyMember.getMemberPos` is updated there (a state change of the legacy `drawTop`) and for `--legacy=village_top_layer` |
| Sprite draws: `Villager.draw` 10, `PartyMember.draw` 6, `AnimatedObjects.draw` 6, `DefaultSprite.draw` 6, `Actor.draw` 5, `bodies.system.ParticleSystem.draw`/`drawIt` 31, `BodySystem.draw` 5, `Body.draw` 8 | 77 | `--legacy=villages` only; `Sprite.draw`/`drawSprite`/`drawAtPosition` stay (the world map's `LandPlayer`; *after 4.1, 9.1:* only its `--legacy=world_map` and `--legacy=airship` drawing); the `place_*` twins stay (the scene path; `LandPlayer.place_view` uses `place_sprite`) |
| `--legacy=villages` and `--legacy=village_top_layer` (`Main.is_legacy` calls in `VillageLoader`, `Village.scene_top`) and the parity cases' legacy runs | ~10 | `Main.is_legacy` stays for later phases |
| `tools/import/verify_villages.gd` | 242 | needs `VillageLoaderMapLoader` and the `.vil` files |
| the 89 `.vil` files (decision 5) | 6,865 (132 KB) | the converter (`vil_to_scene.gd`, 911 lines), the data check, `--legacy=villages` |

*As built (2026-11-03):* everything in the table is removed except the
`.vil` files (decision 5) and what the table says stays.

* `VillageLoader` has no `.vil` loader: `load` asserts (with a release
  guard) when a variant has no scene. `Door.getDoor`, `Loot.getLoot` and
  `Loot.convert` went with it. The `.vil` files are no longer read; their
  paths still name the variants (`VillageScene.path_for`).
* `Village.draw` and `VillageStoryTimeLine.draw` have only the scene path.
  `Village.drawBottom`/`drawTop` and the table's sprite draws (`Villager`,
  `PartyMember`, `AnimatedObjects`, `DefaultSprite`, `Actor`) are removed.
  The bodies' draws (`bodies.system.ParticleSystem.draw`/`drawIt`,
  `BodySystem.draw`, `Body.draw`) stay: `DoubleBackground.drawSystem` (the
  world map's and airship's legacy drawing) and `--legacy=particles` call
  them.
* `DoubleBackground.init`, `loadImages` and `putextra` are replaced by
  `init_village`: the night layer (`doit`) and the top layer, no tiles. The
  double load is gone: the scene path no longer loads every 256 px tile
  texture of the background next to the stitched image the scene draws.
  `overlapped_pieces` stays for `PartyMember.getMemberPos`; its result is
  unused, and `VillageScene.show_top` lost its `pieces` argument.
* The 65 tile folders (`res/Village/<Place>/<image>folder/`, 1,192 images,
  20 MB) are deleted, and `file_index.txt` lost their paths. The whole
  background JPEGs next to them stay: the scenes draw two of them (Tower
  Prison, Zazo - Farl's House, which had no tiles); the others are not read.
* `--legacy=villages`, `--legacy=village_top_layer`,
  `tools/import/vil_to_scene.gd` (+ `.sh`), `verify_villages.gd` and
  `docs/CONVERTING_VILLAGES.md` are deleted (git history up to 1e0229df).
  The village scenes and their `SpriteFrames` are edited by hand now.
* Parity: every case (407, 7,436 shots), recorded before (set `vbase`, on 1e0229df) and after (`vafter`), is identical at tolerance 0, with the same exit codes, shot counts and error counts per case. The one exception was one pixel of Dellna's snow by 1/255 (`tour_dellna_2`), which a re-record of that case does not show: run-to-run noise.

What kept the exit criteria of 6.6 from being met before this:

* "All 89 variants load from scenes": met.
* "`village*.txt` and the story scripts pass parity": met except the frames
  of cutscene zooms, where the legacy drawing magnifies each 256 px tile on
  its own (seams) and rounds differently (6.7, 6.8); and by default the
  top layer is always drawn (decision 7). Closing needs these accepted as
  the expected differences (a tolerance or a list), not fixed.
* "`Village`/`VillageLoader` contain no world drawing": met (as built
  above).
* "Delete each `.vil`": done on 2026-11-06 (decision 5, below).
* Particles: done on the GPU (6.10); `--legacy=particles` kept the legacy
  simulation (`BodiesParticleSystem`'s bodies, `step`, `drawIt`,
  `place_quad` and `LegacyParticles2D`'s quads) until 2026-11-06 (below).
* The emotion bubbles, dialogs, signs, fades and the cover-all/story/
  translucent-over-actor cutscene images are legacy overlays until phase 3
  (not part of the exit criteria).

*Decision 5 (2026-11-06):* the 86 `.vil` files are deleted (the git
history up to aab714c9 has them), with the closings of phases 2, 3 and 4.1
(7.9, 8.4, 9.1) and one parity check for all of them (9.1, "Parity of the
closings").

* The legacy code still names a variant by its `.vil` path
  (`VillageLoader.load`); `VillageScene.path_for` resolves the scene's name
  in `file_index.txt` without regard to case, where the `.vil` path was
  resolved before (`tools/gen_file_index.py` lists the village and dungeon
  scenes for it; every `.vil` had exactly one scene).
* The village-remake tool (`remake_inventory.gd`) read the obstacle groups,
  the comment headings over each place's `o` lines, from its `- 0.vil`:
  they are saved in `tools/village_remake/obstacle_groups.json` (60 places,
  189 groups); its output for Alares and Zazo is byte-identical before and
  after.
* `--legacy=particles` is removed (closing the particles phase, 6.10).

### 6.10 The particles phase (P): village and cutscene particles on the GPU

Done as `docs/particles_prompt.md` asked (decision 6 for particles, 13):
every system of `particleSystems.info` is a generated `VillageParticles2D`
scene, the legacy objects stay in charge (step B), and the legacy
simulation runs only with `--legacy=particles`. Conventions:
docs/ARCHITECTURE.md section 9 ("Particles"); regenerating and tuning:
docs/CONVERTING_PARTICLES.md.

* **Own random numbers first.** The village and cutscene particles drew
  from J's shared generator (as Java's `Math.random`); they now draw from
  `BodiesParticleSystem.rand` (port notes, particles-bodies), seeded in
  `Main._init_deterministic`. Normal play is unchanged; seeded runs changed,
  so the goldens (all 342 runs incl. `bridge_test`, with the new
  `--hide-particles`) were recorded after it. `verify_villages.gd` seeds the
  new generator per build too.
* **Coverage.** Five new cases (`particles_*`, recorded twice: identical):
  the player in front of and behind Pass to Zazo's fire, overlapping it
  (`particles_pass_to_zazo_behind`); a god system starting while Home of the
  Gods is shown (talking to Gemini sets `godGeminiSystem`;
  `particles_hotg_god_start`); Home of Celis's smoke over time; the Menthu
  and Ophiuchus systems of "Talking to Menthu" (a new script,
  `particles_story_slow.txt`: the systems run while the first dialog waits;
  `story_tour` paged through it in 3 s) and of the Berca Desert--South West
  node1 cutscene (which moves its fire systems with their actors). The 34
  cases that show village or cutscene particles were also recorded with the
  particles shown, twice: 791 shots identical (the legacy simulation is
  deterministic with its own generator).
* **Facts found** (deliverable 1; where they differ from the prompt):
  * Motion: confirmed. The command queue runs the emitter first, then
    gravity (cancelling the default force), the wind (smoke only) and the
    update, so a particle moves at F·dt/m from its first step on, plus the
    wind's acceleration for smoke. dt is the step: 1/30 s normally, but
    `originalFrameStep` takes all pending time once two steps are pending,
    so below 30 FPS the particles move faster: at Home of the Gods' 6 FPS
    (≈170 ms steps) the god particles rose about five times as high as
    intended. The GPU systems use 1/30 s.
  * Lives: confirmed; FireParticle's fade accumulates (the growth adds to
    the fade every step); SmokeParticle's fade grows multiplicatively
    (×(1 + d/10000) per step); `modifySize`'s clamp of the life to 1 never
    binds (max ≤ 0.7), so drawing changes nothing. StarParticle's colour
    re-roll never runs: **the legacy code never updates the bottom layer**
    (`DoubleBackground.update` steps only the upper and weather layers, as
    in Java), and the stars are its only systems. They stay as placed.
  * Emission: confirmed, with two more facts. **A master/slave emitter is
    updated by both its systems** (the slave system's emitter command is the
    same emitter, as in Java), so Pass to Zazo's fire emits at twice its
    time step's rate (33 a second instead of 16.7). The emitter's clock runs
    on while the pool is empty, so a pool-limited system re-emits every dead
    body in the next step. Warm-up: only systems active when built warm up
    (the gods and the exit door start inactive and fill up when they start);
    cutscene actors' systems never warm up. The rates (the generator's
    estimates from stepping legacy particles): the snow is limited by its
    time step, not its pool (55.6 a second, about 5,300 of 6,000 flakes
    alive: a simulation of the legacy pool gave 5,370); the smokes with max
    0.3 or more are pool-limited, the max 0.15 ones step-limited; the fires
    are step-limited (the crystal fires: about 60 of 300 bodies alive; the
    image systems about 350 of 3,000).
  * Shapes: confirmed. ImageShape tries at least 500 random pixels per
    emission (the cost of the god systems: about two million random numbers
    a second with all twelve on) and gives the edge columns half the weight
    (`round(random · (width − 1))`); 17 image systems.
  * Master/slave: confirmed (the slave particle starts at the dead fire
    particle's position, with half its velocity plus its own emit force).
  * Door systems: `blackness.png` at the system offset, in the current GL
    colour, before the particles: confirmed.
  * Where they draw: Ground: the four star systems; Actors: the twelve
    gods, the two doors, Pass to Zazo's fire and its smoke (each sorted on
    its own key); Effects: the snow and the smokes; cutscene actors' systems
    in Actors, sorted by the actor's y. A cutscene actor moves its system's
    emitter (`setPos`); **its live particles do not move with it**, and the
    actor's draw never sets the system position, so **its particles are
    drawn in screen space** (they do not scroll with the village), as are
    the stars (as in Java).
  * State read besides the drawing: the sort key `getY` (the emitter's
    position), `Village.getParticleSystem` (the timeline's emitter fade,
    which no sequence runs), the activation status in `update`, and
    `Village.SceneGLState`: an active system's draw leaves alpha test 0.1
    and colour 1 for the sprites after it.
* **Built** (deliverable 2): the generator (51 scenes; the rain and sand
  systems have no particle class, as in the original, and get none), five
  particle shaders, `VillageParticles2D`, the GPU path in
  `BodiesParticleSystem` (`gpu_path`, `gpu_run`, `gpu_warm`, `gpu_view`),
  `AbstractEmitter.advance`, `WindCommand.drift`, and `LegacyParticles2D`
  instancing the scenes. Chosen over the converter writing the generated
  scenes into the village scenes: the village scenes stay as they are (the
  `LegacyParticles2D` slot keeps the legacy loader's data, and
  `--legacy=particles` still needs it), the cutscene actors' systems exist
  only at run time, and a system's look is one scene for every place that
  uses it. Not a Godot sub-emitter for Pass to Zazo's smoke: which slot
  takes which request varies between runs, and two GPU recordings differed
  (up to 34/255 on 3 % of a frame); the slave emits on its own at the rate
  the legacy feeds it, each particle where a simulated master particle dies.
  Time: the game time the legacy system was updated for, as `speed_scale`
  per frame (so a suspended village, the never-updated bottom layer and a
  cutscene with Circle held behave as in the legacy); with `--fixed-fps 60`
  in parity runs the frames are fixed too. Seeds: one per system, drawn
  from `BodiesParticleSystem.rand` when the legacy system is built.
  Dellna's snow and wind are back ("Dellna - 0" reconverted: identical to
  the file before 7130b377).
* **Parity** (deliverable 3):
  * Golden (recorded after the own generator, before the conversion) vs.
    after, both with `--hide-particles`: all 347 cases identical (5,984
    shots), logs identical. The compare also lists 15 shots of
    `tour_berca_2` "only in A": a directory left in `out/golden` by an
    older run (no case since COTZ-027), not a difference. The runs' error
    counts are the same except two WASAPI errors in one golden run (an
    audio device event while recording).
  * The GPU path recorded twice (the 34 particle cases, 791 shots):
    identical, logs identical. Before the slave became a system of its own,
    Pass to Zazo's smoke differed between the two (the sub-emitter).
  * `--legacy=particles` after the conversion vs. the unconverted recording
    with the particles shown: 791 shots identical: the legacy path is
    unchanged. `--legacy=villages` still runs and draws them (it differs
    from the scene path only as in 6.8: the top layer, the zooms).
  * `verify_villages.gd --all`: 230 of 234 builds pass; the four that fail
    are "Zazo at Night - 0"'s loot, whose `.vil` line was changed in
    7d6f42bf without reconverting the scene (not a particles matter).
* **Look** (legacy vs. GPU on the 34 cases; contact sheets per system in
  `tools/parity/out/p_sheets/`, legacy left): the shapes, colours, sizes,
  layers, positions and motion match; the differences besides the
  intensity:
  * All: particles at sub-pixel positions, filtered (the legacy quads have
    whole-pixel corners), so edges are softer; emission is spread evenly
    over time instead of in the legacy's per-step bursts (a pool-limited
    smoke re-emits whenever a body dies); other random draws.
  * Below 30 FPS the legacy particles moved faster (6.10, motion); the GPU
    systems always have the 30-step speeds. Seeded parity runs do not show
    this (their frames are 1/60 s).
  * Snow: the GPU snow starts in its steady state (about 5,200 flakes); the
    legacy one starts with all 6,000 spread evenly and thins to about 5,370
    over minutes.
  * Smokes: Pensara North's wind (turbulence 1) wanders differently in each
    path, so its plumes lean differently at any moment.
  * Pass to Zazo's smoke comes from simulated fire particles, not the
    visible ones (the same stream; no 0.8 s delay when the fire starts);
    the column is a little lighter and longer.
  * Stars: other positions and colours (random); both never change.
  * The god, Menthu, Ophiuchus and door systems, the cutscene systems
    moving with their actors and the zoom: no difference besides the above.
* **Frame rate and load time** (normal runs: no `--seed`, windowed, one at
  a time; the median of AutoPlay's `fps=` after the fade-in; load: from
  `VillageLoader.load` to the second frame after the scene is shown, by
  temporary prints, removed):

  | Run | Capped FPS | Uncapped FPS | Load |
  |---|---|---|---|
  | Home of the Gods, all 12 god systems (`particles_hotg` route) | 8 -> 60 | 7.5 -> 930 | 1.84 s -> 0.60 s |
  | Dellna - 0 with the snow (`particles_dellna`) | 18 -> 60 | 18 -> 1,270 | 1.67 s -> 0.46 s |
  | Zazo (`zazo_0`) | 60 -> 60 | 452 -> 980 | 1.05 s -> 0.28 s |
  | Berca Desert--South West node1 (Menthu, Ophiuchus) | 18 -> 60 | 18 -> 1,530 | 0.53 s -> 0.23 s |

  The legacy load is mostly building and warming up the bodies. On the GPU
  path the first frame of a place still runs its systems' warm-up
  (`preprocess`, 30 steps a second): 10 s for most systems; the snow's
  ~200 s warm-up takes 2 steps a second (its law is linear), without which
  Dellna's load was 0.89 s.

*Closed (2026-11-06, with phase 1's decision 5, 6.9):* `--legacy=particles`
and the legacy simulation are removed: the bodies (`addBody` at build,
`step` and its command queue, `drawIt`, `init`), the quads
(`place_particles`' legacy branch, `Body.place_quad`, `LegacyParticles2D`'s
canvas items) and the bodies' draws (`Body.draw`, `BodySystem.draw`, whose
last caller was the world map's legacy `DoubleBackground.drawSystem`). The
particle classes keep the laws, which `particles_to_scenes.gd` samples.

### 6.11 The next particles (prepared; done in 6.12)

Decision 6 for these: the dungeon weather and the save points keep today's
look at 60 FPS, updated with the frame's delta (they step once per frame
and never had the `originalFrameStep` correction: every per-step law
becomes a per-second rate at 60 steps a second); the card effects keep
their look at 30 steps a second, and a battle may wait up to about 100 ms
more or less than today (12).

**Dungeon weather (P2).** `WeatherSystem` (`src/weather`), drawn by
`DungeonWeather`; 10,000 particles, rain or snow by the floor's style
(snow wins when both are set; rain: Dorma's Forest, Forest of Reil--Forest
Path, Pensara Forest; snow: Frozen Forest, Ice Cavern--Frozen Field and
--Mysterious Forest).

* Laws (per step, one step per frame): each particle keeps a fixed column
  (x in [0, 52), z in (-52, 0]: 13 x 13 cells, so the outer three rows and
  columns of a 16 x 16 floor get none) and falls by its force plus a drift
  drawn at its respawn: rain 12.0-12.2 units/s, snow 0.18-0.38 units/s,
  both drifting up to 0.06 units/s sideways. It respawns at y U[2, 4) in
  its column below y -2 (rain) or -2.2 (snow), so a rain drop lives
  0.33-0.5 s and a flake 11-34 s. No fade, size or colour law. A
  GPUParticles3D: a slot's column from a hash of its index, `lifetime` the
  longest fall, the drift and the fall speed per emission, `preprocess` to
  the steady state (the legacy starts at y U[-2, 4)).
* Drawing: axis-aligned quads, not billboards (rain 0.01 x 0.045, snow
  0.075 x 0.075 units): in the x-y plane when the facing d is in
  (-135, -45) or (45, 135), else in the z-y plane, with the corner and
  texture order of the "upper" test; additive (SRC_ALPHA, ONE), snow with
  alpha test > 0, depth tested against the walls, the floor's fog, no
  lighting. The view test is part of the look: the back pass draws
  7.5 < s < 20, the front pass 3 < s < 7.5 (s: the distance ahead of the
  player), both inside a 30.7 degree half-angle cone; particles with
  7 <= s <= 7.5 are drawn by neither pass (the front list takes s < 7).
  The cached view values go stale while the player stands still: a legacy
  quirk to decide on, not to copy blindly. On the GPU: a draw pass mesh
  whose shader orients the quad by a facing uniform and discards outside
  the band and cone; the dungeon shader's fog (`dungeon_gl.gdshaderinc`).
* What draws it today (`Labyrinth.draw`): the walls and objects, the back
  pass, a running battle's or riddle's 3D (`drawExtra`), then the front
  pass: the scene's (`DungeonScene.show_weather`) unless a battle or riddle
  runs; over a battle the legacy front pass draws into the scene's `Legacy`
  node (the 3D bridge, after the battle's batches). A GPU version needs the
  same two passes: two instances of one simulation (or two draw passes),
  the back pass sorted before and the front pass after the bridge's battle
  batches (their sorting offsets start at 1e6).
* Every frame it needs: the legacy modelview (the scene already gets it,
  `show_view`; the weather is in eye space today), the player's location and
  facing (an integer angle) for the view test, `Labyrinth.runSubGameMode`
  for the front pass, the style's rain/snow and fog. No wind (`WindCommand`
  is village-only). `place_particles` today also rebuilds the front list,
  the cached view values and the GL state (blend, alpha test, colour); a GPU
  path must leave the same GL state for the next drawing.
* Random numbers: `WeatherParticle.rand` (columns, heights, drifts; nothing
  else draws from it), but the rain's initial height draws from `J.random()`
  (`RainParticle`, 10,000 draws per rain floor build). Give it
  `WeatherParticle.rand` first and record the goldens after that (as this
  phase's deliverable 0), or the GPU version shifts every later seeded draw.
* Cost today: ~10 ms of simulation and ~9 ms of placing the back pass per
  frame on the rain floors (7.7, 7.8).

**Save points (P2).** `SaveSystem` / `SaveParticle` (`src/particleSystem`),
one per `InventorySave`, built in the floor's first frame.

* 2,000 particles on a ring of radius 0.9 around the node, starting at
  y -2: they rise 0.48-0.72 units/s and fade 0.15-0.75 per second (alpha =
  life), and respawn above y 1 or at life 0 with a new random colour, speed
  and fade; the colour cycles (R +0.6, G +1.2, B +1.8 per second, back to 0
  above 1). Quads of 0.15 x 0.15 (half the `size` 0.3: the code uses
  `size / 2`), oriented by the facing's quadrant (nothing at exactly +-45 or
  +-135 degrees), additive, alpha test > 0, no culling. Each particle runs
  400 steps in its constructor: 800,000 updates per save point at floor
  load (a GPUParticles3D: `preprocess` 400 / 60 s).
* Stepped once per draw (`Save.place_view` calls `SaveSystem.update`), also
  during battles; drawn today in the objects' batches
  (`DungeonScene.show_object`). A GPU system would be a child of
  `DungeonSavePoint`, with the facing as a uniform.
* `SaveParticle.rand` is its own; nothing else draws from it.

**Battle background snow.** `BattleBackSnowSystem` (1,000 particles,
`BattleParticle.rand`) is built only for a boss place with a `particles`
info, and the only such line in `main.bank` is commented out: dead code.

**Card and enemy effects (phase 4.4, `src/particleSystem`).**

* How the battle waits: `Animation.update` steps the packets, applies the
  damage when a packet `isDestroyed()`, starts the next card when it
  `isReady()` (after 400 ms for an attack card) and drops it when it
  `isDead()`. `isDestroyed` is set by the system's travel (path length over
  speed: a timer in effect, quantised to 33 ms steps), by CHECK_DISTANCE
  (the sword cards: distance squared < 0.2, also a function of time) or by
  Flare's PARTICLES_DESTROYED (exactly 400 particles whose counter passed
  8). `isDead` is "destroyed and at most IS_DEAD_LIMIT particles alive";
  with the per-step fades known, a lifetime estimate after the destroy time
  stays within the 100 ms. `isReady` is one of the two or an IS_DELAYED
  timer. The damage text (`AttackText`, ~2.1 s) usually ends a card's
  animation later than its last `isDead` anyway.
* What can move to GPUParticles3D before the rest of 4.4: the battle's 3D is
  drawn into the dungeon scene's World3D with the camera at the origin
  (7.5), so an effect can be a GPUParticles3D in eye space under the scene's
  `Legacy` node, sorted among the bridge's batches. Its legacy packet keeps
  the logic (the travel and the timers that make it destroyed, ready and
  dead; the shakes and colours it triggers) and hands the effect its state,
  as the village systems do (6.10). That fits the plain emitters and the
  equations, which are stateless curves of the emitter's time: Fire,
  BlackFire, Ice, Blizzard, Earth, Colliding, Wind, BlackWind,
  ChameleonStrike (CircularWave), Ultima, BlackUltima (UpDownSideWave),
  Tornado (WhirlWind), SacredBeam, SmallSacredBeam, the Cure family (Line),
  Drain and EnemyDrain (target-point gravity, a per-particle law) and the
  sword cards. Not as particles, or not without more work: Shatter
  (CrushingSaber: emits from the enemy's current frame, taking each pixel's
  colour and alpha and consuming the opaque ones; bakeable per frame, but up
  to 5,000 particles at 12,000/s with a dead limit the battle waits on), the
  sphere systems (Demolish, SerphiaDeath: lit `gluSphere`s, i.e. meshes and
  a light, not particles), DemolishEmitter (its destroy shrinks the enemy:
  logic feedback; its path is analytic), Flare (its destroy condition counts
  particles: it needs the timer) and the non-particle systems
  (ImageParticleSystem, SlowParticleSystem: sprites with coroutines;
  EnemySystem: the enemy's colour). The per-step laws to convert: the fades
  and their growth, the destroy kicks (one step's force: half the kick at
  60 steps unless scaled) and the per-step gravity jitter.
* The cheaper interim (stepping the legacy effects every frame with
  per-second rates) doubles their GDScript cost: the Flame pre-run gives
  about 9.5 us per particle update, so the biggest effect (Wind level 3,
  about 10,700 particles) costs about 100 ms per step today, every other
  frame, and would cost it every frame. Not recommended; the GPU is the fix.
* The Flame pre-run (`Flame.getAnimation` -> `FlameParticleSystem.create`,
  for Menthu's `pl=true` frames): 200 iterations of 3,000 particles, each
  stepping the particles and the emitter twice (the Java duplicates the
  loop): 1.2 million particle updates and at least as many `J.random()`
  draws, 11.4 s. What is kept is only the live system (no frames); its
  motion does not depend on the enemy (the image and settings are fixed; the
  enemy's scale, offset and height only place it). Neither the GPU version
  nor the every-frame interim removes the loop by itself, but a GPU version
  replaces it with `preprocess` (milliseconds). It can be fixed on its own
  first: compute the canonical state once and place it per build (removes
  the stall from the second attack on), or run the pre-run without the
  duplicated particle loop (halves it). Give it its own random generator
  first: removing its draws shifts the battle's later seeded rolls
  (critical hits, `EnemyLogic`), so Menthu's goldens would change.

### 6.12 The dungeon particles and battle effects phase (P2): done

Done on 6.11's preparation, for "the rest of the particles (battle/dungeon)":
the dungeon weather and the save points (P2), and the card and enemy
effects of 9.4 that are particles. Decision 6 as 6.11 states it.
Conventions: docs/ARCHITECTURE.md section 10 ("Dungeon particles") and
section 11; tuning and checking: docs/CONVERTING_PARTICLES.md sections 4
and 5.

* **Own random numbers first.** The rain's initial heights drew from J
  (`RainParticle`, 10,000 draws per rain floor build) and the effects from
  J's shared generator (every draw in `src/particleSystem` and the cards'
  effect positions); they now draw from `WeatherParticle.rand` and the new
  `ParticleSystem.rand` (port notes inventory-weather, particles-system).
  `--hide-particles` also hides the weather, the save points and the
  effects drawn as particles, with the GL state their drawing leaves. Then
  the goldens: all 347 cases and `bridge_test` hidden (`p2golden`) and the
  235 dungeon and battle cases shown (`p2shown`). Village runs did not move
  (the old and new goldens of the village cases are identical).
* **Coverage.** The console's `cast` (cards played on a party member's turn;
  `cast next` plays the rounds of `--casts=`) and 13 cases `effects_*`:
  every card effect (level 3, some at 1 and on all, a combo of three) on
  Memory Taur (20,324 hp; Salmonman's 1,081 do not outlast some cards),
  whose battle runs in the labyrinth's frame, and in Serphia's battle area;
  Menthu's burning man (`effects_menthu_flame`). Two save point cases
  (`particles_save_*`: in the rain on Forest Path, without weather in
  Grivera). All recorded twice, hidden and shown: identical. Not castable by
  the party: the enemies' Flame (speed 0, never destroyed), SerphiaDeath and
  BlackDeath (they read the attacking enemy); neutral cards fail in
  `ResultScreen.calcResult` (index 3 of 3 types, as in Java).
* **Facts found** (where they add to 6.11):
  * Weather: `isMoving` includes turning, so the cached view values go stale
    only while the player stands still, by the flakes' drift (at most 0.06
    units a second): the GPU view test is always fresh. Both passes draw
    with the depth test and depth writes on (additive), GL back faces culled
    (the quads always face the camera), fog on; snow's alpha test is
    GREATER 0, rain's the one left from before (mostly GREATER 0.1).
  * Save points: drawn without fog; the quad is not centred (its corner at
    the particle minus 0.15, the legacy `size / 2`); a save point's particles
    move only in the frames it is drawn.
  * Effects: the waits, measured per system from its destroy to isDead
    (legacy): 0.17 s for the sword cards, 1.0-1.5 s for most magic, 1.6 s
    for Ultima (its limit is 0: the last particle), 2.3 s for Chameleon
    Strike's second system; a packet asks its systems in order, so its
    first system's time counts. An interpolating emitter's time counter
    advances by a share of the elapsed time per particle emitted, so its
    emission point lags behind the body while the pool is empty (Tornado's
    narrow cone). A labyrinth battle's effects are drawn into a SubViewport
    chunk (2D comes before them), not into the floor scene's. The battle's
    GL state culls back faces (the legacy quads never are). Drain's second
    system has masses from 0 to 0.3 (a near-zero mass throws a particle
    out). FlareEmitter's 400 particles fade in (a negative fade) and its
    other 1,100 wait at the source until the destroy throws them out.
* **Built.** P2: `QuadParticles3D`, `WeatherParticles3D` (`Rain.tscn`,
  `Snow.tscn`), `SaveParticles3D` (`.tscn`), `weather_particle`,
  `save_particle` and `quad_particle_3d.gdshader`, `random.gdshaderinc`
  (shared with the village shaders); the GPU paths of `WeatherSystem` and
  `SaveSystem` (`gpu_path`, `place_gpu`), `Labyrinth.show_weather_over`, the
  3D bridge's batch slots (`Graphics.reserve_scene_slot`). Effects:
  `EffectParticles3D`, `effect_particle.gdshader`,
  `effect_draw.gdshaderinc`; the GPU path of `ParticleSystem` (the smaller
  pool for the waits, `gpu_state`), the packets' game time, the Flame
  without its pre-run, GLBackend's nodes in a chunk (`Graphics.show_node`).
  Not a Godot sub-emitter or collision: every law is in the process shader.
* **Parity** (all from one snapshot of the final code):
  * Golden vs. after, both with `--hide-particles`: 6,806 of the 6,858 shots
    of all 362 cases (361 and `bridge_test`) identical, all logs but two
    identical. The 52 other shots are in battles: the effects cases and one
    shot of `dungeon_tunnel_battle`, where the waits of the smaller pool end
    an animation a little sooner or later (an enemy's tint fading out, a
    damage number floating, a party member's turn); the two logs show an
    animation ending 200 ms later (one poll of the script). With
    `--legacy=effect_waits` (the legacy pool decides the waits) all 25
    battle cases are identical to the golden (1,134 shots, logs too): the
    GPU effects change nothing in a battle but the waits.
  * Before the weather passes were hidden by their visibility, a pass that
    drew nothing (every particle collapsed) still changed Godot's
    transparent sort: 23 shots of weather floors by 1/255 (section 12,
    order-dependent blending).
  * The legacy paths (`--legacy=dungeon_particles,battle_effects`) vs. the
    unconverted drawing with the particles shown: all 250 dungeon and battle
    cases identical (4,269 shots, logs too).
  * The GPU path recorded twice (those 250 cases and the 34 village particle
    cases): identical (4,957 shots, logs too). The GPU seeds of the effects
    come from `ParticleSystem.gpu_rand`, seeded from a hash of `--seed`: a
    first version drew it from J's seed sequence, which shifted every later
    `JRandom` (the steps to a random battle) against the goldens.
  * The village particle cases on the GPU vs. the particles phase's own GPU
    recording: identical but Dellna's snow (that recording predates the
    snow's coarse warm-up) and the shots that show this phase's rain or a
    battle.
  * `verify_dungeons.gd`: 160 of 160 builds; `verify_villages.gd --all`:
    111 of 117, the "Zazo at Night - 0" loot as before and "Dellna - 1" and
    "Dellna - 2", whose scenes the last commit re-saved with snow systems
    their `.vil` files do not build (not this phase).
* **Look** (legacy vs. GPU; contact sheets per floor, save point and card in
  `tools/parity/out/p2_sheets/`, legacy left): the shapes, colours, sizes,
  positions, layers and motion match, for every card, Menthu's burning man,
  the rain, the snow and the save points. Besides other random draws:
  * All: the particles move every frame (smooth emission and motion, no 30
    or 60 Hz steps); additive systems at the legacy intensity (1; tunable in
    the weather and save point scenes).
  * The weather's view test is fresh while the player stands still (the
    legacy one lagged by the flakes' drift).
  * Effects: the waits of the smaller pool (within about 0.1 s) shift when
    the next card, the enemy's turn and the result screen come; Tornado's
    emission point follows the smaller pool's estimate of the legacy time
    counter, so its cone is caught at a slightly different height; with a
    party turn order that shifts, Drain's and Cure's targets and the sword
    cards' random slashes differ between runs.
  * The first effect of a battle compiles its shaders (one frame of about
    0.1 s; Fire 3's minimum below).
* **Frame rate and load time** (normal runs: no `--seed`, windowed, one at
  a time; the median of AutoPlay's `fps=`; times by temporary prints,
  removed):

  | Run | Legacy | GPU |
  |---|---|---|
  | Forest of Reil--Forest Path (rain), capped / uncapped FPS | 35 / 36 | 60 / 926 |
  | Ice Cavern--Frozen Field (snow), capped / uncapped FPS | 50 / 50 | 60 / 880 |
  | Building the weather at floor load | 165 ms (rain), 150 ms (snow) | 0.6 ms |
  | A save point at the floor's first frame (2,000 particles x 400 steps) | 379-389 ms | 0 ms |
  | The floor's first frame with a save point (Forest Path, Grivera) | 449 ms, 440 ms | 47 ms, 64 ms |
  | Wind 3 (about 10,700 particles), lowest FPS of its round, capped / uncapped | 7 / 6 | 59 / 166 |
  | Tornado 3, lowest FPS, capped / uncapped | 25 / 25 | 60 / 265 |
  | Fire 3, Ice 3, Earth 3, Blizzard 3, Colliding 3, Ultima 3, lowest capped FPS | 58-60 | 52-60 |
  | Menthu's Flame (`Flame.getStaticAnimation`), the game stands still | 10,450 ms | 1.6 ms |

*Closed for the dungeons (2026-11-06, with phase 2, 7.9):*
`--legacy=dungeon_particles` and the weather's and save points' legacy
simulation and quads are removed. `--legacy=battle_effects` and
`effect_waits` stay until the battles are converted (4.4): the legacy
effect pool still decides the waits on the GPU path.

## 7. Phase 2: dungeons as scenes

### 7.1 Representation

Options considered:

* **`GridMap` + `MeshLibrary`:** fits floors and roofs, but walls sit on cell
  edges. That needs rotated variants per texture and several GridMaps per
  floor.
* **A baked mesh in the scene:** fast, but the layout is no longer editable.
* **Chosen: a `DungeonFloor` `@tool` node + a `DungeonLayout` resource.** The
  resource holds the cells (address → neighbours), per-cell texture choices
  and carpet/pillar flags. The node builds the mesh (one surface per texture,
  with `SurfaceTool`) both in the editor and at runtime, so the floor can be
  seen and edited in the editor. The geometry code is a mechanical port of
  `LabyrinthNode.draw/drawOneWall`, `Horizontal` and `PillarWalls` from
  `glVertex3f` to `SurfaceTool`. A later editor plugin can toggle
  connections by clicking cell edges.
* *As built (pilot, 7.7):* as chosen, with one surface per material of the
  legacy display list (a texture with its GL state), in the list's order
  (the passes floor, roof, wall, carpet, pillar; materials by first
  appearance), all in one MeshInstance3D. No editor plugin yet.

### 7.2 Scene layout

```
dungeons/The Great Mine/Tunnel.tscn (Node3D, DungeonScene.gd)
│   @export map_pos, steps_to_battle, battle_music, mission, enemy_color, style
├── Layout (DungeonFloor @tool)          layout: Tunnel.layout.tres → MeshInstance3D children
├── Environment (WorldEnvironment)       fog (exponential density + colour), background colour or sky gradient
├── Objects (Node3D)                     Chest, Door, HinderDoor, LadderDoor, Lever, SavePoint, Riddle, Boss …
│                                         @export cell, facing, frames, statuses, links (database-name strings)
└── Weather (GPUParticles3D, optional)   snow/rain; follows the camera rig
Player rig (added at runtime): Node3D → Camera3D (fov 45, near 1, far 75) + OmniLight3D (light0 headlamp)
```

* **Style resource** (`DungeonStyle.tres`): the texture slots for floor, wall
  and roof, materials from `material`/`invMaterial`, light and fog values.
  Floors of one area share it (e.g. every Great Mine floor).
* **Lighting.** Two ways to light the dungeons, chosen per area (section 13):
  * Keep the fixed-function look exactly: reuse GLBackend's lighting/fog
    shader code as a `ShaderMaterial` with per-style uniforms.
  * Modern: an `OmniLight3D` on the camera with attenuation fitted to
    `1 / (c + l·d + q·d²)`, plus `StandardMaterial3D`. Verify it with parity
    screenshots.
* **Objects** are `Sprite3D`/`AnimatedSprite3D` nodes, sized and offset as
  `Inventory.setSettings` does (Y height, Z offset, scale). Database names
  are still derived from map name + kind + cell address, so saves and
  cross-floor links stay valid.

*As built (pilot, 7.7; `docs/ARCHITECTURE.md` section 10)*, where it differs
from the sketch:

* `map_pos` is in the layout and the enemy colour in the style; the root
  also exports `map_name` and the mission as MapLoader keeps it.
* `Environment` has neither fog nor sky: the dungeon shader does fog and
  light (decision 2), the background is the clear colour, and the sky is a
  quad of the walls' mesh, as in the display list.
* `Weather` is an interim node (`DungeonWeather`: the legacy simulation's
  quads, one mesh per pass and frame), not `GPUParticles3D` (decision 6 is
  open).
* The rig is part of the scene (`Rig/Camera`, at mark 0 in the editor), with
  no light: light0 is a shader uniform. At run time the camera stays at the
  origin and the floor and objects move (7.5).
* A style per distinct look, not per area: the floors of an area share
  `<Area>.tres` where every value agrees (light, material, fog, sky,
  textures, slot ranges, weather, enemy colour), a floor that differs has
  its own. 23 of the 80 floors have their own, 57 share their area's (20
  area styles; the pilot counted 25, 7.8). Forest Path and Deep Forest
  differ in rain, fog, light1, sky and enemy colour.
* The objects' Views (`AnimatedSprite3D` with SpriteFrames) show the floor in
  the editor; at run time they only mirror their frame and stay hidden, and
  the legacy quads are drawn instead (7.7).

### 7.3 Converter `tools/import/map_to_scene.gd`

* Runs `MapLoader` on each `.map`, then writes the layout resource, the
  scene and the object nodes.
* Groups floors by area (`<Area>--<Floor>.map`) and extracts the shared
  styles.
* *As built:* a subclass of MapLoader reads each file, so every value is
  the legacy loader's; the area's style is the look most of its floors
  have. It also writes the image series' SpriteFrames and sets
  `detect_3d/compress_to=0` in the used textures' `.import` files (the
  editor would otherwise VRAM-compress a texture it sees on a 3D material,
  which changes the legacy drawing too). Results in 7.7.

### 7.4 Step A: data from scenes

* `Labyrinth.init` builds `Graph`, the nodes and the inventory from the scene
  instead of from `MapLoader`.
* A verifier compares the graph, walls, textures and inventory with the old
  loader output for all 80 files.
* *As built:* `MapLoader._init` builds a converted floor from its scene, so
  both `Labyrinth.init` and Load's saved floor maps use it.
  `verify_dungeons.gd` also compares the renderer, the weather system, the
  mission, the Database after the build and the random numbers, and
  (`--meshes`) the walls' mesh with the display list.

### 7.5 Step B: nodes draw the dungeon

* `DungeonScene` is shown under `World`. The camera rig mirrors
  `LabyrinthPlayer` (position and angle) every frame.
* `init3D`, the display list and `graph.drawInventory` are removed.
* Weather → `GPUParticles3D`. This removes the documented 20–30 FPS
  bottleneck.
* The minimap (`MapRenderer`) becomes a 2D `Control`, or a `SubViewport` if
  its 3D tilt must stay.
* Expected side effect: the walls-seen-through-walls bug disappears,
  because the geometry is opaque with real depth testing.
* **Battles stay legacy in this phase** and are drawn by GLBackend on
  `LegacyLayer`, in their own 3D chunk over the scene. Consequences:
  * The legacy GL fog and light state the battle relies on must still be set
    (`LabyrinthRenderer.addFog/addLight`) until phase 4.
  * Battle objects no longer share a depth buffer with the walls. The
    original does share it; whether walls ever clipped enemies (enemies sit
    at eye-space z ≈ −6, a wall can be 2 units away) is unverified.
  * The weather front pass over the battle is lost until phase 4, unless
    the legacy front pass is kept just for battles.

  Compare `tools/autoplay/battle.txt` shots before and after, and decide
  deliberately.

*As built (pilot, 7.7)*, where it differs:

* The camera does not follow the player. It stays at the origin, and
  `Layout` and `Objects` get the legacy modelview as their transform, as
  GLBackend draws (its camera at the origin, the display list under the
  modelview). A camera moved by the inverse view rounds differently, and
  the eye-space meshes (objects, weather) need a camera at the origin. The
  rig matters only in the editor; step C turns this around.
* `init3D`, the display list and `graph.drawInventory` are not called on the
  scene path; they stay for `--legacy=dungeons`.
* **The weather is not GPU particles, and the scene does not fix the frame
  rate.** Decision 6 is open, so the interim node draws the legacy
  simulation's quads. In Forest Path the GDScript simulation
  (`WeatherSystem.update`) takes ≈10 ms of a frame and computing the back
  pass's quads ≈13 ms (the front pass ≈1 ms), in either path: ≈24 of the
  ≈33 ms. The scene only saves the emulation's drawing of them (27 → 30
  FPS). The FPS fix needs GPU particles (or a faster simulation), so it
  depends on decision 6.
* The minimap stays legacy (`MapRenderer`, 3D), drawn into the scene's
  World3D by the 3D bridge. As a 2D `Control` its half-transparent disk
  would blend in sRGB and come out darker. Recommended for phase 3: a 3D
  node on the rig (or a SubViewport that blends in linear space).
* **The walls-seen-through-walls bug stays; it is not a depth problem.**
  *(Fixed in the rollout, in both paths: 7.8.)*
  GLBackend's lit shader multiplies the lit colour by the current glColor.
  OpenGL 2 ignores glColor while lighting is on unless `GL_COLOR_MATERIAL`
  is enabled, and the Java never enables it. On a floor with a sky the
  display list is compiled after renderSky's last glColor, so the walls take
  the sky's bottom colour and its alpha:
  * Deep Forest: 0.8, blended, so walls show through walls (`TODO.md`:
    "Some walls are seen through others").
  * Forest Path: grey 0.45, darker.
  * Empyrian Temple--Dark: 0;0;0, the walls and floors render black (one
    legacy screenshot; its fog is thin and its light moderate).
  * Five floors have a sky alpha of 0.8, 18 have a sky.

  For the same reason the objects take the minimap arrow's yellow from the
  previous frame. Decision 2's exact look reproduces all of this. A fix
  changes GLBackend and the dungeon shader together (new goldens). The sky
  gradient is a further emulation bug: the emulated display list does not
  record renderSky's `glLoadIdentity`, so the sky is a world quad near the
  origin and the view shows the clear colour. *(Both fixed in the rollout:
  a lit vertex ignores glColor, the display list keeps renderSky's
  gradient in eye space; 7.8.)*
* **Battles: the listed consequences do not occur.** The 3D bridge
  (`GLBackend.scene_3d`, ARCHITECTURE section 10) draws the frame's first 3D
  chunk into the scene's World3D. So the battle shares the depth buffer and
  the linear blending with the walls as before. The legacy front weather
  pass stays over battles. The GL fog and light state is set as before
  (`Labyrinth.init_scene_3d`). `battle` and `dungeon_tunnel_battle` are
  identical legacy vs. scene. Whether walls ever clip enemies is still
  unverified; it no longer matters for the hybrid period.

### 7.6 Step C: logic (later)

* Moving and turning become Tweens on the rig.
* Objects emit signals (`interacted`, `opened`).
* `LabyrinthPosition` and `Camera` go away.

**Exit:** all 80 floors load from scenes; the dungeon AutoPlay scripts
(`newgame_to_forest`, `battle`, `boss`) pass; `src/labyrinth` contains no GL
calls.

### 7.7 Pilot results (Forest of Reil, The Great Mine--Tunnel)

* **Baseline** (on the phase 1 commit): `tools/check.sh` 0 failed; goldens of
  all cases. The dev additions for the coverage (`--no-encounters`, `pos`
  in labyrinths) change none of the 117 older cases (2,770 shots identical
  to a recording before them).
* **Coverage:** 14 new cases (`dungeon_*`, 158 shots), recorded on
  unconverted code. A second recording is identical:
  * tours of the three floors with "Slot 1" and "Start" (one script,
    `dungeon_tour.txt`);
  * Forest Path in the rain and fog with its hinder door and save point;
  * Deep Forest's crate and leaving through its door;
  * the Tunnel's mission display and miner, its lever and the hinder door
    it opens;
  * a battle in the Tunnel (no weather);
  * the menu's map page after a walk;
  * entering the Forest of Reil from the world map. No world map node leads
    to Forest Path; only the opening story does (`newgame_to_forest`).

  Older cases through the pilot floors: `battle` (Forest Path, rain),
  `newgame_to_forest`, `story_having_fun`. Labyrinth cases on unconverted
  floors: `bridge_test`, `story_meanwhile_in_zazo`,
  `story_menthu_kills_teo`, `story_senate_of_pensara`.
* **Checked on the legacy drawing:**
  * `Labyrinth.draw`'s order: the walls (display list), the objects in Graph
    order, lighting off, the weather's back pass, a battle or riddle, the
    front pass (also over a battle), then without depth the minimap (3D),
    and in 2D the mission, dialog and card info, the battle's top layer, the
    top layer and the fade.
  * The projection is GLBackend's `gluPerspective(45, 4/3, 1, 75)`.
  * light0 is set under the identity, so it is a headlamp; light3 has fixed
    values (`LabyrinthRenderer.setLight`).
  * The fog is `GL_EXP` with the map's density and colour.
  * The two emulation bugs of 7.5 (glColor on lit vertices, the sky quad).
  * The Labyrinth game mode was never freed (fixed below).
* **Converter:** all 80 `.map` files convert in a dry run, with 124
  warnings, none an error:
  * an ignored `mapSize` line in all 80 files and an `end` line in 36;
  * 8 repeated `dir` lines in Frozen Forest--Forest Passage, kept: the
    legacy loader counts them as neighbours again.

  Converting twice changes no file. Temple of Aegis's Base Level (carpets)
  and First Floor (pillars) were built and previewed without converting
  them for the game.
* **Step A:** `verify_dungeons.gd` passes for the pilot and in the dry run
  of all 80 floors: 160 of 160 builds ("Slot 1", "Start"), 80 of 80 meshes.
  Golden vs. after step A: 2,927 of 2,928 shots and all 131 logs identical.
  The one shot (`story_revelation_of_elmer`) is a dialog line removed from
  its `.seq` during the session, not the conversion; the legacy run after
  step A has it too.
* **Step B, legacy vs. scene** (`ab "--legacy=dungeons" ""`, the 14 cases
  plus `battle`, `newgame_to_forest`, `story_having_fun`): 189 of 189 shots
  identical at tolerance 0, logs identical. Each of these was needed, found
  by a failing shot:
  * the exact materials (decision 2);
  * the camera at the origin (7.5);
  * the walls as one instance with the display list's surfaces (an instance
    per surface changed the order of Godot's unstable sort for equal-depth
    surfaces);
  * the objects drawn as the legacy quads. Sprite3D's own vertices lost the
    z-fight of the hinder door, which lies in its wall's plane, in some
    turns: the door vanished.
  * the quads batched as GLBackend batches them. One instance per object
    changed some wall pixels by 1/255 with the "Start" save in the Tunnel;
    the mechanism in the renderer was not found.
* **Step B, other cases:** golden vs. after: 2,927 of 2,928 shots identical
  (the same `.seq` shot), all 131 logs identical; the bridge test is
  identical.
* **Battles in the hybrid frame:** identical to legacy (7.5, the 3D
  bridge): the enemies over the scene's walls, the rain's front pass over
  the battle in Forest Path. Nothing of the legacy look is lost.
* **Frame rate** (normal runs, windowed, "Slot 1"; median of the walk or
  battle frames, legacy (`--legacy=dungeons`) → scene):

  | Route | Capped | Uncapped |
  |---|---|---|
  | Forest Path, walking in the rain | 27 → 31 | 27 → 30 |
  | Forest Path, a battle | 27 → 30 | 27 → 30 |
  | The Great Mine--Tunnel, walking | 60 → 60 | 709 → 667 |

  Forest Path is bound by the weather in GDScript (7.5: ≈24 ms of a frame).
  The Tunnel is about 6 % slower uncapped (the ranges overlap: 642–729 vs.
  620–694). Not profiled; likely the scene path's extra GDScript per frame:
  recording the objects' quads and building their batch meshes.
* **Fixed on the way:**
  * The Labyrinth game mode leaked: its Graph, player and battle starter
    keep references back to it (a RefCounted cycle). It is released when the
    mode ends (`Labyrinth.releaseBackReferences`).
  * Main frees the scenes of modes that are still referenced at exit and
    the dungeon materials, so the renderer reports nothing new at exit.
  * Not fixed: the MainMenu mode stays alive. Exit-time leak warnings
    (textures, ObjectDB) exist in every run since before phase 2.
* **Still legacy:**
  * the minimap (in the scene's World3D), the mission display, dialogs and
    card info, the top layer and the fade: phase 3;
  * battles and riddles: phase 4;
  * the weather and save point simulations (GDScript): decision 6;
  * the 77 other floors: the rollout (7.8), `docs/CONVERTING_DUNGEONS.md`.

  The `.map` files stay (decision 5).

### 7.8 Rollout results (the other 77 floors)

* **Baseline** (on the commit after the tickets COTZ-012 to 018):
  `tools/check.sh` 0 failed; goldens of the 131 cases (2,959 shots); a
  second recording of the 14 `dungeon_*` cases is identical (158 shots, the
  logs too); the pilot's check (`ab "--legacy=dungeons" ""` on the 14 cases,
  `battle`, `newgame_to_forest`, `story_having_fun`) gives 7.7's result: 189
  of 189 shots identical, logs identical.
* **Coverage:** 205 new cases (`tools/parity/cases.txt`; 336 in all, 5,690
  shots), recorded on unconverted code: a tour of each of the 76 floors
  main.bank reaches, with both saves (`dungeon_tour_*`, the pilot's
  script), and 53 hand-written cases by shared script
  (`docs/CONVERTING_DUNGEONS.md` section 1): doors and floor changes
  (`dungeon_door_*`: a Grivera ladder, a Mt. Cesadur ladder down and
  door--down, Temple of Aegis's stairs, a door to its own floor, a prison
  hinderDoor--up, the NUL-named door, the if door both ways, the hidden,
  additive and riddle doors), objects (`dungeon_use_*`: an ice button, the
  Ice Cavern and Aegis combos, a villager, a bomb, the mission chest, a
  chest of each of the nine images), floor buttons and a save point
  (`dungeon_step_*`), a trigger door, nine riddles (each class; two under
  weather), six battles (snow, rain, the enemy colours .7, .8 and 1), two
  bosses, the map page of the largest floors, saving on a floor and loading
  it (COTZ-005), the console's goto, teleport and savepoint (COTZ-006). A
  second recording of the 219 `dungeon_*` cases is identical (2,889 shots,
  logs identical; one shot of the title's Continue list, which shows the
  slot file's time, was dropped). The dev additions (`--start-node`,
  `loopuntil … dialog`, the freeing reports, the ladder fix below) change
  none of the 131 older cases (2,959 shots identical to the baseline).
  Boss--Test is reached by nothing (no place, no size line, no textures):
  data check and preview only. Ice Cavern--Mysterious Forest and Dorma's
  Forest have no enemy group (`enemyBank.bank`): no random battles; their
  weather is covered by tours and riddles.
* **Cases that switch to scenes:** `bridge_test` (Grivera--First Floor),
  `story_meanwhile_in_zazo` (Central Pass--North East Part),
  `story_menthu_kills_teo` (Temple of Aegis--Top Floor),
  `story_senate_of_pensara` (Grivera--Third Floor); no other case's log
  names a labyrinth. All four are identical legacy vs. scene; the bridge
  test still passes.
* **Fixed on the way** (found by the coverage, before the goldens):
  COTZ-010 had made every ladder of Grivera and Mt. Cesadur unusable. It
  skips doors in the cell ahead, but a ladder's cell cannot be entered
  (`LadderDoor.isPassable` is false, as in the Java), so a ladder is used
  from the cell before it; only the one the player arrived at worked.
  `Labyrinth.checkNode` uses ladders from the cell before again.
* **Converter:** all 80 files convert, 134 warnings, none an error: the
  pilot's 124 and 10 lines with a NUL byte in a hinder door's link name
  (The Great Mine--The Hall 69; The Sewers--South East 84, 86, 87, 89; The
  Sewers--South 99, 100, 101, 104, 105), which the converter now names.
  `GameResourceLoader` drops NUL bytes when it reads a file, the scene holds
  the name without it, and the Java kept the NUL but `Organizer.convert`
  dropped it wherever the name was looked up: the doors lead where they
  should in all three (`dungeon_door_nul_name`). Converting twice changes
  none of the 553 output files; the pilot's files do not change; 188
  `.import` files only get `detect_3d/compress_to=0`. 23 floors have a style
  of their own, 57 share their area's (20 area styles); 7.2's 25 was not
  right. Five demon floors (Grivera--Corridor of Agony, Menthu's Lair--Hall
  of Memories and --Throne of Serpents, Mt. Cesadur--Mountain Top, Temple
  of Aegis--Top Floor) have no floor or roof texture: their walls stand in
  black, as in the legacy drawing. The previews of all 80 floors (rig and
  top views) show the layouts and looks; three opened in the editor build
  without errors.
* **Step A:** `verify_dungeons.gd --all` with "Slot 1" and "Start": 160 of
  160 builds pass; `--meshes`: 80 of 80. `--legacy=dungeon_drawing` (new,
  dev) builds floors from their scenes and draws them the legacy way:
  golden vs. after step A: 5,690 of 5,690 shots and all 336 logs identical
  (17 pilot-floor logs with `--ignore-world`, their floors were scenes in
  the golden).
* **Step B, legacy vs. scene** (the look still GLBackend's, bugs included;
  the 219 `dungeon_*` cases and the 7 cases through floors, 3,046 shots,
  tolerance 0, `--ignore-world`): all 226 logs identical; 2,981 shots
  identical; 65 differ:
  * 17 shots of the snow floors (Frozen Forest, Ice Cavern--Frozen Field and
    --Mysterious Forest), up to 111/255 on up to 21 % of the frame: their sky
    has alpha 0.8, so the glColor bug drew their walls at alpha 0.8, and
    where two of them overlap the result depends on which surface of the
    walls' instance Godot draws first. Equal-depth transparent surfaces are
    ordered by an unstable sort whose result depends on the whole render
    list, and the scene's list differs from GLBackend's chunk.
  * 1 shot of Dorma's Forest in a turn, up to 48/255: the misplaced sky quad
    (a surface of the walls without depth test) drawn after some walls in
    the legacy frame, before them in the scene: the same sort.
  * 47 shots by 1/255 (below).
* **The look: the glColor bug and the sky, fixed in both paths** (decision
  2's exact look kept, its emulation bugs removed; ARCHITECTURE section 10).
  A lit vertex ignores the current colour (OpenGL 2 without
  `GL_COLOR_MATERIAL`): GLBackend's shader and the dungeon shader. The
  emulated display list records renderSky's glLoadIdentity: its gradient is
  in eye space (the list's eye-space part, drawn with the identity; in the
  scene the floor's `Sky` mesh at the camera, drawn first). So Deep Forest's
  and the snow floors' walls are opaque (no walls seen through walls),
  Empyrian Temple--Dark's are not black, the objects are not yellow, and the
  18 skies fill the top of the view. Scene before vs. after: 1,031 of 5,690
  shots change, all in the 142 cases that show a labyrinth floor (floors
  without a sky only where an object is in view: their walls were baked
  white); all 336 logs identical; nothing else changes (lighting is on only
  for the labyrinth's walls and objects and the Demolish card's spheres;
  no case outside a labyrinth changes). New goldens: `afterC`. Not emulated still: the
  specular term (light and material specular on Fire Cavern--Blazing Maze
  and the four Grivera floors) and the black streaks while turning in the
  rain.
* **Step B after the fix** (the same 226 cases): all logs identical; 2,962
  of 3,046 shots identical; the 84 others differ by 1/255 in one channel
  (on 0.0003–2.2 % of a frame, both ways: 67,026 channel values brighter in
  the scene, 191,574 darker). Tolerance 1, chosen deliberately: all 3,046
  pass. The opaque walls and the separate sky removed the order effects.
  What the 1/255 is: Godot's rounding where legacy drawing blends over the
  floor. In the ice button case the scene and the legacy frame are
  identical without the minimap, and its batches are identical in both
  paths (vertices, colours, textures, order); the 1/255 stays when the
  scene's walls use GLBackend's own materials, and when GLBackend's
  SubViewport is opaque. The shots are the minimap over walls (after the
  menu, after a lever), the weather, and alpha-textured walls (Silent
  Ruin). The stage in the renderer that rounds differently was not found;
  the pilot met the same (7.7, the Tunnel's 1/255) and avoided it by
  batching, which here is already as GLBackend's. *Phase 3 (8.2):* with the
  minimap not drawn in either path, the ice button case and the Silent Ruin
  tour are identical (24 of 24 shots; 15 differ with it): the 1/255 of those
  shots, Silent Ruin's too, comes from the minimap's batches in the scene's
  world, not from its walls.
* **Other cases:** the 110 cases that never show a converted floor: 2,644
  of 2,644 shots and all logs identical to the golden (before and after the
  fix).
* **Bridge code checked:** every Inventory class that overrides `draw` has
  a `place_view` twin (Inventory, Door, HinderDoor, FloorButton, Boss,
  Save); the classes that change what is drawn through other overrides
  (`checkIfOpen` of the hinder doors, `currentTex` of chests, levers,
  combos, villagers, bombs and mission chests, a ladder's images) go
  through the same checks in the twins; every state change of the draws
  the scene path skips (texture binds, the save point's update and
  lighting, the weather's front list and cached view values, the last
  colour and texture coordinate) happens in the twins. Every floor change
  and exit frees the old Labyrinth mode and its scene at the next mode
  switch (both log it: 29 modes and 254 scenes in the 336 cases; the floor
  current at quit only its scene, Main frees it). The exit-time leak
  reports are those of the golden in all 336 cases.
* **Battles, riddles and the weather in the hybrid frame:** as in the
  pilot: the battle is the scene's first legacy 3D chunk (the 3D bridge),
  over the walls with their depth, the snow's or rain's front pass over it,
  the enemy colour as before; a boss battle runs inside the labyrinth's
  frame (what the boss leads to afterwards can be a mode of its own: Memory
  Taur's win starts Memory Salmonman's BossBattleArea). A riddle draws
  nothing in 3D, all of it is its 2D top layer after the minimap; under rain
  or snow the front pass before it stays in the scene's chunk. Nothing of
  the legacy look is lost.
* **Frame rate** (normal runs, windowed, "Slot 1"; median of the walk or
  battle frames, legacy (`--legacy=dungeons`) → scene; after the fix,
  before the weather change below):

  | Route | Capped | Uncapped |
  |---|---|---|
  | Ice Cavern--Frozen Field, walking in the snow (115 cells) | 41 → 42 | 41 → 41 |
  | Ice Cavern--Frozen Field, a battle | 35 → 39 | 37 → 39 |
  | Empyrian Temple--Light (169 cells) | 60 → 60 | 766 → 696 |
  | Silent Ruin--The Great Ruins (25 objects) | 60 → 60 | 727 → 633 |
  | Temple of Aegis--Base Level (carpets) | 60 → 60 | 1,110 → 1,047 |

  The snow floor is bound by the weather in GDScript in both paths. The
  scene is 6–13 % slower uncapped on the others: the per-frame GDScript of
  the objects' quads and batches (7.7).
* **Load time** of the largest floor (Empyrian Temple--Light): the legacy
  path parses the `.map` file in 3.6 ms and compiles the display list in
  1.6 ms. The scene path loads the floor's scene twice, about 80 ms each
  (the text `.tscn` and its layout of 169 cell sub-resources; step A's
  MapLoader frees its instance, so the PackedScene leaves the cache before
  `create_scene` loads it again), and the first frame builds the walls in
  about 20 ms (the materials' shader variants; 1.6 ms once they exist).
  About 180 ms instead of 5 ms, during the black loading screen; Silent
  Ruin 20 ms per load, Frozen Field 8 ms. Keeping the PackedScene from step
  A to step B would halve it; a binary layout or packed cell arrays would
  cut the rest.
* **The weather's cost** (deliverable 7 of the rollout, without decision
  6): `WeatherSystem.place_particles` does `drawParticle`'s arithmetic for
  all particles of a pass at once (the per-pass values once, one vertex
  array, texture coordinates and colours filled natively; the copy of the
  growing arrays per particle is gone), `DungeonWeather` builds the quads'
  index array once. Every vertex, colour and random number is the same:
  the 222 dungeon and weather cases are identical before and after (2,920
  shots, logs). Back pass 11.0 → 8.8 ms per frame, front pass 0.8 → 0.6 ms; Forest
  Path 33 → 36 FPS (capped and uncapped), Ice Cavern--Frozen Field 41 →
  47–48. The rest is the view test of all 10,000 particles in GDScript and
  the simulation (`WeatherSystem.update`, ≈10 ms): GPU particles need
  decision 6.
* **Content quirks found** (kept, not fixed):
  * Silent Ruin's door at node 29 leads to `-mark12`, which main.bank
    lacks: using it drops the game to the title screen ("unknown place").
  * Three Great Mine levers name objects that do not exist: Great Deep's
    lever 189 names `The_Great_Mine--Mine_Core…` (the floor is "The Mine
    Core"), so it opens neither the Mine Core's door 9 nor flips its lever
    (the Mine Core's own lever opens that door); Mine Shaft's lever 29 names
    a Tunnel lever 189 and the Mine Core's lever 189 a Mine Shaft lever 28,
    neither of which exists.
  * Silent Ruin's riddle at node 86 (RubicsPuzzle19) uses the 4×4 tile set;
    the magic square check knows only 3×3 and 5×5, so any key solves it
    (the Java too).
  * main.bank's Fire Cavern--First Floor places have no `.map` file; nothing
    leads there.
  * Ten hinder doors lead to `_` (Pensara Prison's side cells, Menthu's
    Lair, Forest Path's): locked, they lead nowhere.
  * With `--mute`, a boss win that keeps its battle music
    (`BattleManager.dontFadeBattleMusic`) calls `overwriteStarterMusic` on a
    labyrinth without a music player: a script error (Memory Taur's case),
    no visible effect. A floor with "No Music" would do the same unmuted
    (the Java would throw there too).

### 7.9 Closing phase 2 (done on 2026-11-06)

Removing the legacy dungeon path deletes or changes (line counts as of the
rollout, including doc comments):

| Part | Lines | Still used by |
|---|---|---|
| MapLoader's `.map` parsing: `parseFile` 6, `executeCommand` 124, `addSettings` 11, `addTexture` 3, `InsertNodes` 13, `sort` 9, the key maps 31 | 197 | the converter (`map_to_scene.gd`'s MapReader reads every value through it), `verify_dungeons.gd`, `--legacy=dungeons`. Load's saved floor maps are built from the scenes (`MapLoader._init`). `AbstractMapLoader` stays (the other loaders) |
| The shapes mapEnd's sort chooses: `LabyrinthNode.setFloor` 5, `addCarpetFloor` 25, `setWalls` 7; `Horizontal`'s setters 22; `PillarWalls` 98 | 157 | only the parse (the layout stores the results); `Horizontal` stays as data (the scene gives nodes their carpet), `PillarWalls.node` is set by `load_into` |
| `Labyrinth.init3D` | 24 | `--legacy=dungeons` |
| Display lists: `Graphics.glGenLists`/`glNewList`/`glEndList`/`glCallList`/`glDeleteLists` and the Java wrappers (`generateList`, `compileDrawList`, `endList`, `callList`) 36, `DisplayList` 60, the eye-space bookkeeping 12; `ImageHandler.generateDrawList` 2 | 110 | `--legacy=dungeons`, `verify_dungeons.gd --meshes`; nothing else compiles a list |
| `LabyrinthRenderer.draw` 26, `renderSky` 22 | 48 | `--legacy=dungeons`, `--meshes`; `addLight`, `setMaterial`, `addFog`, `setLight`, `init` stay: `init_scene_3d` sets the GL state the battle still reads |
| `LabyrinthNode.draw` 17, `drawRoof` 3, `drawFloors` 5, `drawWall` 4; `Horizontal.draw` 30 | 59 | `--legacy=dungeons`; `drawOneWall` (34) and `drawOneFloor` (2) stay: hinder doors and floor buttons draw through them (`DungeonQuads`) |
| `Graph.drawInventory` 7; `draw` of Inventory 13, HinderDoor 10, FloorButton 9, Boss 5, Save 9, Door 7 | 60 | `--legacy=dungeons`; `Inventory._drawQuad` (69) stays (`place_view`) |
| `Labyrinth.draw`'s legacy branches | ~8 | `--legacy=dungeons` |
| `WeatherSystem.loop`, `loopBackwards` and the back pass of `draw` | ~25 of 47 | `--legacy=dungeons`; `draw`'s front pass and `WeatherParticle.drawParticle` (72) stay: the front pass over a battle or riddle |
| `SaveSystem.draw` 21, `loop` 3, `loopBackwards` 3; `SaveParticle.drawParticle` 18 | 45 | `--legacy=dungeons` |
| `--legacy=dungeons` and `dungeon_drawing` (`MapLoader.dungeon_scene_for`, `Labyrinth.create_scene`) and the parity cases' legacy runs | ~5 | `Main.is_legacy` stays for later phases |
| `tools/import/verify_dungeons.gd` | 325 | needs the parse and the `.map` files |
| the 80 `.map` files (decision 5) | 7,328 (325 KB) | the converter (`map_to_scene.gd`, 715 lines), the data check, `--legacy=dungeons`. COTZ-013 edited three of them: a content change today is a `.map` edit and a conversion |

Battles read the GL fog and light state (`init_scene_3d` sets it as
`init3D` did) until phase 4.

What keeps the exit criteria of 7.6 from being met:

* "All 80 floors load from scenes": met.
* "The dungeon AutoPlay scripts (`newgame_to_forest`, `battle`, `boss`)
  pass": met; `newgame_to_forest` and `battle` are identical legacy vs.
  scene, `boss` (a village's boss battle area) never shows a floor.
* "`src/labyrinth` contains no GL calls": not met. About 300 GL-style calls
  remain in `src/labyrinth`, `src/weather` and the save point's particles:
  the minimap (`MapRenderer`, `LabyrinthMap`: phase 3), the 2D overlays
  (mission, dialogs, the top layer, the fade), `init_scene_3d`'s GL state
  for the battle, the `place_*` twins (texture binds, blend and alpha state,
  lighting: they keep the legacy GL state for whatever draws after them),
  `Inventory._drawQuad`, `drawOneWall` and `drawOneFloor` (emitted into
  `DungeonQuads`), and the whole `--legacy=dungeons` path.
* The weather and the save points are still the legacy simulation drawn as
  quads (`DungeonWeather`): GPU particles need decision 6. The Views
  (`AnimatedSprite3D`) only mirror at run time; real Sprite3D objects and a
  moving camera are step C (7.6), which gives up exact parity.
* Delete the `.map` files: decision 5 is open.
* Parity at tolerance 0 is not reached everywhere (the 1/255 of 7.8); closing
  needs that tolerance accepted, or the renderer stage found.

*As built (2026-11-06):* decision 5 is decided (delete the text files)
and the 1/255 of 7.8 accepted: with the legacy path gone there is nothing
to compare it with. Everything in the table is removed, and:

* `MapLoader` keeps `addTexture` (`load_into` calls it) and the constants;
  a floor without a scene stays empty with one error, as a missing file
  left it. `DungeonScene.path_for` resolves the floor's scene by its `.map`
  name in `file_index.txt`, without regard to case (6.9).
* `PillarWalls` is deleted (`PillarWalls.node`, which `load_into` set, is
  read by nothing but the parse; the data check compared it), and
  `MenuMapLoader` (no caller; it parsed `.map` files).
* With `--legacy=dungeon_particles` (6.12) gone, `WeatherSystem` and
  `SaveSystem` build no particles and `place_particles` returns the GPU
  state; `WeatherParticle.drawParticle`, `SaveParticle.drawParticle` and
  `place_quad`, `DungeonWeather.show_pass` and its meshes go too (the front
  pass over a battle is the GPU pass, `show_weather_over`); `set_quads`
  stays (the objects' batches).
* The display lists go with `Graphics`' eye-space bookkeeping
  (`DisplayList`, `_list_eye`).
* The debug console reads the floors from the scenes (the floor list, save
  points, bosses, the cells' links); `boss` puts the party on the boss's
  neighbour with the lowest address, which for all six bosses is the one
  the first `dir` line of the `.map` file gave.
* A prototype look's camera set `DungeonWeather.eye`, which only the
  legacy quads used; the line is removed with them.

Not in the table and still there: `init_scene_3d`'s GL state (the battles
read it), the minimap (the 3D bridge, 8.4), `drawOneWall` and
`drawOneFloor` (`DungeonQuads`), `Inventory._drawQuad` (`place_view`).

## 8. Phase 3: shared UI and transitions

Villages, dungeons, cutscenes and stores all draw the same overlays through
legacy code. Converting them once removes most of the remaining `draw(g)`
from phases 1–2.

1. **Theme.**
   * `resources/theme/game_theme.tres` uses the game's two fonts
     (`res/Main/font.ttf`, `boldfont.ttf`) at the even sizes 20–50 that
     `setFontSize` allows. StyleBoxTextures come from the menu pieces
     (`res/Menu/Pieces/*.png`) and the dialog papers.
   * Expect to tune baselines and widths: the legacy text code positions by
     baseline and measures JOGL-style ink bounds (`Graphics.getStringWidth`).
   * This is also where the UI items in `TODO.md` get fixed (the papyrus
     font, text running out of the paper, a vertical Yes/No).
   * *Pilot (8.1):* the theme has the fonts, a size per role and the papers;
     nothing is restyled. No baseline tuning was needed: a text node drawn
     by its baseline with the legacy call (`BaselineLabel`) is exact. The
     `TODO.md` items are look changes, open (13, decision 8).
2. **Dialog** (`villages/utils/Dialog.gd`, 381 lines, a singleton used by
   villages, dungeons, cutscenes and stores) → `ui/Dialog.tscn`.
   * It is a Control that draws the state of the legacy `Dialog`/
     `DialogSequence`: name, two lines, question cursor, gift line.
   * Then `SignBox.tscn` and the card info popup (`DeckPage.drawCardInfo`).
   * The emotion bubbles become children of `ActorView`, with an absolute
     `z_index` above `Overhead` and `Effects` (the original draws them on
     top of roofs). *Rollout (8.3):* UI nodes that draw the legacy quad; in
     `World` a cutscene zoom rounds them differently.
3. **Fades** → `Transition` layer: a ColorRect, or a TextureRect for
   `setFadeImage(WHITE | image)`.
   * First, render only: draw `fadeValue` from the legacy `Fadeable`, so the
     exit timing does not change.
   * Later (after the time-base decision), a Tween whose `finished` signal
     ends the mode's exit.
4. **HUD pieces:** dungeon mission display, minimap frame, "Paused" and
   "game pad lost" (`GameCore.testDraw`). *Rollout (8.3):* all but the
   minimap, which stays the 3D bridge's batches.

**Exit:** villages, dungeons and cutscenes have no `draw(g)` left except
battles and riddles.

### 8.1 Pilot results (the dialog family and the fade)

Done as `docs/phase3_prompt.md` asked: the Theme, and step B for the dialog
box (the legacy `Dialog`: speeches on both papers, questions and the hand,
the input question, a shown image, gift lines), the message box
(`Dialog.drawMessages`: signs, loot, gift lines without a speaker), the card
info popup (`DeckPage.drawCardInfo`) and the fade (`GameMode.draw`'s and a
cutscene's own). Conventions: docs/ARCHITECTURE.md section 12; the procedure
for the next overlays: docs/CONVERTING_UI.md.

* **Baseline** (on 55499bc7): `tools/check.sh` 0 failed; goldens of all 362
  cases and `bridge_test` (`p3golden`, 12 minutes with 8 jobs: the GPU
  particles made recording five times faster); the cases that show dialogs
  (`story_*`, `dungeon_use_*`, `dungeon_trigger_*`, `stores`, `boss`)
  recorded again: identical (1,793 shots, logs too).
* **Facts found** (deliverable 1; where they add to or differ from the
  prompt):
  * The order around the dialog, mode by mode, is as the prompt lists it,
    with these additions. Village: the card info drawn under a message is a
    loot's or a sign's card (`Sign` content). Cutscenes: `draw_scene` calls
    the village's `drawOverlays(g, null)` (no emotions, the village's dialog
    only while it talks, which no cutscene does), the timeline then draws its
    actors' emotions, `drawTop`'s images, the dialog (after
    `loadIdentity`: the zoom applies to the images before it, not to the
    dialog), its own fade (not in the two translucent image modes), the text,
    the scroll text and the translucent-over-actor image; `VillageStory.draw`
    then draws the mode's fade last. Labyrinth and BossBattleArea: their
    `card` is never set (nothing calls `drawCard(c)`, in the Java either), so
    the card info after their dialog never shows; the card a chest gives is
    the dialog's gift (`Dialog.drawGift`). Stores: after `drawStandard`'s
    dialog come the keeper, the menu strips and `draw3D` (menus, the confirm
    dims and boxes, the card store's card info at y −23, the Inn's prize
    message with its card, tutorials). World map: the dialog after the node's
    name plate, then the fade. A riddle draws no dialog.
  * The mode fade is the last drawing of every mode that has one (Village,
    VillageStory, Labyrinth, Landscape, AirLandscape, the stores, the boss
    areas, the menu, the title and game over; not BattleManager, Cheater,
    BattleTest and the riddles, which have none): only `GameCore.testDraw`'s
    "Paused" and "game pad lost" come after it (a fade of 0.5 and text). The
    story texts and images are drawn after the cutscene's own fade, before
    the mode's.
  * Fades: `FADE_TO_WHITE` comes from cutscenes (`setfadeimage`, "Getting the
    Crystal of Levitation", "Elder of Dellna Saves the Day"); `FADE_TO_IMAGE`
    only from `Menthu1.kill` and `Menthu2.kill` (`res/test.png`, Menthu on his
    knees), which no case reaches; a fade-in that completes sets black again.
    The quad takes `setFadeColor`'s colour (a cutscene's tint) and is drawn
    with the frame's 2D state: an alpha test drops it while it is nearly
    transparent. `fadeOldSchoolColor(White)` (the tutorial's dim, an enemy's
    red flash) and `dim` (the menu hand) are no mode fades.
  * State changed while drawing: the shown image's alpha (and the
    `isFinished()` it calls at 0, which moves the dialog on), `questionNumer`,
    `alternatives`, `input` and `xChoice = -1` of the input question; the
    GL and text state (drawString's `setColor(color)`, `startText`'s alpha,
    the font sizes, drawImage's bound texture). `DialogSequence`, `MenuHand`
    (not used by the dialog, which draws its hand image itself) and
    `drawCardInfo` change nothing else.
  * Text: every converted text is left aligned at a fixed baseline (no
    `calcAlignCenter`, `getStringWidth` or `drawMultiString` of a measured
    width); `drawString` draws at alpha 1, `drawMultiString` at `startText`'s
    alpha, the current mode's fade value: a store's lines fade with it, the
    speaker's name does not. The dialog sets black for speeches and messages;
    questions, the input question and the card info take the current text
    colour; the bold font is whatever was set last.
  * The layers share the canvas: at 1280 x 720 and 1440 x 1080 (letterboxed)
    the papers and images are identical legacy vs. node; text was rasterized
    at the window's scale by the nodes (Godot's oversampling for Controls:
    sharper, up to 107/255 on 1 % of a frame), at 1 by the legacy; with
    `BaselineLabel.oversampling` 1 it differs by 1/255 on 3–23 pixels a shot
    (the transform's rounding). `copyFrame` and AutoPlay's shots read the
    main viewport: every layer, as the frame before rendered it.
  * A dialog never shows with a visible story, cover-all or translucent image
    in the 80 stories that ran headless with a slow CROSS (the timeline waits
    for input at a dialog); it shows under a cutscene's own fade only while
    "Vincent Tries to Cool Down the War" (80 frames) and "Menthu is
    Disappointed" (5) fade in.
* **Coverage.** Nine new cases (`dialog_*`, 141 shots), recorded twice on
  unconverted code: identical. A probe copy with prints in the draws and in
  AutoPlay's `shot`, run headless over every case, gave what each shot
  shows; the new cases add what none showed: Math in Dellna (his name, a
  question with the hand moved, the shown image fading in and out, the input
  question, a gift line with its card), The Prison Cell (a loot's card, Kin
  answering on the second paper, both papers), a sign, the world map's "We
  can't enter now!", a trigger door's dialog while the floor fades in and its
  question with the hand moved, a store's dialog through its fade-in and
  fade-out, the card info on the menu's deck page and over the card store's
  menus, a cutscene's dialog under its own fade. The existing cases already
  show the dialog in every mode that draws one (boss areas, stores, the
  labyrinth's villagers, chests, missions and riddles), whispers (cutscenes,
  labyrinth, boss areas), both papers in cutscenes and labyrinths, the mode
  fade in every mode, white fades and a dialog during a mode's fade.
  Not covered: an image fade (`FADE_TO_IMAGE`; the Fade node's TextureRect
  with a tint, as the dialog's shown image, which is covered), "game pad
  lost" (no pad in seeded runs).
* **Built** (deliverables 2–4): the Theme; `BaselineLabel`; `Dialog`,
  `SignBox`, `CardInfo` (UI layer) and `Fade` (Transition) scenes; the twins
  in `Dialog`, `DeckPage.show_card_info`, `AbstractCard.place_card`,
  `Graphics.show_fade`; `Graphics.show_ui` / `GLBackend.show_ui` (a node's
  slot in the frame's 2D order, the legacy 2D after it on its layer);
  `--legacy=dialog`, `--legacy=fades`. Moved besides the mode fade: the
  cutscene's own fade (its texts are drawn over it, on Transition). Kept
  legacy: the riddle's fade, "Paused" and "game pad lost".
* **Parity** (all from one snapshot of the final code, tolerance 0; the 370
  cases and `bridge_test`, 6,999 shots, of which 432 in 70 cases show a node
  of the dialog family and 901 in 302 cases a fade, by the probe of the
  first 368 cases; the node run is the "" side of every pair):
  * golden vs. the nodes (`""`): 6,999 of 6,999 shots identical, all logs
    identical, the same script errors in every case (2,089, the content
    quirks of 6.8 and 7.8);
  * `ab "--legacy=dialog" ""`, on every case: 6,999 of 6,999;
  * `ab "--legacy=fades" ""`, on every case: 6,999 of 6,999;
  * `ab "--legacy=dialog,fades" ""`, on every case: 6,999 of 6,999; and the
    run with both flags equals the golden (6,999 of 6,999: the legacy paths
    and GLBackend's frame without nodes are unchanged).
  * No tolerance was needed: the nodes draw with the legacy calls
    (`draw_string`, textured rects of the same textures, GLBackend's own
    canvas materials), in the legacy order. The first parity run of the
    pilot case (Math) was already identical.
  * The bridge test passes (identical, "BridgeTest: freed" in the log).
* **Frame rate** (normal runs: no `--seed`, windowed, one at a time; AutoPlay's
  `fps=` every 0.5 s for 10 s while the dialog is shown, legacy → node):

  | Where | Capped | Uncapped |
  |---|---|---|
  | "Vincent Tries to Cool Down the War", its first dialog | 60 → 60 | 1,990–2,110 → 2,070–2,210 |
  | Central Pass--West Part, the trigger door's dialog | 60 → 60 | 960–1,040 → 920–1,010 |
  | Dellna, Math's first line | 60 → 60 | 1,400–1,640 → 1,420–1,790 |

  The same within the noise. One uncapped node run of the cutscene fell to
  145 FPS for its last 5 s and did not again in three repetitions.

### 8.2 The rollout (prepared; done in 8.3)

The legacy overlays left in villages, labyrinths and cutscenes, with their
place in each mode's frame and what each needs (in the order of the frames):

| Overlay | Where in the frame | What blocks it |
|---|---|---|
| Emotion bubbles (`Sprite.drawEmotions`, `Actor.drawEmotion`) | Village: first in `drawOverlays`, before the dialog; cutscene: the actors' after the scene, before `drawTop`'s images | Nothing in the order: they are the first legacy 2D after the scene, so they can be children of their `ActorView` in `World` (z above `Overhead` and `Effects`, item 2 above) or UI nodes. Keep the state their drawing changes (2.4, the bubble positions of `Village.update_draw_state`), the cutscene zoom's transform |
| Mission display (`Mission.draw`) | Labyrinth: the first 2D, after the minimap, before the dialog | Nothing: a UI node before the dialog's slot; its `pushState`/`hide`/`popState` stay legacy |
| Minimap (`MapRenderer`, 3D without depth test, in the scene's chunk) | Labyrinth: after the weather and a battle's 3D, before the 2D | It is 3D (a tilted disk and arrow). The plan 7.5's 3D node on the rig puts it where its batches are today; plan 7.8's 1/255 comes from those batches (below), so the node has to be checked against it. As a UI node it would need its perspective drawn in 2D |
| A battle's and a riddle's top layer | Labyrinth, boss areas: after the dialog | Phase 4 (battles, mini-games) |
| Tutorials' top layer (`Tutorial.drawTopLayer`, the trigger door's, the stores') | Labyrinth: after the battle's top layer, before the fade; stores: in `draw3D` | Its coloured text (`ColorTextLoader`, the `.tut` word colours: BBCode, 9.2) and its dim (`fadeOldSchoolColor`) |
| Cover-all, story and village images (`ImageSettings.draw`, `drawTextBack`) | Cutscene: `drawTop`, before the dialog, under the zoom's modelview | The zoom (the timeline scales the modelview at the start of `draw`; the images are drawn with it); the scroll modes; then UI nodes before the dialog's slot |
| Story texts (`Text.draw`), scroll texts (`ScrollableTexts`, the credits) | Cutscene: after the cutscene's fade (over it) | Their own fades (`Text` is a `Fadeable` stepped per draw), the font the credits leave set (each line's `setFontSize(size, bold)`; *4.2:* no line of the ending is bold); nodes on Transition after the fade's slot |
| Translucent-over-actor image | Cutscene: last of `drawTop`, over the dialog and the texts | As the images; on Transition after the texts |
| "Paused", "game pad lost" (`GameCore.testDraw`) | After the mode, over its fade | The pad overlay needs a dev flag to be covered (seeded runs read no pad); its menu is a `MenuNode` (9.2) |
| Menu pages (`MainMenu`, `AbstractPage.draw3D` per page; `LabyrinthMap.draw`) | The menu mode | Phase 4.2 (`MenuNode` lists, the help and tutorial texts, the automap) |
| The riddle's fade | Labyrinth, inside the riddle's top layer | Phase 4 (the riddle's backdrop) |

**The minimap and plan 7.8's 1/255.** Drawn without the minimap (both paths),
`dungeon_use_ice_button` and the Silent Ruin tour are identical legacy vs.
scene (24 of 24 shots); with it, 15 differ by 1/255, also the Silent Ruin
shots that 7.8 attributed to the alpha-textured walls (their differing
pixels lie on walls far from the minimap). So the 1/255 comes from the
minimap's legacy batches in the scene's 3D world (the 3D bridge), not from
the walls or the weather: a minimap that is a node replaces exactly the
drawing that causes it, but where and how the node is drawn decides whether
the 1/255 goes (a node in the same world, sorted after the walls as the
batches are, may keep it).

**What keeps the exit from being met after the rollout** ("villages,
dungeons and cutscenes have no `draw(g)` left except battles and riddles"):

* The modes still have `draw(g)`: the Organizer drives every mode through
  it, and step B's twins run there (where the legacy state changes happened).
  Only a `Game` autoload (9.3) and `_process` (phase 5) remove it.
* The `--legacy=` paths (`villages`, `dungeons`, `dialog`, `fades`, …) draw
  through `Graphics` until each phase closes (6.9, 7.9).
* Labyrinths: `init_scene_3d`'s GL state, which battles read, and the 3D
  bridge for a battle's drawing (battles are exempt, but the bridge is not
  battle code); the frame's structure (`GLBackend.begin_frame`, chunks)
  until phase 5.
* The world map and the airship (`Landscape`, `AirLandscape`) are other
  modes (4.1), the menu (4.2) another; they are not in the exit's list but
  they draw the shared dialog and fade through the same twins.

### 8.3 Rollout results (the other overlays)

Done as `docs/phase3_rollout_prompt.md` asked: step B for the overlays that
villages, labyrinths and cutscenes still drew. Conventions: docs/ARCHITECTURE.md
section 12; the procedure: docs/CONVERTING_UI.md.

* **Baseline** (on 99cd1b64): `tools/check.sh` 0 failed; goldens of all 370
  cases and `bridge_test` (`r3golden`, 6,999 shots, 13 minutes with 8 jobs;
  2,089 script errors, the pilot's count); the pilot's check
  (`--legacy=dialog,fades` vs. the golden): 6,999 of 6,999 shots identical,
  all 371 logs identical.
* **Facts found** (deliverable 1; where they add to or differ from 8.2):
  * Emotion bubbles. Only a cutscene's timeline sets them
    (`Sprite.setEmotion`); no case, and no sequence the cases run, leaves one
    on a village sprite, so no case's village frame draws one (the console's
    `emotion` covers that path). A village draws its sprites'
    bubbles first in `drawOverlays`, in the sprite map's order (party members,
    villagers, animated objects: not the y-sort); a cutscene draws every
    actor's bubble after `draw_scene` (also a hidden actor's, at its last
    position), before `drawTop`. Both come first among the frame's legacy 2D
    (the village's dialog in a cutscene is never drawn), so a node in `World`
    would keep the order (over the actors, roofs, treetops, the night layer
    and the particles, under every overlay) with a layer of its own after
    `Effects` (not `ActorView` children: the order is the sprite map's, and a
    hidden actor's bubble is drawn). Under a cutscene zoom the bubbles are
    drawn with the scaled modelview (253 of the 604 shots that show one, zoom
    1.33 to 2.0). There a node in `World`, zoomed by the village camera,
    differed by up to 2/255 on 1–67 pixels in 36 of those shots (the camera's
    transform rounds the corners differently from the legacy CPU transform),
    and a UI node with the modelview as its Node2D transform in 34: the
    bubbles are UI nodes that draw the legacy quad (its corners transformed
    as `_emit2D` does). Their drawing changes the shake counter (`counter`,
    `emotionSpeed`, `currentX`) and binds the image; the bubble positions
    are set where the sprite is placed (`place_sprite`, phase 1).
  * Mission display. Drawn after `set2DNow`, first in the labyrinth's 2D,
    every frame (also in battles and riddles), before the dialog. Each
    subclass's `draw` steps the slide (`Hideable.update`: per drawn frame,
    while the minimap's `update` is per update) and reads the Database; the
    time mission counts its clock there (`Values.INTERVAL` per drawn frame)
    and, at 0, writes four statuses and leaves the floor ("Time's up!",
    shown while the floor fades out). `pushState`/`hide`/`popState` are
    called by `Labyrinth.push`/`pop` (dialogs), not while drawing. Text:
    `startText()` (alpha = the mode's fade value), size 40, white; the x
    moves with the slide (`int(800 + xtrans × 300)`, the bombs' `700 + ×
    350`). The "Slot 1" save's prison clock starts at 0:49, not 2:30.
  * "Paused", "game pad lost". After the mode's draw and its fade, in
    `GameCore.testDraw`; their dim is `fadeOldSchool(0.5)` (the fade mode's
    image: black, white or Menthu's image). The game goes on under "Paused"
    (only `Time` checks it). "Game pad lost" reads its menu's buttons inside
    the draw, between its texts and its menu, but every mode reads the
    directions and CROSS in its `update` first (the village walks with them,
    a cutscene drops them), so its menu moves only when the mode did not take
    the press: in a labyrinth while the player steps. A cutscene takes START
    itself (`VillageStory.checkGameInput`: it ends the story), so a cutscene
    is paused only by a START while it loads. Both as in the Java.
  * Cutscene images. `drawTop` draws the cover-all, story and village images
    under the zoom's modelview (it scales at the start of `draw`; nothing
    resets it before), a story image's text back after `loadIdentity`, then
    the dialog (after `loadIdentity`); the translucent image over the actors
    after the texts, under the modelview only when no dialog reset it. The
    probe: every mode shown, the scroll down and right (a story image at
    size 2), the text back, the translucent image under a zoom (with a
    dialog). Drawing changes: the image binds, the text back's
    `loadIdentity`; the scroll and the zoom's `offsetx` step in `update`.
  * Texts. `Text.draw`: `startText(alpha, colour, size)` (40 or 50; whisper
    −6: no sequence whispers; black only in "Ending - Part 2.x"),
    `drawMultiCenteredText` (the advance width, `J.round` of half) for each
    line; it changes the font size, the text colour and alpha and
    `setColor(color)`. The timeline steps its own and the text's fade in
    `update` and in `draw` (the Java does the same: not a port bug).
    `ScrollableTexts.draw` draws every line from 50 px above the screen on
    (also those far below it), each with `setFontSize(size, bold)`: the bold
    font stays set; the parser never sets a line's mode, so all credits are
    left aligned.
  * Tutorials. `Tutorial.drawTopLayer` draws the dim (`fadeOldSchoolColor`:
    the black fade image at 0.5), the paper, the title (size 34, centred,
    alpha 1), then `Row.drawRows` (size 26: each word black, a coloured word
    over a black shadow 1 px off, alpha 1 after the first word's
    `setTextColorAndApply`; the next word after the JOGL ink width + 7) and
    the icons (scaled images, in the colour `finishText` leaves). It is
    called by trigger doors (the labyrinth's top layer, after the dialog: a
    tutorial page stays drawn after walking away), battles, the weapon and
    card stores and the Church, and the menu's tutorial page. The Church's
    `HelpText` draws rows too (`Row.drawRows`, a store: phase 4.2).
  * Minimap. `MapRenderer.draw`: in 3D after the weather (and a battle's 3D),
    depth test and mask off; two disks (`gluDisk`, untextured, black at 0.5),
    the compass, the visited and seen cells (`LabyrinthMap.draw2` →
    `drawInSmallMap` → each inventory's `drawInMap`, which reads doors'
    states), the yellow arrow; its slide steps in `update`. It lands in the
    floor's world (the 3D bridge) except at a battle's start: the battle has
    drawn 2D, so the minimap is a SubViewport chunk of its own while it
    slides out (19 battles, 10 frames each; hidden by then for the rest of
    the battle).
* **Coverage** (deliverable 1). The probe (`tools/parity/probe.sh`, new,
  with `probe_report.py`) over every case: the minimap in 3,408 shots of 246
  cases, the mission display in 743 of 62 (every kind, done; sliding out
  for a dialog, hidden under it and shown again after it; no shot of the
  slide back in), cutscene images in 252 of 7, texts in 552 of 13,
  the credits in 123 of 1, emotions in 445 of 25 (all in cutscenes), a
  tutorial in 4 of 1 (a trigger door's first page); none showed "Paused",
  "game pad lost", an image fade or a village frame's bubble. Twelve new
  cases (226 shots; recorded from the committed code plus the scripts and
  the two dev hooks below, twice: identical): `emotions_village` (Pass to
  Zazo at night: a villager's and party members' bubbles, Kin's shaking, over
  treetops), `pause_village`, `pause_labyrinth` (also during the fade-in),
  `pause_story` (paused while the cutscene loads, over its image, text and
  fades), `pad_lost` (the menu moved during steps), `mission_time_up`,
  `tutorial_trigger` (seven pages), `tutorial_battle` (Forest Path with the
  "Start" save), `tutorial_store` (eight and four pages), `tutorial_menu`,
  `story_ending_part2` (the black size-50 texts), `image_fade_menthu1`
  (Menthu1's defeat by the console's `kill`: the floor fades out to
  res/test.png, the next mode fades in from it). Dev hooks: the debug
  console's `padlost` (`InputManagers.lost_simulated`) and `emotion`
  (`Sprite.setEmotion`). The old cases with the hooks: 6,999 of 6,999 shots
  and all logs identical to `r3golden`; the goldens are `r3gold1` (382 cases
  and `bridge_test`, 7,225 shots), `r3gold2` the new cases again.
* **Built** (deliverables 2–4; docs/ARCHITECTURE.md section 12): UI nodes
  `EmotionBubble` (on UI: the legacy quad through the modelview,
  `Graphics.screen_points`), `MissionDisplay` (UI), `Paused` and `PadLost`
  (Transition; their dims are Fade nodes, `Graphics.show_fade(0.5)`),
  `CutsceneImage` (UI; the translucent image over the actors on Transition:
  `show_ui` pools a scene per layer), `StoryText` and `ScrollText`
  (Transition), `Tutorial` (UI, wherever the top layer is drawn); theme
  roles `MissionLine`, `PausedTitle`, `PadLostTitle`, `PadLostLine`,
  `PadLostNote`, `TutorialTitle`, `TutorialWord` (and `Text<size>` for sizes
  that are data); `BaselineLabel.alignment` (centred and right-aligned text
  as `calcAlignCenter`/`calcAlignRight` place it) and its culling (it clears
  its Control's custom rect: a line whose baseline is off the screen, the
  credits' first and last lines, was culled with glyphs on the screen);
  `LabelList` (pooled lines). Twins in `Sprite`/`Actor`/`Village` and the
  timeline, the missions, `GameCore.testDraw` (with `MenuNode` and
  `MenuHand`), the timeline's `drawTop` and `ImageSettings`, `Text`,
  `ScrollableTexts`, `Tutorial`/`Row`/`Icon`. Flags `--legacy=emotions`,
  `mission`, `pause`, `story_images`, `story_texts`, `tutorials`. The
  minimap stays the 3D bridge's batches; its node is the dev flag
  `--minimap-node` (below).
* **Parity** (tolerance 0 everywhere; the final code, 382 cases and
  `bridge_test`, 7,225 shots; the node run is `r3fin`):
  * golden (`r3gold1`) vs. nodes: 7,225 of 7,225 shots identical, all 383
    logs identical, the same error lines in every log (2,091);
  * `--legacy=<overlay>` vs. nodes on the cases that show it (by the probe):
    emotions 1,293 of 1,293 shots (26 cases), mission 925 of 925 (63), pause
    18 of 18 (4), story images 1,831 of 1,831 (36 cutscene cases), story
    texts 1,831 of 1,831 (36), tutorials 42 of 42 (5);
  * every phase 3 flag (`--legacy=dialog,fades,emotions,mission,pause,
    story_images,story_texts,tutorials`) vs. nodes, and vs. the golden:
    7,225 of 7,225 shots and all 383 logs identical, both (the legacy paths
    and the frame without nodes are unchanged);
  * the bridge test passes (identical, "BridgeTest: freed" in its log).
  * On the way to it (each explained and fixed in the bridge code, not in
    legacy logic): the credits' and the ending's lines at the screen's top
    and bottom edges were missing (up to 255/255 on up to 1,309 pixels in
    70 shots: `BaselineLabel`'s culling, above); the emotion bubbles under a
    cutscene zoom differed by up to 2/255 on 1–67 pixels in 36 shots as nodes
    in `World` and in 34 as UI nodes with the modelview as a Node2D
    transform: they draw the legacy quad now (above).
* **The minimap and the 1/255.** A node draws the minimap's batches with the
  dev flag `--minimap-node` (`MapRenderer.show_map`: the legacy drawing runs
  with its 3D primitives kept, `Graphics.begin_capture_3d`, and each batch is
  a `MinimapPart` in the frame's 3D chunk and slot, `Graphics.show_node`). On
  the floor's frames it draws to the bit (all 3,408 shots that show the
  minimap identical to the golden), so it does not remove the 1/255 of 7.8:
  that comes from the drawing in the floor's world, which the node draws the
  same. But 41 battle shots after a floor's frames differ by 1/255 (`battle`
  4, `dungeon_battle_frozen_field` 7, `_frozen_forest` 7, `_pensara_forest`
  2, `dungeon_tunnel_battle` 8, `image_fade_menthu1` 13), on walls and
  ground far from the minimap. Experiments on `battle` and
  `dungeon_tunnel_battle`: nodes only in a battle's SubViewport and the
  legacy batches in the floor's world: identical; the reverse: different;
  the 3D bridge's pool instances created early (hidden), or holding the
  minimap's meshes hidden: different; the legacy batches drawn as well as
  the nodes on the floor's frames: the battle frames identical. So the
  bridge's pool instances that drew the minimap render a battle's batches
  1/255 apart from instances that did not (the renderer's per-instance
  state; the mechanism was not found, as 7.8's was not). Against the legacy
  dungeon path (`--legacy=dungeons`, which since P2 also draws the legacy
  dungeon particles: 281 of the 3,083 shots of 7.8's 231 cases differ more
  there) the 1/255 shots are 112 with the bridge's minimap, and the node adds
  `dungeon_tunnel_battle`'s 8. That fails the bar (7.8's shots, nothing
  more), so the bridge draws the minimap by default. A minimap node is worth
  trying again when battles leave the 3D bridge (phase 4.4). *Phase 4.4's
  rollout, part 1: the differing pixels were the floor's walls, whose tied
  surfaces Godot's sort reordered; with the walls drawn in a fixed order
  `--minimap-node` is identical to the node run on all 34 battle cases
  (1,992 shots; 9.4).*
* **Frame rate** (normal runs: no `--seed`, windowed, one at a time, the
  shipped saves (`APPDATA` a scratch folder); AutoPlay's `fps=` every 0.5 s
  for 10 s, legacy (`--legacy=emotions,mission,pause,story_images,
  story_texts,tutorials`) → nodes):

  | Where | Capped | Uncapped |
  |---|---|---|
  | "The Farl Story": a story image scrolling down with its text back, texts | 60 → 60 | 2,104–2,224 → 2,125–2,292 |
  | "Ending - Part 3": the credits | 60 → 60 | 587–631 → 1,260–1,323 |
  | The Sewers--North West, turning: the mission display (the minimap: the bridge in both) | 60 → 60 | 729–795 → 746–803 |
  | Pass to Zazo at night: four bubbles, one shaking | 60 → 60 | 1,780–1,918 → 1,779–1,902 |

  The credits run twice as fast: the legacy drew all 119 lines from 50 px
  above the screen on, glyph by glyph, every frame; the labels keep their
  glyphs and move. The rest is within the noise.
* **What stays legacy around the nodes.** Under the bubbles: nothing legacy
  (the village scene). Over them and the other UI nodes: the frame's later
  legacy 2D, moved to their layer (a cutscene's dialog is a node already;
  in a labyrinth a battle's or riddle's top layer over the mission display,
  in the stores their menus around the tutorial, in battles the result
  screens and legend under it). Under the mission display: the minimap (3D,
  the bridge) and a battle's 2D. Over everything: the mode's fade (a node)
  and "Paused"/"game pad lost" (nodes); the riddle's fade, the stores'
  dims and the battle's are legacy, inside their modes' drawing.
* **Not covered:** a whispered text (no sequence whispers); "Paused" over a
  cutscene by START (a cutscene ends on START; the case pauses while it
  loads); the mission display sliding back in after a dialog (shots show it
  shown, sliding out and hidden); "game pad lost" with a real pad; the
  Church's tutorials (`HelpText`'s rows stay legacy: phase 4.2; its
  `Tutorial` pages are the node, as in the stores).

### 8.4 Closing phase 3 (done on 2026-11-06)

Removing the legacy overlay paths deletes or changes (line counts as of the
rollout, including doc comments):

| Part | Lines | Still used by |
|---|---|---|
| `Dialog`'s drawing: the legacy branches of `_drawCurrent` (the shown image) 4, `drawInputQuestion` 21, `_drawDialog` 8, `drawMessages` 7, `_drawQuestion` 11; `_drawLines` 20; the `xs`/`ys`/`handX`/`handY` tables and their index constants 8 | 79 | `--legacy=dialog` only (the nodes hold the layout). `drawQuestion` with a title (20) has no caller at all (dead in the port) |
| `DeckPage.drawCardInfo`'s drawing | 23 of 26 | `--legacy=dialog` |
| The fades' legacy branches (`GameMode.draw`, `VillageStoryTimeLine.drawTop`) | 4 | `--legacy=fades`; `Graphics.fadeOldSchool` (11) stays: the stores' confirm dims, the battle's result screens, the riddle's fade |
| Emotions: `Sprite.drawEmotions` 8, `Actor.drawEmotion` 2, the legacy loops of `Village.drawOverlays` and the timeline's `draw` 6 | 16 | `--legacy=emotions` (the legacy village path that also drew them is removed: 6.9) |
| `Mission.show_line`'s legacy branch | 3 | `--legacy=mission` |
| `GameCore.testDraw`'s legacy branches ("Paused", "game pad lost", its menu) | 14 | `--legacy=pause`; `MenuNode.drawAllChildren` stays (every menu) |
| Cutscene images: `drawTop`'s legacy branches 12; `ImageSettings.draw` 3, `drawTextBack` 3 | 18 | `--legacy=story_images` (`ImageSettings.draw` was also called by the legacy village path, removed in 6.9) |
| Texts: `Text.draw`'s drawing 6, `ScrollableTexts.draw`'s 9, `ScrollableText.draw` 13 | 28 | `--legacy=story_texts` |
| `Tutorial.drawTopLayer`'s drawing | 13 | `--legacy=tutorials`; `Row.draw`, `drawIcon`, `drawRows` (26) and `Icon.draw` (2) stay: the Church's `HelpText` (phase 4.2) |
| The flags (`Main.is_legacy` checks: dialog 7, fades 2, emotions 2, mission 1, pause 3, story_images 1, story_texts 2, tutorials 1) and the parity cases' legacy runs | ~19 | `Main.is_legacy` stays for later phases |

Not removable with phase 3: the minimap (`MapRenderer.draw` 32,
`drawBackground` 8, `LabyrinthMap.draw2` 24, `Node.drawInSmallMap` 18, the
inventories' `drawInMap`) is still drawn by the 3D bridge (8.3); the dev
path `--minimap-node` (`MapRenderer.show_map` 17, `MinimapPart` 39,
`Graphics.begin_capture_3d`/`end_capture_3d`/`_capture_triangles` 27) only
redraws its batches.

The Graphics text API after that is used by (calls outside `src/graphics`):
the battle (`drawMultiString` 20, `drawWithShadow` 21, `drawValueWithShadow`
2, `startText`/`finishText` 4 each, `drawMultiCenteredText` 2,
`setTextColorAndApply` 4), the menu pages (`drawString` 62,
`drawMultiString` 7, `startText`/`finishText` 6, `setTextColor` 12,
`setTextColorAndApply` 8, `calcAlignRight`, `getStringWidth` 2,
`drawStringRightWithReg` 2, `drawStringSetSize` 2, `drawSingleCenteredText`),
the stores (`drawString` 27, `drawStringSetSize` 2, `calcAlignRight`,
`setTextColor`), the riddles (`drawString` 4, `drawMultiString` 3,
`startText` 5, `drawMultiCenteredText` 3, `setTextColor` 2), the equipment
pages (`drawStringRightAligned` 4, `setTextColor` 5), the menu's map page
(`LabyrinthMap`: `drawSingleCenteredText` 4, `setTextColor` 3), the world map
(`drawSingleCenteredText` 2; since 4.1 only its `--legacy` drawing, the name
plate's twin calls `startText`/`finishText`), the title (`drawWithShadow`); `MenuNode` (every
menu: `drawString`), the Church's `HelpText` (`Row`). With the legacy paths
gone, villages, labyrinths and cutscenes call none of it (the twins read the
text state: `startText`, `finishText`, `setFontSize`, `setTextColor`,
`text_color`, `text_alpha`, `font_bold`, which the nodes' look depends on
while the rest of the frame is legacy).

What keeps the exit ("villages, dungeons and cutscenes have no `draw(g)` left
except battles and riddles") from being met after the rollout:

* The modes still have `draw(g)`: the Organizer drives every mode through
  it, and the twins run there (where the legacy state changes happen: the
  shake, the mission's slide and clock, the fades, the pad-lost input). Only
  a `Game` autoload (9.3) and `_process` (phase 5) remove it.
* The `--legacy=` paths of phases 1–3 draw through `Graphics` until each
  phase closes (6.9, 7.9, the table above).
* The minimap is drawn by the legacy `MapRenderer` through the 3D bridge
  (8.3): a node in the floor's world changes the battles drawn after it by
  1/255; with the battles out of the bridge (phase 4.4) a minimap node (one
  that builds its disks, compass, cells and arrow from the state, with the
  legacy CPU vertex math for parity) can be checked again. *Done (closing
  phase 4.4, 2026-11-22, 9.4):* `--minimap-node` on every case was identical
  to the baseline, so `Labyrinth.draw` calls `MapRenderer.show_map` (the
  legacy drawing captured, a `MinimapPart` per batch in its slot) and the
  flag is gone. A minimap built from the state is later work (step C or
  phase 5).
* Labyrinths: `init_scene_3d`'s GL state, which battles read, the 3D bridge
  for a battle's drawing, the frame's structure (`GLBackend.begin_frame`,
  chunks) until phase 5 (8.2).
* The world map, the airship, the stores' menus and the menu pages are other
  modes (4.1, 4.2); they draw the shared dialog, fade, card info and
  tutorials through the same twins.

*As built (2026-11-06):* everything in the table is removed. `Dialog.draw`'s
branch to the private overload that drew the lines (`_drawLines`) had no
caller (every call passes nothing or a bool), nor had the public
`drawQuestion`: both are gone with the layout tables. `GameCore` keeps
`--legacy=menu_list` for the game pad lost menu (phase 4.2). The minimap
stays the 3D bridge's (above; its node is the default since closing phase
4.4, 9.4); the stores', riddles' and battles' overlays are phase 4's.

## 9. Phase 4: remaining modes

Each one follows the same A/B/C steps. They are independent of each other,
so the order can follow interest. The suggested order goes from cheapest to
most entangled.

### 9.1 World map and airship

* The world map uses `DoubleBackground` like the villages: 256 px tiles in
  `res/Landscape/<W>/<W>folder/`, a `top/top.info` layer and night variants.
  Reuse the village converter for the background and top layer.
* Roads (`road …` + `co x y` points in `maps/Landscape/*.map`) become
  `Path2D` children and nodes become `Marker2D` with exported kind and name;
  both converters are mechanical.
* Keep the 7-points-per-segment walking (`Road.gd:61-86`) and the
  visited/closed state from `Visited`/`Database`.
* The airship (`AirShip.gd`: velocity per update, wraps at the screen
  edges) needs the time-base decision. *Found in 4.1:* only for step C;
  views that mirror its position (step B) do not.

**Results (phase 4.1, `docs/phase4_1_prompt.md`; conventions in
docs/ARCHITECTURE.md section 13).** Steps A and B for the world map (West,
East, North) and the airship (land1, land2); the legacy objects keep the
state, the input and the timing.

* **Baseline** (on 8e1bc65c): `tools/check.sh` 0 failed; goldens of the 382
  cases and `bridge_test` (`g41base`, 7,225 shots, 2,091 error lines),
  identical to `r3gold1` shot for shot and log for log.
* **Facts** (deliverable 1), where they add to or differ from the prompt
  and this section:
  * Draw order (`Landscape.draw`, `AirLandscape.draw`) as listed, but the
    name plate's image (`Pieces/1.png`) is drawn every frame, also while
    walking, on a crossroad and on the airship away from a node; only the
    name depends on them. Where the order shows: the top layer over the
    player (West's `top/0.png` over Kin at Alares and Pass to Zazo,
    `top/1.png` at Forest of Reil--Deep Forest-mark0; East's `top/0.png` at
    Dorma's Forest) and over the dots and markers under it (roads 2 and 3
    and the Forest of Reil's marker on West); the player over its node's
    marker; the night layer over the whole map, top layer included, under
    the name plate; the plate over the airship near the top edge (the
    airship's y < 155 within x 361–662); the dialog over the plate; the fade
    over everything. No two roads have overlapping dots (checked on all
    three maps), so the order of `visitedRoads` (insertion order in the
    port, `HashMap` order in the Java) never shows.
  * State changes: `setColor(1)`, `setFontSize(30)`, every `drawImage`'s
    bind, `drawTop`'s `setAlphaFunc(0)` in every frame (the next frame and
    the next mode inherit it; the first frame after another mode keeps that
    mode's blending and alpha test), the name's `startText(1, 0)` and
    `finishText` (text colour black, alpha 1, the current colour back to
    white), `checkMenu`'s thumbnail (the frame before, with the scene).
  * Night: only `land::continue::forest_of_reil--deep_forest-mark0`
    (Forest Path's door 10) makes a world map night: West. Nothing reaches
    East or North at night; started there (`--start=land::continue::
    parasne`, dev) they draw no night layer and print an error every frame
    (`standardOvernight.png` does not exist). No landscape has a night
    background: night is the overlay only.
  * Data: the parser's `road<address>` statuses are never written (every
    road starts open); `road<map>-<address>` come from story triggers
    (`load trigger="road0-8"`), doors (`Door`, `IfDoor`) and saves: "Start"
    closes 13 roads, "Slot 1" none (its `road0-17 0` names a road that is
    commented out of `world0.map`). A closed road that the save lists as
    visited keeps its dots (`Landscape.init` adds `Visited`'s roads without
    the closed check; the Java too) and is not walked. A visited road
    visits both its nodes, so markers show for nodes the save's
    `visitedNodes` does not list ("Slot 1" lists 4 of West's 20, all 20
    show). East's road 12 joins two nodes no other road reaches
    (Fire Cavern--Inferno-mark2, Silent Ruin--The Great Ruins-mark0),
    reached only by leaving those labyrinths. The index: 37 names, none on
    two maps.
  * Airship: `land1.map` 28 nodes (zones west 14, east 12, north 2),
    `land2.map` 29 (Empyrian Temple--Hall of Wind, without the `land`
    prefix: landing there enters the labyrinth, not a world map node).
    "Slot 1" has the status `airship` 1, "Start" 0; nothing in the cases
    reaches 2 (`--status=airship:2`). The wrap: past the left or top edge the
    airship jumps to x 1079 or y 823; on the right it is out of sight until
    x 1042, at the bottom it shows at once (drawn at y − 50, 55 high); past
    the right edge it is out of sight from x 1042 until it wraps to x 0;
    past the bottom only from y 818 to 823. No crossroad nodes on the
    airship maps. SQUARE on a world map node that the airship map lacks (the
    seven crossroads, Inferno mark2, Silent Ruin) raises script errors and
    leaves the airship at (0, 0) (the Java: a NullPointerException;
    `tickets/triage.md` W1). Airship1..16 needed no SpriteFrames (the view
    adds the images it is shown).
  * The bridge as the prompt says; the airship's reference cycle kept every
    airship mode alive (fixed, below).
* **Coverage:** the probe over every case showed the world map in 36 shots
  of 12 cases (West and East by day, all of West visited but in two story
  exits), the airship in none (drawn only in `story_crystal_of_levitation`,
  between shots), no night, no North, no closed road but two hidden ones.
  Ten new cases (67 shots): `world_west`, `world_east`, `world_north` (each
  road direction, the plate on villages and labyrinths, none on crossroads
  or while walking, the player under the top layer), `world_first_visit`
  ("Start": nodes and roads appearing, Start's closed road0-3 not drawn and
  not walked), `world_closed_visited` (`--status=road0-5:0`: dots kept, not
  walked), `world_night`, `world_east_night` (dev only), `airship_land1`
  (each direction, every edge's wrap, the plate over a node, under the
  plate), `airship_land1_menu` (the menu's thumbnail, the map page,
  landing with its fade), `airship_land2`. AutoPlay's `pos` prints the
  world map's and the airship's position (no existing case printed `pos`
  there). Goldens: `g41gold` (all 392 cases and `bridge_test`, 7,292
  shots; its old cases identical to `g41base`), `g41gold2` (the new cases
  again: identical).
* **Built** (ARCHITECTURE section 13): `scenes/world_map/` (the template,
  `WorldMapRoad` (Path2D), `WorldMapNode`, `AirshipNode` (Marker2D), five
  map scenes, five stitched backgrounds), `resources/world_map/place_index.tres`,
  `scenes/ui/NamePlate`, the converter `tools/import/world_to_scene.gd`
  (the village converter's stitching moved to `tools/import/tile_art.gd`
  and shared: the village converter writes the same files as before), the
  data check `tools/import/verify_world_map.gd`, the flags
  `--legacy=world_map` and `--legacy=airship`; `--bridge-test` implies
  `--legacy=world_map`. Port fix: `AirLandscapeLoader` kept its map loader,
  which refers back to it (Java's inner class), and the cycle kept every
  airship mode alive; now each map scene logs `WorldMapScene: freed` with
  its mode.
* **Data check:** `verify_world_map.gd` with "Slot 1" and "Start": 196
  builds (the index; each world map from each of its nodes by day and from
  its first at night; each airship map from each node), all pass; a road
  point moved by 1 px fails with the field path.
* **Parity** (tolerance 0): golden vs. after step A, all cases: 7,292 of
  7,292 shots, all 393 logs and every case's error lines identical; legacy
  (`--legacy=world_map,airship`) vs. scene on the 21 cases that show the
  world map or the airship: 301 of 301 shots, logs identical (without
  `world=`); golden vs. after step B, all cases: 7,292 of 7,292, logs
  identical with `--ignore-world` (those 21 cases log `world=<map>`), the
  same error lines; golden vs. the legacy run: 301 of 301. The bridge test
  passes ("BridgeTest: freed"). West went first (its cases identical before
  the others ran); no difference had to be explained.
* **Frame rate** (normal runs: no `--seed`, windowed, one at a time, the
  shipped saves; AutoPlay's `fps=` every 0.5 s, the first second dropped;
  legacy → scene, median and range):

  | Where | Capped | Uncapped |
  |---|---|---|
  | West, walking Home of Celis to Main Cross and back | 60 (58–60) → 60 | 424 (390–432) → 1,926 (1,879–1,943) |
  | The airship on land1, flying in each direction | 60 → 60 | 1,713 (1,568–1,741) → 2,280 (2,257–2,295) |

  The legacy world map drew ~120 road dots and 20 markers as quads every
  frame; the nodes keep them.
* **Still legacy:** the state, the input and the timing (step C: walking
  along a `Path2D`, the airship as per-second rates, decision 6); the menu
  and its map page (4.2); `DoubleBackground` is still built per map for the
  state the twins read (the tiles' names, the top layer, `nightTop`) and
  loads the tile textures the scene does not draw.
* **Found on the way:** running extra windowed games beside an 8-job
  recording exhausted the 16 GB of memory: one run crashed in AutoPlay's
  `get_image`, three failed to decode floor textures (re-recorded:
  identical; risks, 12). The village converter does not reproduce three
  scenes the editor saved in 4b74ade3 (`Dellna - 1`, `Dellna - 2`, `Zazo at
  Night - 0`: `vil_to_scene.sh --all` rewrites them; kept as committed).
  The debug console's `roads` reads the road addresses from the scenes now
  (the `.map` text with `--legacy=world_map`).

**Closing phase 4.1 (done on 2026-11-06).** Removing the legacy world map and
airship paths deletes or changes (line counts with doc comments):

| Part | Lines | Still used by |
|---|---|---|
| `LandscapeLoader.LandscapeLoaderMapLoader` (inner class) | 47 | `--legacy=world_map`; `verify_world_map.gd` (its legacy builds) |
| `LandscapeLoader.PlaceMapLoader` | 28 | `--legacy=world_map` (`createMap`); `verify_world_map.gd` |
| `AirLandscapeLoader.AirLandscapeLoaderMapLoader` | 34 | `--legacy=airship`; `verify_world_map.gd` |
| `init`'s parse branches, `world_scene_for`'s and `airship_scene_for`'s flag checks, `place_index`'s | ~15 | — (a map without a scene would have nothing to load) |
| `Landscape.draw`'s legacy branch | 14 | `--legacy=world_map`, `--bridge-test` |
| `AirLandscape.draw`'s legacy branch | 7 | `--legacy=airship` |
| `Road.drawRoad` 4, `MoveDot.draw` 2, `LandscapeNode.draw` 3, `LandPlayer.draw` 7 | 16 | the legacy branches only; `MoveDot` (its image) and `LandscapeNode.im` stay while the twins bind the images (`skip_image`); `Sprite.draw`, `drawSprite`, `drawAtPosition` stay for `--legacy=villages` (6.9) |
| The flags (`Main.is_legacy`: `world_map` 3, `airship` 1, `--bridge-test`'s implication 2) and the cases' legacy runs | ~6 | `Main.is_legacy` stays for later phases |
| The five `.map` files (decision 5) | 488 (11.9 KB) | the converter (`world_to_scene.gd`, 380 lines), `verify_world_map.gd` (291), the legacy paths, the console's `roads` with `--legacy=world_map` |
| `DoubleBackground`'s landscape path: `setLandscapeImages` 8 (+ `doit` 29, `cutImage` 14, `generateNames` 14, `doTopLayer` 19, shared with villages) | 8 | the scene path builds a `DoubleBackground` per map for the state the twins read (the tiles for their binds, the top layer, `nightTop`); stays until the twins read the scene or step C. `drawBottom` 5, `drawBottomLayer` 22, `drawTop` 42, `drawSystem` 4: then only `--legacy=villages` (6.9) |

What keeps the phase from closing: decision 5 (the `.map` files); the
bridge test, which needs a legacy world map under its scene (moving it to a
mode of its own, or BridgeTest inside the map's scene, is a choice); the
twins' binds and the `DoubleBackground` state, which matter while legacy 2D
follows the map in the frame (the name plate's twin binds last, so only the
GL state the plate leaves is observable); step C for walking and flying.

*As built (2026-11-06):* everything in the table is removed except
`DoubleBackground`'s landscape path, which the scene path builds for the
twins: decision 5 (the five `.map` files), the parse, the legacy drawing
(with `DoubleBackground.drawBottom`, `drawBottomLayer`, `drawTop`,
`drawSystem` and `Sprite.draw`, `drawSprite`, `drawAtPosition`, whose last
callers these were), `world_to_scene.gd` (+ `.sh`), `tile_art.gd`,
`verify_world_map.gd` and the flags. A map without a scene, or a missing
index, is an error (the airship still loads its images, as a missing file
left it). The bridge test is deleted (decided on 2026-11-06): every
village, labyrinth, cutscene and world map case runs through the bridge it
checked, and a scene that is not freed shows as an exit leak report
(ARCHITECTURE section 8).

**Parity of the closings** (phase 1's decision 5, P, phase 2 with P2's
dungeon part, phase 3, phase 4.1; 2026-11-06). Goldens `cbase` on aab714c9
(409 cases, 7,674 shots; recorded from a copy of the project) are identical
to `leakfinal` (the leak cleanup's set: shots, logs, error and leak lines),
so the prototypes' commit changed nothing in a default run. After the
closings, `cafter2` vs. `cbase`: all 7,674 shots identical at tolerance 0,
every AutoPlay log identical, and per case the same exit code, shot count
and counts of script errors, engine errors, exit leak lines (only the
`effects_*` cases, as before) and device events. A first recording
(`cafter`) caught a bug of the change: `VillageScene.path_for` still
expected the `res://` path that `resolve` used to return, and no village
loaded; fixed before `cafter2` (a smoke set `cfix`, 11 cases, first). There
is no `bridge_test` case any more. Beyond parity: `tools/check.sh` 494
scripts, 0 failed; the remake tool's inventory of Alares and Zazo is
byte-identical; an exported debug build runs a village, a floor, the world
map and a cutscene (the village's 916 "image not found" lines are Hilda's,
triage C1, and the same in an export of aab714c9). The frame rate was not
measured: only legacy paths and dev tools were removed, and normal play runs
the same code.

### 9.2 Title, game over, mini-games, stores, menu

* **Title, game over:** trivial Control scenes with Tweens. *Done through
  step B in the pilot (below): UI nodes that mirror the legacy state; the
  Tweens (and a Timer for the game over's 22 s) are step C.*
* **Mini-games** (12 files) are self-contained. Make one Control scene per
  puzzle kind; tiles come from `res/MiniGames/TileGames/*`. They are started
  from dungeon `riddle` objects, so they plug into the dungeon scene as a
  modal UI child, not as an Organizer mode.
* **Stores** (Building → AbstractStore → CardStore / WeaponStore / Inn;
  Church): one `Store.tscn` template. *Found in the pilot:* while a store
  still draws legacy parts, its converted parts are UI nodes in the
  frame's order (ARCHITECTURE section 14), so a store is several nodes;
  one scene per store fits when nothing of it is legacy any more.
  * The parts: background, keeper portrait, the shared Dialog, a menu
    column, confirm boxes.
  * The input state machines stay as script. `stores.bank` and
    `cardStores.bank` stay data (or become `.tres` later).
* **Menu** (21 files, 3,024 lines): one Control scene per page (start,
  status, equip, deck, map, bestiary, help, tutorial) on a shared frame.
  * `MenuNode` lists → a small `MenuList` control that keeps the legacy
    cursor and key-repeat behaviour. *Pilot:* `scenes/ui/MenuList` shows a
    plain list (step B); `MenuNode` keeps the cursor and `GameAction` the key
    repeat until step C; the variants are listed below.
  * The tutorial and help files (`.tut`/`.help`, word colour maps) → BBCode
    for `RichTextLabel`, with an offline converter.
  * The automap (`LabyrinthMap.draw`) → a Control drawing from
    `LabyrinthMap` data.
  * Fix `HelpPage`'s volume options on the way: the names it compares never
    match.

**Results of the pilot (phase 4.2, `docs/phase4_2_prompt.md`; conventions in
docs/ARCHITECTURE.md section 14).** Step B for the title (`TitleScreen`),
the game over screen (`GameOver`) and the menu list they draw (`MenuNode`
as `MenuList`); no store, menu page or mini-game yet (the list for their
rollout follows). The legacy objects keep the state, the input and the
timing.

* **Baseline** (on 56abbb39): `tools/check.sh` 0 failed; goldens of the 392
  cases and `bridge_test` (`g42base`, 7,292 shots), identical to `g41gold`
  shot for shot and log for log (with `--ignore-world`); the error lines
  differ only where a game pad or audio device event hit a run (`WASAPI`,
  `HIDAPI` lines in 17 logs, and the exit leak counts of the runs whose
  audio failed to start).
* **Facts** (deliverable 1), where they add to or differ from the prompt:
  * Order. `TitleScreen.draw`: `setColor(1)`, `setFontSize(24)`, the
    background (`loggasten.png`, 867 x 650 at (78, 59)); unless the mode
    fades in, the logo (`loggatext.png`, the same rectangle, tinted
    `(1, 1, 1, index)` while index < .9); once index > .9 the active list
    (`drawAllChildren`), then the difficulty's description
    (`drawWithShadow` at (450, 728), size 20) or the Continue list's dates
    (x 620, size 20); then the mode fade. The title's fade-in speed is 1:
    its first two frames draw the background alone at fade value 1, the
    logo starts in the third; it takes 180 updates (3 s: its alpha goes
    from .005 to .895, then the colour stays 1); CROSS sets index 1. The
    lists: the root at (450, 600), the difficulty list at (450, 570), the
    Continue list at (450, 750 − 50n): all over the picture (which ends at
    y 709), the hand 35 px left of them; the description (baseline 728,
    size 20) lies below it, over black; the dates
    over the picture; nothing overlaps the description or the dates. So the
    order shows: the logo over the background, the lists and dates over
    both, the fade over all. Around the frame: the title is not pausable
    (START does nothing); a lost game pad draws its overlay and menu over
    it (Transition). `GameOver.draw`: `setColor(1)`, `setFontSize(24)`, the
    image (1024 x 768 at 0, 0), the fade (fade-in speed .01: 100 frames);
    "Paused" over it (the game over is pausable; its timer runs on).
  * State changes. Besides the binds and the font sizes: `drawTitle` leaves
    `(1, 1, 1, index)` as the current colour while the logo fades (the
    mode fade at 1 draws nothing and does not set it; the next frame's
    `setColor(1)` resets it), `drawString` sets `color` (1) after every line,
    `drawWithShadow` leaves the text colour white, the dates keep the text
    colour the list left (white: all title choices are enabled). The
    cursor fix-up never fires on the title (its lists never shrink).
    `place_all_children` and `place_hand` (phase 3) keep all of the plain
    list's state changes; they assert that no child is active and that
    there is no bounding box.
  * Menus. Root: Start, Continue. Start: Easy, Medium, Original, the cursor
    on Medium, the list keeping its cursor when left with CIRCLE and
    entered again; Continue: the autosave (when there is one) and the three
    slots, the list 50 px higher with the autosave; CIRCLE back to the root.
    The title uses only plain lists (enable colour white, no disabled
    child, no "character" name, no bounding box, prices, numbers or
    equipment; the hand never dimmed). The stores' and the menu's variants
    are listed below.
  * The game over's image per party: `Start` Kin, `Start demon1` Kin and
    Celis, `Start demon2` and `Start mt cesadur class3 level3` with Borealis,
    `Slot 1` and `Start demon3` Kin, Celis and Zalzi, `Start Menthu1`,
    `Start d3` (and the old `Slot 2`, `Slot 3`) all four: the five images of
    `res/Title`. A seeded run reaches it by a lost battle (`boss`) or by
    `--start="Game Over Screen"` with the save of the party (no dev command
    needed).
  * The credits do not leave the bold font set: no line of "Ending - Part
    3" is bold (`bold=1`), so the title after the ending is plain (8.3
    said the credits leave the bold font on: only a bold line would).
  * Where the nodes live: UI nodes in the frame's order, not the mode's
    scene under `World` (ARCHITECTURE section 14 has the reasons). The
    prompt's premise that the stores and the menu pages draw 3D cards as
    SubViewport chunks is wrong: their cards are 2D images
    (`AbstractCard.drawCard`); the stores, the menu pages and the riddles
    draw nothing in 3D (a riddle's frame is the labyrinth's).
* **Coverage.** The probe (prints in the title's and the game over's draws,
  `MenuNode.draw`, the menu pages, the stores and the riddles) over every
  case: the title in 5 shots of 4 old cases (`title_start`: the logo at
  index .74 and the root menu; `dungeon_save_load`'s root menu; the Celis
  memories `story_ana_reaction` (the root menu) and
  `story_someones_comming` (the difficulty list with Medium's
  description)), the game over in 3 shots of `boss` (fading in at .67, the
  image of Kin, Celis and Zalzi); the menu's Save list showed the dates
  ("Empty", `draw_dates_under`, not converted). No shot of the background
  alone, the logo at other values, the cursor moved, the other difficulty
  levels, the Continue list, a new game's or a load's fade-out, another
  party, "Paused" over the game over or its timeout. Nine
  new cases (75 shots): `title_intro` (the first two frames, the logo at
  seven values, the root's cursor and wraps, START, each difficulty with its
  description, CIRCLE and back), `title_new_game` (CROSS skipping the logo,
  Easy, the fade-out, the story), `title_continue` ("Empty" slots, cursor
  and wraps, CIRCLE, loading Slot 1 through the fade-out),
  `title_continue_autosave` (the autosave and a saved slot with their
  dates: the dev-only game-clock dates of seeded runs,
  `SaveSlots.note_saved`), `game_over` (Kin: the fade-in, "Paused", CROSS,
  the fade-out to the title), `game_over_timeout` (Kin and Celis: 22 s),
  `game_over_borealis`, `game_over_zalzi`, `game_over_all`. Goldens:
  `g42gold` (401 cases and `bridge_test`, 7,361 shots; its old cases
  identical to `g42base`), `g42gold2` (the new cases again: 75 of 75
  identical, logs and error lines too). Not covered: a title in the bold
  font (no route found that leaves it set before the title), "game pad
  lost" over the title (the `pad_lost` case covers the overlay's menu in a
  village).
* **Built** (ARCHITECTURE section 14): `scenes/ui/Title`, `MenuList`,
  `ShadowText`, `SlotDates`, `GameOverScreen`; theme roles `MenuChoice24`,
  `MenuChoice20`, `DifficultyInfo`, `SaveSlotDate`; twins
  `TitleScreen._show_background`, `_show_logo`, `_show_difficulty_info`,
  `GameOver._show_image`, `MenuNode.show_all_children`,
  `SaveSlots.show_dates_beside`, `Graphics.place_with_shadow`; flags
  `--legacy=title`, `game_over`, `menu_list`. The game pad lost overlay's
  menu moved onto `MenuList` (`PadLost` lost its own list and hand); its
  parity held.
* **Parity** (tolerance 0 everywhere; the final code, 401 cases and
  `bridge_test`, 7,361 shots; the node run is `g42node`):
  * golden (`g42gold`) vs. nodes, every case: 7,361 of 7,361 shots
    identical, all 402 logs identical, the same error lines in every log
    but three `WASAPI` lines (an audio device event during the golden's
    runs; 3,226 vs. 3,223 lines);
  * `--legacy=title,game_over,menu_list` vs. nodes on the cases that show
    the title, the game over or the game pad lost menu (by the probe: the
    `title_*` and `game_over*` cases, `dungeon_save_load`,
    `story_ana_reaction`, `story_someones_comming`, `newgame_to_forest`,
    `story_long`, `boss`, `pad_lost`): 250 of 250 shots identical, logs
    identical; each flag alone vs. nodes: `title` 121 of 121 (12 cases),
    `game_over` 140 of 140 (6), `menu_list` 126 of 126 (13), logs and error
    lines identical;
  * every flag on (`--legacy=title,game_over,menu_list`, every case) vs. the
    golden: 7,361 of 7,361, all logs identical (the legacy paths and the
    frame without nodes are unchanged);
  * the bridge test passes (identical, "BridgeTest: freed after 748
    frames" in its log).
  * No tolerance was needed and no difference had to be explained: the
    nodes draw the same textures with `draw_string` and textured rects in
    the legacy order, with GLBackend's canvas materials; the first node
    run of the title, game over and game pad lost cases was already
    identical (217 of 217 shots), and a run with temporary prints showed
    the nodes drew those frames. The game pad lost menu kept its parity on
    `MenuList`.
* **Frame rate** (normal runs: no `--seed`, windowed, one at a time, the
  shipped saves (`APPDATA` a scratch folder); AutoPlay's `fps=` every 0.5 s
  for 10 s, the first second dropped; legacy (`--legacy=title,menu_list`
  or `--legacy=game_over`) → nodes, median and range):

  | Where | Capped | Uncapped |
  |---|---|---|
  | The title's root menu | 60 → 60 | 2,346 (2,323–2,359) → 2,354 (2,335–2,361) |
  | The difficulty list with its description | 60 → 60 | 2,336 (2,320–2,350) → 2,334 (2,327–2,337) |
  | The game over screen ("Start": Kin) | 60 → 60 | 2,427 (2,415–2,449) → 2,455 (2,438–2,460) |

  The same within the noise: the legacy drew one or two images and a few
  lines per frame.
* **Still legacy** in the two modes: the state, the input and the timing
  (step C: a Tween for the logo and the fades, a Timer for the 22 s, the
  input through InputMap; decisions 3 and 6, phase 4.3's wrapper); the
  `draw(g)` methods themselves (the twins run there); the mode fade and
  "Paused" are phase 3's nodes. Nothing of their pictures is drawn through
  `Graphics` any more (with the flags off).

**The rollout of 4.2 (the menu done; the stores and the mini-games
prepared).** The mini-games, the stores and the menu, as they drew at the
pilot ("node" = already a phase 3 or 4.2 node; the menu's results follow
this list). None of them draws in 3D: the cards of the
stores and the menu are 2D images (`AbstractCard.drawCard`,
`Deck.drawDeck`), so nothing waits for phase 4.4's cards; a riddle's frame
is the labyrinth's (3D walls and weather, the riddle's 2D after them).

* **Mini-games** (*done through step B: results below*; `src/miniGames`, 12 files, 1,253 lines; `RiddleGame` and
  `HateRiddle`, `CesadurRiddle`, `GriveraRiddle`, `AegisRiddle`, `Puzzle`,
  `RubicsPuzzle`, `RubicsPuzzle19`; `RotatePuzzle` is unused). A dungeon
  `riddle` object (Cross in front of it) makes the riddle the labyrinth's
  `labDrawable` (`Labyrinth.enterRiddle`: `push` hides the minimap and the
  mission); it ends when its fade-out reaches 0 (`exitRiddle`).
  * Draws: its `draw` (the 3D slot) is empty; `drawTopLayer` comes after
    the labyrinth's dialog and before its `topLayer` items and its fade
    (`Labyrinth.draw`): the dim (`fadeOldSchool(1 − fade × image alpha)`,
    the fade image of the current fade mode), `setColor(1, 1, 1, fade)`,
    the riddle's image (`RiddleLoader`: name, x, y, scale); the puzzles'
    tiles (`Tile.draw`) and their markers (`NxNsingle.png`, `horizontal`/
    `vertical.png`); Aegis's and Grivera's centred texts (size 28, black;
    Aegis at alpha 1, Grivera at the riddle's fade); Hate's digits and code
    (size 36) and its hand (`MenuHand`); Cesadur's letters and rows
    (`drawMultiString` at the labyrinth's fade value, the size left by
    earlier drawing), its two hands (one dimmed) and its help (button icons,
    four labels).
  * State changes in the draws: none of the game's (the fade, the hands'
    positions and dims step in `update`); the GL and text state left (the
    colour `(1, 1, 1, fade)`, sizes 28/36, black text) carries into the
    labyrinth's next drawing. The fade is a port bug (1.1, Appendix).
  * Shared: `MenuHand` (dimmed too), `AbstractPage.BUTTON_ICONS`, the
    `fadeOldSchool` dim (the stores' confirm dim, a Fade node's quad).
  * Coverage (probe): 36 shots in the 9 `dungeon_riddle_*` cases, every kind
    in use. Cases still needed: each kind fading in and out (not only
    shown), a puzzle solved (the door's status), Cesadur's dimmed hand and
    its letter pool, Hate's code entered.
  * *Prepared by the menu and the stores (phase 4.2's rollout, parts 1 and
    2; ARCHITECTURE section 14).* Built, for a riddle to show with its own
    state at its call sites (`RiddleGame.drawTopLayer` and the kinds'
    overrides, which run after the labyrinth's dialog: UI nodes in the
    frame's order, before the labyrinth's fade on Transition):
    * The dim: `g.fadeOldSchool(1 − fos)` → `g.show_fade(1 − fos,
      Graphics.UI_LAYER)` (a Fade node on UI: the fade mode's colour or
      image at 1 − the value, as the stores' confirm dims; the riddle's
      nodes come after it). Its own flag, as the stores' `dim`.
    * The riddle's image (`RiddleLoader`'s, at its scale, in `(1, 1, 1,
      fade)`) and Aegis's and Grivera's centred lines (size 28):
      `AbstractStore.show_box(g, image, at, lines)` takes one placed image
      and lines with an alignment (MenuBox: its `Piece` is drawn at
      `place_image`'s rect, scaled too; a centred line is BaselineLabel's
      `HORIZONTAL_ALIGNMENT_CENTER`, as `calcAlignCenter`); a scale needs a
      `place_image(image, x, y, scale)` call instead of show_box's unscaled
      one (a parameter to add). Hate's digits (size 36, at the riddle's
      fade through `startText(fade, -1)`) and code (centred), Cesadur's
      letters and rows (`drawMultiString` at the labyrinth's fade, the size
      earlier drawing left): `AbstractPage.show_lines` (MenuText; roles by
      size through `MenuText.role`: `Text28`, `Text36`).
    * The hands: `MenuHand.place_hand_image(g)` (the dim of a dimmed hand,
      the bind; Cesadur's two hands, one dimmed) gives images for an
      `ImageList`, shown by `AbstractPage.show_pieces(g, images)`
      (MenuBackground without its back) or a small node of the riddle's.
    * Cesadur's help (button icons and four labels): `AbstractPage.draw_help(g,
      drawHelp)` (HelpLineCapture records the icons and labels: HelpLine).
    * Left for them: the tiles and the markers (`Tile.draw`,
      `NxNsingle.png`, `horizontal`/`vertical.png`: images at computed
      places, `ImageList` through `place_image`), the riddles' texts and
      their alphas (above), Cesadur's letter pool and rows, the riddle's
      image and fade; the fade's port bug first (Appendix), as its own change
      with new goldens; the cases above. One session.
* **Stores** (*done through step B: results below*; `src/store`, 7 files, 2,082 lines; `Building`, `AbstractStore`,
  `CardStore`, `WeaponStore`, `Inn`, `Church`; `Door` draws nothing).
  * Draws: `Building.draw` sets `setColor(1)`, size 22, `setAlphaFunc(.02)`,
    black text; `drawStandard`: the background (0, 0), the keeper's dialog
    (node), the keeper (`drawCenteredImage`, y 205; the Church 105), the menu
    pieces (`AbstractPage.drawMenuBackgroundStatic` with the store's mask);
    then the store's `draw3D`; the fade (node). Per store, in its
    sub-states: the root list (800, 147) and the title (800, 54) in all;
    the Weapon Store's equipment lists (price + `down`, bounding boxes on
    the sell lists; two lists and two hands), the character's status and
    item (`EquipPage.drawStatus`, `StatusPage.drawEquip`), "Equipped/Total/
    Gold", the confirm boxes (buy; sell with Keep/Sell); the Card Store's
    deck (`Deck.drawDeck`: 2 x 7 cards, the current one larger, the
    unaffordable gray), the card info (node), its scroll bar, the merge page
    (two pieces, the counts in bold 26/28 with shadows, the merge preview at
    size 40); the Inn's price list (price), its confirm box, the prize
    message and card (nodes), the trade list (bounding box); the Church's
    save list with dates (`SaveSlots.draw_dates_under`) and its bless page
    (pieces, costs, `LevelUpBar.drawStatic` per character, its hands, the
    legacy `HelpText` rows: `Row.drawRows`, the bless list at size 26,
    "Total cost", gold/steps/time, the help line); the tutorials (node).
    The confirm boxes: `fadeOldSchool(.5)` (a dim like "Paused"'s),
    `setColor(1)`, a piece (14 or 3), the texts, the Yes/No list.
  * State changes in the draws: the Church's `totalCost` (summed in its
    draw, read by Cross on "Done") and its hands' positions; the cursor
    fix-up; the scroll bars' lazy init and `loadIdentity`; `drawDeck` turns
    the bold font off and leaves black text; `Building.draw` resets the
    colour, size, alpha test and text colour every frame, not the blending
    or the bold font.
  * Shared: the menu pieces with the menu pages; the menu list variants
    (plain, price, price + down, bounding box); `MenuScrollBar`; the
    confirm box and dim (also `WeaponStore.drawConfirmSellDialog`; the
    menu's saving box has no dim); the keeper's dialog, the card info, the
    tutorials and the Inn's prize message (nodes); `Deck.drawDeck` with the
    deck page; `EquipPage`/`StatusPage`'s static helpers with the menu;
    `SaveSlots`' dates with the title and the menu; `HelpText`/`Row` with
    the tutorials (whose rows are nodes already: `Row.place_rows`);
    `BUTTON_ICONS`.
  * Coverage (probe): 50 shots in 6 cases (`stores`, `dialog_card_store`,
    `dialog_store_fade`, `tutorial_store`, the Zazo night Inns), but every
    list a shot shows is a store's root menu (the Inn's with its prices):
    no shot of a buy or sell list, the equipment comparison, a confirm box,
    the card store's deck, scroll bar or merge page, the Inn's trade list or
    prize, the Church's save list or bless page. Cases needed: one per
    store and sub-state (the Weapon Store's buy list scrolled, a sell list
    with its bounding box, both confirms; the Card Store's buy page scrolled
    past two lines, a merge with and without the preview, its confirms; the
    Inn's rest confirm, its prize and trade list; the Church's save list
    after a save (the game-clock dates), its bless page moved, its
    tutorials).
  * *Prepared by the menu (phase 4.2's rollout, part 1; ARCHITECTURE
    section 14, "The menu", has the nodes).* Built and shown by the menu,
    for the stores to show with their own state at their call sites (the
    shared helpers stay legacy until then; each call site switches on the
    flag of its kind of part):
    * `MenuBackground.show_background(back, pieces, mat)`: `back` the
      store's background (`Graphics.place_image(background, 0, 0)`) in one
      node, then, after the keeper's dialog (a node: its own slot), a second
      `MenuBackground` with no back and the keeper (`place_centered_image`,
      y 205 or 105) followed by the pieces of
      `AbstractPage.place_menu_background_static(g, store, menusUsed)` (the
      mask); `menu_frame`.
    * `MenuTitle` (the title at 800, 54: `AbstractPage.draw_title`),
      `MenuInfo.show_info(lines, …)` with the store's three lines
      (`WeaponStore.drawInfo`, `CardStore.drawInfo`, the Inn's
      `StartPage.drawInfo`: call `StartPage.draw_info`, the Church's copy),
      `HelpLine` (`AbstractPage.draw_help(g, drawHelp)`: the Church);
      `menu_frame`.
    * `MenuList` through `MenuNode.show_children_freely` (`AbstractPage.draw_list`):
      the price variant (`withPrice`, `down`: the Weapon Store's lists, the
      Inn's), the bounding boxes of the sell lists and the Inn's trade list
      (their `PageScrollBar`), the confirm boxes' Yes/No lists, the two lists
      and two hands of the Weapon Store (two nodes); the price variant is
      built from the legacy code but no case shows it yet; `menu_list`.
    * `EquipStatus` and `EquipItem` (`EquipPage.show_status`, `show_equip`)
      in the Weapon Store; `status`.
    * `DeckView` (`Deck.show_deck(g, gold, true, current, null)` for the
      buy page, `show_deck(g, current, map)` for the merge page: the
      numbers over their shadows in bold 26 and 28, the grey cards; both
      branches are built in `place_deck` and shown by no case yet),
      `PageScrollBar` (`MenuScrollBar.show_bar`), `CardView` for the merge
      preview (`AbstractCard.place_at` at size 1.0, the next level's balls);
      `deck`.
    * `MenuBox.show_box(piece, lines, mat)` for the confirm boxes (piece 14
      at 400, 300 or 3 at 400, 315; the texts at 430, 360 and the price
      right-aligned to 630: a line's sixth element); `SlotDates`
      (`SaveSlots.show_dates_under`) for the Church's save list; `menu_text`.
  * Left for the stores: the confirm dim (`fadeOldSchool(.5)` → a
    `Graphics.show_fade(.5)`-like Fade node on UI, before the box: a Fade
    node is on Transition today, and a UI node after it would be drawn
    under it, so the dim needs a UI Fade or the box and list on Transition);
    the card store's merge page (pieces 13 and 12, its counts in bold 26/28
    with shadows: `ShadowText`, "x 5 merges to" at size 40: `MenuText`);
    the Church's bless page (`HelpText`'s rows: `Row.place_rows` as the
    tutorials' (phase 3), `LevelUpBar.drawStatic` per character: a new node,
    the costs at sizes 26 and 30, its blue and green hands drawn twice
    (`drawHandWithColor` at white, then the colour at .3: two images), the
    bless list at size 26: `MenuChoice26` or `Text26`, `totalCost` summed in
    the draw: keep it in the twin); the Inn's prize message and card
    (nodes already); the Weapon Store's sell confirm.
  * Cases needed first (none of a store's sub-pages is covered; the dev
    console's `give` adds equipment for sell lists that scroll): the Weapon
    Store's buy list scrolled with its comparison, a sell list with its
    bounding box scrolled, both confirms and "You can't afford that!"; the
    card store's buy page past two lines (its scroll bar), a merge with and
    without the preview, its confirms; the Inn's rest confirm, its prize and
    trade list; the Church's save list after a save (the game-clock dates),
    its bless page with the hands moved, its tutorials.
  * Size: one session for the cases and the Weapon Store, the card store
    and the Inn (their parts are the menu's nodes); the Church's bless page
    (HelpText rows, LevelUpBar, the coloured hands) may need a second.
* **The menu** (*done through step B: results below*; `src/menu`, 15 files, 2,877 lines with `MenuNode`, plus
  `menu/tutorial` 447; `MainMenu`, `AbstractPage` and the pages; the
  automap is `info/LabyrinthMap.draw`). `StatusPage` and `BestiaryPage` are
  unreachable (Appendix), `Help.gd` unused.
  * Draws: `MainMenu.draw` sets `setColor(1)`, `setAlphaFunc(.02)`, size
    22, then the page's `draw3D`, then the fade (node; the menu fades only
    when it loads a game). Every page starts with `drawStandard`: black
    text, `back.jpg`, its pieces. StartPage: the root list (numbers), Key
    Items (numbers, bounding box, disabled in black), the Save list with
    the dates under each slot; the character select (an active child's
    list: only its hand shows); the title; each character's status line
    (`StatusPage.drawTop`: image, name, HP, class, level, slots); the
    thumbnail (`drawScreenShot`: the screenshot and `frame.png`); gold,
    steps, time; while saving, the saving box (no dim). EquipPage: the
    status with the comparison, the item, the slots list (`down` +
    equipment), the equipment list (numbers, bounding box), both hands, the
    help line. DeckPage: the decks' titles (`drawMultiString` at the fade),
    both decks (`Deck.drawDeck`, 4 x 5 cards, the passive one at .5 while
    editing), the Edit/Back list (hand dimmed while editing), the card info
    (node) or a status line, two scroll bars, the flying cards (`Animator`),
    the help line. MapPage: the list (labyrinths with a bounding box, or
    floors), the automap: all floors under a modelview `translate(25, 80)`,
    `scale(1/3)` and a translate per floor, or one floor; each node's
    pieces and icons, the player's arrow tinted, the floors' names (screen
    text at computed places; the player's floor green over a black
    shadow); "Explored", the thumbnail, the info. HelpPage: the options or
    the difficulty list (harder ones gray), the wrapped difficulty text
    (measured every frame). TutorialPage: its list (bounding box), the
    status lines, the thumbnail, the info, a tutorial (node).
  * State changes in the draws: the cursor fix-up (with its sound; a list
    left empty keeps the cursor at −1); the scroll bars' lazy init;
    `StatusPage.drawTop`/`drawEquip` add their offset to a static `y` array
    and replace it (`EquipPage.y` is `MenuValues.STATUS_Y` itself);
    `BUTTON_ICONS` load on first use; DeckPage's `setImageColor(.5)` lasts
    until the next `drawString`; `drawDeck` turns bold off; the automap
    leaves size 22 and black text.
  * Shared: the menu pieces (with the stores), `StartPage.drawInfo` (with
    the Inn; the Church has a copy), the thumbnail, `StatusPage`/`EquipPage`
    helpers (with the Weapon Store), `Deck.drawDeck` (with the Card Store),
    the list variants (numbers, equipment + down, bounding box, active
    children, dimmed hand), `MenuScrollBar`, the card info and tutorials
    (nodes), `SaveSlots`' dates. The thumbnail is taken where the menu is
    opened from (`MenuStarter.checkMenu` at the end of the labyrinth's,
    village's, world map's and airship's draw: `copyFrame`, the frame
    before); the stores open no menu.
  * Coverage (probe): 337 shots in 279 cases. StartPage 300 (every tour
    opens the menu once; the root list, Key Items 3, the Save list 2 with
    "Empty", the character select 3), DeckPage 12 (`dialog_deck_page`,
    `menu_pages`; the dimmed hand in 9), MapPage 15 (the `dungeon_map_page*`
    cases, `airship_land1_menu`, `menu_pages`), TutorialPage 6, EquipPage 2
    (its slot list only), HelpPage 2 (its options); scroll bars in 25
    shots. Cases needed: the equipment list with numbers, its bounding box
    scrolled and the comparison; the help page's difficulty list; the Save
    list after a save (dates) and the saving box; Key Items scrolled; a
    deck edit with cards flying; a map page scrolled (bounding box).
* **The menu list variants** used (*built in the menu: ARCHITECTURE
  section 14's table*; MenuNode call → flags `withPrice,
  allChildren, withNumber, down, withEquipment`): plain (`drawAllChildren`
  / `drawChildren`: the title, every store's root, the confirm boxes, the
  Church, CardStore, DeckPage, MapPage, HelpPage, TutorialPage, the
  Cheater's dev menu at size 26); the active child's list (StartPage's
  character select); `allChildren` + number (StartPage's lists); number
  (EquipPage's equipment list); `down` + equipment (EquipPage's slots);
  price + `down` (the Weapon Store's lists); price (the Inn). Bounding boxes
  (bar at x 978): `setStandardWithBB` (StartPage's Key Items, MapPage,
  TutorialPage), `setStandardWeaponWithBB` (EquipPage), the Inn's trade
  list, the Weapon Store's sell lists; scroll bars made directly: DeckPage
  (two, always drawn), CardStore (two, over two lines). Dimmed hands:
  DeckPage's Edit/Back, the Church's bless hands, Cesadur's.
* **Order and size.** Three parts, four or five sessions:
  1. The menu: *done in one session (results below)*. It built what the
     stores reuse: the menu pieces, `MenuList`'s variants and its scroll bar
     (`PageScrollBar`), the status helpers, the deck (`DeckView`, `CardView`:
     card images), the thumbnail, the info, the help line, the confirm box;
     the automap is TextureRects under a `Zoom` with the page's modelview,
     as planned (exact: results).
  2. The stores: *done in one session (results below)*. They reused the
     menu's pieces, lists, deck, status helpers, info lines, help line and
     box; new: the confirm dim (the Fade node on UI), `LevelBar` (the bars'
     image parts) and the Church's bless page (`BlessPage`, `BlessRow`).
  3. The mini-games: *done in one session (results below)*. They reused
     the stores' dim (the Fade node on UI), `LevelBar` (the scaled image as
     its legacy quad), the menu's `MenuBackground` images, `MenuText` lines
     and `HelpLine`; the fade's port bug was fixed first, as its own change
     with new goldens.
  No part needs a decision of section 13 for step B; step C of all of them
  needs decision 3 (and 6 for the riddle's fade and the stores' and menu's
  animations) and phase 4.3's input wrapper.

**Results of the menu (phase 4.2's rollout, part 1,
`docs/phase4_2_menu_prompt.md`; conventions in docs/ARCHITECTURE.md
section 14, "The menu").** Step B for `MainMenu` and its pages (start,
equip, deck, map with the automap, help, tutorial) and the parts the stores
reuse; the legacy objects keep the state, the input and the timing.

* **Baseline** (on 2930993c): `tools/check.sh` 0 failed (465 scripts);
  goldens of the 401 cases and `bridge_test` (`m0gold`, 7,361 shots),
  identical to the pilot's node run `g42node` shot for shot, log for log
  and error line for error line (3,223); the pilot's check
  (`--legacy=title,game_over,menu_list`, every case) vs. `m0gold`: 7,361
  of 7,361, all 402 logs and the error lines identical.
* **Facts** (deliverable 1), where they add to or differ from the prompt and
  the list above:
  * The frame. `MainMenu.draw` as listed; the alpha test (`GREATER .02`) is
    every node's material. The menu never fades: `init` sets the fade
    value 1 and no fade-in, `exit()` leaves without fading, and the only
    fading exit (`exitTo`, a slot loaded from the start page) needs a Load
    entry the root does not have (Deck, Equip, Key Items, Tutorial,
    Options, Map, Save; the Java's Load is in a dead `else`, Appendix):
    every probed menu frame has fade 1, so the Fade node never shows in
    the menu. The menu is pausable (only the title sets
    `pausable` false): "Paused" over it is now a case. "Game pad lost" is
    drawn after it as after every mode. No menu frame ends in the bold
    font.
  * Overlaps where the order shows: the lists' hands over the pieces (the
    root's hand1 at x 765 over piece 2); the character select's hand (x 15
    to 60) under each portrait (117 x 143 at x 54: 6 px); pieces 0 and 10
    overlap by one row, pieces 7 and 3 by 20 rows on the equip page (7
    first); the status lines over pieces 0, 10, 11, 12; frame.png over the
    screenshot; a help icon (64 x 32, centred) and its label (icon 30 to
    94, "Exit" from 90); drawChange's lines over the attribute values; a
    floor's name and its top row of cells in the overview. The card info
    (y 6 to 203 at the deck page's −29) does not reach the decks (cards
    from y 250).
  * State changes in the draws, all kept by the twins in order: as listed
    above, and: `Creature.isAlive()` (drawTop) sets `alive`; a chest's map
    image writes its Database status 0 the first time it is drawn
    (`Chest.getMapImage`); drawString's `setColor(color)` also for an empty
    string (the "(1)" a number 1 does not draw, the character select's ""
    names); the numbers, prices and equipment set size 22 after them
    whatever the size before; `startText(alpha, -1)` keeps the text colour
    (the automap's green). No probed frame fires the cursor fix-up.
  * Transforms: the overview's images go through the modelview on the CPU
    (`_emit2D`), its text not. The cells are small textures (27 px at 1.4,
    at a third), the kind that rounded differently under a cutscene zoom
    (the emotion bubbles), but here TextureRects in the floor's space under
    a `Node2D` with the modelview as its transform draw the legacy pixels:
    every automap shot (47; all six places of a floor in the overview, and
    single floors) identical, and so was a version that drew the legacy
    quads (`screen_points`, as `EmotionBubble`). The automap uses the
    `Node2D` (`AutomapFloor`'s `Zoom`), as this section planned.
  * The thumbnail: taken at the end of the labyrinth's, village's, world
    map's and airship's draw, after the fade (`MenuStarter.checkMenu` →
    `enterMenu` unless fading → `Values.getMenuScreenShot`: `copyFrame`,
    the main viewport's texture, i.e. the frame before with every layer,
    scaled to 183 x 137, cubic); drawn as an `Image` through
    `ImageHandler.getGameTexture` (one texture per Image); a TextureRect of
    that texture draws the same pixels. Headless runs have none.
  * Text: right-aligned numbers (980) and prices and equipment (985) at 20
    through `calcAlignRight` in the current font; the floors' names centred
    (`calcAlignCenter`, 24; a single floor 34); the help page measures its
    difficulty text every frame (`wrapText`, size 22); the deck titles at
    `startText`'s alpha; bold only in `drawDeck` (26/28, the card store's
    numbers), turned off after it.
  * Variants by call site: as in ARCHITECTURE section 14's table (the
    StartPage root drawn plain while a character select is open:
    `drawAllChildren` without numbers; Key Items' disable colour black; the
    difficulty list grey for the current level and the harder ones).
  * The stores share the pieces (with their mask), the info lines, the
    title line, the help line (Church), the price variant and bounding
    boxes, the scroll bars, the status helpers (Weapon Store), the deck
    (card store), the confirm boxes (a piece and texts, after a dim) and
    the save list's dates (Church): entry above.
* **Coverage.** The probe (prints in `MainMenu.draw`, each page's draw with
  its sub-state, `MenuNode.draw` with its flags, cursor, bounding box
  offset and whether the fix-up fires, `MenuScrollBar.draw`,
  `Deck.drawDeck`, the flying cards, `LabyrinthMap.draw`, the status
  helpers, the saving box, the dates, `MenuStarter.checkMenu` and
  AutoPlay's shot) over every case: the menu in 337 shots of 279 cases
  (StartPage 300, MapPage 15, DeckPage 12, TutorialPage 6, EquipPage 2,
  HelpPage 2), opened from a village (87 cases), a labyrinth (208), the
  world map (3: `landscape`, `world_night`, `bridge_test`) and the airship
  (2). Already covered, where 9.2 said not: the map page's labyrinth list
  scrolled in its bounding box (offset −328 and −369 in 6 shots, with its
  scroll bar) and the character select for Deck and Equip
  (`dialog_deck_page`, `menu_pages`); the overview of a labyrinth with two
  and five floors, one floor, the player's floor green, the card info and
  the status line instead of a missing card, Kin's deck scrolled. Not shown
  by any case: the equipment list, Key Items scrolled, the party deck
  edited (Kin's at .5), cards flying (drawn between shots), the Save list
  after a save and the saving box, the difficulty list, the tutorial list
  scrolled, "Paused" over the menu. Six new cases (86 shots):
  `menu_start_save`, `menu_key_items` (the console's `give`: nine items,
  four with numbers), `menu_equip_list` (`give`: a seven-entry weapon list
  scrolled, "(2)", red and green changes and slots, shields and armours
  compared, equipping, R1/L1), `menu_deck_edit`, `menu_options_difficulty`
  (the console's `difficulty`: Easy and Medium), `menu_tutorial_scroll`.
  Not covered: the cursor fix-up (no list shrinks under its cursor; an
  empty Key Items list would: "Start" has no items), the menu's fade
  (unreachable), the card store's deck branches and the price variant
  (the stores' part).
* **Built** (ARCHITECTURE section 14, "The menu"): the nodes
  `MenuBackground`, `MenuTitle`, `MenuInfo`, `MenuThumbnail`, `HelpLine`,
  `MenuText`, `MenuBox`, `PageScrollBar`, `StatusLine`, `EquipStatus`,
  `EquipItem`, `DeckView`, `CardView`, `Automap`, `AutomapFloor`, the helpers
  `ImageList` and `HelpLineCapture`; `MenuList` with every
  variant (`MenuNode.place_children` replaces the pilot's
  `place_all_children`); theme roles `MenuChoice22`, `MenuText22`,
  `AutomapFloorName`, `AutomapFloorTitle`, `CardIndex`, `CardIndexCurrent`;
  bridge members `Graphics.place_image`, `place_centered_image` and the
  twins listed there; flags `--legacy=menu_frame`,
  `menu_text`, `status`, `deck`, `automap` (and `menu_list` for the menu's
  lists); the dev console's `give`.
* **Parity** (tolerance 0 everywhere; the final code, 407 cases and
  `bridge_test`, 7,447 shots; the node run is `m2node`; "the menu cases":
  the 285 cases that draw the menu, by the probe, 3,921 shots):
  * golden (`m1gold`) vs. nodes, every case: 7,447 of 7,447 shots
    identical, all 408 logs identical, the same error lines in every log
    (3,229);
  * this task's flags (`--legacy=menu_frame,menu_text,status,deck,automap,
    menu_list`) vs. nodes on the menu cases: 3,921 of 3,921, logs and error
    lines identical (and vs. the golden);
  * each flag alone vs. nodes and vs. the golden, on its parts' cases:
    `menu_frame` 3,921 of 3,921 (285 cases), `status` 3,921 of 3,921 (285),
    `menu_list` 4,130 of 4,130 (294: the menu cases, the title's and the
    game pad lost's), `deck` 47 of 47 (3), `automap` 47 of 47 (6),
    `menu_text` 108 of 108 (10); logs and error lines identical;
  * every flag on (`--legacy=title,game_over,menu_list,menu_frame,menu_text,
    status,deck,automap`, every case) vs. the golden: 7,447 of 7,447, all
    logs and error lines identical (the legacy paths and the frame without
    nodes are unchanged);
  * the new cases recorded twice: 104 of 104 (with `menu_pages`), logs and
    error lines identical; the old cases with the `give` hook vs. the
    baseline: 7,361 of 7,361, the same 3,223 error lines;
  * the bridge test passes (identical, "BridgeTest: freed after 748
    frames").
  * No tolerance was needed. The one difference on the way was a bug in the
    nodes (the help line's size, Found below); the first node run was
    identical on every other shot.
* **Frame rate** (normal runs: no `--seed`, windowed, one at a time, the
  shipped saves (`APPDATA` a scratch folder); AutoPlay's `fps=` every 0.5 s
  for 11 s, the first second dropped; legacy (this task's flags) → nodes,
  median and range):

  | Where | Capped | Uncapped |
  |---|---|---|
  | The start page from Alares (three status lines, the thumbnail) | 60 → 60 | 759 (750–766) → 1,608 (1,548–1,619) |
  | The deck page editing the party deck (Kin's at .5, the card info) | 60 → 60 | 345 (340–347) → 839 (823–844) |
  | The map page's overview of the Empyrian Temple (five floors) | 60 → 60 | 1,123 (1,061–1,139) → 1,755 (1,746–1,772) |

  The legacy drew every line glyph by glyph and every image as a quad each
  frame (the deck page: 40 cards with their balls); the nodes keep their
  glyphs and rects and only change what changed.
* **Still legacy** in the menu: the state, the input and the timing (step
  C: decision 3, phase 4.3's input wrapper); the `draw(g)` methods (the
  twins run there); the unreachable `StatusPage.draw3D` and
  `BestiaryPage.draw3D`; the mode fade, "Paused", "game pad lost", the card
  info and the tutorials are phase 3's nodes. With the flags off nothing of
  a menu frame is drawn through `Graphics` (a run with a print in
  `GLBackend.ci_2d`: no legacy 2D canvas item in any menu frame of
  `menu_pages`, the six `menu_*` cases, `dialog_deck_page`,
  `dungeon_map_page_floors` and `airship_land1_menu`). The shared helpers
  keep their
  legacy drawing for the stores (`MenuNode.draw`, `StatusPage.drawTop`,
  `EquipPage.drawStatus`, `Deck.drawDeck`, `StartPage.drawInfo`,
  `drawMenuBackgroundStatic`).
* **Found on the way:** the theme's role lookup could not fail (12): the
  deck page's help line while editing (size 20, which the card info
  leaves) came out at 24 in the first node run (23 shots, box 91,722 to
  991,746, up to 110/255): `MenuText.role` now reads the type's own entries
  (`Theme.get_font_size_list`; `has_font_size_nocheck` is not exposed to
  scripts), `MenuList` uses it too. The automap under a `Zoom`, as planned:
  exact (Facts). The menu never fades (Appendix). A headless shot compare
  beside an 8-job recording ran the 16 GB out (12): four `--legacy=status`
  runs crashed in AutoPlay's `get_image`, four logged WebP decode errors
  with identical shots; the eight were recorded again, alone: identical.

**Results of the stores (phase 4.2's rollout, part 2,
`docs/phase4_2_stores_prompt.md`; conventions in docs/ARCHITECTURE.md
section 14, "The stores").** Step B for the Weapon Store, the card store,
the Inn and the Church with the menu's nodes and three new ones (`LevelBar`,
`BlessPage`, `BlessRow`); the legacy stores keep the state, the input and
the timing.

* **Baseline** (on 2a3a7b35): `tools/check.sh` 0 failed (494 scripts);
  goldens of the 409 cases (`st0base`, 7,674 shots), identical to `cafter2` (the closings' set) shot for shot and log for
  log, and in each case's error and leak lines but one: a run of
  `particles_save_grivera` logged WebP decode errors (memory pressure:
  12 runs of that 8-job recording crashed or failed to start and were
  recorded again; its shots were identical, and the golden's run of it
  equals `cafter2`);
  the menu's check (`--legacy=title,game_over,menu_list,menu_frame,
  menu_text,status,deck,automap`, every case, on the golden's code: the
  baseline and the console's two new commands, which no old case uses) vs.
  the golden: 7,817 of 7,817 shots, all logs and error lines identical.
* **Facts** (deliverable 1), where they add to or differ from the prompt and
  the stores entry above:
  * The frame. `Building.draw` as listed: `setColor(1)`, size 22,
    `setAlphaFunc(.02)`, black text every frame, not the blending (only the
    Inn's prize message sets it, to the usual `ONE_MINUS_SRC_ALPHA`) or the
    bold font (`setFontSize(22)` keeps the font: `drawDeck` turns bold off
    itself). `drawStandard`: the background at (0, 0), the keeper's dialog
    (a phase 3 node) while `dialogIsShowing` (the Weapon Store's equipment
    lists and the card store after its buy or merge page hide it; the merge
    page shows "The following cards can be merged."), the keeper centred at
    y 205 (the Church's at 105), the pieces of the store's mask. Every store
    fades in when entered and out when left (`initGameMode`'s fade-in, the
    exit's fade-out), with the current fade mode's image: black in every
    probed frame; the Inn's rest fades out and then waits seven seconds
    faded out (`checkExit`). The stores are pausable (only the title is
    not): START draws "Paused" over a store and over its confirm box (now
    cases); "game pad lost" is drawn after the store as after every mode.
  * Order and overlaps. The keeper is drawn after the keeper's dialog and
    before the pieces; the lists' hands over the pieces (x 765 over piece
    2's or 14's left edge); the Weapon Store's equipment list and its hand,
    then the category list and its hand (two lists, two hands); the dim over
    everything before it, the box and its list over the dim; the card info
    at −23 (its panel x 4 to 762, y 12 to 209) over the keeper's dialog and
    the keeper's top rows, not over the pieces (from x 762) or the deck
    (from y 410); the bless page's markers (hand2.png, 45 × 40, at y − 50)
    over their own row's bar and the row above's, under nothing drawn later;
    the bars (165 × 25 images drawn 340 × 34) under the markers only; the
    merge preview's text between its two cards, which do not overlap it.
  * State changes in the draws, all kept by the twins in order: the
    Church's `totalCost` (set to 0 and summed in the bless page's draw,
    read by CROSS on "Done") and its markers' positions (`handLow`,
    `handHigh`; `handAnim`'s y, its x stepped in `update`); the scroll bars'
    lazy init and `loadIdentity` (the card store's two, the lists'); the
    cursor fix-up and its sound; `drawDeck`'s bold font and black text;
    `fadeOldSchool(.5)`'s colour (the fade colour at alpha .5) and the fade
    image's bind, then `setColor(1)`; `LevelUpBar.drawStatic`'s `setColor`
    calls (white, green `(0, 1, 0, 1)`, white, white); the merge preview's
    size 40 and back; `drawStringSetSize`'s sizes (30, 26 per row); the help
    text's sizes 34 and 26, black, startText (the store's fade value) and
    each word's `setTextColorAndApply`; drawString's `setColor(color)` after
    every line. The Inn's prize (`currentLoot`, the gift message) is set in
    its update, not its draw.
  * The cursor fix-up is reachable in one place: selling the last weapon of
    a sell list that has more (Slot 1: Arcane Rod, the fifth of five).
    `WeaponStore.crossPressed` refills the list with the cursor kept, and
    `updateCurrent` reads the child at the cursor, which is past the end:
    two script errors (the Java's `ArrayList.get` threw: an original bug,
    Appendix), then the list's draw moves the cursor back (with its sound).
    `store_weapon_sell` sells it.
  * Text. Measured: the prices right-aligned to 985 at size 20 (25 px lower
    on the Weapon Store's lists), the confirm's price to 630 at 22, the card
    store's numbers right-aligned in bold 26 (x + 118 / 116, the shadow
    first) and the current card's at 28 (x + 128 / 126). Sizes: 22; 20 for
    prices; 26 (the bless list, each row's cost, the help text, "Total
    cost") and 30 ("Cost"); 40 ("x 5 merges to"). Bold only in `drawDeck`.
  * Variants by call site: plain (`drawAllChildren`: every root, the Weapon
    Store's categories, the confirm lists, the Church's lists; `drawChildren`:
    the Weapon Store's categories beside an equipment list, the Church's
    root beside the bless page), price + `down` (the Weapon Store's equipment
    lists; the sell lists in their bounding boxes, 370 to 550, bar at 978),
    price (the Inn's root and its trade list, bounding box 147 to 270: no
    price on the maps). MenuList's price variant draws what `drawWithPrice`
    draws (the name, then "<price> gp" at size 20 right-aligned to 985, the
    size back to 22): identical (parity below).
  * Images in parts. `LevelUpBar.drawStatic` draws `emptyBar.png` whole and
    `blueBar.png` twice and `overlay.png` once in parts
    (`GameTexture.drawPart` with percent 1, `drawPartRange` 0 to p1, p1 to
    p2, 0 to p2): the quad from `int(x + 200 × 1.7 × low)` to `int(x + 200
    × 1.7 × high)`, `int(y)` to `int(y + 34)`, the texture's u from low to
    high (the images are 165 × 25, drawn 340 × 34). A TextureRect of that
    rect with an AtlasTexture of that region, the first node tried, drew the
    bars' antialiased left ends (x 185 to 197 of every bar) 1–5/255 apart
    (17 on one pixel), in all 17 bless page shots: Godot's region rect does
    not sample the texture quite as the legacy triangles do. `LevelBar`
    draws the legacy quad instead (`Graphics.place_image_part`'s corners
    and texture coordinates, `canvas_item_add_triangle_array`, as
    `EmotionBubble`): exact. A zero-width part (p1 = 0, or p1 = p2 after the
    blessing) draws nothing either way.
  * Not reachable, so not covered: "Can't merge that card." (`CANT_MERGE`):
    the merge deck holds only the kinds whose `enabled` is true (five or more,
    `canBeMerged`, level below 3), so CROSS on a card of it always confirms
    (the Java does the same); for the same reason the merge page never shows
    a level 3 card without its preview: the page is without a preview only
    when it is empty (`store_card_merge_last`). `CardStore.drawMergedCard`
    and the Church's "Resurrect" (plan Appendix).
  * Coverage the plan missed: `dialog_card_store` already showed the card
    store's buy page (Alares at level 0: five cards, one line) and its merge
    page with the preview (three kinds; levels 1 and 2), the numbers and the
    card info.
  * The mini-games share: `MenuHand` (now also as images:
    `place_hand_image`), the button icons (`HelpLine`), the dim (the Fade
    node on UI) and the box (`MenuBox`): entry above.
* **Coverage.** The probe (prints in `Building.draw` with the store and its
  modes and fade, each store's `draw3D`, the confirm boxes, `MenuNode.draw`
  with its flags, cursor, bounding box offset and fix-up while a store
  draws, `MenuScrollBar.draw`, `Deck.drawDeck`, `LevelUpBar.drawStatic`,
  the Church's hands, `HelpText`, the dates, the Inn's gift, "Paused" and
  AutoPlay's shot) over every case: the stores in 50 shots of 6 cases
  (`stores`, `dialog_card_store`, `dialog_store_fade`, `tutorial_store`,
  `zazo_night_0`, `zazo_night_1`): every root list (the Inn's with its
  price, the Church's with Bless greyed), the Weapon Store's fade in and
  out, both stores' tutorials, and (not in the plan) the card store's buy
  page and merge page in `dialog_card_store`. Not shown: any Weapon Store
  list below the root, a confirm, a scroll bar, the bless page, the save
  list, the Inn's trade list or prize, "Paused" over a store, the other
  stores' fades. Eight new cases (143 shots): `store_weapon_buy` (Zazo:
  the categories, the weapons with prices and comparison, the hand moved,
  the buy confirm moved, a purchase, Borealis's greyed Iron Armlet and "No
  one can equip that.", the armours greyed after the console's `gold 100`,
  "You can't afford that!", "Paused" over the confirm and over the list),
  `store_weapon_sell` (Alares: the five weapons in their bounding box,
  scrolled, wrapped both ways, the sell confirm kept and confirmed, the
  last weapon sold: the fix-up, the shields and armours), `store_card_buy`
  (Dellna at level 1: 31 cards on five lines, the fade-in, the deck moved
  and scrolled, grey cards after `gold 14000`, "You can't afford that!", the
  confirm moved and cancelled, a purchase, the fade-out), `store_card_merge`
  (the console's `give card` for twelve more kinds: 16 kinds on three lines,
  the scroll bar, previews of level 1 and 2 cards, the confirm moved and
  cancelled, a merge), `store_card_merge_last` (the Start save: one merge
  leaves the page empty), `store_inn` (the fade-in, the rest confirm moved
  and cancelled, the trade list of five maps scrolled, a prize, the traded
  map greyed, "Paused", a night's rest: the fade-out and the wait),
  `store_church_save` (the fade-in, the save list "Empty", a save to Slot 2
  and its game-clock date, "Tutorial - Levels", the fade-out),
  `store_church_bless` (Dellna, `--status=churchbless.tut:1`: the five pages
  of the bless tutorial, the bless page, the blue marker moved, the green
  one chosen and moved both ways, the next rows, "Done" and the blessing on
  each row, the page when done). Goldens: `st1gold` (417 cases, 7,817
  shots; its old cases identical to the baseline and to `cafter2`, shots,
  logs and per-case error and leak lines), `st1gold2` (the new cases again:
  143 of 143 identical, logs and error lines too).
* **Built** (ARCHITECTURE section 14, "The stores"): the nodes `LevelBar`,
  `BlessPage`, `BlessRow`; the bridge members `Graphics.place_image_part`,
  `show_fade`'s layer (the confirm dim: a Fade node on UI),
  `AbstractPage.show_pieces`, `StartPage.show_info`,
  `MenuHand.place_hand_image`, `place_hand_with_color`,
  `LevelUpBar.place_static`, `HelpText.place_top_layer`,
  `AbstractCard.place_at`'s level, `Building.show_standard`,
  `AbstractStore.draw_dim`, `show_box`, `_show_confirm_box`,
  `CardStore._show_merge_preview`, `Church._show_bless`; the stores' call
  sites switched to the menu's twins (`draw_list`, `draw_title`,
  `draw_help`, `draw_info`, `EquipPage.show_status`, `show_equip`,
  `Deck.show_deck`, `MenuScrollBar.show_bar`, `SaveSlots.show_dates_under`);
  flags `--legacy=dim`, `bless`; the console's `gold` and `give card`;
  `tools/check_all.gd` skips folders with a `.gdignore` (project copies in
  `tools/parity/out`).
* **Parity** (tolerance 0 everywhere; the final code, 417 cases, 7,817 shots;
  the node run is `st2node`; "the store cases": the 14 cases that draw a
  store, by the probe, 222 shots):
  * golden (`st1gold`) vs. nodes, every case: 7,817 of 7,817 shots
    identical, all 417 logs identical, the same error lines in every log
    (2,421 errors, 3 script errors: `store_weapon_sell`'s two and an older
    case's one; the exit leak reports only in the five `effects_*` cases,
    as before);
  * the stores' flags (`--legacy=menu_frame,menu_list,menu_text,status,deck,
    dim,bless`) vs. nodes on the store cases: 222 of 222, logs and error
    lines identical (and vs. the golden); each flag alone vs. nodes and vs.
    the golden on the store cases: `menu_frame`, `menu_list`, `menu_text`,
    `status`, `deck`, `dim`, `bless` each 222 of 222, logs and error lines
    identical;
  * every flag on (`--legacy=title,game_over,menu_list,menu_frame,menu_text,
    status,deck,automap,dim,bless`, every case) vs. the golden: 7,817 of
    7,817, all logs and error lines identical (the legacy paths and the
    frame without nodes are unchanged);
  * the baseline's check: the menu's flags on every case of the golden's
    code vs. the golden: 7,817 of 7,817, logs and error lines identical;
  * the new cases recorded twice: 143 of 143, logs and error lines
    identical; no exit leak report in them.
  * No tolerance was needed. The one difference on the way was the first
    `LevelBar` (a TextureRect with an AtlasTexture region): 202 to 240
    pixels of the 17 bless page shots, up to 5/255 (17 once), on the bars'
    antialiased left ends (Facts); drawn as the legacy quad it is exact.
    The first node run of every other store case was identical.
* **Frame rate** (normal runs: no `--seed`, windowed, one at a time, the
  shipped saves (`APPDATA` a scratch folder); AutoPlay's `fps=` every 0.5 s
  for 11 s, the first second dropped; legacy (the stores' flags) → nodes,
  median and range):

  | Where | Capped | Uncapped |
  |---|---|---|
  | The Weapon Store's weapons with the comparison (Zazo; the status, the item, two lists) | 60 → 60 | 858 (830–868) → 1,526 (1,513–1,530) |
  | The card store's buy page (Dellna at level 1: 14 cards shown, the card info, the scroll bar) | 60 → 60 | 585 (578–588) → 1,211 (1,190–1,226) |
  | The Church's bless page (Dellna: three bars and rows, the help text) | 60 → 60 | 459 (454–462) → 863 (857–866) |

  The legacy drew every glyph and image each frame (the help text's about 70
  words, the deck's cards and balls, the status's attributes); the nodes
  keep their glyphs and rects.
* **Still legacy** in the stores: the state, the input and the timing (step
  C: decisions 3 and 6, phase 4.3's input wrapper); the `draw(g)` methods
  (the twins run there); `CardStore.drawMergedCard` (never called) and the
  Church's "Resurrect" branch (no menu entry). The keeper's dialog, the card
  info, the tutorials, the Inn's prize message, the mode fade and "Paused"
  are phase 3's nodes. With the flags off nothing of a store frame is drawn
  through `Graphics`: a run of the 14 store cases with prints in
  `Graphics._drawText` and `_emit2D` during the stores' draws found no
  legacy text or quad in 12,451 store frames.
* **Found on the way:** a TextureRect with an AtlasTexture region does not
  draw a part of an image as the legacy quad does (the bars' antialiased
  ends up to 5/255, Facts): `LevelBar` draws the legacy quads (12). Selling
  a sell list's last entry reads past its end (two script errors; an
  original bug, Appendix). "Can't merge that card." is unreachable
  (Appendix). The plan's "no shot of the card store's deck or merge page"
  was wrong (`dialog_card_store`). Project copies in the session scratchpad
  lost their old files to Windows' temp cleanup while the disk was full: a
  golden recording failed half-way and was redone from a copy in
  `tools/parity/out/_gold` (12, HANDOFF); `tools/check.sh` compiled that
  copy until `check_all.gd` skipped `.gdignore`d folders. The free memory
  at idle was 7 GB: an 8-job recording crashed 11 runs (12).

**Results of the mini-games (phase 4.2's rollout, part 3,
`docs/phase4_2_minigames_prompt.md`; conventions in docs/ARCHITECTURE.md
section 14, "The riddles").** The fade's port bug fixed first (its own
change, new goldens), then step B for the eight riddle kinds with the menu's
and the stores' nodes; the legacy riddles keep the state, the input and the
timing.

* **Baseline** (on 735eaee8): `tools/check.sh` 0 failed (497 scripts);
  goldens of the 417 cases (`r0base`, 7,817 shots), identical to the stores'
  node run `st2node` shot for shot, log for log and in every case's error and
  leak lines (3 script errors, 2,421 errors, the exit leak reports of the
  five `effects_*` cases); every phase 4.2 flag (`--legacy=title,game_over,
  menu_list,menu_frame,menu_text,status,deck,automap,dim,bless`, every case)
  vs. `r0base`: 7,817 of 7,817, all logs and error lines identical. Recorded
  with 4 jobs (5.5–6 GB free at idle).
* **The fade's port bug** (Appendix; `RiddleGame.update` rounds each step to
  a 32-bit float, `_toFloat`): the fade-in ends at 1.0000001 after 10
  updates (was 1.1 after 11), the fade-out after 9 (was 10). Goldens of every
  case on it vs. `r0base`: the 36 old shots that show a riddle differ (every
  one open: no old shot showed a fade), the other 7,781 shots, all 417 logs
  and every case's error lines are identical. The 36, explained pixel by
  pixel (`sheet_fadefix.png` in `tools/parity/out/_work` had them side by
  side): outside the riddle's image only the dim changed, its alpha fade ×
  .3 from .33 to .30000004: every differing pixel there is lighter after the
  fix, by at most 8/255 (.03 × 255; the bright ones round a little off the
  linear estimate); inside the image the opaque texels hide the dim and are
  unchanged (all of `hate1.png`, an RGB image: no pixel differs), the
  translucent ones (the parchment's edges, `iceriddle.png`, `back.png` and
  the tiles' edges) took the image's alpha 1.1 before and 1.0000001 now
  (up to 23/255), and Hate's digits' antialiased edges, drawn at the fade,
  changed with it (up to 16/255). Cesadur's text (at the labyrinth's fade)
  and the hands (after `finishText`'s colour) did not change. The one update
  less of the fade-out shows in no old shot (none during it; the riddle
  leaves the labyrinth one frame earlier, and every later shot and log line
  is the same).
* **Facts** (deliverable 2; the probe over every case), where they add to or
  differ from the prompt and the mini-games entry above:
  * The frame. A riddle starts in the labyrinth's update (CROSS on the
    riddle object: `Riddle.activate` → `enterRiddle`: `push` hides the
    minimap, which slides out, and the mission) and is drawn the same frame
    at fade 0 (nothing shows: the dim at 1 draws nothing, the image at alpha
    0); the labyrinth draws its scene, the back weather pass, the riddle's
    `draw` (empty, once its `initDraw`, empty too), the front weather pass
    over it (`show_weather_over`), the minimap, then in 2D the mission (no
    riddle floor has one), the dialog (never shown with a riddle: the
    riddle's `dialog.setDS` gets an empty list, and the labyrinth's `dialog`
    stays null), the riddle's top layer, the top-layer items (none in any
    probed riddle frame) and the mode fade (the labyrinth's fade value is 1
    in every riddle frame: nothing). "Paused" and "game pad lost" are drawn
    over it (Transition), but neither stops it: as in the Java, `GameCore`
    only draws them, so a riddle goes on fading in under "Paused" and reads
    its input under both (the pad lost menu's DOWN moved a puzzle's cursor
    too; Appendix). The riddle ends in the update its fade-out goes below 0
    (`exitRiddle`, `pop`); that frame draws the labyrinth.
  * Order per kind: the dim (the fade image, black in every probed frame,
    scaled ×8 over the screen at alpha fade × .3), `setColor(1, 1, 1, fade)`,
    the image (`RiddleLoader`'s, scaled: `resultBack.png` 608 × 337 at 1.12,
    `hatetest.png` at 1.7, `iceriddle.png` at 1.2, `14.png` at 1.12, the image
    riddles' and `back.png` at 1); then the puzzles' tiles (125 or 100 px,
    filling `back.png`'s inner square; a Puzzle's free slot has no image),
    and their marker (the 129 × 129 `4x4single.png` 2 px round the cursor's
    tile, over its neighbours' edges; `horizontal`/`vertical.png` over the
    cursor's row or column); Aegis's six lines a page and Grivera's page
    (centred at 512 from y 250, 50 apart; Silent Ruin's hint 35), black, size
    28, not drawn on the way out; Hate's nine digits and its code (size 36,
    black, at the fade; "_ _ _ _ " centred at y 500, the trailing space
    measured too), its hand (45 × 40 at x − 40, y − 25: over the digit's
    first pixels); Cesadur's four words and its pool (each letter and "__"
    2 px under it, 28 px apart, size 24: the size earlier drawing left, in
    every probed frame), its letter hand (hidden until the first CROSS),
    then its word hand (one of them dimmed in the letter or word mode), its
    help (four icons centred 28 px left of their labels at y 510, "Exit"
    overlapping its icon by 4 px, as the menu's help lines).
  * State changes in the draws: none of the game's (the fade, the cursors,
    the hands' places and dims change in `update`); the GL and text state as
    listed in ARCHITECTURE section 14. What the riddle starts from: the
    colour of the minimap's arrow `(1, .85, 0, 1)`, the font size and text
    colour earlier frames left (24, or the 28 and 36 the riddle's own text
    left), and the alpha test of the frame: `GREATER .1` on the floors whose
    weather (Forest of Hate, Mysterious Forest) or save point (Omnious Hall,
    Temple of Aegis) drew before it (`setAlphaFunc(.1)`), so the dim's
    first three frames (alpha .03 to .09) are dropped there. What it leaves: the colour `(1, 1, 1,
    fade)` after an image riddle or a puzzle, `(1, 1, 1, 1)` after the text
    kinds and Cesadur; the size and the black text carry into the next
    frame, whose 2D sets its own before it draws (the minimap's colour comes
    first; the walls and objects are lit and ignore the current colour).
  * Text: centred by `calcAlignCenter` at 512 (Aegis's and Grivera's lines,
    Hate's code), at `startText`'s alpha: 1 (Aegis), the riddle's fade
    (Grivera, Hate), the labyrinth's fade value (Cesadur: 1 in every probed
    frame). Cesadur's `setColor(0, 0, 0, .3)` before its pool is the GL
    colour, which the port's text ignores (`Graphics.drawMultiString` uses
    the text colour and alpha): the pool is drawn as the words.
  * Solved: the 4 × 4 magic square on its first move (tickets/triage.md
    R1; its tiles are never scrambled: 16 of 16 in place), Hate's 8145 and
    Cesadur's four words each set their hinder door's status 0 → 1
    (`InventoryButton.updateDoorStatus`) and fade out.
  * Found: `Puzzle` scrambles before its free slot is set (an original bug,
    Appendix); the probe saw 1 of 15 tiles in place and the free slot at
    (3, 3).
* **Coverage.** The probe (prints in `RiddleGame.drawTopLayer` with the kind,
  fade, dim, colour, font size, text colour and alpha, each kind's
  `drawTopLayer` with its state, the tiles drawn and in place, the hands, the
  labyrinth's frame around it and the state the riddle leaves, the solved
  doors, "Paused", "game pad lost" and AutoPlay's shot) over every case: the
  riddles in 36 shots of the 9 `dungeon_riddle_*` cases, every kind open at
  fade 1 (Grivera's ten pages and Aegis's second page already turned, the
  plan did not list them); no shot of a fade, a solved riddle, Cesadur's
  letter mode or Hate's code. Ten new cases (266 shots): `riddle_image` (Mysterious
  Forest's image: every frame of the fade-in and fade-out),
  `riddle_aegis_pages`, `riddle_grivera_pages` (the fades, every page),
  `riddle_silent` (Silent Ruin's hint), `riddle_puzzle_moves` (the marker
  wrapped, tiles slid), `riddle_rubics_moves` (rows and columns shifted,
  both markers), `riddle_rubics19_solved`, `riddle_hate_code` (TRIANGLE on
  the empty code, 1234 reset, 8145), `riddle_cesadur_word` (the word hand
  moved, SQUARE on the empty words, the letter pool, a letter picked and
  undone, SUN, EARTH, MOON, WATER, both hands dimmed in turn, SQUARE), the
  last three printing their door's status before and after (the console's
  `trigger`), `riddle_paused` (a 5 × 5 Puzzle: "Paused" during the fade-in,
  "game pad lost" and its menu). Each kind's fade-in and fade-out is shot
  frame by frame (`wait 16`): 10 frames in (.1 to 1.0000001), 8 out (.88 to
  .04). Goldens: `r1gold` (427 cases, 8,083 shots), `r1gold2` (the new cases
  again: 266 of 266 identical, logs too, no error line). No dev hook was
  needed.
* **Built** (ARCHITECTURE section 14, "The riddles"): no node; the bridge
  members `RiddleGame.draw_dim`, `multi_line`, `multi_centered_line`,
  `RiddleLoaderImage.place` (the image's quad for `LevelBar`), `Tile.place`,
  `CesadurRiddleText.place`, `Letter.place`; the flag `--legacy=riddle`; the
  riddles use `dim` and `menu_frame` too.
* **Parity** (tolerance 0 everywhere; the final code, 427 cases, 8,083 shots;
  the node run is `r3node`; "the riddle cases": the 19 `dungeon_riddle_*`
  and `riddle_*` cases, 348 shots):
  * golden (`r1gold`) vs. nodes, every case: 8,083 of 8,083 shots
    identical, all 427 logs identical, the same error lines in every log (3
    script errors, 2,421 errors; the exit leak reports only in the five
    `effects_*` cases);
  * `--legacy=dim,riddle,menu_frame` vs. nodes and vs. the golden on the
    riddle cases: 348 of 348, logs and error lines identical; each flag
    alone (`dim`, `riddle`, `menu_frame`) vs. nodes and vs. the golden: 348
    of 348 each, logs and error lines identical;
  * every flag on (`--legacy=title,game_over,menu_list,menu_frame,menu_text,
    status,deck,automap,dim,bless,riddle`, every case) vs. the golden: 8,083
    of 8,083, all logs and error lines identical;
  * no exit leak report in the riddle cases (none before either).
  * No tolerance was needed. The one difference on the way: the riddle's
    image as a TextureRect of `place_image`'s scaled rect (the first node
    run of the riddle cases: 132 of 348 shots, 1/255 on 1 to 127 pixels,
    18/255 on one pixel of `iceriddle.png`; every scaled image: 1.12, 1.2,
    1.7) — drawn as its legacy quad (`LevelBar`) it is exact (12); every
    1:1 image (tiles, markers, hands, `hate1.png`) and every text was
    identical from the start.
* **Frame rate** (normal runs: no `--seed`, windowed, one at a time, the
  shipped saves (`APPDATA` a scratch folder), `--no-encounters`; AutoPlay's
  `fps=` every 0.5 s for 11 s with the riddle open, the first second
  dropped; legacy (`--legacy=dim,riddle,menu_frame`) → nodes, median and
  range):

  | Where | Capped | Uncapped |
  |---|---|---|
  | The 4 × 4 sliding puzzle (The Great Ruins: the image, 15 tiles, the marker) | 60 → 60 | 570 (548–581) → 680 (668–685) |
  | Cesadur's anagram (Mt. Cesadur: 96 lines of letters and "__", two hands, the help line) | 60 → 60 | 582 (564–593) → 615 (603–621) |

  A smaller gain than the menu's and the stores': the labyrinth under the
  riddle (its 3D scene, the minimap) costs most of the frame.
* **Still legacy** in the riddles: the state, the input and the timing (step
  C: decision 3; decision 6 for the fade; phase 4.3's input wrapper); the
  `drawTopLayer` methods (the twins run there); `RotatePuzzle` is unused (it
  inherits `Puzzle`'s drawing and nodes; no case can show it). The
  dungeon around a riddle keeps the minimap on the 3D bridge (8.4); the
  battles' top layers are phase 4.4's. With the flags off nothing of a riddle
  is drawn through `Graphics`: a run of the 19 riddle cases with prints in
  `Graphics._drawText` and `_emit2D` while a riddle's top layer draws found
  no legacy text or quad in 4,439 riddle frames (with the three flags on,
  the same prints counted 90,360 texts and 9,947 quads in Cesadur's case
  alone).
* **Found on the way:** scaled-up images as TextureRects round a few pixels
  1/255 apart from the legacy quads (12, "Parts of images"): the riddle's
  image is a `LevelBar` quad. The Java's 32-bit `float` counts steps
  differently from GDScript's 64-bit floats (the fade's port bug; check
  other ported loops that step a float to a bound). `Puzzle`'s scramble and
  the pause that stops nothing are the Java's (Appendix).

**Closing phase 4.2 (done on 2026-11-07, `docs/phase4_2_close_prompt.md`).**
What deleting the phase's legacy paths and its eleven flags removes, per
flag (the list it was done from: a survey of the code after the mini-games;
the battles are `src/battle`, phase 4.4; *As built* below says where it was
wrong). "Dead" = no caller left once the flag is gone.

| Flag | Its legacy branches (call sites) | Dead with it | Stays, for |
|---|---|---|---|
| `title` | `TitleScreen`: the background and logo `drawImage`s, `SaveSlots.draw_dates_beside`, `drawWithShadow` (the description) | `SaveSlots.draw_dates_beside`; `_draw_dates` with `menu_text` | `Graphics.drawWithShadow`: the battles (`SpoilsScreen`, `ResultScreen`, `Attack`, `Clock`) |
| `game_over` | `GameOver`: the image's `drawImage` | — | — |
| `menu_list` | `TitleScreen`'s and `GameCore`'s (game pad lost) `drawAllChildren`, `AbstractPage.draw_list`'s `drawChildrenFreely` | `MenuNode.drawChildrenFreely`, `drawWithPrice`, `drawWithEquipment`, `drawWithNumber`, `Graphics.drawStringRightWithReg` (no game caller) | `MenuNode.draw`, `drawChildren`, `MenuHand.drawHand`, `MenuScrollBar.draw`: the Cheater (`Cheater.draw`, dev) — `MenuNode.show_children` fits it and has no caller yet |
| `menu_frame` | `AbstractPage.show_standard`'s, `draw_title`'s and `draw_help`'s legacy halves, `StartPage.draw_screen_shot`, `draw_info`; `Building.show_standard`, `WeaponStore.drawInfo`, `CardStore` (pieces 13 and 12, its info), `Church` (pieces, its info copy); `CesadurRiddle`'s help (through `draw_help`) | `AbstractPage.drawMenuBackground`, `drawMenuBackgroundStatic`, `Building.drawMenuBackground` | the pages' and Cesadur's `drawHelp` (the twin runs them against `HelpLineCapture`) |
| `menu_text` | `StartPage` (the Save list's dates, the saving box), `MapPage` ("Explored"), `HelpPage` (the difficulty text), `WeaponStore` (the sell confirm's line), `AbstractStore`'s confirm boxes, `Church`'s save dates | `SaveSlots.draw_dates_under`, `StartPage.drawConfirmBuyDialog`, `HelpPage.drawDifficulty` (`wrapText` stays: the twin uses it) | — |
| `status` | `StatusPage.draw_top`, `EquipPage` (`drawStatus`, `drawEquip`), `WeaponStore`'s | `EquipPage.drawStatus`, `drawChange`, `drawEquip`, `StatusPage.drawEquip` | — |
| `deck` | `DeckPage` (the titles, the decks, the scroll bars, the flying cards), `CardStore` (the decks, the scroll bars, the merge preview) | `Deck.drawDeck`, `Deck.drawCard`, `DeckPage.Animator.draw`, `AbstractCard.drawGrayCard`, `Graphics.drawStringRightAligned` (no game caller) | `AbstractCard.drawCard`: the battles (`ResultScreen`) |
| `automap` | `MapPage` (`drawAll`, `drawSingle`) | `MapPage.drawAll`, `drawSingle`, `LabyrinthMap.draw`, `LabyrinthNode.drawInMap`, `Graphics.drawSingleCenteredText` (only tools/render_test.gd) | the minimap's `LabyrinthMap.draw2`, `drawInSmallMap` (`MapRenderer`) |
| `dim` | `AbstractStore.draw_dim`, `RiddleGame.draw_dim` (`fadeOldSchool`) | — | `Graphics.fadeOldSchool`: the battles (`Screen`) |
| `bless` | `Church`'s bless page | `Church.drawHand`, `MenuHand.drawHandWithColor`, `LevelUpBar.drawStatic`, `HelpText.drawTopLayer`, `Row.drawRows`, `draw`, `drawIcon`, `Icon.draw`, `Graphics.drawStringSetSize`, drawImage's (low, high) part and `GameTexture.drawPartRange` | `LevelUpBar.draw` with drawImage's (percent) part: the battles (`SpoilsScreen`) |
| `riddle` | `RiddleGame` (the image), `AbstractPuzzle` (the tiles), `Puzzle`, `RubicsPuzzle` (the markers), `AegisRiddle`, `GriveraRiddle`, `HateRiddle`, `CesadurRiddle` (the texts, the hands) | `RiddleLoaderImage.draw`, `Tile.draw`, `CesadurRiddleText.draw`, `Letter.draw` | `MenuHand.drawHand`: the Cheater (above) |

* Effectively dead already: `StatusPage.draw3D` and `BestiaryPage.draw3D`
  (unreachable pages, Appendix) are the last callers of `StatusPage.draw`,
  `drawTop`, `drawAttributes`, `drawSlots`, `StartPage.drawInfo`,
  `drawScreenShot` and `MenuNode.drawAllChildren`; deleting the two pages'
  drawing (or the pages) frees them. `CardStore.drawMergedCard` and the
  Church's "Resurrect" branch draw nothing reachable.
* The Cheater (the console's `cheater`, dev only, unconverted) keeps the
  legacy list drawing (`MenuNode.draw` → `MenuHand.drawHand`,
  `MenuScrollBar.draw`) once every flag is gone; 12 of the 14 store cases
  pass through it, none shoots it. Switching it to `MenuNode.show_children`
  (a case shot first) frees that drawing too.
* What the battles need of it all: `Graphics.drawWithShadow`,
  `AbstractCard.drawCard`, `Graphics.fadeOldSchool` and `LevelUpBar.draw`
  (with drawImage's percent part); nothing of `MenuNode`, `MenuHand`,
  `MenuScrollBar` or `Deck` (their decks and scroll bars are their own:
  `AbstractDeck`, `BattleScrollBar`). The game pad lost menu over a battle is
  `MenuList` already.
* `Graphics` methods that lose their last game caller (`drawStringRightWithReg`,
  `drawStringRightAligned`, `drawSingleCenteredText`, `drawStringSetSize`,
  the (low, high) `drawImage`, `drawCenteredImage` after `menu_frame` and
  `menu_text`) are the emulation's API, which phase 5 deletes whole.
* Two comments are stale already: `StatusPage` and `StartPage` still say the
  stores keep `drawTop` and `drawScreenShot` until their part.
* The bridge members become the only paths (`AbstractPage.draw_list`,
  `draw_title`, `draw_help`, `StatusPage.draw_top`, `AbstractStore.draw_dim`,
  `RiddleGame.draw_dim`, `DeckPage`'s and `CardStore`'s `_draw_deck` and
  `_draw_bar` turn into plain forwards).
* The cases that cover each part (the parity results above): `title`,
  `game_over`, `menu_list`: the pilot's 17 cases (the `title_*` and
  `game_over*` cases, `dungeon_save_load`, `story_ana_reaction`,
  `story_someones_comming`, `newgame_to_forest`, `story_long`, `boss`,
  `pad_lost`), the menu's 285 and the store cases; `menu_frame`, `status`:
  the menu's 285 cases and the 14 store cases (Cesadur's help: the
  Cesadur riddle cases); `menu_text`: 10 menu cases and the store cases;
  `deck`: `dialog_deck_page`, `menu_pages`, `menu_deck_edit` and the card
  store's four; `automap`: the six map page cases; `dim`: the store cases with
  a confirm and the 19 riddle cases; `bless`: `store_church_bless`; `riddle`:
  the 19 riddle cases (`dungeon_riddle_*`, `riddle_*`). The closing changes
  no picture: every case before and after, identical.

*As built (2026-11-07):* every call site of the eleven flags is gone; the
twins are the only paths. In this order: the Cheater's shot first (a new
case, `cheater_menu`: its root, the cursor moved and wrapped, Buildings and
the 17 card stores, Villages, Stories and a chapter, "Paused" over it, back
to the village; 13 shots, recorded twice on the unchanged code: identical),
then flag by flag, then the dead code. Deleted (about 1,530 lines removed
and 400 rewritten or added, comments included; per flag, roughly):

| Part | Removed (about) | What |
|---|---|---|
| `title` | 20 | `TitleScreen`'s four branches; `SaveSlots.draw_dates_beside` |
| `game_over` | 3 | `GameOver`'s branch |
| `menu_list` | 60 | `TitleScreen`'s and `GameCore`'s branches; `AbstractPage.draw_list` (its 19 call sites call `MenuNode.show_children_freely`, `show_children` or `show_all_children`); `MenuNode.drawChildrenFreely`, `drawWithPrice`, `drawWithNumber`, `drawWithEquipment` |
| `menu_frame` | 90 | the branches in `AbstractPage` (`drawStandard`, `draw_title`, `draw_help`), `StartPage` (`draw_screen_shot`, `draw_info`), `Building`, `WeaponStore.drawInfo`, `CardStore` (pieces, info), `Church` (pieces, info), `CesadurRiddle` (through `draw_help`); `AbstractPage.drawMenuBackground`, `drawMenuBackgroundStatic`, `Building.drawMenuBackground`, `StartPage.drawScreenShot`, `drawInfo` |
| `menu_text` | 90 | the branches in `StartPage`, `MapPage`, `HelpPage`, `WeaponStore`, `AbstractStore` (the confirm boxes), `Church`; `SaveSlots.draw_dates_under`, `_draw_dates`, `StartPage.drawConfirmBuyDialog`, `HelpPage.drawDifficulty` |
| `status` | 190 | `StatusPage.draw_top` (its callers call `show_top`), `draw`, `drawTop`, `drawAttributes`, `drawSlots`, `_drawCharacterSlots`, `drawEquip`; `EquipPage.drawStatus`, `drawChange`, `drawEquip` and its static `x`, `y` (only `drawChange` read them); the branches in `EquipPage`, `WeaponStore` |
| `deck` | 140 | `DeckPage`'s titles, flying cards, `_draw_deck`, `_draw_bar` (the call sites call `Deck.show_deck`, `MenuScrollBar.show_bar`), `Animator.draw`; `CardStore`'s branches; `Deck.drawDeck`, `drawCard`; `AbstractCard.drawGrayCard` |
| `automap` | 90 | `MapPage.drawAll`, `drawSingle` and the branch; `LabyrinthMap.draw`; `LabyrinthNode.drawInMap` (the minimap's `drawInSmallMap` and the inventories' four-argument `drawInMap` stay) |
| `dim` | 20 | `AbstractStore.draw_dim`, `RiddleGame.draw_dim` (their call sites call `Graphics.show_fade` on the UI layer) |
| `bless` | 90 | `Church`'s bless branch and `drawHand`; `MenuHand.drawHandWithColor`; `LevelUpBar.drawStatic`; `HelpText.drawTopLayer`; `Row.draw`, `drawIcon`, `drawRows`; `Icon.draw` |
| `riddle` | 75 | the branches in `RiddleGame`, `AbstractPuzzle`, `Puzzle`, `RubicsPuzzle`, `AegisRiddle`, `GriveraRiddle`, `HateRiddle`, `CesadurRiddle`; `RiddleLoaderImage.draw`, `Tile.draw`, `CesadurRiddleText.draw`, `Letter.draw` |
| The Cheater's switch | 55 | `Cheater.draw` calls `MenuNode.show_children(g, Graphics.UI_LAYER)`; `MenuNode.draw`, `drawChildren`, `drawAllChildren`, `MenuHand.drawHand`, `MenuScrollBar.draw` lost their last caller |
| Dead code | 300 | `BestiaryPage` (the file), `StatusPage`'s page (its constructor, buttons, `draw3D`, `drawHelp`; the class keeps the twins and `extends RefCounted`), `MainMenu.initStatusPage`, `initBestiaryPage`, `checkEnemyInRange`, `AbstractPage.STATUS_PAGE`, `MenuValues.BESTIARY_STATS_X`/`Y`, the registry's `menu.BestiaryPage`; `CardStore.drawMergedCard`; the Church's "Resurrect" branch (`initResurrectMenu`, `fillResurrect`) |

The git history has all of it up to 9a9c2341. Kept: `Graphics`' API whole
(the methods no game code calls any more: `drawStringRightWithReg`,
`drawStringRightAligned`, `drawSingleCenteredText`, `drawStringSetSize`,
`drawCenteredImage` (the pages' `drawHelp` run against a `HelpLineCapture`),
the (low, high) `drawImage` and `GameTexture.drawPartRange`), and what the
battles call:
`Graphics.drawWithShadow`, `drawValueWithShadow`, `AbstractCard.drawCard`,
`Graphics.fadeOldSchool`, `fadeOldSchoolColorWhite`, `LevelUpBar.draw` with
drawImage's percent part (9.4). `BESTIARY_PAGE` stays (the help and map
pages use its layout), and so do `Help.gd` and `RotatePuzzle` (Appendix).
`tools/parity/parity.sh`'s examples name `--legacy=battle_effects` now.

Where the list above was wrong or short:
* `MenuHand.drawHand` does not stay for the Cheater: the Cheater's switch
  removed its last caller (with `MenuNode.draw`), as the Cheater's bullet
  foresaw; the riddle row's "Stays" is stale.
* There were no `CardStore._draw_deck` or `_draw_bar`: only `DeckPage` had
  the wrappers; `CardStore`'s branches were inline.
* `AbstractStore.draw_dim` and `RiddleGame.draw_dim` did not become
  forwards: they were removed and their callers call `Graphics.show_fade`.
  `StatusPage.draw_top` and `AbstractPage.draw_list` likewise; the wrappers
  whose body was the twin keep their names (`draw_title`, `draw_help`,
  `StartPage.draw_screen_shot`, `draw_info`).
* `GameTexture.drawPartRange` and the (low, high) `drawImage` are not dead
  code to delete: they are the emulation's API (phase 5).
* More dead code than listed: `EquipPage.x`/`y`,
  `MainMenu.checkEnemyInRange`, `MenuValues.BESTIARY_STATS_X`/`Y`,
  `AbstractPage.STATUS_PAGE`.
* The table's line references (close42_list.md) were right on the commit
  the closing started from; nothing had moved. The two stale comments
  (`StatusPage`, `StartPage`) went with the functions they were on.

**Parity of the closing** (2026-11-07; tolerance 0; 428 cases, 8,096
shots). Baseline `c42base` on 9a9c2341 plus the new case (recorded from a
project copy, 4 jobs, no failed run): identical to the mini-games' node run
`r3node` on its 427 cases (8,083 of 8,083 shots, all logs, every case's
script error, error and exit leak lines: 3, 2,421, the five `effects_*`
reports). `cheater_menu` recorded twice on the unchanged code: 13 of 13
identical. After the closing (`tools/check.sh`: 496 scripts, 0 failed; a
smoke set of 18 cases first, the title, the game over, the menu pages, the
automap, the stores, the bless page, the riddles, the Cheater and the game
pad lost menu: 322 of 322 identical), `c42after` vs. `c42base`: 8,096 of
8,096 shots identical (the Cheater's 13 on `MenuList` among them), all 428
logs identical, the same script error, error and exit leak lines in every
case (only the five `effects_*` cases print a leak report, as before). A
run of 18 cases that cover every removed flag with
`--legacy=title,game_over,menu_list,menu_frame,menu_text,status,deck,
automap,dim,bless,riddle` vs. `c42after`: 318 of 318 shots, logs and error
lines identical (a removed name is ignored). No tolerance, no difference.
The frame rate was not measured: only legacy paths and dead code were
removed, and the node paths that normal play runs are unchanged (the
Cheater, dev only, draws one `MenuList` instead of its legacy list). Only
`c42after` is kept in `tools/parity/out`.

### 9.3 Infrastructure

* **Game modes:** a `Game` autoload with a place registry generated from
  `main.bank` (mechanical), including the `land::`, `land<node>` and
  `air<node>` prefixes and the runtime changes from `updateNextPlaceFor`.
  * It keeps live suspended scenes, the previous/current pair, the loading
    gate, the exit-after-fade rule and the per-mode music policy.
  * About 40 `Organizer.getOrganizer()` call sites move over gradually.
* **Input:** InputMap actions for the PlayStation-style buttons, plus a thin
  wrapper that keeps `GameAction`'s three behaviours (press once, hold,
  repeat after 480 ms then every 90 ms). AutoPlay then injects through
  `Input.parse_input_event`.
* **Audio:** a Music autoload (intro `<Name>1.ogg` + loop `<Name>2.ogg`, Tween
  fades, the FAST/SLOW/HALF rules) and Music/SFX buses; today everything
  plays on Master. *Done (part 3; "Results of the audio part"): the
  autoload `Music` and `MusicTrack`, the gapless join by a queued
  transition, the fades every frame on the original's steps (not Tweens),
  the buses; the policy stays in `GameMode` until step C.*
* **Saves:** JSON (or a Resource) under `user://saves/`, plus a reader for
  the old text format so the 24 shipped `.sav` files still load. Add the
  "last save data" and autosave items from `TODO.md` here. *Done otherwise
  (part 4; "Results of the saves part"): the text kept as the format (the
  user's decision), with a schema (`docs/SAVES.md`), a version line and a
  round-trip check (`tools/saves/`); `Save.crypt` deleted. The autosave and
  the slot dates were COTZ-005's.*

**Prepared after closing phase 4.2 (2026-11-07).** What 4.3 touches, and
what checks it (counts as of the closing):

* **Input:** `src/input` (6 files, 573 lines): `GameAction`'s three
  behaviours, the keyboard and game pad managers (`InputKeyBoardManager`,
  `InputGamePadManager`, `GamePadController`, the lost pad's overlay),
  `FakeInputManager`; read through `gameActions[…]` at 130 places in 22
  files. AutoPlay presses the actions, so every parity case runs the input
  path: a wrapper over InputMap, with AutoPlay injecting
  `Input.parse_input_event`, must keep every shot and log line (key repeat
  included: the menu and store cases hold buttons). Seeded runs read no pad
  (`GameCore.init2`). No step B needs it; step C of every converted mode
  does (decision 3).
* **The `Game` autoload:** `Organizer` (289 lines), `GameCore` (175),
  `GameMode` (417), `GameModeQueue`, `ResourceLoader`; 49
  `Organizer.getOrganizer()` calls in 17 files. Every case's log has the
  mode and place at each shot (`mode=`, `place=`), so parity checks the
  registry and the switches; the developer console's jumps (`goto`, the
  Cheater, `--start`) go through `Organizer.jump_to`.
* **Audio:** `src/sound` (3 files, 335 lines: `SoundPlayer`, `OggStreamer`'s
  intro and loop, its fades). Parity runs are `--mute`: no case checks it.
  A log of the music and sound calls (name, time, fade) before and after,
  and the user listening, are the checks.
* **Saves:** `Save` (284 lines) and `Load` (489); 49 shipped `.sav` files
  under `maps/Banks` (13 at its top, 28 older ones in `testStarts`), and the
  tickets' saves, which the user edits by hand: the text format is a
  working tool. Deterministic runs read the shipped files
  and write `user://saves_deterministic/`: every `--load` case checks
  loading, `store_church_save`, `menu_start_save` and
  `title_continue_autosave` check saving and the slot dates. The format
  (JSON, a Resource, or the text kept with a schema) is a decision for the
  user.
* **Order inside 4.3:** the input wrapper and the autoload first (parity
  checks them; step C needs the wrapper), audio and saves after a decision
  each (neither changes a picture).

**How the game read input before the wrapper (phase 4.3's first part,
`docs/phase4_3_prompt.md`; 2026-11-22).** Where it adds to the list above or
differs from it:

* **Devices, and the OR the call sites depend on.** `GameCore.inputManager`
  (`InputManagers`) holds the devices in this order: the game pad
  (`InputGamePadManager`, only when a pad is connected at start and the run
  is not seeded: `GameCore.init2`), the ones Main passes (AutoPlay's
  `FakeInputManager`), the keyboard (`InputKeyBoardManager`). Each device
  has its own `GameAction` per button (16; the keyboard and AutoPlay's one
  more, never read). `GameCore.gameActions[button]` (built once,
  `getGameActions`) is a `GameActions` over the devices' objects in that
  order, and its OR is part of the behaviour: `isPressed()` asks the devices
  in turn and stops at the first that has the press (only that one is
  consumed); `isPressedDontReset()` is true while any device holds the
  button; `isReleased()` is true unless *every* device holds it. With
  AutoPlay (its device and the keyboard) `isReleased()` is always true, so
  `Village.checkGameInput` and `AirLandscape.checkGameInput` stop the moving
  player every update and the held direction moves it again in the same
  update (only pictures change, and the move sets them back; the airship's
  speed step is set again by `go`); with the keyboard alone it is false
  while the key is held. `changeBehavior`, `release` and `reset` reach every
  device; the pause (`GameCore._preDraw`) asks each device's Start
  (`hasStartBeenPressed`).
* **When a button repeats.** `GameAction`'s repeat (DETECT_AS_KEY_LISTENER:
  once, then after 480 ms every 90 ms) and a held NORMAL button seen again
  after a `reset()` both need `press()` to be called again while the button
  is held: the timer only arms it. The keyboard called it on a key's press
  and on every echo event (the OS's key repeat: here a 500 ms delay, then
  about 30 a second; `KeyboardDelay` 1, `KeyboardSpeed` 31), so a held key
  repeated at the first echo after 480 ms and then at the first echo 90 ms
  after the last (about every 100 ms). The pad presses its held buttons and
  releases the others at each poll: every 40 ms of game time, which at 60
  FPS is every third frame (50 ms: the accumulator restarts at 0), so a held
  pad button repeated after 500 ms and then every 100 ms. AutoPlay's device
  is pressed once per `press` or `tap`: **no case repeats**, and a held
  NORMAL direction that a mode resets stays unseen until it is pressed
  again. "Key repeat included" (above) was wrong: parity cannot check the
  repeat (the probe in the results lists the holds that would repeat).
* **Behaviours.** Every button starts DETECT_INITAL_PRESS_ONLY; only the
  directions change, by mode (`initGameMode`'s and `resumeWith`'s detection
  mode: `Values.DETECT_ALL` is NORMAL, `DETECT_INIT` press-once,
  `DETECT_AS_KEY` key-listener): NORMAL in a village, on the world map and
  the airship, in a boss battle area, and in a labyrinth resumed from the
  menu (`Labyrinth.resume`, the Java's too: a labyrinth's directions repeat
  until its menu was left once, then they are held; a quirk, kept);
  key-listener in a labyrinth (`init`), the menu and the riddles;
  press-once in battles, stores, the title, the game over, cutscenes and the
  Cheater, and on the world map and the airship when resumed. Besides:
  `BattleManager.init` makes Right and Left key-listener (the hand),
  `Church` makes them NORMAL (the blessing's swing), a village's question
  dialog makes the directions press-once and NORMAL again, the "game pad
  lost" overlay makes them press-once and switches them back
  (`changeBehaviorBack`). `resetAllGameActions` (every amount to 0): a
  labyrinth's every step and turn, the world map's and the airship's
  `init`, every resume (`setSuspended(false)`); the world map's arrival at a
  node `resetAll`; its and the airship's loaders `releaseAll`; the console
  releases every button when it opens.
* **Reads.** The 130 `gameActions[…]` in 22 files: 115 `isPressed`, 4
  `isPressedDontReset` (Circle: `Main._fast_cutscene`, the village sprint;
  R2 and L2: the battle's flee), 2 `isReleased` (above), 6
  `changeBehavior`, 1 `changeBehaviorBack`, 1 `reset`, 1 `release`; besides
  `MenuStarter` (Triangle, Square) and `hasStartBeenPressed`. The four
  `isPressedDontReset` are the only reads of a held state. L1R1 and L2R2
  (9, 10) have no key or pad button (the legend and the menu use the
  indices for icons).
* **Frames.** Godot delivers the OS's events (the keyboard) before the
  frame's `_process`: `Main._input` → `InputManagers.handleEvent` → the
  keyboard's actions. `Main._process` then: the game clock; AutoPlay's update
  (its presses straight into its device; `key` and `type` parse key events
  into Input's buffer, delivered in the next frame); the devices' poll (the
  pad); `Scheduler`; the music; `Organizer.update` (the modes read their
  buttons; three times while Circle is held in a cutscene, forty when it is
  skipped); the draw (`GameCore.testDraw`: Start's pause, the pad lost
  menu's Up, Down and Cross); the shots; the deterministic timers.
* **Main's, the console's and the keyboard's own keys.** `Main._input` takes
  Alt+Enter (full screen, also while the console is open; the game never
  sees it) and passes no event to the game while the console is open or a
  text box has the focus. The console opens on §, ` or F1 (keycode,
  physical keycode or character, in `DebugConsole._input`, before Main's)
  and releases every button. The keyboard maps keycodes (the layout's Latin
  keys); Escape quits (`GameCore.exitGame`) and F toggles full screen on a
  press (not an echo); 6, 7 and 8 save to E1 to E3 (`Save.save_game_in`,
  COTZ-005). The original's cheat input (Space + Down, Shift + 0) is gone
  since COTZ-006, and its members had no caller (`InputManager`'s `mode`,
  `cheat`, `value`, `isCheating`, `getCheat`, `hasSelectBeenPressed`,
  `hasSelectDownBeenPressed`; `InputManagers`' too and its `getManager`).
* **The pad.** Only the first pad connected at start
  (`Input.get_connected_joypads()[0]`); one connected later is read after
  the overlay's "Try to reconnect". Its fixed layout: Y, B, A, X are
  Triangle, Circle, Cross, Square; the shoulders L1 and R1; the triggers L2
  and R2 past 0.5; Back is Select; Start; the d-pad and the left stick past
  0.5 on each axis (diagonals) the directions. `connectionLost()` is true
  when the pad's device is gone (or after the console's `padlost`), and
  `GameCore.testDraw` shows the overlay, whose menu takes Up, Down and
  Cross.
* **AutoPlay.** `press`, `tap` and `release` call
  `FakeInputManager.pressButton` and `releaseButton` inside
  `AutoPlay.update`, before the game's update of the same frame (a `tap`'s
  release at the start of a later update). No script sends `key` or `type`;
  none presses L2 (no case flees). A probe over every case (HEAD, headless:
  each frame, the holds of AutoPlay's device; `out/_work/
  probe_input_patch.py`, `probe_input_report.py`) found no hold of 480 ms or
  more in the menu, a store or a riddle (their scripts tap: 120 ms); the
  long holds are village walks (337, NORMAL), labyrinth walks (66: Up for
  700 ms in `battle.txt` and the battle cases, key-listener), Triangle in
  labyrinth battles (70, press-once) and the airship (8). A device that
  pressed held buttons again (the keyboard's way) would change 32 cases:
  66 holds would repeat, in 5 (`battle`, `battle_spoils`, `dungeon_tunnel_battle`,
  `newgame_to_forest`, `tutorial_battle`: a second step 480 ms into the
  700 ms) and 49 turns seen again after a labyrinth's reset in 27 (the
  `dungeon_door_*`, `dungeon_riddle_*` and `dungeon_battle_*` cases).

**Results of the input wrapper (phase 4.3, part 1; 2026-11-22).** Every
button goes through the InputMap; the 130 call sites are unchanged
(ARCHITECTURE section 16 has the conventions).

* **Baseline** (on e16bdb01): `tools/check.sh` 0 failed (494 scripts); the
  446 cases (`i0base`, 11,656 shots) identical to `z2after` shot for shot and
  log for log, with the same script errors (3), errors (2,421) and exit leak
  lines (16) in every case. From a project copy, 3 jobs, 34.5 minutes at 4.7
  GB free; every case exited 0.
* **Built.** `project.godot`'s `[input]`: the 14 buttons (`triangle` …
  `left`, today's keys, pad buttons, the triggers and the left stick, dead
  zone 0.5) and `quit`, `fullscreen`, `emergency_save_1` to `_3`.
  `InputManager.BUTTON_ACTIONS` (the `GameMode` constants to the actions)
  and `press_actions` (an event that is a button's action presses or
  releases it). The keyboard: key events through the actions, echo events
  ignored, every held key's button pressed again each frame (`poll`: the
  repeat on the game clock, 483 ms then every 100 ms at 60 FPS; not while
  the console or a text box has the keys, `Main.keys_reach_game`). The pad:
  the same 40 ms poll and lost pad, its buttons from the actions' pad events
  (`GamePadController._is_action_held`). AutoPlay: `InputEventAction`s
  through `Input.parse_input_event` and `Input.flush_buffered_events()`
  (Input hands a parsed event over in the next frame otherwise: checked
  headless), into `FakeInputManager`, its own device (kept: the devices' OR
  is behaviour, above; it presses once, so nothing repeats, as before);
  `key` and `type` are sent at the end of AutoPlay's update, so a flush
  never hands them over early. New AutoPlay commands `keydown` and `keyup`
  (a held real key: the keyboard's path with its repeat). `Main._input`
  keeps the console's and text boxes' gate for key events only (AutoPlay's
  action events pass, as its direct presses did).
* **Deleted** (the closing; `--legacy=input` kept them until then): the
  keyboard's key map (`keyMap`, `mapToKey`, `_getKeyAction`, `_keyPressed`,
  `_keyReleased`), the pad's fixed layout (`getButtons`' fifteen reads,
  `getXYStickDir`, `DEADZONE`, the stick's merge in `InputGamePadManager.
  poll`), `FakeInputManager.pressButton` and `releaseButton` (AutoPlay
  injects), and the cheat input's dead members (`InputManager`'s `NORMAL`,
  `CHEATING`, `mode`, `cheat`, `value`, `isCheating`, `getCheat`,
  `hasSelectBeenPressed`, `hasSelectDownBeenPressed`; `InputManagers`' same
  four and `getManager`). The git history up to e16bdb01 has them. A grep
  for every removed name finds none. Kept: `GameAction` and `GameActions`
  whole (the call sites' API until step C), the three device classes (their
  names are the menu's icon choice, `AbstractPage._isGamePadManager`), the
  lost pad and `padlost`, `Load.setupForTest`'s fake device (a Java test
  main).
* **Parity** (tolerance 0): a 25-case smoke set first (626 shots) vs. the
  baseline: identical. The wrapper on every case (`i1node`) vs. `i0base`:
  446 cases, 11,656 shots identical, 0 log fails, the same script, error
  and leak lines in every case (3, 2,421 and 16 in all); `--legacy=input`
  (`i1leg`) vs. `i0base` and vs. `i1node`: the same, identical. After the
  closing: the smoke set again (626 shots) and every case (`i2after`, the
  final code) vs. `i0base`: identical, the same counts. Every run exited
  with 0 (446 of 446 in each set). No case could check the repeat (none
  repeats), so the normal runs did:
* **Normal runs** (no `--seed`, windowed, one at a time; `out/_work/norm`,
  a copy with prints): the menu's root list with Down held as a real key
  (`keydown`): pressed, then repeated 483 ms later and every 100 ms after
  (the shot before the `keydown` stalled its frame 250 ms, so the key was
  held 1,255 ms: eight repeats); with `--legacy=input` an injected key
  never repeats (no echo events), as expected; Down held as AutoPlay's
  button: one press in both. A battle on Forest Path with the keys 1 and 3
  held: the party fled in both (`Battle.flee` 249 and 843 calls before its
  0.2 % chance hit). No pad was connected (`pads=[]`): a headless check
  injected pad events on device 0 (`Input` records them) and compared
  `getButtons` through the actions with the fixed layout for every button,
  each axis at ±0.49, ±0.5, ±0.51 and ±1 and the d-pad with the stick: 0
  mismatches. The lost pad's overlay with a real unplug is left to the user
  (no pad).
* **Where the plan was wrong or short:** "key repeat included" (no case
  repeats; a device that repeated would change 32 cases); the keyboard's
  repeat was the OS's echo, gated by `GameAction`'s 480 ms and 90 ms, not
  `GameAction`'s timer alone; the pad is polled every 50 ms at 60 FPS, not
  40; `GameCore.init2`'s comment had a wrong mechanism (an idle pad releases
  only its own actions; rewritten); the devices' OR (`isReleased()`) is part
  of the behaviour, so AutoPlay keeps a device of its own; "About 40
  `Organizer.getOrganizer()` call sites" (9.3's first list) are 49.
* **Found on the way:** `Input.parse_input_event` hands an event over in the
  next frame's event processing (a flush hands it over at once); a shot's
  readback stalls its frame (about 250 ms in a normal run), so a key sent
  right after a shot arrives late. By the code (no pad to try it): "Use
  keyboard instead" drops the pad's device but not its actions from
  `GameCore.gameActions` (built once), and a lost pad is no longer polled,
  so a pad button held when the pad was lost stays held for
  `isPressedDontReset` (Circle's sprint, R2 + L2) until the game restarts
  (the Java's; kept).

**Prepared after the input wrapper (2026-11-22): the `Game` autoload, the
questions for audio and saves.** Counts as of the wrapper's closing
(`out/_work/game_autoload_survey.md` has the survey with its line
references).

* **What the autoload takes over.** `Organizer` (289 lines, `extends
  GameCore`, the static `Organizer.o`): main.bank's places (`mainInfo`), the
  place asked for last (`nextPlace`), the current and previous modes, the
  suspended stack (`GameModeQueue`, 32 lines), `jump_to` and `open_cheater`,
  the frame (`update`; `draw` with the loading gate). `GameCore` (175): the
  input devices, `testDraw` (Start's pause, the pad lost overlay),
  `exitGame`, `setFullScreen`, static state. `GameMode` (417): each mode's
  fade, music, input behaviours, exit and suspend, the scene API.
  `ResourceLoader.gd` (235, class `GameResourceLoader`): the case-insensitive
  paths and main.bank's parser; everything loads synchronously (no thread, no
  deferred load). The 49 `Organizer.getOrganizer()` calls in 17 files
  (Cheater 14, AutoPlay 7, GameMode 4, Village 4, VillageStory 4, MainMenu
  3, Battle 2, StartPage 2, one each in Graphics, InputKeyBoardManager,
  Labyrinth, HinderDoor, IfDoor, TimeMission, MapPage, VillageStoryTimeLine
  and GameCommands): `getPreviousMode` 12, the Cheater's `setNext` 12 (dead:
  `update` overwrites `next`), AutoPlay's field reads 7, `getInformationFor`
  5, `getCurrentMode` 4 (one is `Graphics`' text alpha: the mode's
  `fadeValue`), `getNextSuspendedMode`, `updateNextPlaceFor`,
  `deleteSuspended` and `overwritePreviousMode` 2 each, the console's
  `_organizer()` 1. Besides: Main's own `organizer` field (it reads the
  suspended queue at exit) and the console's and AutoPlay's field reads
  (`mainInfo`, `nextPlace`, `currentGameMode`).
* **The place registry.** `maps/Main/main.bank`: 601 places (450 labyrinth
  floors' marks and saves, 83 cutscenes, 56 villages, 6 boss areas, 3 world
  maps, the title, the airship's world, the game over), `var` substitutions,
  names lower-cased with `_` as spaces (`Organizer.convert`). The prefixes:
  `land::<music>::<node>` (sets the static `Landscape.music_`), `land<node>`
  (the world map whose place index has the node), `air<node>` (the airship);
  both write `startNode` into main.bank's shared dictionary, even for a mere
  check (`GameMode`, `Battle` and the console's `goto` call
  `getInformationFor` to check), and `updateNextPlaceFor` (HinderDoor's
  missions, IfDoor's first use) overwrites a place's `nextPlace` there;
  loading a game undoes neither. A mode number becomes a class through
  `Values.getClassMap` (five entries name classes that do not exist:
  `story.Story`, `StorySequence`, `store.Library`, `House`,
  `villages.Landscape`). The menu, the stores, a villager's story and the
  Cheater come from `switchGameMode`, not from main.bank; battles and riddles
  are a labyrinth's sub modes (`labDrawable`), a boss area's battle its own.
* **The rules to keep.** The loading gate (a new mode updates and draws only
  after it has loaded; `Organizer.draw` ends the loading, the image queue
  being always empty; only a village's `delay` could hold it, and main.bank
  sets none). Previous and current (`_initNext`). The suspended stack (the
  menu, the stores and houses, a villager's story suspend; going back pops
  it, or swaps current and previous when it is empty). Exit after the fade
  (`done` is set in the draw when the fade ends; `update` calls `finishOff`
  before it reads the exit mode and the place: the title loads the game
  there). `jump_to` (no `finishOff`, no fade, the suspended stack kept, an
  autosave on Easy and Medium unless the title or the menu is left; the
  Cheater's picks and `--start` do not go through it). The music (a mode
  keeps the previous mode's player for "continue" or the same track; leaving
  fades out at SLOW, 2500 ms, and kills unless the next place continues;
  suspending pauses and resuming resumes at FAST, 1500 ms; the menu fades the
  mode's music to HALF).
* **What parity checks.** `AutoPlay._state` reads two fields,
  `currentGameMode` and `nextPlace`: every shot's and log's `mode=` and
  `place=` (`place=` is the place asked for last: `""` in the menu, a store
  or a villager's story, and after going back from one). The cases switch
  through every kind of mode, the console's jumps (`goto` 10 times in
  the scripts, `boss` 5, `teleport` and `savepoint` once; `cheater` 13) and `--start`,
  `--load`, `--start-node`, `--start-time`, `--status`.
* **What an autoload meets.** Static state: `Organizer.o`, `GameCore`'s,
  `GameMode.mute`, `MainMenu.menu`, `ImageHandler`'s current and secondary
  mode, `Load.labyrinthPosition`, `Landscape.music_`, `Village.fromHouse`,
  `VillageLoader.staticStartPos`. `ClassRegistry` lists `organizer.Game`,
  `FPSAnimator`, `GraphicUI` and `Screen`, whose files do not exist (the
  Java classes Godot replaced): `organizer.Game` goes before an autoload
  named `Game`. No autoload exists yet. Dead: `Organizer.getGameMode`,
  `continueMusic` and the branch it guards, `GameCore.enterCheat` and its
  statics, the Cheater's `setNext` calls and its Battle and Landscape tests.
  An unknown `land<node>` fails (a null world into a typed variable).
* **Order and size.** (1) The dead code and the ghost entries (S). (2) The
  registry: main.bank read once into typed places (the `var`s, the
  prefixes), the runtime changes (`startNode`, `updateNextPlaceFor`) as an
  overlay instead of writes into the parsed data, with today's effects kept
  (a check leaves `startNode` for the next read: parity tells) (M).
  (3) The `Game` autoload: the Organizer's state and switch rules, Main's
  start flags, the 49 calls and the field reads (`Game.current_mode`,
  `Game.next_place` …), `place=` keeping its meaning (M). (4) Later, with
  step C: the rules out of `GameMode` (logic in the draw, the fade's `done`)
  (L). Parts 1 to 3 are one session (M), parity on every case (`mode=`,
  `place=`, every shot); no picture changes.
* **Audio: questions for the user** (no case checks it, parity runs are
  `--mute`; a log of the music and sound calls before and after, and
  listening, are the checks):
  1. The fades: `OggStreamer` steps the volume every 100 ms (the original's
     fade thread); a `Music` autoload with Tweens fades every frame over the
     same times (FAST 1500 ms, SLOW 2500 ms, HALF 0.6). Tweens (recommended),
     or the 100 ms steps kept?
  2. The intro and the loop: `<Name>1.ogg` plays once and `<Name>2.ogg`
     starts when it ends (a gap of up to a frame). Gapless
     (`AudioStreamPlaylist` or `AudioStreamInteractive`), or as now?
  3. Buses: everything plays on Master. Music and SFX buses (recommended),
     and volume options in the menu now or later (a new UI)?
  4. The switch policy (continue, the same track, FAST, SLOW, HALF): kept
     exactly (recommended), or retuned?
  5. The check: a dev `--audio-log` printing every music and sound call
     (name, game time, fade, volume), compared before and after on every
     case, then you listening to a list of transitions. Enough?
  6. `TODO.md`'s audio items (the world map's water sound, two tracks at
     once at the Zodiac place after the shadow bosses, the cards' and hits'
     sounds): inside the audio part, or tickets after it?
* **Saves: questions for the user** (`Save` 284 lines, `Load` 489; a save is
  about 3,550 text lines, mostly `node` and `status`; 49 shipped `.sav`
  files under `maps/Banks`: 13 at its top, 28 in `testStarts`, 8 in
  per-person folders; 9 in `tickets/`, which you edit by hand):
  1. The format: the text kept, with a written schema and a round-trip check
     (load, save, the same text: recommended, the hand edits stay as they
     are); JSON; or a Godot Resource?
  2. If JSON or a Resource: convert every shipped and ticket save once and
     drop the text reader, or read both?
  3. The 28 `testStarts` saves and "Slot 2" and "Slot 3" (an older data
     version; loading them asserts for each missing labyrinth node), and the
     per-person folders (`Hampus`, `Jonas`, `Selle`, `Recording`): keep,
     fix or delete?
  4. A version line in the header (so a later format can still read today's
     files)?
  5. `Save.crypt` (an obfuscated copy, uncalled in the original too): delete?
  The plan's "last save data" and autosave items are done (COTZ-005: save
  anywhere, the autosave, the slot dates); `TODO.md` has none left.
* **Recommended next: the `Game` autoload** (`docs/phase4_3_game_prompt.md`):
  parity checks it on every case, and it needs no decision if the registry
  stays main.bank read at start (decision 5 keeps the `.bank` files as the
  data; "generated from main.bank" in the list above would add a resource
  file to keep in step). Step C of the battle instead if decisions 3, 6 and
  8 are made first; audio and saves after their answers (each S–M, no
  picture changes); phase 5 after step C.

**How the Organizer worked before the autoload (phase 4.3's second part,
`docs/phase4_3_game_prompt.md`; 2026-11-25).** Where it adds to "Prepared
after the input wrapper" or differs from it:

* **The keys written at run time.** `getInformationFor` wrote `startNode`
  into main.bank's shared dictionary of the world (`land<node>`,
  `land::<music>::<node>`: the world map whose index has the node) or of
  `airworld` (`air<node>`: any key that begins with "air", `airworld` itself
  too, which is the place `Save.place_for` gives the airship) at every
  lookup, the checks too: `GameMode._fadeOutGameMode`'s music check, the two
  in `Battle.checkIfEnemiesAreDead`, the console's `goto`, `village` and
  `_place_on_floor`. `land::` also set `Landscape.music_` (`setInfo`) at every
  lookup; the data has one such place (Forest Path's door
  `land::continue::forest_of_reil--deep_forest-mark0`). The only readers of
  `startNode` are `Landscape.init`, `LandscapeLoader.init` and
  `AirLandscape.init`, each right after the lookup that wrote it (`_checkNext`
  → `init`): `getInfoForNextPlace` (the path without main.bank) never hands
  out a world, only a building's info or a villager's story's. So no read
  depends on an earlier write, except a world map entered by its own name
  (the console's `goto world0.map`): it starts at the node the last lookup
  left (a script error when none did). Kept. `nextPlace`
  (`updateNextPlaceFor`: `HinderDoor.enter` gives a mission's next place the
  door's, `IfDoor` the true case's the false case's, once) is read by
  `GameMode.initGameMode` whenever that place is entered later, in this game
  or another one loaded in the same session. `time` (`--start-time`) went on
  a duplicate of the first place's info only.
* **Who writes into the dictionaries handed out.** No one but the
  Organizer: `VillageLoader.init`, `Landscape.init` (when `music_` is not
  normal) and `BossBattleArea.enterBattle` copy before they write, and
  `VillageScene` writes `VillageLoader`'s copy. The modes that keep the
  dictionary (`infoMap`) read only `name`, `music`, `landname` and
  `villageName` from it later, never `startNode` or `nextPlace`. A new
  dictionary per lookup, with the run-time keys applied, therefore reads as
  the shared one did.
* **The frames of a switch.** `Organizer.update`, from
  `Main._update_organizer` (one update a frame, three while Circle is held in
  a cutscene, forty while one is skipped; the repeats stop when the mode
  changes or loads): the exit (checkExit, finishOff, the exit mode, `next`,
  the next place, `getInfoForNextPlace`) and the new mode's `init` happen
  inside that update. The console's `jump_to` and `open_cheater` run in
  `DebugConsole._input` for a typed line (Godot's event processing, before
  `Main._process`) and inside `AutoPlay.update` for AutoPlay's `console`
  (before the devices' poll and the update): the new mode is made there, the
  frame's update skips it (loading), the draw ends the loading and draws it.
  `--start` and `--load` make the first mode in `Main._ready`. A mode made in
  a frame's update draws in that frame (the draw's `loadingDone`) and updates
  in the next; `Main._sync_world` shows its scene at the end of that frame.
* **Statics that hold a mode or the Organizer.** `Organizer.o` and
  `MainMenu.menu` (the last menu, never cleared). `ImageHandler`'s current
  and secondary mode and `GameEventListener.mode` hold mode numbers;
  `Landscape.music_`, `Village.fromHouse`, `VillageLoader.staticStartPos`,
  `Load.labyrinthPosition` and the stores' `testInfo` (the Cheater's) hand
  state to the next mode. `Main._exit_tree` cleared the Scheduler, freed the
  backend's items, the scenes of the current, previous and suspended modes
  that were not in the tree and the dungeon materials, then `ExitCleanup`
  (every loaded `class_name` script's statics and every node's script
  variables: it cleared the Organizer's fields, Main's `organizer` being one).
* **The console's and the Cheater's ways in.** The console
  (`GameCommands`): the current mode (`_mode`, most commands), checks
  through `getInformationFor` (`goto`, `village`, `_place_on_floor`),
  `jump_to` (`goto`, `teleport`, `savepoint`, `boss`, `look`, `village`; `boss`
  and `look` set `Load.labyrinthPosition` first), `open_cheater` (`cheater`),
  main.bank's places (the completion of `goto`, `_place_on_floor`,
  `_door_names`) and `nextPlace` (`status`). The Cheater is a mode
  (`open_cheater`: `exitWithoutFading(CHEATER)`; the mode left becomes the
  previous one, not suspended), not a `switchGameMode` (9.3's list had it
  so); its picks `exit(mode)` and its `checkExit` reports the mode at once
  (no fade), so `update` reads `next` from `shouldGetInfoFromMain` (its
  twelve `setNext` were overwritten); the stores get their info through the
  `setTestMap` statics (`next` false), built by `getStoreInfo`, which makes a
  whole `Village` from the village's info. Circle at its root goes back.
* **`GameCore`'s parts.** Statics: `screen` (Main), `inputManager` and
  `gameActions` (the devices: `GameMode` copies them per mode, Main,
  `AbstractPage`, `Load.setupForTest`, the console, `HDTuner`), `paused`
  (`Time`), `exitGame` (Escape), `setFullScreen` (F, Alt+Enter). `testDraw`:
  Start's pause (`_preDraw`, only when the mode is pausable), the Organizer's
  draw, `checkError`, the game pad lost overlay and its menu, or "Paused".
  Only the Organizer used the instance part and the virtuals (`update`,
  `draw`, `isPausable`); `enterCheat` with `strings`, `values`, `zeroTime`
  and three counters were dead.
* **The class map.** The five entries without a class cannot be reached with
  the shipped data: no village scene has a "library" door; "house" doors
  exit as `VILLAGE`; story doors and a villager's "exit" sequences name a
  place, so main.bank's mode replaces the exit mode (`next` is true), and no
  villager's sequence is "exit" alone. `BattleTest` was reachable only from
  the Cheater's "Battle Test", whose entry is commented out.
* **Also dead:** `Database.openAllRoads` and `getStoredKeys` (the cheat
  input's and `enterCheat`'s), `Cheater.doCheat` (the cheat input, gone
  since COTZ-006), `Values.init` (empty; the Organizer's call).
* **The target layout** (built as proposed, ARCHITECTURE section 17): the
  autoload `Game` (`main/Game.gd`, new code) with `current_mode`,
  `previous_mode`, `next_place`, `places`, the suspended stack
  (`next_suspended_mode`, `suspended_modes`, `delete_suspended`), `start`,
  `update`, `draw`, `jump_to`, `open_cheater`, `is_pausable`, `release`; the
  registry `PlaceRegistry` (`main/PlaceRegistry.gd`, new code: main.bank read
  through the legacy tokenizer into typed places; `resolve`, `info_of`,
  `info_for`, `get_place`, `all`, `update_next_place_for`, the run-time keys
  as an overlay); `GameCore` kept as a legacy class without the Organizer
  above it (the devices stay its statics until step C; its overlays are
  `preDraw` and `drawOverlays`, which `Game.draw` calls around the mode's
  draw); `Organizer.convert`, `convertKeepCase` and `convertBack` (71 calls in
  26 files: the names of places, statuses, enemies, items) move to
  `Values`; `GameModeQueue` becomes `Game`'s typed array.

**Results of the Game autoload (phase 4.3, part 2; 2026-11-25).** The
Organizer is the autoload `Game` and main.bank's places are `PlaceRegistry`'s;
every switch and every case is as before (ARCHITECTURE section 17 has the
conventions).

* **Baseline** (on dbb27a2c): `tools/check.sh` 0 failed (494 scripts); the
  446 cases (`g0base`, 11,656 shots) identical to `i2after` shot for shot and
  log for log, with the same script errors (3), errors (2,421) and exit leak
  lines (16) in every case. From a project copy, 3 jobs, 35 minutes at about
  5 GB free; every case exited 0.
* **The dead code and the ghost entries** (step 2, its own change):
  `Organizer.getGameMode`, `continueMusic`, `continueMeusic` and the branch
  in `_initNext`, `setNext` and the Cheater's twelve calls, `_convertChars`,
  the second `classMap`, `Values.init` and its call; `GameCore.enterCheat`
  with `strings`, `values`, `zeroTime` and the counters; the Cheater's
  "Battle Test" and "Landscape Test" branches, `setLandTest`,
  `shouldGetInfoFromMain_` and `doCheat` (the cheat input's, gone since
  COTZ-006), and with them `Database.openAllRoads` and `getStoredKeys`;
  `BattleTest.gd` (reachable only from "Battle Test") with
  `Values.BATTLE_TEST` and `LANDSCAPE_TEST`; the five `Values.getClassMap`
  entries without a class; `ClassRegistry`'s `organizer.Game`,
  `FPSAnimator`, `GraphicUI`, `Screen` and `battleTest.BattleTest` (and
  their rows in `docs/class_map.tsv`). A grep for every removed name finds
  only the docs' history. A 37-case smoke set (793 shots; the title, a
  village, the stores, the menu, the world map, the airship, labyrinths, a
  battle, a boss, riddles, cutscenes, the IfDoor cases, the Cheater, the
  console's goto) vs. the baseline: identical, the same error lines.
* **The registry** (step 3): `main/PlaceRegistry.gd` (new code, 197 lines):
  main.bank read once at start through the legacy tokenizer (its parse left
  `GameResourceLoader`, which no longer extends `AbstractMapLoader`), typed
  places, `resolve`, `info_of`, `info_for`, `get_place`, `all`,
  `update_next_place_for`, the run-time keys as an ordered overlay; the
  Organizer and the console's place lists used it. A headless probe against
  the old parse and `getInformationFor` (`out/_work/probe_registry.gd`):
  every place, every world map node through `land`, `LAND` (case),
  `air`, `land::night::` and `land::continue::`, the worlds by their own
  names after those lookups, the one `land::` place of the data, null, "",
  an unknown place and `nextPlace` changes (with and without a parsed
  `nextPlace`): 2,603 checks, 0 differences, key order included. Every case
  (`g2reg`) vs. the baseline: 446 cases, 11,656 shots identical, 0 log
  fails, the same script, error and leak lines in every case.
* **The `Game` autoload** (step 4): `main/Game.gd` (new code, 262 lines;
  `project.godot`'s `[autoload]`): the Organizer's state, switch rules,
  loading gate, `jump_to`, `open_cheater`, update and draw, and Main's start
  flags (`start`). The 49 `Organizer.getOrganizer()` calls and the field
  reads (Main's, AutoPlay's seven, the console's) go through it; `place=`
  is `Game.next_place`. `GameCore` (176 → 154 lines) is no longer a base
  class: its statics (the devices, `paused`, `exitGame`, `setFullScreen`)
  stay, `testDraw` is `preDraw` and `drawOverlays` around the mode's draw
  (`Game.draw`). `Organizer.convert`, `convertKeepCase` and `convertBack`
  (71 calls in 26 files) are `Values`'; `Organizer.reset()` was
  `Database.reset()` (`Load`). Deleted: `Organizer.gd` (289 lines),
  `GameModeQueue.gd` (32; a typed array in `Game`); the git history up to
  dbb27a2c has them. `Main._exit_tree` frees the out-of-tree scenes as
  before, `ExitCleanup` reaches the modes through the `Game` node, then
  `Game.release` drops them (the Organizer's fields were cleared there).
* **Tools** (found on the way, the user chose the fix): a `--script` run
  compiles its script before Godot registers the autoloads' names, so the
  ten tools that name game classes failed with "Identifier not found: Game"
  (12 compile errors each), `_initialize()` instead of `_init()` or not.
  Each is a launcher at its path with its command line and header, its code
  in `<tool>_job.gd` (a `RefCounted`: `run(tree)`, `tree.quit()`,
  `tree.root`; `dungeon_preview`'s launcher forwards `_process`);
  `check_all.gd` works in `_initialize()` and checks `main/` too. Every tool
  run before (from a copy of step 3) and after (step 4) on the same inputs
  (both previews, the four remake tools on `alares-diorama` and `Alares`,
  build included, the three art tools' dry runs, `particles_to_scenes` on
  one system, a contact sheet): the same exit codes and error lines, every
  output file identical byte for byte. A headless `--script` run starts in
  about 2.7 s instead of 0.25 s (the autoload loads the game's scripts).
* **Parity** (tolerance 0): a smoke set (the same 37 cases) and every case
  (`g3game`) vs. the baseline: identical: 446 cases, 11,656 shots, 0 log fails, the same script, error and
  leak lines in every case (3, 2,421 and 16 in all); every run exited with
  0 (446 of 446 in each set). Every set from a project copy, 3 jobs, about
  35 minutes at 5 GB free.
* **Normal run** (deliverable 4): no `--seed`, the music on, windowed, an
  empty APPDATA of its own; the same AutoPlay script on the baseline's code
  and on the new one, twice each (`out/_work/norm_game.txt`,
  `norm_game.sh`): the title's New game (Easy), the prolog's three cutscenes
  skipped, the Forest of Reil, the menu and back, `goto Alares`, the
  Cheater's weapon store and back to the Cheater, `goto landAlares`,
  `boss Grivera`, `goto Title Screen`, Continue (the autosave the boss floor
  wrote), then a real Escape. The 19 states (mode, scene, place) in the same
  order in all four runs; every run quit by the Escape with exit code 0, no
  script error. Each prints the same exit leak report (861 objects, 2
  resources), the old code too: a pre-existing cycle of a normal run with
  the music on (not chased; a ticket). The one line in another place, a
  world map scene's "freed" message, moved with the frame timing (the
  previous mode is held by the music's `Scheduler.waitUntil` until its
  music faded; one run of each code had either order). An export (debug,
  the copy of the new code) starts at a floor, a village, the world map and
  the title with no script or parse error (`--start`, `--load`); its 616
  missing images of Alares' Hilda are the old code's export's too (a
  ticket: source runs have none).
* **Where the plan was wrong or short:** the registry is not "generated from
  main.bank" (decision 5: read at start); the music policy stays in
  `GameMode` (the plan's first list gave it to the autoload); the Cheater
  comes from `open_cheater`, not `switchGameMode`; `ImageHandler`'s modes
  are mode numbers, not modes; the console's checks write `startNode` too,
  and the only read that sees a check's leftover is a world map entered by
  its own name; `GameCore` cannot simply go (its statics are the legacy
  devices); an autoload's name is unknown to scripts that `--script`
  compiles (the tools), and every `--script` run instantiates it.
* **Found on the way:** the five ghost entries are unreachable with the
  shipped data (no "library" door in any scene; "house" doors exit as
  `VILLAGE`); `check.sh` did not compile `main/`; a normal run with the
  music on leaks 861 objects at exit (the old code too); an export misses
  Hilda's images in Alares (the old code's too).

**Prepared after the Game autoload (2026-11-25): audio next.** Neither 9.3's
audio and saves questions nor decisions 3, 6 and 8 are answered yet, so this
is a recommendation: **audio** (`docs/phase4_3_audio_prompt.md`, with 9.3's
recommended answers filled in as its decisions, to change before running
it).

* **Why audio before saves.** Audio has the user-visible gains (a gapless
  intro to loop, fades every frame instead of 100 ms steps, Music and SFX
  buses for volume options later) and needs a check of its own that parity
  cannot give (its runs are `--mute`, which makes no music player at all):
  an `--audio-log` of every music and sound call, recorded on every case
  with the music on and Godot's Dummy audio driver. The switches are
  `Game`'s now, so the music policy `GameMode` applies at each switch has
  one caller to follow. Saves change no picture and have working parity
  checks already (every `--load` case, `store_church_save`,
  `menu_start_save`, `title_continue_autosave`); the recommended format (the
  text kept, with a schema, a version line and a round-trip check) is small
  and can follow.
* **What audio meets.** `OggStreamer` (243 lines): fades in 100 ms steps of
  game time with the law `volume ± step × (1 + 2 × volume)`, a second fade
  of the same track ending the first (`fadeThreads`), pause, resume and
  kill, the intro's `finished` starting the loop (a gap of up to a frame).
  `SoundPlayer` (69): a pool of 12 players, the volumes, everything on
  Master. `GameMode`'s policy (`_initMusic`'s "continue" and same-track
  reuse of `Game.previous_mode`'s player, the start after the previous one
  faded down and the mode loaded, `_fadeOutGameMode`'s SLOW kill unless the
  next place continues, suspend and resume at FAST, `switchMusic`), the
  menu's HALF, the battle's and a cutscene's own players
  (`VillageStoryTimeLine`). 189 `playSound` calls; four `OggStreamer.new`.
  A second autoload is instantiated in every `--script` run too (the
  "Tools" rule of ARCHITECTURE section 17 applies).
* **Then:** saves after the user's answers; step C of the battle once
  decisions 3, 6 and 8 are made (the switches through `Game`, the input
  through the InputMap); phase 5 after step C (plan 10: `Game` gets its own
  `_process`).

**How the music and sounds worked before the `Music` autoload (phase 4.3's
third part, `docs/phase4_3_audio_prompt.md`; 2026-11-28).** Where it adds to
"Prepared after the Game autoload" or differs from it:

* **A track** (`OggStreamer`, 243 lines): `res/Music/<name>1.ogg`, looked up
  without regard to case (`GameResourceLoader.resolve`; a warning for a
  missing name unless it is "" or "No Music"), and `<name>2.ogg` looped
  after it, or the first part looped when there is no second. 93 tracks, 64
  with a second part, every file 44.1 kHz stereo; the shortest intro is
  Fire's (16.05 s), most last about a minute. The player (an
  `AudioStreamPlayer` on Master under Main's `Audio` node) is made at the
  first `play` when the file exists, at volume 0, then set. `play(fadeIn,
  begin)` starts the stream, paused unless `begin` (and the track is not
  muted: a `musicVolume` of 0); every caller passes `fadeIn` false (its 2.5 s
  fade in never ran). The loop part started from the intro player's
  `finished` signal, which Godot emits in the frame after the audio thread
  ended the playback: a gap of a frame or more, and, with the Dummy driver
  too, at a time of the wall clock, not the game's.
* **The fade** (`fade(mode, ms, target, then)`): a target equal to the
  volume fades nothing; only `then`'s resume, pause or kill happens, at
  once. Otherwise a fade of the same file that is still running, any
  track's (the key is the intro's path), ends first with its own `then` (a
  pause or a kill happens then); `mode` FADE_IN fades in, anything else out
  (the cutscenes' 0, "no fade", too); RESUME plays at once; then every
  100 ms of game time (Main's elapsed time, accumulated; the first step
  100 ms after the call: the Java's thread stepped at once, then slept),
  the fade ends if the target is reached (in: volume ≥ target, out: ≤;
  then the pause or the kill), else `volume ± 50 / (0.9 × ms) × (1 + 2 ×
  volume)`. So the volume ends a step past the target and the length is
  not `ms`: from 0.9 to 0 FAST (1,500) ends at 1,500 ms at −0.023 (heard
  as 0), SLOW (2,500) at 2,400 ms; FAST in from 0 at 1,600 ms at 0.960;
  the menu's SLOW fade to 0.36 at 1,200 ms (0.349) and FAST back at 800 ms
  (0.918); a store door's FAST fade to 0.36 at 800 ms; the battle's
  1,000 ms at 1,000, its 4,000 ms at 3,800. `ms` 0 jumps at the first step
  (in: to the target; out: to 0, whatever the target).
* **"HALF" is 0.4 of full, not 0.6:** `SoundValues.HALF` is 0.6 × 0.9 =
  0.54, but `GameMode.setMusicMode` turns a fade out's length into its
  target (0.9 − 0.54): the menu (`MainMenu.init`, SLOW), a riddle
  (`Labyrinth.enterRiddle`, SLOW) and a store door's FADE_TO_HALF
  (`Village.setFade`, FAST) fade the music to 0.36. `Labyrinth.leaveBattle`
  passes `SoundValues.NORMAL` (−1) as the length: target 1.9, reached at the
  first step: the battle's music is killed 100 ms later, unfaded.
* **Pause, resume, kill.** Pause is `stream_paused`; resume clears it (and
  plays again if the player stopped); `exit()` stops and frees the player.
  A killed track still answers: the policy fades killed tracks (the fade
  counts down and does its `then`) and asks them `isFadingDown`. The
  streamers with a player or a fade (`_active`) are stepped by `tickAll` in
  `Main._process` after `Scheduler.process`, before the game's update;
  `stopAll` runs at Escape (`GameCore.exitGame`) and at the window's close
  (`NOTIFICATION_WM_CLOSE_REQUEST`), not at AutoPlay's `quit` or
  `--quit-after-ms` (the tree frees the players). `Main._exit_tree` clears
  the Scheduler first (the music's waits hold modes), `ExitCleanup` the
  statics (`fadeThreads`, `_active`). Dead: `isPlaying`, `mute_`, `play`'s
  fade in, `GameMode.isMuted`; `ClassRegistry` and the class map listed
  five sound classes Godot replaced (`ALWrapper`, `CachedUrlStream`,
  `OggDecoder`, `Sound`, `VorbisInputStream`).
* **Who makes and keeps a track.** `GameMode._initMusic` (every mode's
  `initGameMode` with music: main.bank's `music` and `musicVolume`, or the
  mode's own info): unless `GameMode.mute`, the previous mode's track when
  that mode has one and the name contains "continue" or is the previous name
  (the name is taken too); none for "No Music"; else a new track, played
  (`Scheduler.waitUntil`) once `Game.previous_mode` is not fading its music
  down and this mode has loaded. In a labyrinth battle the previous mode is
  the labyrinth's (the battle is a sub mode): the battle's music starts in the
  next frame while the labyrinth's fades out over 1,000 ms (both are heard). A
  cutscene's (`VillageStory.init` sets `Game.previous_mode` to its own village
  first) starts at once too, over the place's fade out
  (`dungeon_door_if_door_story`: Prepare For War from 4.3 s, Fire Cavern faded
  until 6.1 s). `_fadeOutGameMode` (once, in the draw while leaving): not when
  suspended; going back to a suspended mode with the same music keeps it, a
  next place with `::continue::` keeps it; else a different next music (not
  null, not "continue") or none fades out at `musicFadeOutSpeed` (SLOW; the
  Inn sets FAST) and kills. `setSuspended`: suspending pauses at FAST,
  resuming resumes at FAST to 0.9; the menu's `switchGameMode` does not pause
  (it fades to 0.36 instead, and leaving it resumes); a village resumes its
  music unless in a house or inside, a world map always. `exitWithoutFading`
  kills the mode's track at once (the console's jumps and the Cheater's
  opening; the menu and the Cheater have none). `switchMusic` (a boss area's,
  from the battle's "Level Up" after the last enemy, a boss's last words ("No
  Music") and an enemy's `music` effect; a labyrinth's `notifySwitchMusic`
  does nothing, so "Level Up" plays only in boss areas) fades out, waits,
  kills, plays the new one (without a track: after the fade's time).
  `dontFadeBattleMusic` hands the battle's track to the starter, which the
  next place continues. A riddle fades to 0.36 and back (SLOW). The Inn's
  night: the sleep sound once the music faded down.
* **The cutscenes' own tracks** (`VillageStoryTimeLine`): a music event
  with index 0 fades the story's track; the others make one track per
  song (a ".wav" song is a sound effect): played (paused unless the play
  mode is NORMAL or RESUME), then faded to 0.9, its volume (no fade: a
  cutscene's track never fades in, only its `then` happens); later events
  fade to 0.9 or 0. The overwrite events hand a track to the village or the
  story, so the next mode continues it.
* **`--mute` is not "no player":** `GameMode.mute` (`--mute`, or the
  settings' MUTE_MUSIC, which nothing sets: `settings` lines read only
  `fps`, `resolution` and `fullscreen`) keeps `_initMusic` from making
  tracks, but `switchMusic` and the cutscenes' tracks ignore it (the
  Java's too): the parity cases played boss areas' "Level Up" and the
  cutscenes' songs on the real device, and every sound effect.
  `HelpPage`'s "Set Music Vol" and "Set SFX Vol" compare other names and
  do nothing (Appendix); SOUND_EFFECTS is never off.
* **Sound effects** (`SoundPlayer`, 69 lines): `playSound` skips null and
  ""; the stream is cached by name (".wav" added when missing; a warning
  for a missing file); a pool of 12 players on Master (an idle one, else
  the oldest); volume 1, Blizzard's 0.7; `playSoundWithRandom` (the battle
  cards' hits: name + 1…n, `J.randInt`). 124 `SoundPlayer.playSound`
  calls in 39 files (9.3's "189" counted every `playSound`).
* **What the cases play** (the audio log on the baseline's code, `a1alog`,
  below): music in 432 of the 446 cases, sound effects in 372 (1,999 sounds of
  72 names, the menu's most: Navigate 486, Back 381, Enter Menu 305), neither
  only in `dialog_prison_cell`; 592 tracks opened (72 names: Alares 41, The
  Berca Desert 26, The Theme of Demons 24, Battle 23 …), 791 fades (778 ended,
  31 of them cut by another fade of the file; 13 still ran at the quit), 50
  fades to the volume a track had, 41 pauses, 31 resumes, 141 kills. The 14
  cases without music start where the place has "No Music" (the Ice Cavern's
  and Menthu's Lair's throne rooms, the prison cell, Vincent's office,
  Menthu's attack) or at a world map by `land::continue::` with nothing to
  continue (`world_east_night`, `world_night`): a track named "continue" (no
  file: a warning), as in three cutscene cases started by `--start`; the files
  "greattemple" (2 cases) and "Berca Wind Sound" (1) do not exist. Three long
  cases reached an intro's end in wall-clock time (`loop`:
  `battle_effects_demolish`, `battle_effects_image`, `battle_texts`).
* **The target layout** (built so; ARCHITECTURE section 18): the autoload
  `Music` (`main/Music.gd`: `open`, `tick` from `Main._process` where
  `tickAll` was, `stop_all`; it owns the players, on the Music bus, and
  builds the streams); a track is a `MusicTrack` (`main/MusicTrack.gd`:
  `play`, `fade`, `stop`, `is_fading_down`, `set_initial_volume`,
  `has_file`, `track_name`), `OggStreamer`'s state machine with the new
  stream and the per-frame curve. `OggStreamer` is deleted, not kept as a
  facade: its callers are four `OggStreamer.new` and a dozen method calls
  in seven legacy files (`GameMode`, `VillageStoryTimeLine`, `VillageStory`,
  `Labyrinth`, `BossBattleArea`, Main and `GameCore`'s `stopAll`), and a
  facade would only have renamed them. `SoundValues` stays (the policy's
  constants; its play modes are the cutscene data's). `SoundPlayer` stays
  legacy, its pool on the SFX bus. The policy stays in `GameMode` and the
  modes (step C moves it). The buses: `default_bus_layout.tres` (Master;
  Music and SFX at 0 dB, sending to it).

**Results of the audio part (phase 4.3, part 3; 2026-11-28).** The music is the
autoload `Music` with `MusicTrack`s on the Music bus, the sound effects play on
the SFX bus; every case is as before, and with the music on every case plays
the same calls at the same game times (ARCHITECTURE section 18 has the
conventions).

* **Baseline** (on 9fa23bba): `tools/check.sh` 0 failed (503 scripts); the
  446 cases (`a0base`, 11,656 shots) identical to `g3game` shot for shot and
  log for log, with the same script errors (3), errors (2,421) and exit leak
  lines (16) in every case. From a project copy, 3 jobs, 35 minutes at 4.5
  GB free; every case exited 0.
* **The audio log** (deliverable 2): `main/AudioLog.gd` (new code, 50 lines;
  `--audio-log`, Main), its calls in `OggStreamer` and `SoundPlayer`;
  `parity.sh record … --music` (no `--mute`, `--audio-log`, the engine's
  `--audio-driver Dummy`); `tools/parity/audio_log_compare.py` (145 lines; the
  same events in order, by everything but the time; times within a frame and
  counted when equal; the wall-clock `loop` only counted). Every case on the
  baseline's code with it (`a1alog`, from a copy) vs. `a0base`: 11,656 shots
  identical, 0 log fails, the same script and error lines in every case; only
  exit leak lines more (428 against 16, in 214 cases: the audio server's
  playbacks still held at the quit, a wall-clock race of the Dummy driver, 2
  of 4 repeats of `village` leaked; plan 12, "Audio runs in wall-clock time").
  So the music's `Scheduler` waits and the `isMusicFadingDown` gates change
  nothing the cases see. What the cases play: above ("What the cases play").
* **The intro and the loop** (decision 2, "or what the facts show works"):
  measured with Movie Maker (`--write-movie`: each frame's audio mixed in
  step with it; Fire, a 16.05 s intro, against each part alone;
  `out/_work/probe_gapless.gd`, `gapless2.py`): an `AudioStreamInteractive`
  clip's auto advance starts the loop 628 samples (13 ms) before the
  intro's end, with or without a no-fade transition; an
  `AudioStreamPlaylist` (no fade, no loop) joins exactly but goes silent
  after one pass of the loop part (it ends a stream after its length, also
  when the stream loops; wrapping the part in a synchronized or randomizer
  stream did not help, in an interactive one nothing played); a transition
  from the intro clip's end to the loop clip (no fade), queued with
  `switch_to_clip` right after `play`, starts the loop 91 samples (1.9 ms)
  before the intro's last decoded sample (about 95 samples of decoder
  padding past the file's length), 140 after a 2 s paused start, and the
  loop then matches the part alone sample for sample (34 s, two passes).
  Built so. The old `finished` signal started the loop 65 samples late in
  Movie Maker; in real time it is a frame or more.
* **The fades** (decision 1): not Tweens (they run on the engine's delta, not
  the game clock, and would end off the steps' frames, moving every wait for
  a fade down and the next track's start: the check asks for the same times
  within a frame). `MusicTrack.advance` keeps `OggStreamer`'s 100 ms steps
  (the same accumulator of Main's elapsed time), so the volumes, the ends
  and the end actions are the old ones; between two steps the player
  follows the law's curve, (1 + 2 × volume) × (1 ± 2 × step)^(t / 100 ms),
  every frame (a straight line for a fade shorter than about 111 ms). A
  headless probe (`out/_work/probe_curve.gd`): the volume on each step's
  frame equals the old table, the frames between are on the curve, the
  pause lands 1,500 ms after the FAST fade's start.
* **Built.** `main/Music.gd` (new code, 126 lines; `project.godot`'s
  `[autoload]` after `Game`), `main/MusicTrack.gd` (225),
  `default_bus_layout.tres` (Master; Music, SFX). The callers: `GameMode`
  (`Music.open`, the track's `play`, `fade`, `stop`, `is_fading_down`,
  `set_initial_volume`, `has_file`), `VillageStoryTimeLine`, `VillageStory`
  (`track_name`), `Labyrinth`, `BossBattleArea`, Main (`Music.tick`,
  `stop_all`; its `Audio` node keeps the sound effects), `GameCore.exitGame`;
  `SoundPlayer`'s pool on the SFX bus.
* **Deleted:** `OggStreamer.gd` (243 lines: no facade, above), its dead
  members with it (`isPlaying`, `mute_`, `play`'s fade in, the `finished`
  handler), and `ClassRegistry`'s and `docs/class_map.tsv`'s six sound
  entries (`OggStreamer` and the five classes Godot replaced). The git
  history up to 9fa23bba has them.
* **Parity** (tolerance 0; from a copy of the change, `_music`): the
  37-case smoke set with `--mute` (793 shots identical to `a0base`, the
  same error and leak lines) and with the music on (its 769 audio events
  the same as `a1alog`'s, every one at the same game time); then every
  case. `a2after` (`--mute`) vs. `a0base`: 446 cases, 11,656 shots
  identical, 0 log fails, the same script, error and leak lines in every
  case (3, 2,421 and 16 in all). `a2alog` (the music on) vs. `a0base`:
  11,656 shots identical, 0 log fails, the same script and error lines in
  every case (leak lines in 237 cases, only 110 of them among `a1alog`'s
  214: the race). Its audio log vs. `a1alog`'s
  (`audio_log_compare.py`): 4,993 events on each side, every one matched
  in order and at the same game time, in all 446 cases; the one difference
  is the decision's: `a1alog`'s three `loop` events (an intro's end in
  wall-clock time), which the gapless stream has not. So the calls, their
  times, the fades' lengths, targets and end volumes, the pauses, resumes
  and kills are the old ones. Every run of the four sets exited with 0 (446
  of 446), 3 jobs, about 35 minutes each at 4.5 to 5 GB free.
* **Normal runs** (deliverable 3; no `--seed`, the music on, a real audio
  device, windowed, one at a time, an empty APPDATA each, the audio log;
  `out/_work/norm_audio.sh`, `norm_audio/*.txt`), each on the old code
  (the `_alog` copy) and the new one: A, the title, New game (Easy), the
  prolog's three cutscenes skipped with START, the Forest of Reil, the menu
  and back; B, Forest Path with "Slot 1": a random battle, won with the
  console's `kill`, its end; C, night Zazo with "Slot 1": the walk to the
  Inn, the Inn, back (night Zazo has no villagers to block the walk); D,
  "Meeting with Gerbias" with "Start demon2": a cutscene whose music
  continues its village's, into the village; E, 45 s on Forest Path (Forest
  Intro's 36.5 s intro into its loop). Every run ended by Escape (the
  player's quit) with exit code 0, no script error, no leak line; the only
  error lines are C's, the night Inn's two missing images, logged every
  frame (1,024 and 1,026: legacy content, as in `zazo_night_1`). Old and new
  play the same events in the same order (31, 17, 15, 5 and 4), the old
  code's E one more: its `loop` 36.52 s after the track started (the intro
  is 36.50 s long: the `finished` signal's lateness).
* **Where the plan was wrong or short:** "HALF 0.6" (the menu, a riddle and a
  store door fade to 0.36: `setMusicMode` makes a fade out's length its
  target); the fades do not last FAST or SLOW (the law's steps end at 800
  to 2,500 ms by the range, a step past the target); `--mute` keeps only
  `GameMode` from making tracks (the boss areas' "Level Up" and the
  cutscenes' songs played in every parity case); "189 `playSound` calls"
  are 124 (in 39 files); the decision's `AudioStreamInteractive` that
  auto-advances overlaps the parts (13 ms) and a playlist cannot loop its
  last part: the queued transition is what works; Tweens cannot keep the
  times the check asks for.
* **Found on the way:** a cutscene skipped with START (`exit(EXIT)`) never
  stops its time line's own tracks: after a new game's skipped prolog its
  "Intro" plays on at full volume under "Celis at Night", the Forest of
  Reil and every place after, until the game quits (normal run A, both
  codes; the parity cases that skip it too); played to its end the prolog
  fades it out (at 274 s, `story_prolog`). The Java's too. Very likely
  `TODO.md`'s "two pieces of music at the Zodiac place … sounds like the
  prolog music" (a ticket, with the audio log as its check). Also: a
  cutscene's track does not fade in when it starts (its first fade asks for
  the volume it has); a labyrinth battle's music and a cutscene's start
  over the previous music's fade out (the gate asks the wrong mode);
  `Labyrinth.leaveBattle` kills the battle's music at 100 ms unfaded (its
  length is `SoundValues.NORMAL`); "Level Up" never plays in a labyrinth
  (its `notifySwitchMusic` is empty); the tracks "greattemple" and "Berca
  Wind Sound" have no file; the music-on runs' exit leak lines are a
  wall-clock race of the Dummy driver. The game's quirks are kept (the
  Java's), listed for `TODO.md`'s audio tickets.

**Prepared after the audio part (2026-11-28): saves next.** Neither 9.3's
saves questions nor decisions 3, 6 and 8 are answered, so this is a
recommendation: **saves** (`docs/phase4_3_saves_prompt.md`, with 9.3's
recommended answers filled in as its decisions, to change before running
it).

* **Why saves now.** It is the last part of 4.3, small (S), changes no
  picture, and its checks already work: every `--load` case reads the
  shipped saves; `store_church_save`, `menu_start_save` and
  `title_continue_autosave` write and read back (`--seed` runs use
  `user://saves_deterministic/`). The recommended answers keep the text
  format, which is a working tool (the tickets' saves are edited by hand):
  a written schema, a version line, a round-trip check over every shipped
  and ticket save, `Save.crypt` deleted. Step C of the battle needs
  decisions 3, 6 and 8 first.
* **What saves meet.** `Save` (284 lines) and `Load` (489, an
  `AbstractMapLoader`): about 3,550 text lines a save, mostly `node` and
  `status`; 49 shipped `.sav` files under `maps/Banks` (13 at its top, 28
  in `testStarts`, 8 in per-person folders) and 9 in `tickets/`; "Slot 2",
  "Slot 3" and the `testStarts` saves are an older data version (loading
  them asserts for each missing labyrinth node). `labpos` and the slots
  (`SaveSlots`, the autosave, E1 to E3) are COTZ-005's. A round-trip tool
  that names `Save` or `Load` is a launcher of its job (ARCHITECTURE
  section 17, "Tools").
* **The audio tickets** (decision 6 of the audio prompt: `TODO.md`'s world
  map water sound, two tracks at once at the Zodiac place after the shadow
  bosses, the cards' and hits' sounds) can go at any time, each checked
  with the audio log (`parity.sh --music`, `audio_log_compare.py` against
  `a2alog`); the quirks found here (the cutscenes' tracks that never fade
  in, the starts over a fade out, the battle music's unfaded kill, "Level
  Up" in labyrinths, the missing "greattemple" and "Berca Wind Sound") are
  candidates for them. Volume options are decision 8's (the buses are
  ready).
* **Then:** step C of the battle once decisions 3, 6 and 8 are made (the
  switches through `Game`, the input through the InputMap, the music
  through `Music`); phase 5 after step C (plan 10: `Game` and `Music` get
  their own `_process`).

**How the saves worked before the schema (phase 4.3's fourth part,
`docs/phase4_3_saves_prompt.md`; 2026-12-02).** Where it adds to "Prepared
after the audio part" and the saves questions, or differs from them
(`docs/SAVES.md` has the schema built from it):

* **The files.** 58: 49 under `maps/Banks` (13 at its top, 28 in
  `testStarts`, 8 in the per-person folders: `Hampus` 1, `Jonas` 1,
  `Recording` 2, `Selle` 4) and 9 in `tickets/` (COTZ-001, 003, 005, 008,
  009, 013, 023, 024, 025: a `Slot 1.sav` each). The 49 are the original
  game's byte for byte (the two `Recording` files had CR LF there);
  `RealStart.sav` is `Start.sav`. All ASCII with LF. Hand-made and
  commented: `Start`, `RealStart`, the five `Start …` at the top, `Start mt
  cesadur class3 level3` and the 28 `testStarts` (36); written by the Java
  game: the slots, `E1`, `testStart` and the per-person saves; by the
  port: the tickets' (COTZ-013 edited by hand: its first `start` swapped,
  the old one commented out; its party listed twice). Two more,
  `src/util/Slot 1.sav` and `src/util/Start.sav`, are byte copies that
  nothing reads (not in `file_index.txt`; with the tickets' commit
  effe610a).
* **The line kinds** (SAVES.md sections 3 and 4): `start`, `labpos`
  (COTZ-005; two ticket saves), `character`/`exCharacter` (15 attributes),
  `rightHand`/`leftHand`/`armor`, `characterdeck`, `card`,
  `partyweapons`/`partyshields`/`partyarmors`, `info`, `item`, `maindeck`,
  `status`, `storedTrigger` (three files), `visitedNodes`/`visitedRoads`,
  `labmap`, `node`, `lastlab`, `counter`, `end`; `Save` writes them in
  that order, names with `_` for a space. `Load` reads the lines in any
  order with few dependencies (a character before its equipment and deck,
  `info` before the items and the main deck, a `labmap` before its nodes)
  and accepts what `Save` never writes: `#` and `/* */` comments, blank
  lines, `time day` (the Java's `writeHeader` had it commented out) and any
  unknown kind (ignored: the starts' typo `partywcards.offense.pons`),
  equipment without its number, a card without `all` or with a price, `--`
  attributes, `status a -> b v` (the two names joined), names in another
  case (statuses, `labmap`, `counter`), a party listed twice (COTZ-019).
* **Where a slot is read from** (`Load.parseFile`): `Start` from
  `maps/Banks`; an absolute path; `Save.saveDir()`; `lib/` (the original's
  folder: there is none, the branch never finds a file); `maps/Banks`
  through the case-insensitive index, sub folders too. The title's Continue
  lists Slot 1–3 always, so an "Empty" slot loads the shipped save of that
  name (COTZ-045); the autosave only when it exists; `E1`–`E3` no list
  shows (only `--load`).
* **Who saves and loads** (SAVES.md section 1): the menu's Save, the
  Church, the autosaves (entering a place, after a labyrinth battle), the
  keys 6 to 8, the console's `save`; the title's Continue and New game,
  `--load` (without `--start` the game starts at the save's place: the
  ticket workflow's "`--load` alone stops at the title" is out of date),
  `Game.jump_to` and the Cheater (`Start` when nothing is loaded). Not in
  the plan: the menu's start page has a Load branch (`StartPage`) that no
  menu reaches (the Java's "Load" entry sat in the `else` of `if (true)`;
  COTZ-005 removed it); `Load.setupForTest` is called only by
  `EnemyFactory.main`, a Java test main nothing calls.
* **What a load resets and keeps** (SAVES.md section 7). `Load.reset` and
  `Database.reset` clear the party, the items, the statuses, `Visited`, the
  visited floors; not reset (the Java's code too): the equipment bank's
  equipped flags (`EquipmentFactory.getEquipment` hands out one shared
  object per name), the bestiary's counters, `Database.lastVisitedLabyrinth`
  and the registry's run-time keys. Shown with the round-trip tool (both
  files in one run): `Start` then `Slot 1` loses Slot 1's backpack Silver
  Knife and Iron Axe at its next save (Start's Zalzi and Borealis wear
  them); `Slot 1` then `Start` saves Slot 1's counters of 23 enemies and
  its `lastlab` into the new game. `tickets/triage.md` S1 to S3.
* **Which cases load and which save** (a probe: a copy of the baseline
  with a print in `Save.saveGame` and in `Load.parseFile`'s branches, every
  case headless; `out/_work/s_probe_patch.py`, `s_probe_report.py`): 279
  cases load `Slot 1` (`title_continue` through the title's Continue, its
  "Empty" slot), 144 `Start` (four through the title's New game), 12 `Start demon2`, 6 `Start Menthu1`, 4 `Start demon1`, all from
  `maps/Banks`. Four save: `dungeon_save_load` (the console's `save 2` on
  Grivera--Second Floor, with `labpos`, then Continue loads it from the
  run's save folder), `menu_start_save` (Slot 1), `store_church_save` (Slot
  2), `title_continue_autosave` (the autosave on `goto Alares` and `save
  2`; Continue loads the autosave). No other case autosaves (the shipped
  saves have no `difficulty`: Original).
* **The questions' facts:** the `testStarts`, "Slot 2", "Slot 3" and the
  per-person folders: what loading each meets is SAVES.md section 6 (the
  older floors' nodes, "Silver Defense", decks over their size, starts that
  are no place); nothing but the parity cases' five files is used by a case,
  the title's Continue reaches the three slots, and only the HANDOFF names
  the starts. `Save.crypt` had no caller (the Java's call is commented out).

**The target layout** (built as proposed): the text stays the format
(decision 1); `docs/SAVES.md` is its schema; `Save` writes `version 1`
after `start` and `labpos` (`Save.VERSION`) and `Load` reads it
(`Load.save_version`, 0 without the line; an assert for one it does not
know); `Save.crypt` is deleted; the check is `tools/saves/`
(`save_roundtrip.gd`, a launcher of its `_job.gd`, and `roundtrip.sh`, one
process per file). Everything else in `Save`, `Load` and `SaveSlots` stays:
it is the format's reader and writer, legacy code until a mode's step C
needs otherwise.

**Results of the saves part (phase 4.3, part 4; 2026-12-02).** The save
files have a schema (`docs/SAVES.md`), a version line and a round-trip
check; every case is as before, and every save loads as before
(ARCHITECTURE section 19 has the conventions).

* **Baseline** (on 2ff4cc0d): `tools/check.sh` 0 failed (505 scripts); the
  446 cases (`s0base`, 11,656 shots) identical to `a2after` shot for shot
  and log for log, with the same script errors (3), errors (2,421) and exit
  leak lines (16) in every case. From a project copy, 3 jobs, 36 minutes at
  about 5 GB free; every case exited 0.
* **The round trip on the baseline's code** (deliverable 2;
  `tools/saves/roundtrip.sh`, 58 files, about 8 s each): 7 files come back
  byte for byte (the ticket saves of COTZ-001, 005, 008, 009, 023, 024,
  025); 56 of 58 are stable on the second pass (the written file loaded
  and saved again gives the same bytes). The two others, `Hampus` and
  `testStart`, end with `lastlab Grivera` (no floor): `LabyrinthMap.convert`
  raises a script error, the first save has no `lastlab`, the second takes
  the last `labmap`'s. Every difference is explained by kind (SAVES.md
  section 8; `out/_work/rt_explain.py` checks each against the rules):
  * forms `Load` normalizes: comments, blank lines, spacing and `time`
    dropped (the 36 hand-made starts), the equipment's number added (39
    files), a card's `false` added (14), status names lower-cased and
    `a -> b` joined, a status listed twice written once (43), `labmap`
    names in `Load.prepare`'s capitals (11), counters lower-cased;
  * what the data no longer has: 239 `node` lines of floors whose layout
    changed since (an assert each, in 9 files: Grivera--Omnious Hall 22 in
    each, Grivera--Corridor of Agony 15 in `Hampus`, The Sewers--South 22
    and South East 1 in `Jonas`, Mt. Cesadur--Mountain Top 3) dropped, and
    the 435 nodes the files lack written `false false` (Omnious Hall's
    present layout, 414; one node each of Forest of Reil--Forest Path in 6
    files and of Fire Cavern--Inferno in 7, node 200, which COTZ-024 added;
    a few more); the counters of `dragon`, `menthuserpent` and
    `greatertroll` (not in `enemyBank.bank`: a warning) dropped and every
    bestiary enemy the file lacks written `0 0` (49 files); "Silver
    Defense" (not in `equipment.bank`: Borealis' left hand in 12 hand-made
    starts, an assert and three script errors) dropped; the cards past a
    deck's size dropped by `Deck.insert` (12 hand-made starts: Zalzi has 28
    for 15, five of them Borealis 16);
  * the port's own repairs: `--` attributes written as -2147483648
    (`testStart`), COTZ-003's values below it repaired (`repairLevel`),
    COTZ-013's second party dropped (COTZ-019); the node order of `E1`
    (the Java's `HashMap` order) and of the counters (the bestiary's).
  The load errors: 9 files with 22 to 45 node asserts (the older data
  version: Slot 2, Slot 3, testStart, Hampus, Jonas, the two Recording and
  two Selle saves), 12 with the "Silver Defense" assert, 2 with the
  `lastlab` script error; warnings for unknown counters and COTZ-013's
  doubled party; no file fails to load. 31 start places are no place of main.bank: the 29
  hand-made starts with `The_Story_of_the_World`, `E1`'s
  `Forest_of_Reil--Deep_Forest` (the Java's emergency save wrote the mode's
  name) and `Hampus`'s `world0.map-save`.
* **The version line and `crypt`** (deliverable 3): `Save.writeHeader`
  writes `version 1` after `start` and `labpos` (`Save.VERSION`); `Load`
  reads it into `Load.save_version` (reset with the rest), versions 0 and 1
  alike, an assert for another one (a later number, no number, not a
  number), which is then read as today's format. `Save.crypt` (28 lines)
  is deleted; the git history up to 2ff4cc0d has it. Checks: the round trip
  again (`rt1`): every file written is the baseline's text plus the one
  line after `start` (or `labpos`), byte for byte, the same 56 stable, the
  same exit codes and error lines; a ticket save with `version 0` loads
  and saves as version 1, with `version 1` comes back identical, with
  `version 2`, `version x` and `version` alone one assert each, the rest
  loaded as before.
* **Parity** (tolerance 0; from a copy of the change, `_after`): the
  15-case smoke set (`s1smoke`: the four save cases, the title's Continue
  and New game, a village, a labyrinth, a battle, a boss, the world map, a
  cutscene, a game over, a save point) and every case (`s1after`) vs. the
  baseline: the smoke set's 266 shots identical, 0 log fails, no error
  line in either; every case: 446 cases, 11,656 shots identical, 0 log
  fails, the same script, error and leak lines in every case (3, 2,421 and
  16 in all); every run exited with 0 (446 of 446), 3 jobs, 35 minutes at
  about 5 GB free. The probe, the round trips and these sets ran one after
  the other, nothing beside a recording.
* **The saves the save cases write** (`out/_work/s_savecases.sh`: each of
  the four cases run as parity runs it, with an APPDATA of its own, its
  `user://saves_deterministic/` copied out): five files (`dungeon_save_load`'s
  Slot 2 with `labpos Grivera--Second_Floor 118 3`, `menu_start_save`'s Slot
  1, `store_church_save`'s Slot 2, `title_continue_autosave`'s Autosave and
  Slot 2), each with `version 1` after its `start` (and `labpos`); each
  loaded by `--load=<its path>` alone (seeded, windowed): exit 0, no error,
  at its place (the floor's save at node 118 facing 3, as saved); the round
  trip on them: all five identical byte for byte and stable.
* **Normal runs** (no `--seed`, windowed, the music on, an APPDATA of its
  own; `out/_work/norm_saves.sh`, `norm_saves/*.txt`): A, `--load="Slot 1"
  --start=landAlares --status=difficulty:1`: the console's `goto Alares`
  (the autosave), the menu's Save to Slot 1, the key 7 in the menu (E2),
  the key 6 in Alares (E1), the Church's save to Slot 2 (through the
  Cheater), the key 8 in the Church (E3), then the title's Continue:
  Autosave, Slot 1 and Slot 2 loaded in turn, each in Alares; a real
  Escape: exit 0, no script error, the only error and warning lines the
  known exit leak report of a normal run with the music on (861 objects, 2
  resources: the Game autoload's results) and the shipped Slot 1's `dragon`
  counter. Every file has `version 1` after `start`. B, each E file loaded
  by `--load` alone: E1 in Alares, exit 0, no error line. E2 and E3 have an
  empty `start` (the keys in the menu and in a store: `Save.place_for`
  gives the mode's name, which the menu and the stores have not; the
  Java's too): loading them logs a tokenizer error and "Game: unknown place
  ''" and shows the title (exit 0; triage S8).
* **Where the plan was wrong or short:** "49 shipped files: 13 at the top,
  28 in `testStarts`, 8 in per-person folders" is right, but they are all
  the original game's (two with other line ends), and `RealStart` is
  `Start`; "loading them asserts for each missing labyrinth node" holds for
  `Slot 2` and `Slot 3` and seven more developer saves, not for the
  `testStarts`: those (and five more hand-made starts) assert for a missing
  equipment ("Silver Defense") or lose cards past their decks' size, and
  start at a place main.bank no longer has (`The_Story_of_the_World`):
  without `--start` the game shows the title, with "Game: unknown place"; the menu has no Load; a load does not reset
  everything (the equipped flags, the bestiary, the last floor: S1 to S3);
  the ticket workflow's "`--load` alone stops at the title screen" is out of
  date (it starts at the save's place since the `Game` autoload, or
  earlier).
* **Found on the way:** the cross-load state above (the Java's; S1 is a
  real loss of equipment for a player who loads a second game in one
  session); the emergency keys in the menu or a store save no place (S8:
  such a file loads the title); `lib/` in `Load.parseFile` and `Load.setupForTest` and the
  menu's Load branch are dead; `src/util/*.sav` are stray copies; a hand
  edit's typo (an unknown kind, a missing equipment, a deck too long) is
  dropped without a word or with an assert: the round trip shows it.

**Prepared after the saves part (2026-12-02): step C of the battle next.**
Phase 4.3 is done (the input wrapper, the `Game` autoload, audio, saves);
every mode is through step B and closed. Decisions 3, 6 and 8 are still
open, so this is a recommendation with proposed answers
(`docs/phase4_4_stepc_prompt.md`, to change before running it).

* **Why step C of the battle now.** Plan 14 leaves step C of the converted
  modes and phase 5; phase 5 can only remove the GL emulation where a
  mode's step C places its nodes itself, and the battle is the largest mode
  and the most tied to the bridge (its parts sit in the chunks and slots).
  Phase 4.3 gave it what it needs: the switches through `Game`, the input
  through the InputMap (the legacy `gameActions[…]` stay readable), the
  music through `Music`.
* **The proposed decisions:** 3, step C now, the battle first; 6, today's
  speed for the battle's motion in step C (a step of 0.1 an update becomes
  6 a second: the same motion at 60 FPS, smooth at others; the AutoPlay
  scripts reach the same states, so the logic can be compared exactly),
  the original's (about half) a tuning ticket after it; 8, the legacy look
  kept. The user may choose the original's speed at once: then the
  scripts' timings and the shots of every battle case change, and only the
  logic check below compares.
* **What it needs first:** a check that survives the loss of exact pixels:
  a battle log (dev, `--battle-log`, like the audio log: every logic event
  on the game clock: turns, cards, targets, damage, misses, criticals, the
  waits' ends, the random draws), recorded on the 45 battle cases before
  any change; the facts of the battle's per-update motion and what logic
  waits on it (ARCHITECTURE section 15, "After the closing", lists the
  motion); then a pilot, the slides (the rows, the deck, the legend), as
  nodes that move themselves.
* **Not before it:** the audio tickets and the saves' quirks (S1 to S7,
  COTZ-045) are tickets for any time (the audio log and the round trip are
  their checks); volume options wait for decision 8.

### 9.4 Battle, cards and effects (largest)

Keep the logic classes (`Battle`'s state machine, `EnemyLogic`,
`HitElement`, `Card.use`) and replace the view first.

* **Placement.** `Battle.tscn` is a Node3D under the dungeon camera rig, so
  its eye-space coordinates carry over 1:1 and it shares depth and fog with
  the walls. Boss areas get their own camera.
* **Enemies:** `AnimatedSprite3D` + SpriteFrames from
  `res/Battle/enemies/<name>/`.
  * The slice effect becomes a shader.
  * Colour flash, shake and rise become Tweens.
  * `attackSpec` frame lists (`maps/Battle/EnemyMaps/*.enemy`) are
    converted mechanically to Animation resources: a frame track plus method
    tracks for hit, sound and card effect.
* **Cards and slots:** two-sided quads with Tweens for flip and move.
* **Text:** info panels → Label3D, or Controls placed with
  `Camera3D.unproject_position`. AttackText → Label3D + Tween.
* **Bars:** TextureProgressBar, or a quad with a percent uniform.
* **Screens:** result, spoils, level-up, legend, clock → Control scenes.
  Move the gold and item grants out of `SpoilsScreen`'s display code.
* **Effects:** `AnimSettings` becomes a typed Resource, and the
  `AnimationSettingsFactory` presets become `.tres`. Each card gets an effect
  scene (`fx/<Card>.tscn`):
  * GPUParticles3D, or CPUParticles3D where the logic needs per-particle
    counts, since damage waits on `isDestroyed()` (or a timer: waits may be
    off by about 100 ms, 12);
  * a `SphereMesh` + `OmniLight3D` for the sphere systems;
  * emission points baked from the enemy frame for Shatter.
  * It exposes signals `impact` (= `isDestroyed`), `ready_for_next`
    (= `isReady`) and `finished` (= `isDead`), which replace the polled
    flags. About 40 effects need hand work.
  *Done for the particles (6.12):* the effects drawn as particles are
  GPUParticles3D (`EffectParticles3D`) while the legacy packets keep the
  logic and, with a 64-particle pool, the waits (within about 0.1 s); the
  settings stay in code. The spheres, the image and slow systems and the
  enemy colour are still to do, and so are the Resource presets, the effect
  scenes and the signals (step C).
* **Weather front pass** goes away once the battle shares the depth buffer.
* **Riskiest code change:** `Vector3f` is a reference type with `*Local`
  mutators, and card code relies on the aliasing (`Fire.gd:66`).
  Replacing it with the value type `Vector3` must be done per call site.

**Prepared after closing phase 4.2 (2026-11-07).** How a battle draws
today, what the closing left for it, and the order:

* **The frame.** A battle is the labyrinth's `labDrawable`
  (`Labyrinth.drawExtra`). After the floor's scene and the weather's back
  pass, `BattleManager.draw` draws, through the 3D bridge's chunks: the
  enemies (`BattleEnemy.draw`: textured quads with the slice, the colour,
  the shake and rise, their particle systems), the info panels
  (`Creature3D`: text drawn into a texture through a 2D `Graphics`), then
  `Battle.drawBattle` with the depth test off (COTZ-011): the deck (`GLDeck`,
  `GLCard`: 3D quads), the hand (`GLHand`), the legend (`Legend.draw`: a
  gradient and six lines), the card effects (`Animation`: the GPU particles
  of 6.12; the spheres, image and slow systems legacy), the attack text
  (`AttackText`); the clock (`Clock.draw`: "Fleeing" with `drawWithShadow`,
  the time bar) and an enemy's attack name (`Attack.draw`,
  `drawWithShadow`) are 2D text among those chunks. Then the weather's
  front pass (`show_weather_over`), the minimap (the 3D bridge's, 8.4), the
  mission and the dialog, and the battle's 2D top layer
  (`BattleManager.drawTopLayer`): an enemy's red flash
  (`BattleEnemy.drawTopLayer`: `fadeOldSchoolColorWhite(.8, 0, 0, .5)`), the
  result screen (`ResultScreen.drawResult`: `fadeOldSchool(.5)`,
  `resultBack.png` at 1.1, `drawWithShadow` and `drawValueWithShadow` at
  size 26, the played cards: `AbstractCard.drawCard`), the spoils screen
  (`SpoilsScreen.drawSpoils`: the same background, lines over their
  shadows, a `LevelUpBar.draw` per character), the legend's button icons
  (`Legend.drawTopLayer`), the tutorial (phase 3's node); last the mode
  fade, "Paused" and "game pad lost" (nodes).
* **What the closing of 4.2 kept for it** (9.2, "Closing phase 4.2"), by
  caller: `Graphics.drawWithShadow` (`ResultScreen`, `SpoilsScreen`,
  `Attack`, `Clock`), `drawValueWithShadow` (`ResultScreen`),
  `AbstractCard.drawCard` (`ResultScreen`), `Graphics.fadeOldSchool`
  (`ResultScreenBase.drawBackground`), `fadeOldSchoolColorWhite`
  (`BattleEnemy`), `LevelUpBar.draw` with drawImage's percent part
  (`SpoilsScreen.drawBars`). Nothing of `MenuNode`, `MenuHand`,
  `MenuScrollBar` or `Deck`: the battle's decks, hand and scroll bar are
  its own (`AbstractDeck`, `GLHand`, `BattleScrollBar`), and the game pad
  lost menu over a battle is a `MenuList` already.
* **What 4.2 built that the top layer can reuse:** UI nodes in the frame's
  order after the labyrinth's dialog's slot, as the riddles' (ARCHITECTURE
  section 14): `ShadowText` (a line over its shadow, in a colour), the Fade
  node on UI (the result dim; the flash is `fadeOldSchoolColorWhite`'s
  colour at its alpha), `LevelBar` (`resultBack.png` at 1.1 as its legacy
  quad; the level-up bars' parts through `place_image_part`), `CardView`
  (`AbstractCard.place_at`), `MenuBackground` images (the legend's icons).
* **The rest** (the rollout): the 3D view (`Battle.tscn` under the camera
  rig, above), the info panels, the legend's and the clock's 2D text among
  the 3D chunks (a UI node before a 3D chunk turns that chunk into a
  SubViewport at its layer, ARCHITECTURE section 12; check the 1/255 of 8.3
  first), the effects that are not particles, then step C (signals,
  Tweens).
* **Which first: 4.4, starting with the top layer (recommendation).**
  * It continues the work of phases 3 and 4.2 with their tools (UI nodes in
    the frame's order, twins, flags, parity at tolerance 0) and their
    nodes: a pilot of the result and spoils screens, the level-up bars, the
    red flash and the legend's icons needs few new nodes and ends four of
    the five helpers 4.2's closing kept (`drawWithShadow` stays for the
    clock and the attack name until the 3D part).
  * 4.4 is the largest and riskiest phase left (XL: the bridge, the waits,
    `Vector3f`); phase 5, the minimap's node (8.4) and the last `--legacy=`
    flags (`battle_effects`, `effect_waits`) all wait for it. Starting it
    early brings its risks up early.
  * 4.3 changes no picture and has no step B: it can come at any time
    (14). Its input wrapper is needed for step C, whose timing decision 3
    leaves open; its audio and saves need the user (no parity check, a
    format decision). If step C of the converted modes comes first, the
    input wrapper (and with it the autoload) should come first instead.
  * Coverage to check first: the level-up screen has no case (HANDOFF);
    `battle`, `boss`, the `dungeon_battle_*` and `effects_*` cases show
    battles, and a probe would tell which shots show the result and spoils
    screens.

**Results of the pilot (phase 4.4, `docs/phase4_4_prompt.md`; conventions in
docs/ARCHITECTURE.md section 15).** Step B for the battle's 2D top layer: an
enemy's red flash, the result screen, the spoils screen with its level-up
bars, the legend's button icons, with the nodes of phases 3 and 4.2 (no new
scene); the legacy battle keeps the state, the input and the timing.

* **Baseline** (on a16c172b): `tools/check.sh` 0 failed (496 scripts);
  goldens of the 428 cases (`c44base`, 8,096 shots), identical to the closing's
  `c42after` shot for shot, log for log and in every case's error and leak
  lines (3 script errors, 2,421 errors, the exit leak reports of the five
  `effects_*` cases). Recorded from a project copy with 4 jobs.
* **Facts** (deliverable 1; the probe over every case), where they add to or
  differ from the prompt and the entry above:
  * Two callers. `BattleManager.drawTopLayer` runs from `Labyrinth.drawExtra`
    (after the mission and the dialog; a boss's words are the dialog) and from
    `BossBattleArea.drawExtra` (Serphia, Menthu, Memory Salmonman: 7 cases;
    after the area's dialog). A boss area's battle 3D is all SubViewport
    chunks (it sets no `use_scene_3d`); its weather (`battleBacks.*`) never
    runs: no place has a `particles` entry.
  * The clock is never drawn: `Clock.draw` has no caller (the Java's
    `Battle` neither), so "Fleeing" and the time bar of the entry above do
    not exist; `drawWithShadow` stays for `Attack.draw` alone.
  * The order: each object's top layer (the enemy's flash; the rows draw
    nothing there), then the result screen (RESULT) or the spoils screen
    (SPOILS), the legend's icons, the tutorial; after it the floor's
    top-layer items (none in any probed battle frame) and the mode fade.
    Overlaps, over every probed frame (not only the shots): the flash (12 or
    13 frames: the 200 ms hide of a critical hit, during ANIMATE) is drawn
    over the whole battle, the attack texts included, and never with a
    screen; the legend's icons are drawn every frame, at x 10 while it shows,
    −190 while hidden (−209 before its first show: `instantHide` stops a step
    past the limit), sliding 20 px an update over 10 updates; they are over a
    screen only in the frames after the console's `kill` on a party turn (the
    spoils screen comes at once and the icons slide out over its dim, bright
    over the dimmed legend gradient: 7 frames in `battle_spoils`; in play the
    legend has slid out before a screen comes); the tutorial is drawn over
    the icons (`tutorial_battle`, 176 frames); "Paused" (Transition) over a
    result screen. The party's red screen is not here: `Character3D.draw`
    draws it in the battle's 3D (below, the rollout).
  * State changes in the draws, all kept by the twins in order: the flash's
    `glColor4f(.8, 0, 0, .5)`, the white fade image's bind,
    `glColor4f(1, 1, 1, 1)`; `fadeOldSchool(.5)`'s colour (the fade colour,
    white, at .5) and the fade image's bind, `setColor(1)`, the background's
    bind; `setFontSize(26)` (it keeps the font: plain in every probed
    frame); each `drawWithShadow`: black text, `setColor(color)`, the line's
    colour, `setColor(color)`; `drawValueWithShadow` the same with the value's
    colour when it is above 0, else white; the cards' binds (picture, balls);
    the bars' lazy creation and `LevelUpBar.update`'s percent (read only by
    the bars' drawing: no game state), `LevelUpBar.draw`'s
    `setImageColor(1, 0, 0, 1)` at a class's last level, its three binds,
    `setColor(1)`; the legend's `setColor(1)` and six binds. No draw of the
    top layer changes game state.
  * What the top layer starts from: the minimap arrow's colour
    `(1, .85, 0, 1)` in a labyrinth (white, or the colour an effect left, in
    a boss area); the alpha test `GREATER 0` (the enemy's draw leaves it),
    `GEQUAL .01` (a blended effect's `endBlend`) or `GREATER .1` (the
    weather's front pass), as the riddles met; the blending
    `ONE_MINUS_SRC_ALPHA`; the font size 24 or 40 and black or white text
    (the legend's and the deck's lines); the fade mode black with a white
    fade colour (the image fade of Menthu1's defeat shows no screen). Every
    part sets its own colour; the nodes take `canvas_material()` where their
    part was drawn, so they inherit the alpha test (text edges below it are
    dropped as before). What it leaves: the colour white and
    `Graphics.color` 1 (the legend's `setColor(1)`), the size 26 after a
    screen, the last line's text colour, the last icon bound; the next frame
    sets its own before it draws.
  * Text: size 26, plain, at alpha 1 (`drawString`); every line over its
    shadow (1 px down and to the right, black). The result screen's values in
    red (attack, magic) or green (support; a total of 0 or less, as its
    absolute value), 0 in white; the spoils screen's names white, green
    after a level up, red when dead; "Max level" and "0 exp" red.
  * The dropped item ("You found <item> laying on the ground!") cannot be
    shown: no enemy in `enemyBank.bank` has a `dropdata` line (nor the
    Java's data), so `dropRate` is 0. `getSpoils` still draws a
    `J.random()` for every non-boss battle (the "<enemy>drop" status is −1,
    not 0). The console's `drop` (dev) gives the battle's enemies drop data.
  * "Level up!" when the experience exactly fills the bar: `calcSpoils`
    levels a character up only when the experience exceeds what is left
    (`gottenExp <= cnext`, as in the Java), but `LevelInfo.update` shows
    "Level up!" once the bar is full; the level up comes with the next
    battle's experience (the probe's first `battle_spoils`: Kin 1 point
    short got 1). Kept (original); the case gives him 0 left instead.
  * A character's bar at the last level of a class: red and full, "Max
    level" and "0 exp" in red; reaching that level in the battle: "Level
    up!" in green over the red bar (COTZ-003's path).
  * Scaled and partial images: the background `resultBack.png` at 1.1 (a
    scaled-up image: drawn as its legacy quad, a `LevelBar`, plan 12); the
    played cards at 0.7 (scaled down: `CardView`'s TextureRects, as the
    menu's); the bars' parts at 1:1 (200 × 20 from 165 × 25 images, the
    percent of the width: `LevelBar` quads); the icons at 1:1.
* **Coverage.** The probe (prints in `BattleManager.drawTopLayer` with the
  caller, the mode and the 2D state, the flash, the result screen's team,
  values and cards, the spoils screen's step and each character's state, the
  legend's x and slide, the tutorial, the state the top layer leaves, the
  labyrinth's or area's frame, the enemy's hide timer, the party's hidden
  creatures, the attack name, the clock, "Paused", "game pad lost" and
  AutoPlay's shot) over every case: 27 old cases draw a battle; the result
  screen in 65 shots of 13 cases (the `effects_*` cases and `boss`: one
  enemy, or the party after support cards), the spoils screen in 10 shots of
  the 6 `dungeon_battle_*` cases (its gold line, and the end after CROSS
  skipped ahead: no level up, "Max level", death or drop), the flash in one
  shot (`effects_offense_3/c_020`), the legend's icons in 159 shots and
  sliding in 18, the tutorial over them in 3, no "Paused" over a battle.
  Four new cases (161 shots): `battle_result` (Berca's Ogre, Ogre, god mode,
  the console's `cast`: an attack on one enemy with the other's zeros, magic
  on both, three cards in the played row, support on the party in green,
  "Paused" over a result screen, the legend sliding out and in frame by
  frame, the support legend; then the spoils screen at its steps),
  `battle_spoils` (the console's `exp`: Kin at the last level but one of his
  class with 0 to the next, Celis at the last level; the icons sliding out
  over the spoils screen frame by frame, then a shot every 100 ms: each step,
  Kin's "Level up!" over his red bar, Celis's "Max level", Zalzi's plain
  experience), `battle_spoils_skip` (Kin 1 short of a level, Zalzi killed by
  the console's `heal -100000`, the console's `drop`: CROSS at the gold line
  skips to the end, both bars filling, Kin's level up and his bar starting
  again, Zalzi's red name, "You found Healing Potion …"), `battle_flash`
  (Critical Blow 3: seed 1 lands a critical hit on the first and the second
  cast, 0.88 s and 0.58 s after them: both flashes frame by frame). Goldens:
  `c44gold` (432 cases, 8,257 shots; the old cases identical to `c44base`,
  logs and error lines too), `c44gold2` (the new cases again: 161 of 161
  identical, logs and error lines too). `battle_result` prints the exit
  leak report of the console's `cast` cards (7 objects, as the `effects_*`
  cases; `battle_flash` casts too and prints none).
* **Built** (ARCHITECTURE section 15): no scene; the bridge members
  `Graphics.show_fade_colour_white` (fadeOldSchoolColorWhite: a Fade node's
  colour), `place_value_with_shadow`, `ResultScreenBase.show_background`,
  `shadow_lines`, `value_lines`, `LevelUpBar.place`, the twins
  `ResultScreen._show_result`, `SpoilsScreen._show_spoil`, `_show_bar`,
  `Legend._show_icons` and the flash's in `BattleEnemy.drawTopLayer`; flags
  `--legacy=battle_screens`, `battle_flash`, `battle_legend`; the console's
  `exp` and `drop` (dev).
* **Parity** (tolerance 0 everywhere; the final code, 432 cases, 8,257
  shots; the node run is `c44node`; "the battle cases": the 31 cases that
  draw a battle, by the probe, 1,331 shots):
  * golden (`c44gold`) vs. nodes, every case: 8,257 of 8,257 shots
    identical, all 432 logs identical, the same error lines in every log (3
    script errors, 2,421 errors; the exit leak reports in the five
    `effects_*` cases and `battle_result`);
  * each flag alone (`--legacy=battle_screens`, `battle_flash`,
    `battle_legend`) vs. nodes and vs. the golden on the battle cases: 1,331
    of 1,331 each, logs and error lines identical;
  * every flag on (`--legacy=battle_screens,battle_flash,battle_legend`,
    every case) vs. the golden: 8,257 of 8,257, all logs and error lines
    identical (the legacy paths and the frame without the nodes are
    unchanged); vs. nodes on the battle cases: 1,331 of 1,331;
  * the new cases recorded twice: 161 of 161, logs and error lines
    identical.
  * No tolerance was needed, and there was no difference on the way: the
    first node run (a smoke set of 8 battle cases, 367 shots) was identical.
* **No legacy 2D left:** a run of the 31 battle cases with prints in
  `Graphics._drawText` and `_emit2D` while `BattleManager.drawTopLayer`
  draws found no legacy text or quad in 49,189 top-layer frames with the
  flags off (with the three flags on, the same prints counted 4,450 texts and
  14,255 quads in `battle_result` alone).
* **Frame rate** (normal runs: no `--seed`, windowed, one at a time, the
  shipped saves (`APPDATA` a scratch folder); Berca Desert--South, god mode,
  the console's `cast` and `kill`; AutoPlay's `fps=` every 0.5 s for 11 s on
  each screen, the first second dropped; legacy (the three flags) → nodes,
  median and range):

  | Where (normal runs meet random enemies: the runs below met Ogre and Ogre) | Capped | Uncapped |
  |---|---|---|
  | The result screen (Battle Card 1 on an Ogre: the dim, the background, 15 lines over their shadows, one card) | 60 → 60 | 289 (282–292) → 286 (280–331) and 286 (277–290) |
  | The spoils screen (its end: 9 lines, three bars) | 60 → 60 | 306 (299–309) → 358 (350–367) and 312 (296–319) |

  The other runs met other enemies (legacy, a Stitchman: 327 and 304 on the
  result screen, 318 and 305 on the spoils screen; nodes, one Ogre: 309 and
  326). The battle's 3D under the screens costs most of the frame (about
  3.3 ms); the top layer's legacy drawing (18 to 30 text draws and 9 to 17
  quads a frame, the icons' six included) is within the run-to-run spread: no measurable change on the
  result screen, at most a small gain on the spoils screen.
* **Still legacy** in a battle: the state, the input and the timing (step C:
  decision 3; decision 6 for the legend's slide, the bars' counting, the
  steps); the `drawTopLayer`/`drawResult`/`drawSpoils` methods (the twins
  run there); the whole 3D part with its 2D text (the rollout, below). The
  helpers closing phase 4.2 kept (deliverable 3): `Graphics.drawWithShadow`
  is still called by `Attack.draw` (the attack name, drawn among the 3D
  chunks; and by `Clock.draw`, which nothing calls) and by the legacy path
  of `--legacy=battle_screens`; `drawValueWithShadow`,
  `Graphics.fadeOldSchool`, `fadeOldSchoolColorWhite`, `AbstractCard.drawCard`
  and `LevelUpBar.draw` (with drawImage's percent part) only by the legacy
  paths of the three flags. When phase 4.4 closes, `AbstractCard.drawCard`
  and `LevelUpBar.draw` lose their last caller (legacy classes: delete them);
  `drawValueWithShadow`, `fadeOldSchool`, `fadeOldSchoolColorWhite` and the
  percent `drawImage` (`GameTexture.drawPart` with a percent below 1) become
  `Graphics`' API only, which phase 5 deletes; `drawWithShadow` keeps
  `Attack.draw` until the rollout's texts.
* **Found on the way:** `Clock.draw` has no caller (the plan's "Fleeing" and
  time bar); no enemy can drop an item; "Level up!" shows without a level up
  when the experience exactly fills the bar (both original: Appendix); the
  party's red screen is drawn behind the near plane (the rollout's table
  below). The legend's icons are drawn after the screens, so in the frames
  after the console's `kill` they slide out bright over the spoils screen's
  dim (as legacy). The probe per frame, not per shot, found the overlaps
  (CONVERTING_UI). Afterwards only `c44node` was kept in `tools/parity/out` (the
  baseline, the golden and the check sets were deleted after their
  compares).

**Prepared after the pilot (2026-11-11): the rollout, the battle's 3D.** What
`BattleManager.draw` draws, part by part, in the frame's order (a survey of
the code after the pilot; line counts are of the drawing involved). Every
part is drawn under the 3D projection with its own `loadIdentity` (eye
space, the camera at the origin), at z −2 (`STANDARD_Z_DEPTH`; the enemy at
its `.enemy` depth); `Battle.drawBattle` draws the deck, the hand and the
legend without the depth test (COTZ-011), the effects with it, the attack
texts without. In a labyrinth the 3D bridge puts the battle's 3D drawn
before the frame's first 2D into the floor scene's World3D (it shares the
depth buffer, the fog and the linear blending with the walls, 7.5); the
first 2D is the attack name when it shows, else the deck's text, else the
legend's text (always drawn), so the cards, the hand, the effects and the
attack texts are SubViewport chunks composited in sRGB after it. A boss
area (Serphia, Menthu, Memory Salmonman) sets no `use_scene_3d`: all of its
battle is SubViewport chunks.

| # | Part | What it draws | State it changes in the draw | 2D among it | Size |
|---|---|---|---|---|---|
| 1 | The enemy (`BattleEnemy.draw`, `drawSlice`) | its frame (`drawTex`) at its depth, shaken and risen (`translate`), in `usedColor`; while an effect slices it (`destroyEnemySlice`) two quads, the top one sliding (`xs`), at alpha `life` | `life -= sliceFade`, `xsSpeed`, `xs`, `test1`/`test2` per draw; alpha test on (`GREATER .1`, left at `GREATER 0`: never turned off) | — | ~100 lines |
| 1b | Its particle systems, the attack name (`Attack.draw`: `AttackBackground`'s quad, then the name), the enemy's card (`EnemyCard`: an identity quad) | the systems (GPU nodes, 11); `attackBack.png`; the name with `drawWithShadow` at size 46 twice (a black copy 3 px off, then white over its shadow) | `Attack.pos += SPEED` per draw (the name's slide); `ParticleSystem.gpu_state` per draw; `endBlend` leaves the depth mask off | the attack name: the frame's first 2D when shown | ~40 |
| 2 | The info panels (`CharacterRow`, `EnemyRow`, `CreatureRow`, `Creature3D`, `Character3D`, `Enemy3D`, `ProgressBar`) | the row's gradient; per creature its portrait (`drawTex`), the progress bar (`emptyBar`, `white.png` tinted blue/green/red to the percent, `overlay`: `Utils3D.draw3DPart`), the info texture (name, "Elem:", life drawn into an Image by `GraphicHelp`: `updateTexture` when `Battle.update_`), the element icon, the boosts' cards | `progressBar.update` (its percent) per draw; the info texture rebuilt in the draw; `setColor(.75)` for an inactive creature (also `Graphics.color`); the info, element and boosts tinted by the colour the bar leaves `(1, 1, 1, a)` | — | ~150 |
| 2b | The party's red screen (`Character3D.draw` while a critical hit hides a party member) | `setImageColor(.7, 0, 0, .5)`, `drawImage` of a 1024 × 768 white image at (0, 0) | `loadIdentity` (the row's later characters drawn at z 0) | a 2D image drawn under the 3D projection at z 0, behind the near plane (1): never visible (the Java too; no probed frame) | 5 |
| 3 | The deck (`GLDeck`, `AbstractDeck`, `GLWeapon`, `GLSlot`, `WeaponModeIcon`, `GLCard`) | the weapon's slots and mode icon, the deck's balls and "save" image, the cards (two-sided, rotating), the hand pointer (`hand2.png`), a gradient and the deck's texts (the card's name at 34, the count at 50, its info and "Deck" at 24, at the mode's fade value) | `GLSlot.draw` calls `update()` (the slot's flip advances per draw: `rotation`, `currentList`, `rotateDone`); `setAlphaFunc(.5)` around the cards, then 0 | the deck's texts | ~140 (33 of text) |
| 4 | The hand (`GLHand.draw`) | `hand1.png` at the target, turned for the party | — | — | 7 |
| 5 | The legend (`Legend.draw`, every frame, off the screen while hidden) | a gradient, six lines twice (black at the fade value, then white 2 px up and left) | — | its lines | ~33 |
| 6 | The card effects (`Animation.draw`) | the systems (GPU nodes); still legacy: the spheres (Demolish: `gluSphere`, lit), the image and slow systems (Death, Slow: sprites), the enemy colour system (Elements) | the image and slow systems start their coroutine on their first draw (it fades, switches images and calls `plainDestroy`: the battle waits on it); Slow moves its particles; the enemy colour sets `usedColor` (the enemy, drawn earlier, takes it a frame late) | `Animation.draw` draws the attack texts too: twice per frame during ANIMATE (the Java too) | ~150 (effects) |
| 7 | The attack texts (`AttackText.draw`) | damage, "Miss!", "Critical Hit!": 2D text at the screen point of an eye-space position (`draw3DText`), in its colour at its `life` | — (`life` changes in `update`) | all of it | ~30 |
| — | The clock (`Clock.draw`: "Fleeing", the time bar) | nothing: no caller (the Java neither) | | | — |
| — | `BossBattleArea`'s weather (`battleBacks.*`) | nothing: no place's info has a `particles` entry (main.bank's only one is a comment) | | | — |

Also in the draw: in TALKING mode `drawBattle` calls `manager.setDialog`
every frame (in a labyrinth `drawDialog`: the dialog's `setDS` and the
minimap's and mission's `pushState`, once a frame; as in the Java); the
first frame's `initDraw` draws stray quads (`GLSlot`, `EnemyCard`,
`AttackBackground`). `ScrollBar.gd` (`BattleScrollBar`) has no user.

* **What the 3D bridge does today:** the battle's 3D is GLBackend's
  geometry: rebuilt as ArrayMeshes every frame, in the floor's world up to
  the first 2D, in SubViewports after it; the effects' GPU nodes are
  `show_node` nodes in the current chunk. The texts are GLBackend's 2D
  canvas items between those chunks.
* **The 2D text among the 3D chunks** (the attack name, the deck's and the
  legend's lines, the attack texts): a UI node before a 3D chunk turns that
  chunk into a SubViewport at the node's layer (ARCHITECTURE section 12),
  composited in sRGB, where today the 3D after the first text is a
  SubViewport on LegacyLayer. A text made a UI node while legacy 3D still
  follows it lifts that 3D, and everything the frame draws after it (the
  weather's front pass, the minimap's batches), to the UI layer, in chunks
  laid out differently: parity would have to show that unchanged. Text in the 3D scene instead (`Label3D`, or
  Controls placed with `Camera3D.unproject_position`) needs the 3D around
  it converted first. The other way round has the same problem: 3D moved
  out of its chunk into the floor's world (the plan's `Battle.tscn` under
  the camera rig) is drawn under every 2D text of the frame, also the texts
  that were drawn before it (an effect or the hand over the deck's or the
  legend's lines today would go under them). Recommended for step B: each
  3D part as nodes in the chunk and slot where its batches were
  (`Graphics.show_node`, as the effects' GPU particles and the minimap's
  `MinimapPart`), which keeps every chunk boundary and the boss areas'
  SubViewports; the texts as nodes after the 3D around them is converted;
  `Battle.tscn` under the rig (and a camera of its own in a boss area,
  which would change the boss areas' sRGB compositing: a look change) once
  nothing of the battle is legacy, with step C.
* **The minimap's 1/255 (8.3):** the bridge's pool instances that drew the
  minimap render a battle's batches 1/255 apart from instances that did
  not. Moving some of a battle's batches to nodes while others stay on the
  bridge changes which pool instance draws which batch: expect 1/255 on the
  battle's remaining legacy batches (and on later battle frames) even where
  the converted part is exact; compare the frames after the change, explain
  a 1/255 by the pool before blaming the node, and prefer converting a whole
  chunk's content at once. Once no battle batch is left on the bridge, the
  minimap's node (`--minimap-node`) can be the default (8.4). *Part 1 found
  the mechanism: the differing pixels are the floor's walls, whose tied
  surfaces Godot's sort reordered with the rest of the list; they are drawn
  in a fixed order now (below).*
* **Coverage** (the pilot's probe, 31 battle cases): the enemy, the info
  panels, the deck, the hand and the legend in every battle shot; the
  attack name in 144 shots of 14 cases; the effects in the `effects_*`
  cases; the slide of the legend frame by frame (`battle_result`), a
  critical hit's hide (`battle_flash`); the inactive creatures' 0.75 tint on
  every other creature's turn. To probe before the rollout (the pilot's
  probe did not print them): the enemy's slice (an effect's
  `destroyEnemySlice`, `ParticleSystem.update`), a haste or slow bar, the
  boosts' cards and the element icons on a panel, a slot's flip (R2) frame
  by frame, the deck's shuffle (`animate.init("Shuffle")`: a deck that runs
  out), a boss's TALKING frames (the `dungeon_boss_*` cases page them). Not
  reachable: the enemy colour system (the neutral Elements card fails in
  `ResultScreen.calcResult`, as in the Java), the party's red screen, the
  clock. Write the missing cases first, on the unconverted code. *Done in
  part 1 (below): `battle_enemy`, `battle_panels`, `battle_enemy_rise`.*
* **Order and sizes** (S ≈ a session):
  1. The enemy (`show_node` in its chunk and slot): its frame as a quad
     with its texture (an `AnimatedSprite3D` later), the slice as a shader
     or the two legacy quads, the colour, shake and rise mirrored from the
     legacy values (step B: the coroutines and the slice's per-draw steps
     stay in the twin). With it the coverage cases of the whole 3D. M.
     *Done (part 1, below): the quads as they were (an `EnemyView` mesh),
     not an AnimatedSprite3D or a shader yet.*
  2. The info panels: portraits, bars (a quad with a percent uniform), the
     info texture (a SubViewport with Labels, or the legacy Image kept as a
     texture first), elements, boosts. M. *Done (part 2, below): a
     `PanelQuad` per legacy batch, the bars as their legacy quads, the info
     texture the legacy Image, the rows' gradients with them.*
  3. The deck and the hand: two-sided card quads, slots and the mode icon
     mirroring `GLSlot`'s rotation (its `update` in the draw stays in the
     twin), the deck's balls and pointer. M–L. *Done (part 3, below): a
     `PanelQuad` per legacy batch, each side of a card or slot a quad in
     eye space (the turn in its corners, the back in the reverse winding).*
  4. The legend's gradient, the rows' gradients. S. *The rows' are done with
     the panels (part 2), the legend's with the deck (part 3).*
  5. The texts among the chunks: the attack name, the deck's and the
     legend's lines, the attack texts (UI nodes or `Label3D` once the 3D
     around each is nodes; then `Battle.tscn` under the rig). M. *Done
     (part 4, below): UI nodes in the frame's 2D order (`ShadowText`,
     `MenuText`, `AttackTexts`), with `AttackBackground` and `EnemyCard` as
     `PanelQuad`s; `Battle.tscn` under the rig stays with step C.*
  6. The effects that are not particles: the spheres (`SphereMesh` and a
     light), the image and slow systems (sprites; their coroutines stay),
     the enemy colour. M.
  7. Then the minimap's node (8.4), the closing of 4.4 (the flags, the
     legacy drawing, `battle_effects` and `effect_waits`), step C (signals,
     Tweens; decisions 3 and 6) and phase 5.

**Results of the rollout, part 1 (phase 4.4, `docs/phase4_4_rollout_prompt.md`;
conventions in docs/ARCHITECTURE.md section 15, "The battle's 3D").** The
coverage of the whole battle 3D, then the enemy's frame and slice through
step B: an `EnemyView` node in the chunk and batch slot of its batch; on the
way, the floor's walls drawn in a fixed order (its own change, decided by
the user).

* **Baseline** (on d53546be): `tools/check.sh` 0 failed (496 scripts); the
  432 cases (`e0base`, 8,257 shots) identical to the pilot's `c44node` shot
  for shot, log for log and in every case's error and leak lines. Recorded
  from a project copy with 4 jobs.
* **Facts** (deliverable 1; a headless probe over the 31 battle cases and
  the new ones: `[cov]` prints of each part's batches, their chunk, index
  and merges, the enemy's render state, its frame, visibility, slice, shake,
  rise and colour, the panels' bars, boosts and elements, the slots' turning,
  the shuffle, the mode; per-frame checks over about 55,000 battle frames),
  where they add to or differ from the prompt and the table above:
  * One `BattleEnemy` per battle draws the image; a group's other enemies
    are logic only (`Battle.fillIdling`).
  * The enemy's batch is the first of its chunk in every frame but a
    battle's first: on a floor the scene chunk's batch 0 (the floor's scene
    and the weather's back pass are nodes of the scene, not batches), in a
    boss area the first SubViewport's; on a battle's first frame
    `initDraw`'s stray quads (`AttackBackground`, `EnemyCard`'s three, two
    per `GLSlot`) come first. Nothing merges into it (the attack background,
    another texture, follows); the slice's two quads are one batch.
  * Its render state: never additive or opaque; depth test and write on;
    back faces culled; unlit (lit only in a boss area's first frame); the GL
    fog only on the floors with fog (Forest Path, the frozen floors,
    Pensara; the prompt had it on in every labyrinth); the alpha test as the
    previous frame left it (`GREATER 0`, `GREATER .1` or `GEQUAL .01`; the
    table's "left at `GREATER 0`" is what the enemy's own draw leaves). It
    starts from `loadIdentity`, `translate(shakeoffx, shakeoffy + risey,
    depth)`, `setColor3(usedColor)`; it leaves its texture bound, the last
    texture coordinate (`(left, top)`; the slice's `(0, test1)`) and the
    colour (the slice's at alpha `life`), then `loadIdentity`.
  * `usedColor` is the floor's enemy colour (.7 Grivera and Forest Path, .8
    Forest of Bri, 1 Berca and the boss areas) and fades while an enemy
    attacks; the Elements card's colour system stays unreachable.
  * The shake is along x only (`shakeoffy` is never set: `mode %= 3`): attack
    frames with `s=true` and Earth's and Colliding's hits, 1 s. The rise is
    Menthu's alone (`menthuattack.enemy`'s `r=`). The slice lasts 90 frames
    (1.5 s) from Destroyer's hit; a hit hides the enemy 12 frames (200 ms).
  * `AttackBackground` and `EnemyCard` are drawn every frame (off the
    screen while hidden), not only while the attack name shows.
  * The chunks: on a floor the scene chunk holds the enemy, the attack
    background, the enemy's card, both rows and the deck's 3D up to the
    deck's text (the frame's first 2D); while the attack name shows only the
    enemy and the attack background (the rest in SubViewports). The
    weather's front pass and the minimap come after the battle's 3D, in a
    SubViewport (in the scene chunk only in frames without battle 2D). The
    character row is 15 to 25 batches, the enemy row 1 to 9.
  * TALKING frames (a boss's words) were shot already (`boss`,
    `dungeon_boss_salmonman`, `image_fade_menthu1`, `effects_area_*`,
    `effects_menthu_flame`): the enemy and the rows (hidden) are drawn,
    nothing of `drawBattle`. The deck's shuffle (`initNewRound` with an
    empty deck) is ANIMATE for 125 frames with the "Shuffle" text.
* **Coverage** (deliverable 1): `battle_enemy` (265 shots: the enemy hidden
  and shaken by Earth's hit and sliced by Destroyer, frame by frame; an
  Ogre's attack frames, the attack name and a hidden party member),
  `battle_panels` (303: the weapon's slots flipped and back frame by frame,
  haste and slow bars, Focus's and Shield's boost cards, discards until the
  deck's owner shuffles), `battle_enemy_rise` (93: Menthu's rise frame by
  frame, a boss area); no new console command. The enemy in the scene chunk
  with snow (the frozen floors), rain (Forest Path, Pensara) and none
  (Berca, Grivera, Bri), the element icons (three elements) and a boss's
  words were in the old cases. Goldens of the 435 cases on the unconverted
  code (`e1gold`), the new ones twice: identical (661 shots).
* **The enemy (step B, ARCHITECTURE section 15):** `scenes/battle/EnemyView`
  (a MeshInstance3D) draws the frame's quad or the slice's two in eye space
  (`Graphics.eye_points`, `eye_normal`, the colour at the draw) with the
  material of the render state there (`Graphics.material_3d`), shown through
  `Graphics.show_node` in the chunk and slot of the enemy's batch (keyed by
  the enemy's instance id: kept from frame to frame, freed when the enemy is
  not drawn). The twins `BattleEnemy._show_frame` and `_show_slice` make the
  drawing's state changes in order (the binds, the last texture coordinate,
  the slice's `xsSpeed`, `xs`, `test1`, `test2`, its colour at `life`, the
  matrix push and pop). Flag `--legacy=battle_enemy`.
* **The 1/255 and the walls.** Golden vs. node on the battle cases: 26 of
  1,992 shots differed by 1/255 (frozen field 5, frozen forest 5, the
  Tunnel 2, `image_fade_menthu1` 13, `tutorial_battle` 1), all on the
  floor's walls, the enemy identical in every shot. Experiments (each on the
  battle cases): the enemy's slot taking its pool instance (hidden), so that
  every later batch keeps its instance: 3 left; that instance kept visible
  with an empty mesh: the same as the plain node (on 3 cases); the walls'
  surfaces as one instance each in a fixed order: legacy and node identical
  (1,992 of 1,992), and the golden differs from that in 816. The mechanism:
  the walls are one instance with a surface per material; the shader writes
  `ALPHA`, so Godot sorts them in its transparent pass per instance (depth
  minus `sorting_offset`) with an unstable sort whose result depends on the
  whole render list; the surfaces tie (the instance's depth), so a frame
  with other instances, or the same ones in another cull order, reorders
  them, and where two overlap (a wall's edge on the floor, a corner) the
  pixels change. 8.3's minimap node and likely 7.7's objects did the same.
  Decided by the user: the walls are drawn in a fixed order
  (`DungeonFloor.show_walls_in_order`: an instance per surface,
  `WALL_SORTING_STEP` 0.001 apart, after a prototype look's `floor_built`;
  `walls_instance` keeps the whole mesh, hidden). That is the surfaces'
  order (the order the display list first used their materials), not
  exactly GL's, which interleaved them quad by quad.
* **The walls' change, new goldens** (`e2gold`, 435 cases, 8,918 shots)
  vs. `e1gold`: 1,686 shots in 179 cases differ, every differing pixel on a
  floor's walls, floors or roofs (also the floor in the menu's screenshot
  and behind the pause, a pad's loss, a tutorial or a dialog); 1,679 by
  1/255, 3 by 2/255 (the menu's scaled screenshot, a turn in Pensara's
  prison), 4 by 27–29/255 (`dungeon_tour_temple_of_aegis_second_floor` and
  `_third_floor`, both saves, the frame mid-step backwards: translucent
  surfaces in the dark opening, where the order changes the blend, not only
  the rounding). Logs, exit codes and error lines identical.
* **Parity on the new goldens** (tolerance 0; node run `e2node`, 435 cases,
  8,918 shots; 3 script errors, 2,421 errors and 12 exit leak lines, as the
  baseline): golden vs. node identical (every shot, log and per-case error
  and leak line); the new cases recorded twice identical (661);
  `--legacy=battle_enemy` vs. the node run and vs. the golden on the 34
  battle cases identical (1,992); all four phase 4.4 flags vs. the golden on
  every case identical (8,918); with `--legacy=battle_effects` added, vs. a
  golden with it, on the battle cases identical (1,992). With prints in
  `Graphics._emitTriangles` while the enemy draws (headless, the 34 battle
  cases): flag off 47,903 enemy frames, 47,903 node calls (all under the 3D
  projection) and no legacy emission; flag on no node call and 48,059
  emissions (one quad a frame, two in the 156 slice frames).
  `--minimap-node` vs. the node run on the battle cases: identical (1,992;
  8.3's 1/255 is gone).
* **Frame rate** (normal runs: no `--seed`, windowed, one at a time, the
  shipped saves; `fps=` every 0.5 s for 11 s at a party turn, the first
  second dropped; legacy `--legacy=battle_enemy` → node; random enemy
  groups): capped 60 → 60 on a floor (Berca Desert--South) and in Serphia's
  boss area; uncapped on the floor 301, 293, 293 → 289, 306, 297, in the
  boss area 365, 422, 340 → 364, 420, 352: within the run-to-run spread.
* **Surprises:** the 1/255 was not the bridge's pool but the walls' tied
  surfaces (above); the probe copy's first patch had a parse error that made
  four headless runs exhaust the machine's memory (two hard lock-ups): the
  copies' `tools/check.sh` comes first now, and a watchdog kills a copy's
  runaway Godot (HANDOFF).

**Prepared after part 1 (2026-11-13): part 2, the info panels.** Plan 9.4's
order holds (the enemy's results change neither the order nor the place):
with the walls in a fixed order a part's slots move nothing on the screen,
so `Graphics.show_node` in the chunk and slot of each batch stays the place
until the 3D around the texts is nodes; `Battle.tscn` under the rig with
step C. What the panels draw (`CharacterRow`, `EnemyRow`: `CreatureRow.draw`
per creature): the row's slide (`Hideable`) and gradient
(`Graphics.drawGradient`: untextured, black from the top alpha to the
bottom; the enemy row's height by its creature count), then per
`Creature3D`: the tint (`setColor(.75)`, alpha .2, when the creature is not
active and not a support target; .7 else), the portrait (`drawTex`; a party
member with the turn translated and scaled), the progress bar
(`progressBar.update` in the draw; `emptyBar`, `white.png` tinted blue,
green with haste, red with slow at the alpha, to the percent, `overlay`:
`Utils3D.draw3DPart`), the info texture (rebuilt in the draw when
`mustUpdateText`: name, "Elem:", life in an Image, `GameTexture.updateImage`;
red under 20 % or dead), the element icon (bound, but drawn with the info
texture's coordinates: original), the boosts' cards (`Cards/<n>.png`; the
enemy's scaled .9 and moved). The party's red screen is never visible
(Appendix). Lessons for it: a node with several overlapping batches must not
be one instance with several surfaces (they would tie like the walls did):
one instance per legacy batch, each in its own slot (`show_node` per batch,
as `MinimapPart`), or one surface where the batch was one material; probe
which panel quads merge into one batch; keep the info texture's Image as the
node's texture first. Coverage still to write: a creature's life under 20 %
(red), the rows sliding in at a battle's start frame by frame, a group of
three enemies (the enemy row's height), a dead party member's panel during a
battle, the info texture's update frames. Size M.

**Results of the rollout, part 2 (phase 4.4, `docs/phase4_4_rollout2_prompt.md`;
conventions in docs/ARCHITECTURE.md section 15, "The info panels").** The
info panels through step B: a `PanelQuad` node per legacy batch of the rows'
gradients and the creatures' portraits, bars, info textures, element icons
and boosts' cards, each in the chunk and batch slot of its batch.

* **Baseline** (on 45e5dc0b): `tools/check.sh` 0 failed (497 scripts); the
  435 cases (`f0base`, 8,918 shots) identical to part 1's `e2node` shot for
  shot and log for log, with the same script errors (3), errors and exit leak
  lines (12); only 19 audio-device events (WASAPI "GetBufferSize error" and
  "output_device invalidated", an output device change on the machine) in 16
  logs. Recorded from a project copy with 4 jobs. The device events came
  back in later runs (4 of 16 re-recorded cases): the error-line counts below
  leave them out (`errcounts.py`'s "device" lines).
* **Facts** (deliverable 1; a headless probe over the 34 battle cases and the
  two new ones: per frame the rows' slide, visibility, target and support,
  each creature's state at its draw, the GL state the rows start from and
  leave, the info texture's rebuilds, and per panel batch its chunk, index,
  merge and render state; about 55,000 battle frames), where they add to or
  differ from the prompt and the entries above:
  * `Enemy3D.drawImage` draws nothing (the prompt: "its own"): an enemy's
    picture is `BattleEnemy`'s; its panel is the bar, the info texture, the
    element icon and the boosts' cards. Only enemies show an element icon:
    the party's elements are 0 (`NO_ELEMENT`) in every probed frame.
  * The order: `BattleManager.draw` draws the enemy (its frame, the attack
    background, `EnemyCard`), then `CharacterRow.draw` (its own: identity,
    the row's slide, its gradient unless the battle is a boss's, `setColor(1)`,
    `translate`, then per party member `setSupport`, the draw, the next
    one's translation, `setColor(1, 1, 1)`; the target drawn back in place
    while the row is hidden), then the enemy row (`CreatureRow.draw`: the
    slide, the gradient and `setColor(1)`, per enemy the draw, the
    translation, `setColor(1)`). The panels' batches are contiguous in every
    frame, after `EnemyCard`'s and before the deck's, or first in the chunk
    when nothing of the enemy is drawn, or last when `drawBattle` draws
    nothing (TALKING); both rows are always in one chunk (the floor's scene
    chunk in 31,172 frames, a SubViewport in 23,898: while the attack name
    shows, in boss areas).
  * Batches: the character row 0 to 27 (the plan: 15 to 25), the enemy row 1
    to 13 (1 to 9: a group of three). Every quad is a batch of its own (each
    part has its texture; the rows' gradients none), with one exception: the
    enemy row's gradient merges into the character row's when the character
    row draws nothing after its gradient, i.e. every party member hidden by
    an attack on all (150 ms; 117 frames in five cases, 3 shots in
    `battle_panels`). Nothing merges across creatures or with the deck.
  * The render states: never additive or opaque; depth test on (the rows
    come before `drawBattle`'s `ignore_depth_test`), depth write on (off in
    frames after an effect's `endBlend`), back faces culled, unlit (lit in a
    boss area's first frame: the normal the frame left matters then), the
    floor's fog where it has fog, the alpha test `GREATER 0` or `GREATER .1`
    (the frame's earlier drawing). The rows start from the colour white and
    `Graphics.color` 1, the texture the drawing before them bound
    (`EnemyCard`'s card in most frames; a weather particle, a chest, the
    legend's key icon in others), and the normal, texture coordinate and
    modelview stack the frame left; they leave white, `Graphics.color` 1,
    the last quad's texture bound (an info texture, an element icon or a
    boost's card), the texture coordinate (0, 0) and the stack as they found
    it.
  * The tint: an inactive creature (not active or not alive, and not a
    support target) is drawn after `setColor(.75)`, i.e. (.75, .75, .75, .75)
    and `Graphics.color` .75: its portrait and empty bar; the bar's fill at
    the creature's alpha (.2, else .7), then white at that alpha for the
    overlay, the info texture, the element and the boosts.
  * The info texture is rebuilt in a creature's draw only on its first draw
    (`mustUpdateText`: the battle's first frame, both rows off the screen or
    hidden: 38 frames, never shot); every later rebuild is
    `Battle.drawBattle`'s (after a hit, a card's result, the console's heal),
    after the rows in the same frame: the texture is updated in place, so
    the frame shows the new text. Red: a party member's name, "Elem:" and
    "Dead" when dead, the life under 20 % (`hp / max < 0.2`: Celis 241 of
    1208 red, 242 white); an enemy's life only (when the bestiary shows it).
  * The rows' slide: 0.1 per update over 10 updates, from 1.1 (a step past
    the limit, `instantHide`) in a battle's first frame; a slide in that an
    attack turns back half-way (`battle_rows`, 0.7 → 0.6 → 1.0). On an enemy's
    turn both rows slide out and the target is drawn in place (`CharacterRow`
    translates it back by the slide), all of them on an attack on all.
  * The party's red screen: no probed frame draws it (no critical hit on a
    party member in any case; `EnemyLogic.getCriticalHit`). It stays the
    legacy batch (below).
* **Coverage.** The probe over the old cases: the inactive tint, haste bars
  (the party) and slow bars (the enemies), boosts, element icons, support
  targets, hidden creatures, the rows hidden and sliding, one and two
  enemies, in their shots; no life under 20 %, dead party member, group of
  three, or the rows' slides shot frame by frame. Two new cases (126 shots):
  `battle_rows` (Empyrian Temple--Hall of Wind, always three Demon Goblins:
  the rows sliding in at the battle's start, 11 of its 12 frames shot (the
  first has both rows off the screen); at the first party turn the console's
  heal puts Kin under 20 %, Celis at 242 and 241 of 1208, kills Zalzi and
  puts a Demon Goblin under 20 %, each shot in its rebuild frame; then the
  enemies' turns: both rows sliding out with Kin staying, sliding in and
  turned back half-way, and in again, frame by frame) and `battle_rows_boss`
  (Salmonman: the rows sliding in after his words and out after the
  console's `kill`, frame by frame; a boss's row without its gradient, the
  empty enemy row's gradient of height 0). No new console command. The new
  cases recorded twice on the unconverted code: identical (126 shots, logs,
  error lines). The golden `f1gold`: the baseline and the new cases (437
  cases, 9,044 shots).
* **Built** (ARCHITECTURE section 15): `scenes/battle/PanelQuad` (a
  MeshInstance3D: the quads of one legacy batch in eye space, per-vertex
  colours and normals, the material of the render state); the twins
  `Creature3D._show_panel`, `_show_image` (`Character3D`'s portrait),
  `_show_elements`, `_show_boosts`, `BattleProgressBar.show_bar`, the rows'
  `drawBack`; the bridges `Graphics.place_quad`, `place_gradient`,
  `batch_mark`, `Utils3D.place_3d`, `place_3d_coords`, `place_3d_part`,
  `CreatureRow.show_panel_quad` (the merge), `show_node`'s array keys; flag
  `--legacy=battle_panels`. The red screen stays the legacy batch (nothing
  shows it; keeping it, a node or dropping it were open: the user decides
  before the closing).
* **Parity** (tolerance 0 everywhere; the final code; node run `f2node`, 437
  cases, 9,044 shots; 3 script errors, 2,421 errors and 12 exit leak lines,
  as the golden): golden (`f1gold`) vs. node identical (every shot, log and
  per-case error and leak line; only `WASAPI` audio-device lines come and go,
  38 vs. 15, with the machine's audio output); `--legacy=battle_panels` vs.
  the node run and vs. the golden on the 36 battle cases identical (2,118
  shots); all five phase 4.4 flags (`battle_panels`, `battle_enemy`,
  `battle_screens`, `battle_flash`, `battle_legend`) vs. the golden on every
  case identical (9,044); with `--legacy=battle_effects` added, vs. a golden
  with it, on the battle cases identical (2,118). No difference had to be
  explained: the first node run (a smoke set of 8 battle cases, 909 shots,
  among them the merge's) was already identical.
* **No legacy panel quad left:** a run of the 36 battle cases with prints in
  `Graphics._emitTriangles` and `show_node` while the rows draw (headless):
  flag off 55,070 row frames, 1,319,636 node calls and no legacy emission;
  flag on no node call and 1,319,753 legacy quads (the 117 more are the
  merged gradients' second quads). Neither drew the red screen.
* **Frame rate** (normal runs: no `--seed`, windowed, one at a time, the
  shipped saves; `fps=` every 0.5 s for 11 s at a party turn, the first
  second dropped; legacy `--legacy=battle_panels` → node; random enemy
  groups): capped 60 → 60 on a floor (Berca Desert--South) and in Serphia's
  boss area; uncapped on the floor 298, 299, 289 → 266, 289, 291, in the
  boss area 336, 357, 399 → 321, 392, 325. The runs spread by ±10 % (part 1
  saw the same); the node may cost a little (about 30 `PanelQuad` meshes
  rebuilt per frame, as `EnemyView`'s, against a few batches more in the
  legacy chunk mesh), within that spread. Not profiled; rebuilding a mesh
  only when its arrays change is a later option (step C changes the panels
  anyway).

**Prepared after part 2 (2026-11-13): part 3, the deck and the hand.** Plan
9.4's order holds: the panels changed neither the order nor the place
(`show_node` per legacy batch in its chunk's slot moved nothing on the
screen; the texts among the chunks still keep `Battle.tscn` under the rig
for later). What `Battle.drawBattle` draws first, with `ignore_depth_test` on
(COTZ-011), from a survey of the code (to verify with the probe):

* **The deck** (`GLDeck.draw`, `currentDeck`: the party member with the
  turn): the weapon (`GLWeapon.draw`: its slide, `Hideable.translate`; the
  mode icon `WeaponModeIcon` and each `GLSlot`, which call `update()` in
  their draw (the flip's `rotation` steps per draw, `rotatedHalfWay` switches
  `currentList`, the side drawn), then `loadIdentity`, `translate(xPos, y,
  -2.001)`, `rotate(rotation, 0, 1, 0)` and the front (`drawTex`, `draw3D`)
  or the back (`draw3DBackside`: the reverse winding, so back-face culling
  decides what shows); `setAlphaFunc(.5)`, the cards in the weapon's slots
  (`GLCard.draw`), `setAlphaFunc(0)`); the hand's slots (`AbstractDeck.draw`:
  the slide, `transball.png` per slot, `save.png`); the shown cards
  (`drawDeck`: each `GLCard.draw` at the slide, the selected one raised by
  `CARD_SELECTED_OFFSET` with the pointer `hand2.png` under it, `drawHand`),
  the saved card (raised with the pointer when selected), the pile's top
  card (`drawTopCard`: its back), then, while cards are shown, the gradient
  (`drawGradient` with `popPush`: `Graphics.place_gradient` handles it) and
  the deck's texts (2D: the card's name at 34 over its shadow, the pile's
  count at 50, its two info lines and "Deck" at 24, at the mode's fade
  value): the frame's first 2D unless the attack name shows.
* **A card** (`GLCard.draw`): `loadIdentity`, `translate(xPos, y + yOffset,
  -2)`, `rotate(rotation, 0, 1, 0)`; both sides while it turns or lies on
  the pile (`BOTH_SIDES`), else the front: the picture (`card.getImage(0)`,
  gray when the card fits no free slot) and its level's balls (one to three
  `draw3D`s of one texture in a row: likely one batch), the back
  `draw3DBackside` of `CARD_BACK`. The cards move and turn in `Battle`'s
  update (`updatePos`: `xPos` towards the slot, `yOffset` along a line
  (`calc`), `flip(FRONT)` on arrival), not in the draw.
* **The hand** (`GLHand.draw`, after the deck): while `showing` and not
  `done`, `hand1.png` at the target's position, turned by -90 degrees for a
  party member (support).
* **State in the draws:** the slots' and the mode icon's `update()` (their
  rotation), `setAlphaFunc(.5)` and `(0)` (the cards' alpha test), the
  gradient's colour and texture switch, the text state; the first frame's
  `initDraw` (`GLSlot.initDraw` draws both sides of each slot as stray quads,
  `AbstractDeck.initDraw` sets the alpha test to 0).
* **Chunks:** on a floor the deck's 3D (after the panels) is in the scene
  chunk up to its texts; the hand and everything after the deck's texts in a
  SubViewport; while the attack name shows, all of it in SubViewports; in a
  boss area SubViewports only. Expect merges: a card's balls, the hand's
  `transball.png` slots, weapon slots of one type (one image), maybe the
  cards' backs on the pile: probe them per frame (as the panels'), and keep
  each merged batch one node (the panels' `show_panel_quad` rule, which can
  become a shared helper of `scenes/battle/`'s quad nodes: `PanelQuad` holds
  any number of quads).
* **Coverage** known: `battle_panels` (the weapon's slots flipped and back
  frame by frame, discards, the deck emptied and shuffled), the `effects_*`
  cases (cards into slots), every battle shot (the deck, the pointer, the
  hand on an enemy). To check with the probe and shoot: the cards flying
  into the slots and turning, frame by frame; the saved card (SQUARE) with
  its pointer; gray cards; cards of levels 2 and 3; a pile of 10 to 19 cards
  (the count's place) and an empty pile; the deck and the weapon sliding in
  and out frame by frame; the hand on a party member (support, turned) and
  on each of three enemies (`battle_rows`' group); a slot of each type.
* **Size M.** The legend's gradient (item 4 of the order; the rows' are done)
  is one `place_gradient` between the hand and the legend's lines: fold it
  into part 3 (S), so that item 4 is done and the next part after the deck is
  the texts among the chunks (item 5) and the effects that are not particles
  (item 6).

**Results of the rollout, part 3 (phase 4.4, `docs/phase4_4_rollout3_prompt.md`;
conventions in docs/ARCHITECTURE.md section 15, "The deck and the hand").**
The deck, the hand and the legend's gradient through step B: a `PanelQuad`
per legacy batch of the weapon's mode icon and slots, the hand's slots and
the save slot, the cards' pictures, balls and backs, the pointer, the deck's
gradient, the target hand and the legend's gradient, each in the chunk and
batch slot of its batch.

* **Baseline** (on b67bcb94): `tools/check.sh` 0 failed (498 scripts); the
  437 cases (`d0base`, 9,044 shots) identical to part 2's `f2node` shot for
  shot and log for log, with the same script errors (3), errors (2,421) and
  exit leak lines (12); only audio-device lines differ (15 vs. 18). Recorded
  from a project copy with 4 jobs (about 25 minutes at 7.5 GB free).
* **Facts** (deliverable 1; a headless probe over the 36 battle cases and the
  two new ones, on part 2's probe: per frame the deck's state (its owner,
  selection, counts, slide, the weapon's mode and slide, each slot's flip at
  its draw, each card's position, target, offset, turn, sides, gray and
  level), the hand's and the legend's, the GL state at the deck's start and
  after each part, and per batch of the deck, the hand and the legend's
  gradient its chunk, index, merge and render state; 52,244 deck frames),
  where they add to or differ from the prompt and the entry above:
  * The order is the prompt's. The deck is drawn in every mode but TALKING
    (3,867 frames draw no deck), off the screen while hidden (its last owner's
    deck between turns).
  * Batches: the deck's are contiguous in every frame, 5 to 28 (12 to 43
    quads), right after the enemy row's (node slots since part 2), and
    nothing merges into them from the panels or out of them into the hand or
    the legend. Merges inside the deck: the hand's slots (`transball.png`,
    one batch), a card's balls, weapon slots of one image next to each other,
    and, depending on the state, the backs of two cards turning side by side
    when the second is gray: a gray card that turns draws its back first,
    then its gray front (`side = currentSide[i] + 1`), so its back follows
    the first card's back (1,355 frames, 122 shots). Cards are never drawn
    twice in a frame.
  * Chunks: in a labyrinth (35,209 frames) the deck is in the floor's scene
    chunk but in the first SubViewport after the attack name while it shows;
    in a boss area (17,035 frames) in the first SubViewport; the hand and
    the legend's gradient follow the deck's lines as the first batches of
    the next SubViewport; with no
    card shown (`battle_panels`' emptied deck: 153 frames, 27 shots) the deck
    draws no gradient and no lines, and the hand and the legend's gradient
    stay in the scene chunk after the deck (the legend's lines are then the
    frame's first 2D). The deck's gradient is always followed by its lines
    (`c` is never null while cards are shown).
  * Render states: never additive or opaque; depth test off (all of it is
    drawn under `ignore_depth_test`), depth write on (off in frames after an
    effect's `endBlend`), back faces culled, unlit (lit only in a boss area's
    first frame), the floor's fog (Forest Path, the frozen floors, Pensara);
    the alpha test as the frame's earlier drawing left it (`GREATER 0`; the
    mode icon and the slots `GREATER .1` in some frames), `GREATER .5` for
    the weapon's cards (`setAlphaFunc(.5)`, then 0 after them, so everything
    after the weapon is `GREATER 0`); every quad white; the gradients
    untextured, black at .8 on top and .3 at the bottom.
  * The state: the deck starts from white, `Graphics.color` 1, the texture
    the rows left; it leaves `GREATER 0`, white, its last quad's texture
    (mostly the pile's back); the hand leaves `hand1.png`, the legend white
    and the texture as found. The slots' flip steps per draw (`GLSlot.draw`'s
    `update()`: 10 degrees a draw, the side switched half-way), the mode
    icon's too; the cards move (0.03 a step) and turn (10 degrees a step) in
    `updatePos`, 18 steps a turn.
  * `GLSlot.initDraw` (each party member's deck in a battle's first frame,
    from `Creature3D.initDraw`) draws both sides of the mode icon and of
    each slot as stray batches: 31 a battle with Slot 1's party (40 with
    Start Menthu1's four, 5 with Kin alone in the tutorial), at the
    modelview the labyrinth left: behind the eye on most floors (z +6 to
    +34), 14 to 50 units in front with the depth test on in others
    (Grivera, the frozen floors, the Hall of Memories, Menthu's floor), at z
    ±0.001 (inside the near plane) in a boss area; in the scene chunk or the
    boss area's SubViewport, never in 2D. No shot showed a battle's first
    frame; the new `battle_deck_init` shoots Grivera's (14 units in front):
    a run with the quads left out draws the same frame, so they show
    nothing there.
  * A deck's cards are dealt (fly from the pile and turn) when it first
    becomes the current deck: Kin's at the battle's start, off the screen,
    so his first turn shows them in place; in Berca and the Hall of Wind
    (seed 1) Zalzi has the first turn, and his cards are dealt as his deck
    slides in. CROSS on a gray card
    does nothing, and CROSS on a gray saved card drops it: it leaves the
    save slot for the deck's list but not the weapon (original; `battle_deck`
    avoids it).
* **Coverage.** The probe over the old cases: the deck, the pointer and the
  pile in every battle shot, cards of levels 1 to 3, gray cards, piles of 20
  and more, 10 to 19 (224 shots) and 1 to 9, the emptied deck and pile
  (`battle_panels`), the slots turning (support) and their back sides, the
  deck and the legend sliding (not frame by frame), the hand on an enemy, a
  card in the weapon; never shot: the saved card, a card flying into the
  weapon or the save slot frame by frame, a card in the weapon while it
  still turns (17 frames), the hand on each party member and on each of
  three enemies, a battle's first frame (`initDraw`'s quads). Three new
  cases (364 shots): `battle_deck` (Berca's Ogres;
  Zalzi's first turn: the deck and the weapon sliding in and his cards dealt
  from the pile and turning, shot every frame; R2: the slots turning, the
  support cards in colour and the others gray, the hand turned on Zalzi, on
  Kin and on Celis; R2 back, the hand on both Ogres; Battle Card flying to
  the save slot while Fungi moves right and a card is dealt, every frame;
  the saved card selected with its pointer, then flying from the save slot
  into the weapon along its line, every frame; Fire flying into the magic
  slot and a card dealt, every frame; the deck, the weapon, the hand and the
  legend sliding out, every frame; the round's result; Kin's turn: his deck
  sliding in, Slow into the weapon (his other Slow turns gray), Battle Card
  dealt and, while it still turns, sent into the weapon, every frame) and
  `battle_deck_three` (the hand on each of three Demon Goblins, around and
  back, and turned on each party member) and `battle_deck_init`
  (Grivera--Second Floor: a shot at the end of each step forward, the last
  one the battle's first frame, then every frame). No new console command.
  The new cases recorded twice on the unconverted code: identical (364
  shots, logs, error lines). The golden `d1gold`: the baseline and the new
  cases (440 cases, 9,408 shots).
* **Built** (ARCHITECTURE section 15): no new scene: `PanelQuad` holds any
  batch of quads; part 2's `CreatureRow.show_panel_quad` became the shared
  `Utils3D.show_quad` (the panels call it too); the bridges
  `Utils3D.place_3d_backside`, `Object2D.show_tex` (drawTex without the
  drawing); the twins in `GLSlot.draw` and `initDraw`, `AbstractDeck._show_slots`,
  `drawHand`, `GLCard._show_card`, `_show_card_draw_list`, `GLHand.draw`, the
  gradients in `GLDeck.draw` and `Legend.draw` (`Graphics.place_gradient`);
  flags `--legacy=battle_deck` (the deck and the hand) and
  `battle_legend_back` (the legend's gradient).
* **Parity** (tolerance 0 everywhere; the final code; node run `d2node`, 440
  cases, 9,408 shots; "the battle cases": the 39 that draw a battle, 2,482
  shots): golden (`d1gold`) vs. node: 9,408 of 9,408 shots
  identical, all 440 logs identical, the same script errors (3), errors
  (2,421) and exit leak lines (12) in every case (only audio-device lines
  differ: 18 vs. 0); `--legacy=battle_deck` and `--legacy=battle_legend_back`
  each vs. the node run and vs. the golden on the battle cases: 2,482 of
  2,482 each, logs and error lines identical; all seven phase 4.4 flags
  (`battle_deck`, `battle_legend_back`, `battle_panels`, `battle_enemy`,
  `battle_screens`, `battle_flash`, `battle_legend`) vs. the golden on every
  case: 9,408 of 9,408, logs and error lines identical, and vs. the node run
  on the battle cases: 2,482 of 2,482; with `--legacy=battle_effects` added,
  vs. a golden with it (`d1goldfx`), on the battle cases: 2,482 of 2,482;
  the new cases recorded twice: 364 of 364. (`battle_deck_init` was added
  after the full runs and recorded alone in each of them.) No difference had to be
  explained: the first node run (a smoke set of 8 battle cases, 849 shots,
  the new cases among them) was already identical.
* **No legacy quad left:** a run of the 39 battle cases with prints in
  `Graphics._emitTriangles` and `show_node` while the deck, the hand, the
  legend's gradient and `GLSlot.initDraw` draw (headless): flags off 52,331
  deck frames (11,747 with the hand), 1,126,101 node calls (none in 2D) and
  no legacy emission; with `--legacy=battle_deck,battle_legend_back` no node
  call and 1,769,472 legacy quads (the 643,371 more are the merged quads: a
  card's balls, the hand's slots, weapon slots of one image, two gray backs,
  82 of initDraw's).
* **Frame rate** (normal runs: no `--seed`, windowed, one at a time, the
  shipped saves; `fps=` every 0.5 s for 11 s at a party turn, the first
  second dropped; legacy `--legacy=battle_deck,battle_legend_back` → node;
  random enemy groups): capped 60 → 60 on a floor (Berca Desert--South) and
  in Serphia's boss area; uncapped on the floor 318, 297, 290 → 291, 286, 268
  (the runs met a Stitchman, a Stitchman, an Ogre → a Stitchman, an Ogre, two
  Ogres), in the boss area 362, 411, 403 → 360, 322, 374. The node runs are
  lower in five of six pairs, by up to about 10 % (the spread between
  repeats is as large): likely a small real cost, about 25 more meshes
  rebuilt every frame (each `PanelQuad` rebuilds its `ArrayMesh` in
  `show_quads`, as the panels' do). Not profiled; rebuilding a mesh only when
  its quads change is the later option (most of the deck's are the same
  from frame to frame), and step C replaces the per-frame rebuild anyway.
* **Still legacy** in the battle's 3D: `AttackBackground` and `EnemyCard`
  (row 1b: one quad each, three stray quads each in `initDraw`), the
  effects that are not particles, the party's red screen (never visible);
  the texts among the chunks (the attack name, the deck's and the legend's
  lines, the attack texts). The deck's state, input and timing (the slides,
  the cards' moves and turns, the slots' flips) stay legacy (step C).
* **Found on the way:** a gray card that turns draws its back before its
  gray front, so two turning cards' backs can share a batch; CROSS on a gray
  saved card takes it out of the save slot without putting it anywhere it
  is drawn (both original); `GLSlot.initDraw`'s stray quads are sometimes in
  front of the eye (46 units, behind the floor's walls with the depth test
  on), not only behind it; part 2's probe patch finds two of its anchors
  twice in code that has the panels' twins (`probe_panels_patch_head.py`
  patches both).

**Prepared after part 3 (2026-11-18): part 4, the texts among the chunks.**
Plan 9.4's order holds: the deck changed neither the order nor the place
(nodes in their batches' slots moved nothing on the screen), and with the
enemy, the panels, the deck, the hand and the legend's gradient converted,
the battle's 3D between its texts is nodes but for two small quads of row 1b
and the effects that are not particles. What the frame draws, from part 3's
probe (every battle frame of the 38 battle cases; "S" the floor's scene
chunk, "V" a SubViewport, "T" GLBackend's 2D text):

* **The layouts.** On a floor, in most frames: S (the enemy, the attack
  background, the enemy's card, the rows, the deck), T (the deck's lines), V
  (the hand, the legend's gradient), T (the legend's lines), V (the
  effects, during ANIMATE), T (the attack texts: during ANIMATE twice,
  `Animation.draw`'s then `Battle.drawBattle`'s), V (the weather's front pass
  and the minimap). While the attack name shows: S (the enemy, the attack
  background), T (the attack name), V (the enemy's card, the rows, the deck),
  T, V (the legend's gradient), T, …. With no card shown (the deck emptied,
  `battle_panels`) the deck draws no lines: the hand and the legend's
  gradient stay in S and the legend's lines are the first 2D. In a boss area
  every 3D chunk is a SubViewport, and nothing is drawn after the battle's
  last text. TALKING: the enemy and the rows only.
* **What each text draws** (all GLBackend's 2D, `Graphics._drawText`):
  * the attack name (`Attack.draw`, while an enemy attacks: 7,498 probed
    frames, 352 shots, 22 cases): after `AttackBackground`'s quad,
    `setFontSize(46)`, the name slid in by `pos += SPEED` (60 px) per draw
    (state stepped in the draw) to its centre, `drawWithShadow` twice: a
    black copy 3 px down and right of a point that slides in from the other
    side (`dest + |pos - dest|`), then the white line at `pos`; each
    `drawWithShadow` is a black line 1 px down and right, then the line
    (`drawString`, alpha 1): four lines;
  * the deck's lines (`GLDeck.draw`, while cards are shown; 52,091 frames,
    2,267 shots): `startText` at the mode's fade value, black copies 2 px
    down and right, then white (`setTextColorAndApply(1, 1)`): the card's
    name at 34, the pile's count at 50 (centred, 5 px further left for 10 to
    19 cards, none when the pile is empty), its two info lines and "Deck" at
    24, at a y that slides with the deck;
  * the legend's lines (`Legend.draw`, every frame, off the screen while it
    is hidden; 52,244 frames, 2,294 shots): six lines at 24 (`setFontSize(40)`
    first, which `startText`'s 24 replaces), black, then white 2 px up and
    left, at an x that slides with the legend; "Offense" for "Support" in
    support mode;
  * the attack texts (`AttackText.draw`: damage, "Miss!", "Critical Hit!",
    the shuffle's "Shuffle" (`Animation.init` with a text); 17,541 frames in `drawBattle`, 10,076 in
    `Animation.draw`, 818 and 489 shots): per text `setColor(colour, life)`
    and `setBlendFunc(ONE_MINUS_SRC_ALPHA)`, the text at the screen point of
    its eye-space position (`draw3DText`: the modelview `translate(0, 0,
    -2)`, `scale(0.8)`; the font size scaled to the projection: 40, 30, bold
    20 and bold 16 become about 74, 56, 37 and 30 px), red or green at
    `life`; `loadIdentity` after. During ANIMATE each text is drawn twice per
    frame (as the Java), so it looks brighter.
* **What a UI node there changes.** A node of `show_ui` takes the text's
  slot in the frame's 2D order; from there on the frame's legacy 2D goes to
  the UI layer's canvas and every later 3D chunk is a SubViewport composited
  on the UI layer (ARCHITECTURE section 12): on a floor the hand and the
  legend's gradient, the effects, the weather's front pass and the minimap
  (and, while the attack name shows, the rows and the deck), in a boss area
  everything after the first text. The scene chunk before the first text is
  unchanged, and so is every chunk's content and order; only the layer of the
  composite changes, which should draw the same pixels (to prove: the 8.3
  1/255 is gone since the walls are drawn in a fixed order). The levels only
  rise in a frame: the top layer, the mission and the dialog are UI or
  Transition nodes after it anyway. A `Label3D` (or Controls placed with
  `Camera3D.unproject_position`) would draw the text in the 3D chunk with
  Godot's glyph rendering, in the chunk's blending (linear in the floor's
  scene, sRGB in SubViewports), not JOGL's: a look change (decision 8).
* **State the texts change:** the attack name's `pos` (per draw) and font
  size 46; the deck's and the legend's `startText`/`finishText`, font sizes
  (34, 50, 24) and text colours (black, then white); the attack texts' colour
  (`setColor` at `life`), blend function and the modelview (`loadIdentity`
  after). Each twin keeps them (the font size and text colour the next text
  starts from; the colour left after the attack texts is what the weather's
  front pass and the minimap start from).
* **The remaining legacy 3D of row 1b:** `AttackBackground` (the attack
  name's background, drawn every frame, off the screen while hidden) and
  `EnemyCard` (the enemy's card, sliding in while it attacks), each one
  `drawTex` (and three stray quads each in `initDraw`): `Object2D.show_tex`
  converts them as it did `GLSlot`; they belong with the attack name (the
  background is drawn right before it).
* **Coverage known:** every text in many shots (above); the legend in
  support mode, the pile's count for 10 to 19 cards, an empty pile, three
  enemies' attack names (`battle_rows`), a boss's attacks in his area. To
  probe and shoot: the attack name sliding in frame by frame (`pos` per
  draw), "Miss!", "Critical Hit!" (`battle_flash`'s crits), the shuffle's
  text, support numbers (green), several texts at once, a text fading out
  frame by frame, the deck's lines while it slides; the font sizes and
  positions per text (print them, as the 2D top layer's probe did).
* **Battle.tscn under the camera rig: not with the texts.** It moves the
  battle's 3D into the floor's world, under every 2D of the frame, so a 3D
  part drawn after a text today would go under it: the hand and the legend's
  gradient after the deck's lines, the effects after the legend's lines, the
  weather's front pass after the attack texts (rain and snow over them
  today). Whether any of those overlap on the screen needs the probe's
  rectangles; at least the weather's front pass and the large effects do.
  That is a look change for the user to decide (with decision 8 and step C);
  a boss area would also need a camera of its own (its SubViewports' sRGB
  compositing). Recommended: part 4 = the four texts as UI nodes in the
  frame's order (`ShadowText` for the attack name; line nodes as the top
  layer's for the deck's and the legend's lines; a node for the attack texts
  at their projected points and sizes) with `AttackBackground` and
  `EnemyCard` as `PanelQuad`s; then part 5, the effects that are not
  particles; then the minimap's node as the default (8.4), the closing of
  4.4 and step C, where `Battle.tscn` under the rig comes with the decision
  on the texts' order. Size M.

**Results of the rollout, part 4 (phase 4.4, `docs/phase4_4_rollout4_prompt.md`;
conventions in docs/ARCHITECTURE.md section 15, "The texts among the
chunks").** The texts among the battle's 3D chunks (the attack name, the
deck's lines, the legend's lines, the attack texts) as UI nodes in the
frame's 2D order where each was drawn, and the last legacy quads of row 1b
(`AttackBackground`, `EnemyCard`) as `PanelQuad`s, through step B.

* **Baseline** (on b3e76ba1): `tools/check.sh` 0 failed (498 scripts); the
  440 cases (`t0base`, 9,408 shots) identical to part 3's `d2node` shot for
  shot and log for log, with the same script errors (3), errors (2,421) and
  exit leak lines (12) in every case, and no audio-device line in either.
  Recorded from a project copy with 4 jobs (25 minutes at 7.8 GB free).
* **Facts** (deliverable 1; a headless probe over the 39 battle cases, on
  part 2's probe: per battle frame every 2D text drawn (its part, string,
  baseline, size, font, colour, canvas key and level), the GL and text state
  where each text starts and ends, the attack name's slide, the
  `AttackBackground`'s and `EnemyCard`'s batches with their render state and
  `initDraw`'s; 56,198 battle frames), where they add to or differ from the
  prompt and the entry above:
  * Every text is drawn on LegacyLayer (level 0) in every frame: nothing UI
    comes before the battle's texts. Canvas keys: the attack name's alpha
    test is `GREATER .1` (`BattleEnemy.draw` sets `setAlphaFunc(.1)` before
    `attack_.draw`), the deck's and the legend's `GREATER 0`, the attack
    texts' `GREATER 0` or `GEQUAL .01` (after an effect's `endBlend`); never
    additive (the attack texts set `ONE_MINUS_SRC_ALPHA` first).
  * The attack name (7,498 frames, 352 shots, 14 attacks: Attack, Bite,
    Crush, Scythe, Wrath of Ophiuchus …; the new case adds Heal): four lines
    at 46, plain, alpha
    1: black at (shadow + 4, 739) and (shadow + 3, 738), black at (pos + 1,
    736), white at (pos, 735), where `shadowX = dest + |pos − dest|`. `pos`
    starts at minus half the name's width at 50 and steps 60 px a draw for
    8 frames, then lands on `dest` (512 − half the width; the last step is
    the remainder), so the shadow slides in from the right as the name
    slides in from the left and both meet on the 9th frame. It starts from
    the font size 46 it sets, white text and `Graphics.color` 1, the alpha
    test `GREATER .1`, `attackBack.png` bound; it leaves the size 46 and
    white text (the deck's text after it sets its own).
  * The deck's lines (52,178 frames, 2,341 shots): 6, 8 or 10 lines: the
    card's name at 34 (black at (762, y + 2), white at (760, y)), the
    pile's count at 50 centred on 72 and 70 (67 and 65 for 10 to 19 cards;
    none for an empty pile: 6 lines), the card's info at 24 (black at x 762,
    white at 760; the second info line is empty for most cards and draws
    nothing) and "Deck" at 24 (49 and 47). y = 660 + 200 × (−slide − .65),
    rounded: 660 shown, 860 hidden. The black copies at `startText`'s alpha
    (the mode's fade value: below 1 during a fade, in 1,527 frames), the
    white lines at 1. It starts from whatever size the
    frame left (24, 46 after the attack name, 26 after a screen, 40) and
    text colour (white, red after a result screen's value); it leaves 24 and
    white.
  * The legend's lines (52,331 frames, 2,368 shots): twelve lines at 24 (the
    40 `draw` sets is replaced by `startText`'s 24): the six in black at x
    680 + 600 × slide (80 shown, −520 hidden, −579 before its first show)
    and y 244 to 444 by 40, then the six in white 2 px up and left;
    "Offense" for "Support" in 175 frames (support mode); black at the fade
    value, white at 1.
  * The attack texts (17,619 frames in `Battle.drawBattle`, 10,076 in
    `Animation.draw`, 885 and 489 shots): `Animation.draw`'s texts are
    `Battle.drawBattle`'s in every ANIMATE frame (drawn twice); 1 to 6 texts
    a frame. Sizes: bold 16 → 30 px (SMALLEST: the enemies' and most
    others), plain 30 → 56 px (MEDIUM: a card's damage, its effect text),
    bold 20 → 37 px (SMALL: "Shuffle" only), plain 40 → 74 px (LARGE: an
    enemy's heal, never in the old cases); the eye-space point at z −2
    through `scale(.8)`, so f ≈ 463.5 and the baseline is not on whole
    pixels. Strings: numbers, "No Damage", "Miss" (an enemy's miss, red) and
    "Miss!" (a card's, green on a support target), "Critical Hit!",
    "Immune!", "Instant Kill!", "Open wound!", "Drained 163", "Shuffle", the
    boosts' "Attack Up!", "Agility down!" and the like; red, or green for
    support. Each text sets `setColor(r, g, b, life)` and
    `setBlendFunc(ONE_MINUS_SRC_ALPHA)`; the colour left is the last text's
    at its life, which the weather's front pass and the minimap start from
    (or the effects' colour when no text is drawn).
  * `AttackBackground` and `EnemyCard`: one batch each in every frame (off
    the screen while hidden), never merged with a neighbour: on a floor in
    the scene chunk, right after the enemy (and its particle systems' GPU
    nodes) and before the attack name or the enemy's card; the card before
    the character row; while the attack name shows, the card is in the
    SubViewport after it. Render states: depth test and write on (write off
    after an effect's `endBlend`), back faces culled, unlit, the floor's
    fog, the alpha test `GREATER .1` (the background: set before the attack
    name) and `GREATER 0` (the card), white; the card shows the attack's
    image, a magic element's or Cure's. Their `initDraw` quads (a battle's
    first frame: 26 battles) are four batches at the modelview the labyrinth
    left, in the minimap arrow's yellow and the alpha test the frame left
    (`LEQUAL 1` or `GREATER .1`), in the scene chunk or a boss area's
    SubViewport.
  * The layouts are the entry above's (S, T, V, T, V, T …); the attack
    name's frames start a SubViewport after the attack background. The
    weather's front pass over a battle is not where the entry above puts it:
    its reserved slot falls in the SubViewport after the battle's texts
    (`reserve_scene_slot` gives no slot there: `R:V1:-1` in the probe), so
    the GPU rain or snow is drawn in the floor's world at its own sorting
    offset, under the whole battle, in every frame with battle text (only
    TALKING frames keep it over the battle's batches). That is so since the
    dungeon particles phase (P2, 6.12) and is no part's change; "rain and
    snow over the attack texts today" (above) does not hold.
  * The party's red screen: still never drawn (the probe's `Pc<i>red` tag
    marks the hidden party member's later nodes, not a red-screen batch).
* **What a UI node there changes** (deliverable 1): from a text's node on,
  every later 3D chunk of the frame is a SubViewport composited on the UI
  layer, with the same content, order and boundaries (a node ends the
  current canvas item and chunk as the legacy text did; an empty string
  draws nothing and ends nothing, and the twins show no node then). Per
  layout: on a floor the hand and the legend's gradient, the effects, the
  minimap (and the enemy's card, the rows and the deck while the attack name
  shows) move to UI; in a boss area everything after its first text. No later
  legacy 2D or node expects LegacyLayer (only GLBackend reads the levels;
  the mission, the dialog and the top layer were UI or Transition nodes
  after them already). Checked with one text first: the legend's lines alone
  as a node (the other four flags on) on a smoke set of 10 battle cases (the
  rain and the snow, a boss area, Demolish's spheres, Death and Slow,
  Menthu's Flame, the shuffle, the first frame, the new case: 1,361 shots):
  identical to the golden, so the composite on the UI layer draws the same
  pixels.
* **Coverage** (deliverable 1). The probe over the old cases: the attack name
  sliding in frame by frame (`battle_enemy`: all 8 sliding frames;
  `battle_rows`: 16), "Miss" (134 shots), "Miss!" (8), "Critical Hit!" (35,
  `battle_flash`, `effects_offense_3`), "Shuffle" (42, `battle_panels`),
  green numbers (39), several texts at once (in most attack-text shots), the
  deck's and the legend's lines sliding frame by frame (`battle_deck`,
  `battle_result`, `battle_rows_boss`, `battle_spoils`), the support
  legend; not shot: a text from its first frame to its last (the best: 96
  of 125), the LARGE size (an enemy's heal: never drawn in a probed frame).
  One new case (379 shots): `battle_texts` (Berca's Ogres: Battle Card 1's
  264 from its first frame to its last, 125 frames; the console's `heal
  -700 enemies` puts both Ogres below half their life, where an Ogre may
  heal itself (`EnemyLogic.makeMove`), and TRIANGLE ends the party's turns
  until one does, 55 s later with seed 1: its attack name "Heal" sliding in
  and its 682 in green at 74 px, beside a "No Damage", every frame). No new
  console command. Timed with headless probe runs of the script first. The
  new case recorded twice on the unconverted code: identical (379 shots,
  logs, error lines). The golden `t1gold`: the baseline and the new case
  (441 cases, 9,787 shots).
* **Built** (ARCHITECTURE section 15): `scenes/ui/AttackTexts` (a Control
  that draws each text with `draw_string` at its projected point and pixel
  size); the bridges `Graphics.place_multi_string`,
  `place_multi_centered_text`, `AttackText.place_3d_text` (`draw3DText`'s
  arithmetic, which the legacy path calls too), `AttackTextText.place_text`;
  the twins `Attack._show_with_shadow` (two `ShadowText`s), `GLDeck._show_lines`
  and `Legend._show_lines` (a `MenuText` each, `AbstractPage.show_lines`),
  `AttackText._show_texts`, and `Object2D.show_tex` in `AttackBackground`'s
  and `EnemyCard`'s `draw` and `initDraw`; flags `--legacy=battle_attack_name`,
  `battle_deck_text`, `battle_legend_text`, `battle_attack_text`,
  `battle_enemy_quads`.
* **Parity** (tolerance 0 everywhere; the final code; node run `t2node`, 441
  cases, 9,787 shots; "the battle cases": the 40 that draw a battle, 2,861
  shots): golden (`t1gold`) vs. node: 9,787 of 9,787 shots identical, all 441
  logs identical, the same script errors (3), errors (2,421) and exit leak
  lines (12) in every case (no audio-device lines on either side); each of
  the five new flags (`battle_attack_name`, `battle_deck_text`,
  `battle_legend_text`, `battle_attack_text`, `battle_enemy_quads`) vs. the
  node run and vs. the golden on the battle cases: 2,861 of 2,861 each, logs
  and error lines identical; all twelve phase 4.4 flags (the five and
  `battle_deck`, `battle_legend_back`, `battle_panels`, `battle_enemy`,
  `battle_screens`, `battle_flash`, `battle_legend`) vs. the golden on every
  case: 9,787 of 9,787, logs and error lines identical, and vs. the node run
  on the battle cases: 2,861 of 2,861; with `--legacy=battle_effects` added,
  vs. a golden with it (`t1goldfx`), on the battle cases: 2,861 of 2,861; the
  new case recorded twice: 379 of 379. No difference had to be explained:
  both smoke sets (above) were already identical.
* **No legacy text or quad left:** a run of the 40 battle cases (60,121
  battle frames, headless) with counters in `Graphics._drawText`,
  `AttackText.draw3DText`, `Graphics._emitTriangles`, `show_ui` and
  `show_node` while the five parts draw (the attack name, the deck's and the
  legend's lines and the attack texts; `AttackBackground` and `EnemyCard`
  with their `initDraw`): flags off 162,077 UI nodes in 56,254 frames and
  108,548 3D nodes in 54,190 frames, no legacy text and no legacy triangle;
  with the five flags no UI node, no 3D node, 1,227,729 legacy texts (each
  line of the deck and the legend, the attack name's two, each attack text;
  a UI node holds a group of them) and 108,548 legacy 3D quads in the same
  frames.
* **Frame rate** (normal runs: no `--seed`, windowed, one at a time, the
  shipped saves; legacy (the five flags) → node; medians of `fps=` every
  0.5 s for 11 s at a party turn with no input (the deck's and the legend's
  lines), every 0.25 s for 3 s after Battle Card 1 (its attack texts), every
  0.5 s for 11 s of enemy turns (TRIANGLE: attack names and texts), the
  first second of each dropped; random enemy groups on the floor): capped 60
  → 60 in all three on a floor (Berca Desert--South) and in Serphia's boss
  area. Uncapped on the floor (the runs met a Stitchman, two Ogres, two
  Ogres → a Stitchman, two Ogres, a Stitchman): turn 312, 305, 306 → 325,
  299, 324; cast 291, 288, 291 → 320, 284, 315; enemies 291, 307, 302 →
  303, 291, 300. In the boss area: turn 436, 353, 365 → 372, 430, 420; cast
  414, 340, 347 → 349, 405, 403; enemies 370, 357, 356 → 377, 346, 368. No
  difference beyond the spread between repeats (up to 80 in the boss area):
  the texts' nodes cost nothing measurable. One of these runs (the boss
  area, uncapped, node) crashed at exit (below).
* **Still legacy** in the battle's 3D: the effects that are not particles
  (Demolish's spheres, Death's and Slow's images; the Elements colour, which
  draws nothing) and the party's red screen (never visible). The state, the
  input and the timing (the attack name's slide in its draw, the texts' life
  in their update, the slides) stay legacy (step C).
* **Found on the way:** the GPU weather's front pass is under the battle in
  every frame with battle text, since P2 (above); `SwordBackground` (Battle
  Card's "ground" quad) is never drawn, because `ParticleSystem.drawable` is
  never assigned (the Java neither: Appendix); GLBackend's lights are global
  shader parameters read when the frame renders, so Demolish's spheres are
  lit by the state its `end` pops back, not by its light 2 and material
  (part 5, below). One normal run crashed at exit: the frame-rate run in
  Serphia's area, uncapped, node, segfaulted after AutoPlay's `quit` (every
  sample taken; nothing printed, no Godot crash handler output, no Windows
  application error event; the memory watchdog stopped nothing, one run
  alone). Not reproduced: 10 more runs each way of the same script
  (alternating node and legacy) and the other two node runs of the frame
  rates exited 0, as did every parity run of the node code (441 cases in
  `t2node` and `t2allf`, the flag sets). Unexplained; one crash in 13 node
  runs of that script, none in 13 legacy runs; a teardown crash would need a
  debug build's backtrace to tell.

**Prepared after part 4 (2026-11-20): part 5, the effects that are not
particles.** Plan 9.4's order holds: the texts changed neither the order nor
the place (UI nodes in their slots moved nothing on the screen), and after
part 4 the battle's 3D is nodes but for these effects and the party's red
screen. From the code and part 4's probe (its `X<class>` tags of each packet's
systems):

* **What each draws, and where.** All of them in `Animation.draw` (a card's
  effect, during ANIMATE), in the SubViewport after the legend's lines
  (composited on the UI layer since part 4) and before the attack texts; in
  a boss area in its SubViewports. None was met among an enemy's particle
  systems (`BattleEnemy.draw`).
  * Demolish (`SphereParticleSystem`, `SphereParticle`; `effects_magic_4`,
    `effects_area_2`): per living particle with z ≥ −6, `translate(pos)`,
    `gluSphere(size, 50, 50)` (5,000 triangles), `translateBack`. `start`
    pushes the matrix and the lighting attributes, puts GL_LIGHT2 at (0, 2,
    0) (positional; ambient 0, diffuse and specular 1), disables the texture
    and lights 0 and 1, sets the colour black and the material (ambient 0,
    diffuse (.2, 0, .2), specular 1, emission 0, shininess 100); `end` pops
    both. Batches: lit, untextured, depth test and write on, back faces
    culled, `GREATER 0`, not additive; consecutive spheres merge into one
    batch up to 60,000 vertices (`MAX_SURFACE_VERTS`): 2 to 6 and more
    batches a frame. The look: GLBackend's lights and material are global
    shader parameters read when the frame renders, after `end` popped them,
    so the spheres are lit by the restored state (the floor's lights and
    material in a labyrinth), not by light 2 and the purple specular
    material; and GLBackend has no specular term (7.5). A node with
    GLBackend's material keeps that look; the original's is a look change
    (decisions 2 and 8).
  * Death (`ImageParticleSystem`; `effects_magic_5`): one quad a frame
    (`particles[0].drawParticle`) with one of three images (`death0`–`2.png`),
    one batch. Its first draw starts a coroutine (`_animate`, `Scheduler`):
    the life up by .05 every 30 ms to .5, 500 ms, the image flipped between
    1 and 2 four times (180 and 100 ms), 180 ms, `plainDestroy()` (the hit:
    the battle's `isDestroyed`), then the life down by .025 every 30 ms to
    0 (`isDead`: the next card).
  * Slow (`SlowParticleSystem`; `effects_magic_5`, `battle_panels`, `boss`):
    three quads a frame at the source (the clock at the particle's life +
    .5, then the hour and the minute hand rotated about z by `hourTheta` and
    `minuteTheta`, which `update` advances by 60 and 720 degrees a second),
    each its own texture: three batches. Its coroutine as Death's, with 750
    ms before `plainDestroy`.
  * Elements (`EnemySystem`): draws nothing; its `draw` sets the enemy's
    colour (`BattleEnemy.setColor`), which the enemy, drawn earlier, takes a
    frame late. Unreachable (the neutral Elements card fails in
    `ResultScreen.calcResult`).
  * Battle Card's `SwordBackground.drawGround`: never drawn (above).
* **What the battle waits on:** `Animation.update` steps each packet;
  `isDestroyed()` lands the hit (`attackTarget`, the enemy's hide), `isReady()`
  starts the next card, `isDead()` removes it. Death's and Slow's are timed
  by their coroutines (game time); Demolish's by its legacy particles (the
  sphere systems are not GPU systems: no `reduce_for_waits`). Step B keeps
  all of it: the coroutines start in the draw (their first draw), so the
  twin must start them where the drawing did.
* **State in the draws:** the spheres' matrix and attribute push and pop,
  light 2, the material and the colour; Death's and Slow's binds, the
  matrix push, translate, rotate and pop, the particle's life raised by .5
  and set back (Slow), the coroutines' start (`hasStarted`, `hasInited`:
  `loadGLTextures` on the first draw).
* **Coverage** known: Demolish 3 on a floor and in Serphia's area, Death 3
  and Slow 3 on Memory Taur, Slow in `battle_panels` and `boss`. To probe
  and shoot: Death's image flips frame by frame, Slow's hands frame by frame,
  Demolish 1 and 2, the spheres' merges per frame (which spheres share a
  batch), the spheres in a boss area's first frames, each effect's last
  frames (its fade to 0).
* **Recommended:** one node per legacy batch in its slot, as the panels'
  (`Utils3D.show_quad`'s merge rule for Death's and Slow's quads; the
  spheres' triangles through `Graphics.begin_capture_3d` / `end_capture_3d`
  as the minimap's, one node per captured batch, in `material_3d`, so the
  merges and the globals' look stay), the coroutines and the per-draw state
  in the twins. Flag `--legacy=battle_effect_draw` (or one per kind). Size
  S–M.
* **What is left of the battle on the 3D bridge after part 5:** the party's
  red screen (`Character3D.draw`: a 2D image at z 0 behind the near plane,
  never visible; keep it as a legacy batch, make it a node, or drop it: the
  user's decision before the closing) and the flags' legacy paths. Then the
  minimap's node can be the default (8.4: its battle frames are identical
  since part 1), and phase 4.4 can close: the flags and their legacy drawing,
  `battle_effects` and `effect_waits` (section 11), the helpers only they
  call (`AbstractCard.drawCard`, `LevelUpBar.draw`, `drawWithShadow`'s last
  caller `Attack.draw`'s legacy path); then step C (decisions 3 and 6) with
  `Battle.tscn` under the rig and the decision on the texts' order (the
  weather's front pass, now under the battle, is part of that decision).

**Results of the rollout, part 5 (phase 4.4, `docs/phase4_4_rollout5_prompt.md`;
conventions in docs/ARCHITECTURE.md section 15, "The card effects that are
not particles").** Demolish's spheres, Death's image and Slow's clock and
hands through step B: a `PanelQuad` per legacy batch in its chunk and slot
(the spheres' triangles captured from the legacy `gluSphere`, merged three to
a batch as before); the legacy systems keep the particles, the coroutines and
the waits.

* **Baseline** (on 54221fca): `tools/check.sh` 0 failed (499 scripts); the
  441 cases (`p0base`, 9,787 shots) identical to part 4's `t2node` shot for
  shot and log for log, with the same script errors (3), errors (2,421) and
  exit leak lines (12) in every case; only 16 audio-device lines (WASAPI) in
  8 cases. Recorded from a project copy with 3 jobs (32 minutes at 5.4 GB
  free).
* **Facts** (deliverable 1; a headless probe over the 40 battle cases and the
  four new ones, in every frame where a packet holds a sphere, image, slow or
  enemy colour system: each 3D batch, node and slot of the battle's drawing
  with its chunk, index and merge, and for the effects' batches their render
  state and vertex counts; each system's state (its delay, particles, life,
  image, the hands' angles, the spheres' depth, the coroutine's step); the GL
  state at `Animation.draw`'s start, around each packet's `start` and `end`
  and before the attack texts; the global lights and material at the frame's
  end; per update the waits (destroyed, the hit, `isReady`, `isDead`, the
  removal); 1,442 effect frames in nine cases), where they add to or differ from the
  prompt and the entry above:
  * Where: on a floor the effects are the first batches of the SubViewport
    after the legend's lines (composited on UI), in Serphia's area of the
    SubViewport after them; after them Animation's attack texts (a UI node:
    the chunk ends) or, in frames without one, the weather's front pass and
    the minimap in the same SubViewport. Nothing merges into an effect's batch
    and an effect's batch merges only into the sphere batch before it.
  * Not only `Animation.draw`: an enemy's attack frame plays a card's packet
    (`AttackInfo.getCardSystem`) in `BattleEnemy.draw`, right after the
    enemy's node: Salmonman's and Memory Salmonman's first attack, Chrono
    (their scripts' first list), and Menthu's "Salmonman's Distortion" (two
    packets) play Slow's, at size .4 at the attack's card source + (0, 0, .5);
    on a floor in the scene chunk (the floor's world: its depth and linear
    blending), before the attack background's node, with the alpha test the
    frame left (`GREATER .1`) and Salmonman's colour (.7) and texture bound
    before it. No old case reaches his first turn (the entry above: "none was
    met"). `BlackDeath` (an image system) is in no enemy's data;
    `SerphiaDeath` is particles (GPU).
  * Demolish: 4, 8 or 12 systems of one particle (level 1 to 3), a ring's
    spheres 230 ms apart; all vanish at once when the packet is destroyed
    (`SphereParticleSystem.update` kills them); 101 frames drawn a cast. Each
    sphere is 15,000 vertices (2,500 quads), so three share a batch (a fourth
    would make 60,000, not below `MAX_SURFACE_VERTS`): 1 to 4 batches a frame
    (level 1: 3 + 1; level 3: 3 + 3 + 3 + 3), in drawing order (ring by ring).
    Render state: lit, untextured, not additive, not opaque, depth test and
    write on, back faces culled, `GREATER 0`, no fog on the probed places
    (Berca, the Hall of Memories, Serphia's area); colour black (a lit vertex
    takes the material's). `start` pushes the matrix (its stack 1 → 2 on a
    floor: the labyrinth's push; 0 → 1 in a boss area) and the lighting
    attributes (0 → 1), turns the texture and lights 0 and 1 off, lighting
    and light 2 on (at (0, 2, 0) in eye space: the modelview is the identity),
    sets the purple material; `end` pops both: the colour white, the texture
    on, lighting off and the place's lights and material again. The attack
    texts start from white, `GREATER 0`, `ONE_MINUS_SRC_ALPHA`, the depth
    mask on, the legend's texture bound and the last sphere vertex's normal
    (glPopAttrib's lighting bit has no normal, as in GL).
  * The light state the spheres are rendered with (the global shader
    parameters at the frame's end): on Berca's floor lights 0 (at the eye,
    ambient and diffuse .8, attenuation 1, .01, .01) and 1 (ambient 1, no
    direction), material ambient and diffuse .7, emission .1: the spheres
    clamp to flat white discs; in the Hall of Memories light 0 alone
    (ambient and diffuse 1), material ambient .8, diffuse .7: near white; in
    Serphia's area no light enabled (light 2's values left in the first slot,
    switched off) and GL's default material (ambient .2, diffuse .8): .04,
    flat near-black discs. Never light 2 and the purple material; no
    highlight (GLBackend has no specular term).
  * Death: one quad (size .7 at (0, 0, −4)), its own batch, textured
    (`death0`–`2.png`), unlit, depth test and write on, culled, `GREATER 0`,
    white at its life; 149 frames: its first frame at life .05 (the
    coroutine's first step runs inside the draw, before its first await),
    image 0 while it fades in (19 frames, to .5) and for 500 ms, then image 1
    (180 ms) and 2 (100 ms) four times and image 1 (180 ms): 75 frames of
    image 1, 24 of image 2; `plainDestroy` 2,133 ms after the first draw (game
    time); the hit and the next card (`isReady`) in the next frame's update;
    the life falls from .5 to 0 in about 20 frames (the coroutine's .025 every
    30 ms and the destroy fade of the particle's update together), then
    `isDead` removes the packet. It leaves its image bound, the colour at its
    life and the texture coordinate (0, 0).
  * Slow: three quads, three batches (`clock.png`, `clockHour.png`,
    `clockMinute.png`) in Death's render state (the enemy's: `GREATER .1`, in
    the scene chunk); the clock at the particle's life, the hands at the
    life + .5 (the prompt had the clock at the life + .5); the hour hand 2
    and the minute hand 24 degrees a 30 Hz step (every other frame); 87
    frames, `plainDestroy` 1,083 ms after the first draw, the fade out about
    20 frames. It leaves the minute hand's texture and the colour at the
    life + .5.
  * Elements (`EnemySystem`): no probed frame (unreachable, as known).
  * The waits: Death's and Slow's by their coroutines (game time), Demolish's
    by its particles; the twins start the coroutines in the same draw, so the
    waits do not depend on the flag (the frames are identical, below).
* **Coverage.** The probe over the old cases: Demolish 3 in `effects_magic_4`
  (6 of 103 effect frames shot) and `effects_area_2` (7 of 105), Death 3 and
  Slow 3 in `effects_magic_5` (13 of 236), Slow in `battle_panels` (83 frames)
  and `boss` (89), no shot; never Demolish 1 or 2, an image flip or a hand's
  turn frame by frame, an effect's last frames, an enemy's Slow. Four new
  cases (1,681 shots), each shot every frame from the cast to the end of its
  animation: `battle_effects_image` (Death 1 and Slow 1 on Berca's Ogres: 236
  effect frames, all shot), `battle_effects_demolish` (Demolish 1, 2 and 3
  there: 313, all shot), `battle_effects_chrono` (Salmonman's Chrono: 87, all
  shot) and `battle_effects_area` (Demolish 1 and Slow 1 in Serphia's area:
  190, all shot). No new console command. Timed with headless probe runs
  first. The new cases recorded twice on the unconverted code: identical
  (1,681 shots, logs, error lines; four exit leak lines each, in
  `battle_effects_demolish` and `battle_effects_area`, as the `effects_*`
  cases' cast cards). The golden `p1gold`: the baseline and the new cases
  (445 cases, 11,468 shots).
* **Built** (ARCHITECTURE section 15): no new scene: `PanelQuad.show_triangles`
  (a batch of triangles; `show_quads` builds on it) and `queue_triangles` (a
  batch that merged spheres still extend: its mesh built once, at the end of
  the frame's processing); the bridges
  `Graphics.place_centered_current_2d` (drawCenteredCurrent2D's quad),
  `Utils3D.show_triangles` (`show_quad`'s merge rule with the 60,000-vertex
  limit), `Particle.show_particle` and `SphereParticle.show_particle` (the
  sphere through `begin_capture_3d` / `end_capture_3d`, as the minimap's
  dev path); the twins in `SphereParticleSystem.draw`,
  `ImageParticleSystem.draw` and `SlowParticleSystem.draw` (`_drawQuad`);
  flag `--legacy=battle_effect_draw` (one for the three kinds).
* **Parity** (tolerance 0 everywhere; node run `p2node`, 445 cases, 11,468
  shots, on the code before the spheres' mesh was built once a frame, and
  `p3node` on the final code (below); "the battle cases": the 44 that draw a
  battle, 4,542 shots): golden (`p1gold`) vs. node: 11,468 of 11,468 shots
  identical, all 445 logs identical, the same script errors (3), errors
  (2,421) and exit leak lines (16) in every case (only audio-device lines
  differ: 16 vs. 0); `--legacy=battle_effect_draw` vs. the node run and vs.
  the golden on the battle cases: 4,542 of 4,542 each, logs and error lines
  identical; all thirteen phase 4.4 flags (`battle_effect_draw` and part 4's
  twelve) vs. the golden on every case: 11,468 of 11,468, logs and error
  lines identical, and vs. the node run on the battle cases: 4,542 of 4,542;
  with `--legacy=battle_effects` added, vs. a golden with it (`p1goldfx`), on
  the battle cases: 4,542 of 4,542; the new cases recorded twice: 1,681 of
  1,681. Every run of the parity sets exited 0. No difference had to be
  explained: the first node run (a smoke set of the nine cases that draw
  these effects, 2,305 shots) was already identical.
* **No legacy drawing left:** a run of the 44 battle cases (headless) with
  counters in `Graphics._emitTriangles` and `show_node` while a sphere, image
  or slow system draws: flag off 1,442 effect frames, 298 image nodes, 1,560
  clock and hand nodes, 3,107 spheres captured and shown by 1,148 nodes (the
  rest merged), no legacy 3D or 2D emission; with the flag no node and no
  capture, and 298 + 1,560 + 3,107 legacy emissions in the same frames.
* **Final code** (the spheres' mesh built once a frame, below): node run
  `p3node` vs. the golden: 11,468 of 11,468 shots, all logs and per-case
  error and leak lines identical, and identical to `p2node`; the counters
  again: the same 1,148 sphere nodes for 3,107 spheres, no legacy emission
  with the flag off, the same legacy emissions with it.
* **Frame rate.** Demolish 3 stalls the game in both paths: its 12 spheres
  are 180,000 vertices a frame built in GDScript (`gluSphere`, then the
  vertices' transform), about 42 ms of each frame on Berca's floor and 21
  ms in Serphia's area. The first node code rebuilt a node's mesh for each
  sphere merged into it (15,000, 30,000 and 45,000 vertices for a batch of
  three, against one 45,000 build of the bridge's batch): measured frame by
  frame in seeded, uncapped windowed runs of `battle_effects_demolish`
  (identical frames with and without the flag), the effects' draw took 47.9
  ms against 42.1 (medians), the frame interval 54.3 against 51.7 ms. Since
  `PanelQuad.queue_triangles` builds the mesh once a frame: draw 42.5 vs.
  42.4 ms, interval 52.2 vs. 52.0 ms (means 60.1 vs. 60.2) on the floor;
  21.4 vs. 21.5 and 28.3 vs. 28.2 in Serphia's area (`battle_effects_area`);
  Death and Slow about 0.1 ms either way. Normal runs (no `--seed`,
  windowed, one at a time, the shipped saves; Memory Taur's floor for
  Demolish 3, Death 3 and Slow 3, Serphia's area for Demolish 3; `fps=`, a
  one-second average, 1.3 s after each cast; legacy
  `--legacy=battle_effect_draw` → node, final code): capped 60 → 60 at a
  party turn and during Death and Slow; Demolish 3 10–43 → 13–48 on the floor
  (medians 36 → 20), 18–48 → 10–50 in the boss area (28 → 20); uncapped
  turn 292 → 310 (boss 372 → 424), Death 286 → 311, Slow 280 → 301, Demolish
  3 11–141 → 11–189 (floor), 11–256 → 10–259 (boss area). The Demolish
  samples spread over the whole range in both paths (where the one-second
  window falls on the spheres): they cannot tell the paths apart, the
  frame-by-frame times do (equal). The stall is the legacy sphere geometry
  (step C: a `SphereMesh`, or the sphere built once and transformed).
* **Still legacy** in the battle's 3D: the party's red screen (never
  visible) and the flags' legacy paths; the effects' state, particles,
  coroutines and waits (step C). The enemy colour system draws nothing.
* **Found on the way:** an enemy's attack frame plays a card's effect
  (Salmonman's Chrono: Slow's clock in the floor's scene chunk; above). The
  game segfaults on quit while a `Scheduler.after` callback is pending: the
  party members' 150 ms hide after an enemy's attack on all
  (`TimeHideable.hideFor`: a lambda in the static `Scheduler._tasks`) when the
  quit comes in the frame the enemy's turn ends: `battle_effects_chrono`'s
  first script quit there and crashed in 7 of 7 runs, headless, on the
  unconverted code too; quitting 200 ms or more later, or at the party's
  turn, exited 0, and so did 3 of 3 runs that cleared the pending tasks at
  the start of `Main._exit_tree` (4 tasks pending). Part 4's unexplained
  crash at exit (a frame-rate run that quit during the enemies' turns) fits
  it. Not fixed here (not this part's; proposed below); the case waits 300
  ms before it quits. Demolish's spheres look as the probe says (white discs
  on Berca, near-black ones in Serphia's area): the original's dark purple
  spheres with a white highlight (light 2, the material, the specular term)
  are a look change for step C (decisions 2 and 8).

**Prepared after part 5 (2026-11-20): the closing of phase 4.4.** With the
flags off nothing of a battle is drawn through the 3D bridge but the party's
red screen, which never shows; what the closing needs, so that it can be its
own prompt:

* **The minimap's node as the default (8.4).** `--minimap-node` vs. this
  part's node run on the 44 battle cases: 4,542 of 4,542 shots identical,
  logs and error lines too (as since part 1; every battle batch drawn before
  the minimap is a node or a GPU system now); the floor frames were drawn to
  the bit already (8.3). The closing should check every labyrinth case with
  it before the switch. The node is
  `MapRenderer.show_map`: the legacy drawing runs with its primitives
  captured, one `MinimapPart` per batch in its slot. Making it the default:
  `Labyrinth.draw` calls `show_map` (drop `Main.minimap_node` and
  `--minimap-node`); keep the legacy `draw` call behind a flag
  (`--legacy=minimap`) for the closing's parity, or compare against this
  part's node run, which drew the minimap through the bridge. A minimap that
  builds its disks, compass, cells and arrow from the state (8.4) is later
  work (step C or phase 5).
* **The party's red screen** (`Character3D.draw` while a critical hit hides a
  party member: `loadIdentity`, `setImageColor(.7, 0, 0, .5)`, `drawImage` of
  a 1024 × 768 white image under the 3D projection at z 0, behind the near
  plane; by reading, the row's later party members are then drawn at z 0,
  also behind it, for the 150 ms). Reachable: Stitchmen and Trolls have a
  critical chance of 5 (no case shows one). The user decides:
  * keep it as the legacy batch: nothing to build; the closing keeps
    `drawImage`'s 3D path and the bridge's battle chunk for it until phase 5;
  * a node: a twin (`loadIdentity`, the colour, the image's bind, the quad
    through the modelview: `Graphics.place_image`'s corners as
    `place_quad` gives them) and a `PanelQuad` in its slot; a case with a
    critical hit on the party (a seeded route with Stitchmen, or a dev
    console command) to cover the twin, though no pixel can show;
  * drop the drawing: delete the `setImageColor` and `drawImage` but keep
    the `loadIdentity` (it decides where the later members are drawn) and
    check that the colour the next drawing starts from is set by it anyway
    (probe); identical frames by construction. Showing the red screen as
    the Java meant it (a red flash over the battle, like the enemy's, a Fade
    node) is a look change (decision 8).
* **The flags and the legacy drawing the closing removes:** every phase 4.4
  name (`battle_screens`, `battle_flash`, `battle_legend`, `battle_enemy`,
  `battle_panels`, `battle_deck`, `battle_legend_back`, `battle_attack_name`,
  `battle_deck_text`, `battle_legend_text`, `battle_attack_text`,
  `battle_enemy_quads`, `battle_effect_draw`) with its legacy branch
  (`ResultScreen.drawResult`'s and `SpoilsScreen.drawSpoils`' drawing, the
  flash's `fadeOldSchoolColorWhite`, `Legend.drawTopLayer`'s icons,
  `BattleEnemy.drawSlice` and its `drawTex`, the panels', the deck's, the
  hand's and the legend's quads, the texts' `drawWithShadow`,
  `drawMultiString` and `draw3DText` drawing, `AttackBackground`'s and
  `EnemyCard`'s `drawTex`, the effects' `drawParticle` blocks), and the
  effects' `battle_effects` (the legacy simulation's quads:
  `ParticleSystem.draw`'s `drawParticle` path, `ShatterParticleSystem`'s,
  the Flame's pre-run; `gpu_path()` always true) and `effect_waits` (dev:
  the whole legacy pool; `reduce_for_waits` always applies). Helpers that
  then lose their last caller (grep each first: "Callers that cannot run",
  12): `AbstractCard.drawCard`, `LevelUpBar.draw` and drawImage's percent
  part, `Graphics.drawValueWithShadow`, `fadeOldSchoolColorWhite`,
  `drawWithShadow` (also `Clock.draw`, which nothing calls),
  `AttackText.draw3DText`, `BattleEnemy.drawSlice`, `Particle.drawParticle`
  (the image and slow systems; the village systems have their own) and
  `SphereParticle.drawParticle`, `Utils3D.draw3DPart`, `draw3DBackside`,
  `Object2D.drawTex` where only battle quads call it (`ScrollBar.gd`, the
  unused `BattleScrollBar`, too); `--hide-particles` keeps its meaning (the
  GPU systems). `Graphics.gluSphere` stays (the spheres' twin captures it).
  The closing's dead code: `Clock.gd` (no caller), `SwordBackground` (never
  drawn), `BattleScrollBar`.
* **What the closing's parity needs:** a golden on the code before it (this
  part's final node run is one: `p3node`, 445 cases), the closing's run vs. it on
  every case (identical at tolerance 0, logs and per-case error and leak
  lines); every removed name on the battle cases behaves as no flag (a removed
  name is ignored, 12); with `battle_effects` and `effect_waits` gone there is
  no legacy-effects comparison any more (`--hide-particles` still hides the
  GPU systems); if the minimap's node becomes the default in the same
  change, its golden is the `--minimap-node` run of the code before it.
  The exit crash (above) should be fixed first, as its own listed change
  (clear `Scheduler`'s tasks and timers at the start of `Main._exit_tree`;
  no frame changes; check every case's exit code).
* **What step C of the battle needs decided** (after the closing): decision
  3 (when: right after the closing, or after every mode is on scenes) and
  decision 6 (the battle's per-update motion: the slides at 0.1 an update,
  the cards' moves and turns, the slots' flips, the texts' life, the
  effects' coroutines and 30 Hz steps: the original's speed as per-second
  rates, or today's); decision 8 with decision 2: `Battle.tscn` under the
  camera rig puts all of the battle's 3D under every text (today the hand,
  the legend's gradient, the effects and the minimap are drawn over the
  texts before them), a boss area needs a camera of its own (its
  SubViewports' sRGB compositing), the weather's front pass is under the
  battle since P2 (over it as the Java drew it, or as now), Demolish's
  spheres' look (GLBackend's flat discs or the original's lit purple
  spheres), and the info texture, the cards and the texts as Godot nodes
  (Label3D, theme fonts) instead of the legacy pixels.
* **Recommended next:** the closing of 4.4 as its own prompt (the exit-crash
  fix first, then the minimap's node, the red screen as decided, the flags
  and the legacy drawing), then step C of the battle once decisions 3, 6 and
  8 are made, or phase 4.3 (the input wrapper that step C needs). Size of the
  closing: M (mostly deletions, one full parity run before and after).

**Results of the closing (phase 4.4, `docs/phase4_4_close_prompt.md`;
2026-11-22).** In this order, each its own listed change: the exit-crash fix,
the minimap's node as the default, the party's red screen as a node (the
user's decision), then the fifteen flags with the legacy drawing they kept and
the dead code. The legacy battle keeps the state, the input and the timing
(ARCHITECTURE section 15, "After the closing").

* **Baseline** (on 88bf7d76): `tools/check.sh` 0 failed (499 scripts); the
  445 cases (`z0base`, 11,468 shots) identical to part 5's `p3node` shot for
  shot and log for log, with the same script errors (3), errors (2,421) and
  exit leak lines (16) in every case; no audio-device lines. Recorded from a
  project copy with 3 jobs (34.5 minutes at 6 GB free); every case exited 0.
* **The exit crash** (its own change). Cause: a lambda still in the static
  `Scheduler._tasks` when the game quits (the party members' 150 ms hide after
  an enemy's attack, `TimeHideable.hideFor` → `Scheduler.after`) makes the
  engine segfault while it shuts down, after the last frame and log line.
  Reproduced on HEAD with `battle_effects_chrono` without its last `wait 300`
  (it quits in the frame Salmonman's turn ends): 7 of 7 headless runs and 3
  of 3 windowed exited 139. Fix: `Scheduler.clear()` (it had no caller) drops
  the deterministic timers too, and `Main._exit_tree` calls it first, before
  the scenes and `ExitCleanup`. After it the same run exits 0: 7 of 7
  headless, 3 of 3 windowed, the windowed runs' 126 shots identical to HEAD's
  (and their logs, but for the shots' paths); every case of every later run
  exited 0 (the 446 of `z1mini`, the 45 of `z1hide`, the smoke set, the
  final runs). The headless runs now print an exit leak report (6 objects, 2
  resources: headless runs print such reports in many cases, HANDOFF); the
  windowed runs print none.
* **The minimap's node** (8.4). `--minimap-node` on every case (`z1mini`,
  from a copy with the exit fix, the console's `crit` and the new case, before
  any other change) vs. the baseline: 11,468 of 11,468 shots identical, all
  445 logs, the same error and leak lines in every case (the new case vs. its
  golden: 188 of 188). Then the switch: `Labyrinth.draw` calls
  `MapRenderer.show_map` (the legacy drawing with its primitives captured, a
  `MinimapPart` per batch in its slot); `Main.minimap_node` and the flag are
  gone. `z1mini` is the golden of everything after the switch.
* **The party's red screen** (decided: a node). `Character3D._show_red_screen`:
  `loadIdentity` (it puts the row's later members at z 0, so they are hidden
  as well for the 150 ms), `setImageColor(.7, 0, 0, .5)`, the white image's
  bind and last texture coordinate (`Graphics.skip_image`), and the quad
  `drawImage(imW, 0, 0)` draws (`GameTexture.drawPart`'s corners,
  `glVertex2i` at z 0 under the 3D projection) as `Graphics.place_quad` gives
  it, shown by a `PanelQuad` in its slot (`Utils3D.show_quad`, `[id,
  &"red"]`). No case had a critical hit on the party: the console's `crit
  <percent>` (dev) sets the battle's enemies' `CRITICAL_HIT_PRECENT` (its
  `J.random()` is drawn either way), and `battle_crit` (Berca's Ogres, god
  mode, `crit 100`, TRIANGLE until an enemy's turn, every frame of two enemy
  turns: 188 shots) meets an attack on all (the red screen for all three
  members, 9 frames) and one on Kin (9 frames, Celis and Zalzi drawn at the
  identity): a probe counted 36 calls of the twin in those 18 frames.
  Recorded twice on the code before the closing: identical.
* **The closing, flag by flag** (`tools/check.sh` 0 failed after the code
  changes; 494 scripts: Clock, TimeBar, ScrollBar, SwordBackground and
  SystemDrawable deleted). About 1,100 lines removed and 240 added or
  rewritten in `src/` (comments included); roughly, per part:

  | Part | Removed (about) | What |
  |---|---|---|
  | `battle_screens` | 145 | the branches in `ResultScreen.drawResult` (it took its twin `_show_result`'s body) and `SpoilsScreen.drawSpoils` (`show_background` and `_show_spoil`); `SpoilsScreen.drawSpoil`, `drawBars`; `ResultScreenBase.drawBackground`; `AbstractCard.drawCard`; `LevelUpBar.draw` |
  | `battle_flash` | 8 | `BattleEnemy.drawTopLayer`'s `fadeOldSchoolColorWhite` |
  | `battle_enemy` | 60 | `BattleEnemy.draw`'s branches; `drawSlice` |
  | `battle_legend` | 12 | `Legend.drawTopLayer`'s six `drawImage`s |
  | `battle_panels` | 130 | the rows' `drawGradient`s; `Creature3D.draw`'s legacy half, `drawElements`, `drawBoosts`, `drawImage` (and `Character3D`'s, `Enemy3D`'s); `BattleProgressBar.draw`; `Utils3D.draw3DPart`, `_draw3DPercent` |
  | `battle_deck` | 120 | the branches in `AbstractDeck.draw`, `drawHand`, `GLCard.draw`, `GLSlot.initDraw`, `draw`, `GLHand.draw`, `GLDeck.draw`'s gradient; `GLCard.makeCardDrawList`; `Object2D.drawTex`; `Utils3D.draw3DBackside`, `_draw3DBackside` |
  | `battle_legend_back` | 8 | `Legend.draw`'s `drawGradient` |
  | `battle_attack_name` | 9 | `Attack.draw`'s two `drawWithShadow`s |
  | `battle_deck_text` | 40 | `GLDeck.draw`'s text |
  | `battle_legend_text` | 27 | `Legend.draw`'s text |
  | `battle_attack_text` | 38 | `AttackText.draw`'s branch; `AttackTextText.draw`; `AttackText.draw3DText` |
  | `battle_enemy_quads` | 25 | `AttackBackground`'s and `EnemyCard`'s `drawTex`s |
  | `battle_effect_draw` | 50 | the branches in the sphere, image and slow systems; `SlowParticleSystem._drawQuad` (its call sites call `Particle.show_particle`); `Particle.drawParticle`, `SphereParticle.drawParticle` |
  | `battle_effects` | 37 | `ParticleSystem.gpu_path()` (deleted: `gpu` is true for every system but the sphere, image, slow and enemy colour ones), the `drawParticle` path of `ParticleSystem.draw` and `ShatterParticleSystem.draw` |
  | `effect_waits` | 17 | the Flame's pre-run; `reduce_for_waits`' check |
  | Dead code | 340 | `Clock.gd`, `TimeBar.gd` (only the clock used it), `Battle`'s clock (its field, `Clock.new`, the `timesUp` branch: always false, `show`, `reset`, `initDraw`, `hide`, `finish`, `initFlee`), `firstTimeFlee` and `Battle.resetFlee` (its only caller, `BattleManager.update`'s last branch, goes too), the console's `kill` and `cast` clock calls; `ScrollBar.gd` (`BattleScrollBar`) and `Utils3D.draw3DPartY`, `_draw3DY`; `SwordBackground.gd`, `SystemDrawable.gd`, `ParticleSystem.drawable` and its `drawGround` call, `Settings.setSystemDrawable` and the setting's field, `AnimSettings.SYSTEM_DRAWABLE`, the two places that set one (`BattleCard`, `AnimationSettingsFactory`); their `ClassRegistry` entries |
  | The minimap's switch | 15 | `Labyrinth.draw`'s branch, `Main.minimap_node`, `--minimap-node` |
  | The red screen | — | 29 added (`Character3D._show_red_screen`) |
  | The exit crash | — | 8 added (`Scheduler.clear`, `Main._exit_tree`) |

  The git history up to 88bf7d76 has all of it. A grep for every removed
  name (`src/`, `scenes/`, `tools/`, the AutoPlay scripts, `cases.txt`)
  finds none but comments that say where it went; `tools/parity/parity.sh`'s
  examples name `--hide-particles` now. Kept: `Graphics`' API whole (phase 5:
  `drawWithShadow`, `drawValueWithShadow`, `fadeOldSchool`,
  `fadeOldSchoolColorWhite`, `drawGradient`, `drawMultiString`,
  `drawMultiCenteredText`, `drawCenteredCurrent2D`, drawImage's percent part,
  `gluSphere`, which the spheres' twin captures); `Utils3D.draw3D` (the
  minimap draws its square form: the arrow, the cells' doors and items; its
  coordinate-list forms have no caller now) and `draw2DPart` (no caller before the closing
  either); `Main.is_legacy` and `--legacy=` (no code asks for a flag now:
  later phases); `--hide-particles`.
* **Parity** (tolerance 0; the final code; 446 cases, 11,656 shots): a
  smoke set first (24 cases: `battle_result`, `battle_spoils`,
  `battle_flash`, `battle_crit`, `boss`, the 13 `effects_*` cases, the four
  part 5 cases, `dungeon_tour_grivera_first_floor`, `dungeon_battle_berca`;
  3,037 shots) vs. `z1mini`: identical, logs and error lines too. The final
  run `z2after` (446 cases, every one exited 0) vs.
  `z1mini` (the golden after the minimap's switch): 11,656 of 11,656 shots
  identical, all 446 logs, the same script errors (3), errors (2,421) and
  exit leak lines (16) in every case; vs. the baseline `z0base`: 11,468 of
  11,468 (only `battle_crit`'s 188 are new), 445 logs, the same lines; vs.
  `battle_crit`'s golden: 188 of 188. The fifteen removed names
  (`--legacy=battle_screens,…,battle_effect_draw,battle_effects,effect_waits`)
  on the 45 battle cases behave as no flag: 4,730 of 4,730 shots, logs and
  error lines identical to `z2after`. With `--hide-particles` the 45 battle
  cases vs. a golden recorded with it on the code before (`z1hide`, with
  `--minimap-node`): 4,730 of 4,730, logs and lines identical. The exit leak
  lines did not go down: no removed path held a cycle (the 16 are the console
  `cast` cards' report in `battle_result`, the five `effects_*` cases with it,
  `battle_effects_demolish` and `battle_effects_area`, as before). No
  difference had to be explained; no tolerance. Only `z2after` is kept in
  `tools/parity/out`.
* **Frame rate.** Only the minimap's switch changes what normal play runs:
  normal runs (no `--seed`, windowed, uncapped, one at a time, alternating;
  The Sewers--North West, no encounters; `fps=` every 0.5 s standing, every
  0.4 s turning) of the bridge's minimap (a copy with `Labyrinth.draw`
  calling `MapRenderer.draw`) vs. the node: standing 779, 759, 769 → 758,
  738, 753, turning 786, 759, 765 → 764, 748, 754 (medians): about 2 % lower
  with the node, about 0.03 ms of a 1.3 ms frame (`MinimapPart` rebuilds its
  batch's mesh every frame, as the bridge's chunks did, and the nodes are
  looked up by key); nothing at the 60 FPS cap. The rest of the closing
  removed legacy paths and dead code that normal play did not run.
* **Where the plan's list was wrong or short:** the clock is more than
  `Clock.gd` (its `TimeBar`, `Battle`'s eight calls, `firstTimeFlee`,
  `resetFlee` and `BattleManager`'s call, the console's four); the scroll bar
  takes `Utils3D.draw3DPartY` with it; `SwordBackground` takes
  `SystemDrawable`, `ParticleSystem.drawable`, `Settings.setSystemDrawable`
  and the settings' slot; more helpers lose their last caller than listed
  (`BattleProgressBar.draw`, `Creature3D.drawElements`, `drawBoosts`,
  `drawImage`, `GLCard.makeCardDrawList`, `SpoilsScreen.drawSpoil`,
  `drawBars`, `ResultScreenBase.drawBackground`, `AttackTextText.draw`, the
  private `Utils3D` helpers); `Object2D.drawTex` had no caller left at all
  (its last was `BattleProgressBar.draw`), not "where only battle quads call
  it"; `gpu_path()` was deleted rather than made always true (`gpu` still
  tells the GPU systems from the four drawn as `PanelQuad`s); the only
  wrapper that just chose was `SlowParticleSystem._drawQuad`, and
  `ResultScreen.drawResult` became one (it took its twin's body, keeping the
  Java name `Battle` calls). `Graphics.drawWithShadow` and `fadeOldSchool`
  keep one caller, `tools/render_test.gd` (a dev tool, unchanged).
* **Found on the way:** editing a recording's driver script while bash ran it
  would have shifted the byte offset bash resumes at (a CRLF conversion
  too); restored before the stage ended, the new stages in files of their
  own (CONVERTING_UI, the closing's lessons). Nothing else: no frame, log or
  error line changed anywhere.

**Prepared after the closing (2026-11-22): what is left, and what comes
next.**

* **Nothing is drawn through `Graphics` any more.** A probe over all 446
  cases on the final code (`out/_work/p5_survey_patch.py`: every
  `Graphics._emitTriangles` and `_drawText`, counted per mode with its call
  sites) found no legacy 3D batch, no 2D quad and no text in any mode. The
  only primitives legacy code still builds are captured for nodes: the
  minimap's (`MapRenderer.draw`, `drawBackground`'s disks,
  `Node.drawInSmallMap`, the doors' and items' `drawInMap`: 3.4 million in
  250,376 frames of the 279 cases with a labyrinth, 0.4 million more under a
  battle and 36,000 under a riddle) and Demolish's spheres (`gluSphere` in
  `SphereParticle.show_particle`). Villages, cutscenes, the world map and the
  airship, the title, the game over, the menu, the stores and the riddles
  emit nothing.
* **What plan 14 leaves:**
  * Phase 4.3 (9.3): the input wrapper (130 `gameActions[…]` reads in 22
    files; AutoPlay presses every case's buttons, so parity checks it), the
    `Game` autoload (49 `Organizer.getOrganizer()` calls in 17 files; every
    case's `mode=`/`place=` lines check it), audio (no case checks it: a log
    of the calls and the user listening) and saves (a format decision). None
    changes a picture.
  * Step C of the converted modes (6.5, 7.6, phase 3's overlays, 4.1, 4.2,
    the battle): their logic and motion as Godot code (signals, Tweens,
    `_process(delta)`, real cameras), which gives up exact parity (12,
    "Pixel parity rests on renderer details"; decision 3). The battle is the
    largest and the most tied to the bridge (its parts sit in the bridge's
    chunks and slots).
  * Phase 5 (10): what still runs through `Graphics` is the frame's
    orchestration, not drawing. GLBackend orders the nodes (`show_ui`: 46
    calls in 32 files, `show_node` 5 in 4, `show_fade` 9 in 7,
    `Utils3D.show_quad` 27 in 11, `show_tex` 10 in 6: the chunks, the slots,
    the layers); the twins read its state machine (the matrices, colours,
    binds, alpha test and blending: `canvas_material` 52 calls in 32 files,
    `material_3d`, `place_image` 41 in 15, `place_quad`, `place_gradient`,
    `place_multi_string`, `place_with_shadow`); legacy code builds the
    minimap's and the spheres' geometry (captured) and the info panels'
    texture (`GraphicHelp`, `ImageGraphics`); 71 legacy files have a
    `draw(g)` or `drawTopLayer(g)` the Organizer runs every frame. `Graphics`,
    GLBackend and the texture paths (about 3,600 lines with `Utils3D` and
    `Object2D`) can go only once each mode's step C places its nodes itself
    (its scene, camera and order instead of the bridge's slots): mode by
    mode, after its step C.
* **What step C of the battle needs decided** (as "Prepared after part 5"
  lists it): decision 3 (when: now, every mode being through step B, or
  after another mode's step C); decision 6 (the battle's per-update motion:
  the slides at 0.1 an update, the cards' moves and turns, the slots'
  flips, the texts' life, the effects' coroutines and 30 Hz steps: the
  original's speed as per-second rates, or today's); decision 8 with
  decision 2 (`Battle.tscn` under the camera rig puts all of the battle's
  3D under every text; a boss area needs a camera of its own; the weather's
  front pass under the battle or over it; Demolish's spheres as GLBackend's
  flat discs or the original's lit purple spheres; the info texture, the
  cards and the texts as Godot nodes instead of the legacy pixels; the
  party's red screen kept invisible or shown as the Java meant it, a red
  flash over the battle). Not a decision: Demolish's stall (180,000
  vertices a frame built in GDScript) goes with a `SphereMesh` or a sphere
  built once.
* **Recommended next: phase 4.3's input wrapper**
  (`docs/phase4_3_prompt.md`). It needs no decision, parity checks it on
  every case (no picture changes), and every step C needs it (the battle's
  input is `BattleManager.update`'s `gameActions[…]`); the `Game` autoload
  follows it (also parity-checked; phase 5 makes the Organizer that
  autoload), audio and saves after a decision each. Step C of the battle
  comes once decisions 3, 6 and 8 are made: the user can make them
  meanwhile, and if they come first, step C of the battle can follow the
  wrapper directly. Phase 5 after step C. Sizes: the wrapper S–M, the
  autoload M, step C of the battle XL.

**Step C of the battle.** Decisions 3, 6 and 8 are decided (13, 2026-12-03):
step C now, the battle first, today's speed as per-second rates, the legacy
look kept. Its check is the battle log (ARCHITECTURE 15, "Step C"): the same
events at the same game times with the same random draws in every battle
case, besides parity at tolerance 0 where a decision changes no picture.

**The facts (part 1, 2026-12-03, `docs/phase4_4_stepc_prompt.md`).**
What "Prepared after the closing" and ARCHITECTURE 15 ("After the closing")
say holds; checked against the code, step C needs these besides:

* **The frame.** `Main._process` runs, in order: the game clock (seeded
  runs), AutoPlay (its presses and `console` commands), the input poll,
  `Scheduler.process` (the `after`, `waitUntil` and `every` callbacks), the
  music, `Game.update` (the current mode's update, then a switch if it
  exits), `Game.draw`, the scene under `World` (`_sync_world`), the shots,
  and in seeded runs the `await Scheduler.sleep` timers (`processTimers`;
  in normal runs SceneTree timers, after the nodes' `_process` too). A
  battle runs in its starter's update: `Labyrinth.update` calls
  `labDrawable.update` (the `BattleManager`) while `runSubGameMode`, from
  `enterBattle` (a step on a node with no inventory, or a boss node) to
  `leaveBattle` (`BattleManager`'s exit), after the minimap's slide and the
  weather; `BossBattleArea.update` calls it every frame after its weather.
  So the battle is updated exactly while its starter is the current mode,
  not loading (`Game.update`), and in battle: one update a frame (Main's
  cutscene speed-up is for `VillageStory` only). It is drawn in the
  starter's draw (`drawExtra`: `initDraw` once, `draw` under the weather's
  front pass, `drawTopLayer` over the mission and the dialog), never after
  `leaveBattle`.
* **The update.** `BattleManager.update`: `Battle.update`, then the input
  for the battle's mode, then `GameMode.update`. `Battle.update`, in order:
  the slides (the current deck and its weapon slots, the party's row, the
  enemies' row, the legend), the enemy (`BattleEnemy.update`: the attack
  name's background and the enemy's card slides, its particle systems), the
  texts' life (`AttackText.update`), then by mode: ANIMATE the card effects
  (`BattleAnimation.update`: the packets, the damage at an impact) and their
  end (`isDone`: the effects done and the texts gone; then RESULT, or a new
  round when nothing was hit), SPOILS the bars (`SpoilsScreen.update`),
  IDLING the progress bars and the queue (`updateIdlingMode`: a party
  member's turn, `initNewRound`, or the enemy's, ENEMY_TURN), ENEMY_TURN the
  enemy's hit frame (`shouldHit`: `calcEnemyDamage`) and its end (not
  `isHitting`: IDLING); last the cards' moves and turns
  (`currentDeck.updatePos`). The modes: IDLING, BATTLING (the party's input),
  ANIMATE, RESULT, ENEMY_TURN, TALKING (a boss's words), SPOILS, EXIT,
  EXIT_TO_NEXT (a boss's next place), GAME_OVER, WAITING, TUTORIAL, and
  `J.INT_MAX` while a `Scheduler.after` waits (2500 ms before the game over
  or the boss's last words, 800 ms after a boss's death).
* **The input.** Only `BattleManager.update` reads it: 18 `gameActions[…]`
  reads. In BATTLING the first pressed of Up, Right, Down, Left, Triangle,
  Circle, Cross, Square, R1, L1, Select (leaves the battle), R2 and L2 held
  together (flee, `isPressedDontReset`), R2, L2; in the other modes but
  EXIT, EXIT_TO_NEXT and GAME_OVER, Cross (the result, the spoils, a
  dialog, a tutorial). Right and Left are keys there (`DETECT_AS_KEY`: no
  repeat). No motion reads the input: the slides need no `Input` (plan 12,
  "The devices' OR" stays as it is).
* **The motion, and what waits on it.** Per update (60 a second):
  * the slides, 0.1 an update (`Hideable`: the rows, the deck and its
    weapon slots, the legend, the enemy's card and the attack name's
    background). Only the current deck moves; a deck keeps its slide
    between battles (it lives on its character). Nothing of the battle's
    logic waits on a slide: `CharacterRow.testShowCharacters` waits
    (`Scheduler.waitUntil`) for the row to stop before it targets the whole
    party (`ON_ALL`), which only changes the draw of a row at rest (a
    translation by −0.0);
  * the cards' moves and turns (`GLCard.update`: `MOVE_SPEED` ×
    `LOGIC_INTERVAL` an update; `FlatObj`'s turn the same way), at the end of
    the update; nothing waits on them;
  * the texts' life (`AttackText`: `FADE` × `LOGIC_INTERVAL` an update, 0.008:
    125 updates): the battle waits on it (ANIMATE ends when the texts are
    gone);
  * the enemy's particle systems (`BattleEnemy.update`, the update's game
    time) at the start of the update, and the card effects' packets
    (`BattleAnimation.update` in ANIMATE: each packet's systems in steps of
    the original's 30 Hz, a 33 ms step every other update,
    `Values.originalFrameStep`; the GPU systems run for every frame's game
    time) with the waits the battle's logic reads right after the step (the
    damage at `isDestroyed`, the next card at `isReady`, the packet's end at
    `isDead`);
  * the progress bars (`updateIdlingMode`: who acts next) and the spoils'
    bars (`LevelUpBar`).
  Per draw: the slots' flips (`GLSlot.draw`), the attack name's slide
  (`Attack.draw`, 60 px a draw), the enemy's slice fade. On the `Scheduler`
  (game time): an offense card's next system 400 ms after the last one
  (`Scheduler.after`, `_addSystem`), a system's ready time
  (`readModeDelayTime`), the image and slow systems' coroutines, the enemy's
  attack frames (a coroutine of `Scheduler.sleep`: the hit frame and
  `isHitting` are what ENEMY_TURN waits on) and its shake, rise and colour,
  the hide timers (`TimeHideable`), the open wound (1000 ms and 1000 ms),
  the spoils' steps (200 ms, then 700 ms a step, `Scheduler.every`).
* **Where the motion is started.** A slide is shown or hidden by the logic
  in `Game.update` (the battle's update and its input) or by a coroutine
  resumed with the frame's timers (the enemy's attack frames, the open
  wound), never in a `Scheduler.process` callback (those set modes: the
  waits above, `Animation`'s next system, the spoils' steps, the slice's
  end). The dev console's `cast`, `kill` and `skip battle` hide the deck,
  the legend and the rows too; from an AutoPlay `console` line they run
  before `Game.update`.
* **The random draws.** `J.random()` (the number of enemies,
  `Battle.fillIdling`; an enemy's attack kind, `Enemy`; its critical hit,
  drawn at every hit, `EnemyLogic`; an attack text's x, `AttackText`; the
  drop, `SpoilsScreen`), `Values.rand` (a card's hit and critical,
  `Card.use`; an enemy's miss, `EnemyLogic`; `Creature`), `JRandom`s made
  where they are used (a deck's shuffle, `GLDeck.shuffleCards`; an enemy's
  target, `EnemyLogic`; the gold, `SpoilsScreen`; a creature's first
  progress, `Creature`; in a seeded run each takes the next of J's seeds,
  `J.nextSeed`) and `ParticleSystem.rand` (the effects' particles; their
  counts decide when a packet is destroyed). The order is the logic's order
  in the update; the battle log counts every generator's draws at every
  event.
* **The music and the sounds.** `Labyrinth.enterBattle` fades the floor's
  music out (1 s, paused) and the battle's own starts with the
  `BattleManager`'s mode; `leaveBattle` fades the battle's out fast and the
  floor's back in; a boss's death switches to "No Music" or keeps it
  (`dontFadeBattleMusic`), the spoils to "Level Up"; the sounds are the
  cards' (`playSound` when a system starts), the navigation's and the
  errors' (`SoundMap`), an enemy's death and its attack frames' sounds. The
  audio log (phase 4.3) records them; none waits on a sound.
* **The battle cases.** 45 of the 446 cases have a battle (a `[battle]`
  line with `--battle-log`; `out/_work/battle_cases_stepc.txt`): the
  closing's list of 45, no case more or less.

* **The target layout.** A battle is a `BattleScene` (the plan's
  `Battle.tscn`; `Battle` is a legacy `class_name`) in the tree exactly
  while the battle is updated: under the floor's scene from `enterBattle` to
  `leaveBattle`, or a boss area's own scene. Its parts become nodes that own
  their state and motion, one part at a time, the legacy part keeping its
  API and reading the node (as `Hideable` reads its `Slide`); a node exists
  only while the scene runs it and hands its state back to its legacy part
  when it goes (part 1's results):
  * the slides (part 1, the pilot: `Slide`);
  * the texts (`AttackTexts`, step B's node, owning each text's life and
    rise, with a `finished` the ANIMATE mode's end reads instead of
    `AttackText.isDone`);
  * the deck and the hand (the cards' moves and turns, the slots' flips, the
    pointer; the plan's "Tweens for flip and move");
  * the enemy (its attack frames with the hit frame as a signal, shake,
    rise, colour and slice as Tweens, the hide timers);
  * the rows' creatures and bars (the info panels, the progress bars);
  * the screens (result, spoils, level up: the spoils' steps a timer on the
    game clock, the bars per second);
  * the effects (a scene per card system with `impact`, `ready_for_next`
    and `finished` in place of `isDestroyed`, `isReady`, `isDead`; the
    sphere, image and slow systems; plan 9.4's list).
  What stays legacy: the logic (`Battle`'s modes and their order in the
  update, `BattleManager` and its input, `EnemyLogic`, `HitElement`,
  `Card.use`, the queue and who acts next, the random draws in their
  order, the music and sound calls) and, until decisions 8 and 2, the
  bridge's order of the battle's 3D and texts (the chunks and slots) and
  its camera.
* **Time.** Each node moves in `_process(delta)` by
  `Main.frame_seconds(delta)` (1/60 s of game clock in a seeded run, the
  engine's delta otherwise) at today's speed as a per-second rate (decision
  6). Where it stands in the frame decides whether it is exact: the legacy
  battle steps its parts at three points, and a node's `_process` runs
  before Main's frame (`process_priority` −1) or after its draw:
  * at the start of the update (the slides, the texts' life): a node at −1
    is the same step, on the same frame, as long as nothing between Main's
    start and the update (AutoPlay's `console` lines, `Scheduler.process`'s
    callbacks) starts the motion or reads it. The enemy's particle systems
    step there too, but they draw from `ParticleSystem.rand`, which the card
    effects' packets draw from later in the same update: moved before
    Main's frame, their draws would come first;
  * within the update, after the logic of the frame (the card effects'
    packets in ANIMATE, whose systems `Scheduler.process` may have added in
    the same frame; the cards' moves and turns, `currentDeck.updatePos`, at
    its end), or in the draw (the slots' flips, the attack name's slide, the
    slice's fade): a node at −1 takes the step a frame later than the legacy
    did when the logic started the motion in that frame (the motion shows a
    frame late; for the effects the waits the logic reads move too). Exact
    parity there needs a point between Main's update and its draw (a signal
    of Main's frame the nodes take their step at) or the step called from
    the update where it is now, or the frame's lag accepted and listed;
  * on the game clock (`Scheduler`: the next system's 400 ms, the enemy's
    and the effects' coroutines, the spoils' steps, the hide timers): a
    timer or a coroutine on the node, at the same game times.
* **The order of the parts.** By the facts: first the motion nothing waits
  on that a node takes exactly (the slides, part 1), then the texts (exact
  at the start of the update, and the first wait the battle log checks:
  ANIMATE's end), then the deck and the hand and the attack name (with
  Main's point between update and draw, or the lag listed), then the
  enemy and the screens (coroutines and `Scheduler` ticks as node timers;
  the battle waits on the enemy's hit), then the effects (their scenes and
  signals: the waits within about 0.1 s, plan 12), then the placement and
  the camera with decisions 8 and 2, and last the logic's own move to the
  scene (`BattleManager` and `Battle`'s update as the scene's `_process`,
  the input through `Input`, plan 12 "The devices' OR").

**What the plan had wrong** (9.4's first bullets, "Placement" to "Text",
and "What step C of the battle needs decided" above, checked against the
code):

* **The battle's scene.** The plan's `Battle.tscn` is a Node3D under the
  dungeon camera rig: that is the placement of the battle's 3D (decisions 8
  and 2, later). What step C needs first is a scene that runs the nodes
  owning the motion, in the tree exactly while the battle is updated: under
  the floor's scene in a labyrinth (`enterBattle` to `leaveBattle`) and as
  the scene of a boss area, which has no floor scene or camera rig.
* **Tweens.** "Tweens for flip and move" (and the texts' `Label3D` +
  Tween, the enemy's colour, shake and rise): a Tween steps on the engine's
  time, not the game clock (a seeded run's frames would not be the same),
  and between the logic and the draw only with `Tween.custom_step`; a
  motion takes a per-second step on the game clock in the node's
  `_process` (`Main.frame_seconds`) where the legacy step is first in the
  update, and needs a point of Main's frame where it is later ("Time",
  above).
* **Decision 6's list.** The effects' 30 Hz steps are not per update: they
  run on the update's game time already (`Values.originalFrameStep`, a
  33 ms step every other update), so decision 6 does not change them; their
  coroutines are on the game clock (`Scheduler`).
* **The slides.** Besides the rows, the deck and the legend, the deck's
  weapon slots, the enemy's card and the attack name's background slide
  (seven `Hideable`s: the battle's five and the current deck's two); only
  the current deck moves, and a deck keeps its place from battle to battle
  (it lives on its character).
* **The input.** No motion reads it: the battle's input is 18
  `gameActions[…]` reads in `BattleManager.update`, so step C's motion
  needs no `Input` (plan 12, "The devices' OR", stays as it is).
* **The texts.** They are drawn twice a frame in ANIMATE (`Animation.draw`
  and `Battle.drawBattle` both call `AttackText.draw`: two AttackTexts
  nodes, the second over the first), a legacy fact the pictures keep;
  their life is the one wait of the battle's logic on a motion outside the
  effects (ANIMATE's end, `isDone`).

**Results of step C's part 1** (2026-12-03, `docs/phase4_4_stepc_prompt.md`):

* **Built:** the battle log (`--battle-log`, dev only; `main/BattleLog.gd`,
  103 lines; ARCHITECTURE 15, "Step C", and 7) with hooks in
  `BattleManager` (the start, the modes, the buttons, the end), `Battle`
  (the turns, the cards played, the enemy's turn and hit), `Animation` (each
  effect's start and impact), `AttackText` (every text) and `SpoilsScreen`
  (the spoils), and the draws' counters (`J.draws`, `J.seeds`,
  `JRandom.draws`, `JRandom.all_draws`); `tools/parity/battle_log_compare.py`
  (139 lines). `BattleScene` (`scenes/battle/BattleScene.gd`, 40
  lines) and `Slide` (`scenes/battle/Slide.gd`, 85 lines: one axis,
  6 a second on the game clock, `process_priority` −1, `ended` when it
  goes); `Main.frame_seconds(delta)`.
* **Changed (legacy):** `Hideable` (`startSlide` makes the part's node from
  its state, `_slideEnded` takes the state back, `getTrans`, `isShown` and
  `isMoving` read the node while it runs; `update` and `instantHide` assert
  that a part with a node does not step), `GLDeck` and `BattleEnemy`
  (`startSlides`; their updates no longer step the slides), `Battle` (starts
  the slides for its scene, `setCurrentDeck`; its update no longer steps
  them), `Attack` (its `update` deleted), the readers of a slide's state
  (`CharacterRow`'s draw and `testShowCharacters`, `Legend.toggleLegend`,
  `AbstractDeck.drawHand`, `GLDeck.toggle`), `BattleManager` (makes the
  scene, frees one no starter showed), `Labyrinth` (puts the scene under
  the floor's and frees it), `BossBattleArea.create_scene`. In all
  17 legacy files, 245 lines added and 36 removed,
  the battle log's hooks and counters included.
* **Two fixes after the pilot's first full run** (its sets were compared,
  then recorded again): the battle log printed the dropped item as an
  object (`<RefCounted#…>`, an id that changes from run to run: one spoils
  line of `battle_spoils_skip` differed); it prints the item's name now.
  And the slides were first kept by their parts from the start (the
  parts' constructors made them) and freed by the scene: after its battle a
  part read a freed node's stale start place (nothing draws it then, the
  probe below saw it), and a deck's slides, orphan nodes between battles,
  leaked with the decks at exit in a normal run with the music on (6 nodes;
  the party's objects leak there, pre-existing). Now a node exists only
  while the scene runs it and hands its state back (ARCHITECTURE 15).
* **Stays legacy:** the labyrinth's `Hideable`s (the minimap, the mission:
  0.1 an update in `update()`), every other motion of the battle ("The
  order of the parts").
* **Parity** (tolerance 0; 446 cases, 11,656 shots): the baseline `b0base`
  on 65b39541 equals `s1after` (every shot and log line; 3 script, 2,421
  error and 16 exit leak lines). The battle log on the baseline's code
  (`L1`, every case): with the log off nothing changes (L1 vs. b0base: every
  shot and AutoPlay line, and the whole logs without the `[battle]` lines,
  identical); 45 battle cases, 2,621 events. The final code (`c1after`,
  every case, vs. b0base): 11,585 of 11,656 shots identical; the other 71
  are 8 battle cases' shots in the frames after a `console cast` or
  `console kill` (`battle_effects_area` 14, `battle_effects_demolish` 21,
  `battle_effects_image` 9, `battle_result` 7, `battle_rows_boss` 7,
  `battle_spoils` 5, `battle_spoils_skip` 1, `battle_texts` 7: the probe
  below); the logs differ in 9 cases only by `world=Battle` (a boss area's
  scene is the battle's now; with `--ignore-world` identical); the script,
  error and exit leak lines the same in every case (3, 2,421 and 16). The
  battle log (`c1blog`, the 45 battle cases with `--battle-log`) vs. L1:
  the same 2,621 events at the same game times with the same draws (the
  spoils' drop compared without its format: L1 printed the object). The
  pilot's first run (its sets `P0`, every case, and `P1`, the battle cases
  with the log) has the same shots as the final code and, the drop's format aside, the
  same events.
  `tools/check.sh`: 510 scripts, 0 failed.
* **The slides frame by frame** (a probe: every `Hideable`'s place after
  each frame's draw, in a copy of the baseline and of the final code, 12
  cases headless: the 8 that differ and 4 others): the same places on the
  same frames, except from the frame of a `console cast` or `console kill`
  on: there the changed slide moves a frame later (35 to 150 ms of motion),
  and one that was moving takes one more step its old way first
  (`battle_result` at 36.7 s: the deck the turn had just shown moves out
  and back, where the legacy one never moved; `battle_effects_image`). The
  developer console runs before `Game.update`, after the slides' step; a
  player's buttons and the battle's own logic run in it.
* **Normal runs** (no `--seed`, the music on, an APPDATA of their own,
  `--battle-log`; `out/_work/b_normal.sh`): A, `Slot 1` on Forest Path: a
  random battle (a Boar: a turn played, then the console's kill and the
  spoils), then Grivera's boss (Shalomil: its words, a turn, kill, its last
  words), on to the world map; B, `Slot 1` in Serphia's boss area: the
  console leaves Zalzi alone at 1 hp, Serphia's next hit, its words, the
  game over screen, the title. Both exit 0 by Escape, no script error;
  A's two errors and three warnings are the exit leaks of a normal run with
  the music (the baseline's run of A has them too, with more objects) and
  Slot 1's missing bestiary entry `dragon`; B has no leak line. With
  `--verbose` no node leaks (the baseline's run: none either).
* **Surprises:** the pilot's first ownership (above); the battle log's
  object id; a normal run's boss fight does not end by itself (the party's
  cures outlast Serphia for minutes: the seeded case loses only by its
  draws).

**Prepared after part 1.**

* **Part 2: the texts** (`docs/phase4_4_stepc2_prompt.md`; S–M). Their life
  is stepped first in the update (after the slides): a node at −1 takes it
  on the same frame (0.48 a second × 1/60 is the legacy 0.008 exactly, 125
  steps). They are added in the update (the impacts, the enemy's hits, a
  turn's text), by the open wound's coroutine (resumed with the frame's
  timers: stepped first the next frame, both ways) and by the developer
  console (`cast`, `kill`: before `Game.update`, so a frame late, as the
  slides). ANIMATE ends when they are gone (`AttackText.isDone`): the first
  wait of the logic on a node, checked by the battle log. `AttackText` is
  a static singleton whose list outlives the battle (reset at the next
  battle); a text's construction draws `J.random()` (its x, then
  overwritten) and must keep that draw. Drawn twice in ANIMATE (above).
* **Part 3: the deck, the hand and the attack name** needs a decision
  first: where in the frame a node takes a step the legacy battle takes
  after its logic (`updatePos`) or in its draw (the slots' flips, the
  attack name's slide). Options: a signal of Main's frame between
  `Game.update` and `Game.draw` that the nodes step at (exact; in phase 5,
  when `Game` updates in its own `_process`, it becomes a
  `process_priority` after `Game`'s), the legacy update calling the node's
  step where it is now (exact, but the node owns its state and not its
  time), or the lag accepted and listed (a frame late in every case that
  shoots a card moving). Recommended: the signal.
* Then, by "The order of the parts": the enemy and the screens, the
  effects, the placement and the camera (decisions 8 and 2), the logic.

**The facts (part 2, the texts; 2026-12-04, `docs/phase4_4_stepc2_prompt.md`).**
What part 1's facts and "Prepared after part 1" say about the texts holds,
with these additions and one correction (the console):

* **Who adds a text, and where in the frame.** Every text goes through
  `AttackText.add` (`addCenter` centres it first), and only the battle's
  logic adds them:
  * in ANIMATE, the effects' impacts (`BattleAnimation.update` →
    `attackTarget` → `damageEnemy` → `createAttackText`: the damage, "Miss",
    "No Damage", "Critical Hit!", a status's name above its value;
    `createAttackTextForAttacker`, a drain's at the attacker);
  * the shuffle's "Shuffle" (`initNewRound` from IDLING's
    `updateIdlingMode`: `BattleAnimation.init(String)`, the one turn without
    cards, an ANIMATE with no effect);
  * an enemy's hit frame (ENEMY_TURN: `shouldHit` → `EnemyLogic.calcEnemyDamage`:
    the damage, "Miss", "No Damage", "Instant Kill!", and its effects'
    texts: heals, boosts, "Dispel", "Renewed!", a drain);
  * the open wound (`Battle._openWoundThread`, a coroutine: 1000 ms into
    WAITING, "Open wound!" and its damage).
  All but the open wound's are added in `Game.update`, after the texts'
  step of the update. The open wound's coroutine resumes with the frame's
  timers: in a seeded run `Scheduler.processTimers` at the end of Main's
  frame (after the draw and the shots), in a normal run the SceneTree's
  timers after every node's `_process`; its texts are stepped first in the
  next frame's update either way. **The developer console adds none** (the
  plan said `cast` and `kill` did): `cast` starts an ANIMATE whose impacts
  add texts in later updates, `kill`, `skip battle` and `heal` add and reset
  none. No `Scheduler.process` callback adds one (`_addSystem` starts an
  effect; the waits set modes). 318 texts in the 45 battle cases (157
  "No Damage", 81 numbers, 18 "Miss", one "Shuffle", two "Open wound!":
  `battle_result`).
* **Who reads them.** `BattleAnimation.update` alone reads `isDone`, only in
  ANIMATE and only once the last effect has started and every effect is gone
  (`animationDone`, `currentSystem` empty); `Battle.update` reads the
  result right after (`animate.isDone()`: RESULT, or IDLING when nothing was
  hit). An ANIMATE waits on every text, those of an enemy's hit before it
  too (a text lives 125 updates, 2.08 s: a turn played within that time
  waits on them); the shuffle's waits on its text alone (or longer when an
  enemy's texts still rise). The draws read each text's life (its alpha and
  its rise, (1 − life) / 5): `Animation.draw` in ANIMATE and
  `Battle.drawBattle`, twice a frame in ANIMATE. ENEMY_TURN, WAITING (the
  open wound) and the other modes draw the texts and wait on none; TALKING
  (a boss's words) draws none, while they go on fading.
* **Who resets them.** `Battle._init`, at each battle's start
  (`BattleManager.init`, after it made the battle's scene); the open wound's
  end when the enemies died of it (`_openWoundThread`, before `killMonster`:
  its two texts vanish at once, 60 updates old); `BattleAnimation.reset`'s
  reset is commented out (in the Java too), so an animation keeps the texts
  before it. Nothing resets them at a battle's end.
* **After a battle.** `AttackText` is a static singleton (`getAttackText`;
  `Battle` and its `BattleAnimation` hold it): the texts left when a battle
  is left (a `kill`, a skip or a flight within 2 s of a text) stay in its
  list with the life they had, neither stepped nor drawn (the battle's
  update and draw stop at `leaveBattle`, or with the boss area's mode),
  until the next battle's `Battle._init` resets them. A boss's next battle
  (EXIT_TO_NEXT: a boss area after a boss area) resets them in the frame
  the next area is made, while the last area's scene is still in the tree
  (`Main._sync_world` takes it out after the draw).
* **Where they step.** `Battle.update` stepped them second, after the
  enemy's update (`monster.update`, which neither reads nor adds a text),
  before the modes: one step of 0.008 an update (`elapsedTime` unused), 125
  updates from 1 to gone. The battle is updated every frame its starter is
  the current mode and not loading (the "Paused" and pad-lost overlays do
  not stop updates; a boss area updates its battle through its exit's
  fade), and its scene is in the tree exactly then (a labyrinth adds it
  after `BattleManager.init` and frees it at `leaveBattle`, at the end of
  that frame; a boss area's leaves `World` in the frame its mode is left).
  So a node at `process_priority` −1 steps on the frames the legacy update
  did: a text added in frame N (in `Game.update` or the frame's timers) is
  stepped first in frame N+1 both ways (Godot processes a copy of the
  frame's list of nodes: one added during Main's `_process` waits for the
  next frame), and one that runs out in frame N is gone for that frame's
  `isDone` and draw both ways.
* **The random draw.** A text's construction draws `J.random()` (its `x`,
  then overwritten by `setXY`): one draw a text, in `AttackText.add` after
  the battle log's `text` event.
* **The target layout said** that `AttackTexts` (step B's view) would own the
  texts' life with a `finished` the ANIMATE mode reads instead of
  `isDone`. The view is the drawing: a UI node in the frame's 2D order that
  the bridge hands the texts of one `AttackText.draw` (`show_ui`, two a
  frame in ANIMATE), so it cannot own a text from frame to frame. A node per
  text owns its life, and `isDone` stays the legacy logic's read of the
  list (the logic stays legacy until its own part).

**Results of step C's part 2** (2026-12-04, `docs/phase4_4_stepc2_prompt.md`):

* **Built:** `RisingText` (`scenes/battle/RisingText.gd`, 49 lines): a
  text's life, 1 to gone at 0.48 a second on the game clock
  (`Main.frame_seconds`; 0.48 × 1/60 is the legacy 0.008 exactly, 125
  steps), `process_priority` −1, `faded` in the frame it runs out (it frees
  itself at the end of the frame), `ended` with its life when it goes.
  `BattleScene.hold_text` runs it (BattleScene 49 lines, +9).
* **Changed (legacy):** `AttackText` (`run_in`: the battle's scene, held
  weakly; `add` makes the text's node after the text, so its `J.random()`
  stays where it was, and drops the text when it fades; `reset` frees the
  nodes of the texts it drops; the text's `startLife`, `stopLife`,
  `getLife` and `_lifeEnded`, `place_text` reading `getLife`), `Battle`
  (`run_in` at `_init`; its update no longer steps the texts). Deleted:
  `AttackText.update`, the text's `update` and `FADE`. In the 2 legacy
  files 69 lines added and 18 removed.
* **Stays legacy:** `isDone` and its one reader (ANIMATE's end in
  `BattleAnimation.update`), the texts' list and its order, the draw's
  twin and the view (`AttackTexts`, step B), the texts' x and their random
  draw, the commented-out reset in `BattleAnimation.reset`.
* **Parity** (tolerance 0; 446 cases, 11,656 shots): the baseline `c2base`
  on af8a2657 equals part 1's `c1after` (every shot; 3 script, 2,421 error
  and 16 exit leak lines, case by case) and `c2bblog`, the 45 battle cases
  with `--battle-log`, part 1's `c1blog` (the same 2,621 events at the
  same game times with the same draws; 4,730 shots). The change: `c2after`
  vs. `c2base` every shot identical and every log line (the whole logs of
  the 446 cases), the script, error and leak lines the same in every case;
  `c2blog` vs. `c2bblog` the same 2,621 events at the same times with the
  same draws (ANIMATE's ends, which wait on the texts, included) and every
  shot. No picture changes, so none to list. `tools/check.sh`: 511 scripts,
  0 failed.
* **The texts frame by frame** (a probe: every text and its life after each
  frame's draw and every `isDone` read, in a copy of the baseline and of the
  change, the 45 battle cases headless; `out/_work/c2_text_probe_patch.py`,
  `c2_text_report.py`): the same in all 45 (21,933 frames' lines, 6,071
  `isDone` reads), and in the change as many `RisingText` nodes in the tree
  (not queued for deletion) as texts in the list on every frame.
* **Normal runs** (part 1's scripts on the change: no `--seed`, the music
  on, an APPDATA of their own, `--battle-log`; `out/_work/c2_normal.sh`):
  A2, `Slot 1` on Forest Path: a random battle (a Boar: the played turn
  killed it, so the console's kill came too late, "Not now", in the
  spoils), then Grivera's boss (Shalomil: its words, a turn, kill, its last
  words), on to the world map; 5 texts in the battle log. B2, `Slot 1` in
  Serphia's boss area: Zalzi alone at 1 hp, Serphia's hit, its words, the
  game over screen, the title; 8 texts. Both exit 0 by Escape, no script
  error. A2's two errors and three warnings are part 1's: the exit leaks of
  a normal run with the music (132 objects, 42 resources; part 1's A: 128
  and 40, a race at exit that varies from run to run) and Slot 1's missing
  bestiary entry `dragon`; B2 has no leak line. Again with the engine's
  `--verbose` (`c2_normal_v.sh`; `b_normal.sh` passes engine flags in
  `ENGINE_ARGS`, as its game arguments go after `--`): no `Node` and no
  `RisingText` among the leaked instances (A2v: 77 `RefCounted`, 44
  `GDScript`, 3 `Image`, 3 `ImageTexture`, a native class; B2v: none).
* **Surprises:** none in the texts (the facts held but the console, which
  adds none). For part 3: part 1's recommendation, a signal of Main's frame
  between `Game.update` and `Game.draw`, is not exact for the cards (below).

**Prepared after part 2.**

* **Part 3: the deck, the hand and the attack name**
  (`docs/phase4_4_stepc3_prompt.md`; S–M). The facts, from the code and a
  probe of the 45 battle cases that prints where in the frame each of these
  motions starts (`out/_work/c2_p3_probe_patch.py`, `c2_p3_report.py`):
  * **What moves.** The current deck's cards (`GLCard.update`, from
    `GLDeck.updatePos`: the shown cards, the weapon's, `GLWeapon.updatePos`,
    and the saved card), at the end of `Battle.update`: a card moves along x
    towards its target at 0.03 an update (`CARD_MOVE_SPEED` × `LOGIC_INTERVAL`
    = 0.030000000000000002; `move` stops on the target), rises into a weapon
    slot along a line (`setInSlot`: its y offset from −0.3 to 0 along
    y = kx + m, or at 0.04 an update when the line is vertical) and turns
    face up from the update after it arrives (`flip(FRONT)`: 10° an update,
    `CARD_FLIP_SPEED` × `LOGIC_INTERVAL` = 10.0 exactly, 18 updates; the
    turn steps before the move within an update). The weapon's slots and
    its mode icon (`GLSlot`, `WeaponModeIcon`) turn in their draw
    (`GLSlot.draw` calls `FlatObj.update`: 10° a draw, 18 draws), and only
    the current deck is drawn, in every mode but TALKING
    (`Battle.drawBattle`): a slot stops turning while a boss talks. The
    attack name (`Attack.draw`, from `BattleEnemy.draw` while the enemy
    lives) slides 60 px a draw from off the screen's left to the centre,
    clamped at its end. The hand (`GLHand`, the target) and the deck's
    pointer (`AbstractDeck.drawHand`) jump from place to place: no motion.
    The Java does the same (its `GLSlot.draw` calls `update()`, its
    `Attack.draw` steps `pos`).
  * **Who reads it.** Only the draws: no logic reads a card's, a slot's or
    the name's place or turn (no read of `xPos`, `xTarget`, `rotation` or
    `pos` outside their classes): the battle log cannot see part 3, parity
    at tolerance 0 sees every frame of it.
  * **Who starts it, and where in the frame** (the probe's counts in the 45
    cases):
    * the cards: the buttons, in `BattleManager.update` after
      `Battle.update`, so after `updatePos` (Cross puts the selected card
      into the weapon, `chooseSelectedCard`: it rises into its slot, the
      cards left of it shift, a new one comes from the pile; Circle
      discards, Square saves: the same shifts, the saved card to its slot;
      106 shifts and 67 rises); the logic in `Battle.update` before
      `updatePos` (a turn's start, `initNewRound` → `setCurrentDeck` of a
      deck whose cards a shuffle dealt while it was not the current one:
      they fly out then; 91 turn starts; `shuffleAndDeal` deals 5 times
      onto a deck that is not the current one, which moves nothing yet); a
      battle's start (`Labyrinth.enterBattle` or a boss area's `init`: every
      deck dealt, `Battle._init`'s `setCurrentDeck`; 40 battles), in
      `Game.update` but before the battle's first update. None starts
      before `Game.update` (the console's `cast` and `kill` hide the deck
      and move no card) or in the frame's timers;
    * the slots and the icon: R2 or L2 (`flipMode`), a turn's end
      (`finish` → `setToAttackMode`: Triangle, the console's `cast` and
      `kill`) and a turn's start (`initNewRound` → `setToAttackMode`), all
      in or before `Game.update`; the probe: 42 flips, all from the buttons;
    * the name: `BattleEnemy.hit` (an enemy's turn, `switchMode(ENEMY_TURN)`
      from IDLING or after a boss's words) calls `Attack.show` at once (the
      coroutine runs to its first wait), in `Game.update`; `hide` (the
      attack's end, the frame's timers) puts it back. The probe: 114, all
      from IDLING.
  * **Where a node can step.** The cards step between the battle's logic and
    its buttons, both inside `BattleManager.update`: no point of Main's
    frame lies between them. So:
    * A, `process_priority` −1 (first in the frame): exact for a card moved
      by a button or at a battle's start (the legacy steps it first the next
      frame), a frame late for one moved by the logic in the update (the 91
      turn starts) and for every slot flip and name (all start in
      `Game.update`, the legacy steps them in that frame's draw): 82 shots in
      32 cases catch such a motion;
    * B, a signal of Main's frame between `Game.update` and `Game.draw`:
      exact for the slots, the name and a card moved by the logic, a frame
      early for a card moved by a button or at a battle's start (the 173
      button moves, the 40 battle starts): 74 shots in 32 cases; and a slot
      would go on turning while a boss talks (its deck is not drawn then);
    * C, the legacy calls the node's step where the legacy step was
      (`Battle.update`'s end for the deck, the deck's draw for its slots,
      `BattleEnemy.draw` for the name): exact in every case and frame, the
      pauses included (only the current deck; no deck while a boss talks;
      no name for a dead enemy). The node owns its state and its rate; the
      legacy update or draw decides when it steps.
  * **Rates.** Decision 6's per-second rates: a turn 600° a second (× 1/60
    = 10.0, the legacy step exactly), a vertical rise 2.4 a second (0.04
    exactly), the name 3,600 px a second (60.0). A move at 1.8 a second is
    not the legacy float (1.8 × 1/60 = 0.03; the legacy step is
    0.030000000000000002): take the legacy step per update times the
    updates that passed (`Main.frame_seconds(delta) × Values.FPS`, exactly
    1.0 at 60 updates a second), or the rate as that step ÷ (1/60)
    (1.8000000000000003).
  * **Ownership.** A deck lives on its character from battle to battle (its
    cards keep their places and turns; `GLCard.reset` at a shuffle puts them
    back on the pile): its cards' and slots' nodes come and go with the
    deck's slides (`BattleScene.set_deck`), each part taking back its state
    when they go, as the slides and the texts do.
  * **Recommended: C.** It is the only way exact for both the buttons' and
    the logic's starts (no picture to list, the pauses come with it), and
    it puts each step where it will stay when the logic moves to the scene
    (the last part: the scene's `_process` runs the battle's update, then
    the deck's step, in the legacy order). B would leave 74 shots a frame
    early to list (most of the buttons' card moves), A 82 a frame late.
    Part 1's recommendation (B) assumed that the cards step after all of
    the frame's logic; they step before the buttons.
* Then, by "The order of the parts": the enemy and the screens, the
  effects, the placement and the camera (decisions 8 and 2), the logic.

**The facts (parts 3 and 4, 2026-12-05, `docs/phase4_4_stepc3_prompt.md`).**
Part 3's facts ("Prepared after part 2") hold; the code adds these. Part 4's
are from the code (no probe was needed):

* **Part 3, besides.** The attack name is drawn in every mode while the
  enemy lives, a boss's words included (`BattleManager.draw` draws the enemy
  before the battle). A discarded card leaves the lists the deck steps and
  draws: it stays where it stopped until a shuffle resets it.
  The console's `cast` makes cards of no deck (never stepped or drawn).
  `GLDeck.hasRoomFor(type, true)` flips the weapon and back in one call
  (no step between: no motion). Of the rates, only the move's is not its
  legacy float at 1/60 (1.8 × 1/60 is 0.03, the legacy step
  0.030000000000000002): a distance of whole steps would land a step apart.
* **The enemy's attack frames.** `BattleEnemy.hit` (from
  `switchMode(ENEMY_TURN)`: IDLING's queue, or Cross after a boss's words
  when it hits after them; in `Game.update`) shows the enemy's card and the
  attack name and runs the attack's frames (`attack`, a coroutine; an attack
  of no type runs them without the card and name). Each frame sets the
  enemy's picture and may play a sound, switch the music, show or hide the
  party's row (`testShowCharacters`, `testHideCharacters`), clear or start
  the enemy's card systems, start a rise, set the hit (the first frame
  marked so, else the end), call `exit` (Menthu's last frame: a boss's next
  place) and shake the enemy or the camera; then it lasts its time (`a=`,
  100 ms by default; 0 or less: the next frame at once). The first frame
  runs at once; each later one starts when its predecessor's
  `Scheduler.sleep` wakes. At the end the hit if none was marked, the
  default picture, `hitting` false, then the card and the name hide. The
  battle waits on it: ENEMY_TURN calculates the hit (`shouldHit`) and goes
  back to IDLING at the end (`isHitting`). The legacy subtracted the time a
  frame's work took (`J.currentTimeMillis()`: real milliseconds in a normal
  run, 0 on a seeded run's clock); the frames' game time holds it.
* **Shake, rise, colour, slice** (only the draw reads them; the rise also
  the Flame effect's source height, once, at its first step):
  * shake: from a frame (its time) and from an effect's impact (1000 ms,
    `ParticleSystem.update` in ANIMATE): every 50 ms a step through right,
    middle, left (0.05), still at the end; shakes at once share the cycle;
  * rise: from a frame (`r=`; Menthu's transformation, 4000 ms): a step at
    once and one every 16 ms (`int(LOGIC_INTERVAL)`: one a frame), the
    speed growing by `r` a step for half the time and falling back to 0:
    the enemy stays up (0.78 for Menthu);
  * colour: an offense card that lands (`BattleAnimation.attackTarget`)
    tints the enemy with its system's colour, which recovers 0.02 of the
    way every 30 ms (two frames) until the red is within 0.01; a hit during
    a recovery starts another that shares its steps (common within a turn of
    several cards: the tint fades faster). The colour is a static of
    `BattleEnemy` (the floor sets the base, `setColorStatic`); a support
    system pulses it each draw (`EnemySystem`);
  * slice (Destroyer's impact): 1500 ms (`Scheduler.after`), each draw the
    alpha falls 3/90 from 2.5 and the upper half slides off faster; the
    first end cuts a later slice short.
* **The hide timers** (`TimeHideable.hideFor`, `Scheduler.after`): a party
  member 150 ms at an enemy's hit, the enemy 200 ms at every landed impact
  (with the critical flag for the red flash), an enemy of the row 150 ms at
  the open wound. Only the draws read them (the creatures, the enemy, its
  red flash, the party's red screen). Each end (`J.currentTimeMillis()`:
  the integer game clock in a seeded run, real milliseconds otherwise)
  shows the part again before the update of the first frame that reaches
  it (seeded: 9 frames for 150 ms, 12 for 200; 10 and 13 for 2 and 5 of
  21,429 start times); a later hide is cut short by an earlier end.
* **The spoils screen.** Made when the enemies die (Cross on the result, or
  the open wound's end in the frame's timers); a `Scheduler.every` tick
  (before the frame's update, from the next frame): 200 ms, then a step
  every 700 ms (the gold and experience, then each member's bar), every
  70 ms while paused (all shown) until done. The logic reads the step:
  Cross skips to the end or closes the screen. The bars count each shown
  member's experience down in the battle's update, the exp in 700 ms at 60
  updates a second (`LevelInfo.update`, per update), and the last bar's end
  moves the step (the drop's line): logic too. `LevelUpBar` holds the
  percent the draw gives it: no motion. The result screen has no motion.
* **The legacy timers, and where a node takes them** (seeded runs). A
  `Scheduler.sleep` wakes at the end of Main's frame (`processTimers`): one
  started in a frame is counted from that frame's end, one started in
  `processTimers` (a coroutine going on) from the next. Nothing of the game
  runs between that point and the nodes first in the next frame, so a node
  counting there with the same milliseconds (`Main.frame_seconds` × 1000 is
  Main's step exactly) wakes on the same frames, provided a timer started in
  its own pass waits for the next. A `Scheduler.after` compares the integer
  game clock before the update; a node first in the frame runs before the
  clock's step, so it reads the ends where the draw asks (the same answer
  on the same frames). A `Scheduler.every` ticks before the update: a node
  first in the frame is the same point.
* **After a battle.** The legacy coroutines went on after `leaveBattle`
  (an attack's frames, sounds included, a shake, a rise, a colour recovery
  writing the static colour, into a boss's next battle when it came at
  once), the hide and slice ends stayed in the `Scheduler`, and so did the
  spoils' tick until done (forever for a battle left on the spoils without
  Cross). Nothing drew them then.

**Results of step C's parts 3 and 4** (2026-12-05,
`docs/phase4_4_stepc3_prompt.md`; option C confirmed in the prompt):

* **Built** (`scenes/battle/`, 570 lines): `Flip` (85: a turn at 600° a
  second, clamped at its side, `HALF_WAY` and `DONE`), `MovingCard` (68, a
  `Flip`: a card's move at the legacy step per update's worth of game time,
  1.8 a second, its rise, 2.4 a second straight up, and its turn) and
  `NameSlide` (50: the attack name at 3,600 px a second), each stepped where
  the legacy stepped (option C: the deck's `updatePos` at the end of
  `Battle.update`, `GLSlot.draw`, `Attack.draw`); `EnemyMotion` (247,
  `process_priority` −2: the enemy's attack frames, shake, rise, colour and
  slice, coroutines on its own game-clock timers; the slice stepped in the
  draw), `HideTimer` (61: a part's hide ends, read where the draw asks) and
  `SpoilsSteps` (59, −1: the spoils screen's 200, 700 and 70 ms ticks);
  `Main.current_frame_seconds()`. `BattleScene` 55 lines (+6).
* **Changed (legacy):** `FlatObj` and `GLCard` (`startFlip`, `startMove`;
  their turn, move, rise and line on the node; `speed`,
  `hasRotatedHalfWay`, `MOVE_SPEED` and `GLCard.update` deleted), `GLSlot`,
  `GLWeapon` (`startFlips`), `GLDeck` (`startNodes` in place of
  `startSlides`), `Attack` (`startName`; `SPEED` deleted), `BattleEnemy`
  (`startNodes`; each attack frame's work in `_attackFrame`, called by the
  node's timeline in the legacy order; `shakeit`, `rise`, `changeColor` and
  `slice` to the node; the static `source`, `vector`, `totalTime`,
  `sliceFade`, `XS_ACC` and `_recoverColor` deleted), `TimeHideable`
  (`run_in`; a hide on a `HideTimer`, no `Scheduler.after`), `SpoilsScreen`
  (`startSteps`; the `Scheduler.every` tick and its state deleted; the bars
  count the frame's updates of game time), `Battle` (starts the nodes). In
  the 10 legacy files 466 lines added and 254 removed; `Main` +9.
* **Option C or `_process`.** Option C for every step the legacy took after
  its logic or in its draw: the cards, the slots and the mode icon, the
  name, the slice. Their own `_process` where the legacy had a `Scheduler`
  timer, not a step: the enemy's coroutines (−2: where the legacy timers
  woke, the end of the frame before; before the slides an attack frame
  shows and hides) and the spoils' ticks (−1: the `Scheduler.every`'s
  point). The hide timers and the slice's end have no step (an end on
  `J.currentTimeMillis()`, read where asked). No motion moved by a frame.
* **What the plan had wrong.** The attack name is stepped and drawn while a
  boss talks too (TALKING draws the enemy). The attack frames'
  compensation subtracted the real time a frame's work took in a normal
  run (0 on a seeded run's clock); the node's timers count the frames' game
  time, which holds that work. The target layout's Tweens and "the hit
  frame as a signal": the battle polls `shouldHit` and `isHitting` in
  ENEMY_TURN, and they stay reads; a Tween could not keep the frames.
* **Parity.** The baseline `c3bblog` (the 45 battle cases with the log, on
  74b644cd) equals c2blog: 2,621 events, 4,730 shots. The change's 45 cases
  (`c3blog1`, deleted) equal it too. The final run (`c3after`, every case
  with `--battle-log`, 446 cases): vs. part 2's `c2after` every one of the
  11,656 shots identical, the whole logs without the `[battle]` lines
  identical in all 446 cases, the script, error and exit leak lines the
  same in every case (3, 2,421 and 16); vs. `c2blog` the same 2,621 events
  at the same game times with the same draws. No picture changed: nothing
  to group or list, and no probe was needed. `c3after` replaces `c2after`
  and `c2blog`. `tools/check.sh`: 517 scripts, 0 failed.
* **Normal runs** (`out/_work/c3_normal.sh`; `b_normal/battle_boss3.txt`
  extends part 1's run): A3, Forest Path: a random battle (a Boar: the
  weapon flipped and back, a discard, a save, Cross, an enemy turn, the
  console's kill, the spoils), then Grivera's boss (its words, Crushing
  Saber and Drain played, Shalomil's Scales, kill, its last words), on to
  the world map; B3, Serphia lost to the game over. Both exit 0 by Escape,
  no script error. A3's two errors and three warnings are the exit leaks of
  a normal run with the music (122 objects, 36 resources: as parts 1 and 2,
  a race at exit) and Slot 1's missing bestiary entry; B3 has no leak line.
  Again with the engine's `--verbose`: no `Node` among the leaked instances
  (A3v: 75 `RefCounted`, 40 `GDScript`, 3 `Image`, 3 `ImageTexture`, a
  native class; B3v: none).
* **Surprises:** none in the pictures; the legacy's per-frame compensation
  was dead in seeded runs (above), and a hide or a slice end could cut a
  later one short (kept).

**Prepared after parts 3 and 4.** What is left of step C, and how it
divides into prompts:

* **Part 5: the effects** (`docs/phase4_4_stepc5_prompt.md`; M). The card
  effects' packets (`ParticleSystemPacket`: the systems' delays and 30 Hz
  steps, from `BattleAnimation.update`), the enemy's particle systems
  (`BattleEnemy.update`, first in the update), `BattleAnimation`'s 400 ms
  before an offense card's next system, the systems' ready times, the image
  and slow systems' coroutines and the cards' sound delays: the two
  patterns of parts 3 and 4 (a step called where the legacy stepped; the
  `Scheduler`'s timers as the node's), so one rollout. Its decisions:
  option C for the packets' steps (the logic reads the waits right after
  the step, and the particles draw from `ParticleSystem.rand` between the
  logic's own draws: any other point changes the battle log), and the
  waits kept as reads (`isDestroyed`, `isReady`, `isDead`) until the logic
  can await signals. *Done (2026-12-05, both decisions confirmed in the
  prompt; "Results of step C's part 5" below).*
* **Part 6: the placement and the camera** (L). The battle's 3D as nodes
  at their places under the camera rig (the plan's `Battle.tscn`) instead of
  eye-space quads in the bridge's chunks, and the camera's shake
  (`Camera.shakeit`, a coroutine of 50 ms sleeps). Needs decisions first:
  decision 8 keeps the order of the battle's texts and 3D for step C (the
  hand, the effects and the minimap over the texts drawn before them),
  which a scene under the rig does not, and decision 2 the spheres' look.
* **Part 7: the logic's move** (L). `Battle`'s update and `BattleManager`
  (its input) in the scene's `_process`; the battle's own `Scheduler` waits
  (the open wound's two 1000 ms sleeps, the 2500 ms before a game over or
  a boss's last words, the 800 ms after a boss's death,
  `CharacterRow.testShowCharacters`' `waitUntil`); the input through
  `Input` (plan 12, "The devices' OR"; ARCHITECTURE 16, the repeat); the
  effects' waits as signals; the option C calls then in the scene's
  update. Needs decisions first: where in the frame the battle's update
  runs (in `Game.update` now, after AutoPlay, the input poll and the
  `Scheduler`; a node's `_process` runs before or after Main's frame), the
  repeat and the devices' OR.

Parts 6 and 7 do not depend on each other: 7 changes no picture and could
come first. Each needs the user's decisions before it, and each is a
session's work on its own: three prompts.

**The facts (part 5, the effects; 2026-12-05, `docs/phase4_4_stepc5_prompt.md`).**
"Prepared after parts 3 and 4" holds, with two additions (the enemy's
packets, the sounds' J draw). From the code; the battle log and parity check
them, so no probe was needed:

* **The packets** (`ParticleSystemPacket`: systems with start delays, the
  legacy int ms). Two callers step them inside the battle's update, each
  right where the logic reads the result:
  * `BattleEnemy.update`, first in `Battle.update` (every update, every
    mode): the enemy's packets (an attack frame's card system,
    `_attackFrame`), each dropped when dead. No logic waits on them, but they
    draw from `ParticleSystem.rand` before the card effects in the same
    update, and their destroy shakes or slices the enemy (`EnemyMotion`) or
    the camera. Menthu's Flame (preloaded by one frame, appended at a later
    one) is never destroyed and steps every update to the battle's end;
  * `BattleAnimation.update` in ANIMATE, for each packet of `currentSystem`
    in order: the step, then `isDestroyed` (all systems destroyed, once: the
    impact, `attackTarget`: damage, texts, the tint, the hide timer, the
    battle log's `impact`), `isReady` (true once: `nextSystem`), and after
    the loop `isDead` (all dead: the packet leaves the list; ANIMATE ends
    once the last card's system started, the list is empty and the texts
    are gone).
  The step (`update`): the GPU systems that started count the frame's game
  time (`gpu_elapsed`, which their view takes in the draw, and `gpu_age`);
  the pending time grows by it, and once it reaches 33.3 ms (every other
  frame at 60) one step of the original's 30 a second runs
  (`Values.originalFrameStep`: all of the pending time at once past
  66.7 ms): the systems that started run it (`ParticleSystem.update`: the
  body, the emitter, the particles, the destroy check; `gpu_stepped`), the
  others count it off their delays. A system's pool of at most 64
  (`reduce_for_waits`) decides `isDestroyed` (the flare's count, the body's
  position, or `plainDestroy`), `isDead` (the particles left, once
  destroyed) and `isReady` (`readyMode`: destroyed, dead, or a delay).
* **The ready time** (`isReady` in `IS_DELAYED`: the first read starts a
  `Scheduler.after` of `readModeDelayTime` and switches to `WAITING`;
  `isReady` and `isDead` read the flag it sets): Destroyer 1,500 ms
  (`effects_offense_1`); Elements 500 ms (neutral: not castable, no case).
  The flag was set before the update of the first frame whose integer clock
  passed the end; nothing reads it before the update.
* **The next system** (`BattleAnimation.nextSystem`, from `init` at a turn's
  cards, `finishRound`: the buttons in `BattleManager.update` after
  `Battle.update`, or the console's `cast` before `Game.update`; and from
  `isReady`): a `Scheduler.after` of 400 ms after an offense card, 0 after
  the others, so it ran at `Scheduler.process` before the update of a later
  frame (the same frame for the console's `cast`). `_addSystem` builds the
  packet (`getAnimation`: `ParticleSystem.rand`, `gpu_rand`, and
  `Values.rand` for the cards that roll their hits first, `Card.roll_hits`),
  logs `effect` and plays the card's sound. The animation can only end
  after its last pending system ran (`animationDone`).
* **The sounds** (`Card.playSound`, from `_addSystem` and from an attack
  frame with a card): a magic card's delays are a coroutine of
  `Scheduler.sleep` (`_playSoundSequence`, `SoundPlayer.playSound`); an
  offense card's sound (`BattleCard.playBattleSound`) draws J's generator
  when it plays (`SoundPlayer.playSoundWithRandom`: `J.randInt(2)`, the
  variant), at once or, for Chameleon Strike (800 ms) and Crushing Saber
  (1,000 ms), from a `Scheduler.after`. So that delay is not only audio: it
  sits in J's sequence (the battle log counts J's draws at every event), and
  must keep its frame.
* **The image and slow systems** (Death and the enemies' BlackDeath; Slow):
  a coroutine started at the system's first draw (`Animation.draw` in
  ANIMATE, `BattleEnemy.draw`): the particle's life up 0.05 every 30 ms to
  0.5, then the image's 500 ms, four blinks of 180 and 100 ms and 180 ms
  more (the clock's 750 ms), `plainDestroy` (destroyed: the impact; one
  `ParticleSystem.rand` draw a particle), the life down 0.025 every 30 ms
  (dead at the next step once it reaches 0: `isDead`), and one sleep more.
  The coroutine decides two waits and draws; it goes on after its packet
  leaves a list. Its sleeps woke at the end of Main's frame
  (`processTimers`), in one list with every other `Scheduler.sleep`.
* **The others have no timer:** the sphere systems (Demolish: four systems
  at delays 0, d, 2d and 3d in one packet, `start`/`end` setting the light;
  a destroyed one kills its spheres), Flame (the GPU warm-up,
  `preprocess`), Shatter (the enemy's picture's points at the first draw),
  the enemy colour system (`EnemySystem`: a pulse per step, set on the enemy
  each draw; it cancels the enemy's colour recovery when made).
* **After a battle.** The packets stopped (the battle's update and draw
  stop), their GPU views went at the end of the first frame they were not
  shown, the packets with their battle. What the `Scheduler` held went on: a
  pending next system made its packet (its draws), logged `effect` and
  played its card's sound; a ready time set its flag (unread); a coroutine
  went on (its draws); a sound played (a battle card's J draw). No battle
  case leaves a battle with one pending (no `effect` after an `end` in
  `c3after`).

**Results of step C's part 5** (2026-12-05, `docs/phase4_4_stepc5_prompt.md`;
option C and the waits as reads confirmed in the prompt):

* **Built** (`scenes/battle/`, 278 lines): `EffectPacket` (135, no
  `_process`: a packet's systems' delays, the step time not run yet, the GPU
  systems' game times and the ready times; `step()` called where the legacy
  packet stepped) and `BattleEffects` (143, `process_priority` −2: the
  battle's effects, the parent of the packets' nodes and the owner of the
  effects' timers: `sleep` for the coroutines, `after` for the actions after
  a delay, run first in `Battle.update`). `BattleScene` +2 (its doc).
* **Changed (legacy):** `ParticleSystemPacket` (the node made at the first
  update and stepped there; `draw` reads its delays; `release`),
  `ParticleSystem` (the GPU times and the ready time on the node: `runOn`,
  `runEnded`; the ready time's `Scheduler.after` deleted),
  `ImageParticleSystem` and `SlowParticleSystem` (their coroutines sleep on
  `BattleEffects`), `Card` (a magic card's sounds) and `BattleCard` (the
  delayed sound an `after`), `BattleAnimation` (`nextSystem` an `after`; the
  packets released when dropped), `BattleEnemy` (its dead and cleared
  packets released), `Battle` (makes the node; `run_due` first in
  `update`). In the 9 legacy files 149 lines added and 48 removed. The
  battle's `Scheduler` calls left: its own waits (part 7) and
  `Camera.shakeit` (part 6).
* **Where each runs.** The packets' steps where the legacy stepped
  (`BattleAnimation.update`, `BattleEnemy.update`, in `Game.update`), the
  waits read right after; the ready time an end on `J.currentTimeMillis()`
  read in the same update; the next system and the delayed sound at the
  start of `Battle.update` (the legacy: the frame's `Scheduler.process`, on
  the same clock, nothing between drawing or reading what they touch); the
  coroutines' sleeps in the node's `_process` (−2) from the frame after they
  started (the legacy: the end of the frame before). No step had to move.
* **What the plan had wrong.** An offense card's delayed sound is not only
  audio: it draws J's generator when it plays (the variant), so its delay
  keeps its frame. The enemy's packets step first in every update too
  (`BattleEnemy.update`; Menthu's Flame to the battle's end), not only
  `BattleAnimation`'s.
* **Parity.** The baseline `c5bblog` (the 45 battle cases with the log, on
  5f1dbf9f) equals `c3after`: 2,621 events, 4,730 shots. The change's 45
  cases (`c5blog1`) equal the baseline: the same events at the same game
  times with the same draws, every shot identical, the same 16 leak lines
  (both deleted). The final run (`c5after`, every case with `--battle-log`,
  446 cases): vs. parts 3 and 4's `c3after` every one of the 11,656 shots
  identical, the whole logs without the `[battle]` lines identical in all
  446 cases, the script, error and exit leak lines the same in every case
  (3, 2,421 and 16), and the same 2,621 battle-log events at the same game
  times with the same draws. No picture changed: nothing to group or list,
  no probe needed. `c5after` replaces `c3after`. `tools/check.sh`: 519
  scripts, 0 failed.
* **Normal runs** (`out/_work/c5_normal.sh`): A5, part 4's A3 script on
  Forest Path (a random battle; Grivera's boss); B5, Serphia with a turn of
  Slow, Destroyer, Crushing Saber and Fire 2 cast first
  (`b_normal/game_over5.txt`; the console's `cast` takes cards separated by
  spaces, "+" only in `--casts=`), then lost to the game over. All exit 0 by
  Escape, no script error. A5: the exit leaks of a run with the music and
  Slot 1's missing bestiary entry, as A3. B5's runs whose battle went on
  (Serphia's Demonic Beam, more cards played) leak 7 objects and 4 resources
  at exit: a `CrushingSaber` card and its `HitElement`, the same 7 and 4 as
  `effects_offense_1`'s known lines; the start commit leaks the same in the
  same seeded battle (`--seed=7`, the music on: the same 294 battle lines).
  With `--verbose` (A5v, B5v) no `Node` leaked.
* **Surprises:** `Card.gd` and `Animation.gd` are CRLF in the working tree
  (`core.autocrlf`; the others LF): an edit must keep a file's endings.
  The legacy's pending effect timers went on after a battle (a next system
  made its packet and logged `effect`); no case leaves one pending.

**Prepared after part 5.** "Prepared after parts 3 and 4" holds for parts 6
and 7. Next by the plan's order: part 6, the placement and the camera
(`docs/phase4_4_stepc6_prompt.md`), with three decisions to confirm first:
decision 8's order of the battle's texts and 3D (proposed: kept, the
battle's scene owning its layers), the weather's front pass (kept under the
battle) and decision 2's spheres (their look kept, built once). Part 7 (the
logic's move) changes no picture and could still come first.

**The facts (part 6, the placement and the camera; 2026-12-06,
`docs/phase4_4_stepc6_prompt.md`).** From the code and part 5's facts; the
test run's probe checked that nothing else of the battle reaches the bridge:

* **What the battle draws.** `BattleManager.draw` (from the starter's
  `drawExtra`; `initDraw` before it in a battle's first frame) shows, in
  order: the enemy (`EnemyView`) and its particle systems
  (`EffectParticles3D`), its attack name (two `ShadowText`s), the attack's
  background and the enemy's card, the rows' panels (`PanelQuad`s); then,
  in every mode but TALKING, the deck and its lines (`MenuText`), the
  target hand, the legend's gradient and lines, and in ANIMATE the effects
  (`EffectParticles3D`, Death's and Slow's `PanelQuad`s, Demolish's
  spheres) and the attack texts. Since the closing every 3D part is a node
  the bridge placed (`show_node`, `Utils3D.show_quad`, `show_triangles`),
  every text a UI node of `show_ui`; no legacy primitive, no `glClear`, no
  projection switch.
* **Where the bridge put it.** A text ends the bridge's 3D chunk; the next
  3D opens a SubViewport chunk (its own world and camera, cleared
  transparent), composited premultiplied at its place in the 2D order. On
  a floor the battle's first 3D went into the scene chunk (the floor's
  World3D, slots from 1e6; nothing 2D is drawn before it): the floor's
  depth buffer and linear blending. That chunk ends at the attack name,
  else the deck's lines, else the legend's; a boss's words (TALKING) draw
  no text, so the whole battle stays in it. A boss area sets no
  `use_scene_3d`: every chunk is a SubViewport, the first on LegacyLayer
  until the first text lifts the level to UI (nothing lies between the
  two: the same picture).
* **Eye space.** The corners go through the modelview on the CPU; the
  nodes stay at the identity under a camera at the origin with
  `gluPerspective(45, 4/3, 1, 75)` (keep height), each with GLBackend's
  material for its render state (`material_3d`). The fog and the lights
  are global shader parameters read when the frame renders, the same in
  either world.
* **What follows the battle** (the starter's): the weather's front pass
  (`reserve_scene_slot`: the scene chunk's next slot when the battle ended
  there, else its own offset in the floor's world, under the battle; after
  a text an empty SubViewport chunk), the minimap (`show_node`: in the
  battle's last chunk, or that new one), the mission, the dialog, the top
  layer, the fade.
* **The camera's shake** (`Camera.shakeit`, a coroutine on
  `Scheduler.sleep`). Two callers: an enemy's attack frame marked
  `cameraShake` (`BattleEnemy._attackFrame`, in `EnemyMotion`'s pass: the
  frame's time) and an effect's end with `destroyCameraShake`
  (`ParticleSystem.update`, in the battle's update: 1,000 ms; Colliding,
  an enemy's Earth). `int(ms) / 50` steps after 50 ms sleeps: a phase
  (static, shared by all shakes) goes 0, 1, 2 and the offset along the
  view with it (0.05, 0, −0.05); after the last step, or at once below
  50 ms, the offset is 0, even while another shake runs. The offset across
  the view is never set. `Camera.lookAt` adds it to the floor's modelview;
  a boss area has no floor. The coroutine went on after its battle.
* **Demolish's spheres** (`SphereParticleSystem`, four systems a packet):
  each a `gluSphere(size, 50, 50)`, 15,000 vertices and normals computed
  in GDScript every frame, captured and merged three a batch, each batch's
  mesh built at the frame's end. The modelview there is a translation.
  Lit and untextured (light 2 at (0, 2, 0)); GLBackend's shader has lights
  0 and 1 only and reads the light state the frame ends with: white discs
  on Berca's floor, near-black ones in Serphia's area (plan 12).

**Results of step C's part 6** (2026-12-06, `docs/phase4_4_stepc6_prompt.md`;
its three decisions confirmed in the prompt: decision 8's order kept, the
battle's scene owning its layers; the weather's front pass under the
battle; decision 2's spheres with their look, built once):

* **Built** (`scenes/battle/`, 612 lines): `BattleLayers` (394, a child of
  `BattleScene`: the battle's layers, its nodes by key, its text pools and
  its canvas), `SphereView` (87: a sphere, its mesh built at its first
  show) and `CameraShake` (131, −2: the shake's timers and offset).
  `BattleScene` +17 (`begin_draw`, `end_draw`). On the bridge
  (`GLBackend`, `Graphics`): `scene_slot`, `continue_scene_chunk`,
  `continue_3d_in` (an `OuterChunk`: a bridge chunk in a node the battle
  gives) and `show_canvas`.
* **Deleted:** `Utils3D.show_quad` and `show_triangles`,
  `Graphics.batch_mark`, `gluSphere` and `_sph`, `PanelQuad`'s queued
  triangles, `SphereParticle`'s quadric, `Camera`'s shake (`shakeit`,
  `shakeit2`, the mode, both offsets).
* **Changed (legacy):** the twins call `BattleLayers` (`show_quad` in 11
  files, `show_ui` in `AttackText` and `Attack`, `show_lines` in `GLDeck`
  and `Legend`, `show_node` in `BattleEnemy` and `ParticleSystem`,
  `show_sphere` in `SphereParticle`); `BattleManager` opens and closes the
  frame's drawing, `Battle` makes the shake's node, `Camera.lookAt` reads
  `CameraShake.offset()`. Over `src/` and `scenes/` (27 files): 283 lines
  added, 300 removed.
* **Where the nodes are** (ARCHITECTURE 15, part 6): the 3D nodes in the
  battle's layers, each in its layer's next slot; on a floor the first
  layer in the floor's world, the others SubViewports of `BattleLayers`;
  the texts and the composites on the battle's canvas in drawing order, on
  UI at the battle's place in the frame. In the 45 battle cases' 63,791
  frames: 42,947 used the floor's world, at most three SubViewports a frame
  (two on a floor); 8,163 ended in a SubViewport and 1,234 in the floor's
  world (the starter's 3D goes on there), the others with a text.
* **What is left of the bridge's battle path, and why.** `scene_slot`,
  `continue_scene_chunk` and `continue_3d_in`: the starter's 3D after the
  battle (the weather's front pass, the minimap) is the bridge's and goes
  on in the battle's last layer (decision 8's order). `show_canvas`: the
  starter's 2D takes the frame's 2D order from the bridge. `material_3d`
  and the modelview: the twins' render state and corners are `g` calls.
  The top layer stays on `show_ui`. All of it goes in phase 5.
* **What the plan had wrong.** "Prepared after parts 3 and 4" put the
  battle's 3D "under the camera rig": with decision 8's order kept the
  nodes stay in eye space under cameras of their own (the rig is the look
  change, plan 13). Demolish's spheres are not one mesh: each particle has
  its own size, so each `SphereView` builds its mesh once, at its first
  show.
* **Parity.** The baseline `c6bblog` (the 45 battle cases with the log, on
  26475fae) equals `c5after`. The change's 45 cases with a probe (any
  bridge drawing during the battle's drawing: none) equal the baseline:
  2,621 events at the same game times with the same draws, all 4,730 shots
  identical, the same 16 leak lines. The final run (`c6after`, every case
  with `--battle-log`, 446 cases) vs. `c5after`: all 11,656 shots
  identical, the whole logs without the `[battle]` lines identical, the
  script, error and exit leak lines the same in every case (3, 2,421 and
  16), the same 2,621 events. No picture changed, so there are no
  differences to group by kind: the floor's shake now ends with its battle
  (the legacy coroutine went on), and no case leaves a battle while a
  shake runs. `c6after` replaces `c5after`. `tools/check.sh`: 522 scripts,
  0 failed.
* **Normal runs** (`out/_work/c6_normal.sh`): A6 and B6 (part 5's two), A6c
  (Colliding and Demolish in Grivera's boss battle: the floor camera's
  shake, the spheres in the floor's world) and B6c (Demolish in Serphia's
  area). All exit 0 by Escape, no script error, no node leaked
  (`--verbose`); the exit leaks are the known ones (the music's exit cycle;
  the Crushing Saber's and Demolish's cards, as `c5after`'s cases).
* **Surprises:** `SceneChunk.attach` took a `Node3D`, so the first test's
  8,163 frames that ended in a SubViewport could not hand it back (a
  script error each; the minimap opened a chunk of its own, the same
  picture); it takes a `Node` now.

**Prepared after part 6.** Next, and the last of step C: part 7, the
logic's move (`docs/phase4_4_stepc7_prompt.md`), with three decisions to
confirm first: where in the frame the battle's update runs (proposed: where
it runs now, the starter's update inside `Game.update`), the buttons
(proposed: phase 4.3's wrapper, as now) and the effects' waits (proposed:
`EffectPacket`'s signals, emitted in its step where the reads are). Phase 5
(the twins' drawing, the bridge) after step C.

**The facts (part 7, the logic's move; 2026-12-07,
`docs/phase4_4_stepc7_prompt.md`).** From the code and parts 1 to 6:

* **Who calls the battle.** The starter's update (`Labyrinth.update` while
  its sub-mode runs, `BossBattleArea.update`) calls `BattleManager.update`
  inside `Game.update`, after AutoPlay, the input poll and
  `Scheduler.process`: `Battle.update`, then the buttons of the mode
  (`gameActions[…]`; Right and Left as keys), then the battle log's mode
  event. The drawing: the starter's `drawExtra` calls `initDraw` or `draw`,
  its top layer `drawTopLayer`. From outside the logic: the console
  (`cast`, `kill`, `skip battle`, `heal`, `drop`, `crit`: the mode, the
  rows, the deck, the animation, `killMonster`, `checkIfEnemiesAreDead`),
  AutoPlay's state lines (`battlemode=<int>`, the enemies) and the battle
  log (the manager's start and end). The battle's parts call back:
  `BattleEnemy`'s attack frames (the music, the party row's show and hide,
  a boss's exit to its next place), `EnemyLogic` (a dialog, the music);
  `Battle.calcMiss` is used by `Card.use` and `EnemyLogic`.
* **The battle's `Scheduler` calls.** The open wound's two
  `Scheduler.sleep(1000)` (a coroutine); `after(2500)` before a game over or
  a boss's PARTY_DEAD words; `after(800)` before a dead boss's words;
  `gameOver(500)` after its last words; `CharacterRow.testShowCharacters`'
  `waitUntil(not isMoving)`, which sets the row's target to everyone (only
  the draw reads it; the legacy one fires when the row stops, even if it
  was hidden in between). Each went on after its battle. The music's
  (`GameMode._initMusic`, `switchMusic`) are `GameMode`'s and stay.
* **The effects' reads.** `BattleAnimation.update` read, right after each
  packet's step, `isDestroyed` (once: `add()` marked it) for the impact (the
  damage, the impact event, the enemy's 200 ms hide) and `isReady` (once:
  `answerdAlready`) for `nextSystem`; after the loop `isDead` of each packet,
  removed in the list's order (`attackTarget` reads `currentSystem[0]`'s
  colour, so nothing leaves mid-loop). `BattleEnemy.update` read `isDead`
  after each step and removed it at once. `ParticleSystem.isReady` is not a
  plain read: in IS_DELAYED mode the first call starts the ready time (and
  `isDead` is false until it ends); the enemy's packets were never asked.
* **What stays a read.** The enemy's hit and the end of its attack
  (`shouldHit`, `isHitting`): `EnemyMotion`'s pass (−1, before Main's frame)
  sets them, and the update reads them after the effects' due actions and
  the enemy's update; a signal would run the damage before those (the draws
  in another order).
* **Frame order.** A node added during a frame's processing is first
  processed in the next (Godot copies a process group's list each frame):
  the open wound's texts, added where its sleep woke (`processTimers`, the
  end of Main's frame), rise from the next frame. The modes' values are
  printed (AutoPlay, the battle log) and stay; WAIT is `J.INT_MAX`.

**Results of step C's part 7** (2026-12-07, `docs/phase4_4_stepc7_prompt.md`;
its three decisions confirmed in the prompt: the battle's update where it
runs, inside `Game.update`; the buttons on phase 4.3's wrapper; the effects'
waits as `EffectPacket` signals):

* **Built:** `BattleScene` is the battle (74 → 939 lines): the legacy
  `Battle`'s state, modes and update, `BattleManager.update`'s buttons, the
  battle's own waits (`_after`; `_sleep` on its timers, `process_priority`
  1; the party row's pending target) and the entry points its parts and the
  console call. `EffectPacket`'s signals (`impact`, `ready_for_next`,
  `finished`), `ParticleSystemPacket.startNode`, `Creature.calcMiss`.
* **Deleted:** `Battle.gd` (705 lines; its class map entry); from
  `BattleManager` (237 → 140) the modes, the battle's state and the
  buttons; the packets' `isDestroyed`, `isReady`, `isDead`, `isAdded` and
  `add()`; `CharacterRow.testShowCharacters` and its `waitUntil`. No battle
  code calls the `Scheduler` any more.
* **Changed (legacy):** `BattleAnimation` and `BattleEnemy` wait on their
  packets' signals and release a finished packet after its step;
  `BattleEnemy` and `EnemyLogic` call the scene; the console, AutoPlay and
  the battle log read it. Over `src/`, `scenes/` and `main/` (30 files):
  1,208 lines added, 1,041 removed.
* **Port fixes found on the way** (plan 12, "A mode's state in its scene at
  quit"): Main keeps what the freed scenes held for `ExitCleanup`
  (`held_by`); `BossBattleArea.finishOff` drops its battle's reference
  back, so a boss area, its battle and the battle's scene are freed when the
  area is left (they stayed until the game quit).
* **What is left of the legacy battle, and why.** `BattleManager`, a thin
  `GameMode` (the battle's music, its starter's calls, the battle log's
  start and end, the drawing's entry points): the modes are `GameMode`s
  until phase 5. The rules (`EnemyLogic`, `HitElement`, `Card.use`, the
  bosses' scripts), the cards' turn (`BattleAnimation`) and the parts' state
  (the rows, the deck, the hand, the legend, the screens): decision 3 keeps
  the rules, and their drawing twins are phase 5's. The enemy's hit and the
  end of its attack stay reads (`shouldHit`, `isHitting`: set in the
  enemy's motion's pass, before the update).
* **What the plan had wrong.** "Prepared after parts 3 and 4" put the
  update in the scene's `_process` and the input on `Input`; the decisions
  kept both where they were, and no event moved. It did not know that the
  first ready check of a system starts its ready time (a wait is checked
  only while something waits on it), nor that the exit cleanup hid a boss
  area's leak during play.
* **Parity.** The baseline (`c7bblog`, the 45 battle cases with the log on
  e70834aa) equals `c6after`: 2,621 events, all 4,730 shots. The change's
  45 cases equal the baseline: the same 2,621 events at the same game times
  with the same draws, all 4,730 shots identical; two boss-area cases that
  quit mid-battle leaked at exit (fixed above; clean when run again).
  The final run (`c7after`, every case with `--battle-log`, 446 cases)
  vs. `c6after`: all 11,656 shots identical, the same 2,621 events at the
  same game times with the same draws, the script, error and exit leak
  lines the same in every case (3, 2,421 and 16); the whole logs without
  the `[battle]` lines differ in one case only by a backtrace
  (`battle_panels`' 24 known "GLDeck: discard null" warnings, now from
  `BattleScene._read_buttons`). No event moved in the battle log, so there
  is nothing to group by kind. `c7after` replaces `c6after`. `tools/check.sh`: 521 scripts, 0 failed.
* **Normal runs** (`out/_work/c7_normal.sh`, `--verbose`): A7, B7, A7c, B7c
  (part 6's four): all exit 0 by Escape, no script error, no node leaked; the
  exit leaks are the console-cast cards' (B7c the same 10 objects as B6c;
  A7c 7, A6c 131). Without `--seed` the waits keep their lengths (B7: the
  boss's words 2,514 ms after the party's death, the game over 514 ms after
  them; B6: 2,514 and 515). In A7 and A7c Celis drew the boss's first turn
  and killed it (an unseeded run's turn order), so the script's later waits
  timed out; the first version of B7 and B7c crashed at exit (139), the boss
  area's leak above.
* **Surprises:** Godot copies a process group's list each frame: a node
  added during processing (the open wound's texts) is first processed in the
  next, which put the scene's sleeps after Main's frame. Freeing a node
  inside its own signal is not allowed, so a finished packet leaves after
  its step, as the legacy's did.

**Prepared after part 7.** Step C of the battle is done. Next by the
plan's order: phase 5 (10), whose first prompt (`docs/phase5_prompt.md`)
takes its facts, divides it into parts and does the first, the battle's
drawing (the twins off `g` and the bridge), with three decisions to
confirm first: the order of phase 5 (proposed: the battle first), the
starter's drawing after the battle (proposed: kept in the battle's last
layer through the scene) and the info panels' texture (proposed: kept).
The other modes' step C (decision 3) is open.

**The facts (phase 5's battle part; 2026-12-09, `docs/phase5_prompt.md`).**
From the code and a probe (every GL state change of the 45 battle cases'
battle frames, `out/_p5probe0`):

* **What the twins' `g` calls fed.** 211 `g.` calls in the battle's folders
  (`src/battle` 158, `src/particleSystem` 41, `scenes/battle` 12); the
  cards draw nothing in a battle (`AbstractCard.place_at` is the menu's and
  the stores', the result screen's cards). The modelview (`loadIdentity`,
  `translate`, `rotate`, the zoom, `push`, `pop`) put a quad's corners and
  normal into eye space (`eye_points`, `eye_normal`) and placed the spheres
  and the texts; the colour (`setColor`, `glColor4f`, `setImageColor`) was
  the vertices' and the texts' (drawString's `setColor(color)` after each);
  a bind was the material's texture and left the last corner's texture
  coordinate; the alpha test (the enemy's `GREATER .1` and `0`, the
  weapon's `.5`, the effects' `LEQUAL 1` and `GEQUAL .01`), the blending
  (the effects' additive), the depth test and write and the caps the
  starter left were the material's key (`material_3d`). The texts were
  `BattleLayers`' (part 6); the top layer (the flash's and the dim's
  `Fade`, the screens' `LevelBar`, `MenuText` and `CardView`, the legend's
  `MenuBackground`, the tutorial) was `Graphics.show_ui`'s on UI.
* **What flows from part to part.** The starter's lighting and fog into
  the battle's 3D; the depth write an effect's `beginBlend(true)` turns off
  (`endBlend` leaves it off) into every later quad of the frame; the alpha
  test from the parts before and from the frame before; the colour
  (`initDraw`'s stray quads at the starter's modelview take the frame's
  colour, a particle's last colour, a text's colour reaches the minimap);
  the texture coordinate and the bound texture reach the starter. The
  effects are drawn from the identity modelview; Demolish's spheres'
  `translate` and back from the identity is exact, and the light globals
  end where they began (`glPopAttrib` restores them, only `Graphics` sets
  them).
* **The starter after the battle.** A floor draws the weather's front pass
  (`reserve_scene_slot`), the minimap (`show_node`), then `show_ui`'s nodes
  on UI (the mission, a boss's words, the card's info: draw indices from 0);
  nothing of it is on UI before the battle. A boss area draws no 3D after
  it. The bridge's `Viewport3D` and the battle's SubViewport layer have the
  same settings, so the minimap in a new battle layer after a text is the
  same picture.

**Results of phase 5's battle part** (2026-12-09, `docs/phase5_prompt.md`;
its three decisions confirmed by running it: the battle first, the
starter's drawing after the battle through the battle's scene, the info
texture kept):

* **Built:** `BattleDrawState` (`scenes/battle/`, 466 lines: the state a
  battle's drawing carries from part to part, the transforms as values, the
  quads in eye space, the materials, the 2D placing and the texts) and
  `LegacyMaterials` (`scenes/common/`, 231: the legacy render state's 3D
  shader and the 2D alpha test's materials, moved out of `GLBackend`).
  `BattleLayers` 394 → 531 lines: the canvas first on UI, the top layer
  (`begin_top`, `end_top`, `show_top`), the starter's 3D after the battle
  (`after_slot`, `show_after`). `Graphics.state_for_scene` and
  `state_from_scene` (the boundary).
* **Deleted:** from `Graphics` `scene_slot`, `continue_scene_chunk`,
  `continue_3d_in`, `show_canvas`, `ignore_depth_test`, `material_3d`,
  `eye_points`, `eye_normal`, `place_quad`, `place_gradient`,
  `place_centered_current_2d`, `place_multi_string`,
  `place_multi_centered_text`, `place_value_with_shadow`,
  `show_fade_colour_white`; from `GLBackend` its four battle entry points,
  `OuterChunk`, `Chunk3D.next_slot` and `skip_to`, and the materials; from
  `Utils3D` the four `place_3d*`. `Graphics` 1,929 → 1,776 lines,
  `GLBackend` 833 → 551, `Utils3D` 145 → 87.
* **Changed (legacy):** every twin of the battle takes a `BattleDrawState`
  where it took `g` (the rows, the creatures, the bars, the deck, the hand,
  the legend, the enemy, the attack name, the texts, the effects, the
  screens, the level-up bars); the result screen's cards go through
  `AbstractCard.place_at` with the battle's state; the tutorial over a
  battle is `Tutorial.show_top_page`; `Labyrinth` and `MapRenderer` place
  the weather's front pass and the minimap through the battle when one
  runs. Over `src/` and `scenes/` (49 files): 1,120 lines added, 1,430
  removed, besides the two new files. The battle's folders' `g.` calls: 211
  → 28, none of them a battle's drawing (the boundary 6, a boss area's 3,
  the Church's `LevelUpBar.place_static` 8, the minimap's
  `Hideable.translate` 2, the save points 9).
* **What the battle still takes from the bridge, and why:**
  `state_for_scene` and `state_from_scene` (the starters are twins: the
  dungeons' part); `Graphics`' static text and fade states (every mode's
  texts and fades: the UI part); the fog and light globals the floor's
  drawing sets (the dungeons' part); `GraphicHelp` and `ImageGraphics` for
  the info texture (decision 3: not GL). Nothing of a battle goes through
  `GLBackend`'s chunks, `show_node` or `show_ui`.
* **What the plan had wrong.** The prompt counted every `show_quad` and
  most `show_node` as the bridge's: part 6 had made them `BattleLayers`'.
  The cards draw nothing in a battle (`AbstractCard.place_at` is shared
  with the menu and the stores). Plan 10's "when no mode draws through
  `g`" deletes `Object2D` and `Utils3D` whole: the battle's parts still
  extend `Object2D`/`Hideable` (the slides, the visibility), and `Utils3D`
  has vector helpers the battle uses.
* **Parity** (tolerance 0; 446 cases): the baseline `p5bblog` (the 45
  battle cases with `--battle-log` on 0bf5c9e2) equals `c7after`; the work
  run on those cases had every battle-log event and every shot but one the
  same (the spoils' dim over the legend's icons: the draw order, see
  Surprises; after the fix `battle_spoils` identical). The final run
  (`p5after`, every case with `--battle-log`) has every one of the 11,656
  shots identical to `c7after`, the same 2,621 battle-log events at the same
  game times with the same draws, the same script, error and exit leak lines
  in every case (3, 2,421 and 16) and the same whole logs. `tools/check.sh`:
  523 scripts, 0 failed. The normal runs (`out/_work/p5_normal.sh`, part
  7's four with `--verbose`): exit 0, no script error, no node leaked; the
  game-over runs' error and exit leaks as part 7's; the cast run on a floor
  had none (the console-cast `Demolish`'s cycle is freed at exit when the
  battle still reaches it, which the unseeded run's course decides).
* **Surprises:** a node added to a parent makes Godot set every sibling's
  draw index to its place among the children, deferred to the end of the
  frame's processing: in the first spoils frame the dim's `Fade`, made after
  the legend's icons, was drawn over them (one shot of `battle_spoils`); the
  top layer and the canvas now set their frame's order again before the
  frame is drawn. A GDScript override cannot add a required parameter or
  change the return type (the creatures' `draw` became `draw_at`); a node
  of `show_after` not shown in a frame must be hidden before the frame is
  drawn (a node freed in `frame_pre_draw` is drawn once more).

## 10. Phase 5: remove the emulation

When no mode draws through `g` any more:

* Delete `Graphics.gd`, `GLBackend.gd`, the texture paths of
  `GameTexture`/`ImageHandler`, `Utils3D` and `Object2D`.
* `Main` becomes a plain scene, and Organizer becomes the `Game` autoload.
  *Done in phase 4.3 (9.3):* the Organizer is the autoload `Game`; left for
  phase 5: its `update` and `draw` from its own `_process` (Main calls them
  now), Main's start flags read by it, and `GameCore`'s devices and
  overlays gone with the legacy buttons (step C). Likewise the `Music`
  autoload (phase 4.3's audio part): its `tick` from its own `_process`
  (Main calls it after `Scheduler.process`, as `OggStreamer.tickAll` was),
  once the game clock and the Scheduler are no longer Main's.
* `update(ms)` becomes `_process(delta)`, and the
  `Values.originalFrameStep` workarounds go away.
* `PORTING.md` becomes historical.

**The facts** (2026-12-09, `docs/phase5_prompt.md`; after its battle part,
from the code):

* **What goes through `g`:** 656 `g.` calls in 85 files (842 in 111 before
  the battle's part). The menu 196 (`DeckPage` 43, the tutorials 33,
  `MapPage` 22, `StatusPage` 18, `AbstractPage`, `EquipPage` and
  `StartPage` 15 each, the rest 35), with what it shares (`Deck`,
  `AbstractCard.place_at` and `LabyrinthMap` 9 each, `SaveSlots` 7); the
  dungeons 91 (`Labyrinth` 30, `MapRenderer` 19: the minimap, legacy 3D
  captured; the missions 15, `Node` 11, the inventory 8,
  `LabyrinthRenderer` 4, `Camera` 3), with the weather 10, the save points
  9, a boss area's 3 and its weather (`battleBacks`, dead: the appendix) 8;
  the villages and cutscenes 106 (`Dialog` 58, the dialog family every
  mode shows; `VillageStoryTimeLine` 18, `Village` and `ScrollableTexts` 10 each,
  `Text` 6, the rest 4); the stores 51 (`Church` 21); the riddles 34
  (`CesadurRiddle` 14); the world map and the airship 28; the title and the
  game over 21; the frame 21 (`GameCore` 16: "Paused" and the pad lost;
  `Cheater` 3, `GameMode.draw`'s fade, `Game.draw`); `Graphics`' helpers 22
  (`GraphicHelp` 10 draws into an Image through `ImageGraphics`, not GL:
  decision 3).
* **The bridge's entry points they call:** `show_ui` (30 files: every 2D
  mode's and overlay's nodes, in the frame's 2D order), `show_fade`,
  `canvas_material`, `skip_image`, `place_image` and the other `place_*`
  twins, the text state (`startText`, `text_color`, `text_alpha`,
  `font_bold`, sizes), `show_node` and `begin_capture_3d`/`end_capture_3d`
  (the minimap), `reserve_scene_slot` (a riddle's weather),
  `use_scene_3d` (a floor), `render_state_3d` (the weather, the save
  points, the inventory's objects), `modelview_2d` and `screen_points` (a
  cutscene's zoom).
* **What the modes' scenes place themselves:** a village's tiles, sprites
  and particles (`VillageScene`), a floor's walls, objects, weather and
  save points (`DungeonScene`), the world map (`WorldMapScene`), all of the
  battle (`BattleScene`, `BattleLayers`: plan 9.4, "Results of phase 5's
  battle part"). Every 2D mode's and overlay's nodes (the menu, the stores,
  the riddles, the title, the dialog family, the fades) are placed by the
  bridge (`show_ui`'s order on UI and Transition).
* **The frame** (`Main._process`): the elapsed ms (1000/60 with
  `--fixed-step`; the game clock with `--seed`), AutoPlay, the input poll,
  `Scheduler.process`, `Music.tick`, `Game.update` (repeated while a
  cutscene runs fast), `GLBackend.begin_frame`, `Graphics.beginFrame`,
  `Game.draw` (`GameCore.preDraw`, the mode behind the loading gate, the
  overlays), `end_frame`, `_sync_world`, AutoPlay's shots,
  `Scheduler.processTimers` (with `--seed`). 54 legacy `update`s take ms.
  `Values.originalFrameStep` has one user left (`EffectPacket`: the
  effects' 33 ms steps).
* **What the legacy classes still serve:** `Graphics`, the twins' GL state
  and immediate drawing (every mode but the battle), the bridge's entry
  points, and two static states every mode's texts share, the battle's
  included: the text state (font size and type, text colour, string
  widths, `calcAlignCenter`) and the fade state (`fadeMode`, the fade
  images). `GLBackend`, the legacy 2D's canvas items and 3D chunks,
  `show_ui`'s order, `show_node`, the scene chunk, and the global shader
  parameters of `LegacyMaterials`' 3D shader (fog, lights). `Utils3D`,
  `draw3D` (the minimap, the doors) and vector helpers (`EnemyMotion`).
  `Object2D` and `Hideable`, the base of the battle's parts, `MapRenderer`
  and `Mission`. `GameTexture`, `bind` (legacy drawing) and
  `getGodotTexture` (every node).

**The facts of the dungeon part** (2026-12-11,
`docs/phase5_dungeons_prompt.md`; from the code of c0bd07ba and a probe of
it, `[cov]` prints of `g`'s state at a floor's and a boss area's frame
start, walls' compile, 3D end and frame end over the 285 cases on a floor
or in a boss area: 316,739 frames):

* **The floor's twins and their `g` calls** (657 non-comment `g.` calls
  in 83 files of `src/`, `scenes/` and `proto/` at the start, counted
  as for 10's facts): `Labyrinth` 30 (the frame's state; at the first
  frame `clearColor` and the walls' compile state, `render_state_3d`,
  `getCurrentColor`, `current_normal` and `current_tex_coord`, then the
  state the walls leave set back; `use_scene_3d` and `getModelView` for
  the scene's eye; the battle between `push`/`pop`;
  `reserve_scene_slot` for the weather over a riddle; the 2D);
  `LabyrinthRenderer` 4 (the fog, two lights, an unused third, the
  material: `Graphics`' fog and light state, pushed as `LegacyMaterials`'
  global shader parameters); `Camera` 3 (`lookAt`: a rotation and a
  translation with the shake, read back as the scene's eye); the
  inventory's objects 8 and the save points 9 and the weather 10
  (`render_state_3d` after their blend and alpha-test changes, the bound
  texture, the colour, a texture coordinate as the direction flag); the
  minimap 19 in `MapRenderer` plus `LabyrinthMap.draw2` and
  `Node.drawInSmallMap` (`begin_capture_3d`, `Utils3D.draw3D` and two
  `gluDisk`s captured as triangles each frame into `MinimapPart`s by
  `show_node`); the missions 15 (2D); the boundary in `BattleManager.draw`
  6 (`state_for_scene`, `state_from_scene`).
* **A boss area's:** `BossBattleArea.draw` 3 (the colour, `push`/`pop`
  around the battle's top layer) around the battle, whose boundary is
  `BattleManager.draw`'s. Its weather (`fixWeather`, `drawExtra`,
  `battleBacks.*` 8 calls) never runs: no place has a `particles` entry.
* **What flows from part to part** (the probe):
  * into the battle: the floor's state after its 3D and back weather:
    the alpha test (516/518, ref 0, 0.1 or 0.01: the weather's or a save
    point's last), the fog on floors with fog (3,679 of 63,433 battle
    frames), unlit, depth write and culling on;
  * into the floor's 2D (its 3D's end): the minimap arrow's colour
    (1, .85, 0, 1) in every floor frame, its texture and alpha test, the
    depth test and write off, the fog on in 99,707 frames;
  * from the 2D into the next frame's 3D (each frame: 3D end against the
    next start): the colour (white, or a text's fading alpha), the
    texture, the text alpha; the depth test and write and the projection
    come back from the frame's start, the lighting from the floor's last
    `setLightEnabled(true)`. A boss area: the same, with the battle's top
    layer's leftovers;
  * a floor's first frame (327 entries in 278 cases): its walls are
    compiled in the state the mode drawn before left, 10 distinct compile
    states (alpha function 515/516 with ref 1, 0.1, 0.02 or 0; white or
    the previous floor's arrow yellow; the bound texture);
  * so, while the floor's 2D is drawn through `g`, a floor's and a boss
    area's frame start from `g`'s state and their 3D's end goes back to
    it; between the floor and the battle nothing needs `g`.
* **What parts 3 to 6 still need after this part:** of `Graphics` the
  2D twins' state and drawing (the `place_*` twins, `canvas_material`,
  `show_ui`, `show_fade`, the text and fade states, `modelview_2d`,
  `screen_points`), `state_for_scene`/`state_from_scene` at the floor's
  and the boss area's 2D and the battle's top layer, and
  `render_state_3d` inside it; of `GLBackend` the canvas items,
  `show_ui`'s order, `MAX_SURFACE_VERTS` (the floor's batches) and the 3D
  chunks with no 3D user left (part 6); of `Utils3D` `calcDistance` and
  `createVector` (`EnemyMotion`).

**The division** (each part a prompt, its facts first; sizes as in 14):

| Part | What | Size | Decisions |
|---|---|---|---|
| 1 | The battle's drawing (done: plan 9.4, "Results of phase 5's battle part") | L | 2 and 3 of `docs/phase5_prompt.md` |
| 2 | The dungeons' 3D on the battle's pattern (done: "Results of phase 5's dungeon part", below): `Labyrinth`'s floor, the minimap, the inventory's objects, the weather's and the save points' state, a boss area (its weather, `battleBacks.*`, dead code: deleted); the battle takes its state from the floor's, not from `g` | M | the minimap's nodes (the look kept); the battle's boundary; the floor's 2D (the mission, the dialog, a door's tutorial) left to part 3 |
| 3 | The UI's order without the bridge (done: "Results of phase 5's UI part", below): a helper that places a mode's UI and Transition nodes in drawing order (as `BattleLayers`' canvas does), the text and fade states out of `Graphics`, the dialog family, the fades and the overlays (`GameCore`, the mission); a floor's and a boss area's 2D and the battle's top layer on their drawing state, so `state_for_scene` and `state_from_scene` go (`docs/phase5_ui_order_prompt.md`) | M | where the order lives (a helper per mode or one shared); the text state's home; the frames the order's reset changes (12); the drawing state between frames and modes (the dungeon part's facts); `BattleDrawState`'s name |
| 4 | The 2D twins on part 3's pattern: the menu, the stores, the riddles, the title and the game over, the villages' and the cutscenes' 2D (a cutscene's zoom: `modelview_2d`, `screen_points`), the world map and the airship, `GameCore`'s overlays (about 420 calls after part 3; `docs/phase5_2d_twins_prompt.md`) | L (one prompt: the pattern is set; two if one session cannot check it: the menu; the rest) | the modes' `draw(st)` and their own state; the state between modes; a cutscene's zoom |
| 5 | The frame: `Game` and `Music` in their own `_process`, `update(ms)` to `_process(delta)`, `originalFrameStep` | M | the processing order (priorities); the parity runs' fixed step and game clock |
| 6 | The deletion: `Graphics.gd`, `GLBackend.gd`, `Utils3D`, `Object2D`, `GameTexture`'s `bind`; `PORTING.md` historical | S | none |

Parts 2 and 3 need no order between them; 4 after 3; 5 after the last
twin is gone or beside it (it has no picture-free check of its own: the
parity runs keep their fixed step); 6 last.

**Results of phase 5's dungeon part** (2026-12-11,
`docs/phase5_dungeons_prompt.md`; its three decisions confirmed by running
it: the minimap's parts from a drawing state, the battle's boundary, the
floor's 2D left to part 3):

* **Built** (no new file): a floor's and a boss area's 3D carry a
  `BattleDrawState` (`Labyrinth.init_scene_3d`, `show_scene`,
  `show_weather`, `_frame_state`, `_draw_battle`; `BattleManager.init_draw`
  and `draw_with`). `MapRenderer` 86 → 152 lines: `place` builds the
  minimap's batches with the legacy arithmetic (`gluDisk`'s vertices, the
  quads' triangles, same-material batches merged) and `show_map` shows
  them. `DungeonScene` 344 → 396: the nodes after its instances
  (`begin_after`, `after_slot`, `show_after`, `end_after`: the minimap's
  parts, the weather over a riddle). `LegacyMaterials` 231 → 296: the fog
  and light globals (`register_globals`, `set_lighting`, `set_fog`), set by
  `LabyrinthRenderer.set_lighting` at a floor's first frame. `Camera.view`
  (a `Transform3D`).
* **Deleted:** `src/battleBacks/` (4 files, 193 lines) and `BossBattleArea`'s
  weather; from `Graphics` `use_scene_3d`, `reserve_scene_slot`,
  `begin_capture_3d`, `end_capture_3d`, `show_node`, `current_normal`,
  `current_tex_coord`, the light, material and fog calls and state,
  `gluNewQuadric`, `gluDisk`, `clearColor`, `glPushAttrib`, `glPopAttrib`,
  `getModelView`, `setModelView`, `glUseProgram` (1,776 → 1,480 lines);
  from `GLBackend` the scene chunk (`scene_3d`, `SceneChunk`,
  `reserve_slot`), `show_node` and the globals (551 → 396); `Utils3D.draw3D`
  and its helpers (87 → 20); `Hideable.translate`,
  `GameEventListener.set3DNow`, `render_test.gd`'s 3D.
* **Changed:** the inventory's objects, the save points and the weather
  (`place_view`, `place_particles` take the state), `LabyrinthMap.place2`,
  `LabyrinthNode.place_in_small_map`, `Inventory.place_in_map`,
  `DungeonQuads` (records the state's colour, normal and texture
  coordinate). Over `src/`, `scenes/`, `proto/` and `render_test.gd` (46
  files): 670 lines added, 1,275 removed. `g.` calls: 657 in 83 files →
  561 in 66 (counted as above). What the dungeons keep: `Labyrinth` 9 (the
  frame's start state and the 2D), `BossBattleArea` 5, `drawTopLayer`'s 2,
  the missions 15, the menu's map page (`LabyrinthNode.place_in_map` 9,
  `LabyrinthMap.place_map` 7).
* **What the plan had wrong.** Decision 2's "`state_for_scene` and
  `state_from_scene` go" holds between the floor and the battle only: the
  floor's 2D (decision 3, on `g`) leaves colour, texture and alpha test the
  next frame's 3D starts from, and a floor's first frame compiles its walls
  in the state the mode before it left (the facts above). So both stay at a
  floor's and a boss area's frame start and 2D, and at the battle's top
  layer, until part 3. Decision 3's riddle weather slot did not stay
  `reserve_scene_slot`: with the bridge's scene chunk gone, the minimap's
  parts and the slot share the scene's after-slots (`after_slot`); part 4
  has nothing left of it. Part 2's "about 130 calls" was 96 net. 10's "what
  the legacy classes still serve": the fog and light globals are no longer
  the bridge's, and `GLBackend`'s 3D chunks have no user left (part 6).
  `BattleDrawState` is the floors' state too (a rename: part 3's decision).
* **Parity** (tolerance 0): the baseline `p5dbase` (the 285 floor cases
  with `--battle-log` on c0bd07ba) equals `p5after` (8,047 shots, 2,599
  events; the logs the same but one case's audio-device lines); the work
  run `p5dwork` equals it in every shot and event, with the same script,
  error and leak lines. The final run (`p5dafter`, every case with
  `--battle-log`) has every one of the 11,656 shots identical to `p5after`,
  the same 2,621 battle-log events at the same game times with the same
  draws, the same script, error and exit leak lines in every case (3, 2,421
  and 16) and the same whole logs. `tools/check.sh`: 519 scripts, 0
  failed. The normal runs (`out/_work/p5_normal.sh`, `--verbose`): exit 0,
  no script error, no node leaked; the game-over runs' exit leaks as part
  7's (the console-cast cards').

**The facts of the UI part** (2026-12-18, `docs/phase5_ui_order_prompt.md`;
from the code of 47e2f26e and a probe of it over all 446 cases: every
`show_ui` with its layer and index, `GLBackend`'s canvas items and chunks,
the order Godot's reset leaves, and `g`'s state at each switch between a
floor's or boss area's frame and another mode's):

* **The callers.** 41 `show_ui` calls in 27 files: the menu 18 in 11
  files (`AbstractPage` 4, `StartPage` 3, the save slots, the help line),
  the dialog family 5, the stores 5, the title and the game over 3, the
  cutscenes 3 (images, texts, scroll texts), `GameCore` 2, the emotions,
  the mission, the tutorial, the riddles, the world map's name plate;
  `show_fade` 8 calls in 6 files (`GameMode.draw`'s fade, the cutscene's,
  "Paused" and "game pad lost", the stores' and the riddles' dims) and
  the battle's screens on its state. `BattleLayers` placed the battle's
  canvases itself.
* **Nothing is drawn through `GLBackend`'s canvas items or chunks** in any
  case: every 2D twin shows nodes. The 2D twins still call `g` for its
  state (`canvas_material`, `skip_image`, the colour, the text calls).
* **How the order worked:** one counter per frame gave each node (and each
  legacy canvas item) its draw index; a node of a higher layer raised the
  level, so later 2D went to that layer. `BattleLayers` put its canvas
  first on UI (index −1) and its top layer last (`TOP_INDEX`), and set its
  own items' indices again at `frame_pre_draw`; `show_ui` did not.
* **The reset** (plan 12): a frame that added a node to a layer was drawn
  in the nodes' creation order, not the order shown, in 93 frames of 55
  cases where the two differ (a store's or the menu's dialog, background,
  info and title shown before a list made earlier; an emotion bubble
  before the dialog; a riddle's dim before its pieces; a scroll text or
  "Paused" before the fade on Transition). 10 shots show one
  (8 riddles' first, `story_zazonode2/s_013`,
  `menu_deck_edit/md03_flying_1`).
* **The text and fade states' users:** 51 files call `Graphics`' static
  text state (`setFontSize`, `setTextColor`, `text_color`, `font_bold`,
  `getFont`, the widths and alignment) or fade state (`fadeMode`,
  `setFadeImage`, `fadeImage`, `whiteFadeImage`), the battle's included.
* **The floor's 2D and the battle's top layer through `g`:** the mission
  (15 calls), the dialog family (58, shared with every mode), the card
  info, a door's tutorial (the menu's and stores' too: `Tutorial`, `Row`,
  `Icon`), `Labyrinth.draw`'s and `BossBattleArea.draw`'s 2D calls, and
  `state_for_scene`/`state_from_scene` around the battle's top layer.
* **What a mode's own state changes** (decision 4: `g`'s state at a
  switch against the state the mode kept): a floor's frames start from
  what the floor's own last frame left, as before, except at a switch.
  At 268 first floor frames after a load the two are the same. At 204
  returns from the menu and at 48 first frames of a new floor `g` held
  the menu's or the old floor's state (grey, colour, texture, alpha test,
  lighting, fog); at 191 first menu frames after a floor it held the
  floor's (the minimap arrow's yellow and texture, the alpha test, the
  fog); the other switches (floor ↔ world map, cutscene, title, boss area,
  game over: 26) the same kinds. They reach pictures: without a handover
  at a switch, 159 shots of 112 cases differ (results below).

**Results of phase 5's UI part** (2026-12-18,
`docs/phase5_ui_order_prompt.md`; its five decisions confirmed by running
it, decision 4 with a handover at a mode switch):

* **Built:** `UiOrder` (`scenes/ui/UiOrder.gd`, 122 lines): the UI and
  Transition layers' order, nodes pooled per scene, layer and occurrence,
  draw indices in the order shown and set again at `frame_pre_draw`;
  `BattleLayers`' canvas and top layer take their places in it
  (`UiOrder.place`). `TextState` (`scenes/common/TextState.gd`, 129): the
  font size and type, the text colour, the widths and alignment. `Fade`
  28 → 85: the fade mode, image and colour (statics), `Fade.VIEW`. A
  mode's own `DrawState` (`GameMode.draw_state`, a floor's and a boss
  area's; `Graphics.state` is the frame's mode's, `beginFrame`), and
  `DrawState.take` at a switch (`DrawState` 471 → 504 lines). A floor's and a boss area's 2D on it: the
  missions, the dialog family (`Dialog`'s twins on a `DrawState`; the
  other modes pass `g.state`), the card info, the tutorial (one twin for
  the floor, the menu, the stores and the battle: `drawTopLayer(st)`,
  `Row.place_rows`, `Icon.place_icon`), the battle's top layer.
* **Deleted:** `GLBackend.show_ui` and its levels, pool and `clear_frame`,
  `break_3d` (396 → 301 lines); `Graphics.show_ui`, `glClear`, the layer
  constants, the static text and fade state and their calls,
  `state_for_scene`, `state_from_scene`, the projection and matrix-mode
  state, and 46 members nothing called (1,480 → 956 lines);
  `GameEventListener.set2DNow`; `Labyrinth._frame_state`; `Tutorial`'s,
  `Row`'s and `Icon`'s `g` twins. `BattleDrawState` is `DrawState` in
  `scenes/common/` (decision 5).
* **Changed:** 141 files of `src/`, `scenes/`, `main/` and `tools/` (1,060
  lines added, 1,632 removed; and the 2 new files, 251): the `show_ui`
  callers to `UiOrder.show` (41 calls), the text and fade states' callers
  (51 files), the rename. `g.` calls: 562 in 67 files → 421 in 58 (counted
  as here: non-comment `g.` in `src/`, `scenes/`, `proto/`, `main/`).
* **Decision 3 (the order where it is drawn):** no shot changed. The 93
  frames the reset drew in creation order are frames before a shot's
  (a shot shows the frame before the one that asks for it); `UiOrder`
  draws them in the order shown.
* **Decision 4 (a mode's own state):** alone, it changed 159 shots of 112
  cases: the first frame after a switch (back from the menu, a new floor,
  a floor after a cutscene, the title or a load) drew in the mode's own
  last state, not what the mode before left: the minimap's alpha-test
  edges (up to 57/255), a dialog's edge. The legacy GL state was the
  game's, so a switch's first frame shows the state the mode before left:
  `DrawState.take` hands it over at a switch, and every picture is the
  same again.
* **What the plan had wrong.** Decision 4's "not from `g`" holds between a
  mode's frames only: at a switch the new mode takes the old one's state
  (from that state, not from `g`). The prompt's "about 40 `show_ui` calls
  in 30 files" was 41 in 27. Part 4's "about 470 calls" is about 420.
* **Parity** (tolerance 0): the baseline `uibase` (334 loop cases with
  `--battle-log` on 47e2f26e) vs `p5dafter`: every battle event the same;
  54 shots of 7 cases 1/255 apart (one 4/255: GPU snow noise, isolated
  pixels) and the Vulkan version line in every log: the GPU driver changed
  since `p5dafter` (Vulkan 1.4.341 → 1.4.329). The work run `uiw2` (the
  334 cases) had every event of `uibase` and the 159 shots above apart
  (and a script error at exit, fixed); with the handover the 112 cases
  (`uiw3`) equal `uibase` in every shot, event and log line. The final
  run (`uiafter`, every case with `--battle-log`): the same 2,621
  battle-log events at the same game times with the same draws as
  `p5dafter`, the same script, error and exit leak lines in every case (3,
  2,421 and 16), the whole logs the same but the Vulkan line; 11,523 of
  11,656 shots identical, 133 shots of 19 village and cutscene cases with
  GPU particles 1 to 4/255 apart (isolated snowflake pixels: the driver),
  and on the 334 loop cases every one of the 9,240 shots identical to
  `uibase`. `tools/check.sh`: 521 scripts, 0 failed. Only `uiafter` is
  kept (with `a2alog`, `c42after`). Scripts: `out/_work/u_work.sh`
  (`ui_cases.txt`, 334 cases), `u_final.sh`, the probe `u_probe_patch.py`,
  `u_probe_report.py`, `u_probe.sh`.
* **Normal runs** (`--verbose`; `out/_work/p5_normal.sh`, and
  `b_normal/ui_tour.txt`: a cutscene, the menu from the floor it ends on,
  the weapon store through the developer Cheater): exit 0, no script
  error. The game-over runs leak at exit as before (7 objects, 4
  resources). P5Acv's cast cards killed the boss in the party's turn this
  time and it leaked the same 7 and 4; the start commit does too on that
  path (both with `--seed=7`). The tour's Escape from the Cheater leaks
  the suspended floor's scene (178 objects, 77 resources, scene RIDs); the
  start commit leaks 175 and 76 on the same script (pre-existing, dev
  only; the 3 more, 2 `RefCounted` and a script, presumably the floor's
  own `DrawState` and what it holds).

## 11. Testing and tooling

* `tools/check.sh` stays the compile gate.
* Parity: AutoPlay screenshot runs per converted place or mode, legacy vs.
  new (`tools/parity/`).
* Data equivalence: `verify_dungeons.gd`, `verify_world_map.gd`
  (`verify_villages.gd` was removed with the village converter, 6.9).
* Performance: AutoPlay already prints `fps=` with every `log`/`shot`. Track
  it per phase, from normal runs: parity runs are uncapped and fixed-step,
  so their `fps=` values do not measure anything.

## 12. Risks

* **Hybrid ordering.** Scene content sits under all legacy drawing. Anything
  that drew between world layers has to move into the scene in the same
  step, e.g. cutscene images drawn under or between the actors (6.4).
  Emotion bubbles are safe: the original draws them above roofs and
  effects too.
* **Feel changes in step C** (collision, speed). They are kept out of steps
  A and B on purpose.
* **Converter mistakes.** Covered by the data equivalence checks, run for
  every file, not samples.
* **Sort ties.** Equal-y sprites may swap order. The port already has this
  issue (`docs/port_notes/villages.md`).
* **Texture memory.** Stitched backgrounds up to 2820×1442 are fine.
  Use lossless import so the painted art stays crisp.
* **Identity-keyed sprite maps** (`get_instance_id()`) in Village. Views must
  look sprites up through these keys, not keep their own copies.
* **State changed inside `draw()`** (see 2.4). Removing a `draw` without
  moving its side effect into `update` silently breaks logic. Grep every
  `draw` that is removed.
* **Logic timed by effects.** Battle damage waits for particle packets.
  GPU particles cannot report how many particles are left, so those effects
  use CPUParticles or an explicit timer that matches the legacy timing.
  *Relaxed (2026-10-27):* the timer may be off by up to about 100 ms; a
  smooth, frame-rate independent effect matters more than exact waits.
  *Applied (6.12):* not a timer: the legacy system keeps a pool of at most
  64 particles whose counts decide the waits (within about 0.1 s of the
  legacy waits, measured), and the GPU draws the whole effect.
  *Applied (step C's part 5, 9.4):* the packets step on their nodes
  (`EffectPacket`, called where the legacy stepped) and the ready times and
  the coroutines' and the next system's timers are the battle's
  (`BattleEffects`), at the legacy's milliseconds; the waits are still read
  right after the step (the same events, times and draws in the battle log).
* **Battle in the hybrid period** (7.5): depth, fog and the weather front
  pass behave differently until phase 4. *Pilot:* avoided in the labyrinth
  by the 3D bridge (7.5), which only covers the frame's first 3D chunk drawn
  before any 2D. Later 3D chunks are separate SubViewports, composited in
  sRGB.
* **Pixel parity rests on renderer details** (7.7). These had to match
  GLBackend exactly:
  * Godot's transparent sort (depth minus `sorting_offset`, unstable for
    equal depths);
  * the batching;
  * the vertex rounding that decides coplanar z-fights (hinder doors in
    walls).

  A Godot update can change any of them. Step C (real Sprite3D, a moving
  camera) gives up exact parity by design, so it needs a tolerance or
  accepted differences.
* **Exact looks keep emulation bugs.** Decision 2 reproduces GLBackend:
  the glColor on lit vertices and the misplaced sky (7.5) were fixed in the
  rollout in both paths at once, with new goldens (7.8). The specular term
  is still missing (GLBackend never had one). Fix such a bug in GLBackend
  and the dungeon shader together.
* **Order-dependent blending.** Godot orders equal-depth transparent
  surfaces with an unstable sort whose result depends on the whole render
  list, so two paths that draw the same surfaces can blend them in a
  different order: up to 111/255 on the translucent walls of the rollout's
  first step B (7.8). Keep surfaces that blend with each other at distinct
  depths or sorting offsets (the sky is its own instance now), or opaque.
  *Phase 4.4's rollout:* the floor's walls were one instance whose surfaces
  tied (its depth): their order changed with the rest of the list, 1/255
  where two overlap, whenever a change moved other instances (the battle's
  pool, the minimap's nodes: 8.3's 1/255 for certain, likely 7.7's). They are
  drawn as one instance per surface in a fixed order now (9.4); a mesh of
  several surfaces that overlap one another needs the same.
* **Load time.** A floor's scene is a text `.tscn` with a layout of one
  sub-resource per cell, loaded twice per floor entry: about 180 ms on the
  largest floor where the `.map` path took 5 ms (7.8).
* **RefCounted cycles** keep game modes and their scenes alive (the
  Labyrinth until phase 2, the world map until phase 1, the MainMenu still).
  Check that a converted mode is freed when it ends.
* **Texture import:** a texture used on a 3D material gets VRAM-compressed by
  the editor (`detect_3d`). That changes the legacy drawing too, which uses
  the same texture. The converters set `compress_to=0`.
* **`Vector3f` aliasing** in card effects (9.4).
* **UI nodes in the legacy frame** (phase 3). A node on UI or Transition is
  ordered among GLBackend's canvas items by their draw index, and the legacy
  2D after it is moved to its layer; a node of a lower layer shown after one
  of a higher layer in the same frame would be drawn under it (GLBackend
  warns). Godot sets a node's draw index from its tree index when it enters
  the tree or moves; GLBackend sets it again whenever it shows the node, so
  other nodes added to UI or Transition must be shown through
  `Graphics.show_ui` too while legacy drawing remains.
* **Godot's transforms round differently** (phase 3 rollout). A node under a
  Camera2D or a Node2D transform puts a quad's corners a few ulps away from
  the legacy drawing's CPU transform: small textures under a cutscene zoom
  differ by up to 2/255 (the emotion bubbles: they draw the legacy quad).
  Step C, with real cameras, gives this up.
* **History in the 3D bridge** (phase 3 rollout). Drawing the minimap's
  batches with nodes instead of the bridge's pool instances leaves every
  frame that draws it the same, but the pool's instances then render a later
  battle's batches 1/255 apart (8.3). Compare the frames after a change, not
  only those that show it. *Phase 4.4's rollout:* the differing pixels were
  the walls', reordered by Godot's sort (above), not the battle's batches;
  fixed with the walls' order (9.4).
* **A Control's culling rect** (phase 3 rollout). Godot culls a Control by
  its size from its position; text drawn outside that rect (a
  `BaselineLabel` at a baseline off the screen) vanished: check new nodes at
  the screen's edges.
* **Memory during recordings** (phase 4.1). An 8-job recording leaves
  about 3 GB of the 16 GB free; four more windowed runs beside it made
  runs fail at random (a crash in AutoPlay's `get_image`, WebP textures
  that did not decode, both with identical shots once re-recorded). Run
  nothing windowed beside a recording, and check the error lines of every
  log, not only the shots. *4.2's menu:* not even a headless shot compare
  (`diff_shots.gd` over 4,000 shots): it did the same to eight runs. *The
  stores:* the free memory at idle varies with what else runs (7 GB with
  the other programs of that day): an 8-job recording crashed 11 runs in
  `get_image` (exit 139), one more logged WebP decode errors, one failed to
  start. Check the free memory first and record with fewer jobs (5); count
  each log's error lines against the last set. *The mini-games:* 5.5–6 GB
  free at idle; five full recordings with 4 jobs (about 23 minutes for 427
  cases) had no failed run.
* **Disk during recordings** (4.2's stores). A full set is 5.3 GB (7,674
  shots) and `tools/parity/out` had grown to 290 GB of old sets, the disk to
  96%: a task needs four or five full sets at once (baseline, golden, nodes,
  every flag on) besides two project copies. Delete a task's intermediate
  sets once compared, and old sets when they are not needed. *Done
  (2026-11-07): every set older than the stores' node run `st2node` was
  deleted.*
* **Parts of images through AtlasTextures** (4.2's stores). A TextureRect
  with an AtlasTexture of a part of an image (the level bars' ranges) drew
  the image's antialiased edges 1–5/255 apart from the legacy quad (up to
  17 on one pixel), though the quad, the texture coordinates and the colour
  were the same; whole images in TextureRects match to the bit. Draw such
  parts as the legacy quad (`LevelBar`, as `EmotionBubble`). Note too: an
  AtlasTexture whose region has width 0 draws the whole texture. *4.2's
  mini-games:* whole images scaled up (the riddles' at 1.12, 1.2 and 1.7) as
  TextureRects of `place_image`'s rect were 1/255 off on a few pixels (18/255
  on one) in 132 of 348 riddle shots, where images scaled down (the menu's
  cards) and at 1:1 match; drawn as the legacy quad (a `LevelBar` part of
  percent 1) they are exact.
* **Generated scenes edited by hand** (phase 4.1). The editor saved three
  village scenes in 4b74ade3; the converter no longer reproduces them and
  `vil_to_scene.sh --all` overwrites them. Re-convert one place at a time
  and keep hand edits out of generated scenes (or in the data they come
  from). *Since 6.9 the village converter is gone, and since 7.9 and 9.1
  the dungeon and world map converters too: every scene is edited by hand,
  and this risk is gone with them.*
* **Curves that only look like paths** (phase 4.1). A road's `Path2D` curve
  is the road's data: editing it in the editor changes where the player
  walks (`Road.addCoordinates` builds the line from its points), but
  nothing moves along the curve, and bezier handles are ignored until step C.
* **Text at other window sizes** (phase 3). Godot rasterizes a Control's
  text at the window's scale; the legacy text is rasterized at 1024 x 768
  and scaled. `BaselineLabel` keeps the legacy look (`oversampling` 1);
  sharper text in full screen is a look change (13, decision 8).
* **Pooled UI nodes outlive their modes** (phase 4.2). A whole 2D mode's
  parts are UI nodes pooled by GLBackend (ARCHITECTURE section 14): they
  stay, hidden, after the mode is left, with the textures last given (the
  title and the game over: about 7.5 MB). The menu pages and the stores
  would keep a node per page and store; release large textures when hidden
  if that grows.
* **Premises about what is 3D** (phase 4.2). The prompt of 4.2 expected the
  stores' and the menu's cards as 3D chunks; they are 2D images. Check a
  mode's drawing (`set3D`, `glVertex3f`, `drawImage`) before planning its
  chunks.
* **Theme lookups that cannot fail** (phase 4.2's menu). `Theme.has_font_size`
  and a Control's `has_theme_font_size` are true for any type while the
  theme has a default font size, and a label whose type variation the
  theme lacks is drawn at that default (24): the deck page's help line, at
  the size 20 the card info leaves, came out at 24. Look up a type's own
  entries (`Theme.get_font_size_list`, `MenuText.role`); the pilot's
  `MenuList` had the same check (never hit: its sizes had roles).
* **The Java's 32-bit floats** (phase 4.2's mini-games). The port computes
  every `float` in 64 bits. A value the Java steps in a loop until a bound
  (`fade += .1f` until `>= 1`) can take one step more in GDScript (the
  riddle's fade: 11 updates to 1.1 where the Java took 10 to 1.0000001), a
  port bug that changes the picture and the timing. Where the count of
  steps matters, round each step to a 32-bit float (`RiddleGame._toFloat`),
  as its own change with new goldens before a conversion.
* **Shared legacy helpers** (phase 4.2's menu). The menu and the stores call
  the same static helpers (`MenuNode.draw`, `StatusPage.drawTop`,
  `Deck.drawDeck`, `StartPage.drawInfo`, `drawMenuBackgroundStatic`):
  switching inside them would convert the stores' drawing with the menu's,
  untested. Twins go beside them, and the converted mode's call sites
  switch. *Closing phase 4.2 (9.2)* removed them once no caller was left;
  the ones the battles still call stay until phase 4.4 (9.4).
* **Callers that cannot run** (closing phase 4.2). A legacy helper can look
  shared while its only other callers are unreachable (the status and
  bestiary pages, opened only from themselves) or dev-only (the Cheater's
  list): a survey of callers must say which can run, and a dev mode that
  draws through the helper needs a shot before it moves to the twin.
* **A removed flag is silently ignored** (closing phase 4.2).
  `Main.is_legacy` answers only for names the code asks about: a run with a
  removed `--legacy=` name is a normal run and would "pass" a parity check it
  no longer makes. Keep the flag lists in ARCHITECTURE section 7 current.
  *Closing 4.4:* phase 4.4's fifteen names on the battle cases: identical to
  no flag (9.4); no code asks for a flag now.
* **Drawing that never shows** (phase 4.4's pilot). The plan listed the
  clock's "Fleeing" and time bar among a battle's parts: `Clock.draw` has no
  caller (the Java neither). The spoils screen's dropped item needs drop
  data no enemy has, and the party's red screen is a 2D image drawn under
  the 3D projection behind the near plane. Check that a drawing can show
  (a caller, the data, a probe line in some frame) before planning its node
  or its case; dev state (the console's `drop`) can still cover a twin.
  *Closing 4.4:* the red screen is a node anyway, because its state changes
  matter (its `loadIdentity` puts the row's later members at z 0, hidden
  too); the console's `crit` reaches it (`battle_crit`).
* **Overlaps between shots** (phase 4.4's pilot). Which parts overlap is a
  question about frames, not shots: the legend's icons slid out over the
  spoils screen only in the frames after the console's `kill`, and no shot
  showed it until a case shot those frames. Print the probe per frame and
  look for coincidences over all frames.
* **Batches that merge only in some states** (phase 4.4's rollout, part 2).
  Consecutive triangles of one material are one legacy batch, so whether two
  quads share a batch can depend on what is drawn between them: the enemy
  row's gradient merged into the character row's only in the frames an
  attack on all hid every party member. A node per quad would still draw the
  same pixels there (distinct sorting offsets), but the mapping "a node per
  batch" needs the merge kept (`Graphics.batch_mark`); probe the merges per
  frame over every case before planning a part's nodes. *Part 3 (the
  deck):* merges across objects of one part (a card's balls, the hand's
  slots, weapon slots of one image) and, depending on the state, across two
  cards (their backs when the second is gray and both turn: a gray card
  draws its back first). One shared helper keeps every merge
  (`Utils3D.show_quad`); the twins need not know their neighbours. *Part 5
  (the effects):* a merge also stops at `MAX_SURFACE_VERTS` (60,000
  vertices): Demolish's spheres (15,000 each) share a batch three at a time,
  and the helper for triangles (`Utils3D.show_triangles`) keeps the limit.
* **A UI node lifts what follows it** (phase 4.4's rollout, part 4). A node
  of `show_ui` among 3D chunks raises the frame's level, so every later
  chunk is composited on the UI layer, not only the node's own drawing. It
  drew the same pixels (the battle's texts: the effects, the weather and the
  minimap after them), but a later step that gives the layers different
  transforms or post-processing would change all of it at once; check one
  node first (one flag per text) and grep for readers of the levels.
* **Global state read at render time** (phase 4.4's rollout, part 4).
  GLBackend's lights and material are global shader parameters, read when
  the frame renders: a drawing that sets them and pops them back before the
  frame ends (Demolish's spheres) is lit by the popped state, not by its own.
  A node with GLBackend's material keeps that; a node with its own uniforms
  (or `Battle.tscn` with Godot lights) changes the look (decision 2).
  *Part 5:* the spheres' nodes keep it (identical frames): white discs on
  Berca's floor, near-black ones in Serphia's area (no light enabled when its
  frames end); light 2 never lights anything.
* **Pending callbacks at quit** (phase 4.4's rollout, part 5). A lambda left
  in the static `Scheduler._tasks` when the game quits (the party members'
  150 ms hide after an enemy's hit, `TimeHideable.hideFor`) makes Godot
  segfault at exit, after every frame was drawn (a script that quit in the
  frame Salmonman's turn ended: 7 of 7 runs; 0 of 3 with the tasks cleared
  first). A case or a frame-rate script that quits during a battle's enemy
  turn can crash at random (part 4's one crash in 13 runs). *Fixed in the
  closing of 4.4 (9.4):* `Main._exit_tree` clears the Scheduler's tasks and
  deterministic timers first (`Scheduler.clear`); the same run exits 0 (7
  of 7 headless, 3 of 3 windowed, with the same frames), and so does every
  case since. Keep checking every run's exit code.
* **Plan facts about the frame go stale** (phase 4.4's rollout, part 4). The
  plan had the GPU weather's front pass over a battle's texts; since P2 it is
  in the floor's world under the battle whenever battle text came first (its
  slot falls in a SubViewport). Probe what a frame draws before a decision
  rests on it (`Battle.tscn` under the rig, the texts' order).
* **Parity cannot see what no case does** (phase 4.3). The plan expected the
  menu and store cases to check the key repeat; AutoPlay's device pressed
  once, so no case ever repeated, and the 120 ms taps of the menu, store and
  riddle cases never could. A behaviour only a person's input reaches (a
  held key's repeat, a pad that drops out) needs a normal run, a probe of
  what the cases do, or a headless check of the code (the pad's layout
  through injected joypad events: `Input` keeps their state per device).
* **Input arrives a frame late** (phase 4.3). `Input.parse_input_event`
  buffers the event; Godot hands it over in the next frame's event
  processing, before `_process`, unless `Input.flush_buffered_events()` runs.
  AutoPlay flushes its buttons (they land in the frame of the command, as the
  direct presses did); its `key` events stay a frame later, as a real key's.
  A shot's readback stalls its frame (about 250 ms in a normal run): a key
  sent right after a shot arrives that much later in wall time.
* **The devices' OR** (phase 4.3). The legacy buttons are one `GameAction`
  per device, read through an OR whose `isReleased()` is true unless every
  device holds the button: with AutoPlay (its device and the keyboard) it is
  always true, so AutoPlay runs stop and restart a walking village player or
  airship every update where keyboard play does not. Godot's action state
  merges every device: a step C that reads `Input` changes that (with no
  visible effect today: only pictures the move sets back), and AutoPlay's
  buttons then repeat like a held key if the new code repeats; re-record the
  32 cases the probe lists (9.3) or keep AutoPlay's presses repeat-free.
* **Tools compiled before the autoloads** (phase 4.3's `Game` autoload).
  A `--script` run compiles its script, and every script that script names,
  before Godot registers the autoloads' names; the legacy classes lead to
  the ones that name `Game` (even `Values` does), so ten tools failed with
  "Identifier not found: Game" (the art tools, the previews,
  `particles_to_scenes`, the village remake tools). Doing the work in
  `_initialize()` instead of `_init()` is not enough. The fix (9.3, chosen
  by the user): a tool that names a game class is a launcher that loads its
  `<tool>_job.gd` in `_initialize()` (ARCHITECTURE section 17, "Tools").
  Every `--script` run now loads the game's scripts (the autoload): about
  2.4 s instead of 0.25 s to start. A second autoload (audio) adds to both.
  *The audio part:* `Music` names only legacy classes that `Game` already
  leads to; the tools, launchers since, needed nothing.
* **Audio runs in wall-clock time** (phase 4.3's audio part). Godot mixes in
  its own thread at the device's pace, the Dummy driver's
  (`--audio-driver Dummy`, no device) too: a player's position, an intro's
  end (the old `finished`) and what the audio server still holds when a run
  quits are wall-clock facts in a seeded, uncapped run. With the music on,
  a case leaks the playbacks still held at its quit in some runs and not in
  others (2 of 4 repeats of one case; `--verbose`: the music's
  `AudioStreamPlaybackOggVorbis`, the sounds' `AudioStreamPlaybackWAV`,
  their streams; 428 leak lines in 214 of 446 cases against 16 with
  `--mute`). Compare the calls (the audio log, on the game clock), and leak
  lines only between `--mute` sets; what is heard needs Movie Maker
  (`--write-movie`, which mixes each frame's audio in step with it) or a
  person.
* **Stream joins are not what the class names promise** (phase 4.3's audio
  part). An `AudioStreamInteractive` clip's auto advance starts the next
  clip up to a mix chunk early (13 ms of intro and loop at once, measured);
  an `AudioStreamPlaylist` joins exactly but ends its last stream after that
  stream's length even when the stream loops (silence after one pass of
  the loop part). A transition from the clip's end, queued with
  `switch_to_clip` right after `play`, joins within about 2 ms, also after a
  paused start. Measure a join (Movie Maker's WAV against each part alone,
  `out/_work/probe_gapless.gd`, `gapless2.py`) before relying on it.
* **A load keeps the game before it** (phase 4.3's saves part). `Load`
  resets the party and the Database, not the equipment bank's shared
  objects (their equipped flags), the bestiary or the last visited floor:
  a second game loaded in the same session inherits them (a backpack piece
  the first game wore is lost at the next save; 9.3, triage S1 to S3; the
  Java's too). A tool that loads several saves must run one process per
  file (`tools/saves/roundtrip.sh` does), and a step C that rebuilds the
  party or the equipment should start from a clean state per load.
* **Text data drops what it cannot use** (phase 4.3's saves part). The
  legacy readers ignore an unknown line kind, cap a deck at its size
  (`Deck.insert`) and assert, then go on, for a missing equipment or node:
  a typo in a hand-edited save (or `.bank`, `.char`, `.seq`) loses that
  line without a word in a release build. Run the round trip
  (`tools/saves/roundtrip.sh <out> <file>`) on an edited save; its report
  lists every line the game dropped or changed.
* **Where a node moves in the frame** (step C of the battle, part 1). A
  node's `_process` runs before Main's frame (`process_priority` −1) or
  after its draw; the legacy battle steps its motion at the start of its
  update (the slides, the texts' life), within it after the frame's logic
  (the card effects' packets), at its end (the cards' moves and turns,
  `updatePos`) or in its draw (the slots' flips, the attack name's slide).
  A node takes the first kind exactly; the others a frame late whenever the
  logic starts the motion in that frame. Commands that run before
  `Game.update` (the developer console, AutoPlay's `console` lines) start
  even the first kind a frame late (part 1: 71 shots of 8 battle cases, all
  in the frames after a `console cast` or `kill`), and a
  `Scheduler.waitUntil` on a node sees its state a frame early. Decide per
  part whether the frame matters (does logic wait on it, does a shot catch
  it) before choosing `_process`, a Tween (the engine's delta, not the game
  clock) or a point in Main's frame. *Found in part 2 (the facts for part
  3):* a step between the battle's logic and its buttons (the cards'
  `updatePos`, after `Battle.update`'s modes and before
  `BattleManager.update`'s buttons) has no point in Main's frame at all:
  first in the frame is late for what the logic starts, after
  `Game.update` early for what the buttons start (a probe of the 45 battle
  cases: 82 or 74 shots); only the legacy caller stepping the node there is
  exact. *Settled in parts 3 and 4 (9.4):* the legacy calls such a node's
  step where its own was (option C: the cards, the slots, the attack name,
  the slice), and a `Scheduler.sleep` becomes a node's timer counted first
  in the next frame (the enemy's coroutines at −2, before the slides an
  attack frame shows and hides): the same frames, ARCHITECTURE 15, "Timers
  in a node". *Part 7:* the battle's logic stays in `Game.update` (the
  starter's update), and the battle's own sleeps count after Main's frame
  (`process_priority` 1), where `processTimers` woke them: a node added
  during a frame's processing (the open wound's texts) is first processed
  in the next frame, as Godot copies a process group's list each frame.
* **A mode's state in its scene at quit** (step C of the battle, part 7).
  When the game quits, everything under Main has left the tree before
  `Main._exit_tree` runs, so its check for "the scenes not in the tree"
  frees the shown scene too, before `ExitCleanup` walks the tree. While a
  mode's state was its `RefCounted`s (reached through `Game`) that was
  harmless; once a node holds it (the battle's parts, `BattleScene`), its
  cycles went unreached and leaked (two boss-area cases that quit
  mid-battle: Menthu's boss, 405 objects; a cast card, 7). *Fixed:* Main
  keeps what the freed scenes' nodes held for the cleanup
  (`ExitCleanup.held_by`). The cleanup had also hidden a leak during play:
  a boss area and its battle refer to each other (`BattleManager.starter`),
  so both stayed after the battle with the battle's scene, an orphan node,
  which the cleanup freed only because a static (`EnemyLogic.battle`) held
  the legacy `Battle`; with that static on the scene, the orphan's
  SubViewports outlived the renderer and the game-over normal runs crashed
  at exit (139). *Fixed* as the labyrinth's cycle (`BossBattleArea.finishOff`
  drops the reference back). A mode whose state moves into nodes: check
  that its scene is freed when the mode is left (an orphan's 3D crashes
  the exit), and the exit leak lines of the cases that quit in it.
* **Nodes that outlive their battle** (step C of the battle, part 1). A
  node kept by a legacy object (a `RefCounted`) is not freed with it unless
  the object frees it, and in a normal run with the music on the game's
  objects (the party, their decks) still leak at exit (pre-existing reference
  cycles): the pilot's first version, where a deck kept its slide from
  battle to battle, leaked those nodes with them (6 a normal run). A
  battle's node exists only while the battle's scene runs it and hands its
  state back to its legacy part when it goes; objects that ExitCleanup has
  emptied at exit take nothing back.
* **A new child resets its siblings' draw order** (phase 5's battle part).
  When a node is added to a parent, Godot sets every child's draw index to
  its place among the children, deferred to the end of the frame's
  processing, after the code that set the frame's order. Pooled nodes made
  mid-mode in another order than they are drawn are then drawn in the order
  they were made for one frame (the battle's spoils dim over the legend's
  icons, one shot). `BattleLayers` sets its order again before the frame is
  drawn (`frame_pre_draw`). The bridge's `show_ui` had the same reset on
  the UI and Transition layers (93 frames of 55 cases); since phase 5's UI
  part `UiOrder` sets their order again the same way (no shot changed: 10,
  "Results of phase 5's UI part").
* **A switch's first frame draws in the state the mode before left**
  (phase 5's UI part). The legacy GL state was the game's: the minimap's
  alpha-test edges after the menu, a new floor's walls' compile and a
  dialog's edge in a switch's first frame depend on what the mode before
  left (159 shots of 112 cases). A mode's own `DrawState` therefore takes
  the previous one's at a switch (`DrawState.take`); dropping that
  handover is a look change (decision 8).

## 13. Open decisions

1. **Village variants:** inherited scene per `.vil` (recommended: maps 1:1 to
   today's file choice) vs. one scene per place with per-node status filters
   (fewer files, harder to see a single variant). *Decided (phase 1
   rollout):* one inherited scene per `.vil` variant on a shared base
   scene, as in the pilot. *Not applied to the world map (4.1):* one scene
   per `.map` file; its night is a layer shown when the map loads at night
   (9.1).
2. **Dungeon lighting:** exact fixed-function look (shader) vs. Godot lights
   (more modern, slightly different). *Applied for the pilot (phase 2):*
   the exact look: GLBackend's spatial shader as a ShaderMaterial with the
   style's values. It also kept the emulation's glColor bug (7.5); *the
   rollout applied it to every floor and fixed that bug and the misplaced
   sky in both paths (7.8).* The Godot-lights variant was not tried.
   *Phase 4.4's rollout:* the walls' surfaces are drawn in a fixed order
   (one instance each; 9.4, decided by the user): where two overlap the
   pixels no longer change with the rest of the frame (1/255). *Part 5:*
   Demolish's spheres keep GLBackend's look, lit by the light state the
   frame ends with (flat white or near-black discs, 9.4); the original's
   dark purple spheres with a white highlight (light 2 above the camera, a
   diffuse (.2, 0, .2) and specular 1 material, shininess 100) need that
   light, the material and a specular term in the shader (or a `SphereMesh`
   with a Godot light): a look change, with decision 8. *Step C's part 6
   (confirmed in its prompt):* the look kept, each sphere's mesh built once
   (`SphereView`, 9.4) instead of 15,000 vertices a frame in GDScript.
   *Phase 5's battle part:* the look kept without the bridge: the battle's
   3D takes `LegacyMaterials`' shader (GLBackend's, moved) keyed by the
   battle's drawing state, the starter's lighting and fog included (9.4).
   *Phase 5's dungeon part (2026-12-11, confirmed by running its prompt):*
   the look kept without the bridge: the floor's lights, material and fog
   are `LegacyMaterials`' global shader parameters, set by a floor's first
   frame (`LabyrinthRenderer.set_lighting`), and the floor's objects,
   weather, save points and minimap take that shader keyed by the floor's
   drawing state (10, "Results of phase 5's dungeon part").
3. **Step C timing:** accept changes in movement and collision feel (and fix
   the speed TODOs) right after step B, or only after every mode is on
   scenes. *Since the closing of phase 4.4 (2026-11-22) every mode is through
   step B and closed:* the choice left is which step C comes first and
   whether phase 4.3's input wrapper comes before it (9.4, "Prepared after
   the closing"). *Phase 4.3's input wrapper is done (9.3, 2026-11-22):* step
   C can read the InputMap's actions; the legacy `gameActions[…]` stay for
   the modes still legacy. *The `Game` autoload is done (9.3, 2026-11-25):*
   a step C switches modes through `Game`; the rules inside `GameMode` (the
   fade's `done` set in the draw, the music) move with it. *Phase 4.3 is
   done (9.3, 2026-12-02):* "Prepared after the saves part" proposes
   answers to 3, 6 and 8 for step C of the battle
   (`docs/phase4_4_stepc_prompt.md`, to change before running it).
   *Decided (2026-12-03, by the user, in that prompt):* step C now, the
   battle first; its part 1 is done (9.4, "Step C of the battle").
   *Step C of the battle is done (parts 1 to 7, 2026-12-07; 9.4, "Results
   of step C's part 7"):* its motion, timers, placement and logic are its
   scene's; the battle's update stays inside `Game.update`, the buttons on
   phase 4.3's wrapper. The other modes' step C is still open (their motion
   on nodes); phase 5 next ("Prepared after part 7").
4. **Resolution:** keep the 1024×768, 4:3 virtual screen (recommended for
   now; menus, battle and dungeons assume it). Scenes make widescreen
   villages possible later.
5. **Text formats:** delete them after conversion (recommended) or keep them
   as an export format. *Decided (2026-11-06):* delete them. The `.vil` and
   `.map` files are deleted with the closings of phases 1, 2 and 4.1 (6.9,
   7.9, 9.1; the git history has them). The text formats that were not
   converted (`.char`, `.seq`, `.bank`, `.help`, `.tut`,
   `particleSystems.info`, `.trig`, saves) stay the data.
   *Phase 4.3's `Game` autoload:* main.bank stays the data; its registry
   (`PlaceRegistry`) reads it at start through the legacy tokenizer, with
   the run-time changes as an overlay (9.3): no generated resource.
   *Phase 4.3's saves part (decided by the user):* the saves stay text too,
   with a written schema (`docs/SAVES.md`), a version line and a round-trip
   check (`tools/saves/`); no JSON or Resource reader (9.3).
6. **Time base** (2.5): when motion moves to nodes, which speed is the
   target?
   * The original's feel: about 30 updates/s, expressed as per-second
     rates. Recommended; `TODO.md` already asks for several speed changes,
     and those are easier to tune from a correct baseline.
   * Today's port speed: about 2× for the per-update systems.

   Step B views that only mirror legacy positions do not need this
   decision. Particles (phase 1) and Tweens do. The phase 2 pilot showed
   the labyrinth weather's frame rate depends on it: the GDScript
   simulation, not the drawing, holds the rainy floors at ≈30 FPS (7.5).

   *Decided for particles (2026-10-27):* today's speeds, updated every
   frame with the frame's delta (smooth at any frame rate, in line with the
   rest of the game). The speeds: the village and cutscene systems and the
   card effects as they look at the original's 30 steps/s
   (`Values.originalFrameStep`, commit 6dad0c75, which made them feel
   right); the dungeon weather and the save points as they look at 60 FPS
   (one step per frame; they never had that correction). Every per-step law
   becomes a per-second rate at its system's step rate; the 30 Hz steps stay
   only in the `--legacy` paths. A battle may wait up to about 100 ms more
   or less than today for an effect (12). Other motion (2.5's list without
   the particles) is still open.
   *Applied (particles phase, 6.10):* the village and cutscene systems run
   their laws at 30 steps a second as per-second rates, every frame, for
   the game time the legacy system is updated for.
   *Applied (6.12):* the dungeon weather and the save points run their laws
   at 60 steps a second as per-second rates, every frame the legacy system
   is updated in; the card and enemy effects at 30 steps a second, every
   frame, for the game time their packet runs; the waits within about 0.1 s.
   *Not needed for 4.1 (9.1):* the world map's walk and the airship's flight
   stay legacy (per `J.currentTimeMillis()` step and per update); their
   views mirror the positions. *Not needed for 4.2's pilot (9.2):* the
   title's logo (.005 per update) and the mode fades (per drawn frame) stay
   legacy; the nodes mirror them. A Tween for them is step C. *Not needed
   for the menu (9.2):* the flying cards (`DeckPage.Animator`, 2 px per ms)
   and the saving box's dots (`Scheduler` timers) stay legacy; the nodes
   mirror them. *Not needed for the stores (9.2):* the Church's blessing
   swing (`Church.update`: per update, its speed × .95), its saving dots
   (`Scheduler.sleep`), the markers' moves (per update while held) and the
   Inn's seven seconds after a rest stay legacy; the nodes mirror them.
   *Not needed for the mini-games (9.2):* the riddle's fade (.1 up and .12
   down per update, now in 32-bit steps as the Java's) stays legacy; the
   nodes mirror it. A Tween for it is step C. *Not needed for 4.4's pilot
   (9.4):* the spoils screen's steps (a `Scheduler` tick every 700 ms), its
   bars' counting (per update), the legend's slide (0.1 per update) and the
   enemy's 200 ms hide stay legacy; the nodes mirror them. *Nor for the
   rollout's enemy:* its frame, shake, rise, colour and slice stay legacy
   (coroutines, the slice's per-draw steps in the twin); its node mirrors
   them each frame. *Nor for the info panels (part 2):* the rows' slide (0.1
   per update), the bars' percent (updated in the draw) and the hide timers
   stay legacy; the nodes mirror them each frame. *Nor for the deck and the
   hand (part 3):* the slides (0.1 per update), the cards' moves and turns
   (`updatePos`, per update), the slots' flips (stepped in their draw) stay
   legacy; the nodes mirror them each frame. The plan's "Tweens for flip and
   move" are step C. *Nor for the texts (part 4) and the effects that are
   not particles (part 5):* the attack name's slide (per draw), the texts'
   life (per update), the image and slow systems' coroutines (`Scheduler`
   game time) and the clock's hands (per 30 Hz step) stay legacy; the nodes
   mirror them each frame. *Decided for the input (phase 4.3, 2026-11-22):*
   a held key repeats as `GameAction` says, 480 ms and then every 90 ms on
   the game clock (checked every frame: 483 ms and 100 ms at 60 FPS), no
   longer at the OS's echo events; the pad keeps its 40 ms poll.
   *Decided for the music (phase 4.3's audio part, 2026-11-28):* the fades
   every frame on the game clock along the original's law, the volume and
   the end on the old 100 ms steps (the waits for a fade down unchanged);
   not Tweens (they run on the engine's delta, not the game clock).
   *Decided for the battle's motion (step C, 2026-12-03, by the user):*
   today's speed as per-second rates (a step of 0.1 an update is 6 a
   second), every frame in the node's `_process` on the game clock
   (`Main.frame_seconds`), so that the AutoPlay scripts reach the same
   states at the same times and the battle log compares exactly; the
   original's speed (about half for the per-update motion) is a tuning
   ticket after step C, compared with the battle log. *Applied (part 1,
   9.4):* the slides. *Applied (parts 2 to 4):* the texts' life; the
   cards' moves and turns, the slots' flips, the attack name and the slice
   stepped where the legacy stepped them (option C); the enemy's attack
   frames, shake, rise and colour and the spoils' ticks on the nodes'
   game-clock timers at the legacy's milliseconds. *Applied (part 5):* the
   effects' 30 Hz steps on their packets' nodes where the legacy stepped
   them (option C), the image and slow systems' coroutines, the cards'
   sound delays, the next system and the ready times on the battle's
   effects node at the legacy's milliseconds. *Applied (part 7):* the
   battle's own waits (the open wound's sleeps, a game over's and a boss's
   words' delays) on its scene's timers at the legacy's milliseconds; the
   effects' waits as `EffectPacket` signals emitted in its step. Step C of
   the battle is done.
   *The tolerance (decided 2026-12-05, by the user; docs/PHASE_PROMPTS.md):*
   the game must play the same, motion only has to look the same. What the
   logic waits on (a wait a mode reads, a timer that sets a mode, a random
   draw) keeps the same game times and order, on the game clock at the
   legacy's milliseconds; what only the draw reads takes plain per-second
   rates at today's speed, clamped at its target, and a frame early or late
   or a rounding off is fine (no contortions for the legacy's float bits).
   The logic's log may be a frame or two off (`--tolerance=34`) with the
   reason given by kind; parity differences are grouped by kind, and one a
   player could notice is a bug.
7. **Village top layer** (from the pilot, 6.7): *decided (phase 1
   rollout):* roofs and treetops are always drawn (6.1, the pilot's
   default). The legacy rule draws a piece only where a sprite overlaps it,
   and the PNG pieces differ from the JPEG background under them, so the
   villages look slightly different where no sprite is near a roof or
   treetop. `--legacy=village_top_layer` kept the legacy rule for parity
   runs until phase 1 closed (6.9).
8. **UI look** (from the phase 3 pilot, 8.1): the `TODO.md` UI items
   (replace the papyrus font, a vertical Yes/No, the papers that look "not
   in world", text running out of the paper) and sharper text in full screen
   (`BaselineLabel.oversampling` 0) change the look; the pilot kept the
   legacy look so that parity holds. Each is a theme or scene edit now.
   Open (the rollout kept the legacy look too, and so did phase 4.1, 4.2's
   pilot, the menu, the stores, the mini-games and 4.4's pilot and its
   rollout's five parts: the info texture is still the legacy Image,
   the cards and slots the legacy quads, the battle's texts the legacy
   fonts, sizes, points and order among the 3D chunks, Demolish's spheres
   GLBackend's flat discs: decision 2). *Found in 4.4's
   part 4:* the order of the battle's texts and 3D (a `Battle.tscn` under
   the rig draws all of its 3D under every text; today the hand, the
   effects and the minimap are drawn over the texts before them) and the
   weather's front pass over a battle (under it since P2, 9.4) belong to
   this decision. *Phase 4.3's audio part:* the Music and SFX buses exist;
   volume options are a new menu page of this decision (each a bus's
   volume; `HelpPage`'s two entries never did anything).
   *Decided for step C of the battle (2026-12-03, by the user):* the legacy
   look kept (the info texture, the cards, the texts, the order of the
   battle's texts and 3D, Demolish's spheres as now); each look change is
   its own decision later. *Applied in step C's part 6 (confirmed in its
   prompt):* the order kept, the battle's scene owning its layers
   (`BattleLayers`: the floor's world first, then SubViewports of its own
   between the texts, as the bridge's chunks were; 9.4), and the weather's
   front pass kept under the battle. A `Battle.tscn` under the rig (all of
   its 3D under every text, one camera) stays a look change of its own.
   *Applied in phase 5's battle part (2026-12-09, confirmed by running its
   prompt):* the order and the look kept without the bridge; the starter's
   3D after the battle (the weather's front pass, the minimap) goes on in
   the battle's last layer through the battle's scene, and the top layer is
   the scene's canvas last on UI (9.4, "Results of phase 5's battle part").
   The info texture stays the legacy Image (`GraphicHelp`: not GL).
   *Applied in phase 5's dungeon part (2026-12-11, confirmed by running its
   prompt):* the minimap's look kept, its parts built from the floor's
   drawing state (the same batches, no capture); the starter's 3D after the
   battle as the battle part left it; the floor's 2D (the mission, the
   dialog and card info, a door's tutorial) on `g` and `show_ui` until the
   UI part (10, part 3). *Applied in phase 5's UI part (2026-12-18,
   confirmed by running its prompt):* the order and the look kept: the UI
   and Transition nodes in the order shown (`UiOrder`; the frames Godot's
   reset drew in creation order are drawn in the order shown, no shot
   changed), a switch's first frame in the state the mode before left
   (12, "A switch's first frame"); the floor's 2D on its drawing state
   (10, "Results of phase 5's UI part").

## 14. Suggested order and size

Sizes are relative: S ≈ a focused session, XL ≈ many sessions.

| # | Phase | Size | Depends on | Unlocks |
|---|---|---|---|---|
| 0 | Groundwork: bridge, parity tool, `ARCHITECTURE.md` | S | — | everything |
| 1 | Villages + cutscenes + village particles + SpriteFrames. *Done and closed (6.9).* | L | 0; decisions 1, 6 | editable villages |
| 2 | Dungeons + weather + minimap. *Done and closed (7.9); the minimap stayed the 3D bridge's (8.4) until closing 4.4 made its node the default (9.4).* | L | 0; decision 2 (the weather: 6) | editable dungeons; FPS fix (with decision 6) |
| P | Village and cutscene particles on the GPU (6.4; `docs/particles_prompt.md`). *Done (6.10); closed with phase 1 (6.9).* | M | 1; decision 6 (decided for particles) | Dellna's snow back on; Home of the Gods and Dellna at 60 FPS |
| P2 | Dungeon weather, save points and the card and enemy effects that are particles, on the GPU (6.11). *Done (6.12); the dungeon part closed with phase 2 (7.9), the battle effects' legacy path stays until 4.4.* | M | 2, P | rainy and snowy floors at 60 FPS; battles without the effects' stalls (Wind 3 at 7 FPS, the Flame's 10 s) |
| 3 | Theme, Dialog, signs, emotions, fades, HUD. *Done through step B: the pilot (8.1: the Theme, the dialog family, the fade) and the rollout (8.3: emotions, mission display, pause overlays, cutscene images and texts, tutorials; the minimap stayed the 3D bridge's until closing 4.4); closed (8.4).* | M | 1 (or 2) | most of the remaining `draw(g)` |
| 4.1 | World map + airship. *Done through step B (9.1): the scenes, the name plate, legacy vs. scene identical; closed (9.1).* | M | 1 (converter), 3 | — |
| 4.2 | Title, game over, mini-games, stores, menu. *Done through step B (9.2: the pilot, the menu, the stores and the mini-games, one session each) and closed (9.2, "Closing phase 4.2").* | L | 3 | — |
| 4.3 | Input, audio, saves, `Game` autoload. *Prepared (9.3). Part 1, the input wrapper, done and closed (9.3, "Results of the input wrapper": the InputMap's actions, the devices fed from them, AutoPlay through `Input.parse_input_event`; `--legacy=input` and the old layouts removed). Part 2, the `Game` autoload, done (9.3, "Results of the Game autoload": the Organizer's state and rules in the autoload `Game`, main.bank's places in `PlaceRegistry`, the 49 calls through it; `Organizer.gd` and `GameModeQueue.gd` deleted). Part 3, audio, done (9.3, "Results of the audio part": the autoload `Music` and `MusicTrack`, the gapless intro to loop, the fades every frame on the original's steps, the Music and SFX buses, the audio log; `OggStreamer.gd` deleted). Part 4, saves, done (9.3, "Results of the saves part": the text kept with a schema, `docs/SAVES.md`, a version line and a round-trip check, `tools/saves/`; `Save.crypt` deleted): phase 4.3 is done; "Prepared after the saves part" recommends step C of the battle next.* | M | any time after 0; the autoload is best after 4.2 | 5; step C (the input wrapper) |
| 4.4 | Battle, cards, effects. *The pilot, the battle's 2D top layer, done through step B (9.4: the result and spoils screens, the level-up bars, an enemy's red flash, the legend's icons); the rollout, the battle's 3D: part 1, the enemy, done through step B (9.4: `EnemyView` in its chunk's slot; the floor's walls drawn in a fixed order); part 2, the info panels, done through step B (9.4: a `PanelQuad` per legacy batch in its slot); part 3, the deck, the hand and the legend's gradient, done through step B (9.4: `PanelQuad`s in their slots, the merges through `Utils3D.show_quad`); part 4, the texts among the chunks with the attack's background and the enemy's card, done through step B (9.4: UI nodes in the frame's 2D order, `ShadowText`, `MenuText` and `AttackTexts`; `PanelQuad`s); part 5, the card effects that are not particles, done through step B (9.4: `PanelQuad`s in their slots, the spheres' triangles captured and merged as before); closed (9.4, "Results of the closing": the exit-crash fix, the minimap's node as the default, the party's red screen as a node, the fifteen flags and their legacy drawing removed). Step C of the battle (decided 2026-12-03: decisions 3, 6 and 8): part 1 done (9.4, "Results of step C's part 1": the facts, the target layout and the order of the parts, the battle log `--battle-log` as the check, `BattleScene`, the slides as `Slide` nodes); part 2 done (9.4, "Results of step C's part 2": the texts' lives as `RisingText` nodes, every shot, log line and battle-log event the same); parts 3 and 4 done (9.4, "Results of step C's parts 3 and 4": the deck's cards, slots and mode icon and the attack name stepped where the legacy stepped them, option C; the enemy's attack frames, shake, rise, colour and slice, the hide timers and the spoils' ticks on the nodes' own timers; every shot and battle-log event the same); "Prepared after parts 3 and 4" divides the rest into three prompts; part 5 done (9.4, "Results of step C's part 5": the effects' packets stepped on `EffectPacket` nodes where the legacy stepped them, option C; their ready times, coroutines, next systems and sound delays on the battle's `BattleEffects` timers; every shot and battle-log event the same); part 6 done (9.4, "Results of step C's part 6": the battle's 3D and texts placed and ordered by the battle's scene, `BattleLayers`, in the bridge's order (decision 8 kept); the camera's shake on `CameraShake`'s timers; Demolish's spheres as `SphereView`s built once (decision 2's look kept); every shot and battle-log event the same); part 7 done (9.4, "Results of step C's part 7": the battle's logic, buttons and waits in its scene, the effects' waits as `EffectPacket` signals, a boss area's leak fixed; every shot and battle-log event the same): step C of the battle is done; next phase 5 (`docs/phase5_prompt.md`, its decisions first).* | XL | 2, 3 | 5; step C of the battle |
| 5 | Remove the GL emulation; per-delta time. *Prepared (9.4, "Prepared after part 7"; `docs/phase5_prompt.md`). Its facts and division in 10 (decided 2026-12-09: six parts, each a prompt, the battle first: its drawing L, the dungeons' 3D M, the UI's order M, the 2D twins L, the frame M, the deletion S; 656 `g.` calls in 85 files after part 1). Part 1, the battle's drawing, done (9.4, "Results of phase 5's battle part": the battle's twins on `BattleDrawState`, its canvas, top layer and the starter's 3D after it placed by `BattleLayers`, the bridge's battle entry points deleted; every shot and battle-log event the same). Part 2, the dungeons' 3D, done (10, "Results of phase 5's dungeon part": a floor's and a boss area's 3D on a drawing state, the minimap's parts built from it, `battleBacks` deleted, the bridge's 3D entry points gone; 561 `g.` calls in 66 files left; every shot and battle-log event the same). Part 3, the UI's order, done (10, "Results of phase 5's UI part": `UiOrder` places the UI and Transition nodes, the text and fade states are `TextState`'s and `Fade`'s, a mode's own `DrawState` handed over at a switch, the floor's 2D and the battle's top layer on it, `show_ui` and `state_for_scene` gone; about 420 `g.` calls in 58 files left; every shot and battle-log event the same). Next part 4, the 2D twins (`docs/phase5_2d_twins_prompt.md`, its decisions first).* | XL (was M: 10's division) | all of the above | — |

After phase 2, P comes before phase 3 (2026-10-27): the particle
simulation makes Home of the Gods (6 FPS with the god systems) and Dellna's
snow (12–18 FPS) unplayable, and P and phase 3 do not depend on each other.
P2 can follow at any time. The card effects are part of 4.4 (the battle
waits on them, 12); with the waits relaxed to about ±100 ms they may move
earlier, as GPU effects or a per-frame interim: P's last deliverable
assesses that. *P is done (6.10); the assessment and P2's preparation are
in 6.11. P2 is done, with the effects that are particles (6.12).*

Phases 1 and 2 are the user-visible goal and can run in parallel after phase
0. Within phase 1, the Zazo pilot should go all the way through steps A and
B before any other place is converted. It proves the converter, the bridge
and the parity checks on the hardest case.

## Appendix: side findings

These came up during the survey. They are independent of the plan and can be
fixed or deleted at any time.

* **Dead code:**
  * `src/shaders/Shader.gd` (`GameShader`): nothing calls it, and the GLSL
    files it reads do not exist.
  * `src/battleBacks/*`: only reachable through a commented-out line in
    `main.bank`. *Deleted in phase 5's dungeon part (10), with
    `BossBattleArea`'s weather.*
  * `SwordBackground`: its `drawable` is never assigned. *Removed in the
    closing of 4.4 (9.4), with `SystemDrawable`, `ParticleSystem.drawable`
    and `Settings.setSystemDrawable`.*
  * `MenuMapLoader`: no callers.
  * The `Values.getClassMap()` entries `story.Story`,
    `story.StorySequence`, `store.Library`, `store.House` and
    `villages.Landscape` have no classes.
  * *Found in phase 4.2:* `StatusPage` and `BestiaryPage` are opened only
    from themselves (`MainMenu.initStatusPage`/`initBestiaryPage`; the
    Java's StartPage has no entry for them either); `menu/Help.gd` is never
    instantiated; `CardStore.drawMergedCard` is never called; no map uses
    `RotatePuzzle`; the Church's "Resurrect" branch has no menu entry.
    *Removed when phase 4.2 closed (9.2):* the two pages (`BestiaryPage`,
    `MainMenu.initStatusPage`, `initBestiaryPage`, `checkEnemyInRange`;
    `StatusPage` keeps only the twins of its static helpers), `drawMergedCard`
    and the "Resurrect" branch (`initResurrectMenu`, `fillResurrect`). Kept:
    `Help.gd` (draws nothing), `RotatePuzzle` (data could use it).
  * *Found in phase 4.2's menu:* the start page's Load path (`executeNode`'s
    "Load" and a slot under another list than Save: `Load.loadGame`,
    `exitTo`) has no entry: the Java's `fillRoot` inserts Save under
    `if (true)` and Load only in its dead `else` (the port inserts Save), so
    the menu never fades; `TutorialPage.drawHelp` is never called (its call
    is commented out in the Java); `MapPage.drawAll`'s `g.scale(3)` before
    its `pop` does nothing (as in the Java).
  * *Found in phase 4.3's saves part:* `Load.parseFile`'s `Values.lib`
    branch never finds a file (the port has no `lib/`); `Load.setupForTest`
    is called only by `EnemyFactory.main`, a Java test main nothing calls;
    `src/util/Slot 1.sav` and `src/util/Start.sav` are byte copies of the
    shipped saves that nothing reads. `Save.crypt` was removed (9.3).
* **Latent bugs:**
  * The particle kinds `rainparticle` and `sandparticle` have no class in
    `ParticleFactory`, so they create null bodies. The same bug is in the
    Java original. It never runs: `Home of Celisnode1.seq` only lists
    `rainCelissystem` (`load particleSystem=`, a name in a list), and its
    `fadeparticlesystem` line is commented out; no sequence runs
    `fadeparticlesystem` or builds a rain or sand system (checked in the
    phase 1 rollout).
  * `HelpPage`'s volume options never match (9.2).
  * *Found in phase 4.4's pilot (as in the Java):* `Clock.draw` has no
    caller, so a battle never shows "Fleeing" or its time bar (the clock's
    time is not counted either: `timesUp` is always false; *the closing of
    4.4 deleted `Clock` and its `TimeBar`*). No enemy can drop
    an item: `enemyBank.bank` has no `dropdata` line, so the spoils screen's
    "You found …" is never shown, while `getSpoils` draws a `J.random()` for
    every battle won (the "<enemy>drop" status is −1, not 0). The spoils
    screen shows "Level up!" when the experience exactly fills the bar, but
    `calcSpoils` levels up only when it exceeds what is left (`gottenExp <=
    cnext`): the level up comes with the next battle. The party's red screen
    of a critical hit (`Character3D.draw`: a 1024 × 768 image at (0, 0)) is
    drawn under the 3D projection at z 0, behind the near plane, so it never
    shows, and its `loadIdentity` puts the row's later characters at z 0 for
    the 150 ms (*confirmed by the closing's `battle_crit`, the console's
    `crit 100`: the red screen's 9 frames; the twin keeps both*). In
    TALKING mode `Battle.drawBattle` calls `setDialog` every frame (in a
    labyrinth the minimap's and the mission's `pushState` once a frame).
  * *Found in phase 4.4's rollout, part 4 (as in the Java):* Battle Card's
    "ground" (`SwordBackground.drawGround`, set as the settings' system
    drawable by `BattleCard` and `AnimationSettingsFactory`) is never drawn:
    `ParticleSystem.drawable` is never assigned (*removed in the closing of
    4.4*). Every attack text of
    `Animation.draw` is drawn twice a frame during ANIMATE (`Battle.drawBattle`
    draws the same texts again), so it looks brighter than after the
    animation. An enemy heals only below half its life (`makeMove` drops a
    support attack above it).
  * *Port bug (found in phase 4.4's rollout, part 5):* quitting the game
    while a `Scheduler.after` callback is pending segfaults at exit (a
    lambda in the static `Scheduler._tasks`: the party members' 150 ms hide
    after an enemy's attack; 9.4, "Results of the rollout, part 5"). Clearing
    the pending tasks at the start of `Main._exit_tree` made the crashing run
    exit 0 (3 of 3). *Fixed in the closing of 4.4 (9.4), its own change:*
    `Main._exit_tree` clears the Scheduler first.
  * *Found in phase 4.2's stores:* selling the last entry of a Weapon Store
    sell list that has more entries (Slot 1's fifth weapon) refills the
    list with the cursor kept, past its new end; `WeaponStore.updateCurrent`
    then reads the child at the cursor (`getCurrentChild`): two script
    errors in the port (an index out of bounds, then a call on null), where
    the Java's `ArrayList.get` threw. The list's next draw moves the cursor
    back (`MenuNode.draw`'s fix-up), so the store goes on. Not a port bug
    (the Java's `fillEquipment` keeps the cursor too); `store_weapon_sell`
    sells that weapon (its two errors are in the goldens). A fix: reset or
    clamp the cursor in `fillEquipment`, or check the size in
    `updateCurrent`.
  * *Found in phase 4.2's stores:* the card store's "Can't merge that
    card." (`CANT_MERGE`) cannot be reached: the merge deck holds only the
    kinds that can be merged, so every card of it confirms (as in the
    Java).
  * *Found in phase 4.2's stores (cosmetic, from COTZ-005):* the Church's
    save list puts its entries 72 px apart for the date under each slot
    (`SaveSlots.MENU_DISTANCE`; the Java's 41), so Slot 3's date and "Back"
    run past the bottom of piece 14 (y 322) onto the background
    (`store_church_save`'s shots). A layout fix (a shorter distance, a
    taller piece) changes the look: decision 8, or a ticket.
  * *Port bug (found in phase 4.2):* `RiddleGame.fade` steps by .1 in a
    64-bit float, so the fade-in stops at 1.1 after 11 updates; the Java's
    32-bit float stops at 1.0000001 after 10. The riddle's dim is then
    1.1 × its image's alpha (.33 for .3), its colour's alpha 1.1 (clamped)
    and Grivera's text alpha 1.1, and the fade-out takes one update more.
    *Fixed (phase 4.2's mini-games, before their conversion, with new
    goldens):* each step is rounded to a 32-bit float as the Java computes
    it (`RiddleGame._toFloat`); the fade-in ends at 1.0000001 after 10
    updates, the fade-out after 9 (9.2, "Results of the mini-games").
  * *Found in phase 4.2's mini-games (an original bug, kept):* `Puzzle`
    scrambles its tiles in `AbstractPuzzle.init` before its own `init` sets
    the free slot, so the 500 swaps start from a free slot at (0, 0) (its
    first swap exchanges two tiles that are not neighbours); `init` then
    takes the image off whichever tile ended at (N − 1, N − 1) and declares
    that the free slot. The Java does the same (`Puzzle.init` after
    `super.init`). The puzzle is then solvable or not by chance (a
    transposition changes the permutation's parity). A fix: set the free
    slot before scrambling (a ticket: it changes the puzzles' layouts).
  * *Found in phase 4.2's mini-games (as in the Java):* "Paused" stops
    nothing but the play time (`Time`): `GameCore.testDraw` draws the
    overlay over the mode, which keeps updating and reading input (a riddle
    goes on fading in under "Paused"; with "game pad lost" up, the menu's
    DOWN also moves a puzzle's cursor and its CROSS reaches the puzzle).
  * `VillageStoryTimeLine` calls `updateFadeValue()` in both `update` and
    `draw` (`:262-265`, `:602-604`), so its fades may step twice per frame.
    *Checked (phase 3 rollout):* the Java does the same
    (`VillageStoryTimeLine.java` `update` and `draw`): not a port bug.
