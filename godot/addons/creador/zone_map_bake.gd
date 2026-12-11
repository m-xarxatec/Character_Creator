extends RefCounted
## M61b2 (ruta/pasos/M61b_mas_zonas.md §M61b2): una pieza con mapa de zonas (M61b1) en el .glb. La zona es por píxel y
## no se puede partir por triángulos como ZoneExport.split, así que:
## - las zonas opacas van en una superficie «<pieza>_mapa», con sus valores horneados en texturas con las UV: color
##   (color de la zona × textura de la pieza × tono de la trama M27, en lineal; en el archivo, sRGB), ORM (G rugosidad,
##   B metal, en lineal; la cuenta de ZoneExport) y emisión (color de la zona × emisión / la máxima, que va en
##   emission_energy_multiplier: KHR_materials_emissive_strength);
## - cada zona transparente (cristal), su superficie «<pieza>_zonaN» con BLEND (ZoneExport.material, sin la trama).
## Cada triángulo va a la superficie de la zona del mapa en el centro de sus UV (el cristal, por triángulo).
## Recorte (M60c): con alfa en la textura de la pieza, la superficie opaca sale recortada (MASK 0,5).
## Las imágenes miden lo que la textura de la pieza o, sin ella, lo que el mapa.
## Uso (glb_exporter.gd):
##   var entry := ZoneMapBake.read(piece.material_override, base)  # start, hilo principal; {} sin mapa
##   ZoneMapBake.split(exported, entry, texture)                    # after_bake, sobre la malla horneada
##   ZoneMapBake.bake(arrays, entry)                                # compute, cualquier hilo (solo arrays e Image)
##   ZoneMapBake.dress(exported, entry)                             # finish

const PieceShader := preload("piece_shader.gd")
const ZoneExport := preload("zone_export.gd")
const PatternBake := preload("pattern_bake.gd")
const OPAQUE := -1  # la superficie de las zonas opacas, delante de las de cristal


## {"map" (Image R8), "zones" (ZoneExport.read), "pattern" (PatternBake.read), "base" (Image o null), "glow"}; {} sin mapa.
static func read(material: Material, base: Image) -> Dictionary:
	if not material is ShaderMaterial or not PieceShader.is_piece_shader(material.shader) \
			or material.get_shader_parameter("has_zone_map") != true or material.get_shader_parameter("zone_map") == null:
		return {}
	var map := _plain((material.get_shader_parameter("zone_map") as Texture2D).get_image())
	map.convert(Image.FORMAT_R8)
	var zones := ZoneExport.read(material)
	var glow := 0.0  # la emisión más fuerte de las zonas opacas
	for code: int in zones:
		if zones[code]["zone_alpha"] <= 0.0:
			glow = maxf(glow, zones[code]["zone_emission"])
	var plain_base: Image = null
	if base != null:
		plain_base = _plain(base)
		plain_base.convert(Image.FORMAT_RGBA8)
	return {"map": map, "zones": zones, "pattern": PatternBake.read(material), "base": plain_base, "glow": glow}


## Parte la malla horneada: las zonas opacas juntas y una superficie por zona de cristal, con sus materiales (las
## texturas de la opaca, en dress). Conserva huesos, pesos y formas; sin color por vértice.
static func split(exported: MeshInstance3D, entry: Dictionary, texture: Texture2D = null) -> void:
	var source := exported.mesh as ArrayMesh
	var arrays := source.surface_get_arrays(0)
	var shapes := source.surface_get_blend_shape_arrays(0)
	var uvs: Variant = arrays[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var triangles := {}  # OPAQUE o código de cristal → PackedInt32Array de índices
	for t in range(0, indices.size(), 3):
		var key := OPAQUE
		if uvs is PackedVector2Array:
			var center: Vector2 = (uvs[indices[t]] + uvs[indices[t + 1]] + uvs[indices[t + 2]]) / 3.0
			var code := ZoneExport.zone_at(entry["map"], center)
			key = code if entry["zones"][code]["zone_alpha"] > 0.0 else OPAQUE
		if not triangles.has(key):
			triangles[key] = PackedInt32Array()
		triangles[key].append_array([indices[t], indices[t + 1], indices[t + 2]])
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = source.blend_shape_mode
	for shape in source.get_blend_shape_count():
		mesh.add_blend_shape(source.get_blend_shape_name(shape))
	var label := String(exported.name).to_lower()
	var keys := triangles.keys()
	keys.sort()
	for key: int in keys:
		var part := ZoneExport._subset(arrays, shapes, triangles[key])
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part[0], part[1])
		mesh.surface_set_material(mesh.get_surface_count() - 1, _opaque(label + "_mapa", entry) if key == OPAQUE
			else ZoneExport.material(entry["zones"][key], "%s_zona%d" % [label, key], texture))
	exported.mesh = mesh


