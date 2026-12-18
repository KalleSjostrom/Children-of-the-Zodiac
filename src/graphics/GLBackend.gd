class_name GLBackend
extends RefCounted
## Rendering backend for the OpenGL 2 emulation in Graphics.
##
## The original game drew everything in immediate mode, mixing 2D (orthographic
## 1024x768, y down) and 3D (gluPerspective(45, 4/3, 1, 75)) in one frame.
## This backend keeps the draw order by splitting each frame into "chunks":
##  - 2D chunks are canvas items (children of the canvas node: Main's
##    LegacyLayer/Canvas, above the scene in World; ordered by index),
##  - 3D chunks are SubViewports rendering an ArrayMesh per batch; their
##    textures are composited into the canvas at the chunk's position.
## Batches inside a 3D chunk keep submission order via sorting_offset.
## Phase 5's dungeon part: no game mode draws 3D through the emulation any
## more (the floors' and the boss areas' 3D, the minimap included, is their
## scenes'); the 3D chunks are left for the bridge's deletion (plan 10).
## Phase 5's UI part: the nodes of new code on the UI and Transition layers
## are placed in drawing order by UiOrder (this backend's show_ui is
## deleted); no game mode draws 2D through the emulation either.

const VIRTUAL_SIZE := Vector2(1024, 768)
const MAX_SURFACE_VERTS := 60000

var host: Node # owns the SubViewports; its viewport is the screen
var root_ci: RID

# Canvas items reused between frames (pool), in draw order.
var _ci_pool: Array[RID] = []
var _ci_used := 0
var _cur_ci := RID()
var _cur_kind := 0 # 0 = none, 1 = 2D, 2 = 3D
var _cur_2d_key := ""
var _cur_ci_xform := Transform2D.IDENTITY

var _vp_pool: Array = []
var _vp_used := 0
var _cur_vp: Chunk3D = null

# The draw index of the frame's next canvas item.
var _order := 0

var _premult_material: CanvasItemMaterial

var vp_pixel_size := Vector2i(1024, 768)
var stats_chunks := 0


## canvas: the parent of the 2D canvas items (default: the host itself).
func _init(p_host: Node, canvas: CanvasItem = null) -> void:
	host = p_host
	root_ci = (canvas if canvas != null else p_host as CanvasItem).get_canvas_item()
	_premult_material = CanvasItemMaterial.new()
	_premult_material.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	LegacyMaterials.register_globals()


# ---------------------------------------------------------------------------
# Frame handling
# ---------------------------------------------------------------------------

## Frees the canvas items and viewports (call when the host leaves the tree).
func free_all() -> void:
	for ci in _ci_pool:
		RenderingServer.free_rid(ci)
	_ci_pool.clear()
	_ci_used = 0


## The frame's drawing starts: no chunks used yet.
func begin_frame() -> void:
	for i in _ci_used:
		RenderingServer.canvas_item_clear(_ci_pool[i])
	_ci_used = 0
	for i in _vp_used:
		_vp_pool[i].begin_frame()
	_vp_used = 0
	_cur_kind = 0
	_cur_ci = RID()
	_cur_vp = null
	_cur_2d_key = ""
	_order = 0
	stats_chunks = 0
	_update_viewport_size()


func end_frame() -> void:
	for i in _vp_used:
		_vp_pool[i].end_frame()
	for i in range(_vp_used, _vp_pool.size()):
		_vp_pool[i].set_active(false)
	for i in range(_ci_used, _ci_pool.size()):
		RenderingServer.canvas_item_clear(_ci_pool[i])


func _update_viewport_size() -> void:
	var win := host.get_viewport().get_visible_rect().size
	var final_xform := host.get_viewport().get_final_transform()
	var scale := final_xform.get_scale()
	var px := Vector2i(roundi(VIRTUAL_SIZE.x * scale.x), roundi(VIRTUAL_SIZE.y * scale.y))
	if px.x < 16 or px.y < 12:
		px = Vector2i(1024, 768)
	vp_pixel_size = px


func _acquire_ci(material: Material) -> RID:
	var ci: RID
	if _ci_used < _ci_pool.size():
		ci = _ci_pool[_ci_used]
	else:
		ci = RenderingServer.canvas_item_create()
		RenderingServer.canvas_item_set_parent(ci, root_ci)
		_ci_pool.append(ci)
	RenderingServer.canvas_item_set_draw_index(ci, _order)
	RenderingServer.canvas_item_set_material(ci, material.get_rid() if material else RID())
	_ci_used += 1
	_order += 1
	stats_chunks += 1
	return ci


# ---------------------------------------------------------------------------
# 2D
# ---------------------------------------------------------------------------

## Returns the canvas item to draw 2D primitives with the given blend and
## alpha test state on (starting a new chunk if the state changed).
func ci_2d(additive: bool, alpha_func: int, alpha_ref: float) -> RID:
	var key := LegacyMaterials.canvas_key(additive, alpha_func, alpha_ref)
	if _cur_kind == 1 and key == _cur_2d_key:
		return _cur_ci
	_cur_kind = 1
	_cur_2d_key = key
	_cur_ci = _acquire_ci(LegacyMaterials.canvas_material(additive, alpha_func, alpha_ref))
	_cur_ci_xform = Transform2D.IDENTITY
	return _cur_ci


func set_ci_transform(ci: RID, xform: Transform2D) -> void:
	if xform != _cur_ci_xform:
		RenderingServer.canvas_item_add_set_transform(ci, xform)
		_cur_ci_xform = xform


