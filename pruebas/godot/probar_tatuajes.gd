extends SceneTree
# Paso PO.3a (ruta/pasos/PO3_tatuajes.md): tatuajes (TattooLibrary, TattooPaint) en la capa, el shader (toon_soft), el
# .glb, el .tres y el guardado (preset y .gmolde). Con ventana.
# - Biblioteca: la de serie (8 diseños 512² RGBA) y otra añadida solo con datos; un diseño roto se salta con aviso.
# - Zonas: todas tienen ancla; las _l a la izquierda del personaje (+X), las _r a la derecha; delante y detrás bien.
# - Dos zonas (antebrazo y espalda baja): pintan en su región de regiones.png y no en la de la otra; espejo pinta
#   también la del otro lado; el giro cambia el dibujo; uno grande que rodea el antebrazo no pasa a la cara de atrás.
# - Sigue a la piel: la capa no cambia con las formas; con el antebrazo girado, lo pintado se mueve con él (rígido).
# - Guardar y abrir (Preset, .gmolde y la vista), lectura tolerante, sin tatuajes el texto de antes.
# - Exportar: el .glb lleva el color del tatuaje; el .tres, la capa a 512² (peso medido). Vista: cambia la imagen.
# Uso: DISPLAY=:1 (ulimit -v 8000000; timeout 300 godot --path pruebas/godot -s probar_tatuajes.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA|ERROR')
# Que detecta el fallo: en tattoo_paint.gd _raster, sin el «if fade <= 0.0» (fade = 1.0) → «no pasa a atrás»; con
# turn = 0.0 en footprint → «el giro cambia el dibujo»; en toon_soft, sin la línea de mix con tattoo → «vista».

const GREEN := Color(0.2, 0.8, 0.3)
const TOLERANCE := 2  # /255
const MIN_PAINTED := 2000  # PROVISIONAL: texels (2048²) que pinta un tatuaje de 10 cm
const IN_REGION := 0.95  # PROVISIONAL: parte de lo pintado que cae en la región de su zona
const RIGID_CM := 1.0  # PROVISIONAL: con el antebrazo girado, lo pintado sigue a esta distancia (cm) de su ancla
const CHANGED := 20  # píxeles distintos para decir que algo cambia (como probar_pintura_cara)
const CELL := Vector2i(320, 320)
const FOV_NEAR := 35.0

var failures := 0
var repo: String
var library_script: GDScript
var paint_script: GDScript
var body_material: GDScript
var view
var mesh: MeshInstance3D
var regions: Image


func _initialize() -> void:
	repo = ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	library_script = load(repo.path_join("godot/addons/creador/tattoo_library.gd"))
	paint_script = load(repo.path_join("godot/addons/creador/tattoo_paint.gd"))
	body_material = load(repo.path_join("godot/addons/creador/body_material.gd"))
	root.size = Vector2i(120, 90)
	view = load(repo.path_join("godot/app/body_view.gd")).new()
	view.size = CELL
	root.add_child(view)
	await _wait(5)
	view.stretch = false
	view.viewport.size = CELL
	view.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.camera.instant = true
	view.gaze_mode = "frente"
	view.set_anime_style(true)
	mesh = view.species.mesh
	body_material.set_garment_visible(mesh, false)
	regions = view.species.skin_regions.get_image()
	regions.clear_mipmaps()
	regions.convert(Image.FORMAT_RGBA8)
	_check_library()
	_check_zones()
	_check_paint()
	_check_follow()
	_check_save()
	_check_export()
	await _check_render()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _tattoo(zone: String, extra := {}) -> Dictionary:
	var one := {"biblioteca": "serie", "diseno": "corazon", "zona": zone, "tamano": 0.1, "color": [GREEN.r, GREEN.g, GREEN.b]}
	one.merge(extra, true)
	return one


func _layer(list: Array) -> Image:
	return paint_script.layer(mesh, list)


