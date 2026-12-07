extends SceneTree
# F42: duplicar una pieza de la biblioteca y reflejar la silueta en X e Y. Sin ventana.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_duplicar_simetria.gd 2>&1 | grep -E 'FALLO|RESULTADO')
# Trabaja en user://f42_duplicar y lo borra al terminar.
# Que detecta el fallo: en silhouette_mesh.gd, reflejar los vértices sin reordenar los triángulos (p. ej. _at() con -point.x) -> fallan
# «caras hacia fuera» y «volumen positivo»; que duplicate_piece() guarde con reemplaza = id -> falla «no pisa la original».

const OPTIONS := {"umbral_alfa": 0.4, "tolerancia": 0.2, "simplificacion": 1.5, "invertir": false}
const EPS := 0.00001  # PROVISIONAL: tolerancia de los vértices reflejados (float32 en metros); medida: ~1e-7

var store_script: GDScript
var recipe: GDScript
var mask: GDScript
var silhouette: GDScript
var swords: GDScript
var base: String
var failures := 0


func _initialize() -> void:
	var core := ProjectSettings.globalize_path("res://").path_join("../../godot/addons/creador").simplify_path()
	store_script = load(core.path_join("taller_assets/asset_store.gd"))
	recipe = load(core.path_join("taller_assets/asset_recipe.gd"))
	mask = load(core.path_join("taller_assets/image_mask.gd"))
	silhouette = load(core.path_join("taller_assets/silhouette_mesh.gd"))
	swords = load(core.path_join("taller_assets/sword_generator.gd"))
	base = ProjectSettings.globalize_path("user://f42_duplicar")
	_remove(base)
	DirAccess.make_dir_recursive_absolute(base.path_join("packs"))
	_check_recipe()
	_check_mirror()
	_check_duplicate()
	_remove(base)
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func _check_recipe() -> void:
	var data := _image_data(_figure().save_png_to_buffer())
	var old: Dictionary = recipe.normalize(data)
	_check("receta vieja (sin simetria) abre", old.error == "" and not old.receta.has("simetria"), old.error)
	data.simetria = {"x": true, "y": false}
	var mirrored: Dictionary = recipe.normalize(data)
	_check("receta con simetria abre y la conserva", mirrored.error == "" and mirrored.receta.simetria == {"x": true, "y": false})
	for bad: Variant in [{"x": true}, {"x": 1, "y": false}, {"x": true, "y": false, "z": true}, "x"]:
		data.simetria = bad
		_check("simetria no válida se rechaza: " + str(bad), recipe.normalize(data).error != "")
	var sword := {"formato": "gamemolde-asset-receta", "version": 1, "id": "pieza", "modo": "espada_parametrica",
		"autor": "T", "licencia": "propia", "simetria": {"x": true, "y": false}}
	_check("la espada no admite simetria", recipe.normalize(sword).error != "")


func _check_mirror() -> void:
	var image := _figure()
	var contour: PackedVector2Array = mask.analyze(image, OPTIONS).contorno
	var data := _image_data(image.save_png_to_buffer())
	var built: Dictionary = silhouette.generate(data, contour)
	_check("genera la pieza base", built.error == "", built.error)
	if built.error != "":
		return
	var original := _vertices(built.malla)
	var box := _bounds(original)
	var base_volume := _volume(built.malla)
	_check("la pieza base tiene volumen positivo", base_volume > 0.0)
	for axes: Array in [[true, false], [false, true], [true, true]]:
		var label := "X" if axes == [true, false] else ("Y" if axes == [false, true] else "XY")
		data.simetria = {"x": axes[0], "y": axes[1]}
		var result: Dictionary = silhouette.generate(data, contour)
		_check("genera con simetria " + label, result.error == "", result.error)
		if result.error != "":
			continue
		var mesh: ArrayMesh = result.malla
		var expected := PackedVector3Array()
		for v in original:
			expected.append(Vector3(-v.x if axes[0] else v.x, (box.position.y * 2.0 + box.size.y) - v.y if axes[1] else v.y, v.z))
		_check("vértices reflejados en " + label, _same_points(_vertices(mesh), expected))
		_check("caras hacia fuera en " + label, _faces_outward(mesh))
		_check("volumen positivo e igual en " + label, absf(_volume(mesh) - base_volume) < 0.0001 and _volume(mesh) > 0.0)
	_check("la figura de prueba no es simétrica", not _same_points(_vertices(silhouette.generate(data, contour).malla), original))


