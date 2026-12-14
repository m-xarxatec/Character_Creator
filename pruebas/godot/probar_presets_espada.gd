extends SceneTree
# F14: presets de espada. Cada uno genera una malla válida, el orden de largos tiene sentido y elegirlo
# en el Taller carga sus valores, se puede seguir editando y guardar como cualquier pieza.
# Que detecta el fallo: en sword_presets.gd, poner en «mandoble» longitud_m 0.5 (la de la daga) -> falla el orden de largos.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_presets_espada.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA|ERROR')

const TRIANGLES := 144
const MAX_TOTAL_M := 1.6  # PROVISIONAL: ningún preset pasa de 1,6 m con mango y pomo (el mandoble mide ~1,4)
const MIN_TOTAL_M := 0.55  # PROVISIONAL: la daga con el mínimo de la receta mide ~0,6 m en total

var failures := 0
var presets: GDScript
var generator: GDScript
var recipe_script: GDScript


func _initialize() -> void:
	var root_dir := ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	var folder := root_dir.path_join("godot/addons/creador/taller_assets")
	presets = load(folder.path_join("sword_presets.gd"))
	generator = load(folder.path_join("sword_generator.gd"))
	recipe_script = load(folder.path_join("asset_recipe.gd"))
	var lengths := {}
	for id: String in presets.ORDER:
		lengths[id] = _check_preset(id)
	check("daga < corta < larga < mandoble", lengths.daga < lengths.corta and lengths.corta < lengths.larga
		and lengths.larga < lengths.mandoble, str(lengths))
	check("hoja rota más corta que su espada de origen (larga)", lengths.hoja_rota < lengths.larga)
	await _check_page(root_dir)
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _base() -> Dictionary:
	return {"formato": "gamemolde-asset-receta", "version": 1, "modo": "espada_parametrica", "id": "espada",
		"autor": "Taller", "licencia": "propia"}


## Genera el preset y devuelve el largo de su hoja (receta).
func _check_preset(id: String) -> float:
	var params: Dictionary = presets.params(id)
	var result: Dictionary = generator.generate(_base().merged({"parametros": params}))
	check("%s: genera sin error (%s)" % [id, result.error], result.error == "" and result.has("malla"))
	if not result.has("malla"):
		return 0.0
	var mesh: ArrayMesh = result.malla
	var names: Array = []
	for i in mesh.get_surface_count():
		names.append(mesh.surface_get_name(i))
	check("%s: cuatro materiales esperados" % id, names == ["hoja", "guarda", "mango", "pomo"]
		and mesh.surface_get_material(0) != null)
	var triangles := mesh.get_faces().size() / 3
	check("%s: triángulos" % id, triangles > 0 and triangles <= TRIANGLES * 2, str(triangles))
	var total := mesh.get_aabb().size.y
	print("MEDIDA %s: hoja %.2f m, total %.3f m" % [id, params.longitud_m, total])
	check("%s: largo total razonable" % id, total >= MIN_TOTAL_M and total <= MAX_TOTAL_M, "%.3f" % total)
	return params.longitud_m


func _check_page(root_dir: String) -> void:
	var main: Control = load(root_dir.path_join("godot/app/main.gd")).new()
	root.add_child(main)
	await process_frame
	var page = main.workshop_page
	var folder := ProjectSettings.globalize_path("user://f14_presets")
	DirAccess.make_dir_recursive_absolute(folder)
	var store_script: GDScript = load(root_dir.path_join("godot/addons/creador/taller_assets/asset_store.gd"))
	page.store = store_script.new(folder.path_join("packs"), folder.path_join("temporal"))
	main.select_tool("taller")  # IB.3: antes, la pestaña 6
	await process_frame
	page.modes.get_buttons()[0].pressed.emit()
	var picker: OptionButton = page.sword_panel.preset_picker
	check("el desplegable lista los 5 modelos", picker.item_count == 1 + presets.ORDER.size())
	page.sword_panel.color_buttons["hoja"].color = Color("#112233")
	page.sword_panel.color_buttons["hoja"].color_changed.emit(Color("#112233"))
	picker.item_selected.emit(1 + presets.ORDER.find("mandoble"))
	var expected: Dictionary = presets.params("mandoble")
	var got: Dictionary = page.sword_recipe.parametros
	var same := true
	for key: String in expected:
		same = same and is_equal_approx(got[key], expected[key])
	check("elegir mandoble carga sus valores en la receta", same, str(got))
	check("los controles muestran el preset", page.sword_panel.numbers["longitud_m"].text == "1,100")
	check("se conserva el color elegido", page.sword_recipe.colores.hoja == "#112233")
	check("la malla es válida", page.sword_problem == "" and page.sword_mesh != null)
	page.sword_panel.sliders["longitud_m"].value = 1000  # se puede seguir editando
	check("se puede seguir editando", is_equal_approx(page.sword_recipe.parametros.longitud_m, 1.0))
	var saved: Dictionary = await page.save_piece("Mandoble propio", "Autora", "CC0-1.0")
	check("guardar como pieza funciona", saved.error == "" and page.library_panel.ids.size() == 1, str(saved))
	var opened: bool = page.open_piece(saved.id)
	check("reabrir la pieza guardada", opened and is_equal_approx(page.sword_recipe.parametros.longitud_m, 1.0)
		and is_equal_approx(page.sword_recipe.parametros.escala_guarda, 1.4))
	main.free()
	_remove_tree(folder)


func _remove_tree(path: String) -> void:
	for dir in DirAccess.get_directories_at(path):
		_remove_tree(path.path_join(dir))
	for file in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file))
	DirAccess.remove_absolute(path)
