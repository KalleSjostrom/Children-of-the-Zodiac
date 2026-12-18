# Architecture: conventions for new code

This document is for code written during the modernization
(`docs/MODERNIZATION_PLAN.md`): scenes, resources, converters, tools and the
glue between them and the ported game. It does not replace
`docs/PORTING.md`, which still applies to the legacy code.

## 1. Two kinds of code

| | Legacy code | New code |
|---|---|---|
| What | The file-by-file port of the Java game: everything under `src/` that has a Java counterpart in `_java_reference/src/`, plus the framework files listed in PORTING.md section 1 | Scenes, resources, converters, parity tools and the scripts beside them |
| Rules | `docs/PORTING.md`: Java names (camelCase), Java structure, no redesign | This document |
| Future | Shrinks phase by phase; deleted in phase 5 | Stays |

When you change a legacy file, keep its Java names and structure. Members you
add to a legacy class *for the bridge to new code* use snake_case, so they are
recognizable as new API (`GameMode.scene_root`, `GameMode.create_scene()`,
`Main.is_legacy()`). Determinism hooks in framework files
(`J.setDeterministic`, `Scheduler.processTimers`) follow the file's existing
style.

## 2. Folder layout

```
main/Main.tscn            the tree in section 4
main/Game.gd              the Game autoload, main/PlaceRegistry.gd its place registry (section 17)
main/Music.gd             the Music autoload, main/MusicTrack.gd a track, main/AudioLog.gd the
                          dev audio log (section 18); default_bus_layout.tres the buses
scenes/
  common/                 VillageDoor, VillageSign, VillageLoot, VillageSpawn, ActorView,
                          StoryImage (.tscn + .gd each), alpha_test.gdshader; Difficulty +
                          DifficultyLevel, SaveSlots (docs/DIFFICULTY.md); CharacterSheet (the
                          layout of a character's sprite sheet, section 9); DrawState (a mode's
                          drawing state, sections 4 and 15), TextState (the text state, 12),
                          LegacyMaterials (the legacy render state's materials, 15)
  common/particles/       LegacyParticles2D (a system's slot in a village), VillageParticles2D
                          (a GPU system), the particle shaders (<class>_particle.gdshader,
                          particles.gdshaderinc, distance_fade.gdshaderinc, random.gdshaderinc);
                          the dungeon's GPU particles (section 10): QuadParticles3D (base),
                          WeatherParticles3D with Rain.tscn and Snow.tscn, SaveParticles3D.tscn,
                          weather_particle, save_particle and quad_particle_3d.gdshader; the
                          battle effects (section 11): EffectParticles3D, effect_particle.gdshader,
                          effect_draw.gdshaderinc
  common/particles/systems/  one generated scene per system of particleSystems.info
                          (<system>.tscn, <system>_points.png for an image shape)
  villages/               VillageScene.tscn + .gd (the layout every village inherits),
                          VillageBuilding.gd (resource)
  villages/<Place>/       <Place>.tscn (shared base) + one inherited scene per variant,
                          named after its (deleted) .vil file ("Zazo - 0.tscn"); the stitched
                          background PNG
  dungeons/               DungeonScene.tscn + .gd (the layout every floor inherits),
                          DungeonFloor.gd (@tool, builds the walls), DungeonLayout.gd,
                          DungeonCell.gd, DungeonStyle.gd (resources), DungeonMaterials.gd,
                          dungeon_gl.gdshaderinc (decision 2's shader), DungeonWeather.gd
                          (the weather's GPU passes), DungeonQuads.gd (records legacy quads),
                          MinimapPart.gd (a batch of the minimap, section 12)
  dungeons/<Area>/        <Floor>.tscn, one per floor, named after its (deleted) .map file
                          ("The Great Mine/Tunnel.tscn")
  battle/                 the battle's nodes (section 15): EnemyView and PanelQuad (.tscn + .gd
                          each, step B); step C: BattleScene (a battle's scene), Slide (a
                          part's slide) and RisingText (an attack text's life), built in code
  dungeon_objects/        DungeonObject.gd (base) and one scene per object kind:
                          DungeonChest, DungeonDoor, DungeonHinderDoor, DungeonButton,
                          DungeonSavePoint, DungeonVillager … (.tscn + .gd each)
  ui/                     the shared UI (section 12): Dialog, SignBox, CardInfo, Fade,
                          EmotionBubble, MissionDisplay, Paused, PadLost, CutsceneImage, StoryText,
                          ScrollText, Tutorial, NamePlate (section 13); the title and the game over
                          (section 14): Title, MenuList, ShadowText, SlotDates, GameOverScreen; the
                          menu (section 14): MenuBackground, MenuTitle, MenuInfo, MenuThumbnail,
                          HelpLine, MenuText, MenuBox, PageScrollBar, StatusLine, EquipStatus,
                          EquipItem, DeckView, CardView, Automap, AutomapFloor (.tscn + .gd each);
                          BaselineLabel.gd (a line of text placed by its baseline), LabelList.gd
                          (pooled lines), ImageList.gd (pooled images), HelpLineCapture.gd
                          (stands in for Graphics in drawHelp); the stores (section 14):
                          LevelBar, BlessPage, BlessRow; UiOrder.gd (the UI and Transition
                          layers' order, section 12)
  world_map/              WorldMapScene.tscn + .gd (the layout every world map and airship map
                          inherits), WorldMapRoad, WorldMapNode, AirshipNode (.tscn + .gd each),
                          WorldMapIndex.gd (resource); one scene per (deleted) maps/Landscape file
                          (world0.tscn West, world1.tscn East, world2.tscn North, land1.tscn,
                          land2.tscn) and the stitched backgrounds (West.png, East.png, North.png,
                          World1.png, World2.png); section 13
  debug/                  DebugConsole (built in code, added by Main in debug builds),
                          DebugCommands (registry, completion), GameCommands
resources/
  sprite_frames/<folder>/<image>.tres          (SpriteFrames per villager image set: the cells of
                                                its sheet, section 9; edited by hand)
  sprite_frames/<folder>/animobj/<name>.tres   (per animObj series, generated)
  sprite_frames/labyrinth/<folder>/<image>.tres (per dungeon object image series, generated)
  dungeon_layouts/<Area>--<Floor>.tres   (DungeonLayout; generated, edited by hand since the
                                          converter is deleted)
  dungeon_styles/<Area>.tres             (DungeonStyle: textures, material, light, fog, sky,
                                          weather; <Area>--<Floor>.tres for a floor whose look
                                          differs from the area's)
  difficulty/*.tres           (DifficultyLevel: the balancing of each difficulty level)
  theme/game_theme.tres       (the game's fonts and the papers and menu pieces of the UI, section 12)
  world_map/place_index.tres  (WorldMapIndex: the world map of every world map node; generated,
                               edited by hand since the converter is deleted; section 13)
src/                      legacy code (shrinks over time)
tools/import/             scene_preview.gd (windowed; any 2D scene, e.g. a village),
                          dungeon_preview.gd (windowed; a floor scene), particles_to_scenes.gd
                          (+ .sh; headless `--script`); each a launcher of its <tool>_job.gd
                          (section 17, "Tools"). The village, dungeon and world map
                          converters and their data checks are deleted with the .vil and .map
                          files (decision 5, plan 6.9, 7.9, 9.1; the git history has them)
tools/art/                the character images (section 9, "Character frames and sheets", headless
                          `--script`): pad_character_frames.gd, pack_character_sheets.gd,
                          rewrite_sprite_frames.gd (launchers of their _job.gd, section 17),
                          character_sets.gd (the sets they work on)
tools/parity/             screenshot comparison (section 7), contact_sheet.gd
tools/saves/              the save files' round trip (section 19): save_roundtrip.gd (a launcher
                          of its _job.gd, headless `--script`), roundtrip.sh (every shipped and
                          ticket save, one process each)
tools/village_remake/     village remakes from new art (section 9, "Village remakes"; headless
                          `--script`): remake_inventory.gd, remake_view.gd, remake_build.gd,
                          remake_check.gd (launchers of their _job.gd, section 17), remake_lib.gd,
                          remake_draw.gd; obstacle_groups.json
                          (the obstacle groups of the deleted .vil files)
```

New scene types are named for what they are in their subsystem when the
plain name is taken by a legacy class (`Sign`, `Loot`, `Obstacle`,
`Building` and `Actor` are legacy `class_name`s): `VillageSign`,
`VillageLoot`, `VillageBuilding`. The dungeon types are all `Dungeon…`
(`Chest`, `HinderDoor`, `Riddle` and most other object kinds are legacy
`class_name`s).

A scene's script lives next to the scene and has the same PascalCase name
(`scenes/common/Door.tscn` + `scenes/common/Door.gd`, as in the plan and in
`src/`). Scripts that are not attached to a scene (headless tools,
converters) are snake_case (`tools/parity/diff_shots.gd`,
`tools/import/particles_to_scenes.gd`). Generated files (`.tres` from converters) are committed like
hand-made ones; the converter that made them is the documentation of their format. The village,
dungeon and world map scenes and their resources have no converter any more (it went with the `.vil`
and `.map` files, decision 5): they are edited like hand-made files (sections 9, 10, 13).

## 3. GDScript style for new code

Follow the official Godot GDScript style guide. In particular:

* **Typed everything.** Typed members, locals, parameters and return values
  (`var speed: float = 0.0`, `var nodes: Array[Node2D] = []`,
  `func cell_at(address: int) -> DungeonCell:`). Use `:=` only where the
  type is obvious from the right-hand side.
* **Names.** snake_case for functions, variables, signals and standalone
  script files; PascalCase for `class_name`, node names, scene files and the
  scripts attached to them;
  CONSTANT_CASE for constants; `_leading_underscore` for private members.
  `class_name` only for types that other code refers to by name.
* **One scene per concept.** A door, a sign, an actor, a dialog: each is its
  own scene with its own script, instanced where it is used. A scene exposes
  its configuration as `@export` properties, so it can be edited in the
  inspector, and it works when opened on its own in the editor.
* **Signals up, calls down.** A node calls methods on its children and
  emits signals for its parent (`interacted`, `opened`, `finished`). It does
  not reach up the tree (`get_parent().get_parent()…`) or into siblings.
* **Data in resources.** Content that a designer would edit (frames,
  layouts, styles, presets) goes into `.tres` resources or exported scene
  properties, not into code.
* **No `J.*` helpers.** `J` reproduces Java library semantics for the port.
  New code uses Godot's API directly: `String.split`, `Array`/`Dictionary`
  methods, `roundi`, `randi_range`, `PackedStringArray`, … The same goes for
  `JRandom`, `JColor` (use `Color`) and `StringTokenizer`. The exception
  is code that must read a legacy text format exactly as the legacy loader
  does (the converters in `tools/import/`): it uses the legacy tokenizer
  (`AbstractMapLoader`, `StringTokenizer`) and parsers (`J.parseInt`,
  `J.split`, …), so that every quirk of the format reads the same.
* **Time.** Animate and simulate with `delta` in `_process`/`_physics_process`,
  Tweens, AnimationPlayer or Timers, never by reading the wall clock
  (`Time.get_ticks_msec()`) for game logic. That keeps new code deterministic
  in parity runs (section 7) and frame-rate independent.
* **Randomness.** Use Godot's global functions (`randf()`, `randi_range()`)
  or a `RandomNumberGenerator` seeded with `randi()`. Main seeds the global
  generator in deterministic mode; do not call `randomize()`.
* `##` doc comments on every script and on public members, as in the legacy
  code.

## 4. The main scene and the bridge

```
Main (Node, src/main/Main.gd)
├── World (Node)                    the current game mode's scene, if it has one
├── LegacyLayer (CanvasLayer 1)
│   └── Canvas (Node2D)             parent of GLBackend's canvas items (no mode draws through
│                                   them since phase 5's UI part; part 6 deletes them)
├── UI (CanvasLayer 2)              the dialog box, the message box, the card info popup, the
│                                   emotion bubbles, the mission display, the cutscene images,
│                                   the tutorials, the world map's and the airship's name plate
│                                   (section 12); the title's, the game over's and the menu
│                                   pages' nodes, the menu lists, the stores' and the riddles'
│                                   nodes (section 14); a battle's canvas (its layers'
│                                   composites and texts) and its top layer's (section 15);
│                                   all in the order the frame shows them (`UiOrder`, section 12)
├── Transition (CanvasLayer 3)      the fade, the cutscene texts and the image over the
│                                   actors, "Paused", "game pad lost" and its menu (sections 12, 14)
├── Audio (Node, created by Main)   the sound effect players (SoundPlayer, SFX bus)
└── SubViewport × n (GLBackend)     the legacy 3D chunks (no mode draws 3D through `g` since
                                    phase 5's dungeon part)
```

The root's other children, before Main, are the autoloads `Game` (`main/Game.gd`,
section 17): the modes, the places and the switches, and `Music`
(`main/Music.gd`, section 18): the music's players (Music bus) and fades; Main
calls both every frame.

Nothing is drawn on `LegacyLayer` since phase 5's UI part: no mode draws
through `GLBackend`'s canvas items or chunks. A `Camera2D` in a scene under
`World` moves only the default canvas, so it never moves the layers above,
and the fade (`GameMode.draw`, the Transition layer's Fade node since phase
3) covers the scene. A node of new code on UI or Transition is drawn over
what the frame showed before it on its layer (`UiOrder`, section 12).

**A game mode owns a scene** (`src/organizer/GameMode.gd`):

* `func create_scene() -> Node` returns a new scene for the mode, or `null`
  (the default) for a legacy mode. Main calls it once per mode
  (`GameMode.ensure_scene()`), the first time the mode is current and has
  finished loading, so the scene can read the loaded legacy state.
* `var scene_root: Node` holds that scene. A mode may also set it while it
  loads, when the scene is its data source too (a converted village,
  section 9); `create_scene()` then returns it.
* `func shown_scene() -> Node` is the scene Main shows while the mode is
  current: `ensure_scene()` by default. A mode that presents another mode's
  scene overrides it: `VillageStory` shows its `Village`'s scene, which the
  village keeps owning (only `scene_root` is freed, so a scene has one
  owner).
* Main syncs `World` at the end of every frame (`Main._sync_world`):
  * `World` contains the current mode's `shown_scene()` only while the mode
    exists and is not loading (`isLoading()`). During the black loading
    screen nothing is shown.
  * The scene of a mode that stops being current (suspended for a store,
    the menu or a battle mode; or the previous mode) is removed from the
    tree but not freed. Its state survives; it does not get `_process`
    calls while it is out of the tree.
  * When the scene changes, the viewport's canvas transform is reset, so a
    `Camera2D` of the old scene does not leave the canvas scrolled.
* **Lifetime.** Game modes are `RefCounted` and are never freed explicitly:
  the Game autoload drops them (section 17; the Organizer did until phase
  4.3). When the last reference goes,
  `GameMode._notification(NOTIFICATION_PREDELETE)` frees `scene_root`. A mode
  stays referenced as `Game.previous_mode` until the next mode
  switch, so its scene is freed one switch after the mode was left; at exit
  `Main._exit_tree` frees the modes' scenes (all out of the tree by then,
  the shown one too), `ExitCleanup` reaches the modes through the `Game`
  node, and what those scenes' nodes held (`ExitCleanup.held_by`), and
  `Game.release` drops them.
