extends SceneTree
## Pasos MP.0 y MP.2: una pieza con mapa (ruta/pasos/mp_mapa_cuerpo.md §5.8 y §6), calculada con BodyFit.
## Sin el viejo: tamaño y tiempo de ponerla (fit_s y fit_primera_s, con 4 hilos). Con el viejo (el .glb con todas sus
## formas, hecho con el mismo cuerpo): además, cada forma calculada frente a la vieja (como la guarda write_glb, con el
## filo de 1 µm) y los 5 cuerpos horneados del criterio 2 (presets Femenino y Masculino, neutro y dos extremos).
## Criterio de los cuerpos (MP.3.1, decidido por el responsable): la pieza se hornea con las formas calculadas guardadas
## como write_glb (anula el vértice entero si su componente mayor es ≤ 0,2 mm), y eso queda a ≤ BODY_MAX_MM del viejo. La
## diferencia exacta (las formas tal cual las calcula BodyFit, más fieles que las del .glb) se da siempre como MEDIDA y solo
## falla por encima de BODY_EXACT_MAX_MM.
## Filo (regla del responsable para todo MP.3): un vértice está en el filo si, en alguna forma, su movimiento (o su
## componente mayor, para el corte de write_glb) está a ≤ 1 µm de un umbral (su mínimo o el corte de 0,2 mm). Esos
## vértices quedan fuera del ≤ 0,1 mm en las formas y en los cuerpos; su diferencia se da aparte y falla por encima de
## FILO_MAX_MM. Más de FILO_MAX_PCT % de los vértices de la pieza en el filo: falla (para y se avisa al responsable).
## Uso (desde la raíz): (ulimit -v 4000000; timeout 300 godot --headless --path godot -s ../assets_3d_codex/herramientas/comparar_mapa.gd
##   -- <nuevo.glb> <nuevo.mapa> [<viejo.glb>] [--corte=<m>]) 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR'
## --corte (MP.3.3): el corte del write_glb del asset (vértices que guarda a 0); 0,0002 el de generar_traje (por defecto),
## 0,00001 el de generar_sudadera.
## Que detecta el fallo: con un mapa hecho sin _first (en una copia, quitar la conversión de herramientas/mapa.py:
## «ids = _first[skin_ids]» → «ids = skin_ids» y regenerar con --mapa) fallan las formas y los cuerpos.

const SpeciesData := preload("res://addons/creador/species_data.gd")
const BodyFit := preload("res://addons/creador/body_fit.gd")
const BodyPiece := preload("res://addons/creador/body_piece.gd")
const MeshBaker := preload("res://addons/creador/mesh_baker.gd")
const CharacterUpdater := preload("res://addons/creador/character_updater.gd")
const Preset := preload("res://addons/creador/preset.gd")

const FORMA_MAX_MM := 0.1      # PROVISIONAL (ficha §1.2)
const BODY_MAX_MM := 0.1       # PROVISIONAL (ficha §1.2): horneada (formas como write_glb) frente a la vieja
const BODY_EXACT_MAX_MM := 1.0 # PROVISIONAL (MP.3.1): horneada con las formas exactas de BodyFit frente a la vieja
const FILO_MAX_MM := 1.0       # PROVISIONAL (MP.3.1): diferencia de los vértices del filo, en las formas y en los cuerpos
const FILO_MAX_PCT := 0.5     # PROVISIONAL (MP.3.3, decidido por el responsable): % de vértices de la pieza en el filo
const FIT_MAX_S := 1.0         # PROVISIONAL (ficha §1.3): con 4 hilos, prendas reales
const FIT_THREADS := 4
const FILO := 0.000001         # m: un vértice a ≤ 1 µm de su umbral cuenta como igual (MP.0)
const SPARSE_MIN := 0.0002     # m: write_glb (add_sparse) guarda a 0 los vértices que se mueven ≤ esto (--corte)…
const SPARSE_DENSE := 0.6      # …salvo si se mueven más de esta parte: entonces la forma va entera
const LIST_MAX := 20
const BODIES := {"Femenino": "presets/femenino.json", "Masculino": "presets/masculino.json", "Neutro": {},
	"Extremo alto": {"gender": 1.0, "weight": 1.0, "muscle": 1.0},
	"Extremo bajo": {"gender": 0.0, "weight": 0.0, "muscle": 0.0, "height": 0.0}}

