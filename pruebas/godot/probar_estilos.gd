extends SceneTree
# Paso M8 (ruta/pasos/M8_estilo_archivo.md): un estilo es un archivo (godot/addons/creador/estilos/<nombre>.json, leído
# por StyleLibrary). Los dos de serie dan exactamente los valores de antes; uno nuevo sale en la lista y se aplica sin
# tocar código; uno roto da un error claro y no se lista. Sin ventana.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_estilos.gd 2>&1 | grep -E 'FALLO|RESULTADO|ERROR')
# Detecta el fallo: cambiar un valor de anime.json (threshold 0,05 → 0,06) o no pasar el estilo en StyleLibrary.use.

var failures := 0
var BodyMaterial: GDScript
var StyleLibrary: GDScript
var Preset: GDScript
var temp := ""


func _initialize() -> void:
	var core := ProjectSettings.globalize_path("res://").path_join("../../godot/addons/creador").simplify_path()
	BodyMaterial = load(core.path_join("body_material.gd"))
	StyleLibrary = load(core.path_join("style_library.gd"))
	Preset = load(core.path_join("preset.gd"))
	_check_builtin()
	_check_same_material()
	_check_retired()
	_check_new_and_broken(core)
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


## Los de serie, en orden; y el anime, completo y con los valores de antes (los del shader y del acabado).
func _check_builtin() -> void:
	check("la lista: anime y semirrealista (SH.10: sin el clásico), en ese orden",
		StyleLibrary.names() == ["anime", "semirrealista"], str(StyleLibrary.names()))
	for soft: bool in [true]:
		var id := "anime"
		var style: Dictionary = StyleLibrary.read(id)
		check("%s: se lee sin error" % id, style["error"] == "", style["error"])
		if style["error"] != "":
			continue
		var defaults: Dictionary = BodyMaterial.SOFT_DEFAULTS
		var missing: Array = defaults.keys().filter(func(k: String) -> bool: return _is_style_key(k) and not style["material"].has(k))
		var different: Array = style["material"].keys().filter(func(k: String) -> bool: return style["material"][k] != defaults[k])
		check("%s: el archivo lista todas las claves del estilo" % id, missing.is_empty(), str(missing))
		check("%s: cada valor, el de antes (exacto)" % id, different.is_empty(), str(different))
		check("%s: el acabado, el de antes" % id, style["acabado"] == BodyMaterial.default_finish(soft), str(style["acabado"]))
		check("%s: el color de línea, el de antes" % id, style["outline_color"] == BodyMaterial.OUTLINE_DEFAULTS["outline_color"])
		check("%s: con sombra proyectada (D53)" % id, style["luz"]["sombra_proyectada"])
		check("%s: sombreado" % id, style["soft"] == soft)


func _is_style_key(key: String) -> bool:
	return not (key in StyleLibrary.NOT_STYLE or key in BodyMaterial.KEEP_ON_SWITCH or BodyMaterial.SKIN.has(key))


## SH.10: un estilo quitado (el de un personaje guardado de antes) da el que lo sustituye.
func _check_retired() -> void:
	check("quitado: «clasico» se lee como el anime", StyleLibrary.read("clasico") == StyleLibrary.read("anime")
		and StyleLibrary.current("clasico") == "anime" and StyleLibrary.current("semirrealista") == "semirrealista")
	var mesh := _mesh()
	BodyMaterial.apply(mesh, false, false)
	check("quitado: puesto en una malla, es el anime", StyleLibrary.use(mesh, "clasico") == "" and BodyMaterial.is_soft(mesh)
		and BodyMaterial.style_id(mesh) == "anime")
	mesh.free()


## El material de antes (apply + set_style(bool), sin archivo) y el de StyleLibrary.use dan los mismos parámetros.
func _check_same_material() -> void:
	var soft := true
	var id := "anime"
	var before := _mesh()
	BodyMaterial.apply(before, false, not soft)
	BodyMaterial.set_style(before, soft)
	var after := _mesh()
	BodyMaterial.apply(after, false, not soft)
	var error: String = StyleLibrary.use(after, id)
	var keys: Array = BodyMaterial.DEFAULTS.keys() + BodyMaterial.SOFT_DEFAULTS.keys() + BodyMaterial.SKIN.keys()
	var different := keys.filter(func(k: String) -> bool: return _param(before, k) != _param(after, k))
	var outline := (before.material_override.get_meta("outline") as ShaderMaterial)
	var outline_after := (after.material_override.get_meta("outline") as ShaderMaterial)
	for key: String in BodyMaterial.OUTLINE_DEFAULTS:
		if outline.get_shader_parameter(key) != outline_after.get_shader_parameter(key):
			different.append("contorno " + key)
	check("%s: mismo material que antes (cuerpo y contorno)" % id, error == "" and different.is_empty()
		and BodyMaterial.is_soft(after) == soft and BodyMaterial.style_id(after) == id, error + str(different))
	var copy: ShaderMaterial = BodyMaterial.standalone(after)
	check("%s: el .tres lleva el color de línea del estilo" % id,
		(copy.next_pass as ShaderMaterial).get_shader_parameter("outline_color") == BodyMaterial.OUTLINE_DEFAULTS["outline_color"])
	before.free()
	after.free()