## Texels pintados (alfa > 0) de la capa.
func _painted(layer: Image) -> PackedInt32Array:
	var out := PackedInt32Array()
	var bytes := layer.get_data()
	for i in layer.get_width() * layer.get_height():
		if bytes[4 * i + 3] > 0:
			out.append(i)
	return out


func _region(index: int) -> int:
	var size: int = paint_script.SIZE
	var x := (index % size) * regions.get_width() / size
	var y := (index / size) * regions.get_height() / size
	return roundi(regions.get_pixel(x, y).r * 255.0 / 25.0)


## {región: cuántos} de los texels.
func _regions_of(texels: PackedInt32Array) -> Dictionary:
	var out := {}
	for i in texels:
		var r := _region(i)
		out[r] = out.get(r, 0) + 1
	return out


func _check_library() -> void:
	var library: Dictionary = library_script.shared()
	var serie: Array = library["bibliotecas"].filter(func(b: Dictionary) -> bool: return b["id"] == "serie")
	var good: bool = serie.size() == 1 and serie[0]["disenos"].size() == 8 and serie[0]["disenos"].all(func(d: Dictionary) -> bool:
		return d["imagen"].get_size() == Vector2i(512, 512) and d["imagen"].get_format() == Image.FORMAT_RGBA8)
	check("biblioteca de serie: 8 diseños de 512² RGBA", good, str(serie[0]["disenos"].size()) if serie.size() == 1 else "")
	var extra := "user://tatuajes_prueba"
	DirAccess.make_dir_recursive_absolute(extra.path_join("marcas"))
	_write(extra.path_join("bibliotecas.json"), {"bibliotecas": [{"id": "otra", "nombre": "Otra", "carpeta": "marcas"}]})
	_write(extra.path_join("marcas/biblioteca.json"), {"disenos": [{"id": "uno", "nombre": "Uno", "archivo": "uno.png"},
		{"id": "roto", "nombre": "Roto", "archivo": "no_existe.png"}]})
	library["bibliotecas"][0]["disenos"][0]["imagen"].save_png(extra.path_join("marcas/uno.png"))
	var both: Dictionary = library_script.read([library_script.root(), extra])
	check("otra biblioteca, añadida solo con datos; el diseño roto se salta con aviso", both["bibliotecas"].size() == 3
		and library_script.design(both, "otra", "uno") != null and library_script.design(both, "otra", "roto") == null
		and both["avisos"].size() == 1, str(both["avisos"]))


func _check_zones() -> void:
	var library: Dictionary = library_script.shared()
	var base: Dictionary = paint_script.base_of(mesh)
	var bad := []
	for zone_id: String in library["zonas"]:
		var frame: Dictionary = paint_script.anchor(base, library["zonas"], zone_id)
		var zone: Dictionary = library["zonas"][zone_id]
		if frame.is_empty():
			bad.append(zone_id + " sin ancla")
			continue
		var side: String = zone.get("lado", "")
		if (side == "l" and frame["c"].x <= 0.0) or (side == "r" and frame["c"].x >= 0.0):
			bad.append(zone_id + " en el otro lado")
		var toward: Array = zone["hacia"]
		if toward[2] != 0 and toward[0] == 0 and signf(frame["n"].z) != signf(toward[2]):
			bad.append(zone_id + " delante/detrás al revés")
	print("MEDIDA zonas: %d" % library["zonas"].size())
	check("cada zona tiene ancla, en su lado y mirando hacia donde dice", bad.is_empty(), str(bad))


