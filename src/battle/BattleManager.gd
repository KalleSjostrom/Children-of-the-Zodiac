class_name BattleManager
extends GameMode
## Port of battle.BattleManager: the game mode that manages a battle. It draws
## the enemy and the rows of characters / enemies and uses a Battle (sub game
## mode) for the logic. It is driven by a BattleStarter (labyrinth, boss
## battle area, ...), which receives leaveBattle(), exit(), gameOver(), ...
##
## Port notes: Java switchMusic(music) [500 ms] is switchMusic(music, 500);
## Java's private exit() is exit() without arguments (exit(int) of GameMode is
## still reached with an int argument).

const IDLING = 0
const BATTLING = 1
const ENEMY_TURN = 2
const GAME_OVER = 3
const ANIMATE = 4
const RESULT = 5
const EXIT = 6
const TALKING = 7
const EXIT_TO_NEXT = 8
const SPOILS = 9
const WAITING = 10
const TUTORIAL = 11
const THREE_ENEMIES = 1
const TWO_ENEMIES = 0
var battle = null
var objects = null
var enemy = null
var characters = null
var enemies = null
var starter = null
var fadeBattleMusic: bool = true
var prevName = ""
var first: bool = false
## Dev (the battle log, BattleLog): the battle's mode last logged.
var _log_mode: int = -1
## Step C of the battle: the battle's scene (BattleScene), in the tree while
## the battle runs; its starter puts it there and frees it.
var battleScene: BattleScene = null


## Initiates the game mode with the given information (Java init(HashMap info)).
func init(name, lab = null, hinders = null):
	var info = name
	initGameMode(info, Values.DETECT_INIT)
	objects = []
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
	battle = Battle.new(boss, en, freq, self)
	characters = battle.getCharacterRow()
	enemies = battle.getEnemyRow()
	enemy = battle.getEnemy()
	var chars = Load.getCharacters()
	for i in range(chars.size()):
		var c = chars[i]
		c.resetBattleStats()
	objects.append(enemy)
	objects.append(characters)
	objects.append(enemies)
	gameActions[GameMode.RIGHT].changeBehavior(Values.DETECT_AS_KEY)
	gameActions[GameMode.LEFT].changeBehavior(Values.DETECT_AS_KEY)

	logicLoading = false
	loadingDone()
	battle.init()
	if BattleLog.enabled:
		_log_mode = battle.getMode()
		BattleLog.event("start", "name=%s boss=%d mode=%s %s" % [BattleLog.quoted(info.get("name")),
			int(boss), BattleLog.mode_name(_log_mode), BattleLog.lives(battle.characters, battle.enemies)])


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


## Updates the battle and handles the input.
func update(elapsedTime: float):
	battle.update(elapsedTime)

	match battle.getMode():
		BATTLING:
			if gameActions[GameMode.UP].isPressed():
				BattleLog.event("button", "up")
				battle.upPressed()
			elif gameActions[GameMode.RIGHT].isPressed():
				BattleLog.event("button", "right")
				battle.rightPressed()
			elif gameActions[GameMode.DOWN].isPressed():
				BattleLog.event("button", "down")
				battle.downPressed()
			elif gameActions[GameMode.LEFT].isPressed():
				BattleLog.event("button", "left")
				battle.leftPressed()
			elif gameActions[GameMode.TRIANGLE].isPressed():
				BattleLog.event("button", "triangle")
				battle.trianglePressed()
			elif gameActions[GameMode.CIRCLE].isPressed():
				BattleLog.event("button", "circle")
				battle.circlePressed()
			elif gameActions[GameMode.CROSS].isPressed():
				BattleLog.event("button", "cross")
				battle.crossPressed()
			elif gameActions[GameMode.SQUARE].isPressed():
				BattleLog.event("button", "square")
				battle.squarePressed()
			elif gameActions[GameMode.R1].isPressed():
				BattleLog.event("button", "r1")
				battle.R1Pressed()
			elif gameActions[GameMode.L1].isPressed():
				BattleLog.event("button", "l1")
				battle.L1Pressed()
			elif gameActions[GameMode.SELECT].isPressed():
				BattleLog.event("button", "select")
				# battle.toggleHelp();
				battle.switchMode(BattleManager.EXIT)
				mode = BattleManager.EXIT
				exit()
			else:
				var r2: bool = gameActions[GameMode.R2].isPressedDontReset()
				var l2: bool = gameActions[GameMode.L2].isPressedDontReset()

				if r2 and l2:
					battle.flee()
				elif gameActions[GameMode.R2].isPressed():
					BattleLog.event("button", "r2")
					battle.R2Pressed()
				elif gameActions[GameMode.L2].isPressed():
					BattleLog.event("button", "l2")
					battle.L2Pressed()
		EXIT:
			exit()
		EXIT_TO_NEXT:
			starter.exit(nextPlace, fadeBattleMusic)
		GAME_OVER:
			starter.gameOver()
			battle.setMode(WAITING)
		_:
			if gameActions[GameMode.CROSS].isPressed():
				BattleLog.event("button", "cross")
				battle.crossPressed()
	if BattleLog.enabled and battle.getMode() != _log_mode:
		BattleLog.event("mode", "%s->%s" % [BattleLog.mode_name(_log_mode),
			BattleLog.mode_name(battle.getMode())])
		_log_mode = battle.getMode()
	super.update(elapsedTime)


## exit(): Java's private exit() (leaves the battle via the starter).
## exit(int mode): GameMode.exit(mode).
func exit(next = null, p_fadeBattleMusic = null):
	if next is int:
		super.exit(next)
		return
	if BattleLog.enabled:
		BattleLog.event("end", BattleLog.lives(battle.characters, battle.enemies))
	if starter != null:
		starter.leaveBattle()
	var list = Load.getCharacters()
	for i in range(list.size()):
		list[i].resetBattleStats()


func getBattleMode():
	return battle.getMode()


## Initiates the drawing of all the objects and of the battle (in the
## frame's drawing of the battle: its scene's layers, BattleScene.begin_draw).
func initDraw(g):
	battleScene.begin_draw(g)
	for i in range(objects.size()):
		var o = objects[i]
		o.initDraw(g)
	battle.initDraw(g)


## Draws the battle: step C, part 6, its scene places and orders what the
## drawing shows (BattleScene.begin_draw to end_draw).
func draw(g, alpha = null):
	battleScene.begin_draw(g)
	g.loadIdentity()
	for i in range(objects.size()):
		objects[i].draw(g)

	battle.drawBattle(g)
	battleScene.end_draw(g)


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


func drawTopLayer(g):
	for i in range(objects.size()):
		objects[i].drawTopLayer(g)
	battle.drawTopLayer(g)


func dontFadeBattleMusic():
	fadeBattleMusic = false
	starter.overwriteStarterMusic(music, oggPlayer)
