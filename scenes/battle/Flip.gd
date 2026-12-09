class_name Flip
extends Node
## The turn of a flat part of the battle's deck between its two sides (step C
## of the battle, part 3; docs/ARCHITECTURE.md section 15): a weapon slot and
## the weapon's mode icon (GLSlot, WeaponModeIcon) turn when the weapon flips
## between attack and defence; a card (MovingCard) turns face up when it
## arrives. It turns at SPEED from FRONT (0°) to BACK (180°) or back, and stops
## at the side it turns to (the legacy FlatObj.update's == test on the angle,
## now a clamp at the target).
##
## Its legacy part (FlatObj.startFlip) makes it, turns it and reads its angle
## to draw; the part's draw or update calls step where the legacy stepped the
## turn (option C of plan 9.4: a slot in its draw, so it stops while its deck
## is not drawn: only the current deck, and not while a boss talks). It exists
## only while a battle's scene runs it (BattleScene._set_current_deck: the current
## deck's); the part takes back its state when it goes (ended).

## Emitted when the node goes, while it can still be read: the part takes
## back its state.
signal ended

## step's results: it passed half way (the part shows its other side), it
## reached its side.
const HALF_WAY := 1
const DONE := 2

## Degrees a second: the legacy CARD_FLIP_SPEED (degrees a millisecond) ×
## LOGIC_INTERVAL, 10° an update, at 60 updates a second (decision 6: today's
## speed). 600 × 1/60 is 10.0 exactly: 18 steps from one side to the other.
const SPEED := BattleValues.CARD_FLIP_SPEED * 1000.0

## Its angle in degrees: FRONT (0) or BACK (180) at rest.
var rotation: float = 0.0
## The side it turns to (FlatObj.FRONT or FlatObj.BACK).
var target: float = 0.0
## The angle the half-way test counts from (FlatObj.startRotation).
var start: float = 0.0


func _init() -> void:
	name = "Flip"


## Takes over the part's turn (FlatObj.startFlip).
func setup(p_rotation: float, p_target: float, p_start: float) -> void:
	rotation = p_rotation
	target = p_target
	start = p_start


## Turns to the given side from where it is (FlatObj.flip).
func flip(side: float) -> void:
	start = rotation
	target = side


## Turns to the other side, the half-way test counting from where it last
## passed half way (GLSlot.toggleSide).
func toggle() -> void:
	target = FlatObj.FRONT if target != FlatObj.FRONT else FlatObj.BACK


## A step of the turn, for the frame's game time: towards BACK upwards,
## towards FRONT downwards, stopping at the side. Returns HALF_WAY and DONE as
## they happened (the legacy hasRotatedHalfWay and rotateDone).
func step() -> int:
	if rotation == target:
		return 0
	var turn: float = SPEED * Main.current_frame_seconds()
	if target == FlatObj.BACK:
		rotation = minf(rotation + turn, target)
	else:
		rotation = maxf(rotation - turn, target)
	var result := 0
	if absf(rotation - target) < absf(rotation - start):
		start = target
		result |= HALF_WAY
	if rotation == target:
		result |= DONE
	return result


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		ended.emit()