var fails := 0
var species
var mins: PackedFloat32Array
var edge := {}                 # vértices en el filo (de alguna forma)
static var cut := SPARSE_MIN   # el de este asset (--corte)


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args.duplicate():
		if arg.begins_with("--corte="):
			cut = float(arg.get_slice("=", 1))
			args.erase(arg)
	print("MEDIDA corte de write_glb: %.5f m" % cut)
	if args.size() < 2:
		print("Uso: ... -- <nuevo.glb> <nuevo.mapa> [<viejo.glb>]")
		return quit(1)
	species = SpeciesData.new()
	if species.load_folder("res://datos/humana"):
		_check(false, species.error)
		return _finish()
	mins = BodyFit.read(args[1]).get("minimos", PackedFloat32Array())
	var piece := _attach(args[0])
	if piece == null:
		return _finish()
	var original: Mesh = piece.mesh
	_measure_time(piece, args[1], original)
	var sizes: Array[float] = [_mb(args[0]), _mb(args[1])]
	print("MEDIDA tamano_mb: glb %.2f + mapa %.2f = %.2f" % [sizes[0], sizes[1], sizes[0] + sizes[1]])
	if args.size() > 2:
		var before := _mb(args[2])
		print("MEDIDA tamano: %.2f MB → %.2f MB (%.1f %% del viejo)" % [before, sizes[0] + sizes[1],
			100.0 * (sizes[0] + sizes[1]) / before])
		_check(sizes[0] + sizes[1] < before, "el .glb nuevo más el .mapa pesan menos que el viejo")  # ficha §1.1 (MP.3.1)
		var old := _attach(args[2])
		if old != null:
			_compare_shapes(piece.mesh, old.mesh, original)
			_compare_bodies(piece, old, original)
	_finish()


func _check(ok: bool, what: String) -> bool:
	print(("  bien  " if ok else "  FALLO ") + what)
	fails += 0 if ok else 1
	return ok


func _finish() -> void:
	print("RESULTADO: TODO BIEN" if fails == 0 else "RESULTADO: %d FALLOS" % fails)
	quit()


static func _mb(path: String) -> float:
	return FileAccess.get_file_as_bytes(path).size() / 1e6


## La pieza del .glb colgada del esqueleto del cuerpo (como la pone el editor), o null.
func _attach(path: String) -> MeshInstance3D:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var mesh: MeshInstance3D = null
	if doc.append_from_file(path, state) == OK:
		mesh = BodyPiece.attach(doc.generate_scene(state), species.skeleton)
	_check(mesh != null, "pieza leída y colgada del cuerpo: %s" % path.get_file())
	return mesh


## fit_primera_s (con la caché de sesión) y fit_s (mediana de 3), con FIT_THREADS hilos. Deja la pieza con sus formas.
func _measure_time(piece: MeshInstance3D, map: String, original: Mesh) -> void:
	BodyFit.max_threads = FIT_THREADS
	BodyFit.clear_cache()
	var t0 := Time.get_ticks_usec()
	var error: String = BodyFit.fit_file(piece, species.mesh, map)
	var first := (Time.get_ticks_usec() - t0) / 1e6
	_check(error == "", "fit sin error %s" % error)
	var times := []
	for run in 3:
		piece.mesh = original
		t0 = Time.get_ticks_usec()
		BodyFit.fit_file(piece, species.mesh, map)
		times.append((Time.get_ticks_usec() - t0) / 1e6)
	times.sort()
	BodyFit.max_threads = -1
	print("MEDIDA vertices_pieza: %d; formas: propias %d, con el mapa %d" % [original.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		.size(), original.get_blend_shape_count(), piece.mesh.get_blend_shape_count()])
	print("MEDIDA fit_primera_s: %.3f; fit_s (%d hilos, mediana de 3): %.3f %s" % [first, FIT_THREADS, times[1], times])
	_check(first <= FIT_MAX_S and times[1] <= FIT_MAX_S, "fit_s y fit_primera_s ≤ %.1f s con %d hilos" % [FIT_MAX_S,
		FIT_THREADS])


