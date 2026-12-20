class_name BodyMaterial
extends RefCounted
## Material del cuerpo en estilo ilustración: toon.gdshader con el contorno (outline.gdshader) como next_pass.
##
## Uso:
##   BodyMaterial.apply(species.mesh)
##   BodyMaterial.set_garment_visible(species.mesh, false)
##   BodyMaterial.set_outline_width(species.mesh, 2.0)    # píxeles, de 0 (sin contorno) a 10
##   BodyMaterial.set_finish(species.mesh, "rim_width", 0.4)   # acabado (paso 4.7): las claves de FINISH
##   var finish := BodyMaterial.get_finish(species.mesh)       # {softness, rim_strength, rim_width, width_px}
##   BodyMaterial.set_unlit(species.mesh, true)           # sin luces ni contorno: color exacto, para las pruebas de color
##   var copy := BodyMaterial.standalone(species.mesh)    # para un juego sin el addon (shaders incrustados)
##   BodyMaterial.apply(piece_mesh, true)                 # paso AB.6: una pieza (ropa, pelo) sobre el cuerpo
##   BodyMaterial.set_skin_zones(species.mesh, species.skin_zones)   # SH.8: rubor, labios y pecas (null: sin zonas)
##   BodyMaterial.set_skin_maps(species.mesh, regions, makeup, thickness, relief)  # PO.2, SL.3 y M69b: pecas por zona, maquillaje, grosor, relieve
##   BodyMaterial.set_skin_maps(species.mesh, regions, makeup, thickness, relief, face_shadow)  # D23b: y cara_sombra.png
##   BodyMaterial.set_build(species.mesh, 0.7, 0.4)    # M69b: Músculo y Grasa del cuerpo (0–1), para el relieve
##   BodyMaterial.set_style(species.mesh, true)          # SH.7a: estilo anime (toon_soft) en esta malla; false: clásico
##   StyleLibrary.use(species.mesh, "anime")             # M8: un estilo por nombre (estilos/<nombre>.json)
##   var id := BodyMaterial.style_id(species.mesh)        # M8: el nombre del estilo de la malla
##   BodyMaterial.set_skin(species.mesh, "freckles", 3)   # SH.7a: piel del estilo anime (claves de SKIN), solo el cuerpo
##   BodyMaterial.set_hide_mask(species.mesh, mask)       # 12.1b: piel que no se dibuja (A > 0,5 sobre las UV; null: nada)
##   BodyMaterial.set_base_texture(piece_mesh, texture)   # 13.3h: textura de una pieza, teñida por su color (null: ninguna)
##   BodyMaterial.set_line_zone(hair_mesh, "pelo")        # M9: la línea de esa pieza, con la zona «pelo» de su estilo
##   BodyMaterial.set_tattoos(species.mesh, lista)        # PO.3a: tatuajes (TattooLibrary); devuelve los avisos
##   BodyMaterial.set_pattern(species.mesh, dibujo)       # D19a: manchas, rayas o escamas (SkinPattern), bajo los tatuajes
##   BodyMaterial.pattern_grooves(species.mesh)           # D19b: surcos del dibujo para el .glb (null si el estilo no tiene relieve)
##   BodyMaterial.set_glow(species.mesh, brillo)          # D20c: venas o runas que brillan (SkinGlow), aparte de los tatuajes
##   BodyMaterial.glow_emission(species.mesh)             # D20c: su textura de emisión para el .glb (null sin brillo)
##   BodyMaterial.use_skin_library(view.materials)        # M75: la biblioteca de materiales que ve la piel (la de la app)
##   BodyMaterial.set_own_skin_material(species.mesh, "metal_mio")  # M75: un material propio en la piel (false: no está)
##   BodyMaterial.set_skin_clear(species.mesh, 0.5)       # D20a: piel transparente (0 opaca; SkinClear), en los dos estilos
## Paso AB.6: una pieza usa una copia del toon que se adelanta PIECE_PULL metros hacia la cámara: tapa la piel que
## asoma a menos de esa distancia al moverse (sin borrar nada). El shader del cuerpo no cambia.
## El interruptor de la prenda, los colores y el grosor son parámetros del material: el exportador (paso 3.6) lee
## is_garment_visible() y get_color(). Si la malla no tiene este material, valen DEFAULTS (prenda visible).
## DEFAULTS y OUTLINE_DEFAULTS son los valores por defecto de toon.gdshader y outline.gdshader: apply() los pone
## todos, y hacen falta aquí porque con --headless Godot no los lee del shader (probar_material.gd comprueba que coinciden).

const SHADER := preload("toon.gdshader")
const PieceShader := preload("piece_shader.gd")  # MZ.1–MZ.2: las piezas usan el shader con zonas
const FacePaint := preload("face_paint.gd")  # M24a: pintura facial
const FaceMakeup := preload("face_makeup.gd")  # M24b: maquillaje de cara
const TattooPaint := preload("tattoo_paint.gd")  # PO.3a: tatuajes
const StyleNormals := preload("style_normals.gd")  # D17b: las normales que pide el estilo
const TattooLibrary := preload("tattoo_library.gd")
const SkinPattern := preload("skin_pattern.gd")  # D19a: el dibujo de la piel, en la misma capa que los tatuajes
const SkinGlow := preload("skin_glow.gd")  # D20c: el brillo de la piel, en su propia capa
const MaterialLibrary := preload("material_library.gd")  # M26: materiales de la piel
const SKIN_MATERIALS := 13  # D20b: con «Fantasma»; M26: los de serie de materiales.json (el máximo de «skin_material»; lo vigila la prueba)
const SKIN_MATERIAL_KEYS := {"skin_mat_gloss": "zone_gloss", "skin_mat_metal": "zone_metal", "skin_mat_rim": "zone_rim",
	"skin_mat_emission": "zone_emission"}  # M26: uniform de toon_soft → valor de MaterialLibrary.to_shader
static var _skin_library: MaterialLibrary  # M26: los de serie, leídos una vez; M75: o la de use_skin_library
const SkinClear := preload("skin_clear.gd")  # D20a: piel transparente
const OWN_SKIN_META := "material_piel"  # M75: meta del material del cuerpo con el id del material propio de la piel
const OUTLINE_SHADER := preload("outline.gdshader")
const DEFAULTS := {
	"skin_color": Color(0.80, 0.80, 0.80), "garment_color": Color(0.20, 0.20, 0.23), "show_garment": true, "unlit": false,
	"mouth_color": Color(0.03, 0.02, 0.02),  # 9.8b (D58)
	"mid_shade": 0.9, "shadow_shade": 0.73, "mid_threshold": 0.45,
	"shadow_threshold": 0.0, "softness": 0.04, "rim_color": Color(1.0, 0.95, 0.92), "rim_strength": 0.25, "rim_width": 0.3,
	"muscle_definition": 0.0, "fold_amount": 0.0, "body_muscle": 0.5, "body_weight": 0.5, "relief_shift": 0.35,  # M69b: relieve
	"relief_dark": 0.6,  # M69e
	"def_chest": 1.0, "def_abs": 1.0, "def_back": 1.0, "def_shoulders": 1.0, "def_arms": 1.0, "def_glutes": 1.0,
	"def_thighs": 1.0, "def_calves": 1.0, "fold_breast": 1.0, "fold_buttocks": 1.0, "fold_armpit": 1.0, "fold_groin": 1.0,
	"fold_navel": 1.0, "fold_collar": 1.0}
const OUTLINE_DEFAULTS := {"outline_color": Color(0.07, 0.05, 0.06), "width_px": 2.5, "outline_tint": 0.0, "face_line": 1.0,
	"skin_color": Color(0.80, 0.80, 0.80), "garment_color": Color(0.20, 0.20, 0.23), "show_garment": true,
	"base_scale": 1.0, "base_max_mm": 0.0, "face_scale": 1.0, "face_max_mm": 0.0, "face_color": Color(0.07, 0.05, 0.06),  # M9
	"hand_scale": 1.0, "hand_max_mm": 0.0, "hand_color": Color(0.07, 0.05, 0.06), "has_zone_map": false,  # F120
	"depth_pull": 0.0}  # D8: el de la pieza (set_depth_pull)
