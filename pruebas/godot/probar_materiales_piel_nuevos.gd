extends SceneTree
# M74 (ruta/pasos/M74_mas_materiales.md): «Porcelana» y «Piedra» como materiales de piel.
# D20b (aprobado por el usuario el 2026-12-16): «Fantasma» va detrás; Porcelana y Piedra, justo antes.
# Sin imágenes. Uso: godot --headless --path pruebas/godot -s probar_materiales_piel_nuevos.gd
const NEW := ["porcelana", "piedra"]
const GLOSS_PORCELAIN_MIN := 0.5  # PROVISIONAL (M74): medido 0,7 (brillo_fuerza de Porcelana)
var failures := 0
var repo: String
var body_material: GDScript
var view
var panel


func _initialize() -> void:
	repo = ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	body_material = load(repo.path_join("godot/addons/creador/body_material.gd"))
	var ids: Array = body_material.skin_material_ids()
	var names: Array = body_material.skin_material_names()
	check("Porcelana y Piedra antes de Fantasma", ids.slice(-3, -1) == NEW, str(ids))  # D20b: antes de «Fantasma»
	check("el rango de la barra es el de serie", body_material.SKIN["skin_material"] == [0.0, float(ids.size())]
		and body_material.SKIN_MATERIALS == ids.size())
	check("nombres con tilde y mayúscula", names.has("Porcelana") and names.has("Piedra"))
	for id: String in NEW:
		var values: Dictionary = body_material.skin_material_values(ids.find(id) + 1)
		check("%s cambia la piel (algún valor distinto de 0)" % id, values["zone_gloss"] > 0.0 or values["zone_rim"] > 0.0
			or values["zone_metal"] > 0.0, str(values))
	check("Porcelana brilla", body_material.skin_material_values(ids.find("porcelana") + 1)["zone_gloss"] >= GLOSS_PORCELAIN_MIN)
	root.size = Vector2i(120, 90)
	view = load(repo.path_join("godot/app/body_view.gd")).new()
	root.add_child(view)
	await _wait(5)
	check("la vista carga sin error", view.error == "", view.error)
	if view.error == "":
		view.set_anime_style(true)
		panel = load(repo.path_join("godot/app/finish_panel.gd")).new()
		root.add_child(panel)
		panel.setup(view)
		_check_panel(ids)
		_check_export(ids)
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func _check_panel(ids: Array) -> void:
	var slider = panel.skin_sliders.get("skin_material")
	check("Acabado: la barra llega a Piedra", slider != null and is_equal_approx(slider.max_value, ids.size()))


func _check_export(ids: Array) -> void:
	var mesh: MeshInstance3D = view.species.mesh
	var garment: bool = body_material.is_garment_visible(mesh)
	body_material.set_garment_visible(mesh, false)  # sin prenda: los factores van en el material
	var zone_export: GDScript = load(repo.path_join("godot/addons/creador/zone_export.gd"))
	for id: String in NEW:
		var index := ids.find(id) + 1
		body_material.set_skin(mesh, "skin_material", index)
		var values: Dictionary = body_material.skin_material_values(index)
		values.merge({"color": Color.WHITE, "zone_alpha": 0.0, "zone_emission": 0.0}, true)
		var expected: StandardMaterial3D = zone_export.material(values, "x")
		var got := _export("user://material_piel_%s.glb" % id)
		check("%s: el .glb lleva su rugosidad" % id, got != null and absf(got.roughness - expected.roughness) < 0.01
			and got.roughness < 1.0, "%s %s" % [got.roughness if got else -1.0, expected.roughness])
	body_material.set_garment_visible(mesh, garment)
	body_material.set_skin(mesh, "skin_material", 0.0)


func _export(path: String) -> StandardMaterial3D:
	if view.export_glb(path) != OK:
		return null
	var state := GLTFState.new()
	if GLTFDocument.new().append_from_file(ProjectSettings.globalize_path(path), state) != OK:
		return null
	for found: Material in state.get_materials():
		if found is StandardMaterial3D and found.resource_name == "cuerpo":
			return found
	return null


func check(label: String, ok: bool, detail := "") -> void:
	print(("ok     " if ok else "FALLO  ") + label + ("" if ok or detail == "" else "  -> " + detail))
	if not ok:
		failures += 1


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame
