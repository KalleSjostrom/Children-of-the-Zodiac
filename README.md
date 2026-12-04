# Children of the Zodiac — Godot 4.7 port

A port of Kalle Sjöström's Java/JOGL RPG *Children of the Zodiac* to Godot 4.7
(GDScript). The game logic is translated file by file from the last version of
the original that compiled and ran: commit `a28bc8b` of
https://github.com/KalleSjostrom/Children-of-the-Zodiac (the later
commits were an unfinished OpenGL 4 / village art rework). That source is kept
in `_java_reference/src/` for comparison (Godot ignores it).

## Running

Open the folder in Godot 4.7 and press Play (main scene `main/Main.tscn`), or:

```
Godot_v4.7-stable_win64.exe --path "C:/Users/c06ks/Work/Children of the Zodiac"
```

That runs in a window (Godot's `--fullscreen`, before `--`, starts it in full
screen); an exported build starts in (borderless) full screen. F or Alt+Enter
switches between the two.

Controls (as in the original, PlayStation-style buttons):

| Key | Button | Use |
|---|---|---|
| Arrow keys | D-pad | move / navigate |
| S | Cross | confirm / interact |
| D | Circle | back / cancel; hold to sprint in villages and to run cutscenes at 3× speed |
| W | Triangle | open the menu |
| A | Square | the map (in labyrinths, villages and the airship; Cross zooms in on the floor, Circle zooms out or goes back, Square goes back); on the world map: board the airship |
| Q / E | L1 / R1 | |
| 1 / 3 | L2 / R2 | |
| Enter | Start | pause |
| Space | Select | |
| F / Alt+Enter | | toggle full screen |
| Esc | | quit |
| 6 / 7 / 8 | | emergency save to slots E1–E3 |
| § / ` / F1 | | developer console (debug builds), see below |

A game pad works too (PlayStation layout: cross = bottom face button; the
left stick moves too). The keys and pad buttons are Godot InputMap actions
(Project Settings → Input Map: `cross`, `circle`, …, `quit`, `fullscreen`,
`emergency_save_1`–`3`); a held key repeats in menus after 480 ms, then
every 90 ms.

Developer options (after `--` on the command line):

* `--start=<place>`: start at a place from `maps/Main/main.bank`
  (e.g. `--start=Prolog`).
* `--load=<slot>`: load a saved game. An absolute path to a `.sav` file
  (without the extension) loads that file, e.g. a save attached to a ticket.
* `--mute`: no music for the places (a cutscene's own songs and a boss
  battle's level-up music still play, as in the original; sound effects too).
* `--audio-log`: prints every music and sound call (the track, the game
  time, fades, pause, resume, stop), for comparing what two runs play; see
  `docs/ARCHITECTURE.md` section 18.
* `--battle-log`: prints every logic event of a battle (its turns, the
  cards played, hits, texts, the spoils, the random draws) on the game
  clock, for comparing the battles of two runs; see `docs/ARCHITECTURE.md`
  section 15, "Step C".
* `--autoplay=<file> --shots=<dir>`: scripted input and screenshots, see
  `src/main/AutoPlay.gd`.
* `--seed=<n>` (deterministic run), `--fixed-step`, `--uncapped`,
  `--legacy=<subsystems>`: for parity testing, see
  `docs/ARCHITECTURE.md` section 7 and `tools/parity/parity.sh`.

Developer console (debug builds, e.g. run from the editor): the key under
Escape (§ or `) or F1 opens it; `help` lists the commands. It replaces the
old Cheater (Space + Down), whose menu the `cheater` command still opens.
Tab completes names, Up/Down pick a suggestion (Enter runs it) or an earlier
command.

| Command | Does |
|---|---|
| `goto <place>` | goes anywhere: a village, a labyrinth door (`Grivera--First Floor-mark0`), a story, a world map node (`landAlares`) |
| `exits`, `teleport <markN>` | lists / goes to the doors of the current labyrinth floor |
| `savepoint` | goes to the save point of the current labyrinth (this floor's, else another floor's) |
| `boss [labyrinth]` | goes next to the labyrinth's boss, facing it |
| `heal <amount> [target]` | heals (negative: hurts) the party, a member, `enemies`, an enemy or `all` |
| `god [on\|off]` | the party takes no damage |
| `kill` | kills the enemies of the battle, bosses too: the battle is won (spoils, a boss's last words) |
| `skip [battle\|cutscene]` | leaves the battle like fleeing (no experience or gold; a boss lives on), or runs the cutscene to its end at high speed, answering its dialogs |
| `cast <card>[:<level>][:all] ...` | on a party member's turn, plays these cards as if they were in the weapon (support cards on the party, the others on the enemies); `cast next` plays the next round of the game argument `--casts=<round>/<round>/...` (cards joined by `+`), for parity cases |
| `map` | reveals the whole map of the current labyrinth floor |
| `roads [west\|east\|north]` | opens the roads of the world map |
| `noenemies [on\|off]` | no random battles in labyrinths |
| `status`, `trigger <name> [value]`, `difficulty [level]`, `save <slot>` | where the game is; read/set a Database status; difficulty; save anywhere |

New commands go in `scenes/debug/GameCommands.gd` (`c.add(name, help,
callable, params)`); AutoPlay scripts can run them with `console <line>`.

Saves are written to Godot's user folder (`user://saves/`). Where the game
can be saved, and the autosave of Easy and Medium, depend on the difficulty
(`docs/DIFFICULTY.md`). A save is a text file that can be edited by hand:
`docs/SAVES.md` describes its lines, and `tools/saves/roundtrip.sh <out dir>
<file>` loads and saves an edited file and lists what the game dropped or
changed.

## How the port is organized

* `src/<package>/<Class>.gd` mirrors `_java_reference/src/<package>/<Class>.java`;
  class names are listed in `docs/class_map.tsv`.
* `src/graphics/Graphics.gd` + `GLBackend.gd` emulate the OpenGL 2 immediate
  mode API the original used (2D in a 1024×768 orthographic space, 3D with
  `gluPerspective(45°, 4:3, 1, 75)`), rendering 2D through canvas items and 3D
  through sub-viewports, in the original draw order.
* `src/main/Main.gd` is the game loop (input → update(ms) → draw at 60 FPS);
  the autoloads `main/Game.gd` (the modes and places) and `main/Music.gd`
  (the music, on the Music bus; sound effects on the SFX bus) are its
  helpers.
* `res/` (images, sounds, music, fonts) and `maps/` (text data: villages,
  labyrinths, story scripts, enemies, banks) are the original assets.
  `file_index.txt` lists them for case-insensitive lookup; regenerate it with
  `python tools/gen_file_index.py` after adding files.
* `docs/PORTING.md` describes the Java → GDScript conventions;
  `docs/port_notes/` has per-package notes. New (non-legacy) code follows
  `docs/ARCHITECTURE.md`; the modernization plan is
  `docs/MODERNIZATION_PLAN.md`.
* Difficulty levels and their balancing: `docs/DIFFICULTY.md`.
* The save file format: `docs/SAVES.md`.
* `tools/check.sh [folders]` compiles all scripts headlessly and prints errors.

## Exporting

`export_presets.cfg` has a Windows preset that includes the non-resource
data (`maps/*`, `file_index.txt`). Install the 4.7 export templates first
(Editor → Manage Export Templates).
