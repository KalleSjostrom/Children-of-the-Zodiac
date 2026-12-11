class_name BattleLayers
extends Node
## The layers of a battle's drawing (step C of the battle, part 6; phase 5's
## battle part; docs/ARCHITECTURE.md section 15). The battle's scene places
## and orders its 3D nodes (EnemyView, the PanelQuads, Demolish's
## SphereViews, the effects' EffectParticles3D) and its texts' UI nodes
## (ShadowText, MenuText, AttackTexts) itself, in the order its parts draw
## them (decision 8 keeps the legacy drawing's order), and its top layer's
## (the flash, the screens, the legend's icons, the tutorial).
##
## A frame of the battle's drawing (begin_draw at BattleScene.init_draw or
## draw, end_draw after draw) is a sequence of 3D nodes and texts. The 3D
## nodes between two texts share a layer: a 3D world seen by a camera at the
## origin with the original projection (gluPerspective(45, 4/3, 1, 75): fov
## 45, near 1, far 75, keep height), in which each node takes the next slot
## (its sorting_offset: Godot draws the transparent instances by depth minus
## sorting_offset, so later slots are drawn over earlier ones). A text ends
## the layer; the next 3D node starts another. The layers:
## * World: in a labyrinth the frame's first layer when nothing 2D was drawn
##   before it: a Node3D in the floor's world, drawn by the floor's camera
##   (at the origin) in the slots after the floor's own instances
##   (WORLD_BASE), so that the enemy, the rows and the deck share the floor's
##   depth buffer (the walls) and its linear blending;
## * a SubViewport of the scene's own (with its camera) for every other layer
##   and for all of a boss area's: transparent, composited premultiplied in
##   the battle's 2D.
## The battle's 2D (the SubViewports' composites and the texts, in drawing
## order) are the children of the battle's canvas, a Node2D first on the UI
## layer (draw index -1): nothing of the starter's is drawn on that layer
## before the battle, and what it draws after (the mission, a boss's words,
## the card's info: nodes of the 3D bridge's show_ui) comes after it.
##
## The starter's 3D after the battle (decision 2: the weather's front pass,
## the minimap) goes on in the layer the battle's drawing ended in, or in a
## new one when it ended with a text (after_slot, show_after). The top layer
## (BattleScene.draw_top_layer, after the starter's 2D) is a canvas of its
## own on the UI layer, over the bridge's nodes there (TOP_INDEX).
##
## A 3D node is kept by key from frame to frame (moved along when its layer
## changes) and freed at the end of a frame of the battle's drawing it was not
## shown in (the starter's after the next begin_draw); a UI node (the n-th of
## its scene in the frame) is pooled and hidden in a frame it was not shown
## in. In a 2D projection no 3D node of the battle's is shown. In a frame
## without the battle's drawing nothing of it is shown, and everything goes
## with the scene: the canvases are hidden when the scene leaves the tree
## and freed with it.

const QUAD_NODE := preload("res://scenes/battle/PanelQuad.tscn")
const VIRTUAL_SIZE := Vector2(1024, 768)
## Slots this far apart are drawn in their order whatever the nodes' depths
## (the far plane is at 75).
const SLOT_STEP := 1000.0
## The world layer's first slot: after the floor's own instances.
const WORLD_BASE := 1000000.0
## The top layer's draw index on the UI layer: over the 3D bridge's nodes.
const TOP_INDEX := 1 << 20

## The layers of the battle whose drawing runs (begin_draw to end_draw), and
## whose top layer is drawn (begin_top to end_top).
static var _drawing: BattleLayers = null
static var _topping: BattleLayers = null
static var _premult_material: CanvasItemMaterial = null


## A 3D layer: the parent of its nodes, and its slots.
class _Layer extends RefCounted:
	var root: Node
	var base := 0.0
	var slots := 0

	## The sorting offset of the next node.
	func reserve_slot() -> float:
		slots += 1
		return base + float(slots - 1) * SLOT_STEP


## The composite of a SubViewport layer in the battle's 2D.
class _LayerView extends Node2D:
	var texture: Texture2D

	func _draw() -> void:
		draw_texture_rect(texture, Rect2(Vector2.ZERO, VIRTUAL_SIZE), false)