const OUTLINE_SYNC := ["skin_color", "garment_color", "show_garment", "skin_zones", "hide_mask", "base_tex", "skin_regions", "depth_pull"]  # SH.4b: los lee también el contorno; M9: las regiones (manos); D8
## M9 (ruta/pasos/M9_contorno_zona.md): contorno por zona. Cada zona: {"grosor": × width_px, "max_mm": máximo en mm del
## mundo (0: sin máximo), "color"}. En el shader: cara y manos con su uniform; la base es el cuerpo o la pieza entera.
const LINE_ZONES := {"cuerpo": "base", "cara": "face", "manos": "hand", "pelo": "base", "piezas": "base"}
const LINE_ZONE_LIMITS := {"grosor": [0.0, 4.0], "max_mm": [0.0, 20.0]}  # el hint_range de outline.gdshader
## Las de los estilos de serie (las mismas que estilos/anime.json y clasico.json, como SOFT_OUTLINE_PX); color: el del
## contorno. Provisionales: los juzga el usuario.
const SOFT_LINE_ZONES := {"cara": {"grosor": 0.8}, "manos": {"grosor": 0.6, "max_mm": 1.0}}
const CLASSIC_LINE_ZONES := {"cara": {"grosor": 0.5}, "manos": {"grosor": 0.6, "max_mm": 1.0}}
const MAX_OUTLINE_PX := 10.0  # el máximo de width_px en outline.gdshader
const PIECE_PULL := 0.005  # metros (paso AB.6)
const PULL_CODE := """uniform float depth_pull = 0.0;

void vertex() {
	vec4 view = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	view.xyz -= normalize(view.xyz) * depth_pull;
	POSITION = PROJECTION_MATRIX * view;
}

"""
static var _piece_shader: Shader
const SOFT_SHADER := preload("toon_soft.gdshader")
const SOFT_DEFAULTS := {
	"skin_color": Color(0.80, 0.80, 0.80), "garment_color": Color(0.20, 0.20, 0.23), "show_garment": true, "unlit": false,
	"mouth_color": Color(0.03, 0.02, 0.02),  # 9.8b (D58)
	"threshold": 0.05, "softness": 0.09, "shade_strength": 1.0, "ground_weight": 0.025,
	"shade_pick": 0.0, "shade_color": Color(0.62, 0.42, 0.45),  # F26: sombra de la piel a mano (0: la calculada)
	"rim_color": Color(1.0, 0.95, 0.92), "rim_strength": 0.075, "rim_width": 0.3, "detail_amount": 0.0,
	"edge_strength": 0.0, "gloss_strength": 0.0, "gloss_size": 0.05, "gloss_softness": 0.05,
	"gloss_color": Color(1.0, 0.96, 0.94), "fill_strength": 0.0, "fill_warm": Color(1.0, 0.72, 0.58),
	"fill_cool": Color(0.70, 0.80, 1.0), "rim_back": 0.0, "rim_sharp": 0.0, "rim_back_color": Color(1.0, 0.86, 0.74),  # SL.1
	"mid_strength": 0.0, "mid_gap": 0.3,  # SL.4; F27: ancho del tono medio (0,3: el de SL.4)
	"smooth_light": 0.0,  # D17a: luz continua (0: el corte del anime)
	"real_light": 0.0, "real_rough": 0.56,  # SH.13: semirrealista tipo Overwatch (lo pone el estilo)
	"face_shine": 0.0, "translucency": 0.0,  # SL.3
	"blush_amount": 0.0, "lips_amount": 0.0, "freckles": 0.0,
	"blush_pick": 0.0, "blush_color": Color(0.95, 0.45, 0.50), "lips_pick": 0.0, "lips_color": Color(0.80, 0.30, 0.35),  # PO.1
	"lips_gloss": 0.0, "freckle_pick": 0.0, "freckle_color": Color(0.45, 0.28, 0.18), "freckle_size": 1.0, "freckle_density": 1.0,
	"shadow_color": Color(0.55, 0.32, 0.42), "freckle_face": 1.0, "freckle_cheeks": 1.0, "freckle_neck": 1.0,  # PO.2
	"freckle_shoulders": 1.0, "freckle_chest": 1.0, "freckle_back": 1.0, "freckle_arms": 1.0, "freckle_hands": 1.0,
	"freckle_legs": 1.0, "shadow_amount": 0.0, "shadow_under": 0.0, "shadow_wing": 0.0, "shadow_soft": 0.5,
	"shadow_receive": 1.0, "face_shadow_receive": 1.0, "face_light": 0.0, "hair_band_strength": 0.0, "hair_band_height": 0.55,
	"hair_band_width": 0.07, "hair_band_softness": 0.05, "hair_band_color": Color(1.0, 0.98, 0.95),
	"hair_head": Transform3D.IDENTITY,
	"face_sdf": 0.0, "face_sdf_soft": 0.02,  # D23b: sombra de cara limpia (0: como antes)
	"paint_design": 0.0, "paint_variant": 0.0, "paint_amount": 0.85, "paint_width": 1.0, "paint_soft": 0.15,  # M24a
	"paint_side": 0.0, "paint_color": Color(0.72, 0.10, 0.14), "paint_frame": Vector4.ZERO, "paint_strokes": null,  # los trazos: FacePaint.strokes (set_skin)
	"base_amount": 0.0, "base_tone": 0.0, "contour_amount": 0.0, "contour_shape": 0.0, "glow_amount": 0.0,  # M24b
	"glow_shape": 0.0, "glow_pick": 0.0, "glow_color": Color(1.0, 0.88, 0.74), "blush_shape": 0.0, "lips_shape": 0.0,
	"makeup_strokes": null,  # los trazos: FaceMakeup.strokes (set_skin)
	"wet_amount": 0.0, "wet_mode": 0.0,  # M25
	"skin_mat_gloss": 0.0, "skin_mat_metal": 0.0, "skin_mat_rim": 0.0, "skin_mat_emission": 0.0,  # M26 (set_skin «skin_material»)
	"muscle_definition": 0.0, "fold_amount": 0.0, "body_muscle": 0.5, "body_weight": 0.5,  # M69b: relieve
	"relief_shift": 0.35, "relief_tint": 0.15, "relief_dark": 0.6,  # M69b y M69e: por revisar (ficha §8)
	"relief_bump": 0.0,  # D17c: el relieve inclina la normal (lo pone el estilo)
	"pattern_bump": 0.0,  # D19b: «Relieve» del dibujo (lo pone _set_pattern_relief)
	"skin_glow_color": Color(1.0, 0.45, 0.1), "skin_glow_strength": 0.0,  # D20c: lo pone set_glow
	"def_chest": 1.0, "def_abs": 1.0, "def_back": 1.0, "def_shoulders": 1.0, "def_arms": 1.0, "def_glutes": 1.0,
	"def_thighs": 1.0, "def_calves": 1.0, "fold_breast": 1.0, "fold_buttocks": 1.0, "fold_armpit": 1.0, "fold_groin": 1.0,
	"fold_navel": 1.0, "fold_collar": 1.0}
static var soft_enabled := false  # estilo por defecto de apply() (SH.2); cada malla cambia con set_style (SH.7a)
static var _soft_piece_shader: Shader
## Acabado: borde entre tonos, rim (fuerza y ancho) y grosor del contorno, con su rango (el hint_range de los shaders).
const FINISH := {"softness": [0.0, 0.5], "rim_strength": [0.0, 1.0], "rim_width": [0.0, 1.0], "width_px": [0.0, MAX_OUTLINE_PX]}
## SH.7a: piel del estilo anime, solo en el cuerpo (el hint_range de toon_soft). freckles va de uno en uno.
const SKIN := {"edge_strength": [0.0, 1.0], "gloss_strength": [0.0, 1.0], "blush_amount": [0.0, 1.0],
	"blush_pick": [0.0, 1.0], "lips_amount": [0.0, 1.0], "lips_pick": [0.0, 1.0], "lips_gloss": [0.0, 1.0],  # PO.1
	"freckles": [0.0, 10.0], "freckle_size": [0.5, 2.5], "freckle_density": [0.5, 2.5], "freckle_pick": [0.0, 1.0],  # PO.1
	"face_shadow_receive": [0.0, 1.0], "face_light": [0.0, 0.5],
	"face_sdf": [0.0, 1.0], "face_sdf_soft": [0.0, 0.2],  # D23b
	"outline_tint": [0.0, 1.0], "face_line": [0.0, 1.0], "hair_band": [0.0, 2.0],
	"fill_strength": [0.0, 1.0], "rim_back": [0.0, 1.0], "rim_sharp": [0.0, 1.0],  # SL.1
	"mid_strength": [0.0, 1.0], "mid_gap": [0.0, 0.6],  # SL.4; F27
	"smooth_light": [0.0, 1.0],  # D17a
	"face_shine": [0.0, 1.0], "translucency": [0.0, 1.0],  # SL.3
	"brow_lift": [-0.003, 0.003], "brow_thickness": [0.5, 4.0], "brow_size": [0.6, 1.5],
	"freckle_face": [0.0, 2.0], "freckle_cheeks": [0.0, 2.0], "freckle_neck": [0.0, 2.0], "freckle_shoulders": [0.0, 2.0],  # PO.2
	"freckle_chest": [0.0, 2.0], "freckle_back": [0.0, 2.0], "freckle_arms": [0.0, 2.0], "freckle_hands": [0.0, 2.0],
	"freckle_legs": [0.0, 2.0],
	"shadow_amount": [0.0, 1.0], "shadow_under": [0.0, 1.0], "shadow_wing": [0.0, 1.0], "shadow_soft": [0.0, 1.0],  # PO.2
	"liner_thickness": [0.5, 6.5],
	"liner_lower": [0.5, 5.5], "liner_wing": [0.0, 0.005], "liner_wing_lift": [-0.4, 0.8],  # M42: los de eye_line.gdshader
	"base_amount": [0.0, 1.0], "base_tone": [-1.0, 1.0], "contour_amount": [0.0, 1.0], "contour_shape": [0.0, 3.0],  # M24b
	"glow_amount": [0.0, 1.0], "glow_shape": [0.0, 3.0], "glow_pick": [0.0, 1.0], "blush_shape": [0.0, 5.0], "lips_shape": [0.0, 3.0],
	"paint_design": [0.0, 12.0], "paint_variant": [0.0, 9.0], "paint_amount": [0.0, 1.0], "paint_width": [0.5, 2.5],  # M24a
	"paint_soft": [0.0, 1.0], "paint_side": [0.0, 2.0],
	"wet_amount": [0.0, 1.0], "wet_mode": [0.0, 1.0],  # M25: piel mojada (0: seca); tipo 0 sudor, 1 mojada
	"skin_material": [0.0, 13.0],  # D20b: 13; M26: 0 piel normal; n, el n-ésimo de serie de materiales.json (SKIN_MATERIALS)
	"muscle_definition": [0.0, 1.0], "fold_amount": [0.0, 1.0],  # M69b: relieve (generales) y por zona (RELIEF_ZONES)
	"def_chest": [0.0, 2.0], "def_abs": [0.0, 2.0], "def_back": [0.0, 2.0], "def_shoulders": [0.0, 2.0], "def_arms": [0.0, 2.0],
	"def_glutes": [0.0, 2.0], "def_thighs": [0.0, 2.0], "def_calves": [0.0, 2.0], "fold_breast": [0.0, 2.0],
	"fold_buttocks": [0.0, 2.0], "fold_armpit": [0.0, 2.0], "fold_groin": [0.0, 2.0], "fold_navel": [0.0, 2.0],
	"fold_collar": [0.0, 2.0],
	"shade_pick": [0.0, 1.0]}  # F26: sombra elegida (0: la calculada, D48)  # PO.2: hasta 2,9 mm sobre el lazo (eye_line.gdshader)
