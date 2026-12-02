extends SceneTree
## The round trip of save files (docs/SAVES.md): each file is loaded with
## Load.loadGame, as --load does, and saved again with Save.saveGame, with the
## place and labyrinth position the file gave; the text Save wrote is
## compared with the file's. Then the written file is loaded and saved once
## more: Save and Load agree when that second text is the first one byte
## for byte ("stable"). Headless, from the project root:
##
##   godot --headless --path . --script res://tools/saves/save_roundtrip.gd -- <out dir> <save file> [<save file>...]
##
## tools/saves/roundtrip.sh runs it on every shipped and ticket save, one
## process per file (a load keeps state of the game loaded before it: the
## equipment's equipped flags, the bestiary's counters; docs/SAVES.md).
##
## A save file is a path relative to the project (maps/Banks/Slot 1.sav) or
## an absolute one. What Save wrote goes to <out dir>/<the file's path
## relative to the project, or its name>; the files are only read. Save
## writes into user://saves_deterministic/ (the tool sets J.deterministic, as
## --seed does), never into the player's user://saves/; run it with an
## APPDATA of its own all the same (roundtrip.sh does), since Godot writes
## its log under user:// too.
##
## Prints a "[roundtrip]" report per file: "identical" (byte for byte) or the
## differences by line kind, whether the start place is one main.bank knows
## (a place, a world map node, the airship), and whether the second pass was
## stable. Exit code 0 when every file loaded and every second pass was
## stable.
##
## A launcher: the code is save_roundtrip_job.gd, loaded in _initialize, after
## the autoloads are registered. A script that --script runs is compiled before
## them, and the game's classes name the Game autoload (docs/ARCHITECTURE.md
## section 17, "Tools").

var _job: RefCounted


func _initialize() -> void:
	_job = load("res://tools/saves/save_roundtrip_job.gd").new()
	_job.run(self)
