extends SceneTree
# Paso M9 (ruta/pasos/M9_contorno_zona.md): contorno por zona. En una esfera, el grosor (px) y el color de cada zona
# (cara: A de skin_zones = 0; manos: región 8 de skin_regions; base: el resto) y el máximo en mm (adelgaza al alejarse).
# En el cuerpo real (vista del editor, anime y clásico): píxeles de línea en la mano (de lejos y de cerca), en la cara y
# en el torso, con zonas neutras (como antes de M9) y con las del estilo. Además: los .json de serie = las constantes,
# los rotos dan error, el pelo usa su zona y el .tres lleva las zonas y sus mapas. Con ventana.
# Uso: (ulimit -v 4000000; timeout 900 godot --path pruebas/godot -s probar_contorno_zona.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA|ERROR')
# Control negativo: -- --outline=<copia de outline.gdshader> (solo la esfera). Detecta: quitar el máximo en mm
# (`return px;` en capped) y quitar la máscara de manos (`float hand = 0.0;`).

const SIZE := 128
const WIDTH := 10.0  # px de la línea en la esfera
const RADIUS := 0.1  # m
const NEAR := 0.8  # m de la cámara a la esfera
const FOV := 30.0
const MAX_MM := 20.0
const PIXEL := 1.0  # px de tolerancia al medir un grosor en la esfera (rasterizado) # PROVISIONAL
const HAND_REGION := 8
const CELL := Vector2i(420, 560)
const SHOTS := {  # [objetivo: hueso o punto, distancia m, yaw, pitch]
	"mano lejos": ["LeftMiddleProximal", 4.0, 0.0, 30.0], "mano cerca": ["LeftMiddleProximal", 0.5, 0.0, 30.0],
	"cara": [Vector3(0, 1.55, 0), 1.25, 25.0, 4.0], "torso": [Vector3(0, 1.2, 0), 4.0, 0.0, 0.0]}
const HALF := {"mano lejos": 0.12, "mano cerca": 0.12, "cara": 0.14, "torso": 0.18}  # m: medio lado del recuadro medido

var repo: String
var body_material
var style_library
var outline_shader: Shader
var view
var failures := 0


func _initialize() -> void:
	repo = ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	root.size = Vector2i(120, 90)
	_run()


func _run() -> void:
	body_material = load(repo.path_join("godot/addons/creador/body_material.gd"))
	style_library = load(repo.path_join("godot/addons/creador/style_library.gd"))
	outline_shader = body_material.OUTLINE_SHADER
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--outline="):
			outline_shader = Shader.new()
			outline_shader.code = FileAccess.get_file_as_string(argument.trim_prefix("--outline="))
	print("MEDIDA renderizador: ", RenderingServer.get_current_rendering_method())
	await _check_sphere()
	_check_files()
	await _check_body()
	print("RESULTADO: TODO BIEN" if failures == 0 else "RESULTADO: %d FALLOS" % failures)
	quit(0 if failures == 0 else 1)


# --- Esfera ---

## Imagen de la esfera (toon, con o sin línea). face: A del mapa de zonas; region: id de regiones (null: sin mapa).
func _sphere(params: Dictionary, face: Variant = null, region: Variant = null, distance := NEAR, line := true) -> Image:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(SIZE, SIZE)
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var camera := Camera3D.new()
	camera.position = Vector3(0, 0, distance)
	camera.fov = FOV
	viewport.add_child(camera)
	var sphere := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = RADIUS
	mesh.height = RADIUS * 2.0
	sphere.mesh = mesh
	var material := ShaderMaterial.new()
	material.shader = body_material.SHADER
	for name: String in body_material.DEFAULTS:
		material.set_shader_parameter(name, body_material.DEFAULTS[name])
	material.set_shader_parameter("unlit", true)
	var outline := ShaderMaterial.new()
	outline.shader = outline_shader
	for name: String in body_material.OUTLINE_DEFAULTS:
		outline.set_shader_parameter(name, body_material.OUTLINE_DEFAULTS[name])
	outline.set_shader_parameter("width_px", WIDTH)
	if face != null:
		outline.set_shader_parameter("skin_zones", _texture(Color(0, 0, 0, face)))
	if region != null:
		outline.set_shader_parameter("skin_regions", _texture(Color(region * 25 / 255.0, 0, 0, 1)))
	for name: String in params:
		outline.set_shader_parameter(name, params[name])
	material.next_pass = outline if line else null
	sphere.material_override = material
	viewport.add_child(sphere)
	for i in 4:
		await process_frame
	var shot := viewport.get_texture().get_image()
	shot.convert(Image.FORMAT_RGBA8)
	viewport.queue_free()
	await process_frame
	return shot


