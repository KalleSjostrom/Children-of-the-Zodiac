Phase 5's dungeon part (plan 10, "The division", part 2) in this Godot 4.7 project: a floor's
and a boss area's 3D on the battle's pattern. Their legacy `draw` methods (`Labyrinth.draw`
and what it calls for the floor, the minimap, the inventory's objects, the weather and the
save points; `BossBattleArea.draw` around its battle) stop going through `g`: each part sets
its nodes' state from its own values and a drawing state, and the mode's scene shows them.
Every picture of a floor, a boss area and a battle must stay the same, and so must the
battle log.

The standing rules in docs/PHASE_PROMPTS.md apply.

Why now: the battle draws without `g` (plan 9.4, "Results of phase 5's battle part"). What
still ties it to the bridge is its starter: the battle takes its state from the floor's `g`
(`Graphics.state_for_scene`) and hands it back. The floor's 3D is the bridge's last 3D user
(the minimap is legacy 3D captured every frame), and the battle set the pattern.

Decisions (plan 10, "The division"; plan 13, decisions 2 and 8). Confirm or change each
before running this prompt:

1. The minimap.
   - Proposal: `MapRenderer`'s twin sets its `MinimapPart`s' state as the battle's twins do
     (a drawing state, the transforms as values, `LegacyMaterials`): the same parts, the
     same picture; no capture of legacy 3D (`begin_capture_3d`, `Utils3D.draw3D`, the disk).
   - Why: about a fifth of the floor's `g` calls, and the last legacy 3D drawn each frame.
   - Alternatives: a minimap scene built once (a look change: a ticket); keep the capture
     until the bridge's deletion.
2. The battle's boundary.
   - Proposal: the floor's and the boss area's drawing state, built from their own values
     (the fog and lights, the colour and alpha test their drawing leaves), is where the
     battle's starts, and the battle's end state goes back to the starter; `state_for_scene`
     and `state_from_scene` go.
   - Why: the same pictures without `g` between the two.
   - Alternative: keep the boundary on `g` until part 3.
3. The floor's 2D (the mission, the dialog and card info, a door's tutorial) and a riddle
   over a floor.
   - Proposal: left on `g` and `show_ui` until part 3 (the UI's order); a riddle's weather
     slot stays `reserve_scene_slot` until part 4.
   - Why: they are the shared UI's, whose order part 3 decides.
   - Alternative: the floor places its mission and a door's tutorial now (a second UI order
     to merge in part 3).

In scope, in this order:
- The facts, from the code (a probe only where reading is not enough):
  * the floor's twins: each `g` call that feeds a node or a node's state (`Camera.lookAt`,
    `show_scene`, the weather's and the save points' `render_state_3d`, the inventory's
    objects, the minimap's batches), and what flows from part to part (the fog, the lights,
    the colour, the alpha test, the modelview) into the battle and into the floor's 2D;
  * a boss area's: what `BossBattleArea.draw` draws around the battle (its weather,
    `battleBacks.*`, never runs: no place has a `particles` entry, plan's appendix);
  * what of `Graphics`, `GLBackend` and `Utils3D` parts 3 to 6 still need after this part.
- A floor's and a boss area's 3D without `g`, as decisions 1 to 3 say.
- `src/battleBacks/` and `BossBattleArea`'s weather deleted (dead code).

Not in scope:
- The UI's order and the 2D twins (parts 3 and 4), the frame (5), the bridge's deletion (6).
- Decision 8's look changes; the floor's motion (the other modes' step C).
- The audio tickets and the saves' quirks.

Read first:
- docs/PHASE_PROMPTS.md.
- docs/MODERNIZATION_PLAN.md: 10 (the facts and the division); 9.4 "The facts (phase 5's
  battle part)" and "Results of phase 5's battle part"; 7.5 (the floor's step B); 12 ("A
  new child resets its siblings' draw order"); 13 (decisions 2 and 8).
- docs/ARCHITECTURE.md: sections 4 and 6; 10 (dungeons as scenes); 15, "Phase 5's battle
  part".
- docs/HANDOFF.md (running Godot, AutoPlay, tools/check.sh, project copies, the watchdog).
- The code: src/labyrinth/ (Labyrinth.gd, MapRenderer.gd, Camera.gd, Node.gd,
  LabyrinthRenderer.gd, inventory/, mission/); src/weather/; src/particleSystem/SaveSystem.gd;
  src/battle/BossBattleArea.gd; scenes/dungeons/; the pattern in
  scenes/battle/BattleDrawState.gd, BattleLayers.gd and src/battle/BattleManager.gd;
  src/graphics/Graphics.gd (the entry points they call).

State:
- Phase 5's battle part is committed.
- tools/parity/out:
  * p5after: the battle part's final run, every case with `--battle-log` (446 cases,
    11,656 shots; 3 script, 2,421 error and 16 exit leak lines; the 45 battle cases' 2,621
    events);
  * a2alog: the audio part's set with the music on (keep it);
  * c42after is mine.
- out/_work:
  * errcounts.py; b_logdiff.py (whole logs without the [battle] lines);
  * p5_final.sh (the full run with the log and its compares: the pattern for yours);
  * p5_work.sh (the 45 battle cases and their compare); battle_cases_stepc.txt;
    lab_cases_close.txt (the 285 cases on a floor or in a boss area, their battles'
    included);
  * b_normal.sh, run by p5_normal.sh (ENGINE_ARGS=--verbose for the leaked instances): four
    runs: Forest Path's rain and a battle, Grivera's save point and boss, Serphia's boss area
    (Colliding and Demolish cast in two).
- Times: the 45 battle cases with the log about 10 minutes; a full run about 36 minutes with
  3 jobs at about 5 GB free; a full set about 8 GB.

Deliverables, in this order:

0. The baseline: tools/check.sh reports 0 failed; lab_cases_close.txt's cases with the log
   on the commit you start from, compared with p5after.
1. The facts (above), in plan 10.
2. The floor's and the boss area's 3D without `g`, with the check:
   - the normal runs: p5_normal.sh's four;
   - the final run: every case with `--battle-log`, compared with p5after.
3. The docs: ARCHITECTURE 4, 6, 10 and 15 (what the bridge still serves); plan 10 (the
   part's results), 12 if a new limit shows, 13 (decisions 2 and 8 as applied), 14 and
   HANDOFF.
4. The next prompt (PHASE_PROMPTS.md, "The next prompt"): the next part of the division.

The report's own items:
- what of the bridge a floor and a boss area still use after this part, and why;
- whether plan 10's division still holds (each part's size and decisions).
