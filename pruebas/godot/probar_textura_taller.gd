extends SceneTree
# M56a: el dibujo como textura de la pieza hecha desde una imagen. Sin ventana y con una imagen sintética.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_textura_taller.gd 2>&1 | grep -E 'FALLO|RESULTADO|ERROR')
# Trabaja en user://m56a_textura y lo borra al terminar.
# Detecta el fallo: en silhouette_mesh.gd _uvs, invertir la V (1 - v) -> falla «UV del frente».

const SIDE := 64
const BOX := Rect2i(16, 8, 32, 48)  # rectángulo opaco: mitad izquierda roja, derecha azul

var failures := 0
var godot_dir := ""


func _initialize() -> void:
	godot_dir = ProjectSettings.globalize_path("res://").path_join("../../godot").simplify_path()
	var base := ProjectSettings.globalize_path("user://m56a_textura")
	_wipe(base)
	DirAccess.make_dir_recursive_absolute(base.path_join("packs"))
	var png := base.path_join("dibujo.png")
	_drawing().save_png(png)
	var Source: GDScript = _core("image_source.gd")
	var source: Dictionary = Source.load_png(png)
	var contour: PackedVector2Array = _core("image_mask.gd").analyze(source.imagen).contorno
	_check_recipe()
	_check_mesh(source, contour)
	_check_store(base, source, contour, FileAccess.get_file_as_bytes(png))
	await _check_page(base, png)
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


func _recipe(source: Dictionary, version: int, extra := {}) -> Dictionary:
	var data := {"formato": "gamemolde-asset-receta", "version": version, "id": "dibujo", "modo": "extrusion_imagen",
		"autor": "Prueba", "licencia": "propia", "fuente": {"archivo": source.archivo, "sha256": source.sha256},
		"parametros": {"altura_m": 1.0, "grosor_m": 0.02}, "colores": {"principal": "#336699"}}
	data.merge(extra, true)
	return data


func _check_recipe() -> void:
	var Recipe: GDScript = _core("asset_recipe.gd")
	var fake := {"archivo": "fuentes/a.png", "sha256": "0".repeat(64)}
	check("receta v1 sigue valiendo", Recipe.normalize(_recipe(fake, 1)).error == "")
	check("receta v1 conserva su versión", Recipe.normalize(_recipe(fake, 1)).get("receta", {}).get("version") == 1)
	var v2: Dictionary = Recipe.normalize(_recipe(fake, 2, {"textura": true}))
	check("receta v2 con textura", v2.error == "" and v2.receta.version == 2 and v2.receta.textura == true, str(v2))
	check("textura en receta v1", Recipe.normalize(_recipe(fake, 1, {"textura": true})).error != "")
	check("textura que no es booleana", Recipe.normalize(_recipe(fake, 2, {"textura": "sí"})).error != "")
	check("versión 3", Recipe.normalize(_recipe(fake, 3)).error != "")


func _check_mesh(source: Dictionary, contour: PackedVector2Array) -> void:
	var Mesh3D: GDScript = _core("silhouette_mesh.gd")
	var plain: ArrayMesh = Mesh3D.generate(_recipe(source, 1), contour).malla
	var plain_with_image: ArrayMesh = Mesh3D.generate(_recipe(source, 1), contour, source.imagen).malla
	var off: ArrayMesh = Mesh3D.generate(_recipe(source, 2, {"textura": false}), contour, source.imagen).malla
	check("sin textura, una superficie sin UV", plain.get_surface_count() == 1
		and plain.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV] == null)
	check("v1 con imagen no cambia", plain.surface_get_arrays(0) == plain_with_image.surface_get_arrays(0))
	check("v2 sin textura no cambia", plain.surface_get_arrays(0) == off.surface_get_arrays(0))
	var made: Dictionary = Mesh3D.generate(_recipe(source, 2, {"textura": true}), contour, source.imagen)
	check("malla con textura", made.error == "" and made.malla.get_surface_count() == 2, made.error)
	if made.error != "":
		return
	var mesh: ArrayMesh = made.malla
	var front := mesh.surface_get_material(0) as StandardMaterial3D
	var side := mesh.surface_get_material(1) as StandardMaterial3D
	check("frente con el dibujo", mesh.surface_get_name(0) == "dibujo" and front.albedo_texture != null
		and front.albedo_color == Color.WHITE)
	check("lateral con el color y sin UV", mesh.surface_get_name(1) == "principal" and side.albedo_texture == null
		and side.albedo_color == Color("#336699") and mesh.surface_get_arrays(1)[Mesh.ARRAY_TEX_UV] == null)
	var texture := front.albedo_texture.get_image()
	check("la textura es el dibujo", texture.get_pixel(20, 30).is_equal_approx(Color.RED)
		and texture.get_pixel(44, 30).is_equal_approx(Color.BLUE))
	check("UV del frente", _uvs_match(mesh, 1.0), "")
	var mirrored: ArrayMesh = Mesh3D.generate(_recipe(source, 2, {"textura": true, "simetria": {"x": true, "y": false}}),
		contour, source.imagen).malla
	check("UV del frente reflejado en X", _uvs_match(mirrored, -1.0))


