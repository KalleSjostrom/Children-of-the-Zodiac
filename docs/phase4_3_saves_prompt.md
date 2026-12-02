Start phase 4.3's fourth part ("saves") of docs/MODERNIZATION_PLAN.md in this Godot 4.7
project: the save files get a written schema, a version line and a round-trip check, `Save` and
`Load` keep reading and writing today's text format (decisions below), and the dead
`Save.crypt` goes. Nothing the game shows may change: every case's shots and logs stay
identical, every shipped and ticket save loads as before.

Why now: the audio part (phase 4.3's third part) is done (plan 9.3, "Results of the audio
part"). Plan 9.3, "Prepared after the audio part", recommends saves next: the last part of 4.3,
small, with parity checks that already work (every `--load` case, `store_church_save`,
`menu_start_save`, `title_continue_autosave`) and a format that is a working tool (the tickets'
saves are edited by hand). Step C of the battle waits for decisions 3, 6 and 8.

In scope, in this order:
- The facts (deliverable 1): check plan 9.3's saves list and questions against the code and add
  what the schema needs: every line kind `Save` writes and `Load` reads (`start`, `labpos`,
  `character` and `exCharacter` blocks, the deck, the backpack, the main deck, `status`,
  `visited`, the labyrinth maps, the bestiary, `end`), their order, quoting and spaces
  (`Values.convert` names, "_" for a space), what `Load` accepts that `Save` never writes
  (older data versions: "Slot 2", "Slot 3", the `testStarts` saves), where each is read from
  (`Save.saveDir()`, `user://saves/` and `user://saves_deterministic/`, `maps/Banks`, an
  absolute path), the autosave and the emergency slots (`SaveSlots`, COTZ-005), who calls
  `saveGame` and `loadGame` (the menu, the Church, the autosaves, the keys 6 to 8, the console's
  `save`, `--load`, the title's Continue), and the run-time state a load resets or keeps
  (`Database.reset`, the registry's run-time keys: plan 9.3, "How the Organizer worked"). Which
  cases load and which save.
- The schema (new doc, see decision 1) and the round-trip check (new code, a dev tool under
  `tools/`, a launcher of its `_job.gd`, ARCHITECTURE section 17, "Tools"): load every shipped
  and ticket save, save it to a scratch folder, compare the text (byte for byte, or the
  differences listed and explained: a field `Save` writes in another order or form than the
  file has). Record which files load with errors (the asserts for missing labyrinth nodes)
  and why.
- The version line (decision 4) and `Save.crypt`'s removal (decision 5).
- Prepare what comes next: step C of the battle if I have decided 3, 6 and 8; else a
  recommendation.

Not in scope: a new format (JSON or a Resource: decision 1 keeps the text); changes to what is
saved; the save slots' UI; volume options (decision 8's); step C; phase 5.

Read first:
- docs/MODERNIZATION_PLAN.md: 9.3 (the saves item, "Prepared after closing phase 4.2", the saves
  questions in "Prepared after the input wrapper", "Results of the Game autoload", "Results of
  the audio part", "Prepared after the audio part"), 12 ("Parity cannot see what no case does",
  "Tools compiled before the autoloads", "Audio runs in wall-clock time"), 13 (decision 5) and
  14.
- docs/ARCHITECTURE.md sections 3, 6 and 7 (flags, determinism: `--seed` saves to
  `user://saves_deterministic/`), 17 ("Tools") and 18.
- docs/HANDOFF.md (running Godot, AutoPlay, tools/check.sh, project copies, the memory
  watchdog), docs/PORTING.md, docs/DIFFICULTY.md (the autosave), src/factories/Save.gd and
  Load.gd, scenes/common/SaveSlots.gd, tickets/ (the hand-edited saves).

State:
- Phase 4.3's third part (audio) is committed. If git status shows it uncommitted, stop and
  tell me. Start from a clean, committed tree; this prompt file doesn't count.
- tools/parity/out holds two sets of yours: a2after (the audio part's final run with --mute: 446
  cases, 11,656 shots; 3 script errors, 2,421 errors and 16 exit leak lines, the same in every
  case as before) and a2alog (the same code with the music on and the audio log,
  `parity.sh --music`; its leak lines vary from run to run: plan 12, "Audio runs in wall-clock
  time"). c42after is mine; leave it. Record your baseline on the commit you start from and
  compare it with a2after (shots, logs, per-case error and leak lines): it should be identical.
  out/_work holds the helper scripts (errcounts.py; a_base.sh, a_alog.sh, a_after.sh: a file
  per group of recording stages, each with its compare; a_scan.py: what a --music set plays;
  norm_audio.sh and norm_audio/: the normal runs with an APPDATA of their own).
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
- The saves are my working tool: never write into maps/Banks, tickets/ or my user://saves/ (the
  round-trip writes to a scratch folder; normal runs use an APPDATA scratch folder).

Decisions (proposed in plan 9.3; change them here before you run this):
- The format (question 1): the text kept, with a written schema (a section of a new
  docs/SAVES.md: every line kind, its fields, order and defaults, the older versions `Load`
  still reads) and the round-trip check; the hand edits stay as they are.
- Conversion (question 2): none (the text stays the format; no JSON or Resource reader).
- The older saves (question 3): the 28 `testStarts` saves, "Slot 2", "Slot 3" and the
  per-person folders (`Hampus`, `Jonas`, `Selle`, `Recording`) stay; the facts list which load
  cleanly and who uses them (cases, tickets, docs, code); deleting or fixing any is a later
  decision of mine.
- A version line (question 4): yes: `Save` writes `version 1` after `start` (and `labpos`);
  `Load` reads a file without it as today's format (version 0, the shipped and ticket saves)
  and asserts on a version it does not know.
- `Save.crypt` (question 5): delete (uncalled in the original too).
- No `--legacy=` flag; delete, do not comment out: the git history is the archive.

Deliverables, in this order:

0. Baseline: tools/check.sh reports 0 failed; record all cases; compare with a2after.

1. The facts (above), in plan 9.3, where they add to or differ from it; the target layout (the
   schema, the version line, the check tool, what stays in `Save` and `Load`).

2. The schema (docs/SAVES.md) and the round-trip check on every shipped and ticket save, on the
   baseline's code: the files, the result for each (identical, or the differences listed by
   kind), the load errors.

3. The version line and `crypt`'s removal: every case vs. the baseline, identical (shots, logs,
   per-case error and leak lines); the round-trip check again (every file as in deliverable 2,
   plus the version line); the saves the save cases write (a `--seed` run's
   user://saves_deterministic/) read back by `--load`. A normal run (no `--seed`): save in the
   menu, at a church, by the autosave and by the key 6, load each from the title: no error,
   exit code 0.

4. Docs: ARCHITECTURE (the saves' entry points; section 7 if a flag or tool is added), plan 9.3
   (the results, as the audio part's are recorded), 12, 13, 14, HANDOFF (the new state), the
   README if the developer options change, docs/SAVES.md.

5. Prepare the next part: step C of the battle if I have decided 3, 6 and 8; else a
   recommendation.

Constraints:
- Do not change legacy game logic or content; what is saved and loaded must stay as it is
  (only the decisions' changes). A port bug found on the way may be fixed as its own listed
  change.
- Legacy files follow PORTING.md; new files follow ARCHITECTURE.md.
- tools/check.sh must report 0 failed. Run Godot from bash with < /dev/null. Screenshots need a
  window (not --headless). Ad-hoc runs end themselves (AutoPlay quit, --quit-after-ms). Check
  every run's exit code. A normal run's saves go to an APPDATA scratch folder, never to my
  user://saves/.
- Do not commit. Leave the changes in the working tree for me to review.

When done, report:
- how the saves work today and what the plan had wrong;
- what was built, deleted and changed (files, line counts), and what stays and why;
- the round-trip results (every file) and the parity results (baseline vs. after, every case;
  the error and leak lines; the normal run);
- anything that surprised you;
- the next part's preparation and the recommendation.
