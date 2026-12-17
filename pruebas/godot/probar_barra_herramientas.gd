extends SceneTree
# IB.2 (ruta/pasos/IB.2_barra_y_panel.md): registro de herramientas (godot/app/herramientas.gd) y barra de la izquierda
# (barra_herramientas.gd). Sin ventana: la barra va en un SubViewport del tamaño de cada ventana.
# - Cada entrada: nombre ≤ 16, ayuda, icono que carga, tipo panel (con partes y títulos) o menú; atajos únicos y en
#   «Comandos»; en Android no salen las de solo PC.
# - A 1440 × 900 no hay flechas; a 1280 × 720 sale ▾ y, al desplazar, ▴; con 6 entradas falsas más no pasa del alto
#   máximo (vista − 144); la etiqueta de cada botón queda dentro de la ventana.
# - IB.9: a 1280 × 720, bajando con ▾ hasta el final, ▾ se apaga y el último botón se ve entero.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_barra_herramientas.gd 2>&1 | grep -E 'FALLO|RESULTADO|ERROR')
# Que detecta el fallo: en barra_herramientas.gd layout, sin el minf del alto máximo → «alto máximo»; con
# up_button.visible = overflow and scroll_vertical > 0 (▴ sin sitio guardado) → «cada ▾ baja un paso».

const Tools := preload("res://../../godot/app/herramientas.gd")
const Bar := preload("res://../../godot/app/barra_herramientas.gd")
const ThemeBuilder := preload("res://../../godot/app/tema/theme_builder.gd")
const Tokens := preload("res://../../godot/app/tema/tokens.gd")
const CommandsDialog := preload("res://../../godot/app/commands_dialog.gd")

var failures := 0


func _initialize() -> void:
	_check_registry()
	await _check_bar(Vector2i(1440, 900), Tools.TOOLS, false)
	await _check_bar(Vector2i(1280, 720), Tools.TOOLS, true)
	var many: Array = Tools.TOOLS.duplicate()
	for i in 6:
		var fake: Dictionary = Tools.TOOLS[0].duplicate()
		fake["id"] = "falsa%d" % i
		many.append(fake)
	await _check_bar(Vector2i(1280, 720), many, true)
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(name: String, ok: bool) -> void:
	if not ok:
		failures += 1
		print("FALLO: ", name)


func _check_registry() -> void:
	var keys := {}
	var commands := ""
	for command: Array in CommandsDialog.COMMANDS:
		commands += command[0] + " "
	for tool: Dictionary in Tools.TOOLS:
		var id: String = tool["id"]
		check(id + ": nombre ≤ 16", tool["nombre"] != "" and tool["nombre"].length() <= Tokens.NOMBRE_MAX_BARRA)
		check(id + ": ayuda", tool["ayuda"] != "")
		check(id + ": icono que carga", ThemeBuilder.icon(tool["icono"]) != null)
		check(id + ": tipo", tool["tipo"] in ["panel", "menu"])
		check(id + ": grupo", tool["grupo"] in ["personaje", "crear", "vista"])
		if tool["tipo"] == "panel":
			check(id + ": tiene partes", not tool["partes"].is_empty())
			for part: Array in tool["partes"]:
				check(id + "/" + part[0] + ": nombre ≤ 12", part[0].length() <= Tokens.NOMBRE_MAX)
				for section: String in part[1]:
					check(id + ": título de " + section, Tools.TITLES.has(section))
		else:
			check(id + ": un menú no tiene partes", tool["partes"].is_empty())
		check(id + ": atajo único", not keys.has(tool["atajo"]))
		keys[tool["atajo"]] = true
		var letter: String = tool["atajo"].trim_prefix("Alt+")
		check(id + ": su atajo está en Comandos", letter in commands)
	var android := Tools.for_platform("android").map(func(tool: Dictionary) -> String: return tool["id"])
	check("en Android no sale el Taller", not "taller" in android and "cuerpo" in android)


func _check_bar(view: Vector2i, tools: Array, overflow: bool) -> void:
	var name := "%d×%d con %d" % [view.x, view.y, tools.size()]
	var sub := SubViewport.new()
	sub.size = view
	root.add_child(sub)
	var holder := Control.new()
	holder.size = Vector2(view)
	holder.theme = ThemeBuilder.build(true)
	sub.add_child(holder)
	var bar: Control = Bar.new()
	holder.add_child(bar)
	bar.setup("pc", tools)
	for i in 3:
		await process_frame
	var card: Control = bar.card
	check(name + ": alto máximo (%.0f)" % card.size.y, card.size.y <= view.y - Tokens.RESERVA_VERTICAL + 0.5)
	check(name + ": ancho %d" % card.size.x, is_equal_approx(card.size.x, Tokens.BARRA_ANCHO))
	check(name + ": a 16 px del borde y centrada", is_equal_approx(card.position.x, Tokens.BORDE_VENTANA)
		and absf(card.position.y + card.size.y / 2.0 - view.y / 2.0) < 1.0)
	var vbar: ScrollBar = bar.scroll.get_v_scroll_bar()
	check(name + ": ▾ " + ("sale" if overflow else "no sale") + " (máx %.0f, página %.0f, alto %.0f, columna %.0f)" % [vbar.max_value,
		vbar.page, card.size.y, bar.column.get_combined_minimum_size().y], bar.arrow_shown(bar.down_button) == overflow)
	check(name + ": sin ▴ al empezar", not bar.arrow_shown(bar.up_button))
	if overflow:
		bar.down_button.pressed.emit()
		for i in 2:
			await process_frame
		check(name + ": al desplazar sale ▴", bar.arrow_shown(bar.up_button) and bar.scroll.scroll_vertical > 0)
		bar.scroll.scroll_vertical = 0  # desde arriba
		for j in 2:
			await process_frame
		var short_steps := 0  # pulsaciones de ▾ que ni bajan un paso entero ni llegan al final
		for i in 20:  # ▾ hasta el final
			if not bar.arrow_shown(bar.down_button):
				break
			var from: int = bar.scroll.scroll_vertical
			bar.down_button.pressed.emit()
			for j in 2:
				await process_frame
			if bar.scroll.scroll_vertical - from < Tokens.BARRA_PASO and bar.arrow_shown(bar.down_button):
				short_steps += 1
		check(name + ": cada ▾ baja un paso o llega al final (cortas: %d)" % short_steps, short_steps == 0)
		var last: Control = bar.column.get_child(bar.column.get_child_count() - 1)
		var seen: Rect2 = bar.scroll.get_global_rect()
		check(name + ": al final, sin ▾ y el último botón entero (%s en %s)" % [last.get_global_rect(), seen],
			not bar.arrow_shown(bar.down_button) and seen.encloses(last.get_global_rect().grow(-0.5)))
	var window := Rect2(Vector2.ZERO, Vector2(view))
	for id: String in bar.buttons:
		bar.show_tip(bar.buttons[id])
		check(name + ": la etiqueta de %s, dentro" % id, window.encloses(Rect2(bar.tip.position, bar.tip.size)))
	bar.hide_tip()
	var chosen := []
	bar.tool_chosen.connect(func(id: String) -> void: chosen.append(id))
	bar.menu_chosen.connect(func(id: String, _button: Button) -> void: chosen.append("menú " + id))
	bar.buttons["cara"].pressed.emit()
	bar.buttons["ver"].pressed.emit()
	check(name + ": herramienta y menú", chosen == ["cara", "menú ver"] and bar.active == "cara"
		and bar.buttons["cara"].button_pressed and not bar.buttons["ver"].button_pressed)
	sub.free()
