class_name ResultScreenBase
extends RefCounted
## Port of battle.resultScreen.Screen: a basic screen which results or spoils
## can be drawn upon.

## The background used in the result screens (loaded lazily, see getBack()).
static var back = ""
var background = ""
var scale: float = 0.0
var bx: int = 0
var by: int = 0
var alpha: float = 0.0


## Java: static String back = ImageHandler.addPermanentlyLoadNow(...).
static func getBack() -> String:
	if back == "":
		back = ImageHandler.addPermanentlyLoadNow(Values.BattleImages + "resultBack.png")
	return back


## Java overloads:
##   Screen()                                        -> (back, 170, 190, 1.1, .5)
##   Screen(float alpha)                             -> (back, 170, 190, 1.1, alpha)
##   Screen(String back, int x, int y, float scale, float alpha)
func _init(back = null, x = null, y = null, scale = null, alpha = null) -> void:
	if back == null:
		_setValues(getBack(), 170, 190, 1.1, 0.5)
	elif x == null and not (back is String):
		_setValues(getBack(), 170, 190, 1.1, float(back))
	else:
		_setValues(back, x, y, scale, alpha)


func _setValues(p_back, x, y, p_scale, p_alpha) -> void:
	background = p_back
	bx = int(x)
	by = int(y)
	self.scale = float(p_scale)
	self.alpha = float(p_alpha)


# The result and spoils screens are drawn as nodes of the battle's top layer
# (BattleLayers.show_top, in the frame's order), their state changes in the
# same order on the battle's drawing state (BattleDrawState, phase 5's
# battle part, docs/ARCHITECTURE.md section 15).

## The nodes of the screens: the background (a LevelBar: the scaled image as
## its legacy quad) and the played cards; the lines are MenuText nodes
## (show_lines), the dim a Fade node (BattleDrawState.show_fade).
const BACK_VIEW := "res://scenes/ui/LevelBar.tscn"
const CARD_VIEW := "res://scenes/ui/CardView.tscn"


## The Java drawBackground: the dim (fadeOldSchool's colour and bind: the
## screen's lines and cards drawn over it), setColor(1), the background's
## bind; the next LevelBar shows the background at its scale as the legacy
## quad (place_image_part with percent 1: a TextureRect of an image scaled up
## is 1/255 off on a few pixels, plan 12).
func show_background(st: BattleDrawState) -> void:
	st.show_fade(alpha)
	st.set_grey(1)
	var t: GameTexture = ImageHandler.getTexture(background)
	var placed: Array = [] if t == null \
			else st.place_image_part(background, bx, by, t.getWidth(), t.getHeight(), scale, 1.0)
	BattleLayers.show_top(BACK_VIEW).show_parts([placed], st.canvas_material())


## The next MenuText of the top layer shows lines (AbstractPage.show_lines').
static func show_lines(st: BattleDrawState, lines: Array) -> void:
	BattleLayers.show_top(AbstractPage.MENU_TEXT_VIEW).show_lines(lines, st.canvas_material())


## drawWithShadow(text, x, y[, c]) placed (its text colours and drawString's
## setColor(color)): its two lines for show_lines, the shadow (1 px down and
## to the right) first.
static func shadow_lines(st: BattleDrawState, text, x: int, y: int, c = null) -> Array:
	return _pair(str(text), x, y, st.place_with_shadow(c))


## drawValueWithShadow(value, x, y, c) placed: its two lines, the shadow first.
static func value_lines(st: BattleDrawState, value: int, x: int, y: int, c: Color) -> Array:
	return _pair(str(value), x, y, st.place_value_with_shadow(value, c))


static func _pair(text: String, x: int, y: int, colors: Array[Color]) -> Array:
	var size: int = Graphics.getCurrentFontSize()
	var bold := Graphics.font_bold()
	return [[text, Vector2i(x + 1, y + 1), size, colors[0], bold, HORIZONTAL_ALIGNMENT_LEFT],
			[text, Vector2i(x, y), size, colors[1], bold, HORIZONTAL_ALIGNMENT_LEFT]]