## Bridge (phase 3 step B): the material the 2D drawing with this blend and
## alpha test is drawn with (ci_2d's), for a node of new code that draws in
## its place (null: the canvas default, alpha blending).
func canvas_material(additive: bool, alpha_func: int, alpha_ref: float) -> Material:
	return LegacyMaterials.canvas_material(additive, alpha_func, alpha_ref)


# ---------------------------------------------------------------------------
# 3D
# ---------------------------------------------------------------------------

## Returns the current 3D chunk, starting a new one if needed.
func vp_3d() -> Chunk3D:
	if _cur_kind == 2:
		return _cur_vp
	var vp: Viewport3D
	if _vp_used < _vp_pool.size():
		vp = _vp_pool[_vp_used]
	else:
		vp = Viewport3D.new(host)
		_vp_pool.append(vp)
	_vp_used += 1
	vp.set_active(true)
	vp.set_size(vp_pixel_size)
	vp.begin_frame()
	var ci := _acquire_ci(_premult_material)
	RenderingServer.canvas_item_add_texture_rect(ci, Rect2(Vector2.ZERO, VIRTUAL_SIZE), vp.texture_rid())
	_cur_kind = 2
	_cur_vp = vp
	_cur_2d_key = ""
	return vp


## The material of a render state (LegacyMaterials.material_3d).
func material_3d(st: Dictionary) -> ShaderMaterial:
	return LegacyMaterials.material_3d(st)


## One 3D chunk: a pool of mesh instances, one per batch, under parent.
class Chunk3D extends RefCounted:
	var parent: Node
	var instances: Array[MeshInstance3D] = []
	var batches: Array = []
	var used := 0

	func set_active(active: bool) -> void:
		if not active:
			for mi in instances:
				if is_instance_valid(mi):
					mi.visible = false

	func begin_frame() -> void:
		batches.clear()

	## Adds triangles (eye space) for the given material; merges with the
	## previous batch when the material is the same.
	func add_triangles(mat: Material, v: PackedVector3Array, uv: PackedVector2Array,
			c: PackedColorArray, n: PackedVector3Array) -> void:
		if batches.size() > 0:
			var last: Dictionary = batches[batches.size() - 1]
			# Mesh batches (display lists, see add_mesh) have no "mat"/"v".
			if last.has("v") and last.mat == mat and last.v.size() + v.size() < MAX_SURFACE_VERTS:
				last.v.append_array(v)
				last.uv.append_array(uv)
				last.c.append_array(c)
				last.n.append_array(n)
				return
		batches.append({"mat": mat, "v": v.duplicate(), "uv": uv.duplicate(),
			"c": c.duplicate(), "n": n.duplicate()})

	## Adds an instance of a prebuilt mesh (display list) with a transform.
	func add_mesh(mesh: Mesh, xform: Transform3D) -> void:
		batches.append({"mesh": mesh, "xform": xform})

	func _instance(i: int) -> MeshInstance3D:
		while instances.size() <= i:
			var mi := MeshInstance3D.new()
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.sorting_use_aabb_center = false
			mi.extra_cull_margin = 16384.0
			parent.add_child(mi)
			instances.append(mi)
		return instances[i]

	func end_frame() -> void:
		var i := 0
		for b in batches:
			var mi := _instance(i)
			if b.has("mesh"):
				mi.mesh = b.mesh
				mi.transform = b.xform
			else:
				var am: ArrayMesh = mi.get_meta("own_mesh") if mi.has_meta("own_mesh") else null
				if am == null:
					am = ArrayMesh.new()
					mi.set_meta("own_mesh", am)
				am.clear_surfaces()
				var arrays := []
				arrays.resize(Mesh.ARRAY_MAX)
				arrays[Mesh.ARRAY_VERTEX] = b.v
				arrays[Mesh.ARRAY_TEX_UV] = b.uv
				arrays[Mesh.ARRAY_COLOR] = b.c
				arrays[Mesh.ARRAY_NORMAL] = b.n
				am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
				am.surface_set_material(0, b.mat)
				mi.mesh = am
				mi.transform = Transform3D.IDENTITY
			# Later batches are drawn on top: Godot sorts transparent objects by
			# depth minus sorting_offset.
			mi.sorting_offset = float(i) * 1000.0
			mi.visible = true
			i += 1
		for j in range(i, instances.size()):
			instances[j].visible = false
		used = i


## A 3D chunk of its own: a SubViewport with a camera matching the original
## projection, composited into the canvas as a texture.
class Viewport3D extends Chunk3D:
	var vp: SubViewport
	var cam: Camera3D

	func _init(host: Node) -> void:
		vp = SubViewport.new()
		vp.transparent_bg = true
		vp.own_world_3d = true
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		vp.size = Vector2i(1024, 768)
		vp.msaa_3d = Viewport.MSAA_DISABLED
		vp.positional_shadow_atlas_size = 0
		cam = Camera3D.new()
		cam.fov = 45.0
		cam.near = 1.0
		cam.far = 75.0
		cam.keep_aspect = Camera3D.KEEP_HEIGHT
		vp.add_child(cam)
		var env := Environment.new()
		env.background_mode = Environment.BG_CLEAR_COLOR
		env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		var we := WorldEnvironment.new()
		we.environment = env
		vp.add_child(we)
		host.add_child(vp)
		cam.current = true
		parent = vp

	func texture_rid() -> RID:
		return vp.get_texture().get_rid()

	func set_size(px: Vector2i) -> void:
		if vp.size != px:
			vp.size = px

	func set_active(active: bool) -> void:
		var mode := SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
		if vp.render_target_update_mode != mode:
			vp.render_target_update_mode = mode
		super.set_active(active)
