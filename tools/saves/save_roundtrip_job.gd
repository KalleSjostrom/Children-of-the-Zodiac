extends RefCounted
## The code of save_roundtrip.gd (its header has the usage), run by it once the
## autoloads are registered (docs/ARCHITECTURE.md section 17, "Tools").

## The slot the tool saves to, in Save.saveDir() (user://saves_deterministic/).
const SLOT := "_roundtrip"
## Lines shown per line kind and side when a kind differs.
const EXAMPLES := 3
## Line kinds shown on each side where the layouts part.
const LAYOUT_SHOWN := 6

## The launcher's tree (its quit).
var tree: SceneTree
## main.bank's places, for the start place's check.
var places: PlaceRegistry


## Runs the tool (the launcher's _initialize).
func run(p_tree: SceneTree) -> void:
	tree = p_tree
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		printerr("usage: godot --headless --path . --script res://tools/saves/save_roundtrip.gd -- <out dir> <save file> [<save file>...]")
		tree.quit(2)
		return
	var out_dir := args[0] if args[0].is_absolute_path() else ProjectSettings.globalize_path("res://" + args[0])
	# Save.saveDir() is user://saves_deterministic/ then, as in a --seed run.
	J.deterministic = true
	places = PlaceRegistry.new()
	places.read()
	var failed := 0
	for i in range(1, args.size()):
		if not _round_trip(args[i], out_dir):
			failed += 1
	print("[roundtrip] done: %d file(s), %d failed" % [args.size() - 1, failed])
	tree.quit(0 if failed == 0 else 1)


## Loads the save file, saves it into out_dir and compares, then loads and
## saves the written file again; prints the report. True when the file
## loaded and the second pass wrote the first pass's text.
func _round_trip(file: String, out_dir: String) -> bool:
	var source := file if file.is_absolute_path() else "res://" + file
	var shown := _relative(source)
	print("[roundtrip] file %s" % shown)
	if not FileAccess.file_exists(source):
		print("[roundtrip] %s: no such file" % shown)
		return false
	var original := FileAccess.get_file_as_string(source)
	var first := _load_and_save(source)
	if first == "":
		print("[roundtrip] %s: Save wrote nothing" % shown)
		return false
	var target := out_dir.path_join(shown)
	DirAccess.make_dir_recursive_absolute(target.get_base_dir())
	if not _write(target, first):
		print("[roundtrip] %s: cannot write %s" % [shown, target])
		return false
	var report := differences(original, first)
	print("[roundtrip] %s: %s" % [shown, "identical" if report.is_empty() else "differs"])
	for line in report:
		print("[roundtrip]   " + line)
	print("[roundtrip] %s: start %s" % [shown, _start_of(Load.getStartLocation())])
	var second := _load_and_save(target)
	var stable := second == first
	print("[roundtrip] %s: second pass %s" % [shown, "stable" if stable else "NOT stable"])
	if not stable:
		_write(target.get_basename() + ".second.sav", second)
		for line in differences(first, second):
			print("[roundtrip]   " + line)
	return stable


## Loads the save file at path (absolute, with ".sav") as --load does, saves
## the game with the place and labyrinth position it gave, and returns the
## text Save wrote ("" when it wrote nothing). Leaves no file behind.
static func _load_and_save(path: String) -> String:
	Load.loadGame(path.get_basename())
	var place = Load.getStartLocation()
	Save.getSave().saveGame(SLOT, "" if place == null else str(place), Load.labyrinthPosition.duplicate())
	var written := Save.saveDir() + SLOT + ".sav"
	if not FileAccess.file_exists(written):
		return ""
	var text := FileAccess.get_file_as_string(written)
	DirAccess.remove_absolute(written)
	return text


## Where the loaded game starts, as "<place>: <what main.bank makes of it>"
## (without PlaceRegistry.resolve, which asserts on an unknown world map node
## and writes the world's startNode).
func _start_of(place: Variant) -> String:
	if place == null:
		return "(none): no start line"
	var key := PlaceRegistry.key_of(str(place))
	var found := ""
	if key.begins_with("land"):
		var node := key.substr(4)
		if key.begins_with("land::"):
			var parts := key.split("::")
			node = parts[parts.size() - 1]
		var world: Variant = LandscapeLoader.checkPlace(node)
		if world != null:
			found = "a node of the world map " + str(world)
	elif key.begins_with("air"):
		found = "the airship"
	elif places.get_place(key) != null:
		found = "a place of main.bank"
	return "%s: %s" % [place, found if found != "" else "NOT a place of main.bank"]


## The path shown and used under the out dir: relative to the project for a
## file in it, else the file's name.
static func _relative(source: String) -> String:
	var path := source
	if not path.begins_with("res://"):
		path = ProjectSettings.localize_path(path)
	return path.substr(6) if path.begins_with("res://") else source.get_file()


static func _write(path: String, text: String) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(text)
	f.close()
	return true


