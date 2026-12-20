extends "res://probar_luz_acento.gd"
# SH.13 (ruta/pasos/SH.13_semirrealista_overwatch.md): el semirrealista tipo Overwatch (uniform real_light).
# - Sin ventana: claves y uniform (0 en el anime, 1 en el semirrealista); la ropa, el pelo y los ojos llevan el modelo de luz
#   y el «Relleno» del cuerpo, también al mover la barra, y vuelven al del anime; el relieve sale del mapa.
# - Con ventana (--ventana), sobre una esfera: la sombra es más honda que la del anime y «Relleno» la aclara; las luces de
#   delante se suman; el orden de las luces no cambia nada; una luz de acento por detrás no tiñe lo de delante; de frente,
#   con la luz Héroe, la piel no se quema; con real_light 0, la esfera del anime, igual.
# Uso:
#   (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_semirrealista.gd 2>&1 | grep -E 'FALLO|RESULTADO|ERROR')
#   (ulimit -v 8000000; timeout 180 godot [--rendering-method mobile] --path pruebas/godot -s probar_semirrealista.gd -- --ventana 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA|ERROR')
# Que detecta el fallo: en toon_soft.gdshader, «DIFFUSE_LIGHT += tone + passed - floor_tone;» con «max(…)» -> «se suman»; en
# BodyView._copy_light, quitar "fill_strength" -> «el relleno de la ropa».

const DEEPER := 1.1  # veces que la sombra del semirrealista es más oscura que la del anime (medido: ver MEDIDA)
const SUM := 3  # /255: la suma de dos luces, en lineal, frente a las dos juntas (medido: ver MEDIDA)
const PALE := Color(0.96, 0.80, 0.70)  # la piel más clara de las hojas: la primera que se quemaría
const MAX_GREEN := 240  # con el verde por debajo conserva su color y su forma (medido: ver MEDIDA)

var library: GDScript


func _initialize() -> void:
	repo = ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	body_material = load(repo.path_join("godot/addons/creador/body_material.gd"))
	library = load(repo.path_join("godot/addons/creador/style_library.gd"))
	_check_style()
	await _check_view()
	if "--ventana" in OS.get_cmdline_user_args():
		print("MEDIDA renderizador: ", RenderingServer.get_current_rendering_method())
		await _check_real()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func _check_style() -> void:
	var semi: Dictionary = library.read("semirrealista")
	_check(semi["error"] == "" and semi["material"]["real_light"] == 1.0, "semirrealista: real_light 1", semi["error"])
	_check(library.read("anime")["material"]["real_light"] == 0.0 and body_material.SOFT_DEFAULTS["real_light"] == 0.0, "anime: 0")
	for file: String in ["toon_soft.gdshader", "eye_layers.gdshader", "eye_line.gdshader"]:
		var code := FileAccess.get_file_as_string(repo.path_join("godot/addons/creador").path_join(file))
		_check(code.contains("uniform float real_light : hint_range(0.0, 1.0, 1.0) = 0.0;")
			and code.contains("uniform float real_rough : hint_range(0.05, 1.0) = 0.56;"), "%s: los uniform, a 0 de serie" % file)
	var soft := FileAccess.get_file_as_string(repo.path_join("godot/addons/creador/toon_soft.gdshader"))
	_check(soft.contains("skin_height(UV + vec2(STEP, 0.0), skin)") and not soft.contains("dFdx(height)"),
		"el relieve sale del mapa, no de restar píxeles")


## En la vista del editor: lo que copia BodyView._copy_light.
func _check_view() -> void:
	var main: Control = load(repo.path_join("godot/app/main.gd")).new()
	root.add_child(main)
	await process_frame
	var view = main.body_view
	_check(view.error == "", "la vista carga", view.error)
	if view.error != "":
		main.free()
		return
	view.set_piece("base", "tights", true)
	view.set_piece("base", "hair", true)
	view.set_style_name("semirrealista")
	var worn: Array = view.pieces.values()
	var eyes: Array = view.eyes.filter(func(m: MeshInstance3D) -> bool: return String(m.name).begins_with("ojo_"))
	_check(worn.size() == 2 and eyes.size() == 2, "hay ropa, pelo y ojos para la prueba", "%d y %d" % [worn.size(), eyes.size()])
	var fill: float = library.start_skin("semirrealista")["fill_strength"]
	_check(_all(worn + eyes, "real_light", 1.0), "semirrealista: ropa, pelo y ojos, con sus luces")
	_check(_all(worn + eyes, "fill_strength", fill), "semirrealista: el relleno de la ropa, el pelo y los ojos, el del cuerpo")
	main.finish_panel.skin_sliders["fill_strength"].value = 0.2
	_check(_all(worn + eyes, "fill_strength", 0.2), "la barra «Relleno» lo cambia en todos")
	view.set_style_name("anime")
	_check(_all(worn + eyes, "real_light", 0.0) and _all(worn + eyes, "fill_strength", 0.0), "de vuelta al anime: como antes")
	main.free()


