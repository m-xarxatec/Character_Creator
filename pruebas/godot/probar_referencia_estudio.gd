extends SceneTree
# M54e (ruta/pasos/M54e_referencia_fondo.md): imagen de referencia de fondo en el Estudio (StudioScene, studio_view.gd y
# la sección «Escena» del panel). Imágenes sintéticas creadas aquí, en user://m54e/.
# - Núcleo: carga PNG y JPG, mide el JPG por su cabecera, errores con su mensaje (no existe, no es imagen, demasiado
#   grande en PNG y en JPG, otra extensión), opacidad, capa encajada y quitar.
# - Estudio (con ventana): detrás del personaje, opacidad en la imagen, no sale en la foto ni en las capas por defecto y
#   sí al elegirlo (también en el .ora), quitar, y al salir se va y al volver vuelve.
# Uso: DISPLAY=:1 (ulimit -v 8000000; timeout 120 godot --path pruebas/godot -s probar_referencia_estudio.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')
# Que detecta el fallo: en StudioView._hide_reference, no ocultarla -> falla «la foto no la lleva por defecto».

const ENTER_FRAMES := 1200  # fotogramas como mucho esperando el horneado (como probar_capas_estudio)
const ALPHA_TOL := 0.03  # PROVISIONAL (M54e): alfa de la foto frente a la opacidad pedida (medido: 0,0000)
const COLOR_TOL := 0.02  # PROVISIONAL (M54e): el personaje igual con y sin referencia detrás (medido: 0,0000)
const OUT := "user://m54e"

var failures := 0
var godot_dir := ProjectSettings.globalize_path("res://").path_join("../../godot").simplify_path()
var StudioScene: GDScript
var main: Control
var studio
var panel


func _initialize() -> void:
	StudioScene = load(godot_dir.path_join("addons/creador/studio_scene.gd"))
	DirAccess.make_dir_recursive_absolute(OUT)
	_check_core()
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
	panel = main.studio_panel
	studio = panel.studio
	check("entrar en el estudio", panel.is_open())
	if panel.is_open():
		for f in 3:
			await process_frame
		await _check_studio()
	main.select_tool("cuerpo")  # IB.3: salir de Pose
	_clean(OUT)
	main.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _check_core() -> void:
	var red := Image.create_empty(64, 32, false, Image.FORMAT_RGBA8)
	red.fill(Color.RED)
	red.save_png(OUT.path_join("ref.png"))
	var blue := Image.create_empty(30, 50, false, Image.FORMAT_RGB8)
	blue.fill(Color.BLUE)
	blue.save_jpg(OUT.path_join("ref.jpg"))
	var wide := Image.create_empty(4097, 2, false, Image.FORMAT_RGB8)
	wide.save_png(OUT.path_join("grande.png"))
	wide.save_jpg(OUT.path_join("grande.jpg"))
	var text := FileAccess.open(OUT.path_join("texto.png"), FileAccess.WRITE)
	text.store_string("esto no es una imagen, solo texto para la prueba")
	text.close()
	var scene = StudioScene.new()
	var jpg_bytes := FileAccess.get_file_as_bytes(OUT.path_join("ref.jpg"))
	check("mide el JPG por su cabecera", StudioScene._jpg_size(jpg_bytes) == Vector2i(30, 50),
		str(StudioScene._jpg_size(jpg_bytes)))
	check("carga un PNG", scene.load_reference(OUT.path_join("ref.png")) == ""
		and scene.reference["image"].get_size() == Vector2i(64, 32))
	check("carga un JPG", scene.load_reference(OUT.path_join("ref.jpg")) == ""
		and scene.reference["image"].get_size() == Vector2i(30, 50))
	var errors := {
		"no existe": [OUT.path_join("no_existe.png"), "No se pudo abrir"],
		"no es imagen": [OUT.path_join("texto.png"), "no es una imagen PNG o JPG"],
		"PNG demasiado grande": [OUT.path_join("grande.png"), "máximo es 4096 px"],
		"JPG demasiado grande": [OUT.path_join("grande.jpg"), "máximo es 4096 px"],
		"otra extensión": [OUT.path_join("ref.gif"), "Solo se admiten"],
	}
	for label: String in errors:
		var message: String = scene.load_reference(errors[label][0])
		check("error con su mensaje: " + label, message.contains(errors[label][1]), message)
	check("un error no quita la que había", scene.reference["image"].get_size() == Vector2i(30, 50))
	scene.set_reference_opacity(1.7)
	check("opacidad entre 0 y 1", scene.reference["opacity"] == 1.0)
	scene.load_reference(OUT.path_join("ref.png"))
	var layer: Image = scene.reference_layer(Vector2i(100, 100))
	check("capa: encajada entera y centrada", layer.get_size() == Vector2i(100, 100) and layer.get_pixel(50, 10).a == 0.0
		and layer.get_pixel(50, 50).is_equal_approx(Color.RED) and layer.get_pixel(1, 30).is_equal_approx(Color.RED),
		"%s %s" % [layer.get_pixel(50, 10), layer.get_pixel(50, 50)])
	scene.clear_reference()
	check("quitar", scene.reference["image"] == null)


