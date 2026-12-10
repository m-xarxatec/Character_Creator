extends RefCounted
# M13 (ficha ruta/pasos/M13_foto_estudio.md): la foto del estudio, sin interfaz. Lente en mm, tamaño con tope, dibujar
# lo que ve una cámara en un SubViewport aparte (alta resolución, fondo transparente) y componer la hoja de giro.
# Uso:
#   camera.fov = StudioPhoto.fov_for(85.0)                       # campo vertical de un 85 mm (cámara de 35 mm)
#   var size := StudioPhoto.photo_size(Vector2i(800, 600), 4)    # × escala, con tope (MAX_SIDE, MAX_PIXELS)
#   var image: Image = await StudioPhoto.render(camera, size, source_viewport)   # null sin ventana
#   var sheet := StudioPhoto.sheet([frente, tres_cuartos, lado, espalda])          # recorta igual y pone en fila
# M32 (ficha ruta/pasos/M32_estilos_semirrealista_pixel.md): pixel art, solo para las imágenes del estudio.
#   var pixel_image := StudioPhoto.pixelate(image, StudioPhoto.PIXEL_BLOCK, StudioPhoto.PIXEL_LEVELS)
#   capa.material = StudioPhoto.pixel_material()   # canvas_item: la misma cuenta sobre la textura de la vista
# M54a (ficha ruta/pasos/M54a_capas_png.md): capas para dibujantes (LAYERS) y la de líneas sobre transparente.
#   var lines := StudioPhoto.lines_only(imagen_del_modo_contorno, DrawModes.INK)

const SENSOR_HALF := 12.0  # mm: medio alto del negativo de 35 mm (24 mm)
const MAX_SIDE := 4096  # px por lado como mucho (tope común de texturas en móviles)
const MAX_PIXELS := 4096 * 2048  # px en total como mucho: ~370 MB de vídeo con Forward+ (medido en M13: 4096² = 728 MB)
const SHEET_GAP := 16  # px transparentes entre vistas de la hoja
const SHEET_PAD := 8  # px de aire alrededor de lo opaco
const SHEET_YAWS := [0.0, 45.0, 90.0, 180.0]  # frente, ¾, lado y espalda (como las vistas rápidas)
const PIXEL_BLOCK := 4  # M32: px de la vista por píxel del pixel art (× escala en la foto)
const PIXEL_LEVELS := 6  # M32: niveles por canal (6³ = 216 colores)
## M54a: las capas para dibujantes, [nombre del archivo, modo de DrawModes], de abajo arriba.
const LAYERS := [["color", "normal"], ["color_plano", "plano"], ["lineas", "contorno"], ["silueta", "silueta"],
	["profundidad", "profundidad"], ["normales", "normales"]]
## M32: cada bloque, el color de su píxel central, con PIXEL_LEVELS niveles por canal y alfa 0 o 1 (como pixelate).
const PIXEL_SHADER := """shader_type canvas_item;
uniform float block = 4.0;
uniform float levels = 6.0;
void fragment() {
	vec2 pixels = 1.0 / TEXTURE_PIXEL_SIZE;
	vec4 c = texture(TEXTURE, (floor(UV * pixels / block) * block + floor(block / 2.0) + 0.5) / pixels);
	c.a = step(0.5, c.a);
	COLOR = vec4(round(c.rgb * (levels - 1.0)) / (levels - 1.0) * c.a, c.a);
}
"""
static var _pixel_shader: Shader


## Campo de visión vertical (grados) de una lente de mm milímetros.
static func fov_for(mm: float) -> float:
	return rad_to_deg(2.0 * atan(SENSOR_HALF / maxf(mm, 1.0)))


static func focal_for(fov: float) -> float:
	return SENSOR_HALF / tan(deg_to_rad(fov) / 2.0)


## El tamaño de la vista por la escala, bajado lo justo para no pasar de MAX_SIDE por lado ni de MAX_PIXELS (mantiene
## la forma).
static func photo_size(base: Vector2i, scale: float) -> Vector2i:
	if base.x <= 0 or base.y <= 0:
		return Vector2i.ONE
	var fit := minf(minf(scale, float(MAX_SIDE) / maxi(base.x, base.y)), sqrt(float(MAX_PIXELS) / (base.x * base.y)))
	return Vector2i(maxi(floori(base.x * fit), 1), maxi(floori(base.y * fit), 1))


## F90: la imagen bajada, con la misma forma, hasta que su lado mayor no pase de max_side (el tope de la plataforma).
static func fit_side(image: Image, max_side: int) -> Image:
	var longest := maxi(image.get_width(), image.get_height())
	if max_side < 1 or longest <= max_side:
		return image
	var factor := float(max_side) / longest
	var fitted: Image = image.duplicate()
	fitted.resize(maxi(roundi(image.get_width() * factor), 1), maxi(roundi(image.get_height() * factor), 1),
		Image.INTERPOLATE_LANCZOS)
	return fitted


