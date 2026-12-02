extends RefCounted
## Paso MZ.1 (ruta/pasos/mz_material_por_zona.md): shader de pieza con zonas. Se compone a partir de los del cuerpo
## (toon_soft para el anime, toon para el clásico) con reemplazos de texto, así la luz y el acabado son los mismos que los
## del cuerpo sin copiarlos (como D50 con el ojo). En la pieza todo es «prenda»: sin rubor, labios, boca ni brillo de piel.
## - Zona = round(r) + 2·round(g) + 4·round(b) del color por vértice (MZ.0); con has_zones = false, todo es la zona 0
##   (piezas sin COLOR_0, derivadas del cuerpo o sin «zonas» en pack.json).
## - Cada zona tiene su color y los valores de su material (MaterialLibrary.to_shader): arrays de ZONES entradas.
## - transparent: la copia que escribe ALPHA. MZ.2: la pasada opaca descarta las zonas transparentes y la transparente
##   («glass», un next_pass entre el material y su contorno) solo dibuja esas: lo opaco sigue opaco.
## Uso:
##   material.shader = PieceShader.get_shader(soft, transparent)
##   PieceShader.set_zone(material, 0, Color.RED, MaterialLibrary.to_shader(values))

const ZONES := 8
const ZONE_KEYS := ["zone_gloss", "zone_gloss_size", "zone_metal", "zone_rim", "zone_alpha", "zone_emission", "zone_soft"]
const SOFT_SHADER := preload("toon_soft.gdshader")
const CLASSIC_SHADER := preload("toon.gdshader")

const UNIFORMS := """// ---- MZ.1: zonas de la pieza (PieceShader) ----
uniform float depth_pull = 0.0;
uniform bool has_zones = false;
uniform vec3 zone_color[8] : source_color;
uniform float zone_gloss[8];
uniform float zone_gloss_size[8];
uniform float zone_metal[8];
uniform float zone_rim[8];
uniform float zone_alpha[8];
uniform float zone_emission[8];
uniform float zone_soft[8];
varying float z_gloss;
varying float z_gloss_size;
varying float z_metal;
varying float z_rim;
varying float z_soft;

void vertex() {
	vec4 view = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	view.xyz -= normalize(view.xyz) * depth_pull;
	POSITION = PROJECTION_MATRIX * view;
}

int zone_of(vec4 c) {
	return has_zones ? int(round(c.r)) + 2 * int(round(c.g)) + 4 * int(round(c.b)) : 0;
}

"""
const PICK := """int zone_id = zone_of(COLOR);
	float garment = 1.0;  // MZ.1: la pieza no es piel
	vec3 color = zone_color[zone_id] * texture(base_tex, UV).rgb;
	z_gloss = zone_gloss[zone_id];
	z_gloss_size = zone_gloss_size[zone_id];
	z_metal = zone_metal[zone_id];
	z_rim = zone_rim[zone_id];
	z_soft = zone_soft[zone_id];"""
## Brillo (mancha nítida, más suave con «suavidad») y metal (franjas según el reflejo: se mueven al girar).
const EXTRAS := """float z_spec = smoothstep(1.0 - z_gloss_size - 0.01 - 0.2 * z_soft, 1.0 - z_gloss_size + 0.01 + 0.2 * z_soft,
		dot(NORMAL, normalize(LIGHT + VIEW))) * z_gloss * smoothstep(-0.05, 0.1, dot(NORMAL, LIGHT));
	vec3 z_reflect = reflect(-VIEW, NORMAL);
	float z_bands = 0.3 + 0.6 * smoothstep(-0.06, 0.06, z_reflect.y) + 0.5 * smoothstep(0.5, 0.56, z_reflect.y);
	"""
const EMISSION_SCALE := 3.0  # la emisión pasa de 1: la ve el resplandor de la vista (SL.2)

static var _cache := {}