## Un estilo nuevo (otra carpeta) sale en la lista y se aplica; los rotos dan error claro y no salen.
func _check_new_and_broken(core: String) -> void:
	temp = OS.get_user_data_dir().path_join("prueba_estilos")
	DirAccess.make_dir_recursive_absolute(temp)
	for file: String in DirAccess.get_files_at(temp):
		DirAccess.remove_absolute(temp.path_join(file))
	var anime: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(core.path_join("estilos/anime.json")))
	_write("anime", anime)
	var acuarela := anime.duplicate(true)
	acuarela["nombre"] = "Acuarela"
	acuarela["orden"] = 5
	acuarela["material"]["threshold"] = 0.2
	acuarela["contorno"] = {"grosor_px": 3.0, "color": [0.2, 0.1, 0.3]}
	acuarela["luz"] = {"sombra_proyectada": false}
	_write("acuarela", acuarela)
	var broken := {"roto_json": null, "roto_clave": _with(anime, "material", {"threshold": 0.1, "brillo_inventado": 1.0}),
		"roto_sombreado": _with(anime, "sombreado", "metal"), "roto_grosor": _with(anime, "contorno", {"grosor_px": 50, "color": [0, 0, 0]}),
		"roto_color": _with(anime, "material", {"rim_color": [2, 0, 0]}), "roto_piel": _with(anime, "material", {"blush_amount": 0.5}),
		"roto_campo": _with(anime, "pinceles", 3), "roto_luz": _with(anime, "luz", {"sombra_proyectada": true, "vista": 3})}
	for name: String in broken:
		_write(name, broken[name])
	StyleLibrary.folder = temp
	check("nuevo: sale en la lista, sin los rotos", StyleLibrary.names() == ["anime", "acuarela"], str(StyleLibrary.names()))
	var expected := {"roto_json": "JSON", "roto_clave": "brillo_inventado", "roto_sombreado": "sombreado",
		"roto_grosor": "width_px", "roto_color": "rim_color", "roto_piel": "blush_amount", "roto_campo": "pinceles",
		"roto_luz": "'luz'",
		"no_existe": "no existe"}
	for name: String in expected:
		var error: String = StyleLibrary.read(name)["error"]
		check("roto %s: error claro" % name, error.contains(name) and error.contains(expected[name]), error)
	var mesh := _mesh()
	BodyMaterial.apply(mesh)
	BodyMaterial.set_color(mesh, "skin_color", Color(0.3, 0.2, 0.1))
	var error: String = StyleLibrary.use(mesh, "acuarela")
	var material := mesh.material_override as ShaderMaterial
	var outline := material.get_meta("outline") as ShaderMaterial
	check("nuevo: se aplica (sombreado, valor, grosor, color de línea y nombre)", error == "" and BodyMaterial.is_soft(mesh)
		and is_equal_approx(material.get_shader_parameter("threshold"), 0.2) and BodyMaterial.get_outline_width(mesh) == 3.0
		and outline.get_shader_parameter("outline_color") == Color(0.2, 0.1, 0.3) and BodyMaterial.style_id(mesh) == "acuarela",
		error)
	check("nuevo: conserva el color de piel", BodyMaterial.get_color(mesh, "skin_color") == Color(0.3, 0.2, 0.1))
	error = StyleLibrary.use(mesh, "anime")
	check("de nuevo anime (mismo sombreado): vuelven sus valores", error == "" and material.get_shader_parameter("threshold") == 0.05
		and BodyMaterial.get_finish(mesh) == BodyMaterial.default_finish(true)
		and outline.get_shader_parameter("outline_color") == BodyMaterial.OUTLINE_DEFAULTS["outline_color"], error)
	error = StyleLibrary.use(mesh, "roto_clave")
	check("roto: use da el error y no cambia nada", error != "" and BodyMaterial.style_id(mesh) == "anime")
	var preset: Dictionary = Preset.to_dict("Prueba", "humana", {}, {"skin_color": Color.WHITE, "garment_color": Color.BLACK},
		true, {}, "acuarela")
	check("preset: el acabado de partida es el del estilo nuevo", preset["acabado"]["width_px"] == 3.0, str(preset["acabado"]))
	var loaded: Dictionary = Preset.from_dict(preset, "humana", [])
	check("preset: un estilo nuevo se lee (mismo formato)", loaded["error"] == "" and loaded["estilo"] == "acuarela", loaded["error"])
	check("preset: uno roto o que no existe, error", Preset.from_dict(_with(preset, "estilo", "roto_clave"), "humana", [])["error"]
		.contains("estilo") and Preset.from_dict(_with(preset, "estilo", "../anime"), "humana", [])["error"].contains("estilo"))
	StyleLibrary.folder = ""
	mesh.free()
	for file: String in DirAccess.get_files_at(temp):
		DirAccess.remove_absolute(temp.path_join(file))


func _with(source: Dictionary, key: String, value: Variant) -> Dictionary:
	var copy := source.duplicate(true)
	copy[key] = value
	return copy


func _write(file_name: String, data: Variant) -> void:
	var file := FileAccess.open(temp.path_join(file_name + ".json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(data, "\t") if data != null else "{\"formato\": ")
	file.close()


func _mesh() -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	return mesh


func _param(mesh: MeshInstance3D, key: String) -> Variant:
	var material := mesh.material_override as ShaderMaterial
	var value: Variant = material.get_shader_parameter(key)
	if value == null and material.has_meta("outline"):
		value = (material.get_meta("outline") as ShaderMaterial).get_shader_parameter(key)
	return value
