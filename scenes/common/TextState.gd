class_name TextState
extends RefCounted
## The text state every mode's texts share (phase 5's UI part, decision 2;
## docs/ARCHITECTURE.md section 12): the legacy TextManager's font (even
## sizes 20 to 50, plain and bold), the text colour of setTextColor, and the
## strings' widths and alignment as the legacy drawing measured them. It was
## Graphics' static state; Graphics' text calls of the 2D twins not yet moved
## (g.setFontSize, getFontSize) forward here.

## The font size and type (Values.PLAIN or Values.BOLD).
static var size := 24
static var font_type := Values.PLAIN
## The text colour (setTextColor); its alpha is the caller's.
static var colour := Color(0, 0, 0)

static var _fonts: Array[Font] = []
# getStringWidth's caches: ink extents Vector2(min x, max x) by "font size
# glyph", and widths by "type size string".
static var _glyph_inks := {}
static var _bounds_widths := {}


## setFontSize(size[, bold]): an even size from 20 to 50 (a warning for any
## other above 0; 0 and below keep the size).
static func set_size(new_size: int, bold = null) -> void:
	if new_size <= 0:
		return
	if new_size >= 20 and new_size <= 50 and new_size % 2 == 0:
		size = new_size
		if bold != null:
			font_type = Values.BOLD if bold else Values.PLAIN
	else:
		push_warning("Font size must be an even integer between 20 and 50, not " + str(new_size))


## setTextColor: a Color, (r, g, b), a vector (Vector3f or Vector3), or a grey
## level (ignored outside 0 to 1).
static func set_color(a, g = null, b = null) -> void:
	if a is Color:
		colour = Color(a.r, a.g, a.b)
	elif g != null:
		colour = Color(float(a), float(g), float(b))
	elif a is Object and a.has_method("getX"):
		colour = Color(a.x, a.y, a.z)
	elif a is Vector3:
		colour = Color(a.x, a.y, a.z)
	else:
		var i := float(a)
		if i >= 0 and i <= 1:
			colour = Color(i, i, i)


## The text colour with the given alpha.
static func color_at(alpha: float) -> Color:
	return Color(colour.r, colour.g, colour.b, alpha)


## True when text is drawn in the bold font.
static func bold() -> bool:
	return font_type == Values.BOLD


## The font of the type (Values.PLAIN or Values.BOLD; the current one when
## below 0).
static func font(type: int = -1) -> Font:
	if _fonts.is_empty():
		_fonts = [load("res://res/Main/font.ttf"), load("res://res/Main/boldfont.ttf")]
	return _fonts[font_type if type < 0 else type]


## The string's advance width at the size (the current one when below 0).
static func width(string, at_size: int = -1) -> float:
	if string == null:
		return 0.0
	return font().get_string_size(string, HORIZONTAL_ALIGNMENT_LEFT, -1,
			size if at_size < 0 else at_size).x


## calcAlignRight: the x the string starts at to end at right.
static func align_right(string: String, right: int) -> int:
	return right - J.round(width(string))


## calcAlignCenter: the x the string starts at to be centred on center.
static func align_center(string: String, center: int) -> int:
	return center - J.round(width(string) / 2.0)


## JOGL TextRenderer.getBounds(string).getWidth() (getStringWidth): the
## width of the glyphs' ink (GlyphVector.getVisualBounds, so spaces do not
## count) plus a border of max(1, 0.015 * size) pixels on each side. Not the
## advance width: Row adds a space to every word, and the advance width
## spread the words too far.
static func ink_width(string: String) -> int:
	var key := "%d %d %s" % [font_type, size, string]
	var w = _bounds_widths.get(key)
	if w != null:
		return w
	var ts := TextServerManager.get_primary_interface()
	var shaped := ts.create_shaped_text()
	ts.shaped_text_add_string(shaped, string, font().get_rids(), size)
	var pen := 0.0
	var minx := INF
	var maxx := -INF
	for gl in ts.shaped_text_get_glyphs(shaped):
		var ink := _glyph_ink(ts, gl.font_rid, gl.font_size, gl.index)
		if ink.x <= ink.y:
			minx = minf(minx, pen + gl.offset.x + ink.x)
			maxx = maxf(maxx, pen + gl.offset.x + ink.y)
		pen += gl.advance
	ts.free_rid(shaped)
	var ink_w := maxx - minx if minx <= maxx else 0.0
	w = ceili(ink_w + 2 * maxi(1, int(0.015 * size)))
	_bounds_widths[key] = w
	return w


static func _glyph_ink(ts: TextServer, font_rid: RID, at_size: int, index: int) -> Vector2:
	var key := "%d %d %d" % [font_rid.get_id(), at_size, index]
	var ink = _glyph_inks.get(key)
	if ink == null:
		ink = Vector2(INF, -INF)
		var points: PackedVector3Array = ts.font_get_glyph_contours(font_rid, at_size, index).get(
				"points", PackedVector3Array())
		for p in points:
			ink.x = minf(ink.x, p.x)
			ink.y = maxf(ink.y, p.x)
		_glyph_inks[key] = ink
	return ink
