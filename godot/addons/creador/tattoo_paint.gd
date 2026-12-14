extends RefCounted
## Paso PO.3a (ruta/pasos/PO3_tatuajes.md §5): pinta los tatuajes en una capa RGBA (sRGB, alfa recto) sobre las UV del
## cuerpo. Cada diseño se proyecta en 3D sobre la malla BASE en reposo (sin formas): por triángulo, así cruza las
## costuras de UV sin romperse, y como queda en UV sigue a la piel con cualquier pose o forma.
## Uso:
##   var layer := TattooPaint.layer(species.mesh, lista)         # Image RGBA8 SIZE²; meta "avisos" y "pintados"
##   (M23: layer(mesh, lista, {}, skin): skin = el color de la piel; los diseños con "tono" lo siguen)
##   TattooPaint.blend(rgb8_bytes, 2048, layer)                   # SkinPaint, para el .glb (cualquier hilo)
## toon_soft mezcla la capa igual que blend(): en lineal, mix(color, capa.rgb, capa.a), solo en la piel.
## D1c (ruta/pasos/D1c_tatuaje_con_clic.md): dónde cae un clic sobre la piel, en zona y sitio del tatuaje:
##   var place := TattooPaint.place_at(TattooPaint.base_of(mesh), library["zonas"], vertice)  # {zona, x, y} o {}

const TattooLibrary := preload("tattoo_library.gd")
const SIZE := 2048  # = GlbExporter.TEXTURE_SIZE (≈ 1270 píxeles por metro de piel, medido en PO.3a)
const FADE := [0.2588, 0.5]  # coseno de 75° y 60°: de ahí hacia el borde del miembro el diseño se apaga (no se estira)
const RAY := [0.015, 0.04]  # metros: el rayo que busca el ancla toca la piel a menos de esto (prueba con el segundo)
const EDGE_PX := 0.75  # un texel cuenta si su centro está a menos de esto (píxeles) de su triángulo
const MIN_ALPHA := 0.002
const MAX_PRINTS := 64  # huellas en caché
const PLACE_DEPTH := 0.05  # D1c (aprobado 2026-12-14): metros; un clic más hondo o más alto que esto respecto al plano del ancla no es de esa zona
const PLACE_REACH := 0.2  # D1c: lo que llegan Horizontal y Vertical (TattooLibrary.clean recorta x e y a ±0,2)

static var _bases := {}  # id de la malla → base
static var _prints := {}  # clave → huella
static var _to_linear := PackedFloat32Array()


## La capa de la lista (ya limpia o no: se limpia). Sin tatuajes, toda transparente.
static func layer(mesh: MeshInstance3D, list: Array, library := {}, skin := Color(0.8, 0.8, 0.8)) -> Image:
	if library.is_empty():
		library = TattooLibrary.shared()
	var data := PackedByteArray()
	data.resize(SIZE * SIZE * 4)
	var warnings := []
	var painted := {}
	var base := base_of(mesh)
	for tattoo: Dictionary in TattooLibrary.clean(list):
		var image := TattooLibrary.design(library, tattoo["biblioteca"], tattoo["diseno"])
		if image == null:
			warnings.append("diseño desconocido: %s/%s" % [tattoo["biblioteca"], tattoo["diseno"]])
			continue
		for mirror: bool in ([false, true] if tattoo["espejo"] else [false]):
			var found := footprint(base, library, tattoo, image, mirror)
			if found.is_empty():
				warnings.append("zona desconocida o sin piel: " + tattoo["zona"])
				continue
			var drawn := tattoo
			var tone := TattooLibrary.entry(library, tattoo["biblioteca"], tattoo["diseno"])
			if tone.has("tono"):  # M23: el color sale de la piel
				drawn = tattoo.duplicate()
				drawn["color"] = TattooLibrary.tone_color(skin, tone["tono"], tone.get("rojo", 0.0))
				drawn["a_color"] = false
			_compose(data, found, drawn, painted)
	_dilate(data, painted)
	var out := Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RGBA8, data)
	out.set_meta("avisos", warnings)
	out.set_meta("pintados", PackedInt32Array(painted.keys()))
	return out


