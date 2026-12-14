extends SceneTree
# M54g (ficha ruta/pasos/M54g_giro_animado.md): giro animado. Escritor APNG con imágenes sintéticas (firma, acTL, fcTL y
# fdAT con secuencia consecutiva, CRC32, primer fotograma) y Estudio real: secuencia de GIRO_FRAMES PNG con la proporción
# del formato y un APNG que Godot abre igual que 000.png.
# Uso: DISPLAY=:1 (ulimit -v 8000000; timeout 120 godot --path pruebas/godot -s probar_giro_animado.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')
# Que detecta el fallo: un CRC mal escrito en _put o un número de secuencia saltado -> fallan «CRC» o «secuencia».

const ENTER_FRAMES := 1200
const KNOWN_CRC := 0xCBF43926  # CRC32 de "123456789" (valor de prueba de la norma)
var failures := 0
var godot_dir := ProjectSettings.globalize_path("res://").path_join("../../godot").simplify_path()
var StudioPhoto: GDScript
var ApngWriter: GDScript
var main: Control


func _initialize() -> void:
	StudioPhoto = load(godot_dir.path_join("addons/creador/studio_photo.gd"))
	ApngWriter = load(godot_dir.path_join("addons/creador/apng_writer.gd"))
	check("CRC32 de la norma", ApngWriter.crc32("123456789".to_ascii_buffer()) == KNOWN_CRC)
	var frames: Array[Image] = []
	for i in 5:
		var image := Image.create(64, 40, false, Image.FORMAT_RGBA8)
		image.fill(Color(i / 4.0, 0.5, 1.0 - i / 4.0, 0.25 + i * 0.15))
		frames.append(image)
	var bytes: PackedByteArray = ApngWriter.encode(frames, StudioPhoto.GIRO_DELAY_MS)
	check_apng("sintético", bytes, 5, frames[0])
	var odd: Array[Image] = [frames[0], Image.create(10, 10, false, Image.FORMAT_RGBA8)]
	check("tamaños distintos -> vacío", ApngWriter.encode(odd, 100).is_empty())
	main = load(godot_dir.path_join("app/main.gd")).new()
	root.add_child(main)
	await process_frame
	if DisplayServer.get_name() == "headless":
		print("ERROR: esta prueba necesita ventana")
		quit(1)
		return
	main.select_tool("pose")  # IB.3: la herramienta Pose (antes, la pestaña Estudio)
	var waited := 0
	while not main.studio_panel.is_open() and waited < ENTER_FRAMES:
		await process_frame
		waited += 1
	check("entrar en el estudio", main.studio_panel.is_open())
	if main.studio_panel.is_open():
		for f in 3:
			await process_frame
		await _studio(main.studio_panel)
	main.select_tool("cuerpo")  # IB.3: salir de Pose
	main.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func _studio(panel) -> void:
	var folder := "user://giro_m54g"
	panel.set_format(4)  # 16:9
	var error: Error = await panel.studio.save_turn(folder, 1.0)
	check("save_turn", error == OK, str(error))
	var files := DirAccess.get_files_at(folder)
	var n: int = StudioPhoto.GIRO_FRAMES
	check("secuencia de %d PNG" % n, files.size() == n, str(files.size()))
	var size := Vector2i.ZERO
	for file in files:
		var image := Image.load_from_file(folder.path_join(file))
		size = image.get_size() if size == Vector2i.ZERO else size
		check("%s 16:9, mismo tamaño" % file, image.get_size() == size and _near(size, 16.0 / 9.0), str(image.get_size()))
	print("MEDIDA: giro %d vistas de %s, APNG %d bytes" % [n, size, FileAccess.get_file_as_bytes(folder + ".png").size()])
	check_apng("estudio", FileAccess.get_file_as_bytes(folder + ".png"), n, Image.load_from_file(folder.path_join("000.png")))
	for file in files:
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
	DirAccess.remove_absolute(folder + ".png")
	panel.set_format(0)


## Firma, acTL (num_frames, bucle infinito), CRC de cada fragmento, secuencia de fcTL/fdAT consecutiva desde 0, un fcTL
## por fotograma y Godot lo abre como el primer fotograma.
func check_apng(label: String, bytes: PackedByteArray, frames: int, first: Image) -> void:
	check("%s: firma PNG" % label, bytes.size() > 8 and bytes.slice(0, 8) == PackedByteArray(ApngWriter.SIGNATURE))
	var at := 8
	var bad_crc := 0
	var sequence: Array[int] = []
	var controls := 0
	var actl := []
	var types := []
	while at + 12 <= bytes.size():
		var length := _be(bytes, at)
		var type := bytes.slice(at + 4, at + 8).get_string_from_ascii()
		var data := bytes.slice(at + 8, at + 8 + length)
		types.append(type)
		var crc := (bytes[at + 8 + length] << 24) | (bytes[at + 9 + length] << 16) | (bytes[at + 10 + length] << 8) | bytes[at + 11 + length]
		if crc != ApngWriter.crc32(bytes.slice(at + 4, at + 8 + length)):
			bad_crc += 1
		if type == "acTL":
			actl = [_be(data, 0), _be(data, 4)]
		if type in ["fcTL", "fdAT"]:
			sequence.append(_be(data, 0))
		if type == "fcTL":
			controls += 1
		at += 12 + length
	check("%s: termina justo en IEND" % label, at == bytes.size() and types.back() == "IEND")
	check("%s: CRC32 correctos" % label, bad_crc == 0, "%d mal" % bad_crc)
	check("%s: acTL antes de IDAT, %d fotogramas, bucle infinito" % [label, frames],
		actl == [frames, 0] and types.find("acTL") < types.find("IDAT"), str(actl))
	check("%s: %d fcTL" % [label, frames], controls == frames, str(controls))
	var consecutive := true
	for i in sequence.size():
		consecutive = consecutive and sequence[i] == i
	check("%s: secuencia consecutiva" % label, consecutive and sequence.size() >= frames, str(sequence))
	var shown := Image.new()
	var loaded := shown.load_png_from_buffer(bytes)
	first = first.duplicate()
	first.convert(Image.FORMAT_RGBA8)
	shown.convert(Image.FORMAT_RGBA8)
	check("%s: Godot lo abre igual que el primer fotograma" % label, loaded == OK and shown.get_data() == first.get_data())


func _be(data: PackedByteArray, at: int) -> int:
	return (data[at] << 24) | (data[at + 1] << 16) | (data[at + 2] << 8) | data[at + 3]


func _near(size: Vector2i, ratio: float, slack := 1.0) -> bool:
	return absi(roundi(size.y * ratio) - size.x) <= slack or absi(roundi(size.x / ratio) - size.y) <= slack


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1
