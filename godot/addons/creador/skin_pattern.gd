extends RefCounted
## Paso D19a (ruta/pasos/D19_manchas_rayas_escamas.md): un dibujo de animal en la piel (manchas, rayas o escamas),
## por código y sin PNG. Se calcula en 3D sobre la malla BASE en reposo (TattooPaint.base_of) y se escribe en las UV
## del cuerpo: no se corta en las costuras y sigue a la piel con cualquier pose o forma. BodyMaterial lo compone en
## tattoo_layer DEBAJO de los tatuajes, así que el shader, el .glb (SkinPaint) y el .tres no cambian.
## Uso:
##   var pattern := SkinPattern.clean(leido)          # {} = sin dibujo; tolerante: lo que falta, de serie
##   var image := SkinPattern.layer(mesh, pattern, skin, regions)   # Image RGBA8 SIZE²; meta "avisos" y "pintados"
##   var both := SkinPattern.under(image, tattoo_layer)  # los tatuajes encima del dibujo
##   var high := SkinPattern.relief(mesh, pattern, regions)  # D19b: altura (R8; 1 centro, 0 surco), de la misma cuenta
##   var dark := SkinPattern.grooves(mesh, pattern, regions)  # D19b: surcos (R8) para pintar el relieve en el .glb
## regions: regiones.png (las 9 zonas de BodyMaterial.FRECKLE_REGIONS); null: todas encendidas.
## Un dibujo: {"tipo" (TYPES), "color" [r, g, b] (sRGB), "tono" (-1 a 1), "usar_tono" (el color sale de la piel, como
## las marcas de M23), "tamano" (× el de serie), "irregular" (0 a 1), "opacidad", "semilla" (entero), "zonas" (9 × 0/1,
## en el orden de regiones.png), "solo_encima" (se apaga en vientre, pecho y cara interna de brazos y piernas) y
## "relieve" (0 a 1, D19b: cuánto se levanta el dibujo; solo se ve en los estilos con relief_bump, el semirrealista)}.
## Cobertura y altura van en caché por forma (tipo, tamaño, irregularidad, semilla, zonas, solo_encima): color, tono y
## opacidad solo recomponen. La cuenta va repartida en bandas de filas en WorkerThreadPool.
## Escamas: celdas de Worley en 3D (sin rejilla hexagonal: se deforma en zonas curvas; ficha §9).
## D20c (ruta/pasos/D20c_runas_venas.md): GLOW_TYPES (venas y runas) usan la misma cuenta para la capa de brillo de
## SkinGlow (skin_glow.gd); coverage() acepta sus tipos, layer() y relief() no.

const TattooPaint := preload("tattoo_paint.gd")
const TattooLibrary := preload("tattoo_library.gd")
const SIZE := TattooPaint.SIZE
const BAND := 64  # filas por tarea
const EDGE_PX := TattooPaint.EDGE_PX
const DECIMALS := 0.0001
const ZONES := 9
## Tipo → cómo se dibuja. kind: 0 celdas (Worley), 1 campo con umbral, 2 rayas. Medidas en metros con tamano = 1.
const TYPES := {
	"leopardo": {"kind": 0, "cell": 0.035, "jitter": [0.5, 0.4], "noise": 0.028},
	"jirafa": {"kind": 0, "cell": 0.065, "jitter": [0.55, 0.45], "noise": 0.05},
	"vaca": {"kind": 1, "noise": 0.16},
	"tigre": {"kind": 2, "period": 0.075, "warp": [0.3, 0.9], "noise": 0.12},
	"cebra": {"kind": 2, "period": 0.055, "warp": [0.1, 0.4], "noise": 0.12},
	"serpiente": {"kind": 0, "cell": 0.013, "jitter": [0.15, 0.45], "noise": 0.1},
	"dragon": {"kind": 0, "cell": 0.032, "jitter": [0.25, 0.5], "noise": 0.12}}
## D20c: los del brillo. kind 3 venas (bordes de Worley a dos escalas: "cell" troncos, "fine" ramas; "warp" deforma
## la posición para que no salga un panal), kind 4 runas (una por celda de Worley con probabilidad "density").
const GLOW_TYPES := {
	"venas": {"kind": 3, "cell": 0.07, "fine": 0.028, "jitter": [0.7, 0.3], "noise": 0.05, "warp": 0.35},
	"runas": {"kind": 4, "cell": 0.075, "jitter": [0.5, 0.4], "noise": 0.1, "density": 0.45}}
const RUNE_GRID := 9  # D20c: puntos de la rejilla 3×3 de cada runa
const DEFAULT := {"tipo": "tigre", "color": [0.12, 0.08, 0.06], "tono": -0.6, "usar_tono": true, "tamano": 1.0,
	"irregular": 0.5, "opacidad": 1.0, "semilla": 0, "zonas": [0, 1, 1, 1, 1, 1, 1, 1, 1], "solo_encima": true,  # la cara, apagada
	"relieve": 0.5}  # D19b

