extends SceneTree
# F10: simetría relativa (ShapeWeights.set_value con relative y BodyEditor.relative): el otro lado suma lo que se movió
# este y conserva la diferencia. Sin ventana, con los deslizadores y el preset de datos/humana.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_simetria_relativa.gd 2>&1 | grep -E 'FALLO|RESULTADO|ERROR')

var failures := 0


func _initialize() -> void:
	var root_dir := ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	var species = load(root_dir.path_join("godot/addons/creador/species_data.gd")).new()
	species.load_folder(root_dir.path_join("godot/datos/humana"))
	check("carga datos/humana", species.error == "", species.error)
	if species.error == "":
		var preset = load(root_dir.path_join("godot/addons/creador/preset.gd"))
		var loaded: Dictionary = preset.from_text(species.preset_text(), "humana", species.sliders)
		var editor = load(root_dir.path_join("godot/app/body_editor.gd")).new(species.sliders, loaded["valores"])
		_check_example(editor)
		_check_limits(editor)
		_check_copy_and_off(editor)
		_check_undo(editor)
		_check_all_pairs(editor)
		species.scene.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _near(a: float, b: float) -> bool:
	return absf(a - b) < 0.0001


func _check_example(editor) -> void:
	editor.relative = true
	editor.values["hand_size_l"] = 0.6
	editor.values["hand_size_r"] = 0.5
	editor.set_value("hand_size_l", 0.7)
	check("ejemplo: izq. 0,6 y der. 0,5; izq. a 0,7 → der. 0,6", _near(editor.values["hand_size_l"], 0.7)
			and _near(editor.values["hand_size_r"], 0.6), "%s / %s" % [editor.values["hand_size_l"], editor.values["hand_size_r"]])
	editor.set_value("hand_size_r", 0.3)
	check("al revés: der. a 0,3 (−0,3) → izq. a 0,4; la diferencia (0,1) se conserva",
			_near(editor.values["hand_size_l"], 0.4) and _near(editor.values["hand_size_r"], 0.3))
	check("la diferencia sigue siendo 0,1", _near(editor.values["hand_size_l"] - editor.values["hand_size_r"], 0.1))


func _check_limits(editor) -> void:
	editor.values["hand_size_l"] = 0.6
	editor.values["hand_size_r"] = 0.95
	editor.set_value("hand_size_l", 0.9)
	check("el otro lado choca con 1 y se queda en 1", _near(editor.values["hand_size_r"], 1.0), str(editor.values["hand_size_r"]))
	editor.values["hand_size_l"] = 0.5
	editor.values["hand_size_r"] = 0.05
	editor.set_value("hand_size_l", 0.2)
	check("el otro lado choca con 0 y se queda en 0", _near(editor.values["hand_size_r"], 0.0), str(editor.values["hand_size_r"]))
	editor.values["hand_size_l"] = 0.5
	editor.values["hand_size_r"] = 0.4
	editor.set_value("hand_size_l", 1.7)
	check("el lado movido se recorta a 1 y el otro suma solo lo real (+0,5)", _near(editor.values["hand_size_l"], 1.0)
			and _near(editor.values["hand_size_r"], 0.9))
	check("valor NaN rechazado sin cambiar nada", not editor.set_value("hand_size_l", NAN) and _near(editor.values["hand_size_r"], 0.9))


func _check_copy_and_off(editor) -> void:
	editor.relative = false
	editor.values["hand_size_l"] = 0.6
	editor.values["hand_size_r"] = 0.5
	editor.set_value("hand_size_l", 0.7)
	check("modo Copiar sigue igual: la der. copia 0,7", _near(editor.values["hand_size_r"], 0.7))
	editor.relative = true
	editor.symmetry = false
	editor.values["hand_size_r"] = 0.5
	editor.set_value("hand_size_l", 0.2)
	check("sin simetría (aunque haya relativa) la der. no se mueve", _near(editor.values["hand_size_r"], 0.5))
	editor.symmetry = true


func _check_undo(editor) -> void:
	editor.values["hand_size_l"] = 0.6
	editor.values["hand_size_r"] = 0.5
	var before: Dictionary = editor.values.duplicate()
	editor.set_value("hand_size_l", 0.7)
	var changed_both: bool = not _near(editor.values["hand_size_r"], 0.5)
	editor.undo()
	check("deshacer revierte los dos lados en un paso", changed_both and editor.values == before,
			"%s / %s" % [editor.values["hand_size_l"], editor.values["hand_size_r"]])
	editor.redo()
	check("rehacer vuelve a mover los dos", _near(editor.values["hand_size_l"], 0.7) and _near(editor.values["hand_size_r"], 0.6))
	editor.undo()
	editor.begin_change()
	editor.set_value("hand_size_l", 0.65)
	editor.set_value("hand_size_l", 0.8)
	editor.end_change()
	editor.undo()
	check("un arrastre entero con relativa se deshace de una vez", editor.values == before)


func _check_all_pairs(editor) -> void:
	var pairs := 0
	var bad := []
	for row: Dictionary in editor.rows:
		if row["lados"] != "2" or not editor.values.has(row["id"] + "_l") or not editor.values.has(row["id"] + "_r"):
			continue
		pairs += 1
		editor.values[row["id"] + "_l"] = 0.5
		editor.values[row["id"] + "_r"] = 0.4
		editor.set_value(row["id"] + "_l", 0.6)
		if not _near(editor.values[row["id"] + "_r"], 0.5):
			bad.append(row["id"])
		editor.values[row["id"] + "_l"] = 0.5
		editor.values[row["id"] + "_r"] = 0.4
		editor.set_value(row["id"] + "_r", 0.5)
		if not _near(editor.values[row["id"] + "_l"], 0.6):
			bad.append(row["id"] + " (der.)")
	check("vale para todos los pares izq./der. (%d)" % pairs, pairs > 5 and bad.is_empty(), str(bad))
