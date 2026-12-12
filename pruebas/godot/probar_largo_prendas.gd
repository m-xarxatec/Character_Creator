extends SceneTree
# M15 (ruta/pasos/M15_largo_prendas.md): largo de manga, pernera y falda (GarmentLength, «Largo ▸» de Ropa). Sin ventana.
# Por prenda: a 1, la misma malla; más corto, la medida baja hasta el corte con un borde recto y cerrado, pesos que suman
# 1, las mismas formas y sin vértices sueltos. Con base/tights corta: la piel que deja de tapar se ve (máscara) y M14
# no la borra; el .glb lleva la prenda recortada; guardar → abrir conserva el largo y un proyecto viejo abre igual.
# M71a (ruta/pasos/M71a_dobladillo.md): con dobladillo, la cara de dentro de la tela junto al corte (_check_hem).
# M71b (ruta/pasos/M71b_alargar_prenda.md): de 1 a 2, más larga que la prenda (_check_longer): llega al destino, no
# atraviesa la piel (tampoco con Peso a 1), manga y pernera siguen al miembro, pesos y formas; si ya llega, la misma
# malla; guardar → abrir, Deshacer y el .glb.
# Uso: (ulimit -v 4000000; timeout 600 godot --headless --path pruebas/godot -s probar_largo_prendas.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')
# Escribe pruebas/fase_3/salida/largo_prendas/corta.glb y larga.glb.
# Que detecta el fallo: en GarmentLength._mix_weights, sin dividir por la suma -> «pesos» (3 vértices del vestido); en GarmentLength.trim_mask, devolver la imagen sin tocar -> «piel»; en ProjectIO.worn_pieces,
# "parametros": {} -> «guardar → abrir»; en GarmentLength._append_flipped, sin invertir las normales -> «normales al revés»;
# en GarmentLength._place, sin colocar sobre la piel (solo bajar por el eje) -> «no atraviesa la piel» y «sigue al
# miembro»; en GarmentLength._over, max(región, fuera) como antes de M71b -> «base/tights cortada… pernera: llega al destino».
# (El de M15 «pesos» es ahora en GarmentLength._top_weights.)

const GarmentLength := preload("res://../../godot/addons/creador/garment_length.gd")
const PackLibrary := preload("res://../../godot/addons/creador/pack_library.gd")
const GlbExporter := preload("res://../../godot/addons/creador/glb_exporter.gd")
const BodyMaterial := preload("res://../../godot/addons/creador/body_material.gd")
const SkinHide := preload("res://../../godot/addons/creador/skin_hide.gd")
const ProjectFile := preload("res://../../godot/addons/creador/project_file.gd")
const ProjectIO := preload("res://../../godot/app/project_io.gd")
const MeshBaker := preload("res://../../godot/addons/creador/mesh_baker.gd")
const PIECES := {"base/tights": ["manga", "pernera"], "claude_vestido_mangas/vestido_mangas": ["manga", "falda"],
	"claude_cargo/cargo_futurista": ["pernera"]}
const STEPS := [0.75, 0.5, 0.0]
const EDGE_TOL := 0.0001  # metros: el borde está en el corte
const SNAP := 100000.0  # posiciones a 0,01 mm para unir los vértices repetidos de las costuras de UV
const LONGER := {"claude_vestido_mangas_2/vestido_mangas_2": "falda", "claude_cargo/cargo_futurista": "pernera"}  # M71b
const REACHED := {"base/tights": ["manga", "pernera"], "claude_vestido_mangas/vestido_mangas": ["manga"]}  # ya llegan
const FOLLOW_TOL := 0.01  # PROVISIONAL (M71b): metros de holgura de más sobre la piel que la del final de la prenda
const SHAPE := "weight_incr"  # M71b: la forma del cuerpo (Peso) con la que se mira la piel