func _check_paint() -> void:
	var started := Time.get_ticks_msec()
	var forearm := _painted(_layer([_tattoo("antebrazo_l")]))
	print("MEDIDA un tatuaje de 10 cm: %d ms, %d texels" % [Time.get_ticks_msec() - started, forearm.size()])
	started = Time.get_ticks_msec()
	var big := _painted(_layer([_tattoo("espalda_alta", {"tamano": 0.4})]))
	print("MEDIDA uno de 40 cm: %d ms, %d texels" % [Time.get_ticks_msec() - started, big.size()])
	var back := _painted(_layer([_tattoo("espalda_baja")]))
	var arm_regions := _regions_of(forearm)
	var back_regions := _regions_of(back)
	print("MEDIDA regiones: antebrazo %s, espalda baja %s" % [arm_regions, back_regions])
	check("antebrazo: pinta, en brazos (región 7) y nada en la espalda", forearm.size() >= MIN_PAINTED
		and arm_regions.get(7, 0) >= IN_REGION * forearm.size() and not arm_regions.has(6), str(forearm.size()))
	check("espalda baja: pinta, en la espalda (región 6) y nada en los brazos", back.size() >= MIN_PAINTED
		and back_regions.get(6, 0) >= IN_REGION * back.size() and not back_regions.has(7), str(back.size()))
	var both := _painted(_layer([_tattoo("antebrazo_l", {"espejo": true})]))
	var right := _painted(_layer([_tattoo("antebrazo_r")]))
	var in_both := {}
	for i in both:
		in_both[i] = true
	var missing := 0
	for i in right:
		missing += 0 if in_both.has(i) else 1
	check("espejo: pinta también el antebrazo derecho", absi(both.size() - 2 * forearm.size()) < forearm.size() / 5
		and missing < right.size() / 20, "%d / %d; faltan %d" % [both.size(), forearm.size(), missing])
	var plain := _layer([_tattoo("antebrazo_l", {"diseno": "letras"})]).get_data()
	var turned := _layer([_tattoo("antebrazo_l", {"diseno": "letras", "giro": 90.0})]).get_data()
	check("el giro cambia el dibujo", plain != turned)
	var size := 0.3
	var wide := _layer([_tattoo("antebrazo_l", {"tamano": size, "diseno": "estrella"})]).get_data()
	var frame: Dictionary = paint_script.anchor(paint_script.base_of(mesh), library_script.shared()["zonas"], "antebrazo_l")
	var arrays := mesh.mesh.surface_get_arrays(0)
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var texels: int = paint_script.SIZE
	var lowest := 1.0
	var farthest := 0.0
	for i in uvs.size():
		var texel := mini(floori(uvs[i].y * texels), texels - 1) * texels + mini(floori(uvs[i].x * texels), texels - 1)
		if wide[4 * texel + 3] > 0:
			lowest = minf(lowest, normals[i].dot(frame["n"]))
			farthest = maxf(farthest, points[i].distance_to(frame["c"]))
	print("MEDIDA uno de 30 cm en el antebrazo: normal mínima %.2f; vértice más lejano %.1f cm" % [lowest, farthest * 100.0])
	check("uno grande que rodea el antebrazo no pasa a la cara de atrás ni lejos", lowest >= paint_script.FADE[0] - 0.1
		and farthest <= 0.5 * sqrt(2.0) * size + 0.03, "%.2f, %.1f cm" % [lowest, farthest * 100.0])


