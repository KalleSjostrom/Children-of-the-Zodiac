# Phase prompts

How a phase prompt (`docs/phase<...>_prompt.md`) is written, and the rules every one of them
includes by reference. This file is mine: a session reads it and follows it, and does not
edit it. A change it would make goes in its report as a proposal.

Why this file: each prompt used to be written from the one before it, and each copy added a
little: smaller parts, stricter checks, longer reading lists, denser sentences. The standing
rules live here once; a prompt keeps only what is its own.

## The standing rules

Every phase prompt says "The standing rules in docs/PHASE_PROMPTS.md apply" and does not
repeat them.

**The tolerance** (decided 2026-12-05). The game must play the same; motion only has to
look the same.
- What the logic waits on (a wait the mode's logic reads, a timer that sets a mode, a
  random draw): the same game times and the same order as before. Keep it on the game
  clock at the legacy's milliseconds: the logic's log and the time-based AutoPlay cases
  depend on it.
- What only the draw reads: plain per-second rates at today's speed (decision 6), ending
  by clamping at the target. A frame early or late, or a rounding off, is fine. No
  contortions to reproduce legacy float bits.

**The check.**
- While you work, check on the cases the work touches (for the battle: the 45 battle cases
  with `--battle-log`), not the full set. Every case once at the end.
- The logic's log (for the battle: `--battle-log`, `tools/parity/battle_log_compare.py`),
  in every case that has one:
  * the same events in the same order, with the same details and the same random draws;
  * the same game times, or a frame or two off (`--tolerance=34`) with the reason given by
    kind;
  * a different event, order or draw is a bug, unless an AutoPlay press lands on a
    different frame: then say so, and do not bend the code to avoid it.
- Parity:
  * identical where the decisions keep the pictures;
  * other differences grouped by kind (which motion or part, how many cases and shots, how
    far off), with a few diff images looked at per kind; no shot-by-shot list;
  * a difference a player could notice is a bug: a part missing or extra, a wrong picture,
    a motion that jumps or stops where it shows;
  * a frame-by-frame probe only to sort differences parity shows.
- The script, error and exit leak lines: the same in every case, or each new one explained.
- A normal run (no `--seed`, the music on, an APPDATA of its own) through what the work
  touches: no error, exit code 0.
- `tools/check.sh`: 0 failed.

**The workflow.**
- Start from a clean, committed tree (the prompt file doesn't count). If the previous
  prompt's work is uncommitted, stop and tell me.
- The baseline: record the cases the work touches on the commit you start from, and compare
  them with the previous final sets: they should be identical. The previous full set stands
  for the other cases. If one of those differs at the end, record it on a copy of the
  baseline commit before you explain it.
- Project copies go under `tools/parity/out/_<name>`, made with robocopy from PowerShell
  with backslash paths (HANDOFF), never in the session scratchpad. Run the copy's own
  `tools/check.sh` (0 failed) before you record or probe from it. Check the free memory
  first, and keep `tools/parity/watchdog.ps1` running beside multi-job runs.
- Run nothing beside a recording, not even a headless compare or `tools/check.sh`. Never
  edit a script a background run is executing (give each stage its own file).
- Delete intermediate sets once compared. At the end your final sets replace the previous
  ones. Leave the sets a prompt names as mine.
- Run Godot from bash with `< /dev/null`. Screenshots need a window (not `--headless`).
  Ad-hoc runs end themselves (AutoPlay `quit`, `--quit-after-ms`). Check every run's exit
  code.
- If the Godot editor is open on the project, close it while recording (it rewrites
  project.godot when it saves). If I change one of your files while you work, keep my
  change and tell me. A normal run's saves go to an APPDATA scratch folder, never to my
  `user://saves/`.

**The constraints.**
- Do not change legacy game logic or content beyond the prompt's decisions. A port bug
  found on the way may be fixed as its own listed change.
- Legacy files follow PORTING.md; new files follow ARCHITECTURE.md.
- Delete what the work replaces. No `--legacy=` flag; do not comment out: the git history
  is the archive.
- Do not commit. Leave the changes in the working tree for me to review.

**The docs, short.**
- ARCHITECTURE: the conventions a later part needs.
- The plan's results, a page at most: what was built and deleted, what the plan had wrong,
  the check's numbers. Facts only where they change what comes next; the detail belongs in
  the code's comments and ARCHITECTURE.
- Plan 12 if a new limit shows, 13 for decisions made, 14 and HANDOFF for the new state.

**The report, always:**
- what was built, deleted and changed (files, line counts), and what stays and why;
- what the plan had wrong;
- the check's results, by kind;
- anything that surprised you;
- the next prompt (below).

## The next prompt

The last deliverable of every prompt: write the next prompt, after the docs. Do not run it.
Name it after the work it does, as the plan names it.

- **Scope:** as much as the remaining work allows. Work that applies a pattern an earlier
  part already set goes in one prompt, as a rollout. Split only where a decision of mine is
  needed first, or where the work could not be checked in one session. Never split to keep
  a check exact.
- **Sections,** in this order and no others:
  * what: a few lines, the work and what must stay the same;
  * why now: a few lines;
  * decisions: each with the proposal, why, the alternatives in a line each, and "confirm or
    change it before running this prompt". Never decide one that is mine;
  * in scope;
  * not in scope;
  * read first;
  * state: the sets and helper scripts it starts from, and run times;
  * deliverables;
  * the report's own items.
- **Length:** about 120 lines at most. Refer to this file for the standing rules; do not
  repeat or reword them.
- **Facts:** what to find out and where, a line or two per item, pointing to the plan for
  the detail. Numbers only as precise as matters.
- **Checks:** only this file's. If the work needs another (a new log, a probe that must come
  out equal), propose it in a decision block for me to confirm.
- **Read first:** this file first. Then sections, not whole documents, and only those the
  work touches.
- **Plain language:** short sentences, one idea a bullet.
- **Deliverables:** 0 the baseline, 1 the facts, 2 the work with the check, 3 the docs, 4 the
  next prompt (this section, by reference).
- **In the report, under "the next prompt":**
  * its scope, and why it stops where it stops;
  * its decisions;
  * everything it asks for beyond this file (a check, a split, a longer reading list), each
    with its reason;
  * changes you would make to this file, as proposals.
