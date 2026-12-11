extends SceneTree
# M56b, M57c y M57d: receta versión 3 (zonas por color, pivote y lados). Sin ventana y con una imagen sintética.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_receta_v3.gd 2>&1 | grep -E 'FALLO|RESULTADO|ERROR|MEDIDA')
# Trabaja en user://m56b_receta_v3 y lo borra al terminar.
# Detecta el fallo: en zone_map.gd _nearest, «distance < best_distance» → «distance > best_distance» -> falla «píxel de la zona».

const SIDE := 64
const BOX := Rect2i(16, 8, 32, 48)  # rectángulo opaco: mitad izquierda roja, derecha azul
const RED := "#FF0000"
const BLUE := "#0000FF"

var failures := 0
var godot_dir := ""


func _initialize() -> void:
	godot_dir = ProjectSettings.globalize_path("res://").path_join("../../godot").simplify_path()
	var base := ProjectSettings.globalize_path("user://m56b_receta_v3")
	_wipe(base)
	DirAccess.make_dir_recursive_absolute(base.path_join("packs"))
	var png := base.path_join("dibujo.png")
	_drawing().save_png(png)
	var source: Dictionary = _core("image_source.gd").load_png(png)
	var contour: PackedVector2Array = _core("image_mask.gd").analyze(source.imagen).contorno
	_check_recipe()
	_check_sword()
	_check_image(source, contour)
	_check_store(base, source, contour, FileAccess.get_file_as_bytes(png))
	_measure_paint()
	await _check_page(png)
	_wipe(base)
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func _core(file: String) -> GDScript:
	return load(godot_dir.path_join("addons/creador/taller_assets").path_join(file))


func _drawing() -> Image:
	var image := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RGBA8)
	for y in range(BOX.position.y, BOX.end.y):
		for x in range(BOX.position.x, BOX.end.x):
			image.set_pixel(x, y, Color.RED if x < SIDE / 2 else Color.BLUE)
	return image


func _image_recipe(version: int, extra := {}) -> Dictionary:
	var data := {"formato": "gamemolde-asset-receta", "version": version, "id": "dibujo", "modo": "extrusion_imagen",
		"autor": "Prueba", "licencia": "propia", "fuente": {"archivo": "fuentes/dibujo.png", "sha256": "0".repeat(64)},
		"parametros": {"altura_m": 1.0, "grosor_m": 0.02}, "colores": {"principal": "#336699"}}
	data.merge(extra, true)
	return data


func _sword_recipe(version: int, extra := {}) -> Dictionary:
	var data := {"formato": "gamemolde-asset-receta", "version": version, "id": "espada", "modo": "espada_parametrica",
		"autor": "Prueba", "licencia": "propia", "parametros": {}, "colores": {}}
	data.merge(extra, true)
	return data


func _zones(first := "#00FF00", second := "#FFFF00") -> Array:
	return [{"muestra": RED, "color": first}, {"muestra": BLUE, "color": second}]


func _check_recipe() -> void:
	var Recipe: GDScript = _core("asset_recipe.gd")
	var full: Dictionary = Recipe.normalize(_image_recipe(3, {"pivote": "centro", "zonas": _zones("#00ff00")}))
	check("receta v3 de imagen", full.error == "" and full.receta.version == 3 and full.receta.pivote == "centro"
		and full.receta.zonas[0].color == "#00FF00", str(full))
	var sword: Dictionary = Recipe.normalize(_sword_recipe(3, {"pivote": "base", "lados": 12.0}))
	check("receta v3 de espada", sword.error == "" and sword.receta.lados == 12 and typeof(sword.receta.lados) == TYPE_INT, str(sword))
	check("v3 sin campos nuevos", Recipe.normalize(_image_recipe(3)).error == "")
	check("v2 con textura sigue valiendo", Recipe.normalize(_image_recipe(2, {"textura": true})).error == "")
	var bad := {"pivote en v2": _image_recipe(2, {"pivote": "centro"}), "lados en v2": _sword_recipe(2, {"lados": 8}),
		"zonas en v2": _image_recipe(2, {"zonas": _zones()}), "mango en imagen": _image_recipe(3, {"pivote": "mango"}),
		"pivote desconocido": _sword_recipe(3, {"pivote": "punta"}), "lados en imagen": _image_recipe(3, {"lados": 8}),
		"zonas en espada": _sword_recipe(3, {"zonas": _zones()}), "pocos lados": _sword_recipe(3, {"lados": 5}),
		"demasiados lados": _sword_recipe(3, {"lados": 33}), "lados con decimales": _sword_recipe(3, {"lados": 8.5}),
		"una sola zona": _image_recipe(3, {"zonas": [_zones()[0]]}),
		"zonas y textura": _image_recipe(3, {"zonas": _zones(), "textura": true}),
		"zona sin color": _image_recipe(3, {"zonas": [{"muestra": RED}, {"muestra": BLUE, "color": RED}]}),
		"zona con color mal": _image_recipe(3, {"zonas": [{"muestra": RED, "color": "rojo"}, _zones()[1]]}),
		"versión 4": _image_recipe(4)}
	for label: String in bad:
		check("rechaza " + label, Recipe.normalize(bad[label]).error != "")
	check("versión más baja", Recipe.lowest_version({}) == 1 and Recipe.lowest_version({"textura": true}) == 2
		and Recipe.lowest_version({"textura": true, "lados": 8}) == 3 and Recipe.lowest_version({"zonas": []}) == 3)


