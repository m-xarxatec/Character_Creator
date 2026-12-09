extends SceneTree
# M41 (ruta/pasos/M41_exageracion.md): «Exageración». Núcleo Exaggerate.values y su uso en la interfaz (main.exaggerate_body).
# - ×1 no cambia nada; ×0 deja todo en el neutro; ×2 duplica la distancia al neutro (recortando a [0, 1]); ×0,5 la reduce a la mitad.
# - Altura, Complexión, Base y Por crear no se tocan; las zonas con candado tampoco; una pareja izquierda/derecha igual sigue igual.
# - Un arrastre (empezar, varios factores, terminar) = un solo paso de Deshacer; Ctrl+Z devuelve los valores de antes;
#   arrastrar no acumula (se calcula desde los valores del inicio).
# - El .glb exportado con ×2 es más ancho que el de antes (los valores llegan a la malla) y con ×1 es idéntico.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_exageracion.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA')
# Que detecta el fallo: en Exaggerate.values, sin `* factor` (o sin el clampf) -> «×2 duplica» / «×2 recorta»; sin
# `not row["id"] in KEEP` -> «Altura no se toca»; en main._exaggerate_start, sin editor.begin_change() -> «un arrastre = un paso».
const SPREAD := 0.2  # valores de partida: neutro ± 0,2 (lejos del recorte a ×2: 0,4 < 0,5)
const GROW_MM := 1.0  # PROVISIONAL (M41): lo que más ancho tiene que salir el .glb a ×2 (medido: ver MEDIDA)
const OUT_A := "user://prueba_exageracion_a.glb"
const OUT_B := "user://prueba_exageracion_b.glb"
const OUT_C := "user://prueba_exageracion_c.glb"

var failures := 0


func _initialize() -> void:
	var main: Control = load(_app("main.gd")).new()
	root.add_child(main)
	await process_frame
	check("carga la especie", main.body_view.error == "", main.body_view.error)
	if failures == 0:
		_check_core(main.editor.rows, _start_values(main.editor))
		await _check_drag(main)
		await _check_glb(main)
	main.free()
	for path: String in [OUT_A, OUT_B, OUT_C]:
		DirAccess.remove_absolute(path)
		DirAccess.remove_absolute(path.get_basename() + ".tres")
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


static func _app(file: String) -> String:
	return ProjectSettings.globalize_path("res://").path_join("../../godot/app").path_join(file).simplify_path()


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


## Todos los que mueve Exaggerate a neutro + SPREAD en un lado y neutro - SPREAD en el otro (los de un lado, + SPREAD).
func _start_values(editor) -> Dictionary:
	var out: Dictionary = editor.values.duplicate()
	for row: Dictionary in editor.rows:
		for key: String in editor._keys(row):
			var sign_ := -1.0 if key.ends_with("_r") else 1.0
			out[key] = float(row["neutro"]) + sign_ * SPREAD
	return out


func _check_core(rows: Array, base: Dictionary) -> void:
	var Exag = load(ProjectSettings.globalize_path("res://").path_join("../../godot/addons/creador/exaggerate.gd").simplify_path())
	check("×1 no cambia nada", Exag.values(base, rows, 1.0) == base)
	var zero: Dictionary = Exag.values(base, rows, 0.0)
	var double: Dictionary = Exag.values(base, rows, 2.0)
	var half: Dictionary = Exag.values(base, rows, 0.5)
	var moved := 0
	var wrong := ""
	for row: Dictionary in rows:
		for side: String in (["_l", "_r"] if row["lados"] == "2" else [""]):
			var key: String = row["id"] + side
			if not base.has(key):
				continue
			var n := float(row["neutro"])
			var d: float = float(base[key]) - n
			if Exag.moves(row):
				moved += 1
				if absf(zero[key] - n) > 1e-6: wrong += " ×0:" + key
				if absf(double[key] - clampf(n + 2.0 * d, 0.0, 1.0)) > 1e-6: wrong += " ×2:" + key
				if absf(half[key] - (n + d * 0.5)) > 1e-6: wrong += " ×0,5:" + key
			elif zero[key] != base[key] or double[key] != base[key]:
				wrong += " fijo:" + key
	print("MEDIDA deslizadores que se mueven: ", moved)
	check("×0 neutro, ×2 doble, ×0,5 mitad, los demás fijos", moved > 30 and wrong == "", wrong)
	check("Altura no se toca", double["height"] == base["height"] and double["gender"] == base["gender"])
	var clipped := base.duplicate()
	clipped["muscle"] = 0.8
	check("×2 recorta a 1", Exag.values(clipped, rows, 2.0)["muscle"] == 1.0)
	var sym := true
	for row: Dictionary in rows:
		if row["lados"] == "2" and Exag.moves(row):
			var eq := base.duplicate()
			eq[row["id"] + "_r"] = eq[row["id"] + "_l"]
			var out: Dictionary = Exag.values(eq, rows, 1.7)
			sym = sym and is_equal_approx(out[row["id"] + "_l"], out[row["id"] + "_r"])
	check("pareja igual sigue igual (simetría)", sym)
	var locked: Dictionary = Exag.values(base, rows, 2.0, ["Brazos"])
	var arm: Dictionary = rows.filter(func(r: Dictionary) -> bool: return r["zona"] == "Brazos")[0]
	var arm_key: String = arm["id"] + ("_l" if arm["lados"] == "2" else "")
	check("zona con candado no cambia", locked[arm_key] == base[arm_key] and double[arm_key] != base[arm_key])


func _undo_count(editor) -> int:
	var n := 0
	while editor.undo():
		n += 1
	for i in n:
		editor.redo()
	return n


func _check_drag(main) -> void:
	var editor = main.editor
	editor.load_values(_start_values(editor))
	var start: Dictionary = editor.values.duplicate()
	var before := _undo_count(editor)
	main._exaggerate_start()
	for factor: float in [1.2, 1.6, 2.0, 1.5]:
		main.exaggerate_body(factor)
	editor.end_change()
	check("un arrastre = un paso de Deshacer", _undo_count(editor) == before + 1, "%d -> %d" % [before, _undo_count(editor)])
	var key := "muscle"
	var n := float(editor.rows.filter(func(r: Dictionary) -> bool: return r["id"] == key)[0]["neutro"])
	var expect := clampf(n + (float(start[key]) - n) * 1.5, 0.0, 1.0)
	check("no acumula: el último factor manda", is_equal_approx(editor.values[key], expect), "%f / %f" % [editor.values[key], expect])
	var pair: Dictionary = editor.rows.filter(func(r: Dictionary) -> bool: return r["lados"] == "2" and r["tipo"] in ["Forma", "Proporción"] and r["id"] != "height" and r["zona"] != "Base")[0]
	var l: float = editor.values[pair["id"] + "_l"]
	var r: float = editor.values[pair["id"] + "_r"]
	check("izquierda y derecha: la distancia al neutro es la de antes por 1,5 en las dos",
		is_equal_approx(l - float(pair["neutro"]), SPREAD * 1.5) and is_equal_approx(float(pair["neutro"]) - r, SPREAD * 1.5), "%f %f" % [l, r])
	check("Deshacer devuelve los valores de antes", editor.undo() and editor.values == start)
	editor.redo()
	main._exaggerate_start()
	main.exaggerate_body(1.0)
	editor.end_change()
	check("×1 no añade paso de Deshacer", _undo_count(editor) == before + 1)
	await process_frame


func _width(path: String) -> float:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(path, state) != OK:
		return -1.0
	var scene := doc.generate_scene(state)
	var box := AABB()
	var first := true
	for node in scene.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = (node as MeshInstance3D).global_transform * (node as MeshInstance3D).get_aabb()
		box = b if first else box.merge(b)
		first = false
	scene.free()
	return box.size.x if not first else -1.0


func _check_glb(main) -> void:
	var editor = main.editor
	editor.load_values(_start_values(editor))
	await process_frame
	check("exporta antes", main.body_view.export_glb(OUT_A) == OK)
	main._exaggerate_start()
	main.exaggerate_body(1.0)
	editor.end_change()
	check("exporta a ×1", main.body_view.export_glb(OUT_C) == OK)
	check(".glb a ×1 idéntico", FileAccess.get_file_as_bytes(OUT_A) == FileAccess.get_file_as_bytes(OUT_C))
	main._exaggerate_start()
	main.exaggerate_body(2.0)
	editor.end_change()
	await process_frame
	check("exporta a ×2", main.body_view.export_glb(OUT_B) == OK)
	var wa := _width(OUT_A)
	var wb := _width(OUT_B)
	print("MEDIDA ancho .glb antes/×2 (mm): %.1f / %.1f" % [wa * 1000.0, wb * 1000.0])
	check("el .glb a ×2 cambia respecto al de antes", wa > 0.0 and absf(wb - wa) * 1000.0 >= GROW_MM)
