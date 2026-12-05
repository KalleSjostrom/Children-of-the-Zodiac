Continue step C of the battle (plan 9.4, "Step C of the battle") in this Godot 4.7 project,
its parts 3 and 4 in one go: every motion of the battle but the effects', as nodes of the
battle's scene that own their motion. That is the deck (the current deck's cards' moves,
rises into the weapon and turns; the weapon's slots' and mode icon's flips), the attack
name's slide, the enemy (its attack frames with the hit that ENEMY_TURN waits on, its shake,
rise, colour and slice), the hide timers (`Object2D.hideFor`: the enemy's and the
creatures'), and the result and spoils screens (the spoils' steps and bars). What a player
sees and does in a battle must stay the same: the same battles (turns, cards, damage) in
every case, and pictures a player cannot tell apart from today's.

Why now, and why together: parts 1 and 2 are done (plan 9.4, "Results of step C's part 1"
and "part 2") and set the pattern: a node per motion in `BattleScene` (`Slide`,
`RisingText`), its legacy part keeping its API and reading the node, the state handed back
when the node goes. What is left before the effects applies that pattern, so plan 9.4's
parts 3 and 4 ("The order of the parts") are one rollout, not two pilots.

The tolerance (decided 2026-12-05): the motion has to look right, not match the legacy
floats. A card move of 0.3 s or 0.3000001 s, a step of 0.03 or 0.030000000000000002: no one
can tell. Use plain per-second rates and no contortions to reproduce legacy float bits.
Two kinds of timing, treated differently:
- What the logic waits on (the enemy's hit frame and its attack's end, which ENEMY_TURN
  reads; the spoils' steps; the slice's end and the hide timers where a draw or the logic
  reads them): keep them on the game clock at the legacy's milliseconds. A node timer does
  that without effort, and the battle log and the time-based AutoPlay cases depend on it.
- What only the draw reads (the cards, the slots, the name, the enemy's shake, rise, colour
  and slice fade, the spoils' bars): it only has to look the same. A frame early or late,
  or a rounding off, is fine.

Decision (proposed in plan 9.4, "Prepared after part 2"; confirm or change it before running
this prompt): option C for the steps the legacy takes after its logic or in its draw. The
node takes its step where the legacy part stepped, called from there: the current deck's
cards from the end of `Battle.update` (where `currentDeck.updatePos()` is), the weapon's
slots and mode icon from `GLSlot.draw`, the attack name from `Attack.draw`, the enemy's
slice from its draw. The node owns its state and its rate (`Main.frame_seconds`); the legacy
update or draw decides when it steps. Why C: the pictures stay identical, so there is
nothing to sort through, and the pauses come with it (only the current deck steps; no deck
while a boss talks; no name for a dead enemy). Where C is awkward for a motion, the node's
own `_process` (`process_priority` −1, as `Slide`) is acceptable: list such motions in the
results by kind and count, not shot by shot.

In scope, in this order:
- The facts (deliverable 1), short. Part 3's are in plan 9.4 ("Prepared after part 2"):
  correct them only where the code disagrees. Part 4's from the code, with a probe only
  where reading is not enough. For the enemy's attack frames (`BattleEnemy`'s coroutine on
  `Scheduler.sleep`, compensated with `J.currentTimeMillis()`), its `shakeit`, `rise`,
  `_recoverColor` and `slice` (the per-draw fade and the 1500 ms timer), `hideFor`
  (`BattleEnemy`, `Creature3D`; the red flash reads it), `SpoilsScreen` (its
  `Scheduler.every` steps: 200 ms, then 700 ms or 70 ms paused) and its bars
  (`LevelUpBar`), and `ResultScreen`, find:
  * what moves and how;
  * who starts it, and where in the frame;
  * what pauses it;
  * who reads it, and above all which logic waits on it;
  * what is left after a battle.
  The attack frames' coroutine also starts the enemy's card systems (the effects: they stay),
  plays sounds, shows and hides the party's row, shakes the camera (`Camera.shakeit`: it
  stays, with the camera's part) and calls `exit` (a boss's next place). Keep those calls and
  their order; only the timeline moves to the node. Add to plan 9.4 only what adds to it or
  differs from it.
- The nodes, part 3 first, then part 4:
  * Rates at today's speed (decision 6) as plain per-second rates: a card move 1.8 a second,
    a turn 600° a second, a vertical rise 2.4 a second, the name 3,600 px a second; the
    enemy's shake, rise, colour recovery and slice over their legacy durations. A motion
    ends by clamping at its target, not by landing on an exact float: the flips' `==` tests
    on the angle become a clamp.
  * The logic's waits as timers on the game clock at the legacy's milliseconds (above), the
    random draws where they are (the critical drawn at every hit, the attack frames' order,
    the spoils' drop and gold).
  * `GLCard`, `FlatObj`, `GLSlot`, `GLDeck`, `GLWeapon`, `Attack`, `BattleEnemy`,
    `Object2D`, `SpoilsScreen` and `ResultScreen` keep their API and read their nodes, as
    `Hideable` reads its `Slide`.
  * Ownership as in parts 1 and 2: a node exists only while the battle's scene runs it and
    is freed with the scene or when the scene lets go of it (`BattleScene.set_deck`), and
    its part takes its state back then. A deck lives on its character, so its cards keep
    their places and turns from battle to battle (plan 12, "Nodes that outlive their
    battle"). A pending timer must not outlive its node (plan 12, "Pending callbacks at
    quit").
  * Delete what the nodes replace (the legacy steps, the coroutines); no `--legacy=` flag.
    Do not comment it out: the git history is the archive.
  * The views stay as they are (step B's `PanelQuad`s, `ShadowText`, `EnemyView`). The hand
    (`GLHand`) and the deck's pointer jump (no motion): they stay legacy. The rows' progress
    bars only take a percent the logic sets (no motion): they stay.
- Mind ARCHITECTURE section 17, "Tools", and plan 12, "Where a node moves in the frame".
- Prepare the rest of step C (the effects; the placement and the camera, with decisions 8
  and 2; the logic's move to the scene) in as few parts as possible (deliverable 4).

Not in scope: the effects (the card effects, `Animation`'s systems and its 400 ms, the
enemy's particle and card systems); the placement and the camera (its shake included); the
logic's move to the scene; the input through `Input`; the look (decision 8: the legacy look
kept); phase 5; the audio tickets and the saves' quirks (tickets/triage.md S1 to S7,
COTZ-045).

Read first:
- docs/MODERNIZATION_PLAN.md: 9.4 from "Step C of the battle" to its end (the facts, the
  target layout, time, the order of the parts, both parts' results, "Prepared after part
  2"), 12 ("Where a node moves in the frame", "Nodes that outlive their battle", "Pending
  callbacks at quit"), 13 (decisions 2, 6 and 8) and 14.
- docs/ARCHITECTURE.md sections 3, 6 and 7 (flags, determinism, the parity workflow), 15
  (the battle: "Step C"), 17 ("Tools").
- docs/HANDOFF.md (running Godot, AutoPlay, tools/check.sh, project copies, the memory
  watchdog), docs/PORTING.md (the rules for legacy files you touch), scenes/battle/
  (BattleScene, Slide, RisingText: the pattern), src/battle/equipment/,
  src/battle/enemy/BattleEnemy.gd and Attack.gd, src/battle/resultScreen/,
  src/battle/bars/LevelUpBar.gd, src/graphics/TimeHideable.gd, src/battle/Battle.gd,
  main/BattleLog.gd.

State:
- Step C's part 2 is committed. If git status shows it uncommitted, stop and tell me. Start
  from a clean, committed tree; this prompt file doesn't count.
- tools/parity/out holds three sets of yours:
  * c2after: part 2's final run, 446 cases, 11,656 shots; 3 script, 2,421 error and 16 exit
    leak lines;
  * c2blog: part 2's 45 battle cases with --battle-log, the battle log's reference, 2,621
    events;
  * a2alog: the audio part's set with the music on.
  c42after is mine; leave it. out/_work holds the helper scripts:
  * errcounts.py;
  * b_logdiff.py: whole logs without the [battle] lines;
  * c2_after.sh: a stage script per recording group with its compares, the pattern for
    yours, and how c2after and c2blog were recorded;
  * battle_cases_stepc.txt: the 45 battle cases;
  * b_normal.sh with b_normal/battle_boss.txt (a random battle, then Grivera's boss) and
    game_over.txt (Serphia lost to a game over); c2_normal.sh runs them, c2_normal_v.sh
    again with the engine's --verbose (engine flags go in ENGINE_ARGS: b_normal.sh's own
    arguments go to the game, after "--");
  * c2_p3_probe_patch.py, c2_p3_report.py: where each of part 3's motions starts in the
    frame;
  * c2_text_probe_patch.py, c2_text_report.py: part 2's frame-by-frame probe, the pattern if
    you need one.
  * Make project copies under tools/parity/out/_<name> with robocopy from PowerShell with
    backslash paths (HANDOFF), never in the session scratchpad. Run the copy's own
    tools/check.sh (0 failed) before you record or probe from it, and keep
    tools/parity/watchdog.ps1 running beside multi-job runs.
  * The 45 battle cases with the log take about 10 minutes, a full run (446 cases) about 36
    with 3 jobs at about 5 GB free; check the available memory first. Run nothing beside a
    recording, not even a headless compare or tools/check.sh. A full set is about 8 GB;
    delete intermediate sets once compared. Never edit a script a background run is
    executing (give each stage its own file).
- If the Godot editor is open on the project, close it while recording (it rewrites
  project.godot when it saves). If I change one of your files while you work, keep my change
  and tell me.
- A normal run's saves go to an APPDATA scratch folder, never to my user://saves/.

Decisions (decided: plan 13, 2026-12-03 and 2026-12-05): step C now, the battle first (3);
today's speed as per-second rates (6), looking right rather than float-exact (above); the
legacy look (8); and this prompt's decision (above).

The check:
- While you work, check on the 45 battle cases with the log, not the full set.
- The battle log, in every battle case (`battle_log_compare.py`):
  * the same events in the same order, with the same details (targets, damage, criticals)
    and the same random draws;
  * the same game times where the decisions keep them, which should be everywhere. If a
    time moves, a frame or two (`--tolerance=34`) is acceptable with its reason given by
    kind;
  * a different event, order, damage or draw is a bug, unless an AutoPlay press lands on a
    different frame: then say so, and do not bend the code to avoid it.
- Parity, every case once at the end:
  * identical where the decision keeps the pictures (expected for part 3);
  * any other differences grouped by kind: which motion, how many cases and shots, how far
    off. Look at a few diff images per kind; no shot-by-shot list;
  * a difference a player could notice is a bug: a part missing or extra, a wrong picture,
    a motion that jumps, stops or pauses differently where it shows.
  * Only if parity shows differences: a frame-by-frame probe of the moving parts (a baseline
    copy against a changed one, the 45 battle cases headless) to sort them.
- A normal run through a random battle (cards chosen, discarded and saved, the weapon
  flipped, the enemy's attacks, the spoils), a boss and a game over: no error, exit code 0.
  Extend b_normal/battle_boss.txt if it does not do all of these.

Deliverables, in this order:

0. Baseline: tools/check.sh reports 0 failed. Record the 45 battle cases with the log on the
   commit you start from, and compare them with c2blog (shots and events): they should be
   identical. c2after stands for the other cases' baseline (it was recorded on this tree).
   If a non-battle case differs at the end, record that case on a copy of the baseline
   commit before you explain it.

1. The facts (above), in plan 9.4, where they add to it or differ from it.

2. The nodes (parts 3 and 4), with the check above. The final runs: every case, and the
   battle cases with the log. One full run with --battle-log can be both, since part 1
   showed the log changes no shot and no other line. Compare it with c2after (shots; logs
   without the [battle] lines, b_logdiff.py; per-case error and leak lines) and with
   c2blog. Then your final sets replace c2after and c2blog: delete those two.

3. Docs, short:
   * ARCHITECTURE section 15, "Step C": parts 3 and 4, the conventions a later part needs;
   * plan 9.4, "Results of step C's parts 3 and 4", a page at most: what was built and
     deleted, what the plan had wrong, the check's numbers. Facts only where they change
     what comes next; the detail belongs in the code's comments and ARCHITECTURE;
   * plan 13, decision 6: the tolerance of 2026-12-05;
   * plan 12, if a new limit shows;
   * plan 14 and HANDOFF: the new state.

4. Prepare the rest of step C (the effects; the placement and the camera, with decisions 8
   and 2; the logic's move to the scene) in as few parts as possible. Say which can share
   one prompt, the decisions each needs with a recommendation, and where you would split,
   why. Do not split a part only to keep a check exact.

Constraints:
- Do not change legacy game logic or content: the battles must be the same (the battle log
  tells). A port bug found on the way may be fixed as its own listed change.
- Legacy files follow PORTING.md; new files follow ARCHITECTURE.md.
- tools/check.sh must report 0 failed. Run Godot from bash with < /dev/null. Screenshots need a
  window (not --headless). Ad-hoc runs end themselves (AutoPlay quit, --quit-after-ms). Check
  every run's exit code.
- Do not commit. Leave the changes in the working tree for me to review.

When done, report:
- how each motion works now: who starts, steps, pauses and reads it, and where in the frame;
  what the plan had wrong;
- what was built, deleted and changed (files, line counts), and what stays and why;
- the battle log's results and the parity results (by kind; the error and leak lines; the
  normal run);
- anything that surprised you;
- the rest of step C: the parts, their decisions and a recommendation.
