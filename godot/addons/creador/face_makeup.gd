class_name FaceMakeup
extends RefCounted
## Paso M24b (ruta/pasos/M24b_maquillaje_cara.md): formas del maquillaje de cara. Rubor con forma, contorno e
## iluminador son trazos suaves (cápsula de r0 a r1 con su difuminado) en el marco de la cara de M24a (FacePaint:
## ojo en (1, 0), labios en (0, 2,13)), del lado izquierdo y siempre en espejo. Los labios cambian su máscara (B).
## toon_soft.gdshader (makeup_cover, lips_shaped) y SkinPaint (el .glb) usan la misma fórmula; los colores, en ellos.
##
## Uso:
##   FaceMakeup.BLUSH_NAMES[n]                              # nombres de cada barra de forma
##   material.set_shader_parameter("makeup_strokes", FaceMakeup.strokes(rubor, contorno, iluminador))  # set_skin
##   var face := FaceMakeup.setup(params)                   # {} si no hay maquillaje de cara
##   var layers := FaceMakeup.layers(face, p)               # Vector3(rubor, contorno, iluminador) en el punto p
##   var b := FaceMakeup.lips_mask(b, p, forma)             # la máscara de labios con su forma

const BLUSH_NAMES := ["Natural", "Redondo", "Hacia la sien", "Bajo los ojos", "Nariz y mejillas", "Rayitas"]
const CONTOUR_NAMES := ["Pómulos", "Pómulos y sienes", "Nariz y pómulos", "Completo"]
const GLOW_NAMES := ["Pómulos", "Pómulos y nariz", "Zona T", "Completo"]
const LIPS_NAMES := ["Natural", "Degradado", "Centro", "Marcados"]
const KEYS := ["base_amount", "contour_amount", "glow_amount", "blush_shape", "lips_shape"]  # alguna > 0: hay maquillaje
const MAX_STROKES := 16  # = makeup_strokes[32] de toon_soft (dos vec4 por trazo)
const LIPS_MID := Vector2(0.0, 2.13)  # = toon_soft; medido en piel.png (B > 0,5: x ±0,39, y de 1,78 a 2,48)
const LIPS_HALF := Vector2(0.4, 0.35)

## Trazos [a.x, a.y, b.x, b.y, r0, r1, difuminado], con x ≥ 0. Puntos de la cara: los de FacePaint.
const CHEEK_HOLLOW := [2.85, 1.2, 1.65, 1.7, 0.32, 0.15, 0.4]  # contorno: bajo el pómulo, hacia la boca
const TEMPLE := [2.55, -1.6, 2.75, -0.35, 0.3, 0.25, 0.4]
const NOSE_SIDE := [0.33, -0.25, 0.3, 0.95, 0.08, 0.1, 0.18]
const JAW := [2.75, 2.5, 1.3, 3.45, 0.3, 0.22, 0.4]
const HAIRLINE := [0.6, -3.0, 2.2, -2.5, 0.35, 0.3, 0.45]
const CHEEKBONE := [1.3, 0.55, 2.25, 0.3, 0.17, 0.1, 0.25]  # iluminador: lo alto del pómulo
const NOSE_BRIDGE := [0.0, 0.05, 0.0, 0.95, 0.08, 0.1, 0.15]
const FOREHEAD := [0.0, -2.0, 0.0, -1.25, 0.28, 0.22, 0.35]
const CHIN := [0.0, 3.2, 0.0, 3.2, 0.22, 0.22, 0.25]
const CUPID := [0.12, 1.68, 0.12, 1.68, 0.06, 0.06, 0.06]
const BROW_BONE := [1.25, -0.62, 1.85, -0.5, 0.07, 0.05, 0.15]
const BLUSH := [[], [[1.35, 1.0, 1.35, 1.0, 0.42, 0.42, 0.3]], [[1.15, 1.2, 2.45, 0.45, 0.3, 0.18, 0.3]],
	[[0.35, 0.62, 1.8, 0.62, 0.22, 0.22, 0.25]], [[0.0, 0.9, 1.75, 0.95, 0.24, 0.3, 0.3]],
	[[0.95, 0.78, 0.82, 1.12, 0.035, 0.03, 0.025], [1.25, 0.78, 1.12, 1.12, 0.035, 0.03, 0.025],
		[1.55, 0.78, 1.42, 1.12, 0.035, 0.03, 0.025]]]
const CONTOUR := [[CHEEK_HOLLOW], [CHEEK_HOLLOW, TEMPLE], [NOSE_SIDE, CHEEK_HOLLOW],
	[CHEEK_HOLLOW, TEMPLE, NOSE_SIDE, JAW, HAIRLINE]]
const GLOW := [[CHEEKBONE], [CHEEKBONE, NOSE_BRIDGE], [FOREHEAD, NOSE_BRIDGE, CHIN],
	[CHEEKBONE, NOSE_BRIDGE, FOREHEAD, CHIN, CUPID, BROW_BONE]]
