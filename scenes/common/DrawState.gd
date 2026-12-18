class_name DrawState
extends RefCounted
## The render state a mode's drawing carries from part to part and from
## frame to frame (phase 5: the battle part, docs/ARCHITECTURE.md section 15;
## the dungeon part, section 10; the UI part, section 12). The parts (the
## legacy twins) set their nodes' state from their own values: the transform
## (from the identity, or the row's or the card's: moved, turned, scaled),
## the texture, the colour. What one part leaves for the next, as the GL
## state did, is this object's: the colour and texture coordinate a quad
## without its own takes, the bound texture, the alpha test (the enemy's
## GREATER .1 and 0, the weapon's .5, the effects' blending's LEQUAL 1 and
## GEQUAL .01), the blending, the depth write an effect turns off, the
## lighting and fog, startText's state.
##
## A floor and a boss area have their own (GameMode.draw_state): their 3D, a
## battle's (BattleManager.init_draw, draw_with), their 2D (the mission, the
## dialog and the card's info, a door's tutorial, the battle's top layer)
## draw in it. Every other mode draws in Graphics' own, and so does what is
## still drawn through g (a riddle over a floor, the overlays): g's state is
## the frame's mode's (Graphics.beginFrame). A mode's state lives from frame
## to frame; each frame starts from the frame start's values (begin_frame)
## and what its own last frame left (decision 4); at a mode switch it takes
## what the state drawn in before left (take: the legacy GL state was the
## game's, and a switch's first frame shows it). The text and fade states
## every mode shares are TextState's and Fade's.

## The modelview the frame's battle drawing starts with (the starter's:
## initDraw's quads are drawn under it).
var view := Transform3D.IDENTITY
## Whether the frame's drawing is in the 3D projection (no 3D node in 2D).
var proj_3d := true
var color := Color(1, 1, 1, 1)
## The last value given to the grey colour (Graphics.color: setColor(float);
## finishText and the shadow texts set it again).
var grey := 0.0
var uv := Vector2.ZERO
var normal := Vector3(0, 0, 1)
## The bound texture (GameTexture), and whether texturing is on.
var texture: GameTexture = null
var texture_on := true
var blend := true
var blend_dst := 0x0303 # GL_ONE_MINUS_SRC_ALPHA; GL_ONE (1) is additive
var alpha_test := true
var alpha_func := LegacyMaterials.LEQUAL
var alpha_ref := 1.0
var depth_test := true
var depth_write := true
var cull_face := true
var cull_mode := 0x0405 # GL_BACK
var lit := false
var fog := false
var text_started := false
var text_alpha := 1.0
## The battle's own: its interface is drawn without the depth test, so that
## a wall at its plane does not hide it (COTZ-011).
var ignore_depth := false


## The frame starts (GameEventListener.display: Graphics.beginFrame): the
## identity modelview, the frame's projection, texturing on.
func begin_frame(to_3d: bool) -> void:
	view = Transform3D.IDENTITY
	set_projection(to_3d)
	texture_on = true


## A mode switch: this state takes what the state drawn in before it left (the
## legacy GL state was the game's, not a mode's: a mode's first frame after
## another's starts from what that one left; Graphics.beginFrame).
func take(other: DrawState) -> void:
	view = other.view
	proj_3d = other.proj_3d
	color = other.color
	grey = other.grey
	uv = other.uv
	normal = other.normal
	texture = other.texture
	texture_on = other.texture_on
	blend = other.blend
	blend_dst = other.blend_dst
	alpha_test = other.alpha_test
	alpha_func = other.alpha_func
	alpha_ref = other.alpha_ref
	depth_test = other.depth_test
	depth_write = other.depth_write
	cull_face = other.cull_face
	cull_mode = other.cull_mode
	lit = other.lit
	fog = other.fog
	text_started = other.text_started
	text_alpha = other.text_alpha
	ignore_depth = other.ignore_depth


## The projection (Java's GameEventListener.setRenderModeNow): in 3D the
## depth test and write on; in 2D both off, and no lighting.
func set_projection(to_3d: bool) -> void:
	proj_3d = to_3d
	depth_write = to_3d
	depth_test = to_3d
	if not to_3d:
		lit = false


