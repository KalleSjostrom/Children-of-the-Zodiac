class_name MusicTrack
extends RefCounted
## A piece of music: res/Music/<name>1.ogg played once, then <name>2.ogg
## looped without a gap (a track without a second part loops its first).
## Made by the Music autoload (Music.open), which owns its player on the Music
## bus and advances its fades every frame (ARCHITECTURE section 18).
##
## The legacy modes keep a track as their music (GameMode.oggPlayer) and
## drive it with GameMode's policy (plan 9.3): play, fade, stop. A track
## outlives its player: a stopped track still answers, plays nothing and can
## be faded (the policy does both).
##
## A fade is the original's law, `volume ± step × (1 + 2 × volume)` with
## step = 50 / (0.9 × ms) per 100 ms of game time: the volume and the end
## (when the target was reached, at a 100 ms step: then the "then" action)
## are the steps' exactly; what is heard follows the law's curve every frame
## instead of standing still between the steps.

## What happens when a fade ends (SoundValues' play modes, which the
## cutscene data uses too): nothing, play again, pause, stop.
enum Then { NORMAL = -1, RESUME = 0, PAUSE = 1, STOP = 2 }

## The game time of a fade's step (ms).
const STEP_MS := 100.0

## The name the track was opened with (main.bank's "music").
var track_name := ""
## The volume (0 … about 1; the game's full volume is Values.MAX_VOLUME, a
## fade in may end a step past its target, as the original's did).
var volume := Values.MAX_VOLUME
## Made with volume 0 (set_initial_volume): starts paused; its volume stays,
## so a later RESUME (after the menu) plays it (the original's).
var muted := false
## The audio log's number of the track (Music.open).
var id := 0

var _intro_path := "" # "" when the track has no file
var _loop_path := "" # the intro's when there is no second part
var _player: AudioStreamPlayer
var _paused := false
var _fading := false
var _fading_in := false
var _fading_out := false
var _step := 0.0 # the law's step (0: the fade jumps at its first step)
var _target := 0.0
var _then: int = Then.NORMAL
var _accum := 0.0 # game time since the last step (ms)


func _init(p_name: String, intro_path: String, loop_path: String, p_id: int) -> void:
	track_name = p_name
	_intro_path = intro_path
	_loop_path = loop_path
	id = p_id


## True when the track has a file (a name without one makes a silent track).
func has_file() -> bool:
	return _intro_path != ""


## A volume to start with (main.bank's "musicVolume"); 0 mutes the track.
func set_initial_volume(p_volume: float) -> void:
	if p_volume == 0:
		muted = true
		_fading_in = false
		_fading_out = false
	else:
		volume = p_volume


## Starts the track from its beginning: playing when begin (and not muted),
## else paused (a later fade's RESUME plays it).
func play(begin: bool) -> void:
	_open()
	AudioLog.music("play", track_name, id, "begin=%d muted=%d vol=%.4f player=%d"
			% [int(begin), int(muted), volume, int(_player != null)])
	if _player != null:
		_player.stream = Music.stream_for(_intro_path, _loop_path)
		Music.start(_player)
		_paused = not (begin and not muted)
		_player.stream_paused = _paused
	_apply(volume)


## Fades to target over about ms (in or out), then does then (Then). A fade
## of the track's file that is still running, this track's or another's,
## ends first (with its own then). A target equal to the volume fades
## nothing: only then's RESUME, PAUSE or STOP happens.
func fade(fade_in: bool, ms: int, target: float, then: int) -> void:
	if target != volume:
		var running: MusicTrack = Music.fade_of(_intro_path)
		if running != null and running._fading:
			running._finish_fade(true)
		Music.set_fade_of(_intro_path, self)
		AudioLog.music("fade", track_name, id, "%s ms=%d target=%.4f then=%s vol=%.4f"
				% ["in" if fade_in else "out", ms, target, AudioLog.then_name(then), volume])
		_fading_in = fade_in
		_fading_out = not fade_in
		_step = 0.0 if ms == 0 else 50.0 / (ms * 0.9)
		_target = target
		_then = then
		_accum = 0.0
		_fading = true
		_check_resume(then)
		Music.add_track(self)
	else:
		AudioLog.music("fade-same", track_name, id, "then=%s vol=%.4f"
				% [AudioLog.then_name(then), volume])
		_check_resume(then)
		_check_pause(then)
		_check_stop(then)


## Stops the track for good and frees its player.
func stop() -> void:
	AudioLog.music("kill", track_name, id, "live=%d" % int(_player != null))
	_fading = false
	if _player != null:
		_player.stop()
		_player.queue_free()
		_player = null
	Music.remove_track(self)


func is_fading() -> bool:
	return _fading_in or _fading_out


## True from a fade out's start until it ended (GameMode waits for it).
func is_fading_down() -> bool:
	return _fading_out


## Advances the fade by elapsed_ms of game time (Music.tick, every frame).
func advance(elapsed_ms: float) -> void:
	if not _fading:
		return
	_accum += elapsed_ms
	while _fading and _accum >= STEP_MS:
		_accum -= STEP_MS
		if not _reached() and is_fading():
			volume = _next_volume()
			_apply(volume)
		else:
			_finish_fade()
	if _fading:
		_apply(_heard())


## The player's volume: what is heard of volume (nothing below 0).
func _apply(v: float) -> void:
	if _player != null:
		_player.volume_db = linear_to_db(maxf(v, 0.0))


## The volume between two steps: the law's curve from this step's volume to
## the next one's ((1 + 2 × volume) changes by the factor 1 ± 2 × step every
## 100 ms), or this step's volume when the next step ends the fade.
func _heard() -> float:
	if _reached() or not is_fading() or _step == 0.0:
		return volume
	var t := _accum / STEP_MS
	var factor := 1.0 + (2.0 if _fading_in else -2.0) * _step
	if factor <= 0.0:
		# A fade shorter than about 111 ms: straight to the next step.
		return lerpf(volume, _next_volume(), t)
	return ((1.0 + 2.0 * volume) * pow(factor, t) - 1.0) / 2.0


## The volume after the next step (the original's _incrementVolume).
func _next_volume() -> float:
	if _step == 0.0:
		return _target if _fading_in else 0.0
	var sign := 1.0 if _fading_in else -1.0
	return volume + sign * (_step * (1.0 + volume * 2.0))


func _reached() -> bool:
	if _fading_in:
		return volume >= _target
	elif _fading_out:
		return volume <= _target
	return false


func _finish_fade(cut := false) -> void:
	_fading = false
	AudioLog.music("fade-end", track_name, id, "vol=%.4f%s" % [volume, " cut=1" if cut else ""])
	_apply(volume)
	_check_pause(_then)
	_check_stop(_then)
	_fading_out = false
	_fading_in = false


func _open() -> void:
	if _player != null or _intro_path == "":
		return
	_player = Music.make_player(track_name)
	_player.volume_db = linear_to_db(0.0)
	Music.add_track(self)


func _check_resume(then: int) -> void:
	if then == Then.RESUME and _player != null and (_paused or not _player.playing):
		AudioLog.music("resume", track_name, id, "vol=%.4f" % volume)
		_apply(volume)
		_paused = false
		_player.stream_paused = false
		if not _player.playing:
			Music.start(_player)


func _check_pause(then: int) -> void:
	if then == Then.PAUSE and _player != null and not _paused:
		AudioLog.music("pause", track_name, id, "vol=%.4f" % volume)
		_apply(volume)
		_paused = true
		_player.stream_paused = true


func _check_stop(then: int) -> void:
	if then == Then.STOP:
		stop()