const RANGES := {"tono": [-1.0, 1.0], "tamano": [0.3, 3.0], "irregular": [0.0, 1.0], "opacidad": [0.0, 1.0], "relieve": [0.0, 1.0]}
const MAX_SEED := 99999
const BLEND := 0.06  # metros: dos huesos a menos de esto de diferencia se mezclan (rayas y «solo por encima»)
const UNDER := [-0.35, 0.15]  # «solo por encima»: coseno con el lomo; de -0,35 (apagado) a 0,15 (encendido)
const MAX_CACHE := 4
## Huesos para las rayas y el lomo: [desde, hasta, padre (índice), clase]. Clase: 0 tronco, 1 brazo, 2 pierna, 3 pie.
## "hasta" vacío: se alarga el hueso EXTEND metros (cabeza hacia arriba; manos y dedos de los pies, en su dirección).
const SEGMENTS := [["Hips", "Spine", -1, 0], ["Spine", "Chest", 0, 0], ["Chest", "UpperChest", 1, 0],
	["UpperChest", "Neck", 2, 0], ["Neck", "Head", 3, 0], ["Head", "", 4, 0],
	["LeftShoulder", "LeftUpperArm", 3, 1], ["LeftUpperArm", "LeftLowerArm", 6, 1], ["LeftLowerArm", "LeftHand", 7, 1], ["LeftHand", "", 8, 1],
	["RightShoulder", "RightUpperArm", 3, 1], ["RightUpperArm", "RightLowerArm", 10, 1], ["RightLowerArm", "RightHand", 11, 1], ["RightHand", "", 12, 1],
	["LeftUpperLeg", "LeftLowerLeg", 0, 2], ["LeftLowerLeg", "LeftFoot", 14, 2], ["LeftFoot", "LeftToes", 15, 3], ["LeftToes", "", 16, 3],
	["RightUpperLeg", "RightLowerLeg", 0, 2], ["RightLowerLeg", "RightFoot", 18, 2], ["RightFoot", "RightToes", 19, 3], ["RightToes", "", 20, 3]]
const EXTEND := {0: 0.22, 1: 0.2, 3: 0.08}

static var _cache := {}  # clave → {cov, high, idx}
static var _regions := {}  # id de la textura → PackedByteArray (R8 de su tamaño)


## Tolerante: {} si no es un diccionario con "tipo" de texto; lo que falta, de serie; números recortados. Un tipo
## desconocido se conserva (no se pinta y avisa).
## D20c: defaults y ranges, los de otro tipo de dibujo (SkinGlow).
static func clean(value: Variant, defaults := DEFAULT, ranges := RANGES) -> Dictionary:
	if not value is Dictionary or not value.get("tipo") is String or value["tipo"] == "":
		return {}
	var out: Dictionary = defaults.duplicate(true)
	for key: String in defaults:
		var given: Variant = value.get(key)
		if defaults[key] is String and given is String:
			out[key] = given
		elif defaults[key] is bool and given is bool:
			out[key] = given
		elif ranges.has(key):  # también el de serie, redondeado: igual que al leerlo del JSON
			var number: float = given if _is_number(given) else defaults[key]
			out[key] = snappedf(clampf(number, ranges[key][0], ranges[key][1]), DECIMALS)
		elif key == "semilla" and _is_number(given):
			out[key] = clampi(int(given), 0, MAX_SEED)
		elif key == "color":
			out[key] = _color(given, defaults["color"])
		elif key == "zonas" and given is Array and given.size() == ZONES:
			out[key] = given.map(func(v: Variant) -> int: return 1 if (v is bool and v) or (_is_number(v) and v > 0.5) else 0)
	return out


## El color del dibujo (sRGB): el elegido o, con «usar_tono», el de la piel aclarado u oscurecido (M23).
static func color_of(pattern: Dictionary, skin: Color) -> Array:
	if pattern.get("usar_tono", false):
		return TattooLibrary.tone_color(skin, pattern["tono"], 0.0)
	return pattern["color"]


## La capa del dibujo: RGB = su color en toda la imagen (sin bordes oscuros al filtrar), A = cobertura × opacidad.
static func layer(mesh: MeshInstance3D, pattern: Dictionary, skin := Color(0.8, 0.8, 0.8), regions: Texture2D = null) -> Image:
	pattern = clean(pattern)
	var color := color_of(pattern, skin) if not pattern.is_empty() else [0.0, 0.0, 0.0]
	var image := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	image.fill(Color(color[0], color[1], color[2], 0.0))
	var warnings := []
	var painted := PackedInt32Array()
	if not pattern.is_empty() and not TYPES.has(pattern["tipo"]):
		warnings.append("dibujo desconocido: " + pattern["tipo"])
	elif not pattern.is_empty():
		var found := coverage(mesh, pattern, regions)
		var data := image.get_data()
		var cov: PackedByteArray = found["cov"]
		painted = found["idx"]
		var opacity := roundi(pattern["opacidad"] * 255.0)
		for i in painted:
			data[4 * i + 3] = (cov[i] * opacity + 127) / 255
		image = Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RGBA8, data)
	image.set_meta("avisos", warnings)
	image.set_meta("pintados", painted)
	return image