# --- Transforms (the legacy matrix calls' arithmetic, in their order) ---

## t moved by (x, y, z) in its own frame (glTranslatef).
static func moved(t: Transform3D, x: float, y: float, z: float) -> Transform3D:
	return t * Transform3D(Basis.IDENTITY, Vector3(x, y, z))


## t turned by angle degrees about the axis (x, y, z) (glRotatef).
static func turned(t: Transform3D, angle: float, x: float, y: float, z: float) -> Transform3D:
	var axis := Vector3(x, y, z)
	if axis.length_squared() == 0.0:
		return t
	return t * Transform3D(Basis(axis.normalized(), deg_to_rad(angle)), Vector3.ZERO)


## t scaled by zoom in x and y (Graphics.scale: glScalef(zoom, zoom, 1)).
static func scaled(t: Transform3D, zoom: float) -> Transform3D:
	return t * Transform3D(Basis.from_scale(Vector3(zoom, zoom, 1)), Vector3.ZERO)


## The identity moved to (x, y, z) (loadIdentity and a translation).
static func at(x: float, y: float, z: float) -> Transform3D:
	return moved(Transform3D.IDENTITY, x, y, z)


# --- Colour, blending, the alpha test ---

## The grey colour i, its alpha i too (setColor(float)).
func set_grey(i: float) -> void:
	color = Color(i, i, i, i)
	grey = i


## The alpha test GREATER ref (setAlphaFunc).
func set_alpha_greater(ref: float) -> void:
	alpha_func = LegacyMaterials.GREATER
	alpha_ref = ref


## An effect's blending starts (beginBlend): the alpha test LEQUAL 1, and
## with disable_depth no depth test and no depth write.
func begin_blend(disable_depth: bool) -> void:
	blend = true
	alpha_func = LegacyMaterials.LEQUAL
	alpha_ref = 1.0
	if disable_depth:
		depth_test = false
		depth_write = false


## An effect's blending ends (endBlend): the depth test on, alpha blending,
## the alpha test GEQUAL .01; the depth write stays as it was.
func end_blend() -> void:
	depth_test = true
	blend_dst = 0x0303
	alpha_func = LegacyMaterials.GEQUAL
	alpha_ref = 0.01


## Additive blending, or alpha blending (setBlendFunc(GL_ONE) or
## (GL_ONE_MINUS_SRC_ALPHA)).
func set_additive(add: bool) -> void:
	blend_dst = 1 if add else 0x0303


func _alpha_func_now() -> int:
	return alpha_func if alpha_test else LegacyMaterials.ALWAYS


## What glPushAttrib saves (the caps, the colour, blending, the alpha test,
## the depth write), for restore_attrib (glPopAttrib).
func saved_attrib() -> Dictionary:
	return {"texture_on": texture_on, "blend": blend, "alpha_test": alpha_test,
		"depth_test": depth_test, "cull_face": cull_face, "lit": lit, "fog": fog, "color": color,
		"blend_dst": blend_dst, "alpha_func": alpha_func, "alpha_ref": alpha_ref,
		"depth_write": depth_write}


func restore_attrib(saved: Dictionary) -> void:
	for key: String in saved:
		set(key, saved[key])


## The material of a 3D node drawn now (as the legacy 3D drawing's:
## LegacyMaterials.material_3d of render_state).
func material() -> ShaderMaterial:
	var tex: Texture2D = texture.getGodotTexture() if texture_on and texture != null else null
	var cull := 0
	if cull_face:
		cull = 2 if cull_mode == 0x0404 else 1
	return LegacyMaterials.material_3d({"tex_id": tex.get_instance_id() if tex else 0,
		"texture": tex, "use_tex": tex != null, "additive": blend_dst == 1, "opaque": not blend,
		"depth_test": depth_test and not ignore_depth, "depth_write": depth_write, "cull": cull,
		"lit": lit, "fog": fog, "alpha_func": _alpha_func_now(), "alpha_ref": alpha_ref})


## The material of a 2D node drawn now (Graphics.canvas_material's).
func canvas_material() -> Material:
	return LegacyMaterials.canvas_material(blend_dst == 1, _alpha_func_now(), alpha_ref)