const WHOLE_SKIN := ["freckles", "paint_design", "paint_variant", "paint_side", "wet_mode", "skin_material",
	"contour_shape", "glow_shape", "blush_shape", "lips_shape"]  # sus barras van de uno en uno (M24a, M25, M26, M24b)
const OUTLINE_SKIN := ["outline_tint", "face_line"]  # SH.4b: van al material del contorno
## Al pasar el cuerpo al estilo anime: banda y brillo elegidos (D52); rubor y labios, la propuesta de la hoja de SH.8.
## D54: sin sombra proyectada en la cara (la A); luz en la cara, línea teñida y línea en la cara, propuestas de SH.4b y X.7.
## hair_band (SH.6b): la vista lo copia como hair_band_strength a las piezas de pelo; en el cuerpo no hace nada.
## BROW_SKIN (AC.6c.4a): Altura (m), Grosor y Tamaño de la ceja; la vista los copia a ceja_l y ceja_r. En el cuerpo no
## hacen nada. En estilo clásico, get_skin da SKIN_START: las cejas se ven con los de serie.
const SKIN_START := {"edge_strength": 0.6, "gloss_strength": 0.35, "blush_amount": 0.35, "blush_pick": 0.0, "lips_amount": 0.45,
	"lips_pick": 0.0, "lips_gloss": 0.25, "freckles": 0.0, "freckle_size": 1.0, "freckle_density": 1.0, "freckle_pick": 0.0,  # PO.1: lips_gloss por revisar
	"face_shadow_receive": 0.0, "face_light": 0.15, "outline_tint": 0.8, "face_line": 0.5, "hair_band": 0.6,
	"face_sdf": 0.0, "face_sdf_soft": 0.02,  # D23b: apagada hasta que el usuario la elija (decisión 1b)
	"fill_strength": 0.3, "rim_back": 0.5, "rim_sharp": 0.0,  # SL.1: provisionales, por revisar
	"mid_strength": 0.5, "mid_gap": 0.3,  # SL.4: provisional, por revisar; F27: el de SL.4
	"smooth_light": 0.0,  # D17a: el anime, con corte; un estilo puede traer otra (su "piel")
	"face_shine": 0.0, "translucency": 0.0,  # SL.3: a 0 hasta que el responsable elija (ficha SL §2)
	"brow_lift": 0.0, "brow_thickness": 1.0, "brow_size": 1.0,
	"freckle_face": 1.0, "freckle_cheeks": 1.0, "freckle_neck": 1.0, "freckle_shoulders": 1.0, "freckle_chest": 1.0,  # PO.2
	"freckle_back": 1.0, "freckle_arms": 1.0, "freckle_hands": 1.0, "freckle_legs": 1.0,
	"shadow_amount": 0.0, "shadow_under": 0.0, "shadow_wing": 0.0, "shadow_soft": 0.5, "liner_thickness": 1.0,  # PO.2: por revisar
	"liner_lower": 1.0, "liner_wing": 0.0, "liner_wing_lift": 0.0,  # M42: como antes (sin rabillo)
	"base_amount": 0.0, "base_tone": 0.0, "contour_amount": 0.0, "contour_shape": 0.0, "glow_amount": 0.0, "glow_shape": 0.0,  # M24b
	"glow_pick": 0.0, "blush_shape": 0.0, "lips_shape": 0.0,
	"paint_design": 0.0, "paint_variant": 0.0, "paint_amount": 0.85, "paint_width": 1.0, "paint_soft": 0.15, "paint_side": 0.0,  # M24a
	"wet_amount": 0.0, "wet_mode": 0.0,  # M25
	"skin_material": 0.0,  # M26: piel normal
	"muscle_definition": 0.0, "fold_amount": 0.0,  # M69b: sin relieve, como antes
	"def_chest": 1.0, "def_abs": 1.0, "def_back": 1.0, "def_shoulders": 1.0, "def_arms": 1.0, "def_glutes": 1.0,
	"def_thighs": 1.0, "def_calves": 1.0, "fold_breast": 1.0, "fold_buttocks": 1.0, "fold_armpit": 1.0, "fold_groin": 1.0,
	"fold_navel": 1.0, "fold_collar": 1.0,
	"shade_pick": 0.0}  # F26: de serie, la sombra calculada (D48)
const BROW_SKIN := ["brow_lift", "brow_thickness", "brow_size"]
const MAKEUP_STROKE_KEYS := ["blush_shape", "contour_shape", "glow_shape", "contour_amount", "glow_amount"]  # M24b
## PO.2: pecas por región (× la cantidad del nivel; 1 = como el nivel, 2 = toda la región aunque el nivel no llegue).
## En el orden de las regiones de regiones.png (1 a 9).
const FRECKLE_REGIONS := ["freckle_face", "freckle_cheeks", "freckle_neck", "freckle_shoulders", "freckle_chest",
	"freckle_back", "freckle_arms", "freckle_hands", "freckle_legs"]
## M69b: relieve por zona (× la general; 0 = nada, 2 = el doble). En el orden de los ids de regiones.png: G = músculo
## (1 a 8), B = surco (1 a 6).
const RELIEF_ZONES := ["def_chest", "def_abs", "def_back", "def_shoulders", "def_arms", "def_glutes", "def_thighs",
	"def_calves", "fold_breast", "fold_buttocks", "fold_armpit", "fold_groin", "fold_navel", "fold_collar"]
const LINER_SKIN := ["liner_thickness", "liner_lower", "liner_wing", "liner_wing_lift"]  # PO.2: la vista los copia a las líneas (linea_*), con liner_color; M42: también a la de abajo
## AC.6c.4a: colores que no son uniform del cuerpo pero viven en su material (get_color y set_color), con su valor de
## serie. brow_color: el de la ceja (D-a), que la vista copia a ceja_l y ceja_r; vale en los dos estilos.
const EXTRA_COLORS := {"brow_color": Color(0.25, 0.16, 0.12), "blush_color": Color(0.95, 0.45, 0.50),
	"lips_color": Color(0.80, 0.30, 0.35), "freckle_color": Color(0.45, 0.28, 0.18),  # PO.1: los elegidos de rubor, labios y pecas
	"shadow_color": Color(0.55, 0.32, 0.42), "liner_color": Color(0.18, 0.07, 0.08),  # PO.2: sombra de ojos (por revisar) y delineado (el de eye_line)
	"shade_color": Color(0.62, 0.42, 0.45),  # F26: la sombra de la piel a mano (por revisar); no es la de ojos
	"paint_color": Color(0.72, 0.10, 0.14),  # M24a: la pintura facial
	"glow_color": Color(1.0, 0.88, 0.74)}  # M24b: el iluminador elegido
const SOFT_OUTLINE_PX := 1.25  # grosor de la línea del estilo anime: el de la base aprobada en SH.1
const EXPORT_ZONES_SIZE := 256  # SH.5: el mapa de zonas va reducido dentro del .tres (1024² en texto: 14 MB; 256²: 0,9 MB)
const EXPORT_TATTOO_SIZE := 512  # PO.3a: la capa de tatuajes dentro del .tres (aprobado; peso medido en probar_tatuajes)
const EXPORT_LINE_SIZE := 128  # M9: los mapas que solo lee el contorno (cara en LA8, manos en R8), aún más pequeños
const KEEP_ON_SWITCH := ["skin_color", "garment_color", "show_garment", "depth_pull", "skin_zones", "skin_regions", "skin_makeup", "skin_thickness", "tattoo_layer", "brow_color", "blush_color", "lips_color", "freckle_color", "shadow_color", "liner_color", "shade_color", "paint_color", "paint_frame", "paint_strokes", "glow_color", "makeup_strokes", "has_zones", "zone_color", "zone_gloss",
	"zone_gloss_size", "zone_metal", "zone_rim", "zone_alpha", "zone_emission", "zone_soft", "hide_mask", "base_tex",
	"has_zone_map", "zone_map",  # M61b1: el mapa de zonas de la pieza
	"hair2_color", "hair2_mode", "hair2_at", "hair2_soft",  # M22: el pelo de varios colores
	"skin_mat_gloss", "skin_mat_metal", "skin_mat_rim", "skin_mat_emission",  # M26: salen de «skin_material», como paint_strokes
	"skin_relief", "body_muscle", "body_weight",  # M69b: el mapa y el cuerpo, no el estilo
	"face_shadow_map"]  # D23b: el mapa de la sombra de cara


