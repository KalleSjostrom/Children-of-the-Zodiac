class_name BattleScene
extends Node
## A battle (step C of the battle; docs/ARCHITECTURE.md section 15): its
## logic and its scene, made by its BattleManager. It is in the tree exactly
## while the battle is updated: under the floor's scene from
## Labyrinth.enterBattle to leaveBattle, which frees it, or as a boss area's
## own scene (BossBattleArea.create_scene), freed with the mode.
##
## The logic (part 7; the legacy Battle and BattleManager's update before):
## the battle's modes and their order in the update, the buttons, the queue
## and who acts next, and the battle's own waits. Its starter updates it
## inside Game.update (BattleManager.update: the starter's update, after
## AutoPlay, the input poll and the Scheduler), where the legacy battle ran:
## it has no _process for its logic. The buttons are phase 4.3's wrapper
## (GameCore.gameActions, Right and Left as keys), as BattleManager read them.
## The rules it calls stay legacy: EnemyLogic, HitElement, Card.use (through
## BattleAnimation), the random draws in their order, the music and sound
## calls (BattleManager, SoundPlayer).
##
## It runs the nodes that own the battle's motion. Its parts make them from
## their own state; the scene frees them when it lets go of them (with
## itself, or the previous deck's at _set_deck), and each part takes back its
## state then: a deck lives on its character from battle to battle.
## * Part 1: the slides (Slide): the battle's own (hold: the rows, the legend,
##   the enemy's card and the attack name's background) and the current
##   deck's (_set_deck: the deck's and its weapon slots').
## * Part 2: the attack texts' lives (RisingText: hold_text), each from the
##   frame after AttackText.add until it fades or the scene goes.
## * Part 3: the current deck's cards (MovingCard) and its weapon's slots and
##   mode icon (Flip), with the deck's slides (_set_deck); the attack name's
##   slide (NameSlide, hold).
## * Part 4: the enemy's motion (EnemyMotion, hold: its attacks' frames, its
##   shake, rise, colour and slice); the parts' hide timers (HideTimer, hold);
##   the spoils screen's steps (SpoilsSteps, hold).
## * Part 5: the effects (BattleEffects, hold: the effects' timers, and an
##   EffectPacket node for each packet while it runs).
## * Part 6: the drawing's layers (BattleLayers: the scene places and orders
##   the 3D nodes and the texts' nodes the drawing shows, in a frame's
##   init_draw or draw) and the floor camera's shake (CameraShake, hold).
## * Part 7: the logic, above, and its waits, which were the Scheduler's:
##   * the open wound's two 1000 ms (_sleep): the legacy Scheduler.sleep woke
##     at the end of Main's frame (processTimers in a seeded run, the
##     SceneTree's timers after the nodes otherwise), and so do these timers:
##     the scene counts them after Main's frame (process_priority 1), so that
##     the texts the wound adds rise from the next frame, as before (a node
##     added during a frame's processing is processed from the next frame);
##   * the 2500 ms before a game over or a boss's last words, the 800 ms after
##     a boss's death and a game over's 500 ms after them (_after): the legacy
##     Scheduler.after ran before the frame's update once
##     J.currentTimeMillis() (the integer game clock in a seeded run) had
##     passed its end; the update runs the due ones first, on the same clock
##     (BattleEffects.run_due's pattern);
##   * the party row's target while an enemy hits them all
##     (test_show_characters): the legacy Scheduler.waitUntil set it before
##     the update of the first frame the row was still in; the update checks
##     it first (only the draw reads it).
## Nothing of the battle is in the Scheduler, and no wait outlives the scene
## (the legacy ones went on after the battle: the open wound's coroutine, a
## mode set on a battle left).

## The battle's modes (the values the battle log and AutoPlay's state lines
## print).
const IDLING := 0
const BATTLING := 1
const ENEMY_TURN := 2
const GAME_OVER := 3
const ANIMATE := 4
const RESULT := 5
const EXIT := 6
const TALKING := 7
const EXIT_TO_NEXT := 8
const SPOILS := 9
const WAITING := 10
const TUTORIAL := 11
## The mode while a wait of _after runs (the legacy J.INT_MAX).
const WAIT := 2147483647
## The enemy group's frequencies of three and of two enemies (their indices).
const THREE_ENEMIES := 1
const TWO_ENEMIES := 0