func _check_follow() -> void:
	var list := [_tattoo("antebrazo_l")]
	var before := _layer(list).get_data()
	mesh.set_blend_shape_value(0, 1.0)
	mesh.set_blend_shape_value(mini(5, mesh.get_blend_shape_count() - 1), 1.0)
	paint_script._bases.clear()
	paint_script._prints.clear()
	var after := _layer(list)
	mesh.set_blend_shape_value(0, 0.0)
	mesh.set_blend_shape_value(mini(5, mesh.get_blend_shape_count() - 1), 0.0)
	check("con las formas cambiadas, la capa es la misma (está en la piel, no en el espacio)", after.get_data() == before)
	var arrays := mesh.mesh.surface_get_arrays(0)
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var bytes := after.get_data()
	var size: int = paint_script.SIZE
	var under := PackedInt32Array()
	for i in uvs.size():
		var texel := mini(floori(uvs[i].y * size), size - 1) * size + mini(floori(uvs[i].x * size), size - 1)
		if bytes[4 * texel + 3] > 128:
			under.append(i)
	var library: Dictionary = library_script.shared()
	var frame: Dictionary = paint_script.anchor(paint_script.base_of(mesh), library["zonas"], "antebrazo_l")
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var nearest := 0
	for i in points.size():
		if points[i].distance_squared_to(frame["c"]) < points[nearest].distance_squared_to(frame["c"]):
			nearest = i
	under.append(nearest)
	var skeleton: Skeleton3D = view.species.skeleton
	var bone := skeleton.find_bone("LeftLowerArm")
	var start := _skinned(arrays, skeleton, under)
	var kept := skeleton.get_bone_pose_rotation(bone)
	skeleton.set_bone_pose_rotation(bone, kept * Quaternion(Vector3.RIGHT, deg_to_rad(70.0)))
	var moved := _skinned(arrays, skeleton, under)
	skeleton.set_bone_pose_rotation(bone, kept)
	var gap := 0.0
	var travel := 0.0
	for k in under.size() - 1:
		gap = maxf(gap, absf(start[k].distance_to(start[-1]) - moved[k].distance_to(moved[-1])))
		travel = maxf(travel, start[k].distance_to(moved[k]))
	print("MEDIDA pose: %d vértices bajo el tatuaje; se mueven hasta %.1f cm; su distancia al ancla cambia %.2f cm"
		% [under.size() - 1, travel * 100.0, gap * 100.0])
	check("con el antebrazo girado, lo pintado se mueve con él y sigue en su sitio", under.size() > 10 and travel > 0.03
		and gap * 100.0 <= RIGID_CM, "%.2f cm" % (gap * 100.0))


## Posiciones con la pose del esqueleto (piel en CPU: binds del Skin, 4 u 8 pesos por vértice).
func _skinned(arrays: Array, skeleton: Skeleton3D, which: PackedInt32Array) -> PackedVector3Array:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var per := bones.size() / points.size()
	var skin: Skin = mesh.skin
	var transforms := []
	for j in skin.get_bind_count():
		var name := skin.get_bind_name(j)
		var index := skeleton.find_bone(name) if name != "" else skin.get_bind_bone(j)
		transforms.append(skeleton.get_bone_global_pose(index) * skin.get_bind_pose(j))
	var out := PackedVector3Array()
	for i in which:
		var sum := Vector3.ZERO
		for k in per:
			var w := weights[i * per + k]
			if w > 0.0:
				sum += (transforms[bones[i * per + k]] as Transform3D) * points[i] * w
		out.append(sum)
	return out


