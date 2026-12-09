extends VBoxContainer
# Paso 4.7b: panel Acabado de la pestaña Cuerpo, debajo de los deslizadores.
# Color de piel (cualquier color), borde entre tonos, rim (fuerza y ancho) y grosor del contorno: van al material
# (BodyMaterial), así que el .glb y el .tres salen como se ve. No entra en Deshacer: tiene su botón Restablecer acabado.
# Paso P.5a: nombres en español claro y una ayuda de una línea en cada deslizador (sin «Rim»).
# SH.7a: interruptor «Estilo anime (beta)» (cuerpo y piezas a toon_soft) y, solo con él, la sección Piel (BodyMaterial.SKIN).
# M8: el interruptor pasa a la lista «Estilo», con los estilos de StyleLibrary (un archivo nuevo sale solo). La sección
# Piel se ve con los de sombreado anime (toon_soft).
# AC.6c.4b: y la sección Cejas (Altura, Grosor, Tamaño: BodyMaterial.BROW_SKIN; Color: brow_color). Van al material del
# cuerpo y la vista los copia a las cejas (sync_lines). Sus barras no tienen paso: así el valor de serie es exacto.
# PO.2: secciones «Pecas por zona» (BodyMaterial.FRECKLE_REGIONS) y «Maquillaje de ojos» (sombra: párpado, bajo el ojo,
# rabillo, difuminado y color; delineado: grosor y color, que la vista copia a la línea del ojo). Maqueta:
# diseno/maqueta_piel.html.
# SL.3: en Piel, «Brillos de cara» y «Translucidez» (BodyMaterial.SKIN; a 0 de serie hasta que se elijan).
# F27: tras «Tono medio», «Ancho del tono medio» (0,3 de serie: el de SL.4).
# F26: al final de Piel, «Avanzado ▸» (plegado): «Sombra elegida» y su color (D48: de serie, la calculada).
# M24a: sección «Pintura facial» (diseño, variante, intensidad, grosor, difuminado, lado y color); diseño y lado
# llevan su nombre al lado de la barra (NAMED).
# M25: sección «Piel mojada» (Mojado y Tipo: sudor o mojada, con su nombre al lado).
# M26: sección «Material de piel» (Material: «Piel normal» o uno de serie de materiales.json, con su nombre al lado).
# PO.3b: tras «Pintura facial», la sección «Tatuajes» (tattoo_panel.gd), con Deshacer si se le da el editor.
# Uso: var panel := FinishPanel.new(); panel.setup(body_view, editor)

const BodyMaterial := preload("../addons/creador/body_material.gd")
const StyleLibrary := preload("../addons/creador/style_library.gd")  # M8
const FacePaint := preload("../addons/creador/face_paint.gd")  # M24a
const TattooPanel := preload("tattoo_panel.gd")  # PO.3b
const SKIN := "skin_color"
const NAMES := {"softness": "Suavidad de la sombra", "rim_strength": "Brillo de borde", "rim_width": "Ancho del brillo",
	"width_px": "Grosor de la línea"}
const HELP := {"softness": "Lo suave que es el paso de luz a sombra",
	"rim_strength": "Luz en el contorno del cuerpo, vista a contraluz",
	"rim_width": "Cuánto entra ese brillo hacia dentro", "width_px": "Grosor del contorno negro, en píxeles"}
const SKIN_NAMES := {"edge_strength": "Calidez del borde", "gloss_strength": "Brillo de piel", "blush_amount": "Rubor",
	"blush_pick": "Rubor elegido", "lips_amount": "Color de labios", "lips_pick": "Labios elegidos", "lips_gloss": "Brillo de labios",
	"freckles": "Pecas", "freckle_size": "Tamaño de pecas", "freckle_density": "Cantidad de pecas", "freckle_pick": "Pecas elegidas",
	"face_shadow_receive": "Sombra en la cara",
	"face_light": "Luz en la cara", "outline_tint": "Color de la línea", "face_line": "Línea en la cara",
	"hair_band": "Brillo del pelo", "fill_strength": "Relleno cálido", "rim_back": "Contraluz", "rim_sharp": "Contraluz nítido",
	"mid_strength": "Tono medio", "mid_gap": "Ancho del tono medio", "face_shine": "Brillos de cara", "translucency": "Translucidez"}  # SL.3