## A layer of the scene's own: a SubViewport with its world and camera.
class _ViewLayer extends _Layer:
	var vp: SubViewport
	var view: _LayerView

	func _init(owner: Node, canvas: Node2D, index: int) -> void:
		vp = SubViewport.new()
		vp.name = "Layer%d" % index
		vp.transparent_bg = true
		vp.own_world_3d = true
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		vp.size = Vector2i(1024, 768)
		vp.msaa_3d = Viewport.MSAA_DISABLED
		vp.positional_shadow_atlas_size = 0
		var cam := Camera3D.new()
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
		owner.add_child(vp)
		cam.current = true
		root = vp
		view = _LayerView.new()
		view.name = "Composite%d" % index
		view.texture = vp.get_texture()
		view.material = BattleLayers._premultiplied()
		canvas.add_child(view)

	func set_active(active: bool, pixels: Vector2i) -> void:
		var mode := SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
		if vp.render_target_update_mode != mode:
			vp.render_target_update_mode = mode
		if active and vp.size != pixels:
			vp.size = pixels
		view.visible = active


var _world := _Layer.new()
var _views: Array[_ViewLayer] = [] # in the order a frame uses them
var _canvas: Node2D
var _top: Node2D # the top layer's canvas
## The scene's frames of drawing, and the engine frame of the last.
var _frame := 0
var _drawn_frame := -1
var _3d := true # the drawing is in the 3D projection
var _world_free := false
var _world_used := false
var _cur: _Layer = null # the layer the next 3D node goes into (null after a text)
var _views_used := 0
var _order := 0 # the draw index of the next item of the battle's 2D
var _order_2d: Array[CanvasItem] = [] # the battle's 2D items this frame, in drawing order
var _canvas_placed := false
var _pixels := Vector2i(1024, 768)
var _nodes := {} # key -> [node, frame it was shown in]
var _ui_pool := {} # scene path -> its nodes, in the order a frame shows them
var _ui_count := {} # scene path -> how many were shown this frame
var _ui_shown := {} # node -> true, the text nodes shown this frame
var _last_quad := {} # the PanelQuad shown last, with its quad and mark (a merge)
var _after := {} # key -> [node, frame it was shown in]: the starter's 3D after the battle
var _top_pool := {} # scene path -> the top layer's nodes, in the order a frame shows them
var _top_count := {} # scene path -> how many were shown in the frame's top layer
var _top_shown := {} # node -> true, the top layer's nodes shown this frame
var _top_order := 0
var _top_drawn: Array[CanvasItem] = [] # the top layer's nodes this frame, in drawing order
var _top_frame := -1


func _init() -> void:
	name = "Layers"
	var world := Node3D.new()
	world.name = "World"
	add_child(world)
	_world.root = world
	_canvas = Node2D.new()
	_canvas.name = "BattleCanvas"
	_canvas.visible = false
	_top = Node2D.new()
	_top.name = "BattleTopLayer"
	_top.visible = false


static func _premultiplied() -> CanvasItemMaterial:
	if _premult_material == null:
		_premult_material = CanvasItemMaterial.new()
		_premult_material.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	return _premult_material


## The frame's drawing of the battle starts (in its first frame at initDraw,
## else at draw; once a frame). world: the floor's world is free for the
## first layer (a labyrinth: nothing 2D or 3D was drawn before the battle).
func begin_draw(st: BattleDrawState, world: bool) -> void:
	var frame := Engine.get_process_frames()
	if frame == _drawn_frame:
		return
	_drawn_frame = frame
	_frame += 1
	_drawing = self
	_3d = st.proj_3d
	_world_free = world
	_world.base = WORLD_BASE if world else 0.0
	_world.slots = 0
	_world.root.visible = true
	_world_used = false
	_cur = null
	_views_used = 0
	_order = 0
	_order_2d.clear()
	_canvas_placed = false
	_ui_count.clear()
	_ui_shown.clear()
	_last_quad = {}
	_pixels = _screen_pixels()