const EYE_KEEP := Vector2(0.55, 0.25)  # = FacePaint.EYE_KEEP y toon_soft


## Los trazos de las tres capas, como los recibe toon_soft: [a.x, a.y, b.x, b.y], [r0, r1, difuminado, capa].
## El rubor solo con forma (no «Natural»); contorno e iluminador, siempre (su cantidad decide).
static func strokes(blush: int, contour: int, glow: int) -> PackedVector4Array:
	var packed := PackedVector4Array()
	packed.resize(2 * MAX_STROKES)
	var i := 0
	for s: Array in _list(blush, contour, glow):
		packed[2 * i] = Vector4(s[0], s[1], s[2], s[3])
		packed[2 * i + 1] = Vector4(s[4], s[5], s[6], s[7])
		i += 1
	return packed


## [[a.x, a.y, b.x, b.y, r0, r1, difuminado, capa], …] de las formas elegidas (fuera de rango: la más cercana).
static func _list(blush: int, contour: int, glow: int) -> Array:
	var list := []
	for layer in 3:
		var shapes: Array = [BLUSH, CONTOUR, GLOW][layer]
		for s: Array in shapes[clampi([blush, contour, glow][layer], 0, shapes.size() - 1)]:
			list.append(s + [float(layer)])
	return list


## ¿Hay algo de maquillaje de cara en params?
static func active(params: Dictionary) -> bool:
	return KEYS.any(func(key: String) -> bool: return params.get(key, 0.0) > 0.0)


## Lo que necesitan layers() y point(): el marco y los trazos (con su caja en |x|); {} sin marco o sin maquillaje.
static func setup(params: Dictionary) -> Dictionary:
	var frame: Vector4 = params["paint_frame"] if params.get("paint_frame") is Vector4 else Vector4.ZERO
	var down := Vector2(frame.z, frame.w)
	if down.length_squared() <= 0.0 or not active(params):
		return {}
	var list := []
	for s: Array in _list(whole(params.get("blush_shape", 0.0)), whole(params.get("contour_shape", 0.0)),
			whole(params.get("glow_shape", 0.0))):
		var box := Rect2(Vector2(s[0], s[1]), Vector2.ZERO).expand(Vector2(s[2], s[3])).grow(maxf(s[4], s[5]) + s[6])
		list.append([Vector2(s[0], s[1]), Vector2(s[2], s[3]), s[4], s[5], s[6], int(s[7]), box])
	return {"center": Vector2(frame.x, frame.y), "down": down, "left": Vector2(down.y, -down.x),
		"k": down.length_squared(), "strokes": list}


## El punto de la cara de una UV (como paint_cover de toon_soft).
static func point(face: Dictionary, uv: Vector2) -> Vector2:
	var rel: Vector2 = uv - face["center"]
	return Vector2(rel.dot(face["left"]), rel.dot(face["down"])) / face["k"]


## Cobertura de cada capa en p (x rubor, y contorno, z iluminador), sin la abertura del ojo, como makeup_cover.
static func layers(face: Dictionary, p: Vector2) -> Vector3:
	var cover := Vector3.ZERO
	var folded := Vector2(absf(p.x), p.y)  # todos los trazos tienen x ≥ 0: lo que toca su espejo toca su caja en |x|
	for s: Array in face["strokes"]:
		if not (s[6] as Rect2).has_point(folded):
			continue
		var d := minf(_distance(p, s), _distance(Vector2(-p.x, p.y), s))
		cover[s[5]] = maxf(cover[s[5]], 1.0 - smoothstep(-s[4], s[4], d))
	return cover * smoothstep(1.0, 1.2, (Vector2(absf(p.x) - 1.0, p.y) / EYE_KEEP).length())


static func _distance(p: Vector2, s: Array) -> float:
	var a: Vector2 = s[0]
	var ba: Vector2 = s[1] - a
	var pa := p - a
	var h := clampf(pa.dot(ba) / maxf(ba.length_squared(), 1e-6), 0.0, 1.0)
	return (pa - ba * h).length() - lerpf(s[2], s[3], h)


## La máscara de labios (B) con su forma, como lips_shaped de toon_soft.
static func lips_mask(b: float, p: Vector2, shape: int) -> float:
	var q := (p - LIPS_MID) / LIPS_HALF
	match shape:
		1:  # Degradado: intenso en el centro, se pierde hacia fuera
			return b * (1.0 - smoothstep(0.2, 1.0, q.length()))
		2:  # Centro: solo la mitad del ancho
			return b * (1.0 - smoothstep(0.38, 0.6, absf(q.x)))
		3:  # Marcados: llenos hasta el borde y nítidos
			return smoothstep(0.08, 0.35, b)
	return b


## El entero más cercano, como floor(x + 0,5) en toon_soft.
static func whole(value: float) -> int:
	return floori(value + 0.5)
