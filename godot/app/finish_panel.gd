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
# M24b: sección «Maquillaje de cara» (base y su tono, contorno, iluminador y formas de rubor y labios), tras la de ojos.
# M25: sección «Piel mojada» (Mojado y Tipo: sudor o mojada, con su nombre al lado).
# M26: sección «Material de piel» (Material: «Piel normal» o uno de serie de materiales.json, con su nombre al lado).
# M75: y después los propios (BodyMaterial.skin_choices); refresh_materials rehace la barra si cambian.
# PO.3b: tras «Pintura facial», la sección «Tatuajes» (tattoo_panel.gd), con Deshacer si se le da el editor.
# PO.4b: tras «Tatuajes», la sección «Piercings» (piercing_panel.gd), con Deshacer si se le da el editor.
# D19c: tras «Tatuajes», la sección «Manchas y rayas» (pattern_panel.gd), con Deshacer si se le da el editor.
# D20c2: tras «Manchas y rayas», la sección «Runas y venas» (glow_panel.gd), con Deshacer si se le da el editor.
# M69c (ruta/pasos/M69_definicion_muscular.md): sección «Relieve» (Definición muscular, Surcos y uno por zona: RELIEF_ZONES).
# D20a (ruta/pasos/D20_pieles_especiales.md): tras «Material», «Transparencia» (BodyMaterial.set_skin_clear; 0 opaca), en
# los dos estilos; elegir un material transparente la pone a su valor. Con Deshacer y Restablecer (vuelve a 0).
# Uso: var panel := FinishPanel.new(); panel.setup(body_view, editor)

const CasillaColor := preload("casilla_color.gd")  # IB.1: casilla y rueda de color propias
const BodyMaterial := preload("../addons/creador/body_material.gd")
const StyleLibrary := preload("../addons/creador/style_library.gd")  # M8
const FacePaint := preload("../addons/creador/face_paint.gd")  # M24a
const FaceMakeup := preload("../addons/creador/face_makeup.gd")  # M24b
const TattooPanel := preload("tattoo_panel.gd")  # PO.3b
const PiercingPanel := preload("piercing_panel.gd")  # PO.4b
const PatternPanel := preload("pattern_panel.gd")  # D19c
const GlowPanel := preload("glow_panel.gd")  # D20c2
const Seccion := preload("seccion_plegable.gd")  # IB.4
const LINE_TITLES := {"cuerpo": ["Cuerpo", "Color de la línea del cuerpo"], "cara": ["Cara", "Color de la línea de la cara"],
	"manos": ["Manos", "Color de la línea de las manos"], "pelo": ["Pelo", "Color de la línea del pelo"],
	"piezas": ["Ropa y piezas", "Color de la línea de la ropa y los accesorios"]}  # M70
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
	"face_light": "Luz en la cara", "face_sdf": "Sombra de cara limpia", "face_sdf_soft": "Borde de la sombra de cara",  # D23c
	"outline_tint": "Color de la línea", "face_line": "Línea en la cara",
	"hair_band": "Brillo del pelo", "fill_strength": "Relleno cálido", "rim_back": "Contraluz", "rim_sharp": "Contraluz nítido",
	"mid_strength": "Tono medio", "mid_gap": "Ancho del tono medio", "smooth_light": "Luz continua", "face_shine": "Brillos de cara", "translucency": "Translucidez"}  # SL.3
