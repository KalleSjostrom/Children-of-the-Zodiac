class_name Utils3D
extends RefCounted
## Port of graphics.Utils3D: the vector helpers (EnemyMotion). Its drawing of
## textures as quads in 3D (draw3D and the rest) went with phase 5's dungeon
## part: the minimap's twin places its quads itself (MapRenderer.add_square).


static func calcDistance(firstPoint: Array, secondPoint: Array, size: int) -> float:
	var sum := 0.0
	for i in size:
		sum += pow(firstPoint[i] - secondPoint[i], 2)
	return sqrt(sum)


static func createVector(basePoint: Array, headPoint: Array) -> Array:
	var vector: Array = []
	vector.resize(basePoint.size())
	for i in basePoint.size():
		vector[i] = headPoint[i] - basePoint[i]
	return vector
