extends Control
# IB.2 (ruta/pasos/IB.2_barra_y_panel.md): barra de herramientas de la izquierda (diseno/maqueta_v3.md §2 y §3.1), con
# las de herramientas.gd para esta plataforma. Tokens.BARRA_ANCHO px, botones de Tokens.BARRA_BOTON, a
# Tokens.BORDE_VENTANA del borde y centrada en vertical; alto máximo = vista − Tokens.RESERVA_VERTICAL. Si no caben, se
# desplaza (rueda, dedo o ▴/▾ de Tokens.BARRA_PASO px); la barra de desplazamiento no se ve. Separador entre grupos.
# La etiqueta de cada botón es propia (la ayuda de Godot la recortaría el desplazamiento): nombre, ayuda y atajo, con
# ratón, con Tab y con pulsación larga; nunca se sale de la ventana. Ocupa toda la capa con mouse_filter IGNORE.
# Uso: bar.setup(Platform.current()); bar.tool_chosen.connect(…); bar.menu_chosen.connect(…); bar.set_active("cuerpo")

signal tool_chosen(id: String)  # una herramienta de panel
signal menu_chosen(id: String, button: Button)  # una de menú (Azar, Simetría, Ver): no cambia la activa

const Tools := preload("herramientas.gd")
const ThemeBuilder := preload("tema/theme_builder.gd")
const Tokens := preload("tema/tokens.gd")
const LONG_PRESS := 0.5  # s para que la pulsación larga enseñe la etiqueta
const TIP_GAP := 10.0

var card: PanelContainer
var scroll: ScrollContainer
var column: VBoxContainer
var up_button: Button
var down_button: Button
var buttons := {}  # id → Button
var active := ""
var tip: PanelContainer  # la etiqueta
var tip_name: Label
var tip_help: Label
var tip_key: Label
var _press_timer: SceneTreeTimer


func setup(platform: String, tools := Tools.TOOLS) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card = PanelContainer.new()
	card.name = "BarraHerramientas"
	card.theme_type_variation = "Flotante"
	add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	card.add_child(box)
	up_button = _arrow("arriba", "Ver herramientas de arriba", -Tokens.BARRA_PASO)
	box.add_child(up_button)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.get_v_scroll_bar().value_changed.connect(func(_value: float) -> void: _name_arrows())  # rueda, dedo o ▴/▾
	box.add_child(scroll)
	var margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, (Tokens.BARRA_ANCHO - Tokens.BARRA_BOTON) / 2)
	scroll.add_child(margin)
	column = VBoxContainer.new()
	column.add_theme_constant_override("separation", Tokens.ESPACIO[0])
	margin.add_child(column)
	down_button = _arrow("abajo", "Ver más herramientas", Tokens.BARRA_PASO)
	box.add_child(down_button)
	var group := ""
	for tool: Dictionary in tools:
		if not platform in tool["plataformas"]:
			continue
		if group != "" and tool["grupo"] != group:
			column.add_child(_separator())
		group = tool["grupo"]
		column.add_child(_tool_button(tool))
	_add_tip()
	resized.connect(layout)
	layout.call_deferred()


## Marca la herramienta activa (acento_suave + acento_texto); las de menú no cambian la activa.
func set_active(id: String) -> void:
	active = id
	for key: String in buttons:
		buttons[key].set_pressed_no_signal(key == id)


func _tool_button(tool: Dictionary) -> Button:
	var button := Button.new()
	button.name = tool["id"]
	button.icon = ThemeBuilder.icon(tool["icono"])
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.custom_minimum_size = Vector2(Tokens.BARRA_BOTON, Tokens.BARRA_BOTON)
	button.theme_type_variation = "BotonBarra"
	button.toggle_mode = tool["tipo"] == "panel"
	button.set_meta("tool", tool)
	button.pressed.connect(func() -> void:
		if tool["tipo"] == "panel":
			set_active(tool["id"])
			tool_chosen.emit(tool["id"])
		else:
			button.set_pressed_no_signal(false)
			menu_chosen.emit(tool["id"], button))
	button.mouse_entered.connect(show_tip.bind(button))
	button.mouse_exited.connect(hide_tip)
	button.focus_entered.connect(func() -> void:
		show_tip(button)
		scroll.ensure_control_visible(button))
	button.focus_exited.connect(hide_tip)
	button.gui_input.connect(_on_button_input.bind(button))
	buttons[tool["id"]] = button
	return button