var failures := 0
var out_dir := ProjectSettings.globalize_path("res://").path_join("../fase_3/salida/largo_prendas").simplify_path()


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	var main: Control = load(ProjectSettings.globalize_path("res://").path_join("../../godot/app/main.gd").simplify_path()).new()
	root.add_child(main)
	await process_frame
	var view = main.body_view
	_check_data(view)
	for key: String in PIECES:
		_check_piece(view, key)
	for key: String in ["base/tights", "claude_vestido_mangas/vestido_mangas"]:
		_check_hem(view, key)
	_check_longer(view)
	_check_skin(view)
	_check_project(view)
	_check_panel(main, view)
	main.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _check_data(view) -> void:
	for key: String in PIECES:
		check("%s declara %s" % [key, PIECES[key]], GarmentLength.kinds_of(view.library.piece(key.get_base_dir(),
			key.get_file())) == Array(PIECES[key], TYPE_STRING, "", null))
	check("una prenda sin «largos» no tiene ninguno", GarmentLength.kinds_of(view.library.piece("makehuman",
		"toigo_camisole_top")).is_empty())
	check("pernera y falda no van juntas; lo desconocido se ignora", GarmentLength.kinds_of({"largos": ["falda",
		"pernera", "cuello", "manga"]}) == Array(["falda", "manga"], TYPE_STRING, "", null))
	var library := PackLibrary.new()
	var card := {"id": "x", "tipo": "ropa", "ranura": "ropa_torso", "sigue_al_cuerpo": true,
		"derivada": {"mascara": "casquete", "separacion": 0.0}}
	check("«largos» bien escrito vale", library._check_piece(card.merged({"largos": ["manga"]}), "res://", {}) == "")
	check("«largos» que no es una lista rechaza la pieza", library._check_piece(card.merged({"largos": "manga"}),
		"res://", {}) != "")
	check("«largos» en una pieza que no sigue al cuerpo la rechaza", library._check_piece(card.merged({"largos": ["manga"],
		"sigue_al_cuerpo": false}, true), "res://", {}) != "")


func _check_piece(view, key: String) -> void:
	check("poner " + key, view.set_piece(key.get_base_dir(), key.get_file(), true))
	var mesh: MeshInstance3D = view.pieces[key]
	var full: ArrayMesh = mesh.mesh
	var full_fields := _fields(view, mesh, full)
	for kind: String in PIECES[key]:
		var field: String = GarmentLength.FIELD[kind]
		var previous: float = GarmentLength._longest(full_fields[field])
		for value: float in STEPS:
			var begin := Time.get_ticks_msec()
			view.set_piece_length(key, kind, value)
			var took := Time.get_ticks_msec() - begin
			var cut: float = view.piece_lengths[key]["cortes"][field]
			var fields := _fields(view, mesh, mesh.mesh)
			var longest: float = GarmentLength._longest(fields[field])
			print("  MEDIDA %s %s a %.2f: %.3f → %.3f m (corte %.3f), %d ms, triángulos %d → %d" % [key, kind, value,
				GarmentLength._longest(full_fields[field]), longest, cut, took, _tris(full), _tris(mesh.mesh)])
			check("%s %s a %.2f: más corta y hasta el corte" % [key, kind, value], longest < previous
				and absf(longest - cut) <= EDGE_TOL, "%.4f (corte %.4f)" % [longest, cut])
			previous = longest
			if value == 0.5:  # a 0, junto al hombro el borde sigue el de la región del brazo (ficha §7)
				_check_clean("%s %s a 0.5" % [key, kind], full, mesh.mesh, fields_cut(view, mesh, field))
		view.set_piece_length(key, kind, 1.0)
	check("%s: con todos los largos a 1, la misma malla de antes" % key, mesh.mesh == full)
	view.set_piece(key.get_base_dir(), key.get_file(), false)


## Las medidas de una malla de la pieza puesta.
func _fields(view, mesh: MeshInstance3D, source: ArrayMesh) -> Dictionary:
	return GarmentLength.fields(source.surface_get_arrays(0), mesh.skin, view.species.skeleton, view.species.joints,
		["manga", "pernera"])


## [medidas de ese corte en la malla de ahora, corte].
func fields_cut(view, mesh: MeshInstance3D, field: String) -> Array:
	return [_fields(view, mesh, mesh.mesh)[field], view.piece_lengths[mesh_key(view, mesh)]["cortes"][field]]


func mesh_key(view, mesh: MeshInstance3D) -> String:
	return view.pieces.find_key(mesh)


## Borde recto y cerrado (las aristas de borde nuevas, en el corte), pesos que suman 1, mismas formas, nada suelto.
func _check_clean(label: String, full: ArrayMesh, trimmed: ArrayMesh, measure: Array) -> void:
	var arrays := trimmed.surface_get_arrays(0)
	var values: PackedFloat32Array = measure[0]
	var cut: float = measure[1]
	var old_edges := _border(full.surface_get_arrays(0))
	var new_edges := _border(arrays)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var at_cut := {}
	for i in vertices.size():
		if absf(values[i] - cut) <= EDGE_TOL:
			at_cut[_snap(vertices[i])] = true
	var stray := 0
	var hem := 0
	for key: String in new_edges:
		if old_edges.has(key):
			continue
		var edge: Array = new_edges[key]
		hem += 1
		if not (at_cut.has(edge[0]) and at_cut.has(edge[1])):
			stray += 1
	check("%s: borde nuevo recto y cerrado" % label, hem > 0 and stray == 0, "%d aristas de borde nuevas, %d fuera del corte"
		% [hem, stray])
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var bad := 0
	for v in vertices.size():
		var total := 0.0
		for k in 4:
			total += weights[v * 4 + k]
		if absf(total - 1.0) > 0.001:
			bad += 1
	check("%s: pesos (4 que suman 1)" % label, weights.size() == vertices.size() * 4 and bad == 0, "%d mal" % bad)
	var same_shapes := trimmed.get_blend_shape_count() == full.get_blend_shape_count()
	for s in mini(trimmed.get_blend_shape_count(), full.get_blend_shape_count()):
		same_shapes = same_shapes and trimmed.get_blend_shape_name(s) == full.get_blend_shape_name(s)
	check("%s: las mismas formas" % label, same_shapes, "%d" % trimmed.get_blend_shape_count())
	var used := {}
	for i: int in arrays[Mesh.ARRAY_INDEX]:
		used[i] = true
	check("%s: sin vértices sueltos" % label, used.size() == vertices.size(), "%d de %d" % [used.size(), vertices.size()])