func _check_duplicate() -> void:
	var store = store_script.new(base.path_join("packs"), base.path_join("temporal"))
	var image := _figure()
	var bytes := image.save_png_to_buffer()
	var contour: PackedVector2Array = mask.analyze(image, OPTIONS).contorno
	var data := _image_data(bytes)
	data.simetria = {"x": true, "y": false}
	var sword := {"formato": "gamemolde-asset-receta", "version": 1, "id": "pieza", "modo": "espada_parametrica",
		"autor": "Taller", "licencia": "propia", "parametros": {"longitud_m": 1.0}, "colores": {}}
	var figure: Dictionary = silhouette.generate(data, contour)
	var blade: Dictionary = swords.generate(sword)
	_check("genera las piezas de prueba", figure.error == "" and blade.error == "", figure.error + blade.error)
	if figure.error != "" or blade.error != "":
		return
	var entries := [
		{"nombre": "Figura", "receta": data, "malla": figure.malla, "miniatura": null,
			"contorno": contour, "ajustes": OPTIONS.duplicate(), "fuente_bytes": bytes},
		{"nombre": "Espada", "receta": sword, "malla": blade.malla, "miniatura": null}]
	var ids := []
	for entry: Dictionary in entries:
		var saved: Dictionary = store.save(entry)
		_check("guarda " + entry.nombre, saved.error == "", saved.error)
		ids.append(saved.id)
	for i in 2:
		var title: String = entries[i].nombre
		var copy: Dictionary = store.duplicate_piece(ids[i])
		_check("duplica " + title, copy.error == "" and copy.id != ids[i] and copy.nombre == title + " (copia)", copy.get("error", ""))
		var original: Dictionary = store.open(ids[i])
		_check("no pisa la original: " + title, original.error == "" and original.nombre == title)
		var opened: Dictionary = store.open(copy.get("id", "x"))
		var same: bool = opened.error == "" and opened.nombre == title + " (copia)" and opened.contorno == original.contorno \
			and opened.ajustes == original.ajustes and _same_recipe(opened.receta, original.receta)
		_check("la copia tiene la misma receta: " + title, same, opened.get("error", ""))
		var second: Dictionary = store.duplicate_piece(ids[i])
		_check("segunda copia con otro nombre: " + title, second.error == "" and second.nombre == title + " (copia) 2"
			and second.id != copy.id, second.get("error", ""))
	var mirrored: Dictionary = store.open(ids[0])
	_check("la simetria se guarda y vuelve", mirrored.receta.get("simetria") == {"x": true, "y": false})
	_check("la biblioteca tiene 6 piezas", store.list().piezas.size() == 6)
	_check("duplicar algo que no existe falla", store.duplicate_piece("taller_no_existe").error != "")
	_check("duplicar un id ajeno falla", store.duplicate_piece("../fuera").error != "")


func _same_recipe(a: Dictionary, b: Dictionary) -> bool:
	for key: String in a:
		if key != "id" and a[key] != b.get(key):
			return false
	return a.size() == b.size()


func _image_data(bytes: PackedByteArray) -> Dictionary:
	return {"formato": "gamemolde-asset-receta", "version": 1, "id": "pieza", "modo": "extrusion_imagen", "autor": "Taller",
		"licencia": "propia", "fuente": {"archivo": "fuentes/figura.png", "sha256": _sha256(bytes)},
		"parametros": {"altura_m": 1.5, "grosor_m": 0.04}, "colores": {"principal": "#4968AA"}}


## Una L asimétrica en X y en Y.
func _figure() -> Image:
	var image := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
	image.fill_rect(Rect2i(16, 8, 24, 48), Color.WHITE)
	image.fill_rect(Rect2i(40, 20, 12, 10), Color.WHITE)
	return image


func _vertices(mesh: ArrayMesh) -> PackedVector3Array:
	return mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]


func _bounds(points: PackedVector3Array) -> AABB:
	var box := AABB(points[0], Vector3.ZERO)
	for p in points:
		box = box.expand(p)
	return box


## Mismos puntos como conjunto (la triangulación puede repetir cada vértice un número distinto de veces), con tolerancia EPS.
func _same_points(a: PackedVector3Array, b: PackedVector3Array) -> bool:
	return _covers(a, b) and _covers(b, a)


func _covers(a: PackedVector3Array, b: PackedVector3Array) -> bool:
	for p in a:
		var found := false
		for q in b:
			if p.distance_to(q) < EPS:
				found = true
				break
		if not found:
			return false
	return true


## Convención de Godot (frente en sentido horario): la normal es (c-a)x(b-a), como en el generador.
func _faces_outward(mesh: ArrayMesh) -> bool:
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for t in range(0, points.size(), 3):
		var geometric := (points[t + 2] - points[t]).cross(points[t + 1] - points[t])
		if geometric.dot(normals[t]) <= 0.0 or normals[t + 1] != normals[t]:
			return false
	return true


## Volumen con signo por divergencia: positivo si todas las caras miran hacia fuera.
func _volume(mesh: ArrayMesh) -> float:
	var points := _vertices(mesh)
	var total := 0.0
	for t in range(0, points.size(), 3):
		total += points[t].dot((points[t + 2] - points[t]).cross(points[t + 1] - points[t])) / 6.0
	return total


func _sha256(bytes: PackedByteArray) -> String:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(bytes)
	return context.finish().hex_encode()


func _remove(folder: String) -> void:
	if not DirAccess.dir_exists_absolute(folder):
		return
	for sub in DirAccess.get_directories_at(folder):
		_remove(folder.path_join(sub))
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)


func _check(label: String, ok: bool, detail: Variant = "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1
