extends SceneTree
# Paso D19a (ruta/pasos/D19_manchas_rayas_escamas.md): el dibujo de la piel (SkinPattern) en la capa de los tatuajes,
# el .glb, el .tres y el guardado (preset y .gmolde). Sin ventana.
# - Cada uno de los 7 dibujos pinta en la piel (y mide el tiempo de recalcular); con todas las zonas apagadas, nada;
#   con solo «piernas», nada fuera de la región de piernas de regiones.png.
# - Sin costuras: los dos texels de un vértice partido por la costura de UV (mismo punto 3D) tienen la misma cobertura
#   (la de uno, dentro del margen de los 3×3 del otro: el centro del texel no cae justo en el vértice).
# - Sigue a la piel: la capa es idéntica con las formas cambiadas y con otra pose. Misma semilla, misma capa; otra, otra.
# - Los tatuajes van encima: el texel opaco de un tatuaje lleva su color aunque debajo haya dibujo.
# - Guardar y abrir (Preset, .gmolde y la vista), lectura tolerante; sin dibujo, el texto de antes.
# - Exportar: el .glb lleva el color del dibujo; el .tres, la capa a 512².
# Uso: (ulimit -v 4000000; timeout 300 godot --headless --path pruebas/godot -s probar_dibujo_piel.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA|ERROR')
# Que detecta el fallo: en skin_pattern.gd _band, sin el «if rw > 0 and zone_on[…] == 0» → «solo piernas» y «zonas
# apagadas»; con las posiciones con las formas puestas en vez de las de reposo → «sigue a la piel».

const RED := Color(0.85, 0.1, 0.1)
const GREEN := Color(0.2, 0.8, 0.3)
const TOLERANCE := 2  # /255
const MIN_PAINTED := 100000  # PROVISIONAL: texels (2048²) que pinta como poco cada dibujo con las zonas de serie
const MAX_MS := 2000  # PROVISIONAL (ficha §5.3): recalcular la capa entera
const SEAM_STEP := 32  # PROVISIONAL (/255): dos lados de una costura «distintos» si uno se sale tanto de los 3×3 del otro
const SEAM_SHARE := 0.03  # PROVISIONAL: parte de los vértices partidos que puede salir distinta (bordes duros)
const LEGS := 9  # región «piernas» de regiones.png

var failures := 0
var repo: String
var pattern_script: GDScript
var paint_script: GDScript
var body_material: GDScript
var view
var mesh: MeshInstance3D
var regions: Image
var regions_texture: Texture2D


func _initialize() -> void:
	repo = ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	pattern_script = load(repo.path_join("godot/addons/creador/skin_pattern.gd"))
	paint_script = load(repo.path_join("godot/addons/creador/tattoo_paint.gd"))
	body_material = load(repo.path_join("godot/addons/creador/body_material.gd"))
	view = load(repo.path_join("godot/app/body_view.gd")).new()
	root.add_child(view)
	await _wait(5)
	view.set_anime_style(true)
	mesh = view.species.mesh
	body_material.set_garment_visible(mesh, false)
	regions_texture = view.species.skin_regions
	regions = regions_texture.get_image()
	regions.clear_mipmaps()
	regions.convert(Image.FORMAT_RGBA8)
	_check_types()
	_check_zones()
	_check_seams()
	_check_follow()
	_check_tattoo_on_top()
	_check_save()
	_check_export()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _pattern(type: String, extra := {}) -> Dictionary:
	var one := {"tipo": type}
	one.merge(extra, true)
	return pattern_script.clean(one)


func _layer(pattern: Dictionary) -> Image:
	return pattern_script.layer(mesh, pattern, Color(0.8, 0.7, 0.6), regions_texture)


func _forget() -> void:
	pattern_script._cache.clear()
	paint_script._bases.clear()
	paint_script._prints.clear()


func _region(index: int) -> int:
	var size: int = pattern_script.SIZE
	var x := (index % size) * regions.get_width() / size
	var y := (index / size) * regions.get_height() / size
	return roundi(regions.get_pixel(x, y).r * 255.0 / 25.0)


func _check_types() -> void:
	paint_script.base_of(mesh)
	for type: String in pattern_script.TYPES:
		var pattern := _pattern(type)
		var started := Time.get_ticks_msec()
		var image := _layer(pattern)
		var spent := Time.get_ticks_msec() - started
		pattern["opacidad"] = 0.5
		pattern["usar_tono"] = false
		started = Time.get_ticks_msec()
		var again := _layer(pattern)
		var recompose := Time.get_ticks_msec() - started
		var painted: PackedInt32Array = image.get_meta("pintados")
		print("MEDIDA %s: recalcular %d ms, recomponer %d ms, %d texels" % [type, spent, recompose, painted.size()])
		check("%s: pinta en la piel en ≤ %d ms" % [type, MAX_MS], painted.size() >= MIN_PAINTED and spent <= MAX_MS
			and again.get_data() != image.get_data(), "%d texels, %d ms" % [painted.size(), spent])
	var unknown := _layer(_pattern("otro"))
	check("tipo desconocido: no pinta y avisa", unknown.get_meta("pintados").is_empty() and unknown.get_meta("avisos").size() == 1)


