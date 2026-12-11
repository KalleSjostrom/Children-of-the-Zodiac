class_name SphereParticleSystem
extends ParticleSystem
## Port of particleSystem.SphereParticleSystem.

## Java overloads: (AnimSettings, BattleEnemy) and (AnimSettings).
func _init(p_settings = null, p_enemy = null) -> void:
	super(p_settings, p_enemy)

func createParticle(c = null, p_settings = null):
	return SphereParticle.new(super.getColor(), settings, self)

func update(elapsedTime, body = null):
	super.update(elapsedTime)
	if destroyed:
		for p in particles:
			p.kill()

## The spheres' state, until end (Java: glPushMatrix and
## glPushAttrib(GL_LIGHTING_BIT), the lighting on with GL_LIGHT2 only, no
## texture, the colour black and the material's colours). Of the lights only
## the state's lighting is kept: the light and material values the Java set
## here are put back by end's glPopAttrib before the frame is rendered, and
## the spheres are lit with the ones the frame ends with (the global shader
## parameters Graphics sets), as before.
var _saved_attrib := {}


func start(st: BattleDrawState):
	_saved_attrib = st.saved_attrib()
	st.texture_on = false
	st.lit = true
	st.color = Color(0, 0, 0, 1)

## Each sphere is shown by its SphereView (SphereParticle.show_particle, from
## the identity), lit as the legacy batch was (the state's material and the
## light state the frame ends with).
func draw(st, t = null, pPos = null):
	for p in particles:
		p.show_particle(st, Transform3D.IDENTITY, [p.get_instance_id(), &"sphere"])

func end(st: BattleDrawState):
	st.restore_attrib(_saved_attrib)