const SKIN_HELP := {"edge_strength": "Franja cálida entre la luz y la sombra, como luz bajo la piel",
	"gloss_strength": "Satinado suave donde da la luz", "blush_amount": "Color en mejillas, nariz, orejas, hombros, codos, rodillas y nudillos",
	"lips_amount": "Color de los labios, sacado del de la piel", "freckles": "0: sin pecas; 1: pocas en la cara; 10: en todo el cuerpo",
	"blush_pick": "0: color natural, sacado de la piel; 1: el color elegido abajo",
	"lips_pick": "0: color natural, sacado de la piel; 1: el color elegido abajo", "lips_gloss": "Brillo de labial donde da la luz",
	"freckle_size": "Más pequeñas o más grandes", "freckle_density": "Menos o más pecas en la misma zona",
	"freckle_pick": "0: color natural, sacado de la piel; 1: el color elegido abajo",
	"face_shadow_receive": "Sombra que otras partes proyectan en la cara (la de la nariz casi no se ve en anime)",
	"face_light": "Más luz en la cara que en el cuerpo", "outline_tint": "0: línea negra; 1: del color de cada zona, más oscuro",
	"face_line": "Grosor de la línea en la cara, respecto al del cuerpo",
	"hair_band": "Anillo de brillo en el pelo, solo donde le da la luz",
	"fill_strength": "Luz rebotada en la sombra: cálida desde abajo, fría desde arriba",
	"rim_back": "Borde de luz cuando la luz viene de detrás", "rim_sharp": "0: borde suave; 1: corte nítido, estilo anime",
	"mid_strength": "Un tono medio cálido entre la luz y la sombra (3 tonos)",
	"mid_gap": "Cuánto se aleja la luz del borde de la sombra; solo se nota con «Tono medio» subido",  # F27
	"face_shine": "Reflejos en la punta de la nariz, los pómulos y el labio de abajo, donde da la luz",  # SL.3
	"translucency": "Con la luz detrás, orejas, nariz y dedos dejan pasar luz cálida"}
const BROW_NAMES := {"brow_lift": "Altura", "brow_thickness": "Grosor", "brow_size": "Tamaño"}  # AC.6c.4b
const BROW_HELP := {"brow_lift": "Sube o baja la ceja (hasta 3 mm)", "brow_thickness": "De la mitad a cuatro veces más gruesa",
	"brow_size": "Más corta o más larga, desde su centro"}
const BROW := "brow_color"
## PO.2: [título, {clave: [nombre, ayuda]}, colores tras las barras {clave de color: [nombre, ayuda]}]
const SECTIONS := [
	["Pecas por zona", {"freckle_face": ["Cara", ""], "freckle_cheeks": ["Nariz y mejillas", ""], "freckle_neck": ["Cuello", ""],
		"freckle_shoulders": ["Hombros", ""], "freckle_chest": ["Pecho y vientre", ""], "freckle_back": ["Espalda", ""],
		"freckle_arms": ["Brazos", ""], "freckle_hands": ["Manos", ""], "freckle_legs": ["Piernas y pies", ""]}, {}],
	["Maquillaje de ojos", {"shadow_amount": ["Sombra de ojos", "Color en el párpado móvil"],
		"shadow_under": ["Bajo el ojo", "La misma sombra bajo el ojo"], "shadow_wing": ["Rabillo", "La sombra se alarga hacia fuera"],
		"shadow_soft": ["Difuminado", "0: borde marcado; 1: muy difuminado"],
		"liner_thickness": ["Delineado", "Grosor de la línea de arriba del ojo"]},
		{"shadow_color": ["Color de sombra", "El color de la sombra de ojos"], "liner_color": ["Color del delineado", "El color de la línea de arriba del ojo"]}],
	["Pintura facial", {"paint_design": ["Diseño", "Dibujo pintado en la cara (0: ninguno)"],  # M24a
		"paint_variant": ["Variante", "0: el diseño tal cual; 1 a 9: el mismo, un poco movido y girado"],
		"paint_amount": ["Intensidad", "Lo que tapa la piel: menos de 1 deja ver un poco su tono"],
		"paint_width": ["Grosor", "Trazos más finos o más gruesos"], "paint_soft": ["Difuminado", "0: borde limpio; 1: muy difuminado"],
		"paint_side": ["Lado", "En los dos lados de la cara o solo en uno"]},
		{"paint_color": ["Color", "El color de la pintura"]}],
	["Piel mojada", {"wet_amount": ["Mojado", "0: piel seca; más: brillos de sudor o de agua donde da la luz"],  # M25
		"wet_mode": ["Tipo", "Sudor: cara, cuello, hombros, pecho y brazos; mojada: toda la piel, un poco más oscura"]}, {}],
	["Material de piel", {"skin_material": ["Material", "Piel normal o uno de los materiales de las piezas: brillo, metal, borde y luz propia"]}, {}]]  # M26
