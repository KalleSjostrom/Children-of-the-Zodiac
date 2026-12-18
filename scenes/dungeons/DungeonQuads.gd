class_name DungeonQuads
extends RefCounted
## Records the quads a legacy draw emits, for a scene node that draws them in
## its place (step B, docs/ARCHITECTURE.md section 10): it stands in for
## Graphics in the legacy geometry code (Inventory._drawQuad,
## LabyrinthNode.drawOneWall and drawOneFloor), takes the vertices with the
## current texture coordinate, normal and colour as GL did, and sets the
## floor's drawing state (BattleDrawState: phase 5's dungeon part) as the GL
## calls did, so that the state they leave is the legacy drawing's.
## eye_space gives the vertices as the legacy drawing transformed them (by
## the view, on the CPU), so that a mesh at the camera's origin draws them to
## the bit (DungeonWeather.set_quads).

var vertices := PackedVector3Array()
var uvs := PackedVector2Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var _st: BattleDrawState


func _init(st: BattleDrawState) -> void:
	_st = st


## The arrays in eye space: the vertices and normals transformed by the
## state's view as the legacy drawing did it.
func eye_space() -> Dictionary:
	var mv := _st.view
	var n := PackedVector3Array()
	n.resize(normals.size())
	for i in normals.size():
		n[i] = mv.basis * normals[i]
	return {"vertices": mv * vertices, "uvs": uvs, "normals": n, "colors": colors}


# The part of the GL API that the geometry code calls.

func getGL() -> DungeonQuads:
	return self


func glNormal3f(x: float, y: float, z: float) -> void:
	_st.normal = Vector3(x, y, z)


func glTexCoord2f(u: float, v: float) -> void:
	_st.uv = Vector2(u, v)


func glTexCoord2i(u: int, v: int) -> void:
	_st.uv = Vector2(u, v)


func glVertex3f(x: float, y: float, z: float) -> void:
	vertices.append(Vector3(x, y, z))
	uvs.append(_st.uv)
	normals.append(_st.normal)
	colors.append(_st.color)
