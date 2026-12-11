class_name SphereView
extends MeshInstance3D
## One of Demolish's lit spheres (SphereParticle; step C of the battle, part
## 6; docs/ARCHITECTURE.md section 15): the sphere the legacy drew every frame
## (gluSphere(size, 50, 50): 2,500 quads as 15,000 triangle vertices, a
## normal each) as a mesh built once, at its first frame, and moved by its
## transform. The battle's layers place it (BattleLayers.show_sphere), in its
## own slot where the legacy batch of up to three spheres had one: only the
## order of the slots counts.
##
## It draws the legacy batch's pixels: the mesh holds the vertices that
## gluSphere gave (the same arithmetic) and the node's transform is the
## modelview the legacy put them through (a translation: the GPU's sum is the
## CPU's), so the eye-space vertices are the same. The material is the one of
## the legacy render state (BattleDrawState.material, lit by the light state the frame ends
## with: decision 3, plan 13), whose lighting replaces the vertices' colour
## and which has no texture: the mesh has no colours or texture coordinates.

## gluSphere's slices and stacks (SphereParticle).
const SLICES := 50
const STACKS := 50

## The radius the mesh was built for.
var _radius := NAN


func _init() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sorting_use_aabb_center = false
	extra_cull_margin = 16384.0


static func make() -> GeometryInstance3D:
	return SphereView.new()


## Shows the sphere of radius at the modelview xform in the material mat.
func show_sphere(radius: float, mat: Material, xform: Transform3D) -> void:
	if radius != _radius:
		_radius = radius
		mesh = build_mesh(radius)
	if mesh.surface_get_material(0) != mat:
		(mesh as ArrayMesh).surface_set_material(0, mat)
	transform = xform
	visible = true


## The triangles of gluSphere(radius, SLICES, STACKS) as the legacy emitted
## them (glNormal3f and glVertex3f for each corner of [a, b, c, a, c, d] per
## quad), with their normals.
static func build_mesh(radius: float) -> ArrayMesh:
	var count := STACKS * SLICES * 6
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	vertices.resize(count)
	normals.resize(count)
	var k := 0
	for s in STACKS:
		var t0 := PI * s / STACKS
		var t1 := PI * (s + 1) / STACKS
		for i in SLICES:
			var p0 := TAU * i / SLICES
			var p1 := TAU * (i + 1) / SLICES
			var a := _point(t0, p0)
			var b := _point(t1, p0)
			var c := _point(t1, p1)
			var d := _point(t0, p1)
			for q: Vector3 in [a, b, c, a, c, d]:
				normals[k] = Vector3(q.x, q.y, q.z)
				vertices[k] = Vector3(q.x * radius, q.y * radius, q.z * radius)
				k += 1
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return am


## The normal of gluSphere's last vertex (the current normal it leaves).
static func last_normal() -> Vector3:
	return _point(PI * (STACKS - 1) / STACKS, TAU * SLICES / SLICES)


static func _point(theta: float, phi: float) -> Vector3:
	return Vector3(sin(theta) * cos(phi), sin(theta) * sin(phi), cos(theta))
