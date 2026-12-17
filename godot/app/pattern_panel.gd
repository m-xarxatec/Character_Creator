extends VBoxContainer
# Paso D19c (ruta/pasos/D19_manchas_rayas_escamas.md): sección «Manchas y rayas» de Acabado, tras «Tatuajes».
# Dibujo (Ninguno o uno de SkinPattern.TYPES), color o «Desde la piel» (con Tono), Tamaño, Irregularidad, Opacidad,
# Relieve (solo se ve en el semirrealista), Semilla («Otro»), las 9 zonas y «Solo por encima».
# Recalcular tarda (hasta ~1,6 s las escamas): las barras pintan al soltar (como tattoo_panel.gd) y el color al cerrar
# su selector; con teclado, a cada paso. Cada cambio es un paso de Deshacer (editor.watch("dibujo_piel", …)).
# Uso: var panel := PatternPanel.new(); parent.add_child(panel); panel.setup(body_view, editor)

const CasillaColor := preload("casilla_color.gd")  # IB.1: casilla y rueda de color propias
const BodyMaterial := preload("../addons/creador/body_material.gd")
const SkinPattern := preload("../addons/creador/skin_pattern.gd")
const TYPE_NAMES := {"leopardo": "Leopardo", "jirafa": "Jirafa", "vaca": "Vaca", "tigre": "Tigre", "cebra": "Cebra",
	"serpiente": "Serpiente", "dragon": "Dragón"}
## clave del dibujo → [nombre, ayuda, paso]
const SLIDERS := {"tono": ["Tono", "Desde la piel: menos de 0, más oscuro que la piel; más de 0, más claro", 0.01],
	"tamano": ["Tamaño", "Tamaño de las manchas, rayas o escamas (1 = el de serie)", 0.01],
	"irregular": ["Irregularidad", "0 = dibujo regular; 1 = muy desigual", 0.01],
	"opacidad": ["Opacidad", "Lo que tapa la piel: menos de 1 deja ver un poco su tono", 0.01],
	"relieve": ["Relieve", "Cuánto se levanta el dibujo. Solo se ve en el estilo semirrealista", 0.01]}
## Las 9 zonas de regiones.png, en su orden.
const ZONE_NAMES := ["Cara", "Mejillas", "Cuello", "Hombros", "Pecho", "Espalda", "Brazos", "Manos", "Piernas"]
const NAME_WIDTH := 130.0

var view: SubViewportContainer
var mesh: MeshInstance3D
var editor  ## BodyEditor o null (sin Deshacer)
var type_button: OptionButton
var edit_box: VBoxContainer
var sliders := {}  ## clave de SLIDERS → HSlider
var color_button: CasillaColor
var tone_box: CheckBox
var seed_label: Label
var seed_button: Button
var zone_boxes: Array[CheckBox] = []
var top_box: CheckBox
var paints := 0  ## veces que se ha pintado la capa (lo mira la prueba)
var last_seconds := 0.0  ## lo que tardó la última


func setup(body_view: SubViewportContainer, body_editor = null) -> void:
	view = body_view
	mesh = view.species.mesh
	editor = body_editor
	var title := Label.new()
	title.text = "Manchas y rayas"
	add_child(title)
	type_button = OptionButton.new()
	type_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	type_button.tooltip_text = "Un dibujo de animal en toda la piel; los tatuajes van encima"
	type_button.add_item("Ninguno")
	type_button.set_item_metadata(0, "")
	for type: String in SkinPattern.TYPES:
		type_button.add_item(TYPE_NAMES.get(type, type))
		type_button.set_item_metadata(type_button.item_count - 1, type)
	type_button.item_selected.connect(func(index: int) -> void: _set_type(type_button.get_item_metadata(index)))
	_add_row("Dibujo", type_button, self)
	edit_box = VBoxContainer.new()
	add_child(edit_box)
	color_button = CasillaColor.new()
	color_button.edit_alpha = false
	color_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	color_button.tooltip_text = "El color del dibujo (sin «Desde la piel»)"
	color_button.popup_closed.connect(func() -> void:
		var color := color_button.color
		_set_key("color", [color.r, color.g, color.b]))
	_add_row("Color", color_button, edit_box)
	tone_box = _check("Desde la piel", "El color sale de la piel, más claro u oscuro (barra Tono)", "usar_tono", edit_box)
	for key: String in SLIDERS:
		_add_slider(key)
	var seed_line := HBoxContainer.new()
	seed_label = Label.new()
	seed_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seed_line.add_child(seed_label)
	seed_button = Button.new()
	seed_button.text = "Otro"
	seed_button.tooltip_text = "Otro reparto del mismo dibujo"
	seed_button.pressed.connect(func() -> void:
		var pattern := BodyMaterial.get_pattern(mesh)
		_set_key("semilla", (int(pattern.get("semilla", 0)) + 1 + randi() % SkinPattern.MAX_SEED) % (SkinPattern.MAX_SEED + 1)))
	seed_line.add_child(seed_button)
	_add_row("Semilla", seed_line, edit_box)
	var zones_title := Label.new()
	zones_title.text = "Zonas"
	edit_box.add_child(zones_title)
	var grid := HFlowContainer.new()  # 3 columnas fijas no cabían en el panel
	edit_box.add_child(grid)
	for index: int in ZONE_NAMES.size():
		var box := CheckBox.new()
		box.text = ZONE_NAMES[index]
		box.tooltip_text = "El dibujo sale en esta zona"
		box.toggled.connect(func(_on: bool) -> void: _set_key("zonas", zone_boxes.map(
			func(one: CheckBox) -> int: return 1 if one.button_pressed else 0)))
		grid.add_child(box)
		zone_boxes.append(box)
	top_box = _check("Solo por encima", "Se apaga en el vientre, el pecho y la cara interna de brazos y piernas",
		"solo_encima", edit_box)
	if editor != null:
		editor.watch("dibujo_piel", func() -> Variant: return BodyMaterial.get_pattern(mesh), func(state: Variant) -> void:
			_paint(state)
			refresh())
	refresh()