## The state of an EffectParticles3D drawn now (the legacy render state's
## dictionary: EffectParticles3D.show_state's "render").
func render_state() -> Dictionary:
	var tex: Texture2D = texture.getGodotTexture() if texture_on and texture != null else null
	var cull := 0
	if cull_face:
		cull = 2 if cull_mode == 0x0404 else 1
	return {"tex_id": tex.get_instance_id() if tex else 0, "texture": tex, "use_tex": tex != null,
		"additive": blend_dst == 1, "opaque": not blend, "depth_test": depth_test and not ignore_depth,
		"depth_write": depth_write, "cull": cull, "lit": lit, "fog": fog,
		"alpha_func": _alpha_func_now(), "alpha_ref": alpha_ref}


# --- Quads (a PanelQuad's batch: BattleLayers.show_quad) ---

## A quad of four points under mv as its batch holds it: {"mat": the material
## (material()), "v": the corners in eye space, "uv", "c": their colours (the
## current colour where none are given), "n": the normal in eye space}. The
## last corner's texture coordinate (and colour, when colours are given)
## stays current, as after the legacy drawing.
func quad(mv: Transform3D, points: PackedVector3Array, uvs: PackedVector2Array,
		colors := PackedColorArray()) -> Dictionary:
	if colors.is_empty():
		colors.resize(points.size())
		colors.fill(color)
	else:
		color = colors[colors.size() - 1]
	uv = uvs[uvs.size() - 1]
	var normals := PackedVector3Array()
	normals.resize(points.size())
	normals.fill(mv.basis * normal)
	var ev := PackedVector3Array()
	ev.resize(points.size())
	for i in points.size():
		ev[i] = mv * points[i]
	return {"mat": material(), "v": ev, "uv": uvs, "c": colors, "n": normals}


## The texture's quad at a coordinate list ([[x0, x1], [y0, y1], [z0, z1]]),
## the texture bound (the legacy draw3D).
func tex_quad(mv: Transform3D, tex: GameTexture, coords: Array) -> Dictionary:
	texture = tex
	return coords_quad(mv, tex.getImageTexCoords(), coords)


## The quad at a coordinate list with the texture coordinates tc, the bound
## texture drawn (draw3D(g, texCoords, coordList)).
func coords_quad(mv: Transform3D, tc, coords: Array) -> Dictionary:
	var x: Array = coords[0]
	var y: Array = coords[1]
	var z: Array = coords[2]
	return quad(mv, PackedVector3Array([Vector3(x[0], y[0], z[0]), Vector3(x[1], y[0], z[0]),
			Vector3(x[1], y[1], z[1]), Vector3(x[0], y[1], z[1])]),
			PackedVector2Array([Vector2(tc.left(), tc.bottom()), Vector2(tc.right(), tc.bottom()),
				Vector2(tc.right(), tc.top()), Vector2(tc.left(), tc.top())]))


## The texture's quad in the backside's order (draw3DBackside: the reverse
## winding; the material's face culling decides which side shows).
func backside_quad(mv: Transform3D, tex: GameTexture, coords: Array) -> Dictionary:
	texture = tex
	var tc := tex.getImageTexCoords()
	var x: Array = coords[0]
	var y: Array = coords[1]
	var z: Array = coords[2]
	return quad(mv, PackedVector3Array([Vector3(x[0], y[1], z[1]), Vector3(x[1], y[1], z[1]),
			Vector3(x[1], y[0], z[0]), Vector3(x[0], y[0], z[0])]),
			PackedVector2Array([Vector2(tc.right(), tc.top()), Vector2(tc.left(), tc.top()),
				Vector2(tc.left(), tc.bottom()), Vector2(tc.right(), tc.bottom())]))


