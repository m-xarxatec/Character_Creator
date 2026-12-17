extends VBoxContainer
# Paso D20c2 (ruta/pasos/D20c_runas_venas.md): sección «Runas y venas» de Cuerpo › Piel, tras «Manchas y rayas».
# Tipo (Ninguno, Venas o Runas), Color, Brillo, Tamaño, Irregularidad, Semilla («Otro»), las 9 zonas y «Solo por
# encima». Como pattern_panel.gd: las barras pintan al soltar y el color al cerrar su selector; cada cambio es un paso
# de Deshacer (editor.watch("brillo_piel", …)).
# Uso: var panel := GlowPanel.new(); parent.add_child(panel); panel.setup(body_view, editor)

const CasillaColor := preload("casilla_color.gd")
const BodyMaterial := preload("../addons/creador/body_material.gd")
const SkinGlow := preload("../addons/creador/skin_glow.gd")
const SkinPattern := preload("../addons/creador/skin_pattern.gd")
const PatternPanel := preload("pattern_panel.gd")
const TYPE_NAMES := {"venas": "Venas", "runas": "Runas"}
## clave del brillo → [nombre, ayuda, paso]
const SLIDERS := {"brillo": ["Brillo", "Cuánta luz dan (0 = no brillan)", 0.01],
	"tamano": ["Tamaño", "Tamaño de las venas o las runas (1 = el de serie)", 0.01],
	"irregular": ["Irregularidad", "0 = regulares; 1 = muy desiguales", 0.01]}

var view: SubViewportContainer
var mesh: MeshInstance3D
var editor  ## BodyEditor o null (sin Deshacer)
var type_button: OptionButton
var edit_box: VBoxContainer
var sliders := {}  ## clave de SLIDERS → HSlider
var color_button: CasillaColor
var seed_label: Label
var zone_boxes: Array[CheckBox] = []
var top_box: CheckBox
var paints := 0  ## veces que se ha pintado la capa (lo mira la prueba)
var last_seconds := 0.0  ## lo que tardó la última


func setup(body_view: SubViewportContainer, body_editor = null) -> void:
	view = body_view
	mesh = view.species.mesh
	editor = body_editor
	var title := Label.new()
	title.text = "Runas y venas"
	add_child(title)
	type_button = OptionButton.new()
	type_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	type_button.tooltip_text = "Dibujos que brillan en la piel; los tatuajes no brillan"
	type_button.add_item("Ninguno")
	type_button.set_item_metadata(0, "")
	for type: String in SkinGlow.TYPES:
		type_button.add_item(TYPE_NAMES.get(type, type))
		type_button.set_item_metadata(type_button.item_count - 1, type)
	type_button.item_selected.connect(func(index: int) -> void: _set_type(type_button.get_item_metadata(index)))
	_add_row("Tipo", type_button, self)
	edit_box = VBoxContainer.new()
	add_child(edit_box)
	color_button = CasillaColor.new()
	color_button.edit_alpha = false
	color_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	color_button.tooltip_text = "El color de la luz"
	color_button.popup_closed.connect(func() -> void:
		var color := color_button.color
		_set_key("color", [color.r, color.g, color.b]))
	_add_row("Color", color_button, edit_box)
	for key: String in SLIDERS:
		_add_slider(key)
	var seed_line := HBoxContainer.new()
	seed_label = Label.new()
	seed_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seed_line.add_child(seed_label)
	var seed_button := Button.new()
	seed_button.text = "Otro"
	seed_button.tooltip_text = "Otro reparto de las venas o las runas"
	seed_button.pressed.connect(func() -> void:
		var glow := BodyMaterial.get_glow(mesh)
		_set_key("semilla", (int(glow.get("semilla", 0)) + 1 + randi() % SkinPattern.MAX_SEED) % (SkinPattern.MAX_SEED + 1)))
	seed_line.add_child(seed_button)
	_add_row("Semilla", seed_line, edit_box)
	var zones_title := Label.new()
	zones_title.text = "Zonas"
	edit_box.add_child(zones_title)
	var grid := GridContainer.new()
	grid.columns = 3
	edit_box.add_child(grid)
	for index: int in PatternPanel.ZONE_NAMES.size():
		var box := CheckBox.new()
		box.text = PatternPanel.ZONE_NAMES[index]
		box.tooltip_text = "Brilla en esta zona"
		box.toggled.connect(func(_on: bool) -> void: _set_key("zonas", zone_boxes.map(
			func(one: CheckBox) -> int: return 1 if one.button_pressed else 0)))
		grid.add_child(box)
		zone_boxes.append(box)
	top_box = CheckBox.new()
	top_box.text = "Solo por encima"
	top_box.tooltip_text = "Se apaga en el vientre, el pecho y la cara interna de brazos y piernas"
	top_box.toggled.connect(func(on: bool) -> void: _set_key("solo_encima", on))
	edit_box.add_child(top_box)
	if editor != null:
		editor.watch("brillo_piel", func() -> Variant: return BodyMaterial.get_glow(mesh), func(state: Variant) -> void:
			_paint(state)
			refresh())
	refresh()


