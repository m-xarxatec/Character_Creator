extends SceneTree
# IB.1 (ruta/pasos/IB.1_rueda_color.md): casilla y rueda de color propias (godot/app/casilla_color.gd y rueda_color.gd).
# Sin ventana: la casilla va en un SubViewport de 1280 × 720 (la rueda se abre en la ventana de su casilla).
# - Color → HSV → color, error < 1/255; el disco: rojo arriba, verde a 120° (sentido horario), centro blanco.
# - Esc, ✕, «Listo» y clic fuera cierran y emiten popup_closed; «Volver al anterior» devuelve el color.
# - La casilla toma el color y emite color_changed; una sola rueda abierta a la vez.
# - Con el cursor en el código hex, elegir en el disco y pulsar «Listo» o el brillo deja el color nuevo; escribir un
#   código y salir sí lo aplica.
# - Con la casilla en cada esquina y en el centro, la rueda queda dentro de la ventana y no tapa la casilla.
# - El círculo de la casilla mide ≥ 18 px (tema claro y oscuro); no queda ningún ColorPickerButton en godot/app.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_rueda_color.gd 2>&1 | grep -E 'FALLO|RESULTADO|ERROR')
# Que detecta el fallo: Tokens.MARGEN_CASILLA_COLOR = 16 (el margen viejo) → «círculo ≥ 18 px»; sin hex_typed en
# rueda_color.gd → «disco y Listo».

const CasillaColor := preload("res://../../godot/app/casilla_color.gd")
const RuedaColor := preload("res://../../godot/app/rueda_color.gd")
const ThemeBuilder := preload("res://../../godot/app/tema/theme_builder.gd")
const VIEW := Vector2i(1280, 720)
const MIN_SWATCH := 18.0

var failures := 0
var holder: Control
var sub: SubViewport


func _initialize() -> void:
	sub = SubViewport.new()
	sub.size = VIEW
	sub.gui_disable_input = false
	root.add_child(sub)
	holder = Control.new()
	holder.size = Vector2(VIEW)
	holder.theme = ThemeBuilder.build(true)
	sub.add_child(holder)
	_check_hsv()
	_check_disc()
	await _check_swatch_size()
	await _check_closing()
	await _check_color()
	await _check_hex_focus()
	await _check_placement()
	_check_no_picker_left()
	sub.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(name: String, ok: bool) -> void:
	if not ok:
		failures += 1
		print("FALLO: ", name)


func _check_hsv() -> void:
	var worst := 0.0
	for color: Color in [Color("F2C7AD"), Color("2E1F1A"), Color("7A4BD6"), Color.BLACK, Color.WHITE, Color("808080"),
			Color("FF0000"), Color("00FF7F"), Color("0A0B0C")]:
		var back := RuedaColor.from_hsv(RuedaColor.to_hsv(color))
		worst = maxf(worst, maxf(absf(back.r - color.r), maxf(absf(back.g - color.g), absf(back.b - color.b))))
	check("color → HSV → color con error < 1/255 (peor %f)" % worst, worst < 1.0 / 255.0)


func _check_disc() -> void:
	var radius := 95.0
	var top := RuedaColor.disc_hs(Vector2(0, -radius), radius)
	check("disco: arriba es rojo", RuedaColor.from_hsv(Vector3(top.x, top.y, 1)).is_equal_approx(Color.RED))
	var green := RuedaColor.disc_hs(RuedaColor.disc_point(1.0 / 3.0, 1.0, radius), radius)
	check("disco: 120° en sentido horario es verde", RuedaColor.from_hsv(Vector3(green.x, green.y, 1)).is_equal_approx(Color.GREEN))
	var right := RuedaColor.disc_hs(Vector2(radius, 0), radius)  # 90° a la derecha: entre amarillo y verde (90°)
	check("disco: el tono crece en sentido horario", is_equal_approx(right.x, 0.25))
	var center := RuedaColor.disc_hs(Vector2.ZERO, radius)
	check("disco: el centro es blanco", RuedaColor.from_hsv(Vector3(center.x, center.y, 1)).is_equal_approx(Color.WHITE))
	var outside := RuedaColor.disc_hs(Vector2(0, 3 * radius), radius)
	check("disco: fuera del borde, saturación 1", is_equal_approx(outside.y, 1.0))


func _new_casilla(at := Vector2(600, 300)) -> Button:
	var casilla: Button = CasillaColor.new()
	casilla.custom_minimum_size = Vector2(160, 0)  # lo que ponen algunos paneles no cambia su tamaño
	casilla.color = Color("F2C7AD")
	casilla.tooltip_text = "Piel"
	casilla.position = at
	holder.add_child(casilla)
	return casilla


func _check_swatch_size() -> void:
	for dark: bool in [true, false]:
		holder.theme = ThemeBuilder.build(dark)
		var casilla := _new_casilla()
		await process_frame
		check("círculo ≥ 18 px (%s): %.1f, tamaño %s" % ["oscuro" if dark else "claro", casilla.swatch_size(), casilla.size],
			casilla.swatch_size() >= MIN_SWATCH)
		casilla.free()
	holder.theme = ThemeBuilder.build(true)


