class_name SkinPaint
extends RefCounted
## Paso SH.8c: pinta la piel del .glb con el rubor, los labios y las pecas de toon_soft (SH.8 y SH.8b), para que se vean
## en un juego sin nuestro shader. Mismas fórmulas y constantes que toon_soft.gdshader (probar_pintar_piel.gd lo vigila).
##
## Uso (en cualquier hilo; solo Image y números):
##   var image := SkinPaint.skin_image(2048, skin_color, zones_image, {"blush_amount": 0.35, "lips_amount": 0.45, "freckles": 3})
## zones_image: piel.png (RGBA8; R rubor, G cercanía para las pecas, B labios). Devuelve RGB8 en sRGB, del tamaño pedido,
## con todo color piel; GarmentTexture pone la prenda encima.
## M4 (PO.5, ruta/pasos/M4_hornear_piel.md): con regions (regiones.png) las pecas por zona (freckle_face…) y con makeup
## (maquillaje.png) la sombra de ojos (shadow_amount, shadow_under, shadow_wing, shadow_soft, shadow_color):
##   SkinPaint.skin_image(2048, skin_color, zones_image, params, regions_image, makeup_image)
## Los brillos y la translucidez son luz, no color: no se pintan (viajan en el .tres).
## M24a: y la pintura facial (FacePaint.paint; claves paint_*, paint_color y paint_frame), después de la sombra de ojos.
## M24b: base, contorno e iluminador (antes del rubor) y las formas de rubor y labios (FaceMakeup), en _paint_blush.
## PO.3a: y los tatuajes (params["tattoo_layer"]: la capa de TattooPaint), al final, como toon_soft.
## M69d: con relief (relieve.png) y muscle_definition o fold_amount > 0, el relieve (relief_depth de toon_soft) con la
## luz de frente: oscurece relief_tint + la mitad de relief_shift hacia la sombra de esta piel, antes del rubor. Sin
## mapa o con las generales a 0, la imagen de siempre. La prenda la tapa después GarmentTexture.
## M69e: y la oscuridad natural (B de relieve.png, la raja de las nalgas): + relief_dark × B × «Surcos» × su zona, fija.
## D19b: con params["pattern_grooves"] (SkinPattern.grooves; solo en los estilos con relieve) y pattern_bump > 0, los
## surcos del dibujo de la piel con la luz de frente: al final (el relieve tuerce la luz de todo, también del dibujo y
## de los tatuajes), oscurece × (1 − (relief_tint + la mitad de relief_shift) × pattern_bump × surco), como M69d.

const FacePaint := preload("face_paint.gd")  # M24a
const FaceMakeup := preload("face_makeup.gd")  # M24b
const CONTOUR := [0.05, 10.0, 1.15, 0.78]  # M24b: tint_of del contorno, = toon_soft
const GLOW := [0.11, 8.0, 0.6, 1.0]  # M24b: el del iluminador, antes de ir 0,45 hacia el blanco
const GLOW_COLOR := Color(1.0, 0.88, 0.74)  # M24b: = BodyMaterial.EXTRA_COLORS["glow_color"] (sRGB)
const TattooPaint := preload("tattoo_paint.gd")  # PO.3a
const FRECKLE_CELLS := 240.0  # = toon_soft
const FRECKLE_FIRST := 0.035
const FRECKLE_OPACITY := 0.6
const BLUSH := [0.97, 12.0, 1.45, 0.96]  # tint_of(color, hue, turn_degrees, saturation, value), = toon_soft
const LIPS := [0.98, 14.0, 1.6, 0.85]
const FRECKLE := [0.07, 10.0, 1.35, 0.72]
const PICKED := {"blush_color": Color(0.95, 0.45, 0.50), "lips_color": Color(0.80, 0.30, 0.35),
	"freckle_color": Color(0.45, 0.28, 0.18), "glow_color": GLOW_COLOR}  # PO.1; M24b: = BodyMaterial.EXTRA_COLORS (sRGB)
const MIN_AMOUNT := 0.002  # por debajo, el píxel se deja como está
const REGIONS := ["freckle_face", "freckle_cheeks", "freckle_neck", "freckle_shoulders", "freckle_chest", "freckle_back",
	"freckle_arms", "freckle_hands", "freckle_legs"]  # M4: = BodyMaterial.FRECKLE_REGIONS (ids 1 a 9 de regiones.png)
