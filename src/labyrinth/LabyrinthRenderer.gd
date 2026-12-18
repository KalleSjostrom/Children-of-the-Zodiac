class_name LabyrinthRenderer
extends RefCounted
## Port of labyrinth.LabyrinthRenderer: renders the walls, floors and
## ceilings of the labyrinth (not the inventory), plus fog, light and sky.
##
## The walls, floors, ceilings and sky are the floor scenes' (DungeonFloor):
## draw and renderSky, which compiled them into a display list, are removed
## (plan 7.9). The lights, the material and the fog are the legacy 3D
## shader's (set_lighting, at the floor's first frame), which the battle's
## lit and fogged nodes read too.

var textures = null
var settings = null
var settingValues = null
var map = null
var tangent: int = -1

func _init(textures = null) -> void:
	self.textures = textures

func setSettings(settings, settingValues):
	self.settings = settings
	self.settingValues = settingValues

func setMap(map):
	self.map = map

func getSetting(index):
	return settings[index]

func getSettingValue(index):
	return settingValues[index]

func init():
	for i in range(textures.size()):
		textures[i].loadTexture()


## Phase 5's dungeon part: the legacy addLight, setMaterial and addFog of the
## floor's first frame (the modelview the identity, so a light's position is
## in eye space), as the legacy 3D shader's global shader parameters
## (LegacyMaterials.set_lighting, set_fog). Whether the floor has fog (its
## drawing state's). Port note: addFog also set the clear colour (with
## color[1] twice, sic), which the floor's first frame set to black right
## after; setLight set up GL_LIGHT3, which is never enabled.
func set_lighting() -> bool:
	var lights: Array = []
	if settings[MapLoader.LIGHT_0]:
		lights.append(_light(settingValues[MapLoader.LIGHT_0]))
	if settings[MapLoader.LIGHT_1]:
		lights.append(_light(settingValues[MapLoader.LIGHT_1]))
	var material: Array = settingValues[MapLoader.MATERIAL]
	LegacyMaterials.set_lighting(lights, _col(material, MapLoader.MATERIAL_AMBIENT),
			_col(material, MapLoader.MATERIAL_DIFFUSE), _col(material, MapLoader.MATERIAL_EMISSION))
	if not settings[MapLoader.FOG]:
		return false
	var fog: Array = settingValues[MapLoader.FOG]
	LegacyMaterials.set_fog(_col(fog, 0), fog[MapLoader.FOG_DENSITY])
	return true


## A light of the settings as glLightfv took it: [position (under the
## identity: a point's scaled by w), ambient, diffuse, attenuation].
static func _light(light: Array) -> Array:
	var o: int = MapLoader.LIGHT_POSITION
	var p := Vector4(light[o], light[o + 1], light[o + 2], light[o + 3])
	var pos: Vector4
	if p.w != 0.0:
		var e := Transform3D.IDENTITY * Vector3(p.x, p.y, p.z)
		pos = Vector4(e.x * p.w, e.y * p.w, e.z * p.w, p.w)
	else:
		var d := Basis.IDENTITY * Vector3(p.x, p.y, p.z)
		pos = Vector4(d.x, d.y, d.z, 0)
	var a: int = MapLoader.LIGHT_ATTENUATION
	return [pos, _col(light, MapLoader.LIGHT_AMBIENT), _col(light, MapLoader.LIGHT_DIFFUSE),
			Vector3(light[a], light[a + 1], light[a + 2])]


## The colour at offset o (glLightfv's and glMaterialfv's: alpha 1 when the
## array ends before it).
static func _col(p: Array, o: int) -> Color:
	var a: float = p[o + 3] if p.size() > o + 3 else 1.0
	return Color(p[o], p[o + 1], p[o + 2], a)

func getWeatherSystem():
	var system = null
	if settings[MapLoader.USE_SNOW]:
		system = WeatherSnowSystem.new()
	elif settings[MapLoader.USE_RAIN]:
		system = RainSystem.new()
	return system
