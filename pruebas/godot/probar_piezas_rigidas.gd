extends SceneTree
# M47a (ficha `ruta/pasos/M47_piezas_rigidas_ligeras.md` §6 y §8): las piezas que siguen al cuerpo con formas de
# traslación o de caja (RigidShapes) se ponen sin formas y siguen al cuerpo con X en sus bind poses. (1) Las de la
# ficha se detectan como rígidas y se ponen sin formas; los cascos y el sombrero, también sin sus expresiones (expr_*:
# no se mueven al abrir la boca, decisión del usuario 2026-12-17); una gorra y los tentáculos, no. (2) Con 4 cuerpos (deslizadores
# al mínimo, al máximo, una mezcla y Altura 0,65), la posición final de sus vértices (piel + formas) es la de antes
# (la misma malla con sus formas, sin X). (3) Colas y tiburón, también con sus cadenas (PieceChains.build) en esos
# cuerpos. (4) El .glb del personaje con una pieza rígida (una caja y una traslación) sale igual. Mide las normales
# (con escala por ejes cambian algo) y la memoria de formas ahorrada por pieza (blend_shape_data de la tarjeta). Sin ventana.
# M47b (§10): su .glb ya no trae formas; «antes» = la misma malla con las formas rehechas desde «rigida» de su ficha
# (forma = p + (s − 1)·p + t). (5) Las 12 traen «rigida», su .glb no tiene formas y se ponen sin detectar (con el meta
# de la ficha); un «rigida» mal escrito no vale en scan (un pack temporal en la carpeta de salida).
# (6) Verdad independiente: datos/piezas_rigidas_ref.json, 16 vértices por pieza y cuerpo (posición final, metros), medidos
# con los packs v1 (formas en el .glb) antes de M47b (2026-12-17): «ahora» a ≤ DIFF_MM de ellos (un t mal escrito salta).
# Uso: (ulimit -v 8000000; timeout 900 godot --headless --path pruebas/godot -s probar_piezas_rigidas.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')
# Escribe pruebas/fase_3/salida/piezas_rigidas/<pieza>_{antes,ahora}.glb.

const MeshBaker := preload("res://../../godot/addons/creador/mesh_baker.gd")
const BodyPiece := preload("res://../../godot/addons/creador/body_piece.gd")
const RigidShapes := preload("res://../../godot/addons/creador/rigid_shapes.gd")
const PieceChains := preload("res://../../godot/addons/creador/piece_chains.gd")
const GlbExporter := preload("res://../../godot/addons/creador/glb_exporter.gd")
const PackLibrary := preload("res://../../godot/addons/creador/pack_library.gd")
const SpeciesData := preload("res://../../godot/addons/creador/species_data.gd")
const CharacterUpdater := preload("res://../../godot/addons/creador/character_updater.gd")
const ShapeWeights := preload("res://../../godot/addons/creador/shape_weights.gd")

const DIFF_MM := 0.01  # PROVISIONAL: posición final de un vértice, con M47a frente a sin él
const RIGID := ["claude_colas/colas_kitsune", "claude_cola_tiburon/cola_tiburon", "claude_piezas_crecen/cuernos_muestra",
	"claude_piezas_crecen/puas_muestra", "claude_piezas_crecen/placas_muestra", "claude_piezas_crecen/cristales_muestra",
	"claude_sombreros/sombrero_bruja_cinta", "claude_sombreros/sombrero_bruja_hebilla",
	"claude_cascos_felinos_v2/casco_felino_v2", "claude_cascos_cornudos/casco_cornudo",
	"claude_cascos_medievales/casco_medieval", "claude_sombreros/sombrero_bruja"]  # los 4 últimos, sin sus expresiones
const CHAINED := ["claude_colas/colas_kitsune", "claude_cola_tiburon/cola_tiburon"]
const NOT_RIGID := ["claude_gorras/gorra_plana", "claude_tentaculos/tentaculos_espalda"]
const EXPORTED := ["claude_sombreros/sombrero_bruja_cinta", "claude_cola_tiburon/cola_tiburon"]  # una caja y una traslación
const MIX_SEED := 47
const REF_FILE := "res://datos/piezas_rigidas_ref.json"  # (6)