const SKIN_HELP := {"edge_strength": "Franja cálida entre la luz y la sombra, como luz bajo la piel",
	"gloss_strength": "Satinado suave donde da la luz", "blush_amount": "Color en mejillas, nariz, orejas, hombros, codos, rodillas y nudillos",
	"lips_amount": "Color de los labios, sacado del de la piel", "freckles": "0: sin pecas; 1: pocas en la cara; 10: en todo el cuerpo",
	"blush_pick": "0: color natural, sacado de la piel; 1: el color elegido abajo",
	"lips_pick": "0: color natural, sacado de la piel; 1: el color elegido abajo", "lips_gloss": "Brillo de labial donde da la luz",
	"freckle_size": "Más pequeñas o más grandes", "freckle_density": "Menos o más pecas en la misma zona",
	"freckle_pick": "0: color natural, sacado de la piel; 1: el color elegido abajo",
	"face_shadow_receive": "Sombra que otras partes proyectan en la cara (la de la nariz casi no se ve en anime)",
	"face_light": "Más luz en la cara que en el cuerpo",
	"face_sdf": "0: como siempre; 1: sombra de la cara limpia, sin manchas en la nariz ni en las mejillas",  # D23c
	"smooth_light": "0: luz y sombra con corte (anime); 1: la luz pasa a sombra poco a poco, sin corte (semirrealista)",  # D17a
	"face_sdf_soft": "Lo suave que es el borde de esa sombra", "outline_tint": "0: línea negra; 1: del color de cada zona, más oscuro",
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
		"liner_thickness": ["Delineado", "Grosor de la línea de arriba del ojo"],
		"liner_lower": ["Delineado de abajo", "Grosor de la línea de abajo del ojo"],  # M42
		"liner_wing": ["Rabillo del delineado", "Punta que sale de la esquina de fuera hacia la sien (0: ninguna; hasta 5 mm)"],
		"liner_wing_lift": ["Subida del rabillo", "Menos: más plano; más: la punta sube"]},
		{"shadow_color": ["Color de sombra", "El color de la sombra de ojos"], "liner_color": ["Color del delineado", "El color de la línea de arriba del ojo"]}],
	["Maquillaje de cara", {"base_amount": ["Base", "Unifica el tono de la cara (con el de abajo)"],  # M24b
		"base_tone": ["Tono de base", "-1: más tostada; 0: el de la piel; 1: más clara"],
		"contour_amount": ["Contorno", "Sombra suave que marca la forma de la cara"], "contour_shape": ["Forma", "Dónde va el contorno"],
		"glow_amount": ["Iluminador", "Toque de luz en lo alto de la cara"], "glow_shape": ["Forma", "Dónde va el iluminador"],
		"glow_pick": ["Iluminador elegido", "0: claro, sacado de la piel; 1: el color elegido abajo"],
		"blush_shape": ["Forma del rubor", "Natural: el de siempre; las demás cambian el de la cara (cantidad: «Rubor»)"],
		"lips_shape": ["Forma de labios", "Cómo se reparte el color de labios (cantidad: «Color de labios»)"]},
		{"glow_color": ["Color iluminador", "El color elegido del iluminador"]}],
	["Pintura facial", {"paint_design": ["Diseño", "Dibujo pintado en la cara (0: ninguno)"],  # M24a
		"paint_variant": ["Variante", "0: el diseño tal cual; 1 a 9: el mismo, un poco movido y girado"],
		"paint_amount": ["Intensidad", "Lo que tapa la piel: menos de 1 deja ver un poco su tono"],
		"paint_width": ["Grosor", "Trazos más finos o más gruesos"], "paint_soft": ["Difuminado", "0: borde limpio; 1: muy difuminado"],
		"paint_side": ["Lado", "En los dos lados de la cara o solo en uno"]},
		{"paint_color": ["Color", "El color de la pintura"]}],
	["Piel mojada", {"wet_amount": ["Mojado", "0: piel seca; más: brillos de sudor o de agua donde da la luz"],  # M25
		"wet_mode": ["Tipo", "Sudor: cara, cuello, hombros, pecho y brazos; mojada: toda la piel, un poco más oscura"]}, {}],
	["Material de piel", {"skin_material": ["Material", "Piel normal o uno de los materiales de las piezas: brillo, metal, borde y luz propia"]}, {}],  # M26
	["Relieve", {"muscle_definition": ["Definición muscular", "Sombras de los músculos sobre la piel (0: piel lisa); más con más Músculo, menos con más Grasa"],  # M69c
		"fold_amount": ["Surcos", "Sombras de los pliegues: bajo el pecho, nalgas, axilas, ingles, ombligo y clavículas (0: ninguna)"],
		"def_chest": ["Pecho", RELIEF_MUSCLE_HELP], "def_abs": ["Abdomen", RELIEF_MUSCLE_HELP], "def_back": ["Espalda", RELIEF_MUSCLE_HELP],
		"def_shoulders": ["Hombros", RELIEF_MUSCLE_HELP], "def_arms": ["Brazos", RELIEF_MUSCLE_HELP],
		"def_glutes": ["Glúteos", RELIEF_MUSCLE_HELP], "def_thighs": ["Muslos", RELIEF_MUSCLE_HELP],
		"def_calves": ["Gemelos", RELIEF_MUSCLE_HELP], "fold_breast": ["Bajo el pecho", RELIEF_FOLD_HELP],
		"fold_buttocks": ["Nalgas", RELIEF_FOLD_HELP], "fold_armpit": ["Axilas", RELIEF_FOLD_HELP],
		"fold_groin": ["Ingles", RELIEF_FOLD_HELP], "fold_navel": ["Ombligo y vientre", RELIEF_FOLD_HELP],
		"fold_collar": ["Clavículas y columna", RELIEF_FOLD_HELP]}, {}]]
