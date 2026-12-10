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
# M54b (ficha ruta/pasos/M54b_capas_ora.md): capas en un OpenRaster: [nombre, Image, visible] de abajo arriba.
#   StudioPhoto.pack_ora([["color", imagen, true], ["silueta", otra, false]], "user://capas.ora")
# M54d (ficha ruta/pasos/M54d_hoja_expresiones.md): hoja de expresiones (EXPRESSION_CELLS, en ese orden, sin nombres).
#   var hoja := StudioPhoto.grid(celdas, StudioPhoto.EXPRESSION_COLUMNS)   # recorta igual y pone en filas
# M54g (ficha ruta/pasos/M54g_giro_animado.md): GIRO_FRAMES vistas del giro y GIRO_DELAY_MS por fotograma (apng_writer.gd).

const SENSOR_HALF := 12.0  # mm: medio alto del negativo de 35 mm (24 mm)
const MAX_SIDE := 4096  # px por lado como mucho (tope común de texturas en móviles)
const MAX_PIXELS := 4096 * 2048  # px en total como mucho: ~370 MB de vídeo con Forward+ (medido en M13: 4096² = 728 MB)
const SHEET_GAP := 16  # px transparentes entre vistas de la hoja
const SHEET_PAD := 8  # px de aire alrededor de lo opaco
const SHEET_YAWS := [0.0, 45.0, 90.0, 180.0]  # frente, ¾, lado y espalda (como las vistas rápidas)
const PIXEL_BLOCK := 4  # M32: px de la vista por píxel del pixel art (× escala en la foto)
const PIXEL_LEVELS := 6  # M32: niveles por canal (6³ = 216 colores)
const ORA_THUMB := 256  # M54b: lado mayor de la miniatura del .ora (lo pide la norma OpenRaster)
const GIRO_FRAMES := 12  # M54g: vistas del giro animado (cada 30°)  # PROVISIONAL
const GIRO_DELAY_MS := 150  # M54g: ms por fotograma del APNG (una vuelta en 1,8 s)  # PROVISIONAL
## M54d: las celdas de la hoja de expresiones, en orden ("" = neutra; «blink» = los dos ojos), y columnas de la rejilla.
const EXPRESSION_CELLS := ["", "happy", "angry", "sad", "surprised", "blink", "aa", "ih", "ou", "ee", "oh"]
const EXPRESSION_COLUMNS := 4
## M54a: las capas para dibujantes, [nombre del archivo, modo de DrawModes], de abajo arriba.
const FORMATS := [["Libre", 0.0], ["1:1", 1.0], ["4:3", 4.0 / 3.0], ["3:4", 3.0 / 4.0], ["16:9", 16.0 / 9.0],
	["2:3", 2.0 / 3.0], ["Panorámica 3:1", 3.0]]  # M54c: nombre y ancho/alto (0 = libre)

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


## M54c: el marco de la viñeta: el rectángulo centrado más grande de proporción ratio (ancho/alto) dentro de size.
## ratio <= 0 (libre): todo.
static func frame_rect(size: Vector2i, ratio: float) -> Rect2i:
	if ratio <= 0.0 or size.x <= 0 or size.y <= 0:
		return Rect2i(Vector2i.ZERO, size)
	var width := mini(size.x, roundi(size.y * ratio))
	var height := mini(size.y, roundi(width / ratio))
	return Rect2i((size.x - width) / 2, (size.y - height) / 2, maxi(width, 1), maxi(height, 1))


## M54c: la imagen recortada al marco de proporción ratio (libre: la misma).
static func crop_to_ratio(image: Image, ratio: float) -> Image:
	if image == null or ratio <= 0.0:
		return image
	var rect := frame_rect(image.get_size(), ratio)
	return image if rect.size == image.get_size() else image.get_region(rect)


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
	return grid(views, views.size())


## M54d: como sheet, en filas de columns vistas (la última fila puede quedar a medias, transparente).
static func grid(views: Array[Image], columns: int) -> Image:
	var used := Rect2i()
	for view: Image in views:
		var rect := view.get_used_rect()
		if rect.has_area():
			used = rect if not used.has_area() else used.merge(rect)
	used = used.grow(SHEET_PAD).intersection(Rect2i(Vector2i.ZERO, views[0].get_size()))
	var cell := used.size
	var rows := ceili(float(views.size()) / columns)
	var result := Image.create_empty(cell.x * columns + SHEET_GAP * (columns - 1), cell.y * rows + SHEET_GAP * (rows - 1),
		false, Image.FORMAT_RGBA8)
	for i in views.size():
		var view := views[i]
		view.convert(Image.FORMAT_RGBA8)
		var at := Vector2i(i % columns, floori(float(i) / columns))
		result.blit_rect(view, used, at * (cell + Vector2i(SHEET_GAP, SHEET_GAP)))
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


