class_name GLCard
extends FlatObj
## Port of battle.equipment.GLCard.
##
## This class purpose is to manage the card drawn in 3D when battling.
## It draws the ordinary Card object that the player has in his deck in 3D.
## It therefore has some methods for flipping and moving around the card
## in a 3D space.
##
## Step C of the battle, part 3 (docs/ARCHITECTURE.md section 15): a card of
## the current deck moves, rises and turns on a MovingCard node that the
## battle's scene runs (startMove; BattleScene._set_current_deck); setTarget,
## setInSlot, reset, flip and the draw's reads go to it, and update() (the
## deck's updatePos, at the end of the battle's update) steps it. When the
## node goes, the card keeps its place, line and angle.

const USE_COLOR_BALLS_ON_GRAY_IMAGES = true
var xTarget: float = 0.0
var yOffset: float = 0.0
var k: float = 0.0
var m: float = 0.0
var enabled: bool = true


## Creates a new GLCard and allocates memory for five textures.
## Front, back, gray scale and the balls (normal and gray).
func _init() -> void:
	super(5)
	xPos = BattleValues.DECK_POSITION
	xTarget = xPos
	rotation = BACK
	targetRotation = rotation


## Initializes the graphic of the card, like textures and coordinates.
func initDraw(g: Graphics):
	loadTexture(card.getImage(0), 0) # Base image
	loadTexture(BattleValues.CARD_BACK, 1)
	loadTexture(card.getGrayImage(0), 2) # Base gray image
	loadTexture(card.getImage(1), 3) # Ball image
	if USE_COLOR_BALLS_ON_GRAY_IMAGES:
		loadTexture(card.getImage(1), 4) # Ball image
	else:
		loadTexture(card.getGrayImage(1), 4) # Ball gray image

	setSize(0, BattleValues.CARD_SCALE)
	createCoords(7)

	var w: float = texture[3].getWidth() * BattleValues.CARD_SCALE
	var h: float = texture[3].getHeight() * BattleValues.CARD_SCALE
	var x: float = -(w / 2.0) + 0.1 * w
	var hx: float = w / 2.0 + 0.1 * w

	createCoordFor(x, hx, 2, X)
	createCoordFor(height / 2.0 - 2.2 * h, height / 2.0 - 1.2 * h, 2, Y)
	createCoordFor(0.01, 0.01, 2, Z)

	var tx: float = 2.6 * x
	createCoordFor(tx, tx + w, 3, X)
	copyCoords(3, 2, Y)
	copyCoords(3, 2, Z)

	tx = 0.5 * hx
	createCoordFor(tx, tx + w, 4, X)
	copyCoords(4, 2, Y)
	copyCoords(4, 2, Z)

	tx = 4.2 * x
	createCoordFor(tx, tx + w, 5, X)
	copyCoords(5, 2, Y)
	copyCoords(5, 2, Z)

	tx = 1.4 * hx
	createCoordFor(tx, tx + w, 6, X)
	copyCoords(6, 2, Y)
	copyCoords(6, 2, Z)


## Bridge (phase 4.4's rollout, part 3, step B, docs/ARCHITECTURE.md section
## 15): the Java makeCardDrawList without the drawing: the binds and a PanelQuad per
## batch (the picture; the level's balls, one batch of one to three quads of
## one texture: BattleLayers.show_quad joins them).
func _show_card_draw_list(g, base, ball) -> void:
	var id := get_instance_id()
	match card.getLevel():
		1:
			BattleLayers.show_quad([id, &"picture"], Utils3D.place_3d(g, texture[base].getTexture(), coordList[0]))
			BattleLayers.show_quad([id, &"ball", 0], Utils3D.place_3d(g, texture[ball].getTexture(), coordList[2]))
		2:
			BattleLayers.show_quad([id, &"picture"], Utils3D.place_3d(g, texture[base].getTexture(), coordList[0]))
			BattleLayers.show_quad([id, &"ball", 0], Utils3D.place_3d(g, texture[ball].getTexture(), coordList[3]))
			BattleLayers.show_quad([id, &"ball", 1], Utils3D.place_3d(g, texture[ball].getTexture(), coordList[4]))
		3:
			BattleLayers.show_quad([id, &"picture"], Utils3D.place_3d(g, texture[base].getTexture(), coordList[0]))
			BattleLayers.show_quad([id, &"ball", 0], Utils3D.place_3d(g, texture[ball].getTexture(), coordList[2]))
			BattleLayers.show_quad([id, &"ball", 1], Utils3D.place_3d(g, texture[ball].getTexture(), coordList[5]))
			BattleLayers.show_quad([id, &"ball", 2], Utils3D.place_3d(g, texture[ball].getTexture(), coordList[6]))