func _texture(color: Color) -> ImageTexture:
	var image := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	image.fill(color)
	return ImageTexture.create_from_image(image)


## Píxeles opacos de la fila central.
func _row_width(image: Image) -> int:
	var count := 0
	for x in SIZE:
		count += 1 if image.get_pixel(x, SIZE / 2).a > 0.5 else 0
	return count


## Grosor de la línea (px a cada lado): ancho con línea menos ancho sin línea, entre 2.
func _width(params: Dictionary, face: Variant = null, region: Variant = null, distance := NEAR) -> float:
	var with_line := _row_width(await _sphere(params, face, region, distance))
	var without := _row_width(await _sphere(params, face, region, distance, false))
	return (with_line - without) / 2.0


## Píxeles por metro de la cámara a la profundidad del borde de la esfera (el del shader: P[1][1] × alto / 2 / w).
func _px_per_m(distance: float) -> float:
	return 1.0 / tan(deg_to_rad(FOV / 2.0)) * SIZE / 2.0 / (distance - RADIUS * RADIUS / distance)


func _check_sphere() -> void:
	var neutral: float = await _width({})
	var face: float = await _width({"face_scale": 0.5}, 0.0)
	var face_line: float = await _width({"face_scale": 0.5, "face_line": 0.5}, 0.0)
	var not_face: float = await _width({"face_scale": 0.5}, 1.0)
	var hand: float = await _width({"hand_scale": 0.5}, null, HAND_REGION)
	var arm: float = await _width({"hand_scale": 0.5}, null, 7)
	var no_map: float = await _width({"hand_scale": 0.5, "face_scale": 0.5})
	var base: float = await _width({"base_scale": 0.5}, null, 7)
	print("MEDIDA esfera (px; línea de %.0f): neutra %.1f, cara ×0,5 %.1f, cara ×0,5 y face_line 0,5 %.1f, fuera de la cara %.1f, manos ×0,5 %.1f, brazo %.1f, sin mapas %.1f, base ×0,5 %.1f"
		% [WIDTH, neutral, face, face_line, not_face, hand, arm, no_map, base])
	_near("neutra: el grosor de siempre", neutral, WIDTH)
	_near("cara: × face_scale", face, WIDTH * 0.5)
	_near("cara: × face_scale × face_line (la barra de siempre sigue)", face_line, WIDTH * 0.25)
	_near("fuera de la cara: sin cambio", not_face, WIDTH)
	_near("manos (región 8): × hand_scale", hand, WIDTH * 0.5)
	_near("otra región (7, brazos): sin cambio", arm, WIDTH)
	_near("sin mapas: sin cambio", no_map, WIDTH)
	_near("base: × base_scale", base, WIDTH * 0.5)
	var capped_near: float = await _width({"hand_max_mm": MAX_MM}, null, HAND_REGION)
	var capped_far: float = await _width({"hand_max_mm": MAX_MM}, null, HAND_REGION, NEAR * 2.0)
	var free_far: float = await _width({}, null, HAND_REGION, NEAR * 2.0)
	var expected_near := MAX_MM * 0.001 * _px_per_m(NEAR)
	var expected_far := MAX_MM * 0.001 * _px_per_m(NEAR * 2.0)
	print("MEDIDA máximo %.0f mm: a %.1f m %.1f px (calculado %.2f), a %.1f m %.1f px (calculado %.2f); sin máximo a %.1f m %.1f px"
		% [MAX_MM, NEAR, capped_near, expected_near, NEAR * 2.0, capped_far, expected_far, NEAR * 2.0, free_far])
	_near("máximo en mm: de cerca, los mm pasados a píxeles", capped_near, expected_near)
	_near("máximo en mm: al doble de distancia, la mitad (adelgaza al alejarse)", capped_far, expected_far)
	_near("sin máximo: el mismo grosor en píxeles de lejos", free_far, WIDTH)
	var colors := {"face_color": Color(1, 0, 0), "hand_color": Color(0, 1, 0), "outline_color": Color(0, 0, 1)}
	var bare := await _sphere({}, null, null, NEAR, false)
	var edge := 0
	for x in SIZE:
		edge = x if bare.get_pixel(x, SIZE / 2).a > 0.5 else edge
	var x_line := edge + int(WIDTH / 2.0)
	var on_face := (await _sphere(colors, 0.0, 7)).get_pixel(x_line, SIZE / 2)
	var on_hand := (await _sphere(colors, 1.0, HAND_REGION)).get_pixel(x_line, SIZE / 2)
	var on_base := (await _sphere(colors, 1.0, 7)).get_pixel(x_line, SIZE / 2)
	print("MEDIDA color de la línea: cara %s, manos %s, base %s" % [_bytes(on_face), _bytes(on_hand), _bytes(on_base)])
	_check(on_face.r > 0.9 and on_face.g < 0.1 and on_face.b < 0.1, "cara: su color (face_color)")
	_check(on_hand.g > 0.9 and on_hand.r < 0.1 and on_hand.b < 0.1, "manos: su color (hand_color)")
	_check(on_base.b > 0.9 and on_base.r < 0.1 and on_base.g < 0.1, "base: outline_color")


