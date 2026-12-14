extends SceneTree
# Paso F27 (ruta/pasos/F27_tono_medio_cara.md): el ancho del tono medio (mid_gap; antes MID_GAP = 0,3 fijo en SL.4),
# en Acabado → Piel, tras «Tono medio».
# - Sin ventana: claves y valores de serie (0,3); la barra va tras «Tono medio» y llega al material; Restablecer vuelve
#   a 0,3; guardar y leer lo conserva; un preset viejo (sin él) abre con 0,3; el .tres lo lleva.
# - Con ventana, además: una esfera (cámara ortogonal, luz de lado, sin ambiente ni borde, tono medio entero). Con 0,3
#   la imagen es la misma que con la constante de antes; en la fila del centro, la distancia (en dot(N, L)) entre el
#   borde de la sombra y el de la luz alta es mid_gap.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_tono_medio.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA|ERROR')
#      (ulimit -v 8000000; timeout 120 godot --path pruebas/godot -s probar_tono_medio.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA|ERROR')
# Que detecta el fallo: en el bloque común de los tres shaders, «edge_from + mid_gap» → «edge_from + 0.3» (con
# ventana fallan las medidas de 0,15 y 0,5); quitar "mid_gap" de BodyMaterial.SKIN_START (fallan claves y guardar).

const SKIN := Color(0.96, 0.80, 0.70)
const SIZE := 256
const VIEW_SIZE := 2.2  # m que ve la cámara ortogonal (esfera de radio 1)
const GAPS := [0.15, 0.3, 0.5]
const NEAR_GAP := 0.02  # PROVISIONAL (F27): diferencia máxima entre el ancho medido y mid_gap (un píxel = 0,0086)

var failures := 0
var BodyMaterial: GDScript
var Preset: GDScript
var PresetFile: GDScript
var repo: String


func _initialize() -> void:
	repo = ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	BodyMaterial = load(repo.path_join("godot/addons/creador/body_material.gd"))
	Preset = load(repo.path_join("godot/addons/creador/preset.gd"))
	PresetFile = load(repo.path_join("godot/app/preset_file.gd"))
	_check_keys()
	var main: Control = load(repo.path_join("godot/app/main.gd")).new()
	root.add_child(main)
	await process_frame
	check("la vista carga sin error", main.body_view.error == "", main.body_view.error)
	if main.body_view.error == "":
		_check_panel(main.finish_panel, main.body_view)
		_check_saved(main.body_view)
		_check_export(main.body_view)
	main.free()
	if DisplayServer.get_name() != "headless":
		await _check_render()
	else:
		print("  (sin ventana: las medidas en la esfera se saltan)")
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _check_keys() -> void:
	check("de serie, 0,3 (el de SL.4)", BodyMaterial.SKIN_START.get("mid_gap") == 0.3
		and BodyMaterial.SOFT_DEFAULTS.get("mid_gap") == 0.3 and BodyMaterial.SKIN.get("mid_gap") == [0.0, 0.6])
	var code: String = BodyMaterial.SOFT_SHADER.code
	check("el shader anime tiene el uniform a 0,3 y ya no la constante", code.contains("uniform float mid_gap : hint_range(0.0, 0.6) = 0.3;")
		and not code.contains("MID_GAP"))


func _check_panel(panel, view) -> void:
	var mesh: MeshInstance3D = view.species.mesh
	view.set_anime_style(true)
	panel.refresh()
	var slider: HSlider = panel.skin_sliders.get("mid_gap")
	var mid: HSlider = panel.skin_sliders.get("mid_strength")
	var section: Control = panel.get_parent().get_parent().contents["estilo/Sombreado/sombreado"]  # IB.4
	check("la barra va en Estilo › Sombreado, justo tras «Tono medio», a 0,3", slider != null and mid != null
		and section.is_ancestor_of(slider) and slider.get_parent().get_parent() == mid.get_parent().get_parent()
		and slider.get_parent().get_index() == mid.get_parent().get_index() + 1 and is_equal_approx(slider.value, 0.3))
	if slider == null:
		return
	slider.value = 0.45
	var material := mesh.material_override as ShaderMaterial
	check("la barra llega al material", is_equal_approx(material.get_shader_parameter("mid_gap"), 0.45))
	panel.reset()
	check("Restablecer acabado vuelve a 0,3", material.get_shader_parameter("mid_gap") == 0.3 and is_equal_approx(slider.value, 0.3))


func _check_saved(view) -> void:
	var mesh: MeshInstance3D = view.species.mesh
	view.set_anime_style(true)
	BodyMaterial.set_skin(mesh, "mid_gap", 0.45)
	var text: String = PresetFile.to_text("prueba", view, {})
	var data: Dictionary = JSON.parse_string(text)
	BodyMaterial.set_skin(mesh, "mid_gap", 0.1)
	var loaded: Dictionary = Preset.from_text(text, view.SPECIES, view.species.sliders)
	Preset.apply_look(mesh, loaded)
	check("guardar y abrir conserva el ancho del tono medio", loaded["error"] == "" and data["piel"].get("mid_gap") == 0.45
		and BodyMaterial.get_skin(mesh)["mid_gap"] == 0.45, loaded["error"])
	data["piel"].erase("mid_gap")
	var old: Dictionary = Preset.from_dict(data, view.SPECIES, view.species.sliders)
	Preset.apply_look(mesh, old)
	check("un preset viejo (sin él) abre con 0,3", old["error"] == "" and BodyMaterial.get_skin(mesh)["mid_gap"] == 0.3, old["error"])