## M24a: barras de uno en uno que muestran un nombre a su lado.
const NAMED := {"paint_design": FacePaint.NAMES, "paint_side": FacePaint.SIDES, "wet_mode": ["Sudor", "Mojada"],  # M25
	"skin_material": []}  # M26: los nombres salen de materiales.json (_named)
## F26: el apartado Avanzado (plegado): la sombra de la piel a mano, como los colores elegidos de PO.1.
const ADVANCED := {"shade_pick": ["Sombra elegida", "0: sombra calculada desde el color de piel; 1: el color elegido abajo"]}
const ADVANCED_COLORS := {"shade_color": ["Color de sombra", "El color de la piel en sombra, si la barra de arriba está en 1"]}
const REGION_HELP := "Pecas en esta zona: 1 = las del nivel; 0 = ninguna; 2 = toda la zona"
const SYNC_KEYS := ["outline_tint", "hair_band", "liner_thickness", "liner_color"]  # la vista los copia a otras mallas
## PO.1: tras cada barra «elegido», el botón de su color (BodyMaterial.EXTRA_COLORS).
const PICK_COLORS := {"blush_pick": "blush_color", "lips_pick": "lips_color", "freckle_pick": "freckle_color"}
const NAME_WIDTH := 130.0
const STEPS := 400.0  # SH.7: fino para que 1,25 px y 0,075 (los del estilo anime) caigan en un paso

var mesh: MeshInstance3D
var view: SubViewportContainer
var skin_button: ColorPickerButton
var sliders := {}  # clave de BodyMaterial.FINISH → HSlider
var skin_sliders := {}  # SH.7a: clave de BodyMaterial.SKIN → HSlider
var style_button: OptionButton  # M8: la lista de estilos (metadata de cada opción: su nombre de archivo)
var skin_box: VBoxContainer  # SH.7a: la sección Piel, visible solo en estilo anime
var brow_button: ColorPickerButton  # AC.6c.4b: color de la ceja (dentro de skin_box, con la sección Cejas)
var pick_buttons := {}  # PO.1: clave de color (PICK_COLORS) → ColorPickerButton
var reset_button: Button
var advanced_button: Button  # F26: abre o pliega advanced_box
var advanced_box: VBoxContainer
var named_labels := {}  # M24a: clave de NAMED → Label con el nombre de su valor
var tattoos: VBoxContainer  # PO.3b