## Los tatuajes (capa de TattooPaint) encima del dibujo («sobre», como Image.blend_rect). Pintados: los de los dos.
static func under(pattern_layer: Image, tattoo_layer: Image) -> Image:
	var out := pattern_layer.duplicate() as Image
	out.blend_rect(tattoo_layer, Rect2i(0, 0, SIZE, SIZE), Vector2i.ZERO)
	var painted: PackedInt32Array = pattern_layer.get_meta("pintados", PackedInt32Array()).duplicate()
	var bytes := pattern_layer.get_data()
	for i: int in tattoo_layer.get_meta("pintados", PackedInt32Array()):
		if bytes[4 * i + 3] == 0:
			painted.append(i)
	out.set_meta("pintados", painted)
	out.set_meta("avisos", pattern_layer.get_meta("avisos", []) + tattoo_layer.get_meta("avisos", []))
	return out


## D19b: la altura del dibujo (R8 SIZE²; 1 = centro de la escama o de la mancha, 0 = surco), de la misma caché.
static func relief(mesh: MeshInstance3D, pattern: Dictionary, regions: Texture2D = null) -> Image:
	pattern = clean(pattern)
	if pattern.is_empty() or not TYPES.has(pattern["tipo"]):
		return null
	return Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_R8, coverage(mesh, pattern, regions)["high"])


## D19b: los surcos del dibujo (R8 SIZE²; cobertura × (1 − altura): el borde de la escama, el filo de la raya), para
## pintarlos oscuros en el .glb con la luz de frente. Meta "pintados": los texels con dibujo. null sin dibujo.
static func grooves(mesh: MeshInstance3D, pattern: Dictionary, regions: Texture2D = null) -> Image:
	pattern = clean(pattern)
	if pattern.is_empty() or not TYPES.has(pattern["tipo"]):
		return null
	var found := coverage(mesh, pattern, regions)
	var cov: PackedByteArray = found["cov"]
	var high: PackedByteArray = found["high"]
	var out := PackedByteArray()
	out.resize(SIZE * SIZE)
	for i: int in found["idx"]:
		out[i] = (cov[i] * (255 - high[i]) + 127) / 255
	var image := Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_R8, out)
	image.set_meta("pintados", found["idx"])
	return image


## {cov, high: PackedByteArray SIZE² (0–255), idx: texels con cov > 0}. En caché por forma del dibujo.
static func coverage(mesh: MeshInstance3D, pattern: Dictionary, regions: Texture2D = null) -> Dictionary:
	var base := TattooPaint.base_of(mesh)
	var key := str([mesh.mesh.get_instance_id(), base["p"].size(), pattern["tipo"], pattern["tamano"],
		pattern["irregular"], pattern["semilla"], pattern["zonas"], pattern["solo_encima"],
		regions.get_instance_id() if regions != null else 0])
	if _cache.has(key):
		return _cache[key]
	var job := _job(base, pattern, regions)
	_vertices(job)
	var bands := ceili(float(SIZE) / BAND)
	job["bands"] = _bucket(base, bands)
	var results := []
	for k in bands:
		results.append({})
	var task := WorkerThreadPool.add_group_task(func(k: int) -> void: _band(job, results[k], k), bands, -1, true,
		"Dibujo de la piel")
	WorkerThreadPool.wait_for_group_task_completion(task)
	var out := {"cov": PackedByteArray(), "high": PackedByteArray(), "idx": PackedInt32Array()}
	for slot: Dictionary in results:
		out["cov"].append_array(slot["cov"])
		out["high"].append_array(slot["high"])
		out["idx"].append_array(slot["idx"])
	if _cache.size() >= MAX_CACHE:
		_cache.clear()
	_cache[key] = out
	return out


static func _job(base: Dictionary, pattern: Dictionary, regions: Texture2D) -> Dictionary:
	var spec: Dictionary = TYPES[pattern["tipo"]] if TYPES.has(pattern["tipo"]) else GLOW_TYPES[pattern["tipo"]]
	var size: float = pattern["tamano"]
	var irregular: float = pattern["irregular"]
	var zone_on := PackedByteArray()
	zone_on.resize(256)
	var zones: Array = pattern["zonas"]
	for v in 256:
		var id := roundi(v / 25.0)
		zone_on[v] = 1 if regions == null or (id >= 1 and id <= ZONES and zones[id - 1] == 1) else 0
	var job := {"base": base, "type": TYPES.keys().find(pattern["tipo"]), "kind": spec["kind"], "seed": pattern["semilla"],
		"irregular": irregular, "under": pattern["solo_encima"], "zone_on": zone_on, "noise": spec["noise"] * size,
		"regions": _region_bytes(regions), "rw": regions.get_width() if regions != null else 0}
	if spec["kind"] in [0, 3, 4]:
		job["cell"] = spec["cell"] * size
		job["jitter"] = minf(1.0, spec["jitter"][0] + spec["jitter"][1] * irregular)
	if spec["kind"] == 3:  # D20c: venas
		job["fine"] = spec["fine"] * size
		job["warp"] = spec["warp"] * spec["cell"] * size
	elif spec["kind"] == 4:  # D20c: runas
		job["density"] = spec["density"]
	elif spec["kind"] == 2:
		job["period"] = spec["period"] * size
		job["warp"] = spec["warp"][0] + spec["warp"][1] * irregular
	return job


