class_name LegacyMaterials
extends RefCounted
## The materials of the legacy render states (phase 5, plan 10): the GL
## emulation's spatial shader in the render-mode variant of a render state,
## and the canvas materials of 2D blending and the alpha test. Nodes that
## draw what the legacy drawing drew take them (the battle's nodes from its
## state, BattleDrawState; the 3D bridge's chunks, GLBackend): one cache, so
## a render state is one material wherever it is drawn.
##
## A render state (material_3d's key): the texture ("tex_id", "texture",
## "use_tex"), additive blending, depth test and write, the cull mode (0
## none, 1 GL back faces, 2 GL front faces), lighting, fog, opaque (blending
## off) and the alpha test (its function and reference). The shader reads
## the light and fog values from global shader parameters (gl_fog_*,
## gl_light*, gl_mat_*: register_globals), which a floor's first frame sets
## (set_lighting, set_fog: phase 5's dungeon part) and which stay until the
## next floor's.

## The GL alpha test functions (glAlphaFunc).
const NEVER := 0x0200
const LESS := 0x0201
const EQUAL := 0x0202
const LEQUAL := 0x0203
const GREATER := 0x0204
const GEQUAL := 0x0206
const ALWAYS := 0x0207

static var _shader_cache := {} # render mode key -> Shader
static var _material_cache := {} # material key -> ShaderMaterial
static var _canvas_materials := {} # key -> Material (or null)
static var _canvas_alpha_shaders := {} # blend -> Shader
static var _globals_registered := false


## Registers the global shader parameters of the lighting and the fog, with
## GL's defaults (the first light white, no fog colour, the light model's
## and the material's ambient .2, the material's diffuse .8); once.
static func register_globals() -> void:
	if _globals_registered:
		return
	_globals_registered = true
	var vec4 := RenderingServer.GLOBAL_VAR_TYPE_VEC4
	var defs := {
		"gl_fog_color": Vector4(0, 0, 0, 0),
		"gl_fog_params": Vector4(0, 1, 0, 1), # mode (0 GL_EXP), density, start, end
		"gl_light_model_ambient": Vector4(0.2, 0.2, 0.2, 1),
		"gl_mat_ambient": Vector4(0.2, 0.2, 0.2, 1),
		"gl_mat_diffuse": Vector4(0.8, 0.8, 0.8, 1),
		"gl_mat_emission": Vector4(0, 0, 0, 1),
	}
	for i in 2:
		defs["gl_light%d_pos" % i] = Vector4(0, 0, 1, 0)
		defs["gl_light%d_amb" % i] = Vector4(0, 0, 0, 1)
		defs["gl_light%d_dif" % i] = Vector4(1, 1, 1, 1) if i == 0 else Vector4(0, 0, 0, 1)
		defs["gl_light%d_att" % i] = Vector4(1, 0, 0, 0) # const, lin, quad, enabled
	for k: String in defs:
		RenderingServer.global_shader_parameter_add(k, vec4, defs[k])


## The lighting a floor's first frame sets (LabyrinthRenderer.set_lighting):
## lights, the enabled lights in GL's order, each [position in eye space
## (Vector4, w 0 for a direction), ambient, diffuse (Color), attenuation
## (constant, linear, quadratic)]; the shader lights the first two. The
## material's ambient, diffuse and emission.
static func set_lighting(lights: Array, ambient: Color, diffuse: Color, emission: Color) -> void:
	_set_global("gl_mat_ambient", _v4(ambient))
	_set_global("gl_mat_diffuse", _v4(diffuse))
	_set_global("gl_mat_emission", _v4(emission))
	for slot in 2:
		if slot >= lights.size():
			_set_global("gl_light%d_att" % slot, Vector4(1, 0, 0, 0))
			continue
		var light: Array = lights[slot]
		var att: Vector3 = light[3]
		_set_global("gl_light%d_pos" % slot, light[0])
		_set_global("gl_light%d_amb" % slot, _v4(light[1]))
		_set_global("gl_light%d_dif" % slot, _v4(light[2]))
		_set_global("gl_light%d_att" % slot, Vector4(att.x, att.y, att.z, 1))


## The exponential fog (GL_EXP) of a floor that has fog (LabyrinthRenderer.
## addFog); a floor without fog leaves the last one's (its materials draw
## no fog).
static func set_fog(color: Color, density: float) -> void:
	_set_global("gl_fog_color", _v4(color))
	_set_global("gl_fog_params", Vector4(0, density, 0, 1))


static func _set_global(name: String, value: Vector4) -> void:
	RenderingServer.global_shader_parameter_set(name, value)


