class_name UiOrder
extends RefCounted
## The order of the nodes of new code on Main's UI and Transition layers
## (phase 5's UI part, docs/ARCHITECTURE.md section 12). Every frame, the
## nodes a mode's drawing shows (the dialog family, the mission display, the
## tutorials, the fades, "Paused" and "game pad lost", a cutscene's images
## and texts, every 2D mode's nodes) and the canvases a battle places there
## (its canvas and its top layer, BattleLayers) are drawn on their layer in
## the order the frame shows them, as the legacy drawing drew them: what is
## shown later is drawn over what was shown before.
##
## A node of show() is the n-th of its scene on its layer in the frame:
## instanced into the layer the first time, kept from frame to frame (a pool
## per scene and layer), and hidden at the end of a frame it was not shown
## in. Each layer's items take the draw indices 0, 1 … in the order the
## frame shows them (RenderingServer.canvas_item_set_draw_index); the layers
## are ordered by their CanvasLayer (Transition over UI). A node added to a
## layer makes Godot set every child's draw index to its place among the
## children at the end of the frame's processing (plan 12, "A new child
## resets its siblings' draw order"): the frame's indices are set again
## before the frame is drawn (RenderingServer.frame_pre_draw).
##
## Main makes the one instance and calls begin_frame and end_frame around the
## frame's drawing.

## The layers: Main's UI and Transition (CanvasLayer 2 and 3).
const UI := 1
const TRANSITION := 2

static var _instance: UiOrder = null

var _layers: Array[CanvasLayer] = [null, null, null]
var _pool := {} # "<scene path>@<layer>" -> Array of its nodes, in the order a frame shows them
var _count := {} # "<scene path>@<layer>" -> how many of its nodes the frame showed
var _shown := {} # node -> true: the pooled nodes the frame showed
var _drawn: Array = [[], [], []] # per layer, the frame's items in drawing order


func _init(ui: CanvasLayer, transition: CanvasLayer) -> void:
	_layers = [null, ui, transition]
	_instance = self
	RenderingServer.frame_pre_draw.connect(_before_render)


## The frame's drawing starts: nothing shown yet.
func begin_frame() -> void:
	_count.clear()
	_shown.clear()
	for items: Array in _drawn:
		items.clear()


## The frame's drawing ends: the pooled nodes it did not show hide.
func end_frame() -> void:
	for key: String in _pool:
		for node: CanvasItem in _pool[key]:
			if not _shown.has(node):
				node.visible = false


## Main leaves the tree (the game's exit).
func release() -> void:
	if RenderingServer.frame_pre_draw.is_connected(_before_render):
		RenderingServer.frame_pre_draw.disconnect(_before_render)
	if _instance == self:
		_instance = null


## The node of the scene at path that draws next on the layer (UI or
## TRANSITION): the n-th of its scene on that layer this frame, made the
## first time. Null when there is no instance (a tool run).
static func show(path: String, layer: int) -> CanvasItem:
	if _instance == null:
		return null
	return _instance._show(path, layer)


## A canvas item that something else owns and shows (a battle's canvas and
## top layer, BattleLayers) drawn next on the layer: put on the layer the
## first time.
static func place(item: CanvasItem, layer: int) -> void:
	if _instance == null:
		return
	var parent: CanvasLayer = _instance._layers[layer]
	if item.get_parent() != parent:
		if item.get_parent() != null:
			item.get_parent().remove_child(item)
		parent.add_child(item)
	_instance._next(item, layer)


func _show(path: String, layer: int) -> CanvasItem:
	var key := "%s@%d" % [path, layer]
	var count: int = _count.get(key, 0)
	_count[key] = count + 1
	var pool: Array = _pool.get_or_add(key, [])
	if count == pool.size():
		var made: CanvasItem = (ResourceLoader.load(path) as PackedScene).instantiate()
		_layers[layer].add_child(made)
		pool.append(made)
	var node: CanvasItem = pool[count]
	_shown[node] = true
	node.visible = true
	_next(node, layer)
	return node


## The item's draw index: the next of its layer this frame.
func _next(item: CanvasItem, layer: int) -> void:
	var items: Array = _drawn[layer]
	RenderingServer.canvas_item_set_draw_index(item.get_canvas_item(), items.size())
	items.append(item)


## Before the frame is drawn: the frame's draw indices again, over the ones
## Godot set when a node was added to a layer.
func _before_render() -> void:
	for items: Array in _drawn:
		for i in items.size():
			var item: CanvasItem = items[i]
			if is_instance_valid(item):
				RenderingServer.canvas_item_set_draw_index(item.get_canvas_item(), i)