## A game-clock timer of the scene's waits (_sleep).
class _Timer extends RefCounted:
	signal timeout
	## Milliseconds left.
	var left: float = 0.0

## The party, as creatures.
var characters: Array = []
## The enemies of the battle.
var enemies: Array = []
## The battle's mode (above).
var mode: int = IDLING
## The party member whose turn it is (or was last).
var attacker: Character = null
## The enemy whose turn it is (or was last).
var enemy: Enemy = null
## The enemy's part (a boss's BattleBoss).
var monster: BattleEnemy = null
## The rows of the party and of the enemies, the legend and the hand.
var party_row: CharacterRow = null
var enemy_row: EnemyRow = null
var legend: Legend = null
var hand: GLHand = null
## The deck of the party member whose turn it is (its slides, cards and
## slots move).
var current_deck: GLDeck = null
## The cards' effects of a turn, and the shuffle's text.
var animation: BattleAnimation = null
## True when the info panels' textures are to be drawn anew (the next draw
## outside TALKING).
var update_info: bool = false

## The creatures not in the queue, and those ready for their turn.
var _idling: Array = []
var _queue: BattleQueue = null
## The attack texts (the singleton).
var _texts: AttackText = null
var _tutorial: Tutorial = null
var _result_screen: ResultScreen = null
var _spoils_screen: SpoilsScreen = null
## A boss's words being shown (TALKING).
var _dialog: Variant = null
## How many enemies the battle began with.
var _enemy_count: int = 0
## The battle's effects.
var _effects: BattleEffects = null
## The battle's mode last logged (the battle log, BattleLog).
var _log_mode: int = -1
## The BattleManager, which made the scene: its starter, the music and the
## dialogs. A weak reference: the mode holds the scene (ARCHITECTURE 4).
var _manager_ref: WeakRef = null
## What the drawing draws before the battle: the enemy and the two rows.
var _objects: Array = []
## True while the party row is to target everyone once it stops
## (test_show_characters).
var _target_all_party: bool = false
## The open wound's timers, in the order they wake.
var _timers: Array[_Timer] = []
## The waits run in the update: [end on J.currentTimeMillis(), action].
var _afters: Array = []
## The current deck's nodes.
var _deck: Array[Node] = []
## The drawing's layers.
var _layers := BattleLayers.new()


func _init() -> void:
	name = "Battle"
	process_priority = 1
	add_child(_layers)


## Makes the battle against en (a boss when boss; freq: the frequencies of
## two and of three enemies) for its manager: the party and the enemies, the
## parts and their nodes (Java's Battle constructor).
func setup(boss: bool, en: Enemy, freq: Array, manager: BattleManager) -> void:
	_queue = BattleQueue.new()
	animation = BattleAnimation.new()
	_result_screen = ResultScreen.new()
	_manager_ref = weakref(manager)
	characters = Load.getCharactersAsCreatures()
	attacker = characters[0]
	BattleValues.setCharacterPosition(characters.size())
	enemy = en
	_fill_idling(boss, freq)
	_texts = AttackText.getAttackText()
	_texts.reset()
	# Step C of the battle, part 2: the texts rise in the battle's scene.
	_texts.run_in(self)

	hand = GLHand.new(characters, enemies)
	monster = _make_boss(enemies[0]) if boss else BattleEnemy.new(enemies[0])
	monster.setBattle(self)
	legend = Legend.new()
	_tutorial = Tutorial.new(manager.getName(), false)

	party_row = CharacterRow.new()
	party_row.init(boss)
	enemy_row = EnemyRow.new(enemies)
	enemy_row.init(boss)
	# The slides (part 1) and the enemy's motion (parts 3 and 4) run on nodes
	# in the scene, and so do the parts' hide timers (TimeHideable.run_in),
	# the effects (part 5: after the enemy's motion, whose attack frames start
	# effects and sounds) and the floor camera's shake (part 6).
	var nodes: Array[Node] = [party_row.startSlide(), enemy_row.startSlide(),
			legend.startSlide()]
	nodes.append_array(monster.startNodes())
	hold(nodes)
	TimeHideable.run_in(self)
	_effects = BattleEffects.run_in(self)
	CameraShake.run_in(self)
	_set_current_deck(attacker.get2DDeck())
	_objects = [monster, party_row, enemy_row]


