extends SceneTree
# IB.3 (ruta/pasos/IB.3_ventana_y_menus.md): menús de la interfaz B (godot/app/menus_b.gd, capa_vista.gd y main.gd).
# Cada opción de ☰ llama a su función de siempre (abre su diálogo o cambia lo suyo) y cierra el menú; Azar, Simetría y
# Ver hacen lo suyo; los menús quedan dentro de la ventana a 1280×720; atajos Alt+número, Alt+R/X/V, Tab y Ctrl+S;
# a 1280×720 el personaje entero se ve y ninguna capa lo tapa (rectángulos). Sin ventana.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_menus_b.gd 2>&1 | grep -E 'FALLO|RESULTADO|ERROR')
# IB.6: «Vista ▾» lleva las vistas, Cara, Espejo y Girar; el ▶ cabe en la pastilla; a 1000 px de ancho, «Medidas e
# informe» queda en icono y no toca la pastilla (a 1280, con su texto).
# Que detecta el fallo: en main.gd, quitar la acción de «Exportar en lote…» (que no abra batch_dialog) -> falla
# «☰ › Exportar en lote… abre su diálogo»; en capa_vista.gd, la pastilla de 150 px de alto -> falla «ninguna capa tapa»; en capa_vista.gd, fit_info sin plegar -> falla «a 1000 px, medidas en icono».

var failures := 0
var screen: SubViewport  # sin ventana la raíz mide 64 × 64: la ventana va en un SubViewport de 1280 × 720


func _initialize() -> void:
	var root_dir := ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	var main: Control = load(root_dir.path_join("godot/app/main.gd")).new()
	screen = SubViewport.new()
	screen.size = Vector2i(1280, 720)
	root.add_child(screen)
	screen.add_child(main)
	await process_frame
	await process_frame
	await _check_overlap(main)
	await _check_archivo(main)
	await _check_random(main)
	await _check_symmetry(main)
	await _check_view(main)
	await _check_keys(main)
	await _check_pill(main)
	main.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


## A 1280×720: el personaje (sus vértices proyectados, uno de cada 7) cabe en la vista y no lo tapa nada de la capa.
func _check_overlap(main: Control) -> void:
	var view = main.body_view
	view.camera.instant = true
	for i in 10:
		await process_frame
	var mesh: MeshInstance3D = view.species.mesh
	var vertices: PackedVector3Array = mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]  # en reposo, como se ve
	var scale: Vector2 = view.size / Vector2(view.viewport.size)
	var body := Rect2(view.camera.unproject_position(mesh.global_transform * vertices[0]) * scale + view.global_position,
		Vector2.ZERO)
	for i in range(0, vertices.size(), 7):
		body = body.expand(view.camera.unproject_position(mesh.global_transform * vertices[i]) * scale + view.global_position)
	check("el personaje entero se ve", Rect2(Vector2.ZERO, Vector2(screen.size)).encloses(body), str(body))
	var capa = main.capa
	var layers := {"barra": capa.bar.card, "panel": capa.panel.card, "☰": capa.menu_button, "archivo": capa.file_label,
		"arriba der.": capa.top_right.get_parent(), "pastilla": capa.view_pill, "medidas": capa.info_button}
	var over: Array[String] = []
	for name: String in layers:
		var layer: Control = layers[name]
		if layer.is_visible_in_tree() and layer.get_global_rect().intersects(body):
			over.append("%s %s" % [name, layer.get_global_rect()])
	check("ninguna capa tapa al personaje", over.is_empty(), "%s; cuerpo %s" % [over, body])


## Pulsa una opción de ☰ (con el menú abierto) y devuelve si el menú se cerró.
func _press(main: Control, text: String) -> bool:
	main.capa.menu_button.pressed.emit()
	await process_frame
	var item: Button = main.menu_items.get(text)
	if item == null:
		check("☰ tiene «%s»" % text, false)
		return false
	item.pressed.emit()
	await process_frame
	return not main.capa.menus.is_open()


func _hide_all(main: Control) -> void:
	var actions = main.body_actions
	for window: Window in [actions.open_dialog, actions.save_dialog, actions.file_dialog, actions.message,
			actions.paste_dialog, main.settings, main.commands, main.licenses, main.batch_dialog, main.examples_menu]:
		if window != null:
			window.hide()
	main.start_screen.hide()


