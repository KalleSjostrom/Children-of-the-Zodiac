class_name BattleLog
extends RefCounted
## Dev only: with --battle-log (Main) every logic event of a battle is printed
## to the log, one line each, so that two runs can be compared
## (tools/parity/battle_log_compare.py): the check that step C of the battle
## keeps its logic (plan 9.4, "Results of step C, part 1"):
##
##   [battle] t=<ms> <event> [<key>=<value> ...] rng=<j>/<s>/<v>/<p>/<r>
##
## t is the game clock (J.currentTimeMillis: in a --seed run the game time,
## else the wall clock), as the audio log's. rng counts the random draws so far:
## J's generator (j: J.random and the other J draws), the seeds it gave out (s:
## J.nextSeed, a JRandom made without a seed in a --seed run), Values.rand (v),
## ParticleSystem.rand (p: the card effects' particles) and every JRandom (r);
## equal counts at every event mean the same draws in the same order between
## the events.
##
## The events (the battle's logic, never its motion: a slide, a card's move or
## a text's rise may change speed in step C, decision 6, and the log must still
## compare):
##   start      the battle: the place, boss, the enemies and the party with life
##   mode       the battle's mode changed (checked at the end of each update):
##              from->to; WAIT is a wait of the battle's (BattleScene.WAIT)
##   button     a button the battle acted on (BattleScene's update)
##   turn       a party member's turn (BattleScene._init_new_round): shuffle=1 when its
##              deck is dealt anew first; the shown cards; every creature's life
##   enemy-turn an enemy's turn (BattleScene._switch_mode): its attack and target, or
##              talk=1 for a boss's words; every creature's life
##   cards      the cards played (BattleScene._finish_round) and the target
##   effect     a card's effect starts (BattleAnimation._addSystem)
##   impact     a card's effect hits (its packet destroyed: the damage, the
##              cure or the miss is decided then)
##   enemy-hit  an enemy's attack hits (its hit frame: EnemyLogic)
##   text       an attack text (AttackText.add): what it says, red or green,
##              where (a damage, a cure, "Miss", "Crit…", an effect's name)
##   spoils     the spoils (SpoilsScreen.calcSpoils): experience, gold, the
##              dropped item, each party member's experience and level up
##   end        the battle is left (BattleStarter.leaveBattle)

## True with --battle-log (Main).
static var enabled := false

const MODE_NAMES := {
	BattleScene.IDLING: "IDLING", BattleScene.BATTLING: "BATTLING",
	BattleScene.ENEMY_TURN: "ENEMY_TURN", BattleScene.GAME_OVER: "GAME_OVER",
	BattleScene.ANIMATE: "ANIMATE", BattleScene.RESULT: "RESULT",
	BattleScene.EXIT: "EXIT", BattleScene.TALKING: "TALKING",
	BattleScene.EXIT_TO_NEXT: "EXIT_TO_NEXT", BattleScene.SPOILS: "SPOILS",
	BattleScene.WAITING: "WAITING", BattleScene.TUTORIAL: "TUTORIAL",
}


## An event with its details ("key=value" pairs, space separated).
static func event(what: String, details: String = "") -> void:
	if not enabled:
		return
	var line := "[battle] t=%d %s" % [J.currentTimeMillis(), what]
	if details != "":
		line += " " + details
	print(line + " rng=" + rng())


## The random draws so far (see the header).
static func rng() -> String:
	return "%d/%d/%d/%d/%d" % [J.draws, J.seeds, Values.rand.draws, ParticleSystem.rand.draws,
		JRandom.all_draws]


## A mode's name (BattleScene.mode).
static func mode_name(mode: int) -> String:
	if mode == BattleScene.WAIT:
		return "WAIT"
	return MODE_NAMES.get(mode, str(mode))


## Every creature of the battle with its life: the party, then the enemies.
static func lives(characters: Array, enemies: Array) -> String:
	var parts: Array[String] = []
	for c in characters:
		parts.append("%s:%s" % [_name(c.getName()), c.getLife()])
	var e: Array[String] = []
	for c in enemies:
		e.append("%s:%s" % [_name(c.getName()), c.getLife()])
	return "party=%s enemies=%s" % [",".join(parts), ",".join(e)]


## Cards as name:level, comma separated (GLCards or Cards).
static func cards(list: Array) -> String:
	var parts: Array[String] = []
	for c in list:
		var card = c.getCard() if c is GLCard else c
		parts.append("%s:%d" % [_name(card.getName()), card.getLevel()])
	return ",".join(parts) if not parts.is_empty() else "-"


## A name with its spaces as underscores (one token).
static func _name(n) -> String:
	return str(n).replace(" ", "_")


## Quoted text (a text the battle shows).
static func quoted(s) -> String:
	return "\"%s\"" % str(s).c_escape()
