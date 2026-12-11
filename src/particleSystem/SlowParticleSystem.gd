class_name SlowParticleSystem
extends ParticleSystem
## Port of particleSystem.SlowParticleSystem (the clock effect).

var hasStarted: bool = false
var hourTheta: float = 0.0
var minuteTheta: float = 0.0
var fadeSpeed: float = 0.05

## Java overloads: (AnimSettings, BattleEnemy) and (AnimSettings).
func _init(p_settings = null, p_enemy = null) -> void:
	super(p_settings, p_enemy)

func update(elapsedTime, body = null):
	super.update(elapsedTime)
	hourTheta += 60.0 * elapsedTime
	minuteTheta += 720.0 * elapsedTime

func start(st: BattleDrawState):
	pass

func end(st: BattleDrawState):
	pass

## The clock's quad and each hand's (Java: the particle drawn in a
## beginQuads/end block of its own, from the identity moved to the source,
## the hands turned) are a PanelQuad in the slot of their batch
## (Particle.show_particle); the coroutine still starts in the first draw, and
## the particle's position and life are set as before.
func draw(st, t = null, pPos = null):
	if not hasInited:
		loadGLTextures()
		hasInited = true
	if not hasStarted:
		hasStarted = true
		for p in particles:
			p.setLife(0.0001)
		_animate()
	var source = settings.getVector(AnimSettings.SOURCE)
	var at_source := BattleDrawState.at(source.x, source.y, source.z)
	var p = particles[0]
	p.setPosition(Vector3f.new())
	bindTexture(st, 0)
	var l: float = p.getLife()
	p.show_particle(st, at_source, [get_instance_id(), &"clock"])
	p.setLife(l + 0.5)

	# For FPS = 60, angle+=2 for FPS = 30
	bindTexture(st, 1)
	p.show_particle(st, BattleDrawState.turned(at_source, hourTheta, 0, 0, 1), [get_instance_id(), &"hour"])

	bindTexture(st, 2)
	p.show_particle(st, BattleDrawState.turned(at_source, minuteTheta, 0, 0, 1),
			[get_instance_id(), &"minute"])

	p.setLife(l)

## Java: the anonymous Thread of draw (runs as a coroutine, not awaited). Its
## sleeps are the battle's effects' timers (BattleEffects.sleep; step C of the
## battle, part 5): plainDestroy and the fade decide the battle's waits.
func _animate() -> void:
	var effects := BattleEffects.running()
	assert(effects != null, "SlowParticleSystem: the clock animates in a battle")
	if effects == null:
		return
	var fadeingUp: bool = true
	while fadeingUp:
		for p in particles:
			p.addLife(fadeSpeed)
			fadeingUp = p.getLife() < 0.5
		await effects.sleep(30)
	await effects.sleep(750)
	plainDestroy()
	var fadeingDown: bool = true
	fadeSpeed = 0.025
	while fadeingDown:
		for p in particles:
			p.addLife(-fadeSpeed)
			fadeingDown = p.getLife() > 0
		await effects.sleep(30)
