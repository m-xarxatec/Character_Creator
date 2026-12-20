extends RefCounted
## Paso MZ.1 (ruta/pasos/mz_material_por_zona.md): shader de pieza con zonas. Se compone a partir de los del cuerpo
## (toon_soft para el anime, toon para el clásico) con reemplazos de texto, así la luz y el acabado son los mismos que los
## del cuerpo sin copiarlos (como D50 con el ojo). En la pieza todo es «prenda»: sin rubor, labios, boca ni brillo de piel.
## - Zona = round(r) + 2·round(g) + 4·round(b) del color por vértice (MZ.0); con has_zones = false, todo es la zona 0
##   (piezas sin COLOR_0, derivadas del cuerpo o sin «zonas» en pack.json).
## - Cada zona tiene su color y los valores de su material (MaterialLibrary.to_shader): arrays de ZONES entradas.
## - transparent: la copia que escribe ALPHA. MZ.2: la pasada opaca descarta las zonas transparentes y la transparente
##   («glass», un next_pass entre el material y su contorno) solo dibuja esas: lo opaco sigue opaco.
## - MZ.7: pelaje con volumen. Las zonas con «capas» (material peluche) se dibujan otra vez en N pasadas («fur», entre el
##   material y la transparente): cada una empuja la malla por la normal (shell_t de 1/N a 1 × zone_fur metros) y recorta
##   el pelo con un ruido en 3D de la posición de la malla (más hueco hacia fuera). Cadena: material → capas → glass →
##   contorno (link). Coste: cada capa es otra pasada de la malla entera (las otras zonas se descartan).
## - M27: textura de la zona (trama, rayado, escamas): el código es de material_pattern.gd; oscurece el color en el surco.
## - M60b: recorte (plumas, hojas): donde el alfa de base_tex (la textura de la pieza importada) es < 0,5, nada.
## - M61b1 (ruta/pasos/M61b_mas_zonas.md): con mapa de zonas (has_zone_map; R8 en las UV, id = rojo × 255, por píxel),
##   la zona sale del mapa y no del color por vértice; set_zone_map lo pone en el material, sus pasadas y el contorno.
## Uso:
##   material.shader = PieceShader.get_shader(soft, transparent)
##   PieceShader.set_zone(material, 0, Color.RED, MaterialLibrary.to_shader(values))

const ZONES := 32  # PROVISIONAL (M61b1): zonas por pieza como mucho (el mapa de zonas da hasta 32)
const ZONE_KEYS := ["zone_gloss", "zone_gloss_size", "zone_metal", "zone_rim", "zone_alpha", "zone_emission", "zone_soft",
	"zone_fur", "zone_fur_density", "zone_fur_layers", "zone_tex", "zone_tex_strength", "zone_tex_cell"]  # MZ.7: pelaje; M27: textura
const CAPAS_MAX := 12  # PROVISIONAL (MZ.7): capas de pelaje como mucho, por pieza
const MOBILE_LAYERS := 0.5  # PROVISIONAL (MZ.7): con el renderizador Mobile, esta parte de las capas
const SOFT_SHADER := preload("toon_soft.gdshader")
const CLASSIC_SHADER := preload("toon.gdshader")
const MaterialPattern := preload("material_pattern.gd")  # M27: trama, rayado y escamas