* **No strong references from a scene to its mode.** The mode holds its
  scene; if the scene (or anything under it, including signal connections
  with bound arguments and lambdas that capture the mode) held the mode, the
  pair would form a reference cycle that is never freed. Push data from the
  mode into the scene (the mode calls the scene's methods in its `update`),
  or keep a `WeakRef` (`weakref(mode)`) when the scene must call back.
* A scene-backed mode's `draw(g)` keeps drawing only what is not yet in the
  scene, on `LegacyLayer` (since phase 3 the overlays are nodes on UI and
  Transition, section 12). Where it
  used to draw the rest, it now hands that state to the scene (step B,
  section 5): the scene shows what the legacy drawing would have drawn in
  that frame. Do this inside `draw(g)`, at the same point as the drawing it
  replaces, and keep every state change that drawing made (see section 9:
  a mode's `update` can run in a frame without `draw`).
* `Graphics.copyFrame` (the menu thumbnail) reads the main viewport, so it
  includes `World` and the UI and Transition layers.
* **A 3D scene** under `World` (a converted dungeon floor, section 10)
  renders in the main viewport with its own camera, below every
  `CanvasLayer`, so the legacy 2D overlays on `LegacyLayer` stay on top; the
  canvas transform reset touches only 2D. Since phase 5's dungeon part the
  floor's twins place all of its 3D there (the walls, the objects, the
  weather, the save points, the minimap) from a `DrawState`, none of
  it through `g` (section 10).
* **A mode's drawing state** (phase 5's UI part): `GameMode.draw_state()`
  is the mode's own `DrawState` (`scenes/common/DrawState.gd`; a floor's and
  a boss area's), or null: `Graphics`' own. Main hands it to
  `Graphics.beginFrame`, so `g`'s GL state in that frame is the mode's
  (`g.state`) and lives from frame to frame: each frame starts from its own
  last frame (`DrawState.begin_frame`: the identity view, the projection,
  texturing on). At a mode switch the new mode's state first takes what the
  state drawn in before left (`DrawState.take`): the legacy GL state was the
  game's, and a switch's first frame shows it (the minimap's alpha-test
  edges after the menu, a new floor's walls). The text state is
  `TextState`'s and the fade state `Fade`'s (statics every mode shares).
* **A battle draws without the bridge** (phase 5's battle part, section 15):
  its twins take the starter's `DrawState` (a floor's or a boss area's),
  its scene places its 3D layers, its canvas and its top layer itself, and
  the starter's 3D after it through the battle (`BattleManager.after_slot`,
  `show_after`).
* The Organizer was unchanged in phase 0: the loading gate, exit-after-fade,
  the suspended stack and the previous/current pair work as before. The
  bridge only adds and removes nodes. Since phase 4.3 they are the Game
  autoload's, unchanged (section 17).

## 5. Data → presentation → logic

Each subsystem is converted in three steps (plan section 3). Each step is
verified on its own before the next starts.

1. **A (data).** Move the content into scenes and resources (with a
   converter in `tools/import/`). The unchanged legacy logic reads its data
   from them instead of from the text files. Verify with a data check that
   compares the objects built both ways, for every file.
2. **B (presentation).** Replace `draw(g)` with nodes that *mirror* the
   legacy state every frame (positions, frames, scroll). The legacy objects
   stay in charge. Keep the old drawing path behind `--legacy=<subsystem>`
   and verify with screenshot parity (section 7).
3. **C (logic).** Only then make the logic idiomatic (physics, signals,
   `_process(delta)`, Tweens). This changes feel and timing, so it needs a
   decision (plan section 13) and playtesting.

Do not mix steps: a step-B change that also "fixes" logic cannot be checked
with parity.

## 6. Calling between new and legacy code

**New → legacy.** Call the legacy API by its Java names (`getPlayer()`,
`getPos()[Values.X]`, `Database.getStatusFor(name)`); see
`docs/class_map.tsv` and `docs/skeleton_report.md` for the GDScript names of
Java classes and the renamed members. Legacy values are mostly untyped and
use Java conventions (positions as `[y, x]` arrays from
`Values.createNormalPoint`, milliseconds, `JColor`). Convert them at the
boundary, in one place per subsystem (a small adapter function or the
mirroring node), into typed Godot values (`Vector2`, seconds, `Color`). Do
not rename legacy members to suit new code.

**Legacy → new.** Legacy code calls only small, documented entry points:
`GameMode.create_scene()`, `scene_root`, `shown_scene()`,
`Main.is_legacy("<subsystem>")`, `Main.no_encounters`,
`MapLoader.dungeon_scene_for`, `Main.hide_particles`, `UiOrder.show`,
`Graphics.show_fade` (section 12), the battle's layers (`BattleLayers.show_node`,
`show_quad`, `show_sphere`, `show_ui`, `show_lines`, `show_top`; the twins' state, a
`DrawState`: sections 4 and 15), the text and fade states (`TextState`,
`Fade`'s statics: section 12), the snake_case
methods of the scenes it owns (`VillageScene.load_into`, `show_*`;
`DungeonScene.load_into`, `show_floor`, `show_view`, `show_object` …) and the
difficulty (`Difficulty.scale_experience`, `scale_enemy_damage`,
`scale_ally_damage`, `start_with`, `lower_to`; docs/DIFFICULTY.md) and the
save slots (`SaveSlots`). Keep
these calls few and obvious; they are the seams that later phases cut
along. Bridge methods added to legacy classes so that new code can read
their state are snake_case too (`Sprite.place_view`,
`Graphics.alpha_threshold`, `Village.update_draw_state`,
`Inventory.place_view`, `WeatherSystem.place_particles`,
`BodiesParticleSystem.gpu_view`, `WeatherSystem.place_gpu`,
`SaveSystem.place_gpu`, `ParticleSystem.gpu_state`, `Graphics.canvas_material`,
`Graphics.skip_image`, `text_alpha`,
`AbstractCard.place_card`, `DeckPage.show_card_info`, the rollout's twins
of section 12, `Graphics.modelview_2d`, `screen_points`; phase 4.1's `LandscapeLoader.world_scene_for`, `place_index`,
`AirLandscapeLoader.airship_scene_for`, `WorldMapScene.load_into`, `show_*`,
`LandPlayer.place_view`, `Landscape.draw_scene`, `scene_bottom`, `scene_player`,
`scene_top`, `show_name_plate`: section 13; phase 4.2's `MenuNode.show_all_children`,
`Graphics.place_with_shadow`, `SaveSlots.show_dates_beside`, `note_saved`, the twins of
`TitleScreen` and `GameOver`; its menu rollout's `MenuNode.place_children`,
`show_children_freely`, `show_children`, `Graphics.place_image`, `place_centered_image`,
`MenuScrollBar.place_bar`, `show_bar`, `AbstractPage.show_standard`,
`place_menu_background_static`, `draw_title`, `draw_help`, `show_lines`,
`StartPage.draw_screen_shot`, `draw_info`, `StatusPage.place_top`, `show_top`,
`place_attributes`, `place_slots`, `show_equip`, `EquipPage.show_status`, `show_equip`,
`Deck.place_deck`, `show_deck`, `AbstractCard.place_at`, `LabyrinthMap.place_map`,
`LabyrinthNode.place_in_map`, `SaveSlots.show_dates_under` and the pages' twins; the stores'
`Graphics.place_image_part`, `show_fade`'s layer, `AbstractPage.show_pieces`,
`StartPage.show_info`, `MenuHand.place_hand_image`, `place_hand_with_color`,
`LevelUpBar.place_static`, `HelpText.place_top_layer`, `AbstractCard.place_at`'s level,
`Building.show_standard`, `AbstractStore.show_box` and the stores' twins; the riddles'
`RiddleGame.multi_line`, `multi_centered_line`, `RiddleLoaderImage.place`, `Tile.place`,
`CesadurRiddleText.place` and `Letter.place`: section 14; phase 4.4's pilot's
`ResultScreenBase.show_background`, `shadow_lines`, `value_lines`, `LevelUpBar.place`
and the screens', the legend's and the enemy's twins: section 15; its rollout's
`BattleEnemy._show_frame`, `_show_slice`, `BattleProgressBar.show_bar`, the twins
`Creature3D._show_panel`, `_show_image`, `_show_elements`, `_show_boosts`,
`Object2D.show_tex`, `GLCard._show_card`, `_show_card_draw_list`, `AbstractDeck._show_slots`,
`AttackText.place_3d_text`, `AttackTextText.place_text`, `Attack._show_with_shadow`,
`GLDeck._show_lines`, `Legend._show_lines`, `AttackText._show_texts`, those of
`AttackBackground` and `EnemyCard`, `Particle.show_particle`, `SphereParticle.show_particle`
and the twins in `SphereParticleSystem.draw`, `ImageParticleSystem.draw` and
`SlowParticleSystem.draw`, and the closing's `Character3D._show_red_screen`,
and step C's `BattleScene.hold` and `hold_text` with the parts
that make their nodes (`Hideable.startSlide`, `GLDeck.startSlides`,
`BattleEnemy.startSlides`, `AttackText.run_in`, `AttackTextText.startLife`
and `stopLife`), its part 6's `BattleLayers.begin_draw`, `end_draw`,
`CameraShake.shake`, `offset`, its part 7's
`BattleScene.setup`, `begin`, `update`, `init_draw`, `draw`,
`draw_top_layer` (from `BattleManager`), `test_show_characters`,
`test_hide_characters`, `exit_to_next`, `change_music`, `show_dialog`
(`BattleEnemy`, `EnemyLogic`), `close_dialog`, `kill_monster`,
`check_if_enemies_are_dead`, `calc_damage` (the console) and
`ParticleSystemPacket.startNode` with `EffectPacket`'s signals, and phase 5's battle
part's `BattleManager.after_slot`, `show_after` (`Labyrinth.show_weather_over`,
`MapRenderer.show_map`), `BattleLayers.begin_top`, `end_top`, `show_top`, `after_slot`,
`show_after`, `Hideable.placed`, `Creature3D.draw_at`, `Tutorial.show_top_page`,
`Row.place_rows`, `place_words` and `Icon.place_icon`: the battle's twins take a
`DrawState` where they took `g` (the `Graphics` and `Utils3D` entry points only
they called are deleted: `show_fade_colour_white`, `place_value_with_shadow`,
`material_3d`, `eye_points`, `eye_normal`, `place_quad`, `place_gradient`,
`place_multi_string`, `place_multi_centered_text`, `place_centered_current_2d`,
`scene_slot`, `continue_scene_chunk`, `continue_3d_in`, `show_canvas`,
`ignore_depth_test`, `Utils3D.place_3d`, `place_3d_coords`, `place_3d_backside`,
`place_3d_part`): section 15; phase 5's dungeon part's `Labyrinth.init_scene_3d`,
`show_scene`, `show_weather`, `LabyrinthRenderer.set_lighting`, `LegacyMaterials.set_lighting`,
`set_fog`, `Camera.view`, `LabyrinthPlayer.view`, `BattleManager.init_draw`, `draw_with`,
`DungeonScene.after_root`, `begin_after`, `after_slot`, `show_after`, `end_after`,
`MapRenderer.place`, `show_map`, `add_square`, `LabyrinthMap.place2`,
`LabyrinthNode.place_in_small_map`, `Graph.initDrawInventory`, `show_inventory`, and
`Inventory.place_view`, `place_in_map`, `SaveSystem.place_particles` and
`WeatherSystem.place_particles` with a `DrawState` (the `Graphics` entry points only
they called are deleted: `use_scene_3d`, `reserve_scene_slot`, `show_node`,
`begin_capture_3d`, `end_capture_3d`, `current_normal`, `current_tex_coord`, the fog, light
and material calls, `gluDisk`, `clearColor`, `getModelView`; `GLBackend.scene_3d`):
section 10; phase 4.3's `InputManager.BUTTON_ACTIONS`, `press_actions`,
`Main.keys_reach_game` and `AutoPlay._send_action`: section 16; and the Game autoload's
`Game.current_mode`, `previous_mode` (a villager's story sets it), `next_place`,
`places.info_for`, `places.update_next_place_for`, `next_suspended_mode`, `delete_suspended`,
`jump_to` and `open_cheater` (the 49 `Organizer.getOrganizer()` calls and the Organizer's
fields before), with `GameCore.preDraw` and `drawOverlays` (its `testDraw` split): section 17; the Music
autoload's `Music.open`, `stop_all` and a track's `play`, `fade`, `stop`, `is_fading_down`,
`set_initial_volume`, `has_file` and `track_name` (the legacy modes' music, `OggStreamer`'s before) and
`AudioLog` (the dev log, called by `SoundPlayer`): section 18; the saves' `Save.VERSION` and
`Load.save_version` (the format's version line) beside COTZ-005's `Save.place_for`,
`save_game_in`, `autosave`, `autosave_at`, `Load.take_labyrinth_position` and
`Load.labyrinthPosition`: section 19. Closing phase 4.2 removed the
wrappers that only chose between a legacy drawing and its twin, `AbstractPage.draw_list`,
`StatusPage.draw_top`, `AbstractStore.draw_dim`, `RiddleGame.draw_dim`, `DeckPage`'s
`_draw_deck` and `_draw_bar`: their call sites call the twin, plan 9.2; closing phase 4.4
likewise `SlowParticleSystem._drawQuad` (its call sites call `Particle.show_particle`), and
`ResultScreen.drawResult` took its twin `_show_result`'s body, plan 9.4); refactors of a
legacy method's own code keep Java style (`Village.sortSprites`).

**Flags in legacy code.** A subsystem being converted keeps its old path for
parity runs:

```gdscript
func create_scene() -> Node:
	if Main.is_legacy("dungeons"):
		return null
	return load(scene_path).instantiate()
```

`Main.is_legacy(name)` is true when `--legacy=` lists `name` (or `all`).
Remove the flag and the old path when the phase's exit criteria are met.
Since phase 4.4's closing (2026-11-22) no code asks for a flag: the
mechanism stays for later conversions (step C, phase 5).

## 7. Flags, determinism and the parity workflow

Game options go after `--` on the command line (see the header of
`src/main/Main.gd`):

| Flag | Effect |
|---|---|
| `--fixed-step` | The game advances exactly 1000/60 ms per frame, whatever the real frame time. |
| `--seed=<n>` | Deterministic run (implies `--fixed-step`): every random generator (`J`, every `JRandom`, Godot's global one) is seeded from `n`; `J.currentTimeMillis()`, `Scheduler` and `GameAction` read a game clock advanced by the elapsed game time instead of the wall clock; saves are read from the shipped files and written to `user://saves_deterministic/` (emptied at start), never to the player's `user://saves/`; the slot lists date a slot saved in the run by the game clock from 1 Jan 2000, 00:00 (`SaveSlots.note_saved`; a file's time is wall-clock time, phase 4.2); no game pad is read (`GameCore.init2`: what a pad holds and whether it stays connected, which shows the "game pad lost" overlay, are not part of a script). Two runs of an AutoPlay script then produce the same frames. |
| `--uncapped` | No 60 FPS cap and no vsync. With `--seed` the result is the same, only faster. |
| `--legacy=<a,b,…>` | Keep the legacy path of the listed subsystems (`Main.is_legacy`). `all` keeps every one. No code asks for a flag since phase 4.4 closed: the flags of the closed phases are gone with their legacy paths: phase 1's `villages` and `village_top_layer` (2026-11-03), phase 2's `dungeons` and `dungeon_drawing`, the particles phases' `particles` and `dungeon_particles`, phase 3's `dialog`, `fades`, `emotions`, `mission`, `pause`, `story_images`, `story_texts` and `tutorials`, phase 4.1's `world_map` and `airship` (2026-11-06), phase 4.2's `title`, `game_over`, `menu_list`, `menu_frame`, `menu_text`, `status`, `deck`, `automap`, `dim`, `bless` and `riddle` (2026-11-07), phase 4.4's `battle_screens`, `battle_flash`, `battle_legend`, `battle_enemy`, `battle_panels`, `battle_deck`, `battle_legend_back`, `battle_attack_name`, `battle_deck_text`, `battle_legend_text`, `battle_attack_text`, `battle_enemy_quads` and `battle_effect_draw` and the battle effects' `battle_effects` and `effect_waits` (2026-11-22), phase 4.3's `input` (the managers' own key and pad layouts and AutoPlay's direct presses, 2026-11-22; plan 6.9, 7.9, 8.4, 9.1, 9.2, 9.3, 9.4): a removed name is ignored (`Main.is_legacy` only answers for the names the code still asks about). The mechanism stays for later conversions (step C, phase 5): a phase that keeps a legacy path adds its name here. |
| `--audio-log` | Dev only: every music and sound call is printed as an `[audio]` line (`AudioLog`, section 18): the track, the game time, a fade's kind, length, target and end volume, pause, resume, kill, the sound effects. With the music on (no `--mute`); the parity tool's `--music` records cases so. |
| `--battle-log` | Dev only: every logic event of a battle is printed as a `[battle]` line (`BattleLog`, section 15, "Step C"): its start, the mode changes, the buttons it acts on, each turn and the cards played, the enemy's turns and hits, the effects' starts and impacts, every attack text, the spoils and the end, on the game clock with the random draws so far. Never the motion. `tools/parity/battle_log_compare.py` compares two sets recorded with `--args="--battle-log"`: the check of step C of the battle. |
| `--hide-particles` | Dev only: the particles draw nothing (`Main.hide_particles`; they still run): the village and cutscene systems, the dungeon weather and save points, the card and enemy effects drawn as particles (not the sphere, image, slow and enemy-colour systems), with the GL state their drawing leaves; for parity runs that compare everything else. |
| Console `padlost [on\|off]`, `emotion <who> <emotion\|off> [shake]` | Dev only (debug console, `scenes/debug/GameCommands.gd`; AutoPlay `console`): `padlost` makes `InputManagers.connectionLost` report a lost game pad (`lost_simulated`) until the overlay's menu is answered, for the "game pad lost" overlay without a pad (seeded runs read none); `emotion` sets a bubble on a party member or villager of the current village (`Sprite.setEmotion`, which only cutscenes call), for the emotions in a village frame. Parity cases `pad_lost`, `emotions_village`. |
| Console `give <item\|equipment\|card> <name> [number]` | Dev only (phase 4.2's menu): gives the party a key item (`PartyItems.addItem`, any name) or a piece of equipment of `equipment.bank` (`Load.addEquipment`, as a chest gives one, number times); `_` stands for a space. The shipped saves have too few for the menu's lists that scroll in their bounding box (Key Items, the equip page's lists) and their "(n)" numbers. Parity cases `menu_key_items`, `menu_equip_list`. Phase 4.2's stores: `card <card>[:<level>][:all]` adds that card to the party deck number times (the names of `cast`), for a merge page with more kinds than two lines show (`store_card_merge`). |
| Console `gold [amount]` | Dev only (phase 4.2's stores): shows or sets the party's gold, for the cards and equipment the party cannot afford (grey in the card store, "You can't afford that!"). Parity cases `store_weapon_buy`, `store_card_buy`. |
| Console `exp <amount> [who]`, `drop <item>` | Dev only (phase 4.4's pilot, section 15): `exp` gives party members (all if left out) experience as a won battle does (`SpoilsScreen.calcSpoils`: the experience, the experience left, `Character.levelUpStatic`), but level after level, so a character can reach the last level of a class ("Max level" on the next spoils screen) or stand just before a level up; `drop` gives the enemies of the battle going on drop data (the item, rate 1: `Enemy.setDropData`), so the spoils screen shows "You found <item> laying on the ground!" (no enemy in `enemyBank.bank` has a `dropdata` line). Parity cases `battle_spoils`, `battle_spoils_skip`. |
| Console `crit <percent>` | Dev only (phase 4.4's closing, section 15): sets the critical hit chance of the battle's enemies (`Creature.CRITICAL_HIT_PRECENT`, read by `EnemyLogic.calcEnemyDamage` at every hit on the party; its `J.random()` is drawn either way): at 100 every hit that does not miss is critical, so the party member hit is hidden for 150 ms with the party's red screen (Stitchmen's and Trolls' data have 5; no case met one). Parity case `battle_crit`. |
| `--casts=<round>/…` | Dev only: the rounds the console's `cast next` plays on the party's turns (cards `<card>[:<level>][:all]` joined by `+`; `scenes/debug/GameCommands.gd`), for the parity cases of the battle effects (`effects_*`). |
| `--no-encounters` | Dev only: labyrinths start no random battles (`Labyrinth.noEncounters`, which nothing else sets; the steps are still counted), for parity tours of dungeon floors. |
| `--start-node=<address>:<direction>` | Dev only: a labyrinth `--start` place starts at this node and facing (0-3), as a game saved there does (`Load.labyrinthPosition`, COTZ-005), not at its door: parity cases start in front of the object they use. |
| `--start-time=<day\|night>` | Dev only: the first place starts at this time of day (its info `time`): villages load their "at Night" variant, which no story reaches for most places. |
| `--status=<name>:<value>,…` | Dev only: Database statuses set after the save is loaded, before the first mode (`_` stands for a space), e.g. a village status for a story the shipped saves cannot reach. |

Engine option: the parity tool also passes `--fixed-fps 60` (before `--`),
which gives every node `_process` a fixed `delta` of 1/60 s and steps
SceneTree timers, Tweens and particles by it. Scene-based code (section 3,
"Time") is deterministic through this. The GPU particle systems run for the
game time their legacy system was updated for (`speed_scale` = that time
over the frame's delta; the dungeon weather and save points: the frames
the legacy system was updated in), with a fixed seed drawn from the
particles' generators (the effects' from `ParticleSystem.gpu_rand`, which
Main seeds from a hash of the seed, not from J's seed sequence: a seed drawn
there shifts every later `JRandom`): with `--seed` and `--fixed-fps` two runs
draw the same particles.

Normal play uses none of these flags and behaves exactly as before.

**Parity tool** (`tools/parity/parity.sh`, run from bash in the project
root). Cases (AutoPlay script + game arguments) are listed in
`tools/parity/cases.txt`; output goes to `tools/parity/out/` (ignored by git
and by Godot's importer).

```
tools/parity/parity.sh record golden --jobs=5       # all cases, current code
tools/parity/parity.sh record after 'tour_*'        # a group, after a change
tools/parity/parity.sh compare golden after         # diff images + summary
tools/parity/parity.sh ab "--hide-particles" "" 'effects_*'
```

* `record <set> [case…]` runs each case windowed (screenshots need a
  renderer; never `--headless`) and keeps the shots and the log. A case
  name may be a pattern (`'tour_*'`, `'story_*'`: the groups of
  `cases.txt`). `--jobs=<n>` runs n cases at a time, each job with its own
  user data folder (`APPDATA` = `out/.userdata/<set>-job<k>`), so that the
  deterministic saves of concurrent runs do not mix; the shots are the same
  as from one job at a time (checked: Zazo's 113 shots). The keyboard still
  reaches a run's window when it has the focus (a new window takes it):
  do not type while recording.
* `compare <a> <b> [case…]` compares the shots pixel by pixel
  (`tools/parity/diff_shots.gd`, headless Godot, no Python needed) and the
  AutoPlay state lines of the logs (mode, sub mode, place; fps removed).
  It writes `out/diff-<a>-vs-<b>/summary.txt` and, for every shot that is
  not identical, a `.diff.png` (A in gray, differences over the tolerance in
  red, smaller ones in yellow). Exit code 0 means everything passed.
* `--tolerance=<0-255>` ignores per-channel differences up to that value;
  `--max-pixels=<n>` lets a shot have up to n pixels over it. Both default
  to 0: a self-diff of the legacy renderer is exact.
* `--ignore-world` compares the logs without AutoPlay's `world=<scene>`:
  in a legacy vs. scene comparison only the scene run shows a scene.
* `ab "<args a>" "<args b>" [case…]` records and compares in one go.
* AutoPlay's `pos [text]` prints the player's village position, facing and
  the background scroll (village pixels), for planning routes; in a
  labyrinth the node address, the facing and the camera's location and
  angle (`node=<a> dir=<d> cam=<x>,<z> angle=<a>`); on the world map the
  current node, the position, the last walked direction and the road
  walked (`node=<name> x=<x> y=<y> dir=<d> road=<address|->`), on the
  airship the position, facing, velocity and the node in range
  (`x=<x> y=<y> dir=<d> v=<v> node=<name|->`, screen pixels); it adds its own log
  lines and leaves the others unchanged. `loopuntil` also matches `dialog`
  while a labyrinth shows a dialog (not printed: the state lines stay
  comparable with older runs). `heading` remembers the
  player's facing for the buttons `AHEAD`, `BEHIND`, `ALEFT`, `ARIGHT`, and
  `guard <px>` lets go of a held direction before the player would leave
  the village (its edge, or a hole door that opens that way): together they
  give one walk for every village (`tools/autoplay/village_tour.txt`).
  A shot taken while a cutscene zoom is applied also prints
  `[zoom] <shot> scale=<s>` (not compared): the shots a zoom resamples,
  where the legacy drawing magnifies each 256 px tile on its own.
* `record … --music` records with the music on: no `--mute`, the game's
  `--audio-log` and the engine's `--audio-driver Dummy` (no device; the
  players still run, in real time). `tools/parity/audio_log_compare.py <a>
  <b>` compares two such sets' `[audio]` lines (the same events in order,
  times within a frame; the intro's end, which the old players reached in
  wall-clock time, only counted). The exit leak lines of such runs are
  the audio server's playbacks still held at exit (wall-clock time again):
  compare leak lines between `--mute` sets only (section 18).
* `tools/parity/contact_sheet.gd` puts shots (or `.diff.png` files) side
  by side in one image, for looking at a set.

Workflow for a change that must not alter the picture:

1. Before touching the code: `record golden` (or reuse a golden set
   recorded on the commit you start from).
2. Make the change; `tools/check.sh` must report 0 failed.
3. `record after`, then `compare golden after`. Every difference must be
   explained (and is then either fixed or accepted with a written reason).

For a conversion step B, run `ab "--legacy=<subsystem>" ""` on the cases
that cover the subsystem and choose the tolerance deliberately (resampling
and blending differences are expected to be small and local; layout or
ordering differences are not).

Goldens are only valid for the machine, GPU, driver and window size they
were recorded with; record both sides of a comparison on the same machine.

## 8. The bridge test (deleted) and the bridge's lifecycle

The phase 0 bridge test (`--bridge-test`, `tools/bridge_test/BridgeTest.tscn`,
script `bridge_test.txt`, parity case `bridge_test`) showed a test scene
under the legacy world map's drawing: a panel with a grid, a frame counter
and a `Camera2D` with an offset, which left the tree while the menu was
open, came back with its counter going on and was freed with the mode
("BridgeTest: freed" in the log). It was deleted when phase 4.1 closed
(2026-11-06, plan 9.1): it needed the legacy world map under its scene, and
the bridge it checked (a scene a mode owns under `World` with legacy
drawing over it, kept while the mode is suspended, freed with the mode) is
what every village, labyrinth, cutscene and world map case runs through
now. Run the whole parity set after changing Main, GameMode, GLBackend or
the Game autoload; a scene that is not freed shows as a leak report at exit
(below). The git history up to aab714c9 has the test.

Freeing the modes needed port fixes: `LandscapeLoader` kept its map loader,
which referred back to it, and that reference cycle kept every world map
mode alive after it was left (`AirLandscapeLoader` had the same cycle; both
map loaders are gone with the `.map` files). Phase 2 found the same for the
labyrinth (its graph, player and battle refer back to it: every floor
visited stayed in memory, and its scene with it); `Labyrinth.finishOff`
(not when it is only suspended for the menu) and the debug console's jump
drop those references. A boss area had the same cycle with its battle
(`BattleManager.starter`): the area, its battle and the battle's scene
stayed after the battle, the scene an orphan node until the game quit
(found in step C's part 7); `BossBattleArea.finishOff` and the console's
jump drop it too. Main frees, when the game quits, the modes' scenes (all
out of the tree by then), so the renderer reports no leaks.

More reference cycles of the port (Java's garbage collector freed them;
until November 2026 every run reported thousands of leaked objects at
exit): a floor's graph (its nodes refer to their neighbours both ways and
to their inventories, which refer back; `LabyrinthMap.release`) is
released when its `LabyrinthInfo` is freed (a game loaded over this one)
and, for the map loader's own copy of a floor visited before (the
renderer's), when its `Labyrinth` is freed; a character's deck refers to
it weakly (`Deck.owner`); a cutscene drops its time line's reference back
when it ends (`VillageStory.finishOff`), which also frees its village and
that village's scene; the world map's nodes drop their roads when the mode
is freed (`LandscapeLoader`); a menu node refers to its parent, so removed
menu nodes lose their children (`MenuNode.removeChildren`, also the map
page's floor list when it is left) and a menu is taken apart when its owner
is freed (`MenuNode.releaseTree`: the pages, the stores, the title screen).
When the game quits, `ExitCleanup.release` (from `Main._exit_tree`, after
the scenes are freed) drops every reference between the script objects
that the scripts' static variables, the nodes and the freed scenes' nodes
reach (`held_by`, taken before each is freed: a battle's parts are its
scene's since step C's part 7), so the rest is freed before the renderer
shuts down. An exit-time leak report ("ObjectDB
instances were leaked", "resources still in use", texture RIDs) therefore
points at a cycle that the game dropped while it ran. The one known: a
card that the debug console's `cast` makes keeps its precalculated hit
element, which refers back to it (`CrushingSaber`, `LaceratingCut`,
`Demolish`; 7 objects in the `effects_*` cases).

## 9. Villages as scenes (phase 1)

Every place of `maps/Village` (63 places, 89 `.vil` variants; 86 since
COTZ-034) is converted through steps A and B: the pilot (Zazo, "Zazo -
Miner's Home") and the rollout. Closing phase 1 (plan 6.9) removed the
legacy path: the converter (`vil_to_scene.gd`), the data check
(`verify_villages.gd`), `docs/CONVERTING_VILLAGES.md`, `--legacy=villages`,
`--legacy=village_top_layer`, the `.vil` loader and the background tiles
(`res/Village/<Place>/<image>folder/`) are gone; they are in the git
history up to 1e0229df. The scenes are the village data: a village is
changed in its scene. The `.vil` files are deleted too (decision 5,
2026-11-06; the git history up to aab714c9 has them); their names still
name the variants: `VillageScene.path_for` maps a `.vil` path (in any case,
as the legacy loader names it) to the variant's scene, resolved without
regard to case through `file_index.txt`, which lists the village and
dungeon scenes for it (`tools/gen_file_index.py`). The village-remake
tool's obstacle groups (the `.vil` files' comment headings over their `o`
lines) are saved in `tools/village_remake/obstacle_groups.json`.

**Layout.** Every village scene inherits `scenes/villages/VillageScene.tscn`
(root script `VillageScene.gd`). Its children, in draw order:

| Node | Content |
|---|---|
| `Ground` | bottom-layer particle systems (`LegacyParticles2D`); the legacy code drew them before the tiles, so they only show through transparent parts of the background |
| `Background` | `Sprite2D`, the background (`<Place>/<image>.png`, stitched from the legacy 256 px tiles; at the `offset` line's shift), or the original image for the two places that had no tiles (Tower Prison, Zazo - Farl's House) |
| `Actors` | `ActorView`s (villagers, animated objects; party members and cutscene actors are added at run time), villager-layer `LegacyParticles2D`, the cutscene `StoryImage` |
| `Overhead` | one `Sprite2D` per `top/top.info` line, in file order; the node's material is the 0.9 alpha test |
| `Night` | the night layer (`Sprite2D`, scale 2, alpha test 0); `night_screen_fixed` for `standardOvernight.png` |
| `Effects` | upper and weather `LegacyParticles2D` |
| `Obstacles` | `StaticBody2D` (collision layer and mask 0) with one `CollisionShape2D` per `o` line, not inflated |
| `Spawns`, `Doors`, `Signs`, `Loot` | `VillageSpawn`, `VillageDoor`, `VillageSign`, `VillageLoot` in file order (the first door or sign in range wins) |
| `Camera` | `Camera2D`, top-left anchor |

`<Place>/<Place>.tscn` (base) inherits the template and holds what the
variants share: the root values they agree on, the background most of them
draw, the top layer when all have the same, the obstacles all of them have
(as a multiset) and the spawns when they are identical. One scene per `.vil`
file inherits the base, named like it (`Zazo at Night - 1.tscn`), and adds
the rest; a variant that draws another background (Dellna2, Parasne1, Port
of Alares - With Boat, a night image of its own) overrides the inherited
`Background` node, and one with another top layer adds its own pieces. `VillageScene.path_for(vil)` maps a variant's `.vil` name to its scene.
Markers (doors, signs, loot, spawns, particle emitters) draw in the editor
and with `--debug-collisions`.

**What the converter wrote** (`tools/import/vil_to_scene.gd`, removed;
see the git history): every command of a `.vil` file as typed node
properties (text lines exactly as the legacy loader cut them, floats as
64-bit values); the stitched backgrounds (the tiles `DoubleBackground`
drew, up to the `back … as=` size, pixels as imported, saved as PNG with an
`.import` file: lossless, no mipmaps, no alpha-border fix; a background
from another place's art folder is in that place's folder); one
`SpriteFrames` per villager image set
(`resources/sprite_frames/<folder>/<Name>.tres`: `up`, `right`, `down`,
`left`, 4 images each, 150 ms) and per `animObj` series (`default`).
Inherited scenes were built from a bootstrap file that names the base,
instanced with `PackedScene.GEN_EDIT_STATE_MAIN` so that `pack()` keeps the
inheritance, every node with `owner = root`; Godot 4.7's random per-node
`unique_id`s were removed. A tool that writes village scenes again needs
the same.

**Step A.** `VillageLoader.load` instantiates the variant's scene
(`VillageLoader.village_scene_for`; a variant without one asserts) and
`VillageScene.load_into(loader)` builds the legacy objects from the nodes,
replaying each command's legacy semantics in the order every `.vil` file
had (background, back, offset,
start, o, wind, particlesystem, then the rest): the same constructors, the
same Database reads and writes, the same random numbers. Two orders are
data in the scene: `Actors` children are the order of the legacy sprite map
(villagers, animated objects, villager-layer systems), and
`LegacyParticles2D.build_order` / `line` are the order the systems are
built in and the `particlesystem` line (one `SystemLoader` per line: the
systems of a line share its settings objects). The village's
`DoubleBackground` (`init_village`) keeps the scroll, the particle system
lists, the night layer and the top-layer list for the legacy objects; it
loads no background image (the scene draws it).

**Step B.** The scene the village was built from stays its `scene_root` and
draws it; the legacy objects stay in charge.

* Where `Village.draw` drew the world, it now calls
  `update_draw_state()` (the state changes of the legacy `drawBottom` and `drawTop`:
  the sort, the villagers' `drawX`/`drawY`, the emotion bubble positions,
  the particle systems' positions, textures and particle lives, the party
  members' positions in the top-layer overlap test) and `draw_scene(g)`,
  which hands the scene `show_view`, `show_bottom`, `show_actors`,
  `show_top`. Each class's `place_view` / `place_sprite` /
  `place_particles` is its legacy `draw` without the drawing: same
  arithmetic (the legacy `int()` and `J.round` of positions), same state
  changes, and it returns what it would draw.
* This happens inside `draw`, not in `update`, on purpose: in the frame in
  which the Game autoload leaves a mode, its `update` runs but its `draw` does
  not, and those state changes (smoke particles' lives, the unstable sort's
  history) must not run there either.
* `Village.SceneGLState` follows the GL state through the world drawing
  (glColor, the alpha test; particle systems leave blending on, alpha test
  0.1 and colour 1, the top layer alpha test 0) and gives each node its
  colour (`modulate`) and alpha test (`VillageScene.alpha_material`), then
  leaves the same state on `Graphics` for the legacy overlays and the next
  frame. `Graphics.alpha_threshold()` reads the current alpha test.
* `Actors` does not y-sort while it mirrors: `show_actors` orders the
  children as the legacy sort did (equal y, the special sort keys of
  particle systems and cutscene props). A sprite the legacy code draws
  twice in a frame gets a second view: a cutscene prop that the timeline
  adds to the village's layers (`addspritetobottomlayer` /
  `addspritetotoplayer`, "Arrival at the Port Town of Parasne") is drawn
  among the village's sprites and again as an actor.
* The camera's position is the negated scroll; a cutscene zoom around a
  static position is the camera zoom with position
  `-scroll + center * (1 - 1 / zoom)`. Screen-space legacy images (the
  standard night layer, cutscene images) are placed at `screen - scroll`.
* The top layer is always drawn (plan 6.1). The legacy code drew a piece
  only where a sprite overlapped it, and the pieces are not identical to
  the JPEG background under them, so a roof or treetop changed where a
  sprite walked under it.
* Cutscenes: `VillageStory.shown_scene()` shows the village's scene;
  `VillageStoryTimeLine.draw_scene` adds the image modes drawn under the
  actors (`StoryImage`: backflash, translucent under actor), the actors,
  the zoom and the `setFadeColor` tint. The image modes drawn over the
  emotion bubbles (cover-all, story image, village image, translucent over
  actor), the emotion bubbles, dialogs, texts and fades are phase 3's UI
  nodes (section 12). A scaled image covers the rectangle the legacy drawing covers
  (`GameTexture.drawPart` truncates its far corner to whole pixels), so its
  scale is per axis (`VillageStoryTimeLine.image_entry`).
* A cutscene zoom resamples the frame: the legacy drawing magnified each
  256 px tile on its own (seams showed), the scene magnifies the stitched
  background, so zoomed frames differed from it by bilinear rounding (plan
  6.7, 6.8). After a zoom out the scale stays 1.00007; AutoPlay's `[zoom]`
  lines name these shots.
* Particle systems: see "Particles" below.

**Particles (the particles phase, plan 6.10).** Every system of
`maps/ParticleSystems/particleSystems.info` is a generated scene,
`scenes/common/particles/systems/<system>.tscn` (how to regenerate and tune
them: `docs/CONVERTING_PARTICLES.md`; the `.info` file stays the source):

```
<system> (VillageParticles2D: GPUParticles2D, local coordinates, amount, lifetime,
│         preprocess, texture, CanvasItemMaterial ADD for additive systems; process
│         material: the particle class's shader with the system's settings as uniforms)
├── Background (Sprite2D)       a background= image, drawn behind the particles
└── <slave> (VillageParticles2D) a master/slave emitter's slave system (Pass to Zazo)
```

* Shaders (`shader_type particles`), one per particle class:
  `fire_particle`, `rainbow_particle` (both `distance_fade.gdshaderinc`),
  `smoke_particle`, `snow_particle`, `star_particle`, with the shapes, the
  emit force and the random numbers in `particles.gdshaderinc`. Each runs
  its class's legacy laws, every per-step law as a per-second rate at the
  legacy 30 steps a second (decision 6), integrated with each frame's
  delta; `start()` also does the emission's own step. Image shapes emit
  from baked points (the legacy alpha raster, `<system>_points.png`).
* The generator, `tools/import/particles_to_scenes.gd`, reads the file
  through `SystemLoader` and the legacy classes; it estimates each system's
  lives by stepping single legacy particles and takes the rate both legacy
  limits allow (the emitter's time step and the pool of `nrParticles`):
  `amount = rate × lifetime`.
* Step B. The legacy objects stay in charge: `VillageScene.load_into` and
  the cutscene timeline build the same
  `BodiesParticleSystem`s (which systems, layers, start state and
  activation status, the sort key `getY`, the emitter a cutscene actor
  moves, the emitter fade of a timeline event). A system builds no bodies
  and runs no simulation:
  `update` adds the game time (`gpu_run`: also the emitter's clock,
  `AbstractEmitter.advance`, and the shared wind's turbulence,
  `WindCommand.drift`), `warmUp` and the master/slave warm-up add warm-up
  time (`gpu_warm`), and `place_particles`, where the legacy draw would draw,
  returns the state (`gpu_view`). `LegacyParticles2D.show_systems` instances
  the system's scene (by its definition's name, also for cutscene actors'
  runtime nodes), places it so that its local coordinates are the legacy body
  coordinates (the village's origin, or the screen's for stars and cutscene
  actors, whose particles the legacy draws in screen space) and hands it the
  state (`VillageParticles2D.show_state`): it runs for that game time, starts
  with the legacy warm-up as `preprocess` (a warm-up shape: to the steady
  state), follows the emitter's position and time step and the wind, and
  hides while the legacy system is inactive. The village's GL state
  (`Village.SceneGLState`) changes as before: an active system's view is
  not empty.
* The legacy simulation (the bodies, `step` and its command queue,
  `drawIt`) and `LegacyParticles2D`'s quads (`--legacy=particles`) are
  removed (closing the particles phase, 2026-11-06); the particle classes
  keep the laws, which `particles_to_scenes.gd` samples. `--hide-particles`
  hides the systems.

**Character frames and sheets** (`docs/VILLAGER_SPRITES_PLAN.md`, plans A
and B). A character set is a folder `res/Village/<place>/villagers/<Name>/`
or `res/Village/Characters/<Name>/` (`char/<Name>` in a `.char` file).

* **The legacy frame paths stay.** `Sprite.animImages` holds 16 paths
  `<folder>/<Name><n>.png` (the name is the folder's: Man1's are
  `Man11..Man116`). Files 1–4 face up, 5–8 right, 9–12 down, 13–16 left
  (`Values.UP..LEFT`); walking shows `ia[i + dir * 4]` 150 ms each, standing
  the direction's first. The callers: `Villager` (the `.char` image line),
  `PartyMember` (permanent), `LandPlayer` (Kin on the world map), `Actor`
  (`…/<Name>Extras[N]`); the story's `kind=animation` puts a single
  `Characters/Animation/<name>.png` into `animImages[17]`.
* **A walking character is one sheet**, `<folder>/<Name>_sheet.png`
  (`CharacterSheet`, `scenes/common/CharacterSheet.gd`): 4 columns (the walk
  frames) × 4 rows (up, right, down, left: files 1–4, 5–8, 9–12, 13–16),
  36×56 cells at a 40×60 pitch, 160×240 in all. The 2 px gutter around a
  cell holds copies of the cell's edge pixels (extruded), so linear
  filtering past the cell's edge (a cutscene zoom, full screen) samples the
  edge, as clamp-to-edge did for a frame file. The AtlasTextures do not set
  `filter_clip`: here its clamp lands a hair inside the edge texels and
  changes the cell's last row and column by up to 3/255 even unzoomed
  (`docs/VILLAGER_SPRITES_PLAN.md`, plan B). Imported like the frames were:
  lossless, no mipmaps, `fix_alpha_border`. Every cell is 36×56 (plan A
  padded the 36×55 frames with an empty bottom row; the logic never read a
  frame's size, it uses
  `Sprite.STANDARD_WIDTH/HEIGHT`, `Player.getHeight/getWidth`, the 36/55
  overlap test of `DoubleBackground.overlapped_pieces`, the `.char` size).
  Single images stay single images: the four 36×56 villagers (Temeth,
  Haness, Kurt, Deel) and the five sitting ones (36×56 too since plan A,
  their picture in the top-left 26×40; their `.char` size `40 26` stays),
  the zodiac images, `ball`, the `Characters/Animation` poses, the props.
* **A frame path becomes a region.** `ImageHandler._loadTexture(path)`: when
  the frame file is not in `file_index.txt`, `CharacterSheet.frame_texture`
  parses `<folder>/<Name><n>.png` (case-insensitive, n 1–16) and, when
  `<folder>/<Name>_sheet.png` is indexed, returns an `AtlasTexture` of cell n
  (`CharacterSheet.cell`); the `GameTexture` over it is cached by the
  frame path in the game mode's list like any texture. A set without a sheet
  still loads its frame files. Through `GameTexture`: `getGodotTexture()` is
  the AtlasTexture, `getWidth/getHeight` the cell's 36×56, `getData()` the
  cell's image (`AtlasTexture.get_image`), `getImageTexCoords()` the cell's
  coordinates in the sheet, for the legacy drawing (the twins bind the
  AtlasTexture's RID, the sheet's).
* **ActorView looks frames up by a key** (`_frame_key`): an AtlasTexture's
  atlas (the sheet, one object: `ResourceLoader`'s cache) and region, any
  other texture itself. The village's `SpriteFrames` hold AtlasTexture
  sub-resources of the sheet, ImageHandler makes its own; they match by key,
  also after ImageHandler drops a game mode's list. Party members, cutscene
  actors and the world map's player are not in a `SpriteFrames` and go to
  the view's `extra` animation, as before.
* **SpriteFrames** (`resources/sprite_frames/<folder>/<Name>.tres`): `up`,
  `right`, `down`, `left`, 4 frames each, 150 ms, looped; a frame is an
  `AtlasTexture` sub-resource (the sheet, the cell). They give
  the editor's preview and the lookup; `ActorView` never plays them. The four
  villagers whose `.char` image path does not resolve have empty ones
  (`tickets/triage.md` C1, C2, COTZ-028, COTZ-029).

The tools (`tools/art/`, headless, from the project root; each prints what it
changes, has `--dry-run`, leaves `_pixel` test images alone and changes
nothing when run twice):

```
godot --headless --path . --script res://tools/art/pad_character_frames.gd    # plan A
godot --headless --path . --script res://tools/art/pack_character_sheets.gd   # the sheets
godot --headless --path . --import
godot --headless --path . --script res://tools/art/rewrite_sprite_frames.gd   # the .tres
godot --headless --path . --script res://tools/art/pack_character_sheets.gd -- --delete-frames
godot --headless --path . --import
python tools/gen_file_index.py      # then drop the _pixel lines it adds
```

`pack_character_sheets.gd` checks that every cell of a written sheet is its
frame file, pixel for pixel, and the gutter the cells' extruded edges,
before `--delete-frames` deletes the frames.

**Adding or editing a character.** The sheet is the source: edit
`<Name>_sheet.png` in place, keeping the grid (cells at x = 2, 42, 82, 122
and y = 2, 62, 122, 182, 36×56 each) and the row order, then run
`pack_character_sheets.gd`: for a sheet without frame files it extrudes the
cells' edges into the gutter again (a stale gutter shows only under a zoom,
as a fringe at the cell's edge). A cell is drawn from its top-left corner
(the sprite's position), and the logic assumes a 36×56 sprite there (the
obstacles, the sort by the top edge), so the feet stay at the bottom of the
cell (the 36×55 characters keep row 55 empty). A new character: a folder `<Name>/` with `<Name>_sheet.png` (copy an `.import` of
another sheet, or let the editor import it with the defaults: lossless, no
mipmaps, `fix_alpha_border`), a `.char` image line naming it, and for a
villager placed in a scene a `SpriteFrames` like the others (duplicate one and
point its sheet at the new one). Or draw 16 frames `<Name>1..16.png` (36×56)
and run the pack tool. Then regenerate `file_index.txt`.

**Village remakes** (dev only; the village-remake skill,
`.claude/skills/village-remake/SKILL.md`). A remake is another set of scenes
for village places, built from new art: `res://proto/villages/<remake>/`
(`<Place>/<file>.tscn` named like the default scenes, the background and
overhead pieces, `sequences/<chapter>/<name>.seq` copies of the cutscenes
with moved positions, and the skill's `layout.json` and reports). It is
loaded only with `--village=<remake>` or the console's `village <remake>`
(`VillageRemake`): `VillageScene.path_for` and `VillageStoryLoader.parseFile`
prefer an active remake's file. A remake scene's villagers start at their
node and walk its `walk` lines (`ActorView.walk_override`), and the points
other places' doors return to are moved (`VillageScene.entries_from` /
`entries_to`, applied in `Village.resume`). `proto/` is not exported. The
scenes are generated from the default scenes' text by
`tools/village_remake/remake_build.gd`; edit the layout and build again
rather than editing them.

## 10. Dungeons as scenes (phase 2)

All 80 floors of `maps/Labyrinth` are converted through steps A and B: the
pilot (Forest of Reil--Forest Path and --Deep Forest, The Great Mine--Tunnel;
plan 7.7) and the rollout (the other 77; plan 7.8). Closing phase 2
(2026-11-06, plan 7.9) removed the legacy path: the `.map` files (decision
5), their parse (`MapLoader.executeCommand` and its helpers, the shapes'
setters, `PillarWalls`), the converter (`map_to_scene.gd`), the data check
(`verify_dungeons.gd`), `docs/CONVERTING_DUNGEONS.md`, the display lists,
the legacy drawing of the walls, the objects, the weather and the save
points, `--legacy=dungeons`, `dungeon_drawing` and `dungeon_particles` are
in the git history up to aab714c9. The scenes are the floor data: a floor
is changed in its scene and its layout and style resources. The floor's
`.map` name stays its ID (main.bank, the Database, saves):
`DungeonScene.path_for` maps it, in any case, to the scene through
`file_index.txt`.

**Layout.** Every floor scene, `scenes/dungeons/<Area>/<Floor>.tscn`,
inherits `scenes/dungeons/DungeonScene.tscn` (root script
`DungeonScene.gd`):

| Node | Content |
|---|---|
| `Layout` | `DungeonFloor` (`@tool`): builds the walls, floors and roofs from its `DungeonLayout` and the style's textures with SurfaceTool, in the editor and at run time; one mesh, one surface per material in the legacy display list's order, drawn at run time as one instance per surface in that order (`show_walls_in_order`, `WALL_SORTING_STEP` apart; `walls_instance` holds the whole mesh); on a floor with a sky also `Sky` (top level, in the camera's space: renderSky's gradient, drawn first) |
| `Environment` | `WorldEnvironment`: the clear colour background, linear tonemapping, as GLBackend's chunks; no Godot fog or light (the dungeon shader does them) |
| `Objects` | the `inv` lines in file order, one `DungeonObject` scene per line (`scenes/dungeon_objects/Dungeon<Kind>.tscn`): the order the legacy loader created them in (door indices, links, Database reads) |
| `Weather` | `DungeonWeather`: the rain or snow (two `WeatherParticles3D` passes on the GPU path) |
| `Rig` / `Camera` | `Camera3D`, fov 45, near 1, far 75, keep height (GLBackend's projection); in the editor at the first door (mark 0) |

The root exports `map_name` (the `.map` name the Database names start
with), `style`, `steps_to_battle` (min, max), `battle_music`, and the
mission (`has_mission`, `mission_kind`, `mission_name`, `mission_entries`
as MapLoader keeps them). Units are the legacy dungeon units: 4 per cell, a
cell's centre at `DungeonCell.center` (x = address / 16 · 4 + 2, z =
(address % 16 − 15) · 4 − 2), floors at y −2, roofs at +2.

* `DungeonLayout` (`resources/dungeon_layouts/<Area>--<Floor>.tres`): the
  `size` and `mapPos` lines, and the cells in the legacy node order (first
  appearance in the `dir` lines): `DungeonCell` with its address, the
  neighbour in each direction, the texture slot of each wall (−1: none),
  the floor and roof slots, the carpet (slot, rotation) and `extra_links`
  (repeated `dir` lines, which the legacy loader counts as neighbours).
  These are the values after the whole parse (mapEnd's sort, the `wall`,
  `floor` and `roof` lines, the pillar walls' slots).
* `DungeonStyle` (`resources/dungeon_styles/`): the texture slots (names as
  the `.map` writes them, and the textures), the slot ranges of the five
  passes, the carpet and pillar flags, light0 and light1, material and
  invMaterial (parsed, never applied by the legacy code), fog, sky, the
  enemy colour and the weather flags. Floors of an area share a style where
  all these agree (`<Area>.tres`: the look most floors of the area have, ties
  to the first by name); a floor that differs has `<Area>--<Floor>.tres`.
  Colours and vectors are float32; the `.map` values have at most 4
  decimals, so `DungeonStyle.legacy_float` reads them back as the float64
  the legacy loader parsed.
* Objects: `DungeonObject` (base) exports `kind` (the `.map` command:
  `door--up` …), `cell`, `facing` (the legacy `Inventory.dir`), `image` and
  `database_name` (`<map>.<kind><cell>`, lowercase: saves, links across
  floors, the console and AutoPlay use it); each kind's script exports its
  legacy constructor's arguments, typed (frames, contents, next places,
  village start, hinders, dialogs …); doors and hinder doors export their
  `mark` (door index). A `View` (AnimatedSprite3D with the image series'
  SpriteFrames, `resources/sprite_frames/labyrinth/`) shows the object in
  the editor; labels mark kinds, cells and marks.

**What the converter wrote** (`tools/import/map_to_scene.gd`, removed;
see the git history): it read each `.map` with a subclass of MapLoader itself (`MapReader`:
MapLoader parses, the reader records the `inv` lines and their legacy
objects, the enemy colour and the warnings), so every value is the legacy
loader's; parses each `inv` line's tokens as `Inventory.createInventory`
consumes them into the kind's exports; computes the area's shared style
from all its `.map` files; writes the layout, style, SpriteFrames and the
inherited scene (bootstrap file, edit state, `unique_id`s removed: as the
village converter, section 9); sets `detect_3d/compress_to=0` in the used
textures' `.import` files. Converting twice wrote the same files. A tool
that writes floor scenes again needs the same.

**Step A.** `MapLoader._init` asks `dungeon_scene_for(name)` (null for a
floor without a scene, which then stays empty with an error, as a missing
`.map` file left it) and lets the scene fill it
(`DungeonScene.load_into`): the nodes in the layout's order with their
links, walls, floors, roofs and carpets; the textures, slot ranges
(`MapLoader.textureNorm`), settings and values from the style; steps,
battle music, mission; the static enemy colour when the floor sets one;
then each object's `create_inventory` in file order (the
same constructor with the same arguments, the same database name and status
reads). This covers `Labyrinth.init` and Load's saved floor maps (`labmap`).
The data check (`verify_dungeons.gd`, removed with the `.map` files)
built each floor both ways and compared everything field by field, the
walls' and the sky's meshes with the legacy display list's parts too; it
passed for every floor until the files were deleted.

**Step B.** `Labyrinth.create_scene()` returns a new instance of the floor's
scene; `Labyrinth.draw` asks for it in the
floor's first frame (`ensure_scene`), before Main adds it to `World`. Where
`draw` drew, it now hands the scene what that drawing would have drawn:

* the first frame: `init_scene_3d` (the legacy `init3D` without the display
  list; `init3D` is removed): the floor's lights, material and fog
  (`LabyrinthRenderer.set_lighting`: `LegacyMaterials`' global shader
  parameters, which stay until the next floor's first frame), the clear
  colour, the textures; the scene builds the walls in the drawing state the
  list would have been compiled in (`show_floor` → `DungeonFloor.build`),
  and what the compile leaves (current colour, normal, texture coordinate
  and texture, the enabled caps) is set in that state; the objects' and
  minimap's set-up. No display list.
* every frame: `show_scene`: `show_view` with the floor's view
  (`Camera.view`, a `Transform3D`: the interpolated position and angle, the
  battle's shake), and `Graph.show_inventory`: each object's `place_view`
  with the drawing state (the same checks and state changes; `HinderDoor`
  reads its status there, a save point moves its particles there), handed
  to the scene in the legacy draw order. No `Graph.drawInventory`.
* the drawing state (phase 5's dungeon part, 2026-12-11; its own since the
  UI part, 2026-12-18): the floor's `DrawState` (`Labyrinth.draw_state`,
  section 4) lives from frame to frame (at a mode switch it takes what the
  mode before left, so a floor's first frame compiles its walls in that
  state, as before); the floor's 3D (the walls' compile,
  the objects, the weather, the save points, the battle, the minimap) and
  its 2D (the mission, the dialog and card info, a door's tutorial: the
  same twins on the state) carry it on as the legacy GL state was carried
  on, and a riddle over the floor draws through `g`, whose state in the
  floor's frames is the floor's. None of the floor's drawing goes through
  `GLBackend`.
* the weather: `WeatherSystem.place_particles` for the back pass and the
  front pass (on the GPU path its state, `place_gpu`; see "Dungeon particles"
  below); over a battle or riddle the front pass takes its place after the
  battle's 3D (`Labyrinth.show_weather_over`).

Decisions that make the scene draw the legacy pixels to the bit (legacy
vs. scene: identical at tolerance 0 on every pilot case, and on 2,962 of
the rollout's 3,046 dungeon shots; the other 84 differ by 1/255 at most,
plan 7.8):

* Decision 2: the dungeon shader (`dungeon_gl.gdshaderinc`) is GLBackend's
  spatial shader with material uniforms; `DungeonMaterials` makes its
  render-mode variants from GL render states and sets the uniforms from the
  style as `addLight`, `setMaterial` and `addFog` set the GL state.
* The camera stays at the origin and `Layout` and `Objects` get the legacy
  modelview as their transform, as GLBackend draws (its SubViewport camera
  at the origin, the display list with the modelview): the walls go through
  Godot's own transform with the same matrices, and the eye-space meshes
  (the legacy batches, the objects' quads, the weather) need a camera at
  the origin to be drawn as they are. A camera moving by the inverse view
  would round both differently. Step C turns this around.
* The walls are one mesh with the display list's surfaces, one per
  material in the order the display list first used it. The shader writes
  `ALPHA`, so Godot draws them in its transparent pass, sorted per instance
  (depth minus `sorting_offset`) with an unstable sort whose result depends
  on the whole render list. As one instance the surfaces shared its depth,
  and their order changed with whatever else a frame drew: where two of
  them overlap (a wall's edge on the floor, a corner) frames differed by
  1/255 when a battle's batches changed (plan 9.4, the rollout's 1/255;
  8.3's too: the minimap's node is identical since; likely 7.7's). Since phase 4.4's rollout
  `DungeonScene.show_floor` draws each surface as an instance of its own,
  `DungeonFloor.WALL_SORTING_STEP` (0.001) further on than the one before
  (`show_walls_in_order`, after a prototype look changed the mesh): the
  order is fixed in every frame. Before the phase 2 rollout's fix of the
  look (below) the walls of the floors with a translucent sky were drawn at
  alpha 0.8 and the sky quad without depth test was one of them, and the
  two paths differed by up to 111/255 there (plan 7.8). The sky is now an
  instance of its own, drawn first, and the walls are drawn at alpha 1.
* Objects draw the legacy quads: `DungeonQuads` stands in for Graphics in
  the legacy geometry code (`Inventory._drawQuad`, `LabyrinthNode.drawOneWall`
  and `drawOneFloor`), records the vertices with the drawing state's colour,
  normal and texture coordinate and sets them in it as GL did; their
  eye-space vertices are drawn at the origin. A hinder door lies in its
  wall's plane, and which shows is decided by depth rounding: Sprite3D's
  own vertices lost that z-fight in some turns (the door vanished). The
  quads are batched as GLBackend batches them (a quad with the previous
  one's material extends that batch): one instance per object changed some
  wall pixels by 1/255 (the Tunnel with the "Start" save; the mechanism in
  the renderer was not found). So at run time the Views only mirror their
  frame and stay hidden.

The look follows OpenGL 2 (fixed in both paths in the phase 2 rollout,
plan 7.5 and 7.8; until then GLBackend multiplied lit vertices by the
current glColor and baked the sky into the walls' world space):

* A lit vertex takes the material's colours and its diffuse alpha, not the
  current colour (OpenGL 2 ignores glColor while lighting is on unless
  `GL_COLOR_MATERIAL` is enabled, which the original never does): GLBackend's
  spatial shader and `dungeon_gl.gdshaderinc` alike. Objects are no longer
  tinted by the minimap arrow's yellow, the walls of a floor with a sky no
  longer take its bottom colour (Deep Forest's are opaque: no walls seen
  through walls; Empyrian Temple--Dark's are not black). Lighting is on only
  while a labyrinth draws its walls and objects and in the Demolish card's
  lit spheres (`SphereParticleSystem`), so nothing else changed.
* A display list recorded the matrix calls: what follows a glLoadIdentity
  inside the list is in eye space when the list is called. renderSky's
  gradient fills the top of the view behind the walls, as in the original
  (`DungeonFloor`'s `Sky`; the display lists are removed, plan 7.9).
* Still not emulated: the specular term (Fire Cavern--Blazing Maze and the
  Grivera floors have a specular light and material, a highlight of up to
  0.2 is missing), and the black streaks while turning in the rain (not
  explained).

**After the scene's instances** (phase 5's dungeon part; until then the 3D
bridge's scene chunk, `GLBackend.scene_3d`). The minimap's parts and the
weather's front pass over a riddle go in the scene's `After` node
(`DungeonScene.begin_after`, `after_slot`, `show_after`, `end_after`:
sorting offsets from 1e6, 1,000 apart, as the bridge's chunk had them), so
they share the depth buffer and the linear blending with the walls; a node
not shown in a frame is hidden and freed at `end_after`. Composited as a
separate transparent SubViewport the minimap would blend in sRGB over the
scene (its disk darker). Over a battle they go in the battle's last layer
(`BattleManager.after_slot`, `show_after`; section 15), whose first layer is
in the floor's world.

**Lifetime.** The scene is the Labyrinth's `scene_root` and is freed with
it; the Labyrinth is freed since phase 2 (section 8). Each logs it
(`Labyrinth: freed <floor>`, `DungeonScene: freed <floor>.map`): a floor
left is freed at the next mode switch (it stays the Game autoload's previous
mode until then); Main frees the scene of the floor still current when the
game quits.

**Objects in the rollout.** Every kind of `inv` line is a `DungeonObject`
scene; how each is used, from where, and what the rollout's cases show of
it, was in `docs/CONVERTING_DUNGEONS.md` (removed with the converter; the
git history up to aab714c9 has it). Riddles draw nothing in 3D (their
`draw` is empty): all of a riddle is its top layer, 2D after the minimap,
so the front weather pass before it stays in the floor's world
(`DungeonScene.after_slot`). A boss
battle runs inside the labyrinth's frame (`Labyrinth.enterBattle`, its sub
game mode); what a boss leads to after the win (another boss's
`BossBattleArea`, a story, the world map) is a mode of its own.

**Still legacy** in Labyrinth's frame: none of its 3D goes through `g`
(since phase 5's dungeon part, 2026-12-11; the 3D bridge's chunks since
phase 4.4's closing). The minimap (`MapRenderer.show_map`) places its
`MinimapPart` nodes from the drawing state: the batches the captured legacy
3D had (the two disks, the compass, the map's pieces, the arrow; section
12). A battle (`labDrawable`) keeps its legacy state and timing and draws
nodes (section 15; its card and enemy effects are GPU particles, section
11). The floor's 2D, the mission display, dialogs and card info, the top
layer (tutorials) and the fade, are phase 3's nodes placed through `g`
(section 12; the UI's order is plan 10's part 3); a riddle's top layer is
phase 4.2's UI nodes (section 14, "The riddles").

**Dungeon particles (the dungeon particles phase, plan 6.11).** The rain or
snow and the save points' particles run on the GPU: `QuadParticles3D`
(`scenes/common/particles/`, a GPUParticles3D) with a process shader that
runs the legacy laws (`weather_particle.gdshader`: `WeatherParticle`;
`save_particle.gdshader`: `SaveParticle`) and a draw pass
(`quad_particle_3d.gdshader`) that draws each particle as the legacy quad:
axis-aligned, in the x-y or z-y plane by the player's facing, its corner
where the legacy draw puts it, additive, depth tested and written, alpha
tested and in the floor's fog as the legacy GL state has it. The legacy
particles step once per frame and never had the 30 Hz correction, so every
per-step law is a per-second rate at 60 steps a second (decision 6: the look
of today's 60 FPS at any frame rate). The particles never die and are
emitted once; a particle restarts as its legacy particle does (the
weather's at the top of its column, a save point's at y -2 with a new
colour), so the node's lifetime is longer than any run.

```
Weather (DungeonWeather, the floor's modelview as its transform)
├── Back (WeatherParticles3D: an instance of Rain.tscn or Snow.tscn)   7.5 to 20 units ahead
└── Front (WeatherParticles3D, the same seed: the same particles)      3 to 7 units ahead
Objects/<save point> (DungeonSavePoint)
└── Particles (SaveParticles3D.tscn, at minus the node's position: floor units)
```

* Step B. The legacy objects stay in charge: `WeatherSystem` (made by the
  floor's renderer: rain or snow) and `SaveSystem` (one per `InventorySave`)
  are built, updated and asked for their drawing as before, but they build
  no particles (10,000 weather particles; 2,000 per save point with a
  400-step warm-up each). `update` counts the legacy updates;
  `place_particles` makes the same GL state changes and returns the state:
  the seed, whether the system
  was updated since the last frame (the particles run for the frame's time,
  else they stand still), the player's location and integer facing, the GL
  render state. `Labyrinth.show_weather` hands the passes to the scene
  (`DungeonScene.show_weather` → `DungeonWeather.show_gpu`); the save
  point's `place_view` hands its particles to `DungeonSavePoint` (a slot
  among the objects' batches, where the legacy quads were).
* The two passes run in step (both take the back pass's "running"), so a
  particle crossing from one band to the other stays the same particle. The
  view test (the band ahead and the 30.7° cone) runs in the process shader:
  a particle the pass does not draw has a collapsed transform. The legacy
  view test used values cached while the player stood still (they lagged by
  the flakes' drift, at most 0.06 units a second); the GPU test is fresh.
* Over a battle or riddle the front pass draws where the legacy front pass
  drew, after the battle's 3D and before the minimap: over a riddle a slot
  after the scene's instances (`DungeonScene.after_slot`: the sorting offset
  the bridge's batch had), over a battle one in its last layer
  (`BattleManager.after_slot`).
* `--hide-particles` hides the nodes (a hidden node is not processed; a
  visible node that draws nothing would still change Godot's transparent
  sort, 1/255 on weather floors).
* The legacy simulation and its quads (`--legacy=dungeon_particles`,
  `DungeonWeather.show_pass`) are removed (closing phase 2, 2026-11-06);
  `WeatherParticle` and `SaveParticle` keep the laws the shaders run.

## 11. Battle effects on the GPU (the battle effects phase)

The card and enemy effects that the legacy code draws as particles
(`src/particleSystem`: `ParticleSystem.draw` and
`ShatterParticleSystem.draw`, with every emitter and vector equation) run on
the GPU: one `EffectParticles3D` (`scenes/common/particles/`, a
GPUParticles3D made in code) per legacy `ParticleSystem`. The sphere systems
(Demolish's lit spheres), the image and slow systems (Death, Slow: sprites)
and the enemy colour system (Elements) are not particles: the first three
draw `PanelQuad` nodes in their batches' slots since phase 4.4's rollout,
part 5 (section 15), the enemy colour system draws nothing. Since phase
4.4's closing (2026-11-22, plan 9.4) the GPU path is the only one: the
legacy simulation's quads, the Flame's pre-run and their flags are gone.

* The process shader (`effect_particle.gdshader`) runs the legacy laws:
  `Particle.update` (gravity with its per-step x jitter, a target point's
  spring, killed on arrival or sent back, the collision bounces, the fade
  growing with the distance to the body), `PointBody`, the emitters (at the
  body with noise; along the interpolating emitter's path with its vector
  equation; the Line equation; the flare's disc and reserve; the flame's and
  the shatter's image points; the demolish path) and the destroy events
  (`destroy`'s one-step kick and new fade and `DESTROY_ONCE`'s stop,
  `plainDestroy`'s new fade, `kill`). The legacy effects step 30 times a
  second (`Values.originalFrameStep`); every per-step law is a per-second
  rate at 30 steps a second, applied with each frame's delta (decision 6).
  The legacy pool (a slot is emitted once per time step while the pool has
  one, and again when it dies) becomes a schedule per slot: first at index
  × time step, then at the later of its death and its last emission + pool
  × time step. The draw pass (`effect_draw.gdshaderinc`) draws each
  particle as `drawCenteredCurrent2D` does (a quad of twice its size in the
  x-y plane of eye space, its texture one of the system's), in the legacy
  render state (blending, depth, the alpha test, GLBackend's fog uniforms),
  without face culling (the GL state culls back faces, which the legacy
  quads never are, but would cull the QuadMesh).
* Step B. The legacy `ParticleSystem` stays in charge: the cards build the
  same packets, the packets step their systems as before (on their
  `EffectPacket` nodes since step C's part 5, section 15), and a system still
  moves, emits, is destroyed and triggers its shakes and slices. A system
  drawn as particles (`ParticleSystem.gpu`: not the sphere, image, slow and
  enemy colour systems) has a pool of at most `GPU_WAIT_PARTICLES` (64) particles (`reduce_for_waits`: the
  same rate per slot and the same share of the pool for isDead's limit; not
  for the flare, whose emitter takes 400 of the pool, nor for a system that
  waits for its last particle and has at most 256): its particle counts
  decide `isDestroyed` (the flare's), `isReady` and `isDead`, so the battle
  waits within about 0.1 s of the legacy waits (measured on the `effects_*`
  cases, plan 6.11). Where its draw drew the quads it makes the same GL
  state changes (`Particle.place_particle`), asks the battle's scene for its
  node where the battle's drawing is (`BattleLayers.show_node`, since step
  C's part 6; the bridge's `Graphics.show_node` before: kept from frame to
  frame, in a slot among the battle's nodes, freed at the end of a frame of
  the battle's drawing it was not shown in) and hands it its state (`ParticleSystem.gpu_state`): the
  settings at the first frame (the seed, the pool, the process shader's
  uniforms, the image points), then every frame the game time it ran (every
  frame, not in the 30 Hz steps; its packet's node counts it), its body's
  position and velocity, its
  gravity, whether its emitter emits, an interpolating emitter's path time
  (its time counter, which lags while the pool is empty), its destroy,
  plain destroy and kill counts, the GL render state and textures. The node
  is in eye space: the battle draws with the identity modelview, and the
  chunk's camera is at the origin (a labyrinth battle's effects land in a
  SubViewport chunk, after the battle's 2D).
* The Flame's pre-run (200 steps of 3,000 particles when Menthu's frames
  preload it, 11 s in normal runs) is gone (closing phase 4.4); the GPU
  system warms up instead (`preprocess`).
* Seeds: `ParticleSystem.gpu_rand`, seeded from a hash of `--seed`; the
  legacy particles' own draws stay `ParticleSystem.rand`'s (the removed
  `--legacy=effect_waits` drew what the legacy drew).
* Flags (removed with their paths when phase 4.4 closed, plan 9.4):
  `--legacy=battle_effects` kept the legacy simulation and quads,
  `--legacy=effect_waits` the legacy pool on the GPU path (the legacy waits);
  the git history up to 88bf7d76 has them. `--hide-particles` (dev) shows
  no node; the systems still run.
* Coverage: the console's `cast` plays chosen cards on a party member's turn
  (`cast next`: the rounds of `--casts=`); parity cases `effects_*` (scripts
  `effects_boss`, `effects_area`, `effects_enemy`).

## 12. Shared UI and transitions (phase 3)

The pilot of phase 3 converts, through step B, the dialog family and the
fade (plan 8.1): the dialog box, the message box (signs, loot and gift
lines without a speaker), the card info popup, and the fade every mode draws
last (also a cutscene's own). The rollout (plan 8.3) converts the overlays
that villages, labyrinths and cutscenes still drew: the emotion bubbles, the
mission display, "Paused" and "game pad lost", the cutscene images drawn
over the actors, the story and scroll texts and the tutorials' top layer.
The minimap's batches are `MinimapPart` nodes since phase 4.4's closing
(they stayed the 3D bridge's until then, plan 8.3 and 8.4), placed from
the floor's drawing state since phase 5's dungeon part. The
title, the game over, the menu pages, the stores and the riddles with their
fade are done (section 14), and so is the battle (phase 4.4, section 15). The world map's
and the airship's name plate is a node since phase 4.1 (section 13). How to
convert an overlay: `docs/CONVERTING_UI.md`.

**Theme** (`resources/theme/game_theme.tres`). The game's two fonts
(`res/Main/font.ttf`, `boldfont.ttf`: `font` and `bold_font` of the type
`BaselineLabel`) with a font size per type variation: the roles of the
converted nodes (`DialogName` 30, `DialogLine` 30, `DialogWhisper` 24,
`DialogQuestion` 26, `SignLine` 28, `CardInfoName` 26, `CardInfoLine` 22,
`CardInfoEffect` 20; the rollout's `MissionLine` 40, `PausedTitle` 50,
`PadLostTitle` 50, `PadLostLine` 30, `PadLostNote` 20, `TutorialTitle` 34,
`TutorialWord` 26; phase 4.1's `NamePlateName` 30; phase 4.2's `MenuChoice24`,
`MenuChoice20`, `DifficultyInfo` 20, `SaveSlotDate` 20, and its menu's `MenuChoice22`,
`MenuText22`, `AutomapFloorName` 24, `AutomapFloorTitle` 34, `CardIndex` 26,
`CardIndexCurrent` 28, section 14) and `Text20` … `Text50`, the even sizes
`TextState.set_size` allows (the legacy `setFontSize`), for text whose size is data (a cutscene's
texts: 40 or 50; the credits' lines; the menu after "game pad lost"'s lines
at the size they leave). StyleBoxTextures of
the papers and the menu piece the nodes draw (`Panel` variations without
margins, so a panel of the texture's size draws the texture as it is):
`DialogPaper` (dialog1.png), `DialogPaperSecond` (dialog2.png),
`CardInfoPanel` (Pieces/10.png), phase 4.1's `NamePlate` (Pieces/1.png). Nothing is
restyled. The root of each UI
scene sets the theme; the project theme stays Godot's (the debug console).

**Text.** `BaselineLabel` (`scenes/ui/BaselineLabel.gd`, a Control) draws
one line with its baseline at the node's position, with `draw_string`: the
call the legacy text goes through (`Graphics._drawText`, `Font.draw_string`
on a canvas item, after JOGL's TextRenderer, which placed text by its
baseline). A node at the legacy coordinates draws the same glyphs on the same
pixels. Its `oversampling` is 1: the glyphs are rasterized for the 1024 x
768 screen and the window's stretch scales them, as the legacy text's (0,
Godot's default for Controls, rasterizes them at the window's scale: sharper
in full screen, a look change; plan 8.1). A Label places text by its top and
the line's ascent and draws glyph by glyph, which would need a per-size
offset and is not known to round the same (not tried). Its `alignment`
places centred and right-aligned text as `Graphics.calcAlignCenter` and
`calcAlignRight` do: the node's position minus half (or all) of the line's
advance width rounded half up (`Font.get_string_size` in the font of `bold`).
Positions that the legacy code measures with JOGL's ink bounds
(`Graphics.getStringWidth`: the tutorials' words) are computed by the twin.
It clears its canvas item's custom rect (a Control's culling rect, its size
from its position: empty at the baseline), so a line whose baseline is off
the screen (the credits scrolling in and out) is culled by its glyphs, as
the legacy canvas items are.
`LabelList` (`scenes/ui/LabelList.gd`) shows a number of lines that changes
from frame to frame (a menu's choices, a tutorial page's words, the credits)
as pooled BaselineLabel children in the legacy order.

**Nodes** (`scenes/ui/`, a script beside each; positions are the legacy
screen pixels):

```
Dialog (Control, 1024 x 768)        the dialog box (legacy Dialog)
├── Image (TextureRect)             a shown image (a showImage line), centred at the top
├── Paper2 (Panel DialogPaperSecond, at 30, 50)
│   └── Name, FirstLine, SecondLine (BaselineLabel)   the answering side's speech
├── Paper1 (Panel DialogPaper, at 0, 20)
│   └── Name, FirstLine, SecondLine (BaselineLabel)   the speech of the side that starts
├── Question                        Alternative1 … 4 (BaselineLabel DialogQuestion)
├── InputQuestion                   Title, Digit1 … 4 (BaselineLabel DialogQuestion)
└── Hand (TextureRect, hand1.png)
SignBox (Control)                   the message box (Dialog.drawMessages)
└── Paper (Panel DialogPaper)       FirstLine, SecondLine (BaselineLabel SignLine)
CardInfo (Control, at the y it is given)   the card info popup (DeckPage.drawCardInfo)
├── Panel (Panel CardInfoPanel)
├── Picture (TextureRect)           Ball1 … 3 (TextureRect)
└── Name, Line1 … 3, Effect (BaselineLabel CardInfoName, CardInfoLine, CardInfoEffect)
Fade (Control, on Transition)       the fade's quad (Graphics.fadeOldSchool)
├── Colour (ColorRect)              a fade to black or white
└── Image (TextureRect)             a fade to the image of Graphics.setFadeImage
EmotionBubble (Control, on UI)      an emotion bubble (Sprite.drawEmotions): the legacy quad,
                                    its corners through the modelview (Graphics.screen_points)
MissionDisplay (Control, on UI)     the labyrinth's mission line (labyrinth.mission.*)
└── Line (BaselineLabel MissionLine, y 50; x moves with the slide)
Paused (Control, on Transition)     "Paused" (GameCore.drawOverlays); its dim is a Fade node
└── Title (BaselineLabel PausedTitle, centred at 512, 250)
PadLost (Control, on Transition)    "Connection to game pad lost"; its dim is a Fade node, its
│                                   menu a MenuList node after it (since phase 4.2, section 14)
└── Title, Line, Note (BaselineLabel PadLostTitle, PadLostLine, PadLostNote, centred)
CutsceneImage (Control, on UI; the translucent-over-actor mode's on Transition)
├── Zoom (Node2D)                   the cutscene's zoom: the legacy modelview as a Transform2D
│   └── Image (TextureRect, scaled) a cover-all, story, village or translucent image
└── TextBack (ColorRect, 0, 576)    a story image's text back (Graphics.textBack)
StoryText (Control, on Transition)  a cutscene's text (story.Text)
└── FirstLine, SecondLine (BaselineLabel Text<size>, centred at 512; 70 apart)
ScrollText (Control, on Transition) a scroll text, the credits (story.ScrollableTexts)
└── Lines (LabelList)
NamePlate (Control, on UI)          the world map's and the airship's name plate (section 13)
├── Plate (Panel NamePlate, at 379, 10)
└── Name (BaselineLabel NamePlateName, centred at 512, 60)
Tutorial (Control, on UI)           a tutorial's top layer (menu.tutorial.Tutorial)
├── Dim (ColorRect, black at 0.5)   fadeOldSchoolColor(1, 1, 1, .5)
├── Paper (TextureRect)             AbstractPage.images[15]
├── Title (BaselineLabel TutorialTitle, centred at 512, 310)
├── Words (LabelList)               the page's words (TutorialWord), a coloured word's shadow first
└── Icons                           TextureRects (scaled button icons and images)
```

The minimap, in 3D (the default since phase 4.4's closing):

```
MinimapPart × n (MeshInstance3D, scenes/dungeons/MinimapPart.gd)  the minimap's batches,
                                    in the frame's 3D chunk (Graphics.show_node)
```

The layout the legacy `Dialog` kept in its `xs`, `ys`, `handX` and `handY`
tables is the scene's: each paper holds its speech's places, the shifts of a
speech without a speaker and the hand's places are exported. The speaker's
paper is moved after the other one (the legacy draws it last). The papers,
images and the hand take the legacy colour as `self_modulate` (children keep
theirs); the text takes the legacy text colour.

**Step B.** The legacy objects stay in charge of the text, the choices, the
timing and the fade values; the modes' call sites are unchanged. Each
converted draw method runs a twin without the drawing where it drew
(`Dialog._show_dialog`, `_show_question`, `_show_input_question`,
`_show_image`, `_show_messages`, `DeckPage.show_card_info`,
`Graphics.show_fade`; the rollout's `Sprite.place_emotion` with
`Village.show_emotions`, `Mission.show_line`, `GameCore._show_paused`,
`_show_pad_lost` (its menu: `MenuNode.show_all_children` with
`place_children` and `MenuHand.place_hand`, section 14),
`VillageStoryTimeLine.show_image` with
`ImageSettings.place_image` and `place_text_back`, `Text.show_text`,
`ScrollableTexts.show_texts` with `ScrollableText.place_text`,
`Tutorial.drawTopLayer(st)` with `Row.place_rows`, `place_words` and
`Icon.place_icon` (on a `DrawState` since phase 5's UI part); dev only `MapRenderer.show_map`), inside the modes' draw (the
last frame of a mode runs its update but not its draw). A
twin:

* makes the drawing's state changes in the same order: the font sizes; the
  text colour; drawImage's texture bind and texture coordinate
  (`Graphics.skip_image`); drawString's `setColor(color)`; `startText` and
  `finishText`; the shown image's alpha step and the `isFinished()` it calls
  at 0; the fade's `glColor4f`; the rollout's: the emotion's shake counter,
  the mission's slide (`Hideable.update`), the time mission's clock and its
  "Time's up!" exit, `loadIdentity` before a story image's text back, the
  font (plain or bold) the credits' lines leave set, the menu's text colours and the
  pad-lost overlay's input, which stays between its texts and its menu;
* hands its node what would have been drawn, with the GL state as Godot
  values: the images' colour (`getCurrentColor` where each was drawn: the
  papers', the hand's after the text, the image's), the text's colour and
  alpha (`Graphics.text_color`, `text_alpha`: drawString's alpha is 1,
  drawMultiString's is `startText`'s, the current mode's fade value), the
  font (`Graphics.font_bold`) and the material of the 2D state
  (`Graphics.canvas_material`: GLBackend's own canvas material for that
  blending and alpha test, so an alpha test drops the same fragments: the
  message box draws with `setAlphaFunc(0.1)`), and for an image drawn under
  a cutscene's zoom the modelview (`CutsceneImage`'s `Zoom`).

The nodes keep no reference to a mode or to the legacy objects.

**The rollout's places in the frame** (plan 8.3 has the facts):

* Emotion bubbles: UI, the first 2D of a village's or a cutscene's frame
  (over the village scene: its actors, roofs, treetops, night layer and
  particles; under the dialog and the other overlays). `Village.drawOverlays`
  (a village's sprites, in the sprite map's order) and the cutscene's draw
  (its actors, also hidden ones) show one node per bubble
  (`Village.show_emotions`). A bubble draws the legacy quad: its corners
  through the modelview as `Graphics._emit2D` transforms them
  (`Graphics.screen_points`), as two triangles with the legacy call
  (`canvas_item_add_triangle_array`). Not a node in `World` (plan 8 item 2:
  children of their `ActorView`s): under a cutscene zoom the camera's
  transform rounds the bubble's corners differently (up to 2/255 on a few
  pixels in 36 of the 253 zoomed shots), and so does a TextureRect under the
  modelview as a Node2D transform (34); the order and the hidden actors'
  bubbles would have been kept with a layer of their own (plan 8.3).
* Mission display: UI, the first 2D of a labyrinth frame (after the minimap),
  before the dialog's slot; the legacy 2D after it (a battle's or riddle's
  top layer, the tutorials' node, the fade) is drawn over it.
* Cutscene images: UI for the cover-all, story and village images (before the
  dialog's slot), Transition for the translucent image over the actors
  (after the cutscene's texts). `UiOrder.show` pools a scene per layer.
* Story and scroll texts: Transition, after the cutscene's own fade (a Fade
  node) and before the mode's.
* Tutorials: UI, where `Tutorial.drawTopLayer` was called: a labyrinth's top
  layer (after the dialog, a battle's top layer), a battle's
  (`BattleScene.draw_top_layer`), a store's menus, the menu's tutorial page.
* "Paused", "game pad lost": Transition, after the mode's fade; their dim is
  `Graphics.show_fade(0.5)` (a Fade node).
* Minimap: `Labyrinth.draw` calls `MapRenderer.show_map` (since phase 4.4's
  closing; before it the dev flag `--minimap-node`). Since phase 5's dungeon
  part it builds the batches from the floor's drawing state
  (`MapRenderer.place`: the two disks, the compass, the map's pieces, the
  arrow, with the legacy drawing's vertices, colours and materials; until
  then the legacy drawing ran with its 3D primitives captured,
  `Graphics.begin_capture_3d`) and shows each as a `MinimapPart` (keys
  `MapRenderer.PART_KEY` down) in the floor's world after its instances
  (`DungeonScene.show_after`: after the walls, objects and weather) or, over
  a battle, in the battle's last layer (`BattleManager.show_after`), in the
  slots the legacy batches had. Every frame is drawn to the bit: the floor's since phase 3
  (8.3), a battle's after them since the floor's walls are drawn in a fixed
  order (phase 4.4's rollout; until then the bridge's pool instances that drew
  the minimap rendered a battle's batches 1/255 apart, plan 8.3). The
  closing's check: every case with `--minimap-node` vs. the baseline,
  identical (plan 8.4, 9.4).

**A UI node's place in the frame** (`UiOrder.show(path, layer)`,
`scenes/ui/UiOrder.gd`; until phase 5's UI part `Graphics.show_ui`, which
ordered the nodes among `GLBackend`'s 2D canvas items by one counter). A
node of new code on UI or Transition is drawn over what the frame showed
before it on its layer, as the legacy drawing drew it:

* Main makes the one `UiOrder` and calls `begin_frame` and `end_frame`
  around the frame's drawing. Each layer's items take the draw indices 0,
  1 … in the order the frame shows them (`canvas_item_set_draw_index`);
  Transition is over UI by its CanvasLayer.
* Nodes are pooled per scene, layer and occurrence in the frame (the
  frame's first dialog box is the pool's first; the card store draws its
  keeper's dialog under its menus and the card info over them in one frame;
  the Inn its keeper's dialog and a prize message), instanced into their
  layer the first time, kept, and hidden at the end of a frame they were not
  shown in.
* Canvases that something else owns take their place the same way
  (`UiOrder.place`): a battle's canvas and its top layer (`BattleLayers`,
  section 15).
* Adding a node to a layer makes Godot set every child's draw index to its
  place among the children at the end of the frame's processing (plan 12,
  "A new child resets its siblings' draw order"): `UiOrder` sets the frame's
  indices again before the frame is drawn (`RenderingServer.frame_pre_draw`).
  Until phase 5's UI part a frame that made a pooled node was drawn in the
  nodes' creation order (plan 10, "Results of phase 5's UI part").
* Not chosen: a helper per mode (one shared order serves every mode and the
  battle's canvases on the same layers); the nodes under LegacyLayer's
  canvas.

**Layers and the window.** UI and Transition are CanvasLayers with the
identity transform, as LegacyLayer, so the stretch (`canvas_items`, 1024 x
768, aspect keep) scales and letterboxes them alike: a node at a legacy pixel
lands where the legacy drawing did at every window size. `Graphics.copyFrame`
(the menu's thumbnail) and AutoPlay's shots read the main viewport's texture:
World, LegacyLayer, UI and Transition (and the debug console when it is
open), as the frame before rendered them.

**The fades.** `GameMode.draw`'s fade and a cutscene's own fade
(`VillageStoryTimeLine.drawTop`: after the dialog, under the texts) are the
Transition layer's Fade node: the ColorRect for `Fade.TO_BLACK` and
`TO_WHITE` (the fade image's black or white times the colour: black, or
`setFadeColor`'s colour), the TextureRect for `Fade.set_image(path)` (the
image tinted by the colour), at alpha 1 − fade value. The fade state (the
mode, the image, the colour: the legacy `Graphics.fadeMode`,
`setFadeImage`, `setFadeColor`) is `Fade`'s statics since phase 5's UI
part; `DrawState.show_fade` shows it. The legacy `Fadeable` keeps
the fade value and its pace (0.03 per drawn frame; no Tween or Timer).
The dims of "Paused" and "game pad lost" (`fadeOldSchool(0.5)`) are Fade
nodes too (rollout). The tutorial's dim (`fadeOldSchoolColor`) is the
Tutorial node's `Dim`. A battle's result screens' dim (`fadeOldSchool(.5)`)
and an enemy's red flash (`fadeOldSchoolColorWhite(.8, 0, 0, .5)`:
`Graphics.show_fade_colour_white`) are Fade nodes on the UI layer (phase
4.4's pilot, section 15); the stores' dims behind their confirm boxes
and the riddle's dim behind its image (`RiddleGame.drawTopLayer`'s
`fadeOldSchool(1 − fade × image alpha)`) are Fade nodes on the UI layer
(`show_fade(value, UiOrder.UI)`, section 14); the menu hand's dim is
the tint of `MenuList`'s hand (section 14).

**Flags (removed).** `--legacy=dialog` kept the legacy drawing of the dialog
box, the message box and the card info popup, `--legacy=fades` the legacy
fade quads, and the rollout's `emotions`, `mission`, `pause`,
`story_images`, `story_texts` and `tutorials` their overlays; with all eight
the frame was drawn exactly as before phase 3 (plan 8.1, 8.3). Closing phase
3 (2026-11-06, plan 8.4) removed them with the legacy drawing they kept. Still
legacy, not part of phase 3's closing: the minimap (the 3D bridge's batches;
`--minimap-node` was a dev check) and the battles' overlays (phase 4.4; the
stores' and the riddles' are nodes, and phase 4.2's legacy drawing is
removed too: section 14). Closing phase 4.4 (2026-11-22, plan 9.4) made the
minimap's node the default (the flag is gone) and removed the battle's legacy
drawing with its fifteen flags (section 15).

## 13. The world map and the airship (phase 4.1)

The world map (`Landscape`: `world0.map` West, `world1.map` East,
`world2.map` North) and the airship (`AirLandscape`: `land1.map`,
`land2.map`, the map of the Database status `airship`) are converted
through steps A and B (plan 9.1). Closing phase 4.1 (2026-11-06) removed
the legacy path: the `.map` files (decision 5), their parse
(`LandscapeLoaderMapLoader`, `PlaceMapLoader`,
`AirLandscapeLoaderMapLoader`), the converter (`world_to_scene.gd`,
`tile_art.gd`), the data check (`verify_world_map.gd`), the legacy drawing
(`Landscape.draw`'s and `AirLandscape.draw`'s, `DoubleBackground.drawBottom`
/ `drawTop`, the roads', nodes' and sprites' draws), `--legacy=world_map`,
`--legacy=airship` and the bridge test (section 8) are in the git history
up to aab714c9. The scenes and the index are the map data, edited by hand.
Coordinates are screen pixels (the 1024 x 768 virtual screen): the
maps neither scroll nor zoom, and the legacy nodes, roads and sprites use
them. The legacy objects stay in charge of the state, the input and the
timing (step C is not done): `Road.movePlayer` walks its line of 7 steps
per segment, one per 40 ms of `J.currentTimeMillis()`; `AirShip` keeps its
velocity per update and its wrap 55 px past the screen edges; nothing moves
along the roads' curves.

**Layout.** Every map scene, `scenes/world_map/<file>.tscn` (`world0.tscn`
… `land2.tscn`), inherits `scenes/world_map/WorldMapScene.tscn` (root
script `WorldMapScene.gd`, exporting `map_file`, `background_name` and
`airship`). Its children, in draw order:

| Node | Content |
|---|---|
| `Background` | `Sprite2D`, the stitched 256 px tiles of `res/Landscape/<W>/<W>folder` (`<W>.png`: `West.png`, `East.png`, `North.png`; an airship map `World1.png`, `World2.png`) |
| `Roads` | one `WorldMapRoad` (`Path2D`) per `road` line, in file order: `address`, `source`, `direction_to_destination`, `destination`, `direction_to_source`, `has_oc` (the `oc` line); the curve's points are the `co` points exactly; it draws the move dots (`movedot.png`) at every point but the first and the last, as `Road.done` leaves the `MoveDot`s |
| `Nodes` | one `WorldMapNode` (`Marker2D`: `kind`, `node_name`; its `Marker` child is `crossroad.png` at (−2, −4), as `LandscapeNode.draw` draws every visited node) per `node` line, in file order (`getNode` finds the first of a name); on an airship map one `AirshipNode` (`Marker2D`: `kind`, `node_name` with its `land` prefix, `zone`: the `start west/east/north` line before it) per line, which draws nothing at run time |
| `Player` | `ActorView`: Kin on a world map, the airship on an airship map; no SpriteFrames (`show_frame` adds the images it is given) |
| `Overhead` | one `Sprite2D` per `top/top.info` line, in file order (West 2, East 1; North and the airship maps none) |
| `Night` | the night layer (`Sprite2D`, scale 2, hidden): `West at Night - 1.png` on `world0`; no texture on `world1` and `world2` (their legacy night layer, `res/Landscape/standardOvernight.png`, does not exist) and on the airship maps |

The night is a choice made at run time: one scene per map file, whose
`Night` layer shows when the mode loaded the map at night (the legacy
`DoubleBackground.nightTop`, set from `Landscape.isNight()` when the map
loads: any music mode but "normal", which only a `land::continue::` place
sets: Forest Path's door to Deep Forest, plan 9.1). Not a night variant per
file (decision 1's villages): no landscape has a night background (`<W> at
Night.jpg` or a night tile folder), so a variant would repeat the whole map
for one overlay, and the legacy decides it per load, not per file.

`resources/world_map/place_index.tres` (`WorldMapIndex`) is
`LandscapeLoader.PlaceMapLoader`'s index: the map file of every world map
node (`Values.convert`, the Organizer's until phase 4.3, of each `node` line's last token, `world0.map`,
`world1.map` then `world2.map`). Godot's text format writes its keys
sorted; the index is only looked up (`checkPlace`).

**What the converter wrote** (`tools/import/world_to_scene.gd`, removed;
see the git history): it read each file with the legacy tokenizer
and parsers as `LandscapeLoaderMapLoader` (`background`, `node`, `road`,
`co`, `oc`) or `AirLandscapeLoaderMapLoader` (`start`, `node`) read it, and
PlaceMapLoader's name of each node line. It stops on what the scene cannot
hold as the legacy loader reads it (a road before its nodes, a node after
the roads, a second background, a `co` before any road or after its road's
`oc`) and warns about what the legacy loader reads in its own way (a second
road of an address, a second node of a name, a token that is no integer,
ignored commands). The art stage stitches the tiles
`DoubleBackground.setLandscapeImages` draws (`tools/import/tile_art.gd`,
shared with the village converter: lossless, no mipmaps, the tiles' import)
and reads the top layer the same way; the scene stage writes the inherited
scenes (bootstrap file, edit state, `unique_id`s removed: section 9) and the
index. Converting twice wrote the same files.

**Step A.** `LandscapeLoader.init` asks `world_scene_for(file)` (null for a
file without a scene: an error) and lets the scene fill
the loader (`WorldMapScene.load_into`): `Parser.reset()` as the parse
begins, `loadImages(background_name)` (the
player, the `DoubleBackground` with its tiles, top layer and night layer,
the name plate's image), the nodes, then the roads (the same `Road`
constructor with the Database read `road<address>`, `setRoad` on both ends,
`addCoordinates` per point, `done`), in the order the `.map` files have
them. `AirLandscapeLoader.init` asks
`airship_scene_for("land<status>.map")`: `loadImages(background_name)` (its
image `World/<name>`), then the nodes with their zones.
`LandscapeLoader.createMap` reads the index (`place_index`). `Landscape.init`
then builds the state as before: the Database's opened roads
(`road<map>-<address>`), the save's visited nodes and roads (`Visited`), the
current node. The data check (`verify_world_map.gd`, removed with the
`.map` files) built every map both ways from each of its nodes and
compared the modes field by field, the Database, `Visited` and the index;
it passed until the files were deleted.

**Step B.** The scene the map was built from stays the mode's `scene_root`
(`create_scene()` returns it) and draws it; `Landscape.draw` and
`AirLandscape.draw` hand it, where they drew, what they would have drawn:

* `draw_scene` (the world map; the airship calls the same static parts):
  `scene_bottom` (the tiles' binds, `show_background`), the visited roads'
  addresses in `visitedRoads`' order with their dots' binds (`show_roads`),
  each node's visited flag with the visited markers' binds (`show_nodes`),
  `scene_player` (`LandPlayer.place_view`: the image and `J.round(x − w/2)`,
  `J.round(y − 9h/10)` as `draw` places it, `show_player`), `scene_top`
  (the top pieces' binds, the alpha test 0 that `drawTop` sets, the night
  layer when `nightTop` is set and its image exists: `Graphics.skip_image`
  returns null, and prints the same error, for East's and North's missing
  image; `show_top`).
* Each part gets the colour and the material of the GL state where it was
  drawn (`Graphics.getCurrentColor`, `Graphics.canvas_material`: GLBackend's
  material for the blending and the alpha test), as `modulate` and
  `material` of its layer node; the children use their parent's material.
  The first frame after another mode keeps that mode's blending and alpha
  test, as the legacy drawing did.
* The name plate (`show_name_plate`, both modes): `scenes/ui/NamePlate.tscn`
  on UI (`UiOrder.show`), after the map's drawing and before the dialog
  ("We can't enter now!") and the fade: the plate (`Pieces/1.png`, a Panel
  with the theme's `NamePlate`, at 512 − half its width, y 10; its bind) is
  always drawn; the name (`BaselineLabel` `NamePlateName` 30, centred at
  512 on the baseline 60; `startText(1, 0)` and `finishText`, so the text
  colour, alpha and current colour the legacy name left behind) only when
  the player stands on a node that is not a crossroad (world map) or the
  airship is within 20 px of a node (`checkNode`), cut at the first "-"
  (and without "land" on the airship). The font is whatever `setFontSize`
  left (plain after the credits: no line of the ending is bold, plan 9.2).
  `BaselineLabel.oversampling` stays 1.

The scene keeps no reference to its mode. Each logs `WorldMapScene: freed
<file>` when its mode is freed (one mode switch after it was left, as
section 4 says); the airship needed the port fix of section 8.

**Flags (removed).** `--legacy=world_map` (the world map and the node index)
and `--legacy=airship` read the `.map` files and drew through the legacy
code, name plate included; together they drew exactly as before phase 4.1.
They went with the legacy path when the phase closed (plan 9.1).

**Still legacy:** the state, the input and the timing (above); the dialog
and the fade are phase 3's nodes; the menu and its map page (SQUARE on the
airship; phase 4.2's rollout, plan 9.2). `DoubleBackground`
still loads the tile textures the scene does not draw (as in villages).

### Changing a map

The scenes are the data (the converter is gone): edit
`scenes/world_map/<file>.tscn` in the editor (the background, the nodes in
`Nodes`, the roads with their points and dots in `Roads`; the order of the
children is the order the legacy objects are built in). A node added or
renamed goes into `resources/world_map/place_index.tres` too (its
`Values.convert`ed name → its map file; a later map wins a name, as
PlaceMapLoader read world0, world1, then world2). Then: goldens of the cases
that show the map before the change (`world_*`, `airship_*`, `landscape`,
`dialog_world_map`, `dungeon_world_map_entry`; the coverage probe of
`docs/CONVERTING_UI.md` finds others), `tools/check.sh`, and `record after`
and `compare` against them.

## 14. Whole 2D modes: the title, the game over and the menu (phase 4.2)

The title (`TitleScreen`) and the game over screen (`GameOver`) are converted
through step B in the pilot (plan 9.2): the first modes whose whole frame is
UI, with no world under it. With them, the `MenuNode` list they draw is a node
(`MenuList`). The rollout's first part converts the menu (`MainMenu` and its
pages) through step B and builds the parts the stores reuse: the menu
pieces, `MenuList`'s variants and its scroll bar, the status helpers, the
deck of card images ("The menu" below). The legacy objects stay in charge of the
state, the input and the timing (step C is not done): the logo's fade-in
steps `TitleScreen.index` by .005 per update and CROSS skips it, the mode
fades step per drawn frame (`Fadeable`; the game over's fade-in speed .01),
the game over's 22 s are a `Scheduler` coroutine, `MenuNode` keeps the
cursor and `GameAction` the key repeat.

**Closed (2026-11-07, plan 9.2).** Phase 4.2 is closed: the legacy drawing
of the title, the game over, the menu, the stores and the riddles, their
eleven `--legacy=` flags (section 7), the wrappers that chose between a
legacy drawing and its twin (`AbstractPage.draw_list`, `StatusPage.draw_top`,
`AbstractStore.draw_dim`, `RiddleGame.draw_dim`, `DeckPage._draw_deck`,
`_draw_bar`: the call sites call the twin) and the code only they reached
are removed; the git history has them up to 9a9c2341. So are the
unreachable status and bestiary pages (`StatusPage` keeps the static
helpers' twins only; `BestiaryPage` is deleted), `CardStore.drawMergedCard`
(never called) and the Church's "Resurrect" branch (no menu entry). The
developer Cheater's list (the console's `cheater`) is a `MenuList` too
(`MenuNode.show_children` on UI): it was the last caller of `MenuNode.draw`.
The twins keep their names (section 6). What stays for the battles (phase
4.4): `Graphics.drawWithShadow` (the result and spoils screens, `Attack`,
`Clock`), `AbstractCard.drawCard` (`ResultScreen`), `Graphics.fadeOldSchool`
(`ResultScreenBase`) and `LevelUpBar.draw` with drawImage's percent part
(`SpoilsScreen`). Since phase 4.4's pilot (section 15) they are called only
by its flags' legacy paths, but for `drawWithShadow` in `Attack.draw` (the
attack name; `Clock.draw` has no caller); `Graphics`' API stays whole until phase 5 (methods no
game code calls any more included: `drawStringRightWithReg`,
`drawStringRightAligned`, `drawSingleCenteredText`, `drawStringSetSize`, the
(low, high) `drawImage` and `GameTexture.drawPartRange`).

**Where a whole 2D mode's nodes live: UI nodes in the frame's order.** Each
drawing a twin replaces is a node of new code on the UI layer that
`UiOrder.show` puts in the frame's order where the drawing was
(section 12), pooled per scene, layer and occurrence; not the mode's own
scene (`GameMode.scene_root`) under `World`. Why:

* `World` is under every CanvasLayer: whatever a frame draws through legacy
  code (LegacyLayer) and every UI node of phase 3 is drawn over all of it.
  The stores draw the keeper and their menus after the keeper's dialog (a UI
  node), the card store and the deck page draw text and hands after the card
  info (a UI node), and these modes will be converted part by part, with
  legacy parts between converted ones: in `World` the converted parts would
  fall under all of that. A UI node takes its slot, and what is drawn after
  it, legacy or node, stays over it.
* A scene in `World` stays shown while its mode is current and not loading;
  its twins would have to hide every part their frame did not draw (the
  logo while the title fades in, the menu while the logo fades). A UI node
  is hidden at the end of a frame it was not shown in, as GLBackend's canvas
  items are cleared.
* For the title and the game over alone `World` would have worked (nothing
  legacy and no other node comes between their parts and the fade); the rule
  is for the modes that follow.
* `Graphics.copyFrame` (the menu's thumbnail, taken in the mode the menu is
  opened from) and AutoPlay's shots read the main viewport: `World`, UI and
  Transition alike, as the frame before rendered them. The mode fade
  (Transition) covers both. Neither decides between them.
* The stores and the menu pages draw nothing in 3D: their cards are 2D
  images (`AbstractCard.drawCard`: `drawImage`). A 3D chunk after a UI node
  would be a SubViewport at that node's layer anyway (section 12).
* The cost: the pooled nodes belong to GLBackend, not to the mode. They are
  kept, hidden, after the mode is left, with the textures they were last
  given, until the game quits (the title's two pictures and the game over's
  image: about 7.5 MB); a mode is several scenes, not one to open in the
  editor (the title is Title, MenuList, ShadowText, SlotDates). A page or
  store node that holds large textures can release them when hidden
  (`NOTIFICATION_VISIBILITY_CHANGED`); not needed for these two.
* Plan 4 puts the menu pages on the UI layer; this is that, in the hybrid
  frame. When no legacy drawing is left in a mode (phase 5), its nodes can
  become one scene the mode owns.

**Nodes** (`scenes/ui/`, a script beside each; positions are the legacy
screen pixels):

```
Title (Control, on UI)              the title's picture (TitleScreen.draw, drawTitle)
├── Background (TextureRect, 78, 59)    res/Title/loggasten.png
└── Logo (TextureRect, 78, 59)          loggatext.png; its tint's alpha is TitleScreen.index
                                        while it fades in
MenuList (Control, on UI or Transition) a MenuNode list (MenuNode.drawAllChildren)
├── Choices (LabelList)             the choices (BaselineLabel MenuChoice<size>), each at its
│                                   baseline in the enabled or disabled colour
└── Hand (TextureRect)              MenuHand's image at its position; a dimmed hand's tint has
                                    alpha .3
ShadowText (Control, on UI)         a line over its shadow (Graphics.drawWithShadow)
├── Shadow (BaselineLabel, the line's position + (1, 1))   in black
└── Text (BaselineLabel)            in the line's colour
SlotDates (Control, on UI)          the slots' dates (SaveSlots.draw_dates_beside)
└── Dates (LabelList)               BaselineLabel SaveSlotDate, "1 Jan 2000, 00:00" or "Empty"
GameOverScreen (Control, on UI)     the game over's picture (GameOver.draw)
└── Image (TextureRect, 0, 0)       res/Title/GameOver<the party's names>.jpg
```

A title frame is `Title`, then `MenuList` once the logo is done, then
`ShadowText` (the difficulty list's description) or `SlotDates` (the
Continue list's dates), all on UI; then the mode's Fade on Transition (and,
while a game pad is lost, the PadLost overlay and its own `MenuList` on
Transition). A game over frame is `GameOverScreen` on UI, the Fade and
"Paused" on Transition. Theme roles: `MenuChoice24` (the title's lists),
`MenuChoice20` (the game pad lost menu, at the size its texts leave),
`DifficultyInfo` 20, `SaveSlotDate` 20; a list at a size without a
`MenuChoice<size>` role uses `Text<size>`. `BaselineLabel.oversampling`
stays 1.

**Step B.** The modes' draws are unchanged but for the twins, at the point
where each part was drawn:

* `TitleScreen._show_background` (the background's bind, `skip_image`, and
  the frame's `Title` node), `_show_logo` in `drawTitle` (after its
  `setColor(1, 1, 1, index)`; the node is the one `_show_background` got this
  frame), `MenuNode.show_all_children` where `drawAllChildren` was,
  `_show_difficulty_info` in `drawDifficultyInfo` (between its font sizes 20
  and 24; `Graphics.place_with_shadow`: black, `setColor(color)`, the line's
  colour, `setColor(color)`), `SaveSlots.show_dates_beside` (the font sizes
  20 and back, each date's `setColor(color)`).
* `GameOver._show_image`: the image's bind and the frame's `GameOverScreen`.
* `MenuNode.show_all_children(g, layer)`: `place_children` (the cursor's
  fix-up when it is past the last child, which is game state changed in a
  draw and plays the cursor sound; the text colours; each line's
  `setColor(color)`; `MenuHand.place_hand`: the dim and the bind; the
  menu's variants below), then the frame's next `MenuList` on that layer
  gets the lines with their font sizes and fonts, the hand and the
  material. `GameCore.drawOverlays` shows the
  game pad lost menu this way on Transition (before, `PadLost` drew it).
* Each node takes the colour (`getCurrentColor`, the text colour) and the
  material (`Graphics.canvas_material`) of the GL state where its part was
  drawn; the font is `Graphics.font_bold()`.

The nodes keep no reference to a mode or to the legacy objects; the title's
twin keeps the frame's `Title` node (`TitleScreen._title_view`) from the
background to the logo.

**The menu list's variants** (`MenuNode.draw`'s flags, as built in the
menu's rollout). `MenuNode.place_children` is `draw` without the drawing,
flag for flag (it replaced the pilot's `place_all_children`, which asserted a
plain list; the title and the game pad lost menu get the same entries
through it); each variant adds its entries in the legacy drawing order, and
`show_children_freely` shows them (`show_children` for `drawChildren`,
`show_all_children` for `drawAllChildren`):

| Variant | What the legacy drew | In the node |
|---|---|---|
| Plain (the title, game pad lost, the store menus, the deck, map, help and tutorial pages, the developer Cheater's at size 26 in red) | each name at (Xpos, Ypos + i × distance + bboffset), then the hand | a `Choices` line per name, `Hand` |
| Disabled children | the name in `disableColor` (DARK_GRAY, or what the page sets: Key Items' black), the text colour set back to `enableColor` after it | the line's colour |
| Price (`withPrice`, `down`) | the name, then "<price> gp" at size 20 right-aligned to 985 (25 px lower with `down`), the size set back to 22 | a second line per child: right-aligned at its end, at size 20 (`MenuChoice20`); for the stores |
| Number (`withNumber`: the start page's lists, the equip page's equipment list) | the name, then "(n)" at size 20 right-aligned to 980 when n > 1 ("" for 1: nothing drawn, but drawString's `setColor(color)`) | as the price |
| Equipment (`withEquipment`, `down`: the equip page's slots) | the equipped item's name at size 20 right-aligned to 985, 25 px lower with `down` | as the price |
| Active children (`allChildren`: the start page's character select) | an active child's own list (its names and hand) before that child's name | the list split into parts: the lines before the active child, the child's own list (recursively), the rest with the hand; one `MenuList` node per part that shows something, in that order |
| Bounding box (Key Items, the equip page's lists, the map page's labyrinths, the tutorial page) | only the names whose y is inside [bbMinY, bbMaxY]; the scroll bar (`MenuScrollBar.draw`: its lazy init, `loadIdentity`, three images at 0.4) after the hand when the list overflows | the y test kept; `MenuList`'s `ScrollBar` (a `PageScrollBar`) after `Hand`, from `MenuScrollBar.place_bar` |
| Dimmed hand (the deck page's Edit/Back while editing) | `dim(.3)`, the hand, `dim(1)` | the hand's tint (alpha .3) |
| "character" names | not drawn (no list in the title, stores or menu has one) | kept by `place_children` |

The cursor fix-up (`previousChild` when the cursor is past the last child,
with the cursor sound; an empty list keeps the cursor at −1) runs in
`place_children` as in `draw`; no probed frame fires it.

**Flags (removed).** `--legacy=title` kept the legacy drawing of the title's
background, logo, description and dates; `--legacy=game_over` the game
over's image; `--legacy=menu_list` the lists that are `MenuList` nodes (the
title's, the game pad lost overlay's, the menu pages'; the removed
`--legacy=pause` kept the game pad lost menu's legacy drawing too). With the
menu's, the stores' and the riddles' flags (below) they drew exactly as
before phase 4.2. Closing phase 4.2 removed them (above).

**Dev only:** a deterministic run (`--seed`) dates a slot it saved by the
game clock from 1 Jan 2000 (`SaveSlots.note_saved`, called by
`Save.saveGame`), so a slot list with a saved slot or the autosave shows the
same dates in every run; normal runs show the file's local time as before.

### The menu (phase 4.2's rollout)

`MainMenu` and its pages (`StartPage`, `EquipPage`, `DeckPage`, `MapPage`,
`HelpPage`, `TutorialPage`) are converted through step B. `MainMenu.draw`
is unchanged (`setColor(1)`, `setAlphaFunc(.02)`: every node's material is
that alpha test's canvas material, size 22, the page's `draw3D`, the mode
fade); each page's `draw3D` shows, where it drew each part, the node of
that part (`UiOrder.show`, UI layer, pooled per scene and occurrence).
The legacy pages, `MenuNode` (the cursor), `GameAction` (the key repeat),
the deck page's `Animator` and the saving box's `Scheduler` timers stay in
charge. The status and bestiary pages were unreachable (plan Appendix) and
are removed (closing phase 4.2): `StatusPage` holds the status line's and
the item's twins only.

**Nodes** (`scenes/ui/`; legacy screen pixels; the shared ones first):

```
MenuBackground (Control)            drawStandard: back.jpg, then the layout's pieces in its order
├── Back (TextureRect)              res/Menu/back.jpg (none for a store)
└── Pieces (ImageList)              res/Menu/Pieces/<n>.png at AbstractPage.pos[n]
MenuTitle (Control)                 a page's title line
└── Line (BaselineLabel MenuText22, at 800, 54)
MenuInfo (Control)                  StartPage.drawInfo: gold, steps, time (a store's own three lines)
└── First, Second, Third (BaselineLabel MenuText22, at 800, 648 / 689 / 730)
MenuThumbnail (Control)             StartPage.drawScreenShot
├── Shot (TextureRect, 800, 428)    the screenshot of the mode the menu was opened from (183 x 137)
└── Frame (TextureRect, 800, 428)   res/Menu/frame.png
HelpLine (Control)                  a page's drawHelp: icons (TextureRect) and labels (BaselineLabel)
                                    as children in the order drawn (HelpLineCapture records them)
MenuText (Control)                  a page's own lines (the deck titles, the difficulty text, "Explored")
└── Lines (LabelList)
MenuBox (Control)                   the saving box (drawConfirmBuyDialog; a store's confirm box later)
├── Piece (TextureRect)             res/Menu/Pieces/1.png
└── Lines (LabelList)
MenuList (Control)                  a MenuNode list and its variants (above)
├── Choices (LabelList)             names, prices, numbers, equipment (MenuChoice<size>)
├── Hand (TextureRect)
└── ScrollBar (PageScrollBar)       when the list overflows its bounding box
PageScrollBar (Control)             MenuScrollBar.draw (a list's; the deck page's two)
└── Top, Ball, Bottom (TextureRect, scaled 0.4)
StatusLine (Control, y = the line's offset)   StatusPage.drawTop; layout MenuValues.STATUS_X/Y
├── Portrait (TextureRect, 54, 28)
├── Name, Class, Level, Hp, OffLabel, DefLabel (BaselineLabel MenuText22)
└── OffSlots, DefSlots (ImageList, 307, 53 / 93; slot_distance 50)   in the comparison's tints
EquipStatus (Control)               EquipPage.drawStatus
├── Top (StatusLine)                compared with the item
├── Attributes                      twelve BaselineLabels at the table's places
└── Changes (LabelList)             "12 +3": black at the value, red or green 1 px up and left
EquipItem (Control, y = 324)        StatusPage.drawEquip: Picture, Name, OffLabel, DefLabel, Slots
                                    (the weapons' row or the other: slot_rows), Lines (eight)
DeckView (Control)                  Deck.drawDeck
├── Cards                           a CardView per card drawn (the current one last, larger)
└── Hand (TextureRect, hand2.png)
CardView (Control)                  AbstractCard.drawCard: a deck's card; a flying card on its own
├── Images (ImageList)              the picture (colour or grey) and the level's balls
└── Index (LabelList)               the card store's number over its shadow (CardIndex, CardIndexCurrent)
Automap (Control)                   LabyrinthMap.draw: one floor, or every floor of the overview
└── Floors                          an AutomapFloor per floor, in drawing order
AutomapFloor (Control)
├── Names (LabelList)               the floor's name, centred (AutomapFloorName 24, AutomapFloorTitle 34);
│                                   on the player's floor green over a black shadow
└── Zoom (Node2D)                   the modelview the floor is drawn under (the overview's third)
    └── Cells (ImageList)           the pieces, icons and arrow in the floor's space
```

**The frame of each page** (all UI; the mode fade and "Paused" after it on
Transition):

| Page | Nodes, in the frame's order |
|---|---|
| StartPage | MenuBackground, MenuList (the root, Key Items or the Save list; the character select as three: the root's lines before the active child, the character list (only its hand), the rest), MenuTitle, SlotDates (the Save list's dates under each slot: `SaveSlots.show_dates_under`), StatusLine per character, MenuThumbnail, MenuInfo, MenuBox (while saving) |
| EquipPage | MenuBackground, EquipStatus, EquipItem (the current item), MenuList (the slots), MenuList (the equipment list), MenuTitle, MenuInfo, HelpLine |
| DeckPage | MenuBackground, MenuText (the decks' titles, at startText's alpha), DeckView × 2 (the passive deck at alpha .5 while editing), MenuTitle, MenuList, CardInfo (phase 3) and a StatusLine when no card is current, PageScrollBar × 2, a CardView per flying card, HelpLine |
| MapPage | MenuBackground, MenuTitle, MenuList, Automap, HelpLine, MenuText ("Explored"), MenuThumbnail, MenuInfo |
| HelpPage | MenuBackground, MenuTitle, MenuList (the options or the difficulty list), MenuText (the difficulty's text), MenuInfo, HelpLine |
| TutorialPage | MenuBackground, MenuTitle, MenuList, StatusLine per character, MenuThumbnail, MenuInfo, Tutorial (phase 3) |

**Step B.** At each call site the page calls a twin (until phase 4.2
closed, with its flag the legacy drawing): `AbstractPage.drawStandard` →
`show_standard` (`place_menu_background_static`), `draw_title`,
`MenuNode.show_children_freely` (`show_children`, `show_all_children`),
`draw_help` (the page's own `drawHelp`
run against a `HelpLineCapture`, which stands in for Graphics as
`DungeonQuads` does: it makes the binds and `setColor(color)` on the real
Graphics and records the icons and labels), `show_lines`;
`StartPage.draw_screen_shot`, `draw_info`, `_show_saving_box`;
`StatusPage.show_top` (`place_top`), `show_equip`;
`EquipPage.show_status`; `Deck.show_deck` (`place_deck`,
`AbstractCard.place_at`); `MenuScrollBar.show_bar` (`place_bar`);
`DeckPage.Animator.show_card`; `MapPage._show_all` and `_show_single`
(`LabyrinthMap.place_map`, `LabyrinthNode.place_in_map`);
`HelpPage._show_difficulty`; `SaveSlots.show_dates_under`. Images are placed
by `Graphics.place_image` (drawImage without the drawing: the bind, the
quad's rect as `GameTexture.drawPart` rounds it, the current colour),
centred ones by `place_centered_image`. Every state change of the drawing
is kept in its order (the facts are in plan 9.2): the cursor fix-up, the
text colours and sizes, drawString's `setColor(color)` (also for an empty
string), `StatusPage`'s static `y` shifted by the offset and replaced by its
copy, `isAlive`, the slots' image colours, `BUTTON_ICONS` loaded on first
use, the deck page's `setImageColor(.5)` until the title's drawString,
`drawDeck`'s bold font turned off, the automap's colours and font sizes and
a chest's first map image (a Database write), the overview's matrix calls,
the scroll bars' lazy init and `loadIdentity`, `startText`'s alpha.

**The automap's transform.** The overview draws every floor under the
page's modelview (`translate(25, 80)`, `scale(1/3)`, a translate per
floor): its images go through the modelview on the CPU
(`Graphics._emit2D`), its text does not. The cells are small textures (27
px at 1.4 times, at a third), the kind whose corners Godot's own transforms
rounded differently under a cutscene zoom (plan 12: the emotion bubbles).
Here they do not: the floor's images are `Graphics.place_image`'s rects in
the floor's space, as TextureRects under a `Node2D` (`Zoom`) whose
transform is the modelview (`Graphics.modelview_2d`, as `CutsceneImage`),
and every automap shot is identical (all six places of a floor in the
overview, and single floors). A version that drew each image as the legacy
quad (`Graphics.screen_points` and `canvas_item_add_triangle_array`, as
`EmotionBubble`) was identical too; the TextureRects are the scene a later
step can keep.

**The stores** show the shared nodes with their own state (below, "The
stores").

**Flags (removed)**: `menu_frame`, `menu_list`, `menu_text`, `status`,
`deck`, `automap`, one per kind of part, so that the stores used the same
flags for the parts they share; with all of them (and the pilot's `title`
and `game_over`, the stores' `dim` and `bless`, the riddles' `riddle`) the
frame was drawn exactly as before phase 4.2. Closing phase 4.2 removed them.

**Still legacy** in the menu: the state, the input and the timing (step C:
decision 3, phase 4.3's input wrapper); the `draw(g)` methods themselves
(the twins run there); the mode fade, "Paused", the card info and the
tutorials are phase 3's nodes. Nothing of a menu page is drawn through
`Graphics`. The pooled nodes keep their last textures after the menu is left
(back.jpg, the pieces and the cards are loaded permanently anyway; the
thumbnail is 183 x 137): nothing to release.

### The stores (phase 4.2's rollout)

The Weapon Store, the card store, the Inn and the Church (`Building`,
`AbstractStore` and the four stores; `Door` draws nothing) are converted
through step B with the menu's nodes and three new ones. `Building.draw` is
unchanged (`setColor(1)`, size 22, `setAlphaFunc(.02)`, black text; then
`drawStandard`, the store's `draw3D` and the mode fade); each part is
shown, where it was drawn, by its node on the UI layer (`UiOrder.show`,
pooled per scene and occurrence). The stores keep the state, the input and
the timing: the menus (`MenuNode`, `GameAction`), the decks and the merge
map, the Church's markers, its blessing's swing (`Church.update`) and its
saving coroutine, the Inn's prize and its seven seconds after a rest.

**New nodes** (`scenes/ui/`; legacy screen pixels):

```
LevelBar (Control)                  LevelUpBar's images, each over its part of the bar: the
                                    legacy quads (Graphics.place_image_part's corners and
                                    texture coordinates, two triangles each, as EmotionBubble);
                                    also a riddle's scaled image ("The riddles" below)
BlessPage (Control)                 the Church's bless page between its pieces and its list
├── Cost (BaselineLabel Text30, 560, 360)
├── Rows                            a BlessRow per character
├── Words (LabelList)               the help text's rows (HelpText: black words, coloured ones
│                                   over a black shadow)
├── Icons (ImageList)               their icons (bless.help has none)
└── Total (LabelList)               "Total cost: " and the sum
BlessRow (Control)                  a character's row
├── Cost (BaselineLabel Text26, 560, y)
├── Bar (LevelBar)                  the empty bar, the blue bar to the low mark in white and from
│                                   it to the high mark in green, the overlay to the high mark
└── Hands (ImageList)               the current row's markers: a dimmed hand once at alpha .3, the
                                    other twice (white, then its colour at .3); the blessing's
                                    swinging hand
```

The confirm dim is the Fade node (section 12) on the UI layer
(`Graphics.show_fade(.5, UiOrder.UI)`): the box and its list come
after it in the frame, and a node of the UI layer after one of Transition
would be drawn under it. The merge preview is two `CardView`s
(`AbstractCard.place_at` with the next level for the second) around a
`MenuText` ("x 5 merges to" at size 40, `Text40`).

**The frame of each store** (all UI; the mode fade and "Paused" after it on
Transition):

| Store, state | Nodes, in the frame's order |
|---|---|
| Every store (`drawStandard`) | MenuBackground (the store's background, no pieces), Dialog (the keeper's, phase 3) when shown, MenuBackground (the keeper, then the pieces of the store's mask), then the store's own nodes |
| Weapon Store, a list | MenuList (the root, or the Buy/Sell categories; an equipment list: price + `down`, the sell lists in their bounding boxes with a `PageScrollBar`), MenuList (the categories beside an equipment list), MenuTitle, EquipStatus and EquipItem and MenuInfo ("Equipped/Total/Gold") beside an equipment list |
| Weapon Store, a confirm | the above, then Fade (UI, .5), MenuBox (piece 14: the name and its price right-aligned to 630, or "<name>: <price> gp" for a sale; piece 3: "You can't afford that!", "No one can equip that."), MenuList (Equip/Put in inventory/Cancel, Keep/Sell, OK) |
| Card store, root | MenuList, MenuTitle |
| Card store, buy page | MenuList, MenuTitle, DeckView (the stock: large cards, the current one at 1.2, the unaffordable grey), CardInfo (phase 3, at −23), MenuInfo ("Stocked/Price/Gold"), PageScrollBar (more than two lines) |
| Card store, merge page | MenuList, MenuTitle, MenuBackground (pieces 13 and 12), DeckView (the merge deck with its numbers over their shadows in bold 26, the current card's 28), PageScrollBar (more than two lines), CardView, MenuText, CardView (the preview, when there is a current card), MenuInfo |
| Card store, a confirm | the page, then Fade, MenuBox, MenuList (Buy card/Cancel, Merge cards/Cancel, OK) |
| Inn | MenuTitle, MenuInfo (gold, steps, time), MenuList (price; the trade list in its bounding box), then Fade, MenuBox, MenuList (the rest confirm) or SignBox and CardInfo (the prize, phase 3) |
| Church, a list | MenuList (the root or the save list), SlotDates (the save list's dates under each slot), MenuTitle, Tutorial (phase 3) |
| Church, bless page | MenuBackground (pieces 6 and 5), BlessPage, MenuList (the bless list at size 26), MenuBackground (piece 3), MenuInfo, HelpLine, MenuList (the root list), MenuTitle |
| Every store's tutorial | the store's nodes, then Tutorial (phase 3) |

**Step B.** At each call site the store calls the twin (until phase 4.2
closed, with the part's flag the legacy drawing): `Building.show_standard`
(`Graphics.place_image`, `place_centered_image`,
`AbstractPage.place_menu_background_static` with the mask,
`AbstractPage.show_pieces`); `MenuNode.show_children_freely` (and
`show_children`, `show_all_children`), `AbstractPage.draw_title`,
`draw_help`; `StartPage.draw_info` and `show_info` (the Weapon Store's and
the card store's own lines); `EquipPage.show_status`, `show_equip`;
`Deck.show_deck`, `MenuScrollBar.show_bar`, `CardStore._show_merge_preview`;
the dim (`Graphics.show_fade(.5, UiOrder.UI)`),
`AbstractStore._show_confirm_box` and `show_box` (the box: the piece's bind,
drawString's `setColor(color)`);
`SaveSlots.show_dates_under`; `Church._show_bless` (drawStringSetSize's
sizes, `totalCost` summed: CROSS on "Done" reads it, the markers' positions,
`LevelUpBar.place_static`'s colours and binds, `drawHand`'s colours through
`MenuHand.place_hand_image` and `place_hand_with_color`,
`HelpText.place_top_layer`'s sizes and colours, startText and finishText).
Every state change of the drawing is kept in its order (plan 9.2, "Results
of the stores"): the cursor fix-up and its sound, the scroll bars' lazy
init and `loadIdentity`, `drawDeck`'s bold font turned off, the dim's colour
and the fade image's bind, `setColor(1)` after it, the merge preview's size
40 and back.

**Image parts.** `LevelUpBar` draws parts of its images:
`drawImage(name, x, y, 200, 20, scale, percent)` (`GameTexture.drawPart`: the
quad from x to x + 200 × scale × percent, its corners truncated, the
texture's u from 0 to percent) and `drawImage(name, x, y, 200, 20, scale,
low, high)` (`drawPartRange`: from x + 200 × scale × low, u from low to
high). `Graphics.place_image_part` returns the quad and its texture
coordinates; `LevelBar` draws each part as the legacy quad (the same
`canvas_item_add_triangle_array` call with the same corners, coordinates and
colour: exact by construction, as `EmotionBubble`). A TextureRect of the
rect with an AtlasTexture of the part's region, tried first, drew the bars'
antialiased left ends up to 5/255 apart (17/255 on one pixel; plan 9.2). A
part without width draws nothing either way.

**Flags (removed)**: the menu's flags for the parts the stores share with
it (`menu_frame`: the background, the keeper and the pieces, the title, the
info lines, the merge and bless pages' pieces and the help line;
`menu_list`: every list; `status`: the Weapon Store's status and item;
`deck`: the decks, their scroll bars and the merge preview; `menu_text`: the
confirm boxes and the save list's dates) and two of their own: `dim` (the
confirm boxes' dims) and `bless` (the bless page's costs, bars, markers,
help text and total). With all of them on the frame was drawn exactly as
before the stores' part. Closing phase 4.2 removed them, with
`CardStore.drawMergedCard` (never called) and the Church's "Resurrect"
branch (no menu entry).

**Still legacy** in the stores: the state, the input and the timing (step
C); the `draw(g)` methods (the twins run there). The keeper's dialog, the
card info, the tutorials, the Inn's prize message, the mode fade and
"Paused" are phase 3's nodes. Nothing of a store is drawn through
`Graphics`.
The pooled nodes keep their last textures after a store is left: the last
store's background (1024 × 768, about 3 MB as a texture) and keeper, which
`ImageHandler` loads per place (`addToCurrentLoadOnUse`), stay referenced
by the two `MenuBackground` nodes until the next store or the menu replaces
them; the pieces, cards, hands and bars are loaded permanently. A few MB:
nothing to release.

### The riddles (phase 4.2's rollout)

The riddles of `src/miniGames` (a dungeon `riddle` object makes one the
labyrinth's `labDrawable`: `Labyrinth.enterRiddle`) are converted through
step B: `RiddleGame` (an image), `Puzzle`, `RubicsPuzzle` and
`RubicsPuzzle19` (tiles and a marker), `AegisRiddle` and `GriveraRiddle`
(pages of centred lines), `HateRiddle` (a number pad and its hand),
`CesadurRiddle` (an anagram: four words, a letter pool, two hands and a help
line); `RotatePuzzle` (unused: plan Appendix) inherits `Puzzle`'s drawing
and its nodes. A riddle draws nothing in 3D (its `draw` is empty): all of
it is its top layer, which `Labyrinth.draw`
calls after the minimap and its dialog's slot (no dialog, mission or
top-layer item is ever shown with a riddle: plan 9.2) and before the mode
fade. The riddles keep the state, the input and the timing: the fade (per
update, .1 up and .12 down, each step a 32-bit float as the Java computes
it: plan Appendix), the cursors, the tiles' moves, Cesadur's words and undo
stack, Hate's code, the solved status (the hinder doors). No new node: a
riddle's parts are the stores' and the menu's nodes fed with the riddle's
state (`LevelBar` for the scaled image), each shown where it was drawn (`UiOrder.show`, the UI layer,
pooled per scene and occurrence; the nodes keep no reference to a riddle or
the labyrinth).

| Riddle | Nodes, in the frame's order (after the floor's scene, its weather's front pass and the minimap; before the mode fade, "Paused" and "game pad lost" on Transition) |
|---|---|
| Every riddle | Fade (the dim: `show_fade(1 − fade × image alpha, UI_LAYER)`, the fade mode's image (black) at alpha fade × .3; none at fade 0), LevelBar (the image at its scale, tinted `(1, 1, 1, fade)`, as its legacy quad: `RiddleLoaderImage.place`, the whole image as a part of percent 1, `Graphics.place_image_part`) |
| Puzzle, RubicsPuzzle, RubicsPuzzle19 | MenuBackground (the tiles, `Tile.place`, at the fade; a Puzzle's free slot has no image), MenuBackground (the marker: `NxNsingle.png` round the cursor's tile, or `NxNhorizontal.png` / `NxNvertical.png` over its row or column) |
| AegisRiddle, GriveraRiddle | MenuText (the page's lines centred at 512, `Text28`, black at alpha 1 (Aegis) or at the fade (Grivera); none on the way out) |
| HateRiddle | MenuText (the nine digits and the code centred at 512, `Text36`, black at the fade), MenuBackground (the hand) |
| CesadurRiddle | MenuText (the four words' letters and the "__" under each), MenuText (the letter pool), both black at the labyrinth's fade value and the size earlier drawing left (24 in every probed frame); MenuBackground (the letter hand, then the word hand; a dimmed one at alpha .3); HelpLine (four button icons and their labels) |

**Step B.** At each call site the riddle calls the twin (until phase 4.2
closed, with the part's flag the legacy drawing): the dim
(`Graphics.show_fade(1 − fade × image alpha, UiOrder.UI)`: the stores'
confirm dim's node); a `LevelBar` with the
image's quad (`RiddleLoaderImage.place`: a TextureRect of the image scaled by
1.12, 1.2 or 1.7 drew a few pixels 1/255 apart, one 18/255, while the 1:1
images match to the bit; the stores' `LevelBar` draws the legacy quads of
image parts, and a whole image is a part of percent 1);
`AbstractPage.show_pieces` with `Graphics.place_image`'s images (the tiles,
the markers, the hands through `MenuHand.place_hand_image`, all at 1:1);
`AbstractPage.show_lines` with `RiddleGame.multi_line` and
`multi_centered_line` (a line `drawMultiString` or `drawMultiCenteredText`
would draw now: the font size, the text colour at `startText`'s alpha, the
font; centred by `BaselineLabel`'s alignment, which rounds as
`calcAlignCenter`); `AbstractPage.draw_help` (Cesadur's own `drawHelp` run
against a `HelpLineCapture`). Every state change of the drawing is kept in
its order: the dim's colour and the fade image's bind, `setColor(1, 1, 1,
fade)`, each image's bind, the font sizes 28 and 36, the black text colour,
`startText` and `finishText` (its `setColor(color)`), Cesadur's
`setColor(0, 0, 0, 1)` and `setColor(0, 0, 0, .3)` (the GL colour, which the
port's text ignores: its letter pool is drawn at the same alpha as its
words), the hands' `dim(.3)` and `dim(1)`, the help's `setColor(color)`
after each label. A riddle's draw changes no game state. The state it leaves
(the colour `(1, 1, 1, fade)` after an image or a puzzle, `(1, 1, 1, 1)`
after the text kinds, the sizes 28 and 36, black text) carries into the next
frame, whose 2D sets its own before drawing (plan 9.2).

**Flags (removed)**: `dim` (the dim, as the stores' confirm dims),
`menu_frame` (Cesadur's help line, as the menu's) and `riddle` (the image,
the tiles and markers, the texts, the hands). With all three (and every
other phase 4.2 flag) the frame was drawn exactly as before. Closing phase
4.2 removed them.

**Still legacy** in the riddles: the state, the input and the timing (step
C: decision 3; decision 6 for the fade; phase 4.3's input wrapper); the
`drawTopLayer` methods (the twins run there). Nothing of a riddle is drawn
through `Graphics`. The
pooled nodes keep their last textures (the last riddle's image and tiles,
which `ImageHandler` loads for the place): a few MB, nothing to release.

## 15. The battle (phase 4.4)

A battle is drawn inside another mode's frame: in a labyrinth it is the
`labDrawable` (`Labyrinth.enterBattle`), in a boss battle area of its own
(Serphia, Menthu, Memory Salmonman) `BossBattleArea.bm`. Its 3D part
(`BattleManager.draw`: the enemy, the info panels, the deck and hand, the
legend's gradient and lines, the card effects, the attack texts) was drawn
through the 3D bridge (section 10) and is converted part by part through
step B (phase 4.4's rollout, below: the enemy, the info panels, the deck and
the hand, the legend's gradient, the texts among the chunks with the
attack's background and the enemy's card, the card effects that are not
particles; the closing: the party's red screen, never visible). Its 2D top
layer (`BattleManager.drawTopLayer`, the pilot) is converted through step B: an enemy's red
flash, the result screen, the spoils screen with its level-up bars and the
legend's button icons. Since phase 5's battle part (the end of this
section) no part of a battle calls `Graphics`: where this section names a
`Graphics` call of a twin, the twin now makes it on its `BattleDrawState`,
and its nodes are the battle's scene's (`BattleLayers`). The legacy objects keep the state, the input and the
timing: the battle's modes, the spoils screen's steps (a `Scheduler` tick
every 700 ms, CROSS skips ahead) and its bars' counting (per update), the
legend's slide (`Hideable.update`, per update), the enemy's hide timer (200
ms, `TimeHideable`). No new scene: the parts are nodes the menu, the stores
and the riddles built, fed with the battle's state and shown where each was
drawn (`UiOrder.show`, the UI layer, pooled per scene and occurrence;
the nodes keep no reference to the battle).

**The frame** (plan 9.4, "Results of the pilot", has the facts). In a
labyrinth: the floor's scene, the weather's back pass, the battle's 3D (with
2D text among its chunks), the weather's front pass (`show_weather_over`),
the minimap (`MinimapPart` nodes), then in 2D the mission (a node), the dialog
and card info (nodes: a boss's words), the battle's top layer, the floor's
top-layer items (none in any probed battle frame), the mode fade (Transition)
and "Paused" or "game pad lost" (Transition). In a boss area: the battle's
3D (SubViewport chunks: the area sets no `use_scene_3d`), the dialog and
card info, the top layer, the fade. The top layer, all on UI:

| Part (in the frame's order) | Node | Twin (where the drawing was) |
|---|---|---|
| An enemy's red flash while a critical hit hides it (`BattleEnemy.drawTopLayer`) | Fade (`show_colour`: `(.8, 0, 0, .5)`) | `BattleEnemy.drawTopLayer` (`Graphics.show_fade_colour_white(.8, 0, 0, .5, UI_LAYER)` until phase 5) |
| The result screen (RESULT mode, `ResultScreen.drawResult`) | Fade (the dim, `show_fade(.5, UI_LAYER)`), LevelBar (`resultBack.png` at 1.1 as its legacy quad), MenuText (the labels, the names and the values, each over its shadow, size 26), a CardView per played card (at 0.7) | `ResultScreen.drawResult` (the twin `_show_result` until the closing took its place: `ResultScreenBase.show_background`, `shadow_lines`, `value_lines`, `AbstractCard.place_at`) |
| The spoils screen (SPOILS mode, `SpoilsScreen.drawSpoils`) | Fade, LevelBar (the background), then per character shown alive: MenuText (the lines up to its experience line), LevelBar (its bar: `emptyBar.png` whole, `blueBar.png` and `overlay.png` to its percent; red and full at the class's last level), and so on; a MenuText with the rest (its name, the dead in red, "You found …") | `SpoilsScreen._show_spoil`, `_show_bar` (`LevelUpBar.place`) |
| The legend's six button icons (`Legend.drawTopLayer`, every frame: off the screen at x −190 while it is hidden, sliding by 20 px an update) | MenuBackground (no back, the icons as pieces at 1:1) | `Legend._show_icons` (`Graphics.place_image`, `AbstractPage.show_pieces`) |
| The tutorial (phase 3's node, over the icons on a battle's first turns) | Tutorial | `Tutorial.show_page` |

The dim of a screen and the flash are Fade nodes on UI, not Transition: the
screen's lines, the icons and the tutorial are UI nodes drawn after them
(the levels only rise in a frame, section 12). The background is drawn as
its legacy quad (`Graphics.place_image_part` with percent 1, a `LevelBar`),
as the riddles' scaled images: a TextureRect of an image scaled up rounds a
few pixels 1/255 apart (plan 12). A screen's lines go to one `MenuText` in
drawing order (each `drawWithShadow` is two entries: the shadow 1 px down
and to the right in black, then the line), split where a bar is drawn
between them; nothing a line could overlap comes between its entries.

**Step B.** Each twin makes the drawing's state changes in the same order
(the facts are in plan 9.4): the flash's colour, the white fade image's bind
and the colour set back to white; the dim's colour (the fade colour at .5)
and the fade image's bind, `setColor(1)`, the background's bind; the font
size 26 (the font as earlier drawing left it: plain in every probed frame);
each line's text colours and drawString's `setColor(color)`
(`Graphics.place_with_shadow`, `place_value_with_shadow`: a value in its
colour when above 0, else white); the cards' binds; the bars' lazy creation
and percent (read only by their drawing), the Java `LevelUpBar.draw`'s red
`setImageColor` and `setColor(1)` (`LevelUpBar.place`); the legend's `setColor(1)` and binds. No
draw of the top layer changes game state. Each node takes the material of
the 2D state where its part was drawn (`Graphics.canvas_material`: the
alpha test the frame left, `GREATER 0`, `GEQUAL .01` or `GREATER .1`).

**Flags (removed).** `--legacy=battle_screens` (the result and spoils
screens), `battle_flash` and `battle_legend` kept the top layer's legacy
drawing until phase 4.4 closed (2026-11-22, plan 9.4; section 7).

**Still legacy** in a battle: the state, the input and the timing (step C:
below, "After the closing"). Nothing of the top layer is drawn through
`Graphics` (plan 9.4); the clock (`Clock`, "Fleeing" and the time bar) had
no caller, nor in the Java, and is deleted with its `TimeBar`. The pooled nodes keep
their last textures (`resultBack.png`, the bars, the icons, the last played
cards: loaded permanently): nothing to release.

**Dev only:** the console's `exp <amount> [who]` gives party members
experience as a won battle does, level after level (a character at the last
level of a class: "Max level" on the next spoils screen), and `drop <item>`
makes the enemies of the battle going on drop an item (no enemy's data has a
drop: "You found …" is shown no other way). Parity cases `battle_result`,
`battle_spoils`, `battle_spoils_skip`, `battle_flash`.

### The battle's 3D (phase 4.4's rollout)

`BattleManager.draw` draws the battle's 3D through the 3D bridge (section
10): in a labyrinth its batches up to the frame's first 2D (the attack name
while it shows, else the deck's text, else the legend's lines) are in the floor scene's chunk
(`GLBackend.scene_3d`: MeshInstance3D children of the scene's Legacy node,
in the floor's World3D, sorting offsets from 1e6), the rest in SubViewport
chunks; in a boss area (Serphia, Menthu, Memory Salmonman: no
`use_scene_3d`) all of it is SubViewport chunks. Plan 9.4 has the parts, the
chunks and the batches. The rollout converts the 3D part by part through
step B, each part a node of `scenes/battle/` shown in the chunk and the batch
slot its batches had (`Graphics.show_node`, as the effects' GPU particles of
section 11 and the minimap's `MinimapPart`); the texts among the chunks (part
4) are UI nodes in the frame's 2D order where each was drawn
(`Graphics.show_ui`, as the top layer's). Since step C's part 6 the battle's
scene places all of them itself, in the same layers and slots (`BattleLayers`,
"Part 6" below: the chunks named here are its layers); `Battle.tscn` under the
camera rig waits for decision 8's change of the order (plan 13).

| Part | Node | Twin | Flag (removed by the closing) |
|---|---|---|---|
| The enemy's frame (`BattleEnemy.draw`'s `drawTex`) and slice (`drawSlice`: two quads) | `EnemyView` (`scenes/battle/EnemyView.tscn`, a MeshInstance3D): the quad, or the slice's two, in eye space, in GLBackend's material of the render state where they were drawn | `BattleEnemy._show_frame`, `_show_slice`, `_show_view` | `battle_enemy` |
| The info panels (`CharacterRow.draw`, the enemy row's `CreatureRow.draw`): each row's gradient (`drawBack`), then per creature its portrait (a party member's), its progress bar (the empty bar, the fill, the overlay), its info texture, its element icon (an enemy's), its boosts' cards | `PanelQuad` (`scenes/battle/PanelQuad.tscn`, a MeshInstance3D) per legacy batch: its quad (or the batch's quads) in eye space, in GLBackend's material of the render state there | `CharacterRow.drawBack`, `EnemyRow.drawBack` (`Graphics.place_gradient`), `Creature3D._show_panel`, `_show_image`, `_show_elements`, `_show_boosts`, `BattleProgressBar.show_bar`, `CreatureRow.show_panel_quad` | `battle_panels` |
| The deck (`GLDeck.draw`, the party member with the turn): the weapon's mode icon and slots (`GLSlot.draw`: one side, turning), its cards; the hand's slots and the save slot (`AbstractDeck.draw`); the shown cards, the pointer, the saved card, the pile's top card (`GLCard.draw`: the picture and the level's balls, the back while turning or on the pile); the gradient; `GLSlot.initDraw`'s stray quads (a battle's first frame) | `PanelQuad` per legacy batch | `GLSlot.draw`, `initDraw` (`Object2D.show_tex`), `AbstractDeck._show_slots`, `drawHand`, `GLCard._show_card`, `_show_card_draw_list`, the gradient in `GLDeck.draw` (`Graphics.place_gradient`); `BattleLayers.show_quad` | `battle_deck` |
| The target hand (`GLHand.draw`: `hand1.png`, turned by −90 degrees on a party member) | `PanelQuad` | `GLHand.draw` (`show_tex`) | `battle_deck` |
| The legend's gradient (`Legend.draw`, every frame) | `PanelQuad` | `Legend.draw` (`place_gradient`) | `battle_legend_back` |
| The attack's background and the enemy's card (`AttackBackground.draw`, `EnemyCard.draw`: every frame, off the screen while hidden; their `initDraw` quads) | `PanelQuad` per legacy batch | `show_tex` in their `draw` and `initDraw` | `battle_enemy_quads` |
| An enemy's attack name (`Attack.draw`: two `drawWithShadow`, a black copy then the white line) | `ShadowText` ×2, on UI | `Attack._show_with_shadow` (`Graphics.place_with_shadow`) | `battle_attack_name` |
| The deck's lines (`GLDeck.draw`, while cards are shown) | `MenuText`, on UI | `GLDeck._show_lines` (`Graphics.place_multi_string`, `place_multi_centered_text`) | `battle_deck_text` |
| The legend's lines (`Legend.draw`, every frame) | `MenuText`, on UI | `Legend._show_lines` (`place_multi_string`) | `battle_legend_text` |
| The attack texts (`AttackText.draw`, from `BattleScene.draw` and, during ANIMATE, `Animation.draw`) | `AttackTexts` (`scenes/ui/AttackTexts.tscn`), on UI | `AttackText._show_texts` (`AttackTextText.place_text`, `AttackText.place_3d_text`) | `battle_attack_text` |
| The card effects that are not particles (`ParticleSystemPacket.draw` from `Animation.draw`, or from `BattleEnemy.draw` for an enemy's attack frame): Demolish's lit spheres (`SphereParticleSystem`, `SphereParticle.drawParticle`: `gluSphere`), Death's image (`ImageParticleSystem`), Slow's clock and hands (`SlowParticleSystem`) | `SphereView` per sphere (`scenes/battle/SphereView.gd`, its mesh built once: step C's part 6); `PanelQuad` per legacy batch for the image, the clock and each hand | `SphereParticle.show_particle` (`BattleLayers.show_sphere`), `Particle.show_particle` (`Graphics.place_centered_current_2d`, `BattleLayers.show_quad`) from the three systems' `draw` | `battle_effect_draw` |
| The party's red screen (`Character3D.draw` while a critical hit hides a party member: a 1024 × 768 white image in red at .5 at z 0, behind the near plane) | `PanelQuad` | `Character3D._show_red_screen` (the closing; `Graphics.skip_image`, `place_quad`, `BattleLayers.show_quad`) | — |

**The enemy.** One `BattleEnemy` per battle draws the image (the other
enemies of a group are logic only). Its batch is the first of its chunk in
every frame but a battle's first (`initDraw`'s stray quads come first):
`S:0` on a floor, the first batch of the first SubViewport in a boss area;
nothing merges into it, the slice's second quad merges into its first. Its
render state is never additive or opaque, with the depth test and write on,
back faces culled, unlit, the floor's fog (on the floors with fog), and the
alpha test the previous frame left (`GREATER 0`, `GREATER .1` or
`GEQUAL .01`): the node takes the material `Graphics.material_3d` gives where
the quads were (`GLBackend.material_3d` of `render_state_3d`), so it follows
any of them. The twins make the drawing's state changes in the same order:
`drawTex`'s bind and last texture coordinate (`Utils3D.draw3D`); the slice's
`xsSpeed`, `xs`, `test1`, `test2` (per draw), `setColor4(usedColor, life)`,
the matrix push and pop, both binds and the last texture coordinate; `life
-= sliceFade` stays in `draw`. The node gets the corners as the vertices
would have been emitted (`Graphics.eye_points`: through the modelview, so
the shake, the rise and the enemy's depth are in them), the current colour
and the normal in eye space (`eye_normal`) and the texture coordinates of the
legacy quads; GL_QUADS' triangles (0, 1, 2, 0, 2, 3). The node is kept from
frame to frame (`show_node`, keyed by the enemy's instance id) and freed in a
frame the enemy is not drawn (killed or hidden by a hit). Its particle
systems are section 11's GPU nodes; the attack name, `AttackBackground` and
`EnemyCard` are part 4's (below).

**The info panels** (part 2). The character row (`CharacterRow.draw`: its
gradient unless the battle is a boss's, then per party member) and the enemy
row (`CreatureRow.draw`: its gradient, its height by the enemy count, then
per enemy) follow `EnemyCard` in the same chunk, and their batches are
contiguous in every frame: the character row 0 to 27 batches, the enemy row
1 to 13. One legacy batch per quad (each part has its own texture: the
portrait, `emptyBar.png`, `white.png`, `overlay.png`, the creature's info
texture, `Elements/<n>.png`, `Cards/<n>.png`; the gradients none), except
that the enemy row's gradient merges into the character row's when no party
member is drawn (an attack on all hides the three for 150 ms: 117 probed
frames). Each batch is a `PanelQuad`, shown through `show_node` in its slot
and keyed `[legacy object's instance id, part]` (`&"back"`, `&"image"`,
`&"bar"`, `&"bar_fill"`, `&"bar_overlay"`, `&"info"`, `&"element"`,
`[id, &"boost", i]`): one instance per batch, never one instance with a
surface per part (the parts overlap, and tied surfaces reorder, as the walls
did). `BattleLayers.show_quad` (part 2's `CreatureRow.show_panel_quad`,
shared since part 3 as `Utils3D.show_quad`, the battle's scene's since step
C's part 6) keeps the merge: a quad of the material of the last panel quad
shown, with nothing shown in the layer since (the frame, the layer, its slot
count; the chunk's batch count before), joins that node. The twins keep every state change of the drawing in its order: the
rows' slide (`Hideable.translate`), `setSupport`, the tint (`setColor(.75)`,
which sets `Graphics.color` too) and the creature's alpha, the matrix calls
(a party member with the turn translated and scaled, the info texture's and
the element's push, translate, scale, pop, the boosts' translations), the
binds (the element icon bound and drawn with the info texture's
coordinates, as the original), the colours (the bar's blue, green with
haste, red with slow, at the alpha; white at the alpha after it: the info
texture, the element and the boosts are drawn in it), the last texture
coordinate, `progressBar.update` in the draw, and the info texture's rebuild
in a creature's first draw (`mustUpdateText`; the rebuilds of
`BattleScene.draw` after a hit or the console's heal are not the panels'
drawing and stay where they are). The info texture stays the legacy Image
drawn by `GraphicHelp` (`GameTexture.updateImage` updates its ImageTexture in
place). `Graphics.place_quad` is a GL_QUADS quad without the drawing (the
material of the render state, the corners through the modelview, the
colours and the eye-space normals, the last texture coordinate left
current), `place_gradient` drawGradient's, `Utils3D.place_3d`,
`place_3d_coords` and `place_3d_part` `draw3D`'s and `draw3DPart`'s. The
render states met: never additive or opaque, depth test on (the rows are
drawn before `drawBattle` turns `ignore_depth_test` on), depth write on (off
after an effect's `endBlend`), back faces culled, unlit (lit in a boss
area's first frame), the floor's fog, the alpha test `GREATER 0` or
`GREATER .1`: the nodes take `material_3d` where the quads were. The party's
red screen (`Character3D.draw` while a critical hit hides a party member:
`loadIdentity`, `setImageColor(.7, 0, 0, .5)`, `drawImage` of a 1024 × 768
white image at z 0, behind the near plane, never visible; and the later
party members of the row drawn at z 0 after its `loadIdentity`, as hidden)
is a `PanelQuad` too since the closing (`Character3D._show_red_screen`: the
same state changes, the image's bind and last texture coordinate through
`Graphics.skip_image`, the quad `drawImage` draws through `place_quad`,
keyed `[id, &"red"]`); its case is `battle_crit`.

**The deck and the hand** (part 3). `BattleScene.draw` draws them with the
depth test off (`ignore_depth_test`, COTZ-011) after the panels, in every
mode but TALKING: the deck of the party member with the turn
(`currentDeck`; off the screen while hidden): the weapon (its slide; the
mode icon and each slot: `GLSlot.draw` steps its flip in the draw
(`update()`), then `loadIdentity`, `translate`, `rotate` about y and one
side: the front, or the back in the reverse winding once the flip is half
way; `setAlphaFunc(.5)`, the weapon's cards, `setAlphaFunc(0)`), the hand's
slots (`transball.png` each) and the save slot, the shown cards (the
selected one raised, the pointer under it), the saved card (raised, with the
pointer, when selected), the pile's top card, then while cards are shown the
gradient and the deck's lines (2D); then the target hand (while it shows;
turned on a party member) and the legend (every frame: its gradient, its
lines). A card (`GLCard.draw`: `loadIdentity`, `translate`, `rotate`)
draws its picture and its level's balls (one to three quads of one texture),
in colour, or gray when it fits no free slot (the balls stay in colour);
while it turns or lies on the pile both sides: the front, then the back; a
gray card its back first, then its gray front (as the original). The cards
move and turn in the battle's update (`updatePos`), not in the draw.

The deck's batches are contiguous in every frame (5 to 28, of 12 to 43
quads), after the enemy row's: on a floor in the scene chunk, while the
attack name shows in the first SubViewport after it, in a boss area in its
first SubViewport. The hand and the legend's gradient follow the deck's lines
in the next SubViewport (in the scene chunk, after the deck, when no card is
shown: the deck draws no lines then). Batches of several quads: a card's
balls, the hand's slots, weapon slots of one image, and the backs of two
cards turning side by side when the second one is gray; nothing merges
across the parts or with the panels. Each batch is a `PanelQuad` through
`BattleLayers.show_quad` (part 2's merge rule, shared), keyed `[legacy object's
instance id, part]` (a slot's `&"side"`, `&"init_front"`, `&"init_back"`;
the deck's `&"slot", i`, `&"save"`, `&"pointer"`, `&"back"`; a card's
`&"picture"`, `&"ball", i`, `&"back"`; the hand's `&"hand"`; the legend's
`&"back"`). The render states met: never additive or opaque; depth test
off, depth write on (off after an effect's `endBlend`), back faces culled,
unlit (lit in a boss area's first frame), the floor's fog; the alpha test
the frame's earlier drawing left (`GREATER 0`, or `GREATER .1` for the mode
icon and the slots in some frames), `GREATER .5` for the weapon's cards;
white; the gradients untextured, black at .8 at the top and .3 at the
bottom. The deck starts from white, `Graphics.color` 1 and the texture the
rows left bound; it leaves the alpha test `GREATER 0`, white and its last
quad's texture bound (mostly the pile's back). The twins keep every state
change in its order: the slides' translation, the slots' `update()`, every
matrix call (a turn is in the eye-space corners, `Graphics.place_quad`
through the modelview: the node has no transform), the binds and the last
texture coordinate (`Utils3D.place_3d`, `place_3d_backside`: the backside's
reverse winding, which the material's face culling hides or shows),
`GLWeapon`'s `setAlphaFunc` calls (untouched), the gradients' colours,
texture switch and matrix push and pop (`place_gradient`).
`GLSlot.initDraw` (each party member's deck in a battle's first frame,
through `Creature3D.initDraw`) draws both sides of the mode icon and of each
slot at the modelview the labyrinth left (behind the eye on most floors,
14 to 50 units in front with the depth test on on others, inside the near
plane in a boss area: no visible pixel where shot, `battle_deck_init`), in
the scene chunk or a boss area's SubViewport: nodes too (`show_tex`), so
that the batches after them keep their slots. The texts (the deck's and the legend's lines) are part 4's
nodes (below).

**The texts among the chunks and the two last quads** (part 4). Every 2D text
the battle's 3D drawing draws is a UI node now, shown by `Graphics.show_ui`
in the slot of the frame's 2D order where the text was drawn, in the material
of the 2D state there (`Graphics.canvas_material`: the alpha test `GREATER
.1` for the attack name, which `BattleEnemy.draw` sets before it; `GREATER 0`,
or `GEQUAL .01` after an effect's `endBlend`, for the others), with the text
state of the drawing (the font size, the plain font, the text colour at
`startText`'s alpha: the mode's fade value for the black copies, 1 after
`setTextColorAndApply(1, 1)`):

* the attack name: two `ShadowText` nodes (each `drawWithShadow` is one: the
  black copy 3 px down and to the right of a point sliding in from the other
  side, then the white line; each over its black shadow 1 px off), size 46;
  `Attack.pos` still steps by 60 px in the draw (a `NameSlide` since step
  C's part 3);
* the deck's lines: one `MenuText` with the card's name at 34, the pile's
  count at 50 (centred as `calcAlignCenter` places it, 5 px further left for
  10 to 19 cards, none for an empty pile), the card's info lines (one or two:
  an empty second line draws nothing) and "Deck" at 24, each black copy 2 px
  down and to the right before the white line, in the legacy order (6, 8 or
  10 lines);
* the legend's lines: one `MenuText` with the six black lines, then the six
  white ones 2 px up and to the left, at 24 (`startText`'s size replaces
  `draw`'s 40), "Offense" for "Support" in support mode;
* the attack texts: one `AttackTexts` node per `AttackText.draw` that draws a
  text (twice a frame during ANIMATE: `Animation.draw`'s, then
  `BattleScene.draw`'s, the same texts), each text at the screen point its
  eye-space position projects to and at its projected pixel size (bold 16
  → 30, plain 30 → 56, bold 20 → 37, plain 40 → 74: not theme sizes, and
  the points are not whole pixels, so the node draws with `draw_string` as
  the legacy drawing did, not with `BaselineLabel`s), red or green at its
  life; texts of another material would go to a node of their own (none
  met).

The twins keep every state change of the drawing in its order: the font
sizes, `startText` and `finishText`, `setTextColorAndApply`, drawString's
`setColor(color)` (`place_with_shadow`), the attack texts' `setColor(colour,
life)`, `setBlendFunc(ONE_MINUS_SRC_ALPHA)` and the matrix calls; the colour
the attack texts leave (the last text's, at its life) is what the weather's
front pass and the minimap start from. A twin shows its node only when the
drawing would have drawn a text (an empty string draws nothing and takes no
canvas item, so it does not end a 3D chunk either).

What a UI node there changes: from the first text on, the frame's later 3D
chunks are SubViewports composited on the UI layer instead of LegacyLayer
(section 12: the levels only rise), with the same content, order and chunk
boundaries (a node ends the current canvas item and 3D chunk as legacy 2D
did). On a floor the scene chunk up to the first text (the enemy, the attack
background, the enemy's card, the rows, the deck; only the enemy and the
attack background while the attack name shows) is unchanged; the hand and the
legend's gradient, the effects, the weather's front pass and the minimap (and
the rows and the deck while the attack name shows) are composited on UI; in a
boss area everything after its first text. They draw the same pixels: nothing
after them expects LegacyLayer (only GLBackend reads the levels), and the
top layer, the mission and the dialog were UI or Transition nodes after them
already. Over a battle the weather's front pass is not in a slot of the
battle's chunks: its reserved slot falls in a SubViewport, so it is drawn in
the floor's world under the battle (`DungeonScene.show_weather` with no
slot), with or without the nodes.

`AttackBackground` (the attack name's background, drawn every frame right
after the enemy and its particle systems, off the screen while hidden) and
`EnemyCard` (the enemy's card, after the attack name) are one `PanelQuad`
each through `Object2D.show_tex`, keyed `[instance id, &"back"]` and
`[instance id, &"card"]` (its texture `currentList`: the attack's, a magic
element's or Cure's); their `initDraw` quads (`attackBack.png`, and
`EnemyCard`'s first three textures, at the modelview the labyrinth left, in a
battle's first frame, tinted by the colour the frame left) `[id, &"init"]`
and `[id, &"init", i]`. Never merged with a neighbour; depth test and write
on (write off after an effect's `endBlend`), back faces culled, unlit, the
floor's fog, the alpha test `GREATER .1` for the background (set before the
attack name) and `GREATER 0` for the card.

**The card effects that are not particles** (part 5). A card's packet
(`ParticleSystemPacket.draw`: the first system's `start`, each system with
no delay left, the last one's `end`) is drawn by `Animation.draw` during
ANIMATE, after the legend's lines: on a floor the first batches of the
SubViewport after them (composited on UI since part 4), in a boss area of
its SubViewport after them; Animation's attack texts (a UI node) end that
chunk, and in frames without one the weather's front pass and the minimap
follow in it. An enemy's attack frame can play a card's packet too
(`AttackInfo.getCardSystem`, drawn by `BattleEnemy.draw` right after the
enemy's frame): Salmonman's and Memory Salmonman's first attack, Chrono, and
Menthu's "Salmonman's Distortion" play Slow's (on a floor in the scene chunk,
before the attack's background). Three systems draw; the GPU systems of
section 11 are nodes already, and the enemy colour system (Elements) draws
nothing (its `draw` sets the enemy's colour; unreachable):

* Demolish (`SphereParticleSystem`, one particle per system, 4, 8 or 12
  systems by level, 230 ms apart): `start` pushes the matrix and the lighting
  attributes, turns the texture and lights 0 and 1 off, lighting and light 2
  on (at (0, 2, 0)), sets the colour black and a purple specular material;
  each particle with z ≥ −6 is a `gluSphere(size, 50, 50)` (15,000 vertices:
  lit, untextured, depth test and write on, back faces culled, `GREATER 0`);
  `end` pops both (the colour, the texture, the lights and the material come
  back and GLBackend pushes them as global shader parameters). Consecutive
  spheres share a batch below `MAX_SURFACE_VERTS` (60,000): three a batch,
  1 to 4 batches a frame. Their pixels come from the global lights and
  material when the frame renders, i.e. the state `end` restored (the
  floor's lights; no light in a boss area, where they are almost black), not
  light 2 and the purple material (and GLBackend has no specular term).
* Death (`ImageParticleSystem`): one quad a frame (`drawCenteredCurrent2D`,
  size .7) of one of three images, its own batch; its first draw starts its
  coroutine (the image's fade in, its flips, `plainDestroy`: the hit; the
  fade out).
* Slow (`SlowParticleSystem`): the particle put at the origin under the
  source's translation, the clock's quad at the particle's life, then the
  hour and the minute hand rotated about z, each at the life + .5: three
  quads, three textures, three batches; its coroutine as Death's.

Each batch is a `PanelQuad` in its slot: Death's and Slow's quads through
`Particle.show_particle` (drawParticle's colour, `Graphics.place_centered_current_2d`,
`BattleLayers.show_quad`; keyed `[system's instance id, &"image"]`, `&"clock"`,
`&"hour"`, `&"minute"`). Each sphere is a `SphereView` since step C's part 6
(`SphereParticle.show_particle`, `BattleLayers.show_sphere`, keyed
`[particle's instance id, &"sphere"]`): the mesh of `gluSphere(size, 50,
50)` built once, at the sphere's first frame (`SphereView.build_mesh`: the
same arithmetic, so the same vertices and normals; no colours or texture
coordinates, which the lit, untextured material never reads), and moved by
its transform, the modelview the legacy put the vertices through (a
translation: the GPU's sum is the CPU's, so the eye-space vertices are the
same); each sphere in a slot of its own where the batch of up to three had
one (only the slots' order counts). Before, `gluSphere` ran every frame
with its primitives captured (`Graphics.begin_capture_3d`), merged three
spheres a batch and built at the frame's end (`PanelQuad.queue_triangles`).
`show_particle` leaves the current normal where `gluSphere`'s last
`glNormal3f` left it. The nodes take GLBackend's material of the render
state where the sphere was (`material_3d`), so they keep the light state the
frame ends with (decision 2 as applied: the look kept).
The twins keep every state change in its order: `start` and `end` (the
pushes and pops, the lights, the material, the colour), the binds, the
matrix calls, Slow's particle moved to the origin and its life raised by .5
and set back, the coroutines started in the first draw (`hasStarted`,
`hasInited`: `loadGLTextures`). The legacy systems keep the state, the
particles' update, the coroutines and the waits the battle reads
(`isDestroyed`, `isReady`, `isDead`).

**The 1/255 and the walls.** A node in a slot takes no instance of the
bridge's pool, so the batches after it move to other pool instances and the
floor's transparent render list holds other instances in another order.
With the walls as one instance (section 10) that reordered their tied
surfaces: 26 of the battle cases' 1,992 shots differed from the golden by
1/255, all on walls where two surfaces overlap, never on the enemy. Keeping
the pool's mapping (the slot taking its instance, hidden) left 3; with the
walls' surfaces as instances in a fixed order (`DungeonFloor.show_walls_in_order`)
the node and the legacy quads are identical in every shot. That change is
its own (new goldens: plan 9.4); every later part in the floor's chunk can
rely on it.

**Coverage** (the rollout's probe and three cases recorded on the
unconverted code; plan 9.4, "Results of the rollout, part 1"):
`battle_enemy` (the enemy hidden and shaken by Earth's hit and sliced by
Destroyer, frame by frame; an Ogre's attack frames), `battle_panels` (the
weapon's slots flipped and back frame by frame, the panels' haste and slow
bars and boosts' cards, the deck discarded until its owner shuffles),
`battle_enemy_rise` (Menthu's rise frame by frame, in his battle area). No
new console command. Part 2 (the info panels): `battle_rows` (three Demon
Goblins in the Hall of Wind: the enemy row's height; the rows sliding in at
the battle's start, out and in on the enemies' turns with the target
staying; lives under 20 % in red, Celis just over and just under it, a dead
party member, each in the frame of the info texture's rebuild: the console's
heal) and `battle_rows_boss` (the rows sliding in after Salmonman's first
words and out for his last ones, a boss's row without its gradient). Part 3
(the deck and the hand): `battle_deck` (Berca's Ogres; Zalzi's first turn:
the deck and the weapon sliding in and the dealt cards flying from the pile
and turning, the slots turning for support and the support cards in colour,
the hand turned on each party member and on both Ogres, a card flying to the
save slot, the saved card selected with its pointer and flying from the save
slot into the weapon, a card flying into the magic slot, the deck sliding
out; Kin's turn: his deck sliding in, a card turning gray when its slot
fills, a card flying into the weapon while it still turns: each frame by
frame), `battle_deck_three` (the hand on each of three Demon Goblins and
on each party member) and `battle_deck_init` (a battle's first frame on
Grivera, where `GLSlot.initDraw`'s quads are in front of the eye). The old
cases had the piles of 10 to 19 cards and the
empty pile (`battle_panels`), cards of levels 1 to 3, gray cards, the
pointer on every shown card. No new console command. Part 4 (the texts):
`battle_texts` (Berca's Ogres: a damage text from its first frame to its
last, rising and fading; an Ogre healing itself after the console's `heal
-700 enemies`: its attack name sliding in and its heal in green at 74 px,
every frame). The old cases had the attack names sliding in frame by frame
(`battle_enemy`, `battle_rows`), "Miss", "Miss!", "Critical Hit!",
"Shuffle", "Immune!" and the other effect texts, support numbers, several
texts at once, the deck's and the legend's lines sliding frame by frame
(`battle_deck`, `battle_result`, `battle_rows_boss`, `battle_spoils`) and
the support legend. No new console command. Part 5 (the effects that are not
particles), each shot every frame from the cast to the end of its animation:
`battle_effects_image` (Death 1 and Slow 1 on Berca's Ogres: the image's fade
in, flips and fade out, the clock's hands turning), `battle_effects_demolish`
(Demolish 1, 2 and 3 there: one to three rings of spheres, their batches of
up to three), `battle_effects_chrono` (Salmonman's Chrono: an enemy's Slow
clock in the floor's scene chunk) and `battle_effects_area` (Demolish 1 and
Slow 1 in Serphia's battle area). The old cases had Demolish 3, Death 3 and
Slow 3 every 250 ms (`effects_magic_4`, `effects_magic_5`, `effects_area_2`).
No new console command. The closing: `battle_crit` (Berca's Ogres after the
console's `crit 100`: an attack on all and one on Kin, both critical, each
enemy turn shot every frame: the red screen's 9 frames for all three party
members, then for Kin with Celis and Zalzi drawn at the identity).

### After the closing (2026-11-22)

Phase 4.4's fifteen flags are gone with the legacy drawing they kept (plan
9.4, "Results of the closing"): every part of a battle is a node in the
frame's order (the 3D parts `EnemyView`, `PanelQuad` and the effects'
`EffectParticles3D` in their chunks' slots, the texts and the top layer UI
nodes), and the minimap's `MinimapPart`s are the default. Nothing of a
labyrinth's or a boss area's frame is emitted through the 3D bridge's
geometry any more; the bridge orders the nodes (`Graphics.show_node`,
`show_ui`: the chunks, the slots, the layers; since step C's part 6 the
battle's scene orders the battle's, below). What stayed legacy for step C
(done since its part 7, 2026-12-07: the logic and its waits in
`BattleScene`, below), and what stays legacy after it:

* the state and the logic: `Battle`'s modes and update, `BattleManager`'s
  buttons and the waits on the effects (`isDestroyed`, `isReady`, `isDead`)
  are `BattleScene`'s and `EffectPacket`'s signals since step C's part 7.
  Still legacy: the rules (`EnemyLogic`, `HitElement`, `Card.use`, the
  bosses' scripts), the cards' turn (`BattleAnimation`), the parts' state
  classes (the rows, the deck, the hand, the legend, the screens), the hide
  timers' state (`TimeHideable`; their timers nodes since step C's part 4),
  and `BattleManager` as a thin `GameMode` (the battle's music, its
  starter's calls) as long as the modes are `GameMode`s;
* the input (`gameActions[…]`, phase 4.3's wrapper: read by `BattleScene`
  since step C's part 7, as `BattleManager.update` read it);
* the timing: the slides (0.1 an update: the rows, the deck, the legend;
  nodes since step C's part 1, below), the cards' moves and turns
  (`updatePos`), the slots' flips (stepped in their
  draw), the attack name's slide (per draw; nodes since step C's part 3),
  the texts' life (per update; nodes since step C's part 2, below), the
  enemy's attack frames, shake, rise, colour and slice and the spoils
  screen's ticks (nodes since step C's part 4), the
  effects' 30 Hz steps (in the update, `BattleAnimation.update`), the image
  and slow systems' coroutines (`Scheduler` game time) and the effects' other
  timers (nodes since step C's part 5), the spoils screen's bars (decision
  6);
* the legacy `draw` methods as the place the twins run each frame: they make
  the GL state changes the nodes' materials and the later drawing read
  (colours, matrices, binds, the alpha test, blending), and the info texture
  (`Creature3D.updateTexture`: `GraphicHelp` into an Image) and the
  minimap's geometry (`MapRenderer.draw`, captured) are still built by legacy
  code; Demolish's spheres were too (`gluSphere`, captured: 15,000 vertices
  each in GDScript every frame, the stall of 9.4) until step C's part 6;
* `Graphics`' API whole until phase 5 (`drawWithShadow`, `drawValueWithShadow`,
  `fadeOldSchool`, `fadeOldSchoolColorWhite`, `drawGradient`,
  `drawMultiString`, `drawCenteredCurrent2D`, drawImage's percent part;
  `gluSphere` is gone since step C's part 6): no battle code calls the
  drawing ones any more.

### Step C (2026-12-03): nodes that own their motion

Step C turns the battle's parts into nodes that own their state and move
themselves, one part at a time (plan 9.4, "Step C of the battle": the facts,
the target layout, the order of the parts and each part's results); parts 1
to 6 left the logic legacy, reading the nodes' state where it waits on a
motion, and part 7 moved it into the battle's scene (below). The rules stay
legacy (`EnemyLogic`, `HitElement`, `Card.use`, the random draws, the music
calls). The check is the battle log (below): the same events at the same
game times with the same random draws in every battle case, and parity at
tolerance 0 where the decisions change no picture.

**The battle's scene.** `BattleScene` (`scenes/battle/BattleScene.gd`, a
`Node` its `BattleManager` makes; since part 7 the battle itself) is in
the tree exactly while the battle is updated: `Labyrinth.enterBattle` puts
it under the floor's scene and `leaveBattle` frees it; a boss area shows it
as its own scene (`BossBattleArea.create_scene`, under `World`: AutoPlay's
lines there say `world=Battle`). It runs the nodes of the parts done so
far. A part's node exists only while the scene runs it: the legacy part
makes it from its own state when the scene takes it, the scene frees it
when it lets go of it (with itself, or a deck that is no longer the
current one), and the node hands its last state back to its part (a
signal, which keeps no reference to the part). So nothing of a battle
outlives its scene (no orphan node, nothing more to leak when the game's
objects leak at exit), and a part reads where it stopped after its
battle, as the legacy one did; a deck, which lives on its character from
battle to battle, keeps its place between them.

**Time (decision 6).** A node moves in `_process(delta)` at today's speed
as a per-second rate (a step of 0.1 an update is 6 a second: the same
motion at 60 frames a second, smooth at other rates), on the game clock:
`Main.frame_seconds(delta)` is 1/60 s in a `--seed` or `--fixed-step` run
(the game clock's step, whatever the real frame time) and the engine's
`delta` otherwise. A node that stands in for a step the legacy battle took
first in its update moves first in the frame (`process_priority` −1,
before Main's frame): a motion the battle's logic starts, or a coroutine
resumed with the frame's timers, moves on the same frames as before. Two
points are not the same: a motion started or turned before `Game.update` in
the frame (the developer console, an AutoPlay `console` line: `cast`,
`kill`, `skip battle`) moves a frame later than the legacy step did (a
slide that was moving takes one more step its old way first), and a
`Scheduler.waitUntil` on a node's state (`CharacterRow.testShowCharacters`;
the scene's own check since part 7) sees it a frame earlier (a row at rest either way: no picture changes). A step
the legacy battle takes after its logic (`updatePos`) or in its draw (the
slots' flips, the attack name, the slice) has no such point in `_process`
(the cards step between the battle's logic and its buttons, where Main's
frame has no point at all): the legacy calls the node's step where its own
was (option C, parts 3 and 4, below).

**Part 1: the slides.** `Slide` (`scenes/battle/Slide.gd`) is a part that
slides in and out along one axis at `Slide.SPEED` (6 a second) and stops at
the end it is shown or hidden at, as `Hideable.update` stepped it (the same
additions of exactly 0.1 at 60 frames a second, the same stop and snap):
the rows, the deck and its weapon slots, the legend, the enemy's card and
the attack name's background. `Hideable.startSlide` makes the part's
node (`GLDeck.startSlides`, `BattleEnemy.startSlides` for their two);
while it runs, `show`, `hide`, `translate`, `getXtrans` and `getYtrans` go
to it and the parts read it through `getTrans`, `isShown` and `isMoving`;
when it goes (`Slide.ended`), the part takes back its place, whether it is
shown and whether it was still moving. The battle's scene runs the
battle's own slides (`BattleScene.hold`) and the current deck's
(`BattleScene._set_current_deck`: only the current deck
moves, as before). The labyrinth's `Hideable`s (the minimap, the mission)
still step in `update()`, 0.1 an update.

**Part 2: the texts.** `RisingText` (`scenes/battle/RisingText.gd`) is the
life of an attack text (the damage, "Miss", "Critical Hit!", a cure, a
status, the shuffle's "Shuffle", the open wound's): it runs out at
`RisingText.SPEED` (0.48 a second: the legacy 0.008 an update, the same 125
steps at 60 frames a second), and the text rises (1 − life) / 5 and fades
with it. `AttackText.add` makes the text (its `J.random()` x drawn as
before) and the text makes its node (`AttackTextText.startLife`), which
the battle's scene runs (`BattleScene.hold_text`; `BattleScene.setup` tells the
singleton its battle's scene, `AttackText.run_in`, held weakly: the
singleton outlives every scene). The draw reads each text's life from its
node (`getLife`). In the frame its life runs out the node emits `faded` and
`AttackText` drops the text from its list, so `isDone` (the ANIMATE mode's
end) sees it gone in that frame, as before; the node frees itself at the
end of the frame (a node queued for deletion is still a child: the list
counts, not the scene's children). `reset` frees the nodes of the texts it
drops (a boss's next battle resets them while the last boss area's scene
is still in the tree). When the scene goes with texts still rising, each
text takes back its life (`RisingText.ended`) and stays in the singleton's
list, neither stepped nor drawn, until the next battle's reset, as before;
a text added with no scene to run it (an open wound's after its battle was
left) gets no node and stays as it was added. Every text is added in
`Game.update` (the effects' impacts, an enemy's hit, the shuffle) or by the
open wound's coroutine resumed with the frame's timers, after the texts'
step, and the console adds none: the nodes step on the frames the legacy
update stepped the texts, and the battle waits on them on the same frames
(the battle log's mode events).

**Option C: a step where the legacy stepped** (parts 3 to 5). A motion
the legacy battle stepped after its logic or in its draw is a node too, but
it has no `_process`: its `step()` is called by the legacy code where the
legacy step was. The node owns its state and its rate; the legacy update or
draw decides when it moves, so the frames and the pauses stay as they were
(only the current deck steps; no deck is drawn while a boss talks; no name
for a dead enemy). Such a step takes the frame's game time from
`Main.current_frame_seconds()` (`frame_seconds` of the frame's delta). A
motion that ends at a target clamps there (`minf`, `maxf`, `GLCard.move`):
no `==` test on a float.

**Part 3: the deck and the attack name.**

* `Flip` (`scenes/battle/Flip.gd`): a turn about y towards a side
  (`FlatObj.FRONT` 0°, `BACK` 180°) at `Flip.SPEED` (600° a second),
  clamped at it; `step()` returns `HALF_WAY` (nearer the target than the
  start: the side drawn changes) and `DONE`. `FlatObj.startFlip` makes it
  from the part's rotation, target and start; while it runs `flip`,
  `GLSlot.toggleSide`, `getRotation` and `getTargetRotation` go to it, and
  `FlatObj.update` steps it (calling `rotatedHalfWay` and `rotateDone` as
  before). The weapon's mode icon and slots: `GLSlot.draw` calls `update()`
  first, as before (`GLWeapon.startFlips`).
* `MovingCard` (`MovingCard.gd`, a `Flip`): a card's move along x
  (`CARD_MOVE_SPEED` per update times the updates of the frame's time:
  1.8 a second), its rise into a weapon slot (along `y = kx + m`, or
  2.4 a second when the line is vertical) and its turn; at the end of a
  move it turns face up (`flip(FRONT)`, `ARRIVED`). `GLCard.startMove`;
  `setTarget`, `reset`, `setInSlot`, `getX` and `getYOffset` go to it. The
  cards step where the battle's update calls `current_deck.updatePos()`
  (`FlatObj.update`).
* `NameSlide` (`NameSlide.gd`): the attack name from off the screen's left
  to the centre at 3,600 px a second, clamped; `Attack.startName`;
  `setAttackName`, `show` and `hide` go to it; `Attack.draw` steps it while
  it shows and draws it at `int(pos)`.
* `GLDeck.startNodes` makes the deck's nodes for `BattleScene.set_deck`:
  its two slides, the weapon's flips and a `MovingCard` for every card of
  the deck (`allCards`) and the saved card. A card on the pile or discarded
  has one too, which nothing steps (`updatePos` steps the shown cards, the
  weapon's and the saved card) until a shuffle deals it again.

**Part 4: the enemy, the hide timers and the spoils.**

* `EnemyMotion` (`EnemyMotion.gd`, `process_priority` −2): the enemy's
  attack frames, shake, rise, colour recovery and slice. The legacy
  coroutines on `Scheduler.sleep` are coroutines on the node's timers
  (`sleep(ms)`, one list in start order, as the Scheduler's). `attack`
  awaits `play_frames(times, …)`: the timeline is the node's, each frame's
  work stays in `BattleEnemy._attackFrame` in the legacy order (picture,
  sound, music, the party's row, the card systems, rise, hit, exit,
  shakes), and the battle reads `shouldHit` and `isHitting` as before.
  `shakeit`, `rise` and `changeColor` start the node's coroutines; the draw
  reads `shake_x`, `shake_y + rise_y` and `colour`, and while `isSlicing()`
  steps the slice (`stepSlice`, option C) and reads `slice_xs` and
  `slice_life`; `getTempHeight` reads `rise_y`. −2 runs it before the
  slides (−1), which an attack frame shows and hides, as the legacy timers
  woke before the next frame's slides.
* `HideTimer` (`HideTimer.gd`, no `_process`): the ends of a part's hides
  on `J.currentTimeMillis()` (as the legacy `Scheduler.after`), read where
  the draw asks (`is_hidden`). `TimeHideable.hideFor` makes it at the
  part's first hide in a battle (`TimeHideable.run_in`: the battle's scene,
  held weakly); `isVisible` reads it. The parts that hide (the creatures,
  the enemy) are made per battle.
* `SpoilsSteps` (`SpoilsSteps.gd`, `process_priority` −1): the spoils
  screen's ticks (200 ms, then 700 ms a step, 70 ms while paused, until
  done; first counted the frame after the screen came). `stepped` calls
  `SpoilsScreen.next`; the screen writes `paused` and `done`
  (`_syncSteps`); the node frees itself when done. The bars' count stays
  in the battle's update (the last bar's end moves the step: logic), per
  update (`elapsedTime / LOGIC_INTERVAL` updates).

**Part 5: the effects.**

* `EffectPacket` (`EffectPacket.gd`, no `_process`): the time of a packet's
  particle systems: each system's start delay (the legacy int
  milliseconds), the step time not run yet, the game time each GPU system
  ran (`age_of`, `stepped_of`, `take_elapsed`: `ParticleSystem.gpu_state`
  reads them for its view) and each system's ready time (`start_ready`,
  `is_ready_done`: an end on `J.currentTimeMillis()`, read where the system
  asks, as `HideTimer`'s). `ParticleSystemPacket.startNode` makes it when the
  packet joins its list (`BattleEffects.run_packet`, from the packet's
  `systems`, `delays` and `stepTime`; at its first update until part 7) and
  `ParticleSystemPacket.update` calls `step()` where the legacy packet stepped (option C: `BattleAnimation.update` in ANIMATE,
  `BattleEnemy.update` first in every update): the frame's game time
  (`Main.current_frame_seconds()`), then, once one is due, a step of the
  original's 30 a second (`Values.originalFrameStep`), which the systems
  that started run with their legacy laws (`ParticleSystem.update`) and the
  others count off their delays; then its waits' signals (part 7, below:
  the reads of `isDestroyed`, `isReady` and `isDead` until then);
  `ParticleSystemPacket.draw` reads the delays from it. The
  packet lets go of it when the packet leaves its list (`release`: dead, an
  attack frame's clear, a new animation's reset), else it goes with the
  battle's scene; the packet and its systems take back their state then
  (`ended`; `ParticleSystem.runOn`, `runEnded`).
* `BattleEffects` (`BattleEffects.gd`, `process_priority` −2): a battle's
  effects. `BattleScene.setup` makes it for the battle's scene after the enemy's
  nodes (`run_in`); the legacy code that starts a timer finds it with
  `BattleEffects.running()` (held weakly). It is the parent of the
  `EffectPacket`s and owns the effects' timers, which were the `Scheduler`'s:
  * `sleep(ms)`: the coroutines' timers (the image and slow systems' fades
    and blinks, started at the system's first draw; a magic card's sounds,
    `Card._playSoundSequence`), one list in start order, counted in its
    `_process`;
  * `after(ms, action)`: an action once `J.currentTimeMillis()` has passed
    its end: a card's next system (`BattleAnimation.nextSystem`: 400 ms
    after an offense card, 0 after the others) and an offense card's delayed
    sound (`BattleCard.playBattleSound`: its variant is a `J.randInt` draw,
    so the delay is in the battle log's draws). `BattleScene.update` runs the due
    ones first (`run_due`), where the frame's `Scheduler.process` ran them
    before `Game.update`, on the same clock: nothing between the two draws
    from the generators they draw from or reads what they start (the next
    system's packet draws from `ParticleSystem.rand` before the enemy's
    systems step, as before).

**Part 6: the placement and the camera.**

* `BattleLayers` (`BattleLayers.gd`, a child of the battle's scene): the
  battle's scene places and orders the nodes its drawing shows, instead of
  the 3D bridge's chunks and slots, in the same order (decision 8 keeps the
  order of the battle's texts and 3D for step C). `BattleScene.init_draw`
  and `draw` (`BattleManager.initDraw` and `draw` before part 7) open the
  frame's drawing (`BattleLayers.begin_draw`, once a frame) and `draw`
  closes it (`end_draw`); in between the legacy twins hand
  their nodes' state as before, through `BattleLayers.show_node` (the
  enemy's `EnemyView`, the effects' `EffectParticles3D`), `show_quad` (the
  `PanelQuad`s, with part 2's merge), `show_sphere` (Demolish's
  `SphereView`s), `show_ui` (the attack name's `ShadowText`s, the
  `AttackTexts`) and `show_lines` (the deck's and the legend's `MenuText`).
  The 3D nodes between two texts share a layer, each in the next slot
  (`sorting_offset`, 1,000 apart: later slots are drawn over earlier ones);
  a text ends the layer. The frame's first layer, when nothing 2D was drawn
  before it (a labyrinth's), is a `Node3D` in the
  floor's world, in the slots after the floor's own (and the scene chunk's)
  instances: the floor's camera at the origin, its depth buffer and its
  linear blending, as the scene chunk had them. Every other layer, and all
  of a boss area's, is a SubViewport of the scene's own (its camera with the
  original projection, cleared transparent), composited premultiplied. The
  composites and the texts are the children of the battle's canvas, in
  drawing order, first on UI, so what the starter draws before and after the
  battle keeps its place. When the battle's drawing ends in 3D, the
  starter's 3D after it (the weather's front pass, the minimap) goes on in
  that layer, as it went on in the bridge's chunk (since phase 5's battle
  part through the battle's scene, `after_slot` and `show_after`; part 6
  used the bridge's `scene_slot`, `continue_scene_chunk`, `continue_3d_in`
  and `show_canvas`: below).
  A 3D node is kept by key from frame to frame (moved along when its layer
  changes) and freed at the end of a frame of the battle's drawing it was
  not shown in; a text node is pooled per scene and occurrence and hidden in
  a frame it was not shown in; no 3D node is shown in a 2D projection (as the
  bridge's `show_node` gave none). A frame without the battle's drawing
  shows nothing of it (`RenderingServer.frame_pre_draw`), and everything goes
  with the scene (the canvas, on the UI layer, is freed with it). The top
  layer is the scene's too since phase 5's battle part (below).
* `SphereView` (`SphereView.gd`): one of Demolish's spheres, its mesh built
  once (decision 2 as applied: the look kept; "The battle's 3D", the
  effects, above).
* `CameraShake` (`CameraShake.gd`, `process_priority` −2): the floor
  camera's shake (`Camera.shakeit` before, a coroutine of 50 ms sleeps).
  `BattleScene.setup` makes it for the battle's scene (`run_in`, held weakly);
  an attack frame (`BattleEnemy._attackFrame`) and an effect's end
  (`ParticleSystem.update`, `destroyCameraShake`) call
  `CameraShake.shake(ms)`, and `Camera.lookAt` reads `CameraShake.offset()`
  (0 with no battle). A shake is `int(ms) / 50` steps on the node's timers
  (50 ms each, one list in start order, as the `Scheduler`'s: "Timers in a
  node", below): each turns the phase (static, from the game's start, shared
  by all shakes) and sets the offset along the view (0.05, 0, −0.05); a
  shake's end sets it to 0, at once below 50 ms. When the scene goes, the
  offset goes to 0 and the phase takes the steps left (where the legacy
  steps would have left it for the next shake); the legacy coroutine went
  on shaking the floor after its battle. The offset across the view was
  never set (deleted).

**Part 7: the logic** (plan 9.4, "Results of step C's part 7").

* `BattleScene` is the battle: the legacy `Battle`'s state and modes (the
  constants keep their values: AutoPlay's `battlemode` and the battle log
  print them), the idling list and the queue, the rounds, the enemy's turn
  and hit, the open wound, the deaths, the spoils and the exits, and
  `BattleManager.update`'s buttons. `BattleManager` makes it (`setup`: the
  Java constructor's order; `begin`: `Battle.init`, Right and Left as keys)
  and stays a thin `GameMode`: the battle's music, the dialog and the next
  place for its starter, `exit`, `exitToNextPlace` and `gameOver` through
  the starter, the battle log's start and end, the drawing's entry points.
  The scene holds it weakly (the mode holds the scene, section 4).
* Where it runs: the starter's update (`Labyrinth.update`,
  `BossBattleArea.update`) calls `BattleManager.update` inside
  `Game.update`, which calls `BattleScene.update(ms)` first; the scene has
  no `_process` for its logic. Its update keeps `Battle.update`'s order,
  then the buttons, then the battle log's mode event.
* The buttons: phase 4.3's wrapper (`GameCore.gameActions[…]`), read as
  `BattleManager.update` read them: in BATTLING the first pressed in its
  order (Up and Down only used up), R2 and L2 held together flee; Cross in
  the other modes; EXIT, EXIT_TO_NEXT and GAME_OVER leave through the
  manager. Section 16 is unchanged.
* What the battle's parts call: `BattleEnemy`'s attack frames
  (`change_music`, `test_show_characters`, `test_hide_characters`,
  `exit_to_next`), `EnemyLogic` (`show_dialog`, `change_music`), the
  console (`mode`, `kill_monster`, `check_if_enemies_are_dead`,
  `calc_damage`, `close_dialog`, `hide_rows`, `update_info`). Java's
  `Battle.calcMiss` is `Creature.calcMiss`.
* The battle's own waits ("Timers in a node", below), which were the
  `Scheduler`'s: the open wound's two 1,000 ms sleeps (`_sleep`: counted in
  the scene's `_process` at `process_priority` 1, after Main's frame, where
  `processTimers` woke them: the texts the wound adds rise from the next
  frame, as before, since a node added during a frame's processing is first
  processed in the next); the 2,500 ms before a game over or a boss's last
  words, the 800 ms before a dead boss's words and a game over's 500 ms
  (`_after`: ends on `J.currentTimeMillis()`, run first in the update); the
  party row's target while an enemy hits everyone (`test_show_characters`:
  set once the row has stopped, checked first in the update; only the draw
  reads it).
* The effects' waits: `EffectPacket`'s signals `impact` (every system
  destroyed), `ready_for_next` (every system ready) and `finished` (every
  system dead), emitted at the end of `step()`, in the order the reads were,
  each once. A wait is evaluated only while something is connected to it (a
  system's first ready check starts its ready time; the enemy's packets
  were never asked). `BattleAnimation._addSystem` connects all three
  (`_impact`: the damage and the impact event; `nextSystem`; the packet
  marked finished), `BattleEnemy._join` connects `finished`; the owner
  releases a finished packet after its step, in its list's order (as the
  legacy `isDead` loop: a node is not freed inside its own signal). The
  packets' `isDestroyed`, `isReady`, `isDead`, `isAdded` and `add()` are
  gone (the systems keep theirs).
* The enemy's hit and the end of its attack stay reads in ENEMY_TURN
  (`shouldHit`, `isHitting`): the enemy's motion sets them in its pass
  before the update, and a signal there would act before the update's
  earlier steps.

**Timers in a node** (the pattern for the effects' waits). What the logic
waits on keeps the legacy's milliseconds on the game clock (`--seed` runs
must give the same battle log):

* a `Scheduler.sleep` wakes at the end of Main's frame (`processTimers`
  in a seeded run, a SceneTree timer otherwise); a node first in the next
  frame that subtracts `Main.frame_seconds(delta) * 1000.0` (Main's step
  exactly) wakes on the same frame, if a timer started during its own pass
  is first counted in the next pass (a coroutine going on starts its next
  sleep there; one started in `Game.update` is first counted at that
  frame's end in the legacy, at the next pass here: the same); a timer
  started in an earlier node's pass of the same frame waits as well (an
  attack frame's sound, started in `EnemyMotion`'s pass, for
  `BattleEffects`: each timer is stamped with `Engine.get_process_frames()`
  and counted from the next frame on);
* a `Scheduler.after` is an end on `J.currentTimeMillis()` (the integer
  game clock in a seeded run, the real milliseconds otherwise), run before
  the update: keep the end on the same clock and read it where it is
  needed (in a seeded run the clock does not move between the two); an
  action is run first in the update that would see what it does
  (`BattleEffects.run_due` at the start of `BattleScene.update`), in start order;
* a `Scheduler.every` ticks before the update, from the frame after it is
  made: a node at −1 counts at the same point.

**Ownership** (as parts 1 and 2). Each node takes its part's state when the
scene takes it and hands it back on `ended` (emitted at
`NOTIFICATION_PREDELETE`). When the scene goes, the enemy's coroutines stop
with its node (an attack's frames left, a shake, a rise: the legacy ones
went on after the battle where nothing drew them; the colour comes back as
the enemy's own when a recovery ran), a hide is kept as it is (its part is
never drawn again), the spoils' ticks stop, and so do the effects: a pending
next system or delayed sound is dropped, a coroutine waits for good, and
each packet and its systems take back their delays, step time and times
(the legacy timers went on after the battle: a next system made its packet,
logged its effect and played its card's sound, a coroutine went on drawing;
no battle case leaves a battle with one pending), and so does the camera's
shake (part 6), and the battle's own waits (part 7: a game over, a boss's
words, the open wound). No timer or callback of these outlives the scene;
nothing of the battle is in the `Scheduler` any more.

**The battle log** (`--battle-log`, dev only, section 7; `main/BattleLog.gd`):
one line per logic event on the game clock,
`[battle] t=<ms> <event> <key>=<value>… rng=<j>/<s>/<v>/<p>/<r>`: the start
(the place, boss, the party and the enemies with their life), each change of
the battle's mode (`BattleScene.mode`), each button the battle acts on, each turn (who, a shuffle,
the cards shown, every life), the enemy's turn (its attack and target, or a
boss's words) and hit, the cards played and their target, each effect's
start and impact (landed or missed), every attack text (what, red or green,
where: the damage, cures, misses, criticals), the spoils (experience, gold,
the drop, each member's level) and the end. `rng` counts the draws of J's
generator, J's seeds (`J.nextSeed`), `Values.rand`, `ParticleSystem.rand`
and every `JRandom` so far (`J.draws`, `J.seeds`, the two generators'
`JRandom.draws`, `JRandom.all_draws`). Never the motion: a part's speed may
change in step C and the log still compares. `tools/parity/battle_log_compare.py <set a> <set b>`
matches two sets' lines case by case (event and details in order; the times
within `--tolerance=<ms>`, default 0; the draws unless `--ignore-rng`).

### Phase 5's battle part (2026-12-09): the drawing without `g`

The battle's twins no longer call `Graphics`: each part sets its nodes'
state from its own values and the battle's drawing state, and the battle's
scene places every node, its top layer's too (plan 9.4, "Results of phase
5's battle part"; decision 8's order and look kept, every picture the same).

**The drawing state.** `DrawState` (`scenes/common/DrawState.gd`,
`RefCounted`; `scenes/battle/BattleDrawState.gd` until phase 5's UI part)
is what one part leaves for the next, as the GL state was: the
colour (and the grey of `setColor(float)`), the texture coordinate and
normal, the bound texture, texturing, blending (additive or not), the alpha
test, the depth test and write (an effect's blending turns the write off for
the rest of the frame), face culling, the starter's lighting and fog, the
text state's alpha and whether a text started, and the battle's own
`ignore_depth` (COTZ-011); the fade colour is `Fade.colour` since phase 5's
UI part. `BattleManager.init_draw`, `draw_with` and `drawTopLayer` take the
starter's (a floor's or a boss area's own, section 4; until the dungeon
part from the starter's `g`, the top layer's until the UI part:
`Graphics.state_for_scene`, `state_from_scene`); they hand it to the scene
(`BattleScene.init_draw`, `draw`, `draw_top_layer`), and what it leaves is
the starter's: the starter's weather, minimap, mission and dialog start from
the battle's colour, alpha test and text state, as before.

**The twins.** A part's `initDraw(st)`, `draw(st)` and `drawTopLayer(st)` do
what their `g` calls did, in the same order, with the same arithmetic:

| `g` before | Now |
|---|---|
| `loadIdentity`, `translate`, `rotate`, `scale`, `push`, `pop` | `Transform3D` values: `DrawState.at`, `moved`, `turned`, `scaled` (glTranslatef's, glRotatef's and the zoom's products, bit for bit); a part's place `Hideable.placed()`; a creature's `Creature3D.draw_at(st, mv)` returns the transform the next one starts from |
| `setColor`, `glColor4f`, `setImageColor` | `st.color`, `set_grey` |
| `bind`, `bindTexture`, `skip_image` | `st.texture`, `skip_image` |
| `setAlphaFunc`, `beginBlend`, `endBlend`, `setBlendFunc`, `glPushAttrib`, `glPopAttrib` | `set_alpha_greater`, `begin_blend`, `end_blend`, `set_additive`, `saved_attrib`, `restore_attrib` |
| `material_3d`, `eye_points`, `eye_normal`, `place_quad`, `place_gradient`, `place_centered_current_2d`, `Utils3D.place_3d*` | `material`, `quad`, `tex_quad`, `coords_quad`, `backside_quad`, `part_quad`, `centered_quad`, `gradient`; `render_state` (the effects' `EffectParticles3D`) |
| `place_image`, `place_image_part`, `canvas_material` | the same names on the state |
| `startText`, `finishText`, `setTextColorAndApply`, `place_multi_string`, `place_multi_centered_text`, `place_with_shadow`, `place_value_with_shadow` | `start_text`, `finish_text`, `set_text_color_alpha` and the same names on the state; the size, the text colour and the font are `TextState`'s statics (`set_size`, `set_color`, `color_at`, `bold`; `Graphics`' until phase 5's UI part) |
| `show_fade`, `show_fade_colour_white`, `show_ui` (the top layer) | `show_fade`; `BattleLayers.show_top` |
| `ignore_depth_test` | `st.ignore_depth` |

The materials and shaders the nodes take are `LegacyMaterials`'
(`scenes/common/LegacyMaterials.gd`, moved out of `GLBackend`: the 3D
shader of the legacy render state, the canvas materials of the 2D alpha
test, one cache each). The tutorial over a battle is `Tutorial.show_top_page`
(`Row.place_rows`, `place_words`, `Icon.place_icon`, one twin with the
floor's, the menu's and the stores' tutorials since phase 5's UI part:
`drawTopLayer(st)`).

**Where the nodes go** (`BattleLayers`, part 6 without the bridge). The
battle's canvas (its SubViewport layers' composites and its texts) takes
its place on UI where the battle draws its 2D (`UiOrder.place`; until phase
5's UI part the first child, draw index −1): nothing of the starter's is
drawn on UI before the battle, and its mission, dialog and card info come
after it. The top layer (`draw_top_layer`, after the starter's 2D:
`begin_top`, `end_top`) is a canvas of its own, placed the same way after
them (`TOP_INDEX` until the UI part); `BattleLayers.show_top` gives its nodes in drawing order,
pooled per scene and occurrence: the flash's and the screens' `Fade`, the
screens' `LevelBar`s, `MenuText`s and `CardView`s, the legend's
`MenuBackground`, the tutorial. Decision 2: the starter's 3D after the battle
goes on through the battle's scene, `BattleManager.after_slot` (the
weather's front pass: the next slot of the floor's world when the battle's
drawing ended there, else none, as the bridge's chunk gave none) and
`show_after` (the minimap's parts: `MapRenderer.show_map`'s `battle`): the
layer the battle's drawing ended in, or a new one after a text. A node of
`show_after` not shown in a frame is hidden and freed before it is drawn
(`RenderingServer.frame_pre_draw`). A node added to a parent makes Godot set
every sibling's draw index to its place among the children, at the end of
the frame's processing: `BattleLayers` sets the frame's draw indices of its
canvases' items again before the frame is drawn (the same hook; the
canvases' own indices are `UiOrder`'s, section 12). New code that orders
nodes by `canvas_item_set_draw_index` must do the same (plan 12).

**What the battle still takes from the bridge, and why.** Since phase 5's
UI part only `GraphicHelp` and `ImageGraphics` for the info texture
(decision 3: an Image, not GL). The top layer takes the starter's state
(no `state_for_scene` or `state_from_scene`), the text and fade states are
`TextState`'s and `Fade`'s, the fog and light globals `LegacyMaterials`'
(the dungeon part), and the canvases' order `UiOrder`'s.

**Limits.** A floor's own top layer (`Labyrinth.topLayer`: a door's
tutorial) drawn in a battle's frame would be under the battle's top canvas;
no frame has both (the player cannot reach a door in a battle).

### Phase 5's dungeon part (2026-12-11): the starters without `g`

A floor's and a boss area's 3D no longer go through `g` (section 10, "Step
B"; plan 10, "Results of phase 5's dungeon part"). Each took a drawing
state from `g` at its frame's start (`Graphics.state_for_scene`; its own
since the UI part, below), the battle's twins carry that state on
(`BattleManager.init_draw`, `draw_with`), the floor's weather's front pass
and minimap go on in the state the battle leaves, and the starter handed it
back to `g` at its 2D (`state_from_scene`, until the UI part).
`BossBattleArea`'s weather (`battleBacks.*`, never run: no place has a
`particles` entry) is deleted.

### Phase 5's UI part (2026-12-18): the order and the states without the bridge

The nodes on UI and Transition are placed by `UiOrder` (section 12), every
mode's and the battle's canvases alike; the text state is `TextState`'s and
the fade state `Fade`'s (`scenes/common/TextState.gd`, `scenes/ui/Fade.gd`:
statics every mode shares); a mode's drawing state is its own and lives
from frame to frame, taking what the mode before left at a switch
(`GameMode.draw_state`, `DrawState.take`, section 4). A floor's 2D (the
mission, the dialog family, the card info, a door's tutorial), a boss
area's and the battle's top layer are drawn on the mode's `DrawState`
(`Mission.show_line`, `Dialog`'s twins, `DeckPage.show_card_info`,
`Tutorial.drawTopLayer(st)`); a riddle over a floor still draws through
`g`, whose state in the floor's frames is the floor's (`assert(g.state ==
st)` in `Labyrinth.draw`). Plan 10, "Results of phase 5's UI part".

**What the bridge still serves** (until plan 10's parts 4 to 6):

* `Graphics`: the 2D twins of the menu, the stores, the riddles, the
  title and the game over, the villages and cutscenes, the world map and
  the airship, and "Paused" and "game pad lost" (`GameCore`): `g.state`
  (Graphics' own `DrawState` in those modes), `show_fade`,
  `canvas_material`, the `place_*` twins, `modelview_2d`, `screen_points`,
  `setFontSize` and `getFontSize` (forwarders to `TextState`). Those of
  their twins that the floor's 2D shares (the dialog family, the card info,
  the tutorial) take `g.state`.
* `GLBackend`: `canvas_material` (the 2D alpha test's materials, through
  `LegacyMaterials`), `MAX_SURFACE_VERTS` (the floor's object batches) and
  the 3D chunks and canvas items no mode uses (part 6 deletes them).
* `Utils3D`: `calcDistance`, `createVector` (`EnemyMotion`). `Object2D` and
  `Hideable`: the battle's parts and `Mission`.

## 16. Input (phase 4.3)

Every button the game reads is an action of Godot's InputMap
(`project.godot`, `[input]`; plan 9.3 has the facts and the results). One
action per PlayStation-style button of `GameMode`, with today's keys and pad
events (dead zone 0.5, the pad's):

| Action | Keys | Pad |
|---|---|---|
| `triangle`, `circle`, `cross`, `square` | W, D, S, A | Y, B, A, X |
| `l1`, `r1` | Q, E | the shoulders |
| `l2`, `r2` | 1, 3 | the triggers (axes 4, 5) |
| `select`, `start` | Space; Enter, keypad Enter | Back; Start |
| `up`, `right`, `down`, `left` | the arrows | the d-pad; the left stick (axes 0, 1) |

and five for the keyboard's own keys: `quit` (Escape), `fullscreen` (F),
`emergency_save_1` to `emergency_save_3` (6, 7, 8). The keys are keycodes
(the layout's Latin keys), as before. `InputManager.BUTTON_ACTIONS` maps the
`GameMode` button constants to the actions (L1R1 and L2R2 have none). Main's
Alt+Enter and the developer console's key (§, `, F1) are their own, not
actions. A rebinding UI is later; editing the InputMap rebinds a button now.

**The wrapper.** The legacy code still reads `GameCore.gameActions[button]`
(130 places; `GameAction`'s three behaviours) until step C. The devices feed
those from the actions, each with its own `GameAction`s as before, because
the call sites depend on the OR over the devices (`isReleased()` is true
unless every device holds the button: plan 9.3):

* **The keyboard** (`InputKeyBoardManager`): a key event that is a button's
  action presses or releases it (`InputManager.press_actions`); echo events
  do nothing. Instead, every frame each held key presses its button again
  (`poll`), which is what makes `GameAction` repeat (480 ms, then 90 ms, on
  the game clock: at 60 FPS the first repeat 483 ms after the press, then
  every 100 ms) and see a held NORMAL button again after a mode reset it.
  Not while the keys are the console's or a text box's
  (`Main.keys_reach_game`, which `Main._input` uses too); a key let go
  meanwhile is dropped (`Input.is_key_pressed`).
* **The game pad** (`InputGamePadManager`, `GamePadController`): as before,
  the first pad connected at start, polled every 40 ms of game time (every
  third frame at 60 FPS), pressing its held buttons and releasing the
  others; a button is held while one of its action's pad events is on that
  pad (a button, or an axis past the dead zone in the event's direction).
  The lost pad and its overlay are unchanged; seeded runs read no pad.
* **AutoPlay** (`AutoPlay._send_action`): a button is an `InputEventAction`
  through `Input.parse_input_event`, followed by
  `Input.flush_buffered_events()`: Input hands a parsed event over in the
  next frame's event processing, the flush hands it over now, in the frame
  and order of the script's command, as `FakeInputManager.pressButton` did.
  `Main._input` passes it to `FakeInputManager`, AutoPlay's own device
  (Main adds it, as before), which presses once: nothing presses an AutoPlay
  button again while it is held, so it never repeats (no case ever did).
  `key` and `type` stay real key events, parsed at the end of AutoPlay's
  update so that a flush never hands them over early (the game gets them in
  the next frame); `keydown` and `keyup` hold a real key, the keyboard's
  path with its repeat. `Input.is_action_pressed` sees AutoPlay's buttons
  too.

**Rules for new code.** Read buttons as InputMap actions
(`event.is_action_pressed(&"cross")` in `_unhandled_input`,
`Input.is_action_pressed`), never as keycodes or pad buttons; AutoPlay's
action events reach them. Godot's action state merges every device, which
the legacy `GameActions` did not (a step C that reads `Input` changes what
`isReleased()` meant with two devices; with AutoPlay it was always true).
The repeat of step C's menus is a decision of its own (`GameAction`'s 480
ms and 90 ms on the game clock, or the OS's echo through
`is_action_pressed(…, true)`). An `InputEventAction` for an action the
InputMap lacks logs an error: add the action first.

## 17. The Game autoload and the place registry (phase 4.3)

The game's modes and places are the autoload `Game` (`main/Game.gd`,
`project.godot`'s `[autoload]`; plan 9.3 has the facts and the results). It
took over the Java's `Organizer` with its rules unchanged; the music policy
and the rules inside the modes (`GameMode`: the fade, `done` set in the
draw, the input behaviours) stay where they are until step C.

**State** (read by the legacy modes, AutoPlay and the console; written only
by `Game`, except that a villager's story sets `previous_mode`):

| Member | What |
|---|---|
| `current_mode: GameMode` | the mode that runs (null before `start`) |
| `previous_mode: GameMode` | the mode before it, alive until the next switch |
| `next_place: String` | the place asked for last (AutoPlay's `place=`): a main.bank name or a prefixed one; `""` after a mode that names none (the menu, a store, a villager's story, going back) |
| `places: PlaceRegistry` | main.bank's places |
| `next_suspended_mode()`, `suspended_modes()`, `delete_suspended()` | the suspended stack (the last one first): the modes left for the menu, a store, a house or a villager's story |

**Calls.** `start(options, devices)` once from `Main._ready` (the command
line's `--start`, `--load`, `--start-time`, `--status`, `--start-node`, and
AutoPlay's input device); `update(elapsed_ms)` (one, three or forty times a
frame: `Main._update_game`) and `draw(g)` every frame from `Main._process`;
`jump_to(place)` and `open_cheater()` from the debug console; `release()`
from `Main._exit_tree`. Nothing in `Game` runs on its own (no `_process`):
the frame's order is Main's (section 16, plan 9.3).

**The rules** (as the Organizer's):

* *Switching.* When the current mode's `checkExit()` reports an exit mode,
  `update` calls its `finishOff()`, then reads the exit mode, whether the
  next place's info comes from main.bank (`shouldGetInfoFromMain`), the next
  place and the mode's own info for it (`getInfoForNextPlace`: a building's,
  a villager's story's). `Values.SWITCH_BACK` resumes the suspended stack's
  top, or swaps the current and the previous mode when it is empty; any
  other mode makes a new mode (`Values.getClassMap`, `ClassRegistry`), with
  main.bank's mode when the info comes from main.bank. The left mode becomes
  `previous_mode`; a suspended one also goes onto the stack.
* *The loading gate.* A mode is updated and drawn only after it has loaded:
  `draw` ends the loading (`loadingDone`, ImageHandler's queue being always
  empty). A mode made in a frame's update (or by the console before it)
  draws in that frame and updates in the next.
* *The frame's drawing* (`draw`, the Java's `GameCore.testDraw`): Start's
  pause (`GameCore.preDraw`), the current mode behind the gate, `checkError`,
  then "Paused" or the game pad lost overlay (`GameCore.drawOverlays`).
* *`jump_to`* leaves the current mode without `finishOff` or a fade, keeps
  the suspended stack and loads the "Start" game when none is loaded.
  Entering a village, a floor, the world map or the airship from another
  place autosaves (Easy and Medium; not from the title or the menu).

**The place registry** (`main/PlaceRegistry.gd`): main.bank read once at
start (`read`, by `start`) through the legacy tokenizer (`AbstractMapLoader`,
`Parser`: the `var` substitutions, quoted values), into typed places
(`PlaceRegistry.Place`: `key`, `name`, `mode`, `music`, `map`, `next_place`,
and `fields`, the line's keys and values, read-only). Decision 5 keeps the
`.bank` file as the data; nothing is generated from it.

* `key_of(name)`: the name as lookups compare it (`Values.convert`: lower
  case, `_` as a space).
* `get_place(name)`: the place of that name, or null (no prefixes).
* `resolve(name)`: the place a name leads to. `land<node>` leads to the
  world map whose index has the node (`LandscapeLoader.checkPlace`),
  `land::<music>::<node>` too, with the world map's music for its next start
  (`Landscape.setInfo`), `air<node>` (any key beginning with "air") to
  `airworld`; each sets the world's `startNode` to the node, also when the
  caller only checks the name.
* `info_of(place)`, `info_for(name)`: the dictionary a legacy mode gets
  (`GameMode.init`), new for each call: the place's fields with the run-time
  changes applied.
* `update_next_place_for(name, next)`: a cutscene's next place for the rest
  of the session (a mission's door, an IfDoor's first use).

The run-time changes (`startNode`, `nextPlace`) are an overlay over the
parsed places, applied by every later lookup of the place, in the order they
were first written: what the Organizer's writes into main.bank's shared
dictionaries did (a world map entered by its own name starts at the node the
last lookup left; loading a game undoes neither). No legacy mode writes into
the info it gets or reads `startNode` or `nextPlace` after its `init` (plan
9.3), so a new dictionary per lookup reads as the shared one did.

**GameCore** stays a legacy class, no longer a base class: its statics are
the input devices (`inputManager`, `gameActions`: the legacy buttons, until
step C), `paused`, `exitGame` (Escape) and `setFullScreen` (F, Alt+Enter);
its instance, which `Game` holds, has the pause and the game pad lost
overlay with its menu (`preDraw`, `drawOverlays`).

**Tools.** Godot registers the autoloads' names after it has compiled the
script that `--script` runs, and every legacy class leads to the scripts
that name `Game`: a tool that names a game class (even `Values`) fails to
compile ("Identifier not found: Game"). Such a tool is a launcher and its
code: the launcher (`extends SceneTree`, the tool's path, command line and
header) loads `<tool>_job.gd` in `_initialize()` and calls its
`run(tree)`; the job is a `RefCounted` that reaches the tree through `tree`
(`tree.quit()`, `tree.root`, `tree.process_frame`) and gets the launcher's
`_process` when it needs frames (`dungeon_preview`). The ten tools of
`tools/art`, `tools/import` and `tools/village_remake` are split so (phase
4.3); `check_all.gd`, `diff_shots.gd` and `contact_sheet.gd` name no game
class and work in `_initialize()`. Every `--script` run instantiates the
autoload, which loads the game's scripts: about 2.4 s more per run (0.25 s
before).

**For new code.** Read the state from `Game` and switch through it
(`jump_to`, or a mode's exit); never keep a mode or the registry's
dictionaries beyond a frame. Step C moves the switch rules out of `GameMode`
(the fade's `done` set in the draw, the music) into `Game` or the modes'
scenes; phase 5 makes `Main` a plain scene (plan 10).

## 18. Audio: the Music autoload and the buses (phase 4.3)

The music is the autoload `Music` (`main/Music.gd`, `project.godot`'s
`[autoload]`, after `Game`); a track is a `MusicTrack` (`main/MusicTrack.gd`).
The sound effects stay `SoundPlayer`'s (legacy). Plan 9.3 has the facts and
the results.

**Buses** (`res://default_bus_layout.tres`, which Godot loads by default):
`Master`, with `Music` and `SFX` sending to it, each at 0 dB, so the game
is as loud as when everything played on `Master`. The music's players are
on `Music`, `SoundPlayer`'s pool (under Main's `Audio` node) on `SFX`. Volume
options are a later menu page (decision 8): a bus's volume
(`AudioServer.set_bus_volume_db`) is all they need.

**Music** has no `_process` of its own: `Main._process` calls `tick` after
`Scheduler.process`, before the game's update (where `OggStreamer.tickAll`
was), so a fade's end and the waits on it fall in the same frame as before.

| Member | What |
|---|---|
| `open(track_name) -> MusicTrack` | a track of `res/Music/<name>1.ogg` (and `<name>2.ogg`), the name as main.bank has it (case-insensitive); silent when there is no file |
| `tick(elapsed_ms)` | advances every running fade by the frame's game time |
| `stop_all()` | stops every track (the player's quit: Escape; the window's close) |
| `make_player`, `stream_for`, `start`, `fade_of`, `set_fade_of`, `add_track`, `remove_track` | for `MusicTrack` only |

**MusicTrack** (`RefCounted`; a legacy mode keeps it as `GameMode.oggPlayer`):
`play(begin)`, `fade(fade_in, ms, target, then)`, `stop()`,
`is_fading_down()`, `is_fading()`, `has_file()`, `set_initial_volume(v)`,
`track_name`, `volume`, `id` (the audio log's number). `then` is a
`MusicTrack.Then` (`NORMAL`, `RESUME`, `PAUSE`, `STOP`) with the values of
`SoundValues`' play modes, which the cutscene data uses. A stopped track
keeps answering and can be faded (the policy does both); only its player
is gone.

* *The stream* (`Music.stream_for`, `start`): the intro once, then the loop
  part looped: an `AudioStreamInteractive` of the two clips with a
  transition from the intro's end to the loop's start (no fade), queued
  (`switch_to_clip`) right after `play`; the loop starts within about 2 ms
  of the intro's last decoded sample (measured with Movie Maker, also after
  a paused start). A track without a second part loops its first (an
  `AudioStreamOggVorbis` copy with `loop`). No `finished` signal is used.
  Not the clip's auto advance (13 ms of both parts at once) and not an
  `AudioStreamPlaylist` (exact, but it ends its last stream after that
  stream's length, looping or not).
* *The fades:* the original's law, per 100 ms of game time
  `volume ± 50 / (0.9 × ms) × (1 + 2 × volume)`, stepped from the frame's
  elapsed time as before: the steps, the volume (one step past the target),
  the end (the first step that finds the target reached: then the pause or
  the stop) and every wait on `is_fading_down` are the old ones. What the
  player plays follows the law's curve every frame,
  (1 + 2 × volume) × (1 ± 2 × step)^(t / 100 ms), instead of standing still
  between the steps (a straight line for a fade shorter than about 111 ms).
  A new fade of the same file, any track's, ends the running one first,
  with its `then`. A target equal to the volume fades nothing (only
  `then`'s RESUME, PAUSE or STOP). Not a Godot `Tween`: a Tween runs on the
  engine's delta, not the game clock, and would end off the steps' frames
  (the waits for a fade down, and with them the next track's start, would
  move).

**The policy stays in the legacy modes** until step C (plan 9.3, "How the
music and sounds worked"): `GameMode._initMusic` (the previous mode's track
for "continue" or the same name, else a new one, played once the previous
mode's music stopped fading down and this mode has loaded),
`_fadeOutGameMode` (out at SLOW and stop, unless the next place continues),
`setSuspended` (pause and resume at FAST), `switchMusic`, the menu's fade to
0.36, the battle's starters, the cutscenes' time line (tracks of its own).
`--mute` (`GameMode.mute`) keeps only `_initMusic` from making tracks.

**The audio log** (dev, `--audio-log`, `main/AudioLog.gd`): one line per
music or sound call, `[audio] t=<game ms> music <event> "<track>" #<id>
<key>=<value> …` (open, play, fade, fade-same, fade-end with its volume,
pause, resume, kill, stop-all) or `[audio] t=<ms> sound "<name>"
vol=<v>`; section 7 has the parity tool's `--music` and
`audio_log_compare.py`. Godot's audio runs in wall-clock time, also with
the Dummy driver: a player's position, an intro's end and what the audio
server still holds at exit (the leak lines of `--music` runs: playbacks of
music and sounds) vary from run to run; the log's calls and their game
times do not.

**Tools.** The autoload is instantiated in every `--script` run (section
17); it does nothing until a track is opened. A tool that names `Music` or
`MusicTrack` is a launcher of its job, like any tool that names a game
class.

## 19. Saves (phase 4.3)

A saved game stays the original's text format (plan 9.3, phase 4.3's saves
part, decision 1): `Save` writes it, `Load` reads it, both legacy
(`src/factories/`), and `docs/SAVES.md` is its schema: every line kind, the
order `Save` writes, what `Load` accepts besides (the hand-made starts,
older data), where slots are read from, who saves and loads, and what a
load resets and keeps. No JSON or Resource reader exists (decision 2): a
later format would be a new version of the text first.

**Entry points** (section 6): `Save.saveGame(slot, place, labyrinth
position)` and COTZ-005's `Save.place_for`, `save_game_in`, `autosave`,
`autosave_at` and `saveDir` (`user://saves/`, or `user://saves_deterministic/`
in a `--seed` run); `Load.loadGame(slot)` (a slot name, `Start`, or an
absolute path without `.sav`), `Load.labyrinthPosition` and
`take_labyrinth_position`; the slots and their dates are `SaveSlots`
(`scenes/common/SaveSlots.gd`, docs/DIFFICULTY.md).

**The version line.** `Save` writes `version <Save.VERSION>` (1) after
`start` and `labpos`; `Load` keeps it in `Load.save_version` (0 for a file
without the line: the same lines, every save written before) and asserts
on a version it does not know, reading the file as today's. A change to the
format raises `Save.VERSION`, makes `Load` read the versions before it
(by `save_version`), and says so in SAVES.md.

**The check** (`tools/saves/`): `roundtrip.sh <out dir> [file…]` loads every
shipped and ticket save (or the files named), saves it again into the out
dir and compares, then loads and saves the written file once more, which
must give the same text ("stable"); one headless process per file (a load
keeps state of the game before it, SAVES.md section 7), an APPDATA of its
own, `Save` writing into `user://saves_deterministic/` only. Run it after a
change to `Save`, `Load` or the data they name; the parity cases that save
(`dungeon_save_load`, `menu_start_save`, `store_church_save`,
`title_continue_autosave`) check the slots, the dates and loading back.
