extends ScrollContainer
# Paso OV.2: pestaña «Cara y ojos»: estilo de los ojos (eye_style.gd) por secciones (Iris, Pupila, Brillos, Humedad).
# «Ojos iguales» (encendido por defecto) cambia los dos a la vez; apagado, la lista elige el ojo que se edita
# (heterocromía). Maqueta: diseno/maqueta_ojos.html. F63: se guarda en el preset; al abrir, reload() lo pone como el
# ojo cargado («Ojos iguales» encendido solo si los dos son iguales).
# F63b: con editor (body_editor.gd), el estilo y «Ojos iguales» entran en Deshacer como su `extra` (state()); un arrastre
# o un color elegido en el selector = un solo cambio.
# Uso: var panel := EyesPanel.new(); panel.setup(body_view, editor)   # editor: opcional

const EyeStyle := preload("../addons/creador/eye_style.gd")
const NAMES := {"iris_color": "Color", "iris_color2": "Segundo color", "iris_mix": "Cantidad", "iris_mode": "Cómo",
	"iris_lines": "Dibujo", "iris_size": "Tamaño", "pupil_size": "Tamaño", "pupil_shape": "Forma", "shine_style": "Estilo",
	"shine_count": "Cantidad", "shine_size": "Tamaño", "tear": "Humedad"}
const HELP := {"iris_color": "Color principal del iris", "iris_size": "Tamaño del iris dentro del ojo",
	"pupil_shape": "Forma de la pupila", "shine_style": "Forma de los brillos del ojo", "shine_size": "Tamaño de los brillos",
	"iris_color2": "Un segundo color en el iris", "iris_mix": "Cuánto se ve el segundo color (0: nada)",
	"iris_mode": "Anillo por fuera o degradado desde abajo", "iris_lines": "Rayas que salen del centro (0: ninguna)",
	"pupil_size": "Menos: contraída; más: dilatada", "shine_count": "Brillos: el grande, un punto y otro punto",
	"tear": "Brillo de lágrima sobre el párpado de abajo"}
## [título, claves]
const SECTIONS := [["Iris", ["iris_color", "iris_color2", "iris_mix", "iris_mode", "iris_lines", "iris_size"]],
	["Pupila", ["pupil_size", "pupil_shape"]], ["Brillos", ["shine_style", "shine_count", "shine_size"]],
	["Humedad", ["tear"]]]
const NAME_WIDTH := 110.0

var view
var editor  # BodyEditor o null (F63b)
var same_box: CheckBox  # «Ojos iguales»
var side_option: OptionButton  # Izquierdo / Derecho (con «Ojos iguales» apagado)
var controls := {}  # clave → control


func setup(body_view, body_editor = null) -> void:
	view = body_view
	editor = body_editor
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(column)
	var title := Label.new()
	title.text = "Ojos"
	column.add_child(title)
	var row := HBoxContainer.new()
	same_box = CheckBox.new()
	same_box.text = "Ojos iguales"
	same_box.button_pressed = true
	same_box.tooltip_text = "Apagado, cada ojo por separado (dos colores, heterocromía)"
	same_box.toggled.connect(_on_same_toggled)
	row.add_child(same_box)
	side_option = OptionButton.new()
	side_option.add_item("Izquierdo")
	side_option.add_item("Derecho")
	side_option.disabled = true
	side_option.tooltip_text = "El ojo que se edita (el izquierdo del personaje)"
	side_option.item_selected.connect(func(_index: int) -> void: refresh())
	row.add_child(side_option)
	column.add_child(row)
	for section: Array in SECTIONS:
		var label := Label.new()
		label.text = section[0]
		label.theme_type_variation = "Pista"
		column.add_child(label)
		for key: String in section[1]:
			controls[key] = _control(key)
			_add_row(column, NAMES[key], controls[key])
	var reset := Button.new()
	reset.text = "Restablecer ojos"
	reset.size_flags_horizontal = Control.SIZE_SHRINK_END
	reset.pressed.connect(func() -> void:
		EyeStyle.reset(view.eyes)
		_remember()
		refresh())
	column.add_child(reset)
	refresh()
	if editor != null:
		editor.extra = state()
		editor.extra_changed.connect(func() -> void: apply_state(editor.extra))


