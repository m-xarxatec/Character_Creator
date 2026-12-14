extends Control
# IB.2 (ruta/pasos/IB.2_barra_y_panel.md): panel derecho de la interfaz B (diseno/maqueta_v3.md §2 y §3.1).
# Tokens.PANEL_HERRAMIENTA px, a Tokens.BORDE_VENTANA del borde y Tokens.PANEL_ARRIBA de arriba; alto según contenido
# (como mucho la vista − Tokens.RESERVA_VERTICAL). Cabecera: título, ↺ «Restablecer esta parte», 🔍 «Buscar en todo»
# y — «Plegar». Chips de partes. Secciones plegables (seccion_plegable.gd) que empiezan SIEMPRE cerradas al cambiar de
# herramienta, de parte o al desplegar (§1.3); solo los resultados de «Buscar» se abren solos. Plegado: una pastilla
# «Herramienta · Parte ▾». Ocupa toda la capa con mouse_filter IGNORE: no roba el arrastre de la vista.
# Lo de dentro de cada sección es un Control del almacén (store) con su clave (Tools.key), que dan los paneles.
# Uso: panel.setup(contenidos, almacen); panel.show_tool("cuerpo"); panel.show_part("Piernas")

signal reset_requested(tool_id: String, part: String)
signal tool_shown(tool_id: String)  # al ir a otra herramienta desde «Buscar»
signal part_shown(tool_id: String, part: String)  # IB.3: Ver › Mostrar las zonas

const Tools := preload("herramientas.gd")
const Seccion := preload("seccion_plegable.gd")
const ThemeBuilder := preload("tema/theme_builder.gd")
const Tokens := preload("tema/tokens.gd")
const ACCENTS := {"á": "a", "é": "e", "í": "i", "ó": "o", "ú": "u", "ü": "u"}
const MAX_RESULTS := 30

var contents := {}  # clave de sección → Control
var store: Node
var tool_id := ""
var part := ""
var folded := false
var card: PanelContainer
var title_label: Label
var reset_button: Button
var search_button: Button
var fold_button: Button
var chips: HFlowContainer
var search: LineEdit
var scroll: ScrollContainer
var list: VBoxContainer
var pill: Button  # el panel plegado
var sections: Array = []  # Seccion de la parte que se ve


func setup(section_contents: Dictionary, content_store: Node) -> void:
	contents = section_contents
	store = content_store
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card = PanelContainer.new()
	card.name = "PanelHerramienta"
	card.theme_type_variation = "PanelHerramienta"
	add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	card.add_child(column)
	column.add_child(_header())
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, Tokens.ESPACIO[2])
	margin.add_theme_constant_override("margin_top", Tokens.ESPACIO[0])
	margin.add_theme_constant_override("margin_bottom", Tokens.ESPACIO[2])
	scroll.add_child(margin)
	list = VBoxContainer.new()
	list.add_theme_constant_override("separation", 0)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_child(list)
	pill = Button.new()
	pill.name = "PanelPlegado"
	pill.theme_type_variation = "BotonFlotante"
	pill.tooltip_text = "Desplegar el panel (Tab)"
	pill.pressed.connect(func() -> void: set_folded(false))
	pill.hide()
	add_child(pill)
	resized.connect(layout)
	list.resized.connect(layout.call_deferred)