## M71a: con largos a 0,5 y dobladillo, la cara de dentro de la tela junto al corte: más triángulos; cada vértice nuevo
## es uno de la tela (con la normal al revés) o está en el borde de la franja (corte − HEM_WIDTH); nada pasa del corte;
## no entra en la piel más que la tela; pesos y formas bien. Apagado o sin cortar, la malla de M15. Guardar → abrir y
## Deshacer lo conservan.
func _check_hem(view, key: String) -> void:
	view.set_piece(key.get_base_dir(), key.get_file(), true)
	var mesh: MeshInstance3D = view.pieces[key]
	var full: ArrayMesh = mesh.mesh
	check("%s: sin cortar, el dobladillo no cambia la malla" % key, view.set_piece_hem(key, true) and mesh.mesh == full)
	view.set_piece_hem(key, false)
	for kind: String in PIECES[key]:
		view.set_piece_length(key, kind, 0.5)
	var plain: ArrayMesh = mesh.mesh
	var begin := Time.get_ticks_msec()
	view.set_piece_hem(key, true)
	var took := Time.get_ticks_msec() - begin
	var hemmed: ArrayMesh = mesh.mesh
	var label := "%s con dobladillo" % key
	print("  MEDIDA %s: triángulos %d → %d, %d ms" % [label, _tris(plain), _tris(hemmed), took])
	check("%s: más triángulos" % label, _tris(hemmed) > _tris(plain))
	var arrays := hemmed.surface_get_arrays(0)
	var base := plain.surface_get_arrays(0)
	var count: int = base[Mesh.ARRAY_VERTEX].size()
	var fields := _fields(view, mesh, hemmed)
	var cuts: Dictionary = view.piece_lengths[key]["cortes"]
	var known := {}  # posición + UV de la tela → normal
	for i in count:
		known[_point_key(base, i)] = base[Mesh.ARRAY_NORMAL][i]
	var flipped := 0
	var same_side := 0
	var loose := PackedInt32Array()  # los que no son un vértice de la tela: tienen que estar en una arista suya
	var beyond := 0
	for i in range(count, arrays[Mesh.ARRAY_VERTEX].size()):
		var normal: Vector3 = arrays[Mesh.ARRAY_NORMAL][i]
		if known.has(_point_key(arrays, i)):
			if normal.dot(known[_point_key(arrays, i)]) < -0.99:
				flipped += 1
			else:
				same_side += 1
		else:
			loose.append(i)
		for field: String in cuts:
			if fields[field][i] > cuts[field] + EDGE_TOL:
				beyond += 1
	var elsewhere := _off_cloth(base, arrays[Mesh.ARRAY_VERTEX], loose)
	print("  MEDIDA %s: vértices nuevos %d (vértices de la tela %d, en una arista suya %d)" % [label,
		arrays[Mesh.ARRAY_VERTEX].size() - count, flipped + same_side, loose.size() - elsewhere])
	check("%s: cada vértice nuevo está sobre la tela" % label, elsewhere == 0 and flipped > 0, "%d fuera" % elsewhere)
	check("%s: normales al revés que la tela" % label, same_side == 0, "%d del mismo lado" % same_side)
	check("%s: nada pasa del corte" % label, beyond == 0, "%d" % beyond)
	var depth := _depths(view, arrays, count, fields, cuts)
	print("  MEDIDA %s: lo más hondo bajo la piel, tela de la franja %.4f m, dobladillo %.4f m" % [label, depth[0], depth[1]])
	check("%s: no entra en la piel más que la tela" % label, depth[1] <= depth[0] + EDGE_TOL)
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var bad := 0
	for v in arrays[Mesh.ARRAY_VERTEX].size():
		bad += 1 if absf(weights[v * 4] + weights[v * 4 + 1] + weights[v * 4 + 2] + weights[v * 4 + 3] - 1.0) > 0.001 else 0
	check("%s: pesos (4 que suman 1)" % label, bad == 0, "%d mal" % bad)
	check("%s: las mismas formas" % label, hemmed.get_blend_shape_count() == full.get_blend_shape_count())
	var worn: Array = ProjectIO.worn_pieces(view)
	var project := ProjectFile.new_project("dobladillo", {"version": 1, "especie": "humana"})
	project["personajes"][0]["piezas"] = worn
	var pieces: Array = ProjectFile.from_text(ProjectFile.to_text(project))["proyecto"]["personajes"][0]["piezas"]
	var warnings := ProjectIO.wear_pieces(view, pieces)
	check("%s: guardar → abrir conserva el dobladillo" % label, view.hem_of(key) and _tris(view.pieces[key].mesh)
		== _tris(hemmed) and warnings.is_empty(), "%s %s" % [pieces[0]["parametros"], warnings])
	var state := ProjectIO.undo_state(view)
	view.set_piece_hem(key, false)
	check("%s: apagado, la malla de M15" % label, _tris(view.pieces[key].mesh) == _tris(plain))
	ProjectIO.wear_state(view, state)
	check("%s: Deshacer lo vuelve a poner" % label, view.hem_of(key) and _tris(view.pieces[key].mesh) == _tris(hemmed))
	pieces[0]["parametros"]["dobladillo"] = "sí"
	warnings = ProjectIO.wear_pieces(view, pieces)
	check("%s: un dobladillo mal escrito, aviso y sin él" % label, warnings.size() == 1 and not view.hem_of(key),
		str(warnings))
	view.set_piece(key.get_base_dir(), key.get_file(), false)