## Java overloads: draw(Graphics g) (empty) and draw(Graphics g, float y).
## Draws the card at the given y location on the battle plane
## (0, 0, -2 after the identity matrix has been loaded).
## Bridge (phase 4.4's rollout, part 3): the sides are PanelQuads in their
## batches' slots (_show_card).
func draw(g, alpha = null, angle = null, origin = null, lastOrigin = null):
	if alpha == null:
		return
	var y: float = alpha
	g.loadIdentity()
	g.translate(getX(), y + getYOffset(), BattleValues.STANDARD_Z_DEPTH)
	g.rotate(getRotation(), 0, 1, 0)
	_show_card(g)


## Bridge (phase 4.4's rollout, part 3, step B): the card's sides (the Java's
## makeCardDrawList calls and the back's drawTex) without the drawing, in the
## drawing's order: both sides while it turns or lies on the
## pile (the front then the back; a gray card the back then its gray front,
## as the original), else the front, in colour or gray.
func _show_card(g) -> void:
	if is_same(currentSide, BOTH_SIDES):
		for i in currentSide.size():
			var side: int = currentSide[i] + (0 if enabled else 1)
			if side == 0:
				_show_card_draw_list(g, 0, 3)
			elif side == 1:
				show_tex(g, [get_instance_id(), &"back"], 1, 1, false)
			elif side == 2:
				_show_card_draw_list(g, 2, 4)
	else:
		if enabled:
			_show_card_draw_list(g, 0, 3)
		else:
			_show_card_draw_list(g, 2, 4)


## A new node for the battle's scene to run (BattleScene._set_current_deck), which
## takes over the card's place, line and angle (FlatObj.startFlip).
func startMove() -> MovingCard:
	_stopFlip()
	flip_node = MovingCard.new()
	_setupFlip()
	(flip_node as MovingCard).setup_move(xPos, xTarget, yOffset, k, m)
	return flip_node


## The node goes: the card keeps its place and line (and its angle).
func _flipEnded() -> void:
	var moving := flip_node as MovingCard
	xPos = moving.x
	xTarget = moving.x_target
	yOffset = moving.y_offset
	k = moving.k
	m = moving.m
	super._flipEnded()


## Where it is along the deck's row.
func getX() -> float:
	return (flip_node as MovingCard).x if flip_node != null else xPos


## How far below its row it is (rising into a weapon slot).
func getYOffset() -> float:
	return (flip_node as MovingCard).y_offset if flip_node != null else yOffset


## Sets the target location (on the x axis) for this card.
func setTarget(newTarget, supportMode = null):
	if flip_node != null:
		(flip_node as MovingCard).x_target = newTarget
	else:
		xTarget = newTarget


## Moves the object towards the given target. If the position after the
## step is further away than before, the target is returned (no overshoot).
static func move(pos, target, p_speed):
	var dist: float = absf(pos - target)
	var p: float = pos
	p += p_speed if target > p else -p_speed
	return target if absf(p - target) >= dist else p


## Resets this cards x position to the position of the deck and turns the
## card so that the back is showing.
func reset():
	if flip_node != null:
		var moving := flip_node as MovingCard
		moving.x_target = BattleValues.DECK_POSITION
		moving.x = moving.x_target
		moving.target = BACK
		moving.rotation = moving.target
		moving.y_offset = 0
	else:
		xTarget = BattleValues.DECK_POSITION
		xPos = xTarget
		targetRotation = BACK
		rotation = targetRotation
		yOffset = 0
	currentSide = BOTH_SIDES
	enabled = true
	card.reset()


## Sets this card in the weapon slot where x is the x position of the slot.
func setInSlot(x):
	var y: float = BattleValues.DECK_HEIGHT_CARDS
	var line: Array = calc(getX(), y, x, 0.0)
	if flip_node != null:
		var moving := flip_node as MovingCard
		moving.x_target = x
		moving.y_offset = y
		moving.k = line[0]
		moving.m = line[1]
	else:
		xTarget = x
		yOffset = y
		k = line[0]
		m = line[1]


## Calculates k and m in y = kx + m from the given points: [k, m].
static func calc(x1, y1, x2, y2) -> Array:
	var dx: float = float(x2) - float(x1)
	var dy: float = float(y2) - float(y1)
	var kk: float
	if dx == 0.0:
		# Java float division by zero.
		kk = INF if dy > 0 else (-INF if dy < 0 else NAN)
	else:
		kk = dy / dx
	return [kk, y2 - (kk * x2)]


## Sets if this card should be enabled for play or not (gray if not).
func setEnabled(p_enabled):
	enabled = p_enabled


## Gets the type of the underlying card.
func getType():
	return card.getType()


## Gets the Card object wrapped in this GLCard.
func getCard():
	return card


## Called when the rotation has finished: the card always faces up.
func rotateDone():
	currentSide = FRONT_SIDE


func isEnabled():
	return enabled
