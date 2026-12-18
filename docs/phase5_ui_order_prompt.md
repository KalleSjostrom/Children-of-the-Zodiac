Phase 5's UI part (plan 10, "The division", part 3) in this Godot 4.7 project: the UI's order
without the bridge. The nodes on the UI and Transition layers (the dialog family, the mission
display, the tutorials, the fades, "Paused" and "game pad lost", a cutscene's images and texts,
every 2D mode's nodes) are placed in drawing order by new code, not by `GLBackend.show_ui`'s
counter. The text and fade states leave `Graphics`. A floor's and a boss area's 2D and a
battle's top layer take their drawing state, so `Graphics.state_for_scene` and
`state_from_scene` go. Every picture must stay the same (except as decision 3 says), and so
must the battle log.

The standing rules in docs/PHASE_PROMPTS.md apply.

Why now: the battle and a floor's and a boss area's 3D draw without `g` (parts 1 and 2).
Their 2D still ties them to the bridge: its order, the shared text and fade states, the
state boundary. Part 4's 2D twins need this part's pattern first.

Decisions (plan 10, "The division"; plan 12, "A new child resets its siblings' draw order";
plan 13, decision 8). Confirm or change each before running this prompt:

1. Where the order lives.
   - Proposal: one helper of new code owns the UI and Transition layers' order each frame,
     as `BattleLayers`' canvas does (nodes pooled per scene and occurrence, draw indices set
     where they are drawn). Every `show_ui` caller moves to it, part 4's twins included;
     `BattleLayers`' canvas and top layer take their places in it.
   - Why: about 40 `show_ui` calls in 30 files, every mode's; one order per frame across
     modes (the fade over a battle's top layer, "Paused" over the fade).
   - Alternatives: a helper per mode's scene (the overlays need a shared one anyway); keep
     `GLBackend.show_ui` until part 6.
2. The text and fade states' home.
   - Proposal: the text state (font size and type, text colour, string widths and
     alignment) in a static class of new code; the fade state (`fadeMode`, the fade images)
     with the Transition layer's fade.
   - Why: every mode's texts and fades share them, the battle's included; neither is GL.
   - Alternatives: leave both static in `Graphics` until part 6; carry them in the drawing
     state.
3. The frames the order reset changes.
   - Proposal: the helper sets the frame's order again before the frame is drawn
     (`frame_pre_draw`, as `BattleLayers`). A frame where today's `show_ui` draws pooled
     nodes in the order they were made (plan 12) then changes: listed by kind, looked at.
   - Why: the order where it is drawn, with no second rule.
   - Alternative: keep today's order in those frames (a reset reproduced on purpose).
4. The state between frames and modes.
   - Proposal: a mode's drawing state lives from frame to frame. It starts each frame from
     the frame start's values (the depth test and write, the 3D projection) and what its
     own last frame left; not from `g`.
   - Why: `state_for_scene` and `state_from_scene` go.
   - The risk (plan 10, "The facts of the dungeon part"): the next frame's 3D starts from
     what the floor's 2D left; a floor's first frame compiles its walls in the state the
     mode before it left. The facts say which of these reach a picture.
   - Alternatives: one drawing state the frame keeps for every mode until part 4 (`g`'s
     state as a value); keep the boundary on `g` until part 4.
5. `BattleDrawState`'s name.
   - Proposal: `DrawState` in `scenes/common/`: floors and boss areas use it too.
   - Alternative: keep the name until part 6.

In scope, in this order:
- The facts, from the code (a probe only where reading is not enough):
  * every `show_ui` and `show_fade` caller, per mode, and what it shows; any 2D still
    drawn through `GLBackend`'s canvas items;
  * how the order works now: `GLBackend.show_ui`'s levels and counter, `BattleLayers`'
    canvas and top layer;
  * the text and fade states' users;
  * a floor's and a boss area's 2D and the battle's top layer: their `g` calls, and which
    of the state they leave reaches a picture (decision 4).
- The helper and the moved states, as decisions 1 to 5 say. `GLBackend.show_ui` and the
  `Graphics` members nothing calls any more are deleted.
- A floor's 2D (the mission, the dialog and card info, a door's tutorial), a boss area's
  2D, a riddle's over a floor and the battle's top layer on the drawing state.

Not in scope:
- Part 4's 2D twins' own state (`canvas_material`, `place_*`, `skip_image`, the texts'
  `g` calls), apart from moving their `show_ui` calls; parts 5 and 6.
- Decision 8's look changes; the audio tickets; the saves' quirks.

Read first:
- docs/PHASE_PROMPTS.md.
- docs/MODERNIZATION_PLAN.md: 10 (the facts, "The facts of the dungeon part", "Results of
  phase 5's dungeon part", the division); 8.1 and 8.3 (the UI's slots); 12 ("A new child
  resets its siblings' draw order"); 13, decision 8.
- docs/ARCHITECTURE.md: section 4; 12 ("A UI node's place in the legacy frame"); 15
  ("Where the nodes go", "Phase 5's dungeon part").
- docs/HANDOFF.md (running Godot, AutoPlay, tools/check.sh, project copies, the watchdog).
- The code: src/graphics/GLBackend.gd (`show_ui`), Graphics.gd (`show_ui`, `show_fade`,
  `canvas_material`, the text and fade states, `state_for_scene`); scenes/battle/
  BattleLayers.gd; src/villages/utils/Dialog.gd; src/labyrinth/mission/;
  src/organizer/GameCore.gd and GameMode.gd (the fade); src/menu/tutorial/Tutorial.gd;
  `Labyrinth.draw`, `BossBattleArea.draw`, `BattleManager.drawTopLayer`.

State:
- Phase 5's dungeon part is committed.
- tools/parity/out:
  * p5dafter: the dungeon part's final run, every case with `--battle-log` (446 cases,
    11,656 shots);
  * a2alog: the audio part's set with the music on (keep it);
  * c42after is mine.
- out/_work:
  * errcounts.py; b_logdiff.py (whole logs without the [battle] lines);
  * p5d_final.sh (the full run with the log and its compares: the pattern for yours);
  * p5d_work.sh (the 285 cases on a floor or in a boss area, lab_cases_close.txt, and
    their compare); battle_cases_stepc.txt (the 45 battle cases);
  * p5d_probe_patch.py and p5d_probe_report.py (`g`'s state at a floor's and a boss
    area's frame start, 3D end and frame end: the pattern for decision 4's facts);
  * b_normal.sh, run by p5_normal.sh (ENGINE_ARGS=--verbose for the leaked instances).
- Times: the 285 floor cases with the log about 25 minutes, a full run about 36 (3 jobs,
  about 5 GB free); a full set about 8 GB. The UI is in every mode: loop on a smaller set
  (the floor cases, the dialog, fade and pause cases, a few per mode).

Deliverables, in this order:

0. The baseline: tools/check.sh reports 0 failed; the cases you loop on, with the log, on
   the commit you start from, compared with p5dafter.
1. The facts (above), in plan 10.
2. The work, with the check:
   - the normal runs: p5_normal.sh's four, and one through the menu, a store and a
     cutscene;
   - the final run: every case with `--battle-log`, compared with p5dafter.
3. The docs: ARCHITECTURE 4, 12 and 15 (what the bridge still serves); plan 10 (the
   part's results), 12 if a new limit shows, 13 (decision 8 as applied), 14 and HANDOFF.
4. The next prompt (PHASE_PROMPTS.md, "The next prompt"): the next part of the division.

The report's own items:
- what of the bridge each mode still uses after this part, and why;
- whether part 4 still fits one prompt, and plan 10's division otherwise.