## M24a: barras de uno en uno que muestran un nombre a su lado.
const NAMED := {"paint_design": FacePaint.NAMES, "paint_side": FacePaint.SIDES, "wet_mode": ["Sudor", "Mojada"],  # M25
	"contour_shape": FaceMakeup.CONTOUR_NAMES, "glow_shape": FaceMakeup.GLOW_NAMES, "blush_shape": FaceMakeup.BLUSH_NAMES,  # M24b
	"lips_shape": FaceMakeup.LIPS_NAMES,
	"skin_material": []}  # M26: los nombres salen de materiales.json (_named)
## F26: el apartado Avanzado (plegado): la sombra de la piel a mano, como los colores elegidos de PO.1.
const ADVANCED := {"shade_pick": ["Sombra elegida", "0: sombra calculada desde el color de piel; 1: el color elegido abajo"]}
const ADVANCED_COLORS := {"shade_color": ["Color de sombra", "El color de la piel en sombra, si la barra de arriba está en 1"]}
const REGION_HELP := "Pecas en esta zona: 1 = las del nivel; 0 = ninguna; 2 = toda la zona"
const RELIEF_MUSCLE_HELP := "Músculos en esta zona: 1 = los de «Definición muscular»; 0 = ninguno; 2 = el doble"  # M69c
const RELIEF_FOLD_HELP := "Este surco: 1 = el de «Surcos»; 0 = ninguno; 2 = el doble"  # M69c
const SYNC_KEYS := ["outline_tint", "hair_band", "smooth_light", "liner_thickness", "liner_lower", "liner_wing", "liner_wing_lift", "liner_color"]  # la vista los copia a otras mallas (M42: también los del delineado nuevo)
## PO.1: tras cada barra «elegido», el botón de su color (BodyMaterial.EXTRA_COLORS).
const PICK_COLORS := {"blush_pick": "blush_color", "lips_pick": "lips_color", "freckle_pick": "freckle_color"}
const NAME_WIDTH := 130.0
## IB.4 (diseno/maqueta_v3.md §3.2 y §4.1): [clave de sección, [[fila, nombre corto], …]]. Fila: clave de barra o de
## color; "skin_color", "brow_color", "style", "line_<zona>", "tattoos", "pattern", "piercings".
const PARTS := [
	["cuerpo/Piel/color", [["skin_color", "Piel"], ["gloss_strength", "Brillo"], ["edge_strength", "Calidez"],
		["translucency", "Translucidez"], ["skin_material", "Material"], ["skin_clear", "Transparencia"]]],  # D20a
	["cuerpo/Piel/rubor", [["blush_amount", "Cantidad"], ["blush_pick", "Color"], ["blush_color", "Elegido"]]],
	["cuerpo/Piel/pecas", [["freckles", "Cantidad"], ["freckle_size", "Tamaño"], ["freckle_density", "Densidad"],
		["freckle_pick", "Color"], ["freckle_color", "Elegido"]]],
	["cuerpo/Piel/pecas_zona", [["freckle_face", "Cara"], ["freckle_cheeks", "Mejillas"], ["freckle_neck", "Cuello"],
		["freckle_shoulders", "Hombros"], ["freckle_chest", "Pecho"], ["freckle_back", "Espalda"], ["freckle_arms", "Brazos"],
		["freckle_hands", "Manos"], ["freckle_legs", "Piernas"]]],
	["cuerpo/Piel/tatuajes", [["tattoos", ""]]], ["cuerpo/Piel/dibujo", [["pattern", ""]]],
	["cuerpo/Piel/runas", [["glow", ""]]], ["cuerpo/Piel/piercings", [["piercings", ""]]],
	["cuerpo/Piel/mojada", [["wet_mode", "Tipo"], ["wet_amount", "Cantidad"]]],
	["cuerpo/Piel/relieve", [["muscle_definition", "Músculos"], ["fold_amount", "Surcos"]]],  # M69c
	["cuerpo/Piel/relieve_musculos", [["def_chest", "Pecho"], ["def_abs", "Abdomen"], ["def_back", "Espalda"],
		["def_shoulders", "Hombros"], ["def_arms", "Brazos"], ["def_glutes", "Glúteos"], ["def_thighs", "Muslos"],
		["def_calves", "Gemelos"]]],
	["cuerpo/Piel/relieve_surcos", [["fold_breast", "Bajo pecho"], ["fold_buttocks", "Nalgas"], ["fold_armpit", "Axilas"],
		["fold_groin", "Ingles"], ["fold_navel", "Ombligo"], ["fold_collar", "Clavículas"]]],
	["cuerpo/Piel/avanzado", [["shade_pick", "Sombra"], ["shade_color", "Color"]]],
	["cara/Boca/labios", [["lips_amount", "Color"], ["lips_pick", "Tono"], ["lips_color", "Elegido"], ["lips_gloss", "Brillo"],
		["lips_shape", "Reparto"]]],
	["cara/Cejas/cejas", [["brow_color", "Color"], ["brow_lift", "Altura"], ["brow_thickness", "Grosor"], ["brow_size", "Largo"]]],
	["cara/Maquillaje/sombra", [["shadow_amount", "Cantidad"], ["shadow_under", "Bajo el ojo"], ["shadow_wing", "Rabillo"],
		["shadow_soft", "Difuminado"], ["shadow_color", "Color"]]],
	["cara/Maquillaje/delineado", [["liner_thickness", "Arriba"], ["liner_lower", "Abajo"], ["liner_wing", "Rabillo"],
		["liner_wing_lift", "Subida"], ["liner_color", "Color"]]],
	["cara/Maquillaje/cara", [["base_amount", "Base"], ["base_tone", "Tono base"], ["contour_amount", "Contorno"],
		["contour_shape", "Forma"], ["glow_amount", "Iluminador"], ["glow_shape", "Forma ilum."], ["glow_pick", "Iluminador"],
		["glow_color", "Elegido"], ["blush_shape", "Forma rubor"]]],
	["cara/Maquillaje/pintura", [["paint_design", "Diseño"], ["paint_variant", "Variante"], ["paint_amount", "Intensidad"],
		["paint_width", "Grosor"], ["paint_soft", "Difuminado"], ["paint_side", "Lado"], ["paint_color", "Color"]]],
	["pelo/Brillo/brillo", [["hair_band", "Brillo"]]],
	["estilo/Sombreado/sombreado", [["style", "Estilo"], ["softness", "Suavidad"], ["mid_strength", "Tono medio"],
		["mid_gap", "Ancho medio"]]],
	["estilo/Sombreado/luz", [["smooth_light", "Continua"], ["fill_strength", "Relleno"], ["face_light", "Luz cara"], ["face_shadow_receive", "Sombra cara"],
		["face_sdf", "Cara limpia"], ["face_sdf_soft", "Borde cara"]]],  # D23c
	["estilo/Contorno/linea", [["width_px", "Grosor"], ["face_line", "En la cara"], ["outline_tint", "Tinte"]]],
	["estilo/Contorno/color_zona", [["line_cuerpo", "Cuerpo"], ["line_cara", "Cara"], ["line_manos", "Manos"],
		["line_pelo", "Pelo"], ["line_piezas", "Ropa"]]],
	["estilo/Brillos/brillos", [["rim_strength", "Borde"], ["rim_width", "Ancho"], ["rim_back", "Contraluz"],
		["rim_sharp", "Nítido"], ["face_shine", "Cara"]]],
]
const STEPS := 400.0  # SH.7: fino para que 1,25 px y 0,075 (los del estilo anime) caigan en un paso