func _check_zones() -> void:
	var off := _layer(_pattern("dragon", {"zonas": [0, 0, 0, 0, 0, 0, 0, 0, 0]}))
	check("todas las zonas apagadas: nada", off.get_meta("pintados").is_empty(), str(off.get_meta("pintados").size()))
	var legs := _layer(_pattern("dragon", {"zonas": [0, 0, 0, 0, 0, 0, 0, 0, 1]}))
	var outside := 0
	var painted: PackedInt32Array = legs.get_meta("pintados")
	for i in painted:
		outside += 0 if _region(i) == LEGS else 1
	print("MEDIDA solo piernas: %d texels, %d fuera" % [painted.size(), outside])
	check("solo «piernas»: pinta y nada fuera de su región", painted.size() >= MIN_PAINTED / 4 and outside == 0, str(outside))
	var all_over: int = _layer(_pattern("dragon", {"solo_encima": false})).get_meta("pintados").size()
	var on_top: int = _layer(_pattern("dragon")).get_meta("pintados").size()
	print("MEDIDA solo por encima: %d texels; sin él, %d" % [on_top, all_over])
	check("«solo por encima» apaga parte del cuerpo", on_top < 0.9 * all_over, "%d / %d" % [on_top, all_over])


## Vértices partidos por la costura (misma posición, otra UV): sus dos texels, con la misma cobertura.
func _check_seams() -> void:
	var arrays := mesh.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var size: int = pattern_script.SIZE
	var first := {}
	var pairs := []
	for i in points.size():
		if first.has(points[i]):
			var j: int = first[points[i]]
			if (uvs[i] - uvs[j]).length() * size > 4.0:
				pairs.append([j, i])
		else:
			first[points[i]] = i
	for type: String in ["tigre", "serpiente", "leopardo"]:
		var bytes := _layer(_pattern(type, {"zonas": [1, 1, 1, 1, 1, 1, 1, 1, 1], "solo_encima": false})).get_data()
		var different := 0
		var worst := 0
		for pair: Array in pairs:
			var a := _texel(uvs[pair[0]], size)
			var b := _texel(uvs[pair[1]], size)
			var step := mini(_outside(bytes, a, b, size), _outside(bytes, b, a, size))
			worst = maxi(worst, step)
			different += 1 if step > SEAM_STEP else 0
		print("MEDIDA costuras %s: %d vértices partidos, %d distintos (máx. %d/255)" % [type, pairs.size(), different, worst])
		check("%s: sin cortes en las costuras de UV" % type, pairs.size() > 100 and different <= SEAM_SHARE * pairs.size(),
			"%d de %d" % [different, pairs.size()])


## Cuánto se sale la cobertura del texel a del margen de los 3×3 de b (el texel no cae justo en el vértice).
func _outside(bytes: PackedByteArray, a: int, b: int, size: int) -> int:
	var low := 255
	var high := 0
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var j := clampi(b / size + dy, 0, size - 1) * size + clampi(b % size + dx, 0, size - 1)
			low = mini(low, bytes[4 * j + 3])
			high = maxi(high, bytes[4 * j + 3])
	var value := bytes[4 * a + 3]
	return maxi(0, maxi(low - value, value - high))


func _texel(uv: Vector2, size: int) -> int:
	return mini(floori(uv.y * size), size - 1) * size + mini(floori(uv.x * size), size - 1)


func _check_follow() -> void:
	var pattern := _pattern("tigre")
	_forget()
	var before := _layer(pattern).get_data()
	mesh.set_blend_shape_value(0, 1.0)
	mesh.set_blend_shape_value(mini(5, mesh.get_blend_shape_count() - 1), 1.0)
	var skeleton: Skeleton3D = view.species.skeleton
	var bone := skeleton.find_bone("LeftLowerArm")
	var kept := skeleton.get_bone_pose_rotation(bone)
	skeleton.set_bone_pose_rotation(bone, kept * Quaternion(Vector3.RIGHT, deg_to_rad(70.0)))
	_forget()
	var after := _layer(pattern).get_data()
	mesh.set_blend_shape_value(0, 0.0)
	mesh.set_blend_shape_value(mini(5, mesh.get_blend_shape_count() - 1), 0.0)
	skeleton.set_bone_pose_rotation(bone, kept)
	check("sigue a la piel: con formas y pose cambiadas, la capa es la misma", after == before)
	_forget()
	var same := _layer(pattern).get_data()
	pattern["semilla"] = 7
	var other := _layer(pattern).get_data()
	check("la misma semilla da la misma capa; otra semilla, otra", same == before and other != before)