func _check_export(view) -> void:
	var mesh: MeshInstance3D = view.species.mesh
	BodyMaterial.set_skin(mesh, "mid_gap", 0.45)
	var copy: ShaderMaterial = BodyMaterial.standalone(mesh)
	var path := "user://probar_tono_medio.tres"
	var saved := ResourceSaver.save(copy, path)
	var text := FileAccess.get_file_as_string(path)
	DirAccess.remove_absolute(path)
	check("el .tres lleva el ancho del tono medio", saved == OK and copy.get_shader_parameter("mid_gap") == 0.45
		and text.contains("shader_parameter/mid_gap = 0.45"))
	BodyMaterial.set_skin(mesh, "mid_gap", 0.3)


## Con ventana: la esfera con el tono medio entero (mid_strength 1) y el borde fino (softness 0,01).
func _check_render() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(SIZE, SIZE)
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color.BLACK
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color.BLACK
	environment.ambient_light_energy = 0.0
	environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var world := WorldEnvironment.new()
	world.environment = environment
	viewport.add_child(world)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(0, 90, 0)  # va hacia -X: viene de +X, así dot(N, L) = x en la fila del centro
	viewport.add_child(light)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = VIEW_SIZE
	camera.position = Vector3(0, 0, 3)
	viewport.add_child(camera)
	var ball := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 256
	sphere.rings = 128
	ball.mesh = sphere
	viewport.add_child(ball)
	var material: ShaderMaterial = BodyMaterial.apply(ball, false, true)
	BodyMaterial.set_garment_visible(ball, false)  # sin color por vértice, COLOR = 1: sería prenda
	BodyMaterial.set_color(ball, "skin_color", SKIN)
	for key: String in ["ground_weight", "rim_strength"]:
		material.set_shader_parameter(key, 0.0)
	BodyMaterial.set_finish(ball, "softness", 0.01)
	BodyMaterial.set_skin(ball, "mid_strength", 1.0)
	var now := await _image(viewport)
	ball.material_override = _with_old_constant(material)
	var before := await _image(viewport)
	ball.material_override = material
	var same := now.get_data() == before.get_data()
	check("con 0,3, la misma imagen que con la constante de antes", same, "" if same else "%.1f/255" % _worst(now, before))
	for gap: float in GAPS:
		BodyMaterial.set_skin(ball, "mid_gap", gap)
		var measured := _measure(await _image(viewport), gap)
		check("con mid_gap %.2f, la luz alta empieza %.2f más allá del borde de la sombra" % [gap, gap],
			absf(measured - gap) <= NEAR_GAP, "medido %.4f" % measured)
		print("MEDIDA mid_gap %.2f: ancho medido %.4f (diferencia %.4f)" % [gap, measured, absf(measured - gap)])
	viewport.free()


## Una copia del material con el shader de antes: el de ahora con «const float mid_gap = 0.3» en vez del uniform.
func _with_old_constant(material: ShaderMaterial) -> ShaderMaterial:
	var shader := Shader.new()
	var lines: PackedStringArray = material.shader.code.split("\n")
	for i in lines.size():
		if lines[i].begins_with("uniform float mid_gap"):
			lines[i] = "const float mid_gap = 0.3;"
	shader.code = "\n".join(lines)
	var copy := ShaderMaterial.new()
	copy.shader = shader
	copy.next_pass = material.next_pass  # el contorno
	copy.render_priority = material.render_priority
	for uniform: Dictionary in material.shader.get_shader_uniform_list():
		var value: Variant = material.get_shader_parameter(uniform["name"])
		if value != null and uniform["name"] != "mid_gap":
			copy.set_shader_parameter(uniform["name"], value)
	return copy


func _image(viewport: SubViewport) -> Image:
	for i in 4:
		await process_frame
	var image := viewport.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	return image


## En la fila del centro: dónde cruza el brillo la mitad entre sombra y tono medio, y entre tono medio y luz (en x =
## dot(N, L)); el ancho es la diferencia. Los tres niveles se leen en la propia imagen, lejos de los bordes.
func _measure(image: Image, gap: float) -> float:
	var shadow := _bright(image, _column(-0.5))
	var middle := _bright(image, _column(0.05 + gap * 0.5))
	var high := _bright(image, _column(0.9))
	var low_at := _crossing(image, (shadow + middle) * 0.5)
	var high_at := _crossing(image, (middle + high) * 0.5)
	if not (shadow < middle and middle < high):
		print("  (niveles no crecientes: %.3f, %.3f, %.3f)" % [shadow, middle, high])
	return high_at - low_at


func _crossing(image: Image, level: float) -> float:
	for px in range(_column(-0.9), _column(0.95)):
		if _bright(image, px) >= level:
			return _x(px)
	return INF


func _column(x: float) -> int:
	return int(floor(x / VIEW_SIZE * SIZE + SIZE * 0.5))


func _x(px: int) -> float:
	return (px + 0.5 - SIZE * 0.5) * VIEW_SIZE / SIZE


func _bright(image: Image, px: int) -> float:
	var color := image.get_pixel(px, SIZE / 2)
	return color.r + color.g + color.b


func _worst(a: Image, b: Image) -> float:
	var worst := 0.0
	for y in SIZE:
		for x in SIZE:
			var p := a.get_pixel(x, y)
			var q := b.get_pixel(x, y)
			worst = maxf(worst, maxf(absf(p.r - q.r), maxf(absf(p.g - q.g), absf(p.b - q.b))))
	return worst * 255.0