static func apply(mesh: MeshInstance3D, piece := false, soft := soft_enabled) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = piece_shader(soft) if piece else body_shader(soft)
	var defaults := SOFT_DEFAULTS if soft else DEFAULTS
	for name: String in defaults:
		material.set_shader_parameter(name, defaults[name])
	if piece:
		PieceShader.init_zones(material, defaults["skin_color"])  # MZ.2: una sola zona, como antes
	var outline := ShaderMaterial.new()
	outline.shader = OUTLINE_SHADER
	for name: String in OUTLINE_DEFAULTS:
		outline.set_shader_parameter(name, OUTLINE_DEFAULTS[name])
	for name: String in OUTLINE_SYNC:
		outline.set_shader_parameter(name, defaults.get(name, outline.get_shader_parameter(name)))  # D8: depth_pull no está en defaults
	material.next_pass = outline
	material.set_meta("outline", outline)  # para devolver el contorno al salir de unlit
	mesh.material_override = material
	if piece:
		set_depth_pull(mesh, PIECE_PULL)
	return material


## D8: adelanto de una pieza hacia la cámara (metros; AB.6), en el material, sus pasadas y su contorno: la línea de una
## prenda pegada se adelanta como la prenda (sin él, pelea en profundidad con la piel y con la línea del cuerpo).
static func set_depth_pull(mesh: MeshInstance3D, meters: float) -> void:
	_set_both(mesh, "depth_pull", meters)


## SH.4b: un parámetro en el material y, si lo lee también el contorno (OUTLINE_SYNC), en el contorno.
static func _set_both(mesh: MeshInstance3D, name: String, value: Variant) -> void:
	var material := mesh.material_override as ShaderMaterial
	material.set_shader_parameter(name, value)
	for extra: ShaderMaterial in PieceShader.extra_passes(material):  # MZ.2 y MZ.7: transparente y capas de pelaje
		extra.set_shader_parameter(name, value)
	if name in OUTLINE_SYNC and material.has_meta("outline"):
		(material.get_meta("outline") as ShaderMaterial).set_shader_parameter(name, value)


## D17b: [pasos de suavizado, cara de elipsoide 0–1] que pide el estilo de la malla; sin estilo o sin "normales", los
## de siempre (StyleNormals.SMOOTH_STEPS y 1).
static func style_normals(mesh: MeshInstance3D) -> Array:
	var material := mesh.material_override
	var wanted: Dictionary = material.get_meta("normales", {}) if material != null else {}
	return [int(wanted.get("suavizado", StyleNormals.SMOOTH_STEPS)), float(wanted.get("cara", 1.0))]


## SH.7a: cambia el estilo de la malla (soft: anime, toon_soft; si no, clásico) sin perder colores, prenda, unlit,
## adelanto de pieza ni zonas de piel. El acabado vuelve al del estilo nuevo y, en el cuerpo anime, la piel a SKIN_START.
## piece: si la malla es una pieza (usa la copia con depth_pull). Si ya está en ese estilo, no cambia nada.
## M8: style (StyleLibrary.read; mejor StyleLibrary.use): sus valores, su acabado y su color de línea sobre los del
## shader. Sin él, los del shader, como antes, con el nombre "anime" o "clasico".
static func set_style(mesh: MeshInstance3D, soft: bool, piece := false, style := {}) -> void:
	var id: String = style.get("id", "anime" if soft else "clasico")
	if is_soft(mesh) == soft and mesh.material_override != null and style_id(mesh) == id:
		if not mesh.material_override.has_meta("zonas_contorno"):  # M9: recién hecho con apply(): solo faltan las zonas
			_use_line_zones(mesh, soft, piece, style)
		return
	if mesh.material_override == null:
		apply(mesh, piece, soft)
	# El mismo ShaderMaterial (y su contorno), con otro shader: quien guarde una referencia (StyleView) ve el cambio.
	var material := mesh.material_override as ShaderMaterial
	var kept := {}
	var unlit: bool = material.get_shader_parameter("unlit") == true
	var clear := SkinClear.value(material)  # D20a: la transparencia sigue en el estilo nuevo
	for name: String in KEEP_ON_SWITCH:
		var value: Variant = material.get_shader_parameter(name)
		if value != null:
			kept[name] = value
	material.shader = piece_shader(soft) if piece else body_shader(soft)
	var defaults: Dictionary = (SOFT_DEFAULTS if soft else DEFAULTS).merged(style.get("material", {}), true)
	for name: String in defaults:
		material.set_shader_parameter(name, defaults[name])
	for name: String in kept:
		_set_both(mesh, name, kept[name])
	if material.has_meta("tatuajes_textura"):  # PO.3a: el clásico no tiene la capa; al volver al anime, otra vez
		_set_both(mesh, "tattoo_layer", material.get_meta("tatuajes_textura"))
	if material.has_meta("dibujo_relieve_textura"):  # D19b: igual, la altura del dibujo (el clásico no la tiene)
		_set_both(mesh, "pattern_relief", material.get_meta("dibujo_relieve_textura"))
		_set_both(mesh, "pattern_bump", material.get_meta("dibujo_piel")["relieve"])
	if material.has_meta("brillo_textura"):  # D20c: igual, el brillo (el clásico no lo tiene)
		_put_glow(mesh)
	var finish: Dictionary = style.get("acabado", default_finish(soft))
	for name: String in finish:
		set_finish(mesh, name, finish[name])
	var outline := material.get_meta("outline") as ShaderMaterial
	for name: String in OUTLINE_SKIN:
		outline.set_shader_parameter(name, OUTLINE_DEFAULTS[name])
	_use_line_zones(mesh, soft, piece, style)  # M9
	material.set_meta("estilo", id)
	material.set_meta("normales", style.get("normales", {}))  # D17b: las que pide el estilo ({}: las de siempre)
	if soft and not piece:
		var skin: Dictionary = SKIN_START.merged(style.get("piel", {}), true)  # D17a: la piel de partida del estilo
		for name: String in skin:
			set_skin(mesh, name, skin[name])
	set_unlit(mesh, unlit)
	if clear > 0.0:
		SkinClear.put(material, clear)
	if piece:
		PieceShader.sync_glass(mesh)  # MZ.2: la pasada transparente, al estilo nuevo
		PieceShader.sync_fur(mesh)  # MZ.7: y las capas de pelaje


## M9: las zonas del estilo (sin estilo, las de serie) en la malla; base: «piezas» en una pieza, «cuerpo» si no.
static func _use_line_zones(mesh: MeshInstance3D, soft: bool, piece: bool, style: Dictionary) -> void:
	mesh.material_override.set_meta("zonas_contorno", style.get("zonas_contorno", line_zones(
		SOFT_LINE_ZONES if soft else CLASSIC_LINE_ZONES, style.get("outline_color", OUTLINE_DEFAULTS["outline_color"]))))
	set_line_zone(mesh, "piezas" if piece else "cuerpo")


## M9: las 5 zonas completas desde unas parciales ({zona: {grosor?, max_mm?, color?}}): lo que falta, 1, 0 y color.
static func line_zones(partial: Dictionary, color: Color) -> Dictionary:
	var zones := {}
	for name: String in LINE_ZONES:
		zones[name] = {"grosor": 1.0, "max_mm": 0.0, "color": color}.merged(partial.get(name, {}), true)
	return zones


## M9: la línea de la malla con las zonas de su estilo; base: «cuerpo», «pelo» o «piezas». Cara y manos, siempre las
## suyas (en una pieza no hay cara ni manos: no tiene esos mapas). Sin nuestro material, nada.
## M70b: colors, los elegidos del personaje (los del cuerpo, para sus piezas y su pelo); sin él, los de esta malla.
static func set_line_zone(mesh: MeshInstance3D, base: String, colors: Variant = null) -> void:
	var material := mesh.material_override as ShaderMaterial
	if material == null or not material.has_meta("outline") or not material.has_meta("zonas_contorno"):
		return
	var chosen: Dictionary = line_colors_of(mesh) if colors == null else colors
	var outline := material.get_meta("outline") as ShaderMaterial
	var zones: Dictionary = material.get_meta("zonas_contorno")
	for name: String in [base, "cara", "manos"]:
		var prefix: String = LINE_ZONES[name]
		outline.set_shader_parameter(prefix + "_scale", zones[name]["grosor"])
		outline.set_shader_parameter(prefix + "_max_mm", zones[name]["max_mm"])
		outline.set_shader_parameter("outline_color" if prefix == "base" else prefix + "_color", chosen.get(name, zones[name]["color"]))  # M70


## M70: colores de contorno elegidos por zona (cuerpo, cara, manos, pelo, piezas) sobre los del estilo. M70b: son de
## cada personaje, en una meta del material de su cuerpo (viaja con las copias del material); preset.gd los guarda en
## «contorno» y los pone al abrir. Tras cambiarlos, BodyView.sync_line_colors.
const LINE_COLORS_META := "colores_contorno"


## M70b: guarda una copia de los colores elegidos en el material de la malla (sin nuestro material, nada).
static func set_line_colors(mesh: MeshInstance3D, colors: Dictionary) -> void:
	var material := mesh.material_override as ShaderMaterial
	if material != null:
		material.set_meta(LINE_COLORS_META, colors.duplicate())


