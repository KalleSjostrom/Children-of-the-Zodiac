class_name Graphics
extends RefCounted
## Port of graphics.Graphics plus an emulation of the OpenGL 2 / GLU calls the
## original game made through JOGL.
##
## The original wrapped JOGL in a Graphics2D-like API. Everything (including
## images) was drawn as textured quads in immediate mode, either with a 2D
## orthographic projection (1024x768, y down) or a 3D perspective projection
## (gluPerspective(45, 4/3, 1, 75)). This class keeps the same GL state
## machine semantics (current color, matrix stack, blend/alpha/depth state)
## and hands finished primitives to GLBackend. Phase 5's dungeon part: no
## game mode draws 3D through it any more (the battle, the floors and the
## boss areas draw from their own drawing state, DrawState); the lights and
## the fog, which only the floors set, are LegacyMaterials'. Phase 5's UI
## part: the GL state is the frame's mode's DrawState (state: a floor's or a
## boss area's own, else this object's own), the text state TextState's and
## the fade state Fade's.
##
## Java code that used the GL object directly (`GL2 gl = g.getGL();
## gl.glVertex3f(...)`) keeps working: getGL() returns this object, which
## implements the gl* methods used by the game. Graphics.gl also points to
## the active instance.

# ---------------------------------------------------------------------------
# Constants
# ---------------------------------------------------------------------------

# OpenGL constants (same values as in GL2).
const GL_NO_ERROR := 0
const GL_POINTS := 0x0000
const GL_LINES := 0x0001
const GL_LINE_LOOP := 0x0002
const GL_LINE_STRIP := 0x0003
const GL_TRIANGLES := 0x0004
const GL_TRIANGLE_STRIP := 0x0005
const GL_TRIANGLE_FAN := 0x0006
const GL_QUADS := 0x0007
const GL_QUAD_STRIP := 0x0008
const GL_POLYGON := 0x0009
const GL_NEVER := 0x0200
const GL_LESS := 0x0201
const GL_EQUAL := 0x0202
const GL_LEQUAL := 0x0203
const GL_GREATER := 0x0204
const GL_NOTEQUAL := 0x0205
const GL_GEQUAL := 0x0206
const GL_ALWAYS := 0x0207
const GL_ZERO := 0
const GL_ONE := 1
const GL_SRC_COLOR := 0x0300
const GL_ONE_MINUS_SRC_COLOR := 0x0301
const GL_SRC_ALPHA := 0x0302
const GL_ONE_MINUS_SRC_ALPHA := 0x0303
const GL_DST_ALPHA := 0x0304
const GL_ONE_MINUS_DST_ALPHA := 0x0305
const GL_FRONT := 0x0404
const GL_BACK := 0x0405
const GL_FRONT_AND_BACK := 0x0408
const GL_CULL_FACE := 0x0B44
const GL_LIGHTING := 0x0B50
const GL_COLOR_MATERIAL := 0x0B57
const GL_FOG := 0x0B60
const GL_DEPTH_TEST := 0x0B71
const GL_ALPHA_TEST := 0x0BC0
const GL_BLEND := 0x0BE2
const GL_TEXTURE_2D := 0x0DE1
const GL_NORMALIZE := 0x0BA1
const GL_LIGHT0 := 0x4000
const GL_LIGHT1 := 0x4001
const GL_LIGHT2 := 0x4002
const GL_LIGHT3 := 0x4003
const GL_LIGHT4 := 0x4004
const GL_LIGHT5 := 0x4005
const GL_LIGHT6 := 0x4006
const GL_LIGHT7 := 0x4007
const GL_AMBIENT := 0x1200
const GL_DIFFUSE := 0x1201
const GL_SPECULAR := 0x1202
const GL_POSITION := 0x1203
const GL_SPOT_DIRECTION := 0x1204
const GL_CONSTANT_ATTENUATION := 0x1207
const GL_LINEAR_ATTENUATION := 0x1208
const GL_QUADRATIC_ATTENUATION := 0x1209
const GL_EMISSION := 0x1600
const GL_SHININESS := 0x1601
const GL_AMBIENT_AND_DIFFUSE := 0x1602
const GL_LIGHT_MODEL_AMBIENT := 0x0B53
const GL_FOG_DENSITY := 0x0B62
const GL_FOG_START := 0x0B63
const GL_FOG_END := 0x0B64
const GL_FOG_MODE := 0x0B65
const GL_FOG_COLOR := 0x0B66
const GL_FOG_HINT := 0x0C54
const GL_PERSPECTIVE_CORRECTION_HINT := 0x0C50
const GL_NICEST := 0x1102
const GL_FASTEST := 0x1101
const GL_DONT_CARE := 0x1100
const GL_EXP := 0x0800
const GL_EXP2 := 0x0801
const GL_LINEAR := 0x2601
const GL_SMOOTH := 0x1D01
const GL_FLAT := 0x1D00
const GL_MODELVIEW := 0x1700
const GL_PROJECTION := 0x1701
const GL_COLOR_BUFFER_BIT := 0x4000
const GL_DEPTH_BUFFER_BIT := 0x0100
const GL_LIGHTING_BIT := 0x0040
const GL_ENABLE_BIT := 0x2000
const GL_CURRENT_BIT := 0x0001
const GL_TRUE := 1
const GL_FALSE := 0