func _check_save() -> void:
	var preset: GDScript = load(repo.path_join("godot/addons/creador/preset.gd"))
	var project: GDScript = load(repo.path_join("godot/addons/creador/project_file.gd"))
	var preset_file: GDScript = load(repo.path_join("godot/app/preset_file.gd"))
	var sliders: Array = view.species.sliders
	var values: Dictionary = preset.from_text(view.species.preset_text(), view.SPECIES, sliders)["valores"]
	var list: Array = library_script.clean([_tattoo("antebrazo_l", {"x": 0.01, "giro": 30.0, "espejo": true}),
		_tattoo("pecho", {"diseno": "rosa", "a_color": true, "opacidad": 0.8})])
	var colors := {"skin_color": Color(0.9, 0.8, 0.7), "garment_color": Color(0.1, 0.2, 0.3)}
	var plain: String = preset.to_text(preset.to_dict("P", "humana", values, colors, true))
	check("sin tatuajes: el preset no lleva «tatuajes» (el texto de antes)", not plain.contains("tatuajes")
		and plain == preset.to_text(preset.to_dict("P", "humana", values, colors, true, {}, "clasico", {}, {}, [])))
	var data: Dictionary = preset.to_dict("P", "humana", values, colors, true, {}, "clasico", {}, {}, list)
	var loaded: Dictionary = preset.from_text(preset.to_text(data), "humana", sliders)
	check("preset: los tatuajes vuelven igual", loaded["error"] == "" and loaded["tatuajes"] == list, str(loaded["error"]))
	var old: Dictionary = preset.from_text(plain, "humana", sliders)
	check("preset sin el campo: se abre con la lista vacía", old["error"] == "" and old["tatuajes"] == [])
	var messy := data.duplicate(true)
	messy["tatuajes"] = [{"diseno": "ancla", "tamano": 9.0, "color": "rojo"}, 3, {"zona": "mano_r", "otra": 1}]
	var tolerant: Dictionary = preset.from_dict(messy, "humana", sliders)
	check("lectura tolerante: lo que falta de serie, lo que no vale fuera, números recortados", tolerant["error"] == ""
		and tolerant["tatuajes"].size() == 2 and tolerant["tatuajes"][0]["tamano"] == 0.4
		and tolerant["tatuajes"][0]["color"] == library_script.DEFAULT["color"] and tolerant["tatuajes"][1]["zona"] == "mano_r",
		str(tolerant.get("tatuajes")))
	var bad := data.duplicate(true)
	bad["tatuajes"] = "no es una lista"
	check("«tatuajes» que no es lista: se abre con la lista vacía", preset.from_dict(bad, "humana", sliders)["tatuajes"] == [])
	var opened: Dictionary = project.from_text(project.to_text(project.new_project("T", data)))
	var inside: Dictionary = preset.from_dict(opened["proyecto"]["personajes"][0]["preset"], "humana", sliders) \
		if opened["error"] == "" else {"error": opened["error"]}
	check(".gmolde: los tatuajes vuelven igual", inside["error"] == "" and inside["tatuajes"] == list, str(inside["error"]))
	body_material.set_tattoos(mesh, list)
	var text: String = preset_file.to_text("", view, values)
	body_material.set_tattoos(mesh, [])
	check("quitar los tatuajes: sin capa", body_material.tattoo_image(mesh) == null
		and (mesh.material_override as ShaderMaterial).get_shader_parameter("tattoo_layer") == null)
	var again: Dictionary = preset.from_text(text, view.SPECIES, sliders)
	preset.apply_look(mesh, again)
	check("vista: guardar y abrir devuelve los tatuajes y su capa", body_material.get_tattoos(mesh) == list
		and body_material.tattoo_image(mesh) != null)
	var sample := []  # para la revisión visual: los 8 diseños, en tinta y a color, en varias zonas
	var zones := ["antebrazo_l", "brazo_r", "pecho", "espalda_alta", "muslo_l", "pantorrilla_r", "mano_l", "cuello"]
	var designs: Array = library_script.shared()["bibliotecas"][0]["disenos"]
	for k in designs.size():
		sample.append(_tattoo(zones[k], {"diseno": designs[k]["id"], "color": [0.08, 0.08, 0.1], "a_color": k % 2 == 1,
			"tamano": 0.16 if zones[k] in ["pecho", "espalda_alta"] else 0.09}))
	body_material.set_tattoos(mesh, sample)
	var path := ProjectSettings.globalize_path("user://tatuajes_muestra.json")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(preset_file.to_text("tatuajes_muestra", view, values) + "\n")
	file.close()
	print("MEDIDA preset de muestra (Abrir preset en el editor): " + path)
	body_material.set_tattoos(mesh, [])


