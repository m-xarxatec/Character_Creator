extends SceneTree
# Paso F8: código de personaje (godot/addons/creador/character_code.gd + body_actions.gd). Sin ventana.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_codigo_personaje.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO')
# (Las líneas «ERROR: Decompression failed» del motor al probar textos rotos son esperadas.)
# Detecta el fallo: en CharacterCode.encode quitar «data["personajes"][0].erase» sobre otro campo, o borrar los
# deslizadores del preset -> falla la ida y vuelta; hacer que decode no mire MAX_RAW -> falla la bomba.

var failures := 0
var godot_dir := ProjectSettings.globalize_path("res://").path_join("../../godot").simplify_path()
const LENGTH_LIMIT := 4000  # PROVISIONAL: caracteres de un personaje típico (medida real en MEDIDA)


func _initialize() -> void:
	var Code: GDScript = load(godot_dir.path_join("addons/creador/character_code.gd"))
	var main: Control = load(godot_dir.path_join("app/main.gd")).new()
	root.add_child(main)
	await process_frame
	var actions = main.body_actions
	_check_roundtrip(main, actions, Code)
	_check_new_field(Code)
	_check_bad_texts(main, actions, Code)
	_check_missing_piece(main, actions)
	main.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func _look(main: Control) -> String:
	return str([main.editor.values.height, main.editor.values.muscle, main.editor.values.weight])


func _check_roundtrip(main: Control, actions, Code: GDScript) -> void:
	main.editor.set_value("height", 0.8)
	main.editor.set_value("muscle", 0.9)
	main.editor.set_value("weight", 0.2)
	actions.view.set_piece("makehuman", "short02", true)
	actions.view.set_piece_color("makehuman/short02", Color(0.2, 0.4, 0.6))
	var code: String = actions.character_code()
	var text_before: String = actions.autosave_text()
	var look := _look(main)
	print("MEDIDA: código de un personaje con 3 deslizadores y una pieza = %d caracteres" % code.length())
	check("empieza por GM1:", code.begins_with("GM1:"))
	check("solo caracteres seguros para URL", code.substr(4).length() == code.length() - 4 and not (" " in code) and not ("+" in code) and not ("/" in code) and not ("=" in code))
	check("largo razonable (PROVISIONAL)", code.length() < LENGTH_LIMIT, str(code.length()))
	check("mismo personaje, mismo código", code == actions.character_code())
	var decoded: Dictionary = Code.decode(code)
	var character: Dictionary = decoded["proyecto"]["personajes"][0]
	check("sin errores", decoded["error"] == "", decoded["error"])
	check("no lleva miniatura, pose ni posición", decoded["proyecto"]["miniatura"] == "" and character["pose"]["huesos"].is_empty()
		and character["posicion"] == [0, 0, 0])
	main.editor.set_value("height", 0.1)  # cambiar el personaje
	main.editor.set_value("muscle", 0.1)
	main.editor.set_value("weight", 0.9)
	actions.view.set_piece("makehuman", "short02", false)
	check("pegar válido pregunta y aún no cambia nada", actions.paste_code(code) == "" and actions.paste_dialog.visible
		and _look(main) != look)
	actions.paste_dialog.hide()
	actions.paste_dialog.canceled.emit()
	check("Cancelar no cambia nada", _look(main) != look and actions.pending_paste.is_empty())
	actions.confirm_paste()
	check("Cancelar y confirmar sin nada pendiente no hace nada", _look(main) != look)
	actions.paste_code(code)
	actions.paste_dialog.confirmed.emit()
	actions.paste_dialog.hide()
	check("ida y vuelta: mismos deslizadores", _look(main) == look, _look(main) + " vs " + look)
	check("ida y vuelta: misma pieza y color", actions.view.is_on("makehuman/short02")
		and actions.view.piece_color("makehuman/short02").is_equal_approx(Color(0.2, 0.4, 0.6)))
	check("ida y vuelta: mismo código al volver a copiar", actions.character_code() == code)
	check("lo pegado queda sin nombre y con cambios", actions.current_path == "" and actions.has_changes())
	check("ida y vuelta: igual que el .gmolde (el preset es el mismo)", actions.autosave_text() != "" and text_before != ""
		and str(JSON.parse_string(text_before)["personajes"][0]["preset"]) == str(JSON.parse_string(actions.autosave_text())["personajes"][0]["preset"]))