## The frame's drawing of the battle ends: the nodes not shown go, the text
## nodes and layers not used hide. The starter's 3D after it goes on in the
## layer it ended in (after_slot, show_after).
func end_draw() -> void:
	assert(_drawing == self, "BattleLayers: end_draw without begin_draw")
	_free_unshown(_nodes, _frame)
	for path: String in _ui_pool:
		for node: CanvasItem in _ui_pool[path]:
			if not _ui_shown.has(node):
				node.visible = false
	for i in range(_views_used, _views.size()):
		_views[i].set_active(false, _pixels)
	if not _canvas_placed:
		_canvas.visible = false
	_drawing = null


## Frees the nodes of nodes (key -> [node, frame]) not shown in frame
## (hidden at once: freed after the frame is drawn when the frame's process
## step is over).
static func _free_unshown(nodes: Dictionary, frame: int) -> void:
	for key: Variant in nodes.keys():
		var entry: Array = nodes[key]
		if entry[1] != frame or not is_instance_valid(entry[0]):
			if is_instance_valid(entry[0]):
				entry[0].visible = false
				entry[0].queue_free()
			nodes.erase(key)


## The window's pixels of the virtual screen (the SubViewports' size, as the
## bridge's).
static func _screen_pixels() -> Vector2i:
	var root := (Engine.get_main_loop() as SceneTree).root
	var scale := root.get_final_transform().get_scale()
	var px := Vector2i(roundi(VIRTUAL_SIZE.x * scale.x), roundi(VIRTUAL_SIZE.y * scale.y))
	if px.x < 16 or px.y < 12:
		px = Vector2i(1024, 768)
	return px


## The layer the next 3D node goes into: the open one, else a new one (the
## floor's world when nothing 2D was drawn before it, else a SubViewport of
## the scene's, its composite next in the battle's 2D).
func _layer_3d() -> _Layer:
	if _cur != null:
		return _cur
	if _world_free and not _world_used and _order == 0:
		_world_used = true
		_cur = _world
		return _cur
	var layer: _ViewLayer
	if _views_used < _views.size():
		layer = _views[_views_used]
	else:
		layer = _ViewLayer.new(self, _canvas, _views.size())
		_views.append(layer)
	_views_used += 1
	layer.slots = 0
	layer.set_active(true, _pixels)
	_place_2d(layer.view)
	_cur = layer
	return layer


## Puts an item of the battle's 2D next in its order; the first shows the
## battle's canvas, first on the UI layer.
func _place_2d(item: CanvasItem) -> void:
	if not _canvas_placed:
		_canvas_placed = true
		_put_on_ui(_canvas, -1)
	RenderingServer.canvas_item_set_draw_index(item.get_canvas_item(), _order)
	_order += 1
	_order_2d.append(item)
	item.visible = true


## [frame, layer, slots], or [] after a text: two equal marks, and nothing
## was shown in the layer in between.
func _mark() -> Array:
	if _cur == null:
		return []
	return [_frame, _cur, _cur.slots]


## A canvas of the battle's shown on the UI layer at the draw index (the
## layer's children are ordered by it; moved there the first time).
static func _put_on_ui(canvas: Node2D, index: int) -> void:
	var ui: CanvasLayer = Main.instance.ui_layer
	if canvas.get_parent() != ui:
		if canvas.get_parent() != null:
			canvas.get_parent().remove_child(canvas)
		ui.add_child(canvas)
	RenderingServer.canvas_item_set_draw_index(canvas.get_canvas_item(), index)
	canvas.visible = true


func _show_node(key: Variant, make: Callable) -> GeometryInstance3D:
	if not _3d:
		return null
	return _place_node(_nodes, key, make, _layer_3d())


## The node of key in nodes (key -> [node, frame]), made the first time, in
## the layer's next slot.
func _place_node(nodes: Dictionary, key: Variant, make: Callable, layer: _Layer) -> GeometryInstance3D:
	var entry: Array = nodes.get(key, [])
	var node: GeometryInstance3D = entry[0] if not entry.is_empty() and is_instance_valid(entry[0]) else null
	if node == null:
		node = make.call()
		layer.root.add_child(node)
	elif node.get_parent() != layer.root:
		node.get_parent().remove_child(node)
		layer.root.add_child(node)
	node.sorting_offset = layer.reserve_slot()
	nodes[key] = [node, _frame]
	return node


