extends SceneTree
# M54b (ficha ruta/pasos/M54b_capas_ora.md): el .ora de las capas (StudioPhoto.pack_ora y StudioView.save_layers_ora).
# Abre el zip con ZIPReader: «mimetype» primera entrada, sin comprimir y «image/openraster»; stack.xml válido con todas las
# capas; cada PNG, mergedimage y miniatura con el tamaño correcto. Con ventana (la parte del Estudio real).
# Uso: DISPLAY=:1 (ulimit -v 8000000; timeout 120 godot --path pruebas/godot -s probar_capas_ora.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')
# Que detecta el fallo: comprimir «mimetype» o ponerlo detrás de stack.xml en pack_ora -> falla «mimetype primero y sin comprimir».

const ENTER_FRAMES := 1200  # fotogramas como mucho esperando el horneado (como probar_capas_estudio)
const OUT := "user://m54b.ora"

var failures := 0
var godot_dir := ProjectSettings.globalize_path("res://").path_join("../../godot").simplify_path()
var StudioPhoto: GDScript
var main: Control


func _initialize() -> void:
	StudioPhoto = load(godot_dir.path_join("addons/creador/studio_photo.gd"))
	var layers := []
	for i in StudioPhoto.LAYERS.size():
		var image := Image.create(600, 300, false, Image.FORMAT_RGBA8)
		image.fill(Color(i / 6.0, 0.5, 0.2, 1.0 if i % 2 == 0 else 0.5))
		layers.append([StudioPhoto.LAYERS[i][0], image, i == 0 or i == 2])
	check("pack_ora sintético", StudioPhoto.pack_ora(layers, OUT) == OK)
	_check_ora(Vector2i(600, 300), "sintético")
	main = load(godot_dir.path_join("app/main.gd")).new()
	root.add_child(main)
	await process_frame
	if DisplayServer.get_name() == "headless":
		print("ERROR: esta prueba necesita ventana")
		quit(1)
		return
	main.select_tool("pose")  # IB.3: la herramienta Pose (antes, la pestaña Estudio)
	var frames := 0
	while not main.studio_panel.is_open() and frames < ENTER_FRAMES:
		await process_frame
		frames += 1
	check("entrar en el estudio", main.studio_panel.is_open())
	if main.studio_panel.is_open():
		for f in 3:
			await process_frame
		DirAccess.remove_absolute(OUT)
		var studio = main.studio_panel.studio
		check("save_layers_ora", await studio.save_layers_ora(OUT, 1.0) == OK)
		_check_ora(studio.last_size, "Estudio")
		check("sin PNG temporales", DirAccess.get_files_at("user://capas_tmp").is_empty())
	main.select_tool("cuerpo")  # IB.3: salir de Pose
	DirAccess.remove_absolute(OUT)
	main.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _png_size(reader: ZIPReader, name: String) -> Vector2i:
	var image := Image.new()
	if not reader.file_exists(name) or image.load_png_from_buffer(reader.read_file(name)) != OK:
		return Vector2i.ZERO
	return image.get_size()


func _check_ora(size: Vector2i, tag: String) -> void:
	var reader := ZIPReader.new()
	check("%s: abrir el zip" % tag, reader.open(OUT) == OK)
	var names := reader.get_files()
	# «sin comprimir»: en un zip sin compresión, el contenido va tal cual tras la cabecera local (30 + nombre bytes).
	var raw := FileAccess.get_file_as_bytes(OUT)
	var stored := raw.slice(0, 4) == PackedByteArray([0x50, 0x4B, 3, 4]) and raw.decode_u16(8) == 0 \
		and raw.slice(30 + 8, 30 + 8 + 16).get_string_from_ascii() == "image/openraster"
	check("%s: mimetype primero y sin comprimir" % tag, names.size() > 0 and names[0] == "mimetype" and stored,
		str(names.slice(0, 2)))
	check("%s: contenido de mimetype" % tag, reader.read_file("mimetype").get_string_from_ascii() == "image/openraster")
	var xml := XMLParser.new()
	check("%s: stack.xml válido" % tag, xml.open_buffer(reader.read_file("stack.xml")) == OK)
	var found := []
	var root_ok := false
	while xml.read() == OK:
		if xml.get_node_type() != XMLParser.NODE_ELEMENT:
			continue
		if xml.get_node_name() == "image":
			root_ok = xml.get_named_attribute_value_safe("w") == str(size.x) and xml.get_named_attribute_value_safe("h") == str(size.y)
		elif xml.get_node_name() == "layer":
			found.append(xml.get_named_attribute_value_safe("src"))
	check("%s: image con w y h" % tag, root_ok)
	check("%s: %d capas en stack.xml" % [tag, StudioPhoto.LAYERS.size()], found.size() == StudioPhoto.LAYERS.size(), str(found))
	for src: String in found:
		check("%s: %s del tamaño" % [tag, src], _png_size(reader, src) == size)
	check("%s: mergedimage del tamaño" % tag, _png_size(reader, "mergedimage.png") == size)
	var thumb := _png_size(reader, "Thumbnails/thumbnail.png")
	check("%s: miniatura <= %d" % [tag, StudioPhoto.ORA_THUMB], thumb != Vector2i.ZERO and maxi(thumb.x, thumb.y) <= StudioPhoto.ORA_THUMB, str(thumb))
	reader.close()
