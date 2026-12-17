extends SceneTree
# Paso MP.1a: BodyFit (ficha ruta/pasos/mp_mapa_cuerpo.md §6). Con piezas sintéticas de mapa_fixtures.gd (parche,
# tela y tela con mínimos): 1) las formas calculadas son las de una referencia con bucles simples sobre todas las formas;
# 2) una forma propia con el nombre de una del cuerpo sale tal cual; 3) los mapas que no casan se rechazan y la pieza no
# cambia; 4) dos fit dan lo mismo; 5) tiempo con 4 hilos (también la primera, con la caché), caché y memoria;
# 6) con el preset Femenino, la pieza horneada sigue al cuerpo como la referencia horneada. Sin ventana.
# Uso: (ulimit -v 4000000; timeout 300 godot --headless --path godot -s ../pruebas/godot/probar_mapa_cuerpo.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')
# Que detecta el fallo: (a) en BodyFit._prepare, solo la primera ancla (for j in 1) → falla la 1 con la tela; (b) en
# _replace_mesh, quitar «and not own.has(names[s])» → falla la 2 (Godot renombra la repetida: sale una forma de más); (c) en fit, quitar _check_arrays → falla la 3; (d) en
# _shape_delta, «-=» en la altura → falla la 1 con el parche; (e) en _build_cache, c["sign"] = 1.0 → falla la 1 con el parche.

const EXACTA_MAX_M := 0.000001   # PROVISIONAL
const FIT_MAX_S := 1.0           # PROVISIONAL: con prendas reales (MP.2); la tela sintética falla por encima de 2 ×
const FOLLOW_MAX_MM := 0.1       # PROVISIONAL
const MOVED_MIN_MM := 1.0        # PROVISIONAL: que el preset mueve la pieza (si no, la comparación no prueba nada)
const CACHE_MAX_MB := 30.0       # PROVISIONAL
const TEMP_MAX_MB := 1.0         # PROVISIONAL: lo que queda en memoria tras quitar la malla calculada
const FILO := 0.000001           # m: un vértice a ≤ 1 µm de su mínimo cuenta como igual (MP.0)
const TIME_THREADS := 4
const WELD := 0.000001
const DIR := "user://probar_mapa_cuerpo"

var failures := 0
var fit_script: GDScript
var species
var fx
var b: PackedVector3Array
var shapes: Array = []
var shape_names: PackedStringArray
var weld := {}                   # vértice del .glb → soldado (como el generador)
var first := PackedInt32Array()  # soldado → su primer vértice
var sign_n := 1.0


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	fit_script = load("res://addons/creador/body_fit.gd")
	species = load("res://addons/creador/species_data.gd").new()
	if species.load_folder("res://datos/humana"):
		print("ERROR: ", species.error)
		return quit(1)
	fx = load(get_script().resource_path.get_base_dir().path_join("mapa_fixtures.gd")).new(species.mesh)
	_prepare_reference()
	var cases := {"parche": fx.patch(), "tela": fx.cloth(), "tela con mínimos": fx.cloth(3000, true)}
	for label: String in cases:
		_check_reference(label, cases[label])
	_check_priority(cases["tela"])
	_check_rejects(cases["tela"], cases["parche"])
	_check_repeat(cases["tela"])
	await _check_time()
	_check_follow(cases)
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _map_path(label: String) -> String:
	return DIR.path_join(label.replace(" ", "_") + ".mapa")


func _fit(piece: Dictionary, label: String) -> MeshInstance3D:
	fx.write_map(_map_path(label), piece)
	var mesh: MeshInstance3D = fx.mesh_of(piece)
	# D22b: la referencia MP.1a es la cuenta sin holgura (la tela sintética, de 0 a 5 cm, ahora se suavizaría); el
	# tiempo (_check_time) se sigue midiendo con holgura.
	var error: String = fit_script.fit_file(mesh, species.mesh, _map_path(label), "", false)
	check("%s: fit sin error" % label, error == "", error)
	return mesh


# ---------------- 1. referencia ----------------
func _prepare_reference() -> void:
	var bm := species.mesh.mesh as ArrayMesh
	var arrays := bm.surface_get_arrays(0)
	b = arrays[Mesh.ARRAY_VERTEX]
	for shape: Array in bm.surface_get_blend_shape_arrays(0):
		shapes.append(shape[Mesh.ARRAY_VERTEX])
	for s in bm.get_blend_shape_count():
		shape_names.append(bm.get_blend_shape_name(s))
	var seen := {}
	for v in b.size():
		var key := Vector3i(roundi(b[v].x / WELD), roundi(b[v].y / WELD), roundi(b[v].z / WELD))
		if not seen.has(key):
			seen[key] = first.size()
			first.append(v)
		weld[v] = seen[key]
	var all := {}
	for r in first.size():
		all[r] = true
	var normals := _welded_normals(b, _faces_touching(all), 1.0)
	var godot_n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var dot := 0.0
	for r: int in normals:
		dot += (normals[r] as Vector3).dot(godot_n[first[r]])
	sign_n = -1.0 if dot < 0.0 else 1.0


## Caras soldadas (sin degeneradas) con algún vértice en anchors.
func _faces_touching(anchors: Dictionary) -> PackedInt32Array:
	var index: PackedInt32Array = (species.mesh.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_INDEX]
	var out := PackedInt32Array()
	for t in index.size() / 3:
		var f := [weld[index[3 * t]], weld[index[3 * t + 1]], weld[index[3 * t + 2]]]
		if f[0] != f[1] and f[1] != f[2] and f[0] != f[2] and (anchors.has(f[0]) or anchors.has(f[1]) or anchors.has(f[2])):
			out.append_array(f)
	return out


## {soldado: normal} en los vértices de las caras dadas, con las posiciones pos (del .glb).
func _welded_normals(pos: PackedVector3Array, faces: PackedInt32Array, factor: float) -> Dictionary:
	var acc := {}
	for t in faces.size() / 3:
		var p0 := pos[first[faces[3 * t]]]
		var fn := (pos[first[faces[3 * t + 1]]] - p0).cross(pos[first[faces[3 * t + 2]]] - p0)
		for c in 3:
			acc[faces[3 * t + c]] = acc.get(faces[3 * t + c], Vector3.ZERO) + fn
	for r: int in acc:
		acc[r] = (acc[r] as Vector3).normalized() * factor
	return acc


## La cuenta del §5.2 con bucles simples sobre todas las formas: {nombre: posiciones absolutas} de las que se crean.
func _reference(piece: Dictionary) -> Dictionary:
	var k: int = piece["k"]
	var p: PackedVector3Array = piece["p"]
	var heights: PackedFloat32Array = piece["alturas"]
	var mins: PackedFloat32Array = piece["minimos"]
	var anchors := {}
	for q in piece["ids"].size():
		if piece["w"][q] > 0.0:
			anchors[weld[piece["ids"][q]]] = true
	var faces := _faces_touching(anchors)
	var n0 := _welded_normals(b, faces, sign_n) if not heights.is_empty() else {}
	var out := {}
	for s in shapes.size():
		var shape: PackedVector3Array = shapes[s]
		var delta := PackedVector3Array()
		var top := 0.0
		for i in p.size():
			var a := Vector3.ZERO
			for j in k:
				var id: int = piece["ids"][i * k + j]
				a += (shape[id] - b[id]) * piece["w"][i * k + j]
			delta.append(a)
			top = maxf(top, maxf(absf(a.x), maxf(absf(a.y), absf(a.z))))
		if top < piece["umbral_previo"]:
			continue
		var ns := _welded_normals(shape, faces, sign_n) if not heights.is_empty() else {}
		top = 0.0
		for i in p.size():
			if not heights.is_empty():
				delta[i] += (_mix_normal(piece, ns, i) - _mix_normal(piece, n0, i)) * heights[i]
			if not mins.is_empty() and delta[i].length() < mins[i]:
				delta[i] = Vector3.ZERO
			top = maxf(top, maxf(absf(delta[i].x), maxf(absf(delta[i].y), absf(delta[i].z))))
		if top < piece["umbral_final"] or top == 0.0:
			continue
		for i in p.size():
			delta[i] += p[i]
		out[shape_names[s]] = delta
	return out


