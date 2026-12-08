extends SceneTree
# M20a (ruta/pasos/M20a_objetos_en_agarre.md): un objeto rígido de pack (claude_objetos/baston) en los puntos de
# agarre, con sus zonas, con el programa entero (main.gd). Sin ventana.
# - Editor: se cuelga de socket_hand_r; sus mallas conservan COLOR_0 (zonas madera 0, metal 1, cuero 2) y el material
#   las usa; «Colocar» (RigidPiece.set_place) lo lleva a los otros tres anclajes y sigue al hueso.
# - M20b (ruta/pasos/M20b_escudos.md): el escudo redondo (claude_escudos) se cuelga de socket_hand_l con sus zonas
#   (madera 0, metal 1, cuero 2), «Colocar» lo lleva a socket_back y sale en el .glb con una superficie por zona.
# - .glb: una superficie por zona (baston_m0_zona0/1/2) y la del metal, metálica; GLTFDocument la relee.
# - Como antes: sin keep_colors, PieceImport y GlbInspect quitan COLOR_0 (piezas del usuario) y el halo, sin zonas.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_objetos_agarre.gd 2>&1 | grep -E 'FALLO|RESULTADO|ERROR')
# Que detecta el fallo: en PieceImport._mesh, sin ARRAY_COLOR -> «editor: zonas del objeto» y «.glb: una superficie
# por zona»; en GlbInspect._clean_mesh, sin COLOR_0 en kept -> lo mismo. M20b: un escudo sin cuero (zona g) en
# generar_escudos.py -> «escudo: zonas» y «.glb: el escudo, una superficie por zona».
# F72 (ruta/pasos/F72_giro_agarre.md): el escudo pasado a socket_back con «Colocar» sale girado (cara hacia atrás, fuera
# del cuerpo), volver a la mano lo deja como estaba y cada cambio de punto de agarre es UN paso de Deshacer.
# Sin la entrada socket_back de godot/addons/creador/agarres.json -> «espalda: cara hacia atrás» y «espalda: fuera del cuerpo».
# M20c (ruta/pasos/M20c_hacha_maza.md): hacha y maza de claude_objetos en socket_hand_r con sus 3 zonas y en el .glb;
# sin el cuero (CUERO quitado de AXE_PARTS) -> «hacha: zonas» y «.glb: hacha y maza, una superficie por zona».

const PieceImport := preload("res://../../godot/addons/creador/piece_import.gd")
const RigidPiece := preload("res://../../godot/addons/creador/rigid_piece.gd")
const ZoneExport := preload("res://../../godot/addons/creador/zone_export.gd")
const STAFF := "claude_objetos/baston"
const HALO := "base/halo"
const SHIELD := "claude_escudos/escudo_redondo"
const AXE := "claude_objetos/hacha"
const MACE := "claude_objetos/maza"
const PlaceRow := preload("res://../../godot/app/place_row.gd")
const ProjectIO := preload("res://../../godot/app/project_io.gd")
const BACK_GAP_MM := 0.0  # PROVISIONAL (F72): el escudo en la espalda no entra en el cuerpo (medida real en la ficha F72)
const SOCKETS := ["socket_hand_l", "socket_back", "socket_hip", "socket_hand_r"]
const OUT := "user://prueba_objetos_agarre.glb"
const FOLLOW_MM := 0.1  # aprobado 2026-12-08 (medida real 0,000 mm; como probar_espada)

var failures := 0


func _initialize() -> void:
	var main: Control = load(ProjectSettings.globalize_path("res://").path_join("../../godot/app/main.gd").simplify_path()).new()
	root.add_child(main)
	await process_frame
	var view = main.body_view
	check("el bastón se pone", view.set_piece(STAFF.get_base_dir(), STAFF.get_file(), true))
	var holder: BoneAttachment3D = view.accessories.get(STAFF)
	check("colgado de socket_hand_r", holder != null and holder.bone_name == "socket_hand_r")
	if holder == null:
		return _end(main)
	_check_zones(view, holder)
	await _check_sockets(view, holder)
	await _check_shield(view)
	await _check_grip(main, view)
	_check_tools(view)
	_check_glb(view)
	_check_as_before(view)
	_end(main)


func _end(main: Control) -> void:
	main.free()
	DirAccess.remove_absolute(OUT)
	DirAccess.remove_absolute(OUT.get_basename() + ".tres")
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _codes(mesh: Mesh) -> Array:
	var found := {}
	for code in ZoneExport.codes(mesh.surface_get_arrays(0)):
		found[code] = true
	var keys := found.keys()
	keys.sort()
	return keys


func _check_zones(view, holder: BoneAttachment3D) -> void:
	var meshes := RigidPiece.meshes(holder)
	var codes := _codes(meshes[0].mesh) if meshes.size() == 1 else []
	check("editor: zonas del objeto (COLOR_0: 0, 1 y 2)", codes == [0, 1, 2], str(codes))
	var material := meshes[0].material_override as ShaderMaterial
	check("editor: el material usa las zonas", material.get_shader_parameter("has_zones") == true)
	var zones: Array = view.piece_zones.get(STAFF, {}).keys()
	zones.sort()
	check("editor: las 3 zonas de pack.json", zones == [0, 1, 2], str(zones))


