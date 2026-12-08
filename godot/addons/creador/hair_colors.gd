extends RefCounted
## M22 (ruta/pasos/M22_pelo_colores.md): pelo de varios colores. Un segundo color en la zona 0 del pelo, en cuatro
## modos (liso, puntas, degradado, mechas), con «Dónde» y «Suavidad». Sin interfaz.
## - Coordenadas en UV2 de la malla del peinado (add_coords, al ponerlo, en reposo): x = raíz → punta (distancia al
##   centro de la cabeza, normalizada en la pieza), y = franja de las mechas (onda triangular del azimut).
## - Los ajustes viven en el material de la pieza (uniforms hair2_*, PieceShader); amount() es la misma cuenta que
##   hair2_amount() del shader.
## - Al exportar, paint() pinta el resultado en COLOR_0 (lineal) de la superficie de la zona 0, con el albedo en blanco
##   (glTF multiplica), y quita la UV2.
## Uso:
##   HairColors.add_coords(mesh, skeleton)                     # al poner un peinado (body_view.set_piece)
##   HairColors.set_settings(mesh, {"modo": "puntas", "color": Color.GOLD, "donde": 0.7, "suavidad": 0.2})
##   var settings := HairColors.read(mesh.material_override)  # exportador, start(); {} si no es material de pieza
##   HairColors.paint(exported_mesh, settings)                 # exportador, after_bake() (tras ZoneExport.split)

const PieceShader := preload("piece_shader.gd")

const MODES := ["liso", "puntas", "degradado", "mechas"]
const DEFAULTS := {"modo": "liso", "color": Color(0.98, 0.85, 0.55), "donde": 0.6, "suavidad": 0.3}
const HEAD_BONE := "Head"
const CENTER_UP := 0.075  # metros a lo largo del hueso Head hasta el centro de la cabeza (el de la banda, SH.6b)
const STREAKS := 16  # mechas alrededor de la cabeza (en el shader, el mismo número)
const PARAMS := {"color": "hair2_color", "modo": "hair2_mode", "donde": "hair2_at", "suavidad": "hair2_soft"}


## Rehace la malla del peinado con UV2 = coordenadas (mismas formas y valores, material y pesos). false si no se pudo
## (sin hueso de la cabeza, sin malla o con varias superficies). Llamarla con la pieza en el espacio del esqueleto.
static func add_coords(mesh: MeshInstance3D, skeleton: Skeleton3D) -> bool:
	var bone := skeleton.find_bone(HEAD_BONE)
	if bone < 0 or not mesh.mesh is ArrayMesh or mesh.mesh.get_surface_count() != 1:
		return false
	var source := mesh.mesh as ArrayMesh
	var arrays := source.surface_get_arrays(0)
	arrays[Mesh.ARRAY_TEX_UV2] = coords(arrays[Mesh.ARRAY_VERTEX], skeleton.get_bone_global_rest(bone))
	var values := PackedFloat32Array()
	var result := ArrayMesh.new()
	result.blend_shape_mode = source.blend_shape_mode
	for s in source.get_blend_shape_count():
		values.append(mesh.get_blend_shape_value(s))
		result.add_blend_shape(source.get_blend_shape_name(s))
	var per: int = (arrays[Mesh.ARRAY_BONES] as PackedInt32Array).size() / (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() \
		if arrays[Mesh.ARRAY_BONES] != null else 4
	var flags := Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if per == 8 else 0
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, source.surface_get_blend_shape_arrays(0), {}, flags)
	result.surface_set_material(0, source.surface_get_material(0))
	result.resource_name = source.resource_name
	mesh.mesh = result
	for s in values.size():
		mesh.set_blend_shape_value(s, values[s])
	return true


## Por punto: x = raíz → punta (0–1, distancia al centro de la cabeza normalizada), y = franja (0 en el centro de una
## mecha, 1 entre dos). head: reposo global del hueso de la cabeza.
static func coords(points: PackedVector3Array, head: Transform3D) -> PackedVector2Array:
	var up := head.basis.y.normalized()
	var forward := (Vector3.BACK - up * up.dot(Vector3.BACK)).normalized()
	var side := up.cross(forward)
	var center := head.origin + up * CENTER_UP
	var distances := PackedFloat32Array()
	distances.resize(points.size())
	for i in points.size():
		distances[i] = points[i].distance_to(center)
	var low: float = Array(distances).min() if not distances.is_empty() else 0.0
	var span: float = maxf(Array(distances).max() - low, 0.0001) if not distances.is_empty() else 1.0
	var result := PackedVector2Array()
	result.resize(points.size())
	for i in points.size():
		var p := points[i] - center
		var turn := atan2(p.dot(side), p.dot(forward)) / TAU + 0.5
		result[i] = Vector2((distances[i] - low) / span, absf(fposmod(turn * STREAKS, 1.0) - 0.5) * 2.0)
	return result