func _check_studio() -> void:
	var size: Vector2i = studio.view.viewport.size
	var red := Image.create_empty(maxi(size.x / 4, 1), maxi(size.y / 4, 1), false, Image.FORMAT_RGBA8)  # misma forma
	red.fill(Color.RED)
	red.save_png(OUT.path_join("vista.png"))
	check("panel: mensaje de error", panel.load_reference(OUT.path_join("texto.png")) != ""
		and panel.status.text.begins_with("No se pudo poner la imagen"), panel.status.text)
	var plain: Image = await studio.render_image(1.0)
	check("panel: carga la referencia", panel.load_reference(OUT.path_join("vista.png")) == ""
		and studio.scene.reference_node != null and studio.scene.reference_node.get_parent().name == "escena_estudio")
	panel.set_reference_opacity(1.0)
	var hidden: Image = await studio.render_image(1.0)
	var spot := _corner(plain)
	var body := _body(plain)
	check("la foto no la lleva por defecto", hidden.get_pixelv(spot).a == 0.0, str(hidden.get_pixelv(spot)))
	check("después de la foto se sigue viendo", studio.scene.reference_node.visible)
	panel.set_reference_in_photo(true)
	var shown: Image = await studio.render_image(1.0)
	check("con «Sale en la foto», sí", shown.get_pixelv(spot).is_equal_approx(Color.RED), str(shown.get_pixelv(spot)))
	var gap := _gap(plain.get_pixelv(body), shown.get_pixelv(body))
	print("  MEDIDA M54e: diferencia del personaje con la referencia detrás %.4f" % gap)
	check("queda detrás del personaje", gap < COLOR_TOL, "%s %s" % [plain.get_pixelv(body), shown.get_pixelv(body)])
	panel.set_reference_opacity(0.4)
	var half: Image = await studio.render_image(2.0)
	var alpha := half.get_pixelv(spot * 2).a
	print("  MEDIDA M54e: alfa de la foto con opacidad 0,4: %.4f" % alpha)
	check("opacidad aplicada (foto 2×)", absf(alpha - 0.4) < ALPHA_TOL, str(alpha))
	await _check_layers()
	panel.clear_reference()
	var cleared: Image = await studio.render_image(1.0)
	check("quitar: ya no está", studio.scene.reference_node == null and cleared.get_pixelv(spot).a == 0.0)
	panel.load_reference(OUT.path_join("vista.png"))
	var view: SubViewportContainer = studio.view
	studio.leave()
	check("al salir se va", view.viewport.find_children("referencia", "", true, false).is_empty())
	check("entra otra vez", studio.enter(view) == OK)
	panel._on_entered(OK)
	check("al volver, vuelve", studio.scene.reference_node != null and studio.scene.reference_node.is_inside_tree())
	panel.clear_reference()
	panel.set_reference_in_photo(false)


func _check_layers() -> void:
	panel.set_reference_in_photo(false)
	var folder := OUT.path_join("capas")
	check("capas sin la referencia por defecto", await studio.save_layers(folder, 1.0) == OK
		and not FileAccess.file_exists(folder.path_join("0_referencia.png")))
	_clean(folder)
	panel.set_reference_in_photo(true)
	check("capas con la referencia si se elige", await studio.save_layers(folder, 1.0) == OK
		and FileAccess.file_exists(folder.path_join("0_referencia.png")))
	var color := Image.load_from_file(folder.path_join("1_color.png"))
	var below := Image.load_from_file(folder.path_join("0_referencia.png"))
	check("la capa de la referencia mide lo mismo", below != null and color != null and below.get_size() == color.get_size())
	_clean(folder)
	var ora := OUT.path_join("capas.ora")
	var saved: Error = await studio.save_layers_ora(ora, 1.0)
	var stack := _ora_stack(ora)
	check("el .ora la lleva, abajo y visible", saved == OK and stack.find("name=\"referencia\"") > stack.find("name=\"color\"")
		and stack.find("name=\"color\"") > 0 and stack.contains("name=\"referencia\" src=\"data/1_referencia.png\" visibility=\"visible\""),
		stack.right(200))
	DirAccess.remove_absolute(ora)


static func _ora_stack(path: String) -> String:
	var zip := ZIPReader.new()
	if zip.open(path) != OK:
		return ""
	var text := zip.read_file("stack.xml").get_string_from_utf8()
	zip.close()
	return text


## Un píxel transparente cerca de una esquina de la foto sin referencia.
static func _corner(image: Image) -> Vector2i:
	for at: Vector2i in [Vector2i(4, 4), Vector2i(image.get_width() - 5, 4), Vector2i(4, image.get_height() - 5)]:
		if image.get_pixelv(at).a == 0.0:
			return at
	return Vector2i(4, 4)


## El píxel opaco más cerca del centro (el personaje).
static func _body(image: Image) -> Vector2i:
	var center := image.get_size() / 2
	for radius in range(0, mini(center.x, center.y), 2):
		for at: Vector2i in [center + Vector2i(radius, 0), center - Vector2i(radius, 0), center + Vector2i(0, radius)]:
			if image.get_pixelv(at).a == 1.0:
				return at
	return center


static func _gap(a: Color, b: Color) -> float:
	return maxf(maxf(absf(a.r - b.r), absf(a.g - b.g)), maxf(absf(a.b - b.b), absf(a.a - b.a)))


static func _clean(folder: String) -> void:
	for name: String in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(name))
	for sub: String in DirAccess.get_directories_at(folder):
		_clean(folder.path_join(sub))
	DirAccess.remove_absolute(folder)
