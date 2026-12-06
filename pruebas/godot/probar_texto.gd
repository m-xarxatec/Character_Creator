extends SceneTree
# Paso F24: texto a personaje sin IA (godot/addons/creador/text_to_character.gd + palabras.json). Sin ventana.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_texto.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')
# Que detecta el fallo: una entrada de palabras.json con una pieza que no existe; ignorar los candados en apply().

const MIN_WORDS := 25  # PROVISIONAL: el diccionario no puede quedarse corto
var failures := 0


func _initialize() -> void:
	var root_dir := ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	var main: Control = load(root_dir.path_join("godot/app/main.gd")).new()
	root.add_child(main)
	await process_frame
	var core: GDScript = load(root_dir.path_join("godot/addons/creador/text_to_character.gd"))
	var dict: Dictionary = core.load_dictionary(root_dir.path_join("godot/addons/creador/palabras.json"), "humana")
	var species = main.body_view.species
	var sliders: Array = species.sliders
	var presets: Dictionary = main.zone_picker.gallery.templates
	var library = main.body_view.library
	var base: Dictionary = main.editor.values.duplicate()

	var errors: Array = core.validate(dict, sliders, presets.keys(), func(pack: String, piece: String) -> bool:
		return not library.piece(pack, piece).is_empty())
	check("todas las entradas apuntan a plantillas, deslizadores y piezas que existen", errors.is_empty(), str(errors))
	var words := 0
	for entry: Dictionary in dict["entries"]:
		words += entry["palabras"].size()
	print("MEDIDA palabras: %d" % words)
	check("al menos %d palabras" % MIN_WORDS, words >= MIN_WORDS)

	check("normalizar: mayúsculas, tildes y signos", core.normalize("  ¡NIÑO,  Atlético! ") == "nino atletico")
	var alto := _apply(core, dict, "alto", base, sliders, presets)
	var bajo := _apply(core, dict, "bajo", base, sliders, presets)
	var muy := _apply(core, dict, "muy alto", base, sliders, presets)
	check("«alto» sube la altura y «bajo» la baja", alto["values"]["height"] > base["height"]
		and bajo["values"]["height"] < base["height"], "%s %s" % [alto["values"]["height"], bajo["values"]["height"]])
	check("«muy alto» más que «alto»", muy["values"]["height"] > alto["values"]["height"])
	var caps := _apply(core, dict, "ALTO", base, sliders, presets)
	var accent := _apply(core, dict, "Atlético", base, sliders, presets)
	check("mayúsculas y tildes dan igual", caps["values"] == alto["values"] and accent["values"]["muscle"] > base["muscle"])
	var horns := _apply(core, dict, "con cuernos", base, sliders, presets)
	check("«cuernos» pone la pieza base/cuernos y no toca el cuerpo", horns["piezas"] == [{"pack": "base", "pieza": "cuernos"}]
		and horns["values"] == base and not library.piece("base", "cuernos").is_empty())
	var pair := _apply(core, dict, "pelo largo y orejas de gato", base, sliders, presets)
	check("parejas y tríos de palabras", pair["piezas"].size() == 2 and pair["piezas"][0]["pieza"] == "long01")
	var woman := _apply(core, dict, "mujer alta", base, sliders, presets)
	check("«mujer» pone la plantilla y «alta» se suma después", woman["values"]["gender"] == 0.0
		and woman["values"]["height"] > base["height"])
	var unknown: Dictionary = core.interpret("alto zorpiflor con cuernos", dict)
	var same := _apply(core, dict, "zorpiflor", base, sliders, presets)
	check("palabra desconocida: se avisa y no cambia nada", unknown["desconocidas"] == ["zorpiflor"]
		and same["values"] == base and same["piezas"].is_empty() and same["colores"].is_empty())
	var green := _apply(core, dict, "piel verde y pelo rubio", base, sliders, presets)
	check("colores de piel y de pelo", green["colores"].map(func(c: Dictionary) -> String: return c["destino"]) == ["piel", "pelo"])
	var locked: Dictionary = core.apply(core.interpret("alto y musculoso", dict), base, sliders, presets, ["Global"])
	check("zona con candado no cambia y se avisa", locked["values"] == base and locked["bloqueadas"] == ["Global"],
		str(locked["bloqueadas"]))
	var arms: Dictionary = core.apply(core.interpret("brazos largos y alto", dict), base, sliders, presets, ["Brazos"])
	check("sin candado, las manos grandes suben los dos lados", core.apply(core.interpret("manos grandes", dict), base, sliders,
		presets, [])["values"]["hand_size_l"] > base["hand_size_l"])
	check("con «Manos» fijo, las manos (dos lados) no cambian y la altura sí", arms["values"]["hand_size_l"] == base["hand_size_l"]
		and arms["values"]["hand_size_r"] == base["hand_size_r"] and arms["values"]["height"] > base["height"])
	for key: String in muy["values"]:
		if muy["values"][key] < 0.0 or muy["values"][key] > 1.0:
			check("valores dentro de 0 a 1", false, key)
	var extreme := _apply(core, dict, "super super gigante", base, sliders, presets)
	check("los límites del deslizador se respetan", extreme["values"]["height"] <= 1.0)

	# En la ventana: un solo cambio de Deshacer y aviso.
	var notice: String = main.apply_description("Mujer muy alta con cuernos y zorpiflor")
	check("la ventana aplica el texto y avisa de lo desconocido", main.editor.values["gender"] == 0.0
		and main.editor.values["height"] > 0.75 and notice.contains("zorpiflor") and main.zone_picker.describe_notice.visible
		and main.body_view.is_on("base/cuernos"))
	main.editor.undo()
	check("Deshacer vuelve a los valores de antes (un solo cambio)", main.editor.values == base)
	main.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func _apply(core: GDScript, dict: Dictionary, text: String, values: Dictionary, sliders: Array, presets: Dictionary) -> Dictionary:
	return core.apply(core.interpret(text, dict), values, sliders, presets, [])


func check(label: String, ok: bool, detail := "") -> void:
	if ok:
		print("  bien  ", label)
	else:
		failures += 1
		print("  FALLO ", label, "  ", detail)
