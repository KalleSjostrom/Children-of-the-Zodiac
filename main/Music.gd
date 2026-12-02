extends Node
## The music: the autoload Music (project.godot's [autoload];
## ARCHITECTURE section 18, plan 9.3). It makes the tracks (MusicTrack), owns
## their players on the Music bus and advances their fades every frame on the
## game clock (Main calls tick, where the frame's order has it). The policy,
## which mode keeps, fades, pauses or stops which track and when, is the
## legacy modes' (GameMode, the battle's starters, the cutscenes' time line)
## until step C. The sound effects are SoundPlayer's, on the SFX bus.
##
## Buses (res://default_bus_layout.tres): Master, with Music and SFX sending
## to it, each at 0 dB (the volumes the game had on Master).

## The bus of the music players.
const BUS := &"Music"

## The tracks with a player or a fade running, in the order they got one
## (the order their fades advance and end in, as the original's list).
var _tracks: Array[MusicTrack] = []
## The track whose fade last started, by file ("" for the tracks without a
## file): a new fade of the file ends that one first.
var _fades: Dictionary = {}
## The tracks made, for their audio log numbers.
var _count := 0


## A track of the given name (res/Music/<name>1.ogg and, if there is one,
## <name>2.ogg); silent when there is no such file ("No Music", a missing
## name: a warning unless the name is "" or "No Music").
func open(track_name: String) -> MusicTrack:
	var intro: String = GameResourceLoader.resolve(Values.Music + track_name + "1.ogg")
	if intro == "" and track_name != "" and track_name != "No Music":
		push_warning("The song " + track_name + "1.ogg does not exist")
	var loop: String = GameResourceLoader.resolve(Values.Music + track_name + "2.ogg")
	if loop == "":
		loop = intro
	_count += 1
	var track := MusicTrack.new(track_name, intro, loop, _count)
	AudioLog.music("open", track_name, track.id, "" if intro != "" else "missing")
	return track


## Advances every fade by elapsed_ms of game time (Main, every frame).
func tick(elapsed_ms: float) -> void:
	for track: MusicTrack in _tracks.duplicate():
		track.advance(elapsed_ms)


## Stops every track (at the player's quit and when the window closes).
func stop_all() -> void:
	AudioLog.music("stop-all", "", 0, "n=%d" % _tracks.size())
	for track: MusicTrack in _tracks.duplicate():
		track.stop()


## For MusicTrack: a new player for the track, on the Music bus.
func make_player(track_name: String) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = "Music_" + track_name.validate_node_name()
	player.bus = BUS
	add_child(player)
	return player


## For MusicTrack: the stream of a track: the intro once, then the loop part
## looped (an AudioStreamInteractive of two clips with a transition from the
## intro's end to the loop's start, no fade, which play queues); the intro
## looped when it is the only part.
##
## Not the clip's auto advance: it starts the next clip up to a mix chunk
## before the end (13 ms of the two at once, measured); the queued
## transition starts the loop within about 2 ms of the intro's end (the
## decoder's last samples). Not an AudioStreamPlaylist: it joins exactly but
## ends its last stream after that stream's length, looping or not (plan
## 9.3, "Results of the audio part").
func stream_for(intro_path: String, loop_path: String) -> AudioStream:
	if loop_path == intro_path:
		return _ogg(intro_path, true)
	var stream := AudioStreamInteractive.new()
	stream.clip_count = 2
	stream.set_clip_name(0, &"intro")
	stream.set_clip_stream(0, _ogg(intro_path, false))
	stream.set_clip_name(1, &"loop")
	stream.set_clip_stream(1, _ogg(loop_path, true))
	stream.initial_clip = 0
	stream.add_transition(0, 1, AudioStreamInteractive.TRANSITION_FROM_TIME_END,
			AudioStreamInteractive.TRANSITION_TO_TIME_START, AudioStreamInteractive.FADE_DISABLED, 0.0)
	return stream


## For MusicTrack: plays the player's stream from its beginning; with an
## intro and a loop part the change to the loop is queued (stream_for).
func start(player: AudioStreamPlayer) -> void:
	player.play()
	var playback := player.get_stream_playback() as AudioStreamPlaybackInteractive
	if playback != null:
		playback.switch_to_clip(1)


## For MusicTrack: the track whose fade last started for the file, or null.
func fade_of(path: String) -> MusicTrack:
	return _fades.get(path)


## For MusicTrack: track's fade is the file's now.
func set_fade_of(path: String, track: MusicTrack) -> void:
	_fades[path] = track


## For MusicTrack: track has a player or a fade (added once, at the end).
func add_track(track: MusicTrack) -> void:
	if not _tracks.has(track):
		_tracks.append(track)


## For MusicTrack: track stopped.
func remove_track(track: MusicTrack) -> void:
	_tracks.erase(track)


## A copy of the Ogg file's stream (a loaded resource is shared), looping or not.
func _ogg(path: String, loop: bool) -> AudioStream:
	var stream: AudioStream = load(path)
	if stream is AudioStreamOggVorbis:
		stream = stream.duplicate()
		stream.loop = loop
	return stream
