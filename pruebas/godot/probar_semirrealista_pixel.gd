extends SceneTree
# M32 (ficha ruta/pasos/M32_estilos_semirrealista_pixel.md): el estilo semirrealista (menos bandas que el anime, se
# exporta, entra en Deshacer) y el dibujo «Pixel art» del estudio (bloques iguales, paleta corta; el .glb y el .tres no
# cambian). Con ventana.
# Uso: (ulimit -v 8000000; DISPLAY=:1 timeout 300 godot --path pruebas/godot -s probar_semirrealista_pixel.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')
# Que detecta el fallo: semirrealista.json con "softness": 0.0 -> falla «menos bandas»; en StudioPhoto.pixelate,
# steps = 255.0 -> fallan «paleta»; en StudioView._show_pixel, StyleLibrary.use(view.species.mesh, "semirrealista") -> falla
# «.glb igual».

const ENTER_FRAMES := 1200  # fotogramas como mucho esperando el horneado (como probar_foto_estudio)
const SPHERE_PX := 128
const OUT := "user://m32"

var failures := 0
var godot_dir := ProjectSettings.globalize_path("res://").path_join("../../godot").simplify_path()
var BodyMaterial: GDScript
var StyleLibrary: GDScript
var StudioPhoto: GDScript
var main: Control


func _initialize() -> void:
	main = load(godot_dir.path_join("app/main.gd")).new()
	root.add_child(main)
	await process_frame
	if DisplayServer.get_name() == "headless":
		print("ERROR: esta prueba necesita ventana")
		quit(1)
		return
	BodyMaterial = load(godot_dir.path_join("addons/creador/body_material.gd"))
	StyleLibrary = load(godot_dir.path_join("addons/creador/style_library.gd"))
	StudioPhoto = load(godot_dir.path_join("addons/creador/studio_photo.gd"))
	DirAccess.make_dir_recursive_absolute(OUT)
	_check_style()
	await _check_bands()
	_check_export_and_undo()
	_check_pixelate()
	await _check_studio()
	for name: String in DirAccess.get_files_at(OUT):
		DirAccess.remove_absolute(OUT.path_join(name))
	main.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _check_style() -> void:
	var semi: Dictionary = StyleLibrary.read("semirrealista")
	var anime: Dictionary = StyleLibrary.read("anime")
	check("semirrealista: se lee sin error", semi["error"] == "", semi["error"])
	if semi["error"] != "":
		return
	check("semirrealista: sombreado toon_soft (piel, maquillaje y .glb como el anime)", semi["soft"])
	check("semirrealista: borde de sombra más suave y contorno más fino que el anime",
		semi["acabado"]["softness"] > anime["acabado"]["softness"] and semi["acabado"]["width_px"] < anime["acabado"]["width_px"],
		"%s %s" % [semi["acabado"], anime["acabado"]])


## Esfera con luz de lado: en la fila central, el anime pasa de luz a sombra de golpe y el semirrealista poco a poco.
func _check_bands() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(SPHERE_PX, SPHERE_PX)
	view.own_world_3d = true
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var camera := Camera3D.new()
	camera.position = Vector3(0, 0, 4)
	camera.fov = 16.0
	view.add_child(camera)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(0, 90, 0)
	view.add_child(light)
	var sphere := MeshInstance3D.new()
	sphere.mesh = SphereMesh.new()
	view.add_child(sphere)
	var measures := {}
	for id: String in ["anime", "semirrealista"]:
		BodyMaterial.apply(sphere, false, true)
		check("%s: se pone en la esfera" % id, StyleLibrary.use(sphere, id) == "")
		BodyMaterial.set_outline_width(sphere, 0.0)
		BodyMaterial.set_garment_visible(sphere, false)
		for i in 4:
			await process_frame
		var image := view.get_texture().get_image()
		image.convert(Image.FORMAT_RGBA8)
		measures[id] = _transition(image)
		print("  MEDIDA M32 %s: transición %d px, salto máximo %d/255" % [id, measures[id][0], measures[id][1]])
	check("menos bandas: transición luz-sombra más ancha que en el anime", measures["semirrealista"][0] > measures["anime"][0])
	check("menos bandas: salto entre píxeles vecinos menor que en el anime", measures["semirrealista"][1] < measures["anime"][1])
	view.free()


