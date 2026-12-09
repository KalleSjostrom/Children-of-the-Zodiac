class_name EffectPacket
extends Node
## A card's or an enemy's effect while a battle runs it (step C of the battle,
## part 5; docs/ARCHITECTURE.md section 15): the time of its packet's
## particle systems. Each system starts after its delay, then runs its laws in
## steps of the original's 30 a second (Values.originalFrameStep: a 33 ms step
## every other frame at 60) for the game time the packet runs (decision 6, as
## plan 6.12 applied it); a system the GPU draws also counts the game time it
## ran (its view's time, ParticleSystem.gpu_state). A system with a ready time
## (readModeDelayTime) is ready when it has passed.
##
## Its legacy part (ParticleSystemPacket) makes it when the packet joins its
## list (startNode: BattleEffects.run_packet) and calls step() where the
## legacy stepped (BattleAnimation.update, BattleEnemy.update: option C of
## plan 9.4), and the particles draw from ParticleSystem.rand between the
## logic's own draws; the systems keep their laws (ParticleSystem.update).
## The battle's logic waits on its signals (step C's part 7: the legacy reads
## isDestroyed, isReady and isDead right after the step), which step()
## emits at its end, every step, in the order the reads were: impact (every
## system destroyed), ready_for_next (every system ready), finished (every
## system dead), each once. A wait is checked only while something waits on
## it: the first ready check of a system with a ready time starts that time
## (ParticleSystem.isReady), and the enemy's packets were never asked. The
## ready time was a Scheduler.after (J.currentTimeMillis(), the integer game
## clock in a seeded run, run before the update): its end is read where the
## system asks (is_ready_done), the same answer on the same frames. The packet
## lets go of the node when it leaves its list (dead, cleared:
## ParticleSystemPacket.release), else it goes with the battle's scene; it
## hands the state back then (ended).

## Emitted when the node goes, while it can still be read: the packet and its
## systems take back their state.
signal ended
## Every system of the packet has been destroyed: the effect hits (its damage,
## its texts).
signal impact
## Every system of the packet is ready for the next card's.
signal ready_for_next
## Every system of the packet is dead: it can go.
signal finished

## A system's time.
class _SystemTime extends RefCounted:
	## Milliseconds left before it starts (the legacy int).
	var delay: int = 0
	## Seconds of game time since it started (gpu_age), since its view last
	## took it (gpu_elapsed), and that its steps ran (gpu_stepped).
	var age: float = 0.0
	var elapsed: float = 0.0
	var stepped: float = 0.0
	## The end of its ready time (J.currentTimeMillis()); none while negative.
	var ready_at: float = -1.0

## The packet's systems, in its order, and each one's time.
var _systems: Array = []
var _times: Dictionary = {}
## Milliseconds of game time not run in steps yet.
var _step_time: float = 0.0
## Whether impact, ready_for_next and finished were emitted.
var _hit: bool = false
var _ready: bool = false
var _finished: bool = false


func _init() -> void:
	name = "EffectPacket"


## Takes over the packet's state (BattleEffects.run_packet): its systems, their
## delays and the step time not run yet; each system's own times (a ready
## time passed before: readyModeDone).
func setup(systems: Array, delays: Dictionary, step_time: float) -> void:
	_systems = systems
	_step_time = step_time
	for system in systems:
		var t := _SystemTime.new()
		t.delay = delays[system]
		t.age = system.gpu_age
		t.elapsed = system.gpu_elapsed
		t.stepped = system.gpu_stepped
		if system.readyModeDone:
			t.ready_at = 0.0
		_times[system] = t


## A step for the frame's game time (ParticleSystemPacket.update), then the
## waits' signals (impact, ready_for_next, finished).
func step() -> void:
	_advance()
	_emit_waits()


## The GPU systems that started count the frame's game time; then, once a
## step of the original's is due, the systems that started run it, and the
## others count it off their delays.
func _advance() -> void:
	var seconds: float = Main.current_frame_seconds()
	for system in _systems:
		var t: _SystemTime = _times[system]
		if system.gpu and t.delay <= 0:
			t.elapsed += seconds
			t.age += seconds
	_step_time += seconds * 1000
	var dt: float = Values.originalFrameStep(_step_time)
	if dt == 0:
		return
	_step_time -= dt
	var step_seconds: float = dt / 1000.0
	for system in _systems:
		var t: _SystemTime = _times[system]
		if t.delay <= 0:
			t.stepped += step_seconds
			system.update(step_seconds)
		else:
			t.delay = int(t.delay - step_seconds * 1000)


## The waits after a step, as the legacy read them (ParticleSystemPacket's
## isDestroyed, isReady and isDead): each system in order until one is not
## (a system with a ready time starts it at its first ready check).
func _emit_waits() -> void:
	if not _hit and not impact.get_connections().is_empty() and _all_systems(&"isDestroyed"):
		_hit = true
		impact.emit()
	if not _ready and not ready_for_next.get_connections().is_empty() and _all_systems(&"isReady"):
		_ready = true
		ready_for_next.emit()
	if not _finished and not finished.get_connections().is_empty() and _all_systems(&"isDead"):
		_finished = true
		finished.emit()


## Whether the check is true of every system, asked in order until one is not.
func _all_systems(check: StringName) -> bool:
	for system in _systems:
		if not system.call(check):
			return false
	return true


## Milliseconds left before the system starts (drawn once 0 or less).
func delay_of(system) -> int:
	return _times[system].delay


## The system's game time since it started, and that its steps ran (seconds).
func age_of(system) -> float:
	return _times[system].age


func stepped_of(system) -> float:
	return _times[system].stepped


## The system's game time since its view last took it (seconds), from now on
## counted from 0.
func take_elapsed(system) -> float:
	var t: _SystemTime = _times[system]
	var elapsed: float = t.elapsed
	t.elapsed = 0.0
	return elapsed


## Starts the system's ready time of ms milliseconds (J.currentTimeMillis()).
func start_ready(system, ms: int) -> void:
	_times[system].ready_at = J.currentTimeMillis() + ms


## Whether the system's ready time has passed.
func is_ready_done(system) -> bool:
	var at: float = _times[system].ready_at
	return at >= 0.0 and J.currentTimeMillis() >= at


## The step time not run yet (ms).
func step_time() -> float:
	return _step_time


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		ended.emit()