## Pone los controles como el dibujo del cuerpo (sin pintar nada).
func refresh() -> void:
	var pattern := BodyMaterial.get_pattern(mesh)
	type_button.select(-1)
	for index: int in type_button.item_count:
		if type_button.get_item_metadata(index) == pattern.get("tipo", ""):
			type_button.select(index)
	edit_box.visible = not pattern.is_empty()
	if pattern.is_empty():
		return
	var own: bool = pattern["usar_tono"]
	color_button.color = Color(pattern["color"][0], pattern["color"][1], pattern["color"][2])  # dato 3D: color del dibujo
	color_button.get_parent().visible = not own
	tone_box.set_pressed_no_signal(own)
	for key: String in sliders:
		sliders[key].set_value_no_signal(pattern[key])
	sliders["tono"].get_parent().visible = own
	seed_label.text = str(pattern["semilla"])
	for index: int in zone_boxes.size():
		zone_boxes[index].set_pressed_no_signal(pattern["zonas"][index] == 1)
	top_box.set_pressed_no_signal(pattern["solo_encima"])


## Ninguno quita el dibujo; otro tipo conserva lo demás (o sale con los valores de serie si no había).
func _set_type(type: String) -> void:
	var pattern := BodyMaterial.get_pattern(mesh)
	if type == "":
		if not pattern.is_empty():
			_apply({})
		return
	if pattern.get("tipo") == type:
		return
	if pattern.is_empty():
		pattern = SkinPattern.DEFAULT.duplicate(true)
	pattern["tipo"] = type
	_apply(pattern)


## Cambia una clave del dibujo (si cambia) y lo pinta.
func _set_key(key: String, value: Variant) -> void:
	var pattern := BodyMaterial.get_pattern(mesh)
	if pattern.is_empty():
		return
	var changed := pattern.duplicate(true)
	changed[key] = value
	if SkinPattern.clean(changed) == pattern:
		return
	_apply(changed)


## Pinta el dibujo como un solo cambio de Deshacer (dentro de uno ya abierto, solo lo pinta).
func _apply(pattern: Dictionary) -> void:
	var alone: bool = editor != null and not editor.is_changing()
	if alone:
		editor.begin_change()
	_paint(pattern)
	if alone:
		editor.end_change()
	refresh()


func _paint(pattern: Dictionary) -> void:
	var start := Time.get_ticks_usec()
	for warning: String in BodyMaterial.set_pattern(mesh, pattern):
		push_warning(warning)
	paints += 1
	last_seconds = (Time.get_ticks_usec() - start) / 1e6


## Barra que pinta al soltarla o con cada tecla (no durante el arrastre).
func _add_slider(key: String) -> void:
	var slider := HSlider.new()
	slider.min_value = SkinPattern.RANGES[key][0]
	slider.max_value = SkinPattern.RANGES[key][1]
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
	_add_row(SLIDERS[key][0], slider, edit_box)


func _check(text: String, help: String, key: String, parent: Container) -> CheckBox:
	var box := CheckBox.new()
	box.text = text
	box.tooltip_text = help
	box.toggled.connect(func(on: bool) -> void: _set_key(key, on))
	parent.add_child(box)
	return box


func _add_row(text: String, control: Control, parent: Container) -> void:
	var line := HBoxContainer.new()
	var label := Label.new()
	label.text = text
	label.custom_minimum_size.x = NAME_WIDTH
	line.add_child(label)
	line.add_child(control)
	parent.add_child(line)
