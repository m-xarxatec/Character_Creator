extends SceneTree
## Paso MP.0: compara las formas de una pieza (.glb) con las que se calculan desde su mapa (.mapa) y el cuerpo
## (ruta/pasos/mp_mapa_cuerpo.md §5.2, §5.4 y §5.5). Bucles simples, sin hilos. No cambia nada.
## Uso (desde la raíz): (ulimit -v 4000000; timeout 300 godot --headless --path godot -s <ruta absoluta>/comparar_mapa.gd
##   -- <pieza.glb> <pieza.mapa> [<pieza_sin_formas.glb>])
## Normales de la piel para la altura: B-a, las de Godot (las formas del cuerpo traen las suyas); B-b, recalculadas
## como el generador (sud.vertex_normals sobre la piel soldada a 1e-6 m), solo en las caras que tocan las anclas.

const SpeciesDataScript := preload("res://addons/creador/species_data.gd")  # sin la caché de clases
const FORMA_MAX_MM := 0.1      # PROVISIONAL (ficha §1.2)
const HUELLA_MAX_MM := 0.01    # PROVISIONAL (ficha §5.5.4)
const SPARSE_MIN := 0.0002     # m: write_glb (add_sparse) guarda a 0 los vértices que se mueven menos
const SPARSE_DENSE := 0.6      # …salvo si se mueven más de esta parte: entonces la forma va entera
const FILO := 0.000001         # m: un vértice a ≤ 1 µm de su umbral cuenta como igual (aprobado por el responsable, MP.0)
const WELD := 0.000001
const MOVE_EPS := 1e-9
const LIST_MAX := 25

var fails := 0
var body_b: PackedVector3Array
var body_n: PackedVector3Array
var body_shapes: Array
var body_names: PackedStringArray
var piece_p: PackedVector3Array
var map: Dictionary
var weld: PackedInt32Array          # vértice del .glb del cuerpo → vértice soldado
var weld_first: PackedInt32Array    # vértice soldado → su primer vértice del .glb
var region: PackedInt32Array        # vértices (del .glb) de las caras que tocan las anclas
var faces: PackedInt32Array         # esas caras, en vértices soldados (sin degeneradas)
var anchors: PackedInt32Array       # anclas con peso > 0
var orient := 1.0                   # -1 si Godot invierte el orden de los triángulos


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		print("Uso: ... -- <pieza.glb> <pieza.mapa> [<pieza_sin_formas.glb>]")
		quit(1)
		return
	var species := SpeciesDataScript.new()
	if species.load_folder("res://datos/humana"):
		_check(false, species.error)
		return _finish()
	var piece := _load_piece(args[0])
	map = read_map(args[1])
	_check(map["error"] == "", "mapa leído %s" % map["error"])
	if piece == null or map["error"] != "":
		return _finish()
	_measure_basics(species.mesh, piece, args)
	if _check(map["vertices"] == piece_p.size() and map["vertices_cuerpo"] == body_b.size(), "vértices del mapa"):
		_measure_print()
		_prepare_weld(species.mesh.mesh as ArrayMesh)
		_compare_all(piece.mesh as ArrayMesh)
	_finish()


func _check(ok: bool, what: String) -> bool:
	print(("  bien  " if ok else "  FALLO ") + what)
	fails += 0 if ok else 1
	return ok


func _finish() -> void:
	print("RESULTADO: TODO BIEN" if fails == 0 else "RESULTADO: %d FALLOS" % fails)
	quit()


func _load_piece(path: String) -> MeshInstance3D:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if not _check(doc.append_from_file(path, state) == OK, "pieza leída"):
		return null
	var meshes := doc.generate_scene(state).find_children("*", "MeshInstance3D", true, false)
	return meshes[0] if _check(meshes.size() == 1, "una malla en la pieza") else null


## Lee el .mapa v1 (§5.1): {"error": ""…} o {"error": "motivo"}.
static func read_map(path: String) -> Dictionary:
	var b := FileAccess.get_file_as_bytes(path)
	if b.size() < 36 or b.slice(0, 4).get_string_from_ascii() != "GMMP":
		return {"error": "no es un .mapa"}
	var m := {"error": "", "version": b.decode_u16(4), "k": b.decode_u16(6), "vertices": b.decode_u32(8),
		"vertices_cuerpo": b.decode_u32(12), "flags": b.decode_u32(16), "umbral_previo": b.decode_float(20),
		"umbral_final": b.decode_float(24), "huella": Vector2(b.decode_float(28), b.decode_float(32))}
	var n: int = m["vertices"]
	var nk: int = n * int(m["k"])
	var extra := (int(m["flags"]) & 1) + (int(m["flags"]) >> 1 & 1)
	if m["version"] != 1 or m["k"] < 1 or m["k"] > 8 or b.size() != 36 + 8 * nk + 4 * n * extra:
		return {"error": "versión, k o tamaño mal"}
	m["ids"] = b.slice(36, 36 + 4 * nk).to_int32_array()
	m["pesos"] = b.slice(36 + 4 * nk, 36 + 8 * nk).to_float32_array()
	var at := 36 + 8 * nk
	m["alturas"] = PackedFloat32Array()
	m["minimos"] = PackedFloat32Array()
	for bit: int in [0, 1]:
		if int(m["flags"]) >> bit & 1:
			m["alturas" if bit == 0 else "minimos"] = b.slice(at, at + 4 * n).to_float32_array()
			at += 4 * n
	return m