func setup(body_view: SubViewportContainer, editor = null) -> void:
	view = body_view
	mesh = body_view.species.mesh
	var title := Label.new()
	title.text = "Acabado"
	add_child(title)
	style_button = OptionButton.new()
	style_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	style_button.tooltip_text = "Cómo se pintan sombras, contorno y luz. Anime: sombra suave con color y piel con rubor"
	for style_name: String in StyleLibrary.names():
		style_button.add_item(StyleLibrary.read(style_name)["nombre"])
		style_button.set_item_metadata(style_button.item_count - 1, style_name)
	style_button.item_selected.connect(func(index: int) -> void: set_style(style_button.get_item_metadata(index)))
	_add_row("Estilo", style_button)
	skin_button = ColorPickerButton.new()
	skin_button.edit_alpha = false
	skin_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	skin_button.color_changed.connect(func(color: Color) -> void: BodyMaterial.set_color(mesh, SKIN, color))
	_add_row("Color de piel", skin_button)
	for key: String in NAMES:
		_add_slider(key)
	skin_box = VBoxContainer.new()
	var skin_title := Label.new()
	skin_title.text = "Piel"
	skin_box.add_child(skin_title)
	add_child(skin_box)
	for key: String in SKIN_NAMES:
		_add_skin_slider(key)
		if PICK_COLORS.has(key):
			_add_pick_color(PICK_COLORS[key])
	var brow_title := Label.new()  # AC.6c.4b
	brow_title.text = "Cejas"
	skin_box.add_child(brow_title)
	for key: String in BROW_NAMES:
		_add_skin_slider(key)
	brow_button = ColorPickerButton.new()
	brow_button.edit_alpha = false
	brow_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	brow_button.tooltip_text = "Color de las cejas"
	brow_button.color_changed.connect(func(color: Color) -> void:
		BodyMaterial.set_color(mesh, BROW, color)
		view.sync_lines())
	_add_row("Color", brow_button, skin_box)
	for section: Array in SECTIONS:  # PO.2
		var label := Label.new()
		label.text = section[0]
		skin_box.add_child(label)
		for key: String in section[1]:
			_add_skin_slider(key, section[1][key][0], section[1][key][1] if section[1][key][1] != "" else REGION_HELP)
		for color: String in section[2]:
			_add_pick_color(color, section[2][color][0], section[2][color][1])
		if section[0] == "Pintura facial":  # PO.3b
			tattoos = TattooPanel.new()
			skin_box.add_child(tattoos)
			tattoos.setup(view, editor)
	_add_advanced()
	reset_button = Button.new()
	reset_button.text = "Restablecer acabado"
	reset_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	reset_button.pressed.connect(reset)
	add_child(reset_button)
	refresh()


## Pone los controles como el material (sin avisar: no lo cambia).
func refresh() -> void:
	skin_button.color = BodyMaterial.get_color(mesh, SKIN)
	brow_button.color = BodyMaterial.get_color(mesh, BROW)
	for name: String in pick_buttons:
		pick_buttons[name].color = BodyMaterial.get_color(mesh, name)
	var finish: Dictionary = BodyMaterial.get_finish(mesh)
	for key: String in sliders:
		sliders[key].set_value_no_signal(finish[key])
	var anime := BodyMaterial.is_soft(mesh)
	var id := BodyMaterial.style_id(mesh)
	for index: int in style_button.item_count:
		if style_button.get_item_metadata(index) == id:
			style_button.select(index)
	skin_box.visible = anime
	tattoos.refresh()  # PO.3b
	var skin: Dictionary = BodyMaterial.get_skin(mesh)
	for key: String in skin_sliders:
		skin_sliders[key].set_value_no_signal(skin[key])
	_show_names()


## M24a: el nombre de cada barra de NAMED, el de su valor.
func _show_names() -> void:
	for key: String in named_labels:
		var names := _named(key)
		named_labels[key].text = names[clampi(roundi(skin_sliders[key].value), 0, names.size() - 1)]


## M26: los nombres de una barra de NAMED (los del material de piel, de materiales.json).
func _named(key: String) -> Array:
	return BodyMaterial.skin_material_names() if key == "skin_material" else NAMED[key]


## SH.7a: cuerpo y piezas al estilo anime o al clásico; el acabado vuelve al del estilo.
func set_anime(on: bool) -> void:
	set_style("anime" if on else "clasico")


## M8: cuerpo y piezas al estilo de ese nombre; el acabado vuelve al del estilo.
func set_style(style_name: String) -> void:
	view.set_style_name(style_name)
	refresh()


## Vuelve a la piel y al acabado por defecto del estilo (sin cambiar de estilo).
func reset() -> void:
	BodyMaterial.set_color(mesh, SKIN, BodyMaterial.DEFAULTS[SKIN])
	BodyMaterial.set_color(mesh, BROW, BodyMaterial.EXTRA_COLORS[BROW])  # AC.6c.4b
	for name: String in pick_buttons:  # PO.1
		BodyMaterial.set_color(mesh, name, BodyMaterial.EXTRA_COLORS[name])
	var anime := BodyMaterial.is_soft(mesh)
	var finish: Dictionary = StyleLibrary.default_finish(BodyMaterial.style_id(mesh))  # M8: el del archivo
	for key: String in finish:
		BodyMaterial.set_finish(mesh, key, finish[key])
	if anime:
		for key: String in BodyMaterial.SKIN_START:
			BodyMaterial.set_skin(mesh, key, BodyMaterial.SKIN_START[key])
	view.sync_lines()  # AC.6c.4b: también en clásico, por el color de la ceja
	refresh()