# --- Archivos de estilo ---

func _check_files() -> void:
	var color: Color = body_material.OUTLINE_DEFAULTS["outline_color"]
	for id: String in ["anime", "clasico"]:
		var style: Dictionary = style_library.read(id)
		var constants: Dictionary = body_material.SOFT_LINE_ZONES if id == "anime" else body_material.CLASSIC_LINE_ZONES
		_check(style["error"] == "" and style["zonas_contorno"] == body_material.line_zones(constants, color),
			"%s.json: sus zonas son las de BodyMaterial (%s)" % [id, style.get("zonas_contorno", style["error"])])
	var temp := OS.get_user_data_dir().path_join("prueba_contorno_zona")
	DirAccess.make_dir_recursive_absolute(temp)
	var anime: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(
		repo.path_join("godot/addons/creador/estilos/anime.json")))
	var plain := anime.duplicate(true)
	plain["contorno"].erase("zonas")
	var files := {"sin_zonas": plain, "roto_zona": _zones(anime, {"pies": {"grosor": 0.5}}),
		"roto_clave": _zones(anime, {"cara": {"grueso": 0.5}}), "roto_grosor": _zones(anime, {"manos": {"grosor": 9}}),
		"roto_mm": _zones(anime, {"manos": {"max_mm": -1}}), "roto_color": _zones(anime, {"pelo": {"color": [2, 0, 0]}}),
		"roto_tipo": _zones(anime, [1, 2])}
	for name: String in files:
		var file := FileAccess.open(temp.path_join(name + ".json"), FileAccess.WRITE)
		file.store_string(JSON.stringify(files[name], "\t"))
		file.close()
	style_library.folder = temp
	var neutral: Dictionary = style_library.read("sin_zonas")
	_check(neutral["error"] == "" and neutral["zonas_contorno"] == body_material.line_zones({}, color),
		"sin «zonas»: vale y sale neutro (mismo formato que M8)")
	var expected := {"roto_zona": "pies", "roto_clave": "grueso", "roto_grosor": "grosor", "roto_mm": "max_mm",
		"roto_color": "color", "roto_tipo": "zonas"}
	for name: String in expected:
		var error: String = style_library.read(name)["error"]
		_check(error.contains(name) and error.contains(expected[name]), "%s: error claro (%s)" % [name, error])
	style_library.folder = ""
	for file: String in DirAccess.get_files_at(temp):
		DirAccess.remove_absolute(temp.path_join(file))


func _zones(source: Dictionary, zones: Variant) -> Dictionary:
	var copy := source.duplicate(true)
	copy["contorno"]["zonas"] = zones
	return copy


# --- Cuerpo real ---