func _measure_basics(body: MeshInstance3D, piece: MeshInstance3D, args: PackedStringArray) -> void:
	var bm := body.mesh as ArrayMesh
	var pm := piece.mesh as ArrayMesh
	var arrays := bm.surface_get_arrays(0)
	body_b = arrays[Mesh.ARRAY_VERTEX]
	body_n = arrays[Mesh.ARRAY_NORMAL]
	body_shapes = bm.surface_get_blend_shape_arrays(0)
	for s in bm.get_blend_shape_count():
		body_names.append(bm.get_blend_shape_name(s))
	piece_p = pm.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	print("MEDIDA superficies: cuerpo %d, pieza %d" % [bm.get_surface_count(), pm.get_surface_count()])
	print("MEDIDA modo_formas: cuerpo %d, pieza %d" % [bm.blend_shape_mode, pm.blend_shape_mode])
	print("MEDIDA vertices_pieza: %d (mapa %d); vertices_cuerpo: %d (mapa %d); k: %d; flags: %d" % [piece_p.size(),
		map["vertices"], body_b.size(), map["vertices_cuerpo"], map["k"], map["flags"]])
	print("MEDIDA umbrales: previo %.4f, final %.4f" % [map["umbral_previo"], map["umbral_final"]])
	_check(pm.get_surface_count() == 1 and bm.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_NORMALIZED
		and pm.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_NORMALIZED, "una superficie y formas en posiciones absolutas")
	_check(piece.transform.is_equal_approx(Transform3D.IDENTITY), "la pieza está en el origen")
	print("MEDIDA normales_forma_grados: pieza %.3f, cuerpo %.3f (máximo entre la normal de cada forma y la de reposo)"
		% [_shape_normal_angle(pm), _shape_normal_angle(bm)])
	var sizes := []
	for path in [args[0], args[2] if args.size() > 2 else "", args[1]]:
		sizes.append(FileAccess.get_file_as_bytes(path).size() / 1e6 if path != "" else -1.0)
	print("MEDIDA tamano_mb: glb %.2f, glb sin formas %.2f, mapa %.2f, sin formas + mapa %.2f" % [sizes[0], sizes[1],
		sizes[2], sizes[1] + sizes[2]])


## Punto A: ¿qué normales pone Godot a las formas? (0 = copia las de reposo).
static func _shape_normal_angle(mesh: ArrayMesh) -> float:
	var n0: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	var worst := 0.0
	for shape: Array in mesh.surface_get_blend_shape_arrays(0):
		var ns: PackedVector3Array = shape[Mesh.ARRAY_NORMAL]
		for i in mini(ns.size(), n0.size()):
			worst = maxf(worst, rad_to_deg(n0[i].angle_to(ns[i])))
	return worst


func _measure_print() -> void:
	var total := 0.0
	var worst := 0.0
	for i in piece_p.size():
		var d := piece_p[i].distance_to(_mix(body_b, i))
		total += d
		worst = maxf(worst, d)
	var got := Vector2(total / piece_p.size(), worst)
	var dif := maxf(absf(got.x - map["huella"].x), absf(got.y - map["huella"].y)) * 1000.0
	print("MEDIDA huella_mm: mapa (%.4f, %.4f), Godot (%.4f, %.4f)" % [map["huella"].x * 1000, map["huella"].y * 1000,
		got.x * 1000, got.y * 1000])
	print("MEDIDA huella_dif_mm: %.6f" % dif)
	_check(dif <= HUELLA_MAX_MM, "huella (≤ %.2f mm)" % HUELLA_MAX_MM)


## Σ_j w_ij · values[id_ij]
func _mix(values: PackedVector3Array, i: int) -> Vector3:
	var k: int = map["k"]
	var out := Vector3.ZERO
	for j in k:
		var w: float = map["pesos"][i * k + j]
		if w > 0.0:
			out += values[map["ids"][i * k + j]] * w
	return out