## [px de la fila central entre el 10 y el 90 % de la luminancia, salto máximo entre vecinos (/255)], en el 15-85 %
## de lo opaco (sin el rim del borde).
func _transition(image: Image) -> Array:
	var y := SPHERE_PX / 2
	var first := -1
	var last := -1
	for x in SPHERE_PX:
		if image.get_pixel(x, y).a > 0.5:
			first = x if first < 0 else first
			last = x
	var span := last - first
	var values: Array[float] = []
	for x in range(first + roundi(span * 0.15), first + roundi(span * 0.85) + 1):
		values.append(image.get_pixel(x, y).get_luminance() * 255.0)
	var low: float = values.min()
	var high: float = values.max()
	var wide := 0
	var jump := 0.0
	for i in values.size():
		if values[i] > low + 0.1 * (high - low) and values[i] < low + 0.9 * (high - low):
			wide += 1
		if i > 0:
			jump = maxf(jump, absf(values[i] - values[i - 1]))
	return [wide, roundi(jump)]


func _check_export_and_undo() -> void:
	var panel = main.finish_panel
	var editor = main.editor
	var mesh: MeshInstance3D = main.body_view.species.mesh
	var before: String = BodyMaterial.style_id(mesh)
	panel.set_style("semirrealista")
	check("Acabado: se elige semirrealista", BodyMaterial.style_id(mesh) == "semirrealista", BodyMaterial.style_id(mesh))
	var path := OUT.path_join("semi.glb")
	check("semirrealista: se exporta el .glb", main.body_view.export_glb(path) == OK)
	var toon: Variant = load(path.get_basename() + ".tres") if FileAccess.file_exists(path.get_basename() + ".tres") else null
	check("semirrealista: el .tres lleva su borde de sombra (0,5)",
		toon is ShaderMaterial and is_equal_approx(toon.get_shader_parameter("softness"), 0.5),
		str(toon.get_shader_parameter("softness")) if toon is ShaderMaterial else "sin .tres")
	editor.undo()
	check("deshacer: vuelve al estilo de antes", BodyMaterial.style_id(mesh) == before, BodyMaterial.style_id(mesh))
	editor.redo()
	check("rehacer: semirrealista otra vez", BodyMaterial.style_id(mesh) == "semirrealista", BodyMaterial.style_id(mesh))
	editor.undo()


## Una imagen de prueba (degradado con ruido y un hueco transparente) pasada a pixel art.
func _check_pixelate() -> void:
	var image := Image.create_empty(66, 50, false, Image.FORMAT_RGBA8)
	var noise := RandomNumberGenerator.new()
	noise.seed = 32
	for y in 50:
		for x in 66:
			var alpha := 0.0 if x < 10 else (0.4 if x < 14 else 1.0)
			image.set_pixel(x, y, Color(x / 66.0, y / 50.0, noise.randf(), alpha))
	var pixel: Image = StudioPhoto.pixelate(image, 4, StudioPhoto.PIXEL_LEVELS)
	check("pixelate: mismo tamaño", pixel.get_size() == image.get_size(), str(pixel.get_size()))
	_check_pixel_image("pixelate", pixel, 4)


## Cada bloque de un color, paleta de PIXEL_LEVELS³ como mucho y alfa 0 o 255. Devuelve los colores distintos.
func _check_pixel_image(label: String, image: Image, block: int) -> int:
	image.convert(Image.FORMAT_RGBA8)
	var mixed := 0
	var alpha_bad := 0
	var off_level := 0
	var level_step: int = 255 / (StudioPhoto.PIXEL_LEVELS - 1)  # 51: los niveles 0, 51, 102…
	for y in image.get_height():
		for x in image.get_width():
			var c := image.get_pixel(x, y)
			if c != image.get_pixel(x - x % block, y - y % block):
				mixed += 1
			if c.a8 != 0 and c.a8 != 255:
				alpha_bad += 1
			if c.r8 % level_step or c.g8 % level_step or c.b8 % level_step:
				off_level += 1
	var colors := _colors(image)
	var limit: int = StudioPhoto.PIXEL_LEVELS ** 3 + 1  # + el transparente
	check("%s: cada bloque de %d px de un solo color" % [label, block], mixed == 0, "%d px distintos" % mixed)
	check("%s: paleta de %d colores como mucho" % [label, limit], colors <= limit, "%d colores" % colors)
	check("%s: alfa 0 o 255" % label, alpha_bad == 0, "%d px" % alpha_bad)
	check("%s: paleta, cada canal en uno de los %d niveles" % [label, StudioPhoto.PIXEL_LEVELS], off_level == 0, "%d px" % off_level)
	return colors


