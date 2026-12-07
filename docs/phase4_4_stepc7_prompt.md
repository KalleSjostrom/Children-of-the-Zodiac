Continue step C of the battle (plan 9.4, "Step C of the battle") in this Godot 4.7 project,
its part 7: the logic's move. `Battle`'s update and `BattleManager` (the modes, the queue,
the buttons) become the battle's scene's own code; the battle's own `Scheduler` waits become
the scene's timers; the effects' waits become signals. It is the last part of step C. What a
player does in a battle must stay the same: the same battles (the battle log) in every case,
and every picture.

The standing rules in docs/PHASE_PROMPTS.md apply.

Why now: parts 1 to 6 are done (plan 9.4, "Results of step C's part 6"). Every motion, timer
and node of the battle is its scene's, and the scene places its own drawing. What is left of
the legacy battle is its logic and the calls that drive it. Moving it ends step C and leaves
phase 5 the drawing's twins and the bridge.

Decisions (plan 9.4, "Prepared after parts 3 and 4"; plan 12, "Where a node moves in the
frame", "The devices' OR"). Confirm or change each before running this prompt:

1. Where in the frame the battle's update runs.
   - Proposal: where it runs now. The starter's update (`Labyrinth.update`,
     `BossBattleArea.update`) calls the scene's update inside `Game.update`, after AutoPlay,
     the input poll and `Scheduler.process`. The scene has no `_process` for its logic.
   - Why: every other point moves the battle's events by a frame (AutoPlay's presses and
     `console` lines, the effects' steps), and the battle log is the check.
   - Alternatives: the scene's `_process` before Main's frame (−1: the buttons read a frame
     late, `console` lines land after the update); after Main's frame (the draw a frame
     behind the logic).
2. The buttons.
   - Proposal: the scene reads phase 4.3's wrapper as `BattleManager.update` does now
     (`gameActions[…]`, Right and Left as keys): the devices' OR and the repeat unchanged.
   - Why: reading `Input` changes AutoPlay's presses (a held key repeats; plan 12, "The
     devices' OR") and nothing in the battle needs it.
   - Alternative: `Input` actions with ARCHITECTURE 16's repeat (the cases the probe of 9.3
     lists re-recorded).
3. The effects' waits (`isDestroyed`, `isReady`, `isDead`).
   - Proposal: signals of `EffectPacket` (an impact, ready for the next system, finished),
     emitted in its `step()` where the reads are now, which the scene's logic connects to;
     the reads go.
   - Why: the same frames (the step runs inside the update, option C), and the plan's target.
   - Alternative: keep the reads (no change).

In scope, in this order:
- The facts, from the code (a probe only where reading is not enough):
  * `BattleManager.update` and `Battle.update`: the modes and their order, the 18 button
    reads, the calls into the parts (plan 9.4, "The facts (part 1)": "The update", "The
    input");
  * the battle's own `Scheduler` waits: the open wound's two 1000 ms sleeps, the 2500 ms
    before a game over or a boss's last words, the 800 ms after a boss's death
    (`Battle.gd`), `CharacterRow.testShowCharacters`' `waitUntil`;
  * the calls into `Battle` and `BattleManager` from outside: the starters, the console
    (`cast`, `kill`, `skip battle`, `heal`), AutoPlay (`battlemode`), the battle log, the
    music.
- The logic in the scene, as decision 1 says: `BattleManager`'s and `Battle`'s update and
  state as the scene's code (or nodes it runs); the legacy classes thin or gone.
- The waits on the scene's timers (ARCHITECTURE 15, "Timers in a node"); nothing of the
  battle left in the `Scheduler`; no timer outlives its node.
- The buttons as decision 2 says; the effects' waits as decision 3 says.

Not in scope:
- The drawing: the twins, the info texture, the top layer's bridge path, the minimap; phase
  5; decision 8's look changes (`Battle.tscn` under the rig, the fonts, the cards).
- `EnemyLogic`, `HitElement`, `Card.use` and the random draws beyond the calls the move
  needs; the starters' own logic.
- The audio tickets and the saves' quirks (tickets/triage.md).

Read first:
- docs/PHASE_PROMPTS.md.
- docs/MODERNIZATION_PLAN.md: 9.4 from "Step C of the battle" to its end (the facts of part
  1, "Prepared after parts 3 and 4", the results of parts 4 to 6); 12 ("Where a node moves
  in the frame", "The devices' OR", "Pending callbacks at quit"); 13 (decisions 3 and 6).
- docs/ARCHITECTURE.md: sections 15 ("Step C"), 16 (input) and 17 (the Game autoload).
- docs/HANDOFF.md (running Godot, AutoPlay, tools/check.sh, project copies, the memory
  watchdog), docs/PORTING.md.
- The code: src/battle/Battle.gd, BattleManager.gd, BattleAnimation.gd; scenes/battle/;
  src/labyrinth/Labyrinth.gd and src/battle/BossBattleArea.gd (the starters);
  main/BattleLog.gd; src/util/Scheduler.gd.

State:
- Step C's part 6 is committed.
- tools/parity/out:
  * c6after: part 6's final run, every case with `--battle-log` (446 cases, 11,656 shots;
    3 script, 2,421 error and 16 exit leak lines; the 45 battle cases' 2,621 events);
  * a2alog: the audio part's set with the music on (keep it);
  * c42after is mine.
- out/_work:
  * errcounts.py; b_logdiff.py (whole logs without the [battle] lines);
  * c6_final.sh (the full run with the log and its compares: the pattern for yours);
  * battle_cases_stepc.txt (the 45 battle cases);
  * b_normal.sh, run by c6_normal.sh (ENGINE_ARGS=--verbose for the leaked instances): A6
    and B6 (b_normal/battle_boss3.txt, game_over5.txt) and A6c and B6c (battle_boss6.txt,
    game_over6.txt: Colliding and Demolish cast too).
- Times: the 45 battle cases with the log about 10 minutes; a full run about 36 minutes with
  3 jobs at about 5 GB free; a full set about 8 GB.

Deliverables, in this order:

0. The baseline: tools/check.sh reports 0 failed; the 45 battle cases with the log on the
   commit you start from, compared with c6after (shots and events).
1. The facts (above), in plan 9.4.
2. The logic in the scene, with the check:
   - the normal runs: c6_normal.sh's four runs;
   - the final run: every case with `--battle-log`, compared with c6after.
3. The docs: ARCHITECTURE 15 ("Step C" part 7; "After the closing": what stays legacy) and
   16 if the buttons change; plan 9.4, "Results of step C's part 7"; plan 12 if a new limit
   shows; plan 13 (decisions 3 and 6: step C done); plan 14 and HANDOFF.
4. The next prompt (PHASE_PROMPTS.md, "The next prompt"): by the plan's order after step C.

The report's own items:
- what is left of the legacy battle, and why;
- each event that moved in the battle log, by kind, and the decision it comes from.