func _prepare_weld(bm: ArrayMesh) -> void:
	var first := {}
	weld.resize(body_b.size())
	for v in body_b.size():
		var p := body_b[v]
		var key := Vector3i(roundi(p.x / WELD), roundi(p.y / WELD), roundi(p.z / WELD))
		if not first.has(key):
			first[key] = weld_first.size()
			weld_first.append(v)
		weld[v] = first[key]
	var is_anchor := {}
	for i in (map["ids"] as PackedInt32Array).size():
		if map["pesos"][i] > 0.0 and not is_anchor.has(weld[map["ids"][i]]):
			is_anchor[weld[map["ids"][i]]] = true
			anchors.append(map["ids"][i])
	var idx: PackedInt32Array = bm.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
	var in_region := {}
	for t in idx.size() / 3:
		var a := weld[idx[3 * t]]
		var b := weld[idx[3 * t + 1]]
		var c := weld[idx[3 * t + 2]]
		if a == b or b == c or a == c or not (is_anchor.has(a) or is_anchor.has(b) or is_anchor.has(c)):
			continue
		faces.append_array([a, b, c])
		for v in [idx[3 * t], idx[3 * t + 1], idx[3 * t + 2]]:
			in_region[v] = true
	region = PackedInt32Array(in_region.keys())
	var nw := _welded_normals(body_b)
	var dot := 0.0
	for j in anchors:
		dot += nw[j].dot(body_n[j])
	orient = 1.0 if dot >= 0.0 else -1.0
	print("MEDIDA soldadura: %d vértices soldados, %d anclas, %d caras, orientación %+d" % [weld_first.size(),
		anchors.size(), faces.size() / 3, int(orient)])


## Normales como sud.vertex_normals (suma de productos vectoriales, piel soldada), en los vértices del .glb.
func _welded_normals(pos: PackedVector3Array) -> PackedVector3Array:
	var acc := PackedVector3Array()
	acc.resize(weld_first.size())
	for t in faces.size() / 3:
		var p0 := pos[weld_first[faces[3 * t]]]
		var fn := (pos[weld_first[faces[3 * t + 1]]] - p0).cross(pos[weld_first[faces[3 * t + 2]]] - p0)
		for c in 3:
			acc[faces[3 * t + c]] += fn
	var out := PackedVector3Array()
	out.resize(pos.size())
	for j in pos.size():
		out[j] = acc[weld[j]].normalized() * orient
	return out


## {nombre: PackedVector3Array de desplazamientos}, con la cuenta del §5.2 y las normales B-a o B-b.
func _compute(option: String) -> Dictionary:
	var out := {}
	var n0 := body_n if option == "B-a" else _welded_normals(body_b)
	for s in body_shapes.size():
		var shape: PackedVector3Array = body_shapes[s][Mesh.ARRAY_VERTEX]
		if not _region_moves(shape, body_shapes[s][Mesh.ARRAY_NORMAL] if option == "B-a" else null):
			continue
		var ns: PackedVector3Array = body_shapes[s][Mesh.ARRAY_NORMAL] if option == "B-a" else _welded_normals(shape)
		var delta := _shape_delta(shape, n0, ns)
		if not delta.is_empty():
			out[body_names[s]] = delta
	return out


func _region_moves(shape: PackedVector3Array, ns: Variant) -> bool:
	for v in region:
		if not shape[v].is_equal_approx(body_b[v]) and shape[v].distance_to(body_b[v]) > MOVE_EPS:
			return true
		if ns != null and (ns as PackedVector3Array)[v].distance_to(body_n[v]) > MOVE_EPS:
			return true
	return false


func _shape_delta(shape: PackedVector3Array, n0: PackedVector3Array, ns: PackedVector3Array) -> PackedVector3Array:
	var n := piece_p.size()
	var delta := PackedVector3Array()
	delta.resize(n)
	var top := 0.0
	for i in n:
		delta[i] = _mix(shape, i) - _mix(body_b, i)
		top = maxf(top, _abs_max(delta[i]))
	if top < map["umbral_previo"]:
		return PackedVector3Array()
	var heights: PackedFloat32Array = map["alturas"]
	var mins: PackedFloat32Array = map["minimos"]
	top = 0.0
	for i in n:
		if not heights.is_empty():
			delta[i] += (_mix(ns, i).normalized() - _mix(n0, i).normalized()) * heights[i]
		if not mins.is_empty() and delta[i].length() < mins[i]:
			delta[i] = Vector3.ZERO
		top = maxf(top, _abs_max(delta[i]))
	return PackedVector3Array() if top < map["umbral_final"] else delta