const SHADOW_COLOR := Color(0.55, 0.32, 0.42)  # M4: = BodyMaterial.EXTRA_COLORS["shadow_color"] (sRGB)
const RELIEF_ZONES := ["def_chest", "def_abs", "def_back", "def_shoulders", "def_arms", "def_glutes", "def_thighs",
	"def_calves", "fold_breast", "fold_buttocks", "fold_armpit", "fold_groin", "fold_navel", "fold_collar"]  # M69d: = BodyMaterial.RELIEF_ZONES
const RELIEF_FAT := 0.8  # M69d: = toon_soft (y las de shade_of y floor_dark)
const SHADE_VALUE_LIGHT := 0.78
const SHADE_VALUE_DARK := 0.92
const SHADE_MIN_DROP := 6.0 / 255.0
const SHADE_SATURATION := 1.08
const SHADE_SATURATION_LIGHT := 1.35
const SHADE_HUE_DEGREES := 5.0
const DARK_FLOOR := 14.0 / 255.0
const SHADE_COLOR := Color(0.62, 0.42, 0.45)  # M69d: = BodyMaterial.EXTRA_COLORS["shade_color"] (sRGB)
const RELIEF_DARK := 0.6  # M69e: = relief_dark de serie (BodyMaterial y los estilos)


static func skin_image(size: int, skin: Color, zones: Image, params: Dictionary, regions: Image = null,
		makeup: Image = null, relief: Image = null) -> Image:
	var data := PackedByteArray()
	data.resize(size * size * 3)
	var base := [skin.r8, skin.g8, skin.b8]
	for i in size * size:
		data[3 * i] = base[0]
		data[3 * i + 1] = base[1]
		data[3 * i + 2] = base[2]
	var source := _rgba(zones)
	var blush: float = params.get("blush_amount", 0.0)
	var lips: float = params.get("lips_amount", 0.0)
	var freckles: float = params.get("freckles", 0.0)
	var linear := skin.srgb_to_linear()
	if relief != null and params.get("muscle_definition", 0.0) + params.get("fold_amount", 0.0) > 0.0:  # M69d
		_paint_relief(data, size, linear, _rgba(relief), _rgba(regions), params)
	if blush > 0.0 or lips > 0.0 or FaceMakeup.active(params):  # M24b: también solo con maquillaje de cara
		_paint_blush(data, size, linear, source, blush, lips, params, Color8(base[0], base[1], base[2]))
	var amounts := _region_amounts(params) if regions != null else []  # M4
	if freckles >= 0.5 or amounts.any(func(a: float) -> bool: return a > 1.0):
		_paint_freckles(data, size, source, freckles, params, _rgba(regions), amounts)
	var shadow: float = params.get("shadow_amount", 0.0) + params.get("shadow_under", 0.0) + params.get("shadow_wing", 0.0)
	if makeup != null and shadow > 0.0:  # M4: la sombra de ojos, después de las pecas (como toon_soft)
		_paint_shadow(data, size, _rgba(makeup), params)
	if params.get("paint_design", 0.0) >= 0.5:  # M24a: la pintura facial, después (como toon_soft)
		FacePaint.paint(data, size, source, params)
	if params.get("tattoo_layer") is Image:  # PO.3a
		TattooPaint.blend(data, size, params["tattoo_layer"])
	if params.get("pattern_grooves") is Image and params.get("pattern_bump", 0.0) > 0.0:  # D19b
		_paint_grooves(data, size, params["pattern_grooves"], params.get("pattern_bump", 0.0)
			* (params.get("relief_tint", 0.15) + 0.5 * params.get("relief_shift", 0.35)))
	return Image.create_from_data(size, size, false, Image.FORMAT_RGB8, data)