var mesh: MeshInstance3D
var view: SubViewportContainer
var skin_button: CasillaColor
var sliders := {}  # clave de BodyMaterial.FINISH → HSlider
var skin_sliders := {}  # SH.7a: clave de BodyMaterial.SKIN → HSlider
var style_button: OptionButton  # M8: la lista de estilos (metadata de cada opción: su nombre de archivo)
var skin_box: VBoxContainer  # SH.7a: la sección Piel, visible solo en estilo anime
var brow_button: CasillaColor  # AC.6c.4b: color de la ceja (dentro de skin_box, con la sección Cejas)
var pick_buttons := {}  # PO.1: clave de color (PICK_COLORS) → CasillaColor
var line_buttons := {}  # M70: zona del contorno → CasillaColor
var reset_button: Button
var advanced_button: Button  # F26: abre o pliega advanced_box
var advanced_box: VBoxContainer
var named_labels := {}  # M24a: clave de NAMED → Label con el nombre de su valor
var tattoos: VBoxContainer  # PO.3b
var piercings: VBoxContainer  # PO.4b
var patterns: VBoxContainer  # D19c
var glows: VBoxContainer  # D20c2
var editor  # F75: BodyEditor (o null): cada gesto del panel es un paso de Deshacer
var clear_slider: HSlider  # D20a: «Transparencia» de la piel (fuera de la sección Piel: vale en los dos estilos)
var anime_rows: Array[Control] = []  # IB.4: filas que antes iban en la sección Piel (solo se ven en estilo anime)


