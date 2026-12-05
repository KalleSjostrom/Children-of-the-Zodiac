class_name HideTimer
extends Node
## The hide timer of a part of a battle (step C of the battle, part 4;
## docs/ARCHITECTURE.md section 15): a party member hit by the enemy (150 ms),
## the enemy hit by a card (200 ms; the red flash of a critical hit reads it
## too), an enemy of the row hurt by an open wound (150 ms). Its legacy part
## (TimeHideable.hideFor) makes it at its first hide in a battle, and reads it
## where it draws (isVisible).
##
## The legacy hide was a Scheduler.after per hide: each end, on
## J.currentTimeMillis() (the integer game clock in a seeded run, the real
## milliseconds otherwise), showed the part again before the frame's update
## (a later hide still running was cut short by an earlier one's end). The
## node keeps the ends and reads them on the same clock where the draw asks,
## which is the same answer on the same frames; nothing steps it. It exists
## only while the battle's scene runs it (BattleScene.hold), and goes with
## it: no callback outlives the battle (plan 12, "Pending callbacks at
## quit"); the part keeps whether it was hidden (ended).

## Emitted when the node goes, while it can still be read: the part takes
## back whether it is hidden.
signal ended

## The end of each hide still running (J.currentTimeMillis()).
var _ends: Array[int] = []
## Whether the part is hidden (until an end passes).
var _hidden: bool = false


func _init() -> void:
	name = "HideTimer"


## Hides the part for ms milliseconds (J.currentTimeMillis()).
func hide_for(ms: int) -> void:
	_expire()
	_hidden = true
	_ends.append(J.currentTimeMillis() + ms)


## Whether the part is hidden now.
func is_hidden() -> bool:
	_expire()
	return _hidden


## The ends passed show the part (the legacy callbacks, all run by now).
func _expire() -> void:
	var now: int = J.currentTimeMillis()
	var left: Array[int] = []
	for end in _ends:
		if now < end:
			left.append(end)
	if left.size() < _ends.size():
		_hidden = false
	_ends = left


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		ended.emit()