## regiones.png en bytes R8 (caché por textura). Vacío sin textura.
static func _region_bytes(regions: Texture2D) -> PackedByteArray:
	if regions == null:
		return PackedByteArray()
	var key := regions.get_instance_id()
	if not _regions.has(key):
		var image := regions.get_image().duplicate() as Image
		if image.is_compressed():
			image.decompress()
		image.clear_mipmaps()
		image.convert(Image.FORMAT_R8)
		_regions[key] = image.get_data()
	return _regions[key]


## Por vértice (lo suave, que se interpola en el triángulo): «fade» (solo por encima), "a" y "b" (ruido o rayas).
static func _vertices(job: Dictionary) -> void:
	var base: Dictionary = job["base"]
	var count: int = base["p"].size()
	job["segs"] = _segments(base)
	var chunks := 16
	var results := []
	for k in chunks:
		results.append({})
	var task := WorkerThreadPool.add_group_task(func(k: int) -> void:
		_vertex_chunk(job, results[k], k * count / chunks, (k + 1) * count / chunks), chunks, -1, true, "Dibujo: vértices")
	WorkerThreadPool.wait_for_group_task_completion(task)
	for name: String in ["fade", "a", "b"]:
		var all := PackedFloat32Array()
		for slot: Dictionary in results:
			all.append_array(slot[name])
		job[name] = all
	if job["kind"] == 3:  # D20c: la posición deformada de las venas
		var moved := PackedVector3Array()
		for slot: Dictionary in results:
			moved.append_array(slot["w"])
		job["w"] = moved


static func _vertex_chunk(job: Dictionary, slot: Dictionary, from: int, to: int) -> void:
	var base: Dictionary = job["base"]
	var points: PackedVector3Array = base["p"]
	var normals: PackedVector3Array = base["n"]
	var segs: Array = job["segs"]
	var seed: int = job["seed"]
	var scale: float = job["noise"]
	var irregular: float = job["irregular"]
	var kind: int = job["kind"]
	var fade := PackedFloat32Array()
	var a := PackedFloat32Array()
	var b := PackedFloat32Array()
	var w := PackedVector3Array()  # D20c: venas
	for i in range(from, to):
		var p := points[i]
		var near := _nearest(segs, p)  # [i1, i2, w2]
		var s1: Dictionary = segs[near[0]]
		var s2: Dictionary = segs[near[1]]
		var w2: float = near[2]
		var f := 1.0
		if job["under"]:
			f = lerpf(_dorsal(s1, p, normals[i]), _dorsal(s2, p, normals[i]), w2)
		fade.append(f)
		var q := p / scale
		if kind == 2:
			var u: float = lerpf(_along(s1, p), _along(s2, p), w2) / job["period"]
			u += job["warp"] * 2.0 * (_fbm(q * 0.8, seed + 11, 1.0) - 0.5)
			a.append(u)
			b.append(_fbm(q, seed + 23, 0.5 + irregular))
		elif kind == 3:  # D20c: venas: grosor (a), ramas (b) y la posición deformada
			var bend := Vector3(_noise(q * 0.6, seed + 51), _noise(q * 0.6, seed + 53), _noise(q * 0.6, seed + 57)) - Vector3(0.5, 0.5, 0.5)
			w.append(p + bend * 2.0 * job["warp"])
			a.append(_fbm(q, seed + 61, 0.5 + irregular))
			b.append(_fbm(q * 0.7, seed + 67, 1.0))
		elif kind == 1:
			var warp := Vector3(_noise(q * 0.5, seed + 31), _noise(q * 0.5, seed + 37), _noise(q * 0.5, seed + 41)) - Vector3(0.5, 0.5, 0.5)
			a.append(_fbm(q + warp * 2.0 * irregular, seed + 5, 0.3 + 0.7 * irregular))
			b.append(0.0)
		else:
			a.append(_noise(q, seed + 7))
			b.append(0.0)
	slot["fade"] = fade
	slot["a"] = a
	slot["b"] = b
	slot["w"] = w