## Pone los controles como el brillo del cuerpo (sin pintar nada).
func refresh() -> void:
	var glow := BodyMaterial.get_glow(mesh)
	type_button.select(-1)
	for index: int in type_button.item_count:
		if type_button.get_item_metadata(index) == glow.get("tipo", ""):
			type_button.select(index)
	edit_box.visible = not glow.is_empty()
	if glow.is_empty():
		return
	color_button.color = Color(glow["color"][0], glow["color"][1], glow["color"][2])  # dato 3D: color de la luz
	for key: String in sliders:
		sliders[key].set_value_no_signal(glow[key])
	seed_label.text = str(glow["semilla"])
	for index: int in zone_boxes.size():
		zone_boxes[index].set_pressed_no_signal(glow["zonas"][index] == 1)
	top_box.set_pressed_no_signal(glow["solo_encima"])


## Ninguno quita el brillo; otro tipo conserva lo demás (o sale con los valores de serie si no había).
func _set_type(type: String) -> void:
	var glow := BodyMaterial.get_glow(mesh)
	if type == "":
		if not glow.is_empty():
			_apply({})
		return
	if glow.get("tipo") == type:
		return
	if glow.is_empty():
		glow = SkinGlow.DEFAULT.duplicate(true)
	glow["tipo"] = type
	_apply(glow)


func _set_key(key: String, value: Variant) -> void:
	var glow := BodyMaterial.get_glow(mesh)
	if glow.is_empty():
		return
	var changed := glow.duplicate(true)
	changed[key] = value
	if SkinGlow.clean(changed) == glow:
		return
	_apply(changed)


## Pinta el brillo como un solo cambio de Deshacer (dentro de uno ya abierto, solo lo pinta).
func _apply(glow: Dictionary) -> void:
	var alone: bool = editor != null and not editor.is_changing()
	if alone:
		editor.begin_change()
	_paint(glow)
	if alone:
		editor.end_change()
	refresh()


func _paint(glow: Dictionary) -> void:
	var start := Time.get_ticks_usec()
	for warning: String in BodyMaterial.set_glow(mesh, glow):
		push_warning(warning)
	paints += 1
	last_seconds = (Time.get_ticks_usec() - start) / 1e6


## Barra que pinta al soltarla o con cada tecla (no durante el arrastre).
func _add_slider(key: String) -> void:
	var slider := HSlider.new()
	slider.min_value = SkinGlow.RANGES[key][0]
	slider.max_value = SkinGlow.RANGES[key][1]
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


func _add_row(text: String, control: Control, parent: Container) -> void:
	var line := HBoxContainer.new()
	var label := Label.new()
	label.text = text
	label.custom_minimum_size.x = PatternPanel.NAME_WIDTH
	line.add_child(label)
	line.add_child(control)
	parent.add_child(line)
