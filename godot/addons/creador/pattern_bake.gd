extends RefCounted
## Paso M27b (ruta/pasos/M27b_textura_ropa_glb.md): hornea la textura de material de M27 (trama, rayado, escamas) en una
## imagen con las UV de la pieza, para que viaje en el .glb como textura de color (D66: lo que es color va pintado).
## - Cada píxel dentro de un triángulo: posición y normal interpoladas, y el tono de su zona (MaterialPattern.tone, la
##   misma cuenta que el shader). En el archivo va en sRGB: glTF lo pasa a lineal y lo multiplica por el color de la zona.
## - Con textura propia de la pieza (base_tex), su color × el tono; sin ella, el tono en gris (blanco = sin dibujo).
## - UV que se repiten (las del cilindro de los generadores, v en metros): el píxel se toma módulo el tamaño. Si dos
##   superficies caen en el mismo píxel (forro y cara de fuera), gana la que está más de MARGIN más lejos del eje vertical
##   de la pieza; si no, la primera (dos zapatos iguales: uno entero, no un píxel de cada).
## - Un triángulo que cruza la costura del cilindro (u de 0,9 a 0,1) no se pinta: el visor lo muestra estirado por toda
##   la imagen igualmente. Se reconoce porque sus UV están STRETCH veces más estiradas que las de la mediana de la pieza. Los píxeles vacíos junto a los pintados se rellenan (PADDING) para que no salgan rayas.
## - Sin UV, sin textura activa o sin ningún píxel con dibujo: null (la pieza sale como antes).
## - M61b2: con mapa de zonas (tones con map), la zona de cada píxel sale del mapa, no del color por vértice.
## Solo arrays e Image: vale en un hilo.
## Uso (glb_exporter.gd):
##   var pattern := PatternBake.read(piece.material_override)   # hilo principal; {} si no hay textura
##   var image := PatternBake.bake(arrays, pattern, base_image)   # cualquier hilo

const MaterialPattern := preload("material_pattern.gd")
const PieceShader := preload("piece_shader.gd")
const ZoneExport := preload("zone_export.gd")
const SIZE := 1024  # PROVISIONAL (M27b): píxeles de lado sin textura propia (UV del cilindro: ~1 mm por píxel)
const PADDING := 4  # píxeles que se alarga lo pintado sobre lo vacío
const MARGIN := 0.001  # PROVISIONAL (M27b): metros que tiene que estar más fuera otra superficie para quedarse el píxel
const STRETCH := 10.0  # PROVISIONAL (M27b): estiramiento de las UV (respecto a la mediana) de un triángulo de costura


## {"zones", "kind", "strength", "cell"} de un material de pieza con alguna zona con textura; {} si no.
static func read(material: Material) -> Dictionary:
	if not material is ShaderMaterial or not PieceShader.is_piece_shader(material.shader):
		return {}
	var result := {"zones": material.get_shader_parameter("has_zones") == true}
	for key: String in ["kind", "strength", "cell"]:
		result[key] = PieceShader._floats(material, {"kind": "zone_tex", "strength": "zone_tex_strength", "cell": "zone_tex_cell"}[key])
	for code in PieceShader.ZONES:
		if roundi(result["kind"][code]) > 0 and result["strength"][code] > 0.0 and result["cell"][code] > 0.0:
			return result
	return {}


## La imagen con el dibujo (arrays: los de la pieza, con UV; base: la textura propia o null). null si no hay nada que pintar.
static func bake(arrays: Array, pattern: Dictionary, base: Image = null) -> Image:
	var uvs: Variant = arrays[Mesh.ARRAY_TEX_UV]
	if pattern.is_empty() or not uvs is PackedVector2Array or (uvs as PackedVector2Array).is_empty():
		return null
	var width := base.get_width() if base != null else SIZE
	var height := base.get_height() if base != null else SIZE
	return _to_image(_pad(_tones(arrays, pattern, width, height), width), width, height, base)


## M61b2: el tono de cada píxel (-1 = vacío, ya rellenado PADDING píxeles); map: el mapa de zonas (Image R8) o null.
static func tones(arrays: Array, pattern: Dictionary, width: int, height: int, map: Image = null) -> PackedFloat32Array:
	return _pad(_tones(arrays, pattern, width, height, map), width)


