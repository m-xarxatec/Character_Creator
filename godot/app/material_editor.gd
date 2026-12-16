extends AcceptDialog
# Paso MZ.1: editor de materiales (maqueta: diseno/maqueta_materiales.html, por revisar). Lista de materiales, vista
# previa (esfera o casco felino, girando) y deslizadores: color, brillo y transparencia a la vista; el resto, en «Más»
# (D61 P2). «Guardar» de uno de serie crea una copia propia «(mío)» (MaterialLibrary.set_values); en modo responsable
# (--editar-serie) escribe en materiales.json. En esta versión solo guarda materiales: asignarlos a zonas llega en MZ.4.
# MZ.4: los propios se renombran (campo del nombre) y se borran; «saved» y «deleted» avisan para que las zonas que los
# usan se pinten de nuevo (y una zona que abrió el editor pase al guardado). open(id) abre con ese material elegido.
# Uso: var editor := MaterialEditor.new(); add_child(editor); editor.setup(material_library, pack_library); editor.open()

## MZ.4: se guardó un material (id: el guardado; puede ser la copia «(mío)» de uno de serie).
signal saved(id: String)
## MZ.4: se borró un material propio; replacement: el de serie del que salía.
signal deleted(id: String, replacement: String)

const CasillaColor := preload("casilla_color.gd")  # IB.1: casilla y rueda de color propias
const MaterialLibrary := preload("../addons/creador/material_library.gd")
const PieceShader := preload("../addons/creador/piece_shader.gd")
const MaterialPattern := preload("../addons/creador/material_pattern.gd")  # M27
const MAIN := ["color", "brillo_tamano", "brillo_fuerza", "transparencia"]
const MORE := ["metal", "borde", "emision", "suavidad", "capas", "pelo_largo", "pelo_densidad",  # MZ.7: pelaje
	"textura", "textura_fuerza", "textura_tamano"]  # M27
const NAMES := {"color": "Color", "brillo_tamano": "Tamaño del brillo", "brillo_fuerza": "Fuerza del brillo",
	"transparencia": "Transparencia", "metal": "Metal", "borde": "Borde de luz", "emision": "Emisión", "suavidad": "Suavidad",
	"capas": "Capas de pelo", "pelo_largo": "Largo del pelo", "pelo_densidad": "Densidad del pelo",
	"textura": "Textura", "textura_fuerza": "Fuerza de la textura", "textura_tamano": "Tamaño de la textura"}
const HELP := {"brillo_tamano": "Lo grande que es el reflejo de la luz", "brillo_fuerza": "Lo fuerte que es ese reflejo",
	"transparencia": "Cuánto se ve a través (gasa, cristal)", "metal": "Reflejo en franjas que se mueve al girar",
	"borde": "Luz en el contorno", "emision": "Brilla sin luz (neón)", "suavidad": "Paso suave de la luz a la sombra",
	"capas": "Pelo con volumen: cuántas capas (0, sin volumen; cada capa cuesta)", "pelo_largo": "Lo largo que es el pelo",
	"pelo_densidad": "Pelos más finos y juntos", "textura": "Dibujo en el material: trama de tela, metal rayado o escamas",
	"textura_fuerza": "Lo marcado que se ve el dibujo", "textura_tamano": "Lo grande que es cada hilo, raya o escama"}
const PREVIEW := Vector2i(300, 300)
const PREVIEW_SMALL := 220  # IB.4: dentro del panel de 300 px
## IB.4: nombres cortos de §3.2 (el largo, en la ayuda de la etiqueta).
const SHORT := {"brillo_tamano": "Brillo", "brillo_fuerza": "Fuerza", "transparencia": "Transparente", "borde": "Borde",
	"capas": "Capas", "pelo_largo": "Largo", "pelo_densidad": "Densidad", "textura_fuerza": "Fuerza", "textura_tamano": "Tamaño"}
const Seccion := preload("seccion_plegable.gd")
const HELMET := ["claude_cascos_felinos_v2", "casco_felino_v2"]
const TURN_SPEED := 0.4  # radianes por segundo