## M70b: los colores elegidos de la malla ({} si no hay; una copia).
static func line_colors_of(mesh: MeshInstance3D) -> Dictionary:
	var material := mesh.material_override as ShaderMaterial
	return (material.get_meta(LINE_COLORS_META, {}) as Dictionary).duplicate() if material != null else {}


## El color de contorno de una zona de la malla: el elegido o, si no, el del estilo.
static func line_color(mesh: MeshInstance3D, zone: String) -> Color:
	var material := mesh.material_override as ShaderMaterial
	var line_colors := line_colors_of(mesh)
	if line_colors.has(zone) or material == null or not material.has_meta("zonas_contorno"):
		return line_colors.get(zone, OUTLINE_DEFAULTS["outline_color"])
	return material.get_meta("zonas_contorno")[zone]["color"]


## Solo los que difieren del color del estilo de la malla (lo que se guarda).
static func get_line_colors(mesh: MeshInstance3D) -> Dictionary:
	var material := mesh.material_override as ShaderMaterial
	var zones: Dictionary = material.get_meta("zonas_contorno") if material != null and material.has_meta("zonas_contorno") else {}
	var out := {}
	var line_colors := line_colors_of(mesh)
	for name: String in line_colors:
		if not zones.has(name) or not line_colors[name].is_equal_approx(zones[name]["color"]):
			out[name] = line_colors[name]
	return out


## M8: el nombre del estilo de la malla (el de set_style; sin él, "anime" o "clasico" según el shader).
static func style_id(mesh: MeshInstance3D) -> String:
	var material := mesh.material_override as ShaderMaterial
	if material != null and material.has_meta("estilo"):
		return material.get_meta("estilo")
	return "anime" if is_soft(mesh) else "clasico"


## SH.7a: true si la malla lleva el estilo anime (toon_soft, del cuerpo o de pieza).
static func is_soft(mesh: MeshInstance3D) -> bool:
	var material := mesh.material_override as ShaderMaterial
	return material != null and material.shader != null and (SkinClear.base_of(material.shader) == SOFT_SHADER
		or material.shader == _soft_piece_shader)  # D20a: también su copia transparente


## SH.13: 1 si las luces se suman en la malla (estilo semirrealista, uniform real_light); 0 en los demás.
static func real_light(mesh: MeshInstance3D) -> float:
	var value: Variant = (mesh.material_override as ShaderMaterial).get_shader_parameter("real_light") if is_soft(mesh) else null
	return value if value != null else 0.0


## SH.7a: un valor de la piel anime (clave de SKIN), recortado a su rango; freckles, a entero. Rechaza la clave
## desconocida, NaN e infinito (devuelve false y no cambia nada).
static func set_skin(mesh: MeshInstance3D, name: String, value: float) -> bool:
	if not SKIN.has(name) or not is_finite(value):
		return false
	var clamped := clampf(value, SKIN[name][0], SKIN[name][1])
	var material := mesh.material_override as ShaderMaterial
	if name in OUTLINE_SKIN:
		material = material.get_meta("outline")
	material.set_shader_parameter(name, roundf(clamped) if name == "freckles" else clamped)
	if name == "skin_material":  # M26: los valores del material en sus uniforms
		material.remove_meta(OWN_SKIN_META)  # M75: un número quita el propio
		_put_skin_values(material, skin_material_values(roundi(clamped)))
	if name in ["paint_design", "paint_variant"]:  # M24a: los trazos del diseño (el entero más cercano, como el shader)
		material.set_shader_parameter("paint_strokes", FacePaint.strokes(FacePaint.whole(_number(material, "paint_design")),
			FacePaint.whole(_number(material, "paint_variant"))))
	if name in MAKEUP_STROKE_KEYS:  # M24b: los trazos de las formas (también con la cantidad: así nunca faltan)
		material.set_shader_parameter("makeup_strokes", FaceMakeup.strokes(FaceMakeup.whole(_number(material, "blush_shape")),
			FaceMakeup.whole(_number(material, "contour_shape")), FaceMakeup.whole(_number(material, "glow_shape"))))
	return true


## M26: MaterialLibrary.to_shader del material de piel n (1 a SKIN_MATERIALS: los de serie, en su orden); 0, {}.
static func skin_material_values(index: int) -> Dictionary:
	var ids := skin_material_ids()
	if index < 1 or index > ids.size():
		return {}
	return MaterialLibrary.to_shader(_skin_library.values(ids[index - 1]))


## M26: los id de los materiales de serie, en su orden (los de la barra «Material»).
static func skin_material_ids() -> Array[String]:
	var ids: Array[String] = []
	for id: String in _library().ids():
		if not _skin_library.is_own(id):  # solo los de serie
			ids.append(id)
	return ids


## M26: el nombre de cada material de piel (0: «Piel normal»).
static func skin_material_names() -> Array:
	var names: Array = ["Piel normal"]
	for id: String in skin_material_ids():
		names.append(_skin_library.material_name(id))
	return names


## M26: la biblioteca de la piel (si nadie dio una con use_skin_library, una leída aquí una vez).
static func _library() -> MaterialLibrary:
	if _skin_library == null:
		_skin_library = MaterialLibrary.new()
		_skin_library.load_all()
	return _skin_library


## M75: la piel usa esta biblioteca (la del editor de materiales): así ve los propios en cuanto se crean.
static func use_skin_library(library: MaterialLibrary) -> void:
	_skin_library = library


## M75: los uniforms skin_mat_* desde MaterialLibrary.to_shader ({}: todos a 0).
static func _put_skin_values(material: ShaderMaterial, shader_values: Dictionary) -> void:
	for key: String in SKIN_MATERIAL_KEYS:
		material.set_shader_parameter(key, shader_values.get(SKIN_MATERIAL_KEYS[key], 0.0))


## M75: pone en la piel el material propio id ("" o uno que no está: piel normal y false). Solo en estilo anime.
static func set_own_skin_material(mesh: MeshInstance3D, id: String) -> bool:
	if not is_soft(mesh):
		return false
	set_skin(mesh, "skin_material", 0.0)
	if id == "" or not _library().is_own(id):
		return false
	var material := mesh.material_override as ShaderMaterial
	material.set_meta(OWN_SKIN_META, id)
	_put_skin_values(material, MaterialLibrary.to_shader(_library().values(id)))
	return true


## M75: el id del material propio de la piel ("" si no lleva ninguno o no es estilo anime).
static func own_skin_material(mesh: MeshInstance3D) -> String:
	if not is_soft(mesh):
		return ""
	return (mesh.material_override as ShaderMaterial).get_meta(OWN_SKIN_META, "")


## M75: vuelve a poner el propio de la piel (sus valores de ahora, tras guardarlo); si ya no está, piel normal.
static func refresh_own_skin(mesh: MeshInstance3D) -> void:
	var id := own_skin_material(mesh)
	if id != "":
		set_own_skin_material(mesh, id)


## M75: MaterialLibrary.to_shader del material de la piel (propio o de serie; {} con piel normal). Lo usa el .glb.
static func skin_values(mesh: MeshInstance3D) -> Dictionary:
	var id := own_skin_material(mesh)
	if id != "" and _library().is_own(id):
		return MaterialLibrary.to_shader(_library().values(id))
	return skin_material_values(roundi(get_skin(mesh)["skin_material"]))


## M75: los id de la barra «Material» entera: los de serie y, después, los propios (en el orden de la biblioteca).
static func skin_choices() -> Array[String]:
	var ids := skin_material_ids()
	for id: String in _library().ids():
		if _library().is_own(id):
			ids.append(id)
	return ids


## M75: los nombres de la barra entera (0: «Piel normal»).
static func skin_choice_names() -> Array:
	var names: Array = ["Piel normal"]
	for id: String in skin_choices():
		names.append(_library().material_name(id))
	return names


## M75: elige en la barra entera: 0 piel normal; 1 a SKIN_MATERIALS, los de serie; luego, los propios.
## D20a: un material transparente pone su transparencia en la piel; al dejarlo por uno opaco, la piel vuelve a 0.
static func set_skin_choice(mesh: MeshInstance3D, index: int) -> void:
	var ids := skin_choices()
	var was_clear: bool = skin_values(mesh).get("zone_alpha", 0.0) > 0.0
	if index > SKIN_MATERIALS and index <= ids.size():
		set_own_skin_material(mesh, ids[index - 1])
	else:
		set_skin(mesh, "skin_material", index)
	var alpha: float = skin_values(mesh).get("zone_alpha", 0.0)
	if alpha > 0.0 or was_clear:
		set_skin_clear(mesh, alpha)


## D20a: la transparencia de la piel (0 opaca, por defecto; hasta SkinClear.MAX), en los dos estilos. false si la malla
## no es un cuerpo (una pieza) o el valor no es un número.
static func set_skin_clear(mesh: MeshInstance3D, value: float) -> bool:
	return SkinClear.put(mesh.material_override as ShaderMaterial, value)


## D20a: la transparencia de la piel (0 si es opaca).
static func skin_clear(mesh: MeshInstance3D) -> float:
	return SkinClear.value(mesh.material_override as ShaderMaterial)


## M75: la posición en la barra entera del material de la piel.
static func skin_choice(mesh: MeshInstance3D) -> int:
	var id := own_skin_material(mesh)
	if id != "":
		return skin_choices().find(id) + 1
	return roundi(get_skin(mesh)["skin_material"])


