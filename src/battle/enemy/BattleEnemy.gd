class_name BattleEnemy
extends Object2D
## Port of battle.enemy.BattleEnemy: wraps a normal enemy (character.Enemy)
## into a 3D BattleEnemy which can be drawn, animated and battled against.
##
## Port notes:
## * Static setColor(float[]) is setColorStatic(c); the instance
##   setColor(Vector3f) keeps its name.
## * Fields named like methods: attack_ (the Attack name display), slice_,
##   shouldHit_.
## * The Java threads (attack animation, shake, rise, color recovery, slice)
##   are coroutines on the enemy's EnemyMotion node (step C of the battle,
##   part 4; docs/ARCHITECTURE.md section 15), which owns their timers and
##   state (startNodes): the attack's frames (play_frames: attack() is a
##   coroutine that returns at once to a caller that does not await it, and
##   does each frame's work here), the shake, the rise, the colour's recovery
##   and the slice; the draw and getTempHeight read the node. The fields below
##   keep the motion's state while no node runs it.
## * drawSlice(g, texIndex, coordIndex) and drawSlice(g, texture, x, y, z)
##   are merged: an int second argument selects the first overload.

static var color = null
static var usedColor = null
var test1: float = 0.0
var test2: float = 0.0
var xs: float = 0.0
var hitting: bool = false
var images = null
var info = null
var killed: bool = false
var rounds: int = 0
var attack_ = null
var card = null
var risey: float = 0.0
var shakeoffy: float = 0.0
var shakeoffx: float = 0.0
var mode: int = 0
var origHeight: float = 0.0
var origWidth: float = 0.0
var particleSystem: Array = []
var tempSource = null
var enemy = null
var slice_: bool = false
var useCritImage: bool = false
## The enemy's node (_show_view).
const ENEMY_VIEW := preload("res://scenes/battle/EnemyView.tscn")
var xsSpeed: float = 0.0
var life: float = 0.0
## The battle (its BattleScene, whose logic the attack frames call).
var battle = null
var shouldHit_: bool = false
var preloadedSystem = null
## The packets whose nodes finished in this update's steps (they leave
## right after their step, as the legacy isDead read did).
var _finished: Array = []
## The node of the enemy's motion while a battle's scene runs it
## (startNodes); null otherwise.
var motion: EnemyMotion = null


## Wraps the given enemy into a 3D BattleEnemy.
func _init(enemy = null) -> void:
	super(enemy.getImages().size() + 1)
	if color == null:
		setColorStatic([1.0, 1.0, 1.0, 1.0])
	currentList = enemy.getStartFrame()
	images = enemy.getImages()
	info = enemy.getInfo()
	self.enemy = enemy

	attack_ = Attack.new()
	card = EnemyCard.new()


static func setColorStatic(c):
	color = c
	usedColor = Values.copyArray(color)


## Loads a texture for each animation frame of the enemy.
func initDraw(st: BattleDrawState):
	for i in images.size():
		loadTexture(images[i], i)
	setSize(0, info.get_(EnemyInfo.SCALE))
	origWidth = width
	origHeight = height
	createCoords()
	attack_.initDraw(st)
	card.initDraw(st)


## Java: update(float elapsedTime) in milliseconds. The slides of the attack
## name's background and of the card move themselves (startNodes; step C of
## the battle, part 1). The particle systems step on their packets' nodes
## (ParticleSystemPacket.update; part 5), here, first in the battle's
## update; a packet whose node finished in its step (part 7: the signal, not
## the isDead read) leaves the list and lets go of its node (release).
func update(progress = null):
	var elapsedTime: float = float(progress) if progress != null else 0.0
	for psp in particleSystem.duplicate():
		psp.update(elapsedTime / 1000.0)
		if _finished.has(psp):
			_finished.erase(psp)
			psp.release()
			particleSystem.erase(psp)


## A packet joins the list: its node runs (ParticleSystemPacket.startNode),
## and its end is waited on (finished).
func _join(psp) -> void:
	particleSystem.append(psp)
	var node: EffectPacket = psp.startNode()
	if node != null:
		node.finished.connect(_finish.bind(psp))


func _finish(psp) -> void:
	_finished.append(psp)


## New nodes for the battle's scene to run (BattleScene.hold): the slides of
## the attack name's background and of the enemy's card (part 1), the attack
## name's slide (part 3) and the enemy's motion (part 4).
func startNodes() -> Array[Node]:
	return [attack_.ab.startSlide(), card.startSlide(), attack_.startName(), startMotion()]