## Tono de cada píxel (-1 = vacío).
static func _tones(arrays: Array, pattern: Dictionary, width: int, height: int, map: Image = null) -> PackedFloat32Array:
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var codes := ZoneExport.codes(arrays)
	var bounds := AABB(vertices[0], Vector3.ZERO)
	for v in vertices:
		bounds = bounds.expand(v)
	var axis := Vector2(bounds.get_center().x, bounds.get_center().z)
	var tones := PackedFloat32Array()
	tones.resize(width * height)
	tones.fill(-1.0)
	var reach := tones.duplicate()  # distancia al eje de lo pintado en cada píxel
	var scale := Vector2(width, height)
	var stretch := _stretch(uvs, vertices, indices)
	var sorted := stretch.duplicate()
	sorted.sort()
	var limit := STRETCH * sorted[sorted.size() / 2]
	for t in range(0, indices.size(), 3):
		if stretch[t / 3] > limit:
			continue
		var ia := indices[t]
		var ib := indices[t + 1]
		var ic := indices[t + 2]
		var code: int = codes[ia] if pattern["zones"] else 0
		var kind := roundi(pattern["kind"][code])
		var a := uvs[ia] * scale
		var b := uvs[ib] * scale
		var c := uvs[ic] * scale
		var area := (b - a).cross(c - a)
		if absf(area) < 1e-12:
			continue
		var low := a.min(b).min(c).floor()
		var high := a.max(b).max(c).ceil()
		for y in range(int(low.y), int(high.y) + 1):
			for x in range(int(low.x), int(high.x) + 1):
				var p := Vector2(x + 0.5, y + 0.5)
				var wa := (b - p).cross(c - p) / area
				var wb := (c - p).cross(a - p) / area
				var wc := 1.0 - wa - wb
				if wa < -1e-6 or wb < -1e-6 or wc < -1e-6:
					continue
				var pos := vertices[ia] * wa + vertices[ib] * wb + vertices[ic] * wc
				var i := posmod(y, height) * width + posmod(x, width)
				var r := Vector2(pos.x - axis.x, pos.z - axis.y).length()
				if reach[i] >= 0.0 and r <= reach[i] + MARGIN:
					continue
				if map != null:  # M61b2
					code = ZoneExport.zone_at(map, p / scale)
					kind = roundi(pattern["kind"][code])
				reach[i] = r
				tones[i] = MaterialPattern.tone(kind, pos, normals[ia] * wa + normals[ib] * wb + normals[ic] * wc,
					pattern["cell"][code], pattern["strength"][code]) if kind > 0 else 1.0
	return tones


## De cada triángulo, su lado más estirado: largo en UV / largo en metros.
static func _stretch(uvs: PackedVector2Array, vertices: PackedVector3Array, indices: PackedInt32Array) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	for t in range(0, indices.size(), 3):
		var most := 0.0
		for k in 3:
			var i := indices[t + k]
			var j := indices[t + (k + 1) % 3]
			most = maxf(most, uvs[i].distance_to(uvs[j]) / maxf(vertices[i].distance_to(vertices[j]), 1e-9))
		result.append(most)
	return result


## Alarga lo pintado PADDING píxeles sobre lo vacío (el valor del vecino), para que el filtrado no mezcle blanco.
static func _pad(tones: PackedFloat32Array, width: int) -> PackedFloat32Array:
	var front: Array[int] = []
	for i in tones.size():
		if tones[i] >= 0.0:
			front.append(i)
	for step in PADDING:
		var next: Array[int] = []
		for i in front:
			var x := i % width
			for j: int in [i - 1 if x > 0 else -1, i + 1 if x < width - 1 else -1, i - width, i + width]:
				if j >= 0 and j < tones.size() and tones[j] < 0.0:
					tones[j] = tones[i]
					next.append(j)
		front = next
	return tones


## La imagen (null si ningún píxel lleva dibujo).
static func _to_image(tones: PackedFloat32Array, width: int, height: int, base: Image) -> Image:
	var image: Image
	if base != null:
		image = base.duplicate() as Image
		if image.is_compressed():
			image.decompress()
		image.clear_mipmaps()
		image.convert(Image.FORMAT_RGBA8)
	else:
		image = Image.create_empty(width, height, false, Image.FORMAT_RGB8)
		image.fill(Color.WHITE)
	var data := image.get_data()
	var channels := 4 if base != null else 3
	var decode := PackedFloat32Array()
	for byte in 256:
		decode.append(Color(byte / 255.0, 0, 0).srgb_to_linear().r)
	var painted := false
	for i in tones.size():
		if tones[i] < 0.0 or tones[i] >= 1.0:
			continue
		painted = true
		for k in 3:
			var linear := decode[data[i * channels + k]] * tones[i]
			data[i * channels + k] = clampi(roundi(Color(linear, 0, 0).linear_to_srgb().r * 255.0), 0, 255)
	return Image.create_from_data(width, height, false, image.get_format(), data) if painted else null