## M24a: un número del material (0 si no lo tiene).
static func _number(material: ShaderMaterial, name: String) -> float:
	var value: Variant = material.get_shader_parameter(name)
	return value if value != null else 0.0


## SH.7a: {clave de SKIN: valor} de la malla; si no está en estilo anime, SKIN_START.
static func get_skin(mesh: MeshInstance3D) -> Dictionary:
	var skin := SKIN_START.duplicate()
	if is_soft(mesh):
		var material := mesh.material_override as ShaderMaterial
		for name: String in SKIN:
			var source: ShaderMaterial = material.get_meta("outline") if name in OUTLINE_SKIN else material
			var value: Variant = source.get_shader_parameter(name)
			skin[name] = value if value != null else SKIN_START[name]
	return skin


## Paso SH.8: el mapa de zonas de la piel (SpeciesData.skin_zones). Solo lo usa toon_soft; con null no hay zonas.
static func set_skin_zones(mesh: MeshInstance3D, zones: Texture2D) -> void:
	_set_both(mesh, "skin_zones", zones)


## Paso PO.2: los mapas de regiones (pecas por zona) y de maquillaje de ojos (SpeciesData). Con null, ni zonas ni maquillaje.
## SL.3: y el de grosor (translucidez; null: ninguna). Los brillos de cara van en la A del de maquillaje.
## M69b: y el de relieve (null: sin relieve, como antes). D23b: y el de la sombra de cara (null: la cara como antes).
static func set_skin_maps(mesh: MeshInstance3D, regions: Texture2D, makeup: Texture2D, thickness: Texture2D = null,
		relief: Texture2D = null, face_shadow: Texture2D = null) -> void:
	_set_both(mesh, "skin_regions", regions)
	_set_both(mesh, "skin_makeup", makeup)
	_set_both(mesh, "skin_thickness", thickness)
	_set_both(mesh, "skin_relief", relief)
	_set_both(mesh, "face_shadow_map", face_shadow)
	_set_both(mesh, "paint_frame", FacePaint.frame_of(makeup))  # M24a: el marco de la cara para la pintura facial


## M69b: Músculo y Grasa del cuerpo (0–1; 0,5 el neutro) para el relieve: más músculo, más se marca; más grasa, menos.
static func set_build(mesh: MeshInstance3D, muscle: float, weight: float) -> void:
	_set_both(mesh, "body_muscle", muscle)
	_set_both(mesh, "body_weight", weight)


## PO.3a: los tatuajes del cuerpo (lista de TattooLibrary; se limpia). Pinta la capa (TattooPaint) y la pone en
## tattoo_layer; sin tatuajes, ninguna (la imagen de antes). Devuelve los avisos (diseño o zona desconocidos).
## D19a: si hay dibujo de la piel, la capa lleva el dibujo debajo de los tatuajes.
static func set_tattoos(mesh: MeshInstance3D, list: Array) -> Array:
	var material := mesh.material_override as ShaderMaterial
	if material == null:
		return []
	material.set_meta("tatuajes", TattooLibrary.clean(list))
	return _paint_layer(mesh)


## D19a: el dibujo de la piel (SkinPattern.clean; {} = ninguno). Repinta la capa (con repaint = false, no: quien llame
## pondrá después los tatuajes). Devuelve los avisos.
static func set_pattern(mesh: MeshInstance3D, pattern: Dictionary, repaint := true) -> Array:
	var material := mesh.material_override as ShaderMaterial
	if material == null:
		return []
	material.set_meta("dibujo_piel", SkinPattern.clean(pattern))
	return _paint_layer(mesh) if repaint else []


## D19a: el dibujo de la piel ({} si no tiene).
static func get_pattern(mesh: MeshInstance3D) -> Dictionary:
	var material := mesh.material_override as ShaderMaterial
	return material.get_meta("dibujo_piel", {}).duplicate(true) if material != null else {}


## PO.3a y D19a: la capa de tattoo_layer: el dibujo y encima los tatuajes. Sin ninguno, ninguna (la imagen de antes).
static func _paint_layer(mesh: MeshInstance3D) -> Array:
	var material := mesh.material_override as ShaderMaterial
	var tattoos: Array = material.get_meta("tatuajes", [])
	var pattern: Dictionary = material.get_meta("dibujo_piel", {})
	_set_pattern_relief(mesh, pattern)  # D19b
	if tattoos.is_empty() and pattern.is_empty():
		material.remove_meta("tatuajes_capa")
		material.remove_meta("tatuajes_textura")
		_set_both(mesh, "tattoo_layer", null)
		return []
	var image: Image = null
	if not pattern.is_empty():
		image = SkinPattern.layer(mesh, pattern, skin_tone(mesh), material.get_shader_parameter("skin_regions"))
	if not tattoos.is_empty():
		var inked := TattooPaint.layer(mesh, tattoos, {}, skin_tone(mesh))
		image = inked if image == null else SkinPattern.under(image, inked)
	var mipmapped := image.duplicate()
	mipmapped.generate_mipmaps()
	material.set_meta("tatuajes_capa", image)
	material.set_meta("tatuajes_textura", ImageTexture.create_from_image(mipmapped))
	_set_both(mesh, "tattoo_layer", material.get_meta("tatuajes_textura"))
	return image.get_meta("avisos", [])


## D20c: el brillo de la piel (SkinGlow.clean; {} = ninguno). Pinta su capa en skin_glow_layer. Devuelve los avisos.
static func set_glow(mesh: MeshInstance3D, glow: Dictionary) -> Array:
	var material := mesh.material_override as ShaderMaterial
	if material == null:
		return []
	glow = SkinGlow.clean(glow)
	material.set_meta("brillo_piel", glow)
	material.remove_meta("brillo_capa")
	material.remove_meta("brillo_textura")
	var warnings := []
	if not glow.is_empty():
		var cover := SkinGlow.layer(mesh, glow, material.get_shader_parameter("skin_regions"))
		warnings = cover.get_meta("avisos", [])
		if warnings.is_empty():
			var mipmapped := cover.duplicate()
			mipmapped.generate_mipmaps()
			material.set_meta("brillo_capa", cover)
			material.set_meta("brillo_textura", ImageTexture.create_from_image(mipmapped))
	_put_glow(mesh)
	return warnings


## D20c: el brillo de la piel ({} si no tiene).
static func get_glow(mesh: MeshInstance3D) -> Dictionary:
	var material := mesh.material_override as ShaderMaterial
	return material.get_meta("brillo_piel", {}).duplicate(true) if material != null else {}


## D20c: la capa, el color y la fuerza del brillo en el shader; sin capa, los de serie (no brilla).
static func _put_glow(mesh: MeshInstance3D) -> void:
	var material := mesh.material_override as ShaderMaterial
	if not material.has_meta("brillo_textura"):
		for name: String in ["skin_glow_layer", "skin_glow_color", "skin_glow_strength"]:
			_set_both(mesh, name, null)
		return
	var glow: Dictionary = material.get_meta("brillo_piel")
	_set_both(mesh, "skin_glow_layer", material.get_meta("brillo_textura"))
	_set_both(mesh, "skin_glow_color", Color(glow["color"][0], glow["color"][1], glow["color"][2]))
	_set_both(mesh, "skin_glow_strength", glow["brillo"])


## D20c: la textura de emisión del .glb (SkinGlow.emission: color × cobertura); null sin brillo, con brillo 0 o en un
## estilo que no lo dibuja (el clásico).
static func glow_emission(mesh: MeshInstance3D) -> Image:
	var material := mesh.material_override as ShaderMaterial
	if material == null or not material.has_meta("brillo_capa") or not is_soft(mesh):
		return null
	var glow: Dictionary = material.get_meta("brillo_piel")
	return SkinGlow.emission(material.get_meta("brillo_capa"), glow) if glow["brillo"] > 0.0 else null


## D19b: la altura del dibujo en pattern_relief y su «Relieve» en pattern_bump (toon_soft la suma al relieve si el
## estilo tiene relief_bump). Sin dibujo o con «Relieve» 0, ninguna (el material de antes).
static func _set_pattern_relief(mesh: MeshInstance3D, pattern: Dictionary) -> void:
	var material := mesh.material_override as ShaderMaterial
	var high: Image = null
	if not pattern.is_empty() and pattern.get("relieve", 0.0) > 0.0:
		high = SkinPattern.relief(mesh, pattern, material.get_shader_parameter("skin_regions"))
	if high == null:
		material.remove_meta("dibujo_relieve")
		material.remove_meta("dibujo_relieve_textura")
		_set_both(mesh, "pattern_relief", null)
		_set_both(mesh, "pattern_bump", null)
		return
	var mipmapped := high.duplicate()
	mipmapped.generate_mipmaps()
	material.set_meta("dibujo_relieve", high)
	material.set_meta("dibujo_relieve_textura", ImageTexture.create_from_image(mipmapped))
	_set_both(mesh, "pattern_relief", material.get_meta("dibujo_relieve_textura"))
	_set_both(mesh, "pattern_bump", pattern["relieve"])


