class_name BattleManager
extends GameMode
## Port of battle.BattleManager: the game mode that runs a battle for its
## BattleStarter (labyrinth, boss battle area, ...), which receives
## leaveBattle(), exit(), gameOver(), ...
##
## Step C of the battle, part 7 (docs/ARCHITECTURE.md section 15): the
## battle's logic, its buttons and its drawing are its scene's (BattleScene:
## the legacy Battle and this mode's update before). This mode makes the
## battle and its scene, keeps the battle's music (a GameMode's) and passes
## the scene's calls on to its starter; its starter updates and draws it as
## before, and it hands both to the scene.
##
## Port notes: Java switchMusic(music) [500 ms] is switchMusic(music, 500);
## Java's private exit() is exit() without arguments (exit(int) of GameMode is
## still reached with an int argument).

var starter = null
var fadeBattleMusic: bool = true
## The battle and its scene (BattleScene), in the tree while the battle runs;
## its starter puts it there and frees it.
var battleScene: BattleScene = null


## Initiates the game mode with the given information (Java init(HashMap info)):
## the battle's music, the battle against a boss or a random group of the
## place's enemies, and its scene.
func init(name, lab = null, hinders = null):
	var info = name
	initGameMode(info, Values.DETECT_INIT)
	var boss: bool = J.parseBoolean(info.get("boss"))
	var ef = EnemyFactory.getEnemyFactory()
	var en
	var freq
	if boss:
		en = ef.getBoss(info.get("name"))
		freq = [0.0, 0.0]
	else:
		var eg = ef.getEnemyGroup(info.get("name"))
		en = eg.getRandomEnemy()
		freq = eg.getFrequency(en)

	battleScene = BattleScene.new()
	battleScene.setup(boss, en, freq, self)
	var chars = Load.getCharacters()
	for i in range(chars.size()):
		var c = chars[i]
		c.resetBattleStats()

	logicLoading = false
	loadingDone()
	battleScene.begin()
	if BattleLog.enabled:
		BattleLog.event("start", "name=%s boss=%d mode=%s %s" % [BattleLog.quoted(info.get("name")),
			int(boss), BattleLog.mode_name(battleScene.mode),
			BattleLog.lives(battleScene.characters, battleScene.enemies)])


## The battle's scene goes with the battle if no starter holds it (a boss area
## left or quit before it showed it).
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(battleScene) \
			and battleScene.get_parent() == null:
		battleScene.free()


## Sets the BattleStarter (labyrinth, ...) whose leaveBattle() etc. is called
## when the battle is over.
func setBattleStarter(p_starter):
	self.starter = p_starter


## Updates the battle: its scene's update (the battle's logic and buttons).
func update(elapsedTime: float):
	battleScene.update(elapsedTime)
	super.update(elapsedTime)


## exit(): Java's private exit() (leaves the battle via the starter).
## exit(int mode): GameMode.exit(mode).
func exit(next = null, p_fadeBattleMusic = null):
	if next is int:
		super.exit(next)
		return
	if BattleLog.enabled:
		BattleLog.event("end", BattleLog.lives(battleScene.characters, battleScene.enemies))
	if starter != null:
		starter.leaveBattle()
	var list = Load.getCharacters()
	for i in range(list.size()):
		list[i].resetBattleStats()


## A boss's battle leaves for its next place (EXIT_TO_NEXT, every update until
## the starter fades out).
func exitToNextPlace():
	starter.exit(nextPlace, fadeBattleMusic)


## The party is dead: the starter's game over.
func gameOver():
	starter.gameOver()


## Initiates the drawing of the battle (its scene's first frame) in the
## starter's drawing state st (phase 5's dungeon part: the floor's or the
## boss area's), which it carries on.
func init_draw(st: BattleDrawState) -> void:
	battleScene.init_draw(st, starter is Labyrinth)


## Draws the battle: its scene places and orders what its parts show, in the
## starter's drawing state st, which it leaves as the parts leave it for the
## starter's drawing after it.
func draw_with(st: BattleDrawState) -> void:
	battleScene.draw(st, starter is Labyrinth)


## Decision 2: the starter's 3D after the battle (the weather's front pass,
## the minimap) in the battle's last layer (BattleScene.after_slot,
## show_after).
func after_slot() -> float:
	return battleScene.after_slot()


func show_after(key: Variant, make: Callable) -> GeometryInstance3D:
	return battleScene.show_after(key, make)


## Java overloads switchMusic(music) [fadeSpeed 500] and switchMusic(music, fadeSpeed):
## notifies the starter (the starter switches the music).
func switchMusic(name: String, fadeSpeed: int):
	print("Switch music " + name)
	starter.notifySwitchMusic(name, fadeSpeed)
	# super.switchMusic(music, fadeSpeed);


func setNextPlace(next):
	nextPlace = next


func setDialog(dialog):
	if dialog == null:
		starter.exitDialog()
	else:
		starter.drawDialog(dialog)


## The battle's top layer, among the starter's 2D (still drawn through g:
## its state is g's, and goes back to it).
func drawTopLayer(g):
	var st := BattleDrawState.from(g.state_for_scene())
	battleScene.draw_top_layer(st)
	g.state_from_scene(st.to_dict())


func dontFadeBattleMusic():
	fadeBattleMusic = false
	starter.overwriteStarterMusic(music, oggPlayer)