func setup(body_view: SubViewportContainer, editor_in = null) -> void:
	view = body_view
	editor = editor_in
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
	skin_button = CasillaColor.new()
	skin_button.edit_alpha = false
	skin_button.tooltip_text = "Color de la piel"
	skin_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	skin_button.color_changed.connect(func(color: Color) -> void: _edit(func() -> void: BodyMaterial.set_color(mesh, SKIN, color)))
	_watch_picker(skin_button)
	_add_row("Color de piel", skin_button)
	for key: String in NAMES:
		_add_slider(key)
	_add_clear_slider()  # D20a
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
	brow_button = CasillaColor.new()
	brow_button.edit_alpha = false
	brow_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	brow_button.tooltip_text = "Color de las cejas"
	brow_button.color_changed.connect(func(color: Color) -> void:
		_edit(func() -> void:
			BodyMaterial.set_color(mesh, BROW, color)
			view.sync_lines()))
	_watch_picker(brow_button)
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
			patterns = PatternPanel.new()  # D19c
			skin_box.add_child(patterns)
			patterns.setup(view, editor)
			glows = GlowPanel.new()  # D20c2
			skin_box.add_child(glows)
			glows.setup(view, editor)
			piercings = PiercingPanel.new()  # PO.4b
			skin_box.add_child(piercings)
			piercings.setup(view, editor)
	_add_advanced()
	_add_line_colors()  # M70
	if editor != null:
		editor.watch("acabado", _finish_state, _put_finish)
	reset_button = Button.new()
	reset_button.text = "Restablecer acabado"
	reset_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	reset_button.pressed.connect(reset)
	add_child(reset_button)
	refresh()


## IB.4: [[clave de sección, título, caja], …] con las filas de PARTS (las mismas, con sus señales y su Deshacer).
## Lo que solo se ve en anime (lo de la sección Piel) sigue igual, fila a fila. «Avanzado ▸», «Color del contorno ▸»,
## los títulos y «Restablecer acabado» quedan fuera (el ↺ del panel llama a reset()).
func sections() -> Array:
	var found := []
	for part: Array in PARTS:
		var rows: Array = []
		var names: Array = []
		for entry: Array in part[1]:
			var row := _row_of(entry[0])
			if row == null:
				continue
			if skin_box.is_ancestor_of(row):
				anime_rows.append(row)
			row.show()
			rows.append(row)
			names.append(entry[1])
		if not rows.is_empty():
			found.append([part[0], "", Seccion.gather(rows, names)])
	refresh()
	return found