## Los segmentos de hueso en reposo, con la coordenada de las rayas seguida de padre a hijo.
static func _segments(base: Dictionary) -> Array:
	var bones: Dictionary = base["bones"]
	var out := []
	for entry: Array in SEGMENTS:
		if not bones.has(entry[0]):
			out.append({})
			continue
		var from: Vector3 = bones[entry[0]]
		var to: Vector3
		var klass: int = entry[3]
		if entry[1] != "" and bones.has(entry[1]):
			to = bones[entry[1]]
		elif entry[2] >= 0 and not out[entry[2]].is_empty():  # alargar en la dirección del padre
			var parent: Dictionary = out[entry[2]]
			to = from + (parent["axis"] if klass != 0 else Vector3.UP) * EXTEND.get(klass, 0.1)
		else:
			to = from + Vector3.UP * 0.1
		var length := maxf(from.distance_to(to), 1e-4)
		var axis := (to - from) / length
		var seg := {"from": from, "axis": axis, "length": length, "class": klass,
			"dir": -axis if klass == 2 else axis, "offset": 0.0}  # piernas: la raya crece hacia arriba, como el tronco
		if entry[2] >= 0 and not out[entry[2]].is_empty():
			seg["offset"] = _along(out[entry[2]], from)
		out.append(seg)
	return out.filter(func(s: Dictionary) -> bool: return not s.is_empty())


## Los dos segmentos más cercanos y el peso del segundo (0 lejos; 0,5 a la misma distancia).
static func _nearest(segs: Array, p: Vector3) -> Array:
	var d1 := INF
	var d2 := INF
	var i1 := 0
	var i2 := 0
	for k in segs.size():
		var s: Dictionary = segs[k]
		var rel: Vector3 = p - s["from"]
		var t := clampf(rel.dot(s["axis"]), 0.0, s["length"])
		var d: float = (rel - s["axis"] * t).length()
		if d < d1:
			d2 = d1
			i2 = i1
			d1 = d
			i1 = k
		elif d < d2:
			d2 = d
			i2 = k
	return [i1, i2, 0.5 * (1.0 - smoothstep(0.0, BLEND, d2 - d1))]


static func _along(s: Dictionary, p: Vector3) -> float:
	return s["offset"] + (p - s["from"]).dot(s["dir"])


## 1 en el lomo; 0 de cara al vientre o hacia dentro (con borde suave).
static func _dorsal(s: Dictionary, p: Vector3, normal: Vector3) -> float:
	var back := Vector3(0.0, 0.0, -1.0)  # tronco y cabeza: la espalda (el personaje mira a +Z)
	match s["class"]:
		1, 3:
			back = Vector3.UP  # brazos en pose T y empeine
		2:
			back = Vector3(signf(p.x), 0.0, 0.0)  # piernas: por fuera
	return smoothstep(UNDER[0], UNDER[1], normal.dot(back))


## Triángulos por banda de filas (las que toca su caja en UV).
static func _bucket(base: Dictionary, bands: int) -> Array:
	var uv: PackedVector2Array = base["uv"]
	var tri: PackedInt32Array = base["tri"]
	var lists := []
	for k in bands:
		lists.append([])
	for t in range(0, tri.size(), 3):
		var y_min := minf(minf(uv[tri[t]].y, uv[tri[t + 1]].y), uv[tri[t + 2]].y) * SIZE - EDGE_PX
		var y_max := maxf(maxf(uv[tri[t]].y, uv[tri[t + 1]].y), uv[tri[t + 2]].y) * SIZE + EDGE_PX
		for k in range(clampi(floori(y_min) / BAND, 0, bands - 1), clampi(ceili(y_max) / BAND, 0, bands - 1) + 1):
			lists[k].append(t)
	return lists.map(func(list: Array) -> PackedInt32Array: return PackedInt32Array(list))


