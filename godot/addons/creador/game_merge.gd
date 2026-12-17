class_name GameMerge
extends RefCounted
## M40 (ficha `ruta/pasos/M40_exportar_optimizado.md`): junta el personaje exportado en una malla, un material y una
## textura (atlas), para gastar menos en un juego. Lo usa GlbExporter.finish con job["game"]:
##   GameMerge.apply(character)   # tras GlbExporter.finish, antes de write
## - Entran todas las mallas del esqueleto; las piezas rígidas ya van pesadas al 100 % a su hueso (AB.11).
## - Una piel con un bind por hueso usado; formas de todas las partes (cero donde una parte no la tiene).
## - Atlas: una baldosa por imagen distinta (recortada a sus UV, con el color del material dentro, en lineal) y una de
##   FLAT px por color liso; las transparentes, con recorte (MASK) y las de dos caras, con los triángulos duplicados.
## - M40b1 (ficha `ruta/pasos/M40b_optimizado_completo.md`): metal y rugosidad en un atlas ORM (G rugosidad, B metal)
##   y la emisión en otro, con las mismas baldosas; cada uno solo si hace falta (algo no mate, algo que emite).
## - M40b2: la máscara del ojo del cuerpo (UV2.x, AC.3c) pasa a la malla junta (0 en las demás partes): el contorno no
##   entra en los ojos.
## - Se pierden el resto de UV2, el borde suave de las líneas (recorte) y el alfa del color por vértice de las opacas.

const MeshBaker := preload("mesh_baker.gd")
const ATLAS_SIZE := 2048
const PAD := 4  # píxeles de borde copiado alrededor de cada baldosa, para que el filtrado no mezcle vecinas
const FLAT := 4  # lado de la baldosa de un color liso
const SHRINK := 0.97  # paso de la escala de las baldosas con textura mientras no quepan
const MIN_SCALE := 0.05
const ALPHA_CUT := 0.5  # recorte de las partes transparentes (líneas del ojo)
const MAX_REPEAT := 4  # repeticiones máximas de una textura en su baldosa (más allá, las UV se recortan)


## Junta las mallas del esqueleto en una (la primera, con su nombre). false si no se pudo (el personaje no cambia).
static func apply(character: Node3D) -> bool:
	var skeleton := character.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var parts: Array = skeleton.get_children().filter(func(n: Node) -> bool: return n is MeshInstance3D and n.mesh != null)
	if parts.is_empty():
		return false
	var surfaces := _surfaces(parts, skeleton)
	if surfaces.any(func(s: Dictionary) -> bool: return (s["arrays"][Mesh.ARRAY_BONES] as PackedInt32Array).size() != 4 * (s["arrays"][Mesh.ARRAY_VERTEX] as PackedVector3Array).size()):
		push_error("GameMerge: una malla sin 4 huesos por vértice")
		return false
	var tiles := _tiles(surfaces)
	var atlas := _atlas(tiles)
	if atlas == null:
		push_error("GameMerge: las baldosas no caben en el atlas")
		return false
	var merged := _merge(surfaces, tiles)
	var out := MeshInstance3D.new()
	out.mesh = MeshBaker.with_morphs(merged["arrays"], merged["morphs"])
	out.mesh.surface_set_material(0, _material(atlas, tiles.any(func(t: Dictionary) -> bool: return t["transparent"]),
		_maps(tiles)))
	out.skin = merged["skin"]
	var name: StringName = parts[0].name
	for part: Node in parts:
		part.free()
	out.name = name
	skeleton.add_child(out)
	skeleton.move_child(out, 0)
	out.skeleton = NodePath("..")
	return true


