extends SceneTree
# Paso M27 (ruta/pasos/M27_texturas_ropa.md): texturas de material (trama, rayado, escamas) en el shader de pieza.
# - Sin ventana: los 3 parámetros nuevos con su rango; los de serie, sin textura; to_shader; los shaders de pieza llevan el
#   código (MaterialPattern); el .glb (ZoneExport) sale igual con textura que sin ella.
# - Con ventana (--ventana): un cuadrado unlit mirando a la cámara varía con cada textura, distinto entre las tres; liso
#   sin textura y con fuerza 0. El editor de materiales cambia los 3 valores.
# Uso:
#   (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_texturas_ropa.gd 2>&1 | grep -E 'FALLO|RESULTADO|ERROR')
#   (ulimit -v 8000000; DISPLAY=:1 timeout 120 godot --path pruebas/godot -s probar_texturas_ropa.gd -- --ventana 2>&1 | grep -E 'FALLO|RESULTADO|ERROR|MEDIDA')
# Que detecta el fallo: en MaterialPattern.CODE, que mt_tone devuelva siempre 1.0 -> fallan las tres «varía».

const TEST_DIR := "user://prueba_texturas_ropa"
const VARIES := 0.03  # PROVISIONAL (M27): desviación mínima del rojo con textura (medido: 0,063 a 0,104)
const FLAT := 0.002  # PROVISIONAL (M27): desviación máxima sin textura (medido: 0,0000)
const DIFFERENT := 0.05  # PROVISIONAL (M27): diferencia media mínima entre dos texturas (medido: 0,089 a 0,141)

var repo: String
var failures := 0
var piece
var library


func _initialize() -> void:
	repo = ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	piece = load(repo.path_join("godot/addons/creador/piece_shader.gd"))
	library = load(repo.path_join("godot/addons/creador/material_library.gd")).new()
	library.builtin_path = repo.path_join("godot/addons/creador/materiales.json")
	library.user_dir = TEST_DIR
	_check(library.load_all().is_empty(), "los de serie se leen sin avisos")
	_check_parameters()
	_check_compose()
	_check_export()
	if "--ventana" in OS.get_cmdline_user_args():
		await _check_render()
		await _check_editor()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func _check_parameters() -> void:
	var p: Dictionary = library.parameters
	_check(p.get("textura", {}).get("max") == 3.0 and p.get("textura_fuerza", {}).get("max") == 1.0
		and p.get("textura_tamano", {}).get("max") == 1.0, "los 3 parámetros de la textura, con su rango", str(p.keys()))
	_check(library.ids().all(func(id: String) -> bool: return library.values(id)["textura"] == 0.0),
		"ningún material de serie lleva textura (no cambia su aspecto)")
	var none: Dictionary = library.to_shader(library.values("tela"))
	_check(none["zone_tex"] == 0.0 and none["zone_tex_strength"] == 0.0, "sin textura: tipo 0 y fuerza 0", str(none))
	var values: Dictionary = library.complete({"textura": 2.6, "textura_fuerza": 0.8, "textura_tamano": 1.0})
	var scales: Dictionary = library.to_shader(values)
	_check(scales["zone_tex"] == 3.0 and is_equal_approx(scales["zone_tex_strength"], 0.8)
		and is_equal_approx(scales["zone_tex_cell"], library.TEX_CELL_MAX), "to_shader: tipo redondeado, fuerza y celda", str(scales))
	_check(library.complete({"textura": 9.0})["textura"] == 3.0, "la textura se recorta a su rango")


func _check_compose() -> void:
	for variant: Array in [[true, false, false], [true, true, false], [false, false, false], [false, true, false], [true, false, true], [false, false, true]]:
		var code: String = piece.compose(variant[0], variant[1], variant[2])
		_check(code.contains("float mt_tone(") and code.contains("color *= mt_tone(int(round(zone_tex[zone_id]))")
			and code.contains("mt_normal = NORMAL;"), "el shader %s lleva la textura" % str(variant))


## El .glb: ZoneExport no lee la textura; el material glTF sale igual (sin imagen nueva).
func _check_export() -> void:
	var export = load(repo.path_join("godot/addons/creador/zone_export.gd"))
	var plain := _material(library.to_shader(library.values("metal")))
	var textured := _material(library.to_shader(library.complete({"metal": 0.9, "brillo_tamano": 0.1, "brillo_fuerza": 0.8,
		"borde": 0.1, "color": [0.75, 0.76, 0.78], "textura": 2.0, "textura_fuerza": 1.0})))
	var a: StandardMaterial3D = export.material(export.read(plain)[0], "a")
	var b: StandardMaterial3D = export.material(export.read(textured)[0], "b")
	_check(a.albedo_color == b.albedo_color and a.roughness == b.roughness and a.metallic == b.metallic
		and b.albedo_texture == null, ".glb: con textura sale el mismo material, sin imagen", "%s %s" % [a.albedo_color, b.albedo_color])


func _material(values: Dictionary) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = piece.get_shader(true)
	piece.init_zones(material, Color(0.75, 0.76, 0.78), true)
	for zone in piece.ZONES:
		piece.set_zone(material, zone, Color(0.75, 0.76, 0.78), values)
	return material


