class_name CameraShake
extends Node
## The floor camera's shake during a battle (step C of the battle, part 6;
## docs/ARCHITECTURE.md section 15): an enemy's attack frame (BattleEnemy:
## the frame's time) and an effect's end (ParticleSystem's destroyCameraShake:
## 1000 ms) shake it. BattleScene.setup makes the node for its battle's scene
## (run_in); shake finds it, and the floor's camera reads its offset
## (Camera.lookAt).
##
## The legacy shake (Camera.shakeit, a Java thread, then a coroutine on
## Scheduler.sleep) took a 50 ms step per 50 ms of its time: the phase (one
## for all shakes, from the game's start) went round 0, 1, 2, the offset
## along the view with it (0.05, 0, -0.05), and a shake's end (after its last
## step, or at once for less than 50 ms) set the offset to 0, whatever other
## shake still ran. The steps run here on the node's own timers, as the
## Scheduler's ran them: on the game clock, one list in start order (a step's
## next timer goes after the timers kept), each first counted in the frame
## after the one it was started in, before Main updates the game
## (process_priority -2, the battle's other timers' point: the legacy timers
## woke at the end of Main's frame).
##
## It exists only while the battle's scene runs it, and goes with it: no
## timer of the shake outlives the battle (the legacy ones went on shaking the
## floor after it); the offset goes to 0, and the phase takes the steps that
## were left, where the legacy steps would have left it for the next shake.

const STEP_MS := 50.0
const OFFSET := 0.05

## The shake's phase, from the game's start (Camera.mode).
static var _phase := 0
## The shake of the battle whose scene runs it (run_in); a weak reference, as
## the node goes with its scene.
static var _running: WeakRef = null

## A shake's next step.
class _Timer extends RefCounted:
	## Milliseconds left.
	var left := STEP_MS
	## The frame it was started in (Engine.get_process_frames()).
	var frame := 0
	## Steps left, this one included.
	var steps := 0

## The steps' timers, in the Scheduler's order.
var _timers: Array[_Timer] = []
## The offset along the view.
var _offset := 0.0


func _init() -> void:
	name = "CameraShake"
	process_priority = -2


## Makes the shake's node of a battle for its scene to run.
static func run_in(scene: BattleScene) -> CameraShake:
	var node := CameraShake.new()
	var nodes: Array[Node] = [node]
	scene.hold(nodes)
	_running = weakref(node)
	return node


static func _shaking() -> CameraShake:
	return _running.get_ref() as CameraShake if _running != null else null


## Shakes the camera for ms milliseconds (a step per 50).
static func shake(ms) -> void:
	var node := _shaking()
	assert(node != null, "CameraShake: a battle's scene runs the shake")
	if node == null:
		return
	var steps: int = int(ms) / int(STEP_MS)
	if steps == 0:
		node._offset = 0.0
		return
	node._start(steps)


## The camera's offset along the view (0 while no battle's scene shakes it).
static func offset() -> float:
	var node := _shaking()
	return node._offset if node != null else 0.0


func _start(steps: int) -> void:
	var timer := _Timer.new()
	timer.frame = Engine.get_process_frames()
	timer.steps = steps
	_timers.append(timer)


func _step(timer: _Timer) -> void:
	_phase = (_phase + 1) % 3
	_offset = [OFFSET, 0.0, -OFFSET][_phase]
	timer.steps -= 1
	if timer.steps == 0:
		_offset = 0.0
		return
	timer.left = STEP_MS
	timer.frame = Engine.get_process_frames()
	_timers.append(timer)


func _process(delta: float) -> void:
	if _timers.is_empty():
		return
	var ms: float = Main.frame_seconds(delta) * 1000.0
	var frame: int = Engine.get_process_frames()
	var current := _timers
	_timers = []
	var keep: Array[_Timer] = []
	for timer in current:
		if timer.frame < frame:
			timer.left -= ms
			if timer.left <= 0.0:
				_step(timer)
				continue
		keep.append(timer)
	keep.append_array(_timers)
	_timers = keep


func _notification(what: int) -> void:
	if what == NOTIFICATION_EXIT_TREE:
		for timer in _timers:
			_phase = (_phase + timer.steps) % 3
		_timers.clear()
		_offset = 0.0