## The battle begins (Java's Battle.init): a boss's first words, or the rows show
## and the bars start to fill. Right and Left select a card once a press, as
## keys (the manager set the other buttons' behaviour).
func begin() -> void:
	GameCore.gameActions[GameMode.RIGHT].changeBehavior(Values.DETECT_AS_KEY)
	GameCore.gameActions[GameMode.LEFT].changeBehavior(Values.DETECT_AS_KEY)
	var boss := monster as BattleBoss
	if boss != null and boss.wantsToTalk(BossDialog.BEGINNING):
		mode = TALKING
		_dialog = boss.next(BossDialog.BEGINNING)
		party_row.hide()
		enemy_row.hide()
	if mode != TALKING:
		mode = IDLING
		party_row.show()
		enemy_row.show()
	_log_mode = mode


## Fills the idling list with the party and the enemies, and chooses how many
## enemies to fight (J.random(), a draw of the battle log's).
func _fill_idling(boss: bool, freq: Array) -> void:
	for c in Load.getCharacters():
		_idling.append(c)
	_idling.append(enemy)
	enemies.append(enemy)
	var count: int = 0
	if not boss:
		var pre: float = J.random()
		if pre <= freq[THREE_ENEMIES]:
			count = 2
		elif pre <= freq[TWO_ENEMIES] + freq[THREE_ENEMIES]:
			count = 1
	for i in range(count):
		var other: Enemy = enemy.copy()
		_idling.append(other)
		enemies.append(other)
	_enemy_count = enemies.size()
	_set_update_time(_idling)


## Sets how long each creature's bar takes to fill, relative to the others'
## agility (3 s a creature on average).
static func _set_update_time(list: Array) -> void:
	var time_per_person: float = 3000
	var test: float = 100.0 / (time_per_person / Values.LOGIC_INTERVAL)
	var sum: float = 0
	for c in list:
		sum += c.getAttribute(Creature.AGILITY)
	for c in list:
		var update_time: float = (c.getAttribute(Creature.AGILITY) / sum)
		update_time *= list.size() * test
		c.setTime(update_time)


## The boss class battle.bosses.<DbName> for the enemy, or a plain BattleBoss.
func _make_boss(boss_enemy: Enemy) -> BattleEnemy:
	var n: String = boss_enemy.getDbName()
	var java_name: String = "battle.bosses." + n.substr(0, 1).to_upper() + n.substr(1)
	if ClassRegistry.JAVA_TO_PATH.has(java_name):
		return ClassRegistry.forName(java_name).new(boss_enemy)
	return BattleBoss.new(boss_enemy)


func _manager() -> BattleManager:
	return _manager_ref.get_ref() as BattleManager


# --- The update ---

## The battle's update (its manager's, from the starter's update): its waits,
## the effects' due actions, the enemy, then by mode the effects (ANIMATE),
## the spoils (SPOILS), the bars and the queue (IDLING), the enemy's hit
## (ENEMY_TURN), the current deck's cards; then the buttons for the mode
## (BattleManager.update's); the battle log's mode last.
func update(elapsed_ms: float) -> void:
	_run_due()
	_effects.run_due()
	monster.update(elapsed_ms)
	if mode == ANIMATE and animation != null:
		update_info = animation.update(elapsed_ms)
		if update_info:
			enemy_row.checkDead()
		if animation.isDone():
			var list = animation.getList()
			if list != null and not list.is_empty():
				_result_screen.setHitElements(list)
				enemy_row.check()
				hand.update()
				mode = RESULT
				if Creature.isTeamDead(enemies):
					kill_monster()
				show_rows()
			else:
				_finish_round_for_characters(false, true)
	if mode == SPOILS:
		_spoils_screen.update(elapsed_ms)
	elif mode == IDLING:
		_update_idling()
	if mode == ENEMY_TURN:
		if monster.shouldHit():
			_calc_enemy_damage()
			monster.resetHit()
		if not monster.isHitting():
			if mode == ENEMY_TURN:
				_switch_mode(IDLING)
	current_deck.updatePos()

	_read_buttons()
	if BattleLog.enabled and mode != _log_mode:
		BattleLog.event("mode", "%s->%s" % [BattleLog.mode_name(_log_mode), BattleLog.mode_name(mode)])
		_log_mode = mode