func _header() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", Tokens.ESPACIO[1])
	var margin := MarginContainer.new()
	for side: String in ["left", "right", "top"]:
		margin.add_theme_constant_override("margin_" + side, Tokens.ESPACIO[2])
	margin.add_theme_constant_override("margin_bottom", Tokens.ESPACIO[1])
	margin.add_child(box)
	var top := HBoxContainer.new()
	title_label = Label.new()
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.theme_type_variation = "TituloPanel"
	title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top.add_child(title_label)
	reset_button = _small_button("restablecer", "Restablecer esta parte")
	reset_button.pressed.connect(func() -> void: reset_requested.emit(tool_id, part))
	top.add_child(reset_button)
	search_button = _small_button("buscar", "Buscar en todo")
	search_button.toggle_mode = true
	search_button.toggled.connect(_on_search_toggled)
	top.add_child(search_button)
	fold_button = _small_button("menos", "Plegar el panel (Tab)")
	fold_button.pressed.connect(func() -> void: set_folded(true))
	top.add_child(fold_button)
	box.add_child(top)
	search = LineEdit.new()
	search.placeholder_text = "Buscar un ajuste en todo…"
	search.clear_button_enabled = true
	search.hide()
	search.text_changed.connect(func(_text: String) -> void: _show_results())
	box.add_child(search)
	chips = HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", Tokens.ESPACIO[0])
	chips.add_theme_constant_override("v_separation", Tokens.ESPACIO[0])
	box.add_child(chips)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 0)
	outer.add_child(margin)
	var line := HSeparator.new()
	outer.add_child(line)
	return outer


func _small_button(icon_name: String, help: String) -> Button:
	var button := Button.new()
	button.icon = ThemeBuilder.icon(icon_name)
	button.expand_icon = true
	button.custom_minimum_size = Vector2(28, 28)
	button.theme_type_variation = "BotonFantasma"
	button.tooltip_text = help
	button.focus_mode = Control.FOCUS_NONE
	return button


## Enseña una herramienta (sus chips y su primera parte, o `first_part`), con las secciones cerradas.
func show_tool(id: String, first_part := "") -> void:
	var tool := Tools.by_id(id)
	if tool.is_empty() or tool["tipo"] != "panel":
		return
	tool_id = id
	title_label.text = tool["nombre"]
	var names: Array = Tools.parts(id)
	_fill_chips(names)
	show_part(first_part if first_part in names else (names[0] if not names.is_empty() else ""))


## Enseña una parte de la herramienta: sus secciones, todas cerradas (§1.3).
func show_part(part_name: String) -> void:
	part = part_name
	if search_button.button_pressed:
		search_button.button_pressed = false
	for chip: Button in chips.get_children():
		chip.set_pressed_no_signal(chip.text == part)
	_clear_sections()
	for id: String in Tools.sections(tool_id, part):
		var key := Tools.key(tool_id, part, id)
		if not contents.has(key):
			continue
		var section := Seccion.new()
		list.add_child(section)
		section.setup(key, Tools.title(id), contents[key], store)
		section.toggled.connect(func(open: bool) -> void:
			if open:
				_close_others(section)
			layout.call_deferred())
		sections.append(section)
		if key in Tools.FIXED:
			section.make_fixed()
	_name_pill()
	layout.call_deferred()
	part_shown.emit(tool_id, part)


## IB.7: acordeón: al abrir una sección se cierran las demás (no las fijas), y la lista no crece tanto.
func _close_others(opened: Node) -> void:
	for other: Node in sections:
		if other != opened and not other.fixed:
			other.set_open(false)


## Sección de la parte que se ve, por su id (o null).
func section(id: String) -> Node:
	var key := Tools.key(tool_id, part, id)
	for sec: Node in sections:
		if sec.key == key:
			return sec
	return null


## Claves de las secciones abiertas ahora (para las pruebas y para nada más).
func open_keys() -> Array[String]:
	var keys: Array[String] = []
	for sec: Node in sections:
		if sec.is_open:
			keys.append(sec.key)
	return keys


func set_folded(on: bool) -> void:
	folded = on
	if not on:
		show_part(part)  # al desplegar, todo cerrado
	card.visible = not on
	pill.visible = on
	_name_pill()
	layout()


## Va a una sección por su clave y la abre (desde «Buscar»: la única que se abre sola).
func go_to(key: String) -> void:
	var bits := key.split("/")
	if bits.size() != 3:
		return
	if bits[0] != tool_id:
		show_tool(bits[0], bits[1])
		tool_shown.emit(bits[0])
	else:
		show_part(bits[1])
	if folded:
		set_folded(false)
	var sec := section(bits[2])
	if sec != null:
		sec.set_open(true)


## Resultados de «Buscar»: [clave, texto que se ve, nombre del control], sin mayúsculas ni tildes.
func find(text: String) -> Array:
	var query := _plain(text.strip_edges())
	var found := []
	if query.length() < 2:
		return found
	for key: String in Tools.all_keys():
		if not contents.has(key):
			continue
		for name: String in _texts(contents[key]):
			if _plain(name).contains(query):
				var bits := key.split("/")
				found.append([key, "%s › %s › %s › %s" % [Tools.by_id(bits[0])["nombre"], bits[1], Tools.title(bits[2]), name], name])
				break
		if found.size() >= MAX_RESULTS:
			break
	return found


func _texts(node: Node) -> Array[String]:
	var texts: Array[String] = []
	if node is Label and node.text.strip_edges() != "":
		texts.append(node.text.strip_edges())
	elif node is Button and not node is OptionButton and node.text.strip_edges() != "":
		texts.append(node.text.strip_edges())
	if node is Control and node.tooltip_text != "" and node.get_script() != null and node.has_method("short_name"):
		texts.append(node.tooltip_text.get_slice(" · ", 0))  # el nombre largo de una fila de deslizador
	for child: Node in node.get_children():
		texts.append_array(_texts(child))
	return texts


func _plain(text: String) -> String:
	var plain := text.to_lower()
	for accent: String in ACCENTS:
		plain = plain.replace(accent, ACCENTS[accent])
	return plain


func _on_search_toggled(on: bool) -> void:
	search.visible = on
	chips.visible = not on
	if on:
		search.grab_focus()
		_show_results()
	else:
		search.text = ""
		show_part(part)


func _show_results() -> void:
	_clear_sections()
	for result: Array in find(search.text):
		var button := Button.new()
		button.text = result[1]
		button.theme_type_variation = "BotonFantasma"
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		button.pressed.connect(go_to.bind(result[0]))
		list.add_child(button)
	layout.call_deferred()


func _fill_chips(names: Array) -> void:
	for chip: Node in chips.get_children():
		chip.queue_free()
		chips.remove_child(chip)
	for name: String in names:
		var chip := Button.new()
		chip.text = name
		chip.toggle_mode = true
		chip.theme_type_variation = "Chip"
		chip.custom_minimum_size.y = Tokens.CHIP_ALTO
		chip.focus_mode = Control.FOCUS_NONE
		chip.pressed.connect(show_part.bind(name))
		chips.add_child(chip)
	chips.visible = names.size() > 1


func _clear_sections() -> void:
	for sec: Node in sections:
		sec.release()
	sections.clear()
	for child: Node in list.get_children():
		list.remove_child(child)
		child.queue_free()


func _name_pill() -> void:
	var tool := Tools.by_id(tool_id)
	pill.text = "%s · %s ▾" % [tool.get("nombre", ""), part]


## Coloca la tarjeta y la pastilla arriba a la derecha; el alto, según contenido.
func layout() -> void:
	if card == null:
		return
	var view := size
	var width := float(Tokens.PANEL_HERRAMIENTA)
	var max_height := maxf(0.0, view.y - Tokens.RESERVA_VERTICAL)
	var wanted := card.get_combined_minimum_size().y + list.get_combined_minimum_size().y
	card.size = Vector2(width, minf(wanted, max_height))
	card.position = Vector2(view.x - Tokens.BORDE_VENTANA - width, Tokens.PANEL_ARRIBA)
	pill.size = pill.get_combined_minimum_size()
	pill.position = Vector2(view.x - Tokens.BORDE_VENTANA - pill.size.x, Tokens.PANEL_ARRIBA)
