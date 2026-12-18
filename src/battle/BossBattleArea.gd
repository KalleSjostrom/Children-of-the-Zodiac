class_name BossBattleArea
extends GameMode
## Port of battle.BossBattleArea: a game mode that only holds a (boss) battle.
## Implements the BattleStarter interface (duck typed).
##
## Port note: the Java area also ran a background weather (its "particles"
## entry, battleBacks.*); no place has one, and it is removed (phase 5's
## dungeon part).

var dialog = null
var card = null
var _draw_state: DrawState = null
var bm = null
var subGameModeInitiated: bool = false


## Java init(HashMap info): creates and starts the battle.
func init(name, lab = null, hinders = null):
	var info = name
	initGameMode(info, Values.DETECT_ALL)
	enterBattle(info)
	logicLoading = false


## Updates the battle.
func update(elapsedTime: float):
	bm.update(elapsedTime)
	super.update(elapsedTime)


## Java enterBattle(HashMap info): starts battling (the music is replaced by
## "No Music" for the battle manager).
func enterBattle(boss, bossName = null):
	var info = boss
	bm = BattleManager.new()
	bm.setBattleStarter(self)
	var newInfo = {}

	for s in info.keys():
		if s != "music":
			newInfo[s] = info.get(s)
		else:
			newInfo["music"] = "No Music"

	bm.init(newInfo)
	subGameModeInitiated = false


## Step C of the battle: the battle's scene is this mode's (BattleScene).
func create_scene() -> Node:
	return bm.battleScene


## Port fix (as Labyrinth's): the battle refers back to its starter
## (BattleManager.starter), and reference counting cannot free that cycle, so
## a boss area stayed in memory with its battle and the battle's scene (an
## orphan node until the game quit). The reference back is dropped when the
## area is left; not when it is suspended for the menu.
func finishOff() -> void:
	super.finishOff()
	if not isSuspended():
		_releaseBackReferences()


## Also when the debug console jumps away (Game.jump_to skips finishOff).
func exitWithoutFading(p_mode: int) -> void:
	super.exitWithoutFading(p_mode)
	if p_mode == Values.EXIT:
		_releaseBackReferences()


func _releaseBackReferences() -> void:
	if bm != null:
		bm.starter = null


## Ends the game: fades out and sets the next place to the game over screen.
func gameOver():
	exit("Game Over Screen", true)


## Java overloads exit(String next, boolean fadeBattleMusic) (BattleStarter)
## and the inherited GameMode.exit(int mode).
func exit(next = null, fadeBattleMusic = null):
	if next is int:
		super.exit(next)
		return
	if not isFading():
		if fadeBattleMusic and bm != null and bm is BattleManager:
			bm.setMusicMode(
					SoundValues.FADE_OUT, 4000,
					SoundValues.ALL_THE_WAY, SoundValues.KILL_MUSIC_ON_FADE_DOWN)
		setFadeOutSpeed(0.01)
		nextPlace = next
		super.exit(Values.EXIT)


## Draws the battle and the dialog. Phase 5's dungeon and UI parts: the
## battle's 3D (the area draws nothing else in 3D), then the area's 2D (the
## dialog, the card's info, the battle's top layer), in the area's drawing
## state (draw_state).
func draw(g, alpha = null):
	var st := draw_state()
	assert(g.state == st, "BossBattleArea: the frame's drawing state is the area's")
	if not subGameModeInitiated:
		bm.init_draw(st)
		subGameModeInitiated = true
	bm.draw_with(st)

	# The 2D projection (Java's GameEventListener.setRenderModeNow).
	st.view = Transform3D.IDENTITY
	st.set_projection(false)
	if dialog != null:
		st.set_grey(1)
		Dialog.getDialog().draw(st)
		if card != null:
			DeckPage.drawCardInfo(st, card, 530)
	bm.drawTopLayer(st)
	super.draw(g)


## The area's drawing state (phase 5's UI part, decision 4): the battle's and
## the area's 2D draw in it, and so does what g draws in its frames
## (g.state); it lives from frame to frame.
func draw_state() -> DrawState:
	if _draw_state == null:
		_draw_state = DrawState.new()
	return _draw_state


func setNextPlace(next):
	self.nextPlace = next


## Used by the Game autoload to check what to initialize next.
func checkNextPlace():
	return nextPlace


func exitLabyrinth(exitMode):
	super.exit(exitMode)


## Java overloads:
##   drawDialog(String first, String second)
##   drawDialog(boolean firstDialogImage, String name, String first, String second)
##   drawDialog(DialogSequence dia)
func drawDialog(firstDialogImage, name = null, first = null, second = null, whisper = null):
	if firstDialogImage is bool:
		drawDialog(DialogSequence.new(name, first, second, firstDialogImage, false))
	elif name != null:
		drawDialog(DialogSequence.new(firstDialogImage, name))
	else:
		dialog = firstDialogImage
		Dialog.getDialog().setDS(dialog)


func exitDialog():
	if dialog != null:
		dialog = null
		card = null


func leaveBattle():
	pass


func notifySwitchMusic(p_music, fadeSpeed):
	super.switchMusic(p_music, fadeSpeed)


func overwriteStarterMusic(p_music, p_oggPlayer):
	print("Overwrite")
	# Null when this area's music is "No Music" and no switchMusic has run yet,
	# e.g. Menthuattack2 killed before Wrath_of_Ophiuchus (Java threw an NPE).
	if self.oggPlayer != null:
		self.oggPlayer.stop()
	self.oggPlayer = p_oggPlayer
	self.music = p_music
