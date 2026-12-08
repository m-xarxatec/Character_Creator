extends RefCounted
# M13 (ficha ruta/pasos/M13_foto_estudio.md): la foto del estudio, sin interfaz. Lente en mm, tamaño con tope, dibujar
# lo que ve una cámara en un SubViewport aparte (alta resolución, fondo transparente) y componer la hoja de giro.
# Uso:
#   camera.fov = StudioPhoto.fov_for(85.0)                       # campo vertical de un 85 mm (cámara de 35 mm)
#   var size := StudioPhoto.photo_size(Vector2i(800, 600), 4)    # × escala, con tope (MAX_SIDE, MAX_PIXELS)
#   var image: Image = await StudioPhoto.render(camera, size, source_viewport)   # null sin ventana
#   var sheet := StudioPhoto.sheet([frente, tres_cuartos, lado, espalda])          # recorta igual y pone en fila

const SENSOR_HALF := 12.0  # mm: medio alto del negativo de 35 mm (24 mm)
const MAX_SIDE := 4096  # px por lado como mucho (tope común de texturas en móviles)
const MAX_PIXELS := 4096 * 2048  # px en total como mucho: ~370 MB de vídeo con Forward+ (medido en M13: 4096² = 728 MB)
const SHEET_GAP := 16  # px transparentes entre vistas de la hoja
const SHEET_PAD := 8  # px de aire alrededor de lo opaco
const SHEET_YAWS := [0.0, 45.0, 90.0, 180.0]  # frente, ¾, lado y espalda (como las vistas rápidas)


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