## Cada superficie: arrays, desplazamientos de sus formas por nombre, material y huesos (índice de bind → hueso).
static func _surfaces(parts: Array, skeleton: Skeleton3D) -> Array:
	var out := []
	for part: MeshInstance3D in parts:
		var bones := PackedInt32Array()
		for i in part.skin.get_bind_count():
			var bone := part.skin.get_bind_bone(i)
			bones.append(bone if bone >= 0 else skeleton.find_bone(part.skin.get_bind_name(i)))
		for s in part.mesh.get_surface_count():
			var arrays := part.mesh.surface_get_arrays(s)
			var shapes := part.mesh.surface_get_blend_shape_arrays(s)
			var deltas := {}
			for k in shapes.size():  # absolutas (como las deja MeshBaker.with_morphs): se guarda forma − base
				var moved: PackedVector3Array = shapes[k][Mesh.ARRAY_VERTEX]
				var base: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				for v in moved.size():
					moved[v] -= base[v]
				deltas[String(part.mesh.get_blend_shape_name(k))] = moved
			var material := part.mesh.surface_get_material(s) as BaseMaterial3D
			out.append({"arrays": arrays, "deltas": deltas, "material": material, "bones": bones, "eye_mask": part == parts[0],
				"poses": range(part.skin.get_bind_count()).map(func(i: int) -> Transform3D: return part.skin.get_bind_pose(i)),
				"two_sided": material != null and material.cull_mode == BaseMaterial3D.CULL_DISABLED})
	return out


## Las baldosas: {image (null = liso), color, transparent, lo, hi (UV que cubre)}; cada superficie apunta a la suya.
static func _tiles(surfaces: Array) -> Array:
	var tiles := []
	for surface: Dictionary in surfaces:
		var material: BaseMaterial3D = surface["material"]
		var color := material.albedo_color if material != null else Color.WHITE
		var transparent := material != null and material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
		var uv: Variant = surface["arrays"][Mesh.ARRAY_TEX_UV]
		var image: Image = null
		if material != null and material.albedo_texture != null and uv != null:
			image = material.albedo_texture.get_image()
			if image.is_compressed():
				image.decompress()
		var pbr := _pbr(material)
		var found := -1
		for t in tiles.size():
			if tiles[t]["color"] == color and tiles[t]["transparent"] == transparent and _same(tiles[t]["image"], image) \
					and _same_pbr(tiles[t]["pbr"], pbr):
				found = t
				break
		if found < 0:
			found = tiles.size()
			tiles.append({"image": image, "color": color, "transparent": transparent, "lo": Vector2.INF, "hi": -Vector2.INF,
				"pbr": pbr})
		if image != null:
			for u: Vector2 in uv:
				tiles[found]["lo"] = (tiles[found]["lo"] as Vector2).min(u)
				tiles[found]["hi"] = (tiles[found]["hi"] as Vector2).max(u)
		surface["tile"] = found
	for tile: Dictionary in tiles:
		if tile["image"] != null:
			_crop(tile)
	return tiles


static func _same(a: Image, b: Image) -> bool:
	if a == null or b == null:
		return a == b
	return a.get_size() == b.get_size() and a.get_format() == b.get_format() and a.get_data() == b.get_data()


## M40b1: lo que el material escribe en glTF: metal y rugosidad (× la textura ORM, «orm») y la emisión (lineal, ya con
## su fuerza; × la textura de emisión, «glow_image»). Godot pasa `emission` de lineal a sRGB al escribir (zone_export.gd).
static func _pbr(material: BaseMaterial3D) -> Dictionary:
	var pbr := {"metal": 0.0, "rough": 1.0, "orm": null, "glow": Color.BLACK, "glow_image": null}
	if material == null:
		return pbr
	pbr["metal"] = material.metallic
	pbr["rough"] = material.roughness
	pbr["orm"] = _plain(material.metallic_texture if material.metallic_texture != null else material.roughness_texture)
	if material.emission_enabled:
		pbr["glow"] = Color(material.emission.linear_to_srgb() * material.emission_energy_multiplier, 1.0)
		pbr["glow_image"] = _plain(material.emission_texture)
	return pbr


static func _same_pbr(a: Dictionary, b: Dictionary) -> bool:
	return a["metal"] == b["metal"] and a["rough"] == b["rough"] and a["glow"] == b["glow"] \
		and _same(a["orm"], b["orm"]) and _same(a["glow_image"], b["glow_image"])


## La imagen de una textura, sin comprimir y en RGBA8 (null sin textura).
static func _plain(texture: Texture2D) -> Image:
	if texture == null:
		return null
	var image := texture.get_image().duplicate() as Image
	if image.is_compressed():
		image.decompress()
	image.clear_mipmaps()
	image.convert(Image.FORMAT_RGBA8)
	return image