# ---------------------------------------------------------------------------
# Static state (as in the Java class)
# ---------------------------------------------------------------------------

## The active Graphics (JOGL's GL object maps to it).
static var gl: Graphics
## Java's Graphics.textBack was a BufferedImage; here it is an Image.
static var textBack: Image

# ---------------------------------------------------------------------------
# Instance state
# ---------------------------------------------------------------------------

var backend: GLBackend
## The GL state the calls change (the modelview, the colours, the texture
## coordinate and normal, the bound texture, the caps it keeps, blending, the
## alpha test, the depth write, the cull mode, the projection, startText's
## state): the
## frame's mode's drawing state (GameMode.draw_state: a floor's or a boss
## area's own), else this object's own; set at the frame's start
## (beginFrame; phase 5's UI part, decision 4).
var state: DrawState
var _own_state := DrawState.new()
## The last value given to setColor(float): the drawing state's grey (0
## once ExitCleanup has released the state at the game's exit: it reads
## every script variable after clearing the ones before it).
var color: float:
	get:
		return state.grey if state != null else 0.0
	set(value):
		state.grey = value

# GL state machine: the modelview's stack (the modelview is the drawing
# state's view; glMatrixMode is gone: every matrix call is the modelview's).
var _mv_stack: Array[Transform3D] = []

# Immediate mode buffers
var _im_mode := -1
var _im_v := PackedVector3Array()
var _im_uv := PackedVector2Array()
var _im_c := PackedColorArray()
var _im_n := PackedVector3Array()


## GameEventListener.init()'s state is a new DrawState's: face culling of the
## back faces, blending, the alpha test LEQUAL 1.
func _init(p_backend: GLBackend = null) -> void:
	backend = p_backend
	gl = self
	state = _own_state
	if textBack == null:
		textBack = GraphicHelp.getImage(1, 0.25, Color.BLACK)


## Called by the main loop at the start of each frame (GameEventListener.display):
## the frame's drawing state (mode_state, the mode's own; null: this
## object's) from the frame start's values; a state other than the last
## frame's takes what that one left first (a mode switch: DrawState.take).
func beginFrame(proj3d: bool, mode_state: DrawState = null) -> void:
	var now := mode_state if mode_state != null else _own_state
	if now != state:
		now.take(state)
	state = now
	_mv_stack.clear()
	_im_mode = -1
	state.begin_frame(proj3d)


func is3D() -> bool:
	return state.proj_3d


func getGL() -> Graphics:
	return self


# ===========================================================================
# Image drawing (2D quads, affected by the modelview matrix and glColor)
# ===========================================================================

func drawi(tc, x: int, yh: int, xw: int, y: int, begin: bool = true) -> void:
	if begin:
		beginQuads()
	glTexCoord2f(tc.left(), tc.bottom())
	glVertex2i(x, yh)
	glTexCoord2f(tc.right(), tc.bottom())
	glVertex2i(xw, yh)
	glTexCoord2f(tc.right(), tc.top())
	glVertex2i(xw, y)
	glTexCoord2f(tc.left(), tc.top())
	glVertex2i(x, y)
	if begin:
		end()


