extends RefCounted
## M56b: zonas de color del dibujo. Cada píxel va a la zona cuya muestra se le parece más (RGB) y se pinta con su color.
## Trabaja en la copia de trabajo de ImageMask (la misma del contorno y de las UV).
## Uso: ZoneMap.suggest(imagen, contorno, 3)  # muestras "#RRGGBB" de los colores dominantes dentro del contorno
##      ZoneMap.paint(imagen, [{"muestra": "#FF0000", "color": "#00FF00"}, ...])  # Image opaca pintada por zonas

const ImageMask := preload("image_mask.gd")
const MAX_SAMPLES_SIDE := 256  # PROVISIONAL: como mucho 256 × 256 píxeles para buscar los colores
const MIN_GAP := 48  # PROVISIONAL: dos muestras se separan al menos esto en algún canal (0–255)

static var _cache_key := ""
static var _cache_masks: Array[Image] = []


## Colores dominantes de los píxeles opacos dentro del contorno, del más al menos abundante. Puede dar menos de `count`.
static func suggest(image: Image, contour: PackedVector2Array, count: int) -> PackedStringArray:
	var work := ImageMask._working_copy(image, PackedStringArray())
	var data := work.get_data()
	var width := work.get_width()
	var step := maxi(1, ceili(maxi(width, work.get_height()) / float(MAX_SAMPLES_SIDE)))
	var counts := PackedInt32Array()
	counts.resize(4096)
	var sums := PackedInt32Array()
	sums.resize(4096 * 3)
	for y in range(0, work.get_height(), step):
		var crossings := _crossings(contour, y + 0.5)
		for c in range(0, crossings.size() - 1, 2):
			for x in range(ceili(crossings[c] - 0.5), mini(ceili(crossings[c + 1] - 0.5), width), step):
				var at := (y * width + maxi(x, 0)) * 4
				if data[at + 3] < 128:
					continue
				var bucket := (data[at] >> 4) << 8 | (data[at + 1] >> 4) << 4 | data[at + 2] >> 4
				counts[bucket] += 1
				for channel in 3:
					sums[bucket * 3 + channel] += data[at + channel]
	return _pick(counts, sums, count)


## Imagen del tamaño de la copia de trabajo, opaca, con cada zona pintada de su color.
static func paint(image: Image, zones: Array) -> Image:
	var work := ImageMask._working_copy(image, PackedStringArray())
	var size := work.get_size()
	var samples := PackedStringArray()
	for zone: Dictionary in zones:
		samples.append(zone.muestra)
	var masks := _masks(work, samples)
	var result := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	result.fill(Color.html(zones[0].color))
	var solid := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	for z in range(1, zones.size()):
		solid.fill(Color.html(zones[z].color))
		result.blend_rect_mask(solid, masks[z], Rect2i(Vector2i.ZERO, size), Vector2i.ZERO)
	return result


## Una máscara (LA8) por zona. Se guarda la última: cambiar solo los colores no vuelve a clasificar.
static func _masks(work: Image, samples: PackedStringArray) -> Array[Image]:
	var data := work.get_data()
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	hashing.update(data)
	var key := "%s|%s|%s" % [work.get_size(), ",".join(samples), hashing.finish().hex_encode()]
	if key == _cache_key:
		return _cache_masks
	var keys := PackedInt32Array()
	for sample in samples:
		keys.append(Color.html(sample).to_rgba32() >> 8)
	var span := data.size() / 2  # bytes de una máscara LA8: todas seguidas en un solo arreglo
	var bytes := PackedByteArray()
	bytes.resize(span * samples.size())
	bytes.fill(0)
	var known := {}  # color del píxel → zona
	for i in data.size() / 4:
		var color := data[i * 4] << 16 | data[i * 4 + 1] << 8 | data[i * 4 + 2]
		var zone: int = known.get(color, -1)
		if zone < 0:
			zone = _nearest(color, keys)
			known[color] = zone
		bytes[zone * span + i * 2 + 1] = 255
	_cache_masks.clear()
	for z in samples.size():
		_cache_masks.append(Image.create_from_data(work.get_width(), work.get_height(), false, Image.FORMAT_LA8,
			bytes.slice(z * span, (z + 1) * span)))
	_cache_key = key
	return _cache_masks


## La primera zona con la muestra más cercana (distancia RGB al cuadrado).
static func _nearest(color: int, keys: PackedInt32Array) -> int:
	var best := 0
	var best_distance := 1 << 30
	for z in keys.size():
		var dr := (color >> 16 & 255) - (keys[z] >> 16 & 255)
		var dg := (color >> 8 & 255) - (keys[z] >> 8 & 255)
		var db := (color & 255) - (keys[z] & 255)
		var distance := dr * dr + dg * dg + db * db
		if distance < best_distance:
			best = z
			best_distance = distance
	return best


## Dónde corta la fila `y` al contorno, ordenado: entre cada par de cortes, la fila está dentro.
static func _crossings(contour: PackedVector2Array, y: float) -> PackedFloat32Array:
	var found := PackedFloat32Array()
	for i in contour.size():
		var a := contour[i]
		var b := contour[(i + 1) % contour.size()]
		if (a.y <= y) != (b.y <= y):
			found.append(a.x + (y - a.y) * (b.x - a.x) / (b.y - a.y))
	found.sort()
	return found


## Los cubos más poblados cuyo color medio se separa de los ya elegidos.
static func _pick(counts: PackedInt32Array, sums: PackedInt32Array, count: int) -> PackedStringArray:
	var order := []
	for bucket in counts.size():
		if counts[bucket] > 0:
			order.append(bucket)
	order.sort_custom(func(a: int, b: int) -> bool: return counts[a] > counts[b] or (counts[a] == counts[b] and a < b))
	var chosen: Array[Color] = []
	var result := PackedStringArray()
	for bucket: int in order:
		var mean := Color8(roundi(sums[bucket * 3] / float(counts[bucket])), roundi(sums[bucket * 3 + 1] / float(counts[bucket])),
			roundi(sums[bucket * 3 + 2] / float(counts[bucket])))
		if chosen.all(func(other: Color) -> bool: return _gap(mean, other) >= MIN_GAP):
			chosen.append(mean)
			result.append("#" + mean.to_html(false).to_upper())
			if result.size() == count:
				break
	return result


static func _gap(a: Color, b: Color) -> int:
	return maxi(maxi(absi(a.r8 - b.r8), absi(a.g8 - b.g8)), absi(a.b8 - b.b8))
