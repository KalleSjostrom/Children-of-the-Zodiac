"""Compares the audio logs of two parity sets (recorded with parity.sh --music).

usage: python -I tools/parity/audio_log_compare.py <set a> <set b>
           [--tolerance=<ms>] [--wall=<event,...>] [--list=<n>] [case glob...]

A set is a folder of tools/parity/out (or a path). For every case in both
sets the [audio] lines of the logs (main/AudioLog.gd) are matched in order,
by everything but the time; a matched pair whose times differ by more than
the tolerance (default 17 ms: a frame at 60 FPS) is a time difference.

The wall-clock events (default "loop": the intro's end, which the players
reach in real time, not in game time) are left out of the matching and only
counted: their number and times change from run to run.

Prints the totals, the cases that differ and, by kind, the unmatched lines
and the time differences (the first <n> of each, default 5). Exit code 0 when
every case matches.
"""
import difflib
import fnmatch
import os
import re
import sys

LINE = re.compile(r'^\[audio\] t=(-?\d+) (\S+)(?: (.*))?$')


def read(path, wall):
    """[(time, key, kind)] of the matched events and {kind: count} of the wall ones."""
    events = []
    walls = {}
    with open(path, encoding="utf-8", errors="replace") as f:
        for line in f:
            m = LINE.match(line.rstrip("\r\n"))
            if not m:
                continue
            t, what, rest = int(m.group(1)), m.group(2), m.group(3) or ""
            # The kind: "sound", "sound-missing" or "music <event>".
            kind = what
            if what == "music":
                kind = "music " + rest.split(" ", 1)[0]
            if kind.split(" ")[-1] in wall:
                walls[kind] = walls.get(kind, 0) + 1
                continue
            events.append((t, what + " " + rest, kind))
    return events, walls


def compare_case(a, b, tolerance):
    """(unmatched a, unmatched b, time differences, matched pairs with equal times)."""
    keys_a = [e[1] for e in a]
    keys_b = [e[1] for e in b]
    sm = difflib.SequenceMatcher(None, keys_a, keys_b, autojunk=False)
    only_a, only_b, times = [], [], []
    same = 0
    for op, i1, i2, j1, j2 in sm.get_opcodes():
        if op == "equal":
            for i, j in zip(range(i1, i2), range(j1, j2)):
                if a[i][0] == b[j][0]:
                    same += 1
                if abs(a[i][0] - b[j][0]) > tolerance:
                    times.append((a[i], b[j]))
        else:
            only_a.extend(a[i1:i2])
            only_b.extend(b[j1:j2])
    return only_a, only_b, times, same


def set_dir(name):
    if os.path.isdir(name):
        return name
    return os.path.join(os.path.dirname(os.path.abspath(__file__)), "out", name)


def main():
    tolerance = 17
    wall = {"loop"}
    show = 5
    pos = []
    for arg in sys.argv[1:]:
        if arg.startswith("--tolerance="):
            tolerance = int(arg.split("=", 1)[1])
        elif arg.startswith("--wall="):
            wall = {w for w in arg.split("=", 1)[1].split(",") if w}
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
    walls = {"a": {}, "b": {}}
    by_kind = {}  # kind -> {"only a": [...], "only b": [...], "time": [...]}
    differ = []
    silent = 0
    for n in both:
        ea, wa = read(os.path.join(a, n + ".log"), wall)
        eb, wb = read(os.path.join(b, n + ".log"), wall)
        total["a"] += len(ea)
        total["b"] += len(eb)
        for k, v in wa.items():
            walls["a"][k] = walls["a"].get(k, 0) + v
        for k, v in wb.items():
            walls["b"][k] = walls["b"].get(k, 0) + v
        if not ea and not eb:
            silent += 1
        only_a, only_b, times, same = compare_case(ea, eb, tolerance)
        total["same"] += same
        if only_a or only_b or times:
            differ.append(n)
        for side, evs in (("only a", only_a), ("only b", only_b)):
            for e in evs:
                d = by_kind.setdefault(e[2], {"only a": [], "only b": [], "time": []})
                d[side].append((n, e))
        for pa, pb in times:
            d = by_kind.setdefault(pa[2], {"only a": [], "only b": [], "time": []})
            d["time"].append((n, pa, pb))
    print("cases in both: %d (only in a: %d, only in b: %d); %d without audio lines" % (
        len(both), len(names_a - names_b), len(names_b - names_a), silent))
    print("events: a %d, b %d; matched with the same time: %d (tolerance %d ms)" % (
        total["a"], total["b"], total["same"], tolerance))
    print("wall-clock events (not matched): a %s, b %s" % (walls["a"], walls["b"]))
    for kind in sorted(by_kind):
        d = by_kind[kind]
        print("%s: only in a %d, only in b %d, time differences %d" % (
            kind, len(d["only a"]), len(d["only b"]), len(d["time"])))
        for side in ("only a", "only b"):
            for n, e in d[side][:show]:
                print("    %s %s: t=%d %s" % (side, n, e[0], e[1]))
        for n, pa, pb in d["time"][:show]:
            print("    time %s: %s  a t=%d b t=%d" % (n, pa[1], pa[0], pb[0]))
    print("%d cases differ%s" % (len(differ), (": " + ", ".join(differ[:40]) +
        (" ..." if len(differ) > 40 else "")) if differ else ""))
    print("RESULT %s" % ("PASS" if not differ else "FAIL"))
    return 0 if not differ else 1


if __name__ == "__main__":
    sys.exit(main())