func drawip(tc, x: int, yh: int, xw: int, y: int, a, b = null) -> void:
	# Java overloads: drawip(tc, x, yh, xw, y, percent)
	#                 drawip(tc, x, yh, xw, y, begin, percent)
	var begin := true
	var percent: float
	if b == null:
		percent = a
	else:
		begin = a
		percent = b
	if begin:
		beginQuads()
	glTexCoord2f(tc.left(), tc.bottom())
	glVertex2i(x, yh)
	glTexCoord2f(tc.right() * percent, tc.bottom())
	glVertex2i(xw, yh)
	glTexCoord2f(tc.right() * percent, tc.top())
	glVertex2i(xw, y)
	glTexCoord2f(tc.left(), tc.top())
	glVertex2i(x, y)
	if begin:
		end()


func drawipp(tc, x: int, yh: int, xw: int, y: int, a, b, c = null) -> void:
	# Java overloads: drawipp(tc, x, yh, xw, y, percentLow, percentHigh)
	#                 drawipp(tc, x, yh, xw, y, begin, percentLow, percentHigh)
	var begin := true
	var lo: float
	var hi: float
	if c == null:
		lo = a
		hi = b
	else:
		begin = a
		lo = b
		hi = c
	if begin:
		beginQuads()
	glTexCoord2f(tc.left() + lo, tc.bottom())
	glVertex2i(x, yh)
	glTexCoord2f(tc.right() * hi, tc.bottom())
	glVertex2i(xw, yh)
	glTexCoord2f(tc.right() * hi, tc.top())
	glVertex2i(xw, y)
	glTexCoord2f(tc.left() + lo, tc.top())
	glVertex2i(x, y)
	if begin:
		end()


## Java overloads:
##   drawImage(BufferedImage|String image, x, y)
##   drawImage(BufferedImage|String image, x, y, float scale)
##   drawImage(String name, x, y, int w, int h, float scale, float percent)
##   drawImage(String name, x, y, int w, int h, float scale, float lo, float hi)
## The image may be a path (String), an Image (BufferedImage) or a GameTexture.
func drawImage(image, x, y, a = null, b = null, c = null, d = null, e = null) -> void:
	if image == null:
		return
	var t := _toTexture(image)
	if t == null:
		return
	if c == null:
		var scale: float = 1.0 if a == null else float(a)
		t.draw(self, roundi(x), roundi(y), scale)
	elif e == null:
		t.drawPart(self, int(x), int(y), a, b, c, d)
	else:
		t.drawPartRange(self, int(x), int(y), a, b, c, d, e)


func _toTexture(image) -> GameTexture:
	if image is GameTexture:
		return image
	if image is String or image is StringName:
		return ImageHandler.getTexture(image)
	if image is Image:
		return ImageHandler.getGameTexture(image)
	if image is Texture2D:
		return GameTexture.new("", image)
	push_error("Graphics.drawImage: unsupported image " + str(image))
	return null


## Java: drawCenteredImage(String name, int y) and (String name, int x, int y).
func drawCenteredImage(name: String, a: int, b = null) -> void:
	var t := ImageHandler.getTexture(name)
	if t == null:
		return
	var width := J.round(t.getWidth() / 2.0)
	if b == null:
		var hx: int = Values.ORIGINAL_RESOLUTION[Values.X] / 2
		drawImage(name, hx - width, a)
	else:
		drawImage(name, a - width, b)


## Java: GameTexture[][] get(String[][] names) (renamed: 'get' is reserved).
func get_(names: Array) -> Array:
	var gts: Array = []
	for i in names.size():
		var row: Array = []
		for j in names[0].size():
			row.append(ImageHandler.getTexture(names[i][j]))
		gts.append(row)
	return gts


func getWidth(name: String) -> float:
	var t := ImageHandler.getTexture(name)
	return t.getWidth() if t else 0.0


func getHeight(name: String) -> float:
	var t := ImageHandler.getTexture(name)
	return t.getHeight() if t else 0.0


