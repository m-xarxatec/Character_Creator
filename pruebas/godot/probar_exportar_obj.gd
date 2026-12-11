extends SceneTree
# M57a: «Exportar» del Taller escribe .obj con .mtl (y el dibujo en .png). Sin ventana.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_exportar_obj.gd 2>&1 | grep -E 'FALLO|RESULTADO|ERROR')
# Trabaja en user://m57a_obj y lo borra al terminar.
# Detecta el fallo: en obj_export.gd escribir los triángulos (a, b, c) -> falla «caras hacia fuera».

const SIDE := 64
const BOX := Rect2i(16, 8, 32, 48)

var failures := 0
var godot_dir := ""


func _initialize() -> void:
	godot_dir = ProjectSettings.globalize_path("res://").path_join("../../godot").simplify_path()
	var base := ProjectSettings.globalize_path("user://m57a_obj")
	_wipe(base)
	DirAccess.make_dir_recursive_absolute(base.path_join("packs"))
	var png := base.path_join("dibujo.png")
	_drawing().save_png(png)
	var main: Control = load(godot_dir.path_join("app/main.gd")).new()
	root.add_child(main)
	await process_frame
	var page = main.workshop_page
	page.store = load(godot_dir.path_join("addons/creador/taller_assets/asset_store.gd")).new(
		base.path_join("packs"), base.path_join("temporal"))
	page.select_mode(0)
	page.generate_sword()
	_check_piece(page, page.sword_mesh, base.path_join("espada.obj"))
	page.select_mode(1)
	check("cargar el dibujo", page.load_image_file(png), page.diagnosis.text)
	page.image_panel.texture_box.button_pressed = true
	_check_piece(page, page.image_mesh, base.path_join("dibujo_3d.obj"))
	check("png del dibujo", FileAccess.file_exists(base.path_join("dibujo_3d_dibujo.png")))
	_check_uv(page.image_mesh, FileAccess.get_file_as_string(base.path_join("dibujo_3d.obj")))
	check("el .glb sigue saliendo", page.export_piece(base.path_join("dibujo_3d.glb")) == "")
	check("rechaza otra extensión", page.export_piece(base.path_join("pieza.stl")) != "")
	check("rechaza la biblioteca", page.export_piece(base.path_join("packs/x.obj")) != ""
		and not FileAccess.file_exists(base.path_join("packs/x.obj")))
	main.queue_free()
	await process_frame
	_wipe(base)
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func _check_piece(page, mesh: ArrayMesh, path: String) -> void:
	var label := path.get_file()
	check(label + ": exporta", page.export_piece(path) == "", page.pending.text)
	var obj := _parse(FileAccess.get_file_as_string(path))
	var vertices := 0
	for i in mesh.get_surface_count():
		vertices += mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX].size()
	check(label + ": vértices", obj.v.size() == vertices, "%d/%d" % [obj.v.size(), vertices])
	check(label + ": triángulos", obj.f.size() == mesh.get_faces().size() / 3, str(obj.f.size()))
	check(label + ": un material por región", obj.usemtl == mesh.get_surface_count())
	check(label + ": .mtl", FileAccess.file_exists(path.get_basename() + ".mtl"))
	check(label + ": caras hacia fuera", _volume(obj) > 0.0, str(_volume(obj)))


## Volumen con signo de las caras en antihorario (OBJ): positivo si miran hacia fuera.
func _volume(obj: Dictionary) -> float:
	var total := 0.0
	for face: PackedInt32Array in obj.f:
		var a: Vector3 = obj.v[face[0]]
		total += a.dot(Vector3(obj.v[face[1]]).cross(obj.v[face[2]])) / 6.0
	return total


## La V se escribe invertida (OBJ la quiere hacia arriba).
func _check_uv(mesh: ArrayMesh, text: String) -> void:
	var uv: Vector2 = mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV][0]
	var first: PackedStringArray = Array(text.split("\n")).filter(func(line: String) -> bool: return line.begins_with("vt "))[0].split(" ")
	check("UV con V invertida", is_equal_approx(float(first[1]), uv.x) and absf(float(first[2]) - (1.0 - uv.y)) < 1e-5)


func _parse(text: String) -> Dictionary:
	var obj := {"v": [], "f": [], "usemtl": 0}
	for line in text.split("\n"):
		var parts := line.split(" ", false)
		if parts.is_empty():
			continue
		match parts[0]:
			"v": obj.v.append(Vector3(float(parts[1]), float(parts[2]), float(parts[3])))
			"usemtl": obj.usemtl += 1
			"f": obj.f.append(PackedInt32Array([int(parts[1].get_slice("/", 0)) - 1,
				int(parts[2].get_slice("/", 0)) - 1, int(parts[3].get_slice("/", 0)) - 1]))
	return obj


func _drawing() -> Image:
	var image := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RGBA8)
	image.fill_rect(BOX, Color.RED)
	return image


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
