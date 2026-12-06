Continue step C of the battle (plan 9.4, "Step C of the battle") in this Godot 4.7 project,
its part 6: the placement and the camera. The battle's 3D parts become nodes that the
battle's scene places and orders itself, with a camera of its own, instead of eye-space nodes
in the 3D bridge's chunks and slots; the camera's shake becomes a node's timer. What a player
does in a battle must stay the same: the same battles (the battle log) in every case, and the
look the decisions below keep.

The standing rules in docs/PHASE_PROMPTS.md apply.

Why now: parts 1 to 5 are done (plan 9.4, "Results of step C's part 5"). Every motion and
timer of the battle is a node, and the bridge only places and orders them. Placing them in
the battle's own scene is what lets phase 5 delete the bridge's battle path. Plan 9.4 orders
this part before the logic's move (part 7), which changes no picture and needs decisions of
its own.

Decisions (plan 9.4, "Prepared after parts 3 and 4"; plan 13, decisions 2 and 8). Confirm or
change each before running this prompt:

1. The order of the battle's texts and 3D (decision 8).
   - Proposal: keep today's order. The battle's scene owns its layers: each of today's 3D
     chunks (in a labyrinth the floor scene's chunk, then SubViewports; in a boss area only
     SubViewports) becomes a layer of the scene with its own camera, between the text layers
     it is drawn between now. No battle node is shown through the bridge's chunks and slots.
   - Why: decision 8 keeps the legacy look for step C (2026-12-03), so parity can stay at
     tolerance 0, and the bridge's battle path can still go.
   - Alternatives: `Battle.tscn` under the camera rig, all its 3D in one pass under every
     text (the plan's target; the hand, the effects and the minimap no longer over the texts
     drawn before them; a boss area needs its own camera and loses the SubViewports' sRGB
     compositing: a look change, parity by kind). Or the texts as `Label3D`s among the 3D
     (a larger look change: fonts, sizes, sorting).
2. The weather's front pass over a battle (decision 8).
   - Proposal: keep it under the battle, as it has been since P2 (plan 9.4, rollout part 4).
   - Why: no picture changes; the rain over a battle is a look decision of its own.
   - Alternative: over the battle, as in the legacy (rain and snow over the battle's 3D and
     texts).
3. Demolish's spheres (decision 2).
   - Proposal: keep their look (GLBackend's flat discs, lit by the light state the frame
     ends with), and build each sphere's mesh once, not 15,000 vertices a frame in GDScript.
   - Why: the stall goes and no picture changes.
   - Alternative: the original's dark purple spheres with a white highlight (light 2, the
     material, a specular term; a look change).

In scope, in this order:
- The facts, from the code and ARCHITECTURE 15 ("The battle's 3D"). Use a probe only where
  reading is not enough.
  * How the bridge places and orders the battle's nodes now: the chunks, the slots, and the
    texts' UI nodes between them (`Graphics.show_node`, `show_ui`, `Utils3D.show_quad`).
    Cover both a labyrinth's battle and a boss area's.
  * What the battle's 3D is drawn with: eye space, the projection (gluPerspective(45, 4/3,
    1, 75)), the render state each material takes, and the depth and fog it shares with the
    floor.
  * The camera's shake (`Camera.shakeit`: 50 ms sleeps, from an attack frame and from a
    system's destroy): what it moves (the floor, the battle's 3D, or nothing in a boss
    area), who reads the offsets, and what is left after a battle.
  * The weather's front pass and the minimap's parts during a battle.
  * Demolish's spheres (`SphereParticle`, `gluSphere` captured each frame).
- The scene, as decision 1 says:
  * the battle's scene places and orders `EnemyView`, the `PanelQuad`s, the
    `EffectParticles3D`s and the texts' UI nodes;
  * the legacy twins still hand the nodes their state;
  * the bridge's battle calls go where the scene replaces them.
- The camera's shake on a node's timers at the legacy's 50 ms (ARCHITECTURE 15, "Timers in
  a node"). No timer outlives its node.
- Demolish's spheres as decision 3 says.

Not in scope:
- The logic's move (part 7: `Battle`'s update and `BattleManager` in the scene, the battle's
  own `Scheduler` waits, the input through `Input`, the effects' waits as signals).
- The other look changes of decision 8 (the info texture, the cards, the texts' fonts, the
  party's red screen); the labyrinth's and the boss areas' own scenes beyond what the battle
  needs; phase 5; the audio tickets and the saves' quirks (tickets/triage.md).

Read first:
- docs/PHASE_PROMPTS.md.
- docs/MODERNIZATION_PLAN.md: 9.4, "Prepared after the closing" and from "Step C of the
  battle" to its end; 12 ("Battle in the hybrid period", "Pixel parity rests on renderer
  details", "Order-dependent blending", "Global state read at render time", "Where a node
  moves in the frame"); 13 (decisions 2 and 8).
- docs/ARCHITECTURE.md: sections 10 (the 3D bridge), 11, and 15 ("The battle's 3D", "After
  the closing", "Step C").
- docs/HANDOFF.md (running Godot, AutoPlay, tools/check.sh, project copies, the memory
  watchdog), docs/PORTING.md.
- The code: scenes/battle/; src/graphics/GLBackend.gd (the chunks, the slots, `show_node`,
  `show_ui`); src/graphics/Utils3D.gd; src/battle/BattleManager.gd (`draw`);
  src/labyrinth/Camera.gd; src/particleSystem/SphereParticle.gd.

State:
- Step C's part 5 is committed.
- tools/parity/out:
  * c5after: part 5's final run, every case with `--battle-log` (446 cases, 11,656 shots;
    3 script, 2,421 error and 16 exit leak lines; the 45 battle cases' 2,621 events);
  * a2alog: the audio part's set with the music on (keep it);
  * c42after is mine.
- out/_work:
  * errcounts.py; b_logdiff.py (whole logs without the [battle] lines);
  * c5_final.sh (the full run with the log and its compares: the pattern for yours);
  * battle_cases_stepc.txt (the 45 battle cases);
  * b_normal.sh, run by c5_normal.sh (ENGINE_ARGS=--verbose for the leaked instances), with
    b_normal/battle_boss3.txt (a random battle, then Grivera's boss) and game_over5.txt
    (Serphia: a turn of Slow, Destroyer, Crushing Saber and Fire 2, then the game over);
  * c2_text_probe_patch.py and c2_text_report.py (a frame-by-frame probe).
- Times: the 45 battle cases with the log about 10 minutes; a full run about 36 minutes with
  3 jobs at about 5 GB free; a full set about 8 GB.

Deliverables, in this order:

0. The baseline: tools/check.sh reports 0 failed; the 45 battle cases with the log on the
   commit you start from, compared with c5after (shots and events).
1. The facts (above), in plan 9.4.
2. The scene, with the check:
   - the normal runs: c5_normal.sh's two runs;
   - the final run: one full run with `--battle-log`, compared with c5after (the shots, the
     logs without the [battle] lines, the per-case error and leak lines, and the events).
3. The docs: ARCHITECTURE 10 and 15 ("The battle's 3D", and "Step C" part 6); plan 9.4,
   "Results of step C's part 6"; plan 12 if a new limit shows; plan 13 (decisions 2 and 8
   as applied); plan 14 and HANDOFF.
4. The next prompt (PHASE_PROMPTS.md, "The next prompt"): the logic's move (part 7).

The report's own items:
- where each of the battle's nodes is placed and ordered now, and what is left of the
  bridge's battle path, and why;
- each picture difference, by kind, and the decision it comes from.