## Mezcla la capa en data (RGB8 sRGB, size²), en lineal, como toon_soft.
static func blend(data: PackedByteArray, size: int, layer: Image) -> void:
	if layer == null:
		return
	var source := layer
	var texels: PackedInt32Array = layer.get_meta("pintados", PackedInt32Array())
	if layer.get_width() != size or layer.get_format() != Image.FORMAT_RGBA8:
		source = layer.duplicate()
		source.convert(Image.FORMAT_RGBA8)
		source.resize(size, size, Image.INTERPOLATE_BILINEAR)
		texels = PackedInt32Array(range(size * size))
	var bytes := source.get_data()
	var lut := _lut()
	for i in texels:
		var a := bytes[4 * i + 3] / 255.0
		if a < MIN_ALPHA:
			continue
		for c in 3:
			data[3 * i + c] = _srgb8(lerpf(lut[data[3 * i + c]], lut[bytes[4 * i + c]], a))


## Base de la malla: posiciones, normales, UV y triángulos de su malla en reposo (sin formas) y los huesos en reposo.
## En caché por malla. (Sin corte por regiones.png: medido en PO.3a, ningún vértice del cuerpo cae fuera de la piel.)
static func base_of(mesh: MeshInstance3D) -> Dictionary:
	var key := mesh.mesh.get_instance_id()
	if _bases.has(key):
		return _bases[key]
	var arrays := mesh.mesh.surface_get_arrays(0)
	var base := {"p": arrays[Mesh.ARRAY_VERTEX], "n": arrays[Mesh.ARRAY_NORMAL], "uv": arrays[Mesh.ARRAY_TEX_UV],
		"tri": arrays[Mesh.ARRAY_INDEX], "bones": {}, "anchors": {}}
	var centers := PackedVector3Array()
	var radii := PackedFloat32Array()
	var tri: PackedInt32Array = base["tri"]
	var p: PackedVector3Array = base["p"]
	for t in range(0, tri.size(), 3):
		var center := (p[tri[t]] + p[tri[t + 1]] + p[tri[t + 2]]) / 3.0
		centers.append(center)
		radii.append(maxf(maxf(center.distance_to(p[tri[t]]), center.distance_to(p[tri[t + 1]])), center.distance_to(p[tri[t + 2]])))
	base["centers"] = centers
	base["radii"] = radii
	var skeleton := mesh.get_node_or_null(mesh.skeleton) as Skeleton3D
	if skeleton != null:
		for i in skeleton.get_bone_count():
			base["bones"][skeleton.get_bone_name(i)] = skeleton.get_bone_global_rest(i).origin
	_bases[key] = base
	return base


## Ancla de una zona: {c, n, u, r} (punto de la piel, normal, arriba y derecha del diseño) o {} si no se encuentra.
static func anchor(base: Dictionary, zones: Dictionary, zone_id: String) -> Dictionary:
	if base["anchors"].has(zone_id):
		return base["anchors"][zone_id]
	var zone: Dictionary = zones.get(zone_id, {})
	var bones: Dictionary = base["bones"]
	var out := {}
	if not zone.is_empty() and bones.has(zone.get("hueso")) and bones.has(zone.get("hasta")):
		var a: Vector3 = bones[zone["hueso"]]
		var b: Vector3 = bones[zone["hasta"]]
		var start := a.lerp(b, float(zone.get("t", 0.5))) + _offset(zone.get("mover"))  # M23: «mover» (m): corre el punto de partida
		var axis := (b - a).normalized()
		var toward := _vector(zone.get("hacia"), Vector3.FORWARD)
		toward = (toward - axis * toward.dot(axis)).normalized()
		var hit := _ray(base, start, toward, RAY[0])
		if hit < 0:
			hit = _ray(base, start, toward, RAY[1])
		if hit >= 0 and zone.get("recto", false):  # M23: cara; el punto sobre el rayo y la normal = la dirección (la malla da una ruidosa)
			var along: float = (base["p"][hit] - start).dot(toward)
			out = {"c": start + toward * along, "n": toward, "u": _vector(zone.get("arriba"), Vector3.UP), "r": Vector3.ZERO}
			out["u"] = (out["u"] - toward * out["u"].dot(toward)).normalized()
			out["r"] = out["u"].cross(toward)
		elif hit >= 0:
			var normal := _normal_near(base, hit)
			var up := _vector(zone.get("arriba"), a - b)
			up = (up - normal * up.dot(normal)).normalized()
			out = {"c": base["p"][hit], "n": normal, "u": up, "r": up.cross(normal)}
	base["anchors"][zone_id] = out
	return out


