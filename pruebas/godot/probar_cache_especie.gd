extends SceneTree
# Paso M46: la caché del mapa del cuerpo se comparte por especie (ficha ruta/pasos/M46_cache_por_especie.md). Dos
# personajes de datos/humana (dos SpeciesData: mallas distintas) con la misma pieza: 1 construcción y las mismas formas
# que sin compartir; otra especie construye la suya. Mide el 1.er fit (construye) y el 2.º (reutiliza). Sin ventana.
# Uso: (ulimit -v 4000000; timeout 300 godot --headless --path godot -s ../pruebas/godot/probar_cache_especie.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')
# Que detecta el fallo: en BodyFit._cache_fits, devolver siempre la comprobación de la malla (sin especie) → 2 construcciones.

const FOLDER := "res://datos/humana"
const DIR := "user://probar_cache_especie"

var failures := 0


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var fit_script: GDScript = load("res://addons/creador/body_fit.gd")
	var one = _species()
	var two = _species()
	if one == null or two == null:
		return quit(1)
	check("dos personajes con mallas distintas", one.mesh.mesh != two.mesh.mesh)
	var fx = load(get_script().resource_path.get_base_dir().path_join("mapa_fixtures.gd")).new(one.mesh)
	var piece: Dictionary = fx.cloth8()
	var path := DIR.path_join("tela.mapa")
	fx.write_map(path, piece)
	fit_script.clear_cache()
	fit_script.builds = 0
	var t0 := Time.get_ticks_usec()
	var first := _fit(fit_script, fx.mesh_of(piece), one, path, one.folder)
	var first_s := (Time.get_ticks_usec() - t0) / 1e6
	t0 = Time.get_ticks_usec()
	var second := _fit(fit_script, fx.mesh_of(piece), two, path, two.folder)
	var second_s := (Time.get_ticks_usec() - t0) / 1e6
	check("el 2.º personaje reutiliza la caché (1 construcción)", fit_script.builds == 1, str(fit_script.builds))
	fit_script.clear_cache()
	var alone := _fit(fit_script, fx.mesh_of(piece), two, path, "")
	check("compartida da lo mismo que sin compartir", first == alone and second == alone and not alone.is_empty())
	fit_script.builds = 0
	_fit(fit_script, fx.mesh_of(piece), two, path, "otra especie")
	check("otra especie construye la suya", fit_script.builds == 1, str(fit_script.builds))
	fit_script.clear_cache()
	print("MEDIDA fit_1_s (construye la caché): %.3f; fit_2_s (otro personaje, la reutiliza): %.3f" % [first_s, second_s])
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _species():
	var species = load("res://addons/creador/species_data.gd").new()
	if species.load_folder(FOLDER):
		print("ERROR: ", species.error)
		return null
	return species


func _fit(fit_script: GDScript, mesh: MeshInstance3D, species, path: String, key: String) -> Dictionary:
	var error: String = fit_script.fit_file(mesh, species.mesh, path, key)
	check("fit sin error (%s)" % (key if key else "sin especie"), error == "", error)
	var out := {}
	var arrays := (mesh.mesh as ArrayMesh).surface_get_blend_shape_arrays(0)
	for s in arrays.size():
		out[String(mesh.mesh.get_blend_shape_name(s))] = arrays[s][Mesh.ARRAY_VERTEX]
	return out
