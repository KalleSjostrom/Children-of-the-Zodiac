Start step C of the battle (plan 9.4; decision 3) in this Godot 4.7 project, its first part:
the facts of the battle's logic, input and timing, a battle log as the check that step C keeps
the battle's logic, the target layout of a battle whose nodes own their state and motion, and
a pilot: the battle's slides (the rows, the deck, the legend) as nodes that move themselves.
What a player sees and does in a battle must stay as the decisions below say: the same
battles (turns, cards, damage, waits) in every case, the same pictures where the decisions
change nothing.

Why now: phase 4.3 is done (the input wrapper, the `Game` autoload, audio and saves: plan 9.3,
"Results of the saves part"), and every mode is through step B and closed (phases 1 to 4.4).
Plan 9.3, "Prepared after the saves part", recommends step C of the battle next: it is the
largest mode, the most tied to the 3D bridge (its parts sit in the bridge's chunks and
slots), and phase 5 (removing the GL emulation) can only start where a mode's step C places
its nodes itself. Step C gives up exact parity where its decisions change the motion
(plan 12, "Pixel parity rests on renderer details"): this part builds the check that keeps
the logic exact first.

In scope, in this order:
- The facts (deliverable 1): check plan 9.4 ("Prepared after the closing", "What step C of
  the battle needs decided") and ARCHITECTURE section 15 ("After the closing") against the
  code and add what step C needs: `Battle`'s modes and `BattleManager`'s update (who calls
  what each frame, in which order; `Labyrinth`'s `labDrawable` and `BossBattleArea`), the
  input (`gameActions[…]` reads in the battle's files; plan 12, "The devices' OR"), every
  motion that moves per update, per draw or per `Scheduler` tick (the slides at 0.1 an
  update, the cards' `updatePos`, the slots' flips stepped in their draw, the attack name's
  slide, the texts' life, the effects' 30 Hz steps and coroutines, the spoils screen's ticks
  and bars, the hide timers) with what reads it (which logic waits on a motion: a slide's
  end before input, an effect's `isDestroyed` before damage), the random draws (`J`,
  `JRandom`, the order they are drawn in), the music and sound calls a battle makes, and
  which cases have battles (the battle cases' list: `out/_work/battle_cases_close.txt` is
  the closing's, 45).
- The battle log (new code, dev only, as the audio log: `--battle-log`): every logic event of
  a battle on the game clock (its start and enemies, each turn's actor, the cards played and
  their targets, hits, misses, criticals, damage and cures, the waits' ends, the random
  draws, the result and spoils), comparable between runs. Recorded on every battle case on
  the baseline's code; it must not change a shot or a log line of those cases when it is
  off.
- The target layout: what becomes a node that owns its state and motion (a `Battle` scene,
  the rows, the deck and the hand, the legend, the texts, the effects' scenes and signals as
  plan 9.4 lists them), what stays legacy for now (the logic classes: `Battle`'s state
  machine, `EnemyLogic`, `HitElement`, `Card.use`), how the nodes get their time (decision 6:
  `_process(delta)` from Main's frame, the game clock in seeded runs), and the order of the
  parts after the pilot.
- The pilot: the slides (the rows' `slide`, the deck's, the legend's: 0.1 an update) as
  nodes that move themselves at the decided speed, the legacy members reading the nodes'
  state where logic waits on them. Every case with the change vs. the baseline: identical
  where decision 6 keeps today's speed (or the differences only the slides' frames, listed),
  and the battle log identical in every battle case.
- Mind ARCHITECTURE section 17, "Tools" (a `--script` tool that names a game class is a
  launcher of a `_job.gd`) and plan 12, "Pending callbacks at quit".
- Prepare the next part (the next slice of step C, by the facts), or a recommendation.

Not in scope: the other parts of step C (after the pilot); the look (decision 8: the legacy
look kept); the input through `Input` instead of `gameActions[…]` unless the facts show the
slides need it (plan 12, "The devices' OR": AutoPlay's presses must not start repeating);
phase 5; the audio tickets and the saves' quirks (tickets/triage.md S1 to S7, COTZ-045).

Read first:
- docs/MODERNIZATION_PLAN.md: 9.4 (the plan's list, "Prepared after closing phase 4.2",
  "Results of the closing", "Prepared after the closing"), 9.3 ("Results of the input
  wrapper", "Results of the Game autoload", "Results of the audio part", "Results of the
  saves part", "Prepared after the saves part"), 10, 12 (above all "Logic timed by effects",
  "Pixel parity rests on renderer details", "The devices' OR", "Parity cannot see what no
  case does", "Pending callbacks at quit", "Audio runs in wall-clock time"), 13 (decisions 2,
  3, 6 and 8) and 14.
- docs/ARCHITECTURE.md sections 3, 6 and 7 (flags, determinism, the parity workflow), 15 (the
  battle, "After the closing"), 16 (input), 17 (the Game autoload, "Tools"), 18 (audio).
- docs/HANDOFF.md (running Godot, AutoPlay, tools/check.sh, project copies, the memory
  watchdog), docs/PORTING.md (the rules for legacy files you touch), src/battle/,
  src/main/AutoPlay.gd's header, tools/parity/audio_log_compare.py (the pattern for the
  battle log's compare).

State:
- Phase 4.3's saves part is committed. If git status shows it uncommitted, stop and tell me.
  Start from a clean, committed tree; this prompt file doesn't count.
- tools/parity/out holds two sets of yours: s1after (the saves part's final run with --mute:
  446 cases, 11,656 shots; 3 script errors, 2,421 errors and 16 exit leak lines, the same in
  every case as before) and a2alog (the audio part's set with the music on, the "before" of
  the audio tickets). c42after is mine; leave it. Record your baseline on the commit you
  start from and compare it with s1after (shots, logs, per-case error and leak lines): it
  should be identical. out/_work holds the helper scripts (errcounts.py; s_base.sh,
  s_after.sh: a file per group of recording stages, each with its compare; s_probe.sh,
  s_probe_patch.py and s_probe_report.py: a probe of what the cases do, a print patched into
  a copy; battle_cases_close.txt: the 45 battle cases; norm_saves.sh: a normal run with an
  APPDATA of its own; a_scan.py and tools/parity/audio_log_compare.py: the audio log's).
  * Make project copies under tools/parity/out/_<name> with robocopy from PowerShell with
    backslash paths (HANDOFF), never in the session scratchpad. Run the copy's own
    tools/check.sh (0 failed) before you record or probe from it, and keep
    tools/parity/watchdog.ps1 running beside multi-job runs.
  * A full run (446 cases) takes about 35 minutes with 3 jobs at about 5 GB free; check the
    available memory first. Run nothing beside a recording, not even a headless compare or
    tools/check.sh. A full set is about 8 GB; delete intermediate sets once compared and keep
    only your final run at the end. Never edit a script a background run is executing (give
    each stage its own file).
- If the Godot editor is open on the project, close it while recording (it rewrites
  project.godot when it saves). If I change one of your files while you work, keep my change
  and tell me.
- A normal run's saves go to an APPDATA scratch folder, never to my user://saves/.

Decisions (proposed in plan 9.3, "Prepared after the saves part"; change them here before you
run this):
- When (decision 3): step C now, the battle first (every mode is through step B and closed;
  the input wrapper, `Game` and `Music` are there for it).
- The speed (decision 6) for the battle's motion: today's speed in step C (a step of 0.1 an
  update becomes 6 a second: the same motion at 60 FPS, smooth at other frame rates), so the
  AutoPlay scripts reach the same states at the same times and the battle log compares
  exactly; the original's speed (about half for the per-update motion: the Java ran about 30
  updates a second) is a tuning ticket after step C, compared with the battle log.
- The look (decision 8): the legacy look kept (the info texture, the cards, the texts, the
  order of the battle's texts and 3D, Demolish's spheres as now); each look change is its own
  decision later.
- The check: the battle log on every battle case before and after (the same events in the
  same order at the same game times), parity on every case at tolerance 0 where the decisions
  change nothing (the differences listed and explained where they do), and a normal run
  through a random battle, a boss and a game over: no error, exit code 0.
- No `--legacy=` flag unless the facts show the old path must run beside the new one for the
  check; delete, do not comment out: the git history is the archive.

Deliverables, in this order:

0. Baseline: tools/check.sh reports 0 failed; record all cases; compare with s1after.

1. The facts (above), in plan 9.4, where they add to or differ from it; the target layout
   and the order of step C's parts.

2. The battle log: on every battle case on the baseline's code; with it off, the shots and
   logs identical to the baseline.

3. The pilot (the slides): every case vs. the baseline (identical, or the differences listed
   by case and shot and explained by the decisions); the battle log vs. the baseline's in
   every battle case (identical); the normal run.

4. Docs: ARCHITECTURE (section 15: the battle's step C, its nodes, how they get their time;
   section 7's flags: `--battle-log`), plan 9.4 (the facts, the results), 12, 13 (decisions 3,
   6 and 8 as decided), 14, HANDOFF (the new state), the README if the developer options
   change.

5. Prepare the next part of step C (by the facts' order), or a recommendation.

Constraints:
- Do not change legacy game logic or content: the battles must be the same (the battle log
  tells); only the decisions' changes. A port bug found on the way may be fixed as its own
  listed change.
- Legacy files follow PORTING.md; new files follow ARCHITECTURE.md.
- tools/check.sh must report 0 failed. Run Godot from bash with < /dev/null. Screenshots need a
  window (not --headless). Ad-hoc runs end themselves (AutoPlay quit, --quit-after-ms). Check
  every run's exit code.
- Do not commit. Leave the changes in the working tree for me to review.

When done, report:
- how a battle's logic, input and timing work today and what the plan had wrong;
- the target layout and the order of step C's parts;
- what was built, deleted and changed (files, line counts), and what stays and why;
- the battle log's results and the parity results (baseline vs. after, every case; the error
  and leak lines; the normal run);
- anything that surprised you;
- the next part's preparation and the recommendation.