## The texture's quad to the percent of the width (draw3DPart).
func part_quad(mv: Transform3D, tex: GameTexture, coords: Array, percent: float,
		width: float) -> Dictionary:
	texture = tex
	var tc := tex.getImageTexCoords()
	var x: Array = coords[0]
	var y: Array = coords[1]
	var z: Array = coords[2]
	var xs: float = x[0] + width * percent
	return quad(mv, PackedVector3Array([Vector3(x[0], y[0], z[0]), Vector3(xs, y[0], z[0]),
			Vector3(xs, y[1], z[1]), Vector3(x[0], y[1], z[1])]),
			PackedVector2Array([Vector2(tc.left(), tc.bottom()), Vector2(tc.right() * percent, tc.bottom()),
				Vector2(tc.right() * percent, tc.top()), Vector2(tc.left(), tc.top())]))


## A particle's quad centred at pos (drawCenteredCurrent2D: width the half
## size, or width and height the whole).
func centered_quad(mv: Transform3D, pos, width: float, height = null) -> Dictionary:
	var hw: float
	var hh: float
	if height == null:
		hw = width
		hh = width
	else:
		hw = width * 0.5
		hh = float(height) * 0.5
	return quad(mv, PackedVector3Array([Vector3(pos.x - hw, pos.y - hh, pos.z),
			Vector3(pos.x + hw, pos.y - hh, pos.z), Vector3(pos.x + hw, pos.y + hh, pos.z),
			Vector3(pos.x - hw, pos.y + hh, pos.z)]),
			PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]))


## drawGradient's quad (its own, untextured: the top corners in c at
## top_alpha, the bottom ones at bottom_alpha; the colour stays the bottom's).
## With pop_push it is drawn at the interface's plane (the identity moved to
## z -2) and the colour is set back to white.
func gradient(mv: Transform3D, c, top_alpha: float, bottom_alpha: float, x_right: float,
		x_left: float, y_bottom: float, y_top: float, pop_push: bool) -> Dictionary:
	if pop_push:
		mv = at(0, 0, BattleValues.STANDARD_Z_DEPTH)
	texture_on = false
	var top := Color(c.x, c.y, c.z, top_alpha)
	var bottom := Color(c.x, c.y, c.z, bottom_alpha)
	var q := quad(mv, PackedVector3Array([Vector3(x_right, y_top, 0), Vector3(x_left, y_top, 0),
			Vector3(x_left, y_bottom, 0), Vector3(x_right, y_bottom, 0)]),
			PackedVector2Array([uv, uv, uv, uv]), PackedColorArray([top, top, bottom, bottom]))
	texture_on = true
	if pop_push:
		color = Color(1, 1, 1, 1)
	return q


# --- Images (2D) ---

## drawImage's state changes without the drawing: the image's texture bound,
## the texture coordinate of its quad's last corner. The texture, or null
## when drawImage would draw nothing.
func skip_image(image) -> GameTexture:
	if image == null:
		return null
	var t: GameTexture = null
	if image is GameTexture:
		t = image
	elif image is String or image is StringName:
		t = ImageHandler.getTexture(image)
	elif image is Image:
		t = ImageHandler.getGameTexture(image)
	elif image is Texture2D:
		t = GameTexture.new("", image)
	if t == null:
		return null
	texture = t
	var tc := t.getImageTexCoords()
	uv = Vector2(tc.left(), tc.top())
	return t


## drawImage(image, x, y[, scale]) placed (Graphics.place_image): [texture,
## rect, tint], or [].
func place_image(image, x, y, scale: float = 1.0) -> Array:
	var tint := color
	var t := skip_image(image)
	if t == null:
		return []
	var px := roundi(x)
	var py := roundi(y)
	return [t.getGodotTexture(), Rect2i(px, py, int(px + t.getWidth() * scale) - px,
			int(py + t.getHeight() * scale) - py), tint]


## drawImage(image, x, y, w, h, scale, low[, high]) placed
## (Graphics.place_image_part): [texture, rect, uv, tint], or [].
func place_image_part(image, x, y, w, h, scale: float, low: float, high = null) -> Array:
	var tint := color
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
		uv = Vector2(u0, tc.top())
	return [t.getGodotTexture(), Rect2i(nx, py, xw - nx, nyh - py),
			[u0, u1, tc.top(), tc.bottom()], tint]


