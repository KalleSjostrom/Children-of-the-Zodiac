Start phase 5 (plan 10, "Phase 5: remove the emulation") in this Godot 4.7 project: its facts
and its division into parts, then its first part, the battle's drawing. The battle's legacy
`draw` methods (the twins) stop going through `g` and the 3D bridge: each part sets its own
nodes' state, and the battle's scene shows them. Every picture of a battle must stay the same,
and so must the battle log.

The standing rules in docs/PHASE_PROMPTS.md apply.

Why now: step C of the battle is done (plan 9.4, "Results of step C's part 7"). The battle's
logic, waits, motion and nodes are its scene's, and the scene places and orders its own
drawing (`BattleLayers`). What still ties the battle to the bridge is the twins' `g` calls
(the render state and corners each node takes, the texts' and the top layer's `show_ui`) and
the bridge's entry points for the starter's drawing after the battle (plan 9.4, "Results of
step C's part 6": "What is left of the bridge's battle path"). Phase 5 can remove the
emulation only where a mode places its nodes itself, and the battle is the first such mode.

Decisions (plan 10; plan 13, decisions 3 and 8; plan 9.4, "Results of step C's part 6").
Confirm or change each before running this prompt:

1. Phase 5's order.
   - Proposal: the battle's drawing first (this prompt); the facts divide the rest (the other
     modes' twins, the frame: `Game` and `Music` in their own `_process`, `update(ms)` to
     `_process(delta)`; the bridge's deletion last), each part a prompt.
   - Why: the battle is the bridge's largest user (about 200 of the ~780 `g.` calls with the
     cards' and the effects', every `show_quad`, most `show_node`) and the only mode whose
     scene already orders its nodes.
   - Alternatives: the other modes' step C first (their motion on nodes, decision 3); the
     frame first (every mode at once, with no picture-free check of its own).
2. The starter's drawing after the battle (the weather's front pass, the minimap, the
   mission, the dialog: decision 8's order).
   - Proposal: kept where it is, in the battle's last layer and after the battle's 2D, through
     the battle's scene (a call of its own) instead of the bridge's `scene_slot`,
     `continue_scene_chunk`, `continue_3d_in` and `show_canvas`.
   - Why: the same pictures, and the bridge's chunks can go with the starter's twins later.
   - Alternative: the starter's 3D under the battle (a picture change wherever the battle's
     drawing ends in 3D).
3. The info panels' texture (`Creature3D.updateTexture`: `GraphicHelp` draws into an Image).
   - Proposal: kept (CPU drawing into an Image is not the GL emulation).
   - Why: the same pixels; replacing it changes the fonts (decision 8's look).
   - Alternative: Controls in a SubViewport (a look change, its own ticket).

In scope, in this order:
- The facts, from the code (a probe only where reading is not enough):
  * phase 5's inventory: per mode, what still goes through `g` (the `draw` methods, the
    bridge's entry points they call, the GL state they set) and what each mode's scene
    already places itself; the frame (`Main`'s order, `Game.update` and `draw`, `Music.tick`,
    `Values.originalFrameStep`); what `Graphics.gd`, `GLBackend.gd`, `Utils3D`, `Object2D`
    and `GameTexture`'s texture path still serve;
  * the division of phase 5 into parts, in plan 10, with the decisions each needs;
  * the battle's twins: each `g` call that feeds a node (colour, matrices, binds, the alpha
    test, blending, the modelview, `material_3d`), the texts' and the top layer's `show_ui`.
- The battle's drawing without `g`, as decisions 2 and 3 say: each part sets its nodes'
  state from its own; `BattleLayers` takes the nodes from the parts; the bridge's battle path
  goes (what the starters still need of it stays, named).
- The battle's top layer (the result and spoils screens, the flash, the legend's icons, the
  tutorial) as the scene's nodes.

Not in scope:
- The other modes' twins, the frame and the bridge's deletion: the parts the facts give.
- Decision 8's look changes (`Battle.tscn` under the rig, the fonts, the cards), decision 2's
  spheres' look, the info texture's look.
- The battle's logic and timing (step C, done); the audio tickets and the saves' quirks.

Read first:
- docs/PHASE_PROMPTS.md.
- docs/MODERNIZATION_PLAN.md: 10; 9.4 "Results of step C's part 6" and "part 7", "Prepared
  after part 7"; 13 (decisions 2, 3, 6 and 8).
- docs/ARCHITECTURE.md: sections 4 and 6 (the bridge, the calls between new and legacy
  code), 15 (the battle: step B's parts, "Step C" parts 6 and 7).
- docs/HANDOFF.md (running Godot, AutoPlay, tools/check.sh, project copies, the memory
  watchdog); docs/PORTING.md, 4 (the `g` API the twins call).
- The code: src/graphics/Graphics.gd and GLBackend.gd (the battle's entry points);
  scenes/battle/BattleLayers.gd and BattleScene.gd; the battle's twins (src/battle/,
  src/particleSystem/, src/cards/); src/labyrinth/Labyrinth.gd and
  src/battle/BossBattleArea.gd (the starters' drawing).

State:
- Step C's part 7 is committed.
- tools/parity/out:
  * c7after: part 7's final run, every case with `--battle-log` (446 cases, 11,656 shots;
    3 script, 2,421 error and 16 exit leak lines; the 45 battle cases' 2,621 events);
  * a2alog: the audio part's set with the music on (keep it);
  * c42after is mine.
- out/_work:
  * errcounts.py; b_logdiff.py (whole logs without the [battle] lines);
  * c7_final.sh (the full run with the log and its compares: the pattern for yours);
  * c7_after.sh (the 45 battle cases and their compare); battle_cases_stepc.txt;
  * b_normal.sh, run by c7_normal.sh (ENGINE_ARGS=--verbose for the leaked instances): four
    runs with battles on a floor and in a boss area (Colliding and Demolish cast in two).
- Times: the 45 battle cases with the log about 10 minutes; a full run about 36 minutes with
  3 jobs at about 5 GB free; a full set about 8 GB.

Deliverables, in this order:

0. The baseline: tools/check.sh reports 0 failed; the 45 battle cases with the log on the
   commit you start from, compared with c7after (shots and events).
1. The facts (above): the inventory and the division in plan 10, the battle's in plan 9.4.
2. The battle's drawing without `g`, with the check:
   - the normal runs: c7_normal.sh's four runs;
   - the final run: every case with `--battle-log`, compared with c7after.
3. The docs: ARCHITECTURE 4, 6 and 15 (the battle's drawing; what the bridge still serves);
   plan 10 (the division), 9.4 ("Results of phase 5's battle part"), 12 if a new limit
   shows, 13 (decisions 2 and 8 as applied), 14 and HANDOFF.
4. The next prompt (PHASE_PROMPTS.md, "The next prompt"): the next part of the division.

The report's own items:
- what of the bridge the battle still uses after this part, and why;
- phase 5's division, each part's size and the decisions it needs.