func _mix_normal(piece: Dictionary, normals: Dictionary, i: int) -> Vector3:
	var k: int = piece["k"]
	var acc := Vector3.ZERO
	for j in k:
		var w: float = piece["w"][i * k + j]
		if w > 0.0:
			acc += normals[weld[piece["ids"][i * k + j]]] * w
	return acc.normalized()


static func _shapes_of(mesh: ArrayMesh) -> Dictionary:
	var out := {}
	var arrays := mesh.surface_get_blend_shape_arrays(0)
	for s in arrays.size():
		out[String(mesh.get_blend_shape_name(s))] = arrays[s][Mesh.ARRAY_VERTEX]
	return out


func _check_reference(label: String, piece: Dictionary) -> void:
	var got := _shapes_of(_fit(piece, label).mesh)
	var ref := _reference(piece)
	var p: PackedVector3Array = piece["p"]
	var mins: PackedFloat32Array = piece["minimos"]
	var worst := 0.0
	var edge := 0
	for name: String in ref:
		if not got.has(name):
			continue
		for i in p.size():
			var e: float = got[name][i].distance_to(ref[name][i])
			var a: Vector3 = got[name][i] - p[i]
			var r: Vector3 = ref[name][i] - p[i]
			if e > EXACTA_MAX_M and not mins.is_empty() and (a == Vector3.ZERO) != (r == Vector3.ZERO) \
					and absf((r if a == Vector3.ZERO else a).length() - mins[i]) <= FILO:
				edge += 1
			else:
				worst = maxf(worst, e)
	var same_names := got.size() == ref.size() and got.keys().all(func(k: String) -> bool: return ref.has(k))
	print("MEDIDA %s formas_creadas: %d (referencia %d); error máx %.4f µm; vertices_filo %d" % [label, got.size(),
		ref.size(), worst * 1e6, edge])
	check("%s: las mismas formas que la referencia" % label, same_names and not got.is_empty(),
		"solo BodyFit %s, solo referencia %s" % [got.keys().filter(func(x: String) -> bool: return not ref.has(x)).slice(0, 5),
		ref.keys().filter(func(x: String) -> bool: return not got.has(x)).slice(0, 5)])
	check("%s: a ≤ %.1f µm de la referencia" % [label, EXACTA_MAX_M * 1e6], worst <= EXACTA_MAX_M)


# ---------------- 2. prioridad ----------------
func _check_priority(piece: Dictionary) -> void:
	fx.write_map(_map_path("prioridad"), piece)
	var mesh: MeshInstance3D = fx.mesh_of(piece)
	var arrays := (mesh.mesh as ArrayMesh).surface_get_arrays(0)
	var own := PackedVector3Array(arrays[Mesh.ARRAY_VERTEX])
	for i in own.size():
		own[i] += Vector3(0, 0.01, 0)
	var shape := []
	shape.resize(Mesh.ARRAY_MAX)
	shape[Mesh.ARRAY_VERTEX] = own
	shape[Mesh.ARRAY_NORMAL] = arrays[Mesh.ARRAY_NORMAL]
	var with_own := ArrayMesh.new()
	with_own.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED  # como las piezas del glTF
	with_own.add_blend_shape("gender_incr")
	with_own.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [shape])
	mesh.mesh = with_own
	var error: String = fit_script.fit_file(mesh, species.mesh, _map_path("prioridad"), "", false)  # como _fit (D22b)
	var names: Array = range(mesh.mesh.get_blend_shape_count()).map(
		func(s: int) -> String: return String(mesh.mesh.get_blend_shape_name(s)))
	var got := _shapes_of(mesh.mesh)
	check("prioridad: la forma propia «gender_incr» sale tal cual, una sola vez y la primera", error == ""
		and names.count("gender_incr") == 1 and names[0] == "gender_incr" and got["gender_incr"] == own, error)
	var plain := _shapes_of(_fit(piece, "sin propia").mesh)  # Godot renombra las repetidas: se comparan los nombres
	check("prioridad: las mismas formas que sin la propia (ninguna repetida)", names.size() == plain.size()
		and names.all(func(x: String) -> bool: return plain.has(x)), "%d frente a %d" % [names.size(), plain.size()])