## «Colocar»: cada anclaje, y el bastón sigue al hueso.
func _check_sockets(view, holder: BoneAttachment3D) -> void:
	var skeleton: Skeleton3D = view.species.skeleton
	for socket: String in SOCKETS:
		var ok := RigidPiece.set_place(holder, socket, Transform3D.IDENTITY)
		await process_frame
		var bone := skeleton.find_bone(socket)
		var wanted := skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin
		var gap := holder.global_position.distance_to(wanted) * 1000.0
		check("Colocar: en %s" % socket, ok and holder.bone_name == socket and gap < FOLLOW_MM, "%.3f mm" % gap)
	var hand := skeleton.find_bone("RightHand")
	var before := holder.global_position
	skeleton.set_bone_pose_rotation(hand, skeleton.get_bone_pose_rotation(hand) * Quaternion(Vector3.RIGHT, 1.0))
	await process_frame
	var bone := skeleton.find_bone("socket_hand_r")
	var wanted := skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin
	check("sigue a la mano al girarla", holder.global_position.distance_to(before) > 0.001
		and holder.global_position.distance_to(wanted) * 1000.0 < FOLLOW_MM)
	skeleton.set_bone_pose_rotation(hand, skeleton.get_bone_pose_rotation(hand) * Quaternion(Vector3.RIGHT, -1.0))


## M20b: el escudo, en la mano izquierda (de serie) con sus zonas, y en la espalda con «Colocar».
func _check_shield(view) -> void:
	check("escudo: se pone", view.set_piece(SHIELD.get_base_dir(), SHIELD.get_file(), true))
	var holder: BoneAttachment3D = view.accessories.get(SHIELD)
	check("escudo: colgado de socket_hand_l", holder != null and holder.bone_name == "socket_hand_l")
	if holder == null:
		return
	var meshes := RigidPiece.meshes(holder)
	var codes := _codes(meshes[0].mesh) if meshes.size() == 1 else []
	var zones: Array = view.piece_zones.get(SHIELD, {}).keys()
	zones.sort()
	check("escudo: zonas (COLOR_0 y pack.json: 0, 1 y 2)", codes == [0, 1, 2] and zones == [0, 1, 2], "%s %s" % [codes, zones])
	var skeleton: Skeleton3D = view.species.skeleton
	var ok := RigidPiece.set_place(holder, "socket_back", Transform3D.IDENTITY)
	await process_frame
	var wanted := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("socket_back")).origin
	var gap := holder.global_position.distance_to(wanted) * 1000.0
	check("escudo: Colocar en socket_back", ok and holder.bone_name == "socket_back" and gap < FOLLOW_MM, "%.3f mm" % gap)


## F72: el escudo, desde «Colocar» (el desplegable de hueso), a la espalda ya girado y de vuelta a la mano; con Deshacer.
func _check_grip(main: Control, view) -> void:
	var row := PlaceRow.new()  # el «Colocar» de la interfaz, con el Deshacer del editor
	main.add_child(row)
	row.setup(view, SHIELD, main.editor)
	var holder: BoneAttachment3D = view.accessories[SHIELD]
	var skeleton: Skeleton3D = view.species.skeleton
	var editor = main.editor
	var usual := RigidPiece.default_place(view.library.piece(SHIELD.get_base_dir(), SHIELD.get_file()))
	RigidPiece.set_place(holder, usual["hueso"], usual["place"])  # _check_shield la dejó en la espalda
	var hand_place := RigidPiece.get_place(holder)
	var before: Array = ProjectIO.undo_state(view)
	_pick_bone(row, "socket_back")
	await process_frame
	var facing := (holder.global_transform.basis * RigidPiece.get_place(holder).basis * Vector3.BACK).normalized()
	check("F72: espalda: cara hacia atrás", holder.bone_name == "socket_back" and facing.z < -0.99, str(facing))
	var gap := _body_gap_mm(holder, skeleton)
	check("F72: espalda: fuera del cuerpo", gap >= BACK_GAP_MM, "%.1f mm" % gap)
	var after: Array = ProjectIO.undo_state(view)
	editor.undo()
	holder = view.accessories[SHIELD]  # Deshacer puede volver a crear la pieza
	check("F72: Deshacer vuelve a la mano (un paso)", ProjectIO.undo_state(view) == before and holder.bone_name == "socket_hand_l")
	editor.redo()
	holder = view.accessories[SHIELD]
	check("F72: Rehacer lo lleva a la espalda", ProjectIO.undo_state(view) == after and holder.bone_name == "socket_back")
	_pick_bone(row, "socket_hand_l")
	check("F72: de vuelta a la mano, como estaba", holder.bone_name == "socket_hand_l"
		and RigidPiece.get_place(holder).is_equal_approx(hand_place))
	row.close()
	row.free()


