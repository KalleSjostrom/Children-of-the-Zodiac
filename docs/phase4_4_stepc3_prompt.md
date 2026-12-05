Continue step C of the battle (plan 9.4, "Step C of the battle") in this Godot 4.7 project,
its parts 3 and 4 in one go: every motion of the battle but the effects', as nodes of the
battle's scene that own their motion. What a player sees and does in a battle must stay the
same: the same battles (turns, cards, damage) in every case, and pictures a player cannot
tell apart from today's.

The standing rules in docs/PHASE_PROMPTS.md apply: the tolerance, the check, the workflow,
the constraints, the docs, the report and the next prompt.

Why now, and why together: parts 1 and 2 are done (plan 9.4, "Results of step C's part 1"
and "part 2") and set the pattern: a node per motion in `BattleScene` (`Slide`,
`RisingText`), its legacy part keeping its API and reading the node, the state handed back
when the node goes. What is left before the effects applies that pattern, so plan 9.4's
parts 3 and 4 ("The order of the parts") are one rollout, not two pilots.

Decision (proposed in plan 9.4, "Prepared after part 2"; confirm or change it before running
this prompt): option C for the steps the legacy takes after its logic or in its draw.
- The node takes its step where the legacy part stepped, called from there: the current
  deck's cards from the end of `Battle.update` (where `currentDeck.updatePos()` is), the
  weapon's slots and mode icon from `GLSlot.draw`, the attack name from `Attack.draw`, the
  enemy's slice from its draw. The node owns its state and its rate (`Main.frame_seconds`);
  the legacy update or draw decides when it steps.
- Why: the pictures stay identical, so there is nothing to sort through, and the pauses come
  with it (only the current deck steps; no deck while a boss talks; no name for a dead
  enemy).
- Alternative: the node's own `_process` (`process_priority` −1, as `Slide`), a frame late
  for some starts. Acceptable where C is awkward for a motion; list those motions in the
  results.

In scope, in this order:
- The facts. Part 3's are in plan 9.4 ("Prepared after part 2"): correct them only where the
  code disagrees. Part 4's from the code, with a probe only where reading is not enough:
  * the enemy's attack frames: `BattleEnemy`'s coroutine on `Scheduler.sleep`, compensated
    with `J.currentTimeMillis()`; ENEMY_TURN waits on its hit and its end;
  * the enemy's `shakeit`, `rise`, `_recoverColor` and `slice` (a fade per draw, a 1500 ms
    timer);
  * the hide timers: `Object2D.hideFor` (`BattleEnemy`, `Creature3D`; the red flash reads
    it);
  * `SpoilsScreen`: its `Scheduler.every` steps (200 ms, then 700 ms, or 70 ms while
    paused) and its bars (`LevelUpBar`); `ResultScreen`.
  For each: what moves and how, who starts it and where in the frame, what pauses it, who
  reads it (above all, which logic waits on it), and what is left after a battle.
- The nodes, part 3 first, then part 4:
  * the current deck's cards (moves, rises into the weapon, turns), the weapon's slots and
    mode icon (flips), the attack name (its slide);
  * the enemy (the attack frames' timeline, shake, rise, colour, slice), the hide timers,
    the result and spoils screens (the spoils' steps and bars).
  * Rates: a card move 1.8 a second, a turn 600° a second, a vertical rise 2.4 a second,
    the name 3,600 px a second; the enemy's motions over their legacy durations. The
    flips' `==` tests on the angle become a clamp at the target.
  * The logic's waits (the hit frame and the attack's end, the spoils' steps, the slice's
    end and the hide timers where something reads them) stay on the game clock at the
    legacy's milliseconds. The random draws stay where they are (the critical drawn at
    every hit, the attack frames' order, the spoils' drop and gold).
  * The attack frames' coroutine also starts the enemy's card systems, plays sounds, shows
    and hides the party's row, shakes the camera and calls `exit` (a boss's next place).
    Keep those calls and their order; only the timeline moves to the node.
  * `GLCard`, `FlatObj`, `GLSlot`, `GLDeck`, `GLWeapon`, `Attack`, `BattleEnemy`,
    `Object2D`, `SpoilsScreen` and `ResultScreen` keep their API and read their nodes, as
    `Hideable` reads its `Slide`.
  * Ownership as in parts 1 and 2: a node exists only while the battle's scene runs it, and
    is freed with the scene or when the scene lets go of it (`BattleScene.set_deck`); its
    part takes its state back then. A deck lives on its character: its cards keep their
    places and turns from battle to battle (plan 12, "Nodes that outlive their battle"). A
    pending timer must not outlive its node (plan 12, "Pending callbacks at quit").
  * Stay as they are: the views (step B's `PanelQuad`s, `ShadowText`, `EnemyView`); the
    hand (`GLHand`) and the deck's pointer (they jump: no motion); the rows' progress bars
    (they take a percent the logic sets: no motion).

Not in scope: the effects (the card effects, `Animation`'s systems and its 400 ms, the
enemy's particle and card systems); the placement and the camera (its shake included); the
logic's move to the scene; the input through `Input`; the look (decision 8: the legacy
look kept); phase 5; the audio tickets and the saves' quirks (tickets/triage.md S1 to S7,
COTZ-045).