## Un campo nuevo en el proyecto viaja solo, sin tocar el codificador.
func _check_new_field(Code: GDScript) -> void:
	var PF: GDScript = load(godot_dir.path_join("addons/creador/project_file.gd"))
	var project: Dictionary = PF.new_project("x", {"version": 1, "especie": "humana"})
	project["personajes"][0]["cuernos"] = {"largo": 2.5, "puntas": [1, 2, 3]}
	project["personajes"][0]["piezas_nuevas"] = ["a", "b"]
	project["ajuste_global"] = {"valor": 7}
	var back: Dictionary = Code.decode(Code.encode(project))
	check("campo nuevo del personaje viaja", back["error"] == "" and back["proyecto"]["personajes"][0].get("cuernos") == {"largo": 2.5, "puntas": [1, 2, 3]}, str(back["error"]))
	check("lista nueva del personaje viaja", back["proyecto"]["personajes"][0].get("piezas_nuevas") == ["a", "b"])
	check("campo nuevo del proyecto viaja", back["proyecto"].get("ajuste_global") == {"valor": 7})
	check("la escena no viaja (vuelve la de serie)", PF.to_text({"e": back["proyecto"]["escena"]}) == PF.to_text({"e": PF.default_scene()}))


func _check_bad_texts(main: Control, actions, Code: GDScript) -> void:
	var code: String = actions.character_code()
	var look := _look(main)
	var text_before: String = actions.autosave_text()
	var big := PackedByteArray()
	big.resize(5 * 1024 * 1024)
	var bomb := "GM1:" + Marshalls.raw_to_base64(big.compress(FileAccess.COMPRESSION_DEFLATE)).replace("+", "-").replace("/", "_").replace("=", "")
	var cases := {
		"vacío": "", "texto cualquiera": "hola mundo", "prefijo malo": "XX1:" + code.substr(4), "sin versión": "GM:" + code.substr(4),
		"versión futura": "GM2:" + code.substr(4), "versión 0": "GM0:" + code.substr(4),
		"cortado": code.substr(0, code.length() / 2), "caracteres raros": "GM1:" + "%%%%".repeat(20),
		"base64 que no es compresión": "GM1:AAAAAAAAAAAAAAAAAAAA", "bomba de compresión": bomb,
		"demasiado largo": "GM1:" + "A".repeat(Code.MAX_CODE + 8),
	}
	for label: String in cases:
		var result: Dictionary = Code.decode(cases[label])
		check("«%s» da error claro" % label, result["error"] != "" and result["proyecto"].is_empty(), str(result["error"]))
		check("«%s»: pegar no pregunta ni cambia nada" % label, actions.paste_code(cases[label]) != "" and not actions.paste_dialog.visible and _look(main) == look
			and actions.autosave_text() == text_before)
	check("la bomba se corta al descomprimir (no al leer)", "demasiado grande" in str(Code.decode(bomb)["error"]))
	var spaced: Dictionary = Code.decode("  " + code + "\n")
	check("espacios y salto de línea alrededor se perdonan", spaced["error"] == "")


func _check_missing_piece(main: Control, actions) -> void:
	var fake := {"pack": "no_existe", "pieza": "cuernos", "sha256": "", "ranura": "cabeza", "hueso": "Root",
		"transform": [0, 0, 0, 0, 0, 0, 1, 1], "colores": {"principal": [1, 0, 0]}, "parametros": {}}
	actions.project = actions.project.duplicate(true) if not actions.project.is_empty() else {}
	var built: Dictionary = actions.ProjectIO.build("x", actions.view, main.editor.values, actions.project)
	built["personajes"][0]["piezas"].append(fake)
	actions.project = built
	var code: String = actions.character_code()
	actions.view.set_piece("makehuman", "short02", false)
	var loaded: Dictionary = actions.ProjectIO.prepare(actions.CharacterCode.decode(code), actions.view)
	var warnings: Array = actions.ProjectIO.wear_pieces(actions.view, loaded["proyecto"]["personajes"][0]["piezas"])
	check("la pieza que falta se avisa", warnings.size() == 1 and "cuernos" in warnings[0], str(warnings))
	check("el resto se carga (la pieza que sí existe)", actions.view.is_on("makehuman/short02"))
	check("pegar con pieza que falta no falla", actions.paste_code(code) == "")
	actions.paste_dialog.confirmed.emit()
	check("y carga el resto", actions.view.is_on("makehuman/short02"))


func check(label: String, ok: bool, detail := "") -> void:
	print(("ok    " if ok else "FALLO ") + label, " ", detail)
	if not ok:
		failures += 1
