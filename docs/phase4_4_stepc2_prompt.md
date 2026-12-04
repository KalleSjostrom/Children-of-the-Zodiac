Continue step C of the battle (plan 9.4, "Step C of the battle") in this Godot 4.7 project,
its part 2: the battle's attack texts (the damage, "Miss", "Critical Hit!", the cures, the
open wound's) as nodes that own their life and rise, and the ANIMATE mode's end reading them.
What a player sees and does in a battle must stay the same: the same battles (turns, cards,
damage, waits) in every case, the same pictures.

Why now: part 1 is done (plan 9.4, "Results of step C's part 1"): the battle log
(`--battle-log`) is the check, `BattleScene` holds the battle's nodes, and the slides move
themselves (`Slide`). By the facts' order (plan 9.4, "The order of the parts") the texts come
next: their life is stepped at the start of the battle's update, where a node at
`process_priority` −1 takes the same step on the same frame, and they are the first motion
the battle's logic waits on (ANIMATE ends when the texts are gone: `AttackText.isDone`), so
this part moves a wait the battle log checks to a node, with no decision to make.

In scope, in this order:
- The facts (deliverable 1): check plan 9.4's facts on the texts against the code and add
  what this part needs: who adds a text and from where in the frame (`Animation`'s impact and
  its text of a non-card turn, `EnemyLogic`'s hit, miss and heal, `Battle`'s open wound
  (a coroutine resumed with the frame's timers), the dev console's `cast`, `kill` and
  `skip battle` from an AutoPlay `console` line, before `Game.update`), who reads the texts
  (`Animation.update`'s `isDone` in ANIMATE, any other), who resets them (`Battle._init`,
  the open wound's end, `Animation.reset`'s commented-out reset) and what is left of them
  after a battle (`AttackText` is a static singleton: its list outlives the battle until the
  next battle's reset). The texts are drawn twice a frame in ANIMATE (`Animation.draw` and
  `Battle.drawBattle` both call `AttackText.draw`): a legacy fact the pictures keep.
- The texts as nodes: each text's life and rise owned by a node of the battle's scene
  (`BattleScene`) that steps itself in `_process` at today's speed as a per-second rate
  (decision 6: `FADE` × `LOGIC_INTERVAL` = 0.008 an update is 0.48 a second;
  `0.48 * Main.frame_seconds(delta)` is the same float as the legacy step at 60 frames a
  second, 125 steps to the end) at `process_priority` −1 (the legacy step was the first of
  the update after the slides); `AttackText` keeps its API (`add`, `addCenter`, `isDone`,
  `reset`, `draw`) and reads the nodes, as `Hideable` reads its `Slide`. Follow part 1's
  ownership: a node exists only while the battle's scene runs it and is freed with the
  scene (no node kept by a legacy object: in normal runs the game's objects leak at exit,
  plan 12, "Nodes that outlive their battle"); `AttackText` is a static singleton whose
  list outlives the battle, so it must not keep a freed node. A text that is done must be
  gone for `isDone` in the same frame (a node queued for deletion is still a child). A text's construction draws `J.random()` (`AttackTextText.x`, overwritten by
  `setXY`): keep the draw where it is (the battle log counts it). The view
  (`scenes/ui/AttackTexts.gd`, step B) stays as it is.
- Mind ARCHITECTURE section 17, "Tools", and plan 12, "Pending callbacks at quit".
- Prepare the next part (part 3 by the facts' order: the deck, the hand and the attack name),
  with the facts it needs and the decision it needs (below), or a recommendation.

Not in scope: the other parts of step C; the look (decision 8: the legacy look kept); the
input through `Input`; phase 5; the audio tickets and the saves' quirks (tickets/triage.md
S1 to S7, COTZ-045).

