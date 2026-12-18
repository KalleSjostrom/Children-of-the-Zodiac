Phase 5's 2D twins (plan 10, "The division", part 4) in this Godot 4.7 project: every mode's
2D on part 3's pattern. The menu, the stores, the riddles, the title and the game over, the
villages' and the cutscenes' 2D, the world map and the airship, and `GameCore`'s overlays
("Paused", "game pad lost") set their nodes' state on a `DrawState` instead of `g`. No `g.`
call is left. Every picture must stay the same, and so must the battle log.

The standing rules in docs/PHASE_PROMPTS.md apply.

Why now: part 3 placed every UI and Transition node in drawing order (`UiOrder`) and moved
the text and fade states out of `Graphics`; a floor's and a boss area's 2D already draw on
their own `DrawState`. What is left of the bridge is the other modes' `g` calls (about 420
in 58 files). Parts 5 and 6 need them gone.

Decisions (plan 10, "Results of phase 5's UI part"; plan 13, decision 8). Confirm or change
each before running this prompt:

1. The modes' draw and their state.
   - Proposal: every mode owns its `DrawState` (`GameMode.draw_state`, as a floor's and a
     boss area's), and `draw(g)` becomes `draw(st: DrawState)` in every mode, `Game.draw`
     and `GameCore`'s overlays (on the current mode's state). `Graphics`' own state goes.
   - Why: part 6 deletes `Graphics.gd`; this part touches every `draw` anyway.
   - Alternative: keep `draw(g)` with `g.state` until part 6 (part 6 then renames about
     30 signatures).
2. The state between modes.
   - Proposal: as part 3 left it: each mode's state lives from frame to frame, and at a
     switch it takes what the mode before left (`DrawState.take`).
   - Why: the legacy GL state was the game's; part 3 found that a switch's first frame
     shows it (plan 10, "Results of phase 5's UI part": 159 shots in 112 cases without
     the handover). Every picture stays the same.
   - Alternative: no handover, each mode from its own last frame (a look change of a
     switch's first frame: decision 8).
3. A cutscene's zoom (`modelview_2d`, `screen_points`: the village's emotions, a
   cutscene's images, the menu's map).
   - Proposal: the same arithmetic on the state (`st.view`), as `DrawState` methods.
   - Why: every picture stays the same.
   - Alternative: a `Camera2D` zoom on the nodes (a look change: decision 8).

In scope, in this order:
- The facts, from the code (a probe only where reading is not enough):
  * the `g.` calls per mode and file, and which are state only (set and read back by the
    twin) and which draw;
  * legacy drawing nothing calls any more (`LevelUpBar.draw`, `Sprite2D`, `GameTexture`'s
    draw, a character's 2D draw: check each), and `GraphicHelp` and `ImageGraphics` (an
    Image, not GL: they stay).
- The twins on `DrawState`, as decisions 1 to 3 say, mode by mode: the menu first (with
  `Deck`, `AbstractCard`, `LabyrinthMap`, `SaveSlots`), then the stores, the riddles, the
  title and the game over, the villages and cutscenes, the world map and the airship,
  `GameCore`, `Cheater`.
- Delete the `Graphics` members and legacy draws nothing calls any more.

Not in scope:
- Parts 5 and 6 (`Graphics.gd`, `GLBackend.gd`, `Utils3D`, `Object2D` stay, unused or not).
- Decision 8's look changes; the audio tickets; the saves' quirks.

Read first:
- docs/PHASE_PROMPTS.md.
- docs/MODERNIZATION_PLAN.md: 10 ("The facts of the UI part", "Results of phase 5's UI
  part", the division); 13, decision 8.
- docs/ARCHITECTURE.md: section 4 ("A mode's drawing state"); 12 ("A UI node's place in the
  frame", "The fades"); 14 (the 2D modes' twins); 15 ("Phase 5's UI part").
- docs/HANDOFF.md (running Godot, AutoPlay, tools/check.sh, project copies, the watchdog).
- The code: scenes/common/DrawState.gd, TextState.gd; scenes/ui/UiOrder.gd, Fade.gd;
  src/graphics/Graphics.gd (what the twins call: `state`, `canvas_material`, `skip_image`,
  `place_*`, `modelview_2d`, `screen_points`, `setFontSize`); src/villages/utils/Dialog.gd
  and src/menu/tutorial/ (part 3's twins on `DrawState`: the pattern).

State:
- Phase 5's UI part is committed.
- tools/parity/out:
  * uiafter: the UI part's final run, every case with `--battle-log` (446 cases);
  * a2alog: the audio part's set with the music on (keep it);
  * c42after is mine.
- out/_work:
  * errcounts.py; b_logdiff.py (whole logs without the [battle] lines);
  * u_final.sh (the full run with the log and its compares: the pattern for yours);
  * u_work.sh (record ui_cases.txt with the log from a copy; compare two sets);
  * u_probe_patch.py, u_probe_report.py, u_probe.sh (a probe of every case: the order,
    the reset and the state at mode switches; the pattern for a probe of yours);
  * b_normal.sh, run by p5_normal.sh (ENGINE_ARGS=--verbose) and b_normal/ui_tour.txt.
- Times: a full run with the log about 27 minutes with 4 jobs (about 8 GB free), its
  compare 10; a full set about 8 GB; ui_cases.txt (334 cases) about 22 minutes.
  Every mode has 2D: loop on ui_cases.txt, or on a mode's cases while working on it.

Deliverables, in this order:

0. The baseline: tools/check.sh reports 0 failed; the cases you loop on, with the log, on
   the commit you start from, compared with uiafter.
1. The facts (above), in plan 10.
2. The work, with the check:
   - the normal runs: p5_normal.sh's four and ui_tour (through a cutscene, the menu and a
     store);
   - the final run: every case with `--battle-log`, compared with uiafter.
3. The docs: ARCHITECTURE 4, 12, 14 and 15 (what the bridge still serves); plan 10 (the
   part's results), 12 if a new limit shows, 13 (decision 8 as applied), 14 and HANDOFF.
4. The next prompt (PHASE_PROMPTS.md, "The next prompt"): the next part of the division.

The report's own items:
- what of `Graphics`, `GLBackend`, `Utils3D` and `Object2D` is still called after this
  part, and by whom;
- whether parts 5 and 6 still fit one prompt each.