## M54b: las capas (`[nombre, Image, visible]`, de abajo arriba, del mismo tamaño) en un OpenRaster: `mimetype` primero y
## sin comprimir, `stack.xml`, `data/<n>_<nombre>.png`, `mergedimage.png` (la primera capa visible con las demás visibles
## encima) y `Thumbnails/thumbnail.png`.
static func pack_ora(layers: Array, path: String) -> Error:
	if layers.is_empty():
		return ERR_INVALID_PARAMETER
	var size: Vector2i = (layers[0][1] as Image).get_size()
	var xml := '<?xml version="1.0" encoding="UTF-8"?>\n<image version="0.0.3" w="%d" h="%d">\n <stack>\n' % [size.x, size.y]
	var merged := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	var files := {}
	for i in layers.size():
		var image: Image = layers[i][1]
		if image.get_size() != size:
			return ERR_INVALID_DATA
		image = image.duplicate()
		image.convert(Image.FORMAT_RGBA8)
		var src := "data/%d_%s.png" % [i + 1, layers[i][0]]
		files[src] = image.save_png_to_buffer()
		var line := '  <layer name="%s" src="%s" visibility="%s" opacity="1.0" x="0" y="0" composite-op="svg:src-over"/>\n' % [
			str(layers[i][0]).xml_escape(true), src, "visible" if layers[i][2] else "hidden"]
		xml = xml.insert(xml.find(" <stack>\n") + 9, line)  # la de arriba primero
		if layers[i][2]:
			merged.blend_rect(image, Rect2i(Vector2i.ZERO, size), Vector2i.ZERO)
	xml += " </stack>\n</image>\n"
	var thumb := merged.duplicate()
	var fit := float(ORA_THUMB) / maxi(size.x, size.y)
	if fit < 1.0:
		thumb.resize(maxi(roundi(size.x * fit), 1), maxi(roundi(size.y * fit), 1), Image.INTERPOLATE_LANCZOS)
	var packer := ZIPPacker.new()
	var error := packer.open(path)
	if error != OK:
		return error
	var entries := [["mimetype", "image/openraster".to_ascii_buffer(), ZIPPacker.COMPRESSION_NONE],
		["stack.xml", xml.to_utf8_buffer(), ZIPPacker.COMPRESSION_DEFAULT],
		["mergedimage.png", merged.save_png_to_buffer(), ZIPPacker.COMPRESSION_DEFAULT],
		["Thumbnails/thumbnail.png", thumb.save_png_to_buffer(), ZIPPacker.COMPRESSION_DEFAULT]]
	for src: String in files:
		entries.append([src, files[src], ZIPPacker.COMPRESSION_DEFAULT])
	for entry: Array in entries:
		packer.set_compression_level(entry[2])
		if error == OK:
			error = packer.start_file(entry[0])
		if error == OK:
			error = packer.write_file(entry[1])
		if error == OK:
			error = packer.close_file()
	packer.close()
	return _store_first_entry(path) if error == OK else error


## M54b: ZIPPacker siempre usa el método «deflate» (con COMPRESSION_NONE guarda el dato en un bloque sin comprimir, +5 bytes);
## OpenRaster pide `mimetype` guardado sin más (método 0) para reconocer el tipo mirando los primeros bytes. Se cambia la
## primera entrada a método 0 y se corrigen los desplazamientos del directorio central (medido: 5 bytes menos).
static func _store_first_entry(path: String) -> Error:
	var data := FileAccess.get_file_as_bytes(path)
	var name_len := 8  # "mimetype"
	var start := 30 + name_len
	var packed := data.decode_u32(18) if data.size() > start else 0
	if data.size() < start or data.decode_u32(0) != 0x04034b50 or data.decode_u16(8) != 8 or data.decode_u16(28) != 0 \
			or data.slice(30, start).get_string_from_ascii() != "mimetype" or packed != data.decode_u32(22) + 5:
		return ERR_INVALID_DATA
	var cut := 5
	var out := data.slice(0, start)
	out.append_array(data.slice(start + cut))
	out.encode_u16(8, 0)
	out.encode_u32(18, packed - cut)
	var eocd := -1
	for i in range(out.size() - 22, -1, -1):
		if out.decode_u32(i) == 0x06054b50:
			eocd = i
			break
	if eocd < 0:
		return ERR_INVALID_DATA
	var entry := out.decode_u32(eocd + 16) - cut  # el directorio central se corrió cut bytes
	out.encode_u32(eocd + 16, entry)
	for n in out.decode_u16(eocd + 10):
		if entry + 46 > out.size() or out.decode_u32(entry) != 0x02014b50:
			return ERR_INVALID_DATA
		if n == 0:
			out.encode_u16(entry + 10, 0)
			out.encode_u32(entry + 20, packed - cut)
		else:
			out.encode_u32(entry + 42, out.decode_u32(entry + 42) - cut)
		entry += 46 + out.decode_u16(entry + 28) + out.decode_u16(entry + 30) + out.decode_u16(entry + 32)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_buffer(out)
	file.close()
	return OK