static func _abs_max(v: Vector3) -> float:
	return maxf(absf(v.x), maxf(absf(v.y), absf(v.z)))


## Como add_sparse de write_glb: a 0 los vértices que se mueven ≤ 0,2 mm, salvo si la forma va entera.
static func _as_sparse(delta: PackedVector3Array) -> PackedVector3Array:
	var moving := 0
	for d in delta:
		moving += 1 if _abs_max(d) > SPARSE_MIN else 0
	if moving > SPARSE_DENSE * delta.size():
		return delta
	var out := delta.duplicate()
	for i in out.size():
		if _abs_max(out[i]) <= SPARSE_MIN:
			out[i] = Vector3.ZERO
	return out


func _compare_all(pm: ArrayMesh) -> void:
	var own := {}
	var arrays := pm.surface_get_blend_shape_arrays(0)
	for s in arrays.size():
		var d := PackedVector3Array()
		var shape: PackedVector3Array = arrays[s][Mesh.ARRAY_VERTEX]
		for i in shape.size():
			d.append(shape[i] - piece_p[i])
		own[pm.get_blend_shape_name(s)] = d
	var good := false
	for option in ["B-a", "B-b"]:
		var t0 := Time.get_ticks_msec()
		var calc := _compute(option)
		print("MEDIDA tiempo_s %s: %.2f" % [option, (Time.get_ticks_msec() - t0) / 1000.0])
		var bad := _compare(option, calc, own, false)
		var bad_sparse := _compare(option, calc, own, true)
		good = good or bad == 0 or bad_sparse == 0
	_check(good, "alguna opción de B deja formas_mal = 0 (exacta o como la guarda write_glb)")


## Devuelve formas_mal; con sparse, compara la forma calculada guardada como la guarda write_glb.
func _compare(option: String, calc: Dictionary, own: Dictionary, sparse: bool) -> int:
	var tag := "%s%s" % [option, " dispersa" if sparse else ""]
	var bad: Array[String] = []
	var worst := 0.0
	var edge := 0
	for name: String in calc:
		if not own.has(name):
			continue
		var d: PackedVector3Array = _as_sparse(calc[name]) if sparse else calc[name]
		var err := 0.0
		for i in d.size():
			var e := d[i].distance_to(own[name][i])
			if e * 1000.0 > FORMA_MAX_MM and _on_edge(i, d[i], own[name][i], sparse):
				edge += 1
			else:
				err = maxf(err, e)
		worst = maxf(worst, err)
		if err * 1000.0 > FORMA_MAX_MM:
			bad.append("%s %.3f" % [name, err * 1000.0])
	print("MEDIDA formas %s: glb %d, calculadas %d, en las dos %d; error máx %.4f mm; vertices_filo %d" % [tag,
		own.size(), calc.size(), calc.keys().filter(func(k: String) -> bool: return own.has(k)).size(), worst * 1000.0,
		edge])
	print("MEDIDA formas_mal %s: %d %s" % [tag, bad.size(), bad.slice(0, LIST_MAX)])
	if not sparse:
		print("MEDIDA solo_glb %s: %s" % [tag, _only(own, calc)])
		print("MEDIDA solo_mapa %s: %s" % [tag, _only(calc, own)])
	return bad.size()


## Vértice en el filo (aprobado por el responsable, MP.0): uno de los dos lados está quieto y el otro se mueve a ≤ FILO
## de su umbral (su minimo, por la longitud; o, como lo guarda write_glb, el corte SPARSE_MIN, por la componente mayor).
func _on_edge(i: int, a: Vector3, b: Vector3, sparse: bool) -> bool:
	if (a == Vector3.ZERO) == (b == Vector3.ZERO):
		return false
	var moved := b if a == Vector3.ZERO else a
	var mins: PackedFloat32Array = map["minimos"]
	return (not mins.is_empty() and absf(moved.length() - mins[i]) <= FILO) \
		or (sparse and absf(_abs_max(moved) - SPARSE_MIN) <= FILO)


## Las formas de a que no están en b, con su máximo en mm (máximo LIST_MAX).
static func _only(a: Dictionary, b: Dictionary) -> String:
	var out: Array[String] = []
	var top := 0.0
	for name: String in a:
		if b.has(name):
			continue
		var m := 0.0
		for d: Vector3 in a[name]:
			m = maxf(m, d.length())
		top = maxf(top, m)
		out.append("%s %.3f" % [name, m * 1000.0])
	return "%d, máx %.3f mm %s" % [out.size(), top * 1000.0, out.slice(0, LIST_MAX)]