func _check_tattoo_on_top() -> void:
	var tattoo := {"biblioteca": "serie", "diseno": "corazon", "zona": "antebrazo_l", "tamano": 0.1, "color": [GREEN.r, GREEN.g, GREEN.b]}
	body_material.set_pattern(mesh, _pattern("dragon", {"usar_tono": false, "color": [RED.r, RED.g, RED.b], "solo_encima": false}))
	body_material.set_tattoos(mesh, [tattoo])
	var both: Image = body_material.tattoo_image(mesh)
	var ink: Image = paint_script.layer(mesh, [tattoo])
	var under: Image = _layer(_pattern("dragon", {"solo_encima": false}))
	var ink_bytes := ink.get_data()
	var under_bytes := under.get_data()
	var opaque := 0
	var over_pattern := 0
	var wrong := 0
	for i: int in ink.get_meta("pintados"):
		if ink_bytes[4 * i + 3] < 255:
			continue
		opaque += 1
		over_pattern += 1 if under_bytes[4 * i + 3] > 0 else 0
		var size: int = pattern_script.SIZE
		wrong += 1 if _distance(both.get_pixel(i % size, i / size), GREEN) > TOLERANCE else 0
	print("MEDIDA tatuaje encima: %d texels opacos, %d sobre el dibujo, %d con otro color" % [opaque, over_pattern, wrong])
	check("los tatuajes van encima del dibujo", opaque > 1000 and over_pattern > opaque / 2 and wrong == 0, str(wrong))
	var bytes := both.get_data()
	var shows := 0
	for i: int in under.get_meta("pintados"):
		if bytes[4 * i + 3] > 0 and ink_bytes[4 * i + 3] == 0:
			shows += 1
	check("y el dibujo sigue debajo, fuera del tatuaje", shows > MIN_PAINTED, str(shows))
	body_material.set_tattoos(mesh, [])
	check("sin tatuajes, la capa es la del dibujo", body_material.tattoo_image(mesh) != null)
	body_material.set_pattern(mesh, {})
	check("sin dibujo ni tatuajes: sin capa", body_material.tattoo_image(mesh) == null
		and (mesh.material_override as ShaderMaterial).get_shader_parameter("tattoo_layer") == null)