## Una banda de filas: rasteriza en UV cada triángulo que la toca y evalúa el dibujo en su punto 3D de reposo.
static func _band(job: Dictionary, slot: Dictionary, k: int) -> void:
	var y0 := k * BAND
	var y1 := mini(y0 + BAND, SIZE) - 1
	var cov := PackedByteArray()
	cov.resize((y1 - y0 + 1) * SIZE)
	var high := PackedByteArray()
	high.resize(cov.size())
	var seen := PackedByteArray()
	seen.resize(cov.size())
	var idx := PackedInt32Array()
	var base: Dictionary = job["base"]
	var uv: PackedVector2Array = base["uv"]
	var points: PackedVector3Array = base["p"]
	var tri: PackedInt32Array = base["tri"]
	var fade: PackedFloat32Array = job["fade"]
	var va: PackedFloat32Array = job["a"]
	var vb: PackedFloat32Array = job["b"]
	var zone_on: PackedByteArray = job["zone_on"]
	var rbytes: PackedByteArray = job["regions"]
	var rw: int = job["rw"]
	var kind: int = job["kind"]
	var type: int = job["type"]
	var cell: float = job.get("cell", 1.0)
	var irregular: float = job["irregular"]
	var moved: PackedVector3Array = job.get("w", PackedVector3Array())  # D20c: venas
	var normals: PackedVector3Array = base["n"]  # D20c: runas
	for t: int in job["bands"][k]:
		var i0 := tri[t]
		var i1 := tri[t + 1]
		var i2 := tri[t + 2]
		var a := uv[i0] * SIZE
		var b := uv[i1] * SIZE
		var c := uv[i2] * SIZE
		var area := (b - a).cross(c - a)
		if absf(area) < 1e-9:
			continue
		var h0 := absf(area) / maxf((c - b).length(), 1e-6)
		var h1 := absf(area) / maxf((a - c).length(), 1e-6)
		var h2 := absf(area) / maxf((b - a).length(), 1e-6)
		var xa := maxi(0, floori(minf(minf(a.x, b.x), c.x) - EDGE_PX))
		var xb := mini(SIZE - 1, ceili(maxf(maxf(a.x, b.x), c.x) + EDGE_PX))
		var ya := maxi(y0, floori(minf(minf(a.y, b.y), c.y) - EDGE_PX))
		var yb := mini(y1, ceili(maxf(maxf(a.y, b.y), c.y) + EDGE_PX))
		if ya > yb:
			continue
		var p0 := points[i0]
		var p1 := points[i1]
		var p2 := points[i2]
		var cand := PackedVector4Array()
		var fine := PackedVector4Array()  # D20c: las ramas finas de las venas
		if kind == 0 or kind == 4:
			cand = _candidates(job, p0, p1, p2)
		elif kind == 3:
			p0 = moved[i0]
			p1 = moved[i1]
			p2 = moved[i2]
			cand = _candidates(job, p0, p1, p2)
			fine = _candidates(job, p0, p1, p2, job["fine"], 5)
		for y in range(ya, yb + 1):
			var row := (y - y0) * SIZE
			var rrow := (y * rw / SIZE) * rw
			for x in range(xa, xb + 1):
				var li := row + x
				if seen[li]:
					continue
				var q := Vector2(x + 0.5, y + 0.5)
				var l1 := (q - a).cross(c - a) / area
				var l2 := (b - a).cross(q - a) / area
				var l0 := 1.0 - l1 - l2
				if minf(minf(l0 * h0, l1 * h1), l2 * h2) < -EDGE_PX:
					continue
				seen[li] = 1
				if rw > 0 and zone_on[rbytes[rrow + x * rw / SIZE]] == 0:
					continue
				var f := fade[i0] * l0 + fade[i1] * l1 + fade[i2] * l2
				if f <= 0.002:
					continue
				var ua := va[i0] * l0 + va[i1] * l1 + va[i2] * l2
				var value := Vector2.ZERO  # cobertura y altura
				if kind == 0:
					value = _cells(type, p0 * l0 + p1 * l1 + p2 * l2, cand, cell, ua, irregular)
				elif kind == 3:
					value = _veins(p0 * l0 + p1 * l1 + p2 * l2, cand, fine, cell, job["fine"], ua,
						vb[i0] * l0 + vb[i1] * l1 + vb[i2] * l2, irregular)
				elif kind == 4:
					var n := (normals[i0] * l0 + normals[i1] * l1 + normals[i2] * l2).normalized()
					value = _rune(p0 * l0 + p1 * l1 + p2 * l2, n, cand, cell, job["density"], irregular)
				elif kind == 1:
					var cow := smoothstep(0.545, 0.565, ua)
					value = Vector2(cow, cow)
				else:
					value = _stripes(type, ua, vb[i0] * l0 + vb[i1] * l1 + vb[i2] * l2)
				var byte := roundi(clampf(value.x * f, 0.0, 1.0) * 255.0)
				if byte == 0:
					continue
				cov[li] = byte
				high[li] = roundi(clampf(value.y * f, 0.0, 1.0) * 255.0)  # D19b: × f, sin escalón donde se apaga
				idx.append(y * SIZE + x)
	slot["cov"] = cov
	slot["high"] = high
	slot["idx"] = idx


## Puntos de Worley (xyz) y su número al azar (w) que pueden ser el 1.º o el 2.º más cercano en el triángulo.
## D20c: cell (> 0) y seed_add, para otra rejilla (las ramas de las venas).
static func _candidates(job: Dictionary, p0: Vector3, p1: Vector3, p2: Vector3, cell := -1.0, seed_add := 0) -> PackedVector4Array:
	if cell <= 0.0:
		cell = job["cell"]
	var jitter: float = job["jitter"]
	var seed: int = job["seed"] + seed_add * (MAX_SEED + 1)
	var low := (p0.min(p1).min(p2) / cell).floor()
	var top := (p0.max(p1).max(p2) / cell).floor()
	var center := (p0 + p1 + p2) / 3.0
	var radius := maxf(maxf(center.distance_to(p0), center.distance_to(p1)), center.distance_to(p2)) + 0.002
	var all := PackedVector4Array()
	var far := PackedFloat32Array()
	for x in range(int(low.x) - 1, int(top.x) + 2):
		for y in range(int(low.y) - 1, int(top.y) + 2):
			for z in range(int(low.z) - 1, int(top.z) + 2):
				var j := Vector3(_rand(x, y, z, seed * 4), _rand(x, y, z, seed * 4 + 1), _rand(x, y, z, seed * 4 + 2))
				var point := (Vector3(x + 0.5, y + 0.5, z + 0.5) + (j - Vector3(0.5, 0.5, 0.5)) * jitter) * cell
				all.append(Vector4(point.x, point.y, point.z, _rand(x, y, z, seed * 4 + 3)))
				far.append(point.distance_to(center))
	var sorted := far.duplicate()
	sorted.sort()
	var limit: float = sorted[mini(1, sorted.size() - 1)] + 2.0 * radius  # lo más cerca que queda uno que aún puede ser 1.º o 2.º
	var out := PackedVector4Array()
	for k in all.size():
		if far[k] <= limit:
			out.append(all[k])
	return out


