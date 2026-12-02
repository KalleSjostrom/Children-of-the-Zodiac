# Saves: the save file format

A saved game is a text file, `<slot>.sav`, written by `Save`
(`src/factories/Save.gd`) and read by `Load` (`src/factories/Load.gd`), as
the original game's were. The format stays text (plan 9.3, phase 4.3's
saves part, decision 1): this document is its schema, `tools/saves/` checks
that `Save` and `Load` agree, and the files can be edited by hand (the
tickets' saves are). Plan 9.3 has the facts and the results of the part
that wrote it.

## 1. Where saves are

| Folder | What |
|---|---|
| `user://saves/` (`Save.SAVE_DIR`) | the player's saves: `Slot 1`–`Slot 3` (the menu's Save, the Church), `Autosave` (Easy and Medium, `SaveSlots.AUTOSAVE`), `E1`–`E3` (the keys 6, 7, 8) |
| `user://saves_deterministic/` (`Save.DETERMINISTIC_SAVE_DIR`) | a `--seed` run's saves (dev): emptied by Main at the run's start, so a test never reads or overwrites the player's |
| `maps/Banks/` | the shipped saves, read only: `Start.sav` (a new game), the developers' slots and starts (section 6) |
| an absolute path | `--load=<path without .sav>` (dev): a ticket's save |

`Save.saveDir()` is the first or the second folder (`J.deterministic`).