func _separator() -> Control:
	var line := HSeparator.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, Tokens.ESPACIO[0] if side in ["top", "bottom"] else 6)
	margin.add_child(line)
	return margin


func _arrow(icon_name: String, help: String, step: int) -> Button:
	var button := Button.new()
	button.icon = ThemeBuilder.icon(icon_name)
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.custom_minimum_size = Vector2(0, Tokens.BARRA_FLECHA)
	button.theme_type_variation = "BotonFantasma"
	button.tooltip_text = help
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(func() -> void: scroll.scroll_vertical += step)
	button.hide()
	return button


## Tamaño y sitio: a la izquierda, centrada; alto máximo vista − RESERVA_VERTICAL.
func layout() -> void:
	if card == null:
		return
	var height := minf(_content_height(), _max_height())
	card.size = Vector2(Tokens.BARRA_ANCHO, height)
	card.position = Vector2(Tokens.BORDE_VENTANA, (size.y - height) / 2.0)
	_name_arrows()


func _content_height() -> float:
	return column.get_combined_minimum_size().y + (Tokens.BARRA_ANCHO - Tokens.BARRA_BOTON)


func _max_height() -> float:
	return maxf(Tokens.BARRA_BOTON * 2.0, size.y - Tokens.RESERVA_VERTICAL)


## ▴ si hay algo arriba; ▾ si hay algo abajo (solo cuando no cabe todo). Si no cabe, las dos guardan su sitio
## aunque no hagan falta: si ▴ apareciera al bajar, le quitaría alto a los botones y el último quedaría a medias.
func _name_arrows() -> void:
	var overflow := _content_height() > _max_height() + 0.5
	var shown := _max_height() - (2 * Tokens.BARRA_FLECHA if overflow else 0)
	up_button.visible = overflow
	down_button.visible = overflow
	_arrow_on(up_button, overflow and scroll.scroll_vertical > 0)
	_arrow_on(down_button, overflow and scroll.scroll_vertical + shown < _content_height() - 1.0)


## La flecha se ve y se pulsa solo si sirve; si no, queda transparente ocupando su sitio.
func _arrow_on(button: Button, on: bool) -> void:
	button.disabled = not on
	button.modulate.a = 1.0 if on else 0.0
	button.mouse_filter = Control.MOUSE_FILTER_STOP if on else Control.MOUSE_FILTER_IGNORE


## La flecha está a la vista y se puede pulsar.
func arrow_shown(button: Button) -> bool:
	return button.visible and not button.disabled


func _add_tip() -> void:
	tip = PanelContainer.new()
	tip.name = "EtiquetaBarra"
	tip.theme_type_variation = "Etiqueta"
	tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tip.z_index = 10
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", Tokens.ESPACIO[2])
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tip.add_child(row)
	var texts := VBoxContainer.new()
	texts.add_theme_constant_override("separation", 0)
	row.add_child(texts)
	tip_name = Label.new()
	tip_name.theme_type_variation = "EtiquetaNombre"
	texts.add_child(tip_name)
	tip_help = Label.new()
	tip_help.theme_type_variation = "EtiquetaAyuda"
	texts.add_child(tip_help)
	tip_key = Label.new()
	tip_key.theme_type_variation = "EtiquetaAtajo"
	tip_key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(tip_key)
	tip.hide()
	add_child(tip)


## Enseña la etiqueta de un botón a su derecha, dentro de la ventana.
func show_tip(button: Button) -> void:
	var tool: Dictionary = button.get_meta("tool")
	tip_name.text = tool["nombre"]
	tip_help.text = tool["ayuda"]
	tip_key.text = tool["atajo"]
	tip.show()
	tip.size = tip.get_combined_minimum_size()
	var rect := button.get_global_rect()
	var origin := get_global_rect().position
	var x := card.position.x + card.size.x + TIP_GAP
	var y := rect.get_center().y - origin.y - tip.size.y / 2.0
	x = clampf(x, 0.0, maxf(0.0, size.x - tip.size.x))
	y = clampf(y, 0.0, maxf(0.0, size.y - tip.size.y))
	tip.position = Vector2(x, y)


func hide_tip() -> void:
	tip.hide()


## Pulsación larga (Android): enseña la etiqueta.
func _on_button_input(event: InputEvent, button: Button) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_press_timer = get_tree().create_timer(LONG_PRESS)
			_press_timer.timeout.connect(func() -> void:
				if _press_timer != null:
					show_tip(button))
		else:
			_press_timer = null
			hide_tip.call_deferred()