func _check_export() -> void:
	body_material.set_tattoos(mesh, [])
	var plain := _export("user://tatuajes_serie.glb")
	var plain_tres := FileAccess.get_file_as_bytes("user://tatuajes_serie.tres").size()
	var warnings: Array = body_material.set_tattoos(mesh, [_tattoo("antebrazo_l")])
	var layer: Image = body_material.tattoo_image(mesh)
	var bytes := layer.get_data()
	var at := -1
	for i in _painted(layer):
		if bytes[4 * i + 3] == 255:
			at = i
			break
	var made := _export("user://tatuajes_corazon.glb")
	var tres_size := FileAccess.get_file_as_bytes("user://tatuajes_corazon.tres").size()
	print("MEDIDA .tres: %d bytes sin tatuajes, %d con (capa de 512²: +%.2f MB)" % [plain_tres, tres_size,
		(tres_size - plain_tres) / 1048576.0])
	var size: int = paint_script.SIZE
	var texel := Vector2i(at % size, at / size)
	check("exportar: el .glb lleva el tatuaje con su color", warnings.is_empty() and at >= 0 and made != null and plain != null
		and _distance(made.get_pixelv(texel), GREEN) <= TOLERANCE and _distance(plain.get_pixelv(texel), GREEN) > 40,
		_bytes(made.get_pixelv(texel)) if made != null and at >= 0 else "sin textura")
	var tres: ShaderMaterial = load("user://tatuajes_corazon.tres")
	var small: Texture2D = tres.get_shader_parameter("tattoo_layer") if tres != null else null
	var serie: ShaderMaterial = load("user://tatuajes_serie.tres")
	check("exportar: el .tres lleva la capa a 512² (y sin tatuajes, ninguna)", small != null
		and small.get_size() == Vector2(512, 512) and serie != null and serie.get_shader_parameter("tattoo_layer") == null)
	body_material.set_tattoos(mesh, [])


func _check_render() -> void:
	var before := await _capture()
	body_material.set_tattoos(mesh, [_tattoo("pecho", {"tamano": 0.2, "diseno": "estrella"})])
	var changed := _different(before, await _capture())
	print("MEDIDA vista: %d píxeles cambiados con un tatuaje en el pecho" % changed)
	check("vista: el tatuaje se ve en el pecho", changed > CHANGED, str(changed))
	body_material.set_tattoos(mesh, [])
	check("vista: sin tatuajes, la imagen de antes", _different(before, await _capture()) == 0)


func _export(path: String) -> Image:
	var error: Error = view.export_glb(path)
	if error != OK:
		check("exportar %s" % path, false, "error %d" % error)
		return null
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file(ProjectSettings.globalize_path(path), state) != OK:
		return null
	for found: Material in state.get_materials():
		if found is StandardMaterial3D and found.resource_name == "cuerpo" and found.albedo_texture != null:
			var image: Image = found.albedo_texture.get_image()
			image.convert(Image.FORMAT_RGB8)
			return image
	return null


func _capture() -> Image:
	view.frame_timer.stop()
	var camera = view.camera
	camera.yaw = 0.0
	camera.pitch = 0.0
	camera.zoom = 1.0
	camera.goal_target = Vector3(0, 1.3, 0)
	camera.target = Vector3(0, 1.3, 0)
	camera.goal_distance = 1.0
	camera.fit_distance = 1.0
	camera.distance = 1.0
	camera.fov = rad_to_deg(2.0 * atan(0.6 * tan(deg_to_rad(FOV_NEAR) / 2.0)))
	camera.snap()
	await _wait(10)
	var image: Image = view.viewport.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	return image


func _different(a: Image, b: Image) -> int:
	var count := 0
	for y in a.get_height():
		for x in a.get_width():
			var p := a.get_pixel(x, y)
			var q := b.get_pixel(x, y)
			if absf(p.r - q.r) + absf(p.g - q.g) + absf(p.b - q.b) > 3.0 / 255.0:
				count += 1
	return count


func _write(path: String, data: Dictionary) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()


func _distance(a: Color, b: Color) -> int:
	return maxi(maxi(absi(a.r8 - b.r8), absi(a.g8 - b.g8)), absi(a.b8 - b.b8))


func _bytes(color: Color) -> String:
	return "(%d,%d,%d)" % [color.r8, color.g8, color.b8]


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame
