extends SceneTree
# Paso F119 (ficha `ruta/pasos/F119_glb_igual.md`): el .glb con pelo sale igual cada vez.
# Exporta dos veces como el editor (BodyView.export_glb, `makehuman/long01`) a user://f119 y comprueba que los dos .glb
# tienen el mismo sha256 (byte a byte, sin quitar nada) y que ninguno lleva un nodo PhysicalBoneSimulator3D.
# Uso: (ulimit -v 4000000; timeout 300 godot --headless --path pruebas/godot -s probar_glb_igual.gd 2>&1 | grep -E 'FALLO|RESULTADO|ERROR')
# Que detecta el fallo: en GlbExporter.write_prepare, quitar «_drop_empty_simulators(character)» -> fallan las dos.

const PACK := "makehuman"
const PIECE := "long01"

var failures := 0
var root_dir: String


func _initialize() -> void:
	root_dir = ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	await process_frame
	await _run()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _run() -> void:
	var tmp := ProjectSettings.globalize_path("user://f119")
	DirAccess.make_dir_recursive_absolute(tmp)
	var main: Control = load(root_dir.path_join("godot/app/main.gd")).new()
	root.add_child(main)
	await process_frame
	var view = main.body_view
	view.life_on = false
	check("pone el peinado", view.set_piece(PACK, PIECE, true))
	await process_frame
	var paths := [tmp.path_join("uno.glb"), tmp.path_join("dos.glb")]
	for path: String in paths:
		check("exporta %s" % path.get_file(), view.export_glb(path) == OK)
	var a := FileAccess.get_sha256(paths[0])
	check("los dos .glb, el mismo sha256", a != "" and a == FileAccess.get_sha256(paths[1]))
	for path: String in paths:
		var bytes := FileAccess.get_file_as_bytes(path)
		var json := bytes.slice(20, 20 + bytes.decode_u32(12)).get_string_from_utf8() if bytes.size() > 20 else ""
		check("%s sin nodo PhysicalBoneSimulator3D" % path.get_file(), json != "" and not json.contains("PhysicalBoneSimulator3D"))
	main.queue_free()
	await process_frame
