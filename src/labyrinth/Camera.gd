class_name Camera
extends RefCounted
## Port of labyrinth.Camera: manages the view in the labyrinth. It is the
## players "eyes" or the camera.
##
## Port note: shakeit(time) started a Java thread that changed the shake
## offsets every 50 ms; a battle's scene shakes the camera now (CameraShake,
## step C of the battle, part 6), and view reads its offset. The Java's
## offset across the view (shakeoffy) was never set (its modes 3 to 5 were
## unreachable).

var location = null
var angle: float = 0.0


## Constructs a new camera with the location set to the origin.
func _init() -> void:
	location = [0.0, 0.0]


## Gets the location of the camera.
func getLocation():
	return location


## Sets the location of the camera to the given location.
func setLocation(p_location) -> void:
	location = p_location


## The view that matches the camera's (the legacy lookAt's rotation and
## translation from the identity, a value: phase 5's dungeon part).
func view() -> Transform3D:
	var t := BattleDrawState.turned(Transform3D.IDENTITY, angle + 90, 0, 1, 0)
	var shake: float = CameraShake.offset()
	if angle == 0 or angle == 180:
		return BattleDrawState.moved(t, -location[LabyrinthPosition.X], 0.0,
			-location[LabyrinthPosition.Z] + shake)
	return BattleDrawState.moved(t, -location[LabyrinthPosition.X] + shake, 0.0,
		-location[LabyrinthPosition.Z])


## Updates this cameras location and angle based on the given position.
func updatePosition(position) -> void:
	location[LabyrinthPosition.X] = position.getX()
	location[LabyrinthPosition.Z] = position.getZ()
	angle = position.getAngle()
