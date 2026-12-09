class_name MovingCard
extends Flip
## A card of the current deck in a battle (step C of the battle, part 3;
## docs/ARCHITECTURE.md section 15): it moves along the deck's row to its
## place (dealt from the pile, shifted when a card left of it goes, to the save
## slot), rises into a weapon slot along a line, and turns face up when it
## arrives (its Flip). Its legacy part (GLCard.startMove) makes it, sends it
## (setTarget, setInSlot, reset) and reads where it is to draw it; the deck's
## updatePos calls step at the end of the battle's update, where the legacy
## stepped the cards (option C of plan 9.4: after the battle's logic and before
## its buttons, a point Main's frame does not have). Only the current deck's
## cards have nodes (BattleScene._set_current_deck); a card takes back its state when
## its node goes (ended): a deck keeps its cards' places from battle to battle.

## step's results besides Flip's: it reached its place (and turns face up).
const ARRIVED := 4

## A move's step an update: the legacy CARD_MOVE_SPEED × LOGIC_INTERVAL
## (0.030000000000000002; 1.8 a second, decision 6: today's speed), taken
## once per update the frame's game time is worth (Values.FPS a second):
## 1.8 × 1/60 is 0.03, not the legacy float, and the cards would land a step
## apart where the distance is a whole number of steps.
const MOVE_STEP := BattleValues.CARD_MOVE_SPEED * (1000.0 / 60)
## Units a second of a rise straight up into a slot: the legacy
## CARD_MOVE_SPEED_2 × LOGIC_INTERVAL, 0.04 an update (2.4 × 1/60 is 0.04).
const RISE_SPEED := BattleValues.CARD_MOVE_SPEED_2 * 1000.0

## Where it is and where it goes along the deck's row.
var x: float = 0.0
var x_target: float = 0.0
## How far below its row it is while it rises into a weapon slot (0 at rest).
var y_offset: float = 0.0
## The line it rises along, y = k x + m (k is INF for a rise straight up).
var k: float = 0.0
var m: float = 0.0


func _init() -> void:
	super()
	name = "MovingCard"


## Takes over the card's place and line (GLCard.startMove; setup takes its
## turn).
func setup_move(p_x: float, p_x_target: float, p_y_offset: float, p_k: float, p_m: float) -> void:
	x = p_x
	x_target = p_x_target
	y_offset = p_y_offset
	k = p_k
	m = p_m


## A step for the frame's game time: the turn (Flip.step), then the move,
## which ends on its place (GLCard.move: no overshoot past a step's length)
## and starts the turn face up, then the rise along its line.
func step() -> int:
	var result := super.step()
	if x != x_target:
		x = GLCard.move(x, x_target, MOVE_STEP * (Main.current_frame_seconds() * Values.FPS))
		if x == x_target:
			flip(FlatObj.FRONT)
			result |= ARRIVED
	if y_offset != 0:
		if k == INF:
			y_offset = GLCard.move(y_offset, 0.0, RISE_SPEED * Main.current_frame_seconds())
		else:
			y_offset = k * x + m
	return result