Read first:
- docs/MODERNIZATION_PLAN.md: 9.4 ("Step C of the battle": the facts, the target layout,
  time, the order of the parts, "Results of step C's part 1", "Prepared after part 1"),
  12 (above all "Where a node moves in the frame", "Logic timed by effects", "Pending
  callbacks at quit"), 13 (decisions 2, 6 and 8) and 14.
- docs/ARCHITECTURE.md sections 3, 6 and 7 (flags, determinism, the parity workflow), 15
  (the battle: "After the closing", "Step C"), 17 ("Tools").
- docs/HANDOFF.md (running Godot, AutoPlay, tools/check.sh, project copies, the memory
  watchdog), docs/PORTING.md (the rules for legacy files you touch), src/battle/AttackText.gd,
  src/battle/Animation.gd, scenes/battle/ (BattleScene, Slide: the pattern), main/BattleLog.gd.

State:
- Step C's part 1 is committed. If git status shows it uncommitted, stop and tell me. Start
  from a clean, committed tree; this prompt file doesn't count.
- tools/parity/out holds three sets of yours: c1after (part 1's final run with --mute: 446
  cases, 11,656 shots; its script, error and exit leak lines as plan 9.4's results say),
  c1blog (part 1's 45 battle cases with --battle-log: the battle log's reference) and a2alog
  (the audio part's set with the music on). c42after is mine; leave it. Record your baseline
  on the commit you start from (every case, and the battle cases with --battle-log) and
  compare it with c1after and c1blog: it should be identical. out/_work holds the helper
  scripts (errcounts.py; b_logdiff.py: whole logs without the [battle] lines; b_pilot.sh: a
  stage script per recording group with its compares, the pattern for yours;
  battle_cases_stepc.txt: the 45 battle cases; b_normal.sh: a normal run with an APPDATA of
  its own, b_normal/battle_boss.txt (a random battle, then Grivera's boss) and
  game_over.txt (Serphia lost to a game over); b_slide_probe_patch.py and
  b_slide_report.py: part 1's probe, every slide's place after each frame in a baseline
  copy and a changed one, compared frame by frame: the pattern for the texts' life;
  b_dropmask.py).
  * Make project copies under tools/parity/out/_<name> with robocopy from PowerShell with
    backslash paths (HANDOFF), never in the session scratchpad. Run the copy's own
    tools/check.sh (0 failed) before you record or probe from it, and keep
    tools/parity/watchdog.ps1 running beside multi-job runs.
  * A full run (446 cases) takes about 35 minutes with 3 jobs at about 5 GB free; check the
    available memory first. The 45 battle cases with the log take about 5 minutes. Run
    nothing beside a recording, not even a headless compare or tools/check.sh. A full set is
    about 8 GB; delete intermediate sets once compared and keep only your final runs at the
    end (every case, and the battle cases with the log). Never edit a script a background
    run is executing (give each stage its own file).
- If the Godot editor is open on the project, close it while recording (it rewrites
  project.godot when it saves). If I change one of your files while you work, keep my change
  and tell me.
- A normal run's saves go to an APPDATA scratch folder, never to my user://saves/.

Decisions (decided: plan 13, 2026-12-03): step C now, the battle first (3); today's speed as
per-second rates (6); the legacy look (8). The check: the battle log identical in every
battle case (events, game times, random draws), parity at tolerance 0 on every case (the
texts change no picture: identical, or each difference listed by case and shot and
explained), and a normal run through a random battle, a boss and a game over: no error,
exit code 0. No `--legacy=` flag; delete, do not comment out: the git history is the
archive.

For part 3 (to decide before its prompt runs; prepare the facts and a proposal): where in
the frame a node takes a step the legacy battle takes after its logic (the cards' moves and
turns, `currentDeck.updatePos`, at the end of the update) or in its draw (the slots' flips,
the attack name's slide). Plan 9.4, "Time": a node at −1 takes such a step a frame late when
the logic started the motion in that frame. The options: a point of Main's frame between
`Game.update` and `Game.draw` (a signal the nodes take their step at; exact), the legacy
update calling the node's step where it is now (exact; the node owns the state, not the
time), or the frame's lag accepted and listed by case and shot.

Deliverables, in this order:

0. Baseline: tools/check.sh reports 0 failed; record every case and the battle cases with
   the log; compare with c1after and c1blog.

1. The facts (above), in plan 9.4, where they add to or differ from it.

2. The texts as nodes: every case vs. the baseline (identical, or the differences listed by
   case and shot and explained); the battle log vs. the baseline's in every battle case
   (identical); the normal run.

3. Docs: ARCHITECTURE (section 15, "Step C": part 2), plan 9.4 (the facts, the results), 12
   if a new limit shows, 14, HANDOFF (the new state).

4. Prepare part 3 (the facts, the decision above with a recommendation), or a
   recommendation for another order.

Constraints:
- Do not change legacy game logic or content: the battles must be the same (the battle log
  tells). A port bug found on the way may be fixed as its own listed change.
- Legacy files follow PORTING.md; new files follow ARCHITECTURE.md.
- tools/check.sh must report 0 failed. Run Godot from bash with < /dev/null. Screenshots need a
  window (not --headless). Ad-hoc runs end themselves (AutoPlay quit, --quit-after-ms). Check
  every run's exit code.
- Do not commit. Leave the changes in the working tree for me to review.

When done, report:
- how the texts work today (who adds, steps, reads and resets them, where in the frame) and
  what the plan had wrong;
- what was built, deleted and changed (files, line counts), and what stays and why;
- the battle log's results and the parity results (baseline vs. after, every case; the error
  and leak lines; the normal run);
- anything that surprised you;
- part 3's preparation (the facts, the decision and its recommendation).
