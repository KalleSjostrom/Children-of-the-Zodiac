Continue step C of the battle (plan 9.4, "Step C of the battle") in this Godot 4.7 project,
its part 5: the card and enemy effects' steps and timers, as nodes of the battle's scene
that own them. What a player sees and does in a battle must stay the same: the same battles
(turns, cards, damage, and the waits on the effects) in every case, and pictures a player
cannot tell apart from today's.

The standing rules in docs/PHASE_PROMPTS.md apply.

Why now: parts 1 to 4 are done (plan 9.4, "Results of step C's parts 3 and 4"). Every motion
but the effects' is a node, and they set the two patterns the effects need: a step the legacy
calls where its own step was (option C), and coroutines on a node's own timers (ARCHITECTURE
15, "Timers in a node"). The placement and the camera, and the logic's move, each need
decisions of mine first: they come after.

Decisions (proposed in plan 9.4, "Prepared after parts 3 and 4"; confirm or change them
before running this prompt):

1. Where the effects step: option C.
   - A packet's steps (`ParticleSystemPacket.update`: the systems' delays and their 30 Hz
     steps) move to its node; `BattleAnimation.update` and `BattleEnemy.update` call the
     node's step where they call the packet's update now.
   - Why: the logic reads the waits (`isDestroyed`, `isReady`, `isDead`) right after the
     step, and the particles draw from `ParticleSystem.rand` between the logic's own draws.
     A step anywhere else moves both.
   - Alternative: the node's own `_process` (`process_priority` −1): a new system's steps a
     frame late and the particles' draws before the logic's, so a different battle log.
2. The waits stay reads.
   - The legacy part keeps `isDestroyed`, `isReady` and `isDead` and reads the node, as
     parts 3 and 4 kept their APIs. The signals of plan 9.4's target layout (`impact`,
     `ready_for_next`, `finished`) come with the logic's move, when the logic can await them.
   - Why: the logic polls them in a fixed order inside the update; a signal emitted inside
     the step would run its handler before the loop's other reads.
   - Alternative: signals now, whose handlers only set flags the update reads.

In scope, in this order:
- The facts, from the code, with a probe only where reading is not enough. For each: what
  moves and how, who starts it and where in the frame, who reads it (above all, which logic
  waits on it), and what is left after a battle.
  * The packets: `ParticleSystemPacket` (its systems' delays, the 30 Hz steps through
    `Values.originalFrameStep`, the GPU systems' time), `ParticleSystem` (its pool of at
    most 64 particles, whose counts decide the waits: plan 12, "Logic timed by effects";
    its ready time, a `Scheduler.after` of `readModeDelayTime`).
  * `BattleAnimation`: the 400 ms before an offense card's next system (`Scheduler.after`,
    `_addSystem`), and the card's sounds (`Card.playSound`'s sleeps, `BattleCard`'s
    `Scheduler.after`).
  * The image and slow systems' coroutines (`ImageParticleSystem`, `SlowParticleSystem`:
    `Scheduler.sleep`), the sphere systems (Demolish), Flame, Shatter, and the enemy colour
    system (`EnemySystem`).
  * The enemy's particle systems (`BattleEnemy.update`, first in the update) and the card
    systems its attack frames start (`_attackFrame`, `preloadedSystem`).
- The nodes:
  * a node per packet (or per system, as the facts suggest) in `BattleScene`, owning its
    systems' state, steps and timers;
  * the legacy parts keep their API (`update`, `draw`, `isDestroyed`, `isReady`, `isDead`,
    `add`, `getColor`) and read their nodes;
  * the systems' laws as they run now: 30 steps a second for the game time their packet
    runs (decision 6, as applied in plan 6.12); the draws from `ParticleSystem.rand` in
    the same order;
  * the timers on the game clock at the legacy's milliseconds (ARCHITECTURE 15, "Timers in
    a node"); a sound's delay too (no logic waits on it, but nothing gains from moving it);
  * ownership as in parts 1 to 4: a node exists only while the scene runs it, and its part
    takes back its state when it goes. Say what the legacy did with a packet still running
    when its battle ended. No pending timer may outlive its node;
  * stay as they are: the views (`EffectParticles3D`, the `PanelQuad`s of the spheres, the
    image and the clock); the hit's logic (`attackTarget`, `Card.use`, `HitElement`); the
    order of the enemy's particle systems and the card effects within the update.

