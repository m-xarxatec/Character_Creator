extends VBoxContainer
# Paso PO.3b (ruta/pasos/PO3_tatuajes.md): sección «Tatuajes» de Acabado (sencilla: se rediseñará). Lista de tatuajes
# puestos (Añadir, Quitar, elegir) y, del elegido, biblioteca, diseño, zona, barras, color, «A color» y «Espejo».
# Pintar la capa tarda (~0,1 s uno de 10 cm, ~1 s uno de 40 cm): las barras pintan al soltar (como «Largo» de M15) y
# el color al cerrar su selector; con teclado, a cada paso. Cada cambio es un paso de Deshacer (editor.watch).
# Bibliotecas del usuario: cada carpeta de user://tatuajes con sus PNG es una más (TattooLibrary.add_folders).
# D1c (ruta/pasos/D1c_tatuaje_con_clic.md): «Colocar con clic»: el siguiente clic en el cuerpo lleva ahí el tatuaje
# elegido (o uno nuevo si no hay), zona y sitio en un paso de Deshacer, y el modo se apaga (también con Esc, al elegir
# otro tatuaje o al ocultarse la sección).
# Uso: var panel := TattooPanel.new(); parent.add_child(panel); panel.setup(body_view, editor)

const CasillaColor := preload("casilla_color.gd")  # IB.1: casilla y rueda de color propias
const BodyMaterial := preload("../addons/creador/body_material.gd")
const TattooLibrary := preload("../addons/creador/tattoo_library.gd")
const TattooPaint := preload("../addons/creador/tattoo_paint.gd")  # D1c
const NO_ZONE := "Ahí no hay zona de tatuaje"  # D1c
const USER_DIR := "user://tatuajes"
## clave del tatuaje → [nombre, ayuda, paso]
const SLIDERS := {"x": ["Horizontal", "Mueve el tatuaje a los lados sobre la piel (hasta 20 cm)", 0.001],
	"y": ["Vertical", "Mueve el tatuaje arriba o abajo sobre la piel (hasta 20 cm)", 0.001],
	"giro": ["Giro", "Gira el dibujo (grados)", 1.0], "tamano": ["Tamaño", "Ancho del tatuaje: de 2 a 40 cm", 0.005],
	"opacidad": ["Opacidad", "Lo que tapa la piel: menos de 1 deja ver un poco su tono", 0.01]}
const SIDE_NAMES := {"l": " (izq.)", "r": " (der.)"}
const NAME_WIDTH := 130.0

var view: SubViewportContainer
var mesh: MeshInstance3D
var editor  ## BodyEditor o null (sin Deshacer)
var library: Dictionary
var chosen := 0
var list_button: OptionButton
var add_button: Button
var remove_button: Button
var edit_box: VBoxContainer
var library_button: OptionButton
var design_button: OptionButton
var zone_button: OptionButton
var sliders := {}  ## clave de SLIDERS → HSlider
var color_button: CasillaColor
var own_box: CheckBox
var mirror_box: CheckBox
var place_button: Button  # D1c
var place_note: Label  # D1c: el aviso de un clic que no cae en ninguna zona
var paints := 0  ## veces que se ha pintado la capa (lo mira la prueba)
var last_seconds := 0.0  ## lo que tardó la última