## D19b: los surcos del dibujo (SkinPattern.grooves) para pintarlos en el .glb, solo si se ven: estilo con relief_bump
## y dibujo con «Relieve». Si no, null.
static func pattern_grooves(mesh: MeshInstance3D) -> Image:
	var material := mesh.material_override as ShaderMaterial
	if material == null or not material.has_meta("dibujo_relieve") or not is_soft(mesh):
		return null
	var bump: Variant = material.get_shader_parameter("relief_bump")
	if bump == null or bump <= 0.0:
		return null
	return SkinPattern.grooves(mesh, material.get_meta("dibujo_piel"), material.get_shader_parameter("skin_regions"))


## M23: el tono de la piel que ve el shader (skin_color × el promedio de la textura base, si hay); de él sacan su color
## las marcas con "tono" (TattooLibrary.tone_color).
static func skin_tone(mesh: MeshInstance3D) -> Color:
	var color := get_color(mesh, "skin_color")
	var texture := get_base_texture(mesh)
	if texture != null and texture.get_image() != null:
		var small := texture.get_image().duplicate()
		if small.is_compressed():
			small.decompress()
		small.resize(1, 1, Image.INTERPOLATE_BILINEAR)
		var mean: Color = small.get_pixel(0, 0)
		color = Color(color.r * mean.r, color.g * mean.g, color.b * mean.b)
	return color


## PO.3a: la lista de tatuajes del cuerpo ([] si no tiene).
static func get_tattoos(mesh: MeshInstance3D) -> Array:
	var material := mesh.material_override as ShaderMaterial
	return material.get_meta("tatuajes", []).duplicate(true) if material != null else []


## PO.3a: la capa pintada (Image RGBA8, sin mipmaps) o null si no hay tatuajes (D19a: ni dibujo de la piel).
static func tattoo_image(mesh: MeshInstance3D) -> Image:
	var material := mesh.material_override as ShaderMaterial
	return material.get_meta("tatuajes_capa") if material != null and material.has_meta("tatuajes_capa") else null


## Paso 12.1b: máscara de piel oculta (PNG RGBA sobre las UV del cuerpo; A > 0,5 = no se dibuja, tampoco el contorno).
## null: nada oculto. El .tres de standalone() va sin ella (ocultar en el .glb y en el juego es el 12.5).
static func set_hide_mask(mesh: MeshInstance3D, mask: Texture2D) -> void:
	_set_both(mesh, "hide_mask", mask)


static func get_hide_mask(mesh: MeshInstance3D) -> Texture2D:
	var material := mesh.material_override as ShaderMaterial
	return material.get_shader_parameter("hide_mask") if material != null else null


## Paso 13.3h: textura de color de una pieza; multiplica al color, que la tiñe (blanco: la original), como en glTF. Se ve
## opaca. null: ninguna, queda el color (base_tex es blanco por defecto en los shaders).
static func set_base_texture(mesh: MeshInstance3D, texture: Texture2D) -> void:
	_set_both(mesh, "base_tex", texture)


## null sin ShaderMaterial o sin textura.
static func get_base_texture(mesh: MeshInstance3D) -> Texture2D:
	var material := mesh.material_override as ShaderMaterial
	return material.get_shader_parameter("base_tex") if material != null else null


static func set_garment_visible(mesh: MeshInstance3D, visible: bool) -> void:
	_set_both(mesh, "show_garment", visible)


static func is_garment_visible(mesh: MeshInstance3D) -> bool:
	return _parameter(mesh, "show_garment")


## name: "skin_color", "garment_color" o una clave de EXTRA_COLORS (AC.6c.4a).
static func get_color(mesh: MeshInstance3D, name: String) -> Color:
	return _parameter(mesh, name)


## name: "skin_color", "garment_color" o una clave de EXTRA_COLORS (AC.6c.4a).
## MZ.2: en una pieza, skin_color y garment_color cambian también la zona 0 (set_piece_color, como antes).
static func set_color(mesh: MeshInstance3D, name: String, color: Color) -> void:
	_set_both(mesh, name, color)
	var material := mesh.material_override as ShaderMaterial
	if name == "skin_color" and material != null and (TattooLibrary.uses_tone(material.get_meta("tatuajes", []))
			or material.get_meta("dibujo_piel", {}).get("usar_tono", false)):  # M23: las marcas siguen al tono de la piel; D19a: y el dibujo
		_paint_layer(mesh)
	if name in ["skin_color", "garment_color"] and material != null and PieceShader.is_piece_shader(material.shader):
		var colors: PackedColorArray = PieceShader._colors(material)
		colors[0] = color
		_set_both(mesh, "zone_color", colors)


## Sin luces, sin rim y sin contorno: cada píxel con su color exacto. Al apagarlo vuelve el contorno con su grosor.
static func set_unlit(mesh: MeshInstance3D, unlit: bool) -> void:
	var material := mesh.material_override as ShaderMaterial
	material.set_shader_parameter("unlit", unlit)
	if PieceShader.is_piece_shader(material.shader):  # MZ.2 y MZ.7: material → capas → transparente → contorno
		for extra: ShaderMaterial in PieceShader.extra_passes(material):
			extra.set_shader_parameter("unlit", unlit)
		PieceShader.link(material)
		return
	SkinClear.link(material)  # D20a: sin unlit, material → contorno (→ prepasada si es transparente)


static func is_unlit(mesh: MeshInstance3D) -> bool:
	return _parameter(mesh, "unlit")


## Grosor del contorno en píxeles, recortado a [0, 10]; rechaza NaN e infinito (devuelve false y no cambia nada).
static func set_outline_width(mesh: MeshInstance3D, pixels: float) -> bool:
	if not is_finite(pixels):
		return false
	((mesh.material_override as ShaderMaterial).get_meta("outline") as ShaderMaterial).set_shader_parameter(
		"width_px", clampf(pixels, 0.0, MAX_OUTLINE_PX))
	return true


static func get_outline_width(mesh: MeshInstance3D) -> float:
	var material := mesh.material_override as ShaderMaterial
	var base := SkinClear.base_of(material.shader) if material != null else null  # D20a
	if material == null or (base != SHADER and base != SOFT_SHADER) or not material.has_meta("outline"):
		return OUTLINE_DEFAULTS["width_px"]
	return (material.get_meta("outline") as ShaderMaterial).get_shader_parameter("width_px")


## Un valor del acabado (clave de FINISH), recortado a su rango. Rechaza la clave desconocida, NaN e infinito
## (devuelve false y no cambia nada).
static func set_finish(mesh: MeshInstance3D, name: String, value: float) -> bool:
	if not FINISH.has(name) or not is_finite(value):
		return false
	if name == "width_px":
		return set_outline_width(mesh, value)
	_set_both(mesh, name, clampf(value, FINISH[name][0], FINISH[name][1]))  # MZ.2: también la pasada transparente
	return true


## Los valores del acabado de la malla: {clave de FINISH: valor}.
static func get_finish(mesh: MeshInstance3D) -> Dictionary:
	var finish := {}
	for name: String in FINISH:
		finish[name] = get_outline_width(mesh) if name == "width_px" else _parameter(mesh, name)
	return finish


## El acabado por defecto del estilo (el de los shaders; soft: el del estilo anime, con SOFT_OUTLINE_PX).
static func default_finish(soft := false) -> Dictionary:
	var finish := {}
	for name: String in FINISH:
		if name == "width_px":
			finish[name] = SOFT_OUTLINE_PX if soft else OUTLINE_DEFAULTS[name]
		else:
			finish[name] = SOFT_DEFAULTS[name] if soft else DEFAULTS[name]
	return finish


## Copia para un juego sin el addon (el exportador la guarda como .tres): los dos shaders van incrustados, sin ruta,
## con los valores de la malla y con luces (sin `unlit`). Si la malla no tiene este material, valen los valores por defecto.
## SH.5: si la malla está en estilo anime, la copia es de toon_soft, con su piel y el mapa de zonas (se guarda dentro).
## M4: y los mapas de regiones, maquillaje y grosor, solo si se usan; M69b: y el de relieve.
static func standalone(mesh: MeshInstance3D) -> ShaderMaterial:
	var soft := mesh.material_override != null and is_soft(mesh)
	var material := ShaderMaterial.new()
	material.shader = _embedded(SOFT_SHADER if soft else SHADER)
	for name: String in (SOFT_DEFAULTS if soft else DEFAULTS):
		material.set_shader_parameter(name, _parameter(mesh, name))
	if soft:
		material.set_shader_parameter("skin_zones", _small_zones((mesh.material_override as ShaderMaterial).get_shader_parameter("skin_zones")))
		_used_skin_maps(material, mesh.material_override as ShaderMaterial)  # M4
	material.set_shader_parameter("unlit", false)
	material.set_shader_parameter("hide_mask", null)  # 12.1b: sin máscara (12.5)
	var outline := ShaderMaterial.new()
	outline.shader = _embedded(OUTLINE_SHADER)
	outline.set_shader_parameter("outline_color", _outline_color(mesh))  # M8: el del estilo
	outline.set_shader_parameter("width_px", get_outline_width(mesh))
	for name: String in ["skin_color", "garment_color", "show_garment"]:
		outline.set_shader_parameter(name, material.get_shader_parameter(name))
	if soft:  # SH.4b: la línea teñida y la de la cara viajan en el .tres
		var source := (mesh.material_override as ShaderMaterial).get_meta("outline") as ShaderMaterial
		for name: String in OUTLINE_SKIN:
			outline.set_shader_parameter(name, source.get_shader_parameter(name))
		outline.set_shader_parameter("skin_zones", material.get_shader_parameter("skin_zones"))
	_copy_line_zones(mesh, outline)  # M9
	material.next_pass = outline
	material.set_meta("outline", outline)  # como apply(): set_unlit la necesita para devolver el contorno
	SkinClear.embed(material, skin_clear(mesh))  # D20a: con 0, nada
	return material


