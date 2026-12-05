class_name EnemyMotion
extends Node
## The motion of a battle's enemy (step C of the battle, part 4;
## docs/ARCHITECTURE.md section 15): its attacks' frames (the timeline the
## battle waits on: the hit frame and the attack's end), its shake, its rise,
## its colour's recovery after a hit and its slice. Its legacy part
## (BattleEnemy.startNodes) makes it for the battle's scene to run
## (BattleScene.hold); the part starts the motions (attack, shake, rise,
## changeColor, slice), does each attack frame's work when it starts, and
## reads the offsets, the height, the colour and the slice to draw.
##
## The legacy ran these as coroutines on Scheduler.sleep, sharing one list of
## timers: they run here as coroutines on the node's own timers (sleep), on
## the game clock at the legacy's milliseconds, in the same order. The legacy
## timers woke at the end of Main's frame (in a seeded run; the SceneTree's
## timers after the nodes otherwise); the node steps its timers first in the
## frame (process_priority -2: before the slides, which an attack frame shows
## and hides), the same point, with the same subtractions: a timer started in
## a frame is first counted in the next pass, one started in a pass (a frame's
## work, a coroutine going on) in the pass after. The slice's end is the
## legacy's Scheduler.after (J.currentTimeMillis(), the integer game clock in
## a seeded run, read before the frame's update): it is read where the draw
## asks (isSlicing). Its own step is the draw's (stepSlice, option C of plan
## 9.4). The legacy attack frames subtracted the time a frame's work took
## from its sleep (real milliseconds in a normal run, 0 on a seeded run's
## clock); the node's timers count the frames' game time, which holds it.
##
## It exists only while the battle's scene runs it; when it goes, its
## coroutines stop (an attack's frames left, a shake, a rise: the legacy ones
## went on after the battle, where nothing showed them) and the part takes
## back its state (ended), the colour at its end when it was recovering, as
## the legacy recovery ended after the battle.

## Emitted when the node goes, while it can still be read: the part takes
## back its state.
signal ended

## A game-clock timer of the node (sleep).
class _Timer extends RefCounted:
	signal timeout
	var left: float = 0.0

## How far a shake moves the enemy from side to side.
const SHAKE := 0.05
## A shake's step, a rise's step and a colour recovery's step (milliseconds:
## the legacy sleeps; the rise's is int(LOGIC_INTERVAL), a step a frame at 60
## frames a second).
const SHAKE_MS := 50
const RISE_MS := 16
const COLOUR_MS := 30
## How far the colour recovers a step (of the way from the hit's colour).
const COLOUR_STEP := 0.02
## A slice: how long it shows (ms), its alpha at the start and its fade a draw
## (3 over 1500 ms of 60 draws a second), and the upper half's acceleration a
## draw (BattleEnemy.XS_ACC × INTERVAL).
const SLICE_MS := 1500
const SLICE_LIFE := 2.5
const SLICE_FADE := 3 / (1500.0 / (1000.0 / 60))
const SLICE_ACC := 0.00003 * (1000.0 / 60)

## The shake's offsets (BattleEnemy.shakeoffx, shakeoffy) and its cycle.
var shake_x: float = 0.0
var shake_y: float = 0.0
var shake_mode: int = 0
## How far the enemy has risen (BattleEnemy.risey).
var rise_y: float = 0.0
## The colour the enemy is drawn in (BattleEnemy.usedColor) and its recovery:
## from the hit's colour along the vector to the enemy's own.
var colour: Array = [1.0, 1.0, 1.0, 1.0]
var colour_source: Array = []
var colour_vector: Array = []
var colour_time: float = 0.0
## The slice: its alpha, the upper half's offset and speed.
var slice_life: float = 0.0
var slice_xs: float = 0.0
var slice_speed: float = 0.0

## The timers, in the order they wake (Scheduler.processTimers' order).
var _timers: Array[_Timer] = []
## The colour recoveries running (a hit during one starts another).
var _recovering: int = 0
## Whether a slice shows, and the end of each slice started
## (J.currentTimeMillis()).
var _slicing: bool = false
var _slice_ends: Array[int] = []


func _init() -> void:
	name = "EnemyMotion"
	process_priority = -2


## Takes over the part's state (BattleEnemy.startNodes).
func setup(p_shake_x: float, p_shake_y: float, p_shake_mode: int, p_rise_y: float,
		p_colour: Array, p_slicing: bool, p_slice_life: float, p_slice_xs: float,
		p_slice_speed: float) -> void:
	shake_x = p_shake_x
	shake_y = p_shake_y
	shake_mode = p_shake_mode
	rise_y = p_rise_y
	colour = p_colour.duplicate()
	_slicing = p_slicing
	slice_life = p_slice_life
	slice_xs = p_slice_xs
	slice_speed = p_slice_speed