## Rubor y labios: cada píxel de piel.png cubre (size / su ancho)² píxeles de la imagen.
## M24b: en la cara (A < 0,7), con maquillaje de cara, el color de partida lleva base, contorno e iluminador, y el rubor
## y los labios usan su forma, como toon_soft.
static func _paint_blush(data: PackedByteArray, size: int, linear: Color, zones: Image, blush: float, lips: float,
		params: Dictionary, base: Color) -> void:
	var width := zones.get_width()
	var bytes := zones.get_data()
	var step := float(size) / width
	var blush_pick: float = params.get("blush_pick", 0.0)
	var blush_picked := _picked(params, "blush_color")
	var blush_color := tint_of(linear, BLUSH).lerp(blush_picked, blush_pick)  # PO.1
	var lips_pick: float = params.get("lips_pick", 0.0)
	var lips_picked := _picked(params, "lips_color")
	var face := FaceMakeup.setup(params)  # M24b: {} sin maquillaje de cara
	for zy in zones.get_height():
		for zx in width:
			var k := 4 * (zy * width + zx)
			var r := bytes[k] / 255.0
			var b := bytes[k + 2] / 255.0
			var plain := _painted(data, size, int(zy * step), int(zx * step), base, linear)  # M69d: con el relieve
			var start := plain
			if not face.is_empty() and bytes[k + 3] < 0.7 * 255.0:  # M24b
				var p := FaceMakeup.point(face, Vector2(zx + 0.5, zy + 0.5) / width)
				var on_face := 1.0 - smoothstep(0.3, 0.7, bytes[k + 3] / 255.0)
				var layers := FaceMakeup.layers(face, p)
				start = _made_up(plain, on_face, b, layers, params)
				r = lerpf(r, layers.x, on_face) if params.get("blush_shape", 0.0) >= 0.5 else r
				b = FaceMakeup.lips_mask(b, p, FaceMakeup.whole(params.get("lips_shape", 0.0)))
			r *= blush
			b *= lips
			if r < MIN_AMOUNT and b < MIN_AMOUNT and start == plain:
				continue
			var color := start.lerp(blush_color if start == linear else tint_of(start, BLUSH).lerp(blush_picked, blush_pick), r)
			color = color.lerp(tint_of(color, LIPS).lerp(lips_picked, lips_pick), b) if b >= MIN_AMOUNT else color
			var out := color.linear_to_srgb()
			for y in range(int(zy * step), int((zy + 1) * step)):
				for x in range(int(zx * step), int((zx + 1) * step)):
					var i := 3 * (y * size + x)
					data[i] = out.r8
					data[i + 1] = out.g8
					data[i + 2] = out.b8


## M69d: el color lineal del píxel (y, x) ya pintado (el relieve); linear si sigue como la piel lisa (base).
static func _painted(data: PackedByteArray, size: int, y: int, x: int, base: Color, linear: Color) -> Color:
	var i := 3 * (mini(y, size - 1) * size + mini(x, size - 1))
	var here := Color8(data[i], data[i + 1], data[i + 2])
	return linear if here == base else here.srgb_to_linear()


## M69d: relief_depth de toon_soft por texel de relieve.png (zona de músculo en G y de surco en B de regiones, sin
## filtro; fuera de toda zona o sin regiones, 1), con la luz de frente: hacia la sombra de esta piel, (relief_tint + la
## mitad de relief_shift) × hondura. Cada texel cubre (size / su ancho)² píxeles, como el rubor.
## M69e: + relief_dark × oscuridad natural (B × «Surcos» × su zona), como relief_darkness de toon_soft.
static func _paint_relief(data: PackedByteArray, size: int, linear: Color, relief: Image, regions: Image,
		params: Dictionary) -> void:
	var build := clampf(params.get("body_muscle", 0.5) - RELIEF_FAT * (params.get("body_weight", 0.5) - 0.5), 0.0, 1.5)
	var muscle := _zone_scales(params, 0, 8, params.get("muscle_definition", 0.0) * build)
	var fold := _zone_scales(params, 8, 6, params.get("fold_amount", 0.0))
	var strength: float = params.get("relief_tint", 0.15) + 0.5 * params.get("relief_shift", 0.35)
	var darkness: float = params.get("relief_dark", RELIEF_DARK)
	var shade := _relief_shade(linear, params)
	var width := relief.get_width()
	var bytes := relief.get_data()
	var ids := regions.get_data() if regions != null else PackedByteArray()
	var region_width := regions.get_width() if regions != null else 0
	var step := float(size) / width
	for ry in relief.get_height():
		for rx in width:
			var k := 4 * (ry * width + rx)
			if bytes[k] == 0 and bytes[k + 1] == 0 and bytes[k + 2] == 0:
				continue
			var muscle_id := 0
			var fold_id := 0
			if regions != null:
				var at := Vector2i((Vector2(rx + 0.5, ry + 0.5) / width * region_width).floor()).clamp(Vector2i.ZERO,
					regions.get_size() - Vector2i.ONE)
				var j := 4 * (at.y * region_width + at.x)
				muscle_id = roundi(ids[j + 1] / 25.0)
				fold_id = roundi(ids[j + 2] / 25.0)
			var depth := bytes[k] / 255.0 * muscle[muscle_id if muscle_id <= 8 else 0] \
				+ bytes[k + 1] / 255.0 * fold[fold_id if fold_id <= 6 else 0]
			var dark := bytes[k + 2] / 255.0 * fold[fold_id if fold_id <= 6 else 0] * darkness  # M69e
			var amount := minf(strength * depth + dark, 1.0)
			if amount < MIN_AMOUNT:
				continue
			var out := linear.lerp(shade, amount).linear_to_srgb()
			for y in range(int(ry * step), int((ry + 1) * step)):
				for x in range(int(rx * step), int((rx + 1) * step)):
					var i := 3 * (y * size + x)
					data[i] = out.r8
					data[i + 1] = out.g8
					data[i + 2] = out.b8