## The buttons the mode acts on (BattleManager.update's): in BATTLING the first
## pressed of Up, Right, Down, Left, Triangle, Circle, Cross, Square, R1, L1,
## Select (leaves), R2 and L2 held together (flee), R2, L2; Cross in the other
## modes but EXIT, EXIT_TO_NEXT and GAME_OVER, which leave the battle through
## the manager. Up and Down do nothing but are read (a press is used up).
func _read_buttons() -> void:
	var actions: Array = GameCore.gameActions
	match mode:
		BATTLING:
			if actions[GameMode.UP].isPressed():
				BattleLog.event("button", "up")
			elif actions[GameMode.RIGHT].isPressed():
				BattleLog.event("button", "right")
				current_deck.selectRight()
			elif actions[GameMode.DOWN].isPressed():
				BattleLog.event("button", "down")
			elif actions[GameMode.LEFT].isPressed():
				BattleLog.event("button", "left")
				current_deck.selectLeft()
			elif actions[GameMode.TRIANGLE].isPressed():
				BattleLog.event("button", "triangle")
				SoundPlayer.playSound(SoundMap.BATTLE_FINISH_ROUND)
				_finish_round()
			elif actions[GameMode.CIRCLE].isPressed():
				BattleLog.event("button", "circle")
				SoundPlayer.playSound(SoundMap.BATTLE_DISCARD_CARD)
				current_deck.discardCard()
			elif actions[GameMode.CROSS].isPressed():
				BattleLog.event("button", "cross")
				_cross_pressed()
			elif actions[GameMode.SQUARE].isPressed():
				BattleLog.event("button", "square")
				SoundPlayer.playSound(SoundMap.BATTLE_SAVE_CARD)
				current_deck.saveCard()
			elif actions[GameMode.R1].isPressed():
				BattleLog.event("button", "r1")
				_move_hand(true)
			elif actions[GameMode.L1].isPressed():
				BattleLog.event("button", "l1")
				_move_hand(false)
			elif actions[GameMode.SELECT].isPressed():
				BattleLog.event("button", "select")
				_switch_mode(EXIT)
				_manager().exit()
			else:
				var r2: bool = actions[GameMode.R2].isPressedDontReset()
				var l2: bool = actions[GameMode.L2].isPressedDontReset()
				if r2 and l2:
					_flee()
				elif actions[GameMode.R2].isPressed():
					BattleLog.event("button", "r2")
					_flip_weapon()
				elif actions[GameMode.L2].isPressed():
					BattleLog.event("button", "l2")
					_flip_weapon()
		EXIT:
			_manager().exit()
		EXIT_TO_NEXT:
			_manager().exitToNextPlace()
		GAME_OVER:
			_manager().gameOver()
			mode = WAITING
		_:
			if actions[GameMode.CROSS].isPressed():
				BattleLog.event("button", "cross")
				_cross_pressed()


## Cross: the "enter" button; what it does depends on the mode.
func _cross_pressed() -> void:
	match mode:
		BATTLING:
			if not current_deck.isFull():
				current_deck.chooseSelectedCard()
		RESULT:
			SoundPlayer.playSound(SoundMap.BATTLE_NEXT)
			_check_if_party_is_dead()
			check_if_enemies_are_dead(true)
		SPOILS:
			SoundPlayer.playSound(SoundMap.BATTLE_NEXT)
			if _spoils_screen.crossPressed():
				_exit()
		TUTORIAL:
			SoundPlayer.playSound(SoundMap.BATTLE_NEXT)
			if _tutorial.crossedPressed():
				mode = BATTLING
		TALKING:
			_dialog = monster.next()
			if _dialog == null:
				_manager().setDialog(null)
				match monster.getDialogIndex():
					BossDialog.ENEMY_DEAD:
						_manager().setNextPlace(monster.getNextPlace())
						_exit(EXIT_TO_NEXT)
					BossDialog.PARTY_DEAD:
						_game_over(500)
					_:
						if monster.shouldHitAfterTalk():
							_switch_mode(ENEMY_TURN)
						else:
							mode = IDLING
							party_row.show()
							enemy_row.show()


## R1 and L1: the hand to the next or previous target.
func _move_hand(next: bool) -> void:
	SoundPlayer.playSound(SoundMap.BATTLE_CHARACTER_NAVIGATE)
	if next:
		hand.next()
	else:
		hand.previous()
	if _is_support_mode():
		party_row.setTarget(hand.getIndex(), true)
	else:
		party_row.setTarget(-1, false)