func _show_ui(path: String) -> CanvasItem:
	_cur = null
	var count: int = _ui_count.get(path, 0)
	_ui_count[path] = count + 1
	var pool: Array = _ui_pool.get_or_add(path, [])
	if count == pool.size():
		var made: CanvasItem = (ResourceLoader.load(path) as PackedScene).instantiate()
		_canvas.add_child(made)
		pool.append(made)
	var node: CanvasItem = pool[count]
	_place_2d(node)
	_ui_shown[node] = true
	return node


## The node of key (an instance id, or [instance id, part]) where the
## battle's drawing is now, made with make the first time: next in the open
## 3D layer, or in a new one. Null in a 2D projection, or when no battle
## draws.
static func show_node(key: Variant, make: Callable) -> GeometryInstance3D:
	assert(_drawing != null, "BattleLayers: a battle's node is shown while the battle draws")
	if _drawing == null:
		return null
	return _drawing._show_node(key, make)


## A batch of quads (BattleDrawState.quad's, tex_quad's ...): the
## PanelQuad of key in the next slot, showing quad. A quad of the same
## material right after the last one shown, with nothing shown in the layer
## in between, would have merged into the legacy batch (a card's balls, the
## deck's slots, the enemy row's gradient after the character row's when no
## party member is drawn): it joins that node instead.
static func show_quad(key: Array, quad: Dictionary) -> void:
	var layers := _drawing
	assert(layers != null, "BattleLayers: a battle's quad is shown while the battle draws")
	if layers == null:
		return
	var mark := layers._mark()
	var last := layers._last_quad
	if not mark.is_empty() and last.get("mark") == mark and last.quad.mat == quad.mat:
		var merged: Dictionary = last.quad.duplicate()
		merged.v = merged.v + quad.v
		merged.uv = merged.uv + quad.uv
		merged.c = merged.c + quad.c
		merged.n = merged.n + quad.n
		last.node.show_quads(merged.mat, merged.v, merged.uv, merged.c, merged.n)
		last.quad = merged
		return
	var node := layers._show_node(key, func() -> GeometryInstance3D: return QUAD_NODE.instantiate()) as PanelQuad
	if node != null:
		node.show_quads(quad.mat, quad.v, quad.uv, quad.c, quad.n)
		layers._last_quad = {"mark": layers._mark(), "node": node, "quad": quad}


## Demolish's sphere of radius (gluSphere(radius, 50, 50)) where the drawing
## is now: its SphereView in the next slot, at mv, in the material mat.
static func show_sphere(key: Array, radius: float, mat: Material, mv: Transform3D) -> void:
	var node := show_node(key, SphereView.make) as SphereView
	if node != null:
		node.show_sphere(radius, mat, mv)


## The text node (the scene at path) next in the battle's 2D: the n-th of
## its scene in the frame, made the first time. It ends the open 3D layer.
## Null when no battle draws.
static func show_ui(path: String) -> CanvasItem:
	assert(_drawing != null, "BattleLayers: a battle's text is shown while the battle draws")
	if _drawing == null:
		return null
	return _drawing._show_ui(path)


## Lines of the battle's own text ([text, position, font size, colour, bold,
## alignment] each: the deck's, the legend's), shown by the next MenuText in
## the material mat (BattleDrawState.canvas_material where they were drawn).
static func show_lines(lines: Array, mat: Material) -> void:
	var view = show_ui(AbstractPage.MENU_TEXT_VIEW)
	if view != null:
		view.show_lines(lines, mat)


## Decision 2: the slot of the weather's front pass over the battle (after
## the battle's drawing, before the minimap): the next slot of the floor's
## world when the battle's drawing ended there (or drew nothing), NAN when it
## ended in a layer of its own (the pass is not drawn there); after a text it
## opens the next layer, as the minimap's parts go there.
func after_slot() -> float:
	assert(_drawn_frame == Engine.get_process_frames(), "BattleLayers: after_slot without the battle's drawing")
	if not _3d:
		return NAN
	var layer := _layer_3d()
	return layer.reserve_slot() if layer == _world else NAN


