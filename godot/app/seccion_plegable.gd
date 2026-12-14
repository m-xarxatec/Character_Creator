extends VBoxContainer
# IB.2 (ruta/pasos/IB.2_barra_y_panel.md): una sección plegable del panel de herramienta (diseno/maqueta_v3.md §2):
# cabecera de Tokens.SECCION_ALTO con ▸/▾, título y número de ajustes. Lo de dentro no es suyo: al abrirse lo toma del
# almacén (el Control de esa clave, que crea un panel con sections()) y al cerrarse o soltarse lo devuelve, así cada
# control vive en un solo sitio y conserva sus señales y su Deshacer. Empieza cerrada.
# Uso: var sec := Seccion.new(); sec.setup(clave, "Pies", contenido, almacen); sec.set_open(true)

signal toggled(open: bool)

const Tokens := preload("tema/tokens.gd")
const INDENT := 20

var fixed := false  # IB.7: siempre abierta (make_fixed)
var key := ""
var content: Control  # lo de dentro (del almacén)
var store: Node  # a dónde vuelve al cerrar
var header: Button
var body: MarginContainer
var is_open := false
var section_title := ""


## IB.4: junta filas ya hechas (con sus señales) en una caja de sección. names: el nombre corto de cada fila ("" =
## el suyo); el largo pasa a la ayuda de la etiqueta. Las filas son HBox con la etiqueta primero, o cualquier Control.
static func gather(rows: Array, names: Array = []) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	for i in rows.size():
		var row: Control = rows[i]
		if row == null:
			continue
		if row.get_parent() != null:
			row.reparent(box, false)
		else:
			box.add_child(row)
		var label := row.get_child(0) as Label if row is HBoxContainer and row.get_child_count() > 0 else null
		if label != null:
			label.custom_minimum_size.x = Tokens.FILA_NOMBRE
			label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			var short: String = names[i] if i < names.size() else ""
			if short != "" and short != label.text:
				label.tooltip_text = label.text
				label.mouse_filter = Control.MOUSE_FILTER_PASS
				label.text = short
	return box


## IB.4: reparte los hijos de una lista con subtítulos (Label «Pista») en secciones: lo de antes del primero va a
## first; cada subtítulo de headings cambia de sección y se oculta (la sección ya lleva su título). → {clave: caja}.
static func split(list: Container, first: String, headings: Dictionary) -> Dictionary:
	var groups := {}
	var current := first
	for child: Node in list.get_children():
		if child is Label and headings.has(child.text):
			current = headings[child.text]
			child.hide()
			continue
		if not groups.has(current):
			groups[current] = []
		groups[current].append(child)
	var boxes := {}
	for key: String in groups:
		boxes[key] = gather(groups[key])
	return boxes


func setup(section_key: String, title: String, section_content: Control, content_store: Node) -> void:
	key = section_key
	content = section_content
	store = content_store
	add_theme_constant_override("separation", 0)
	header = Button.new()
	header.theme_type_variation = "CabeceraSeccion"
	header.alignment = HORIZONTAL_ALIGNMENT_LEFT
	header.custom_minimum_size.y = Tokens.SECCION_ALTO
	header.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	header.pressed.connect(func() -> void: set_open(not is_open))
	add_child(header)
	var count := Label.new()
	count.theme_type_variation = "Pista"
	count.text = str(count_items())
	count.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE, Tokens.ESPACIO[1])
	count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(count)
	body = MarginContainer.new()
	body.add_theme_constant_override("margin_left", INDENT)
	body.add_theme_constant_override("margin_bottom", Tokens.ESPACIO[2])
	body.visible = false
	add_child(body)
	var line := HSeparator.new()  # separador de abajo
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(line)
	section_title = title
	_name_header()


## Número de ajustes: lo que diga el contenido (meta "n") o sus filas visibles.
func count_items() -> int:
	if content == null:
		return 0
	if content.has_meta("n"):
		return content.get_meta("n")
	return content.get_children().filter(func(child: Node) -> bool: return child is Control and child.visible).size()


## IB.7: sección fija: abierta, sin cabecera ni sangría; el acordeón no la cierra.
func make_fixed() -> void:
	fixed = true
	set_open(true)
	header.hide()
	body.add_theme_constant_override("margin_left", 0)


func set_open(on: bool) -> void:
	if on == is_open:
		return
	is_open = on
	if on and content != null:
		content.reparent(body, false)
		content.show()
	elif content != null and content.get_parent() == body:
		content.reparent(store, false)
	body.visible = on
	_name_header()
	toggled.emit(on)


## Devuelve el contenido al almacén (al cambiar de parte o de herramienta).
func release() -> void:
	if content != null and is_instance_valid(content) and content.get_parent() == body:
		content.reparent(store, false)
	is_open = false


func _name_header() -> void:
	header.text = ("▾ " if is_open else "▸ ") + section_title