## R2 and L2: flips the weapon (attack or defense) if no card is in it.
func _flip_weapon() -> void:
	var m: int = current_deck.flipMode()
	if m != -1:
		var defense: bool = m == GLWeapon.DEFENSE_MODE
		hand.setPos(defense, Load.getCharacterIndex(attacker.getName()))
		if defense:
			party_row.setTarget(hand.getIndex(), true)
		else:
			party_row.setTarget(-1, false)
		SoundPlayer.playSound(SoundMap.BATTLE_FLIP_MODE)


func _is_support_mode() -> bool:
	return current_deck.getMode() == GLWeapon.DEFENSE_MODE


## Flees (a small chance each update R2 and L2 are held: J.random()).
func _flee() -> void:
	if J.random() < 0.002:
		hide_rows()
		mode = EXIT


## IDLING: the living creatures' bars fill; the first that is ready takes its
## turn (an enemy's: ENEMY_TURN; a party member's: _init_new_round). A
## creature that gets ready leaves the idling list, and the next one is then
## skipped until the next update (the legacy loop's).
func _update_idling() -> void:
	var i: int = 0
	while i < _idling.size():
		var c = _idling[i]
		if c.isAlive():
			c.incrementSpeed()
			if c.isReady():
				_queue.enqueue(c)
				_idling.remove_at(i)
		i += 1
	if not _queue.isEmpty():
		var next = _queue.dequeue()
		if next is Enemy:
			next.resetSpeed()
			enemy = next
			_idling.append(enemy)
			_switch_mode(ENEMY_TURN)
		else:
			_init_new_round(next)


## The party member's turn: a shuffle first when its deck needs one (an
## ANIMATE with the text alone), else its deck, the legend and the hand.
func _init_new_round(character: Character) -> void:
	attacker = character
	if character.get2DDeck().needsToShuffle():
		character.get2DDeck().shuffleAndDeal()
		if BattleLog.enabled:
			_log_turn(character, true)
		var i: int = mini(character.getIndex(), BattleValues.CHAR_POS_FOR_TEXT.size() - 1)
		animation.init("Shuffle", i)
		mode = ANIMATE
	else:
		_set_current_deck(attacker.get2DDeck())
		if BattleLog.enabled:
			_log_turn(character, false)
		current_deck.initNewRound()
		legend.show()
		hand.show()
		hand.reset()
		_switch_mode(BATTLING)
	attacker.setActive(true)
	attacker.setTurn(true)
	_set_active_for_all(false)
	if _tutorial.increment():
		mode = TUTORIAL
		_tutorial.setActive(true)


## The deck the party member whose turn it is plays from; its slides, cards
## and slots move (the scene runs its nodes), the others' stay where they are.
func _set_current_deck(deck: GLDeck) -> void:
	current_deck = deck
	_set_deck(deck.startNodes())


## Dev (the battle log, BattleLog): a party member's turn, the cards it is dealt
## and every creature's life.
func _log_turn(character: Character, shuffle: bool) -> void:
	BattleLog.event("turn", "who=%s shuffle=%d shown=%s %s" % [BattleLog.quoted(character.getName()),
		int(shuffle), BattleLog.cards(character.deckGL.getShowCards()), BattleLog.lives(characters, enemies)])


## Triangle: the cards in the weapon are played on the hand's target.
func _finish_round() -> void:
	var cards: Array = current_deck.finish()
	if BattleLog.enabled:
		BattleLog.event("cards", "who=%s cards=%s target=%s:%d" % [BattleLog.quoted(attacker.getName()),
			BattleLog.cards(cards), "enemies" if hand.isEnemySelected() else "party", hand.getIndex()])
	calc_damage(cards)
	legend.hide()
	hand.hide()
	party_row.setTarget(-1, false)
	if cards.size() == 0:
		_finish_round_for_characters(false, true)
	else:
		animation.init(cards, hand.getIndex(), hand.getSelTeam(), monster, attacker, party_row)
		mode = ANIMATE


func _finish_round_for_characters(did_action: bool, set_idling: bool) -> void:
	_set_active_for_all(true)
	attacker.finishRound(did_action)
	_idling.append(attacker)
	if set_idling:
		mode = IDLING


## Prepares the result screen for the cards played (on the hand's team).
func calc_damage(_cards: Array) -> void:
	_result_screen.init(hand.getSelTeam())
	update_info = true


