class_name SpoilsSteps
extends Node
## The steps of a battle's spoils screen (step C of the battle, part 4;
## docs/ARCHITECTURE.md section 15): 200 ms after the screen comes, then
## every 700 ms, the screen shows its next line (the gold and experience, then
## each party member's bar), and checks every 70 ms while it is paused (all
## shown) until it is done (Cross past the last step). Its legacy part
## (SpoilsScreen.startSteps) makes it, pauses and stops it, and takes each step
## (stepped); the screen's Cross reads the step it reached.
##
## It replaces a Scheduler.every tick (the Java thread's sleeps), which ran
## before the frame's update: it counts first in the frame
## (process_priority -1), the same point, with the same milliseconds and
## subtractions (the game clock's step, Main.frame_seconds), from the frame
## after the screen came. It runs only while the battle's scene runs it
## (BattleScene.hold) and frees itself when the screen is done; when the scene
## goes first it stops (the legacy tick stayed in the Scheduler's list).

## The screen takes its next step (SpoilsScreen.next).
signal stepped

## The first step's wait, a step's and a check's while paused (ms).
const FIRST_MS := 200.0
const STEP_MS := 700.0
const PAUSED_MS := 70.0

## Set by the screen: all its lines shown (it checks for done every 70 ms), or
## done (Cross past the last step: it stops).
var paused: bool = false
var done: bool = false

## The wait left, and whether its end is a step (else a check while paused).
var _wait: float = FIRST_MS
var _pending_step: bool = false


func _init() -> void:
	name = "SpoilsSteps"
	process_priority = -1


func _process(delta: float) -> void:
	_wait -= Main.frame_seconds(delta) * 1000.0
	if _wait > 0:
		return
	if _pending_step:
		_pending_step = false
		stepped.emit()
	if done:
		set_process(false)
		queue_free()
		return
	if paused:
		_wait += PAUSED_MS
	else:
		_wait += STEP_MS
		_pending_step = true
	if _wait < 0:
		_wait = 0
