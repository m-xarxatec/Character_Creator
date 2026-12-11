extends RefCounted
## Paso MZ.5: al exportar, una pieza con zonas sale con una superficie por zona y un StandardMaterial3D por superficie,
## traducido desde los parámetros de su material (ruta/pasos/mz_material_por_zona.md §MZ.5):
##   metal → metálico; brillo (fuerza y tamaño) → rugosidad (más brillo, menos rugosidad; más grande, más rugosa);
##   transparencia → modo alfa y alfa; emisión → emisión = color × emisión.
## M60c: sin transparencia y con alfa en la textura, recorte (ALPHA_SCISSOR → MASK), como las piezas sin zonas.
## El borde de luz y la suavidad de la sombra no tienen equivalente en glTF: no viajan (sí en el .tres del juego).
## El color por vértice (los códigos de zona) no viaja: glTF lo multiplicaría por el color.
## M61b2: con mapa de zonas (has_zone_map) la pieza no se parte aquí: zone_map_bake.gd; zone_at lee el mapa.
## Uso (glb_exporter.gd):
##   var zones := ZoneExport.read(piece.material_override)  # en start(), hilo principal; {} si no tiene zonas
##   ZoneExport.split(exported_mesh, zones, texture)          # en after_bake, sobre la malla horneada

const PieceShader := preload("piece_shader.gd")
const ROUGH_MIN := 0.05  # la rugosidad más baja que sale (0 da un espejo que glTF no pinta igual en cada visor)
const SIZE_MAX := 0.3  # zone_gloss_size cuando «Tamaño del brillo» = 1 (MaterialLibrary.to_shader)
const ALPHA_CUT := preload("game_merge.gd").ALPHA_CUT  # M60c: el umbral del recorte, el de las piezas sin zonas
const PARAMS :=["zone_gloss", "zone_gloss_size", "zone_metal", "zone_alpha", "zone_emission"]


## {código: {"color", "zone_gloss", …}} de las 8 zonas; {} si el material no es de pieza o no tiene zonas.
static func read(material: Material) -> Dictionary:
	if not material is ShaderMaterial or not PieceShader.is_piece_shader(material.shader) \
			or (material.get_shader_parameter("has_zones") != true and material.get_shader_parameter("has_zone_map") != true):
		return {}
	var colors := PieceShader._colors(material)
	var zones := {}
	for code in PieceShader.ZONES:
		zones[code] = {"color": colors[code]}
	for key: String in PARAMS:
		var values := PieceShader._floats(material, key)
		for code in PieceShader.ZONES:
			zones[code][key] = values[code]
	return zones


## El StandardMaterial3D de una zona (texture: la de la pieza, que el color tiñe, o null).
static func material(zone: Dictionary, label: String, texture: Texture2D = null) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.resource_name = label
	var color: Color = zone["color"]
	result.metallic = clampf(zone["zone_metal"], 0.0, 1.0)
	result.roughness = roughness(zone)
	if zone["zone_alpha"] > 0.0:
		result.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		color.a = 1.0 - clampf(zone["zone_alpha"], 0.0, 1.0)
	result.albedo_color = color
	result.albedo_texture = texture
	if result.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and texture != null \
			and texture.get_image().detect_alpha() != Image.ALPHA_NONE:
		result.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR  # M60c: recorte como sin zonas (glTF: MASK)
		result.alpha_scissor_threshold = ALPHA_CUT
	if zone["zone_emission"] > 0.0:
		result.emission_enabled = true
		# Godot 4.7 escribe emissiveFactor pasando la emisión de lineal a sRGB (medido en MZ.5: 0,2 → 0,484), al revés
		# que baseColorFactor (0,2 → 0,033). Con dos srgb_to_linear, el archivo lleva el color de la zona en lineal.
		result.emission = Color(color.r, color.g, color.b).srgb_to_linear().srgb_to_linear()
		result.emission_energy_multiplier = zone["zone_emission"]
	return result


## La rugosidad de una zona: más brillo, menos rugosidad; más grande, más rugosa.
static func roughness(zone: Dictionary) -> float:
	var size: float = clampf(zone["zone_gloss_size"] / SIZE_MAX, 0.0, 1.0)
	return clampf(1.0 - zone["zone_gloss"] * (1.0 - 0.5 * size), ROUGH_MIN, 1.0)