## M71b: más largo que la prenda. Las que ya llegan, la misma malla a 2; las de LONGER a 2 y la de prueba del núcleo
## (base/tights cortada a 0,3 y alargada: manga y pernera a la vez), con _check_extended; guardar → abrir, Deshacer y .glb.
func _check_longer(view) -> void:
	for key: String in REACHED:
		view.set_piece(key.get_base_dir(), key.get_file(), true)
		var full: ArrayMesh = view.pieces[key].mesh
		for kind: String in REACHED[key]:
			view.set_piece_length(key, kind, 2.0)
		check("%s %s a 2: ya llega, la misma malla" % [key, REACHED[key]], view.pieces[key].mesh == full)
		view.set_piece(key.get_base_dir(), key.get_file(), false)
	for key: String in LONGER:
		view.set_piece(key.get_base_dir(), key.get_file(), true)
		var mesh: MeshInstance3D = view.pieces[key]
		var full: ArrayMesh = mesh.mesh
		var begin := Time.get_ticks_msec()
		view.set_piece_length(key, LONGER[key], 2.0)
		print("  MEDIDA %s %s a 2: %d ms al soltar" % [key, LONGER[key], Time.get_ticks_msec() - begin])
		_check_extended(view, "%s %s a 2" % [key, LONGER[key]], [LONGER[key]], full, mesh.mesh, mesh.skin)
		view.set_piece_length(key, LONGER[key], 1.0)
		check("%s: a 1, la misma malla" % key, mesh.mesh == full)
		view.set_piece(key.get_base_dir(), key.get_file(), false)
	view.set_piece("base", "tights", true)
	var tights: MeshInstance3D = view.pieces["base/tights"]
	var fields := _fields(view, tights, tights.mesh)
	var short := GarmentLength.trim(tights.mesh, fields, GarmentLength.cuts(fields, {"manga": 0.3, "pernera": 0.3}))
	var short_fields := _fields(view, tights, short)
	var wanted := GarmentLength.extensions(short_fields, {"manga": 2.0, "pernera": 2.0}, view.species.joints)
	var body := {"mesh": view.species.mesh.mesh, "skin": view.species.mesh.skin, "skeleton": view.species.skeleton,
		"joints": view.species.joints}
	var begin := Time.get_ticks_msec()
	var longer := GarmentLength.extend(short, tights.skin, short_fields, wanted, body)
	print("  MEDIDA base/tights cortada a 0,3 y alargada: %d ms" % (Time.get_ticks_msec() - begin))
	check("base/tights cortada: alarga manga y pernera", wanted.size() == 2, str(wanted))
	_check_extended(view, "base/tights cortada a 0,3, a 2", ["manga", "pernera"], short, longer, tights.skin)
	view.set_piece("base", "tights", false)
	_check_longer_project(view)


