class_name Creature3D
extends Object2D
## Port of battle.character.Creature3D: a creature presented in 3D in battle.
## It draws information about the creature (life, progress, element, boosts)
## and maybe an image of the creature.
##
## Port notes: the info texture is an Image drawn with ImageGraphics
## (Java Graphics2D on a BufferedImage) and uploaded as a GameTexture.
## createCoords() with an int argument is Object2D.createCoords(int).

const SCALE = 1.1
const NOT_IN_TURN_ALPHA = 0.75
const WIDTH = 100 * 3
const HEIGHT = 55 * 3
var creature = null
var progressBar = null
var tex = null
var data = null
var textImage = null
var textWidth: float = 0.0
var textHeight: float = 0.0
var side: float = 0.0
var alpha: float = 0.7
var mustUpdateText: bool = true
var criticalHit: bool = false
var support: bool = false
const DISTANCE_BETWEEN_ICONS = 0.1


## Creates a new creature on the given side (BattleProgressBar.LEFT/RIGHT).
func _init(side = null, c = null) -> void:
	super(1)
	self.side = float(side)
	progressBar = BattleProgressBar.new(self.side)
	creature = c


## Creates the coordinates for the creature.
func createCoords(saveW = null, saveH = null, handW = null, handH = null):
	if saveW != null:
		super.createCoords(saveW)
		return
	createCoordList(4)
	var x: float = 0.0
	createCoordFor(0, width, 0, X)
	createCoordFor(0, height, 0, Y)
	createCoordFor(0, 0, 0, Z)

	x += (0.22 if side == BattleProgressBar.LEFT else -0.75)
	var y: float = (0.37 if side == BattleProgressBar.LEFT else 0.11)
	createCoordFor(x, x + textWidth, 1, X)
	createCoordFor(y, y + textHeight, 1, Y)
	createCoordFor(0, 0, 1, Z)

	x = -0.12
	y = -0.09
	createCoordFor(x, x + 0.1, 2, X)
	createCoordFor(y, y + 0.1, 2, Y)
	createCoordFor(0, 0, 2, Z)

	x = 0.52 if side == BattleProgressBar.LEFT else -0.14
	y = 0.140 if side == BattleProgressBar.LEFT else 0.035
	createCoordFor(x, x + 0.1, 3, X)
	createCoordFor(y, y + 0.1, 3, Y)
	createCoordFor(0, 0, 3, Z)


## Initiates the drawing in 3D space.
func initDraw(st: BattleDrawState):
	createTexture()
	createCoords()
	progressBar.initDraw(st)
	initCreature(st)


func setSupport(support):
	self.support = support


## Draws the creature image, the progress bar, the info texture, the
## element and the boosts at mv: PanelQuad nodes in their batches' slots
## (_show_panel). Returns the transform the row's next creature is moved
## from.
func draw_at(st: BattleDrawState, mv: Transform3D) -> Transform3D:
	if creature.isActive() and creature.isAlive():
		self.alpha = 0.7
	else:
		if not support:
			st.set_grey(NOT_IN_TURN_ALPHA)
			self.alpha = 0.2
		else:
			self.alpha = 0.7
	_show_panel(st, mv)
	return mv


## The panel's drawing (the Java's from drawImage on) at mv: the image, the
## bar's update and quads, the info texture's rebuild when due, the info,
## the element and the boosts, a PanelQuad per batch in the batch's slot
## (BattleLayers.show_quad).
func _show_panel(st: BattleDrawState, mv: Transform3D) -> void:
	_show_image(st, mv)
	progressBar.update(creature.getProgress())
	progressBar.show_bar(st, mv, self.alpha, creature.getSpeedMode(), get_instance_id())

	if mustUpdateText:
		updateTexture()
		mustUpdateText = false
	BattleLayers.show_quad([get_instance_id(), &"info"],
			st.tex_quad(BattleDrawState.scaled(BattleDrawState.moved(mv, 0.13, -0.15, 0), 0.45), tex, coordList[1]))
	_show_elements(st, mv)
	_show_boosts(st, mv)


## drawElements (the element icon): the element's texture bound, drawn with
## the info texture's coordinates (as the original).
func _show_elements(st: BattleDrawState, mv: Transform3D) -> void:
	var element: int = creature.getElement()
	if element != AbstractCard.NO_ELEMENT:
		var t = ImageHandler.getTexture(
				Values.MenuImages + "Elements/" + str(element) + ".png").getTexture()
		st.texture = t
		BattleLayers.show_quad([get_instance_id(), &"element"],
				st.coords_quad(BattleDrawState.scaled(mv, 0.65), tex.getImageTexCoords(), coordList[3]))


## drawBoosts (the boosts' cards under the creature) from mv.
func _show_boosts(st: BattleDrawState, mv: Transform3D) -> void:
	if creature is Enemy:
		mv = BattleDrawState.moved(BattleDrawState.scaled(mv, 0.9), -0.22, -0.05, 0)
	var boosts: Array = creature.getBoosts()
	for i in boosts.size():
		if boosts[i] != 0:
			var nr: int = (i + 1) * (1 if boosts[i] == 1 else 11)
			var t = ImageHandler.getTexture(Values.Cards + str(nr) + ".png").getTexture()
			mv = BattleDrawState.moved(mv, DISTANCE_BETWEEN_ICONS, 0, 0)
			BattleLayers.show_quad([get_instance_id(), &"boost", i], st.tex_quad(mv, t, coordList[2]))


## Hides the creature for hideTime ms; criticalHit draws the red screen.
func setHideTimer(hideTime, criticalHit):
	hideFor(hideTime)
	self.criticalHit = criticalHit


func getName():
	return creature.getName()


func getCreature():
	return creature


## Creates the texture where the information is drawn.
func createTexture():
	textImage = GraphicHelp.createImage(WIDTH, HEIGHT)
	textWidth = textImage.get_width() / 300.0
	textHeight = textImage.get_height() / 300.0

	data = textImage
	tex = GameTexture.fromImage("Creature3D_" + str(get_instance_id()), textImage)
	tex.updateImage(null, textImage)


## Clears the information texture and redraws it with drawInfo().
func updateTexture():
	textImage.fill(Color(0, 0, 0, 0))
	var g2d := ImageGraphics.new(textImage)
	drawInfo(g2d)
	g2d.dispose()
	tex.updateImage(null, textImage)


func getAlpha():
	return 1.0 if creature.isActive() else NOT_IN_TURN_ALPHA


func isAlive():
	return creature.isAlive()


## Abstract: initiates creature specific graphics.
func initCreature(st: BattleDrawState):
	pass


## Abstract: draws the information about the creature (g is ImageGraphics).
func drawInfo(g):
	pass


## The Java drawImage (abstract: the creature image) at mv.
func _show_image(st: BattleDrawState, mv: Transform3D) -> void:
	pass