## A signal emitted when ms milliseconds of the game clock have passed, for
## the node's coroutines (the legacy Scheduler.sleep).
func sleep(ms: float) -> Signal:
	var timer := _Timer.new()
	timer.left = maxf(ms, 0.0)
	_timers.append(timer)
	return timer.timeout


## The timers' step: those that run out wake their coroutines; timers started
## meanwhile wait for the next pass (Scheduler.processTimers).
func _process(delta: float) -> void:
	if _timers.is_empty():
		return
	var ms: float = Main.frame_seconds(delta) * 1000.0
	var current := _timers
	_timers = []
	var keep: Array[_Timer] = []
	for timer in current:
		timer.left -= ms
		if timer.left <= 0.0:
			timer.timeout.emit()
		else:
			keep.append(timer)
	keep.append_array(_timers)
	_timers = keep


## An attack's frames (a coroutine; BattleEnemy.attack awaits it): each frame
## starts (on_frame with its index) when the one before it has lasted its
## time; the first at once, and one after a frame with no time (0 or less) at
## once too. Returns when the last has lasted its time.
func play_frames(times: PackedInt32Array, on_frame: Callable) -> void:
	for i in times.size():
		on_frame.call(i)
		if times[i] > 0:
			await sleep(times[i])


## Shakes the enemy from side to side for time ms (a coroutine): a step every
## 50 ms through the cycle right, middle, left; still at the end. Shakes at
## once share the cycle (BattleEnemy.shakeit).
func shake(time) -> void:
	for j in int(time) / SHAKE_MS:
		await sleep(SHAKE_MS)
		shake_mode = (shake_mode + 1) % 3
		match shake_mode:
			0: shake_x = SHAKE
			1: shake_x = 0
			2: shake_x = -SHAKE
	shake_x = 0
	shake_y = 0


## Raises the enemy over time ms (a coroutine): its speed grows by speed a
## step for the first half and falls back to nothing in the second, so it
## stays up (BattleEnemy.rise). A step now and one every 16 ms.
func rise(time, speed) -> void:
	var rise_speed: float = 0.0
	var total: int = 0
	while total < time / 2.0:
		rise_speed += speed
		rise_y += rise_speed
		total += RISE_MS
		await sleep(RISE_MS)
	while total < time:
		rise_speed -= speed
		rise_y += rise_speed
		total += RISE_MS
		await sleep(RISE_MS)


## The enemy takes the hit's colour and recovers to base (a coroutine; a hit
## during a recovery starts another, which shares its steps: it recovers
## faster, BattleEnemy.changeColor).
func change_colour(new_colour: Array, base: Array) -> void:
	colour_time = 0
	colour_source = new_colour
	colour = new_colour.duplicate()
	colour_vector = Utils3D.createVector(new_colour, base)
	_recovering += 1
	# The legacy distance is the red component's alone (calcDistance's size 1).
	while Utils3D.calcDistance(colour, base, 1) > 0.01:
		colour_time += COLOUR_STEP
		for i in 3:
			colour[i] = colour_source[i] + colour_vector[i] * colour_time
		await sleep(COLOUR_MS)
	colour = base.duplicate()
	_recovering -= 1


## Starts a slice: the upper half slides off while the enemy fades, for
## 1500 ms (J.currentTimeMillis(), BattleEnemy.slice).
func slice() -> void:
	_expireSlices()
	slice_xs = 0
	slice_speed = 0
	_slicing = true
	slice_life = SLICE_LIFE
	_slice_ends.append(J.currentTimeMillis() + SLICE_MS)


## Whether a slice shows: each slice's end stops the slicing (the first end
## cuts a later slice short, as the legacy's Scheduler.after did), read on its
## clock where the draw asks (the legacy callback ran before the update).
func isSlicing() -> bool:
	_expireSlices()
	return _slicing


func _expireSlices() -> void:
	var now: int = J.currentTimeMillis()
	var left: Array[int] = []
	for end in _slice_ends:
		if now < end:
			left.append(end)
	if left.size() < _slice_ends.size():
		_slicing = false
	_slice_ends = left


## A step of the slice for the frame's game time, from the draw where the
## legacy stepped it (BattleEnemy.draw and _show_slice): the fade and the
## upper half's slide, a draw's worth at 60 draws a second.
func stepSlice() -> void:
	var draws: float = Main.current_frame_seconds() * Values.FPS
	slice_life -= SLICE_FADE * draws
	slice_speed += SLICE_ACC * draws
	slice_xs -= slice_speed * draws


## Whether a colour recovery was still running (the part takes the enemy's own
## colour back then, the legacy recovery's end).
func isRecovering() -> bool:
	return _recovering > 0


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		ended.emit()