## M9: las zonas del contorno al .tres, con sus mapas solo si la zona no es neutra: cara, el de zonas (en anime ya va;
## en clásico, solo su A en LA8 de EXPORT_LINE_SIZE²); manos, regiones.png en R8 de EXPORT_LINE_SIZE², sin mezclar.
static func _copy_line_zones(mesh: MeshInstance3D, outline: ShaderMaterial) -> void:
	var material := mesh.material_override as ShaderMaterial
	if material == null or not material.has_meta("outline"):
		return
	var source := material.get_meta("outline") as ShaderMaterial
	for name: String in ["base_scale", "base_max_mm", "face_scale", "face_max_mm", "face_color", "hand_scale",
			"hand_max_mm", "hand_color"]:
		var value: Variant = source.get_shader_parameter(name)
		outline.set_shader_parameter(name, value if value != null else OUTLINE_DEFAULTS[name])
	for prefix: String in ["face", "hand"]:
		var neutral: bool = outline.get_shader_parameter(prefix + "_scale") == 1.0 \
			and outline.get_shader_parameter(prefix + "_max_mm") == 0.0 \
			and outline.get_shader_parameter(prefix + "_color") == outline.get_shader_parameter("outline_color")
		var map: Texture2D = source.get_shader_parameter("skin_zones" if prefix == "face" else "skin_regions")
		if neutral or map == null:
			continue
		if prefix == "face" and outline.get_shader_parameter("skin_zones") == null:
			outline.set_shader_parameter("skin_zones", line_map(map, false))
		elif prefix == "hand":
			outline.set_shader_parameter("skin_regions", line_map(map, true))


## M9: copia de EXPORT_LINE_SIZE² de un mapa para el contorno del .tres, sin mipmaps (lo lee en vertex() con LOD 0).
## regions: regiones.png, sin mezclar, en R8; si no, el de zonas en LA8 (la A, la cara). En caché; sin imagen, la misma.
static func line_map(texture: Texture2D, regions: bool) -> Texture2D:
	var key := "linea %d %s" % [texture.get_instance_id(), regions]
	if _small_cache.has(key):
		return _small_cache[key]
	var image: Image = texture.get_image()
	if image == null:
		return texture
	image = image.duplicate()
	image.clear_mipmaps()
	image.resize(EXPORT_LINE_SIZE, EXPORT_LINE_SIZE, Image.INTERPOLATE_NEAREST if regions else Image.INTERPOLATE_BILINEAR)
	image.convert(Image.FORMAT_R8 if regions else Image.FORMAT_LA8)
	_small_cache[key] = ImageTexture.create_from_image(image)
	return _small_cache[key]


## M8: el color de la línea de la malla (el del estilo); sin nuestro contorno, el de serie.
static func _outline_color(mesh: MeshInstance3D) -> Color:
	var material := mesh.material_override as ShaderMaterial
	var value: Variant = (material.get_meta("outline") as ShaderMaterial).get_shader_parameter("outline_color") \
		if material != null and material.has_meta("outline") else null
	return value if value != null else OUTLINE_DEFAULTS["outline_color"]


## SH.5: copia de EXPORT_ZONES_SIZE² del mapa de zonas, con mipmaps (en caché: reducirla cuesta ~100 ms).
## Sin imagen (sin renderizador), la misma textura.
static var _small_cache := {}  # "id formato" de la textura → la copia reducida (line_map: "linea …")


## M4 (PO.5): regiones, maquillaje y grosor, solo si se usan. Sin uso, el .tres sale igual que antes. regiones.png va
## sin filtro: se reduce sin mezclar (si no, inventa regiones). Regiones y grosor solo leen el rojo: van en R8 (¼ del peso).
## M69b: el relieve (R, G y B, M69e: en RGB8), si se usa; entonces las regiones van en RGB8 (G y B son sus zonas).
## D23b: el de la sombra de cara (R y G, en RG8: su A vale 1), si face_sdf > 0.
static func _used_skin_maps(copy: ShaderMaterial, source: ShaderMaterial) -> void:
	var relief: bool = copy.get_shader_parameter("muscle_definition") + copy.get_shader_parameter("fold_amount") > 0.0
	var used := {"skin_regions": relief or FRECKLE_REGIONS.any(func(n: String) -> bool: return copy.get_shader_parameter(n) != 1.0)
			or (copy.get_shader_parameter("wet_amount") > 0.0 and copy.get_shader_parameter("wet_mode") < 0.5),  # M25: sudor
		"skin_makeup": copy.get_shader_parameter("shadow_amount") + copy.get_shader_parameter("shadow_under")
			+ copy.get_shader_parameter("shadow_wing") + copy.get_shader_parameter("face_shine") > 0.0,
		"skin_thickness": copy.get_shader_parameter("translucency") > 0.0, "skin_relief": relief,
		"face_shadow_map": copy.get_shader_parameter("face_sdf") > 0.0}
	var formats := {"skin_regions": Image.FORMAT_RGB8 if relief else Image.FORMAT_R8, "skin_makeup": -1,
		"skin_thickness": Image.FORMAT_R8, "skin_relief": Image.FORMAT_RGB8, "face_shadow_map": Image.FORMAT_RG8}
	for name: String in used:
		if used[name]:
			copy.set_shader_parameter(name, _small_zones(source.get_shader_parameter(name), name == "skin_regions", formats[name]))
	if source.has_meta("tatuajes_capa"):  # PO.3a: solo si hay tatuajes, reducida
		var small: Image = (source.get_meta("tatuajes_capa") as Image).duplicate()
		small.resize(EXPORT_TATTOO_SIZE, EXPORT_TATTOO_SIZE, Image.INTERPOLATE_LANCZOS)
		small.generate_mipmaps()
		copy.set_shader_parameter("tattoo_layer", ImageTexture.create_from_image(small))
	if source.has_meta("brillo_capa"):  # D20c: solo si hay brillo, reducida
		var cover: Image = (source.get_meta("brillo_capa") as Image).duplicate()
		cover.resize(EXPORT_TATTOO_SIZE, EXPORT_TATTOO_SIZE, Image.INTERPOLATE_LANCZOS)
		cover.generate_mipmaps()
		copy.set_shader_parameter("skin_glow_layer", ImageTexture.create_from_image(cover))
	if source.has_meta("dibujo_relieve") and copy.get_shader_parameter("relief_bump") > 0.0:  # D19b: solo si se ve, reducida
		var high: Image = (source.get_meta("dibujo_relieve") as Image).duplicate()
		high.resize(EXPORT_TATTOO_SIZE, EXPORT_TATTOO_SIZE, Image.INTERPOLATE_LANCZOS)
		high.generate_mipmaps()
		copy.set_shader_parameter("pattern_relief", ImageTexture.create_from_image(high))
		copy.set_shader_parameter("pattern_bump", source.get_shader_parameter("pattern_bump"))


## format: el de la copia (-1: el del mapa). M69b: en la caché, uno por mapa y formato.
static func _small_zones(zones: Texture2D, nearest := false, format := -1) -> Texture2D:
	var key := "%d %d" % [zones.get_instance_id(), format] if zones != null else ""
	if zones != null and _small_cache.has(key):
		return _small_cache[key]
	var image: Image = zones.get_image() if zones != null else null
	if image == null:
		return zones
	image = image.duplicate()
	image.clear_mipmaps()
	image.resize(EXPORT_ZONES_SIZE, EXPORT_ZONES_SIZE, Image.INTERPOLATE_NEAREST if nearest else Image.INTERPOLATE_LANCZOS)
	if format >= 0:
		image.convert(format)
	if not nearest:  # M4: regiones.png se lee sin filtro (filter_nearest): sin mipmaps
		image.generate_mipmaps()
	var small := ImageTexture.create_from_image(image)
	_small_cache[key] = small
	return small


static func _embedded(shader: Shader) -> Shader:
	var copy := Shader.new()
	copy.code = shader.code
	return copy


static func _parameter(mesh: MeshInstance3D, name: String) -> Variant:
	var material := mesh.material_override as ShaderMaterial
	var base := SkinClear.base_of(material.shader) if material != null else null  # D20a: la copia transparente vale
	var ours := material != null and (base == SHADER or base == _piece_shader
		or base == SOFT_SHADER or base == _soft_piece_shader)  # paso AB.6: piezas
	var value: Variant = material.get_shader_parameter(name) if ours else null
	if value != null:
		return value
	if EXTRA_COLORS.has(name):  # AC.6c.4a
		return EXTRA_COLORS[name]
	return SOFT_DEFAULTS[name] if (ours and is_soft(mesh) and SOFT_DEFAULTS.has(name)) or not DEFAULTS.has(name) else DEFAULTS[name]


## MZ.1–MZ.2: ahora el de PieceShader (con zonas, depth_pull incluido), opaco.
static func piece_shader(soft := soft_enabled) -> Shader:
	if soft:
		_soft_piece_shader = PieceShader.get_shader(true)
		return _soft_piece_shader
	_piece_shader = PieceShader.get_shader(false)
	return _piece_shader


## SOFT_SHADER si soft; si no, SHADER.
static func body_shader(soft := soft_enabled) -> Shader:
	return SOFT_SHADER if soft else SHADER
