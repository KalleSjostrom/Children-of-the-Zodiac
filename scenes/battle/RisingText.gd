class_name RisingText
extends Node
## The life of one of a battle's attack texts (the damage, "Miss", "Critical
## Hit!", a cure, the open wound's; step C of the battle, part 2;
## docs/ARCHITECTURE.md section 15): it runs out at SPEED, and the text rises
## and fades with it (AttackTextText.place_text: (1 − life) / 5 up, life as
## its alpha). Its legacy text (AttackTextText.startLife) makes it when the
## text is added; AttackText reads its life to draw the text and drops the
## text when it fades (faded), where the battle waits on the texts
## (AttackText.isDone: the ANIMATE mode's end).
##
## It runs only in the tree: a BattleScene runs it while the battle runs and
## frees it with itself; the text takes back its life (ended). It steps first
## in the frame (process_priority), before Main updates the game, where the
## legacy battle stepped its texts: first in its update, after the slides.

## Emitted in the frame its life runs out: the text is gone (it frees itself
## at the end of the frame).
signal faded

## Emitted when the node goes: its life then.
signal ended(life: float)

## Life a second: the legacy step, AttackTextText's FADE × LOGIC_INTERVAL
## (0.008) an update, at 60 updates a second (decision 6: today's speed).
## 0.48 × 1/60 is 0.008 exactly: 125 steps from 1 to gone.
const SPEED := 0.48

## 1 when the text is added, gone at 0 or below.
var life: float = 1.0


func _init(p_life: float = 1.0) -> void:
	name = "RisingText"
	process_priority = -1
	life = p_life


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		ended.emit(life)


func _process(delta: float) -> void:
	life -= SPEED * Main.frame_seconds(delta)
	if not life > 0:
		set_process(false)
		faded.emit()
		queue_free()