# ---------------- formas ----------------
static func _deltas(mesh: ArrayMesh, rest: PackedVector3Array) -> Dictionary:
	var out := {}
	var arrays := mesh.surface_get_blend_shape_arrays(0)
	for s in arrays.size():
		var shape: PackedVector3Array = arrays[s][Mesh.ARRAY_VERTEX]
		var d := PackedVector3Array()
		d.resize(shape.size())
		for i in shape.size():
			d[i] = shape[i] - rest[i]
		out[String(mesh.get_blend_shape_name(s))] = d
	return out


func _compare_shapes(fitted: ArrayMesh, old: ArrayMesh, original: Mesh) -> void:
	var rest: PackedVector3Array = original.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	_check(rest == old.surface_get_arrays(0)[Mesh.ARRAY_VERTEX], "el viejo tiene las posiciones del nuevo")
	var got := _deltas(fitted, rest)
	var ref := _deltas(old, rest)
	var bad: Array[String] = []
	var worst := 0.0
	var worst_edge := 0.0
	for name: String in got:
		if not ref.has(name):
			continue
		var d := _as_sparse(got[name])
		var err := 0.0
		for i in d.size():
			var e := d[i].distance_to(ref[name][i])
			if e * 1000.0 > FORMA_MAX_MM and _on_edge(i, d[i], ref[name][i]):
				edge[i] = true
				worst_edge = maxf(worst_edge, e)
			else:
				err = maxf(err, e)
		worst = maxf(worst, err)
		if err * 1000.0 > FORMA_MAX_MM:
			bad.append("%s %.3f" % [name, err * 1000.0])
	var only_new := got.keys().filter(func(k: String) -> bool: return not ref.has(k))
	var only_old := ref.keys().filter(func(k: String) -> bool: return not got.has(k))
	print("MEDIDA formas: calculadas %d, viejas %d; solo nuevas %s, solo viejas %s" % [got.size(), ref.size(),
		only_new.slice(0, LIST_MAX), only_old.slice(0, LIST_MAX)])
	print("MEDIDA formas_mal: %d %s; error máx %.4f mm" % [bad.size(), bad.slice(0, LIST_MAX), worst * 1000.0])
	print("MEDIDA vertices_filo: %d %s; en las formas, diferencia máx %.4f mm" % [edge.size(), edge.keys().slice(0, LIST_MAX),
		worst_edge * 1000.0])
	_check(bad.is_empty() and only_new.is_empty() and only_old.is_empty(),
		"las mismas formas que el viejo (≤ %.1f mm, sin los vértices del filo)" % FORMA_MAX_MM)
	_check(worst_edge * 1000.0 <= FILO_MAX_MM, "filo en las formas ≤ %.1f mm" % FILO_MAX_MM)
	_check(100.0 * edge.size() / rest.size() <= FILO_MAX_PCT, "≤ %.1f %% de los vértices en el filo (%.2f %%)" % [FILO_MAX_PCT,
		100.0 * edge.size() / rest.size()])


static func _abs_max(v: Vector3) -> float:
	return maxf(absf(v.x), maxf(absf(v.y), absf(v.z)))


## Como add_sparse de write_glb: a 0 los vértices que se mueven ≤ 0,2 mm, salvo si la forma va entera.
static func _as_sparse(delta: PackedVector3Array) -> PackedVector3Array:
	var out := delta.duplicate()
	var moving := 0
	for d in out:
		moving += 1 if _abs_max(d) > cut else 0
	if moving > SPARSE_DENSE * out.size():
		return out
	for i in out.size():
		if _abs_max(out[i]) <= cut:
			out[i] = Vector3.ZERO
	return out