## D19b: oscurece cada texel con surco (R de grooves, 0–1) × strength, multiplicando el color lineal.
static func _paint_grooves(data: PackedByteArray, size: int, grooves: Image, strength: float) -> void:
	var source := grooves
	var texels: PackedInt32Array = grooves.get_meta("pintados", PackedInt32Array())
	if grooves.get_width() != size or grooves.get_format() != Image.FORMAT_R8:
		source = grooves.duplicate()
		source.convert(Image.FORMAT_R8)
		source.resize(size, size, Image.INTERPOLATE_BILINEAR)
		texels = PackedInt32Array(range(size * size))
	var bytes := source.get_data()
	for i in texels:
		var amount := strength * bytes[i] / 255.0
		if amount < MIN_AMOUNT:
			continue
		var out := (Color8(data[3 * i], data[3 * i + 1], data[3 * i + 2]).srgb_to_linear() * (1.0 - amount)).linear_to_srgb()
		data[3 * i] = out.r8
		data[3 * i + 1] = out.g8
		data[3 * i + 2] = out.b8


## M69d: [fuera de zona, zona 1, …, zona count] = general × (1, la de cada zona de RELIEF_ZONES desde first).
static func _zone_scales(params: Dictionary, first: int, count: int, general: float) -> PackedFloat32Array:
	var scales := PackedFloat32Array([general])
	for n in count:
		scales.append(general * params.get(RELIEF_ZONES[first + n], 1.0))
	return scales


## M69d: el tinte del relieve de toon_soft: shade_of(color) o, con shade_pick, la sombra elegida (F26) sobre esta piel.
static func _relief_shade(linear: Color, params: Dictionary) -> Color:
	var strength: float = params.get("shade_strength", 1.0)
	var picked: Color = params.get("shade_color", SHADE_COLOR).srgb_to_linear()
	var floor_skin := floor_dark(linear)
	var ratio := Color(picked.r / maxf(floor_skin.r, 0.0001), picked.g / maxf(floor_skin.g, 0.0001),
		picked.b / maxf(floor_skin.b, 0.0001))
	var chosen := linear * Color.WHITE.lerp(ratio, strength)
	return shade_of(linear, strength).lerp(chosen, params.get("shade_pick", 0.0))


## shade_of de toon_soft (color lineal).
static func shade_of(linear: Color, strength: float) -> Color:
	var srgb := Color(clampf(linear.r, 0, 1), clampf(linear.g, 0, 1), clampf(linear.b, 0, 1)).linear_to_srgb()
	var to_red := fposmod(0.5 - srgb.h, 1.0) - 0.5
	var limit := SHADE_HUE_DEGREES / 360.0
	var turn := clampf(to_red, -limit, limit) * minf(srgb.s * 4.0, 1.0)
	var value := lerpf(SHADE_VALUE_DARK, SHADE_VALUE_LIGHT, smoothstep(0.2, 0.8, srgb.v))
	var saturation := lerpf(SHADE_SATURATION, SHADE_SATURATION_LIGHT, smoothstep(0.75, 0.92, srgb.v))
	var shaded := Color.from_hsv(fposmod(srgb.h + turn, 1.0), minf(srgb.s * saturation, 1.0),
		maxf(minf(srgb.v * value, srgb.v - SHADE_MIN_DROP), 0.0)).srgb_to_linear()
	return linear.lerp(shaded, strength)


## floor_dark de toon_soft (color lineal).
static func floor_dark(linear: Color) -> Color:
	var srgb := Color(clampf(linear.r, 0, 1), clampf(linear.g, 0, 1), clampf(linear.b, 0, 1)).linear_to_srgb()
	return Color.from_hsv(srgb.h, srgb.s, DARK_FLOOR).srgb_to_linear() if srgb.v < DARK_FLOOR else linear


