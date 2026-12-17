extends RefCounted
## M61c1 (ruta/pasos/M61c_pintar_zonas.md): las cuentas de pintar zonas en el mapa de zonas de una pieza (Image R8 en
## sus UV, id de zona por píxel, como lo lee PieceShader). Sin interfaz: solo arrays e Image.
## - from_vertices: el mapa de partida desde las zonas por vértice (la del primer vértice de cada triángulo, como
##   ZoneExport.split); lo de fuera de los triángulos se rellena PADDING píxeles con el vecino (el muestreo nearest
##   del borde no coge la zona 0).
## - uv_at: las UV de un punto de un triángulo (baricéntricas).
## - stamp: un círculo de la zona, borde duro (ids enteros). stroke: círculos cada medio radio de una UV a otra.
## Las UV fuera de 0–1 se recortan (el shader no repite el mapa).
## Uso:
##   var map := ZonePaint.from_vertices([arrays, …], Vector2i(1024, 1024))
##   ZonePaint.stroke(map, uv_antes, uv_ahora, 8.0, 12)

const ZoneExport := preload("zone_export.gd")
const PADDING := 2  # píxeles con los que se alarga lo pintado sobre lo vacío


## Mapa R8 del tamaño pedido con la zona por vértice (r + 2g + 4b) de cada triángulo; list: arrays de superficies con UV.
static func from_vertices(list: Array, size: Vector2i) -> Image:
	var ids := PackedByteArray()
	ids.resize(size.x * size.y)
	var filled := PackedByteArray()
	filled.resize(ids.size())
	var scale := Vector2(size)
	for arrays: Array in list:
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var codes := ZoneExport.codes(arrays)
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		if indices.is_empty():
			indices = PackedInt32Array(range(uvs.size()))
		for t in range(0, indices.size(), 3):
			_fill_triangle(ids, filled, size, uvs[indices[t]] * scale, uvs[indices[t + 1]] * scale,
				uvs[indices[t + 2]] * scale, codes[indices[t]])
	_pad(ids, filled, size.x)
	return Image.create_from_data(size.x, size.y, false, Image.FORMAT_R8, ids)


static func _fill_triangle(ids: PackedByteArray, filled: PackedByteArray, size: Vector2i, a: Vector2, b: Vector2,
		c: Vector2, code: int) -> void:
	var area := (b - a).cross(c - a)
	if absf(area) < 1e-12:
		return
	var low := a.min(b).min(c).floor().max(Vector2.ZERO)
	var high := a.max(b).max(c).ceil().min(Vector2(size) - Vector2.ONE)
	for y in range(int(low.y), int(high.y) + 1):
		for x in range(int(low.x), int(high.x) + 1):
			var p := Vector2(x + 0.5, y + 0.5)
			var wa := (b - p).cross(c - p) / area
			var wb := (c - p).cross(a - p) / area
			if wa < -1e-6 or wb < -1e-6 or 1.0 - wa - wb < -1e-6:
				continue
			ids[y * size.x + x] = code
			filled[y * size.x + x] = 1


## Alarga lo pintado PADDING píxeles sobre lo vacío (el valor del vecino), como PatternBake._pad.
static func _pad(ids: PackedByteArray, filled: PackedByteArray, width: int) -> void:
	var front: Array[int] = []
	for i in filled.size():
		if filled[i] == 1:
			front.append(i)
	for step in PADDING:
		var next: Array[int] = []
		for i in front:
			var x := i % width
			for j: int in [i - 1 if x > 0 else -1, i + 1 if x < width - 1 else -1, i - width, i + width]:
				if j >= 0 and j < filled.size() and filled[j] == 0:
					ids[j] = ids[i]
					filled[j] = 1
					next.append(j)
		front = next


## UV del punto p del triángulo a, b, c (con sus UV ua, ub, uc), por sus coordenadas baricéntricas.
static func uv_at(a: Vector3, b: Vector3, c: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, p: Vector3) -> Vector2:
	var normal := (b - a).cross(c - a)
	var twice := normal.length_squared()
	if twice < 1e-20:
		return ua
	var wa := (b - p).cross(c - p).dot(normal) / twice
	var wb := (c - p).cross(a - p).dot(normal) / twice
	return ua * wa + ub * wb + uc * (1.0 - wa - wb)


## Pone la zona code en los píxeles cuyo centro está a radius píxeles o menos de uv (en el espacio del mapa).
static func stamp(map: Image, uv: Vector2, radius: float, code: int) -> void:
	var size := Vector2(map.get_width(), map.get_height())
	var center := uv * size
	var y0 := maxi(int(floor(center.y - radius)), 0)
	var y1 := mini(int(ceil(center.y + radius)), map.get_height() - 1)
	var color := Color8(code, 0, 0)
	for y in range(y0, y1 + 1):
		var dy := y + 0.5 - center.y
		var half := radius * radius - dy * dy
		if half < 0.0:
			continue
		var reach := sqrt(half)
		var x0 := maxi(int(ceil(center.x - reach - 0.5)), 0)
		var x1 := mini(int(floor(center.x + reach - 0.5)), map.get_width() - 1)
		if x1 >= x0:
			map.fill_rect(Rect2i(x0, y, x1 - x0 + 1, 1), color)


## Círculos de from a to, cada medio radio (los dos extremos incluidos).
static func stroke(map: Image, from: Vector2, to: Vector2, radius: float, code: int) -> void:
	var size := Vector2(map.get_width(), map.get_height())
	var steps := maxi(ceili(((to - from) * size).length() / maxf(radius * 0.5, 0.5)), 1)
	for k in steps + 1:
		stamp(map, from.lerp(to, float(k) / steps), radius, code)
