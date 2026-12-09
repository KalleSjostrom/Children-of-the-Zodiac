class_name BattleEffects
extends Node
## The card and enemy effects of a battle (step C of the battle, part 5;
## docs/ARCHITECTURE.md section 15): it runs the effects' packets (an
## EffectPacket each, its children) and the effects' timers. BattleScene.setup
## makes it for its battle's scene (run_in); the legacy code that starts a
## timer finds it with running(), and the battle's update runs the due
## actions first (run_due).
##
## The timers were the Scheduler's, on the game clock at the legacy's
## milliseconds:
## * the coroutines' sleeps (sleep): the image and slow systems' fades and
##   blinks (ImageParticleSystem, SlowParticleSystem: plainDestroy and the
##   particles' life decide the battle's waits, and plainDestroy draws from
##   ParticleSystem.rand) and a magic card's sounds (Card.playSound). The
##   legacy timers woke at the end of Main's frame (processTimers in a seeded
##   run, the SceneTree's timers after the nodes otherwise): the node counts
##   them first in the next frame (process_priority -2, after EnemyMotion,
##   which starts sounds at its attack frames), one list in start order as
##   the Scheduler's. A timer is first counted in the frame after the one it
##   was started in (an attack frame's sound starts it in EnemyMotion's pass,
##   a coroutine going on in this node's own pass, which the legacy counted
##   from the next processTimers);
## * the actions after a delay (after): an offense card's next system 400 ms
##   after the last one (0 ms for the others; BattleAnimation.nextSystem) and
##   a battle card's sound (BattleCard.playBattleSound, whose sound draws
##   J.randInt). The legacy Scheduler.after ran them before the frame's update
##   (Scheduler.process), when J.currentTimeMillis() (the integer game clock
##   in a seeded run) had passed their end; BattleScene.update runs them first
##   (run_due), on the same clock in the same frame: nothing between the two
##   draws from the generators they draw from or reads what they start (the
##   next system's packet draws from ParticleSystem.rand before the enemy's
##   systems step, as before).
##
## It exists only while the battle's scene runs it, and goes with it: no
## timer of the effects outlives the battle (the legacy ones went on after it:
## a next system was made and its card's sound played, a coroutine went on
## drawing, nothing drew them), and each packet's node hands its state back to
## its packet (EffectPacket.ended).

## The effects of the battle whose scene runs them (run_in); a weak reference,
## as the node goes with its scene.
static var _running: WeakRef = null

## A game-clock timer of the coroutines (sleep).
class _Timer extends RefCounted:
	signal timeout
	## Milliseconds left.
	var left: float = 0.0
	## The frame it was started in (Engine.get_process_frames()).
	var frame: int = 0

## The coroutines' timers, in the order they were started.
var _timers: Array[_Timer] = []
## The actions after a delay, in the order they were started: [end, action],
## the end on J.currentTimeMillis().
var _afters: Array = []


func _init() -> void:
	name = "BattleEffects"
	process_priority = -2


## Makes the effects' node of a battle for its scene to run; running() gives
## it from now on.
static func run_in(scene: BattleScene) -> BattleEffects:
	var effects := BattleEffects.new()
	var nodes: Array[Node] = [effects]
	scene.hold(nodes)
	_running = weakref(effects)
	return effects


## The effects of the battle being run (null when no battle's scene runs any).
static func running() -> BattleEffects:
	return _running.get_ref() as BattleEffects if _running != null else null


## Runs a packet's node (its systems, their delays and the step time not yet
## run: ParticleSystemPacket's state) until the packet lets it go or the scene
## goes.
func run_packet(systems: Array, delays: Dictionary, step_time: float) -> EffectPacket:
	var packet := EffectPacket.new()
	packet.setup(systems, delays, step_time)
	add_child(packet)
	return packet


## A signal emitted when ms milliseconds of the game clock have passed, for
## the effects' coroutines (the legacy Scheduler.sleep).
func sleep(ms: float) -> Signal:
	var timer := _Timer.new()
	timer.left = maxf(ms, 0.0)
	timer.frame = Engine.get_process_frames()
	_timers.append(timer)
	return timer.timeout


## Calls action once ms milliseconds have passed on J.currentTimeMillis(),
## in run_due (the legacy Scheduler.after).
func after(ms: float, action: Callable) -> void:
	_afters.append([J.currentTimeMillis() + ms, action])


## Runs the actions whose end has passed, in the order they were started;
## those they start wait for the next call (Scheduler.process). The battle's
## update calls it first.
func run_due() -> void:
	if _afters.is_empty():
		return
	var now: int = J.currentTimeMillis()
	var current := _afters
	_afters = []
	var keep: Array = []
	for pending in current:
		if now >= pending[0]:
			(pending[1] as Callable).call()
		else:
			keep.append(pending)
	keep.append_array(_afters)
	_afters = keep


## The coroutines' timers: those that run out wake their coroutines; timers
## started in this frame wait for the next (Scheduler.processTimers).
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
				timer.timeout.emit()
				continue
		keep.append(timer)
	keep.append_array(_timers)
	_timers = keep