## IB.4: la fila (o el panel) de una clave de PARTS; null si no existe.
func _row_of(key: String) -> Control:
	match key:
		"skin_color":
			return skin_button.get_parent()
		"brow_color":
			return brow_button.get_parent()
		"style":
			return style_button.get_parent()
		"tattoos":
			return tattoos
		"piercings":
			return piercings
		"pattern":
			return patterns
		"glow":  # D20c2
			return glows
		"skin_clear":  # D20a
			return clear_slider.get_parent()
	if key.begins_with("line_") and line_buttons.has(key.trim_prefix("line_")):
		return line_buttons[key.trim_prefix("line_")].get_parent()
	for found: Dictionary in [sliders, skin_sliders, pick_buttons]:
		if found.has(key):
			return found[key].get_parent()
	return null


## Pone los controles como el material (sin avisar: no lo cambia).
func refresh() -> void:
	skin_button.color = BodyMaterial.get_color(mesh, SKIN)
	brow_button.color = BodyMaterial.get_color(mesh, BROW)
	for name: String in pick_buttons:
		pick_buttons[name].color = BodyMaterial.get_color(mesh, name)
	for zone: String in line_buttons:  # M70
		line_buttons[zone].color = BodyMaterial.line_color(mesh, zone)
	var finish: Dictionary = BodyMaterial.get_finish(mesh)
	for key: String in sliders:
		sliders[key].set_value_no_signal(finish[key])
	var anime := BodyMaterial.is_soft(mesh)
	var id := BodyMaterial.style_id(mesh)
	for index: int in style_button.item_count:
		if style_button.get_item_metadata(index) == id:
			style_button.select(index)
	skin_box.visible = anime
	for row: Control in anime_rows:  # IB.4: repartidas por secciones
		row.visible = anime
	tattoos.refresh()  # PO.3b
	patterns.refresh()  # D19c
	glows.refresh()  # D20c2
	piercings.refresh()  # PO.4b
	var skin: Dictionary = BodyMaterial.get_skin(mesh)
	skin_sliders["skin_material"].set_value_no_signal(0.0)  # M75: así cambiar el máximo no recorta (ni avisa)
	skin_sliders["skin_material"].max_value = BodyMaterial.skin_choice_names().size() - 1
	skin["skin_material"] = BodyMaterial.skin_choice(mesh)
	for key: String in skin_sliders:
		skin_sliders[key].set_value_no_signal(skin[key])
	clear_slider.set_value_no_signal(BodyMaterial.skin_clear(mesh))  # D20a
	_show_names()


## M75: los materiales propios cambiaron (guardar, borrar, renombrar): la piel y la barra «Material», al día.
func refresh_materials() -> void:
	BodyMaterial.refresh_own_skin(mesh)
	refresh()


## M24a: el nombre de cada barra de NAMED, el de su valor.
func _show_names() -> void:
	for key: String in named_labels:
		var names := _named(key)
		named_labels[key].text = names[clampi(roundi(skin_sliders[key].value), 0, names.size() - 1)]


## M26: los nombres de una barra de NAMED (los del material de piel, de materiales.json; M75: y los propios).
func _named(key: String) -> Array:
	return BodyMaterial.skin_choice_names() if key == "skin_material" else NAMED[key]


## SH.7a: cuerpo y piezas al estilo anime o al clásico; el acabado vuelve al del estilo.
func set_anime(on: bool) -> void:
	set_style("anime" if on else "clasico")


## M8: cuerpo y piezas al estilo de ese nombre; el acabado vuelve al del estilo.
func set_style(style_name: String) -> void:
	_edit(func() -> void: view.set_style_name(style_name))
	refresh()


## Vuelve a la piel y al acabado por defecto del estilo (sin cambiar de estilo).
func reset() -> void:
	_edit(_reset_values)
	refresh()