## The differences between a save file's text and the text Save wrote after
## loading it, as report lines; none when they are the same byte for byte.
## Lines are compared as Load reads them (trimmed; blank lines and "#"
## comments skipped) with one space between words: the line endings, the
## comments, the blank lines, the lines that differ only in their spaces and
## the order of the line kinds are reported first, then each line kind (the
## first word) whose lines differ: the lines only in the file (-) and only
## in the written text (+), or the same lines in another order.
static func differences(original: String, written: String) -> PackedStringArray:
	var out := PackedStringArray()
	if original == written:
		return out
	if original.contains("\r") != written.contains("\r"):
		out.append("line endings: %s in the file, %s written" % [
				"CR LF" if original.contains("\r") else "LF", "CR LF" if written.contains("\r") else "LF"])
	if original.ends_with("\n") != written.ends_with("\n"):
		out.append("last line: %s in the file, %s written" % [
				"ends with a line break" if original.ends_with("\n") else "no line break",
				"ends with a line break" if written.ends_with("\n") else "no line break"])
	var a := _content(original)
	var b := _content(written)
	if a["comments"] != b["comments"]:
		out.append("comments: %d comment line(s) in the file, %d written" % [a["comments"], b["comments"]])
	if a["blank"] != b["blank"]:
		out.append("blank lines: %d in the file, %d written" % [a["blank"], b["blank"]])
	var spaced := _spacing(a["raw_of"], b["raw_of"])
	if spaced > 0:
		out.append("spacing: %d line(s) differ only in their spaces or tabs" % spaced)
	var layout_a: PackedStringArray = a["layout"]
	var layout_b: PackedStringArray = b["layout"]
	var at := 0
	while at < mini(layout_a.size(), layout_b.size()) and layout_a[at] == layout_b[at]:
		at += 1
	if at < layout_a.size() or at < layout_b.size():
		out.append("layout: the line kinds part after %d block(s): file %s | written %s" % [at,
				" ".join(layout_a.slice(at, at + LAYOUT_SHOWN)), " ".join(layout_b.slice(at, at + LAYOUT_SHOWN))])
	var kinds_a: Dictionary = a["by_kind"]
	var kinds_b: Dictionary = b["by_kind"]
	var kinds: Array = kinds_b.keys()
	for kind in kinds_a:
		if not kinds.has(kind):
			kinds.append(kind)
	for kind in kinds:
		var la: Array = kinds_a.get(kind, [])
		var lb: Array = kinds_b.get(kind, [])
		if la == lb:
			continue
		var only_a := _minus(la, lb)
		var only_b := _minus(lb, la)
		if only_a.is_empty() and only_b.is_empty():
			out.append("%s: the same %d line(s) in another order" % [kind, la.size()])
			continue
		out.append("%s: %d line(s) in the file, %d written: %d only in the file, %d only written" % [
				kind, la.size(), lb.size(), only_a.size(), only_b.size()])
		for line: String in only_a.slice(0, EXAMPLES):
			out.append("  - " + line)
		for line: String in only_b.slice(0, EXAMPLES):
			out.append("  + " + line)
	if out.is_empty():
		out.append("other bytes")
	return out


## The lines of a save's text as Load reads them: the number of blank and
## comment lines, the lines by kind (one space between words), each such
## line's raw forms, and the kinds in order with repeats collapsed.
static func _content(text: String) -> Dictionary:
	var lines := text.replace("\r\n", "\n").replace("\r", "\n").split("\n")
	if lines.size() > 0 and lines[lines.size() - 1] == "":
		lines.resize(lines.size() - 1)
	var blank := 0
	var comments := 0
	var by_kind := {}
	var raw_of := {}
	var layout := PackedStringArray()
	for raw: String in lines:
		var line := raw.strip_edges()
		if line == "":
			blank += 1
			continue
		if line.begins_with("#"):
			comments += 1
			continue
		var words := line.replace("\t", " ").replace("\f", " ").split(" ", false)
		var kind := words[0]
		var normal := " ".join(words)
		if not by_kind.has(kind):
			by_kind[kind] = []
		by_kind[kind].append(normal)
		if not raw_of.has(normal):
			raw_of[normal] = []
		raw_of[normal].append(raw)
		if layout.is_empty() or layout[layout.size() - 1] != kind:
			layout.append(kind)
	return {"blank": blank, "comments": comments, "by_kind": by_kind, "raw_of": raw_of, "layout": layout}


## How many lines both texts have that differ only in their spaces (the
## same words, other raw text), pairing each line's occurrences in order.
static func _spacing(raw_a: Dictionary, raw_b: Dictionary) -> int:
	var n := 0
	for normal in raw_a:
		if not raw_b.has(normal):
			continue
		var ra: Array = raw_a[normal]
		var rb: Array = raw_b[normal]
		for i in range(mini(ra.size(), rb.size())):
			if ra[i] != rb[i]:
				n += 1
	return n


## The lines of a that are not in b, each line of b taking one of a's.
static func _minus(a: Array, b: Array) -> Array:
	var left := {}
	for line in b:
		left[line] = left.get(line, 0) + 1
	var out := []
	for line in a:
		if left.get(line, 0) > 0:
			left[line] -= 1
		else:
			out.append(line)
	return out