static func _v4(c: Color) -> Vector4:
	return Vector4(c.r, c.g, c.b, c.a)


## The material of a render state (see above).
static func material_3d(st: Dictionary) -> ShaderMaterial:
	var key := "%d|%d|%d|%d|%d|%d|%d|%d|%d|%.4f|%d" % [
		st.tex_id, int(st.additive), int(st.depth_test), int(st.depth_write), st.cull,
		int(st.lit), int(st.fog), int(st.opaque), st.alpha_func, st.alpha_ref, int(st.use_tex)]
	var m: ShaderMaterial = _material_cache.get(key)
	if m != null:
		return m
	m = ShaderMaterial.new()
	m.shader = _shader_3d(st.additive, st.depth_test, st.depth_write, st.cull)
	if st.use_tex and st.texture != null:
		m.set_shader_parameter("tex", st.texture)
	m.set_shader_parameter("use_tex", st.use_tex and st.texture != null)
	m.set_shader_parameter("lit", st.lit)
	m.set_shader_parameter("fog", st.fog)
	m.set_shader_parameter("opaque", st.opaque)
	m.set_shader_parameter("alpha_func", st.alpha_func)
	m.set_shader_parameter("alpha_ref", st.alpha_ref)
	_material_cache[key] = m
	return m


static func _shader_3d(additive: bool, depth_test: bool, depth_write: bool, cull: int) -> Shader:
	var key := "%d%d%d%d" % [int(additive), int(depth_test), int(depth_write), cull]
	if _shader_cache.has(key):
		return _shader_cache[key]
	var modes := ["unshaded", "blend_add" if additive else "blend_mix",
		"depth_draw_always" if depth_write else "depth_draw_never"]
	# GL front faces are counter clockwise, Godot's are clockwise, so GL's
	# "cull back faces" is Godot's cull_front.
	modes.append(["cull_disabled", "cull_front", "cull_back"][cull])
	if not depth_test:
		modes.append("depth_test_disabled")
	var s := Shader.new()
	s.code = SHADER_3D_TEMPLATE.replace("$MODES", ", ".join(modes))
	_shader_cache[key] = s
	return s


## The material 2D drawing with this blending and alpha test is drawn with
## (null: the canvas default, alpha blending, every fragment passing).
static func canvas_material(additive: bool, alpha_func: int, alpha_ref: float) -> Material:
	var key := canvas_key(additive, alpha_func, alpha_ref)
	if _canvas_materials.has(key):
		return _canvas_materials[key]
	var mat: Material = null
	if key == "mix":
		mat = null
	elif key == "add":
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		mat = m
	else:
		var sm := ShaderMaterial.new()
		sm.shader = _canvas_alpha_shader(additive)
		sm.set_shader_parameter("alpha_func", alpha_func)
		sm.set_shader_parameter("alpha_ref", alpha_ref)
		mat = sm
	_canvas_materials[key] = mat
	return mat


## The key of canvas_material's material: equal keys, one material.
static func canvas_key(additive: bool, alpha_func: int, alpha_ref: float) -> String:
	if alpha_passes_all(alpha_func, alpha_ref):
		return "add" if additive else "mix"
	return "%s|%d|%.4f" % ["add" if additive else "mix", alpha_func, alpha_ref]


## Whether the alpha test lets every fragment pass (GL_ALWAYS, or a
## reference no alpha in 0 to 1 fails).
static func alpha_passes_all(alpha_func: int, alpha_ref: float) -> bool:
	match alpha_func:
		ALWAYS, -1:
			return true
		LEQUAL:
			return alpha_ref >= 1.0
		LESS:
			return alpha_ref > 1.0
		GREATER:
			return alpha_ref < 0.0
		GEQUAL:
			return alpha_ref <= 0.0
	return false


static func _canvas_alpha_shader(additive: bool) -> Shader:
	if _canvas_alpha_shaders.has(additive):
		return _canvas_alpha_shaders[additive]
	var s := Shader.new()
	s.code = """shader_type canvas_item;
render_mode %s;
uniform int alpha_func = 0;
uniform float alpha_ref = 0.0;
void fragment() {
	float a = COLOR.a;
	bool pass_test = true;
	if (alpha_func == 0x0204) { pass_test = a > alpha_ref; }
	else if (alpha_func == 0x0206) { pass_test = a >= alpha_ref; }
	else if (alpha_func == 0x0201) { pass_test = a < alpha_ref; }
	else if (alpha_func == 0x0203) { pass_test = a <= alpha_ref; }
	else if (alpha_func == 0x0202) { pass_test = a == alpha_ref; }
	else if (alpha_func == 0x0200) { pass_test = false; }
	if (!pass_test) { discard; }
}
""" % ("blend_add" if additive else "blend_mix")
	_canvas_alpha_shaders[additive] = s
	return s