func _check_body() -> void:
	view = load(repo.path_join("godot/app/body_view.gd")).new()
	view.life_on = false  # M34: sin parpadeo (capturas estables)
	view.size = CELL
	root.add_child(view)
	await _wait(60)  # la vista termina de cargar y de colocar el cuerpo (con 5, el primer recuento variaba)
	view.stretch = false
	view.viewport.size = CELL
	view.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.camera.instant = true
	var mesh: MeshInstance3D = view.species.mesh
	for id: String in ["anime", "clasico"]:
		_check(view.set_style_name(id) == "", "vista: estilo " + id)
		view.style.refresh()  # las normales del estilo, ya (la vista las rehace en un hilo, a destiempo)
		await _wait(10)
		var outline: ShaderMaterial = (mesh.material_override as ShaderMaterial).get_meta("outline")
		_check(outline.get_shader_parameter("skin_regions") != null, "%s: el contorno del cuerpo recibe las regiones" % id)
		var counts := {}
		for shot: String in SHOTS:
			_neutral(outline)
			var before := await _line_pixels(shot)
			body_material.set_line_zone(mesh, "cuerpo")
			var after := await _line_pixels(shot)
			counts[shot] = [before, after]
		print("MEDIDA %s, píxeles de línea antes → después: %s" % [id, ", ".join(counts.keys().map(
			func(k: String) -> String: return "%s %d → %d" % [k, counts[k][0], counts[k][1]]))])
		for shot: String in ["mano lejos", "mano cerca", "cara"]:
			_check(counts[shot][1] < counts[shot][0], "%s, %s: menos línea que antes" % [id, shot])
		_check(counts["torso"][1] == counts["torso"][0], "%s, torso: la misma línea que antes" % id)
		await _check_export(mesh, id)
	_check_hair(mesh)


## Zonas neutras: el contorno de antes de M9.
func _neutral(outline: ShaderMaterial) -> void:
	for name: String in ["base", "face", "hand"]:
		outline.set_shader_parameter(name + "_scale", 1.0)
		outline.set_shader_parameter(name + "_max_mm", 0.0)
	for name: String in ["face_color", "hand_color"]:
		outline.set_shader_parameter(name, outline.get_shader_parameter("outline_color"))


## Píxeles que cambian al quitar el contorno del cuerpo, en un recuadro alrededor del objetivo de la toma.
func _line_pixels(shot: String) -> int:
	var data: Array = SHOTS[shot]
	var target: Vector3 = data[0] if data[0] is Vector3 else _bone(data[0])
	var material := view.species.mesh.material_override as ShaderMaterial
	var outline: ShaderMaterial = material.get_meta("outline")
	var with_line := await _aimed_frame(data, target)
	material.next_pass = null
	var without := await _aimed_frame(data, target)
	material.next_pass = outline
	var camera = view.camera
	var center: Vector2 = camera.unproject_position(target)
	var half: float = (camera.unproject_position(target + camera.global_basis.y * HALF[shot]) - center).length()
	var rect := Rect2i(Vector2i(center - Vector2(half, half)), Vector2i(Vector2(half, half) * 2.0)).intersection(
		Rect2i(Vector2i.ZERO, CELL))
	var count := 0
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var a := with_line.get_pixel(x, y)
			var b := without.get_pixel(x, y)
			count += 1 if maxf(maxf(absf(a.r - b.r), absf(a.g - b.g)), absf(a.b - b.b)) > 8.0 / 255.0 else 0
	return count


func _bone(bone_name: String) -> Vector3:
	var skeleton: Skeleton3D = view.species.skeleton
	return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone_name)).origin


## Un fotograma quieto con la cámara en la toma. Se apunta antes de cada uno y se repite si la cámara se ha movido: la
## vista la recoloca al empezar (de forma diferida) y, sin esto, el recuento de anime variaba entre ejecuciones.
func _aimed_frame(data: Array, target: Vector3) -> Image:
	var camera = view.camera
	for attempt in 5:
		camera.yaw = data[2]
		camera.pitch = data[3]
		camera.zoom = 1.0
		camera.goal_target = target
		camera.target = target
		camera.goal_distance = data[1]
		camera.fit_distance = data[1]
		camera.distance = data[1]
		camera.snap()
		await _wait(10)
		var aimed: Vector3 = camera.global_position
		var image := await _frame()
		for frame in 30:  # quieta: la mirada sigue a la cámara unos fotogramas
			var next := await _frame()
			if next.get_data() == image.get_data():
				break
			image = next
		if aimed.is_equal_approx(camera.global_position):
			return image
	_check(false, "la cámara no se queda en la toma")
	return await _frame()


func _frame() -> Image:
	await _wait(4)
	var image: Image = view.viewport.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	return image