## La parte de la imagen que usan sus UV (repetida si salen de 0–1, como la vista), en RGBA8: tile["crop"], y las UV
## exactas que cubre: tile["lo"], tile["hi"]. Las opacas, con alfa 1.
static func _crop(tile: Dictionary) -> void:
	var source: Image = tile["image"]
	if not tile["transparent"]:
		source.convert(Image.FORMAT_RGB8)
	source.convert(Image.FORMAT_RGBA8)
	var size := source.get_size()
	var base := (tile["lo"] as Vector2).floor()
	var from := Vector2i(((tile["lo"] - base) * Vector2(size)).floor())
	var to := Vector2i(((tile["hi"] - base) * Vector2(size)).ceil()).max(from + Vector2i.ONE).min(from + size * MAX_REPEAT)
	tile["crop"] = _cut(source, from, to)
	tile["from"] = from  # M40b1: el mismo recorte para las texturas ORM y de emisión
	tile["to"] = to
	tile["lo"] = base + Vector2(from) / Vector2(size)
	tile["hi"] = base + Vector2(to) / Vector2(size)


## Los píxeles de from a to de la imagen repetida (RGBA8).
static func _cut(source: Image, from: Vector2i, to: Vector2i) -> Image:
	var size := source.get_size()
	var crop := Image.create_empty(to.x - from.x, to.y - from.y, false, Image.FORMAT_RGBA8)
	for y in range(from.y / size.y, ceili(float(to.y) / size.y)):
		for x in range(from.x / size.x, ceili(float(to.x) / size.x)):
			crop.blit_rect(source, Rect2i(Vector2i.ZERO, size), Vector2i(x, y) * size - from)
	return crop


## El atlas (null si no cabe): cada baldosa en tile["spot"] con tamaño tile["size"]. Las de textura, con la misma
## escala, la mayor que quepa.
static func _atlas(tiles: Array) -> Image:
	var scale := 1.0
	var spots := []
	while scale >= MIN_SCALE:
		for tile: Dictionary in tiles:
			tile["size"] = Vector2i(FLAT, FLAT) if tile["image"] == null else \
				Vector2i((Vector2((tile["crop"] as Image).get_size()) * scale).round()).max(Vector2i.ONE)
		spots = _pack(tiles.map(func(t: Dictionary) -> Vector2i: return t["size"]))
		if not spots.is_empty():
			break
		scale *= SHRINK
	if spots.is_empty():
		return null
	var atlas := Image.create_empty(ATLAS_SIZE, ATLAS_SIZE, false, Image.FORMAT_RGBA8)
	for t in tiles.size():
		var tile: Dictionary = tiles[t]
		tile["spot"] = spots[t]
		var image := _tile_image(tile)
		atlas.blit_rect(image, Rect2i(Vector2i.ZERO, tile["size"]), spots[t])
		_bleed(atlas, Rect2i(spots[t], tile["size"]))
	return atlas


static func _tile_image(tile: Dictionary) -> Image:
	var size: Vector2i = tile["size"]
	var color: Color = tile["color"]
	if tile["image"] == null:
		var flat := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
		flat.fill(color if tile["transparent"] else Color(color, 1.0))
		return flat
	var image: Image = (tile["crop"] as Image).duplicate()
	if image.get_size() != size:
		image.resize(size.x, size.y, Image.INTERPOLATE_CUBIC)
	if color != Color.WHITE:
		tint(image, color if tile["transparent"] else Color(color, 1.0))
	return image


## M40b1: {"orm": atlas ORM o null (todo mate), "emission": atlas de emisión o null (nada emite), "glow": la emisión
## más fuerte (va en el material)}. Las baldosas, en el sitio y con el tamaño de las del color (tras _atlas).
static func _maps(tiles: Array) -> Dictionary:
	var matte := tiles.all(func(t: Dictionary) -> bool:
		return t["pbr"]["metal"] == 0.0 and t["pbr"]["rough"] == 1.0 and t["pbr"]["orm"] == null)
	var glow := 0.0
	for tile: Dictionary in tiles:
		var color: Color = tile["pbr"]["glow"]
		glow = maxf(glow, maxf(color.r, maxf(color.g, color.b)))
	return {"glow": glow, "orm": null if matte else _paint(tiles, Color(1.0, 1.0, 0.0), _orm_tile),
		"emission": null if glow <= 0.0 else _paint(tiles, Color.BLACK, _glow_tile.bind(glow))}


## Un atlas RGB con la imagen que da make(tile) en el sitio de cada baldosa (con su borde copiado).
static func _paint(tiles: Array, fill: Color, make: Callable) -> Image:
	var atlas := Image.create_empty(ATLAS_SIZE, ATLAS_SIZE, false, Image.FORMAT_RGBA8)
	atlas.fill(fill)
	for tile: Dictionary in tiles:
		var image: Image = make.call(tile)
		atlas.blit_rect(image, Rect2i(Vector2i.ZERO, tile["size"]), tile["spot"])
		_bleed(atlas, Rect2i(tile["spot"], tile["size"]))
	atlas.convert(Image.FORMAT_RGB8)
	return atlas


## La baldosa ORM: R 1, G rugosidad, B metal (× su textura, en lineal).
static func _orm_tile(tile: Dictionary) -> Image:
	var pbr: Dictionary = tile["pbr"]
	var factor := Color(1.0, pbr["rough"], pbr["metal"])
	var image := _like(tile, pbr["orm"])
	if image == null:
		return _flat(tile["size"], factor)
	if factor != Color.WHITE:
		for y in image.get_height():
			for x in image.get_width():
				image.set_pixel(x, y, Color(image.get_pixel(x, y) * factor, 1.0))
	return image


## La baldosa de emisión: su emisión / la más fuerte (en lineal; en la imagen, sRGB), × su textura.
static func _glow_tile(tile: Dictionary, glow: float) -> Image:
	var color := Color(((tile["pbr"]["glow"] as Color) / glow).linear_to_srgb(), 1.0)
	var image := _like(tile, tile["pbr"]["glow_image"])
	if image == null:
		return _flat(tile["size"], color)
	if color != Color.WHITE:
		tint(image, color)
	return image


## Una textura de la baldosa (ORM o emisión) recortada y escalada como su color; null sin ella o si la baldosa es lisa
## (no pasa: el cuerpo y los mapas de zonas llevan textura de color con las mismas UV).
static func _like(tile: Dictionary, source: Image) -> Image:
	if source == null or tile["image"] == null:
		return null
	var copy := source.duplicate() as Image
	var size: Vector2i = (tile["image"] as Image).get_size()
	if copy.get_size() != size:
		copy.resize(size.x, size.y, Image.INTERPOLATE_BILINEAR)
	var image := _cut(copy, tile["from"], tile["to"])
	if image.get_size() != tile["size"]:
		image.resize(tile["size"].x, tile["size"].y, Image.INTERPOLATE_CUBIC)
	return image


static func _flat(size: Vector2i, color: Color) -> Image:
	var image := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	image.fill(color)
	return image


## El color del material por la textura, en lineal (como glTF y Godot); el alfa, multiplicado.
static func tint(image: Image, color: Color) -> void:
	var linear := color.srgb_to_linear()
	for y in image.get_height():
		for x in image.get_width():
			var pixel := image.get_pixel(x, y)
			var mixed := (pixel.srgb_to_linear() * linear).linear_to_srgb()
			image.set_pixel(x, y, Color(mixed, pixel.a * color.a))


## Copia los bordes de la baldosa PAD píxeles hacia fuera (primero filas y luego columnas, que cubren las esquinas).
static func _bleed(atlas: Image, rect: Rect2i) -> void:
	var top := atlas.get_region(Rect2i(rect.position, Vector2i(rect.size.x, 1)))
	var bottom := atlas.get_region(Rect2i(rect.position.x, rect.end.y - 1, rect.size.x, 1))
	for k in range(1, PAD + 1):
		atlas.blit_rect(top, Rect2i(0, 0, rect.size.x, 1), Vector2i(rect.position.x, rect.position.y - k))
		atlas.blit_rect(bottom, Rect2i(0, 0, rect.size.x, 1), Vector2i(rect.position.x, rect.end.y - 1 + k))
	var tall := Rect2i(0, 0, 1, rect.size.y + 2 * PAD)
	var left := atlas.get_region(Rect2i(rect.position.x, rect.position.y - PAD, 1, tall.size.y))
	var right := atlas.get_region(Rect2i(rect.end.x - 1, rect.position.y - PAD, 1, tall.size.y))
	for k in range(1, PAD + 1):
		atlas.blit_rect(left, tall, Vector2i(rect.position.x - k, rect.position.y - PAD))
		atlas.blit_rect(right, tall, Vector2i(rect.end.x - 1 + k, rect.position.y - PAD))


## Empaquetado en guillotina (las más altas primero, en el hueco libre más pequeño que valga): la esquina de cada
## baldosa (sin el borde), o [] si no caben.
static func _pack(sizes: Array) -> Array:
	var order := range(sizes.size())
	order.sort_custom(func(a: int, b: int) -> bool:
		return sizes[a].y > sizes[b].y or (sizes[a].y == sizes[b].y and sizes[a].x > sizes[b].x))
	var free: Array[Rect2i] = [Rect2i(0, 0, ATLAS_SIZE, ATLAS_SIZE)]
	var spots := []
	spots.resize(sizes.size())
	for i: int in order:
		var need: Vector2i = sizes[i] + Vector2i(2 * PAD, 2 * PAD)
		var best := -1
		for f in free.size():
			if free[f].size.x >= need.x and free[f].size.y >= need.y and (best < 0 or free[f].get_area() < free[best].get_area()):
				best = f
		if best < 0:
			return []
		var room := free[best]
		free.remove_at(best)
		spots[i] = room.position + Vector2i(PAD, PAD)
		free.append(Rect2i(room.position.x + need.x, room.position.y, room.size.x - need.x, need.y))
		free.append(Rect2i(room.position.x, room.position.y + need.y, room.size.x, room.size.y - need.y))
	return spots


