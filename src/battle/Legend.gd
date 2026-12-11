class_name Legend
extends Hideable
## Port of battle.Legend: the button legend shown during the player turn.

const STEP = 40
const IMAGE_HEIGHT = 220
const IMAGE_TEXT_STEP = 24
const TEXT_HEIGHT = IMAGE_HEIGHT + IMAGE_TEXT_STEP
const IMAGE_X = 210.0
const TEXT_X = 680.0
static var INFO = ["Execute", "Choose", "Store", "Discard", "Support", "Offense", "Target"]
static var BATTLE_LEGEND_ACTIVE: bool = true
var support: bool = false


func _init() -> void:
	super(4)
	setLimit(false)
	setMovementSpeed(false)
	instantHide()


func initDraw(st):
	setPos(BattleValues.CLOCK_POSITION)


func setSupport(p_support):
	self.support = p_support


## Draws the gradient and the lines (every frame: off the screen while the
## legend is hidden): the gradient is a PanelQuad in its batch's slot
## (BattleDrawState.gradient), the lines a MenuText node in the battle's 2D
## (_show_lines).
func draw(st, alpha = null, angle = null, origin = null, lastOrigin = null):
	Graphics.setFontSize(40)

	var xl: float = -0.079 + getXtrans()
	var xr: float = 0.26 + getXtrans()
	var ybottom: float = -0.19 # -.145f
	var ytop: float = 0.4
	BattleLayers.show_quad([get_instance_id(), &"back"], st.gradient(Transform3D.IDENTITY,
			Vector3f.ZERO, CreatureRow.BACK_ALPHA_TOP, CreatureRow.BACK_ALPHA_BOTTOM,
			xr, xl, ybottom, ytop, true))

	_show_lines(st, int(TEXT_X + super.getXtrans() * 600))


## The six lines (the Java's drawMultiString calls: black at the text alpha,
## then white at alpha 1 two pixels up and to the left, at 24: startText's
## size, which replaces draw's 40), with the text state's changes in their
## order (startText, setTextColorAndApply, finishText), shown by the battle's
## next MenuText in the order they were drawn, in the material of the state
## here (BattleLayers.show_lines).
func _show_lines(st: BattleDrawState, x: int) -> void:
	var lines: Array = []
	st.start_text(-1, 0, 24)
	for i in 6:
		st.place_multi_string(lines, INFO[_info_index(i)], x, TEXT_HEIGHT + i * STEP)
	st.set_text_color_alpha(1, 1)
	for i in 6:
		st.place_multi_string(lines, INFO[_info_index(i)], x - 2, TEXT_HEIGHT - 2 + i * STEP)
	st.finish_text()
	if not lines.is_empty():
		BattleLayers.show_lines(lines, st.canvas_material())


## The INFO entry of line i: "Support" in offense mode, "Offense" in support mode.
func _info_index(i: int) -> int:
	if i < 4:
		return i
	if i == 4:
		return 5 if support else 4
	return 6


func drawTopLayer(st):
	st.set_grey(1)
	_show_icons(st, int(IMAGE_X + super.getXtrans() * 200) + AbstractPage.xoffset)


## drawTopLayer's six button icons (the Java's drawImage calls: their binds,
## placed at 1:1), shown by the top layer's next MenuBackground node at the x
## that slides with the legend (off the screen at -190 while it is hidden: it
## is drawn every frame).
func _show_icons(st: BattleDrawState, x: int) -> void:
	var pieces := [
		st.place_image(AbstractPage.getExecuteButtonIcon(), x, IMAGE_HEIGHT),
		st.place_image(AbstractPage.BUTTON_ICONS[GameMode.CROSS], x, IMAGE_HEIGHT + STEP),
		st.place_image(AbstractPage.BUTTON_ICONS[GameMode.SQUARE], x, IMAGE_HEIGHT + 2 * STEP),
		st.place_image(AbstractPage.BUTTON_ICONS[GameMode.CIRCLE], x, IMAGE_HEIGHT + 3 * STEP),
		st.place_image(AbstractPage.BUTTON_ICONS[GameMode.L2R2], x, IMAGE_HEIGHT + 4 * STEP),
		st.place_image(AbstractPage.BUTTON_ICONS[GameMode.L1R1], x, IMAGE_HEIGHT + 5 * STEP)]
	BattleLayers.show_top(AbstractPage.MENU_BACKGROUND_VIEW).show_background([], pieces,
			st.canvas_material())


static func toggleActive():
	BATTLE_LEGEND_ACTIVE = not BATTLE_LEGEND_ACTIVE


func toggleLegend():
	BATTLE_LEGEND_ACTIVE = not BATTLE_LEGEND_ACTIVE
	if BATTLE_LEGEND_ACTIVE and not isShown():
		show()
	elif not BATTLE_LEGEND_ACTIVE and isShown():
		hide()
