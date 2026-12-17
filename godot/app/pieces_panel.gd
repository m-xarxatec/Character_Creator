extends ScrollContainer
# Paso AB.13: pestañas Pelo, Ropa y Accesorios (AB.11). Una fila por pieza de ese tipo (packs que siguen al cuerpo): un clic la pone o la
# quita (body_view.set_piece: una por ranura, así que poner una puede quitar otra) y su color. Autor y licencia no se
# enseñan aquí: van solo en el panel de Créditos (D45, paso AB.13b).
# Paso 13.1b: las filas de accesorio llevan «Colocar» (solo con la pieza puesta): abre debajo una PlaceRow, una a la vez;
# quitar la pieza o cambiar de pestaña la cierra. Con la fila abierta, el botón dice «Aplicar».
# Paso MZ.4 (maqueta: diseno/maqueta_zonas.html, por revisar): las piezas con «zonas» llevan «Zonas ▸» (solo puestas):
# abre debajo una fila por zona con su color, su material (de serie o propio, «·») y «Editar» (edit_material).
# M15 (ruta/pasos/M15_largo_prendas.md): las prendas con «largos» llevan «Largo ▸» (solo puestas): abre debajo un
# deslizador por largo (manga, pernera o falda; 1 = el de la prenda). Se recorta al soltarlo (o con el teclado).
# M71b (ruta/pasos/M71b_alargar_prenda.md): el deslizador llega a 2: más larga que la prenda (hasta muñeca o tobillo).
# M71a: y la casilla «Dobladillo» (la cara de dentro de la tela junto al borde cortado).
# M17 (ruta/pasos/M17_assets_deslizadores.md): las piezas con «categoria» que da ajustes (categorias.json) llevan
# «Ajustar ▸» (solo puestas): tamaño, altura y delante/detrás, como «Largo ▸». Cada cambio entra en Deshacer.
# M22 (ruta/pasos/M22_pelo_colores.md): los peinados llevan «Colores ▸» (solo puestos): segundo color, modo (un color,
# puntas, degradado, mechas), Dónde y Suavidad, en vivo. Un selector abierto o un arrastre es un cambio de Deshacer.
# M16: con editor (BodyEditor), poner, quitar y cada largo son un cambio de Deshacer (las piezas las vigila main.gd).
# M78: la pestaña Accesorios lleva «Importar pieza…» (PieceImport del núcleo): elige un .glb, lo guarda como pack propio,
# relee los packs y rehace las filas. Un archivo que no vale avisa con el motivo y no cambia nada.
# D4 (ruta/pasos/D4_equipar_taller.md): al final de Accesorios, el apartado «Taller» con las piezas guardadas en el
# Taller (por su carpeta, PackLibrary.is_workshop), por nombre; no salen en la lista general. reload_packs() lo rehace
# al guardar o borrar en el Taller: las puestas vuelven a ponerse con su malla nueva, en su hueso y sitio.
# M61c (ruta/pasos/M61c_pintar_zonas.md): en «Zonas ▾» de una pieza que se puede pintar (body_view.can_paint_zones),
# la fila «Pintar» (arrastrar sobre la pieza pinta la zona elegida; Esc acaba), la zona, «Tamaño» y «Zona nueva». Cada
# trazo es un cambio de Deshacer (body_view.zone_stroke).
# Uso: panel.setup(body_view, "pelo", editor)

## MZ.4: «Editar» de una zona: abrir el editor de materiales con el suyo.
signal edit_material(key: String, code: int)

const CasillaColor := preload("casilla_color.gd")  # IB.1: casilla y rueda de color propias
const BodyMaterial := preload("../addons/creador/body_material.gd")
const Tokens := preload("tema/tokens.gd")  # I2
const PlaceRow := preload("place_row.gd")
const GarmentLength := preload("../addons/creador/garment_length.gd")  # M15
const LENGTH_NAMES := {"manga": "Manga", "pernera": "Pernera", "falda": "Falda"}
const PieceAdjust := preload("../addons/creador/piece_adjust.gd")  # M17
const RigidPiece := preload("../addons/creador/rigid_piece.gd")  # F73
const ADJUST_NAMES := {"tamano": "Tamaño", "alto": "Altura", "adelante": "Delante / detrás", "largo": "Largo"}
const HairColors := preload("../addons/creador/hair_colors.gd")  # M22
const PieceImport := preload("../addons/creador/piece_import.gd")  # M78
const Platform := preload("platform.gd")
const Seccion := preload("seccion_plegable.gd")  # IB.4
const AssetStore := preload("../addons/creador/taller_assets/asset_store.gd")  # D4
const WORKSHOP_HINT := "Guarda una pieza en el Taller para verla aquí"
const IMPORT_SIZE := 0.9  # M78: el lado mayor de la pieza importada mide 0,9 m (Colocar y Ajustar la afinan)
const IMPORT_BONE := "socket_hand_r"  # M78: se engancha a la mano derecha; «Colocar» la mueve
## IB.4: sección de cada cosa, por tipo de pieza (diseno/maqueta_v3.md §3.2 y §4.1).
const SECTION_KEYS := {
	"pelo": {"puestas": "pelo/Peinado/peinados", "colores": "pelo/Color/color", "zonas": "pelo/Material/material"},
	"ropa": {"puestas": "ropa/Prendas/puestas", "largo": "ropa/Largo/largo", "zonas": "ropa/Material/zona"},
	"accesorio": {"puestas": "extras/Piezas/puestas", "colocar": "extras/Colocar/sitio", "zonas": "extras/Material/material",
		"importar": "extras/Importar/importar"}}
const EMPTY_HINT := "Ponte una pieza para ajustarla aquí"
const NAME_MARGIN := 100  # IB.4: márgenes, sangría y casilla de color de una fila de pieza
const HAIR_MODE_NAMES := ["Un color", "Puntas", "Degradado", "Mechas"]  # en el orden de HairColors.MODES

var view: SubViewportContainer  # BodyView
var editor  # M16: BodyEditor, o null (sin Deshacer)
var piece_type := ""
var list := VBoxContainer.new()
var buttons := {}  # "pack/pieza" → Button
var pickers := {}  # "pack/pieza" → CasillaColor
var place_buttons := {}  # paso 13.1b: "pack/pieza" → Button «Colocar» (solo accesorios)
var place_row: PlaceRow  # la abierta, o null
var placing := ""  # su "pack/pieza"
var zone_buttons := {}  # MZ.4: "pack/pieza" → Button «Zonas»
var zone_boxes := {}  # MZ.4: "pack/pieza" → VBoxContainer con sus zonas (solo las abiertas)
var length_buttons := {}  # M15: "pack/pieza" → Button «Largo»
var length_boxes := {}  # M15: "pack/pieza" → VBoxContainer con sus deslizadores (solo las abiertas)
var adjust_buttons := {}  # M17: "pack/pieza" → Button «Ajustar»
var adjust_boxes := {}  # M17: "pack/pieza" → VBoxContainer con sus deslizadores (solo las abiertas)
var color_buttons := {}  # M22: "pack/pieza" → Button «Colores» (peinados)
var color_boxes := {}  # M22: "pack/pieza" → VBoxContainer con sus controles (solo los abiertos)
var sectioned := false  # IB.4: los desplegables van en secciones (Material, Largo, Colocar, Color), no bajo la fila
var section_boxes := {}  # IB.4: tipo de desplegable → VBoxContainer de su sección
var blocks := {}  # IB.4: "tipo|pack/pieza" → VBoxContainer con el nombre de la pieza y lo suyo
var import_button: Button  # M78
var painting := ""  # M61c: "pack/pieza" con el pincel puesto ("" = ninguno)
var brush_codes := {}  # M61c: "pack/pieza" → zona elegida para pintar
var brush_radius := 8.0  # M61c: px del mapa de zonas


func _init() -> void:
	horizontal_scroll_mode = SCROLL_MODE_DISABLED
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	add_child(list)
	visibility_changed.connect(func() -> void:  # paso 13.1b: al cambiar de pestaña, sin gizmo
		if not is_visible_in_tree():
			_close_place())


func setup(body_view: SubViewportContainer, type: String, body_editor = null) -> void:
	view = body_view
	editor = body_editor
	piece_type = type
	if view.library == null:
		return
	if type_has_workshop() and AssetStore.new().upgrade_old() > 0:  # D4 (P1): las de antes de TA.6, una vez
		view.rescan_packs()
	_fill()
	view.pieces_changed.connect(refresh)
	view.zone_stroke.connect(_on_zone_stroke)  # M61c


func _fill() -> void:
	if type_has_import() and not (sectioned and is_instance_valid(import_button)):  # IB.4: el de su sección se queda
		import_button = Button.new()
		import_button.name = "ImportarPieza"
		import_button.text = "Importar pieza…"
		import_button.tooltip_text = "Trae un objeto .glb propio como accesorio"
		import_button.pressed.connect(_ask_import)
		list.add_child(import_button)
	var workshop: Array[Dictionary] = []
	for card: Dictionary in view.library.pieces(piece_type, view.SPECIES):
		if view.library.is_workshop(card["pack"]):  # D4: van en su apartado
			workshop.append(card)
		elif card["sigue_al_cuerpo"] or RigidPiece.is_rigid(card):  # pasos AB.11 y F73: también los accesorios rígidos con archivo
			_add_row(card)
	if buttons.is_empty():
		list.add_child(_hint("Todavía no hay piezas de este tipo."))
	if type_has_workshop():
		_fill_workshop(workshop)


func type_has_workshop() -> bool:
	return piece_type == "accesorio" and Platform.can("packs_usuario")


## D4: el título «Taller» (siempre) y sus piezas por nombre, o la pista si no hay ninguna.
func _fill_workshop(cards: Array[Dictionary]) -> void:
	var title := Label.new()
	title.name = "Taller"
	title.text = "Taller"
	title.theme_type_variation = "TituloZona"
	list.add_child(title)
	cards.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["nombre"].naturalnocasecmp_to(b["nombre"]) < 0)
	for card: Dictionary in cards:
		_add_row(card)
	if cards.is_empty():
		list.add_child(_hint(WORKSHOP_HINT))