## Decision 2: a node of the starter's 3D after the battle's drawing (the
## minimap's MinimapPart): the node of key, made with make the first time,
## in the next slot of the layer the battle's drawing ended in (a new one
## after a text). Freed in a frame of the battle's drawing it was not shown
## in (_before_render). Null in a 2D projection.
func show_after(key: Variant, make: Callable) -> GeometryInstance3D:
	assert(_drawn_frame == Engine.get_process_frames(), "BattleLayers: show_after without the battle's drawing")
	if not _3d:
		return null
	return _place_node(_after, key, make, _layer_3d())


## The top layer's drawing starts (BattleScene.draw_top_layer, once a frame).
func begin_top() -> void:
	var frame := Engine.get_process_frames()
	if frame == _top_frame:
		return
	_topping = self
	_top_frame = frame
	_top_order = 0
	_top_drawn.clear()
	_top_count.clear()
	_top_shown.clear()
	_put_on_ui(_top, TOP_INDEX)


## The top layer's drawing ends: its nodes not shown hide.
func end_top() -> void:
	_topping = null
	for path: String in _top_pool:
		for node: CanvasItem in _top_pool[path]:
			if not _top_shown.has(node):
				node.visible = false


## The node of the top layer (the scene at path) next in its order: the n-th
## of its scene in the frame, made the first time. Null when no battle's top
## layer is drawn.
static func show_top(path: String) -> CanvasItem:
	assert(_topping != null, "BattleLayers: a node of a battle's top layer is shown while it draws")
	if _topping == null:
		return null
	return _topping._show_top(path)


func _show_top(path: String) -> CanvasItem:
	var count: int = _top_count.get(path, 0)
	_top_count[path] = count + 1
	var pool: Array = _top_pool.get_or_add(path, [])
	if count == pool.size():
		var made: CanvasItem = (ResourceLoader.load(path) as PackedScene).instantiate()
		_top.add_child(made)
		pool.append(made)
	var node: CanvasItem = pool[count]
	RenderingServer.canvas_item_set_draw_index(node.get_canvas_item(), _top_order)
	_top_order += 1
	_top_drawn.append(node)
	node.visible = true
	_top_shown[node] = true
	return node


## Before the frame renders: nothing of a battle not drawn this frame shows,
## and what was drawn keeps the frame's order. A node added to a parent
## makes Godot set every sibling's draw index to its place among the
## children (deferred to the end of the frame's processing): the frame's
## draw indices are set again here, after that.
func _before_render() -> void:
	var frame := Engine.get_process_frames()
	if _drawn_frame != frame:
		_world.root.visible = false
		if is_instance_valid(_canvas):
			_canvas.visible = false
	else:
		_free_unshown(_after, _frame)
		if _canvas_placed:
			_reorder(_canvas, -1, _order_2d)
	if _top_frame != frame:
		if is_instance_valid(_top):
			_top.visible = false
	else:
		_reorder(_top, TOP_INDEX, _top_drawn)


## Sets the draw indices of a canvas on UI and of its items again.
static func _reorder(canvas: Node2D, index: int, items: Array[CanvasItem]) -> void:
	if not is_instance_valid(canvas):
		return
	RenderingServer.canvas_item_set_draw_index(canvas.get_canvas_item(), index)
	for i in items.size():
		if is_instance_valid(items[i]):
			RenderingServer.canvas_item_set_draw_index(items[i].get_canvas_item(), i)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_ENTER_TREE:
			RenderingServer.frame_pre_draw.connect(_before_render)
		NOTIFICATION_EXIT_TREE:
			RenderingServer.frame_pre_draw.disconnect(_before_render)
			# The UI layer may have gone first (the game's exit).
			if is_instance_valid(_canvas):
				_canvas.visible = false
			if is_instance_valid(_top):
				_top.visible = false
		NOTIFICATION_PREDELETE:
			if _drawing == self:
				_drawing = null
			if is_instance_valid(_canvas):
				_canvas.free()
			if is_instance_valid(_top):
				_top.free()