## Manchas y escamas: Worley (F1, F2 en celdas) → cobertura y altura.
static func _cells(type: int, p: Vector3, cand: PackedVector4Array, cell: float, noise: float, irregular: float) -> Vector2:
	var found := _f12(p, cand, cell)
	var f1 := found.x
	var r1 := found.z
	var edge := found.y - f1
	match type:
		0:  # leopardo: rosetas (anillo roto con centro tintado) y alguna mancha llena
			var grow := 1.0 + (r1 - 0.5) * 0.5 * irregular
			if r1 < 0.25:
				var spot := 1.0 - smoothstep(0.15 * grow, 0.2 * grow, f1)
				return Vector2(spot, spot)
			var ring := smoothstep(0.18 * grow, 0.22 * grow, f1) * (1.0 - smoothstep(0.34 * grow, 0.38 * grow, f1))
			ring *= smoothstep(0.32, 0.42, noise)
			var inside := 0.3 * (1.0 - smoothstep(0.18 * grow, 0.22 * grow, f1))
			return Vector2(maxf(ring, inside), ring)
		1:  # jirafa: placas con borde de piel
			var e := edge + (noise - 0.5) * 0.15 * irregular
			var plate := smoothstep(0.08, 0.12, e)
			return Vector2(plate, plate)
		5:  # serpiente: escamas pequeñas, borde oscuro y centro tintado
			var border := 1.0 - smoothstep(0.04, 0.1, edge)
			var tint := (0.3 + 0.35 * clampf(f1, 0.0, 1.0)) * (1.0 + (r1 - 0.5) * 0.3 * irregular)
			return Vector2(maxf(border, tint), smoothstep(0.03, 0.35, edge))
		_:  # dragón: escamas grandes
			var border := 1.0 - smoothstep(0.05, 0.12, edge)
			var tint := (0.2 + 0.5 * clampf(f1 * 1.2, 0.0, 1.0)) * (1.0 + (r1 - 0.5) * 0.3 * irregular)
			return Vector2(maxf(border, tint), smoothstep(0.03, 0.45, edge))


## Worley: (F1, F2 en celdas, número al azar del más cercano).
static func _f12(p: Vector3, cand: PackedVector4Array, cell: float) -> Vector3:
	var f1 := INF
	var f2 := INF
	var r1 := 0.0
	for k in cand.size():
		var v := cand[k]
		var d := p.distance_squared_to(Vector3(v.x, v.y, v.z))
		if d < f1:
			f2 = f1
			f1 = d
			r1 = v.w
		elif d < f2:
			f2 = d
	return Vector3(sqrt(f1) / cell, sqrt(f2) / cell, r1)


## D20c: venas: los bordes de Worley (F2 − F1 pequeño) a dos escalas. thick (0–1, ruido) engorda o afina los troncos;
## branch (0–1, ruido) enciende las ramas finas solo a trozos (si no, todo sería un panal).
static func _veins(p: Vector3, cand: PackedVector4Array, fine: PackedVector4Array, cell: float, fine_cell: float,
		thick: float, branch: float, irregular: float) -> Vector2:
	var trunk_edge := _f12(p, cand, cell)
	var width := 0.035 + 0.05 * clampf(0.5 + (thick - 0.5) * (1.0 + 2.0 * irregular), 0.0, 1.0)
	var trunk := 1.0 - smoothstep(width, width + 0.03, trunk_edge.y - trunk_edge.x)
	var fine_edge := _f12(p, fine, fine_cell)
	var twig := (1.0 - smoothstep(0.05, 0.1, fine_edge.y - fine_edge.x)) * smoothstep(0.45, 0.6, branch)
	var vein := maxf(trunk, twig * 0.8)
	return Vector2(vein, vein)