## D1c: la zona y el sitio (x, y en metros sobre su plano) de un vértice de la malla base; {} si ninguna zona lo
## alcanza. Vale la zona con el punto a ≤ PLACE_REACH en su plano, a ≤ PLACE_DEPTH de él y con la normal a menos de
## 60° de la suya (FADE[1]); gana la de ancla más cercana. El vértice tiene el mismo índice con pose y formas.
static func place_at(base: Dictionary, zones: Dictionary, vertex: int) -> Dictionary:
	if vertex < 0 or vertex >= base["p"].size():
		return {}
	var p: Vector3 = base["p"][vertex]
	var normal: Vector3 = base["n"][vertex]
	var out := {}
	var best := INF
	for zone_id: String in zones:
		var frame := anchor(base, zones, zone_id)
		if frame.is_empty():
			continue
		var d: Vector3 = p - frame["c"]
		var x: float = d.dot(frame["r"])
		var y: float = d.dot(frame["u"])
		if absf(d.dot(frame["n"])) > PLACE_DEPTH or absf(x) > PLACE_REACH or absf(y) > PLACE_REACH \
				or normal.dot(frame["n"]) < FADE[1] or d.length() >= best:
			continue
		best = d.length()
		out = {"zona": zone_id, "x": x, "y": y}
	return out


## Huella de un tatuaje (o de su copia en espejo): texels, color del diseño y cobertura. {} si no hay zona.
static func footprint(base: Dictionary, library: Dictionary, tattoo: Dictionary, image: Image, mirror: bool) -> Dictionary:
	var zone: String = TattooLibrary.mirror_zone(tattoo["zona"]) if mirror else tattoo["zona"]
	var key := str([base["p"].size(), tattoo["biblioteca"], tattoo["diseno"], zone, tattoo["x"],
		tattoo["y"], tattoo["giro"], tattoo["tamano"], mirror, image.get_instance_id()])
	if _prints.has(key):
		return _prints[key]
	var frame := anchor(base, library.get("zonas", {}), zone)
	if frame.is_empty():
		return {}
	var side := -1.0 if mirror else 1.0
	var center: Vector3 = frame["c"] + frame["r"] * tattoo["x"] * side + frame["u"] * tattoo["y"]
	var turn := deg_to_rad(tattoo["giro"] * side)
	var width: float = tattoo["tamano"]
	var height: float = width * image.get_height() / image.get_width()
	var job := {"base": base, "center": center, "frame": frame, "cos": cos(turn), "sin": sin(turn), "w": width, "h": height,
		"depth": 0.5 * maxf(width, height) + 0.02, "bytes": image.get_data(), "iw": image.get_width(), "ih": image.get_height(),
		"flip": mirror, "seen": PackedByteArray(), "idx": PackedInt32Array(), "rgba": PackedColorArray(),
		"cover": PackedFloat32Array()}
	job["seen"].resize(SIZE * SIZE)
	var reach := 0.5 * Vector2(width, height).length() + 0.01
	var centers: PackedVector3Array = base["centers"]
	var radii: PackedFloat32Array = base["radii"]
	var normals: PackedVector3Array = base["n"]
	var tri: PackedInt32Array = base["tri"]
	var n: Vector3 = frame["n"]
	for k in centers.size():
		if centers[k].distance_to(center) > reach + radii[k]:
			continue
		if maxf(maxf(normals[tri[3 * k]].dot(n), normals[tri[3 * k + 1]].dot(n)), normals[tri[3 * k + 2]].dot(n)) <= FADE[0]:
			continue
		_raster(job, tri[3 * k], tri[3 * k + 1], tri[3 * k + 2])
	var out := {"idx": job["idx"], "rgba": job["rgba"], "cover": job["cover"]}
	if _prints.size() >= MAX_PRINTS:
		_prints.clear()
	_prints[key] = out
	return out


