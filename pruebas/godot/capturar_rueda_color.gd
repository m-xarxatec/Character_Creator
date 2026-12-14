extends SceneTree
# IB.1 (ruta/pasos/IB.1_rueda_color.md): capturas de la rueda de color abierta desde «Color de piel» (Cuerpo › Piel),
# en oscuro y en claro, a 1280 × 720, 1440 × 900 y 1920 × 1080. Con ventana.
# Borra user://ajustes.cfg al empezar y al terminar.
# Uso: (ulimit -v 8000000; timeout 120 godot --path pruebas/godot -s capturar_rueda_color.gd 2>&1 | grep -E 'FALLO|RESULTADO|ERROR')
# Escribe en pruebas/capturas/interfaz/ib1/. Que detecta el fallo: sin abrir la rueda → «rueda abierta».

const SIZES := [["1280x720", Vector2i(1280, 720)], ["1440x900", Vector2i(1440, 900)], ["1920x1080", Vector2i(1920, 1080)]]

var out: String
var failures := 0


func _initialize() -> void:
	var root_dir := ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	out = root_dir.path_join("pruebas/capturas/interfaz/ib1")
	DirAccess.make_dir_recursive_absolute(out)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	var settings := ProjectSettings.globalize_path("user://ajustes.cfg")
	DirAccess.remove_absolute(settings)
	var main: Control = load(root_dir.path_join("godot/app/main.gd")).new()
	root.add_child(main)
	await process_frame
	var RuedaColor: GDScript = load(root_dir.path_join("godot/app/rueda_color.gd"))
	for dark: bool in [true, false]:
		main.set_dark(dark)
		for entry: Array in SIZES:
			var size: Vector2i = entry[1]
			root.size = size
			DisplayServer.window_set_size(size)
			main.select_tool("cuerpo")  # IB.4: el color de piel está en Cuerpo › Piel › Color
			main.capa.panel.show_part("Piel")
			main.capa.panel.go_to("cuerpo/Piel/color")
			for i in 10:
				await process_frame
			main.finish_panel.skin_button.pressed.emit()
			var name := "%s_%s" % ["oscuro" if dark else "claro", entry[0]]
			var image := await _shoot(name)
			check("%s: rueda abierta y captura de %d × %d" % [name, size.x, size.y],
				RuedaColor.current != null and image.get_size() == size)
			RuedaColor.close_open()
	main.free()
	await process_frame
	DirAccess.remove_absolute(settings)
	print("Capturas en ", out)
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures > 0 else 0)


func _shoot(name: String) -> Image:
	for i in 15:
		await process_frame
	var image: Image = root.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	image.save_png(out.path_join(name + ".png"))
	return image


func check(text: String, ok: bool) -> void:
	print(("  bien  " if ok else "  FALLO ") + text)
	if not ok:
		failures += 1
