#!/usr/bin/env bash
# The round trip of the save files (docs/SAVES.md; the tool is
# tools/saves/save_roundtrip.gd): every shipped and ticket save
# (maps/Banks/**/*.sav, tickets/**/*.sav), or the files named, each in a
# headless Godot process of its own (a load keeps some state of the game
# loaded before it), with an APPDATA of its own under <out dir>.
#
#   tools/saves/roundtrip.sh <out dir> [save file...]
#
# A save file is a path relative to the project root or an absolute one.
# Writes <out dir>/<file> (what Save wrote), <out dir>/logs/<file>.log (the
# run's output: the report and every error line of the load) and
# <out dir>/summary.txt, a line per file: "identical" or "differs" with the
# line kinds that differ, the second pass ("stable": the written file
# loaded and saved again gives the same text), the exit code and the error
# lines of the loads and saves (SCRIPT ERROR, ERROR, WARNING; not the exit
# report of leaked objects that every such run prints after them), and the
# start place (a place of main.bank, a world map node, the airship, or NOT a
# place: such a save cannot start without --start). Exit
# code 0 when every file loaded and its second pass was stable. The save
# files are only read.
set -u
cd "$(dirname "$0")/../.."
GODOT="${GODOT:-/c/Users/c06ks/Work/Godot/Godot_v4.7-stable_win64_console.exe}"
OUT="${1:?usage: tools/saves/roundtrip.sh <out dir> [save file...]}"
shift
mkdir -p "$OUT/logs" "$OUT/.userdata"
OUT="$(cd "$OUT" && pwd)"
files=("$@")
if [ ${#files[@]} -eq 0 ]; then
  while IFS= read -r f; do files+=("$f"); done < <(find maps/Banks tickets -name '*.sav' | sort)
fi
win() { cygpath -m "$1" 2>/dev/null || echo "$1"; }
summary="$OUT/summary.txt"
: > "$summary"
failed=0
for f in "${files[@]}"; do
  arg="$f"
  [[ "$f" == /* ]] && arg="$(win "$f")"
  name="${f##*/}"
  [[ "$f" != /* ]] && name="${f//\//__}"
  log="$OUT/logs/$name.log"
  APPDATA="$(win "$OUT/.userdata")" timeout 600 "$GODOT" --headless --path . \
    --script res://tools/saves/save_roundtrip.gd -- "$(win "$OUT")" "$arg" < /dev/null > "$log" 2>&1
  code=$?
  [ $code -ne 0 ] && failed=$((failed + 1))
  result="$(grep -m1 -E '^\[roundtrip\] .*: (identical|differs|no such file|Save wrote nothing|cannot write)' "$log" | sed 's/^.*: //')"
  kinds="$(sed -n '1,/second pass/p' "$log" | sed -n 's/^\[roundtrip\]   \([^ -][^:]*\):.*/\1/p' | tr '\n' ',' | sed 's/,$//; s/,/, /g')"
  second="$(grep -m1 'second pass' "$log" | sed 's/^.*second pass //')"
  start="$(grep -m1 '^\[roundtrip\] .*: start ' "$log" | sed 's/^.*: start //')"
  # The error lines of the file's load and save (up to its result line), and of the second
  # pass (up to the tool's last line; after it comes the engine's exit report of the game's
  # static objects, which a --script run prints).
  first="$(sed -n '1,/^\[roundtrip\] .*: \(identical\|differs\)$/p' "$log")"
  both="$(sed -n '1,/^\[roundtrip\] done/p' "$log")"
  se=$(grep -c '^SCRIPT ERROR' <<< "$first")
  er=$(grep -c '^ERROR' <<< "$first")
  wa=$(grep -c '^WARNING' <<< "$first")
  se2=$(( $(grep -c '^SCRIPT ERROR' <<< "$both") - se ))
  er2=$(( $(grep -c '^ERROR' <<< "$both") - er ))
  wa2=$(( $(grep -c '^WARNING' <<< "$both") - wa ))
  line="$f: ${result:-no result}${kinds:+ ($kinds)}; second pass ${second:--}; exit $code; load: $se script error(s), $er error(s), $wa warning(s); second pass: $se2, $er2, $wa2; start ${start:--}"
  echo "$line" | tee -a "$summary"
done
echo "$(( ${#files[@]} - failed )) of ${#files[@]} files passed (loaded, second pass stable)" | tee -a "$summary"
[ $failed -eq 0 ]