# ---------------- 3. rechazos ----------------
func _check_rejects(cloth: Dictionary, patch: Dictionary) -> void:
	var good: PackedByteArray = fx.write_map(_map_path("tela_buena"), cloth)
	var patch_bytes: PackedByteArray = fx.write_map(_map_path("parche_bueno"), patch)
	var n: int = cloth["p"].size()
	var k: int = cloth["k"]
	var swapped := cloth.duplicate(true)
	var far := 0
	for i in n:
		if cloth["p"][i].distance_to(cloth["p"][0]) > cloth["p"][far].distance_to(cloth["p"][0]):
			far = i
	swapped["p"][0] = cloth["p"][far]
	swapped["p"][far] = cloth["p"][0]
	var cases := [
		["otro número de vértices del cuerpo", _edit(good, func(x: PackedByteArray) -> void: x.encode_u32(12, b.size() + 1)), cloth],
		["otro número de vértices de la pieza", patch_bytes, cloth],
		["dos vértices intercambiados (huella)", good, swapped],
		["pesos que suman 0,9", _edit(good, func(x: PackedByteArray) -> void:
			for j in k:
				x.encode_float(36 + 4 * n * k + 4 * j, x.decode_float(36 + 4 * n * k + 4 * j) * 0.9)), cloth],
		["un ancla fuera de rango", _edit(good, func(x: PackedByteArray) -> void: x.encode_s32(36, b.size())), cloth],
		["un NaN en las alturas", _edit(patch_bytes, func(x: PackedByteArray) -> void:
			x.encode_float(36 + 8 * patch["p"].size(), NAN)), patch],
		["archivo cortado", good.slice(0, good.size() - 4), cloth],
		["versión 2", _edit(good, func(x: PackedByteArray) -> void: x.encode_u16(4, 2)), cloth],
		["k = 0", _edit(good, func(x: PackedByteArray) -> void: x.encode_u16(6, 0)), cloth],
		["k = 9", _edit(good, func(x: PackedByteArray) -> void: x.encode_u16(6, 9)), cloth],
	]
	for case: Array in cases:
		var path := _map_path("roto")
		fx.save(path, case[1])
		var mesh: MeshInstance3D = fx.mesh_of(case[2])
		var before: Mesh = mesh.mesh
		var error: String = fit_script.fit_file(mesh, species.mesh, path)
		check("rechaza: %s" % case[0], error != "" and mesh.mesh == before, error)


static func _edit(bytes: PackedByteArray, change: Callable) -> PackedByteArray:
	var out := bytes.duplicate()
	change.call(out)
	return out


# ---------------- 4. determinista ----------------
func _check_repeat(piece: Dictionary) -> void:
	var one := _shapes_of(_fit(piece, "repetir").mesh)
	var two := _shapes_of(_fit(piece, "repetir").mesh)
	check("dos fit seguidos dan lo mismo", one == two and not one.is_empty())


