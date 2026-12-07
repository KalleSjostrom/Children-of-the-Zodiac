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

## Bridge (phase 4.4's rollout, part 5, step B; step C of the battle, part
## 6, docs/ARCHITECTURE.md section 15): drawParticle (Java: translate,
## gluSphere, translateBack; removed: closing phase 4.4, plan 9.4) without the
## drawing: the same matrix calls, and the sphere shown by its SphereView
## where the battle's drawing is (BattleLayers.show_sphere: the mesh built
## once, at the modelview and in the material of the render state
## SphereParticleSystem.start set); the current normal is left where
## gluSphere's last glNormal3f left it.
func show_particle(g, key: Array) -> void:
	var pos = getPosition()
	if pos.z >= -6: # TODO (original): Change to enemy depth.
		g.translate(pos)
		BattleLayers.show_sphere(key, size, g)
		var n := SphereView.last_normal()
		g.glNormal3f(n.x, n.y, n.z)
		g.translateBack(pos)