## M24b: base, contorno e iluminador sobre el color lineal, como toon_soft (on_face: 1 en la cara; b: labios).
static func _made_up(linear: Color, on_face: float, b: float, layers: Vector3, params: Dictionary) -> Color:
	var tone: float = params.get("base_tone", 0.0)
	var even := tint_of(linear, [0.07, 5.0, 1.0 - 0.25 * tone, 1.0])
	var base := even.lerp(Color.WHITE, 0.2 * tone) if tone >= 0.0 else Color(even.r, even.g, even.b) * (1.0 + 0.4 * tone)
	var color := linear.lerp(base, params.get("base_amount", 0.0) * on_face)
	var off_lips := 1.0 - smoothstep(0.15, 0.5, b)
	color = color.lerp(tint_of(color, CONTOUR), layers.y * params.get("contour_amount", 0.0) * off_lips * on_face)
	var glow := tint_of(color, GLOW).lerp(Color.WHITE, 0.45).lerp(_picked(params, "glow_color"), params.get("glow_pick", 0.0))
	return color.lerp(glow, layers.z * params.get("glow_amount", 0.0) * off_lips * on_face)


## Copia en RGBA8 sin mipmaps (null si no hay imagen).
static func _rgba(image: Image) -> Image:
	if image == null:
		return null
	var copy := image.duplicate() as Image
	copy.clear_mipmaps()
	copy.convert(Image.FORMAT_RGBA8)
	return copy


## M4: la cantidad de cada región (1 a 9), de params o 1.
static func _region_amounts(params: Dictionary) -> Array:
	return REGIONS.map(func(name: String) -> float: return params.get(name, 1.0))


## M4: freckle_region de toon_soft en uv (1 fuera de las 9 regiones o sin mapa).
static func _region(regions: Image, amounts: Array, uv: Vector2) -> float:
	if regions == null:
		return 1.0
	var at := Vector2i((uv * regions.get_width()).floor()).clamp(Vector2i.ZERO, regions.get_size() - Vector2i.ONE)
	var id := roundi(regions.get_pixelv(at).r8 / 25.0)
	return amounts[id - 1] if id >= 1 and id <= 9 else 1.0


## M4: sombra de ojos, como toon_soft (PO.2). Cada píxel de maquillaje.png cubre (size / su ancho)² píxeles.
static func _paint_shadow(data: PackedByteArray, size: int, makeup: Image, params: Dictionary) -> void:
	var width := makeup.get_width()
	var bytes := makeup.get_data()
	var step := float(size) / width
	var soft: float = params.get("shadow_soft", 0.5)
	var amounts := Vector3(params.get("shadow_amount", 0.0), params.get("shadow_under", 0.0), params.get("shadow_wing", 0.0))
	var color: Color = params.get("shadow_color", SHADOW_COLOR)
	var linear := color.srgb_to_linear()
	for my in makeup.get_height():
		for mx in width:
			var k := 4 * (my * width + mx)
			if bytes[k] == 0 and bytes[k + 1] == 0 and bytes[k + 2] == 0:
				continue
			var shadow := 0.0
			for c in 3:
				shadow = maxf(shadow, smoothstep(0.5 - 0.5 * soft, 0.5 + 0.5 * soft + 0.001, bytes[k + c] / 255.0) * amounts[c])
			if shadow < MIN_AMOUNT:
				continue
			for y in range(int(my * step), int((my + 1) * step)):
				for x in range(int(mx * step), int((mx + 1) * step)):
					var i := 3 * (y * size + x)
					var out := Color8(data[i], data[i + 1], data[i + 2]).srgb_to_linear().lerp(linear, shadow).linear_to_srgb()
					data[i] = out.r8
					data[i + 1] = out.g8
					data[i + 2] = out.b8