func _check_sword() -> void:
	var Sword: GDScript = _core("sword_generator.gd")
	var plain: ArrayMesh = Sword.generate(_sword_recipe(2)).malla
	var same: ArrayMesh = Sword.generate(_sword_recipe(3, {"pivote": "mango", "lados": 8})).malla
	check("v3 con valores por defecto no cambia", _arrays(plain) == _arrays(same))
	var sides: ArrayMesh = Sword.generate(_sword_recipe(3, {"lados": 12})).malla
	check("lados del mango y del pomo", _vertices(sides, 2) == 12 * 12 and _vertices(sides, 3) == 18 * 12
		and _vertices(sides, 1) == _vertices(plain, 1) and _vertices(plain, 2) == 12 * 8, str(_vertices(sides, 2)))
	var low: AABB = Sword.generate(_sword_recipe(3, {"pivote": "base"})).malla.get_aabb()
	check("pivote en la base", absf(low.position.y) < 1e-5 and absf(low.size.y - plain.get_aabb().size.y) < 1e-5, str(low))
	var mid: AABB = Sword.generate(_sword_recipe(3, {"pivote": "centro"})).malla.get_aabb()
	check("pivote en el centro", absf(mid.get_center().y) < 1e-5, str(mid))
	check("pivote en el mango (como antes)", plain.get_aabb().position.y < 0.0)


func _check_image(source: Dictionary, contour: PackedVector2Array) -> void:
	var Mesh3D: GDScript = _core("silhouette_mesh.gd")
	var ZoneMap: GDScript = _core("zone_map.gd")
	var plain: ArrayMesh = Mesh3D.generate(_image_recipe(1), contour, source.imagen).malla
	var same: ArrayMesh = Mesh3D.generate(_image_recipe(3, {"pivote": "base"}), contour, source.imagen).malla
	check("imagen v3 con valores por defecto no cambia", _arrays(plain) == _arrays(same))
	var mid: AABB = Mesh3D.generate(_image_recipe(3, {"pivote": "centro"}), contour).malla.get_aabb()
	check("pivote de la imagen en el centro", absf(mid.position.y + 0.5) < 1e-5 and absf(mid.end.y - 0.5) < 1e-5, str(mid))
	var samples: PackedStringArray = ZoneMap.suggest(source.imagen, contour, 4)
	check("colores dominantes", samples.size() == 2 and samples.has(RED) and samples.has(BLUE), str(samples))
	var made: Dictionary = Mesh3D.generate(_image_recipe(3, {"zonas": _zones()}), contour, source.imagen)
	check("malla con zonas", made.error == "" and made.malla.get_surface_count() == 2, made.error)
	if made.error != "":
		return
	var mesh: ArrayMesh = made.malla
	var texture := (mesh.surface_get_material(0) as StandardMaterial3D).albedo_texture.get_image()
	check("superficies de las zonas", mesh.surface_get_name(0) == "zonas" and mesh.surface_get_name(1) == "principal"
		and mesh.surface_get_material(1).albedo_color == Color("#336699"))
	check("píxel de la zona", texture.get_pixel(20, 30).is_equal_approx(Color.GREEN)
		and texture.get_pixel(44, 30).is_equal_approx(Color.YELLOW), "%s %s" % [texture.get_pixel(20, 30), texture.get_pixel(44, 30)])
	var recolored: ArrayMesh = Mesh3D.generate(_image_recipe(3, {"zonas": _zones("#FFFFFF")}), contour, source.imagen).malla
	var again := (recolored.surface_get_material(0) as StandardMaterial3D).albedo_texture.get_image()
	check("cambiar un color repinta", again.get_pixel(20, 30).is_equal_approx(Color.WHITE)
		and again.get_pixel(44, 30).is_equal_approx(Color.YELLOW))
	check("misma geometría que con textura", _arrays(mesh) == _arrays(Mesh3D.generate(_image_recipe(2, {"textura": true}),
		contour, source.imagen).malla))
	var missing: ArrayMesh = Mesh3D.generate(_image_recipe(3, {"zonas": _zones()}), contour).malla
	check("sin imagen, una sola superficie", missing.get_surface_count() == 1)