const SHADER_3D_TEMPLATE := """shader_type spatial;
render_mode $MODES;

uniform sampler2D tex : filter_linear, repeat_disable;
uniform bool use_tex = true;
uniform bool lit = false;
uniform bool fog = false;
uniform bool opaque = false;
uniform int alpha_func = 0;
uniform float alpha_ref = 0.0;

global uniform vec4 gl_fog_color;
global uniform vec4 gl_fog_params;
global uniform vec4 gl_light_model_ambient;
global uniform vec4 gl_mat_ambient;
global uniform vec4 gl_mat_diffuse;
global uniform vec4 gl_mat_emission;
global uniform vec4 gl_light0_pos;
global uniform vec4 gl_light0_amb;
global uniform vec4 gl_light0_dif;
global uniform vec4 gl_light0_att;
global uniform vec4 gl_light1_pos;
global uniform vec4 gl_light1_amb;
global uniform vec4 gl_light1_dif;
global uniform vec4 gl_light1_att;

varying vec4 v_color;
varying vec3 v_eye;

vec3 light_term(vec4 lpos, vec4 amb, vec4 dif, vec4 att, vec3 ep, vec3 en) {
	vec3 l;
	float a = 1.0;
	if (lpos.w != 0.0) {
		vec3 d = lpos.xyz / lpos.w - ep;
		float dist = length(d);
		l = dist > 0.00001 ? d / dist : vec3(0.0, 0.0, 1.0);
		a = 1.0 / max(att.x + att.y * dist + att.z * dist * dist, 0.00001);
	} else {
		float len = length(lpos.xyz);
		l = len > 0.00001 ? lpos.xyz / len : vec3(0.0);
	}
	float ndl = max(dot(en, l), 0.0);
	return a * (amb.rgb * gl_mat_ambient.rgb + ndl * dif.rgb * gl_mat_diffuse.rgb);
}

vec3 to_linear(vec3 c) {
	return mix(pow((c + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), c * (1.0 / 12.92), lessThan(c, vec3(0.04045)));
}

void vertex() {
	vec3 ep = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_eye = ep;
	v_color = COLOR;
	if (lit) {
		vec3 en = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		vec3 c = gl_mat_emission.rgb + gl_light_model_ambient.rgb * gl_mat_ambient.rgb;
		if (gl_light0_att.w > 0.5) { c += light_term(gl_light0_pos, gl_light0_amb, gl_light0_dif, gl_light0_att, ep, en); }
		if (gl_light1_att.w > 0.5) { c += light_term(gl_light1_pos, gl_light1_amb, gl_light1_dif, gl_light1_att, ep, en); }
		// OpenGL 2 without GL_COLOR_MATERIAL (the original never enables it):
		// a lit vertex takes the material's colours and its diffuse alpha, not
		// the current colour (glColor).
		v_color = vec4(clamp(c, 0.0, 1.0), gl_mat_diffuse.a);
	}
}

void fragment() {
	vec4 c = v_color;
	if (use_tex) {
		c *= texture(tex, UV);
	}
	bool pass_test = true;
	if (alpha_func == 0x0204) { pass_test = c.a > alpha_ref; }
	else if (alpha_func == 0x0206) { pass_test = c.a >= alpha_ref; }
	else if (alpha_func == 0x0201) { pass_test = c.a < alpha_ref; }
	else if (alpha_func == 0x0203) { pass_test = c.a <= alpha_ref; }
	else if (alpha_func == 0x0202) { pass_test = c.a == alpha_ref; }
	else if (alpha_func == 0x0200) { pass_test = false; }
	if (!pass_test || c.a <= 0.0) { discard; }
	if (fog) {
		float z = length(v_eye);
		float f;
		if (gl_fog_params.x < 0.5) { f = exp(-gl_fog_params.y * z); }
		else if (gl_fog_params.x < 1.5) { f = exp(-pow(gl_fog_params.y * z, 2.0)); }
		else { f = (gl_fog_params.w - z) / max(gl_fog_params.w - gl_fog_params.z, 0.00001); }
		c.rgb = mix(gl_fog_color.rgb, c.rgb, clamp(f, 0.0, 1.0));
	}
	ALBEDO = to_linear(clamp(c.rgb, 0.0, 1.0));
	ALPHA = opaque ? 1.0 : c.a;
}
"""