func _hint(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = "Pista"
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # IB.4: cabe en el panel
	return label


func type_has_import() -> bool:
	return piece_type == "accesorio" and Platform.can("importar_pieza") and Platform.can("packs_usuario")


func _ask_import() -> void:
	var dialog := FileDialog.new()
	dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.filters = PackedStringArray(["*.glb ; Objeto 3D (.glb)"])
	dialog.title = "Importar pieza"
	dialog.file_selected.connect(import_piece)
	dialog.visibility_changed.connect(func() -> void: if not dialog.visible: dialog.queue_free())
	add_child(dialog)
	dialog.popup_centered_ratio(0.6)


## M78: importa un .glb como accesorio propio con lo del núcleo. Devuelve el error ("" si fue bien); avisa con un diálogo.
func import_piece(path: String) -> String:
	var read := PieceImport.read(path)
	if read["error"] != "":
		return _import_told("No se pudo importar", "El archivo no vale: %s." % read["error"], read["error"])
	var parts := PieceImport.fit(read["partes"], PieceImport.scale_for(read["caja"], IMPORT_SIZE))
	var meta := {"nombre": path.get_file().get_basename().left(PieceImport.NAME_MAX).strip_edges(), "autor": "",
		"origen": "", "especie": view.SPECIES, "hueso": IMPORT_BONE}
	if meta["nombre"] == "":
		meta["nombre"] = "Pieza importada"
	var saved := PieceImport.save(parts, meta, view.library.USER_ROOT)
	if saved["error"] != "":
		return _import_told("No se pudo importar", "No se pudo guardar: %s." % saved["error"], saved["error"])
	reload_packs()
	var text := "Se añadió «%s» a Accesorios. Actívala y usa «Colocar» para moverla." % meta["nombre"]
	if not read["avisos"].is_empty():
		text += "\n\nAvisos: " + "; ".join(read["avisos"])
	_import_told("Pieza importada", text, "")
	return ""


## M78 y D4: relee los packs y rehace las filas. Las piezas del Taller puestas se vuelven a poner (su malla puede haber
## cambiado) en su hueso y sitio; las que ya no están se quitan.
func reload_packs() -> void:
	_close_place()
	var held := {}
	for key: String in view.accessories.keys():
		if view.library.is_workshop(key.get_base_dir()):
			held[key] = [String(view.accessories[key].bone_name), RigidPiece.get_place(view.accessories[key])]
			view.set_piece(key.get_base_dir(), key.get_file(), false)
	view.rescan_packs()
	for key: String in held:
		if view.set_piece(key.get_base_dir(), key.get_file(), true):
			RigidPiece.set_place(view.accessories[key], held[key][0], held[key][1])
	for child in list.get_children():
		child.free()
	for block: Control in blocks.values():  # IB.4
		block.free()
	blocks.clear()
	for dict: Dictionary in [buttons, pickers, place_buttons, zone_buttons, zone_boxes, length_buttons, length_boxes,
			adjust_buttons, adjust_boxes, color_buttons, color_boxes]:
		dict.clear()
	_fill()
	if sectioned:
		_hide_row_buttons()
		_fit_names()
	refresh()


func _import_told(title: String, text: String, error: String) -> String:
	var box := AcceptDialog.new()
	box.title = title
	box.dialog_text = text
	box.visibility_changed.connect(func() -> void: if not box.visible: box.queue_free())
	add_child(box)
	box.popup_centered()
	return error


func _add_row(card: Dictionary) -> void:
	var key: String = card["pack"].path_join(card["id"])
	var row := HFlowContainer.new()  # I2: los botones «▸» bajan de línea si no caben
	var button := Button.new()
	button.toggle_mode = true
	button.text = card["nombre"]
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # I2: un nombre largo baja de línea, no ensancha la columna
	button.custom_minimum_size.x = Tokens.NOMBRE_PIEZA
	button.tooltip_text = "Poner o quitar: " + card["nombre"]
	button.toggled.connect(func(on: bool) -> void:
		_recorded(func() -> void:
			view.set_piece(card["pack"], card["id"], on)
			_paint(key)))
	row.add_child(button)
	var picker := CasillaColor.new()
	picker.custom_minimum_size = Vector2(36, 0)
	picker.edit_alpha = false
	picker.tooltip_text = "Color de la pieza"
	_grab(picker)  # M72: arrastrar el color es un solo cambio de Deshacer
	picker.color_changed.connect(func(_color: Color) -> void:
		picker.set_meta("elegido", true)
		_recorded(func() -> void: _paint(key)))
	row.add_child(picker)
	if piece_type == "accesorio":
		_add_place_button(row, key)
	if card.has("zonas"):  # MZ.4
		var zones_button := Button.new()
		zones_button.toggle_mode = true
		zones_button.text = "Zonas ▸"
		zones_button.theme_type_variation = "BotonFantasma"
		zones_button.tooltip_text = "Color y material de cada parte"
		zones_button.disabled = not view.is_on(key)
		zones_button.toggled.connect(func(on: bool) -> void: show_zones(key, on))
		row.add_child(zones_button)
		zone_buttons[key] = zones_button
	if not GarmentLength.kinds_of(card).is_empty():  # M15
		var length_button := Button.new()
		length_button.toggle_mode = true
		length_button.text = "Largo ▸"
		length_button.theme_type_variation = "BotonFantasma"
		length_button.tooltip_text = "Largo de manga, pernera o falda"
		length_button.disabled = not view.is_on(key)
		length_button.toggled.connect(func(on: bool) -> void: show_lengths(key, on))
		row.add_child(length_button)
		length_buttons[key] = length_button
	if not PieceAdjust.sliders_of(card).is_empty():  # M17
		var adjust_button := Button.new()
		adjust_button.toggle_mode = true
		adjust_button.text = "Ajustar ▸"
		adjust_button.theme_type_variation = "BotonFantasma"
		adjust_button.tooltip_text = "Tamaño y posición"
		adjust_button.disabled = not view.is_on(key)
		adjust_button.toggled.connect(func(on: bool) -> void: show_adjust(key, on))
		row.add_child(adjust_button)
		adjust_buttons[key] = adjust_button
	if card["ranura"] == "pelo":  # M22
		var colors_button := Button.new()
		colors_button.toggle_mode = true
		colors_button.text = "Colores ▸"
		colors_button.theme_type_variation = "BotonFantasma"
		colors_button.tooltip_text = "Puntas, degradado o mechas de otro color"
		colors_button.disabled = view.hair_colors_of(key).is_empty()
		colors_button.toggled.connect(func(on: bool) -> void: show_hair_colors(key, on))
		row.add_child(colors_button)
		color_buttons[key] = colors_button
	list.add_child(row)
	buttons[key] = button
	pickers[key] = picker


func _add_place_button(row: Container, key: String) -> void:
	var button := Button.new()
	button.toggle_mode = true
	button.text = "Colocar"
	button.tooltip_text = "Elegir su hueso y moverla, girarla o escalarla"
	button.disabled = not view.accessories.has(key)
	button.toggled.connect(func(on: bool) -> void:
		_close_place()
		if on:
			_open_place(key))
	row.add_child(button)
	place_buttons[key] = button


func _open_place(key: String) -> void:
	placing = key
	place_buttons[key].set_pressed_no_signal(true)
	place_buttons[key].text = "Aplicar"
	place_row = PlaceRow.new()
	if sectioned:  # IB.4: bajo su botón, en Extras › Colocar
		var block: Control = place_buttons[key].get_parent()
		block.add_child(place_row)
		block.move_child(place_row, place_buttons[key].get_index() + 1)
	else:
		list.add_child(place_row)
		list.move_child(place_row, place_buttons[key].get_parent().get_index() + 1)
	place_row.setup(view, key, editor)


## IB.4: cierra «Colocar» (main.gd, al cambiar de herramienta).
func close_place() -> void:
	_close_place()


func _close_place() -> void:
	if place_row == null:
		return
	place_buttons[placing].set_pressed_no_signal(false)
	place_buttons[placing].text = "Colocar"
	place_row.close()
	place_row.get_parent().remove_child(place_row)
	place_row.queue_free()
	place_row = null


## Pone el color elegido en la pieza, si está puesta; si aún no se ha elegido, el selector toma el de la pieza.
func _paint(key: String) -> void:
	if not view.is_on(key):
		return
	var picker: CasillaColor = pickers[key]
	if not picker.has_meta("elegido"):  # aún sin elegir: el selector enseña el color de partida de la pieza
		picker.color = view.piece_color(key)
		return
	view.set_piece_color(key, picker.color)
	if zone_boxes.has(key):  # MZ.4: la zona 0 es el color de la pieza
		show_zones(key, true)


## I2: un solo submenú «▸» abierto en la pestaña: al abrir uno se cierran los demás (de esta pieza y de las otras).
func _close_other_submenus(opening: String, key: String) -> void:
	if sectioned:  # IB.4: en sus secciones se ven todos los de las piezas puestas
		return
	var kinds := {"show_zones": zone_boxes, "show_lengths": length_boxes, "show_adjust": adjust_boxes,
		"show_hair_colors": color_boxes}
	for fn: String in kinds:
		for other: String in kinds[fn].keys():
			if fn != opening or other != key:
				call(fn, other, false)


## MZ.4: abre (o vuelve a hacer) o cierra la lista de zonas de una pieza puesta, debajo de su fila.
func show_zones(key: String, on: bool) -> void:
	if zone_boxes.has(key):
		zone_boxes[key].queue_free()
		zone_boxes[key].get_parent().remove_child(zone_boxes[key])
		zone_boxes.erase(key)
	zone_buttons[key].set_pressed_no_signal(on and view.is_on(key))
	zone_buttons[key].text = "Zonas ▾" if zone_buttons[key].button_pressed else "Zonas ▸"
	if not zone_buttons[key].button_pressed:
		if painting == key:  # M61c: cerrar sus zonas (o quitar la pieza) apaga el pincel
			_stop_painting()
		return
	_close_other_submenus("show_zones", key)
	var box := VBoxContainer.new()
	var zones: Dictionary = view.zones_of(key)
	var codes := zones.keys()
	codes.sort()
	for code: int in codes:
		box.add_child(_zone_row(key, code, zones[code]))
	if view.can_paint_zones(key):  # M61c
		box.add_child(_paint_row(key, zones, codes))
	_put_box("zonas", key, box)
	zone_boxes[key] = box


## M15: abre o cierra los deslizadores de largo de una pieza puesta, debajo de su fila.
func show_lengths(key: String, on: bool) -> void:
	if length_boxes.has(key):
		length_boxes[key].queue_free()
		length_boxes[key].get_parent().remove_child(length_boxes[key])
		length_boxes.erase(key)
	length_buttons[key].set_pressed_no_signal(on and view.is_on(key))
	length_buttons[key].text = "Largo ▾" if length_buttons[key].button_pressed else "Largo ▸"
	if not length_buttons[key].button_pressed:
		return
	_close_other_submenus("show_lengths", key)
	var box := VBoxContainer.new()
	var lengths: Dictionary = view.lengths_of(key)
	for kind: String in lengths:
		box.add_child(_length_row(key, kind, lengths[kind]))
	box.add_child(_hem_row(key))  # M71a
	_put_box("largo", key, box)
	length_boxes[key] = box


## M15: «Manga» y su deslizador; recorta al soltarlo (arrastrando, cada paso tardaría) o con cada tecla.
func _length_row(key: String, kind: String, value: float) -> Control:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = "    " + LENGTH_NAMES[kind]
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(label)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = GarmentLength.MAX_VALUE  # M71b: de 1 a 2, más larga que la prenda
	slider.step = 0.01
	slider.value = value
	slider.size_flags_horizontal = SIZE_EXPAND_FILL
	slider.tooltip_text = "Más corto a la izquierda; en el centro, el largo de la prenda; a la derecha, más largo " \
		+ "(hasta la muñeca o el tobillo)"
	slider.drag_started.connect(func() -> void: slider.set_meta("arrastrando", true))
	slider.drag_ended.connect(func(_changed: bool) -> void:
		slider.remove_meta("arrastrando")
		_recorded(func() -> void: view.set_piece_length(key, kind, slider.value)))
	slider.value_changed.connect(func(new_value: float) -> void:
		if not slider.has_meta("arrastrando"):
			_recorded(func() -> void: view.set_piece_length(key, kind, new_value)))
	row.add_child(slider)
	return row


## M71a: casilla «Dobladillo» (la cara de dentro de la tela junto al borde cortado; su ayuda, en ayuda_interfaz.csv).
func _hem_row(key: String) -> Control:
	var row := MarginContainer.new()
	row.add_theme_constant_override("margin_left", Tokens.ESPACIO[3])
	var check := CheckBox.new()
	check.text = "Dobladillo"
	check.button_pressed = view.hem_of(key)
	check.toggled.connect(func(on: bool) -> void: _recorded(func() -> void: view.set_piece_hem(key, on)))
	row.add_child(check)
	return row


## M17: abre o cierra los deslizadores de tamaño y posición de una pieza puesta, debajo de su fila.
func show_adjust(key: String, on: bool) -> void:
	if adjust_boxes.has(key):
		adjust_boxes[key].queue_free()
		adjust_boxes[key].get_parent().remove_child(adjust_boxes[key])
		adjust_boxes.erase(key)
	adjust_buttons[key].set_pressed_no_signal(on and view.is_on(key))
	adjust_buttons[key].text = "Ajustar ▾" if adjust_buttons[key].button_pressed else "Ajustar ▸"
	if not adjust_buttons[key].button_pressed:
		return
	_close_other_submenus("show_adjust", key)
	var box := VBoxContainer.new()
	var values: Dictionary = view.adjust_of(key)
	var sliders: Dictionary = PieceAdjust.sliders_of(view.library.piece(key.get_base_dir(), key.get_file()))
	for name: String in values:
		box.add_child(_adjust_row(key, name, sliders[name], values[name]))
	_put_box("colocar", key, box)
	adjust_boxes[key] = box


## M17: «Tamaño» y su deslizador, con sus límites; cambia la pieza al soltarlo o con cada tecla (como _length_row).
func _adjust_row(key: String, name: String, limits: Array, value: float) -> Control:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = "    " + ADJUST_NAMES[name]
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(label)
	var slider := HSlider.new()
	slider.min_value = limits[0]
	slider.max_value = limits[1]
	slider.step = 0.005
	slider.value = value
	slider.size_flags_horizontal = SIZE_EXPAND_FILL
	slider.drag_started.connect(func() -> void: slider.set_meta("arrastrando", true))
	slider.drag_ended.connect(func(_changed: bool) -> void:
		slider.remove_meta("arrastrando")
		_recorded(func() -> void: view.set_piece_adjust(key, name, slider.value)))
	slider.value_changed.connect(func(new_value: float) -> void:
		if not slider.has_meta("arrastrando"):
			_recorded(func() -> void: view.set_piece_adjust(key, name, new_value)))
	row.add_child(slider)
	return row


## M22: abre (o vuelve a hacer) o cierra los colores de un peinado puesto, debajo de su fila.
func show_hair_colors(key: String, on: bool) -> void:
	if color_boxes.has(key):
		color_boxes[key].queue_free()
		color_boxes[key].get_parent().remove_child(color_boxes[key])
		color_boxes.erase(key)
	var settings: Dictionary = view.hair_colors_of(key)
	color_buttons[key].set_pressed_no_signal(on and not settings.is_empty())
	color_buttons[key].text = "Colores ▾" if color_buttons[key].button_pressed else "Colores ▸"
	if not color_buttons[key].button_pressed:
		return
	_close_other_submenus("show_hair_colors", key)
	var box := VBoxContainer.new()
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = "    Segundo color"
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(label)
	var picker := CasillaColor.new()
	picker.custom_minimum_size = Vector2(36, 0)
	picker.edit_alpha = false
	picker.color = settings["color"]
	picker.tooltip_text = "El otro color del pelo"
	_grab(picker)  # M72: arrastrar el color es un solo cambio
	picker.color_changed.connect(func(color: Color) -> void: _recorded(func() -> void: _set_hair(key, "color", color)))
	row.add_child(picker)
	var option := OptionButton.new()
	option.tooltip_text = "Dónde va el segundo color"
	for mode_name: String in HAIR_MODE_NAMES:
		option.add_item(mode_name)
	option.select(HairColors.MODES.find(settings["modo"]))
	option.item_selected.connect(func(index: int) -> void:
		_recorded(func() -> void: _set_hair(key, "modo", HairColors.MODES[index])))
	row.add_child(option)
	box.add_child(row)
	box.add_child(_hair_slider(key, "donde", "Dónde", "Puntas y degradado: dónde empieza (izquierda, raíz). Mechas: cuánto pelo", settings["donde"]))
	box.add_child(_hair_slider(key, "suavidad", "Suavidad", "Borde más nítido a la izquierda, más suave a la derecha", settings["suavidad"]))
	_put_box("colores", key, box)
	color_boxes[key] = box


## M22: un deslizador de los colores del pelo; cambia en vivo y un arrastre entero es un solo cambio de Deshacer.
func _hair_slider(key: String, name: String, text: String, tip: String, value: float) -> Control:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = "    " + text
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(label)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.01
	slider.value = value
	slider.size_flags_horizontal = SIZE_EXPAND_FILL
	slider.tooltip_text = tip
	slider.drag_started.connect(func() -> void:
		if editor != null and not editor.is_changing():
			slider.set_meta("abierto", true)
			editor.begin_change())
	slider.drag_ended.connect(func(_changed: bool) -> void:
		if slider.has_meta("abierto"):
			slider.remove_meta("abierto")
			editor.end_change())
	slider.value_changed.connect(func(new_value: float) -> void:
		_recorded(func() -> void: _set_hair(key, name, new_value)))
	row.add_child(slider)
	return row


## M22: cambia un valor de los colores del pelo (los demás, como están).
func _set_hair(key: String, name: String, value: Variant) -> void:
	var settings: Dictionary = view.hair_colors_of(key)
	if settings.is_empty():
		return
	settings[name] = value
	view.set_hair_colors(key, settings)


func _zone_row(key: String, code: int, zone: Dictionary) -> Control:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = "    " + zone["nombre"]
	label.custom_minimum_size.x = 120
	label.clip_text = true
	row.add_child(label)
	var picker := CasillaColor.new()
	picker.custom_minimum_size = Vector2(36, 0)
	picker.edit_alpha = false
	picker.color = zone["color"]
	picker.tooltip_text = "Color de esta zona"
	_grab(picker)  # M72
	picker.color_changed.connect(func(color: Color) -> void:
		_recorded(func() -> void:
			view.set_zone_color(key, code, color)
			if code == 0:
				pickers[key].set_meta("elegido", true)
				pickers[key].color = color))
	row.add_child(picker)
	var option := OptionButton.new()
	option.size_flags_horizontal = SIZE_EXPAND_FILL
	option.tooltip_text = "Material de esta zona"
	for id: String in view.materials.ids():
		option.add_item(view.materials.material_name(id) + ("  ·" if view.materials.is_own(id) else ""))
		option.set_item_metadata(option.item_count - 1, id)
		if id == zone["material"]:
			option.select(option.item_count - 1)
	option.item_selected.connect(func(index: int) -> void:  # M72
		_recorded(func() -> void: view.set_zone_material(key, code, option.get_item_metadata(index))))
	row.add_child(option)
	var edit := Button.new()
	edit.text = "Editar"
	edit.tooltip_text = "Abrir este material en el editor de materiales"
	edit.pressed.connect(func() -> void: edit_material.emit(key, code))
	row.add_child(edit)
	return row


## M61c: «Pintar», la zona del pincel, su tamaño y «Zona nueva».
func _paint_row(key: String, zones: Dictionary, codes: Array) -> Control:
	if not zones.has(brush_codes.get(key, 0)):  # p. ej. Deshacer quitó la zona propia elegida
		_set_brush(key, 0)
	brush_codes[key] = brush_codes.get(key, 0)
	var row := HBoxContainer.new()
	row.name = "Pintar"
	var paint := Button.new()
	paint.name = "BotonPintar"
	paint.text = "Pintar"
	paint.toggle_mode = true
	paint.button_pressed = painting == key
	paint.tooltip_text = "Pinta la zona elegida arrastrando sobre la pieza en la vista (Esc para acabar)"
	paint.toggled.connect(func(on: bool) -> void:
		if on:
			_start_painting(key)
		elif painting == key:
			_stop_painting())
	row.add_child(paint)
	var option := OptionButton.new()
	option.name = "ZonaPincel"
	option.size_flags_horizontal = SIZE_EXPAND_FILL
	option.tooltip_text = "Zona que pinta el pincel"
	for code: int in codes:
		option.add_item(zones[code]["nombre"], code)
		if code == brush_codes[key]:
			option.select(option.item_count - 1)
	option.item_selected.connect(func(index: int) -> void:
		_set_brush(key, option.get_item_id(index)))
	row.add_child(option)
	var size := HSlider.new()
	size.name = "TamanoPincel"
	size.min_value = 2
	size.max_value = 64
	size.step = 1
	size.value = brush_radius
	size.custom_minimum_size.x = 80
	size.size_flags_vertical = SIZE_SHRINK_CENTER
	size.tooltip_text = "Tamaño del pincel"
	size.value_changed.connect(func(value: float) -> void:
		brush_radius = value
		if painting == key:
			view.zone_brush["radius"] = value)
	row.add_child(size)
	var add := Button.new()
	add.name = "ZonaNueva"
	add.text = "Zona nueva"
	add.tooltip_text = "Añade una zona para pintarla (hasta %d por pieza)" % view.PieceShader.ZONES
	add.disabled = zones.size() >= view.PieceShader.ZONES
	add.pressed.connect(func() -> void: add_zone(key))
	row.add_child(add)
	return row


## M61c: «Zona nueva»: un cambio de Deshacer; el pincel pasa a la zona nueva y la lista se rehace. -1 si no se pudo.
func add_zone(key: String) -> int:
	var made := [-1]
	_recorded(func() -> void: made[0] = view.add_zone(key))
	if made[0] >= 0:
		_set_brush(key, made[0])
		show_zones(key, true)
	return made[0]


func _set_brush(key: String, code: int) -> void:
	brush_codes[key] = code
	if painting == key:
		view.zone_brush["code"] = code


func _start_painting(key: String) -> void:
	if painting != "" and painting != key:
		_stop_painting()
	painting = key
	view.zone_brush = {"key": key, "code": brush_codes.get(key, 0), "radius": brush_radius}


## Apaga el pincel de zonas si está puesto (main.gd, al cambiar de herramienta: con la interfaz B el panel no se oculta).
func stop_painting() -> void:
	if painting != "":
		_stop_painting()


func _stop_painting() -> void:
	var key := painting
	painting = ""
	view.end_zone_stroke()
	view.zone_brush = {}
	if zone_boxes.has(key):  # el botón «Pintar», suelto (también con Esc)
		show_zones(key, true)


## M61c: cada trazo, un cambio de Deshacer (solo el panel que tiene el pincel).
func _on_zone_stroke(started: bool) -> void:
	if painting == "" or editor == null:
		return
	if started:
		editor.begin_change()
	else:
		editor.end_change()


func _unhandled_key_input(event: InputEvent) -> void:
	if painting != "" and event.is_action_pressed("ui_cancel"):  # M61c: Esc apaga el pincel
		_stop_painting()
		get_viewport().set_input_as_handled()


## M72: mientras el selector está abierto, todos sus cambios son uno solo: empieza al pulsarlo y acaba al cerrarlo.
func _grab(picker: CasillaColor) -> void:
	picker.pressed.connect(func() -> void:
		if editor != null and not picker.has_meta("agarrado"):
			picker.set_meta("agarrado", true)
			editor.begin_change())
	picker.popup_closed.connect(func() -> void:
		if picker.has_meta("agarrado"):
			picker.remove_meta("agarrado")
			editor.end_change())


## M16: hace action como un solo cambio de Deshacer (dentro de uno ya abierto, solo la hace).
func _recorded(action: Callable) -> void:
	if editor != null and editor.is_changing():
		action.call()
		return
	if editor != null:
		editor.begin_change()
	action.call()
	if editor != null:
		editor.end_change()


## IB.4: [[clave, título, caja], …]: la lista de piezas (Puestas) y una sección por desplegable, con lo de cada pieza
## puesta (las mismas filas de siempre, con su Deshacer). Los botones «▸» se ocultan; «Colocar» pasa a su sección.
func sections() -> Array:
	sectioned = true
	var keys: Dictionary = SECTION_KEYS.get(piece_type, {})
	var found := []
	for kind: String in keys:
		if kind == "puestas":
			if import_button != null:
				list.remove_child(import_button)
			list.get_parent().remove_child(list)
			found.append([keys[kind], "", list])
		elif kind == "importar":
			if import_button != null:
				found.append([keys[kind], "", Seccion.gather([import_button])])
		else:
			var box := VBoxContainer.new()
			box.add_child(_hint(EMPTY_HINT))
			section_boxes[kind] = box
			found.append([keys[kind], "", box])
	if section_boxes.has("colocar"):  # sin gizmo al cerrar la sección o cambiar de herramienta
		section_boxes["colocar"].tree_exiting.connect(func() -> void: _close_place.call_deferred())
	_hide_row_buttons()
	_fit_names()
	refresh()
	return found


## IB.4: el nombre de cada pieza, a lo ancho del panel (sin pasarse de él).
func _fit_names() -> void:
	for key: String in buttons:
		buttons[key].custom_minimum_size.x = Tokens.PANEL_HERRAMIENTA - NAME_MARGIN


func _hide_row_buttons() -> void:
	for found_buttons: Dictionary in [zone_buttons, length_buttons, adjust_buttons, color_buttons, place_buttons]:
		for key: String in found_buttons:
			found_buttons[key].hide()


## IB.4: pone lo de una pieza en la sección de su tipo (en su bloque, con su nombre), o bajo su fila sin secciones.
func _put_box(kind: String, key: String, box: Control) -> void:
	if not sectioned or not section_boxes.has(kind):
		list.add_child(box)
		list.move_child(box, buttons[key].get_parent().get_index() + 1)
		return
	_block(kind, key).add_child(box)


func _block(kind: String, key: String) -> VBoxContainer:
	var id := kind + "|" + key
	if not blocks.has(id):
		var block := VBoxContainer.new()
		var title := Label.new()
		title.text = buttons[key].text
		title.theme_type_variation = "TituloZona"
		block.add_child(title)
		section_boxes[kind].add_child(block)
		blocks[id] = block
	return blocks[id]


## IB.4: quita los bloques de piezas que ya no están puestas; «Colocar» de cada accesorio puesto, en su bloque; la
## pista, si una sección se queda sin piezas.
func _tidy_blocks() -> void:
	for key: String in place_buttons:
		var on: bool = view.accessories.has(key)
		var button: Button = place_buttons[key]
		if on and section_boxes.has("colocar"):
			var block := _block("colocar", key)
			if button.get_parent() != block:
				button.reparent(block, false)
				block.move_child(button, 1)
			button.show()
		elif button.get_parent() != buttons[key].get_parent():
			button.reparent(buttons[key].get_parent(), false)
			button.hide()
	for id: String in blocks.keys():
		var key: String = id.get_slice("|", 1)
		if not view.is_on(key) or blocks[id].get_child_count() <= 1:
			blocks[id].get_parent().remove_child(blocks[id])
			blocks[id].queue_free()
			blocks.erase(id)
	for kind: String in section_boxes:
		section_boxes[kind].get_child(0).visible = section_boxes[kind].get_child_count() == 1


## Marca las piezas puestas (otra pestaña o la regla de una por ranura pueden haber cambiado alguna).
func refresh() -> void:
	if sectioned:  # IB.4: cada desplegable, abierto para toda pieza puesta (en su sección)
		for found: Dictionary in [zone_buttons, length_buttons, adjust_buttons, color_buttons]:
			for key: String in found:
				found[key].set_pressed_no_signal(view.is_on(key))
	for key: String in buttons:
		buttons[key].set_pressed_no_signal(view.is_on(key))
		if view.is_on(key):  # p. ej. al abrir un proyecto: el selector enseña su color
			pickers[key].color = view.piece_color(key)
	for key: String in zone_buttons:  # MZ.4: solo con la pieza puesta; abiertas, al día (materiales nuevos o borrados)
		zone_buttons[key].disabled = not view.is_on(key)
		if zone_boxes.has(key) or zone_buttons[key].button_pressed:
			show_zones(key, view.is_on(key))
	for key: String in length_buttons:  # M15: solo con la pieza puesta; abiertas, con sus valores (al abrir un proyecto)
		length_buttons[key].disabled = not view.is_on(key)
		if length_boxes.has(key) or length_buttons[key].button_pressed:
			show_lengths(key, view.is_on(key))
	for key: String in adjust_buttons:  # M17: como los largos
		adjust_buttons[key].disabled = not view.is_on(key)
		if adjust_boxes.has(key) or adjust_buttons[key].button_pressed:
			show_adjust(key, view.is_on(key))
	for key: String in color_buttons:  # M22: como los largos
		color_buttons[key].disabled = view.hair_colors_of(key).is_empty()
		if color_boxes.has(key) or color_buttons[key].button_pressed:
			show_hair_colors(key, view.is_on(key))
	for key: String in place_buttons:  # paso 13.1b
		place_buttons[key].disabled = not view.accessories.has(key)
	if place_row != null and not view.accessories.has(placing):
		_close_place()
	if sectioned:
		_tidy_blocks()
