extends SceneTree
# M75 (ruta/pasos/M75_materiales_propios_piel.md): un material propio en la piel. Barra «Material» de Acabado (con
# Deshacer), preset («material_piel»), .gmolde (el material entero en «materiales»; si falta, aviso y piel normal),
# .glb y .tres con sus valores, y borrarlo deja la piel normal. Sin ventana ni imágenes.
# Crea un material propio en user://materiales y escribe en user://prueba_m75/; lo borra todo al acabar.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_materiales_piel_propios.gd 2>&1 | grep -E 'FALLO|RESULTADO|ERROR')
# Que detecta el fallo: en project_io.gd, build sin añadir el material de la piel (skin_id) a los usados -> fallan
# «el proyecto lleva el material» y «otro equipo: se añade y la piel lo usa».

const DIR := "user://prueba_m75"
const METAL := 0.37  # el valor «metal» del material propio de la prueba
const GLOSS := 0.6

var failures := 0
var repo: String
var bm: GDScript
var preset: GDScript
var project_io: GDScript
var preset_file: GDScript
var main: Control
var view
var mesh: MeshInstance3D
var lib
var id := ""


func _initialize() -> void:
	repo = ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	bm = load(repo.path_join("godot/addons/creador/body_material.gd"))
	preset = load(repo.path_join("godot/addons/creador/preset.gd"))
	project_io = load(repo.path_join("godot/app/project_io.gd"))
	preset_file = load(repo.path_join("godot/app/preset_file.gd"))
	var had_dir := DirAccess.dir_exists_absolute("user://materiales")
	main = load(repo.path_join("godot/app/main.gd")).new()
	root.add_child(main)
	await process_frame
	view = main.body_view
	check("la vista carga", view.error == "", view.error)
	if view.error == "":
		mesh = view.species.mesh
		lib = view.materials
		view.set_style_name("anime")
		main.finish_panel.refresh()
		id = lib.duplicate_material("metal")
		var values: Dictionary = lib.values("metal")
		values["metal"] = METAL
		values["brillo_fuerza"] = GLOSS
		check("material propio creado", id != "" and lib.set_values(id, values) == id, id)
		_check_bar()
		_check_preset()
		_check_export()
		_check_project()
		_check_delete()
	_clean(had_dir)
	main.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _uniform(name: String) -> float:
	var value: Variant = (mesh.material_override as ShaderMaterial).get_shader_parameter(name)
	return value if value != null else 0.0


func _uses_own() -> bool:
	return bm.own_skin_material(mesh) == id and is_equal_approx(_uniform("skin_mat_metal"), METAL) \
		and is_equal_approx(_uniform("skin_mat_gloss"), GLOSS)


func _is_plain() -> bool:
	return bm.own_skin_material(mesh) == "" and _uniform("skin_mat_metal") == 0.0 and _uniform("skin_mat_gloss") == 0.0


func _check_bar() -> void:
	var panel = main.finish_panel
	panel.refresh_materials()
	var names: Array = bm.skin_choice_names()
	var index := names.size() - 1
	var slider: HSlider = panel.skin_sliders["skin_material"]
	check("Acabado: el propio sale después de los de serie", index > bm.SKIN_MATERIALS and names[index] == lib.material_name(id)
		and is_equal_approx(slider.max_value, index), "%s %s" % [names, slider.max_value])
	slider.value = index
	check("elegirlo pone sus valores en la piel", _uses_own(), "%s %s" % [bm.own_skin_material(mesh), _uniform("skin_mat_metal")])
	check("y su nombre al lado de la barra", panel.named_labels["skin_material"].text == lib.material_name(id))
	main.editor.undo()
	check("Deshacer: piel normal", _is_plain())
	main.editor.redo()
	check("Rehacer: otra vez el propio", _uses_own())


func _check_preset() -> void:
	bm.set_own_skin_material(mesh, id)
	var text: String = preset_file.to_text("p", view, view.values)
	var data: Dictionary = JSON.parse_string(text)
	check("preset: lleva «material_piel» y skin_material 0", data.get("material_piel") == id
		and data["piel"]["skin_material"] == 0.0)
	var loaded: Dictionary = preset.from_text(text, view.SPECIES, view.species.sliders)
	check("preset: se lee", loaded["error"] == "" and loaded["material_piel"] == id, loaded["error"])
	bm.set_skin(mesh, "skin_material", 0.0)
	check("set_skin con un número quita el propio", _is_plain())
	preset.apply_look(mesh, loaded)
	check("preset: al abrir, la piel lo usa", _uses_own())
	bm.set_skin(mesh, "skin_material", 0.0)
	var plain: String = preset_file.to_text("p", view, view.values)
	check("preset sin propio: sin la clave", not plain.contains("material_piel"))
	check("preset sin la clave: «material_piel» vacío", preset.from_text(plain, view.SPECIES, view.species.sliders)["material_piel"] == "")


