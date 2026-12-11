extends TabContainer
# Paso IU.5a: panel izquierdo (diseno/GUIA_INTERFAZ.md §2) con dos pestañas pequeñas: Zonas (silueta + lista de zonas
# con su número de ajustes) y Género (template_gallery.gd, pasos PL.3 y PL.10). Elegir una zona emite zone_chosen; select() solo marca.
# Uso: picker.setup(slider_panel.zones, counts); picker.zone_chosen.connect(slider_panel.open)

signal zone_chosen(zone: String)
signal repeat_requested  # paso F6: «Repetir tirada»
signal exaggerate_started  # M41: empieza a arrastrar «Exageración»
signal exaggerate_changed(factor: float)
signal exaggerate_ended
signal describe_requested(text: String)  # paso F24: «Aplicar» el texto

const ZoneSilhouette := preload("zone_silhouette.gd")
const TemplateGallery := preload("template_gallery.gd")
const Tokens := preload("tema/tokens.gd")
const RandomRoll := preload("../addons/creador/random_roll.gd")

var silhouette: Control  # ZoneSilhouette
var gallery: ScrollContainer  # TemplateGallery (paso PL.3)
var buttons := {}  # zona → Button de la lista
var group := ButtonGroup.new()
var locks := {}  # paso F6: zona → CheckBox «bloquear» (solo las zonas que el azar toca)
var exaggerate_slider: HSlider  # M41: factor ×0 … ×2 (vuelve a ×1 al soltar)
var boldness_slider: HSlider  # paso F6: atrevimiento del azar
var repeat_button: Button  # paso F6: repetir la última tirada
var describe_edit: LineEdit  # paso F24: texto a personaje
var describe_notice: Label  # paso F24: avisos (palabras desconocidas, zonas fijas)


func _init() -> void:
	custom_minimum_size.x = Tokens.PANEL_IZQUIERDO
	var zones_page := VBoxContainer.new()
	zones_page.name = "Zonas"
	add_child(zones_page)
	silhouette = ZoneSilhouette.new()
	silhouette.zone_chosen.connect(_choose)
	zones_page.add_child(silhouette)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	zones_page.add_child(scroll)
	var list := VBoxContainer.new()
	list.name = "Lista"
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	_add_random_controls(zones_page)
	gallery = TemplateGallery.new()
	gallery.name = "Género"  # el nombre del nodo es el título de la pestaña
	add_child(gallery)


## zones en el orden de la tabla; counts: zona → número de ajustes.
func setup(zones: Array, counts: Dictionary, free_zones: Array = []) -> void:
	var list: VBoxContainer = find_child("Lista", true, false)
	for zone: String in zones:
		var button := Button.new()
		button.text = "%s   %d" % [zone, counts.get(zone, 0)]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.theme_type_variation = "BotonFantasma"
		button.toggle_mode = true
		button.button_group = group
		button.pressed.connect(_choose.bind(zone))
		buttons[zone] = button
		var row := HBoxContainer.new()
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(button)
		if zone in free_zones:  # paso F6
			var lock := CheckBox.new()
			lock.text = "Fijar"
			lock.tooltip_text = "Fijar «%s»: el botón Aleatorio no la cambia" % zone
			row.add_child(lock)
			locks[zone] = lock
		list.add_child(row)


## Marca una zona en la silueta y en la lista, sin avisar.
func select(zone: String) -> void:
	silhouette.selected_zone = zone
	if buttons.has(zone):
		buttons[zone].set_pressed_no_signal(true)


func _choose(zone: String) -> void:
	select(zone)
	zone_chosen.emit(zone)


## Paso F6: zonas con candado.
func locked_zones() -> Array:
	return locks.keys().filter(func(zone: String) -> bool: return locks[zone].button_pressed)


## Paso F6: atrevimiento de 0 (nada) a 1 (a tope).
func boldness() -> float:
	return boldness_slider.value


func _add_random_controls(page: VBoxContainer) -> void:
	var box := HBoxContainer.new()
	var label := Label.new()
	label.text = "Atrevimiento"
	label.tooltip_text = "Cuánto cambia el botón Aleatorio: 0 no cambia nada, 1 llega al máximo"
	box.add_child(label)
	boldness_slider = HSlider.new()
	boldness_slider.min_value = 0.0
	boldness_slider.max_value = 1.0
	boldness_slider.step = 0.05
	boldness_slider.value = 1.0
	boldness_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boldness_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	boldness_slider.tooltip_text = label.tooltip_text
	box.add_child(boldness_slider)
	page.add_child(box)
	repeat_button = Button.new()
	repeat_button.text = "Repetir tirada"
	repeat_button.tooltip_text = "La última tirada de Aleatorio otra vez, con sus mismos candados y atrevimiento"
	repeat_button.disabled = true
	repeat_button.pressed.connect(repeat_requested.emit)
	page.add_child(repeat_button)
	_add_exaggerate_control(page)
	_add_describe_controls(page)


## M41: «Exageración»: aleja (hasta ×2) o acerca (×0) del neutro todos los deslizadores; al soltar vuelve a ×1.
func _add_exaggerate_control(page: VBoxContainer) -> void:
	var box := HBoxContainer.new()
	var label := Label.new()
	label.text = "Exageración"
	label.tooltip_text = "Arrastra: ×2 lleva todos los valores el doble de lejos del neutro, ×0 los deja en el neutro (no mueve Altura ni Complexión; Ctrl+Z lo deshace)"
	box.add_child(label)
	exaggerate_slider = HSlider.new()
	exaggerate_slider.min_value = 0.0
	exaggerate_slider.max_value = 2.0
	exaggerate_slider.step = 0.05
	exaggerate_slider.value = 1.0
	exaggerate_slider.scrollable = false
	exaggerate_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	exaggerate_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	exaggerate_slider.focus_mode = Control.FOCUS_NONE  # solo con el ratón: así todo el arrastre es un cambio
	exaggerate_slider.drag_started.connect(exaggerate_started.emit)
	exaggerate_slider.value_changed.connect(exaggerate_changed.emit)
	exaggerate_slider.drag_ended.connect(func(_changed: bool) -> void:
		exaggerate_ended.emit()
		exaggerate_slider.set_value_no_signal(1.0))
	exaggerate_slider.tooltip_text = label.tooltip_text
	box.add_child(exaggerate_slider)
	page.add_child(box)


## Paso F24: «Describir»: un texto como «mujer alta con cuernos» (palabras de palabras.json).
func _add_describe_controls(page: VBoxContainer) -> void:
	var box := HBoxContainer.new()
	describe_edit = LineEdit.new()
	describe_edit.placeholder_text = "Describir: mujer alta con cuernos"
	describe_edit.tooltip_text = "Palabras como alto, delgado, orco, cuernos o pelo largo cambian el personaje (Ctrl+Z lo deshace)"
	describe_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	describe_edit.text_submitted.connect(describe_requested.emit)
	box.add_child(describe_edit)
	var apply_button := Button.new()
	apply_button.text = "Aplicar"
	apply_button.pressed.connect(func() -> void: describe_requested.emit(describe_edit.text))
	box.add_child(apply_button)
	page.add_child(box)
	describe_notice = Label.new()
	describe_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	describe_notice.visible = false
	page.add_child(describe_notice)