## M61b2: la zona del mapa (Image R8, id = rojo × 255) en unas UV, como el shader: el texel más cercano, sin repetir
## (fuera de 0–1, el borde) y 31 como mucho.
static func zone_at(map: Image, uv: Vector2) -> int:
	var x := clampi(floori(uv.x * map.get_width()), 0, map.get_width() - 1)
	var y := clampi(floori(uv.y * map.get_height()), 0, map.get_height() - 1)
	return mini(map.get_pixel(x, y).r8, PieceShader.ZONES - 1)


## Código de zona de cada vértice (r + 2g + 4b, redondeados); sin color por vértice, todo la 0.
static func codes(arrays: Array) -> PackedByteArray:
	var count: int = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var result := PackedByteArray()
	result.resize(count)
	var colors: Variant = arrays[Mesh.ARRAY_COLOR]
	if colors is PackedColorArray and colors.size() == count:
		for i in count:
			var c: Color = colors[i]
			result[i] = roundi(c.r) + 2 * roundi(c.g) + 4 * roundi(c.b)
	return result


## Parte la malla horneada en una superficie por zona usada (la de cada triángulo: la de su primer vértice; los
## generadores las pintan con bordes nítidos), con su material. Conserva huesos, pesos y formas.
static func split(exported: MeshInstance3D, zones: Dictionary, texture: Texture2D = null) -> void:
	var source := exported.mesh as ArrayMesh
	var arrays := source.surface_get_arrays(0)
	var shapes := source.surface_get_blend_shape_arrays(0)
	var zone_of := codes(arrays)
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var triangles := {}  # código → PackedInt32Array de índices
	for t in range(0, indices.size(), 3):
		var code := zone_of[indices[t]]
		if not triangles.has(code):
			triangles[code] = PackedInt32Array()
		triangles[code].append_array([indices[t], indices[t + 1], indices[t + 2]])
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = source.blend_shape_mode
	for shape in source.get_blend_shape_count():
		mesh.add_blend_shape(source.get_blend_shape_name(shape))
	var keys := triangles.keys()
	keys.sort()
	for code: int in keys:
		var part := _subset(arrays, shapes, triangles[code])
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part[0], part[1])
		var label := "%s_zona%d" % [String(exported.name).to_lower(), code]
		mesh.surface_set_material(mesh.get_surface_count() - 1, material(zones[code], label, texture))
	exported.mesh = mesh


## [arrays, formas] con solo los vértices que usan esos índices (renumerados).
static func _subset(arrays: Array, shapes: Array, indices: PackedInt32Array) -> Array:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var remap := PackedInt32Array()
	remap.resize(vertices.size())
	remap.fill(-1)
	var kept := PackedInt32Array()
	var new_indices := PackedInt32Array()
	new_indices.resize(indices.size())
	for i in indices.size():
		var old := indices[i]
		if remap[old] < 0:
			remap[old] = kept.size()
			kept.append(old)
		new_indices[i] = remap[old]
	var part := []
	part.resize(Mesh.ARRAY_MAX)
	for kind in Mesh.ARRAY_MAX:
		if kind == Mesh.ARRAY_INDEX or kind == Mesh.ARRAY_COLOR or arrays[kind] == null:
			continue
		part[kind] = _pick(arrays[kind], kept, vertices.size())
	part[Mesh.ARRAY_INDEX] = new_indices
	var part_shapes := []
	for shape: Array in shapes:
		var copy := []
		copy.resize(Mesh.ARRAY_MAX)
		for kind in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT]:
			if shape[kind] != null:
				copy[kind] = _pick(shape[kind], kept, vertices.size())
		part_shapes.append(copy)
	return [part, part_shapes]


## Los elementos de los vértices kept de un array por vértice (con varios valores por vértice: huesos, pesos, tangentes).
static func _pick(values: Variant, kept: PackedInt32Array, count: int) -> Variant:
	var per: int = values.size() / count
	var result: Variant = values.duplicate()
	result.resize(kept.size() * per)
	for i in kept.size():
		for k in per:
			result[i * per + k] = values[kept[i] * per + k]
	return result