## The enemy's hit frame (ENEMY_TURN): its damage (EnemyLogic), the party
## members hit hide for 150 ms, a game over or a boss's words when the party
## died, an open wound after it.
func _calc_enemy_damage() -> void:
	var target: int = EnemyLogic.calcEnemyDamage(enemy, enemies, characters, _texts, self)
	if BattleLog.enabled:
		BattleLog.event("enemy-hit", "who=%s target=%d crit=%d" % [BattleLog.quoted(enemy.getName()), target,
			int(EnemyLogic.getCriticalHit())])
	for i in range(party_row.size()):
		var c = party_row.get_(i).getCreature()
		if not c.isAlive():
			c.resetBoost()
	if not check_if_enemies_are_dead(false):
		if target != CharacterRow.NO_TARGET:
			if target == CharacterRow.ON_ALL:
				for i in range(party_row.size()):
					party_row.get_(i).setHideTimer(150, EnemyLogic.getCriticalHit())
				party_row.show()
			else:
				party_row.get_(target).setHideTimer(150, EnemyLogic.getCriticalHit())
			_check_if_party_is_dead()
		update_info = true
	if mode == ENEMY_TURN:
		_check_open_wound()


func _check_open_wound() -> void:
	if enemy.hasOpenWound():
		show_rows()
		mode = WAITING
		_open_wound()


## The open wound (a coroutine on the scene's timers, called without await):
## 1000 ms after the hit the enemy hides for 150 ms and takes its damage, 1000
## ms later the enemies die of it (the spoils) or the bars fill again.
func _open_wound() -> void:
	await _sleep(1000)
	var found: bool = false
	var i: int = 0
	while i < enemy_row.size() and not found:
		var e = enemy_row.get_(i)
		found = e.getCreature() == enemy
		if found:
			e.setHideTimer(150, false)
			var pos = BattleValues.getEnemyPosForText(i)
			var damage: int = enemy.updateOpenWound()
			_texts.addCenter("Open wound!", pos[0], pos[1], false, AttackText.textSize.SMALLEST)
			_texts.addCenter(str(damage), pos[0], pos[1] - AttackText.HEIGHT_DISTANCE_BETWEEN_TEXT,
					false, AttackText.textSize.SMALLEST)
			update_info = true
		i += 1
	await _sleep(1000)

	enemy_row.check()
	if Creature.isTeamDead(enemies):
		hide_rows()
		_texts.reset()
		kill_monster()
		check_if_enemies_are_dead(true)
	else:
		_switch_mode(IDLING)
	show_rows()


## The enemies die: their part's death and the spoils' music (unless a boss
## keeps the battle's).
func kill_monster() -> void:
	monster.kill()
	var boss := monster as BattleBoss
	if not (boss != null and boss.continueBattleMusic()):
		_manager().switchMusic("Level Up", 500)


## Whether the party died: a game over 2500 ms later, or a boss's words then.
func _check_if_party_is_dead() -> void:
	if Creature.isTeamDead(characters):
		monster.setDialog(BossDialog.PARTY_DEAD)
		if monster.wouldLikeToTalk():
			mode = WAIT
			_after(2500, _talk.bind(BossDialog.PARTY_DEAD))
		else:
			_game_over(2500)


## Whether the enemies died: a boss's last words (800 ms later), its next
## place, or the spoils. Returns whether they died.
func check_if_enemies_are_dead(end_for_characters: bool) -> bool:
	var enemies_dead: bool = Creature.isTeamDead(enemies)
	if enemies_dead:
		monster.setDialog(BossDialog.ENEMY_DEAD)
		var next_place = monster.getNextPlace()
		var manager := _manager()
		if monster.wouldLikeToTalk():
			mode = WAIT
			_after(800, _talk.bind(BossDialog.ENEMY_DEAD))
			var switch_music: bool = true
			if next_place != null:
				var info = Game.places.info_for(next_place)
				switch_music = str(info.get("music")).to_lower() != str(manager.music).to_lower()
			if switch_music:
				manager.switchMusic("No Music", 500)
			else:
				manager.dontFadeBattleMusic()
			party_row.setTarget(CharacterRow.NO_TARGET, false)
			hide_rows()
			_finish_round_for_characters(true, false)
		elif next_place != null:
			var info = Game.places.info_for(next_place)
			if str(info.get("music")).to_lower() == str(manager.music).to_lower():
				manager.dontFadeBattleMusic()
			manager.setNextPlace(monster.getNextPlace())
			_exit(EXIT_TO_NEXT)
			party_row.setTarget(CharacterRow.NO_TARGET, false)
			hide_rows()
			_finish_round_for_characters(true, false)
		else:
			_finish_round_for_characters(true, false)
			_spoils_screen = SpoilsScreen.new(enemy, _enemy_count)
			# Step C of the battle, part 4: the screen's steps run on a node.
			var steps: Array[Node] = [_spoils_screen.startSteps()]
			hold(steps)
			mode = SPOILS
	elif end_for_characters:
		_finish_round_for_characters(true, true)
	return enemies_dead