## Los arrays juntos, las formas por nombre (cero donde la parte no la tiene) y la piel (un bind por hueso usado).
static func _merge(surfaces: Array, tiles: Array) -> Dictionary:
	var names := []
	for surface: Dictionary in surfaces:
		for name: String in surface["deltas"]:
			if not names.has(name):
				names.append(name)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var keys := [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_COLOR, Mesh.ARRAY_BONES,
		Mesh.ARRAY_WEIGHTS, Mesh.ARRAY_INDEX, Mesh.ARRAY_TEX_UV2]
	var empty := [PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedColorArray(), PackedInt32Array(),
		PackedFloat32Array(), PackedInt32Array(), PackedVector2Array()]
	for k in keys.size():
		arrays[keys[k]] = empty[k]
	var morphs := {}
	for name: String in names:
		morphs[name] = PackedVector3Array()
	var skin := Skin.new()
	var binds := {}  # hueso → bind de la piel junta
	for surface: Dictionary in surfaces:
		for flipped: bool in ([false, true] if surface["two_sided"] else [false]):
			var part := _part(surface, tiles[surface["tile"]], flipped, (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(),
				skin, binds)
			for key: int in keys:  # concatenar fuera del diccionario: un Packed*Array leído de él es una copia
				var joined = arrays[key]
				joined.append_array(part[key])
				arrays[key] = joined
			for name: String in names:
				var moved: PackedVector3Array = morphs[name]
				if surface["deltas"].has(name):
					moved.append_array(surface["deltas"][name])
				else:
					var zeros := PackedVector3Array()
					zeros.resize(part[Mesh.ARRAY_VERTEX].size())
					moved.append_array(zeros)
				morphs[name] = moved
	return {"arrays": arrays, "morphs": morphs, "skin": skin}


## Los arrays de una superficie ya en la malla junta (first: su primer vértice; flipped: del revés, con las normales y
## el orden de los triángulos invertidos). Añade a la piel los huesos que falten.
static func _part(surface: Dictionary, tile: Dictionary, flipped: bool, first: int, skin: Skin, binds: Dictionary) -> Array:
	var arrays: Array = surface["arrays"]
	var count := (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var part := []
	part.resize(Mesh.ARRAY_MAX)
	part[Mesh.ARRAY_VERTEX] = arrays[Mesh.ARRAY_VERTEX]
	var normals := PackedVector3Array(arrays[Mesh.ARRAY_NORMAL])
	if flipped:
		for v in count:
			normals[v] = -normals[v]
	part[Mesh.ARRAY_NORMAL] = normals
	part[Mesh.ARRAY_TEX_UV] = _uvs(arrays[Mesh.ARRAY_TEX_UV], count, tile)
	part[Mesh.ARRAY_TEX_UV2] = _eye_mask(arrays[Mesh.ARRAY_TEX_UV2] if surface["eye_mask"] else null, count)
	var source: Variant = arrays[Mesh.ARRAY_COLOR]
	var colors := PackedColorArray()
	colors.resize(count)
	for v in count:
		var c: Color = source[v] if source != null else Color.WHITE
		colors[v] = c if tile["transparent"] else Color(c, 1.0)
	part[Mesh.ARRAY_COLOR] = colors
	var local := PackedInt32Array()  # bind de la parte → bind de la piel junta
	var bones: PackedInt32Array = surface["bones"]
	for i in bones.size():
		if not binds.has(bones[i]):
			binds[bones[i]] = skin.get_bind_count()
			skin.add_bind(bones[i], surface["poses"][i])
		local.append(binds[bones[i]])
	var mapped := PackedInt32Array(arrays[Mesh.ARRAY_BONES])
	for k in mapped.size():
		mapped[k] = local[mapped[k]] if mapped[k] >= 0 and mapped[k] < local.size() else 0
	part[Mesh.ARRAY_BONES] = mapped
	part[Mesh.ARRAY_WEIGHTS] = arrays[Mesh.ARRAY_WEIGHTS]
	var indices := PackedInt32Array(arrays[Mesh.ARRAY_INDEX])
	for t in range(0, indices.size(), 3):
		var second := indices[t + 1]
		indices[t] += first
		indices[t + 1] = first + (indices[t + 2] if flipped else second)
		indices[t + 2] = first + (second if flipped else indices[t + 2])
	part[Mesh.ARRAY_INDEX] = indices
	return part


## M40b2: UV2 con solo la máscara del ojo en x (la del cuerpo; ceros en las demás partes).
static func _eye_mask(uv2: Variant, count: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(count)
	if uv2 != null and (uv2 as PackedVector2Array).size() == count:
		for v in count:
			out[v] = Vector2(uv2[v].x, 0.0)
	return out


## Las UV en el atlas: dentro de la baldosa (textura) o en su centro (color liso o sin UV).
static func _uvs(uv: Variant, count: int, tile: Dictionary) -> PackedVector2Array:
	var spot := Vector2(tile["spot"])
	var size := Vector2(tile["size"])
	var out := PackedVector2Array()
	out.resize(count)
	if tile["image"] == null:
		out.fill((spot + size * 0.5) / ATLAS_SIZE)
		return out
	var lo: Vector2 = tile["lo"]
	var span: Vector2 = tile["hi"] - lo
	for v in count:
		var t: Vector2 = ((uv[v] - lo) / span).clamp(Vector2.ZERO, Vector2.ONE)
		out[v] = (spot + t * size) / ATLAS_SIZE
	return out


## El material único; con los atlas de M40b1 (maps), como el del cuerpo en M26: metal 1 × el azul y rugosidad 1 × el
## verde del ORM (Godot lo escribe como metallicRoughnessTexture) y emisión blanca × el atlas × la más fuerte.
static func _material(atlas: Image, transparent: bool, maps: Dictionary) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.resource_name = "personaje"
	material.metallic = 0.0
	material.roughness = 1.0
	material.albedo_texture = ImageTexture.create_from_image(atlas)
	if maps["orm"] != null:
		var orm := ImageTexture.create_from_image(maps["orm"])
		material.metallic = 1.0
		material.metallic_texture = orm
		material.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
		material.roughness_texture = orm
		material.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	if maps["emission"] != null:
		material.emission_enabled = true
		material.emission = Color.WHITE
		material.emission_energy_multiplier = maps["glow"]
		material.emission_texture = ImageTexture.create_from_image(maps["emission"])
	if transparent:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		material.alpha_scissor_threshold = ALPHA_CUT
	return material