## Pecas: celda a celda (FRECKLE_CELLS por unidad de UV), como freckle_cover de toon_soft.
## M4: con regions, la cantidad de la región del centro de cada celda (freckle_region).
static func _paint_freckles(data: PackedByteArray, size: int, zones: Image, level_in: float, params := {},
		regions: Image = null, amounts: Array = []) -> void:
	var size_scale: float = params.get("freckle_size", 1.0)  # PO.1
	var density_scale: float = params.get("freckle_density", 1.0)
	var pick: float = params.get("freckle_pick", 0.0)
	var picked := _picked(params, "freckle_color")
	var level := maxf(level_in, 1.0)  # PO.2: con el nivel a 0, una región por encima de 1 usa el nivel 1
	var reach := FRECKLE_FIRST * pow(1.0 / FRECKLE_FIRST, (level - 1.0) / 9.0)
	var pixels_per_cell := size / FRECKLE_CELLS
	for cy in int(FRECKLE_CELLS):
		for cx in int(FRECKLE_CELLS):
			var h := hash3(Vector2(cx, cy))
			var center := (Vector2(cx, cy) + Vector2(0.2, 0.2) + 0.6 * Vector2(h.x, h.y)) / FRECKLE_CELLS
			var near := zones.get_pixelv(Vector2i((center * zones.get_width()).floor()).clamp(Vector2i.ZERO,
				zones.get_size() - Vector2i.ONE)).g
			if near <= 0.0:
				continue
			var region := _region(regions, amounts, center)  # M4 (PO.2)
			if (level_in < 0.5 and region <= 1.0) or region <= 0.0:
				continue
			var order := (1.0 - near) * (1.0 - near)
			var zone := 1.0 - smoothstep(reach * 0.7, reach, order)
			zone = zone * region if region <= 1.0 else lerpf(zone, 1.0, region - 1.0)
			var density := lerpf(0.35, 0.12, clampf(order / reach, 0.0, 1.0)) * lerpf(0.5, 1.0, (level - 1.0) / 9.0) * density_scale
			if zone <= 0.0 or h.z >= density:
				continue
			var radius := lerpf(0.14, 0.28, fposmod(h.z * 17.0, 1.0)) * size_scale * pixels_per_cell
			var opacity := lerpf(0.5, 1.0, fposmod(h.x * 7.0, 1.0)) * zone * FRECKLE_OPACITY
			var middle := center * size
			for y in range(int(middle.y - radius - 1.0), int(middle.y + radius + 2.0)):
				for x in range(int(middle.x - radius - 1.0), int(middle.x + radius + 2.0)):
					if x < 0 or y < 0 or x >= size or y >= size:
						continue
					var cover := (1.0 - smoothstep(radius - 0.5, radius + 0.5, Vector2(x + 0.5, y + 0.5).distance_to(middle))) * opacity
					if cover <= 0.0:
						continue
					var i := 3 * (y * size + x)
					var here := Color8(data[i], data[i + 1], data[i + 2]).srgb_to_linear()
					var out := here.lerp(tint_of(here, FRECKLE).lerp(picked, pick), cover).linear_to_srgb()
					data[i] = out.r8
					data[i + 1] = out.g8
					data[i + 2] = out.b8


## PO.1: el color elegido (sRGB en params, como en el material) en lineal, como lo recibe toon_soft (source_color).
static func _picked(params: Dictionary, name: String) -> Color:
	var color: Color = params.get(name, PICKED.get(name, Color.WHITE))
	return color.srgb_to_linear()


## tint_of de toon_soft: color lineal; tint = [matiz objetivo (vueltas), giro máximo (grados), saturación ×, valor ×].
static func tint_of(linear: Color, tint: Array) -> Color:
	var srgb := Color(clampf(linear.r, 0, 1), clampf(linear.g, 0, 1), clampf(linear.b, 0, 1)).linear_to_srgb()
	var hue := srgb.h
	var to_hue := fposmod(tint[0] - hue + 0.5, 1.0) - 0.5
	var limit: float = tint[1] / 360.0
	var turn := clampf(to_hue, -limit, limit) * minf(srgb.s * 4.0, 1.0)
	return Color.from_hsv(fposmod(hue + turn, 1.0), minf(srgb.s * tint[2], 1.0), srgb.v * tint[3]).srgb_to_linear()


## hash3 de toon_soft.
static func hash3(p: Vector2) -> Vector3:
	var q := Vector3(fposmod(p.x * 0.1031, 1.0), fposmod(p.y * 0.1030, 1.0), fposmod(p.x * 0.0973, 1.0))
	var d := q.dot(Vector3(q.y, q.x, q.z) + Vector3(33.33, 33.33, 33.33))
	q += Vector3(d, d, d)
	return Vector3(fposmod((q.x + q.y) * q.z, 1.0), fposmod((q.x + q.z) * q.y, 1.0), fposmod((q.y + q.z) * q.x, 1.0))