## A new node of the enemy's motion, which takes over its state; a node still
## in an earlier scene goes first.
func startMotion() -> EnemyMotion:
	if is_instance_valid(motion):
		motion.free()
	motion = EnemyMotion.new()
	motion.setup(shakeoffx, shakeoffy, mode, risey, usedColor, slice_, life, xs, xsSpeed)
	motion.ended.connect(_motionEnded)
	return motion


## The node goes (with its scene): the enemy keeps its state, and its own
## colour when a recovery was running (the legacy recovery's end).
func _motionEnded() -> void:
	shakeoffx = motion.shake_x
	shakeoffy = motion.shake_y
	mode = motion.shake_mode
	risey = motion.rise_y
	usedColor = Values.copyArray(color) if motion.isRecovering() else motion.colour.duplicate()
	slice_ = motion.isSlicing()
	life = motion.slice_life
	xs = motion.slice_xs
	xsSpeed = motion.slice_speed
	motion = null


## Creates the texture coordinates for the enemy texture. (Java:
## createCoords(); a single int argument goes to Object2D.createCoords(int).)
func createCoords(saveW = null, saveH = null, handW = null, handH = null):
	if saveW != null:
		super.createCoords(saveW)
		return
	createCoordList(1)

	var x: float = info.get_(EnemyInfo.X_OFFSET)
	createCoordFor((-width / 2) + x, (width / 2) + x, 0, X)
	var y: float = info.get_(EnemyInfo.HEIGHT)
	createCoordFor(y, y + height, 0, Y)
	createCoordFor(0, 0, 0, Z)


## Slices the enemy for 1500 ms (its node: EnemyMotion.slice).
func slice():
	assert(motion != null, "BattleEnemy: a battle's enemy moves on its node")
	if motion != null:
		motion.slice()


## The red flash while a critical hit hides the enemy (the Java's
## fadeOldSchoolColorWhite(.8, 0, 0, .5)): a Fade node of the battle's top
## layer (BattleLayers.show_top) in that colour, the white image bound; the
## colour white after it.
func drawTopLayer(st: BattleDrawState):
	if useCritImage and not isVisible():
		st.color = Color(0.8, 0, 0, 0.5)
		var tint := st.color
		var mat := st.canvas_material()
		if st.skip_image(Graphics.whiteFadeImage) != null:
			var fade = BattleLayers.show_top(Graphics.FADE_VIEW)
			if fade != null:
				fade.show_colour(tint, mat)
		st.color = Color(1, 1, 1, 1)


## Draws the enemy, its particle systems, the attack name and the card.
## The enemy's frame or slice is an EnemyView node in the layer and slot of
## its batch (_show_frame, _show_slice). Step C, part 4: the offsets, the
## height, the colour and the slice are its node's (EnemyMotion), and the
## slice's step stays here (stepSlice). The attack name and the card are
## drawn with the alpha test GREATER .1, which stays GREATER 0 after them.
func draw(st: BattleDrawState, alpha = null, angle = null, origin = null, lastOrigin = null):
	assert(motion != null, "BattleEnemy: a battle's enemy moves on its node")
	if motion == null:
		return
	if not killed:
		var mv := BattleDrawState.at(motion.shake_x, motion.shake_y + motion.rise_y,
				info.get_(EnemyInfo.DEPTH))
		var c: Array = motion.colour
		st.color = Color(c[0], c[1], c[2], 1.0)
		if isVisible():
			if motion.isSlicing():
				motion.stepSlice()
				_show_slice(st, mv, currentList, 0)
			else:
				_show_frame(st, mv, currentList, 0)

		for psp in particleSystem.duplicate():
			psp.draw(st)
		st.set_grey(1)
		st.alpha_test = true
		st.set_alpha_greater(0.1)
		attack_.draw(st)
		st.set_alpha_greater(0)
		card.draw(st)
	st.set_grey(1)


## Object2D.drawTex(g, texIndex, coordIndex) (draw3D's quad) at mv: the
## texture bound and the last texture coordinate; the quad, in eye space, to
## the EnemyView in the enemy's slot.
func _show_frame(st: BattleDrawState, mv: Transform3D, texIndex: int, coordIndex: int) -> void:
	if texture[texIndex] == null:
		return
	var tex: GameTexture = texture[texIndex].getTexture()
	var tc = tex.getImageTexCoords()
	var cl: Array = coordList[coordIndex]
	var x: Array = cl[0]
	var y: Array = cl[1]
	var z: Array = cl[2]
	st.texture = tex
	var corners := PackedVector3Array([Vector3(x[0], y[0], z[0]), Vector3(x[1], y[0], z[0]),
		Vector3(x[1], y[1], z[1]), Vector3(x[0], y[1], z[1])])
	var uvs := PackedVector2Array([Vector2(tc.left(), tc.bottom()), Vector2(tc.right(), tc.bottom()),
		Vector2(tc.right(), tc.top()), Vector2(tc.left(), tc.top())])
	st.uv = Vector2(tc.left(), tc.top())
	_show_view(st, mv, _eye(mv, corners), uvs)