## M71b: la malla alargada `after` de `before`: más triángulos; llega al destino (± RING_STEP) sin pasarse; pesos que
## suman 1 y las mismas formas; la parte nueva (medida ≥ largo − HEM_KEEP) no entra en la piel más que el final de la
## prenda, tampoco con SHAPE a 1; manga y pernera, sin más holgura que él + FOLLOW_TOL (siguen al miembro).
func _check_extended(view, label: String, kinds: Array, before: ArrayMesh, after: ArrayMesh, skin: Skin) -> void:
	check("%s: más triángulos" % label, _tris(after) > _tris(before), "%d → %d" % [_tris(before), _tris(after)])
	var old_fields := GarmentLength.fields(before.surface_get_arrays(0), skin, view.species.skeleton, view.species.joints,
		["manga", "pernera"])
	var new_fields := GarmentLength.fields(after.surface_get_arrays(0), skin, view.species.skeleton, view.species.joints,
		["manga", "pernera"])
	for kind: String in kinds:
		var field: String = GarmentLength.FIELD[kind]
		var longest := GarmentLength._longest(old_fields[field])
		var target := GarmentLength._farthest(field, view.species.joints)
		var reached := GarmentLength._longest(new_fields[field])
		print("  MEDIDA %s %s: %.3f → %.3f m (destino %.3f), triángulos %d → %d" % [label, kind, longest, reached, target,
			_tris(before), _tris(after)])
		check("%s %s: llega al destino" % [label, kind], absf(reached - target) <= GarmentLength.RING_STEP,
			"%.4f (destino %.4f)" % [reached, target])
		var from := longest - GarmentLength.HEM_KEEP
		var old_stats := _skin_stats(view, before, old_fields[field], from, "")
		var new_stats := _skin_stats(view, after, new_fields[field], from, "")
		print("  MEDIDA %s %s: más hondo bajo la piel %.4f → %.4f m; mayor holgura %.4f → %.4f m" % [label, kind,
			old_stats[0], new_stats[0], old_stats[1], new_stats[1]])
		check("%s %s: no atraviesa la piel" % [label, kind], new_stats[0] <= maxf(old_stats[0], 0.0) + EDGE_TOL)
		if kind != "falda":
			check("%s %s: sigue al miembro" % [label, kind], new_stats[1] <= old_stats[1] + FOLLOW_TOL)
		var old_shaped := _skin_stats(view, before, old_fields[field], from, SHAPE)
		var new_shaped := _skin_stats(view, after, new_fields[field], from, SHAPE)
		print("  MEDIDA %s %s con %s a 1: más hondo %.4f → %.4f m" % [label, kind, SHAPE, old_shaped[0], new_shaped[0]])
		check("%s %s: con %s a 1 tampoco atraviesa la piel" % [label, kind, SHAPE], new_shaped[0] <= maxf(old_shaped[0],
			0.0) + EDGE_TOL)
	var arrays := after.surface_get_arrays(0)
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var bad := 0
	for v in arrays[Mesh.ARRAY_VERTEX].size():
		bad += 1 if absf(weights[v * 4] + weights[v * 4 + 1] + weights[v * 4 + 2] + weights[v * 4 + 3] - 1.0) > 0.001 else 0
	check("%s: pesos (4 que suman 1)" % label, weights.size() == arrays[Mesh.ARRAY_VERTEX].size() * 4 and bad == 0,
		"%d mal" % bad)
	var same := after.get_blend_shape_count() == before.get_blend_shape_count()
	for s in mini(after.get_blend_shape_count(), before.get_blend_shape_count()):
		same = same and after.get_blend_shape_name(s) == before.get_blend_shape_name(s)
	check("%s: las mismas formas" % label, same, "%d" % after.get_blend_shape_count())


## M71b: [lo más hondo bajo la piel, la mayor holgura] (metros) de los vértices de `mesh` con medida ≥ from: distancia
## al plano del vértice de piel más cercano (de todo el cuerpo), en reposo o con la forma `shape` a 1 (prenda y cuerpo).
func _skin_stats(view, mesh: ArrayMesh, values: PackedFloat32Array, from: float, shape: String) -> Array:
	var body: ArrayMesh = view.species.mesh.mesh
	var body_arrays := body.surface_get_arrays(0)
	var skin: PackedVector3Array = body_arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = body_arrays[Mesh.ARRAY_NORMAL]
	var points: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	if shape != "":
		for s in body.get_blend_shape_count():
			if body.get_blend_shape_name(s) == StringName(shape):
				var dense := MeshBaker.dense_shape(MeshBaker.kept_shapes(body), s)
				skin = dense[0]
				normals = dense[1]
		for s in mesh.get_blend_shape_count():
			if mesh.get_blend_shape_name(s) == StringName(shape):
				points = mesh.surface_get_blend_shape_arrays(0)[s][Mesh.ARRAY_VERTEX]
	var finder := AStar3D.new()
	finder.reserve_space(skin.size())
	for v in skin.size():
		finder.add_point(v, skin[v])
	var stats := [0.0, 0.0]
	for i in points.size():
		if values[i] == GarmentLength.NO_CUT or values[i] < from:
			continue
		var nearest := finder.get_closest_point(points[i])
		var height := (points[i] - skin[nearest]).dot(normals[nearest])
		stats[0] = maxf(stats[0], -height)
		stats[1] = maxf(stats[1], height)
	return stats


