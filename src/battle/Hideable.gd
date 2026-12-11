class_name Hideable
extends Object2D
## Port of battle.Hideable: an Object2D that slides in (show) and out (hide)
## along one axis. Used by battle and labyrinth HUD elements.
##
## Port notes: Java's setPos(x, y)/setPos(float[]) and
## setLimit(low, high, lowHide)/setLimit(topRight) and
## setMovementSpeed(show, hide)/setMovementSpeed(float[])/setMovementSpeed(topRight)
## are merged; call them with the same arguments as in Java.
##
## Step C of the battle, part 1 (docs/ARCHITECTURE.md section 15): while a
## battle's scene runs them, the battle's parts (the rows, the deck and its
## weapon slots, the legend, the enemy's card and the attack name's
## background) slide on a Slide node that moves itself (startSlide); show,
## hide and the reads below go to it, and update() is not called. When the
## scene lets go of the node, the part keeps where it stopped. The
## labyrinth's (the minimap, the mission) still step in update(), 0.1 an
## update.

const SHOW := 0
const HIDE := 1
const LIMITS_LOW := 0
const LIMITS_HIGH := 1
const X_AXIS := 0
const Y_AXIS := 1

var shouldTranslate_ := true
var visible := true
var trans := [0.0, 0.0]
var transAmount := [0.0, 0.0]
var limits := [0.0, 0.0]
var pos := [0.0, 0.0]
var visLimits := [0, 0]
var currentTransAmount := 0.0
var axis := X_AXIS
var zDepth := BattleValues.STANDARD_Z_DEPTH
var states: Array = []
## The node this part slides on while a battle's scene runs it (startSlide);
## null otherwise, and always for the labyrinth's parts.
var slide: Slide = null


func _init(size: int = 0) -> void:
	super(size)


## A battle's part slides on a new node, which takes over where it is, for
## the battle's scene to run (BattleScene.hold, set_deck). A node still in an
## earlier battle's scene that is not freed yet (a boss area's) goes first.
## Every battle part slides 0.1 an update towards the end it is shown or
## hidden at (Slide.SPEED).
func startSlide() -> Slide:
	if is_instance_valid(slide):
		slide.free()
	var shownHigh: bool = visLimits[SHOW] == LIMITS_HIGH
	var step: float = 0.1 if shownHigh else -0.1
	assert(transAmount[SHOW] == step and transAmount[HIDE] == -step,
			"Hideable: a battle slide moves 0.1 an update towards its ends")
	slide = Slide.new()
	slide.setup(axis, limits[LIMITS_LOW], limits[LIMITS_HIGH], shownHigh, trans[axis], visible,
			shouldTranslate_)
	slide.ended.connect(_slideEnded)
	return slide


## The node goes (its battle's scene let go of it): the part keeps where it
## stopped, as if it had stepped itself. A part already released when the
## game quits (ExitCleanup emptied its arrays) keeps nothing.
func _slideEnded(p_offset: float, p_shown: bool, p_moving: bool) -> void:
	slide = null
	if trans.size() <= axis:
		return
	trans[axis] = p_offset
	visible = p_shown
	shouldTranslate_ = p_moving
	currentTransAmount = transAmount[SHOW] if visible else transAmount[HIDE]


func _shouldTranslate() -> bool:
	var higher: bool = trans[axis] > limits[0]
	var lower: bool = trans[axis] < limits[1]
	return higher and lower


## Loads identity and translates to this object's current position.
func translate(g: Graphics) -> void:
	g.loadIdentity()
	g.translate(getXtrans(), getYtrans(), zDepth)


## The transform translate gives (a battle's part: the identity moved to
## this object's current position).
func placed() -> Transform3D:
	return BattleDrawState.at(getXtrans(), getYtrans(), zDepth)


## The labyrinth's parts: a step of the slide (a battle's part moves itself).
func update() -> void:
	assert(slide == null, "Hideable: a battle slide moves itself")
	if shouldTranslate_:
		trans[axis] += currentTransAmount
		shouldTranslate_ = _shouldTranslate()
		if not shouldTranslate_:
			trans[axis] = limits[visLimits[SHOW] if visible else visLimits[HIDE]]


func setZdepth(z: float) -> void:
	zDepth = z


func show() -> void:
	if slide != null:
		slide.show()
	elif not visible:
		visible = true
		shouldTranslate_ = true
		currentTransAmount = transAmount[SHOW]


func hide() -> void:
	if slide != null:
		slide.hide()
	elif visible:
		visible = false
		shouldTranslate_ = true
		currentTransAmount = transAmount[HIDE]


## True from show to hide.
func isShown() -> bool:
	return slide.shown if slide != null else visible


## True while it slides.
func isMoving() -> bool:
	return slide.moving if slide != null else shouldTranslate_


## How far it has slid along the given axis.
func getTrans(p_axis: int) -> float:
	if slide != null and p_axis == axis:
		return slide.offset
	return trans[p_axis]


func pushState() -> void:
	states.append(isShown())


func popState() -> void:
	var v: bool = states.pop_back()
	if v:
		show()
	else:
		hide()


func toggle() -> void:
	if isShown():
		hide()
	else:
		show()


## Hides at once: the steps of the slide out without the snap to the end
## (a constructor's, before useSlide).
func instantHide() -> void:
	assert(slide == null, "Hideable: instantHide before useSlide")
	if visible:
		visible = false
		currentTransAmount = transAmount[HIDE]
		var guard := 0
		while shouldTranslate_ and guard < 100000:
			trans[axis] += currentTransAmount
			shouldTranslate_ = _shouldTranslate()
			guard += 1


## Java overloads setPos(float x, float y) and setPos(float[] pos).
func setPos(x, y = null) -> void:
	if y == null:
		pos = x
	else:
		pos = [float(x), float(y)]


func setAxis(p_axis: int) -> void:
	axis = p_axis


## Java overloads setLimit(low, high, lowHide) and setLimit(boolean topRight).
func setLimit(a, high = null, lowHide = null) -> void:
	if high == null:
		var topRight: bool = a
		setLimit(0.0 if topRight else -1.0, 1.0 if topRight else 0.0, not topRight)
		return
	limits[LIMITS_LOW] = float(a)
	limits[LIMITS_HIGH] = float(high)
	visLimits[HIDE] = LIMITS_LOW if lowHide else LIMITS_HIGH
	visLimits[SHOW] = LIMITS_HIGH if lowHide else LIMITS_LOW


## Java overloads setMovementSpeed(show, hide), setMovementSpeed(float[]) and
## setMovementSpeed(boolean topRight).
func setMovementSpeed(a, p_hide = null) -> void:
	if p_hide != null:
		transAmount[SHOW] = float(a)
		transAmount[HIDE] = float(p_hide)
	elif a is Array:
		transAmount = a
	else:
		var topRight: bool = a
		setMovementSpeed([-0.1 if topRight else 0.1, 0.1 if topRight else -0.1])


func getYtrans() -> float:
	return pos[Y] + getTrans(Y)


func getXtrans() -> float:
	return pos[X] + getTrans(X)


func getPos(p_axis: int) -> float:
	return pos[p_axis]
