class_name FacePaint
extends RefCounted
## Paso M24a (ruta/pasos/M24a_pintura_facial.md): pintura facial generada por código. Cada diseño es una lista corta de
## trazos con grosor que cambia (de r0 a r1: punta afilada, como el pincel), en unidades de la cara: origen entre los
## ojos, una unidad = media distancia entre ojos, x hacia la izquierda del personaje, y hacia la barbilla (ojo en (1, 0),
## boca en (0, 2,1)). Se definen del lado izquierdo; el lado (paint_side) decide si van también en espejo.
## toon_soft.gdshader (paint_cover) y paint() (el .glb) usan la misma fórmula; probar_pintura_cara.gd lo vigila.
##
## Uso:
##   FacePaint.NAMES[d]                                   # nombre del diseño d (0: «Ninguno»)
##   material.set_shader_parameter("paint_strokes", FacePaint.strokes(d, variante))  # lo hace BodyMaterial.set_skin
##   FacePaint.frame_of(maquillaje_png_textura)           # Vector4 paint_frame (lo hace BodyMaterial.set_skin_maps)
##   FacePaint.paint(rgb8_bytes, tamaño, zonas_rgba8, params)  # SkinPaint, para el .glb

const NAMES := ["Ninguno", "Rayas de guerra", "Bigotes", "Zorro", "Lágrima", "Punto en la frente", "Rombos de arlequín",
	"Estrella", "Corazón", "Antifaz", "Tribal", "Puntos", "Mejillas de payaso"]
const SIDES := ["Los dos", "Izquierdo", "Derecho"]  # paint_side
const MAX_STROKES := 16  # = paint_strokes[32] de toon_soft (dos vec4 por trazo)
const EDGE := [0.03, 0.3]  # borde con difuminado 0 y 1, en unidades de la cara (= toon_soft)
const EYE_KEEP := Vector2(0.55, 0.25)  # abertura del ojo que no se pinta (= toon_soft), con transición hasta 1,2 ×
const REACH := Rect2(-3.6, -3.4, 7.2, 8.2)  # hasta dónde puede llegar un diseño (= toon_soft)
const JITTER := [0.12, 10.0, 0.15, 0.04]  # variante: movimiento, giro (grados), escala ±, y movimiento de cada punta

const FRAME_STEP := 4  # el marco mira 1 de cada 4×4 píxeles de maquillaje.png (va al arrancar)
static var _frames := {}  # id de la textura → paint_frame


## Trazos del diseño, como los recibe toon_soft: [a.x, a.y, b.x, b.y], [r0, r1, 0, 0] por trazo; MAX_STROKES trazos (los
## que sobran, a 0). Variante 0: el diseño tal cual; 1 a 9: el mismo, un poco girado, escalado y movido (semilla fija).
static func strokes(design: int, variant: int) -> PackedVector4Array:
	var list := _design(design)
	if variant > 0 and not list.is_empty():
		list = _vary(list, design, variant)
	var packed := PackedVector4Array()
	packed.resize(2 * MAX_STROKES)
	for i in mini(list.size(), MAX_STROKES):
		var s: Array = list[i]
		packed[2 * i] = Vector4(s[0], s[1], s[2], s[3])
		packed[2 * i + 1] = Vector4(s[4], s[5], 0.0, 0.0)
	return packed