## M71b: guardar → abrir conserva 1,5; Deshacer lo pone y lo quita; un largo de más de 2, aviso; el .glb la lleva larga.
func _check_longer_project(view) -> void:
	var key := "claude_vestido_mangas_2/vestido_mangas_2"
	view.set_piece(key.get_base_dir(), key.get_file(), true)
	view.set_piece_length(key, "falda", 1.5)
	var tris := _tris(view.pieces[key].mesh)
	var project := ProjectFile.new_project("larga", {"version": 1, "especie": "humana"})
	project["personajes"][0]["piezas"] = ProjectIO.worn_pieces(view)
	var pieces: Array = ProjectFile.from_text(ProjectFile.to_text(project))["proyecto"]["personajes"][0]["piezas"]
	var warnings := ProjectIO.wear_pieces(view, pieces)
	check("larga: guardar → abrir conserva 1,5", view.lengths_of(key).get("falda") == 1.5 and _tris(view.pieces[key].mesh)
		== tris and tris > _tris(view.piece_lengths[key]["entera"]) and warnings.is_empty(), "%s %s" % [pieces[0][
		"parametros"], warnings])
	var state := ProjectIO.undo_state(view)
	view.set_piece_length(key, "falda", 1.0)
	check("larga: a 1, la malla entera", view.pieces[key].mesh == view.piece_lengths[key]["entera"])
	ProjectIO.wear_state(view, state)
	check("larga: Deshacer la vuelve a alargar", view.lengths_of(key).get("falda") == 1.5
		and _tris(view.pieces[key].mesh) == tris)
	var job: Dictionary = view.start_export(false, false, true)
	GlbExporter.compute_bake(job)
	GlbExporter.after_bake(job)
	GlbExporter.compute(job)
	var exported := _glb_tris(job, view.pieces[key].name, "larga.glb")
	check(".glb: la prenda alargada, con los triángulos del editor", exported == tris, "%d (editor %d)" % [exported, tris])
	pieces[0]["parametros"]["largos"] = {"falda": 3.0}
	warnings = ProjectIO.wear_pieces(view, pieces)
	check("larga: un largo de más de 2, aviso y sin alargar", warnings.size() == 1 and view.lengths_of(key).get("falda")
		== 1.0, str(warnings))
	view.set_piece(key.get_base_dir(), key.get_file(), false)


