extends SceneTree
# IB.5: capturas de la interfaz B para la revisión visual (no es una prueba: no comprueba nada), en tema claro y oscuro
# (sin tocar los ajustes guardados): el inicio; cada herramienta del panel con su primera parte y sus secciones
# abiertas; cada menú (☰, Azar, Simetría, Ver, Medidas e informe, Vista ▾) y la rueda de color abierta (Cuerpo › Piel).
# Uso: (ulimit -v 8000000; timeout 300 godot --path pruebas/godot -s capturar_interfaz_b.gd -- 1280 720)
# Guarda en pruebas/capturas/interfaz_b/<ancho>x<alto>/<tema>_<herramienta>.png. Con ventana.

const ThemeBuilder := preload("res://../../godot/app/tema/theme_builder.gd")


func _initialize() -> void:
	var root_dir := ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	var args := OS.get_cmdline_user_args()
	var size := Vector2i(1280, 720) if args.size() < 2 else Vector2i(int(args[0]), int(args[1]))
	DisplayServer.window_set_size(size)
	root.size = size
	var main: Control = load(root_dir.path_join("godot/app/main.gd")).new()
	root.add_child(main)
	await process_frame
	var folder := root_dir.path_join("pruebas/capturas/interfaz_b/%dx%d" % [size.x, size.y])
	DirAccess.make_dir_recursive_absolute(folder)
	for dark: bool in [false, true]:
		var tone := "oscuro" if dark else "claro"
		main.theme = ThemeBuilder.build(dark)
		main.body_view.set_dark(dark)
		main.select_tool("cuerpo")
		await _save(folder.path_join(tone + "_0_inicio.png"))
		for tool: Dictionary in main.Tools.for_platform(main.Platform.current()):
			if tool["tipo"] != "panel":
				continue
			main.select_tool(tool["id"])
			main.capa.panel.show_part(main.Tools.parts(tool["id"])[0])
			for section: Node in main.capa.panel.sections:
				section.set_open(true)
			await _save(folder.path_join("%s_%s.png" % [tone, tool["id"]]))
		main.select_tool("cuerpo")
		var anchors := {"archivo": main.capa.menu_button, "info": main.capa.info_button}
		for id: String in ["archivo", "azar", "sim", "ver", "info"]:
			var button: Control = anchors.get(id, main.capa.bar.buttons.get(id))
			if button != null:
				main.capa.menus.open(id, button.get_global_rect(), "abajo" if id == "archivo" else "arriba" if id == "info" else "derecha")
				await _save(folder.path_join("%s_menu_%s.png" % [tone, id]))
				main.capa.menus.close()
		main.view_button.pressed.emit()  # IB.6: Vista ▾
		await _save(folder.path_join(tone + "_menu_vistas.png"))
		main.view_menu.hide()
		main.capa.panel.show_part("Piel")
		main.capa.panel.sections[0].set_open(true)
		await process_frame
		main.finish_panel.skin_button.pressed.emit()
		await _save(folder.path_join(tone + "_rueda.png"))
		main.RuedaColor.close_open()
	main.select_tool("cuerpo")
	main.free()
	print("Capturas en ", folder)
	quit()


func _save(path: String) -> void:
	for i in 12:
		await process_frame
	root.get_texture().get_image().save_png(path)