func setup(body_view: SubViewportContainer, body_editor = null) -> void:
	view = body_view
	mesh = view.species.mesh
	editor = body_editor
	library = TattooLibrary.shared()
	for warning: String in TattooLibrary.add_folders(library, USER_DIR):
		push_warning(warning)
	var title := Label.new()
	title.text = "Tatuajes"
	add_child(title)
	var line := HBoxContainer.new()
	list_button = OptionButton.new()
	list_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_button.tooltip_text = "El tatuaje que se edita abajo"
	list_button.item_selected.connect(func(index: int) -> void:
		chosen = index
		stop_placing()
		refresh())
	line.add_child(list_button)
	add_button = _button("Añadir", "Pone un tatuaje nuevo (hasta %d)" % TattooLibrary.MAX_TATTOOS, line, _add)
	remove_button = _button("Quitar", "Quita el tatuaje elegido", line, _remove)
	add_child(line)
	place_button = Button.new()  # D1c
	place_button.text = "Colocar con clic"
	place_button.toggle_mode = true
	place_button.tooltip_text = "Haz clic en el cuerpo: el tatuaje elegido va ahí (si no hay, se añade uno). Esc cancela"
	place_button.toggled.connect(func(on: bool) -> void:
		if on:
			start_placing()
		else:
			stop_placing())
	add_child(place_button)
	place_note = Label.new()
	place_note.visible = false
	add_child(place_note)
	visibility_changed.connect(func() -> void:
		if not is_visible_in_tree():
			stop_placing())
	edit_box = VBoxContainer.new()
	add_child(edit_box)
	library_button = _option("Biblioteca", "De dónde sale el diseño. Tus PNG: una carpeta dentro de %s" % USER_DIR,
		func(index: int) -> void: _set_library(library_button.get_item_metadata(index)))
	design_button = _option("Diseño", "El dibujo del tatuaje",
		func(index: int) -> void: _set_key("diseno", design_button.get_item_metadata(index)))
	zone_button = _option("Zona", "Dónde va; después se mueve con Horizontal y Vertical",
		func(index: int) -> void: _set_key("zona", zone_button.get_item_metadata(index)))
	for zone_id: String in library["zonas"]:
		var zone: Dictionary = library["zonas"][zone_id]
		zone_button.add_item(zone.get("nombre", zone_id) + SIDE_NAMES.get(zone.get("lado", ""), ""))
		zone_button.set_item_metadata(zone_button.item_count - 1, zone_id)
	for one: Dictionary in library["bibliotecas"]:
		library_button.add_item(one["nombre"])
		library_button.set_item_metadata(library_button.item_count - 1, one["id"])
	for key: String in SLIDERS:
		_add_slider(key)
	color_button = CasillaColor.new()
	color_button.edit_alpha = false
	color_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	color_button.tooltip_text = "El color de la tinta (sin «A color»)"
	color_button.popup_closed.connect(func() -> void:
		var color := color_button.color
		_set_key("color", [color.r, color.g, color.b]))
	_add_row("Color", color_button)
	own_box = _check("A color", "Los colores del dibujo en vez de la tinta", "a_color")
	mirror_box = _check("Espejo", "Otra copia igual en el otro lado del cuerpo", "espejo")
	if editor != null:
		editor.watch("tatuajes", func() -> Variant: return BodyMaterial.get_tattoos(mesh), func(state: Variant) -> void:
			_paint(state)
			refresh())
	refresh()


## Pone los controles como la lista del cuerpo (sin pintar nada).
func refresh() -> void:
	var list := BodyMaterial.get_tattoos(mesh)
	chosen = clampi(chosen, 0, maxi(list.size() - 1, 0))
	list_button.clear()
	for index: int in list.size():
		list_button.add_item("Tatuaje %d: %s" % [index + 1, _design_name(list[index])])
	if not list.is_empty():
		list_button.select(chosen)
	add_button.disabled = list.size() >= TattooLibrary.MAX_TATTOOS
	remove_button.disabled = list.is_empty()
	edit_box.visible = not list.is_empty()
	if list.is_empty():
		return
	var tattoo: Dictionary = list[chosen]
	_select(library_button, tattoo["biblioteca"])
	design_button.clear()
	for one: Dictionary in library["bibliotecas"]:
		if one["id"] == tattoo["biblioteca"]:
			for entry: Dictionary in one["disenos"]:
				design_button.add_item(entry["nombre"])
				design_button.set_item_metadata(design_button.item_count - 1, entry["id"])
	_select(design_button, tattoo["diseno"])
	_select(zone_button, tattoo["zona"])
	for key: String in sliders:
		sliders[key].set_value_no_signal(tattoo[key])
	color_button.color = Color(tattoo["color"][0], tattoo["color"][1], tattoo["color"][2])  # dato 3D: color del tatuaje
	own_box.set_pressed_no_signal(tattoo["a_color"])
	mirror_box.set_pressed_no_signal(tattoo["espejo"])


## D1c: el siguiente clic sobre el cuerpo coloca el tatuaje (on_skin_click).
func start_placing() -> void:
	place_note.visible = false
	place_button.set_pressed_no_signal(true)
	view.skin_click = on_skin_click


func stop_placing() -> void:
	if place_button != null:
		place_button.set_pressed_no_signal(false)
	if view != null and view.skin_click == Callable(self, "on_skin_click"):
		view.skin_click = Callable()


func is_placing() -> bool:
	return view != null and view.skin_click == Callable(self, "on_skin_click")


## D1c: el clic (vértice del cuerpo, −1 si no lo toca): zona y sitio del tatuaje elegido, o uno nuevo, en un paso.
func on_skin_click(vertex: int) -> void:
	stop_placing()
	var place := TattooPaint.place_at(TattooPaint.base_of(mesh), library["zonas"], vertex)
	place_note.text = NO_ZONE
	place_note.visible = place.is_empty()
	if place.is_empty():
		return
	var list := BodyMaterial.get_tattoos(mesh)
	if list.is_empty():
		list.append(TattooLibrary.DEFAULT.duplicate(true))
		chosen = 0
	list[chosen] = list[chosen].merged(place, true)
	_apply(list)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and is_placing():
		stop_placing()
		get_viewport().set_input_as_handled()


func _add() -> void:
	var list := BodyMaterial.get_tattoos(mesh)
	if list.size() >= TattooLibrary.MAX_TATTOOS:
		return
	list.append(TattooLibrary.DEFAULT.duplicate(true))
	chosen = list.size() - 1
	_apply(list)


func _remove() -> void:
	var list := BodyMaterial.get_tattoos(mesh)
	if list.is_empty():
		return
	list.remove_at(chosen)
	_apply(list)


## Cambia una clave del tatuaje elegido (si cambia) y lo pinta.
func _set_key(key: String, value: Variant) -> void:
	var list := BodyMaterial.get_tattoos(mesh)
	if list.is_empty():
		return
	var tattoo: Dictionary = list[chosen].duplicate(true)
	tattoo[key] = value
	if key == "diseno":
		tattoo.merge(_initial(tattoo), true)
	if TattooLibrary.clean([tattoo])[0] == list[chosen]:
		return
	list[chosen] = tattoo
	_apply(list)


## Otra biblioteca: con su primer diseño.
func _set_library(library_id: String) -> void:
	for one: Dictionary in library["bibliotecas"]:
		if one["id"] == library_id and not one["disenos"].is_empty():
			var list := BodyMaterial.get_tattoos(mesh)
			list[chosen]["biblioteca"] = library_id
			list[chosen]["diseno"] = one["disenos"][0]["id"]
			list[chosen].merge(_initial(list[chosen]), true)
			_apply(list)


## M23: lo que trae el diseño al elegirlo (zona, sitio, tamaño…), si lo dice; si no, nada cambia.
func _initial(tattoo: Dictionary) -> Dictionary:
	return TattooLibrary.entry(library, tattoo["biblioteca"], tattoo["diseno"]).get("inicial", {})


## Pinta la lista como un solo cambio de Deshacer (dentro de uno ya abierto, solo la pinta).
func _apply(list: Array) -> void:
	var alone: bool = editor != null and not editor.is_changing()
	if alone:
		editor.begin_change()
	_paint(list)
	if alone:
		editor.end_change()
	refresh()


func _paint(list: Array) -> void:
	var start := Time.get_ticks_usec()
	for warning: String in BodyMaterial.set_tattoos(mesh, list):
		push_warning(warning)
	paints += 1
	last_seconds = (Time.get_ticks_usec() - start) / 1e6


func _design_name(tattoo: Dictionary) -> String:
	for one: Dictionary in library["bibliotecas"]:
		if one["id"] == tattoo["biblioteca"]:
			for entry: Dictionary in one["disenos"]:
				if entry["id"] == tattoo["diseno"]:
					return entry["nombre"]
	return tattoo["diseno"] + " (no está)"


func _select(button: OptionButton, id: String) -> void:
	button.select(-1)
	for index: int in button.item_count:
		if button.get_item_metadata(index) == id:
			button.select(index)


## Barra que pinta al soltarla o con cada tecla (no durante el arrastre).
func _add_slider(key: String) -> void:
	var slider := HSlider.new()
	slider.min_value = TattooLibrary.RANGES[key][0]
	slider.max_value = TattooLibrary.RANGES[key][1]
	slider.step = SLIDERS[key][2]
	slider.scrollable = false
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.tooltip_text = SLIDERS[key][1]
	slider.drag_started.connect(func() -> void: slider.set_meta("arrastrando", true))
	slider.drag_ended.connect(func(_changed: bool) -> void:
		slider.remove_meta("arrastrando")
		_set_key(key, slider.value))
	slider.value_changed.connect(func(value: float) -> void:
		if not slider.has_meta("arrastrando"):
			_set_key(key, value))
	sliders[key] = slider
	_add_row(SLIDERS[key][0], slider)


func _option(text: String, help: String, chosen_call: Callable) -> OptionButton:
	var button := OptionButton.new()
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.tooltip_text = help
	button.item_selected.connect(chosen_call)
	_add_row(text, button)
	return button


func _check(text: String, help: String, key: String) -> CheckBox:
	var box := CheckBox.new()
	box.text = text
	box.tooltip_text = help
	box.toggled.connect(func(on: bool) -> void: _set_key(key, on))
	edit_box.add_child(box)
	return box


func _button(text: String, help: String, parent: Container, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.tooltip_text = help
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _add_row(text: String, control: Control) -> void:
	var line := HBoxContainer.new()
	var label := Label.new()
	label.text = text
	label.custom_minimum_size.x = NAME_WIDTH
	line.add_child(label)
	line.add_child(control)
	edit_box.add_child(line)