## Filo (aprobado en MP.0): un lado quieto y el otro a ≤ 1 µm de su umbral (su mínimo o el corte de write_glb).
func _on_edge(i: int, a: Vector3, b: Vector3) -> bool:
	if (a == Vector3.ZERO) == (b == Vector3.ZERO):
		return false
	var moved := b if a == Vector3.ZERO else a
	return (not mins.is_empty() and absf(moved.length() - mins[i]) <= FILO) or absf(_abs_max(moved) - cut) <= FILO


# ---------------- cuerpos ----------------
func _compare_bodies(piece: MeshInstance3D, old: MeshInstance3D, original: Mesh) -> void:
	var exact: ArrayMesh = piece.mesh
	var stored := _sparse_mesh(exact, original)
	var updater = CharacterUpdater.new(species)
	for label: String in BODIES:
		var values: Dictionary = BODIES[label] if BODIES[label] is Dictionary else Preset.from_text(
			FileAccess.get_file_as_string("res://datos/humana".path_join(BODIES[label])), "humana", species.sliders)["valores"]
		updater.update(values, false)
		var reference := _bake(old)
		piece.mesh = stored
		var baked := _bake(piece)
		var worst := _distance(baked, reference, false)
		var worst_edge := _distance(baked, reference, true)
		piece.mesh = exact
		var worst_exact := _distance(_bake(piece), reference, false)
		print("MEDIDA cuerpo %s: horneada frente a la vieja %.4f mm; filo %.4f mm; exacta %.4f mm" % [label,
			worst * 1000.0, worst_edge * 1000.0, worst_exact * 1000.0])
		_check(worst * 1000.0 <= BODY_MAX_MM, "cuerpo %s: ≤ %.1f mm (formas como write_glb, sin el filo)" % [label,
			BODY_MAX_MM])
		_check(worst_edge * 1000.0 <= FILO_MAX_MM, "cuerpo %s: filo ≤ %.1f mm" % [label, FILO_MAX_MM])
		_check(worst_exact * 1000.0 <= BODY_EXACT_MAX_MM, "cuerpo %s: exacta ≤ %.1f mm" % [label, BODY_EXACT_MAX_MM])
	updater.update({}, false)


func _bake(mesh: MeshInstance3D) -> PackedVector3Array:
	BodyPiece.follow(mesh, species.mesh)
	return MeshBaker.bake(mesh, species.skeleton)["vertices"]


## Distancia máxima entre a y b en los vértices del filo (in_edge) o en los demás.
func _distance(a: PackedVector3Array, b: PackedVector3Array, in_edge: bool) -> float:
	var worst := 0.0
	for i in a.size():
		if edge.has(i) == in_edge:
			worst = maxf(worst, a[i].distance_to(b[i]))
	return worst


## La malla con las formas guardadas como lo haría write_glb (_as_sparse en cada forma).
static func _sparse_mesh(source: ArrayMesh, original: Mesh) -> ArrayMesh:
	var rest: PackedVector3Array = original.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var blends := source.surface_get_blend_shape_arrays(0)
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = source.blend_shape_mode
	for s in blends.size():
		mesh.add_blend_shape(source.get_blend_shape_name(s))
		var d := PackedVector3Array()
		d.resize(rest.size())
		for i in rest.size():
			d[i] = blends[s][Mesh.ARRAY_VERTEX][i] - rest[i]
		d = _as_sparse(d)
		for i in rest.size():
			d[i] += rest[i]
		blends[s][Mesh.ARRAY_VERTEX] = d
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, source.surface_get_arrays(0), blends, {},
		source.surface_get_format(0) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	mesh.surface_set_material(0, source.surface_get_material(0))
	return mesh