## Con ventana: cuadrado de 2 m mirando a la cámara (normal +z), 0,2 m a la vista, unlit, zona 0 roja.
func _check_render() -> void:
	var port := SubViewport.new()
	port.size = Vector2i(64, 64)
	port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(port)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 0.2
	camera.position.z = 3.0
	port.add_child(camera)
	var material := ShaderMaterial.new()
	material.shader = piece.get_shader(true)
	piece.init_zones(material, Color(1, 0, 0))
	material.set_shader_parameter("unlit", true)
	var mesh := MeshInstance3D.new()
	mesh.mesh = _quad()
	mesh.material_override = material
	port.add_child(mesh)
	var images := {}
	for kind in 4:
		images[kind] = await _render(port, material, {"textura": float(kind), "textura_fuerza": 1.0, "textura_tamano": 0.5})
		var spread := _spread(images[kind])
		print("  MEDIDA textura %d: desviación del rojo %.4f" % [kind, spread])
		if kind == 0:
			_check(spread < FLAT, "sin textura: color liso", "%.4f" % spread)
		else:
			_check(spread > VARIES, "%s: el color varía" % ["", "trama", "rayado", "escamas"][kind], "%.4f" % spread)
	for pair: Array in [[1, 2], [1, 3], [2, 3]]:
		var difference := _difference(images[pair[0]], images[pair[1]])
		print("  MEDIDA texturas %d y %d: diferencia %.4f" % [pair[0], pair[1], difference])
		_check(difference > DIFFERENT, "texturas %d y %d: distintas" % pair, "%.4f" % difference)
	var weak := _spread(await _render(port, material, {"textura": 3.0, "textura_fuerza": 0.0}))
	_check(weak < FLAT, "escamas con fuerza 0: color liso", "%.4f" % weak)
	material.shader = piece.get_shader(false)  # el clásico también
	var classic := _spread(await _render(port, material, {"textura": 1.0, "textura_fuerza": 1.0, "textura_tamano": 0.5}))
	print("  MEDIDA clásico %.4f" % classic)
	_check(classic > VARIES, "clásico: la trama varía", "%.4f" % classic)
	material.shader = piece.get_shader(true, true)  # la transparente (gasa con textura)
	var gauze := _spread(await _render(port, material, {"textura": 1.0, "textura_fuerza": 1.0, "textura_tamano": 0.5, "transparencia": 0.3}))
	print("  MEDIDA transparente %.4f" % gauze)
	_check(gauze > VARIES * 0.5, "transparente: la trama varía", "%.4f" % gauze)
	port.queue_free()


func _render(port: SubViewport, material: ShaderMaterial, values: Dictionary) -> Image:
	piece.set_zone(material, 0, Color(1, 0, 0), library.to_shader(library.complete(values)))
	for i in 6:
		await process_frame
	return port.get_texture().get_image()


## Desviación típica del rojo.
func _spread(image: Image) -> float:
	var values: Array[float] = []
	for y in image.get_height():
		for x in image.get_width():
			values.append(image.get_pixel(x, y).r)
	var mean: float = values.reduce(func(a: float, b: float) -> float: return a + b, 0.0) / values.size()
	var total := 0.0
	for value in values:
		total += (value - mean) * (value - mean)
	return sqrt(total / values.size())


## Diferencia media del rojo, píxel a píxel.
func _difference(a: Image, b: Image) -> float:
	var total := 0.0
	for y in a.get_height():
		for x in a.get_width():
			total += absf(a.get_pixel(x, y).r - b.get_pixel(x, y).r)
	return total / (a.get_width() * a.get_height())


## El editor de materiales: la lista y las dos barras cambian lo que se edita.
func _check_editor() -> void:
	var editor = load(repo.path_join("godot/app/material_editor.gd")).new()
	root.add_child(editor)
	editor.setup(library, null)
	editor.open("cuero")
	await process_frame
	var option: OptionButton = editor.controls.get("textura")
	_check(option != null and option.item_count == 4 and option.selected == 0, "editor: «Textura» con 4 opciones, en Ninguna")
	if option != null:
		option.select(3)
		option.item_selected.emit(3)
	editor.controls["textura_fuerza"].value = 0.7
	editor.controls["textura_tamano"].value = 0.4
	_check(editor.working["textura"] == 3.0 and is_equal_approx(editor.working["textura_fuerza"], 0.7)
		and is_equal_approx(editor.working["textura_tamano"], 0.4), "editor: los 3 controles cambian lo que se edita", str(editor.working))
	editor.select("cuero")
	_check(option != null and option.selected == 0, "editor: al volver a elegir el cuero, Ninguna")
	editor.queue_free()
	await process_frame


func _quad() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-1, -1, 0), Vector3(1, -1, 0), Vector3(1, 1, 0), Vector3(-1, 1, 0)])
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 2, 1, 0, 3, 2])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _check(ok: bool, text: String, detail := "") -> bool:
	print(("  bien  " if ok else "  FALLO ") + text + ("" if ok else " " + detail))
	if not ok:
		failures += 1
	return ok