func _reset_values() -> void:
	BodyMaterial.set_color(mesh, SKIN, BodyMaterial.DEFAULTS[SKIN])
	BodyMaterial.set_color(mesh, BROW, BodyMaterial.EXTRA_COLORS[BROW])  # AC.6c.4b
	for name: String in pick_buttons:  # PO.1
		BodyMaterial.set_color(mesh, name, BodyMaterial.EXTRA_COLORS[name])
	var anime := BodyMaterial.is_soft(mesh)
	var finish: Dictionary = StyleLibrary.default_finish(BodyMaterial.style_id(mesh))  # M8: el del archivo
	for key: String in finish:
		BodyMaterial.set_finish(mesh, key, finish[key])
	if anime:
		var skin := StyleLibrary.start_skin(BodyMaterial.style_id(mesh))  # D17a: la del estilo
		for key: String in skin:
			BodyMaterial.set_skin(mesh, key, skin[key])
	BodyMaterial.set_line_colors(mesh, {})  # M70: vuelven los colores de línea del estilo
	BodyMaterial.set_skin_clear(mesh, 0.0)  # D20a: opaca
	view.sync_lines()
	view.sync_line_colors()  # AC.6c.4b: también en clásico, por el color de la ceja


func _add_slider(key: String) -> void:
	var limits: Array = BodyMaterial.FINISH[key]
	var slider := HSlider.new()
	slider.min_value = limits[0]
	slider.max_value = limits[1]
	slider.step = (limits[1] - limits[0]) / STEPS
	slider.scrollable = false  # la rueda no cambia valores sin querer (como en slider_panel.gd)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(func(value: float) -> void: _edit(func() -> void: BodyMaterial.set_finish(mesh, key, value)))
	_watch_slider(slider)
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


## M70: «Color del contorno ▸» (plegado, al final): un color por zona de la línea; el del estilo hasta que se elige otro.
## Se guarda en el preset («contorno») solo si difiere del estilo.
func _add_line_colors() -> void:
	var button := Button.new()
	button.toggle_mode = true
	button.flat = true
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.text = "Color del contorno ▸"
	button.tooltip_text = "Color de la línea de cada zona; sin elegir, el del estilo"
	add_child(button)
	var box := VBoxContainer.new()
	box.visible = false
	add_child(box)
	button.toggled.connect(func(open: bool) -> void:
		box.visible = open
		button.text = "Color del contorno ▾" if open else "Color del contorno ▸")
	for zone: String in LINE_TITLES:
		var picker := CasillaColor.new()
		picker.edit_alpha = false
		picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		picker.custom_minimum_size.y = 32
		picker.tooltip_text = LINE_TITLES[zone][1]
		picker.color_changed.connect(func(color: Color) -> void:
			_edit(func() -> void:
				var colors := BodyMaterial.line_colors_of(mesh)  # M70b: los de este personaje
				colors[zone] = color
				BodyMaterial.set_line_colors(mesh, colors)
				view.sync_line_colors()))
		_watch_picker(picker)
		line_buttons[zone] = picker
		_add_row(LINE_TITLES[zone][0], picker, box)


func _add_skin_slider(key: String, title := "", help := "", parent: Container = null) -> void:
	var limits: Array = BodyMaterial.SKIN[key]
	var slider := HSlider.new()
	slider.min_value = limits[0]
	slider.max_value = limits[1]
	var brow := key in BROW_NAMES  # AC.6c.4b
	slider.step = 1.0 if key in BodyMaterial.WHOLE_SKIN else 0.0 if brow or key in BodyMaterial.LINER_SKIN else (limits[1] - limits[0]) / STEPS  # PO.2: sin paso, el 1 de serie exacto
	slider.scrollable = false
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(func(value: float) -> void:
		_edit(func() -> void:
			if key == "skin_material":  # M75: la barra entera (de serie y propios)
				BodyMaterial.set_skin_choice(mesh, roundi(value))
				clear_slider.set_value_no_signal(BodyMaterial.skin_clear(mesh))  # D20a: un material transparente la cambia
			else:
				BodyMaterial.set_skin(mesh, key, value)
			if key in SYNC_KEYS or brow:  # PO.2: también el delineado (antes no llegaba a la línea del ojo)
				view.sync_lines())
		if key in NAMED:
			_show_names())
	_watch_slider(slider)
	slider.tooltip_text = help if help != "" else BROW_HELP[key] if brow else SKIN_HELP[key]
	skin_sliders[key] = slider
	_add_row(title if title != "" else BROW_NAMES[key] if brow else SKIN_NAMES[key], slider, parent if parent else skin_box)
	if key in NAMED:  # M24a
		var label := Label.new()
		label.custom_minimum_size.x = NAME_WIDTH
		named_labels[key] = label
		slider.get_parent().add_child(label)


