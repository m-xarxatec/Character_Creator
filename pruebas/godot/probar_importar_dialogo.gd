extends SceneTree
# M78: «Importar pieza…» de la pestaña Accesorios (PiecesPanel.import_piece). Con el .glb de 13.3h entra como pieza propia
# y sale en la lista; con un archivo que no vale avisa y no cambia nada. Sin ventana. Escribe una carpeta propia_* en
# user://packs y la borra al acabar. Pelo y Ropa no llevan el botón.
# Uso: (prlimit --as=4096000000 timeout 120 godot --headless --path pruebas/godot -s probar_importar_dialogo.gd 2>&1 | grep -E 'FALLO|RESULTADO|ERROR')
# Que detecta el fallo: en PiecesPanel.import_piece, no llamar a view.rescan_packs() -> falla «sale en la lista»; en
# PiecesPanel.type_has_import, devolver siempre true -> falla «Pelo no lleva el botón».

const GOOD := "res://../../pruebas/capturas/13.3h/con_textura.glb"
const BAD := "user://importar_dialogo_malo.glb"

var failures := 0


func _initialize() -> void:
	var view = load(_repo("godot/app/body_view.gd")).new()
	root.add_child(view)
	await process_frame
	check("la vista carga", view.error == "", view.error)
	var panel = _panel(view, "accesorio")
	var hair = _panel(view, "pelo")
	check("Accesorios lleva el botón", panel.list.get_node_or_null("ImportarPieza") != null)
	check("Pelo no lleva el botón", hair.list.get_node_or_null("ImportarPieza") == null)
	var before: int = panel.buttons.size()
	var f := FileAccess.open(BAD, FileAccess.WRITE)
	f.store_string("esto no es un glb")
	f.close()
	var error: String = panel.import_piece(ProjectSettings.globalize_path(BAD))
	check("archivo malo: da el motivo", error != "", error)
	check("archivo malo: no cambia la lista", panel.buttons.size() == before)
	DirAccess.remove_absolute(BAD)
	error = panel.import_piece(ProjectSettings.globalize_path(GOOD))
	check("archivo bueno: sin error", error == "", error)
	check("archivo bueno: sale en la lista", panel.buttons.size() == before + 1, "%d -> %d" % [before, panel.buttons.size()])
	check("y mantiene el botón", panel.list.get_node_or_null("ImportarPieza") != null)
	for key: String in panel.buttons.keys():
		if view.library.is_own(key.get_base_dir()):
			view.library.delete_own(key.get_base_dir())
	view.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func _panel(view, type: String):
	var panel = load(_repo("godot/app/pieces_panel.gd")).new()
	root.add_child(panel)
	panel.setup(view, type)
	return panel


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _repo(path: String) -> String:
	return ProjectSettings.globalize_path("res://").path_join("../..").path_join(path).simplify_path()