## D20c: runas: en la celda de Worley más cercana (si su número pasa density), 2–4 trazos sobre una rejilla 3×3 en el
## plano tangente (normal n; «arriba» = Y o, si la piel mira arriba o abajo, Z), girada y escalada con irregular.
static func _rune(p: Vector3, n: Vector3, cand: PackedVector4Array, cell: float, density: float, irregular: float) -> Vector2:
	var best := INF
	var center := Vector4.ZERO
	for k in cand.size():
		var d := p.distance_squared_to(Vector3(cand[k].x, cand[k].y, cand[k].z))
		if d < best:
			best = d
			center = cand[k]
	if center.w >= density:
		return Vector2.ZERO
	var rel := p - Vector3(center.x, center.y, center.z)
	if absf(rel.dot(n)) > 0.5 * cell:  # un centro al otro lado de un brazo o una pierna
		return Vector2.ZERO
	var up := Vector3.UP if absf(n.y) < 0.8 else Vector3.BACK
	var tangent := (up - n * n.dot(up)).normalized()
	var bitangent := n.cross(tangent)
	var id := int(center.w * 16777216.0)
	var angle := (_rand(id, 1, 0, 0) - 0.5) * PI * irregular
	var size := 0.2 * cell * (1.0 + (_rand(id, 2, 0, 0) - 0.5) * 0.6 * irregular)
	var local := Vector2(rel.dot(tangent), rel.dot(bitangent)).rotated(angle) / size
	if absf(local.x) > 1.4 or absf(local.y) > 1.4:
		return Vector2.ZERO
	var near := INF
	for s in 2 + int(_rand(id, 3, 0, 0) * 3.0):
		var from := int(_rand(id, 4, s, 0) * RUNE_GRID)
		var to := int(_rand(id, 5, s, 0) * RUNE_GRID)
		if to == from:
			to = (from + 4) % RUNE_GRID
		near = minf(near, _segment(local, Vector2(from % 3 - 1, floori(from / 3.0) - 1), Vector2(to % 3 - 1, floori(to / 3.0) - 1)))
	var line := 1.0 - smoothstep(0.1, 0.17, near)
	return Vector2(line, line)


## Distancia de q al segmento a–b.
static func _segment(q: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((q - a).dot(ab) / maxf(ab.length_squared(), 1e-9), 0.0, 1.0)
	return q.distance_to(a + ab * t)


## Rayas: u en periodos (fract → raya), w ruido de grosor (el tigre las afina y las corta; la cebra, regulares).
static func _stripes(type: int, u: float, w: float) -> Vector2:
	var phase := absf(fposmod(u, 1.0) - 0.5) * 2.0  # 0 en el centro de la raya
	var half := clampf((w - 0.32) * 1.3, 0.0, 0.5) if type == 3 else 0.42 + 0.16 * (w - 0.5)
	if half <= 0.0:
		return Vector2.ZERO
	var stripe := 1.0 - smoothstep(half - 0.05, half + 0.05, phase)
	return Vector2(stripe, stripe * (1.0 - phase / (half + 0.05)))


## Ruido de valor 3D (0–1), suave.
static func _noise(p: Vector3, seed: int) -> float:
	var cell := p.floor()
	var f := p - cell
	var u := f * f * (Vector3(3.0, 3.0, 3.0) - 2.0 * f)
	var x := int(cell.x)
	var y := int(cell.y)
	var z := int(cell.z)
	var x00 := lerpf(_rand(x, y, z, seed), _rand(x + 1, y, z, seed), u.x)
	var x10 := lerpf(_rand(x, y + 1, z, seed), _rand(x + 1, y + 1, z, seed), u.x)
	var x01 := lerpf(_rand(x, y, z + 1, seed), _rand(x + 1, y, z + 1, seed), u.x)
	var x11 := lerpf(_rand(x, y + 1, z + 1, seed), _rand(x + 1, y + 1, z + 1, seed), u.x)
	return lerpf(lerpf(x00, x10, u.y), lerpf(x01, x11, u.y), u.z)


## Dos octavas (la segunda pesa «detail»); 0–1.
static func _fbm(p: Vector3, seed: int, detail: float) -> float:
	var second := 0.35 * detail
	return (0.65 * _noise(p, seed) + second * _noise(p * 2.07 + Vector3(17.1, 3.3, 9.7), seed + 1)) / (0.65 + second)


## Número al azar fijo (0–1) de una celda entera y una semilla.
static func _rand(x: int, y: int, z: int, seed: int) -> float:
	var h := (x * 73856093) ^ (y * 19349663) ^ (z * 83492791) ^ (seed * 2654435761)
	h = ((h >> 16) ^ h) * 0x45d9f3b
	h = ((h >> 16) ^ h) * 0x45d9f3b
	h = (h >> 16) ^ h
	return float(h & 0xFFFFFF) / 16777216.0


## [r, g, b] sRGB recortado y redondeado (igual al leerlo del JSON); si no vale, el de serie.
static func _color(value: Variant, fallback: Array = DEFAULT["color"]) -> Array:
	if value is Color:
		value = [value.r, value.g, value.b]
	if not (value is Array and value.size() == 3 and value.all(func(v: Variant) -> bool: return _is_number(v))):
		value = fallback
	return value.map(func(v: float) -> float: return snappedf(clampf(v, 0.0, 1.0), DECIMALS))


static func _is_number(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(value)