Not in scope: the placement and the camera (`Camera.shakeit` included); the logic's move to
the scene (the battle's own `Scheduler` waits: the open wound's sleeps, the 2500 ms and
800 ms waits, the game over's; `CharacterRow.testShowCharacters`' `waitUntil`); the input
through `Input`; the look (decision 8; Demolish's spheres as now, decision 2); the village,
cutscene, weather and save point particles; phase 5; the audio tickets and the saves'
quirks (tickets/triage.md S1 to S7, COTZ-045).

Read first:
- docs/PHASE_PROMPTS.md.
- docs/MODERNIZATION_PLAN.md: 9.4 from "Step C of the battle" to its end; 6.12 (the
  effects on the GPU: the pool and the waits); 12 ("Logic timed by effects", "Where a node
  moves in the frame", "Nodes that outlive their battle", "Pending callbacks at quit"); 13
  (decisions 2, 6 and 8).
- docs/ARCHITECTURE.md sections 7 (the parity workflow), 11 (the effects on the GPU), 15
  ("Step C").
- docs/HANDOFF.md (running Godot, AutoPlay, tools/check.sh, project copies, the memory
  watchdog), docs/PORTING.md.
- The code: scenes/battle/ (EnemyMotion: timers and coroutines; MovingCard: an option C
  step), src/battle/Animation.gd, src/particleSystem/, src/cards/Card.gd,
  src/cards/offense/BattleCard.gd, src/battle/enemy/BattleEnemy.gd, main/BattleLog.gd.

State:
- Step C's parts 3 and 4 are committed.
- tools/parity/out: c3after (parts 3 and 4's final run, every case with `--battle-log`:
  446 cases, 11,656 shots; 3 script, 2,421 error and 16 exit leak lines; the 45 battle
  cases' 2,621 events), a2alog (the audio part's set with the music on: keep it).
  c42after is mine.
- out/_work: errcounts.py; b_logdiff.py (whole logs without the [battle] lines);
  c3_final.sh (the full run with the log and its compares, the pattern for yours);
  battle_cases_stepc.txt (the 45 battle cases; 13 `effects_*` and 4 `battle_effects_*` cast
  the card systems); b_normal.sh with b_normal/battle_boss3.txt (a random battle, then
  Grivera's boss) and game_over.txt, run by c3_normal.sh (ENGINE_ARGS=--verbose for the
  leaked instances); c2_text_probe_patch.py and c2_text_report.py (a frame-by-frame probe).
- Times: the 45 battle cases with the log about 10 minutes; a full run about 36 with 3 jobs
  at about 5 GB free; a full set about 8 GB.

Deliverables, in this order:

0. The baseline: tools/check.sh reports 0 failed; the 45 battle cases with the log on the
   commit you start from, compared with c3after (shots and events).
1. The facts (above), in plan 9.4, where they add to it or differ from it.
2. The nodes, with the check. The normal run: c3_normal.sh's two runs (a random battle and a
   boss, a game over) play cards with effects; add a turn of offense and magic cards if
   they do not. The final run: one full run with `--battle-log`, compared with c3after
   (shots; logs without the [battle] lines; per-case error and leak lines; the events).
3. The docs: ARCHITECTURE 11 and 15 ("Step C", part 5); plan 9.4, "Results of step C's part
   5"; plan 12 ("Logic timed by effects", if it changes); plan 14 and HANDOFF.
4. The next prompt (PHASE_PROMPTS.md, "The next prompt"): the placement and the camera or
   the logic's move, whichever plan 9.4 says comes next.

The report's own items:
- how each effect's steps and timers work now: who starts, steps and reads them, and where
  in the frame;
- any step that could not be called where the legacy stepped, and why.