func _add_slider(key: String) -> void:
	var limits: Array = BodyMaterial.FINISH[key]
	var slider := HSlider.new()
	slider.min_value = limits[0]
	slider.max_value = limits[1]
	slider.step = (limits[1] - limits[0]) / STEPS
	slider.scrollable = false  # la rueda no cambia valores sin querer (como en slider_panel.gd)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(func(value: float) -> void: BodyMaterial.set_finish(mesh, key, value))
	slider.tooltip_text = HELP[key]
	sliders[key] = slider
	_add_row(NAMES[key], slider)


## F26: «Avanzado ▸» al final de la sección Piel, plegado; dentro, ADVANCED y ADVANCED_COLORS.
func _add_advanced() -> void:
	advanced_button = Button.new()
	advanced_button.toggle_mode = true
	advanced_button.flat = true
	advanced_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	advanced_button.text = "Avanzado ▸"
	advanced_button.tooltip_text = "Opciones para afinar a mano"
	skin_box.add_child(advanced_button)
	advanced_box = VBoxContainer.new()
	advanced_box.visible = false
	skin_box.add_child(advanced_box)
	advanced_button.toggled.connect(func(open: bool) -> void:
		advanced_box.visible = open
		advanced_button.text = "Avanzado ▾" if open else "Avanzado ▸")
	for key: String in ADVANCED:
		_add_skin_slider(key, ADVANCED[key][0], ADVANCED[key][1], advanced_box)
	for color: String in ADVANCED_COLORS:
		_add_pick_color(color, ADVANCED_COLORS[color][0], ADVANCED_COLORS[color][1], advanced_box)


func _add_skin_slider(key: String, title := "", help := "", parent: Container = null) -> void:
	var limits: Array = BodyMaterial.SKIN[key]
	var slider := HSlider.new()
	slider.min_value = limits[0]
	slider.max_value = limits[1]
	var brow := key in BROW_NAMES  # AC.6c.4b
	slider.step = 1.0 if key in BodyMaterial.WHOLE_SKIN else 0.0 if brow or key == "liner_thickness" else (limits[1] - limits[0]) / STEPS  # PO.2: sin paso, el 1 de serie exacto
	slider.scrollable = false
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(func(value: float) -> void:
		BodyMaterial.set_skin(mesh, key, value)
		if key in SYNC_KEYS or brow:  # PO.2: también el delineado (antes no llegaba a la línea del ojo)
			view.sync_lines()
		if key in NAMED:
			_show_names())
	slider.tooltip_text = help if help != "" else BROW_HELP[key] if brow else SKIN_HELP[key]
	skin_sliders[key] = slider
	_add_row(title if title != "" else BROW_NAMES[key] if brow else SKIN_NAMES[key], slider, parent if parent else skin_box)
	if key in NAMED:  # M24a
		var label := Label.new()
		label.custom_minimum_size.x = NAME_WIDTH
		named_labels[key] = label
		slider.get_parent().add_child(label)


## PO.1: el botón del color elegido (rubor, labios o pecas), debajo de su barra. PO.2: y los del maquillaje de ojos.
func _add_pick_color(name: String, title := "Color", help := "El color elegido; se usa según la barra de arriba",
		parent: Container = null) -> void:
	var button := ColorPickerButton.new()
	button.edit_alpha = false
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.tooltip_text = help
	button.color_changed.connect(func(color: Color) -> void:
		BodyMaterial.set_color(mesh, name, color)
		if name in SYNC_KEYS:
			view.sync_lines())
	pick_buttons[name] = button
	_add_row(title, button, parent if parent else skin_box)


func _add_row(text: String, control: Control, parent: Container = self) -> void:
	var line := HBoxContainer.new()
	var label := Label.new()
	label.text = text
	label.custom_minimum_size.x = NAME_WIDTH
	line.add_child(label)
	line.add_child(control)
	parent.add_child(line)