## ¿La malla tiene las coordenadas (UV2)?
static func has_coords(mesh: MeshInstance3D) -> bool:
	return mesh.mesh != null and mesh.mesh.get_surface_count() > 0 \
		and (mesh.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_TEX_UV2) != 0


## Cuánto segundo color lleva un punto (0–1). La misma cuenta que hair2_amount() de PieceShader.
static func amount(settings: Dictionary, coord: Vector2) -> float:
	var at: float = settings["donde"]
	var soft: float = settings["suavidad"]
	match settings["modo"]:
		"puntas":
			var w := 0.005 + 0.25 * soft
			return smoothstep(at - w, at + w, coord.x)
		"degradado":
			var w := 0.1 + 0.9 * soft
			return smoothstep(at - w, at + w, coord.x)
		"mechas":
			var w := 0.005 + 0.2 * soft
			return 1.0 - smoothstep(at - w, at + w, coord.y)
	return 0.0


## Los ajustes de la pieza (los de partida si su material no los tiene).
static func get_settings(mesh: MeshInstance3D) -> Dictionary:
	return read(mesh.material_override)


## Pone los ajustes en el material de la pieza y en sus pasadas extra (capas, transparente). Lo que falte, de partida.
static func set_settings(mesh: MeshInstance3D, settings: Dictionary) -> void:
	var material := mesh.material_override as ShaderMaterial
	if material == null:
		return
	var full := DEFAULTS.merged(settings, true)
	material.set_shader_parameter("hair2_color", full["color"])
	material.set_shader_parameter("hair2_mode", maxi(MODES.find(full["modo"]), 0))
	material.set_shader_parameter("hair2_at", clampf(full["donde"], 0.0, 1.0))
	material.set_shader_parameter("hair2_soft", clampf(full["suavidad"], 0.0, 1.0))
	for extra: ShaderMaterial in PieceShader.extra_passes(material):
		PieceShader.copy_params(material, extra)


## Los ajustes de un material de pieza, más "base": el color de su zona 0. {} si no es un material de pieza.
static func read(material: Material) -> Dictionary:
	if not material is ShaderMaterial or not PieceShader.is_piece_shader(material.shader):
		return {}
	var result := DEFAULTS.duplicate()
	var mode: Variant = material.get_shader_parameter("hair2_mode")
	if mode is int and mode >= 0 and mode < MODES.size():
		result["modo"] = MODES[mode]
	for key: String in ["color", "donde", "suavidad"]:
		var value: Variant = material.get_shader_parameter(PARAMS[key])
		if value != null:
			result[key] = value
	result["base"] = PieceShader.get_zone_color(material, 0)
	return result


## Exportar: rehace la malla horneada sin UV2 y, si el modo no es liso, con COLOR_0 = mezcla lineal en la superficie
## de la zona 0 (la del material «<nombre>» o «<nombre>_zona0»), con albedo blanco. Formas y materiales, los mismos.
static func paint(exported: MeshInstance3D, settings: Dictionary) -> void:
	var source := exported.mesh as ArrayMesh
	if source == null:
		return
	var label := String(exported.name).to_lower()
	var result := ArrayMesh.new()
	result.blend_shape_mode = source.blend_shape_mode
	for s in source.get_blend_shape_count():
		result.add_blend_shape(source.get_blend_shape_name(s))
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		var material := source.surface_get_material(surface)
		var name := material.resource_name if material != null else ""
		var uv2: Variant = arrays[Mesh.ARRAY_TEX_UV2]
		arrays[Mesh.ARRAY_TEX_UV2] = null
		if settings.get("modo", "liso") != "liso" and uv2 is PackedVector2Array and name in [label, label + "_zona0"]:
			arrays[Mesh.ARRAY_COLOR] = _colors(settings, uv2)
			material = material.duplicate() as StandardMaterial3D
			material.albedo_color = Color.WHITE
			material.vertex_color_use_as_albedo = true
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, source.surface_get_blend_shape_arrays(surface))
		result.surface_set_material(surface, material)
	result.resource_name = source.resource_name
	exported.mesh = result


## Color lineal de cada vértice: el de la pieza mezclado con el segundo según amount().
static func _colors(settings: Dictionary, uv2: PackedVector2Array) -> PackedColorArray:
	var base: Color = (settings["base"] as Color).srgb_to_linear()
	var second: Color = (settings["color"] as Color).srgb_to_linear()
	var result := PackedColorArray()
	result.resize(uv2.size())
	for i in uv2.size():
		var color := base.lerp(second, amount(settings, uv2[i]))
		color.a = 1.0
		result[i] = color
	return result