## fadeOldSchool(fadeindex) without the drawing: the colour (Fade.colour at
## the alpha 1 - fadeindex), the fade image's bind, and the layer's next Fade
## node (UiOrder.show) shows the quad: a colour (the fade image's black or
## white times the colour) or the image of Fade.set_image. A dim that UI
## nodes are drawn over in the same frame (a store's confirm box and its
## list, a riddle's) is a Fade node on the UI layer.
func show_fade(fadeindex: float, layer: int = UiOrder.TRANSITION) -> void:
	_show_fade_on(fadeindex, func() -> CanvasItem: return UiOrder.show(Fade.VIEW, layer))


## show_fade in a battle's top layer: its next Fade node (BattleLayers.show_top)
## shows the quad (a dim the result and spoils screens are drawn over).
func show_top_fade(fadeindex: float) -> void:
	_show_fade_on(fadeindex, func() -> CanvasItem: return BattleLayers.show_top(Fade.VIEW))


func _show_fade_on(fadeindex: float, node: Callable) -> void:
	fadeindex = maxf(fadeindex, 0.0)
	if fadeindex >= 1:
		return
	color = Color(Fade.colour.r, Fade.colour.g, Fade.colour.b, 1 - fadeindex)
	var image = Fade.image_now()
	if image == null:
		return
	var t := skip_image(image)
	if t == null:
		return
	var fade: Fade = node.call()
	if fade == null:
		return
	if Fade.mode == Fade.TO_IMAGE:
		fade.show_image(t.getGodotTexture(), color, canvas_material())
	else:
		var white := 1.0 if Fade.mode == Fade.TO_WHITE else 0.0
		fade.show_colour(Color(color.r * white, color.g * white, color.b * white, color.a),
				canvas_material())


# --- Texts (TextState's size and colour; startText's alpha is this state's) ---

## startText(alpha, c, size): once until finishText, the size, the text
## colour c (grey) and the alpha (-1: the current mode's fade value).
func start_text(alpha: float = -1.0, c: float = -1.0, size: int = -1) -> void:
	if not text_started:
		TextState.set_size(size)
		TextState.set_color(c)
		text_started = true
		if alpha <= -1:
			alpha = Game.current_mode.fadeValue
		text_alpha = alpha


## finishText: the grey colour set again.
func finish_text() -> void:
	text_started = false
	set_grey(grey)


## setTextColorAndApply(i, alpha).
func set_text_color_alpha(c, alpha: float = 1.0) -> void:
	TextState.set_color(c)
	text_alpha = alpha


## drawMultiString(string, x, y) placed: the MenuText entry appended to lines
## ([text, position (the baseline's start), font size, colour, bold,
## alignment]); nothing for a null or empty string.
func place_multi_string(lines: Array, string, x: int, y: int) -> void:
	if string == null or str(string) == "":
		return
	lines.append([str(string), Vector2i(x, y), TextState.size,
			TextState.color_at(text_alpha), TextState.bold(), HORIZONTAL_ALIGNMENT_LEFT])


## drawMultiCenteredText(string, y, x) placed.
func place_multi_centered_text(lines: Array, string: String, y: int, x = null) -> void:
	if x == null:
		x = Values.ORIGINAL_RESOLUTION[Values.X] / 2
	place_multi_string(lines, string, TextState.align_center(string, x), y)


## drawWithShadow's colours (Graphics.place_with_shadow): [the shadow's, the
## line's]; the grey colour set again after each line.
func place_with_shadow(c = null) -> Array[Color]:
	if c == null:
		c = JColor.white
	TextState.set_color(JColor.black)
	var shadow := TextState.color_at(1.0)
	set_grey(grey)
	TextState.set_color(c)
	var line := TextState.color_at(1.0)
	set_grey(grey)
	return [shadow, line]


## drawValueWithShadow's colours: the value in c when it is above 0, else in
## white.
func place_value_with_shadow(value: int, c: Color) -> Array[Color]:
	TextState.set_color(JColor.black)
	var shadow := TextState.color_at(1.0)
	set_grey(grey)
	if value > 0:
		TextState.set_color(c)
	else:
		TextState.set_color(JColor.white)
	var line := TextState.color_at(1.0)
	set_grey(grey)
	return [shadow, line]
