class_name CharacterRow
extends CreatureRow
## Port of battle.character.CharacterRow: the party characters in a row
## (hidden on the y axis).
## Port note: Java's getPos() (float[]) is getRowPos() (see CreatureRow).

const NO_TARGET = -1
const ON_ALL = -2
const RANDOM = -3
var target: int = NO_TARGET
var characters = Load.getCharactersAsCreatures()
var supportMode: bool = false


func _init() -> void:
	super(1)
	setAxis(Y)
	setLimit(true)
	setMovementSpeed(true)
	instantHide()


func getCreatureList():
	return characters


func getSide():
	return BattleProgressBar.LEFT


func getPos(p_axis: int):
	return super(p_axis)


func getRowPos():
	return BattleValues.CHARACTER_POSITION


func translateCreature(mv: Transform3D) -> Transform3D:
	return BattleDrawState.moved(mv, BattleValues.DISTANCE_BETWEEN_CHARACTERS_X, 0, 0)


## Sets the index of the character the enemy is hitting.
func setTarget(newTarget, supportMode = null):
	target = newTarget
	self.supportMode = bool(supportMode) if supportMode != null else false


## Draws the characters; the targeted one(s) are moved up into view.
## A member's red screen puts the later ones at the identity (Character3D).
func draw(st: BattleDrawState, alpha = null, angle = null, origin = null, lastOrigin = null):
	if not boss:
		drawBack(st, BattleDrawState.at(0, getYtrans(), -2))
	st.set_grey(1)
	var mv := placed()
	if target == ON_ALL:
		mv = BattleDrawState.moved(mv, 0, -getTrans(Y), 0)
	for i in creatures3D.size():
		if i == target:
			mv = BattleDrawState.moved(mv, 0, -getTrans(Y), 0)
		creatures3D[i].setSupport(supportMode and i == target)
		mv = creatures3D[i].draw_at(st, mv)
		if i == target:
			mv = BattleDrawState.moved(mv, 0, getTrans(Y), 0)
		mv = translateCreature(mv)
		st.color = Color(1, 1, 1, 1)


## An attack frame hides the row (its battle shows it and, once it has
## stopped, targets all characters: BattleScene.test_show_characters).
func testHideCharacters():
	target = -1
	hide()


## The row's gradient (the Java's drawGradient) at mv: a PanelQuad in its
## batch's slot (BattleDrawState.gradient).
func drawBack(st: BattleDrawState, mv: Transform3D):
	var x: float = 1.08
	BattleLayers.show_quad([get_instance_id(), &"back"], st.gradient(mv,
			Vector3f.ZERO, BACK_ALPHA_TOP, BACK_ALPHA_BOTTOM,
			x, -x, -0.07, 0.3, false))


func get_(i):
	return creatures3D[i]
