class_name Attack
extends RefCounted
## Port of battle.enemy.Attack: the name of an enemy attack, sliding in at the
## bottom of the screen on top of an AttackBackground.
## Port note: the text width uses Graphics._stringWidth(name, 50) in place of
## TextManager.createRenderer(50).getBounds(name).
##
## Step C of the battle, part 3 (docs/ARCHITECTURE.md section 15): in a battle
## the name slides on a NameSlide node that the battle's scene runs
## (startName; BattleEnemy.startNodes); setAttackName, show, hide and the
## draw's reads go to it, and the draw steps it where the legacy stepped pos.

## Bridge (phase 4.4's rollout, part 4): the node of a line over its shadow.
const SHADOW_TEXT := "res://scenes/ui/ShadowText.tscn"
const Y_POS = 735
var pos: int = 0
var startPos: int = 0
var visible: bool = false
var dest: int = 0
var name = ""
var ab = null
## The node the name slides on while a battle's scene runs it (startName);
## null otherwise.
var name_slide: NameSlide = null


func _init() -> void:
	ab = AttackBackground.new()
	setAttackName("Death Claw Super")


func setAttackName(name):
	self.name = name
	var w: float = Graphics._stringWidth(str(name), 50)
	var width: int = J.round(w / 2)
	startPos = -width
	pos = startPos
	dest = 512 - width
	if name_slide != null:
		name_slide.setup(pos, startPos, dest, name_slide.shown)


## A new node for the battle's scene to run (BattleScene.hold), which takes
## over the name's place; a node still in an earlier scene goes first.
func startName() -> NameSlide:
	if is_instance_valid(name_slide):
		name_slide.free()
	name_slide = NameSlide.new()
	name_slide.setup(pos, startPos, dest, visible)
	name_slide.ended.connect(_nameEnded)
	return name_slide


## The node goes (its scene let go of it): the name keeps its place.
func _nameEnded() -> void:
	pos = int(name_slide.pos)
	visible = name_slide.shown
	name_slide = null


func initDraw(g):
	ab.initDraw(g)


func show():
	if name_slide != null:
		name_slide.shown = true
	else:
		visible = true
	ab.show()


func hide():
	if name_slide != null:
		name_slide.pos = name_slide.start
		name_slide.shown = false
	else:
		pos = startPos
		visible = false
	ab.hide()


## Draws the background and, while it shows, the name sliding in (its node's
## step, NameSlide.step: 60 px a draw at 60 draws a second). Bridge (phase
## 4.4's rollout, part 4, step B, docs/ARCHITECTURE.md section 15): each
## drawWithShadow is a ShadowText node on the UI layer in the frame's 2D order
## (_show_with_shadow: the same state changes).
func draw(g):
	ab.draw(g)
	assert(name_slide != null, "Attack: a battle's attack name slides on its node")
	if name_slide != null and name_slide.shown:
		g.loadIdentity()
		g.setFontSize(46)
		name_slide.step()
		var x: int = int(name_slide.pos)
		var shadowX: int = dest + absi(x - dest)
		_show_with_shadow(g, shadowX + 3, Y_POS + 3, JColor.BLACK)
		_show_with_shadow(g, x, Y_POS)


## Bridge (phase 4.4's rollout, part 4): Graphics.drawWithShadow(name, x, y,
## c) without the drawing (Graphics.place_with_shadow: the text colours and drawString's
## setColor(color) after each line), shown by the frame's next ShadowText on
## the UI layer at the size and in the font set now, in the material of the
## 2D state here (the alpha test BattleEnemy.draw sets: GREATER .1). Nothing
## is shown for an empty name (the legacy drawing draws nothing then).
func _show_with_shadow(g, x: int, y: int, c = null) -> void:
	var mat: Material = g.canvas_material()
	var colours: Array[Color] = g.place_with_shadow(c)
	var text := str(name)
	if text == "":
		return
	var view = g.show_ui(SHADOW_TEXT, Graphics.UI_LAYER)
	if view != null:
		view.show_text(text, Vector2i(x, y), MenuText.role(Graphics.getCurrentFontSize()), colours[0], colours[1],
				Graphics.font_bold(), mat)