var library: MaterialLibrary
var packs  # PackLibrary, para la pieza de la vista previa
var current := ""
var working := {}  # los valores que se están editando
var list: ItemList
var controls := {}  # parámetro → HSlider o CasillaColor
var more_box: VBoxContainer
var mode_label: Label
var preview_port: SubViewport
var preview_root: Node3D
var preview_material: ShaderMaterial
var shape_option: OptionButton
var restore_button: Button
var name_edit: LineEdit  # MZ.4: el nombre; solo se cambia en los propios
var delete_button: Button  # MZ.4
var import_dialog: FileDialog  # M61a
var sectioned := false  # IB.4: el contenido está en la herramienta Materiales; open() ya no abre el diálogo
var preview_box: Control  # IB.4: vista previa y su forma
var buttons_row: Control  # IB.4: nombre, Borrar, Volver al de serie, Duplicar, Importar… y Guardar


func setup(materials: MaterialLibrary, pack_library) -> void:
	library = materials
	packs = pack_library
	title = "Materiales"
	ok_button_text = "Cerrar"
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	list = ItemList.new()
	list.custom_minimum_size = Vector2(190, PREVIEW.y)
	list.item_selected.connect(func(index: int) -> void: select(list.get_item_metadata(index)))
	row.add_child(list)
	preview_box = _preview()
	row.add_child(preview_box)
	row.add_child(_sliders())
	var column := VBoxContainer.new()
	column.add_child(row)
	mode_label = Label.new()
	mode_label.theme_type_variation = "Pista"
	mode_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # la frase larga ensanchaba el panel
	column.add_child(mode_label)
	buttons_row = _buttons()
	column.add_child(buttons_row)
	add_child(column)


func open(id := "") -> void:
	refresh_list()
	if library.has(id):
		select(id)
	elif current == "" or not library.has(current):
		select(library.ids()[0] if not library.ids().is_empty() else "")
	mode_label.text = "Modo responsable: «Guardar» escribe los materiales de serie (materiales.json)" if library.edit_builtin \
		else "Los de serie no cambian: al guardar uno, se crea una copia tuya «(mío)»."
	if not sectioned:
		popup_centered()


## IB.4: [[clave, título, caja], …] de la herramienta Materiales (diseno/maqueta_v3.md §3.2): una sola lista (de serie
## y tuyos, estos con «·»; la maqueta las separa), las acciones y los deslizadores por grupos; la vista previa, más pequeña. Desde aquí no es diálogo.
func sections() -> Array:
	sectioned = true
	list.custom_minimum_size = Vector2(0, 180)
	var flow := HFlowContainer.new()
	for child: Node in buttons_row.get_children():
		child.reparent(flow, false)
	name_edit.custom_minimum_size.x = 0
	name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var preview: Control = preview_box.get_child(0)
	preview.custom_minimum_size = Vector2(PREVIEW_SMALL, PREVIEW_SMALL)
	preview.stretch = true
	var rows := func(names: Array) -> Array: return names.map(func(name: String) -> Control: return controls[name].get_parent())
	var shorts := func(names: Array) -> Array: return names.map(func(name: String) -> String: return SHORT.get(name, ""))
	var found := [["materiales/Biblioteca/lista", "", Seccion.gather([list])],
		["materiales/Biblioteca/acciones", "", Seccion.gather([flow, mode_label])]]
	for group: Array in [["principal", MAIN], ["mas", ["metal", "borde", "emision", "suavidad"]],
			["pelaje", ["capas", "pelo_largo", "pelo_densidad"]], ["textura", ["textura", "textura_fuerza", "textura_tamano"]]]:
		found.append(["materiales/Editar/" + group[0], "", Seccion.gather(rows.call(group[1]), shorts.call(group[1]))])
	found.append_array([
		["materiales/Editar/vista_previa", "", Seccion.gather([preview_box])]])
	open()
	return found


func refresh_list() -> void:
	list.clear()
	for id: String in library.ids():
		var index := list.add_item(library.material_name(id) + ("  ·" if library.is_own(id) else ""))
		list.set_item_metadata(index, id)
		if id == current:
			list.select(index)


func select(id: String) -> void:
	current = id
	working = library.values(id)
	_show_values()
	if name_edit != null:  # MZ.4
		name_edit.text = library.material_name(id)
		name_edit.editable = library.is_own(id)
		delete_button.disabled = not library.is_own(id)
	for index in list.item_count:
		if list.get_item_metadata(index) == id:
			list.select(index)


