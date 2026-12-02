extends SceneTree
# Paso PO.0 (ruta/pasos/po_piel_y_ojos.md): medir, sin cambiar el programa: el mapa de zonas de la piel (tamaño,
# formato, canales usados, memoria), lo que cuesta hornear hoy la piel y los ojos del .glb, y el coste de una capa de
# 2048² RGBA (tatuajes, PO.3): memoria, pintar un diseño de 256² y rehacer la textura. Sin ventana.
# Uso: (ulimit -v 4000000; timeout 300 godot --headless --path pruebas/godot -s medir_capa_piel.gd 2>&1 | grep -E 'MEDIDA|RESULTADO|ERROR')
# Es una medida: no tiene límites.

const LAYER := 2048
const STAMP := 256
const REPEAT := 5

var repo: String


func _initialize() -> void:
	repo = ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	_zones()
	_bake()
	_layer()
	print("RESULTADO: TODO BIEN")
	quit()


func _zones() -> void:
	var path := repo.path_join("godot/datos/humana/piel.png")
	var image := Image.load_from_file(path)
	print("MEDIDA piel.png: %d × %d, formato %d, %d KB en disco, %.1f MB en memoria (RGBA8, con mipmaps ×4/3)" % [
		image.get_width(), image.get_height(), image.get_format(), FileAccess.get_file_as_bytes(path).size() / 1024,
		image.get_width() * image.get_height() * 4 * 4.0 / 3.0 / 1048576.0])
	image.convert(Image.FORMAT_RGBA8)
	var used := [0, 0, 0, 0]
	var bytes := image.get_data()
	for i in range(0, bytes.size(), 4):
		for c in 4:
			if bytes[i + c] > 0 and bytes[i + c] < 255:
				used[c] += 1
	var total := image.get_width() * image.get_height()
	print("MEDIDA piel.png: píxeles con valor intermedio por canal (R rubor, G cercanía, B labios, A cara): %.1f %% %.1f %% %.1f %% %.1f %%" % [
		100.0 * used[0] / total, 100.0 * used[1] / total, 100.0 * used[2] / total, 100.0 * used[3] / total])


func _bake() -> void:
	var paint = load(repo.path_join("godot/addons/creador/skin_paint.gd"))
	var zones := Image.load_from_file(repo.path_join("godot/datos/humana/piel.png"))
	var start := Time.get_ticks_msec()
	paint.skin_image(2048, Color(0.96, 0.80, 0.70), zones, {"blush_amount": 0.35, "lips_amount": 0.45, "freckles": 5.0})
	print("MEDIDA horneado de la piel del .glb (SkinPaint, 2048², rubor, labios y pecas 5): %d ms" % (Time.get_ticks_msec() - start))
	var eye = load(repo.path_join("godot/addons/creador/eye_texture.gd"))
	print("MEDIDA ojos del .glb (EyeTexture, AC.6b): %d² por ojo, líneas de %d px de largo" % [eye.EYE_SIZE, eye.LINE_WIDTH])


func _layer() -> void:
	var start := Time.get_ticks_usec()
	var layer := Image.create(LAYER, LAYER, false, Image.FORMAT_RGBA8)
	print("MEDIDA capa %d² RGBA8: %.1f MB; crearla %.1f ms" % [LAYER, LAYER * LAYER * 4 / 1048576.0, (Time.get_ticks_usec() - start) / 1000.0])
	var stamp := Image.create(STAMP, STAMP, false, Image.FORMAT_RGBA8)
	stamp.fill(Color(0.1, 0.1, 0.12, 0.8))
	start = Time.get_ticks_usec()
	for i in REPEAT:
		layer.blend_rect(stamp, Rect2i(Vector2i.ZERO, stamp.get_size()), Vector2i(300 + i * 10, 400))
	print("MEDIDA pintar un diseño de %d² (blend_rect, sin proyección 3D): %.2f ms" % [STAMP, (Time.get_ticks_usec() - start) / 1000.0 / REPEAT])
	start = Time.get_ticks_usec()
	for i in REPEAT:
		layer.fill(Color(0, 0, 0, 0))
	print("MEDIDA borrar la capa entera: %.2f ms" % ((Time.get_ticks_usec() - start) / 1000.0 / REPEAT))
	start = Time.get_ticks_usec()
	var texture := ImageTexture.create_from_image(layer)
	print("MEDIDA ImageTexture desde la capa: %.2f ms (sin ventana no sube a la GPU; con ventana costará más)" % ((Time.get_ticks_usec() - start) / 1000.0))
	start = Time.get_ticks_usec()
	for i in REPEAT:
		texture.update(layer)
	print("MEDIDA ImageTexture.update: %.2f ms (sin ventana)" % ((Time.get_ticks_usec() - start) / 1000.0 / REPEAT))
	start = Time.get_ticks_usec()
	var copy := layer.duplicate() as Image
	copy.generate_mipmaps()
	print("MEDIDA mipmaps de la capa: %.1f ms" % ((Time.get_ticks_usec() - start) / 1000.0))