## Los texels del triángulo (i0, i1, i2) en UV que caen dentro del diseño.
static func _raster(job: Dictionary, i0: int, i1: int, i2: int) -> void:
	var base: Dictionary = job["base"]
	var uv: PackedVector2Array = base["uv"]
	var a := uv[i0] * SIZE
	var b := uv[i1] * SIZE
	var c := uv[i2] * SIZE
	var area := (b - a).cross(c - a)
	if absf(area) < 1e-9:
		return
	var heights := Vector3(absf(area) / maxf((c - b).length(), 1e-6), absf(area) / maxf((a - c).length(), 1e-6),
		absf(area) / maxf((b - a).length(), 1e-6))
	var x0 := maxi(0, floori(minf(minf(a.x, b.x), c.x) - EDGE_PX))
	var x1 := mini(SIZE - 1, ceili(maxf(maxf(a.x, b.x), c.x) + EDGE_PX))
	var y0 := maxi(0, floori(minf(minf(a.y, b.y), c.y) - EDGE_PX))
	var y1 := mini(SIZE - 1, ceili(maxf(maxf(a.y, b.y), c.y) + EDGE_PX))
	var points: PackedVector3Array = base["p"]
	var normals: PackedVector3Array = base["n"]
	var frame: Dictionary = job["frame"]
	var seen: PackedByteArray = job["seen"]
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var index := y * SIZE + x
			if seen[index]:
				continue
			var q := Vector2(x + 0.5, y + 0.5)
			var l1 := (q - a).cross(c - a) / area
			var l2 := (b - a).cross(q - a) / area
			var l0 := 1.0 - l1 - l2
			if minf(minf(l0 * heights.x, l1 * heights.y), l2 * heights.z) < -EDGE_PX:
				continue
			var point := points[i0] * l0 + points[i1] * l1 + points[i2] * l2
			var rel: Vector3 = point - job["center"]
			if absf(rel.dot(frame["n"])) > job["depth"]:
				continue
			var normal := (normals[i0] * l0 + normals[i1] * l1 + normals[i2] * l2).normalized()
			var fade := smoothstep(FADE[0], FADE[1], normal.dot(frame["n"]))
			if fade <= 0.0:
				continue
			var lx: float = rel.dot(frame["r"])
			var ly: float = rel.dot(frame["u"])
			var s: float = (lx * job["cos"] + ly * job["sin"]) / job["w"] + 0.5
			var t: float = 0.5 - (-lx * job["sin"] + ly * job["cos"]) / job["h"]
			if s < 0.0 or s > 1.0 or t < 0.0 or t > 1.0:
				continue
			if job["flip"]:
				s = 1.0 - s
			var color := _sample(job, s, t)
			if color.a * fade < MIN_ALPHA:
				continue
			seen[index] = 1
			job["idx"].append(index)
			job["rgba"].append(color)
			job["cover"].append(fade)


## Bilineal en los bytes RGBA8 del diseño (s, t de 0 a 1; t hacia abajo).
static func _sample(job: Dictionary, s: float, t: float) -> Color:
	var bytes: PackedByteArray = job["bytes"]
	var w: int = job["iw"]
	var h: int = job["ih"]
	var fx := clampf(s * w - 0.5, 0.0, w - 1.0)
	var fy := clampf(t * h - 0.5, 0.0, h - 1.0)
	var x0 := floori(fx)
	var y0 := floori(fy)
	var x1 := mini(x0 + 1, w - 1)
	var y1 := mini(y0 + 1, h - 1)
	var dx := fx - x0
	var dy := fy - y0
	var out := Color(0, 0, 0, 0)
	for corner: Array in [[x0, y0, (1.0 - dx) * (1.0 - dy)], [x1, y0, dx * (1.0 - dy)], [x0, y1, (1.0 - dx) * dy], [x1, y1, dx * dy]]:
		var k: int = 4 * (corner[1] * w + corner[0])
		var weight: float = corner[2] * bytes[k + 3] / 255.0
		out.r += bytes[k] / 255.0 * weight
		out.g += bytes[k + 1] / 255.0 * weight
		out.b += bytes[k + 2] / 255.0 * weight
		out.a += weight
	if out.a > 0.0:
		out.r /= out.a
		out.g /= out.a
		out.b /= out.a
	return out