## M61a: importa los materiales de un .json como propios y elige el primero. Devuelve los ids nuevos.
func import_file(path: String) -> Array:
	var result := library.import_file(path)
	var ids: Array = result["ids"]
	if not ids.is_empty():
		current = ids[0]
		refresh_list()
		select(ids[0])
		saved.emit(ids[0])
	mode_label.text = ("Importados %d material(es)." % ids.size()) if not (result["warnings"] as Array).size() \
		else "Importar: " + "; ".join(result["warnings"])
	return ids


## Guarda lo editado. Devuelve el id guardado ("" si no se pudo).
func save() -> String:
	var saved_id := library.set_values(current, working)
	if saved_id != "":
		current = saved_id
		refresh_list()
		select(saved_id)
		saved.emit(saved_id)
	return saved_id


## MZ.4: cambia el nombre de uno propio. false si es de serie o el nombre está vacío.
func rename(new_name: String) -> bool:
	if not library.rename_own(current, new_name):
		return false
	refresh_list()
	saved.emit(current)
	return true


## MZ.4: borra uno propio y elige el de serie del que salía. Devuelve ese id ("" si no se borró).
func delete_current() -> String:
	var gone := current
	var replacement := library.delete_own(gone)
	if replacement == "":
		return ""
	refresh_list()
	select(replacement)
	deleted.emit(gone, replacement)
	return replacement


func duplicate_current() -> String:
	var copy := library.duplicate_material(current)
	if copy != "":
		library.set_values(copy, working)
		refresh_list()
		select(copy)
	return copy


## Vuelve a los valores de serie: los del material del que sale (si es propio) o los guardados (si es de serie).
func restore() -> void:
	var base: String = library.materials[current]["de"] if library.is_own(current) else current
	working = library.values(base)
	_show_values()
	_apply_preview()


func set_value(name: String, value: Variant) -> void:
	working[name] = value
	_apply_preview()


func _preview() -> Control:
	var box := VBoxContainer.new()
	var container := SubViewportContainer.new()
	container.custom_minimum_size = PREVIEW
	preview_port = SubViewport.new()
	preview_port.size = PREVIEW
	preview_port.own_world_3d = true
	preview_port.transparent_bg = true
	container.add_child(preview_port)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-40, 30, 0)
	preview_port.add_child(light)
	var camera := Camera3D.new()
	camera.position = Vector3(0, 0, 3.0)
	camera.fov = 35.0
	preview_port.add_child(camera)
	preview_root = Node3D.new()
	preview_port.add_child(preview_root)
	preview_material = ShaderMaterial.new()
	preview_material.shader = PieceShader.get_shader(true)
	box.add_child(container)
	shape_option = OptionButton.new()
	shape_option.tooltip_text = "Forma sobre la que se ve el material"
	shape_option.add_item("Esfera")
	shape_option.add_item("Casco felino")
	shape_option.item_selected.connect(func(_index: int) -> void: _build_preview())
	box.add_child(shape_option)
	_build_preview()
	return box


func _build_preview() -> void:
	for child in preview_root.get_children():
		child.queue_free()
	if shape_option.selected == 1 and packs != null:
		var helmet: Node3D = packs.load_piece(HELMET[0], HELMET[1])
		if helmet != null:
			preview_root.add_child(helmet)
			var bounds := AABB()
			for mesh: MeshInstance3D in helmet.find_children("*", "MeshInstance3D", true, false):
				mesh.material_override = preview_material
				bounds = mesh.get_aabb() if bounds.size == Vector3.ZERO else bounds.merge(mesh.get_aabb())
			var scale := 1.4 / maxf(bounds.get_longest_axis_size(), 0.01)
			helmet.scale = Vector3.ONE * scale
			helmet.position = -bounds.get_center() * scale
			_apply_preview()
			return
	var sphere := MeshInstance3D.new()
	var ball := SphereMesh.new()  # M27: de 30 cm, como una pieza (la textura se mide en metros de la malla)
	ball.radius = 0.15
	ball.height = 0.3
	sphere.mesh = ball
	sphere.scale = Vector3.ONE / 0.3
	sphere.material_override = preview_material
	preview_root.add_child(sphere)
	_apply_preview()


## Todas las zonas con el material que se edita (la vista previa no distingue zonas).
func _apply_preview() -> void:
	var color: Color = working.get("color", Color(0.8, 0.8, 0.8))  # dato 3D: color base del material
	var values := MaterialLibrary.to_shader(working)
	var transparent := MaterialLibrary.is_transparent(working)
	preview_material.shader = PieceShader.get_shader(true, transparent)
	for zone in PieceShader.ZONES:
		PieceShader.set_zone(preview_material, zone, color, values)
	preview_material.set_shader_parameter("skin_color", color)
	preview_material.set_shader_parameter("garment_color", color)