## El shader de pieza del estilo (soft: anime), opaco o transparente (en caché).
static func get_shader(soft: bool, transparent := false) -> Shader:
	var key := "%s_%s" % [soft, transparent]
	if not _cache.has(key):
		var shader := Shader.new()
		shader.code = compose(soft, transparent)
		_cache[key] = shader
	return _cache[key]


## ¿Es uno de los shaders de pieza con zonas?
static func is_piece_shader(shader: Shader) -> bool:
	return shader != null and _cache.values().has(shader)


## El código del shader de pieza: el del cuerpo con los reemplazos. Si un reemplazo no encuentra su texto, push_error
## (probar_materiales.gd lo vigila) y el resultado no lleva ese cambio.
static func compose(soft: bool, transparent := false) -> String:
	var code: String = (SOFT_SHADER if soft else CLASSIC_SHADER).code
	code = _replace(code, "uniform vec3 skin_color :", UNIFORMS + "uniform vec3 skin_color :")
	code = _replace(code, "float garment = show_garment ? step(0.5, min(COLOR.r, COLOR.a)) : 0.0;\n\tvec3 color = mix(skin_color, garment_color, garment) * texture(base_tex, UV).rgb;",
		PICK + ("\n\tif (zone_alpha[zone_id] <= 0.0) { discard; }" if transparent else "\n\tif (zone_alpha[zone_id] > 0.0) { discard; }"))
	if soft:
		code = _replace(code, "smoothstep(edge_from - softness, edge_from + softness,", "smoothstep(edge_from - softness - z_soft, edge_from + softness + z_soft,")
		code = _replace(code, "rim_color * rim * rim_strength", "rim_color * rim * (rim_strength + z_rim)")
		code = _replace(code, "	DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, tone);",
			"	" + EXTRAS + "tone = mix(tone, full * vec3(z_bands) * reach, z_metal) + full * vec3(z_spec) * reach;\n\tDIFFUSE_LIGHT = max(DIFFUSE_LIGHT, tone);")
		code = _replace(code, "		ALBEDO = color * (1.0 - ground_weight * (0.5 - 0.5 * world_normal.y));\n\t}\n}", "		ALBEDO = color * (1.0 - ground_weight * (0.5 - 0.5 * world_normal.y));\n\t}\n" + _tail(transparent) + "}")
	else:
		code = _replace(code, "smoothstep(shadow_threshold - softness, shadow_threshold + softness, ndl)", "smoothstep(shadow_threshold - softness - z_soft, shadow_threshold + softness + z_soft, ndl)")
		code = _replace(code, "smoothstep(mid_threshold - softness, mid_threshold + softness, ndl)", "smoothstep(mid_threshold - softness - z_soft, mid_threshold + softness + z_soft, ndl)")
		code = _replace(code, "EMISSION = rim_color * color * rim * rim_strength;\n\t}\n}", "EMISSION = rim_color * color * rim * (rim_strength + z_rim);\n\t}\n" + _tail(transparent) + "}")
		code = _replace(code, "	DIFFUSE_LIGHT += LIGHT_COLOR / PI * tone;",
			"	" + EXTRAS + "vec3 full = LIGHT_COLOR / PI;\n\tDIFFUSE_LIGHT += mix(full * tone, full * vec3(z_bands), z_metal) + full * vec3(z_spec);")
	if transparent:
		code = _replace(code, "render_mode ", "render_mode blend_mix, depth_draw_opaque, ")
	return code


## Pone el color y los valores de material (MaterialLibrary.to_shader) de una zona en el material de la pieza.
static func set_zone(material: ShaderMaterial, zone: int, color: Color, values: Dictionary) -> void:
	var colors: PackedColorArray = _colors(material)
	colors[zone] = color
	material.set_shader_parameter("zone_color", colors)
	for key: String in ZONE_KEYS:
		var list: PackedFloat32Array = _floats(material, key)
		list[zone] = values.get(key, 0.0)
		material.set_shader_parameter(key, list)