## The Java drawSlice at mv: the per-draw values (test1, test2; the slide xs
## and the alpha life are the node's, stepped before: EnemyMotion.stepSlice),
## the colour at alpha life, the texture bound and the last texture
## coordinate; the two quads, in eye space, to the EnemyView in the enemy's
## slot.
func _show_slice(st: BattleDrawState, mv: Transform3D, texIndex: int, coordIndex: int) -> void:
	if self.texture[texIndex] == null:
		return
	var tex: GameTexture = self.texture[texIndex].getTexture()
	var cl: Array = coordList[coordIndex]
	var x: Array = cl[0]
	var y: Array = cl[1]
	var z: Array = cl[2]
	var sx: float = motion.slice_xs
	var ys: float = sx * 0.3

	var y1: float = info.get_(EnemyInfo.HEIGHT)
	var y0: float = y1 + height
	var ym: float = info.get_(EnemyInfo.MIDDLE_POINT)
	var p: float = (y0 - ym) / (y0 - y1)

	test1 = p + 0.1
	test2 = p - 0.1
	var test1c: float = 1 - test1
	var test2c: float = 1 - test2

	var testy1: float = y[0] + (y[1] - y[0]) * test1c
	var testy2: float = y[0] + (y[1] - y[0]) * test2c
	var c: Array = motion.colour
	st.color = Color(c[0], c[1], c[2], motion.slice_life)
	st.texture = tex
	var corners: PackedVector3Array = _eye(mv, PackedVector3Array([
		Vector3(x[0] + sx, testy1 + ys, z[0]), Vector3(x[1] + sx, testy2 + ys, z[0]),
		Vector3(x[1] + sx, y[1] + ys, z[1]), Vector3(x[0] + sx, y[1] + ys, z[1])]))
	corners.append_array(_eye(mv, PackedVector3Array([
		Vector3(x[0], y[0], z[0]), Vector3(x[1], y[0], z[0]),
		Vector3(x[1], testy2, z[1]), Vector3(x[0], testy1, z[1])])))
	var uvs := PackedVector2Array([Vector2(0, test1), Vector2(1, test2), Vector2(1, 0), Vector2(0, 0),
		Vector2(0, 1), Vector2(1, 1), Vector2(1, test2), Vector2(0, test1)])
	st.uv = Vector2(0, test1)
	_show_view(st, mv, corners, uvs)


## The EnemyView where the battle's drawing is, in the slot of the enemy's
## batch (BattleLayers.show_node), with the quads (eye space) in the state's
## colour, normal (under mv) and material.
func _show_view(st: BattleDrawState, mv: Transform3D, corners: PackedVector3Array,
		uvs: PackedVector2Array) -> void:
	var view: EnemyView = BattleLayers.show_node(get_instance_id(), func() -> GeometryInstance3D: return ENEMY_VIEW.instantiate()) as EnemyView
	if view != null:
		view.show_quads(st.material(), corners, uvs, st.color, mv.basis * st.normal)


## Points under mv in eye space.
static func _eye(mv: Transform3D, points: PackedVector3Array) -> PackedVector3Array:
	var ev := PackedVector3Array()
	ev.resize(points.size())
	for i in points.size():
		ev[i] = mv * points[i]
	return ev


func setScale():
	width *= 0.95
	height *= 0.95
	createCoords()


func isHitting():
	return hitting


## Starts the animation of the enemy attack (Java: separate threads).
func hit(i, target):
	if i == AttackInfo.NOP:
		return
	if i.getType() == Slot.NO_TYPE:
		attack(i, target)
	else:
		attack_.setAttackName(i.getName())
		card.setImage(i.getType(), i.getElement())
	if not hitting:
		hitting = true
		_hitThread(i, target)


func _hitThread(i, target) -> void:
	card.show()
	attack_.show()
	match i.getType():
		Slot.SUPPORT:
			await attack(i, target)
		Slot.MAGIC:
			await attack(i, target)
		Slot.ATTACK:
			await attack(i, target)
	card.hide()
	attack_.hide()


## Runs the frames of the attack (a coroutine; Java slept between frames):
## the timeline is the node's (EnemyMotion.play_frames: each frame lasts its
## time on the game clock; the legacy subtracted the time a frame's work took,
## which the game clock now counts), each frame's work is _attackFrame's.
func attack(info, target):
	var frames: Array = info.getFrames()
	var times := PackedInt32Array()
	for frame in frames:
		times.append(frame.getAnimTime())
	# The attack's own state, as the coroutine's locals were.
	var state := {"def": 0, "hasHit": false}
	assert(motion != null, "BattleEnemy: a battle's enemy moves on its node")
	if motion != null:
		await motion.play_frames(times, _attackFrame.bind(frames, target, state))
	if not state.hasHit:
		shouldHit_ = true
	currentList = state.def
	hitting = false