## Pone una huella encima de la capa («sobre», en lineal; el último tatuaje queda encima).
static func _compose(data: PackedByteArray, found: Dictionary, tattoo: Dictionary, painted: Dictionary) -> void:
	var lut := _lut()
	var ink: Array = tattoo["color"]
	var own: bool = tattoo["a_color"]
	var opacity: float = tattoo["opacidad"]
	var idx: PackedInt32Array = found["idx"]
	var rgba: PackedColorArray = found["rgba"]
	var cover: PackedFloat32Array = found["cover"]
	for k in idx.size():
		var a := rgba[k].a * cover[k] * opacity
		if a < MIN_ALPHA:
			continue
		var i := 4 * idx[k]
		var old := data[i + 3] / 255.0
		var out := a + old * (1.0 - a)
		var source := [rgba[k].r, rgba[k].g, rgba[k].b] if own else ink
		for c in 3:
			var lin := (_srgb_to_linear(source[c]) * a + lut[data[i + c]] * old * (1.0 - a)) / out
			data[i + c] = _srgb8(lin)
		data[i + 3] = clampi(roundi(out * 255.0), 0, 255)
		painted[idx[k]] = true


## Un texel de borde a cada lado de lo pintado toma su color (alfa 0): el filtro de la GPU no oscurece el borde.
static func _dilate(data: PackedByteArray, painted: Dictionary) -> void:
	for index: int in painted:
		var x := index % SIZE
		var y := index / SIZE
		for offset: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx := x + offset.x
			var ny := y + offset.y
			if nx < 0 or ny < 0 or nx >= SIZE or ny >= SIZE:
				continue
			var j := 4 * (ny * SIZE + nx)
			if data[j + 3] == 0:
				data[j] = data[4 * index]
				data[j + 1] = data[4 * index + 1]
				data[j + 2] = data[4 * index + 2]


static func _ray(base: Dictionary, start: Vector3, toward: Vector3, radius: float) -> int:
	var points: PackedVector3Array = base["p"]
	var normals: PackedVector3Array = base["n"]
	var best := -1
	var best_along := INF
	for i in points.size():
		var rel := points[i] - start
		var along := rel.dot(toward)
		if along <= 0.0 or along >= best_along or normals[i].dot(toward) < 0.2:
			continue
		if (rel - toward * along).length_squared() <= radius * radius:
			best = i
			best_along = along
	return best


static func _normal_near(base: Dictionary, hit: int) -> Vector3:
	var points: PackedVector3Array = base["p"]
	var normals: PackedVector3Array = base["n"]
	var sum := Vector3.ZERO
	for i in points.size():
		if points[i].distance_squared_to(points[hit]) < 0.0004:  # 2 cm
			sum += normals[i]
	return sum.normalized() if sum.length() > 0.0 else normals[hit]


static func _offset(value: Variant) -> Vector3:
	return Vector3(value[0], value[1], value[2]) if value is Array and value.size() == 3 else Vector3.ZERO


static func _vector(value: Variant, fallback: Vector3) -> Vector3:
	if value is Array and value.size() == 3:
		return Vector3(value[0], value[1], value[2]).normalized()
	return fallback.normalized()


static func _lut() -> PackedFloat32Array:
	if _to_linear.is_empty():
		for i in 256:
			_to_linear.append(_srgb_to_linear(i / 255.0))
	return _to_linear


static func _srgb_to_linear(v: float) -> float:
	return v / 12.92 if v <= 0.04045 else pow((v + 0.055) / 1.055, 2.4)


static func _srgb8(linear: float) -> int:
	var v := clampf(linear, 0.0, 1.0)
	v = v * 12.92 if v <= 0.0031308 else 1.055 * pow(v, 1.0 / 2.4) - 0.055
	return clampi(roundi(v * 255.0), 0, 255)
