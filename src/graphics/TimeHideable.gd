class_name TimeHideable
extends RefCounted
## Port of graphics.TimeHideable: something that can be hidden for a while.
## Port note: Java's hide(int time) is hideFor(time) (Hideable has hide()).
##
## Step C of the battle, part 4 (docs/ARCHITECTURE.md section 15): the battle's
## parts hide (Creature3D.setHideTimer, BattleEnemy.setHideTimer) on a
## HideTimer node that the battle's scene runs (run_in); isVisible reads it.
## A hide with no scene to run it (an open wound's after its battle was left)
## stays: nothing draws the part then.

## The battle's scene, which runs the hide timers (run_in: BattleScene.setup); a
## weak reference, as the scene goes with its battle.
static var _scene: WeakRef = null

var _timeVisible := true
## The node this part's hides run on (hideFor); null before its first hide in
## a battle and when the scene has let go of it.
var _hideTimer: HideTimer = null


## The battle's scene runs the hide timers from now on.
static func run_in(scene: BattleScene) -> void:
	_scene = weakref(scene)


func isVisible() -> bool:
	if _hideTimer != null:
		return not _hideTimer.is_hidden()
	return _timeVisible


## Hides this object for the given number of milliseconds.
func hideFor(time: int) -> void:
	if _hideTimer == null:
		var scene: BattleScene = _scene.get_ref() if _scene != null else null
		if scene == null:
			_timeVisible = false
			return
		_hideTimer = HideTimer.new()
		_hideTimer.ended.connect(_hideEnded)
		var nodes: Array[Node] = [_hideTimer]
		scene.hold(nodes)
	_hideTimer.hide_for(time)


## The node goes (with its scene): the part keeps whether it is hidden.
func _hideEnded() -> void:
	_timeVisible = not _hideTimer.is_hidden()
	_hideTimer = null