## [[a.x, a.y, b.x, b.y, r0, r1], …] del lado izquierdo. Puntos de la cara: frente (0, −1,6), sien (2,4, −0,5),
## pómulo (1,5, 0,9), nariz (0, 1,2), boca (0, 2,1), barbilla (0, 3,4).
static func _design(design: int) -> Array:
	match design:
		1:  # Rayas de guerra: gruesas junto a la nariz, con punta hacia la oreja
			return [[1.0, 0.72, 2.35, 0.5, 0.13, 0.02], [1.05, 1.05, 2.4, 0.86, 0.13, 0.02],
				[1.15, 1.38, 2.35, 1.22, 0.12, 0.02]]
		2:  # Bigotes: tres finos en abanico
			return [[1.15, 1.05, 2.3, 0.8, 0.055, 0.012], [1.2, 1.25, 2.4, 1.25, 0.055, 0.012],
				[1.15, 1.45, 2.3, 1.7, 0.055, 0.012]]
		3:  # Zorro (kitsune): rabillo hacia la sien, línea bajo el ojo, marca en el pómulo y dos puntos en la frente
			return [[1.5, -0.02, 2.35, -0.62, 0.075, 0.0], [0.95, 0.42, 1.75, 0.3, 0.06, 0.0],
				[1.6, 0.9, 2.3, 0.7, 0.09, 0.0], [0.3, -1.75, 0.3, -1.75, 0.12, 0.12]]
		4:  # Lágrima: punta arriba, redonda abajo
			return [[1.0, 0.42, 1.0, 0.85, 0.0, 0.13]]
		5:  # Punto en la frente
			return [[0.0, -1.6, 0.0, -1.6, 0.16, 0.16]]
		6:  # Rombos de arlequín: cruzan el ojo de arriba abajo (la abertura queda limpia)
			return [[1.0, -1.45, 1.0, -0.05, 0.0, 0.42], [1.0, -0.05, 1.0, 1.4, 0.42, 0.0]]
		7:  # Estrella de cinco puntas en el pómulo
			return _star(Vector2(1.55, 0.95), 0.36, 0.11)
		8:  # Corazón en el pómulo: dos lóbulos que bajan a la punta
			return [[1.44, 0.85, 1.55, 1.15, 0.12, 0.0], [1.66, 0.85, 1.55, 1.15, 0.12, 0.0]]
		9:  # Antifaz: banda por los ojos y el puente de la nariz
			return [[0.0, -0.1, 1.0, -0.15, 0.36, 0.42], [1.0, -0.15, 2.3, -0.45, 0.42, 0.12]]
		10:  # Tribal sencillo: uve en la frente, raya en la mejilla y dos en la barbilla
			return [[0.0, -1.15, 0.95, -1.75, 0.1, 0.02], [1.7, 0.6, 1.7, 1.3, 0.08, 0.02],
				[0.22, 2.75, 0.22, 3.45, 0.075, 0.02]]
		11:  # Puntos en arco bajo el ojo, cada vez más pequeños
			return [[0.75, 0.55, 0.75, 0.55, 0.075, 0.075], [1.15, 0.62, 1.15, 0.62, 0.07, 0.07],
				[1.55, 0.55, 1.55, 0.55, 0.065, 0.065], [1.9, 0.38, 1.9, 0.38, 0.055, 0.055]]
		12:  # Mejillas de payaso: un círculo en cada pómulo
			return [[1.55, 1.0, 1.55, 1.0, 0.4, 0.4]]
	return []


## Cinco trazos del centro a las puntas (la de arriba, hacia la frente).
static func _star(center: Vector2, reach: float, radius: float) -> Array:
	var list := []
	for k in 5:
		var tip := center + reach * Vector2.from_angle(-PI / 2.0 + k * TAU / 5.0)
		list.append([center.x, center.y, tip.x, tip.y, radius, 0.0])
	return list