func _check_archivo(main: Control) -> void:
	var actions = main.body_actions
	main.capa.menu_button.pressed.emit()
	await process_frame
	var card: Control = main.capa.menus.card
	check("☰ se abre dentro de la ventana", main.capa.menus.is_open("archivo")
		and Rect2(Vector2.ZERO, Vector2(screen.size)).encloses(card.get_global_rect()), str(card.get_global_rect()))
	main.capa.menu_button.pressed.emit()
	check("pulsar ☰ otra vez lo cierra", not main.capa.menus.is_open())
	var cases := [["Nuevo…", func() -> bool: return main.start_screen.visible],
		["Abrir…", func() -> bool: return actions.open_dialog.visible],
		["Guardar", func() -> bool: return actions.save_dialog.visible],  # sin archivo, pregunta dónde
		["Guardar como…", func() -> bool: return actions.save_dialog.visible],
		["Copiar código", func() -> bool: return actions.message.visible and actions.message.title == "Copiar código"],
		["Exportar en lote…", func() -> bool: return main.batch_dialog.visible],
		["Ajustes…", func() -> bool: return main.settings.visible],
		["Atajos", func() -> bool: return main.commands.visible],
		["Licencias", func() -> bool: return main.licenses.visible]]
	for case: Array in cases:
		_hide_all(main)
		var closed: bool = await _press(main, case[0])
		check("☰ › %s abre su diálogo y cierra el menú" % case[0], case[1].call() and closed)
	_hide_all(main)
	DisplayServer.clipboard_set("no es un código")
	await _press(main, "Pegar código")
	check("☰ › Pegar código usa el portapapeles (aquí, uno que no vale: avisa)", actions.message.visible
		and actions.message.title == "Pegar código")
	_hide_all(main)
	var dark: bool = main.dark
	await _press(main, main.THEME_ITEM)
	check("☰ › Tema claro/oscuro cambia el tema", main.dark != dark)
	main.set_dark(dark)
	main.capa.menu_button.pressed.emit()
	await process_frame
	main.menu_items["Ejemplos ▸"].pressed.emit()
	await process_frame
	check("☰ › Ejemplos ▸ abre su lista", main.examples_menu.visible and main.examples_menu.item_count >= 1)
	_hide_all(main)
	main.capa.menus.close()


func _check_random(main: Control) -> void:
	var editor = main.editor
	main._open_tool_menu("azar", main.capa.bar.buttons["azar"])
	await process_frame
	var menu: Control = main.capa.menus.menus["azar"]
	check("Azar se abre junto a su botón, dentro de la ventana", main.capa.menus.is_open("azar")
		and Rect2(Vector2.ZERO, Vector2(screen.size)).encloses(main.capa.menus.card.get_global_rect()),
		str(main.capa.menus.card.get_global_rect()))
	check("Azar tiene atrevimiento, exageración, describir y repetir (de zone_picker.gd)",
		main.zone_picker.boldness_slider.is_visible_in_tree() and main.zone_picker.exaggerate_slider.is_visible_in_tree()
		and main.zone_picker.describe_edit.is_visible_in_tree() and main.zone_picker.repeat_button.is_visible_in_tree())
	var chip: Button = menu.find_child("FijarPiernas", true, false)
	check("Azar › Fijar tiene un chip por parte", chip != null)
	if chip != null:
		chip.button_pressed = true
		check("Fijar Piernas fija Piernas y Pies", main.zone_picker.locks["Piernas"].button_pressed
			and main.zone_picker.locks["Pies"].button_pressed)
		var legs := _zone_values(main, ["Piernas", "Pies"])
		var before: Dictionary = editor.values.duplicate()
		var roll: Button = menu.find_child("NuevaTirada", true, false)
		check("Azar tiene «Nueva tirada»", roll != null)
		if roll != null:
			roll.pressed.emit()
		check("Nueva tirada cambia el cuerpo y no lo fijado", editor.values != before
			and _zone_values(main, ["Piernas", "Pies"]) == legs)
		chip.button_pressed = false
		editor.undo()
	main.capa.menus.close()


func _zone_values(main: Control, zones: Array) -> Dictionary:
	var found := {}
	for row: Dictionary in main.editor.rows:
		if row["zona"] in zones:
			for key: String in main.editor._keys(row):
				found[key] = main.editor.values[key]
	return found


func _check_symmetry(main: Control) -> void:
	var panel = main.slider_panel
	var editor = main.editor
	main._open_tool_menu("sim", main.capa.bar.buttons["sim"])
	await process_frame
	check("Simetría tiene «Simetría» y «Mantener la diferencia» (de slider_panel.gd)",
		panel.symmetry_box.is_visible_in_tree() and panel.relative_box.is_visible_in_tree())
	panel.symmetry_box.button_pressed = false
	var row := _side_row(editor)
	check("hay un deslizador de dos lados para probar", not row.is_empty())
	if not row.is_empty():
		editor.set_value(row["id"] + "_l", 0.9)
		editor.set_value(row["id"] + "_r", 0.1)
		panel.symmetry_box.button_pressed = true
		check("activar con los lados distintos avisa en el menú (sin diálogo)", main.symmetry_notice.visible
			and not panel.symmetry_dialog.visible and editor.symmetry, main.symmetry_notice.text)
		var equal: Button = main.capa.menus.menus["sim"].find_child("IgualarIzq", true, false)
		equal.pressed.emit()
		check("«Igualar a izq.» copia el lado izquierdo en el otro", is_equal_approx(editor.values[row["id"] + "_r"], 0.9)
			and editor.differing_sides().is_empty() and not main.symmetry_notice.visible)
	main.capa.menus.close()


func _side_row(editor) -> Dictionary:
	for row: Dictionary in editor.rows:
		if editor._keys(row).size() == 2:
			return row
	return {}