## A boss's words (a wait's end: TALKING).
func _talk(dialog_index: int) -> void:
	mode = TALKING
	_dialog = monster.next(dialog_index)


## The game over, ms milliseconds from now.
func _game_over(ms: int) -> void:
	mode = WAIT
	_after(ms, _set_mode.bind(GAME_OVER))


func _set_mode(m: int) -> void:
	mode = m


## Switches to the given mode; an enemy's turn starts its attack (or a boss's
## words).
func _switch_mode(m: int) -> void:
	if mode == ENEMY_TURN:
		show_rows()
	mode = m
	if mode == ENEMY_TURN:
		monster.increment()
		if monster.wouldLikeToTalk():
			mode = TALKING
			_dialog = monster.next()
			if BattleLog.enabled:
				BattleLog.event("enemy-turn", "who=%s talk=1 %s" % [BattleLog.quoted(enemy.getName()),
					BattleLog.lives(characters, enemies)])
			hide_rows()
		else:
			var attack
			var boss := monster as BattleBoss
			if boss != null:
				attack = boss.makeMove(int(enemies[0].getLifePrecent() * 100))
			else:
				attack = EnemyLogic.makeMove(enemy, characters)
			var target: int = monster.getTarget(characters, attack)
			if BattleLog.enabled:
				BattleLog.event("enemy-turn", "who=%s attack=%s target=%d %s" % [
					BattleLog.quoted(enemy.getName()), BattleLog.quoted(attack.getName()), target,
					BattleLog.lives(characters, enemies)])
			party_row.setTarget(target, false)
			if target != CharacterRow.ON_ALL:
				hide_rows()
			else:
				enemy_row.hide()
			monster.hit(attack, target)


## Sets the idling party members and the queue active or not.
func _set_active_for_all(active: bool) -> void:
	for c in _idling:
		if c is Character:
			c.setActive(active)
	_queue.setActive(active)


## The battle ends in the given mode (EXIT, or EXIT_TO_NEXT: a boss's next
## place); a boss's trigger is set.
func _exit(exit_mode: int = EXIT) -> void:
	mode = exit_mode
	var boss := monster as BattleBoss
	if boss != null:
		Database.addStatus(enemy.getDbName(), 0)
		boss.trigger()


## Shows the enemies and the party.
func show_rows() -> void:
	enemy_row.show()
	party_row.show()


## Hides the enemies and the party.
func hide_rows() -> void:
	enemy_row.hide()
	party_row.hide()


# --- What the battle's parts call (BattleEnemy, EnemyLogic) ---

## An attack frame shows the party: once its row stops, the enemy targets
## everyone (checked first in the update).
func test_show_characters() -> void:
	party_row.show()
	_target_all_party = true


## An attack frame hides the party.
func test_hide_characters() -> void:
	party_row.testHideCharacters()


## A boss's last attack frame leaves for its next place.
func exit_to_next() -> void:
	_manager().setNextPlace(monster.getNextPlace())
	_exit(EXIT_TO_NEXT)


## An attack frame or an enemy's effect switches the music (fade ms).
func change_music(music_name: String, ms: int = 500) -> void:
	_manager().switchMusic(music_name, ms)


## An enemy's effect shows a dialog.
func show_dialog(lines) -> void:
	_manager().setDialog(DialogSequence.new(lines))


## The developer console: a boss's words end at once.
func close_dialog() -> void:
	_manager().setDialog(null)


# --- The waits ---

## Runs the waits due before the update: the party row's target once the row
## has stopped (test_show_characters), then the actions whose end has passed
## on J.currentTimeMillis(), in the order they were started (those they start
## wait for the next update).
func _run_due() -> void:
	if _target_all_party and not party_row.isMoving():
		_target_all_party = false
		party_row.target = CharacterRow.ON_ALL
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


