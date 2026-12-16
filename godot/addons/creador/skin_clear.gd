extends RefCounted
## D20a (ruta/pasos/D20_pieles_especiales.md): piel transparente del cuerpo. Con transparencia > 0, el material del
## cuerpo cambia a una copia transparente de su shader (toon_soft o toon, con reemplazos de texto, como PieceShader) y
## gana dos pasadas:
## - prepasada (PRE_CODE, render_priority −1): solo profundidad, PUSH metros hacia el fondo. Así se ve únicamente la
##   superficie de delante del cuerpo (un brazo delante del pecho no se suma dos veces) y lo que hay detrás (ropa, pelo,
##   fondo, el ojo) se ve a través.
## - contorno transparente (render_priority 1): se desvanece con la piel; sus caras de atrás quedan tapadas por la
##   prepasada, así solo queda la silueta.
## La prenda base pintada y la bolsa de la boca siguen opacas. Lo transparente no proyecta sombra (Godot).
## En el .glb el alfa del vértice es 1 en la prenda y en la boca y 1 − transparencia en la piel (glb_exporter.gd): la
## copia transparente lo vuelve a 0 o 1 para saber dónde está la prenda (clear_vertex_alpha); en el editor vale 1.
## Con 0, el shader, el contorno y la cadena de pasadas son los de siempre.
## Uso (mejor por BodyMaterial.set_skin_clear y skin_clear):
##   SkinClear.put(material, 0.5)   # material del cuerpo con su meta «outline»
##   SkinClear.value(material)      # 0 si no es transparente
##   SkinClear.base_of(shader)      # el shader de siempre de una copia transparente (o el mismo)

const MAX := 0.95  # PROVISIONAL (D20a): casi invisible; el máximo de «transparencia» de materiales.json
const PUSH := 0.002  # PROVISIONAL (D20a): metros que la prepasada se aleja (la superficie de delante pasa siempre)
const PRE_META := "transparencia_prepasada"
const SOFT_SHADER := preload("toon_soft.gdshader")
const CLASSIC_SHADER := preload("toon.gdshader")
const OUTLINE_SHADER := preload("outline.gdshader")
const GARMENT := "float garment = show_garment ? step(0.5, min(COLOR.r, COLOR.a)) : 0.0;"
const UNIFORMS := """// ---- D20a: piel transparente (SkinClear) ----
uniform float skin_clear : hint_range(0.0, 0.95) = 0.0;
// En el .glb el alfa del vértice es 1 en la prenda y la boca y 1 − skin_clear en la piel: vuelve a 0 o 1.
float clear_vertex_alpha(float a) {
	return clamp((a - 1.0 + skin_clear) / max(skin_clear, 0.0001), 0.0, 1.0);
}

"""
const ALPHA_CODE := "\tALPHA = mix(1.0 - skin_clear, 1.0, max(garment, 1.0 - COLOR.g));  // D20a: prenda y boca, opacas\n"
const PRE_CODE := """// D20a: prepasada de la piel transparente: solo profundidad, un poco hacia el fondo (SkinClear.PUSH).
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_always, cull_back, shadows_disabled;

uniform float clear_push = 0.002;

void vertex() {
	vec4 view = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	view.xyz += normalize(view.xyz) * clear_push;
	POSITION = PROJECTION_MATRIX * view;
}

void fragment() {
	ALBEDO = vec3(0.0);
	ALPHA = 0.0;
}
"""

static var _cache := {}  # "soft", "classic", "outline", "pre" → Shader


## La transparencia del material del cuerpo (0 si no la tiene).
static func value(material: ShaderMaterial) -> float:
	if material == null or not is_clear(material.shader):
		return 0.0
	var found: Variant = material.get_shader_parameter("skin_clear")
	return found if found != null else 0.0


## Pone la transparencia (recortada a [0, MAX]) en el material del cuerpo y su contorno. false si no es un cuerpo.
static func put(material: ShaderMaterial, amount: float) -> bool:
	var base := base_of(material.shader) if material != null else null
	if base != SOFT_SHADER and base != CLASSIC_SHADER or not is_finite(amount):
		return false
	var clear := clampf(amount, 0.0, MAX)
	var outline: ShaderMaterial = material.get_meta("outline") if material.has_meta("outline") else null
	material.shader = base if clear <= 0.0 else shader(base == SOFT_SHADER)
	material.set_shader_parameter("skin_clear", clear)
	if outline != null:
		outline.shader = OUTLINE_SHADER if clear <= 0.0 else outline_shader()
		outline.set_shader_parameter("skin_clear", clear)
		outline.render_priority = 1 if clear > 0.0 else 0
	if clear <= 0.0:
		material.remove_meta(PRE_META)
	elif not material.has_meta(PRE_META):
		material.set_meta(PRE_META, prepass())
	link(material)
	return true