func _process(delta: float) -> void:
	if visible and preview_root != null:
		preview_root.rotate_y(delta * TURN_SPEED)


func _sliders() -> Control:
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 280
	for name: String in MAIN:
		_add_control(name, box)
	var more_button := Button.new()
	more_button.text = "Más ▸"
	more_button.theme_type_variation = "BotonFantasma"
	more_button.toggle_mode = true
	box.add_child(more_button)
	more_box = VBoxContainer.new()
	more_box.visible = false
	more_button.toggled.connect(func(on: bool) -> void:
		more_box.visible = on
		more_button.text = "Más ▾" if on else "Más ▸")
	for name: String in MORE:
		_add_control(name, more_box)
	box.add_child(more_box)
	return box


func _add_control(name: String, parent: Container) -> void:
	var line := HBoxContainer.new()
	var label := Label.new()
	label.text = NAMES[name]
	label.custom_minimum_size.x = 130
	line.add_child(label)
	var control: Control
	if name == "textura":  # M27: una lista con los nombres de MaterialPattern.KINDS
		var option := OptionButton.new()
		for kind: String in MaterialPattern.KINDS:
			option.add_item(kind)
		option.tooltip_text = HELP[name]
		option.item_selected.connect(func(index: int) -> void: set_value(name, float(index)))
		control = option
	elif name == "color":
		var button := CasillaColor.new()
		button.edit_alpha = false
		button.tooltip_text = "Color del material"
		button.color_changed.connect(func(color: Color) -> void: set_value(name, color))
		control = button
	else:
		var slider := HSlider.new()
		var limits: Dictionary = library.parameters.get(name, {"min": 0.0, "max": 1.0})
		slider.min_value = limits.get("min", 0.0)
		slider.max_value = limits.get("max", 1.0)
		slider.step = 1.0 if name == "capas" else 0.01
		slider.scrollable = false
		slider.tooltip_text = HELP.get(name, "")
		slider.value_changed.connect(func(value: float) -> void: set_value(name, value))
		control = slider
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls[name] = control
	line.add_child(control)
	parent.add_child(line)


func _show_values() -> void:
	for name: String in controls:
		if not working.has(name):
			continue
		if controls[name] is CasillaColor:
			controls[name].color = working[name]
		elif controls[name] is OptionButton:  # M27
			controls[name].select(roundi(working[name]))
		else:
			controls[name].set_value_no_signal(working[name])
	_apply_preview()


func _buttons() -> Control:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	name_edit = LineEdit.new()  # MZ.4
	name_edit.custom_minimum_size.x = 180
	name_edit.tooltip_text = "Nombre (solo en los tuyos); Intro para cambiarlo"
	name_edit.text_submitted.connect(func(text: String) -> void: rename(text))
	row.add_child(name_edit)
	delete_button = Button.new()
	delete_button.text = "Borrar"
	delete_button.tooltip_text = "Borra este material tuyo; las zonas que lo usan vuelven al de serie"
	delete_button.pressed.connect(func() -> void: delete_current())
	row.add_child(delete_button)
	restore_button = Button.new()
	restore_button.text = "Volver al de serie"
	restore_button.pressed.connect(restore)
	row.add_child(restore_button)
	var copy_button := Button.new()
	copy_button.text = "Duplicar"
	copy_button.pressed.connect(func() -> void: duplicate_current())
	row.add_child(copy_button)
	var import_button := Button.new()  # M61a
	import_button.text = "Importar…"
	import_button.tooltip_text = "Añade a tus materiales los de un archivo .json de materiales (el de otra persona)"
	import_button.pressed.connect(func() -> void: import_dialog.popup_centered_ratio(0.6))
	row.add_child(import_button)
	import_dialog = FileDialog.new()
	import_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	import_dialog.access = FileDialog.ACCESS_FILESYSTEM
	import_dialog.filters = PackedStringArray(["*.json ; Materiales"])
	import_dialog.title = "Importar materiales"
	import_dialog.file_selected.connect(func(path: String) -> void: import_file(path))
	add_child(import_dialog)
	var save_button := Button.new()
	save_button.text = "Guardar"
	save_button.pressed.connect(func() -> void: save())
	row.add_child(save_button)
	return row