## Cada vértice del frente y la espalda está donde dice su UV: X centrada, Y desde la base, misma escala.
func _uvs_match(mesh: ArrayMesh, flip: float) -> bool:
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var factor := 1.0 / BOX.size.y
	var center := BOX.get_center().x
	for i in points.size():
		var pixel := uvs[i] * SIDE
		if absf(points[i].x - flip * (pixel.x - center) * factor) > 1e-4 \
				or absf(points[i].y - (BOX.end.y - pixel.y) * factor) > 1e-4:
			return false
	return points.size() == uvs.size() and not points.is_empty()


func _check_store(base: String, source: Dictionary, contour: PackedVector2Array, bytes: PackedByteArray) -> void:
	var store = _core("asset_store.gd").new(base.path_join("packs"), base.path_join("temporal"))
	var Mesh3D: GDScript = _core("silhouette_mesh.gd")
	var ids := {}
	for version: int in [1, 2]:
		var recipe := _recipe(source, version, {"textura": true} if version == 2 else {})
		var saved: Dictionary = store.save({"nombre": "Dibujo v%d" % version, "receta": recipe, "miniatura": null,
			"malla": Mesh3D.generate(recipe, contour, source.imagen).malla, "contorno": contour, "ajustes": {},
			"fuente_bytes": bytes})
		check("guardar receta v%d" % version, saved.error == "", saved.error)
		ids[version] = saved.get("id", "")
	var v1: Dictionary = store.open(ids[1])
	var v2: Dictionary = store.open(ids[2])
	check("abrir receta v1", v1.error == "" and v1.receta.version == 1 and not v1.receta.has("textura")
		and v1.malla.get_surface_count() == 1, v1.get("error", ""))
	check("abrir receta v2", v2.error == "" and v2.receta.version == 2 and v2.receta.textura
		and v2.malla.get_surface_count() == 2 and v2.malla.surface_get_material(0).albedo_texture != null, v2.get("error", ""))
	if v1.error != "" or v2.error != "":
		return
	var plain := _glb_json(store, v1.malla, base.path_join("v1.glb"))
	var textured := _glb_json(store, v2.malla, base.path_join("v2.glb"))
	check(".glb sin textura sigue igual", not plain.is_empty() and not plain.has("images")
		and not JSON.stringify(plain.meshes).contains("TEXCOORD_0"), str(plain.get("images", "")))
	check(".glb con textura", textured.has("images") and textured.images.size() == 1
		and JSON.stringify(textured.meshes).contains("TEXCOORD_0"))


## Exporta y devuelve el bloque JSON del .glb, o {} si no se pudo.
func _glb_json(store, mesh: ArrayMesh, path: String) -> Dictionary:
	if store.export_glb(mesh, path) != "":
		return {}
	var bytes := FileAccess.get_file_as_bytes(path)
	var length := bytes.decode_u32(12)
	var parsed: Variant = JSON.parse_string(bytes.slice(20, 20 + length).get_string_from_utf8())
	return parsed if parsed is Dictionary else {}


func _check_page(base: String, png: String) -> void:
	var main: Control = load(godot_dir.path_join("app/main.gd")).new()
	root.add_child(main)
	await process_frame
	var page = main.workshop_page
	page.store = _core("asset_store.gd").new(base.path_join("packs"), base.path_join("temporal"))
	page.select_mode(1)
	check("cargar el dibujo", page.load_image_file(png), page.diagnosis.text)
	page.image_panel.texture_box.button_pressed = true
	check("casilla activa la textura", page.image_recipe.get("version") == 2 and page.image_recipe.get("textura") == true
		and page.image_mesh.get_surface_count() == 2)
	page.image_panel.texture_box.button_pressed = false
	check("casilla desactiva la textura", page.image_recipe.get("version") == 1 and page.image_mesh.get_surface_count() == 1)
	main.queue_free()
	await process_frame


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
