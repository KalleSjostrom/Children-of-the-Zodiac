class_name AudioLog
extends RefCounted
## Dev only: with --audio-log (Main) every music and sound call is printed to
## the log, one line each, so that two runs can be compared (parity cases run
## --mute, which makes no music player at all; plan 9.3, "the audio log"):
##
##   [audio] t=<ms> music <event> "<track>" #<id> [<key>=<value> ...]
##   [audio] t=<ms> sound "<name>" vol=<volume>
##   [audio] t=<ms> sound-missing "<name>"
##
## t is the game clock (J.currentTimeMillis: the clock Scheduler reads; in a
## --seed run the game time, else the wall clock), id numbers the music
## players in the order they were made. The music events: open (a player for
## the track; "missing" when the track has no file), play, fade (in or out:
## ms, target, then: what happens at its end, vol: the volume it starts from),
## fade-same (asked for the volume it has: no fade, only its "then"),
## fade-end (vol: the volume it ends at; cut=1 when another fade of the same
## track ended it), pause, resume, kill (live=0: the player was gone
## already), loop (the intro ended and the loop part started) and stop-all.

## True with --audio-log (Main).
static var enabled := false

## The "then" of a fade by SoundValues' play mode.
const THEN := {-1: "normal", 0: "resume", 1: "pause", 2: "kill"}


## A music event of player id playing track; details are "key=value" pairs.
static func music(event: String, track: String, id: int, details: String = "") -> void:
	if not enabled:
		return
	var line := "[audio] t=%d music %s \"%s\" #%d" % [J.currentTimeMillis(), event, track, id]
	if details != "":
		line += " " + details
	print(line)


## A sound effect that plays at volume (missing: no file of that name).
static func sound(sound_name: String, volume: float, missing := false) -> void:
	if not enabled:
		return
	if missing:
		print("[audio] t=%d sound-missing \"%s\"" % [J.currentTimeMillis(), sound_name])
	else:
		print("[audio] t=%d sound \"%s\" vol=%.4f" % [J.currentTimeMillis(), sound_name, volume])


## The text of a fade's "then" (SoundValues.NORMAL … KILL_MUSIC_ON_FADE_DOWN).
static func then_name(play_mode: int) -> String:
	return THEN.get(play_mode, str(play_mode))
