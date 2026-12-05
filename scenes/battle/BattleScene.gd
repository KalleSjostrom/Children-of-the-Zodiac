class_name BattleScene
extends Node
## The scene of a battle (step C of the battle; docs/ARCHITECTURE.md section
## 15), made by its BattleManager. It is in the tree exactly while the battle
## is updated: under the floor's scene from Labyrinth.enterBattle to
## leaveBattle, which frees it, or as a boss area's own scene
## (BossBattleArea.create_scene), freed with the mode.
##
## Part 1: it runs the battle's slides (Slide), which move themselves while
## it is in the tree: the battle's own (hold: the rows, the legend, the
## enemy's card and the attack name's background) and the current deck's
## (set_deck: the deck's and its weapon slots'). Its parts make them
## (Hideable.startSlide); the scene frees them when it lets go of them (with
## itself, or the previous deck's at set_deck), and each part keeps where its
## slide stopped: a deck lives on its character from battle to battle.
##
## Part 2: it runs the attack texts' lives (RisingText: hold_text), each
## from the frame after AttackText.add until it fades or the scene goes.

## The current deck's slides.
var _deck: Array[Slide] = []


func _init() -> void:
	name = "Battle"


## Runs the battle's own slides.
func hold(slides: Array[Slide]) -> void:
	for slide in slides:
		add_child(slide)


## Runs the current deck's slides in place of the previous deck's: only the
## current deck moves, as in the legacy battle.
func set_deck(slides: Array[Slide]) -> void:
	# A deck set again has made new slides already (its old ones are gone).
	for slide in _deck:
		if is_instance_valid(slide):
			slide.free()
	_deck = slides
	for slide in _deck:
		add_child(slide)


## Runs an attack text's life (AttackText.add); the text fades and the node
## frees itself (RisingText.faded), or it goes with the scene.
func hold_text(text: RisingText) -> void:
	add_child(text)
