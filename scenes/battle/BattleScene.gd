class_name BattleScene
extends Node
## The scene of a battle (step C of the battle; docs/ARCHITECTURE.md section
## 15), made by its BattleManager. It is in the tree exactly while the battle
## is updated: under the floor's scene from Labyrinth.enterBattle to
## leaveBattle, which frees it, or as a boss area's own scene
## (BossBattleArea.create_scene), freed with the mode.
##
## It runs the nodes that own the battle's motion. Its parts make them from
## their own state; the scene frees them when it lets go of them (with
## itself, or the previous deck's at set_deck), and each part takes back its
## state then: a deck lives on its character from battle to battle.
## * Part 1: the slides (Slide): the battle's own (hold: the rows, the legend,
##   the enemy's card and the attack name's background) and the current
##   deck's (set_deck: the deck's and its weapon slots').
## * Part 2: the attack texts' lives (RisingText: hold_text), each from the
##   frame after AttackText.add until it fades or the scene goes.
## * Part 3: the current deck's cards (MovingCard) and its weapon's slots and
##   mode icon (Flip), with the deck's slides (set_deck); the attack name's
##   slide (NameSlide, hold).
## * Part 4: the enemy's motion (EnemyMotion, hold: its attacks' frames, its
##   shake, rise, colour and slice); the parts' hide timers (HideTimer, hold);
##   the spoils screen's steps (SpoilsSteps, hold).
## * Part 5: the effects (BattleEffects, hold: the effects' timers, and an
##   EffectPacket node for each packet while it runs).
## * Part 6: the drawing's layers (BattleLayers: the scene places and orders
##   the 3D nodes and the texts' nodes the drawing shows, from begin_draw to
##   end_draw) and the floor camera's shake (CameraShake, hold).

## The current deck's nodes.
var _deck: Array[Node] = []
## The drawing's layers.
var _layers := BattleLayers.new()


func _init() -> void:
	name = "Battle"
	add_child(_layers)


## The frame's drawing of the battle starts (BattleManager.initDraw or draw,
## once a frame): what it shows goes into the scene's layers.
func begin_draw(g) -> void:
	_layers.begin_draw(g)


## The frame's drawing of the battle ends (BattleManager.draw).
func end_draw(g) -> void:
	_layers.end_draw(g)


## Runs nodes of the battle's parts until the scene goes (or they free
## themselves).
func hold(nodes: Array[Node]) -> void:
	for node in nodes:
		add_child(node)


## Runs the current deck's nodes in place of the previous deck's: only the
## current deck moves, as in the legacy battle.
func set_deck(nodes: Array[Node]) -> void:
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