## Cuántos de los puntos `which` no están (±EDGE_TOL) en una arista de la malla base.
func _off_cloth(base: Array, points: PackedVector3Array, which: PackedInt32Array) -> int:
	var vertices: PackedVector3Array = base[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = base[Mesh.ARRAY_INDEX]
	var linked := {}  # vértice → los que comparten arista con él
	var cell_size := 0.0  # la arista más larga: un punto de una arista está a menos de eso de sus dos extremos
	for t in range(0, index.size(), 3):
		for k in 3:
			linked.get_or_add(index[t + k], []).append(index[t + (k + 1) % 3])
			cell_size = maxf(cell_size, vertices[index[t + k]].distance_to(vertices[index[t + (k + 1) % 3]]))
	var grid := {}
	for v in vertices.size():
		grid.get_or_add(Vector3i((vertices[v] / cell_size).floor()), []).append(v)
	var off := 0
	for i in which:
		var p := points[i]
		var cell := Vector3i((p / cell_size).floor())
		var found := false
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				for dz in range(-1, 2):
					for a: int in grid.get(cell + Vector3i(dx, dy, dz), []):
						for b: int in linked.get(a, []):
							var e := vertices[b] - vertices[a]
							var t := clampf((p - vertices[a]).dot(e) / maxf(e.length_squared(), 1e-12), 0.0, 1.0)
							found = found or p.distance_to(vertices[a] + e * t) <= EDGE_TOL
		off += 0 if found else 1
	print("  MEDIDA arista más larga de la tela: %.3f m" % cell_size)
	return off


func _point_key(arrays: Array, i: int) -> String:
	return str(_snap(arrays[Mesh.ARRAY_VERTEX][i])) + str(Vector2i((arrays[Mesh.ARRAY_TEX_UV][i] * SNAP).round()))


## [lo más hondo bajo la piel de la tela en la franja, lo más hondo del dobladillo] (metros; 0 = nada dentro). Hondo:
## detrás del vértice de piel más cercano, según su normal (malla en reposo, sin formas).
func _depths(view, arrays: Array, count: int, fields: Dictionary, cuts: Dictionary) -> Array:
	var body: Array = view.species.mesh.mesh.surface_get_arrays(0)
	var skin: PackedVector3Array = body[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = body[Mesh.ARRAY_NORMAL]
	var grid := {}
	for v in skin.size():
		grid.get_or_add(Vector3i((skin[v] / 0.02).floor()), []).append(v)
	var deepest := [0.0, 0.0]
	for i in arrays[Mesh.ARRAY_VERTEX].size():
		var in_band: bool = i >= count
		if not in_band:
			for field: String in cuts:
				if fields[field][i] != GarmentLength.NO_CUT and fields[field][i] >= cuts[field] - GarmentLength.HEM_WIDTH:
					in_band = true
		if not in_band:
			continue
		var p: Vector3 = arrays[Mesh.ARRAY_VERTEX][i]
		var cell := Vector3i((p / 0.02).floor())
		var nearest := -1
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				for dz in range(-1, 2):
					for v: int in grid.get(cell + Vector3i(dx, dy, dz), []):
						if nearest < 0 or p.distance_squared_to(skin[v]) < p.distance_squared_to(skin[nearest]):
							nearest = v
		if nearest >= 0:
			var side := 1 if i >= count else 0
			deepest[side] = maxf(deepest[side], -(p - skin[nearest]).dot(normals[nearest]))
	return deepest


## Aristas de borde (de un solo triángulo), con los vértices unidos por posición: {clave: [a, b]}.
func _border(arrays: Array) -> Dictionary:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var count := {}
	for t in range(0, index.size(), 3):
		for k in 3:
			var a := _snap(vertices[index[t + k]])
			var b := _snap(vertices[index[t + (k + 1) % 3]])
			if a == b:
				continue
			var key := [a, b] if str(a) < str(b) else [b, a]
			count[str(key)] = count.get(str(key), [key, 0])
			count[str(key)][1] += 1
	var out := {}
	for key: String in count:
		if count[key][1] == 1:
			out[key] = count[key][0]
	return out


func _snap(p: Vector3) -> Vector3i:
	return Vector3i((p * SNAP).round())


func _tris(mesh: ArrayMesh) -> int:
	return mesh.surface_get_array_index_len(0) / 3


## base/tights corta: la piel más allá del corte se ve, la de debajo de la tela sigue oculta, M14 no borra piel a la
## vista y el .glb lleva la prenda recortada.
func _check_skin(view) -> void:
	var key := "base/tights"
	view.set_piece("base", "tights", true)
	var body: MeshInstance3D = view.species.mesh
	var before := SkinHide.hidden_vertices(body, BodyMaterial.get_hide_mask(body))
	view.set_piece_length(key, "manga", 0.3)
	view.set_piece_length(key, "pernera", 0.3)
	var cuts: Dictionary = view.piece_lengths[key]["cortes"]
	var body_fields := GarmentLength.fields(body.mesh.surface_get_arrays(0), body.skin, view.species.skeleton,
		view.species.joints, ["manga", "pernera"])
	var after := SkinHide.hidden_vertices(body, BodyMaterial.get_hide_mask(body))
	var shown := 0
	var changed := 0
	var freed := 0
	for v in after.size():
		var beyond := NAN
		for field: String in cuts:
			if body_fields[field][v] != GarmentLength.NO_CUT:
				beyond = body_fields[field][v] - cuts[field]
		if is_nan(beyond):
			changed += 1 if after[v] != before[v] else 0
		elif beyond > 0.0:
			shown += after[v]
		elif beyond < -GarmentLength.SKIN_MARGIN - 0.04:
			changed += 1 if after[v] != before[v] else 0
		freed += 1 if before[v] == 1 and after[v] == 0 else 0
	print("  MEDIDA piel: ocultos %d → %d (vuelven a verse %d)" % [_sum(before), _sum(after), freed])
	check("piel: nada más allá del corte queda oculto", shown == 0 and freed > 0, "%d ocultos" % shown)
	check("piel: lo de debajo de la tela (y lo que no corta) sigue igual", changed == 0, "%d cambian" % changed)
	var job: Dictionary = view.start_export(false, false, true)
	GlbExporter.compute_bake(job)
	GlbExporter.after_bake(job)
	GlbExporter.compute(job)
	var present := PackedByteArray()
	present.resize(after.size())
	for v: int in job["kept"]:
		present[v] = 1
	var wrong := 0
	var gone := 0
	for v in present.size():
		if present[v] == 1:
			continue
		gone += 1
		for field: String in cuts:
			if body_fields[field][v] != GarmentLength.NO_CUT and body_fields[field][v] > cuts[field] - GarmentLength.SKIN_MARGIN:
				wrong += 1
	print("  MEDIDA M14 con la prenda corta: %d vértices de piel borrados" % gone)
	check("M14: no borra piel que la prenda corta deja a la vista", wrong == 0 and gone > 0, "%d mal" % wrong)
	var tris := _glb_tris(job, view.pieces[key].name, "corta.glb")
	check(".glb: la prenda con los triángulos del editor", tris == _tris(view.pieces[key].mesh)
		and tris < _tris(view.piece_lengths[key]["entera"]), "%d (editor %d)" % [tris, _tris(view.pieces[key].mesh)])


## Triángulos de la malla `mesh_name` en el .glb del trabajo de exportar `job` (ya calculado), escrito como `file`.
func _glb_tris(job: Dictionary, mesh_name: String, file: String) -> int:
	var character := GlbExporter.finish(job)
	var path := out_dir.path_join(file)
	check("exportar " + file, GlbExporter.write(character, null, path) == OK)
	var state := GLTFState.new()
	var tris := -1
	if GLTFDocument.new().append_from_file(path, state) == OK:
		var scene := GLTFDocument.new().generate_scene(state)
		for mesh: ImporterMeshInstance3D in scene.find_children("*", "ImporterMeshInstance3D", true, false):
			if mesh.name == mesh_name:
				tris = 0
				for s in mesh.mesh.get_surface_count():
					tris += mesh.mesh.get_surface_arrays(s)[Mesh.ARRAY_INDEX].size() / 3
		scene.free()
	return tris


func _sum(values: PackedByteArray) -> int:
	var total := 0
	for v in values:
		total += v
	return total


## Guardar → abrir (por texto) conserva los largos y la malla; un proyecto viejo ("parametros": {}) abre a largo 1.
func _check_project(view) -> void:
	var key := "base/tights"
	var tris := _tris(view.pieces[key].mesh)
	var worn: Array = ProjectIO.worn_pieces(view)
	var project := ProjectFile.new_project("largo", {"version": 1, "especie": "humana"})
	project["personajes"][0]["piezas"] = worn
	var loaded := ProjectFile.from_text(ProjectFile.to_text(project))
	var pieces: Array = loaded["proyecto"]["personajes"][0]["piezas"]
	var warnings := ProjectIO.wear_pieces(view, pieces)
	check("guardar → abrir conserva el largo", view.lengths_of(key) == {"manga": 0.3, "pernera": 0.3}
		and _tris(view.pieces[key].mesh) == tris and warnings.is_empty(), "%s %s" % [view.lengths_of(key), warnings])
	pieces[0]["parametros"] = {}
	ProjectIO.wear_pieces(view, pieces)
	check("un proyecto viejo abre con el largo de la prenda", view.lengths_of(key) == {"manga": 1.0, "pernera": 1.0}
		and not view.piece_lengths.has(key))
	pieces[0]["parametros"] = {"largos": {"cuello": 0.5, "manga": "corta"}}
	warnings = ProjectIO.wear_pieces(view, pieces)
	check("un largo desconocido o mal escrito: aviso y se ignora", warnings.size() == 2
		and view.lengths_of(key) == {"manga": 1.0, "pernera": 1.0}, str(warnings))
	view.set_piece("base", "tights", false)


## «Largo ▸» solo en prendas con largos y solo puestas; abierto, un deslizador por largo.
func _check_panel(main: Control, view) -> void:
	var panel: Node = null
	for node: Node in main.find_children("*", "ScrollContainer", true, false):
		if node.get("length_buttons") != null and node.get("piece_type") == "ropa":
			panel = node
	check("la pestaña Ropa tiene «Largo»", panel != null)
	if panel == null:
		return
	check("«Largo» solo en las prendas con largos", panel.length_buttons.has("base/tights")
		and not panel.length_buttons.has("makehuman/toigo_camisole_top"))
	check("«Largo» apagado sin la prenda puesta", panel.length_buttons["base/tights"].disabled)
	view.set_piece("base", "tights", true)
	panel.show_lengths("base/tights", true)
	var box: Node = panel.length_boxes.get("base/tights")
	check("abierto: un deslizador por largo", box != null and box.find_children("*", "HSlider", true, false).size() == 2)
	check("el deslizador llega a 2 (M71b)", box != null and box.find_children("*", "HSlider", true, false).all(
		func(slider: HSlider) -> bool: return slider.max_value == GarmentLength.MAX_VALUE and GarmentLength.MAX_VALUE == 2.0))
	check("abierto: la casilla «Dobladillo» (M71a)", box != null and box.find_children("*", "CheckBox", true, false).any(
		func(c: CheckBox) -> bool: return c.text == "Dobladillo"))
	view.set_piece("base", "tights", false)