## La cadena de pasadas del cuerpo: material → contorno → prepasada (sin contorno con unlit). El orden de dibujo lo da
## render_priority, no la cadena.
static func link(material: ShaderMaterial) -> void:
	var outline: ShaderMaterial = material.get_meta("outline") if material.has_meta("outline") else null
	var pre: ShaderMaterial = material.get_meta(PRE_META) if material.has_meta(PRE_META) else null
	if material.get_shader_parameter("unlit") == true or outline == null:
		material.next_pass = pre
		return
	material.next_pass = outline
	outline.next_pass = pre


## Para el .tres (BodyMaterial.standalone): la copia con los shaders transparentes incrustados (sin ruta).
static func embed(copy: ShaderMaterial, amount: float) -> void:
	if amount <= 0.0:
		return
	var outline: ShaderMaterial = copy.get_meta("outline")
	copy.shader = _embedded(shader(copy.shader.code == SOFT_SHADER.code))
	copy.set_shader_parameter("skin_clear", amount)
	outline.shader = _embedded(outline_shader())
	outline.set_shader_parameter("skin_clear", amount)
	outline.render_priority = 1
	var pre := prepass()
	pre.shader = _embedded(pre.shader)
	copy.set_meta(PRE_META, pre)
	link(copy)


## ¿Es una de las copias transparentes (del cuerpo o del contorno)?
static func is_clear(any: Shader) -> bool:
	return base_of(any) != any


## El shader de siempre de una copia transparente; si no lo es, el mismo.
static func base_of(any: Shader) -> Shader:
	var bases := {"soft": SOFT_SHADER, "classic": CLASSIC_SHADER, "outline": OUTLINE_SHADER}
	for key: String in bases:
		if any != null and any == _cache.get(key):
			return bases[key]
	return any


## La copia transparente del shader del cuerpo (soft: toon_soft; si no, toon), en caché.
static func shader(soft: bool) -> Shader:
	var key := "soft" if soft else "classic"
	if not _cache.has(key):
		var code: String = (SOFT_SHADER if soft else CLASSIC_SHADER).code
		code = _replace(code, "render_mode ", "render_mode blend_mix, depth_draw_opaque, ")
		code = _replace(code, "uniform vec3 skin_color :", UNIFORMS + "uniform vec3 skin_color :")
		code = _replace(code, GARMENT, GARMENT.replace("COLOR.a", "clear_vertex_alpha(COLOR.a)"))
		var end := "		ALBEDO = color * (1.0 - ground_weight * (0.5 - 0.5 * world_normal.y));\n\t}\n" if soft \
			else "		EMISSION = rim_color * color * rim * rim_strength;\n\t}\n"
		code = _replace(code, end + "}", end + ALPHA_CODE + "}")
		_cache[key] = _new_shader(code)
	return _cache[key]


## La copia transparente del contorno (su alfa, 1 − skin_clear), en caché.
static func outline_shader() -> Shader:
	if not _cache.has("outline"):
		var code: String = OUTLINE_SHADER.code
		code = _replace(code, "render_mode unshaded, cull_front;", "render_mode unshaded, cull_front, blend_mix, depth_draw_opaque;")
		code = _replace(code, "uniform vec3 outline_color :", UNIFORMS + "uniform vec3 outline_color :")
		code = _replace(code, "show_garment ? step(0.5, min(COLOR.r, COLOR.a)) : 0.0;", "show_garment ? step(0.5, min(COLOR.r, clear_vertex_alpha(COLOR.a))) : 0.0;")  # D8: con el corte
		code = _replace(code, "	ALBEDO = mix(line, tinted, outline_tint);\n}", "	ALBEDO = mix(line, tinted, outline_tint);\n\tALPHA = 1.0 - skin_clear;  // D20a\n}")
		_cache["outline"] = _new_shader(code)
	return _cache["outline"]


## Una prepasada nueva (render_priority −1: antes que todo lo transparente).
static func prepass() -> ShaderMaterial:
	if not _cache.has("pre"):
		_cache["pre"] = _new_shader(PRE_CODE)
	var pre := ShaderMaterial.new()
	pre.shader = _cache["pre"]
	pre.render_priority = -1
	pre.set_shader_parameter("clear_push", PUSH)
	return pre


static func _new_shader(code: String) -> Shader:
	var made := Shader.new()
	made.code = code
	return made


static func _embedded(any: Shader) -> Shader:
	return _new_shader(any.code)


## Si un reemplazo no encuentra su texto una vez, push_error (la prueba lo vigila) y el código sigue igual.
static func _replace(code: String, what: String, with: String) -> String:
	if code.count(what) != 1:
		push_error("SkinClear: no se encuentra una vez: " + what.left(60))
		return code
	return code.replace(what, with)