# ===========================================================================
# Text drawing (JOGL TextRenderer: always screen space, not affected by the
# modelview matrix or glColor; y is the baseline)
# ===========================================================================

func _drawText(s: String, x: float, y: float, col: Color) -> void:
	if s == null or s == "":
		return
	if backend == null:
		return
	var ci := backend.ci_2d(state.blend_dst == GL_ONE, _effAlphaFunc(), state.alpha_ref)
	backend.set_ci_transform(ci, Transform2D.IDENTITY)
	TextState.font().draw_string(ci, Vector2(x, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, TextState.size, col)


func _effAlphaFunc() -> int:
	return state.alpha_func if state.alpha_test else GL_ALWAYS


## Java overloads: drawString(s, x, y) and drawString(s, x, y, alpha).
func drawString(string, x, y, alpha: float = 1.0) -> void:
	if string == null:
		return
	_drawText(str(string), x, y, TextState.color_at(alpha))
	setColor(color)


func drawMultiString(string, x: int, y: int) -> void:
	if string == null:
		return
	_drawText(str(string), x, y, TextState.color_at(state.text_alpha))


## Java overloads: startText(), startText(alpha, color), startText(alpha, color, fontSize).
func startText(alpha = null, c = null, fontSize: int = -1) -> void:
	if alpha == null:
		alpha = -1.0
		c = -1.0
	if not state.text_started:
		TextState.set_size(fontSize)
		TextState.set_color(float(c))
		state.text_started = true
		if alpha <= -1:
			alpha = Game.current_mode.fadeValue
		state.text_alpha = alpha


func finishText() -> void:
	state.text_started = false
	setColor(color)


## Java overloads:
##   drawSingleCenteredText(s, y)
##   drawSingleCenteredText(s, y, int x)
##   drawSingleCenteredText(s, y, float alpha, float c)
##   drawSingleCenteredText(s, y, alpha, c, int center)
##   drawSingleCenteredText(s, y, alpha, c, int fontSize, int center)
func drawSingleCenteredText(string: String, y: int, a = null, b = null, c = null, d = null) -> void:
	var hx: int = Values.ORIGINAL_RESOLUTION[Values.X] / 2
	var alpha := 1.0
	var col := 1.0
	var fontSize := -1
	var center := hx
	if a != null and b == null:
		center = a
	elif a != null:
		alpha = a
		col = b
		if d != null:
			fontSize = c
			center = d
		elif c != null:
			center = c
	TextState.set_size(fontSize)
	startText(alpha, col)
	drawMultiCenteredText(string, y, center)
	finishText()


func drawMultiCenteredText(string: String, y: int, x = null) -> void:
	if x == null:
		x = Values.ORIGINAL_RESOLUTION[Values.X] / 2
	var nx := TextState.align_center(string, x)
	drawMultiString(string, nx, y)


## Java overloads: drawWithShadow(String|int, x, y[, Color]).
func drawWithShadow(string, x: int, y: int, c = null) -> void:
	if c == null:
		c = JColor.white
	var s := str(string)
	TextState.set_color(JColor.black)
	drawString(s, x + 1, y + 1)
	TextState.set_color(c)
	drawString(s, x, y)


## Java overloads: setTextColorAndApply(Vector3f) and (float i, float alpha).
func setTextColorAndApply(a, alpha: float = 1.0) -> void:
	TextState.set_color(a)
	state.text_alpha = alpha


## Bridge (phase 5's UI part): TextState.set_size, for the 2D twins' g calls.
static func setFontSize(size: int, bold = null) -> void:
	TextState.set_size(size, bold)


## Bridge (phase 5's UI part): TextState.size, for the 2D twins' g calls.
func getFontSize() -> int:
	return TextState.size


# ===========================================================================
# Color / fading
# ===========================================================================

func fade(fv: float) -> void:
	if Fade.mode == Fade.TO_WHITE:
		fv = 1 - fv
	if fv < 1:
		glColor3f(fv, fv, fv)


func dim(alpha: float) -> void:
	glColor4f(1, 1, 1, alpha)


func fadeOldSchool(fadeindex: float) -> void:
	fadeindex = 0.0 if fadeindex <= 0 else fadeindex
	if fadeindex < 1:
		glColor4f(Fade.colour.r, Fade.colour.g, Fade.colour.b, 1 - fadeindex)
		match Fade.mode:
			Fade.TO_WHITE:
				drawImage(Fade.white_image(), 0, 0, 8)
			Fade.TO_BLACK:
				drawImage(Fade.black_image(), 0, 0, 8)
			Fade.TO_IMAGE:
				drawImage(Fade.image_name, 0, 0, 1)


## Bridge (phase 3 step B, docs/ARCHITECTURE.md section 12): fadeOldSchool
## without the drawing, on the drawing state (DrawState.show_fade): the Fade
## node on the layer (UiOrder.TRANSITION, or UiOrder.UI for a dim that UI
## nodes are drawn over in the same frame: a store's confirm box and its
## list, phase 4.2, section 14) shows the quad.
func show_fade(fadeindex: float, layer: int = UiOrder.TRANSITION) -> void:
	state.show_fade(fadeindex, layer)


func setImageColor(r: float, g: float, b: float, a: float) -> void:
	glColor4f(r, g, b, a)


## The fade's colour (Fade.colour), and the current colour.
func setFadeColor(r: float, g: float, b: float, a: float) -> void:
	glColor4f(r, g, b, a)
	Fade.colour = Color(r, g, b, a)


## Java overloads: setColor(float i) [all four components = i],
## setColor(r, g, b), setColor(r, g, b, a), setColor(Vector3f[, a]).
func setColor(a, g = null, b = null, alpha = null) -> void:
	if a is Object and a != null:
		glColor4f(a.x, a.y, a.z, 1.0 if g == null else float(g))
	elif a is Vector3:
		glColor4f(a.x, a.y, a.z, 1.0 if g == null else float(g))
	elif g == null:
		var i := float(a)
		glColor4f(i, i, i, i)
		color = i
	elif alpha == null:
		glColor3f(a, g, b)
	else:
		glColor4f(a, g, b, alpha)


# ===========================================================================
# Matrix helpers / state helpers of the Java class
# ===========================================================================

func scale(zoom: float) -> void:
	glScalef(zoom, zoom, 1)


## Java overloads: translate(x, y, z) and translate(Vector3f).
func translate(x, y = null, z = null) -> void:
	if y == null:
		glTranslatef(x.x, x.y, x.z)
	else:
		glTranslatef(x, y, z)


func loadIdentity() -> void:
	glLoadIdentity()


func setBlendFunc(glMode: int) -> void:
	glBlendFunc(GL_SRC_ALPHA, glMode)


func beginQuads() -> void:
	glBegin(GL_QUADS)


func end() -> void:
	glEnd()


func push() -> void:
	glPushMatrix()


func pop() -> void:
	glPopMatrix()


func setAlphaFunc(f: float) -> void:
	glAlphaFunc(GL_GREATER, f)


## Bridge (phase 1 step B, docs/ARCHITECTURE.md): the alpha test 2D drawing
## uses now, as a threshold for scene nodes that stand in for legacy drawing
## (VillageScene): fragments whose alpha is not above it are dropped; -1 when
## every fragment passes.
func alpha_threshold() -> float:
	var fn := _effAlphaFunc()
	if LegacyMaterials.alpha_passes_all(fn, state.alpha_ref):
		return -1.0
	match fn:
		GL_GREATER:
			return state.alpha_ref
		GL_GEQUAL:
			return state.alpha_ref - 0.5 / 255.0
	push_warning("Graphics.alpha_threshold: alpha function 0x%x has no threshold" % fn)
	return -1.0


func checkError() -> void:
	pass


## Java: copyFrame(GL) took a screenshot of the front buffer.
func copyFrame(p_gl = null) -> Image:
	if backend == null:
		return null
	var tex := backend.host.get_viewport().get_texture()
	if tex == null:
		return null
	return tex.get_image()


# ===========================================================================
# OpenGL emulation
# ===========================================================================

func glEnable(cap: int) -> void:
	_setCap(cap, true)


func _setCap(cap: int, on: bool) -> void:
	match cap:
		GL_TEXTURE_2D:
			state.texture_on = on
		GL_BLEND:
			state.blend = on
		GL_ALPHA_TEST:
			state.alpha_test = on
		GL_DEPTH_TEST:
			state.depth_test = on
		GL_CULL_FACE:
			state.cull_face = on
		GL_LIGHTING:
			state.lit = on
		GL_FOG:
			state.fog = on


func glBlendFunc(src: int, dst: int) -> void:
	state.blend_dst = dst


func glAlphaFunc(fn: int, ref: float) -> void:
	state.alpha_func = fn
	state.alpha_ref = ref


# --- Colors, texture coordinates, normals ---

func glColor3f(r: float, g: float, b: float) -> void:
	state.color = Color(r, g, b, 1.0)


func glColor4f(r: float, g: float, b: float, a: float) -> void:
	state.color = Color(r, g, b, a)


func getCurrentColor() -> Color:
	return state.color


func glTexCoord2f(u: float, v: float) -> void:
	state.uv = Vector2(u, v)


func glNormal3f(x: float, y: float, z: float) -> void:
	state.normal = Vector3(x, y, z)


# --- Matrices ---

func glLoadIdentity() -> void:
	state.view = Transform3D.IDENTITY


func glPushMatrix() -> void:
	_mv_stack.append(state.view)


func glPopMatrix() -> void:
	if _mv_stack.is_empty():
		push_warning("glPopMatrix: stack underflow")
	else:
		state.view = _mv_stack.pop_back()


func glTranslatef(x: float, y: float, z: float) -> void:
	state.view = state.view * Transform3D(Basis.IDENTITY, Vector3(x, y, z))


func glScalef(x: float, y: float, z: float) -> void:
	state.view = state.view * Transform3D(Basis.from_scale(Vector3(x, y, z)), Vector3.ZERO)


# --- Immediate mode ---

func glBegin(mode: int) -> void:
	_im_mode = mode
	_im_v.clear()
	_im_uv.clear()
	_im_c.clear()
	_im_n.clear()


func glVertex3f(x: float, y: float, z: float) -> void:
	_im_v.append(Vector3(x, y, z))
	_im_uv.append(state.uv)
	_im_c.append(state.color)
	_im_n.append(state.normal)


func glVertex2i(x: int, y: int) -> void:
	glVertex3f(x, y, 0.0)


func glEnd() -> void:
	var mode := _im_mode
	_im_mode = -1
	if _im_v.is_empty():
		return
	var idx := _triangulate(mode, _im_v.size())
	if idx.is_empty():
		return
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var c := PackedColorArray()
	var n := PackedVector3Array()
	v.resize(idx.size())
	uv.resize(idx.size())
	c.resize(idx.size())
	n.resize(idx.size())
	for k in idx.size():
		var i: int = idx[k]
		v[k] = _im_v[i]
		uv[k] = _im_uv[i]
		c[k] = _im_c[i]
		n[k] = _im_n[i]
	_emitTriangles(v, uv, c, n)


static func _triangulate(mode: int, count: int) -> PackedInt32Array:
	var idx := PackedInt32Array()
	match mode:
		GL_QUADS:
			var q := 0
			while q + 3 < count:
				idx.append_array([q, q + 1, q + 2, q, q + 2, q + 3])
				q += 4
		GL_TRIANGLES:
			for i in count - count % 3:
				idx.append(i)
		GL_TRIANGLE_STRIP, GL_QUAD_STRIP:
			for i in range(2, count):
				if i % 2 == 0:
					idx.append_array([i - 2, i - 1, i])
				else:
					idx.append_array([i - 1, i - 2, i])
		GL_TRIANGLE_FAN, GL_POLYGON:
			for i in range(2, count):
				idx.append_array([0, i - 1, i])
	return idx


## Current texture used by glBegin/glEnd primitives.
func bindTexture(t: GameTexture) -> void:
	state.texture = t


func _texForDraw() -> Texture2D:
	if not state.texture_on or state.texture == null:
		return null
	return state.texture.getGodotTexture()


func _emitTriangles(v: PackedVector3Array, uv: PackedVector2Array, c: PackedColorArray,
		n: PackedVector3Array) -> void:
	if backend == null:
		return
	if state.proj_3d:
		var m := _material3D()
		var ev := PackedVector3Array()
		ev.resize(v.size())
		var en := PackedVector3Array()
		en.resize(n.size())
		for i in v.size():
			ev[i] = state.view * v[i]
			en[i] = state.view.basis * n[i]
		backend.vp_3d().add_triangles(m, ev, uv, c, en)
	else:
		_emit2D(v, uv, c)


func _emit2D(v: PackedVector3Array, uv: PackedVector2Array, c: PackedColorArray) -> void:
	var cull: bool = state.cull_face
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	var count := v.size() - v.size() % 3
	for t in range(0, count, 3):
		var a := state.view * v[t]
		var b := state.view * v[t + 1]
		var d := state.view * v[t + 2]
		if cull and state.cull_mode != GL_FRONT_AND_BACK:
			# Screen space is y down, so GL's counter clockwise front faces
			# have a negative cross product here.
			var cross := (b.x - a.x) * (d.y - a.y) - (b.y - a.y) * (d.x - a.x)
			var front := cross < 0.0
			if (state.cull_mode == GL_BACK and not front) or (state.cull_mode == GL_FRONT and front):
				continue
		elif cull:
			continue
		pts.append(Vector2(a.x, a.y))
		pts.append(Vector2(b.x, b.y))
		pts.append(Vector2(d.x, d.y))
		cols.append(c[t])
		cols.append(c[t + 1])
		cols.append(c[t + 2])
		uvs.append(uv[t])
		uvs.append(uv[t + 1])
		uvs.append(uv[t + 2])
	if pts.is_empty():
		return
	var ci := backend.ci_2d(state.blend_dst == GL_ONE, _effAlphaFunc(), state.alpha_ref)
	backend.set_ci_transform(ci, Transform2D.IDENTITY)
	var tex := _texForDraw()
	var indices := PackedInt32Array()
	indices.resize(pts.size())
	for i in pts.size():
		indices[i] = i
	RenderingServer.canvas_item_add_triangle_array(ci, indices, pts, cols, uvs,
		PackedInt32Array(), PackedFloat32Array(), tex.get_rid() if tex else RID())


func _material3D() -> ShaderMaterial:
	return backend.material_3d(render_state_3d())


## The render state the next 3D primitive is drawn with
## (LegacyMaterials.material_3d's key: the bound texture, blending, depth
## test and write, face culling (0 none, 1 back, 2 front faces), lighting,
## fog, the alpha test).
func render_state_3d() -> Dictionary:
	var tex := _texForDraw()
	var cull := 0
	if state.cull_face:
		cull = 2 if state.cull_mode == GL_FRONT else 1
	return {
		"tex_id": tex.get_instance_id() if tex else 0,
		"texture": tex,
		"use_tex": tex != null,
		"additive": state.blend_dst == GL_ONE,
		"opaque": not state.blend,
		"depth_test": state.depth_test,
		"depth_write": state.depth_write,
		"cull": cull,
		"lit": state.lit,
		"fog": state.fog,
		"alpha_func": _effAlphaFunc(),
		"alpha_ref": state.alpha_ref,
	}


## Bridge (phase 3 step B): the material 2D drawing would be drawn with now
## (the blending and the alpha test; null: the canvas default), for a node of
## UiOrder.
func canvas_material() -> Material:
	if backend == null:
		return null
	return backend.canvas_material(state.blend_dst == GL_ONE, _effAlphaFunc(), state.alpha_ref)


## Bridge (phase 3 step B): drawImage's state changes without the drawing:
## binds the image's texture and leaves the texture coordinate of the quad's
## last vertex (GameTexture.drawPart's). Returns the texture, or null when
## drawImage would draw nothing.
func skip_image(image) -> GameTexture:
	if image == null:
		return null
	var t := _toTexture(image)
	if t == null:
		return null
	t.bind(self)
	var tc := t.getImageTexCoords()
	glTexCoord2f(tc.left(), tc.top())
	return t


## Bridge (phase 4.2 step B, docs/ARCHITECTURE.md section 14): drawImage(image,
## x, y[, scale]) without the drawing (skip_image's bind and texture
## coordinate), for a node that draws the image where it would have been
## drawn under the identity modelview. Returns [texture, rect (the quad
## drawImage draws: its position rounded, its far corner truncated to whole
## pixels, GameTexture.drawPart), tint (the current colour)], or [] when
## drawImage would draw nothing.
func place_image(image, x, y, scale: float = 1.0) -> Array:
	var tint := state.color
	var t := skip_image(image)
	if t == null:
		return []
	var px := roundi(x)
	var py := roundi(y)
	return [t.getGodotTexture(), Rect2i(px, py, int(px + t.getWidth() * scale) - px,
			int(py + t.getHeight() * scale) - py), tint]


## Bridge (phase 4.2 step B, the stores, docs/ARCHITECTURE.md section 14):
## drawImage(image, x, y, w, h, scale, percent) and drawImage(image, x, y, w,
## h, scale, low, high) without the drawing (the bind and the texture
## coordinate of the quad's last vertex), for a node that draws that part of
## the image where it would have been drawn (LevelBar). Returns [texture, rect
## (the quad GameTexture.drawPart or drawPartRange draws: its corners
## truncated to whole pixels), uv (the quad's texture coordinates, [u left, u
## right, v top, v bottom]: u from 0 to percent or from low to high), tint
## (the current colour)], or [] when drawImage would draw nothing.
func place_image_part(image, x, y, w, h, scale: float, low: float, high = null) -> Array:
	var tint := state.color
	var t := skip_image(image)
	if t == null:
		return []
	var tc := t.getImageTexCoords()
	var px := int(x)
	var py := int(y)
	var nyh := int(py + h * scale)
	var nx: int
	var xw: int
	var u0: float
	var u1: float
	if high == null:
		nx = px
		xw = int(px + w * scale * low)
		u0 = tc.left()
		u1 = tc.right() * low
	else:
		nx = int(px + w * scale * low)
		xw = int(px + w * scale * float(high))
		u0 = tc.left() + low
		u1 = tc.right() * float(high)
		glTexCoord2f(u0, tc.top())
	return [t.getGodotTexture(), Rect2i(nx, py, xw - nx, nyh - py),
			[u0, u1, tc.top(), tc.bottom()], tint]


## Bridge (phase 4.2 step B): drawCenteredImage(name, x, y) without the
## drawing (place_image of the image centred on x).
func place_centered_image(name: String, x: int, y: int) -> Array:
	var t := ImageHandler.getTexture(name)
	if t == null:
		return []
	return place_image(name, x - J.round(t.getWidth() / 2.0), y)


## Bridge (phase 3 step B): drawMultiString's alpha (startText's), for the
## text colour (TextState.color_at).
func text_alpha() -> float:
	return state.text_alpha


## Bridge (phase 3 step B): the modelview as the 2D transform it applies to
## 2D drawing (a cutscene's zoom), for a node that draws under it.
func modelview_2d() -> Transform2D:
	return Transform2D(Vector2(state.view.basis.x.x, state.view.basis.x.y), Vector2(state.view.basis.y.x, state.view.basis.y.y),
			Vector2(state.view.origin.x, state.view.origin.y))


## Bridge (phase 3 step B): the screen positions of 2D vertices, transformed
## by the modelview as _emit2D transforms them, for a node that draws a
## legacy quad to the bit under a cutscene's zoom (EmotionBubble).
func screen_points(points: PackedVector2Array) -> PackedVector2Array:
	var screen := PackedVector2Array()
	for p in points:
		var a := state.view * Vector3(p.x, p.y, 0.0)
		screen.append(Vector2(a.x, a.y))
	return screen


## Bridge (phase 4.2 step B, docs/ARCHITECTURE.md section 14): drawWithShadow
## without the drawing: the same text colours and drawString's
## setColor(color) after each line. Returns the colours of its two lines,
## [the shadow's, the line's] (the ShadowText node).
func place_with_shadow(c = null) -> Array[Color]:
	if c == null:
		c = JColor.white
	TextState.set_color(JColor.black)
	var shadow := TextState.color_at(1.0)
	setColor(color)
	TextState.set_color(c)
	var line := TextState.color_at(1.0)
	setColor(color)
	return [shadow, line]