func _check_export() -> void:
	bm.set_own_skin_material(mesh, id)
	var garment: bool = bm.is_garment_visible(mesh)
	bm.set_garment_visible(mesh, false)  # sin prenda: los factores van en el material
	var values: Dictionary = lib.to_shader(lib.values(id))
	values.merge({"color": Color.WHITE, "zone_alpha": 0.0, "zone_emission": 0.0}, true)
	var expected: StandardMaterial3D = load(repo.path_join("godot/addons/creador/zone_export.gd")).material(values, "x")
	var got := _export(DIR.path_join("m75.glb"))
	check(".glb: metal y rugosidad del propio", got != null and absf(got.metallic - expected.metallic) < 0.01
		and absf(got.roughness - expected.roughness) < 0.01 and got.metallic > 0.0,
		"%s %s" % [[got.metallic, got.roughness] if got else [], [expected.metallic, expected.roughness]])
	var tres: ShaderMaterial = bm.standalone(mesh)
	check(".tres: lleva sus uniforms", is_equal_approx(float(tres.get_shader_parameter("skin_mat_metal")), METAL))
	bm.set_garment_visible(mesh, garment)


func _export(path: String) -> StandardMaterial3D:
	DirAccess.make_dir_recursive_absolute(DIR)
	if view.export_glb(path) != OK:
		return null
	var state := GLTFState.new()
	if GLTFDocument.new().append_from_file(ProjectSettings.globalize_path(path), state) != OK:
		return null
	for found: Material in state.get_materials():
		if found is StandardMaterial3D and found.resource_name == "cuerpo":
			return found
	return null


func _check_project() -> void:
	bm.set_own_skin_material(mesh, id)
	var path := DIR.path_join("m75.gmolde")
	var project: Dictionary = project_io.build(path, view, view.values, {})
	var entries: Array = project.get("materiales", []).filter(func(e: Dictionary) -> bool: return e.get("id") == id)
	check("el proyecto lleva el material", entries.size() == 1 and project["personajes"][0]["preset"].get("material_piel") == id)
	check("se guarda", project_io.write(path, project) == OK)
	lib.delete_own(id)  # otro equipo: sin el material
	bm.refresh_own_skin(mesh)
	check("sin el material, piel normal", _is_plain() and not lib.has(id))
	main.body_actions.open_preset(path, false)
	check("otro equipo: se añade y la piel lo usa", lib.has(id) and _uses_own())
	project.erase("materiales")  # p. ej. un código o un autoguardado sin él
	var short := DIR.path_join("m75_sin.gmolde")
	project_io.write(short, project)
	lib.delete_own(id)
	var loaded: Dictionary = project_io.read(short, view)
	preset_file.apply(loaded["preset"], view, main.editor)
	var warnings: Array = project_io.wear_pieces(view, loaded["proyecto"]["personajes"][0]["piezas"],
		loaded["proyecto"].get("materiales", []), loaded["preset"]["material_piel"])
	check("falta: aviso y piel normal", _is_plain() and warnings.any(func(w: String) -> bool:
		return w.contains("material de piel «%s» no está" % id)), str(warnings))
	if not entries.is_empty():
		lib.add_from_project(entries[0])


func _check_delete() -> void:
	bm.set_own_skin_material(mesh, id)
	check("de nuevo con el propio", _uses_own())
	var replacement: String = lib.delete_own(id)
	main._on_material_deleted(id, replacement)
	check("borrarlo en la biblioteca: piel normal", _is_plain())
	check("y la barra vuelve a los de serie", is_equal_approx(main.finish_panel.skin_sliders["skin_material"].max_value,
		bm.SKIN_MATERIALS))


func _clean(had_dir: bool) -> void:
	if lib != null and id != "" and lib.has(id):
		lib.delete_own(id)
	for file: String in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(file))
	DirAccess.remove_absolute(DIR)
	if not had_dir and DirAccess.get_files_at("user://materiales").is_empty():
		DirAccess.remove_absolute("user://materiales")