## El .tres lleva las 8 claves de zona y sus mapas (reducidos); tamaño con zonas neutras y con las del estilo.
func _check_export(mesh: MeshInstance3D, id: String) -> void:
	var outline: ShaderMaterial = (mesh.material_override as ShaderMaterial).get_meta("outline")
	var copy: ShaderMaterial = body_material.standalone(mesh)
	var copied: ShaderMaterial = copy.next_pass
	var lost := ["base_scale", "base_max_mm", "face_scale", "face_max_mm", "face_color", "hand_scale", "hand_max_mm",
		"hand_color", "outline_color"].filter(func(k: String) -> bool:
			return copied.get_shader_parameter(k) != outline.get_shader_parameter(k))
	var regions: Texture2D = copied.get_shader_parameter("skin_regions")
	var zones: Texture2D = copied.get_shader_parameter("skin_zones")
	_check(lost.is_empty() and regions != null and regions.get_width() == body_material.EXPORT_LINE_SIZE
		and zones != null, "%s: el .tres lleva las zonas y sus mapas %s" % [id, lost])
	if regions != null and zones != null:
		_vertex_zones(mesh, regions, zones)
	var size := _saved_size(copy)
	_neutral(outline)
	var plain := _saved_size(body_material.standalone(mesh))
	body_material.set_line_zone(mesh, "cuerpo")
	print("MEDIDA .tres %s: %d bytes con zonas (%d con zonas neutras)" % [id, size, plain])


## Vértices del cuerpo que cambian de zona con los mapas reducidos del .tres (frente a los del editor).
func _vertex_zones(mesh: MeshInstance3D, regions: Texture2D, zones: Texture2D) -> void:
	var full_regions: Image = view.species.skin_regions.get_image()
	var full_zones: Image = view.species.skin_zones.get_image()
	var small_regions := regions.get_image()
	var small_zones := zones.get_image()
	var hands := 0
	var hand_changed := 0
	var face_changed := 0
	var total := 0
	for surface in mesh.mesh.get_surface_count():
		for uv: Vector2 in mesh.mesh.surface_get_arrays(surface)[Mesh.ARRAY_TEX_UV]:
			total += 1
			var hand := _region(full_regions, uv) == HAND_REGION
			hands += 1 if hand else 0
			hand_changed += 1 if hand != (_region(small_regions, uv) == HAND_REGION) else 0
			face_changed += 1 if absf(_pixel(full_zones, uv).a - _pixel(small_zones, uv).a) > 0.5 else 0
	print("MEDIDA zonas por vértice con los mapas del .tres (%d px): %d de %d vértices de manos cambian; cara: %d de %d"
		% [regions.get_width(), hand_changed, hands, face_changed, total])


func _region(image: Image, uv: Vector2) -> int:
	return roundi(_pixel(image, uv).r * 255.0 / 25.0)


func _pixel(image: Image, uv: Vector2) -> Color:
	return image.get_pixel(clampi(int(uv.x * image.get_width()), 0, image.get_width() - 1),
		clampi(int(uv.y * image.get_height()), 0, image.get_height() - 1))


func _saved_size(material: ShaderMaterial) -> int:
	var path := "user://probar_contorno_zona.tres"
	ResourceSaver.save(material, path)
	var size := FileAccess.get_file_as_bytes(path).size()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	return size


## El pelo usa la zona «pelo» de su estilo (la vista, en sync_lines); una pieza, «piezas».
func _check_hair(mesh: MeshInstance3D) -> void:
	view.set_style_name("anime")
	_check(view.set_piece("makehuman", "short02", true) and not view.hair.is_empty(), "vista: pelo puesto")
	var hair: MeshInstance3D = view.hair.values()[0]
	var material := hair.material_override as ShaderMaterial
	var zones: Dictionary = material.get_meta("zonas_contorno").duplicate(true)
	zones["pelo"]["grosor"] = 0.7
	zones["piezas"]["grosor"] = 1.3
	material.set_meta("zonas_contorno", zones)
	view.sync_lines()
	var outline: ShaderMaterial = material.get_meta("outline")
	_check(is_equal_approx(outline.get_shader_parameter("base_scale"), 0.7), "pelo: su línea con la zona «pelo»")
	body_material.set_line_zone(hair, "piezas")
	_check(is_equal_approx(outline.get_shader_parameter("base_scale"), 1.3), "pieza: su línea con la zona «piezas»")
	view.set_piece("makehuman", "short02", false)


# --- Utilidades ---

func _near(text: String, measured: float, expected: float) -> void:
	_check(absf(measured - expected) <= PIXEL, "%s: %.1f px (esperado %.1f)" % [text, measured, expected])


func _bytes(color: Color) -> String:
	return "(%d,%d,%d,%d)" % [color.r8, color.g8, color.b8, color.a8]


func _check(ok: bool, text: String) -> bool:
	print(("  bien  " if ok else "  FALLO ") + text)
	failures += 0 if ok else 1
	return ok


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame
