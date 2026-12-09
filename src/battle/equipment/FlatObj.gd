class_name FlatObj
extends Object2D
## Port of battle.equipment.FlatObj.
##
## This class implements the similar behavior from both the GLCard and GLSlot
## classes. Both of these extends this class. Similar abilities includes
## double texture (front and back), able to rotate and to choose which side to
## draw if not drawing both.
##
## Step C of the battle, part 3 (docs/ARCHITECTURE.md section 15): in a battle
## the current deck's flat objects turn on a Flip node (a card on a
## MovingCard) that the battle's scene runs (startFlip; BattleScene._set_current_deck);
## flip and the reads go to it, and update() steps it where the legacy
## stepped the turn. When the node goes, the object keeps its angle.

## The rotation in degrees when showing the front of this flat object.
const FRONT = 0

## The rotation in degrees when showing the back of this flat object.
const BACK = 180

static var FRONT_SIDE = [0]
static var BACK_SIDE = [1]
static var BOTH_SIDES = [FRONT_SIDE[0], BACK_SIDE[0]]

var card = null
var currentSide = BOTH_SIDES
var rotation: float = 0.0
var targetRotation: float = 0.0
var xPos: float = 0.0
var startRotation: float = 0.0
## The node this object turns on while a battle's scene runs it (startFlip);
## null otherwise.
var flip_node: Flip = null


## Constructs a new FlatObj with the given number of textures.
func _init(size = null) -> void:
	super(size if size != null else 0)


## A new node for the battle's scene to run (BattleScene._set_current_deck), which
## takes over the turn from where it is. A node still in an earlier scene
## goes first (its state comes back to this object).
func startFlip() -> Flip:
	_stopFlip()
	flip_node = Flip.new()
	_setupFlip()
	return flip_node


## Frees the node (its state comes back first: _flipEnded).
func _stopFlip() -> void:
	if is_instance_valid(flip_node):
		flip_node.free()
	flip_node = null


## The new node takes over the turn (and a card's move: GLCard).
func _setupFlip() -> void:
	flip_node.setup(rotation, targetRotation, startRotation)
	flip_node.ended.connect(_flipEnded)


## The node goes (the scene let go of it): this object keeps its state.
func _flipEnded() -> void:
	rotation = flip_node.rotation
	targetRotation = flip_node.target
	startRotation = flip_node.start
	flip_node = null


## The angle it is drawn at.
func getRotation() -> float:
	return flip_node.rotation if flip_node != null else rotation


## The side it turns to (FRONT or BACK).
func getTargetRotation() -> float:
	return flip_node.target if flip_node != null else targetRotation


## A step of the turn on its node (Flip.step: 10° an update at 60 a second;
## a card's node also moves it, MovingCard.step). When it has rotated half way
## rotatedHalfWay() is called, and when it is done rotateDone(). These methods
## do not do anything and are free to override.
func update(progress = null):
	assert(flip_node != null, "FlatObj: a battle's flat object turns on its node")
	if flip_node == null:
		return
	_onStep(flip_node.step())


## Calls the overridable effects of a step's results (Flip.step).
func _onStep(result: int) -> void:
	if result & Flip.HALF_WAY:
		rotatedHalfWay()
	if result & Flip.DONE:
		rotateDone()


## Rotates the object to the given side (FRONT or BACK).
func flip(side):
	if flip_node != null:
		flip_node.flip(side)
	else:
		startRotation = rotation
		targetRotation = side


## Sets the card that should be stored in this object.
func setCard(p_card):
	card = p_card


## Called when the rotation is done. Empty; override to implement an effect.
func rotateDone():
	pass


## Called when the object has rotated half way. Empty; override to implement
## an effect.
func rotatedHalfWay():
	pass