## F63b: lo que guarda Deshacer: los dos ojos y «Ojos iguales».
func state() -> Dictionary:
	return {"ojos": EyeStyle.style(view.eyes), "iguales": same_box.button_pressed}


## F63b: pone un estado de state() (deshacer o rehacer), sin crear otro cambio.
func apply_state(saved: Dictionary) -> void:
	EyeStyle.apply_style(view.eyes, saved.get("ojos", {}))
	same_box.set_pressed_no_signal(saved.get("iguales", true))
	side_option.disabled = same_box.button_pressed
	refresh()


## El lado que se edita: "" (los dos) con «Ojos iguales»; si no, "l" o "r".
func editing_side() -> String:
	return "" if same_box.button_pressed else EyeStyle.SIDES[side_option.selected]


## Pone los controles como el ojo que se edita (el izquierdo con «Ojos iguales»), sin avisar.
func refresh() -> void:
	var side := editing_side()
	var values: Dictionary = EyeStyle.values(view.eyes, "l" if side == "" else side)
	for key: String in controls:
		var control: Control = controls[key]
		if control is ColorPickerButton:
			control.color = values[key]
		elif control is OptionButton:
			control.select(int(values[key]))
		else:
			control.set_value_no_signal(values[key])


## F63: tras abrir un personaje: «Ojos iguales» según los dos ojos, y los controles como el que se edita.
func reload() -> void:
	var same: bool = EyeStyle.values(view.eyes, "l") == EyeStyle.values(view.eyes, "r")
	same_box.set_pressed_no_signal(same)
	side_option.disabled = same
	_remember()
	refresh()


## Pone un valor en el ojo que se edita (los dos con «Ojos iguales»).
func set_value(key: String, value: Variant) -> void:
	EyeStyle.set_value(view.eyes, editing_side(), key, value)
	_remember()


## F63b: avisa al editor del estado nuevo (dentro de un arrastre, todo es un solo cambio).
func _remember() -> void:
	if editor != null:
		editor.set_extra(state())


func _begin() -> void:
	if editor != null:
		editor.begin_change()


func _end() -> void:
	if editor != null:
		editor.end_change()


func _on_same_toggled(on: bool) -> void:
	side_option.disabled = on
	if on:  # los dos, como el izquierdo
		for key: String in EyeStyle.DEFAULTS:
			EyeStyle.set_value(view.eyes, "r", key, EyeStyle.get_value(view.eyes, "l", key))
	_remember()
	refresh()


func _control(key: String) -> Control:
	var control: Control
	if EyeStyle.COLORS.has(key):
		var button := ColorPickerButton.new()
		button.edit_alpha = false
		button.color_changed.connect(func(color: Color) -> void: set_value(key, color))
		button.pressed.connect(_begin)  # F63b: lo elegido mientras el selector está abierto, un solo cambio
		button.popup_closed.connect(_end)
		control = button
	elif EyeStyle.CHOICES.has(key):
		var option := OptionButton.new()
		for name: String in EyeStyle.CHOICES[key]:
			option.add_item(name)
		option.item_selected.connect(func(index: int) -> void: set_value(key, index))
		control = option
	else:
		var slider := HSlider.new()
		slider.min_value = EyeStyle.RANGES[key][0]
		slider.max_value = EyeStyle.RANGES[key][1]
		slider.step = EyeStyle.RANGES[key][2]
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slider.value_changed.connect(func(value: float) -> void: set_value(key, value))
		slider.gui_input.connect(_on_slider_input)  # F63b: un arrastre, un solo cambio (como slider_row.gd)
		slider.drag_ended.connect(func(_changed: bool) -> void: _end())
		control = slider
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	control.tooltip_text = HELP.get(key, "")
	return control


func _on_slider_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_begin()
		else:
			_end()


func _add_row(column: VBoxContainer, text: String, control: Control) -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = text
	label.custom_minimum_size.x = NAME_WIDTH
	row.add_child(label)
	row.add_child(control)
	column.add_child(row)
