extends SceneTree
# Paso D15: especies sencillas. Los presets de godot/datos/humana/presets/especies/ cargan sin errores ni claves de más,
# y el desplegable «Especie» de la ventana «Nuevo personaje» los lista y abre uno como personaje nuevo, con sus colores.
# Uso: (ulimit -v 4000000; timeout 300 godot --headless --path pruebas/godot -s probar_especies.gd 2>&1 | grep -E 'FALLO|RESULTADO|ERROR')
# Que detecta el fallo: en start_screen.gd, _show_species sin ocultar las tarjetas de Humano -> falla «solo su tarjeta».

const SPECIES := ["Elfo", "Enano", "Orco"]

var failures := 0


func _initialize() -> void:
	var root_dir := ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	var preset: GDScript = load(root_dir.path_join("godot/addons/creador/preset.gd"))
	var main: Control = load(root_dir.path_join("godot/app/main.gd")).new()
	root.add_child(main)
	await process_frame
	var species = main.body_view.species
	var paths: Array[String] = main.start_screen.species_presets(species.folder.path_join("presets/especies"))
	check("hay 3 presets de especie", paths.size() == 3, str(paths.size()))
	for path: String in paths:
		var loaded: Dictionary = preset.from_text(FileAccess.get_file_as_string(path), "humana", species.sliders)
		check("%s carga sin error ni claves desconocidas" % path.get_file(), loaded["error"] == ""
			and loaded["desconocidas"].is_empty(), loaded["error"])
		check("%s tiene miniatura" % path.get_file(), FileAccess.file_exists(path.get_basename() + ".png"))

	var screen: AcceptDialog = main.start_screen
	var names: Array = []
	for i in screen.species_list.item_count:
		names.append(screen.species_list.get_item_text(i))
	check("el desplegable lista Humano y las 3 especies", names == ["Humano"] + SPECIES, str(names))
	check("con Humano, sus tarjetas y ninguna de especie", screen.cards["anime"].visible
		and not screen.species_cards.any(func(c: Button) -> bool: return c.visible))
	screen.show_screen()
	screen.species_list.select(3)
	screen.species_list.item_selected.emit(3)
	check("con Orco, solo su tarjeta", screen.species_cards[2].visible and not screen.cards["anime"].visible
		and not screen.random_card.visible and not screen.species_cards[0].visible)
	screen.species_cards[2].pressed.emit()
	var skin: Color = species.mesh.get_active_material(0).get_shader_parameter("skin_color") if species.mesh.get_active_material(0) is ShaderMaterial else Color()
	check("elegir Orco la cierra, pone su cuerpo y su piel verde, sin ruta (Guardar no lo pisa)", not screen.visible
		and is_equal_approx(main.editor.values["muscle"], 0.8) and skin.g > skin.r and main.body_actions.current_path == "",
		"piel %s" % skin)
	main.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(text: String, ok: bool, detail := "") -> void:
	if not ok:
		failures += 1
	print("%s %s%s" % ["OK   " if ok else "FALLO", text, "" if ok or detail == "" else " (%s)" % detail])