func _check_view(main: Control) -> void:
	main._open_tool_menu("ver", main.capa.bar.buttons["ver"])
	await process_frame
	var actions = main.body_actions
	check("Ver tiene Prenda base y Límites de giro (de body_actions.gd)", actions.garment_check.is_visible_in_tree()
		and actions.limits_check.is_visible_in_tree())
	var grid: CheckBox = main.view_checks["Rejilla en el suelo"]
	var was: bool = main.grid
	grid.button_pressed = not was
	check("Ver › Rejilla en el suelo la cambia", main.grid != was)
	main.set_grid(was)
	check("y la casilla sigue al ajuste", grid.button_pressed == was)
	var touch: CheckBox = main.view_checks["Elegir parte tocando el cuerpo"]
	var touch_was: bool = main.body_view.touch_zones
	touch.button_pressed = not touch_was
	check("Ver › Elegir parte tocando el cuerpo la cambia", main.body_view.touch_zones != touch_was)
	main.set_touch_zones(touch_was)
	main.view_checks["Mostrar las zonas"].button_pressed = true
	check("Ver › Mostrar las zonas tiñe el cuerpo", main.body_view.species.mesh.material_overlay != null)
	main.view_checks["Mostrar las zonas"].button_pressed = false
	check("y apagarla lo deja sin tinte", main.body_view.species.mesh.material_overlay == null)
	var light: Button = main.capa.menus.menus["ver"].find_child("Luz de vista previa…", true, false)
	light.pressed.emit()
	check("Ver › Luz de vista previa… abre Ajustes en su página", main.settings.visible
		and main.settings.tabs.get_tab_title(main.settings.tabs.current_tab) == "Luz")
	main.settings.hide()
	await process_frame


func _key(code: Key, alt := false, ctrl := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	event.alt_pressed = alt
	event.ctrl_pressed = ctrl
	screen.push_input(event)
	await process_frame
	var up := event.duplicate()
	up.pressed = false
	screen.push_input(up)
	await process_frame


func _check_keys(main: Control) -> void:
	await _key(KEY_3, true)
	check("Alt+3 elige Pelo", main.tool == "pelo")
	await _key(KEY_1, true)
	await _key(KEY_R, true)
	check("Alt+R abre Azar", main.capa.menus.is_open("azar") and main.tool == "cuerpo")
	main.capa.menus.close()
	await _key(KEY_TAB)
	check("Tab pliega el panel", main.capa.panel.folded)
	await _key(KEY_TAB)
	check("y lo despliega", not main.capa.panel.folded)
	_hide_all(main)
	await _key(KEY_S, false, true)
	check("Ctrl+S, sin archivo, pregunta dónde guardar", main.body_actions.save_dialog.visible)
	_hide_all(main)


## IB.6: la pastilla de abajo y el botón de medidas.
func _check_pill(main: Control) -> void:
	var capa = main.capa
	main.select_tool("cuerpo")
	await process_frame
	main.view_button.pressed.emit()
	var items: Array[String] = []
	for i in main.view_menu.item_count:
		items.append(main.view_menu.get_item_text(i))
	check("Vista ▾: vistas, Cara, Espejo y Girar", items == ["Frente", "¾", "Perfil", "Espalda", "Cara", "", "Espejo", "Girar"],
		str(items))
	main._on_view_chosen(main.VIEW_MIRROR)
	check("Vista ▾ › Espejo lo enciende y se ve en el botón", main.view_bar.mirror_button.button_pressed
		and main.view_button.text.contains("espejo"), main.view_button.text)
	main._on_view_chosen(main.VIEW_MIRROR)
	main._on_view_chosen(2)
	check("Vista ▾ › Perfil: el botón dice «Vista: Perfil ▾»", main.view_button.text == "Vista: Perfil ▾", main.view_button.text)
	main.view_menu.hide()
	main.select_tool("taller")
	main.view_button.pressed.emit()
	check("en el Taller, Vista ▾ solo Frente, ¾ y Perfil", main.view_menu.item_count == 3)
	main.view_menu.hide()
	main.select_tool("cuerpo")
	await process_frame
	var bones: Control = main.body_actions.bones_button
	check("el ▶ queda dentro de la pastilla", capa.view_pill.get_global_rect().encloses(bones.get_global_rect()),
		"%s en %s" % [bones.get_global_rect(), capa.view_pill.get_global_rect()])
	check("a 1280 px, medidas con su texto y sin tocar la pastilla", capa.info_button.text != ""
		and not capa.info_button.get_global_rect().grow(capa.INFO_GAP / 2.0).intersects(capa.view_pill.get_global_rect()))
	screen.size = Vector2i(1000, 700)
	for i in 3:
		await process_frame
	check("a 1000 px, medidas en icono y sin tocar la pastilla", capa.info_button.text == "" and capa.info_button.icon != null
		and not capa.info_button.get_global_rect().intersects(capa.view_pill.get_global_rect()),
		"%s / %s" % [capa.info_button.get_global_rect(), capa.view_pill.get_global_rect()])
	screen.size = Vector2i(1280, 720)
	for i in 3:
		await process_frame
	check("al volver a 1280 px, otra vez con texto", capa.info_button.text != "")
