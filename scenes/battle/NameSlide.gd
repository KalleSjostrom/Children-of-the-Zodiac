class_name NameSlide
extends Node
## The slide of an enemy attack's name (step C of the battle, part 3;
## docs/ARCHITECTURE.md section 15): while it shows, the name slides in from
## off the screen's left at SPEED and stops at the screen's centre; hiding it
## puts it back at its start. Its legacy part (Attack.startName) makes it,
## names, shows and hides it and reads where it is to draw it; the part's
## draw calls step where the legacy stepped the name (option C of plan 9.4:
## in the enemy's draw, so no name moves for a dead enemy). It exists only
## while a battle's scene runs it (BattleScene.hold); the part takes back its
## state when it goes (ended).

## Emitted when the node goes, while it can still be read: the part takes
## back its state.
signal ended

## Pixels a second: the legacy step, 60 px a draw, at 60 draws a second
## (decision 6: today's speed). 3,600 × 1/60 is 60.0 exactly.
const SPEED := 3600.0

## Where the name is drawn (its left edge, in the 1024-wide screen).
var pos: float = 0.0
## Where it starts (off the screen's left) and where it stops (centred).
var start: float = 0.0
var dest: float = 0.0
## True from show to hide.
var shown: bool = false


func _init() -> void:
	name = "NameSlide"


## Takes over the part's state (Attack.startName).
func setup(p_pos: float, p_start: float, p_dest: float, p_shown: bool) -> void:
	pos = p_pos
	start = p_start
	dest = p_dest
	shown = p_shown


## A step for the frame's game time while it shows, stopping at dest.
func step() -> void:
	if shown:
		pos = minf(pos + SPEED * Main.current_frame_seconds(), dest)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		ended.emit()