func _pick_bone(row, bone: String) -> void:
	for i in row.bones.item_count:
		if not row.bones.is_item_separator(i) and row.bones.get_item_metadata(i) == bone:
			row.bones.item_selected.emit(i)
			return
	check("F72: el desplegable tiene " + bone, false)


## Holgura en mm entre la espalda del cuerpo (su z mínima bajo la pieza) y el punto de la pieza más adelantado;
## negativa si la pieza entra en el cuerpo.
func _body_gap_mm(holder: BoneAttachment3D, skeleton: Skeleton3D) -> float:
	var body: MeshInstance3D = null
	var most := 0
	for child in skeleton.get_children():
		if child is MeshInstance3D and child.mesh.surface_get_array_len(0) > most:
			most = child.mesh.surface_get_array_len(0)
			body = child
	var piece: MeshInstance3D = RigidPiece.meshes(holder)[0]
	var points: Array[Vector3] = []
	for v: Vector3 in piece.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		points.append(piece.global_transform * v)
	var back_z := 1e9
	var lo := Vector3(1e9, 1e9, 1e9)
	var hi := -lo
	for p in points:
		lo = lo.min(p)
		hi = hi.max(p)
	for v: Vector3 in body.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var w := body.global_transform * v
		if w.x >= lo.x and w.x <= hi.x and w.y >= lo.y and w.y <= hi.y:
			back_z = minf(back_z, w.z)
	return (back_z - hi.z) * 1000.0 if back_z < 1e8 else 0.0


## M20c: hacha y maza, en la mano derecha, con sus 3 zonas.
func _check_tools(view) -> void:
	for id: String in [AXE, MACE]:
		var name := id.get_file()
		check("%s: se pone" % name, view.set_piece(id.get_base_dir(), name, true))
		var holder: BoneAttachment3D = view.accessories.get(id)
		check("%s: colgada de socket_hand_r" % name, holder != null and holder.bone_name == "socket_hand_r")
		if holder == null:
			continue
		var meshes := RigidPiece.meshes(holder)
		var codes := _codes(meshes[0].mesh) if meshes.size() == 1 else []
		var zones: Array = view.piece_zones.get(id, {}).keys()
		zones.sort()
		check("%s: zonas (COLOR_0 y pack.json: 0, 1 y 2)" % name, codes == [0, 1, 2] and zones == [0, 1, 2], "%s %s" % [codes, zones])


## El .glb: una superficie por zona, la del metal metálica; se relee.
func _check_glb(view) -> void:
	check("se exporta", view.export_glb(OUT) == OK)
	var bytes := FileAccess.get_file_as_bytes(OUT)
	var gltf: Dictionary = JSON.parse_string(bytes.slice(20, 20 + bytes.decode_u32(12)).get_string_from_utf8())
	var names := {}
	for material: Dictionary in gltf.get("materials", []):
		names[material.get("name", "")] = material
	var wanted := ["baston_m0_zona0", "baston_m0_zona1", "baston_m0_zona2"]
	check(".glb: una superficie por zona", wanted.all(func(n: String) -> bool: return names.has(n)), str(names.keys()))
	var metal: float = names.get("baston_m0_zona1", {}).get("pbrMetallicRoughness", {}).get("metallicFactor", 0.0)
	check(".glb: el metal, metálico", metal > 0.0, str(metal))
	var state := GLTFState.new()
	var reread := GLTFDocument.new().append_from_file(OUT, state) == OK
	var found := state.get_materials().filter(func(m: Material) -> bool: return m.resource_name in wanted).size()
	check(".glb: se relee con las 3 zonas", reread and found == 3, str(found))
	var shield := ["escudo_redondo_m0_zona0", "escudo_redondo_m0_zona1", "escudo_redondo_m0_zona2"]
	check(".glb: el escudo, una superficie por zona", shield.all(func(n: String) -> bool: return names.has(n)))
	var tools := []
	for tool: String in ["hacha", "maza"]:
		for zone in 3:
			tools.append("%s_m0_zona%d" % [tool, zone])
	check(".glb: hacha y maza, una superficie por zona", tools.all(func(n: String) -> bool: return names.has(n)), str(names.keys()))


## Lo de antes: sin keep_colors no llega COLOR_0 (piezas del usuario); el halo, de generador, sin zonas.
func _check_as_before(view) -> void:
	var path: String = view.library.piece_file(STAFF.get_base_dir(), STAFF.get_file())
	var plain := PieceImport.read(path)
	var arrays: Array = plain["partes"][0]["mesh"].surface_get_arrays(0) if plain["error"] == "" else []
	check("sin keep_colors: sin COLOR_0 y con su aviso", plain["error"] == "" and arrays[Mesh.ARRAY_COLOR] == null
		and plain["avisos"].size() > 0, str(plain["avisos"]))
	check("el halo se pone", view.set_piece(HALO.get_base_dir(), HALO.get_file(), true))
	var halo := RigidPiece.meshes(view.accessories[HALO])
	check("el halo, sin zonas, como antes", (halo[0].material_override as ShaderMaterial).get_shader_parameter("has_zones") != true)