const UNIFORMS := """// ---- MZ.1: zonas de la pieza (PieceShader) ----
uniform float depth_pull = 0.0;
uniform bool has_zones = false;
uniform bool has_zone_map = false;  // M61b1: la zona sale del mapa (id por píxel), no del color por vértice
uniform sampler2D zone_map : hint_default_black, filter_nearest, repeat_disable;  // M61b1: R8, id = rojo × 255
uniform vec3 zone_color[32] : source_color;
uniform float zone_gloss[32];
uniform float zone_gloss_size[32];
uniform float zone_metal[32];
uniform float zone_rim[32];
uniform float zone_alpha[32];
uniform float zone_emission[32];
uniform float zone_soft[32];
uniform float zone_fur[32];  // MZ.7: metros de pelo (0: sin pelaje)
uniform float zone_fur_density[32];  // MZ.7: pelos por metro
uniform float zone_fur_layers[32];  // MZ.7: capas (las lee sync_fur, no el shader)
uniform float zone_tex[32];  // M27: textura (0 ninguna; MaterialPattern.KINDS)
uniform float zone_tex_strength[32];  // M27: fuerza de la textura
uniform float zone_tex_cell[32];  // M27: metros por celda de la textura
uniform float shell_t = 0.0;  // MZ.7: capa de pelaje (0: la superficie; solo en las pasadas «fur»)
uniform vec3 hair2_color : source_color = vec3(0.98, 0.85, 0.55);  // M22: segundo color del pelo (zona 0)
uniform int hair2_mode = 0;  // M22: 0 liso, 1 puntas, 2 degradado, 3 mechas (HairColors.MODES)
uniform float hair2_at = 0.6;  // M22: dónde empieza el cambio (0 raíz, 1 punta); en mechas, cuánto pelo
uniform float hair2_soft = 0.3;  // M22: suavidad del borde
const float ACCENT_METAL = 0.25;  // SH.13: en el semirrealista las luces se suman: con las de acento, el metal refleja menos
varying vec3 fur_pos;
varying vec3 mt_normal;  // M27: la normal de la malla, para proyectar la textura

// M22: cuánto segundo color (UV2: x raíz → punta, y franja de las mechas). La misma cuenta que HairColors.amount().
float hair2_amount(vec2 c) {
	if (hair2_mode == 1) { float w = 0.005 + 0.25 * hair2_soft; return smoothstep(hair2_at - w, hair2_at + w, c.x); }
	if (hair2_mode == 2) { float w = 0.1 + 0.9 * hair2_soft; return smoothstep(hair2_at - w, hair2_at + w, c.x); }
	if (hair2_mode == 3) { float w = 0.005 + 0.2 * hair2_soft; return 1.0 - smoothstep(hair2_at - w, hair2_at + w, c.y); }
	return 0.0;
}
varying vec4 pack_c;  // SH.11: los cuatro en un solo varying (ver toon_soft.gdshader)
#define z_gloss pack_c.x
#define z_gloss_size pack_c.y
#define z_metal pack_c.z
#define z_rim pack_c.w
varying float z_soft;

int zone_of(vec4 c, vec2 uv) {
	if (has_zone_map) { return min(int(round(textureLod(zone_map, uv, 0.0).r * 255.0)), 31); }  // M61b1
	return has_zones ? int(round(c.r)) + 2 * int(round(c.g)) + 4 * int(round(c.b)) : 0;
}

float fur_hash(vec3 p) {
	return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

void vertex() {
	fur_pos = VERTEX;
	mt_normal = NORMAL;
	VERTEX += NORMAL * zone_fur[zone_of(COLOR, UV)] * shell_t;
	vec4 view = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	if (!IN_SHADOW_PASS) {  // SH.14: en el mapa de sombra, en su sitio: adelantada hacia la luz, se daba sombra a sí misma
		view.xyz -= normalize(view.xyz) * depth_pull;
	}
	POSITION = PROJECTION_MATRIX * view;
}

"""
const PICK := """int zone_id = zone_of(COLOR, UV);
	if (texture(base_tex, UV).a < 0.5) { discard; }  // M60b: recorte de la textura (GameMerge.ALPHA_CUT)
	float garment = 1.0;  // MZ.1: la pieza no es piel
	vec3 color = zone_color[zone_id] * texture(base_tex, UV).rgb;
	if (zone_id == 0 && hair2_mode > 0) { color = mix(color, hair2_color * texture(base_tex, UV).rgb, hair2_amount(UV2)); }  // M22
	color *= mt_tone(int(round(zone_tex[zone_id])), fur_pos, mt_normal, zone_tex_cell[zone_id], zone_tex_strength[zone_id]);  // M27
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
## MZ.7: en una capa, solo el pelo: zona con pelaje, opaca, y un pelo (celda del ruido) que llega a esta altura; la raíz,
## más oscura.
const FUR_PICK := """
	if (zone_alpha[zone_id] > 0.0 || zone_fur[zone_id] <= 0.0
			|| fur_hash(floor(fur_pos * zone_fur_density[zone_id])) < shell_t) { discard; }
	color *= mix(0.65, 1.0, shell_t);"""
const EMISSION_SCALE := 3.0  # la emisión pasa de 1: la ve el resplandor de la vista (SL.2)

static var _cache := {}


## El shader de pieza del estilo (soft: anime), opaco o transparente (en caché).
static func get_shader(soft: bool, transparent := false, fur := false) -> Shader:
	var key := "%s_%s_%s" % [soft, transparent, fur]
	if not _cache.has(key):
		var shader := Shader.new()
		shader.code = compose(soft, transparent, fur)
		_cache[key] = shader
	return _cache[key]


## ¿Es uno de los shaders de pieza con zonas?
static func is_piece_shader(shader: Shader) -> bool:
	return shader != null and _cache.values().has(shader)


## El código del shader de pieza: el del cuerpo con los reemplazos. Si un reemplazo no encuentra su texto, push_error
## (probar_materiales.gd lo vigila) y el resultado no lleva ese cambio.
## fur (MZ.7): la pasada de una capa de pelaje (solo las zonas con pelo; opaca, recortada por el ruido).
static func compose(soft: bool, transparent := false, fur := false) -> String:
	var code: String = (SOFT_SHADER if soft else CLASSIC_SHADER).code
	code = _replace(code, "uniform vec3 skin_color :", UNIFORMS + MaterialPattern.CODE + "uniform vec3 skin_color :")
	var keep := "\n\tif (zone_alpha[zone_id] <= 0.0) { discard; }" if transparent else "\n\tif (zone_alpha[zone_id] > 0.0) { discard; }"
	if fur:
		keep = FUR_PICK
	code = _replace(code, "float garment = show_garment ? step(0.5, min(COLOR.r, COLOR.a)) : 0.0;\n\tvec3 color = mix(skin_color, garment_color, garment) * texture(base_tex, UV).rgb;",
		PICK + keep)
	if soft:
		code = _replace(code, "smoothstep(edge_from - softness, edge_from + softness,", "smoothstep(edge_from - softness - z_soft, edge_from + softness + z_soft,")
		code = _replace(code, "rim_color * rim * rim_strength", "rim_color * rim * (rim_strength + z_rim)")
		code = _replace(code, "	float main_light = clamp(SPECULAR_AMOUNT, 0.0, 1.0);",  # SH.12: antes de quitarle la sombra a las de acento
			"	float main_light = clamp(SPECULAR_AMOUNT, 0.0, 1.0);\n\t" + EXTRAS + "z_bands *= mix(1.0, mix(ACCENT_METAL, 1.0, main_light), real_light);"
			+ "\n\ttone = mix(tone, full * vec3(z_bands) * reach, z_metal) + full * vec3(z_spec) * reach;")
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
	sync_fur(mesh)  # MZ.7


## M61b1: el mapa de zonas de la pieza (R8 en sus UV, id = rojo × 255; null: sin mapa, la zona por vértice) en el
## material, sus pasadas extra y el contorno. La pieza tiene que tener zonas (init_zones con with_zones).
static func set_zone_map(mesh: MeshInstance3D, map: Texture2D) -> void:
	var material := mesh.material_override as ShaderMaterial
	material.set_shader_parameter("has_zone_map", map != null)
	material.set_shader_parameter("zone_map", map)
	sync_glass(mesh)
	sync_fur(mesh)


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


## MZ.7: el orden de las pasadas: material → capas de pelaje → transparente → contorno (sin contorno, con unlit).
static func link(material: ShaderMaterial) -> void:
	var passes: Array = material.get_meta("fur", []).duplicate()
	if material.has_meta("glass"):
		passes.append(material.get_meta("glass"))
	if material.get_shader_parameter("unlit") != true and material.has_meta("outline"):
		passes.append(material.get_meta("outline"))
	var previous: Material = material
	for next: Material in passes:
		previous.next_pass = next
		previous = next
	previous.next_pass = null


## MZ.7: las pasadas extra de la pieza (capas y transparente), que llevan los mismos parámetros que el material.
static func extra_passes(material: ShaderMaterial) -> Array:
	var passes: Array = material.get_meta("fur", []).duplicate()
	if material.has_meta("glass"):
		passes.append(material.get_meta("glass"))
	return passes


## MZ.7: copia los parámetros del material a una de sus pasadas extra.
static func copy_params(material: ShaderMaterial, target: ShaderMaterial) -> void:
	var names: Array = ZONE_KEYS + ["zone_color", "has_zones", "has_zone_map", "zone_map", "skin_color", "garment_color", "unlit", "depth_pull", "base_tex"]
	for uniform: Dictionary in material.shader.get_shader_uniform_list():  # sin ventana puede venir vacía
		names.append(uniform["name"])
	for name: String in names:
		if name == "shell_t":
			continue
		var value: Variant = material.get_shader_parameter(name)
		if value != null:
			target.set_shader_parameter(name, value)


## MZ.7: crea, actualiza o quita las capas de pelaje según las zonas (las de más capas mandan; CAPAS_MAX como mucho).
static func sync_fur(mesh: MeshInstance3D) -> void:
	var material := mesh.material_override as ShaderMaterial
	if material == null or not is_piece_shader(material.shader):
		return
	var count := fur_layers(material)
	var shells: Array = []
	var soft := material.shader == get_shader(true)
	for i in count:
		var shell := ShaderMaterial.new()
		shell.shader = get_shader(soft, false, true)
		copy_params(material, shell)
		shell.set_shader_parameter("shell_t", float(i + 1) / count)
		shells.append(shell)
	if shells.is_empty():
		material.remove_meta("fur")
	else:
		material.set_meta("fur", shells)
	link(material)


## MZ.7: cuántas capas lleva la pieza (0: sin pelaje). Con el renderizador Mobile, menos (MOBILE_LAYERS).
static func fur_layers(material: ShaderMaterial) -> int:
	var lengths := _floats(material, "zone_fur")
	var layers := _floats(material, "zone_fur_layers")
	var zones := ZONES if material.get_shader_parameter("has_zones") == true else 1
	var count := 0
	for zone in zones:
		if lengths[zone] > 0.0:
			count = maxi(count, roundi(layers[zone]))
	if RenderingServer.get_current_rendering_method() == "mobile":
		count = floori(count * MOBILE_LAYERS)
	return mini(count, CAPAS_MAX)


## MZ.2: crea, actualiza o quita la pasada transparente según las zonas: material → glass → contorno. M19: y la máscara
## de zonas de cristal del contorno (glass_zones).
static func sync_glass(mesh: MeshInstance3D) -> void:
	var material := mesh.material_override as ShaderMaterial
	if material == null or not is_piece_shader(material.shader):
		return
	var alphas := _floats(material, "zone_alpha")
	var used := alphas if material.get_shader_parameter("has_zones") == true else PackedFloat32Array([alphas[0]])
	var needed := Array(used).any(func(alpha: float) -> bool: return alpha > 0.0)
	if material.has_meta("outline"):  # M19: el contorno no se dibuja en las zonas de cristal
		var outline := material.get_meta("outline") as ShaderMaterial
		var mask := 0
		for zone in used.size():
			mask |= int(used[zone] > 0.0) << zone
		outline.set_shader_parameter("has_zones", material.get_shader_parameter("has_zones") == true)
		outline.set_shader_parameter("has_zone_map", material.get_shader_parameter("has_zone_map") == true)  # M61b1
		outline.set_shader_parameter("zone_map", material.get_shader_parameter("zone_map"))
		outline.set_shader_parameter("glass_zones", mask)
	if not needed:
		if material.has_meta("glass"):
			material.remove_meta("glass")
			link(material)
		return
	var glass: ShaderMaterial = material.get_meta("glass") if material.has_meta("glass") else ShaderMaterial.new()
	glass.shader = get_shader(material.shader == get_shader(true), true)
	copy_params(material, glass)
	material.set_meta("glass", glass)
	link(material)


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
