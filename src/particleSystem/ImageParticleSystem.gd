class_name ImageParticleSystem
extends ParticleSystem
## Port of particleSystem.ImageParticleSystem.

var currentImage: int = 0
var hasStarted: bool = false

## Java overloads: (AnimSettings, BattleEnemy) and (AnimSettings).
func _init(p_settings = null, p_enemy = null) -> void:
	super(p_settings, p_enemy)

func update(elapsedTime, body = null):
	super.update(elapsedTime)

func start(g):
	pass

func end(g):
	pass

## Bridge (phase 4.4's rollout, part 5, step B, docs/ARCHITECTURE.md section
## 15): the image's quad is a PanelQuad in the slot of its batch
## (Particle.show_particle); the coroutine still starts in the first draw.
func draw(g, t = null, pPos = null):
	if not hasInited:
		loadGLTextures()
		hasInited = true
	if not hasStarted:
		hasStarted = true
		for p in particles:
			p.setLife(0.0001)
		_animate()

	bindTexture(g, currentImage)
	particles[0].show_particle(g, [get_instance_id(), &"image"])

## Java: the anonymous Thread of draw (runs as a coroutine, not awaited). Its
## sleeps are the battle's effects' timers (BattleEffects.sleep; step C of the
## battle, part 5): plainDestroy and the fade decide the battle's waits.
func _animate() -> void:
	var effects := BattleEffects.running()
	assert(effects != null, "ImageParticleSystem: the image animates in a battle")
	if effects == null:
		return
	var fadeSpeed: float = 0.05
	var fadeingUp: bool = true
	while fadeingUp:
		for p in particles:
			p.addLife(fadeSpeed)
			fadeingUp = p.getLife() < 0.5
		await effects.sleep(30)
	var open: int = 180
	var close: int = 100
	await effects.sleep(500)
	for i in range(4):
		currentImage = 1
		await effects.sleep(open)
		currentImage = 2
		await effects.sleep(close)
	currentImage = 1
	await effects.sleep(open)
	plainDestroy()
	var fadeingDown: bool = true
	fadeSpeed = 0.025
	while fadeingDown:
		for p in particles:
			p.addLife(-fadeSpeed)
			fadeingDown = p.getLife() > 0
		await effects.sleep(30)