func _check_closing() -> void:
	var casilla := _new_casilla()
	var closes := [0]
	casilla.popup_closed.connect(func() -> void: closes[0] += 1)
	await process_frame
	var ways := {
		"Esc": func(wheel: Node) -> void:
			var key := InputEventKey.new()
			key.keycode = KEY_ESCAPE
			key.physical_keycode = KEY_ESCAPE
			key.pressed = true
			sub.push_input(key),
		"✕": func(wheel: Node) -> void: wheel.close_button.pressed.emit(),
		"Listo": func(wheel: Node) -> void: wheel.done_button.pressed.emit(),
		"clic fuera": func(wheel: Node) -> void:
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = true
			wheel.catcher.gui_input.emit(click),
	}
	for way: String in ways:
		casilla.pressed.emit()
		await process_frame
		var wheel: Node = RuedaColor.current
		check("se abre al pulsar la casilla (" + way + ")", wheel != null and casilla.is_open)
		if wheel == null:
			continue
		var before: int = closes[0]
		ways[way].call(wheel)
		await process_frame
		check(way + " cierra la rueda", RuedaColor.current == null and not casilla.is_open and closes[0] == before + 1)
	casilla.free()


func _check_color() -> void:
	var casilla := _new_casilla()
	var other := _new_casilla(Vector2(100, 100))
	var seen: Array[Color] = []
	casilla.color_changed.connect(func(color: Color) -> void: seen.append(color))
	await process_frame
	casilla.pressed.emit()
	var wheel: Node = RuedaColor.current
	wheel.set_color(Color("7A4BD6"))
	check("la casilla toma el color", casilla.color.is_equal_approx(Color("7A4BD6")))
	check("la casilla emite color_changed", seen.size() == 1 and seen[0].is_equal_approx(Color("7A4BD6")))
	wheel.reset_button.pressed.emit()
	check("«Volver al anterior» devuelve el color", casilla.color.is_equal_approx(Color("F2C7AD")))
	other.pressed.emit()
	check("una sola rueda abierta a la vez", not casilla.is_open and other.is_open and RuedaColor.current != wheel)
	RuedaColor.close_open()
	check("close_open cierra la abierta", RuedaColor.current == null and not other.is_open)
	casilla.free()
	other.free()


## El fallo visto: el código hex tenía el cursor, no se actualizaba y al perderlo devolvía el color anterior.
func _check_hex_focus() -> void:
	var casilla := _new_casilla()
	await process_frame
	casilla.pressed.emit()
	await process_frame
	var wheel: Node = RuedaColor.current
	wheel.hex_edit.grab_focus()
	wheel._set_hsv(0.5, 1.0, 1.0)  # como un clic en el disco
	wheel.value_slider.grab_focus()  # pulsar el brillo quita el cursor del código
	check("disco y brillo: sigue el color nuevo", casilla.color.is_equal_approx(Color.CYAN))
	wheel.hex_edit.grab_focus()
	wheel._set_hsv(0.0, 1.0, 1.0)
	wheel.done_button.grab_focus()
	wheel.done_button.pressed.emit()
	await process_frame
	check("disco y Listo: la casilla se queda el color nuevo", casilla.color.is_equal_approx(Color.RED))
	casilla.pressed.emit()
	await process_frame
	wheel = RuedaColor.current
	wheel.hex_edit.grab_focus()
	wheel.hex_edit.text = "00FF00"  # como teclearlo: texto y text_changed
	wheel.hex_edit.text_changed.emit("00FF00")
	wheel.done_button.grab_focus()
	check("escribir un código y salir lo aplica", casilla.color.is_equal_approx(Color.GREEN))
	RuedaColor.close_open()
	casilla.free()


func _check_placement() -> void:
	var side := 32.0
	var view := Rect2(Vector2.ZERO, Vector2(VIEW))
	var spots := {"arriba izq.": Vector2.ZERO, "arriba der.": Vector2(VIEW.x - side, 0),
		"abajo izq.": Vector2(0, VIEW.y - side), "abajo der.": Vector2(VIEW) - Vector2(side, side),
		"centro": Vector2(VIEW) / 2.0}
	for spot: String in spots:
		var casilla := _new_casilla(spots[spot])
		await process_frame
		casilla.pressed.emit()
		await process_frame
		var wheel: Control = RuedaColor.current
		var box := Rect2(wheel.position, wheel.size)
		check("rueda dentro de 1280×720 (%s): %s" % [spot, box], view.encloses(box))
		check("la rueda no tapa la casilla (%s)" % spot, not box.intersects(casilla.get_global_rect()))
		RuedaColor.close_open()
		casilla.free()
		await process_frame


func _check_no_picker_left() -> void:
	var app := ProjectSettings.globalize_path("res://").path_join("../../godot/app").simplify_path()
	var left: Array[String] = []
	for path: String in _scripts(app):
		var text := FileAccess.get_file_as_string(path)
		if "ColorPickerButton.new" in text or "is ColorPickerButton" in text:
			left.append(path.get_file())
	check("ningún ColorPickerButton en godot/app: %s" % [left], left.is_empty())


func _scripts(folder: String) -> Array[String]:
	var found: Array[String] = []
	for file: String in DirAccess.get_files_at(folder):
		if file.ends_with(".gd"):
			found.append(folder.path_join(file))
	for dir: String in DirAccess.get_directories_at(folder):
		found.append_array(_scripts(folder.path_join(dir)))
	return found
