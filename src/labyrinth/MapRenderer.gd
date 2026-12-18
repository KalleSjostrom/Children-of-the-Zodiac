class_name MapRenderer
extends Hideable
## Port of labyrinth.MapRenderer: the small rotating mini map in the corner.
##
## Phase 5's dungeon part (docs/ARCHITECTURE.md section 10): the legacy draw
## is a twin, place: in the floor's drawing state (BattleDrawState) it makes
## the batches the legacy drawing's 3D primitives were (the two dark disks,
## the compass, the visited cells of one image, the yellow arrow: triangles in
## eye space, one material each, consecutive ones of the same material one
## batch, as GLBackend batched them), and each batch is a MinimapPart node
## (show_map), in the floor's scene after its own instances, or over a battle
## in the battle's last layer.

## The keys of the minimap's parts (PART_KEY, PART_KEY - 1 …; the battle
## effects' keys are instance ids).
const PART_KEY := -1000
static var MAP_POSITION = [-0.59, 0.365]
var map = null

func _init(map = null) -> void:
	super(0)
	self.map = map
	setLimit(false)
	setMovementSpeed(false)

func initDraw(_st):
	setPos(MAP_POSITION)
	setZdepth(-1.6)

## The legacy draw(g, alpha, angle, origin, lastOrigin) as a twin: its batches
## ({"mat", "v", "uv", "c", "n"} each, triangles in eye space), and the state
## changes in st (the colour, the texture, the normal and texture coordinate
## its last vertices leave).
func place(st: BattleDrawState, alpha, angle, origin, lastOrigin) -> Array:
	var out: Array = []
	var a: int = angle
	var mv := placed()
	_place_background(out, st, mv, 0.25)

	st.set_grey(1)
	mv = BattleDrawState.scaled(mv, 0.5)
	var saved := mv
	mv = BattleDrawState.moved(mv, -0.45, 0.45, 0)
	_place_background(out, st, mv, 0.1)

	st.set_grey(1)
	var n: GameTexture = ImageHandler.getTexture(LabyrinthMap.directions[0])
	a += 450
	mv = BattleDrawState.turned(mv, a, 0, 0, 1)
	_place_with_hw(out, st, mv, n.getTexture(), 0, 0, 0, 0.00035)
	mv = saved

	a += 360
	mv = BattleDrawState.turned(mv, a, 0, 0, 1)

	map.place2(st, mv, alpha, origin, lastOrigin, a, out)

	mv = saved
	var t: GameTexture = ImageHandler.getTexture(LabyrinthMap.arrows[0])
	st.color = Color(1, 0.85, 0, 1)
	add_square(out, st, mv, t.getTexture(), 0, 0, 0, 0.09)
	return out

## Labyrinth.draw's minimap: place's batches as MinimapPart nodes, in the
## floor's scene after its own instances (DungeonScene.show_after), or over a
## battle (battle: its BattleManager) in the battle's last layer
## (BattleManager.show_after).
func show_map(st: BattleDrawState, alpha, angle, origin, lastOrigin, scene: DungeonScene,
		battle = null) -> void:
	var batches := place(st, alpha, angle, origin, lastOrigin)
	var make := func() -> GeometryInstance3D: return MinimapPart.new()
	for i in batches.size():
		var part = scene.show_after(PART_KEY - i, make) if battle == null \
				else battle.show_after(PART_KEY - i, make)
		if part != null:
			var b: Dictionary = batches[i]
			part.show_batch(b.mat, b.v, b.uv, b.c, b.n)

## drawBackground: the untextured dark disk (gluDisk(0, size, 50, 1)).
static func _place_background(out: Array, st: BattleDrawState, mv: Transform3D, size: float) -> void:
	st.texture_on = false
	st.color = Color(0, 0, 0, 0.5)
	var slices := 50
	var v := PackedVector3Array()
	for i in slices:
		var a0 := TAU * i / slices
		var a1 := TAU * (i + 1) / slices
		var p0o := Vector2(cos(a0), sin(a0)) * size
		var p1o := Vector2(cos(a1), sin(a1)) * size
		var p0i := Vector2(cos(a0), sin(a0)) * 0.0
		v.append(Vector3(p0i.x, p0i.y, 0))
		v.append(Vector3(p0o.x, p0o.y, 0))
		v.append(Vector3(p1o.x, p1o.y, 0))
	st.normal = Vector3(0, 0, 1)
	var ev := PackedVector3Array()
	ev.resize(v.size())
	for i in v.size():
		ev[i] = mv * v[i]
	var uvs := PackedVector2Array()
	uvs.resize(v.size())
	uvs.fill(st.uv)
	var colors := PackedColorArray()
	colors.resize(v.size())
	colors.fill(st.color)
	var normals := PackedVector3Array()
	normals.resize(v.size())
	normals.fill(mv.basis * st.normal)
	_add(out, {"mat": st.material(), "v": ev, "uv": uvs, "c": colors, "n": normals})
	st.texture_on = true

## The texture's quad of its width and height scaled by size around (x, y, z)
## (the legacy Utils3D.draw3DwithHW).
static func _place_with_hw(out: Array, st: BattleDrawState, mv: Transform3D, tex: GameTexture,
		x: float, y: float, z: float, size: float) -> void:
	var tc := tex.getImageTexCoords()
	var h := tex.getHeight() * size * tc.bottom()
	var w := tex.getWidth() * size
	add_quad(out, st.tex_quad(mv, tex, [[x - w, x + w], [y - h, y + h], [z, z]]))

## The texture's square of the size around (x, y, z) under mv (the legacy
## Utils3D.draw3D(g, tex, x, y, z, size)), joined to the batches out.
static func add_square(out: Array, st: BattleDrawState, mv: Transform3D, tex: GameTexture,
		x: float, y: float, z: float, size: float) -> void:
	var hs := size / 2.0
	add_quad(out, st.tex_quad(mv, tex, [[x - hs, x + hs], [y - hs, y + hs], [z, z]]))

## A quad of BattleDrawState.quad's as its two triangles, joined to the
## batches out.
static func add_quad(out: Array, q: Dictionary) -> void:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var c := PackedColorArray()
	var n := PackedVector3Array()
	for i: int in [0, 1, 2, 0, 2, 3]:
		v.append(q.v[i])
		uv.append(q.uv[i])
		c.append(q.c[i])
		n.append(q.n[i])
	_add(out, {"mat": q.mat, "v": v, "uv": uv, "c": c, "n": n})

## Triangles of one material join the last batch when it has that material
## (a batch of GLBackend's chunks).
static func _add(out: Array, b: Dictionary) -> void:
	if not out.is_empty():
		var last: Dictionary = out.back()
		if last.mat == b.mat:
			last.v.append_array(b.v)
			last.uv.append_array(b.uv)
			last.c.append_array(b.c)
			last.n.append_array(b.n)
			return
	out.append(b)