## Todas las mallas, y sus pasadas que tienen ese uniform, llevan ese valor.
func _all(meshes: Array, name: String, value: float) -> bool:
	var seen := 0
	for mesh: MeshInstance3D in meshes:
		var material := mesh.material_override
		while material is ShaderMaterial:
			if (material as ShaderMaterial).shader.code.contains("uniform float %s" % name):
				seen += 1
				if not is_equal_approx(float((material as ShaderMaterial).get_shader_parameter(name)), value):
					return false
			material = material.next_pass
	return seen >= meshes.size()


# --- Con ventana ---

func _check_real() -> void:
	var style: Dictionary = library.read("semirrealista")
	var real: Dictionary = style["material"].duplicate()
	real.merge(library.start_skin("semirrealista"), true)
	for key: String in body_material.OUTLINE_SKIN + body_material.BROW_SKIN + body_material.LINER_SKIN + ["hair_band", "skin_material"]:
		real.erase(key)  # no son uniform del cuerpo
	real["ground_weight"] = 0.0
	var plain := real.duplicate()  # sin brillo ni translucidez: solo luz y sombra
	plain.merge({"gloss_strength": 0.0, "translucency": 0.0, "rim_strength": 0.0, "rim_back": 0.0, "rim_color": Color.WHITE}, true)
	var key_light := _dir(1.0, 180.0, Color.WHITE, 1.0)
	var anime: Color = await _pixel([key_light])
	var shade: Color = await _pixel([key_light], plain)
	var ratio := anime.srgb_to_linear().get_luminance() / maxf(shade.srgb_to_linear().get_luminance(), 0.0001)
	print("MEDIDA sombra: la del anime, %.2f veces más clara que la del semirrealista" % ratio)
	_check(ratio >= DEEPER, "la sombra es más honda que la del anime", "%.2f" % ratio)
	var filled: Color = await _pixel([key_light], plain.merged({"fill_strength": 1.0}, true))
	_check(filled.get_luminance() > shade.get_luminance() + 0.05, "«Relleno» aclara la sombra", "%s %s" % [shade, filled])
	var a := _dir(0.35, 0.0, Color(1.0, 0.8, 0.6), 1.0)
	var b := _dir(0.3, 0.0, Color(0.4, 0.6, 1.0), 0.0)
	var only_a := (await _pixel([a], plain)).srgb_to_linear()
	var only_b := (await _pixel([b], plain)).srgb_to_linear()
	var both: Color = await _pixel([a, b], plain)
	var sum := Color(only_a.r + only_b.r, only_a.g + only_b.g, only_a.b + only_b.b).linear_to_srgb()
	_compare(both, sum, SUM, true, "dos luces de delante se suman")
	var back := _dir(1.5, 150.0, Color(0.65, 0.82, 1.0), 0.0)
	_compare(await _pixel([a, b, back], plain), await _pixel([back, b, a], plain), SAME, true, "el orden de las luces no cambia nada")
	var front := _dir(1.0, 0.0, Color.WHITE, 1.0)
	_compare(await _pixel([front, _dir(3.0, 180.0, RED, 0.0)], real), await _pixel([front], real), SAME, true,
		"semirrealista: una roja de acento detrás no tiñe lo de delante")
	var hero := _dir(1.15, 0.0, Color(1.0, 0.96, 0.9), 1.0)
	var bright: Color = await _pixel([hero], real.merged({"skin_color": PALE}, true))
	print("MEDIDA piel clara de frente con la luz Héroe: %d, %d, %d" % [bright.r8, bright.g8, bright.b8])
	_check(bright.g8 <= MAX_GREEN, "de frente, con la luz Héroe, la piel clara no se quema", str(bright))
	_compare(await _pixel([front], {"real_light": 0.0}), await _pixel([front]), 0, true, "con real_light 0, la esfera del anime, igual")