## Variante: todo el diseño girado, escalado y movido alrededor de su centro, y cada punta un poco; lo que está en el
## eje (x = 0) se queda en él, para que el espejo no lo parta.
static func _vary(list: Array, design: int, variant: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = design * 1000 + variant
	var middle := Vector2.ZERO
	for s: Array in list:
		middle += Vector2(s[0] + s[2], s[1] + s[3]) / 2.0
	middle /= list.size()
	var shift := Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * JITTER[0]
	var turn := deg_to_rad(rng.randf_range(-1, 1) * JITTER[1])
	var scale := 1.0 + rng.randf_range(-1, 1) * JITTER[2]
	var varied := []
	for s: Array in list:
		var ends := []
		for e in 2:
			var point := Vector2(s[2 * e], s[2 * e + 1])
			var moved := middle + shift + ((point - middle) * scale).rotated(turn)
			moved += Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * JITTER[3]
			ends.append(Vector2(0.0, moved.y) if point.x == 0.0 else moved)
		varied.append([ends[0].x, ends[0].y, ends[1].x, ends[1].y, s[4] * scale, s[5] * scale])
	return varied


## El entero más cercano, como floor(x + 0,5) en toon_soft (diseño, variante y lado pueden llegar con decimales).
static func whole(value: float) -> int:
	return floori(value + 0.5)


## paint_frame de un maquillaje.png (en caché por textura); Vector4.ZERO sin textura.
static func frame_of(makeup: Texture2D) -> Vector4:
	if makeup == null:
		return Vector4.ZERO
	if not _frames.has(makeup.get_instance_id()):
		_frames[makeup.get_instance_id()] = frame(makeup.get_image())
	return _frames[makeup.get_instance_id()]


## Marco de la cara en UV: Vector4(centro entre los ojos, hacia la barbilla con largo = media distancia entre ojos).
## Los ojos: R (párpado) partida en dos por su eje principal. Abajo: hacia el centro de G (bajo el ojo).
static func frame(makeup: Image) -> Vector4:
	if makeup == null:
		return Vector4.ZERO
	var image := makeup.duplicate() as Image
	image.clear_mipmaps()
	image.convert(Image.FORMAT_RGBA8)
	var width := image.get_width()
	var bytes := image.get_data()
	var points := []  # [uv, peso de R]
	var red := Vector3.ZERO  # Σ x·w, Σ y·w, Σ w
	var green := Vector3.ZERO
	for y in range(0, image.get_height(), FRAME_STEP):
		for x in range(0, width, FRAME_STEP):
			var k := 4 * (y * width + x)
			var uv := Vector2(x + 0.5, y + 0.5) / Vector2(image.get_size())
			if bytes[k] > 0:
				points.append([uv, bytes[k] / 255.0])
				red += Vector3(uv.x, uv.y, 1.0) * (bytes[k] / 255.0)
			if bytes[k + 1] > 0:
				green += Vector3(uv.x, uv.y, 1.0) * (bytes[k + 1] / 255.0)
	if red.z <= 0.0 or green.z <= 0.0:
		return Vector4.ZERO
	var mean := Vector2(red.x, red.y) / red.z
	var spread := Vector3.ZERO  # xx, yy, xy
	for point: Array in points:
		var d: Vector2 = point[0] - mean
		spread += Vector3(d.x * d.x, d.y * d.y, d.x * d.y) * point[1]
	var axis := Vector2.from_angle(0.5 * atan2(2.0 * spread.z, spread.x - spread.y))
	var sides := [Vector3.ZERO, Vector3.ZERO]
	for point: Array in points:
		var uv: Vector2 = point[0]
		sides[0 if (uv - mean).dot(axis) < 0.0 else 1] += Vector3(uv.x, uv.y, 1.0) * point[1]
	if sides[0].z <= 0.0 or sides[1].z <= 0.0:
		return Vector4.ZERO
	var one: Vector2 = Vector2(sides[0].x, sides[0].y) / sides[0].z
	var two: Vector2 = Vector2(sides[1].x, sides[1].y) / sides[1].z
	var center: Vector2 = (one + two) / 2.0
	var half: Vector2 = (two - one) / 2.0
	var down := Vector2(-half.y, half.x)
	if (Vector2(green.x, green.y) / green.z - center).dot(down) < 0.0:
		down = -down
	return Vector4(center.x, center.y, down.x, down.y)


## Pinta la pintura facial en data (RGB8 sRGB, size²), como paint_cover de toon_soft. zones: piel.png en RGBA8
## (A: 0 en la cara; B: labios). Por trazo (y su espejo), solo su caja de píxeles: la menor distancia; luego, el color.
static func paint(data: PackedByteArray, size: int, zones: Image, params: Dictionary) -> void:
	var face: Vector4 = params["paint_frame"] if params.get("paint_frame") is Vector4 else Vector4.ZERO
	var down := Vector2(face.z, face.w)
	var k := down.length_squared()
	var amount: float = params.get("paint_amount", 0.0)
	var design := whole(params.get("paint_design", 0.0))
	if design <= 0 or amount <= 0.0 or k <= 0.0 or zones == null:
		return
	var left := Vector2(down.y, -down.x)
	var center := Vector2(face.x, face.y)
	var width: float = params.get("paint_width", 1.0)
	var side := whole(params.get("paint_side", 0.0))
	var edge := lerpf(EDGE[0], EDGE[1], params.get("paint_soft", 0.0))
	var box := _pixels(REACH, center, left, down, size)
	var best := PackedFloat32Array()
	best.resize(box.size.x * box.size.y)
	best.fill(1e3)
	var list := strokes(design, whole(params.get("paint_variant", 0.0)))
	for i in MAX_STROKES:
		var ends := list[2 * i]
		var radii := list[2 * i + 1]
		if radii.x + radii.y <= 0.0:
			continue
		for mirror: float in ([1.0, -1.0] if side == 0 else [1.0] if side == 1 else [-1.0]):
			var a := Vector2(ends.x * mirror, ends.y)
			var b := Vector2(ends.z * mirror, ends.w)
			var grow := maxf(radii.x, radii.y) * width + edge
			var reach := Rect2(a, Vector2.ZERO).expand(b).grow(grow)
			var pixels := _pixels(reach, center, left, down, size).intersection(box)
			var ba := b - a
			var length := maxf(ba.length_squared(), 1e-6)
			for y in range(pixels.position.y, pixels.end.y):
				for x in range(pixels.position.x, pixels.end.x):
					var rel := Vector2(x + 0.5, y + 0.5) / size - center
					var pa := Vector2(rel.dot(left), rel.dot(down)) / k - a
					var h := clampf(pa.dot(ba) / length, 0.0, 1.0)
					var d := (pa - ba * h).length() - lerpf(radii.x, radii.y, h) * width
					var at := (y - box.position.y) * box.size.x + x - box.position.x
					if d < best[at]:
						best[at] = d
	var zone_width := zones.get_width()
	var zone_bytes := zones.get_data()
	var color: Color = params.get("paint_color", Color(0.72, 0.10, 0.14))
	var linear := color.srgb_to_linear()
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			var d := best[(y - box.position.y) * box.size.x + x - box.position.x]
			if d >= edge:
				continue
			var rel := Vector2(x + 0.5, y + 0.5) / size - center
			var p := Vector2(rel.dot(left), rel.dot(down)) / k
			var z := 4 * ((y * zone_width / size) * zone_width + x * zone_width / size)
			var cover := 1.0 - smoothstep(-edge, edge, d)
			cover *= smoothstep(1.0, 1.2, (Vector2(absf(p.x) - 1.0, p.y) / EYE_KEEP).length())
			cover *= 1.0 - smoothstep(0.15, 0.5, zone_bytes[z + 2] / 255.0)
			cover *= 1.0 - smoothstep(0.3, 0.7, zone_bytes[z + 3] / 255.0)
			cover *= amount
			if cover <= 0.0:
				continue
			var i := 3 * (y * size + x)
			var out := Color8(data[i], data[i + 1], data[i + 2]).srgb_to_linear().lerp(linear, cover).linear_to_srgb()
			data[i] = out.r8
			data[i + 1] = out.g8
			data[i + 2] = out.b8


## Caja de píxeles (de la imagen size²) que cubre un rectángulo en unidades de la cara.
static func _pixels(rect: Rect2, center: Vector2, left: Vector2, down: Vector2, size: int) -> Rect2i:
	var low := Vector2.INF
	var high := -Vector2.INF
	for corner: Vector2 in [rect.position, rect.end, Vector2(rect.position.x, rect.end.y), Vector2(rect.end.x, rect.position.y)]:
		var uv := center + corner.x * left + corner.y * down
		low = low.min(uv)
		high = high.max(uv)
	var from := Vector2i((low * size).floor()).clamp(Vector2i.ZERO, Vector2i(size, size))
	var to := Vector2i((high * size).ceil()).clamp(Vector2i.ZERO, Vector2i(size, size))
	return Rect2i(from, to - from)