**Reading a slot** (`Load.loadGame(slot)` → `Load.parseFile`): `Start`
always from `maps/Banks/Start.sav`; an absolute path as it is; else
`Save.saveDir()/<slot>.sav` when it exists, else `lib/<slot>.sav` (the
original's folder; the port has none, so this never finds a file), else
`maps/Banks/<slot>.sav` through the case-insensitive index
(`file_index.txt`; a sub folder works: `--load="testStarts/Start forest
class1 level1"`). So a slot the player never saved loads the shipped save of
that name: the title's Continue lists `Slot 1`–`Slot 3` always
(`SaveSlots.loadable`), and an "Empty" one loads the developers' save
(COTZ-045).

**Who saves** (`Save.saveGame(slot, place, labyrinth position)`):

| Who | Slot | Place written | Code |
|---|---|---|---|
| the menu's Save (a labyrinth: on a save point, or anywhere on Easy) | Slot 1–3 | the mode's (`Save.place_for`), with the position in a labyrinth | `StartPage` → `Save.save_game_in` |
| the Church | Slot 1–3 | the village (`villageName`) | `Church._saveThread` |
| the autosave on entering a village, a floor, the world map or the airship from another place (Easy, Medium) | Autosave | the place entered | `Game._autosave_on_entering` → `Save.autosave_at` |
| the autosave after a labyrinth battle (Easy, Medium) | Autosave | the floor's, with the position | `Labyrinth.leaveBattle` → `Save.autosave` |
| the keys 6, 7, 8, in any mode | E1–E3 | the current mode's (`Save.place_for`): none in the menu or a store (an empty `start`: such a file loads the title) | `InputKeyBoardManager._saveEmergency` |
| the console's `save 1\|2\|3\|autosave` (a labyrinth, a village, the world map, the airship) | the slot | as the menu | `GameCommands._save` |

`Save.place_for(mode)`: `<floor>-save` in a labyrinth (main.bank's save
place of the floor; the `labpos` line gives the node), `land<node>` on the
world map, `airworld` on the airship, else the mode's name.

**Who loads** (`Load.loadGame`): the title's Continue (`Load.setSlot` and
`TitleScreen.finishOff`: Autosave when it exists, then Slot 1–3) and New
game (`Start`); `--load=<slot>` (`Game.start`, before the first mode; with
no `--start` the game starts at the save's `start` place); `Start` when a
jump needs a game and none is loaded (`Game.jump_to`: the console's `goto`
from the title; the Cheater). The menu's start page has a Load branch
(`StartPage`: Slot 1–3, then `exitTo` the start place), but no menu has a
"Load" entry (the Java's sat in the `else` of `if (true)`; COTZ-005 removed
it). After a load the game starts at the `start` place; in a labyrinth at
the `labpos` node when the floor is the saved one
(`Load.take_labyrinth_position`, once).

## 2. The text

* One command per line: the first word is the line's kind, the rest its
  fields, separated by spaces or tabs (`StringTokenizer`). A name never has
  a space: `_` stands for one (`Values.convert`, `convertKeepCase`); `Save`
  writes names with `_`.
* `Load` trims every line, skips blank lines, lines that begin with `#`
  and everything between a line that begins with `/*` and one that begins
  with `*/` (`AbstractMapLoader.parseLine`). A kind it does not know is
  ignored (the hand-made starts' `time day`, a typo).
* Lines end with LF (CR LF reads too); `Save` writes UTF-8, every file so
  far is ASCII.
* Order matters only where a line refers to an earlier one (section 4).

## 3. What Save writes, in order

`Save.saveGame` writes these blocks in this order (an empty list writes no
line). `<name>`: a name with `_` for spaces.

| Line | Fields | Read by `Load` as |
|---|---|---|
| `start <place>` | a main.bank place (`Save.place_for`) | `Load.getStartLocation()`: where the game starts (`_` → space) |
| `labpos <floor> <address> <direction>` | only a save made in a labyrinth: the floor (`<labyrinth>--<floor>`), the node, the facing 0–3 (COTZ-005) | `Load.labyrinthPosition`, taken by the floor once |
| `version <n>` | the format's version, `Save.VERSION` (1) | `Load.save_version`; see section 5 |
| `character <name> <15 attributes>` | each party member, in party order: hp, defense, magic defense, agility, evade, hit, attack, magic attack, support attack, max hp, experience left to the next level, deck size, class, experience, level (integers; `Creature`'s indices 0–14); the line ends with a space | a `Character`; `repairLevel` (COTZ-003); a name already loaded is skipped with a warning (COTZ-019) |
| `rightHand <name> <number>`, `leftHand …`, `armor …` | the member's equipment (each only if it has one): `equipment.bank`'s name and how many the party has of it | equipped on the last `character`; the equipment's number set |
| (blank), `characterdeck` | | the following `card` lines go to the last character's deck |
| `card <class> <level> <all>` | the Java class (`cards.offense.BattleCard`), the level, `true` when it hits all | `Card.createCard`, into the deck the last `characterdeck` or `maindeck` chose |
| (blank) | after each character | |
| `exCharacter …` | the members who are not in the party, each as a `character` with its equipment and deck | the extra characters |
| `partyweapons <name> <number>`, `partyshields …`, `partyarmors …` | the backpack's equipment that nobody wears, weapons, then shields, then armor, each in the order the party got it | the equipment's number |
| `info <gold> <hours> <minutes> <steps> <battles>` | the hours and minutes with two digits at least (`05`) | the party's items (`PartyItems`) and play time; must come before `item` and the main deck |
| `item <name> <number>` | the key items and consumables, in order | `PartyItems.addItem` |
| `maindeck`, `card …` | the party's main deck | `PartyItems.addCard` |
| `status <name> <value>` | every Database status: places, villagers, doors, roads (`road<world>-<address>`), loot, missions, `difficulty` (0 Easy, 1 Medium, 2 Original), in the order they were first set | `Database.addStatus`, the name lower-cased with spaces |
| `storedTrigger <type> <name>` | the stored triggers (an inn's next story) | `Database.storeTriggers` |
| `visitedNodes <world> <node>`, `visitedRoads <world> <address>` | per world map (`world0.map` … `world2.map`): its visited nodes, then its visited roads, in the order visited | `Visited` |
| `labmap <labyrinth>--<floor>.map` | each visited floor, by labyrinth in the order first visited | the floor's map (`MapLoader`) for the menu's map page |
| `node <address> <visited> <seen>` | every node of that floor (`true`/`false`) | the node's flags; a node the floor does not have asserts (section 6) |
| `lastlab <labyrinth>--<floor>` | the last floor visited (if any) | `Database.setLastVisitedLabyrinth` |
| `counter <enemy> <count> <offset>` | every enemy of the bestiary (`enemyBank.bank`'s order): battles won against it, the counter's offset | the bestiary; an enemy it does not have gives a warning |
| (blank), `end` | | ignored |

## 4. What Load accepts besides

`Load` reads more than `Save` writes; the shipped and hand-made saves use it:

* **Comments and blank lines** anywhere (`#`, `/* … */`); the starts in
  `maps/Banks` are commented by hand (`# name hp de md …` over a
  character).
* **Fields left out:** equipment without its number (1); a `card` without
  `true`/`false` (false); a `card` with a price after it (the stores'
  form). A `character`'s attribute may be `--` (no increase:
  `LevelFactory.NO_INCREASE`; `Save` writes the number).
* **`status <name> -> <name2> <value>`:** the status of `<name><name2>`
  (the two joined, e.g. a door from one place to another); `Save` writes
  the joined name.
* **Names in any case** where `Load` converts them: a status
  (lower-cased), a `labmap` (`Load.prepare` capitalizes it), a `counter`.
  Equipment, items, cards and places must be as the data names them.
* **Unknown kinds:** ignored (`time day`, the start saves' typo
  `partywcards.offense.pons`, `end`).
* **Order:** `Load` keeps no header: `start` may come anywhere (the starts
  have it after `time day`). What it needs: a `character` or
  `exCharacter` before its equipment and `characterdeck`, `info` before
  `item` and the `maindeck` cards, a `labmap` before its `node` lines.
* **A party listed twice** (COTZ-019): each character is loaded once.
* **No `labpos`** (every save before COTZ-005, a save made outside a
  labyrinth): the game starts at the start place's door.
* **No `version`:** version 0 (section 5).

## 5. The version line

`Save` writes `version 1` after `start` (and `labpos`). A file without the
line is version 0: every shipped and ticket save, and every save written
before phase 4.3's saves part; versions 0 and 1 have the same lines.
`Load` reads a version it does not know (a later format, or no number)
with an assert (game code never quits: a release build reads the file as
today's format). A later format change raises `Save.VERSION` and makes
`Load` read the older versions it must still read (`Load.save_version`).
Older builds of the port ignore the line (an unknown kind). Checked with
the round trip: a save with `version 0` loads and saves as version 1, with
`version 1` it comes back byte for byte, with `version 2`, `version x` or
`version` alone it gives one assert and loads as before.

## 6. The shipped and ticket saves

58 files, all ASCII with LF line ends (section 8 has the round trip of
each). The 49 under `maps/Banks` are the original game's, byte for byte
(the two `Recording` files had CR LF there): the starts were written by
hand, the others by the Java game.

| Files | Made by | Start place | What loading them meets |
|---|---|---|---|
| `Start.sav` (a new game; `RealStart.sav` is the same bytes) | hand, commented | `Prolog` | — |
| `Start demon1`, `demon2`, `demon3`, `Start Menthu1`, `Start d3` | hand, commented: a party for a chapter (HANDOFF) | `Prolog` | `demon3`: "Silver Defense" is not in `equipment.bank` (Borealis' left hand: 4 script errors, the hand left empty); `demon1`, `demon2`: Zalzi's deck lists 28 cards for his deck size of 15 (`demon1`: Borealis 16), and `Deck.insert` drops the rest |
| `Start mt cesadur class3 level3` and the 28 `testStarts/*` | hand, commented, from an older data version | `The_Story_of_the_World`: no such place (without `--start` the game shows the title with "Game: unknown place") | 11 `testStarts`: "Silver Defense" (as `demon3`); `Start mt cesadur class3 level3` and 9 `testStarts`: decks over the deck size (as `demon1`) |
| `Slot 1` | the Java game | Menthu's Lair's save point | — (an enemy counter `dragon` that `enemyBank.bank` lacks: a warning) |
| `Slot 2`, `Slot 3` | the game, an older data version (COTZ-045) | `landDellna` | 22 `node` lines of Grivera--Omnious Hall's older layout: an assert each |
| `E1` | the game's emergency save (keys 6 to 8) | `Forest_of_Reil--Deep_Forest`: not a place (the Java wrote the mode's name; since COTZ-005 a save in a labyrinth, a village, the world map or the airship writes its place; in the menu or a store the keys still write none) | — |
| `testStart` | the game, one comment, older data | `landZazo` | 22 asserts (Omnious Hall), `--` attributes, `lastlab Grivera` without its floor (a script error) |
| `Hampus/Hampus` | the game, older data | `world0.map-save`: not a place | 37 asserts, `lastlab Grivera` (as `testStart`) |
| `Jonas/Slot 1`, `Recording/*` (2), `Selle/*` (4) | the game, the developers' runs | world map nodes, Dellna, a save point | `Jonas`: 45 asserts (Omnious Hall, The Sewers--South and South East); `Recording` 22 each; `Selle/Jonas - Selle` 25, `Selle/Se..Slot 1` 22; `Selle/After Aegis` and `After menthu` none |
| `tickets/COTZ-*/Slot 1.sav` (9) | the port (COTZ-013 edited by hand: its first `start` swapped, the old one commented out; its party listed twice) | save points, villages, world map nodes | COTZ-013: each character loaded once (COTZ-019's warnings) |

Who uses them: the parity cases load `Slot 1` (279 cases; `title_continue` through
the title's Continue, an "Empty" slot), `Start` (144; four through the
title's New game), `Start demon2` (12),
`Start Menthu1` (6) and `Start demon1` (4), with `--start`; the title's New game loads `Start`; an "Empty" slot of the
title's Continue loads the shipped `Slot 1`–`3` (COTZ-045). Nothing reads
the other files (the HANDOFF names the starts' parties). `src/util/Slot
1.sav` and `src/util/Start.sav` are byte copies that nothing reads (not in
`file_index.txt`).

## 7. What a load resets and what it keeps

`Load.loadGame` resets the party (`Load.reset`: the characters, the
equipment list, the extra characters, the items, the time, the start place,
`Visited`, `labpos`, the slot name) and `Database.reset` (the statuses, the
stored triggers, the level tables, the visited floors). It does **not**
reset, so a second game loaded in the same session (the title's Continue
or New game after a game over, after `goto Title Screen`) keeps from the
game before it:

* the equipment's **equipped flags**: `EquipmentFactory.getEquipment`
  hands out the bank's one object per name (the Java's too), and `Load`
  only sets the flag of what the new game equips: a piece the earlier game
  wore that the new game has in its backpack stays flagged, so the backpack
  lists skip it and `Save` does not write it (the round trip with both
  files in one run: `Start` then `Slot 1` loses Slot 1's backpack Silver
  Knife and Iron Axe, which `Start`'s Zalzi and Borealis wear);
* the **bestiary's counters** of the enemies the new file does not list
  (`Bestiary` is built once; `Start.sav` lists none: `Slot 1` then `Start`
  saves Slot 1's counts of 23 enemies into the new game);
* the **last visited floor** (`Database.lastVisitedLabyrinth`) when the new
  file has no `labmap` and no `lastlab`;
* the **place registry's run-time changes** (`startNode`, a mission's
  `nextPlace`: plan 9.3, "How the Organizer worked").

These are the original's (the Java's code is the same); they are listed for
tickets (`tickets/triage.md`), not changed.

## 8. The round trip (`tools/saves/`)

`tools/saves/roundtrip.sh <out dir> [save file...]` checks that `Save`
and `Load` agree: each file (every shipped and ticket save when none is
named) is loaded as `--load` loads it and saved again with the place and
labyrinth position it gave, in a headless Godot process of its own (section
7: a load keeps state of the game before it) with an APPDATA of its own;
`Save` writes into `user://saves_deterministic/` (the tool sets
`J.deterministic`), never into the player's saves, and the files are only
read. The written text goes to `<out dir>/<file>`, compared with the file:
"identical" byte for byte, or the differences by line kind (the lines only
in the file, `-`, and only written, `+`; the comments, blank lines,
spacing and the order of the kinds first). Then the written file is
loaded and saved once more: the **second pass** must give the same text
byte for byte ("stable"), which is the check that `Load` reads everything
`Save` writes. `<out dir>/summary.txt` has a line per file: the result, the
second pass, the error lines of the load, and whether the start place is a
place main.bank knows. The tool is `save_roundtrip.gd` (a launcher of its
`_job.gd`, ARCHITECTURE section 17, "Tools"), the driver `roundtrip.sh`;
it takes about 8 s a file. Run it after a change to `Save`, `Load` or the
data they name, and on a save you edited by hand before you use it. Run
by hand with several files (`godot --headless --path . --script
res://tools/saves/save_roundtrip.gd -- <out dir> <file> <file>…`), one
process loads them in turn, as a player who loads a second game does
(section 7).

**What a round trip changes** (phase 4.3's saves part, on the code before
the version line; plan 9.3 has the per-file list). 7 files come back
byte for byte (the ticket saves of COTZ-001, 005, 008, 009, 023, 024 and
025); 56 of 58 are stable on the second pass. Every difference is one of
these:

| Kind | What `Load` does with the file's line | Files |
|---|---|---|
| comments, blank lines, spacing, `time`, unknown kinds | skipped (the hand-made starts' 76 to 220 comment lines, their aligned columns, `time day`, the typo `partywcards.offense.pons`) | the 36 hand-made starts; one comment in `testStart`, `Selle/Jonas - Selle` and COTZ-013 |
| order of the kinds | `start` written first, then the blocks of section 3 | the hand-made starts |
| equipment without its number | the number 1 written | 39 |
| `card` without `true`/`false` | `false` written | 14 |
| `card` past a character's deck size | dropped (`Deck.insert` adds nothing to a full deck) | 12 hand-made starts (Zalzi has 28 cards for a deck of 15; in 5 of them Borealis 16) |
| equipment not in `equipment.bank` ("Silver Defense") | an assert and three script errors; not written | 12 hand-made starts |
| `status` names | lower-cased, `a -> b` joined, a name listed twice written once with its last value at its first place | 43 |
| `labmap` names | in `Load.prepare`'s capitals (`grivera--omnious_hall.map` → `Grivera--Omnious_Hall.map`) | 11 |
| `node` | a node the floor no longer has: an assert, not written; a node of the floor the file lacks: written `false false`; the floor's order (the Java's `HashMap` order in `E1`) | 13: 239 nodes of older layouts dropped in 9 (Grivera--Omnious Hall in each, Corridor of Agony, The Sewers--South and South East, Mt. Cesadur--Mountain Top), 435 written `false false` (Omnious Hall's present layout; Fire Cavern--Inferno's node 200, which COTZ-024 added, in 7); `E1`'s order |
| `counter` | names lower-cased; an enemy `enemyBank.bank` lacks (`dragon`, `menthuserpent`, `greatertroll`): a warning, dropped; every enemy of the bestiary the file lacks: written `0 0`, in the bestiary's order | 49 |
| `character` attributes | `--` written as -2147483648 (`LevelFactory.NO_INCREASE`); the values just below it in COTZ-003's save repaired to it (`repairLevel`) | 2 |
| a party listed twice | the second copy (with its equipment and deck) dropped | COTZ-013 |
| `lastlab <labyrinth>` without `--<floor>` | a script error (`LabyrinthMap.convert`), no `lastlab` written; the second pass then writes the last `labmap`'s floor, so the file is not stable | `Hampus`, `testStart` |
| (none) | the `version` line written (since the change) | every file |

So `Save` writes nothing `Load` reads differently, and `Load` drops only
what the data no longer has (older floors' nodes, unknown enemies and
equipment, cards a deck cannot hold, a broken `lastlab`).
