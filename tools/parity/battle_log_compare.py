"""Compares the battle logs of two parity sets (recorded with --args="--battle-log").

usage: python -I tools/parity/battle_log_compare.py <set a> <set b>
           [--tolerance=<ms>] [--ignore-rng] [--list=<n>] [case glob...]

A set is a folder of tools/parity/out (or a path). For every case in both
sets the [battle] lines of the logs (main/BattleLog.gd) are matched in order
by their event and details (everything but the time and the random draws);
a matched pair is a time difference when its times differ by more than the
tolerance (default 0 ms: the same game time), and a draw difference when
its rng counts differ (unless --ignore-rng).

Prints the totals, the battle cases (cases with a [battle] line in either
set), the cases that differ and, by event, the unmatched lines and the
differences (the first <n> of each, default 5). Exit code 0 when every case
matches.
"""
import difflib
import fnmatch
import os
import re
import sys

LINE = re.compile(r'^\[battle\] t=(-?\d+) (\S+)(?: (.*?))?(?: rng=(\S+))?$')


def read(path):
    """[(time, key, event, rng)] of the case's [battle] lines."""
    events = []
    with open(path, encoding="utf-8", errors="replace") as f:
        for line in f:
            m = LINE.match(line.rstrip("\r\n"))
            if not m:
                continue
            t, what, rest, rng = int(m.group(1)), m.group(2), m.group(3) or "", m.group(4) or ""
            events.append((t, (what + " " + rest).strip(), what, rng))
    return events


def compare_case(a, b, tolerance, ignore_rng):
    """(unmatched a, unmatched b, time differences, draw differences, equal pairs)."""
    keys_a = [e[1] for e in a]
    keys_b = [e[1] for e in b]
    sm = difflib.SequenceMatcher(None, keys_a, keys_b, autojunk=False)
    only_a, only_b, times, draws = [], [], [], []
    same = 0
    for op, i1, i2, j1, j2 in sm.get_opcodes():
        if op == "equal":
            for i, j in zip(range(i1, i2), range(j1, j2)):
                timed = abs(a[i][0] - b[j][0]) > tolerance
                drawn = not ignore_rng and a[i][3] != b[j][3]
                if timed:
                    times.append((a[i], b[j]))
                if drawn:
                    draws.append((a[i], b[j]))
                if not timed and not drawn:
                    same += 1
        else:
            only_a.extend(a[i1:i2])
            only_b.extend(b[j1:j2])
    return only_a, only_b, times, draws, same


def set_dir(name):
    if os.path.isdir(name):
        return name
    return os.path.join(os.path.dirname(os.path.abspath(__file__)), "out", name)


def main():
    tolerance = 0
    ignore_rng = False
    show = 5
    pos = []
    for arg in sys.argv[1:]:
        if arg.startswith("--tolerance="):
            tolerance = int(arg.split("=", 1)[1])
        elif arg == "--ignore-rng":
            ignore_rng = True
        elif arg.startswith("--list="):
            show = int(arg.split("=", 1)[1])
        else:
            pos.append(arg)
    if len(pos) < 2:
        print(__doc__)
        return 2
    a, b = set_dir(pos[0]), set_dir(pos[1])
    pats = pos[2:] or ["*"]
    names_a = {n[:-4] for n in os.listdir(a) if n.endswith(".log")}
    names_b = {n[:-4] for n in os.listdir(b) if n.endswith(".log")}
    both = sorted(n for n in names_a & names_b if any(fnmatch.fnmatch(n, p) for p in pats))
    total = {"a": 0, "b": 0, "same": 0}
    by_event = {}  # event -> {"only a": [...], "only b": [...], "time": [...], "rng": [...]}
    battle_cases = []
    differ = []
    for n in both:
        ea = read(os.path.join(a, n + ".log"))
        eb = read(os.path.join(b, n + ".log"))
        if not ea and not eb:
            continue
        battle_cases.append(n)
        total["a"] += len(ea)
        total["b"] += len(eb)
        only_a, only_b, times, draws, same = compare_case(ea, eb, tolerance, ignore_rng)
        total["same"] += same
        if only_a or only_b or times or draws:
            differ.append(n)
        for side, evs in (("only a", only_a), ("only b", only_b)):
            for e in evs:
                d = by_event.setdefault(e[2], {"only a": [], "only b": [], "time": [], "rng": []})
                d[side].append((n, e))
        for kind, pairs in (("time", times), ("rng", draws)):
            for pa, pb in pairs:
                d = by_event.setdefault(pa[2], {"only a": [], "only b": [], "time": [], "rng": []})
                d[kind].append((n, pa, pb))
    print("cases in both: %d (only in a: %d, only in b: %d); battle cases: %d" % (
        len(both), len(names_a - names_b), len(names_b - names_a), len(battle_cases)))
    print("battle cases: %s" % " ".join(battle_cases))
    print("events: a %d, b %d; matched with the same time%s: %d (tolerance %d ms)" % (
        total["a"], total["b"], "" if ignore_rng else " and draws", total["same"], tolerance))
    for event in sorted(by_event):
        d = by_event[event]
        print("%s: only in a %d, only in b %d, time differences %d, draw differences %d" % (
            event, len(d["only a"]), len(d["only b"]), len(d["time"]), len(d["rng"])))
        for side in ("only a", "only b"):
            for n, e in d[side][:show]:
                print("    %s %s: t=%d %s rng=%s" % (side, n, e[0], e[1], e[3]))
        for n, pa, pb in d["time"][:show]:
            print("    time %s: %s  a t=%d b t=%d" % (n, pa[1], pa[0], pb[0]))
        for n, pa, pb in d["rng"][:show]:
            print("    rng %s: t=%d %s  a %s b %s" % (n, pa[0], pa[1], pa[3], pb[3]))
    print("%d cases differ%s" % (len(differ), (": " + ", ".join(differ[:40]) +
        (" ..." if len(differ) > 40 else "")) if differ else ""))
    print("RESULT %s" % ("PASS" if not differ else "FAIL"))
    return 0 if not differ else 1


if __name__ == "__main__":
    sys.exit(main())