## Calls action in the first update ms milliseconds from now (the legacy
## Scheduler.after).
func _after(ms: float, action: Callable) -> void:
	_afters.append([J.currentTimeMillis() + ms, action])


## A signal emitted when ms milliseconds of the game clock have passed, after
## Main's frame (the legacy Scheduler.sleep).
func _sleep(ms: float) -> Signal:
	var timer := _Timer.new()
	timer.left = maxf(ms, 0.0)
	_timers.append(timer)
	return timer.timeout


## The timers' step, after Main's frame: those that run out wake their
## coroutines; timers started meanwhile wait for the next pass
## (Scheduler.processTimers).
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


# --- The drawing (the twins: phase 5) ---

## The first frame's drawing: the parts' (BattleManager.initDraw's and
## Java's Battle.initDraw); the hand is hidden. st: the state the starter's
## drawing left (BattleDrawState), carried on to draw; world: the floor's
## world takes the first layer (BattleLayers.begin_draw).
func init_draw(st: BattleDrawState, world: bool) -> void:
	_layers.begin_draw(st, world)
	for o in _objects:
		o.initDraw(st)
	legend.initDraw(st)
	hand.initDraw(st)
	hand.hide()


## The frame's drawing of the battle: its scene places and orders what its
## parts show (BattleLayers, begin_draw to end_draw), the parts setting their
## nodes' state (BattleDrawState st, as init_draw's). The enemy and the rows,
## then (but while a boss talks, which shows its words) the current deck, the
## info panels' textures when due, the hand, the legend, the effects in
## ANIMATE and the attack texts.
func draw(st: BattleDrawState, world: bool) -> void:
	_layers.begin_draw(st, world)
	for o in _objects:
		o.draw(st)
	if mode == TALKING:
		_manager().setDialog(_dialog)
	else:
		# The battle interface is 3D geometry at z = STANDARD_Z_DEPTH (-2),
		# the plane of the walls of the player's node: draw it without the
		# depth test, so that a wall there does not hide it (COTZ-011).
		st.ignore_depth = true
		current_deck.draw(st)
		if update_info:
			enemy_row.updateTexture()
			party_row.updateTexture()
			update_info = false
		hand.draw(st)
		legend.setSupport(_is_support_mode())
		legend.draw(st)
		st.ignore_depth = false
		if mode == ANIMATE:
			animation.draw(st)
		st.ignore_depth = true
		_texts.draw(st)
		st.ignore_depth = false
	_layers.end_draw()


## Decision 2 (phase 5's battle part): the starter's 3D after the battle's
## drawing goes on in its last layer: the weather's front pass's slot
## (BattleLayers.after_slot) and the minimap's parts (show_after).
func after_slot() -> float:
	return _layers.after_slot()


func show_after(key: Variant, make: Callable) -> GeometryInstance3D:
	return _layers.show_after(key, make)


## The battle's top layer, its scene's nodes over the starter's 2D
## (BattleLayers.begin_top to end_top): the parts', then the result or the
## spoils screen, the legend's and the tutorial's. st: the state the
## starter's 2D left.
func draw_top_layer(st: BattleDrawState) -> void:
	_layers.begin_top()
	for o in _objects:
		o.drawTopLayer(st)
	if mode == RESULT:
		_result_screen.drawResult(st)
	elif mode == SPOILS:
		_spoils_screen.drawSpoils(st)
	legend.drawTopLayer(st)
	_tutorial.show_top_page(st)
	_layers.end_top()


# --- The nodes ---

## Runs nodes of the battle's parts until the scene goes (or they free
## themselves).
func hold(nodes: Array[Node]) -> void:
	for node in nodes:
		add_child(node)


## Runs the current deck's nodes in place of the previous deck's: only the
## current deck moves, as in the legacy battle.
func _set_deck(nodes: Array[Node]) -> void:
	# A deck set again has made new nodes already (its old ones are gone).
	for node in _deck:
		if is_instance_valid(node):
			node.free()
	_deck = nodes
	for node in _deck:
		add_child(node)


## Runs an attack text's life (AttackText.add); the text fades and the node
## frees itself (RisingText.faded), or it goes with the scene.
func hold_text(text: RisingText) -> void:
	add_child(text)