# ---------------- 5. tiempo, caché y memoria ----------------
func _check_time() -> void:
	var piece: Dictionary = fx.cloth8()
	var path := _map_path("tiempo")
	fx.write_map(path, piece)
	var mesh: MeshInstance3D = fx.mesh_of(piece)
	var original: Mesh = mesh.mesh
	fit_script.max_threads = TIME_THREADS
	fit_script.clear_cache()
	var t0 := Time.get_ticks_usec()
	var error: String = fit_script.fit_file(mesh, species.mesh, path)
	var first_s := (Time.get_ticks_usec() - t0) / 1e6
	mesh.mesh = original
	var times := []
	var used := []
	for run in 3:
		var before := _mem()
		t0 = Time.get_ticks_usec()
		fit_script.fit_file(mesh, species.mesh, path)
		times.append((Time.get_ticks_usec() - t0) / 1e6)
		var with_mesh := _mem()
		mesh.mesh = original
		used.append([with_mesh - before, _mem() - before])
	times.sort()
	await process_frame  # MeshBaker suelta las formas del cuerpo
	var with_cache := _mem()
	fit_script.clear_cache()
	var cache_mb := with_cache - _mem()
	fit_script.max_threads = -1
	print("MEDIDA fit_s (%d hilos, %d vértices, k 8, mediana de 3): %.3f %s" % [TIME_THREADS, piece["p"].size(), times[1],
		times])
	print("MEDIDA fit_primera_s (con la caché de sesión): %.3f" % first_s)
	print("MEDIDA cache_mb: %.1f" % cache_mb)
	print("MEDIDA memoria_mb: la malla calculada +%.1f; tras quitarla +%.1f" % [used[2][0], used[2][1]])
	check("tiempo: fit sin error", error == "", error)
	# MP.1b (decidido por el responsable): la tela sintética falla solo por encima de 2 × FIT_MAX_S; el criterio de
	# FIT_MAX_S es el de las prendas reales (jersey con 4 hilos), que se mide en MP.2
	check("tiempo: fit_s ≤ 2 × %.1f s" % FIT_MAX_S, times[1] <= 2.0 * FIT_MAX_S)
	check("tiempo: fit_primera_s ≤ 2 × %.1f s" % FIT_MAX_S, first_s <= 2.0 * FIT_MAX_S)
	check("caché ≤ %.0f MB" % CACHE_MAX_MB, cache_mb <= CACHE_MAX_MB)
	check("los temporales se liberan (≤ %.0f MB tras quitar la malla)" % TEMP_MAX_MB, used[2][1] <= TEMP_MAX_MB)


static func _mem() -> float:
	return Performance.get_monitor(Performance.MEMORY_STATIC) / 1e6


# ---------------- 6. sigue al cuerpo ----------------
func _check_follow(cases: Dictionary) -> void:
	var preset = load("res://addons/creador/preset.gd")
	var text := FileAccess.get_file_as_string("res://datos/humana/presets/femenino.json")
	var loaded: Dictionary = preset.from_text(text, "humana", species.sliders)
	load("res://addons/creador/character_updater.gd").new(species).update(loaded["valores"], false)
	var piece_script = load("res://addons/creador/body_piece.gd")
	var baker = load("res://addons/creador/mesh_baker.gd")
	for label: String in ["parche", "tela"]:
		var fitted := _fit(cases[label], label)
		var ref: MeshInstance3D = fx.mesh_of(cases[label])
		ref.mesh = _with_shapes(ref.mesh, _reference(cases[label]))
		var baked := []
		for mesh: MeshInstance3D in [fitted, ref, fx.mesh_of(cases[label])]:
			piece_script.follow(mesh, species.mesh)
			baked.append(baker.bake(mesh, species.skeleton)["vertices"])
		var worst := 0.0
		for i in baked[0].size():
			worst = maxf(worst, baked[0][i].distance_to(baked[1][i]))
		var moved := 0.0
		for i in baked[0].size():
			moved = maxf(moved, baked[0][i].distance_to(baked[2][i]))
		print("MEDIDA %s horneada (Femenino) frente a la referencia: %.4f mm; las formas la mueven %.1f mm" % [label,
			worst * 1000.0, moved * 1000.0])
		check("%s: sigue al cuerpo como la referencia (≤ %.1f mm)" % [label, FOLLOW_MAX_MM], worst * 1000.0 <= FOLLOW_MAX_MM)
		check("%s: el preset mueve la pieza (> %.1f mm)" % [label, MOVED_MIN_MM], moved * 1000.0 > MOVED_MIN_MM)


## La malla con las formas dadas ({nombre: posiciones}), en el orden del cuerpo y con las normales de reposo.
func _with_shapes(source: ArrayMesh, given: Dictionary) -> ArrayMesh:
	var arrays := source.surface_get_arrays(0)
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	var blends := []
	for name in shape_names:
		if given.has(String(name)):
			mesh.add_blend_shape(name)
			var shape := []
			shape.resize(Mesh.ARRAY_MAX)
			shape[Mesh.ARRAY_VERTEX] = given[String(name)]
			shape[Mesh.ARRAY_NORMAL] = arrays[Mesh.ARRAY_NORMAL]
			blends.append(shape)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, blends, {}, source.surface_get_format(0)
		& Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	return mesh