Read first:
- docs/PHASE_PROMPTS.md.
- docs/MODERNIZATION_PLAN.md: 9.4 from "Step C of the battle" to its end; 12 ("Where a node
  moves in the frame", "Nodes that outlive their battle", "Pending callbacks at quit"); 13
  (decisions 2, 6 and 8).
- docs/ARCHITECTURE.md sections 7 (the parity workflow), 15 ("Step C") and 17 ("Tools").
- docs/HANDOFF.md (running Godot, AutoPlay, tools/check.sh, project copies, the memory
  watchdog), docs/PORTING.md.
- The code: scenes/battle/ (BattleScene, Slide, RisingText: the pattern),
  src/battle/equipment/, src/battle/enemy/BattleEnemy.gd and Attack.gd,
  src/battle/resultScreen/, src/battle/bars/LevelUpBar.gd, src/graphics/TimeHideable.gd,
  src/battle/Battle.gd, main/BattleLog.gd.

State:
- Step C's part 2 is committed.
- tools/parity/out: c2after (part 2's final run, 446 cases, 11,656 shots; 3 script, 2,421
  error and 16 exit leak lines), c2blog (part 2's 45 battle cases with `--battle-log`; 2,621
  events), a2alog (the audio part's set with the music on: keep it). c42after is mine.
- out/_work: errcounts.py; b_logdiff.py (whole logs without the [battle] lines);
  c2_after.sh (a stage script with its compares, the pattern for yours, and how c2after and
  c2blog were recorded); battle_cases_stepc.txt (the 45 battle cases); b_normal.sh with
  b_normal/battle_boss.txt (a random battle, then Grivera's boss) and game_over.txt
  (Serphia lost to a game over), run by c2_normal.sh (c2_normal_v.sh with the engine's
  `--verbose`; engine flags go in ENGINE_ARGS); c2_p3_probe_patch.py and c2_p3_report.py
  (where part 3's motions start in the frame); c2_text_probe_patch.py and
  c2_text_report.py (part 2's frame-by-frame probe, the pattern if you need one).
- Times: the 45 battle cases with the log about 10 minutes, a full run about 36 with 3 jobs
  at about 5 GB free, a full set about 8 GB.

Deliverables, in this order:

0. The baseline: tools/check.sh reports 0 failed; the 45 battle cases with the log on the
   commit you start from, compared with c2blog (shots and events).

1. The facts (above), in plan 9.4, where they add to it or differ from it.

2. The nodes, with the check. The normal run goes through a random battle (cards chosen,
   discarded and saved, the weapon flipped, the enemy's attacks, the spoils), a boss and a
   game over: extend b_normal/battle_boss.txt if it does not do all of these. The final
   runs: every case and the battle cases with the log. One full run with `--battle-log` can
   be both (part 1 showed the log changes no shot and no other line): compare it with
   c2after (shots; logs without the [battle] lines, b_logdiff.py; per-case error and leak
   lines) and with c2blog.

3. The docs: ARCHITECTURE 15, "Step C" (parts 3 and 4); plan 9.4, "Results of step C's
   parts 3 and 4"; plan 13, decision 6: the tolerance of 2026-12-05 (PHASE_PROMPTS.md);
   plan 14 and HANDOFF.

4. The next prompt (PHASE_PROMPTS.md, "The next prompt"): the rest of step C (the effects;
   the placement and the camera, with decisions 8 and 2; the logic's move to the scene).
   Write in plan 9.4 how the rest divides into prompts, and write the first of them.

The report's own items:
- how each motion works now: who starts, steps, pauses and reads it, and where in the frame;
- the motions that step in their own `_process` instead of option C, and why.