## The work of an attack's frame when it starts (attack): its picture, sound,
## music, the party's row, the card systems, the rise, the hit, the exit and
## the shakes, in the legacy's order.
func _attackFrame(i: int, frames: Array, target, state: Dictionary) -> void:
	var frame = frames[i]
	currentList = frame.getFrame()
	if frame.isDefault():
		state.def = frame.getFrame()
	if frame.playSoundEffect():
		var s: String = frame.getSoundEffect()
		SoundPlayer.playSound(Values.BattleSoundEffects + s + ".wav")
	if frame.shouldSwitchMusic():
		var s: String = frame.getMusic()
		battle.change_music(s, frame.getAnimTime())
	if frame.characterMode() > 0:
		match frame.characterMode():
			1:
				battle.test_show_characters()
			2:
				battle.test_hide_characters()
	if frame.shouldClearSystems():
		for psp in particleSystem:
			psp.release()
		particleSystem.clear()
		_finished.clear()
	if frame.hasCard() and frame.shouldPreload():
		preloadedSystem = frame.getCardSystem(self, target)
	elif frame.hasCard():
		if preloadedSystem == null:
			_join(frame.getCardSystem(self, target))
		else:
			_join(preloadedSystem)
			preloadedSystem = null
		frame.getCard().playSound()
	if frame.shouldRise():
		rise(frame.getAnimTime(), frame.getRiseSpeed())
	if not state.hasHit and frame.shouldHit():
		shouldHit_ = true
		state.hasHit = true
	if frame.shouldExit():
		exit()
	var f: bool = frame.shouldShake() or frame.shouldCameraShake()
	if f:
		if frame.shouldShake():
			shake(frame.getAnimTime())
		if frame.shouldCameraShake():
			CameraShake.shake(frame.getAnimTime())


func exit():
	battle.exit_to_next()


func setTempSource(source):
	tempSource = source


func getTempSource():
	return tempSource


## Shakes the enemy for the given time in milliseconds (its node's
## coroutine: EnemyMotion.shake).
func shakeit(time):
	assert(motion != null, "BattleEnemy: a battle's enemy moves on its node")
	if motion != null:
		motion.shake(time)


func shake(time):
	shakeit(time)


## Makes the enemy rise and fall during the given time (Java: a thread; its
## node's coroutine: EnemyMotion.rise).
func rise(time, speed):
	assert(motion != null, "BattleEnemy: a battle's enemy moves on its node")
	if motion != null:
		motion.rise(time, speed)


## Changes the color of the enemy to the new color; it then recovers by
## moving along the vector from the new color to the old one (its node's
## coroutine: EnemyMotion.change_colour).
func changeColor(newColor):
	if newColor == null:
		return
	width = origWidth
	height = origHeight
	createCoords()
	assert(motion != null, "BattleEnemy: a battle's enemy moves on its node")
	if motion != null:
		motion.change_colour(newColor, color)


func cancelColorChange():
	if motion != null:
		motion.colour = Values.copyArray(color)
	else:
		usedColor = Values.copyArray(color)


## Java: setColor(Vector3f color).
func setColor(c):
	var used: Array = motion.colour if motion != null else usedColor
	used[0] = c.x
	used[1] = c.y
	used[2] = c.z


func shouldHit():
	return shouldHit_


func resetHit():
	shouldHit_ = false


## Hides this enemy for the given time (ms).
func setHideTimer(hideTime, criticalHit):
	hideFor(hideTime)
	self.useCritImage = criticalHit


func kill():
	killed = true


func getInfo():
	return info


func next(i = null):
	return null


func wouldLikeToTalk():
	if has_method("wantsToTalk"):
		return call("wantsToTalk", rounds)
	return false


func increment():
	rounds += 1


func shouldHitAfterTalk():
	return rounds > BossDialog.BEGINNING


func setDialog(i, d = null):
	rounds = i


func getDialogIndex():
	return rounds


func getNextPlace():
	return enemy.getNextPlace()


func oneTurn():
	pass


func getTarget(characters, i):
	var t: int = i.getTarget()
	if t == CharacterRow.RANDOM:
		t = EnemyLogic.calcTarget(characters)
	return t


func getCurrentImageName():
	return images[currentList]


func getEnemy():
	return enemy


func getSourceColor():
	return Values.copyArray(color)


func getTempHeight():
	return motion.rise_y if motion != null else risey


func setBattle(battle):
	self.battle = battle