## MZ.2: la zona en la malla de una pieza (material_override y, si hace falta, su pasada transparente).
static func set_mesh_zone(mesh: MeshInstance3D, zone: int, color: Color, values: Dictionary) -> void:
	var material := mesh.material_override as ShaderMaterial
	set_zone(material, zone, color, values)
	sync_glass(mesh)


## MZ.2: pone las zonas de partida en una malla de pieza: has_zones y todas las zonas con color y valores (tela).
static func init_zones(material: ShaderMaterial, color: Color, with_zones := false) -> void:
	material.set_shader_parameter("has_zones", with_zones)
	var colors := PackedColorArray()
	colors.resize(ZONES)
	colors.fill(color)
	material.set_shader_parameter("zone_color", colors)
	for key: String in ZONE_KEYS:
		var list := PackedFloat32Array()
		list.resize(ZONES)
		material.set_shader_parameter(key, list)


## MZ.2: crea, actualiza o quita la pasada transparente según las zonas: material → glass → contorno.
static func sync_glass(mesh: MeshInstance3D) -> void:
	var material := mesh.material_override as ShaderMaterial
	if material == null or not is_piece_shader(material.shader):
		return
	var alphas := _floats(material, "zone_alpha")
	var used := alphas if material.get_shader_parameter("has_zones") == true else PackedFloat32Array([alphas[0]])
	var needed := Array(used).any(func(alpha: float) -> bool: return alpha > 0.0)
	var outline: Variant = material.get_meta("outline") if material.has_meta("outline") else null
	var unlit: bool = material.get_shader_parameter("unlit") == true
	if not needed:
		if material.has_meta("glass"):
			material.remove_meta("glass")
			material.next_pass = null if unlit else outline
		return
	var glass: ShaderMaterial = material.get_meta("glass") if material.has_meta("glass") else ShaderMaterial.new()
	glass.shader = get_shader(material.shader == get_shader(true), true)
	var names: Array = ZONE_KEYS + ["zone_color", "has_zones", "skin_color", "garment_color", "unlit", "depth_pull", "base_tex"]
	for uniform: Dictionary in material.shader.get_shader_uniform_list():  # sin ventana puede venir vacía
		names.append(uniform["name"])
	for name: String in names:
		var value: Variant = material.get_shader_parameter(name)
		if value != null:
			glass.set_shader_parameter(name, value)
	glass.next_pass = null if unlit else outline
	material.set_meta("glass", glass)
	material.next_pass = glass


## MZ.2: la pasada transparente de la malla, o null.
static func glass_of(mesh: MeshInstance3D) -> ShaderMaterial:
	var material := mesh.material_override as ShaderMaterial
	return material.get_meta("glass") if material != null and material.has_meta("glass") else null


static func get_zone_color(material: ShaderMaterial, zone: int) -> Color:
	return _colors(material)[zone]


static func _colors(material: ShaderMaterial) -> PackedColorArray:
	var value: Variant = material.get_shader_parameter("zone_color")
	var colors := PackedColorArray(value) if value is PackedColorArray else PackedColorArray()
	colors.resize(ZONES)
	return colors


static func _floats(material: ShaderMaterial, key: String) -> PackedFloat32Array:
	var value: Variant = material.get_shader_parameter(key)
	var list := PackedFloat32Array(value) if value is PackedFloat32Array else PackedFloat32Array()
	list.resize(ZONES)
	return list


static func _tail(transparent: bool) -> String:
	var tail := "\tEMISSION += unlit ? vec3(0.0) : color * zone_emission[zone_id] * %.1f;  // MZ.1: neón\n" % EMISSION_SCALE
	if transparent:
		tail += "\tALPHA = 1.0 - zone_alpha[zone_id];  // MZ.1: gasa y cristal\n"
	return tail


static func _replace(code: String, what: String, with: String) -> String:
	if code.count(what) != 1:
		push_error("PieceShader: no se encuentra una vez: " + what.left(60))
		return code
	return code.replace(what, with)