## D20a: la barra «Transparencia» de la piel (0 opaca, hasta SkinClear.MAX), con su paso de Deshacer.
func _add_clear_slider() -> void:
	clear_slider = HSlider.new()
	clear_slider.max_value = BodyMaterial.SkinClear.MAX
	clear_slider.step = BodyMaterial.SkinClear.MAX / STEPS
	clear_slider.scrollable = false
	clear_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clear_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	clear_slider.value_changed.connect(func(value: float) -> void:
		_edit(func() -> void: BodyMaterial.set_skin_clear(mesh, value)))
	_watch_slider(clear_slider)
	clear_slider.tooltip_text = "0: piel opaca; más: se ve a través del cuerpo (ropa, pelo y fondo de detrás)"
	_add_row("Transparencia", clear_slider)


## PO.1: el botón del color elegido (rubor, labios o pecas), debajo de su barra. PO.2: y los del maquillaje de ojos.
func _add_pick_color(name: String, title := "Color", help := "El color elegido; se usa según la barra de arriba",
		parent: Container = null) -> void:
	var button := CasillaColor.new()
	button.edit_alpha = false
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.tooltip_text = help
	button.color_changed.connect(func(color: Color) -> void:
		_edit(func() -> void:
			BodyMaterial.set_color(mesh, name, color)
			if name in SYNC_KEYS:
				view.sync_lines()))
	_watch_picker(button)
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


## F75: `change` como un paso de Deshacer (dentro de un gesto ya abierto, solo se aplica).
func _edit(change: Callable) -> void:
	var alone: bool = editor != null and not editor.is_changing()
	if alone:
		editor.begin_change()
	change.call()
	if alone:
		editor.end_change()


## F75: arrastrar una barra entera (de pulsar a soltar) es un solo paso.
func _watch_slider(slider: HSlider) -> void:
	if editor == null:
		return
	slider.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			editor.begin_change())
	slider.drag_ended.connect(func(_changed: bool) -> void: editor.end_change())


## F75: un selector de color abierto (de abrir a cerrar) es un solo paso.
func _watch_picker(button: CasillaColor) -> void:
	if editor == null:
		return
	button.pressed.connect(func() -> void: editor.begin_change())
	button.popup_closed.connect(func() -> void: editor.end_change())


## F75: lo que Deshacer guarda del acabado: estilo, colores, acabado y piel.
func _finish_state() -> Dictionary:
	var colors := {}
	for name: String in [SKIN, BROW] + pick_buttons.keys():
		colors[name] = BodyMaterial.get_color(mesh, name)
	return {"estilo": BodyMaterial.style_id(mesh), "colores": colors, "contorno": BodyMaterial.line_colors_of(mesh),  # M70
		"acabado": BodyMaterial.get_finish(mesh), "piel": BodyMaterial.get_skin(mesh),
		"material_piel": BodyMaterial.own_skin_material(mesh),  # M75
		"transparencia": BodyMaterial.skin_clear(mesh)}  # D20a


func _put_finish(state: Variant) -> void:
	if state["estilo"] != BodyMaterial.style_id(mesh):
		view.set_style_name(state["estilo"])
	for name: String in state["colores"]:
		BodyMaterial.set_color(mesh, name, state["colores"][name])
	for key: String in state["acabado"]:
		BodyMaterial.set_finish(mesh, key, state["acabado"][key])
	for key: String in state["piel"]:
		BodyMaterial.set_skin(mesh, key, state["piel"][key])
	if state["material_piel"] != "":  # M75
		BodyMaterial.set_own_skin_material(mesh, state["material_piel"])
	BodyMaterial.set_skin_clear(mesh, state.get("transparencia", 0.0))  # D20a
	BodyMaterial.set_line_colors(mesh, state["contorno"])  # M70
	view.sync_lines()
	view.sync_line_colors()
	view.sync_lines()
	refresh()
