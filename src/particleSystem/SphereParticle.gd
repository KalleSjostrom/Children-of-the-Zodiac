class_name SphereParticle
extends Particle
## Port of particleSystem.SphereParticle: a particle drawn as a lit sphere.

var alive: bool = true

func _init(p_color = null, p_settings = null, body = null) -> void:
	super(p_color, p_settings, body)

func isAlive():
	return alive

func kill():
	super.kill()
	alive = false

## drawParticle (Java: translate, gluSphere, translateBack) at mv: the sphere
## shown by its SphereView where the battle's drawing is
## (BattleLayers.show_sphere: the mesh built once) at mv moved to the
## particle, in the material of the state SphereParticleSystem.start set; the
## state's normal is left where gluSphere's last glNormal3f left it (the
## translations back leave the identity the effects are drawn from as it was).
func show_particle(st: BattleDrawState, mv: Transform3D, key: Array) -> void:
	var pos = getPosition()
	if pos.z >= -6: # TODO (original): Change to enemy depth.
		BattleLayers.show_sphere(key, size, st.material(), BattleDrawState.moved(mv, pos.x, pos.y, pos.z))
		st.normal = SphereView.last_normal()