func _colors(image: Image) -> int:
	var seen := {}
	for y in image.get_height():
		for x in image.get_width():
			seen[image.get_pixel(x, y).to_rgba32()] = true
	return seen.size()


## En el estudio: «Pixel art» pixela la vista y el PNG, y el .glb y el .tres salen iguales byte a byte.
func _check_studio() -> void:
	var view = main.body_view
	var before_glb := OUT.path_join("antes.glb")
	check("exportar antes del estudio", view.export_glb(before_glb) == OK)
	main.select_tool("pose")  # IB.3: la herramienta Pose (antes, la pestaña Estudio)
	var frames := 0
	while not main.studio_panel.is_open() and frames < ENTER_FRAMES:
		await process_frame
		frames += 1
	check("entrar en el estudio", main.studio_panel.is_open())
	if not main.studio_panel.is_open():
		return
	var studio = main.studio_panel.studio
	for f in 3:
		await process_frame
	var normal: Image = await studio.render_image()
	check("modo pixel", studio.set_draw_mode("pixel"))
	check("pixel: la capa encima de la vista y la vista sin su dibujo",
		studio.pixel_view != null and studio.pixel_view.get_parent() == view and view.self_modulate.a == 0.0)
	var pixel: Image = await studio.render_image()
	var colors := _check_pixel_image("PNG en pixel art", pixel, StudioPhoto.PIXEL_BLOCK)
	var normal_colors := _colors(normal)
	print("  MEDIDA M32: colores del PNG normal %d, en pixel art %d" % [normal_colors, colors])
	check("PNG en pixel art: menos colores que en Normal", colors < normal_colors)
	var big: Image = await studio.render_image(2.0)
	_check_pixel_image("PNG a 2× en pixel art", big, StudioPhoto.PIXEL_BLOCK * 2)
	var during_glb := OUT.path_join("durante.glb")
	check("exportar con «Pixel art» puesto", view.export_glb(during_glb) == OK)
	var a := FileAccess.get_file_as_bytes(before_glb)
	var b := FileAccess.get_file_as_bytes(during_glb)
	check(".glb igual byte a byte con «Pixel art»", not a.is_empty() and a == b, "%d y %d bytes" % [a.size(), b.size()])
	var tres_a := _without_ids(FileAccess.get_file_as_string(before_glb.get_basename() + ".tres"))
	var tres_b := _without_ids(FileAccess.get_file_as_string(during_glb.get_basename() + ".tres"))
	check(".tres igual con «Pixel art» (los id internos, que Godot sortea al guardar, por su orden)",
		tres_a != "" and tres_a == tres_b, "%d y %d caracteres" % [tres_a.length(), tres_b.length()])
	studio.set_draw_mode("normal")
	check("Normal: sin capa y la vista dibuja otra vez", studio.pixel_view == null and view.self_modulate.a == 1.0)
	studio.set_draw_mode("pixel")
	main.select_tool("cuerpo")  # IB.3: salir de Pose
	check("al salir: sin capa", studio.pixel_view == null and view.self_modulate.a == 1.0)
	studio.set_draw_mode("normal")


## El texto del .tres con cada id de sub_resource cambiado por su orden de aparición (Godot los sortea en cada guardado).
func _without_ids(text: String) -> String:
	var ids := RegEx.create_from_string("id=\"([^\"]+)\"")
	var order := 0
	for found: RegExMatch in ids.search_all(text):
		text = text.replace("\"%s\"" % found.get_string(1), "\"#%d\"" % order)
		order += 1
	return text
