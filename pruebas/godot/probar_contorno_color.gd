extends SceneTree
# Paso M70 (ruta/pasos/M70_color_contorno.md): color del contorno por zona, elegido en Acabado y guardado en el preset
# como campo opcional «contorno» (sin subir VERSION). Comprueba: ida y vuelta del campo, un preset sin él abre igual,
# rechazo de zona o color malos, el color llega al contorno del cuerpo, del pelo y de las piezas y al .tres, y que
# cambiar de estilo o restablecer lo devuelve al del estilo. Con ventana.
# Uso: (ulimit -v 8000000; DISPLAY=:1 timeout 300 godot --path pruebas/godot -s probar_contorno_color.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA|ERROR')
# Control negativo: en body_material.gd, set_line_zone, quitar `chosen.get(name, …)` (M70b) (dejar zones[name]["color"]): salta el .tres/el cuerpo.

const RED := Color(1.0, 0.0, 0.0)
const BLUE := Color(0.0, 0.0, 1.0)

var repo: String
var view
var failures := 0


func _initialize() -> void:
	repo = ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	root.size = Vector2i(120, 90)
	_run()


func _check(ok: bool, text: String) -> void:
	if not ok:
		failures += 1
		print("FALLO: ", text)


func _run() -> void:
	var BodyMaterial = load(repo.path_join("godot/addons/creador/body_material.gd"))
	var Preset = load(repo.path_join("godot/addons/creador/preset.gd"))
	var PresetFile = load(repo.path_join("godot/app/preset_file.gd"))
	view = load(repo.path_join("godot/app/body_view.gd")).new()
	view.life_on = false
	root.add_child(view)
	for i in 60:
		await process_frame
	var mesh: MeshInstance3D = view.species.mesh
	BodyMaterial.set_line_colors(mesh, {})
	view.set_style_name("anime")
	var outline: ShaderMaterial = (mesh.material_override as ShaderMaterial).get_meta("outline")
	var style_color: Color = outline.get_shader_parameter("outline_color")

	# Sin colores elegidos: el preset no lleva el campo y abre igual (el de serie tampoco lo tiene).
	var plain: Dictionary = PresetFile.to_dict("x", view, {})
	_check(not plain.has("contorno"), "sin colores elegidos no se escribe «contorno»")
	var loaded: Dictionary = Preset.from_dict(plain, view.SPECIES, view.species.sliders)
	_check(loaded["error"] == "" and loaded["contorno"].is_empty(), "preset sin «contorno» abre: " + loaded["error"])
	var serie: Dictionary = Preset.from_text(FileAccess.get_file_as_string(repo.path_join("godot/datos/humana/presets/anime.json")),
		view.SPECIES, view.species.sliders)
	_check(serie["error"] == "" and serie["contorno"].is_empty(), "preset de serie abre: " + serie["error"])

	# Elegir colores: llegan a la línea del cuerpo (cara y base), a la del pelo y de las piezas, y al .tres.
	BodyMaterial.set_line_colors(mesh, {"cara": RED, "cuerpo": BLUE})
	view.sync_lines()
	_check((outline.get_shader_parameter("face_color") as Color).is_equal_approx(RED), "cara roja en el contorno")
	_check((outline.get_shader_parameter("outline_color") as Color).is_equal_approx(BLUE), "cuerpo azul en el contorno")
	var copied: ShaderMaterial = BodyMaterial.standalone(mesh).next_pass
	_check((copied.get_shader_parameter("face_color") as Color).is_equal_approx(RED), "el .tres lleva la cara roja")
	_check((copied.get_shader_parameter("outline_color") as Color).is_equal_approx(BLUE), "el .tres lleva el cuerpo azul")
	_check(view.set_piece("makehuman", "short02", true) and not view.hair.is_empty(), "pelo puesto")
	BodyMaterial.set_line_colors(mesh, BodyMaterial.line_colors_of(mesh).merged({"pelo": RED}, true))  # M70b
	view.sync_lines()
	var hair_line: ShaderMaterial = (view.hair.values()[0].material_override as ShaderMaterial).get_meta("outline")
	_check((hair_line.get_shader_parameter("outline_color") as Color).is_equal_approx(RED), "pelo rojo en su contorno")
	view.set_piece("makehuman", "short02", false)

	# Ida y vuelta por el preset.
	var saved: Dictionary = PresetFile.to_dict("x", view, {})
	_check(saved.has("contorno") and saved["contorno"].keys().size() == 3, "se escriben las 3 zonas elegidas")
	var text: String = Preset.to_text(saved)
	var back: Dictionary = Preset.from_text(text, view.SPECIES, view.species.sliders)
	_check(back["error"] == "" and (back["contorno"]["cara"] as Color).is_equal_approx(RED), "ida y vuelta del color: " + back["error"])
	BodyMaterial.set_line_colors(mesh, {})
	Preset.apply_look(mesh, back)
	view.sync_lines()
	_check((outline.get_shader_parameter("face_color") as Color).is_equal_approx(RED), "al abrir, la cara vuelve roja")

	# Un color igual al del estilo no se guarda.
	BodyMaterial.set_line_colors(mesh, {"cuerpo": style_color})
	_check(not PresetFile.to_dict("x", view, {}).has("contorno"), "un color igual al del estilo no se guarda")

	# Datos malos.
	for bad: Variant in [{"rodilla": [0.1, 0.1, 0.1]}, {"cara": [2.0, 0.0, 0.0]}, {"cara": [0.1, 0.1]}, {"cara": "rojo"}, [1]]:
		var broken: Dictionary = saved.duplicate(true)
		broken["contorno"] = bad
		_check(Preset.from_dict(broken, view.SPECIES, view.species.sliders)["error"] != "", "se rechaza %s" % str(bad))

	# Otro estilo y Restablecer: vuelven los del estilo.
	BodyMaterial.set_line_colors(mesh, {"cara": RED})
	view.set_style_name("semirrealista")
	_check(BodyMaterial.line_colors_of(mesh).is_empty(), "al cambiar de estilo se borran")
	var other: ShaderMaterial = (mesh.material_override as ShaderMaterial).get_meta("outline")
	_check(not (other.get_shader_parameter("face_color") as Color).is_equal_approx(RED), "semirrealista: la cara no es roja")
	print("RESULTADO: TODO BIEN" if failures == 0 else "RESULTADO: %d FALLOS" % failures)
	quit(0 if failures == 0 else 1)