## Dibuja lo que ve source (posición, proyección, campo y tamaño) en un SubViewport de size px con el mundo y los
## ajustes de viewport (fondo transparente incluido). Espera dos fotogramas dibujados. Sin ventana, null.
static func render(source: Camera3D, size: Vector2i, viewport: SubViewport) -> Image:
	if DisplayServer.get_name() == "headless":
		return null
	var target := SubViewport.new()
	target.size = size
	target.world_3d = viewport.find_world_3d()
	target.transparent_bg = viewport.transparent_bg
	target.msaa_3d = viewport.msaa_3d
	target.screen_space_aa = viewport.screen_space_aa
	target.use_debanding = viewport.use_debanding
	target.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var camera := Camera3D.new()
	for property: String in ["projection", "fov", "size", "near", "far", "keep_aspect", "cull_mask", "environment",
			"h_offset", "v_offset"]:
		camera.set(property, source.get(property))
	target.add_child(camera)
	viewport.get_tree().root.add_child(target)  # fuera del SubViewportContainer: no se muestra
	camera.global_transform = source.global_transform
	camera.current = true
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := target.get_texture().get_image()
	target.queue_free()
	return image


## Las vistas recortadas al mismo rectángulo (la unión de lo opaco, con SHEET_PAD) y puestas en fila con SHEET_GAP.
static func sheet(views: Array[Image]) -> Image:
	var used := Rect2i()
	for view: Image in views:
		var rect := view.get_used_rect()
		if rect.has_area():
			used = rect if not used.has_area() else used.merge(rect)
	used = used.grow(SHEET_PAD).intersection(Rect2i(Vector2i.ZERO, views[0].get_size()))
	var cell := used.size
	var result := Image.create_empty(cell.x * views.size() + SHEET_GAP * (views.size() - 1), cell.y, false,
		Image.FORMAT_RGBA8)
	for i in views.size():
		var view := views[i]
		view.convert(Image.FORMAT_RGBA8)
		result.blit_rect(view, used, Vector2i(i * (cell.x + SHEET_GAP), 0))
	return result


## Lado en px de cada vista de la hoja: el alto de la vista por la escala, sin que la hoja pase de MAX_PIXELS.
static func sheet_side(height: int, scale: float, views: int) -> int:
	return maxi(mini(roundi(height * scale), floori(sqrt(float(MAX_PIXELS) / views))), 1)


## M32: la imagen en pixel art: bloques de block px con el color de su píxel central, levels niveles por canal y alfa
## 0 o 1. Mismo tamaño que la de entrada.
static func pixelate(image: Image, block: int, levels: int) -> Image:
	var source: Image = image.duplicate()
	source.convert(Image.FORMAT_RGBA8)
	var size := source.get_size()
	block = maxi(block, 1)
	var cells := Vector2i(ceili(float(size.x) / block), ceili(float(size.y) / block))
	var small := Image.create_empty(cells.x, cells.y, false, Image.FORMAT_RGBA8)
	var steps := float(maxi(levels, 2) - 1)
	for y in cells.y:
		for x in cells.x:
			var c := source.get_pixel(mini(x * block + block / 2, size.x - 1), mini(y * block + block / 2, size.y - 1))
			if c.a < 0.5:
				small.set_pixel(x, y, Color(0, 0, 0, 0))
			else:
				small.set_pixel(x, y, Color(roundf(c.r * steps) / steps, roundf(c.g * steps) / steps,
					roundf(c.b * steps) / steps, 1.0))
	small.resize(cells.x * block, cells.y * block, Image.INTERPOLATE_NEAREST)
	small.crop(size.x, size.y)
	return small


## M32: material para dibujar la textura de la vista en pixel art (block px de pantalla por píxel).
static func pixel_material(block := PIXEL_BLOCK) -> ShaderMaterial:
	if _pixel_shader == null:
		_pixel_shader = Shader.new()
		_pixel_shader.code = PIXEL_SHADER
	var material := ShaderMaterial.new()
	material.shader = _pixel_shader
	material.set_shader_parameter("block", float(block))
	material.set_shader_parameter("levels", float(PIXEL_LEVELS))
	return material


## M54a: las líneas del modo «contorno» sin el papel: cada píxel del color de ink, con alfa según lo oscuro que es
## (blanco → 0, ink → 1; el antialias se conserva) por el alfa que tenía.
static func lines_only(image: Image, ink: Color) -> Image:
	var source: Image = image.duplicate()
	source.convert(Image.FORMAT_RGBA8)
	var data := source.get_data()
	var paper := maxi(255 - mini(ink.r8, mini(ink.g8, ink.b8)), 1)  # oscuridad de la tinta (la del blanco es 0)
	for i in range(0, data.size(), 4):
		var dark := 255 - mini(data[i], mini(data[i + 1], data[i + 2]))
		data[i + 3] = mini(dark * 255 / paper, 255) * data[i + 3] / 255
		data[i] = ink.r8
		data[i + 1] = ink.g8
		data[i + 2] = ink.b8
	return Image.create_from_data(source.get_width(), source.get_height(), false, Image.FORMAT_RGBA8, data)
