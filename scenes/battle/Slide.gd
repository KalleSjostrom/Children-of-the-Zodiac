class_name Slide
extends Node
## A part of the battle's interface that slides in and out of the screen along
## one axis (step C of the battle, part 1; docs/ARCHITECTURE.md section 15):
## the rows, the deck and its weapon slots, the legend, the enemy's card and
## the attack name's background. It moves itself every frame at SPEED towards
## the end its part is shown or hidden at, and stops there, as the legacy
## Hideable.update stepped it (the same additions, the same stop and snap).
## Its legacy part (a Hideable: Hideable.startSlide) makes it, shows and
## hides it and reads where it is to draw it and where the battle waits on it.
##
## It moves only in the tree: a BattleScene runs it there while the battle
## runs, and frees it when it lets go of it; the part takes back where it
## stopped (ended). It moves first in the frame (process_priority), before
## Main updates the game, where the legacy battle stepped its slides: first
## in its update.

## Emitted when the node goes: where it stopped, whether it is shown and
## whether it was still moving.
signal ended(offset: float, shown: bool, moving: bool)

## Units a second: the legacy step, 0.1 an update, at 60 updates a second
## (decision 6: today's speed). 6.0 × 1/60 is 0.1 exactly.
const SPEED := 6.0

## The axis it moves along (Hideable.X_AXIS or Hideable.Y_AXIS).
var axis: int = 0
## Where it is along its axis (0: its part is drawn at its position).
var offset: float = 0.0
## True from show to hide.
var shown: bool = false
## True while it moves.
var moving: bool = false

## The ends it moves between, and whether it is shown at the high one.
var _low: float = 0.0
var _high: float = 0.0
var _shown_high: bool = false


func _init() -> void:
	name = "Slide"
	process_priority = -1


## Sets the axis, the ends (shown at high when shown_high, else at low) and
## where it is now (the legacy part's state when it takes the node).
func setup(p_axis: int, low: float, high: float, shown_high: bool, p_offset: float,
		p_shown: bool, p_moving: bool) -> void:
	axis = p_axis
	_low = low
	_high = high
	_shown_high = shown_high
	offset = p_offset
	shown = p_shown
	moving = p_moving


## Starts moving in (nothing if it is shown).
func show() -> void:
	if not shown:
		shown = true
		moving = true


## Starts moving out (nothing if it is hidden).
func hide() -> void:
	if shown:
		shown = false
		moving = true


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		ended.emit(offset, shown, moving)


func _process(delta: float) -> void:
	if not moving:
		return
	var up := shown == _shown_high
	offset += (SPEED if up else -SPEED) * Main.frame_seconds(delta)
	moving = _low < offset and offset < _high
	if not moving:
		offset = _high if up else _low