## Hornea entry["albedo"], entry["orm"] y, con emisión, entry["emission"] (arrays: los de la pieza, con UV).
static func bake(arrays: Array, entry: Dictionary) -> void:
	var map: Image = entry["map"]
	var base: Image = entry["base"]
	var width := base.get_width() if base != null else map.get_width()
	var height := base.get_height() if base != null else map.get_height()
	var tones := PackedFloat32Array()
	if not entry["pattern"].is_empty() and arrays[Mesh.ARRAY_TEX_UV] is PackedVector2Array:
		tones = PatternBake.tones(arrays, entry["pattern"], width, height, map)
	var zones: Dictionary = entry["zones"]
	var linear: Array[Color] = []
	var flat := PackedByteArray()  # sRGB del color de cada zona (sin textura ni trama)
	var orm := PackedByteArray()
	var glow := PackedByteArray()
	for code in PieceShader.ZONES:
		var zone: Dictionary = zones[code]
		var color: Color = zone["color"]
		linear.append(color.srgb_to_linear())
		flat.append_array([color.r8, color.g8, color.b8])
		orm.append_array([255, roundi(ZoneExport.roughness(zone) * 255.0), roundi(clampf(zone["zone_metal"], 0.0, 1.0) * 255.0)])
		var lit := Color.BLACK
		if entry["glow"] > 0.0 and zone["zone_emission"] > 0.0:
			lit = (linear[code] * minf(zone["zone_emission"] / entry["glow"], 1.0)).linear_to_srgb()
		glow.append_array([lit.r8, lit.g8, lit.b8])
	var decode := PackedFloat32Array()
	for byte in 256:
		decode.append(Color(byte / 255.0, 0, 0).srgb_to_linear().r)
	var same := map.get_width() == width and map.get_height() == height
	var map_data := map.get_data()
	var base_data := base.get_data() if base != null else PackedByteArray()
	var channels := 4 if base != null else 3
	var albedo := PackedByteArray()
	albedo.resize(width * height * channels)
	var orm_data := PackedByteArray()
	orm_data.resize(width * height * 3)
	var glow_data := orm_data.duplicate()
	for y in height:
		for x in width:
			var i := y * width + x
			var code: int = mini(map_data[i], PieceShader.ZONES - 1) if same \
				else ZoneExport.zone_at(map, Vector2((x + 0.5) / width, (y + 0.5) / height))
			var tone: float = tones[i] if not tones.is_empty() and tones[i] >= 0.0 else 1.0
			for k in 3:
				if base == null and tone >= 1.0:
					albedo[i * channels + k] = flat[code * 3 + k]
				else:
					var value: float = linear[code][k] * tone * (decode[base_data[i * 4 + k]] if base != null else 1.0)
					albedo[i * channels + k] = clampi(roundi(Color(value, 0, 0).linear_to_srgb().r * 255.0), 0, 255)
				orm_data[i * 3 + k] = orm[code * 3 + k]
				glow_data[i * 3 + k] = glow[code * 3 + k]
			if base != null:
				albedo[i * 4 + 3] = base_data[i * 4 + 3]
	entry["albedo"] = Image.create_from_data(width, height, false,
		Image.FORMAT_RGBA8 if base != null else Image.FORMAT_RGB8, albedo)
	entry["orm"] = Image.create_from_data(width, height, false, Image.FORMAT_RGB8, orm_data)
	if entry["glow"] > 0.0:
		entry["emission"] = Image.create_from_data(width, height, false, Image.FORMAT_RGB8, glow_data)


## Pone las imágenes horneadas en el material de la superficie opaca (si la hay).
static func dress(exported: MeshInstance3D, entry: Dictionary) -> void:
	for surface in exported.mesh.get_surface_count():
		var material := exported.mesh.surface_get_material(surface) as StandardMaterial3D
		if material == null or not material.resource_name.ends_with("_mapa"):
			continue
		material.albedo_texture = ImageTexture.create_from_image(entry["albedo"])
		var orm := ImageTexture.create_from_image(entry["orm"])
		material.metallic_texture = orm
		material.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
		material.roughness_texture = orm
		material.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		if entry.has("emission"):
			material.emission_texture = ImageTexture.create_from_image(entry["emission"])


## El material de las zonas opacas, sin texturas todavía (dress): metal y rugosidad 1 (× la textura ORM).
static func _opaque(label: String, entry: Dictionary) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.resource_name = label
	result.metallic = 1.0
	result.roughness = 1.0
	var base: Image = entry["base"]
	if base != null and base.detect_alpha() != Image.ALPHA_NONE:
		result.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR  # M60c: recorte (glTF: MASK)
		result.alpha_scissor_threshold = ZoneExport.ALPHA_CUT
	if entry["glow"] > 0.0:
		result.emission_enabled = true
		result.emission = Color.WHITE  # × la textura de emisión (dress)
		result.emission_energy_multiplier = entry["glow"]
	return result


## Una copia sin comprimir y sin mipmaps.
static func _plain(image: Image) -> Image:
	var copy := image.duplicate() as Image
	if copy.is_compressed():
		copy.decompress()
	copy.clear_mipmaps()
	return copy