func _check_save() -> void:
	var preset: GDScript = load(repo.path_join("godot/addons/creador/preset.gd"))
	var project: GDScript = load(repo.path_join("godot/addons/creador/project_file.gd"))
	var preset_file: GDScript = load(repo.path_join("godot/app/preset_file.gd"))
	var sliders: Array = view.species.sliders
	var values: Dictionary = preset.from_text(view.species.preset_text(), view.SPECIES, sliders)["valores"]
	var colors := {"skin_color": Color(0.9, 0.8, 0.7), "garment_color": Color(0.1, 0.2, 0.3)}
	var pattern := _pattern("leopardo", {"tamano": 1.3, "semilla": 12, "zonas": [0, 1, 1, 0, 1, 1, 1, 0, 1], "usar_tono": false})
	var plain: String = preset.to_text(preset.to_dict("P", "humana", values, colors, true))
	check("sin dibujo: el preset no lleva «dibujo_piel» (el texto de antes)", not plain.contains("dibujo_piel")
		and plain == preset.to_text(preset.to_dict("P", "humana", values, colors, true, {}, "clasico", {}, {}, [], {}, [], {})))
	var data: Dictionary = preset.to_dict("P", "humana", values, colors, true, {}, "clasico", {}, {}, [], {}, [], pattern)
	var loaded: Dictionary = preset.from_text(preset.to_text(data), "humana", sliders)
	check("preset: el dibujo vuelve igual", loaded["error"] == "" and loaded["dibujo_piel"] == pattern, str(loaded["error"]))
	check("preset sin el campo: se abre sin dibujo", preset.from_text(plain, "humana", sliders)["dibujo_piel"] == {})
	var messy := data.duplicate(true)
	messy["dibujo_piel"] = {"tipo": "cebra", "tamano": 9.0, "color": "rojo", "zonas": [1, 0], "semilla": 3.0, "otra": 1}
	var tolerant: Dictionary = preset.from_dict(messy, "humana", sliders)
	check("lectura tolerante: lo que falta de serie, números recortados", tolerant["error"] == ""
		and tolerant["dibujo_piel"]["tamano"] == 3.0 and tolerant["dibujo_piel"]["color"] == _pattern("cebra")["color"]
		and tolerant["dibujo_piel"]["zonas"] == pattern_script.DEFAULT["zonas"] and tolerant["dibujo_piel"]["semilla"] == 3
		and not tolerant["dibujo_piel"].has("otra"), str(tolerant.get("dibujo_piel")))
	var bad := data.duplicate(true)
	bad["dibujo_piel"] = "no es un diccionario"
	check("«dibujo_piel» que no vale: se abre sin dibujo", preset.from_dict(bad, "humana", sliders)["dibujo_piel"] == {})
	var opened: Dictionary = project.from_text(project.to_text(project.new_project("T", data)))
	var inside: Dictionary = preset.from_dict(opened["proyecto"]["personajes"][0]["preset"], "humana", sliders) \
		if opened["error"] == "" else {"error": opened["error"]}
	check(".gmolde: el dibujo vuelve igual", inside["error"] == "" and inside["dibujo_piel"] == pattern, str(inside["error"]))
	body_material.set_pattern(mesh, pattern)
	var text: String = preset_file.to_text("", view, values)
	body_material.set_pattern(mesh, {})
	var again: Dictionary = preset.from_text(text, view.SPECIES, sliders)
	preset.apply_look(mesh, again)
	check("vista: guardar y abrir devuelve el dibujo y su capa", body_material.get_pattern(mesh) == pattern
		and body_material.tattoo_image(mesh) != null)
	body_material.set_pattern(mesh, {})
	var empty_text: String = preset_file.to_text("", view, values)
	check("vista sin dibujo: el preset no lo lleva", not empty_text.contains("dibujo_piel"))
	for type: String in pattern_script.TYPES:  # para la revisión visual: un preset por dibujo (Abrir preset en el editor)
		body_material.set_pattern(mesh, _pattern(type), false)
		var file := FileAccess.open("user://dibujo_piel_%s.json" % type, FileAccess.WRITE)
		file.store_string(preset_file.to_text("dibujo_piel_" + type, view, values) + "\n")
		file.close()
	body_material.set_pattern(mesh, {})
	print("MEDIDA presets de muestra: " + ProjectSettings.globalize_path("user://dibujo_piel_<tipo>.json"))


func _check_export() -> void:
	body_material.set_pattern(mesh, {})
	body_material.set_tattoos(mesh, [])
	var started := Time.get_ticks_msec()
	var plain := _export("user://dibujo_piel_sin.glb")
	var plain_ms := Time.get_ticks_msec() - started
	body_material.set_pattern(mesh, _pattern("vaca", {"usar_tono": false, "color": [RED.r, RED.g, RED.b], "solo_encima": false}))
	var layer: Image = body_material.tattoo_image(mesh)
	var bytes := layer.get_data()
	var at := -1
	for i: int in layer.get_meta("pintados"):
		if bytes[4 * i + 3] == 255:
			at = i
			break
	started = Time.get_ticks_msec()
	var made := _export("user://dibujo_piel_vaca.glb")
	print("MEDIDA exportar: %d ms sin dibujo, %d ms con" % [plain_ms, Time.get_ticks_msec() - started])
	var size: int = pattern_script.SIZE
	var texel := Vector2i(at % size, at / size)
	check("exportar: el .glb lleva el dibujo con su color", at >= 0 and made != null and plain != null
		and _distance(made.get_pixelv(texel), RED) <= TOLERANCE and _distance(plain.get_pixelv(texel), RED) > 40,
		_bytes(made.get_pixelv(texel)) if made != null and at >= 0 else "sin textura")
	var tres: ShaderMaterial = load("user://dibujo_piel_vaca.tres")
	var small: Texture2D = tres.get_shader_parameter("tattoo_layer") if tres != null else null
	var serie: ShaderMaterial = load("user://dibujo_piel_sin.tres")
	check("exportar: el .tres lleva la capa a 512² (y sin dibujo, ninguna)", small != null
		and small.get_size() == Vector2(512, 512) and serie != null and serie.get_shader_parameter("tattoo_layer") == null)
	body_material.set_pattern(mesh, {})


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


func _distance(a: Color, b: Color) -> int:
	return maxi(maxi(absi(a.r8 - b.r8), absi(a.g8 - b.g8)), absi(a.b8 - b.b8))


func _bytes(color: Color) -> String:
	return "(%d,%d,%d)" % [color.r8, color.g8, color.b8]


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame
