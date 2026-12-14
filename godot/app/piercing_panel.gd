extends VBoxContainer
# Paso PO.4b (ruta/pasos/PO4_piercings.md §5.10): sección «Piercings» de Acabado (sencilla: se rediseñará). Lista de
# piercings puestos (Añadir, Quitar, elegir) y, del elegido, tipo, punto, barras, color y «Espejo».
# Rehacer las mallas cuesta: las barras aplican al soltar (como en «Tatuajes») y el color al cerrar su selector; con
# teclado, a cada paso. Cada cambio es un paso de Deshacer (editor.watch). Sin puntos en la especie, no deja añadir.
# Uso: var panel := PiercingPanel.new(); parent.add_child(panel); panel.setup(body_view, editor)

const CasillaColor := preload("casilla_color.gd")  # IB.1: casilla y rueda de color propias
const PiercingPiece := preload("../addons/creador/piercing_piece.gd")
const PiercingGenerator := preload("../addons/creador/piercing_generator.gd")
const PiercingPoints := preload("../addons/creador/piercing_points.gd")
const TYPE_NAMES := {"aro": "Aro", "bolita": "Bolita", "barra": "Barra", "aro_bolita": "Aro con bolita"}
## clave del piercing → [nombre, ayuda, paso]
const SLIDERS := {"tamano": ["Tamaño", "Diámetro del aro o de la bolita, o largo de la barra: de 3 a 30 mm", 0.0005],
	"grosor": ["Grosor", "Grosor del hilo de metal: de 0,5 a 4 mm", 0.0001],
	"giro": ["Giro", "Gira el piercing sobre la piel (grados)", 1.0]}
const NAME_WIDTH := 130.0

var view: SubViewportContainer
var editor  ## BodyEditor o null (sin Deshacer)
var chosen := 0
var none_label: Label
var list_button: OptionButton
var add_button: Button
var remove_button: Button
var edit_box: VBoxContainer
var type_button: OptionButton
var point_button: OptionButton
var sliders := {}  ## clave de SLIDERS → HSlider
var color_button: CasillaColor
var mirror_box: CheckBox
var applies := 0  ## veces que se han rehecho los piercings (lo mira la prueba)


func setup(body_view: SubViewportContainer, body_editor = null) -> void:
	view = body_view
	editor = body_editor
	var title := Label.new()
	title.text = "Piercings"
	add_child(title)
	none_label = Label.new()
	none_label.text = "Esta especie no tiene puntos para piercings"
	add_child(none_label)
	var line := HBoxContainer.new()
	list_button = OptionButton.new()
	list_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_button.tooltip_text = "El piercing que se edita abajo"
	list_button.item_selected.connect(func(index: int) -> void:
		chosen = index
		refresh())
	line.add_child(list_button)
	add_button = _button("Añadir", "Pone un piercing nuevo (hasta %d)" % PiercingPiece.MAX_PIERCINGS, line, _add)
	remove_button = _button("Quitar", "Quita el piercing elegido", line, _remove)
	add_child(line)
	edit_box = VBoxContainer.new()
	add_child(edit_box)
	type_button = _option("Tipo", "La forma de la pieza de metal",
		func(index: int) -> void: _set_key("tipo", type_button.get_item_metadata(index)))
	for kind: String in PiercingGenerator.TYPES:
		type_button.add_item(TYPE_NAMES.get(kind, kind))
		type_button.set_item_metadata(type_button.item_count - 1, kind)
	point_button = _option("Punto", "Dónde va; sigue a la piel con las poses, las formas y las expresiones",
		func(index: int) -> void: _set_key("punto", point_button.get_item_metadata(index)))
	for key: String in SLIDERS:
		_add_slider(key)
	color_button = CasillaColor.new()
	color_button.edit_alpha = false
	color_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	color_button.tooltip_text = "El color del metal"
	color_button.popup_closed.connect(func() -> void:
		var color := color_button.color
		_set_key("color", [color.r, color.g, color.b]))
	_add_row("Color", color_button)
	mirror_box = CheckBox.new()
	mirror_box.text = "Espejo"
	mirror_box.tooltip_text = "Otra copia igual en el punto del otro lado"
	mirror_box.toggled.connect(func(on: bool) -> void: _set_key("espejo", on))
	edit_box.add_child(mirror_box)
	if editor != null:
		editor.watch("piercings", func() -> Variant: return view.piercings.duplicate(true), func(state: Variant) -> void:
			_put(state)
			refresh())
	refresh()


## Pone los controles como la lista del cuerpo (sin rehacer nada).
func refresh() -> void:
	var list: Array = view.piercings
	var has_points: bool = not view.piercing_points.is_empty()
	none_label.visible = not has_points
	chosen = clampi(chosen, 0, maxi(list.size() - 1, 0))
	list_button.clear()
	for index: int in list.size():
		list_button.add_item("Piercing %d" % (index + 1))
	if not list.is_empty():
		list_button.select(chosen)
	add_button.disabled = not has_points or list.size() >= PiercingPiece.MAX_PIERCINGS
	remove_button.disabled = list.is_empty()
	edit_box.visible = not list.is_empty()
	if list.is_empty():
		return
	var one: Dictionary = list[chosen]
	point_button.clear()  # los puntos de la especie de ahora
	for point: Dictionary in view.piercing_points:
		point_button.add_item(point["nombre"])
		point_button.set_item_metadata(point_button.item_count - 1, point["id"])
	_select(type_button, one["tipo"])
	_select(point_button, one["punto"])
	for key: String in sliders:
		sliders[key].set_value_no_signal(one[key])
	color_button.color = Color(one["color"][0], one["color"][1], one["color"][2])  # dato 3D: color del metal
	mirror_box.set_pressed_no_signal(one["espejo"])


func _add() -> void:
	var list: Array = view.piercings.duplicate(true)
	if view.piercing_points.is_empty() or list.size() >= PiercingPiece.MAX_PIERCINGS:
		return
	var one: Dictionary = PiercingPiece.DEFAULT.duplicate(true)
	if PiercingPoints.find(view.piercing_points, one["punto"]).is_empty():
		one["punto"] = view.piercing_points[0]["id"]
	list.append(one)
	chosen = list.size() - 1
	_apply(list)


func _remove() -> void:
	var list: Array = view.piercings.duplicate(true)
	if list.is_empty():
		return
	list.remove_at(chosen)
	_apply(list)


## Cambia una clave del piercing elegido (si cambia) y rehace los piercings.
func _set_key(key: String, value: Variant) -> void:
	var list: Array = view.piercings.duplicate(true)
	if list.is_empty():
		return
	var one: Dictionary = list[chosen].duplicate(true)
	one[key] = value
	if PiercingPiece.clean([one])[0] == list[chosen]:
		return
	list[chosen] = one
	_apply(list)


## Pone la lista como un solo cambio de Deshacer (dentro de uno ya abierto, solo la pone).
func _apply(list: Array) -> void:
	var alone: bool = editor != null and not editor.is_changing()
	if alone:
		editor.begin_change()
	_put(list)
	if alone:
		editor.end_change()
	refresh()


func _put(list: Array) -> void:
	view.set_piercings(list)
	applies += 1


func _select(button: OptionButton, id: String) -> void:
	button.select(-1)
	for index: int in button.item_count:
		if button.get_item_metadata(index) == id:
			button.select(index)


## Barra que aplica al soltarla o con cada tecla (no durante el arrastre).
func _add_slider(key: String) -> void:
	var slider := HSlider.new()
	slider.min_value = PiercingPiece.RANGES[key][0]
	slider.max_value = PiercingPiece.RANGES[key][1]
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