func _check_store(base: String, source: Dictionary, contour: PackedVector2Array, bytes: PackedByteArray) -> void:
	var store = _core("asset_store.gd").new(base.path_join("packs"), base.path_join("temporal"))
	var Mesh3D: GDScript = _core("silhouette_mesh.gd")
	var Sword: GDScript = _core("sword_generator.gd")
	var recipe := _image_recipe(3, {"pivote": "centro", "zonas": _zones()})
	recipe.fuente = {"archivo": source.archivo, "sha256": source.sha256}
	var saved: Dictionary = store.save({"nombre": "Zonas", "receta": recipe, "miniatura": null, "contorno": contour,
		"malla": Mesh3D.generate(recipe, contour, source.imagen).malla, "ajustes": {}, "fuente_bytes": bytes})
	check("guardar con zonas", saved.error == "", saved.error)
	var sword := _sword_recipe(3, {"pivote": "base", "lados": 16})
	var saved_sword: Dictionary = store.save({"nombre": "Espada v3", "receta": sword, "miniatura": null,
		"malla": Sword.generate(sword).malla})
	check("guardar espada v3", saved_sword.error == "", saved_sword.error)
	if saved.error != "" or saved_sword.error != "":
		return
	var opened: Dictionary = store.open(saved.id)
	check("abrir con zonas", opened.error == "" and opened.receta.version == 3 and opened.receta.zonas == recipe.zonas
		and opened.receta.pivote == "centro" and opened.malla.surface_get_name(0) == "zonas", opened.get("error", ""))
	var opened_sword: Dictionary = store.open(saved_sword.id)
	check("abrir espada v3", opened_sword.error == "" and opened_sword.receta.lados == 16
		and absf(opened_sword.malla.get_aabb().position.y) < 1e-5, opened_sword.get("error", ""))
	if opened.error == "":
		var path := base.path_join("zonas.glb")
		check("exportar con zonas", store.export_glb(opened.malla, path) == ""
			and FileAccess.get_file_as_bytes(path).size() > 0)


## Cuánto tarda pintar por zonas una imagen de 1024 px (primera vez: clasifica; segunda: solo cambia colores).
func _measure_paint() -> void:
	var ZoneMap: GDScript = _core("zone_map.gd")
	var big := Image.create_empty(1024, 1024, false, Image.FORMAT_RGBA8)
	big.fill(Color.RED)
	big.fill_rect(Rect2i(512, 0, 512, 1024), Color.BLUE)
	var start := Time.get_ticks_msec()
	ZoneMap.paint(big, _zones())
	var first := Time.get_ticks_msec() - start
	start = Time.get_ticks_msec()
	ZoneMap.paint(big, _zones("#FFFFFF"))
	print("MEDIDA: pintar zonas de 1024 px: %d ms la primera vez, %d ms al cambiar un color" % [first,
		Time.get_ticks_msec() - start])


func _check_page(png: String) -> void:
	var main: Control = load(godot_dir.path_join("app/main.gd")).new()
	root.add_child(main)
	await process_frame
	var page = main.workshop_page
	page.select_mode(1)
	check("cargar el dibujo", page.load_image_file(png), page.diagnosis.text)
	page.image_panel.texture_box.button_pressed = true
	page.image_panel.zone_count.value = 2
	check("zonas desde el panel", page.image_recipe.get("version") == 3 and page.image_recipe.get("zonas", []).size() == 2
		and not page.image_panel.texture_box.button_pressed and page.image_panel.zone_buttons.size() == 2,
		str(page.image_recipe.get("zonas")))
	page.image_panel.pivot_picker.select(1)
	page.image_panel.pivot_picker.item_selected.emit(1)
	check("pivote desde el panel", page.image_recipe.get("pivote") == "centro")
	page.image_panel.zone_count.value = 1
	page.image_panel.pivot_picker.select(0)
	page.image_panel.pivot_picker.item_selected.emit(0)
	check("sin zonas ni pivote, versión 1", page.image_recipe.get("version") == 1 and not page.image_recipe.has("zonas")
		and not page.image_recipe.has("pivote"))
	page.select_mode(0)
	page.sword_panel.sides_slider.value = 16
	check("lados desde el panel", page.sword_recipe.get("lados") == 16 and page.sword_recipe.version == 3
		and page.sword_mesh.surface_get_arrays(2)[Mesh.ARRAY_VERTEX].size() == 12 * 16)
	page.sword_panel.sides_slider.value = 8
	check("lados por defecto, versión 1", not page.sword_recipe.has("lados") and page.sword_recipe.version == 1)
	main.queue_free()
	await process_frame


func _arrays(mesh: ArrayMesh) -> Array:
	var result := []
	for i in mesh.get_surface_count():
		result.append(mesh.surface_get_arrays(i))
	return result


func _vertices(mesh: ArrayMesh, surface: int) -> int:
	return mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX].size()


func _wipe(path: String) -> void:
	if DirAccess.dir_exists_absolute(path):
		for f in DirAccess.get_files_at(path):
			DirAccess.remove_absolute(path.path_join(f))
		for d in DirAccess.get_directories_at(path):
			_wipe(path.path_join(d))
		DirAccess.remove_absolute(path)


func check(label: String, ok: bool, detail := "") -> void:
	if not ok:
		failures += 1
		print("FALLO: ", label, " ", detail)