var failures := 0
var root_dir: String
var library: PackLibrary
var species: SpeciesData
var updater: CharacterUpdater
var bodies: Array[Dictionary] = []
var reference := {}  # (6) pieza → [por cuerpo: {índice: [x, y, z]}]
var out_dir := ProjectSettings.globalize_path("res://").path_join("../fase_3/salida/piezas_rigidas").simplify_path()


const BAD_RIGID := {  # (5) «rigida» mal escrita (o donde no vale) → scan rechaza el pack
	"escala 0": {"rigida": {"height": [[0, 0, 0], [1, 0, 1]]}},
	"faltan números": {"rigida": {"height": [[0, 0], [1, 1, 1]]}},
	"no es un objeto": {"rigida": [[0, 0, 0], [1, 1, 1]]},
	"vacía": {"rigida": {}},
	"no sigue al cuerpo": {"rigida": {"height": [[0, 0, 0], [1, 1, 1]]}, "sigue_al_cuerpo": false},
}


func _initialize() -> void:
	root_dir = ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	DirAccess.make_dir_recursive_absolute(out_dir)
	library = PackLibrary.new()
	for warning: String in library.scan(PackedStringArray([root_dir.path_join("godot/packs")])):
		print("ERROR: ", warning)
	species = SpeciesData.new()
	if species.load_folder(root_dir.path_join("godot/datos/humana")):
		print("ERROR: ", species.error)
		quit(1)
		return
	root.add_child(species.scene)
	species.skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
	updater = CharacterUpdater.new(species)
	bodies = _bodies()
	reference = JSON.parse_string(FileAccess.get_file_as_string(REF_FILE))
	await process_frame
	_check_scan()
	for key: String in NOT_RIGID:
		_check_not_rigid(key)
	for key: String in RIGID:
		_check_piece(key)
	for key: String in CHAINED:
		_check_chains(key)
	for key: String in EXPORTED:
		_check_glb(key)
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


## Los 4 cuerpos: deslizadores al mínimo, al máximo, una mezcla fija y Altura 0,65 (height 0, como probar_fisica_piezas).
func _bodies() -> Array[Dictionary]:
	var low := {}
	var high := {}
	var mix := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = MIX_SEED
	for key: String in ShapeWeights.neutral_values(species.sliders):
		low[key] = 0.0
		high[key] = 1.0
		mix[key] = rng.randf()
	return [{"nombre": "mínimo", "valores": low}, {"nombre": "máximo", "valores": high},
		{"nombre": "mezcla", "valores": mix}, {"nombre": "Altura 0,65", "valores": {"height": 0.0}}]


func _set_body(body: Dictionary) -> void:
	updater.update(body["valores"], false)


## [antes, ahora]: la misma pieza puesta dos veces; «antes», con su malla con las formas rehechas desde «rigida» y sin
## las formas rígidas (como era sin M47a); «ahora», como la pone BodyPiece.attach; las dos siguen al cuerpo de ahora.
## original: la malla con formas (rehechas).
func _pair(key: String) -> Array:
	var scene: Node3D = library.load_piece(key.get_base_dir(), key.get_file())
	var before: MeshInstance3D = BodyPiece.attach(scene, species.skeleton)
	var original := _with_shapes(before.mesh, RigidShapes.shapes_of(before))
	before.mesh = original
	before.remove_meta(RigidShapes.SHAPES_META)
	var after: MeshInstance3D = BodyPiece.attach(library.load_piece(key.get_base_dir(), key.get_file()), species.skeleton)
	for piece: MeshInstance3D in [before, after]:
		updater.pieces.append(piece)
		BodyPiece.follow(piece, species.mesh)
	return [before, after, original]


func _drop(pair: Array) -> void:
	for k in 2:
		updater.pieces.erase(pair[k])
		BodyPiece.detach(pair[k])


## M47b: la malla con las formas rígidas como formas de verdad (forma = p + (s − 1)·p + t), con su material.
func _with_shapes(mesh: ArrayMesh, shapes: Dictionary) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var morphs := {}
	for name: String in shapes:
		var t: Vector3 = shapes[name][0]
		var s: Vector3 = shapes[name][1]
		var delta := PackedVector3Array()
		delta.resize(vertices.size())
		for i in vertices.size():
			delta[i] = (s - Vector3.ONE) * vertices[i] + t
		morphs[name] = delta
	var out := MeshBaker.with_morphs(arrays, morphs)
	out.surface_set_material(0, mesh.surface_get_material(0))
	return out


## (5) Las 12 traen «rigida» y su .glb, sin formas; un «rigida» mal escrito no vale en scan (y uno bueno, sí).
func _check_scan() -> void:
	for key: String in RIGID:
		var scene: Node3D = library.load_piece(key.get_base_dir(), key.get_file())
		var mesh: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
		var card := library.piece(key.get_base_dir(), key.get_file())
		check("%s: trae «rigida» y su .glb no tiene formas" % key, card.get("rigida", {}).size() > 0
			and mesh.mesh.get_blend_shape_count() == 0 and RigidShapes.shapes_of(mesh).size() == card["rigida"].size(),
			"%d formas" % card.get("rigida", {}).size())
		scene.free()
	var good := _scan_one({"rigida": {"height": [[0, 0.01, 0], [1, 1.02, 1]]}})
	check("pack temporal con un «rigida» bueno: vale", good.is_empty(), str(good))
	for label: String in BAD_RIGID:
		var warnings := _scan_one(BAD_RIGID[label])
		check("«rigida» mal escrita (%s): no vale" % label, warnings.size() == 1 and "rigida" in warnings[0], str(warnings))


## Los avisos de scan con un pack temporal de una pieza (la de cuernos_muestra) con los campos de more.
func _scan_one(more: Dictionary) -> Array[String]:
	var folder := out_dir.path_join("pack_temporal")
	var pack_dir := folder.path_join("p")
	DirAccess.make_dir_recursive_absolute(pack_dir)
	DirAccess.copy_absolute(root_dir.path_join("godot/packs/claude_piezas_crecen/cuernos_muestra.glb"),
		pack_dir.path_join("pieza.glb"))
	var card := {"id": "pieza", "tipo": "accesorio", "ranura": "accesorio", "archivo": "pieza.glb", "sigue_al_cuerpo": true}
	card.merge(more, true)
	var pack := {"formato": PackLibrary.FORMAT, "version": 2, "id": "temporal", "nombre": "temporal", "autor": "prueba",
		"licencia": "CC0-1.0", "piezas": [card]}
	var file := FileAccess.open(pack_dir.path_join("pack.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(pack))
	file.close()
	return PackLibrary.new().scan(PackedStringArray([folder]))


## [lo que más se aparta un vértice (mm), el mayor ángulo entre normales (grados)].
func _gap(a: MeshInstance3D, b: MeshInstance3D) -> Vector2:
	var baked_a := MeshBaker.bake(a, species.skeleton)
	var baked_b := MeshBaker.bake(b, species.skeleton)
	return _gap_arrays(baked_a["vertices"], baked_b["vertices"], baked_a["normals"], baked_b["normals"])


func _gap_arrays(va: PackedVector3Array, vb: PackedVector3Array, na: PackedVector3Array, nb: PackedVector3Array) -> Vector2:
	if va.size() != vb.size() or va.is_empty():
		return Vector2(INF, INF)
	var worst := 0.0
	var angle := 0.0
	for i in va.size():
		worst = maxf(worst, va[i].distance_to(vb[i]))
		if na.size() == va.size() and nb.size() == vb.size():
			angle = maxf(angle, rad_to_deg(na[i].angle_to(nb[i])))
	return Vector2(worst * 1000.0, angle)


## (6) Lo que más se aparta (mm) un vértice de muestra ({índice: [x, y, z]}) de la pieza horneada.
func _gap_reference(piece: MeshInstance3D, samples: Dictionary) -> float:
	var baked: PackedVector3Array = MeshBaker.bake(piece, species.skeleton)["vertices"]
	var worst := 0.0
	for index: String in samples:
		var i := int(index)
		if i >= baked.size():
			return INF
		worst = maxf(worst, baked[i].distance_to(Vector3(samples[index][0], samples[index][1], samples[index][2])))
	return worst * 1000.0


## (1) en negativo: una pieza que no es rígida se pone con sus formas.
func _check_not_rigid(key: String) -> void:
	var scene: Node3D = library.load_piece(key.get_base_dir(), key.get_file())
	var mesh: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
	check("%s: no es rígida" % key, RigidShapes.detect(mesh.mesh).is_empty())
	var count: int = mesh.mesh.get_blend_shape_count()
	var put: MeshInstance3D = BodyPiece.attach(scene, species.skeleton)
	check("%s: se pone con sus formas" % key, put != null and put.mesh.get_blend_shape_count() == count and count > 0
		and RigidShapes.shapes_of(put).is_empty(), "%d formas" % count)
	BodyPiece.detach(put)


## (1) y (2).
func _check_piece(key: String) -> void:
	var pair := _pair(key)
	var original: ArrayMesh = pair[2]
	var shapes := RigidShapes.shapes_of(pair[1])
	var boxes := shapes.values().filter(func(fit: Array) -> bool: return fit[1] != Vector3.ONE).size()
	var own := range(original.get_blend_shape_count()).filter(func(k: int) -> bool:
		return not ShapeWeights.is_expression(original.get_blend_shape_name(k))).size()
	check("%s: es rígida y se pone sin formas" % key, not shapes.is_empty() and shapes.size() == own
		and pair[1].mesh.get_blend_shape_count() == 0, "%d formas (%d cajas)" % [shapes.size(), boxes])
	var saved := _shape_bytes(original)
	print("  MEDIDA %s: memoria de formas ahorrada %.2f MB (%d formas × %d vértices)"
		% [key, saved / 1048576.0, original.get_blend_shape_count(), original.surface_get_array_len(0)])
	var worst := Vector2.ZERO
	var from_ref := 0.0 if reference.has(key) else INF
	for b in bodies.size():
		_set_body(bodies[b])
		var gap := _gap(pair[0], pair[1])
		worst = Vector2(maxf(worst.x, gap.x), maxf(worst.y, gap.y))
		if reference.has(key):
			from_ref = maxf(from_ref, _gap_reference(pair[1], reference[key][b]))
	print("  MEDIDA %s: con los 4 cuerpos, a %.6f mm de antes; normales a %.4f° como mucho" % [key, worst.x, worst.y])
	check("%s: con los 4 cuerpos, donde las muestras de los packs v1" % key, from_ref <= DIFF_MM, "%.6f mm" % from_ref)
	check("%s: con los 4 cuerpos, sus vértices donde antes" % key, worst.x <= DIFF_MM, "%.6f mm" % worst.x)
	var still := _with_expressions(pair[1])
	check("%s: no se mueve con las expresiones (boca abierta, parpadeo…)" % key, still <= DIFF_MM, "%.6f mm" % still)
	_drop(pair)


## Lo que se aparta (mm) la pieza al poner a 1 todas las expresiones del cuerpo.
func _with_expressions(piece: MeshInstance3D) -> float:
	var quiet: PackedVector3Array = MeshBaker.bake(piece, species.skeleton)["vertices"]
	var body: MeshInstance3D = species.mesh
	var expressions := range(body.mesh.get_blend_shape_count()).filter(func(k: int) -> bool:
		return ShapeWeights.is_expression(body.mesh.get_blend_shape_name(k)))
	for k: int in expressions:
		body.set_blend_shape_value(k, 1.0)
	BodyPiece.follow(piece, body)
	var gap := _gap_arrays(quiet, MeshBaker.bake(piece, species.skeleton)["vertices"], [], [])
	for k: int in expressions:
		body.set_blend_shape_value(k, 0.0)
	BodyPiece.follow(piece, body)
	return gap.x


## Bytes de las formas de la malla en la tarjeta (blend_shape_data de su superficie 0).
func _shape_bytes(mesh: ArrayMesh) -> int:
	var surface := RenderingServer.mesh_get_surface(mesh.get_rid(), 0)
	return (surface.get("blend_shape_data", PackedByteArray()) as PackedByteArray).size()


## (3) con cadenas: hechas con la mezcla (como BodyView._hang_chains: tras follow, sin otro follow) y seguidas en los
## 4 cuerpos.
func _check_chains(key: String) -> void:
	_set_body(bodies[2])
	var pair := _pair(key)
	var entries := PieceChains.entries_of(library.piece(key.get_base_dir(), key.get_file()))
	var prefixes := [PieceChains.prefix_of(key) + "antes_", PieceChains.prefix_of(key) + "ahora_"]
	var made: Array = []
	for k in 2:
		made.append(PieceChains.build(pair[k], species.skeleton, entries, prefixes[k], pair[k].mesh))
	check("%s: cadenas hechas en las dos" % key, made[0].size() == entries.size() and made[1].size() == entries.size()
		and not entries.is_empty(), "%d" % made[1].size())
	var joints := 0.0  # PieceChains._shaped_points: las articulaciones, donde antes
	for c in made[0].size():
		for b in made[0][c].size():
			joints = maxf(joints, species.skeleton.get_bone_global_rest(species.skeleton.find_bone(made[0][c][b])).origin
				.distance_to(species.skeleton.get_bone_global_rest(species.skeleton.find_bone(made[1][c][b])).origin))
	print("  MEDIDA %s: articulaciones de las cadenas a %.6f mm de antes" % [key, joints * 1000.0])
	check("%s: articulaciones de las cadenas donde antes" % key, joints * 1000.0 <= DIFF_MM, "%.6f mm" % (joints * 1000.0))
	var worst := _gap(pair[0], pair[1])
	for body in bodies:
		_set_body(body)
		var gap := _gap(pair[0], pair[1])
		worst = Vector2(maxf(worst.x, gap.x), maxf(worst.y, gap.y))
	print("  MEDIDA %s con cadenas: recién hechas y con los 4 cuerpos, a %.6f mm de antes" % [key, worst.x])
	check("%s con cadenas: sus vértices donde antes" % key, worst.x <= DIFF_MM, "%.6f mm" % worst.x)
	_drop(pair)
	for prefix: String in prefixes:
		PieceChains.remove(species.skeleton, prefix)


## (4) El .glb del personaje (pose T, deslizadores al máximo) con la pieza: el de antes y el de ahora.
func _check_glb(key: String) -> void:
	_set_body(bodies[1])
	var pair := _pair(key)
	var read := []
	for k in 2:
		var path := out_dir.path_join("%s_%s.glb" % [key.get_file(), ["antes", "ahora"][k]])
		var error := GlbExporter.save(species.mesh, species.skeleton, species.manifest["bones"]["sockets"], path, true,
			[pair[k]], true)
		read.append(_read_piece(path) if error == OK else [])
	var gap := Vector2(INF, INF)
	if not read[0].is_empty() and not read[1].is_empty():
		gap = _gap_arrays(read[0][0], read[1][0], read[0][1], read[1][1])
	print("  MEDIDA %s en el .glb: a %.6f mm de antes; normales a %.4f° como mucho" % [key, gap.x, gap.y])
	check("%s: el .glb del personaje sale igual" % key, gap.x <= DIFF_MM, "%.6f mm" % gap.x)
	_drop(pair)


## [posiciones, normales] de la pieza del .glb (la malla que no es el cuerpo, que va primero); [] si no está.
func _read_piece(path: String) -> Array:
	var state := GLTFState.new()
	if GLTFDocument.new().append_from_file(path, state) != OK or state.get_meshes().size() != 2:
		return []
	var arrays := state.get_meshes()[1].mesh.get_surface_arrays(0)
	return [arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_NORMAL]]
