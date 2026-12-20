extends SceneTree
# Paso D20c1 (ruta/pasos/D20c_runas_venas.md): venas o runas que brillan (SkinGlow) en su propia capa, el shader, el
# .glb, el .tres y el guardado (preset, .gmolde y la vista). Sin ventana.
# - Venas y runas pintan en la piel (y mide el tiempo); un tipo desconocido no pinta y avisa; sin zonas, nada; con solo
#   «brazos», nada fuera de su región de regiones.png.
# - Sin costuras (como probar_dibujo_piel); sigue a la piel con formas y pose; misma semilla, misma capa; otra, otra.
# - Shader: skin_glow_layer, color y fuerza; la capa de los tatuajes no cambia (los tatuajes no brillan); sigue tras
#   pasar al semirrealista y volver; sin brillo, nada.
# - Guardar y abrir: vuelve igual; sin brillo, el texto de antes; lectura tolerante.
# - Exportar: el .glb lleva emissiveTexture (color × cobertura) y la fuerza; bajo la prenda, apagado; sin brillo, el
#   archivo idéntico byte a byte al de antes de ponerlo y quitarlo. El .tres, la capa a 512² y la fuerza.
# Uso: (ulimit -v 4000000; timeout 300 godot --headless --path pruebas/godot -s probar_brillo_piel.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA|ERROR')
# Que detecta el fallo: sin el «if rw > 0 and zone_on[…] == 0» de SkinPattern._band → «solo brazos» y «zonas
# apagadas»; con el brillo escrito en la capa de los tatuajes → «los tatuajes no brillan».

const MIN_PAINTED := 50000  # aprobado 2026-12-17 (medido 785 094 y 53 432): texels (2048²) que pinta como poco cada tipo con las zonas de serie
const MAX_MS := 2000  # aprobado 2026-12-17 (medido 1,85 s y 1,1 s): recalcular la capa entera
const SEAM_STEP := 32  # PROVISIONAL (/255), como probar_dibujo_piel
const SEAM_SHARE := 0.03  # PROVISIONAL
const DRESSED_SHARE := 0.95  # aprobado 2026-12-17: con la prenda, brilla como mucho esta parte (medido 0,84)
const ARMS := 7  # región «brazos» de regiones.png
const ORANGE := [1.0, 0.5, 0.0]

var failures := 0
var repo: String
var glow_script: GDScript
var pattern_script: GDScript
var paint_script: GDScript
var body_material: GDScript
var view
var mesh: MeshInstance3D
var regions: Image
var regions_texture: Texture2D


func _initialize() -> void:
	repo = ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	glow_script = load(repo.path_join("godot/addons/creador/skin_glow.gd"))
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
	_check_shader()
	_check_save()
	_check_export()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _glow(type: String, extra := {}) -> Dictionary:
	var one := {"tipo": type}
	one.merge(extra, true)
	return glow_script.clean(one)


func _layer(glow: Dictionary) -> Image:
	return glow_script.layer(mesh, glow, regions_texture)


func _forget() -> void:
	pattern_script._cache.clear()
	paint_script._bases.clear()


func _region(index: int) -> int:
	var size: int = glow_script.SIZE
	var x := (index % size) * regions.get_width() / size
	var y := (index / size) * regions.get_height() / size
	return roundi(regions.get_pixel(x, y).r * 255.0 / 25.0)


func _check_types() -> void:
	paint_script.base_of(mesh)
	for type: String in glow_script.TYPES:
		var started := Time.get_ticks_msec()
		var image := _layer(_glow(type))
		var spent := Time.get_ticks_msec() - started
		var painted: PackedInt32Array = image.get_meta("pintados")
		print("MEDIDA %s: recalcular %d ms, %d texels" % [type, spent, painted.size()])
		check("%s: pinta en la piel en ≤ %d ms" % [type, MAX_MS], painted.size() >= MIN_PAINTED and spent <= MAX_MS,
			"%d texels, %d ms" % [painted.size(), spent])
	var unknown := _layer(_glow("otro"))
	check("tipo desconocido: no pinta y avisa", unknown.get_meta("pintados").is_empty() and unknown.get_meta("avisos").size() == 1)


func _check_zones() -> void:
	for type: String in glow_script.TYPES:
		var off := _layer(_glow(type, {"zonas": [0, 0, 0, 0, 0, 0, 0, 0, 0]}))
		check("%s: todas las zonas apagadas, nada" % type, off.get_meta("pintados").is_empty(), str(off.get_meta("pintados").size()))
		var arms := _layer(_glow(type, {"zonas": [0, 0, 0, 0, 0, 0, 1, 0, 0]}))
		var outside := 0
		var painted: PackedInt32Array = arms.get_meta("pintados")
		for i in painted:
			outside += 0 if _region(i) == ARMS else 1
		print("MEDIDA %s solo brazos: %d texels, %d fuera" % [type, painted.size(), outside])
		check("%s: solo «brazos», pinta y nada fuera de su región" % type, painted.size() >= MIN_PAINTED / 10 and outside == 0, str(outside))


func _check_seams() -> void:
	var arrays := mesh.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var size: int = glow_script.SIZE
	var first := {}
	var pairs := []
	for i in points.size():
		if first.has(points[i]):
			var j: int = first[points[i]]
			if (uvs[i] - uvs[j]).length() * size > 4.0:
				pairs.append([j, i])
		else:
			first[points[i]] = i
	for type: String in glow_script.TYPES:
		var bytes := _layer(_glow(type, {"zonas": [1, 1, 1, 1, 1, 1, 1, 1, 1]})).get_data()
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


func _outside(bytes: PackedByteArray, a: int, b: int, size: int) -> int:
	var low := 255
	var high := 0
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var j := clampi(b / size + dy, 0, size - 1) * size + clampi(b % size + dx, 0, size - 1)
			low = mini(low, bytes[j])
			high = maxi(high, bytes[j])
	return maxi(0, maxi(low - bytes[a], bytes[a] - high))


func _texel(uv: Vector2, size: int) -> int:
	return mini(floori(uv.y * size), size - 1) * size + mini(floori(uv.x * size), size - 1)


func _check_follow() -> void:
	var glow := _glow("runas")
	_forget()
	var before := _layer(glow).get_data()
	mesh.set_blend_shape_value(0, 1.0)
	var skeleton: Skeleton3D = view.species.skeleton
	var bone := skeleton.find_bone("LeftLowerArm")
	var kept := skeleton.get_bone_pose_rotation(bone)
	skeleton.set_bone_pose_rotation(bone, kept * Quaternion(Vector3.RIGHT, deg_to_rad(70.0)))
	_forget()
	var after := _layer(glow).get_data()
	mesh.set_blend_shape_value(0, 0.0)
	skeleton.set_bone_pose_rotation(bone, kept)
	check("sigue a la piel: con formas y pose cambiadas, la capa es la misma", after == before)
	_forget()
	var same := _layer(glow).get_data()
	glow["semilla"] = 7
	check("la misma semilla da la misma capa; otra semilla, otra", same == before and _layer(glow).get_data() != before)


func _check_shader() -> void:
	var material := mesh.material_override as ShaderMaterial
	var tattoo := {"biblioteca": "serie", "diseno": "corazon", "zona": "antebrazo_l", "tamano": 0.1, "color": [0.2, 0.8, 0.3]}
	body_material.set_tattoos(mesh, [tattoo])
	var ink: Image = body_material.tattoo_image(mesh).duplicate()
	body_material.set_glow(mesh, _glow("venas", {"brillo": 2.0, "color": ORANGE}))
	var layer: Texture2D = material.get_shader_parameter("skin_glow_layer")
	check("shader: capa, color y fuerza del brillo", layer != null
		and is_equal_approx(material.get_shader_parameter("skin_glow_strength"), 2.0)
		and material.get_shader_parameter("skin_glow_color") == Color(ORANGE[0], ORANGE[1], ORANGE[2]))
	check("los tatuajes no brillan: su capa no cambia con el brillo",
		body_material.tattoo_image(mesh).get_data() == ink.get_data())
	body_material.set_tattoos(mesh, [])
	var style: String = body_material.style_id(mesh)
	view.set_style_name("semirrealista")
	view.set_style_name(style)
	check("tras pasar al semirrealista y volver, sigue el brillo", material.get_shader_parameter("skin_glow_layer") != null
		and is_equal_approx(material.get_shader_parameter("skin_glow_strength"), 2.0), style)
	body_material.set_glow(mesh, {})
	var strength: Variant = material.get_shader_parameter("skin_glow_strength")
	check("sin brillo: sin capa y fuerza 0", material.get_shader_parameter("skin_glow_layer") == null
		and (strength == null or strength == 0.0) and body_material.get_glow(mesh).is_empty())


func _check_save() -> void:
	var preset: GDScript = load(repo.path_join("godot/addons/creador/preset.gd"))
	var project: GDScript = load(repo.path_join("godot/addons/creador/project_file.gd"))
	var preset_file: GDScript = load(repo.path_join("godot/app/preset_file.gd"))
	var sliders: Array = view.species.sliders
	var values: Dictionary = preset.from_text(view.species.preset_text(), view.SPECIES, sliders)["valores"]
	var colors := {"skin_color": Color(0.9, 0.8, 0.7), "garment_color": Color(0.1, 0.2, 0.3)}
	var glow := _glow("runas", {"tamano": 1.4, "semilla": 9, "brillo": 2.5, "color": ORANGE})
	var plain: String = preset.to_text(preset.to_dict("P", "humana", values, colors, true))
	check("sin brillo: el preset no lleva «brillo_piel»", not plain.contains("brillo_piel"))
	var data: Dictionary = preset.to_dict("P", "humana", values, colors, true, {}, "semirrealista", {}, {}, [], {}, [], {}, "", 0.0, glow)
	var loaded: Dictionary = preset.from_text(preset.to_text(data), "humana", sliders)
	check("preset: el brillo vuelve igual", loaded["error"] == "" and loaded["brillo_piel"] == glow, str(loaded["error"]))
	var messy := data.duplicate(true)
	messy["brillo_piel"] = {"tipo": "venas", "brillo": 9.0, "color": "rojo", "otra": 1}
	var tolerant: Dictionary = preset.from_dict(messy, "humana", sliders)
	check("lectura tolerante: brillo recortado, color de serie", tolerant["error"] == ""
		and tolerant["brillo_piel"]["brillo"] == 3.0 and tolerant["brillo_piel"]["color"] == glow_script.DEFAULT["color"]
		and not tolerant["brillo_piel"].has("otra"), str(tolerant.get("brillo_piel")))
	var opened: Dictionary = project.from_text(project.to_text(project.new_project("T", data)))
	var inside: Dictionary = preset.from_dict(opened["proyecto"]["personajes"][0]["preset"], "humana", sliders) \
		if opened["error"] == "" else {"error": opened["error"]}
	check(".gmolde: el brillo vuelve igual", inside["error"] == "" and inside["brillo_piel"] == glow, str(inside["error"]))
	body_material.set_glow(mesh, glow)
	var text: String = preset_file.to_text("", view, values)
	body_material.set_glow(mesh, {})
	preset.apply_look(mesh, preset.from_text(text, view.SPECIES, sliders))
	check("vista: guardar y abrir devuelve el brillo y su capa", body_material.get_glow(mesh) == glow
		and (mesh.material_override as ShaderMaterial).get_shader_parameter("skin_glow_layer") != null)
	for type: String in glow_script.TYPES:  # para la revisión visual: un preset por tipo (Abrir preset en el editor)
		body_material.set_glow(mesh, _glow(type))
		var file := FileAccess.open("user://brillo_piel_%s.json" % type, FileAccess.WRITE)
		file.store_string(preset_file.to_text("brillo_piel_" + type, view, values) + "\n")
		file.close()
	body_material.set_glow(mesh, {})
	check("vista sin brillo: el preset no lo lleva", not preset_file.to_text("", view, values).contains("brillo_piel"))
	print("MEDIDA presets de muestra: " + ProjectSettings.globalize_path("user://brillo_piel_<tipo>.json"))


func _check_export() -> void:
	body_material.set_glow(mesh, {})
	_export("user://brillo_piel_antes.glb")
	var before := FileAccess.get_file_as_bytes("user://brillo_piel_antes.glb")
	body_material.set_glow(mesh, _glow("venas", {"brillo": 2.0, "color": ORANGE, "zonas": [1, 1, 1, 1, 1, 1, 1, 1, 1]}))
	var started := Time.get_ticks_msec()
	var lit := _export("user://brillo_piel_venas.glb")
	print("MEDIDA exportar con brillo: %d ms" % (Time.get_ticks_msec() - started))
	var cover: Image = (mesh.material_override as ShaderMaterial).get_meta("brillo_capa")
	var bytes := cover.get_data()
	var at := -1
	for i: int in cover.get_meta("pintados"):
		if bytes[i] == 255:
			at = i
			break
	var size: int = glow_script.SIZE
	var texel := Vector2i(at % size, at / size)
	var image: Image = lit.emission_texture.get_image() if lit != null and lit.emission_texture != null else null
	if image != null:
		image.convert(Image.FORMAT_RGB8)
	check("exportar: emissiveTexture con el color y la fuerza del brillo", image != null and at >= 0
		and _distance(image.get_pixelv(texel), Color(ORANGE[0], ORANGE[1], ORANGE[2])) <= 2
		and is_equal_approx(lit.emission_energy_multiplier, 2.0),
		str(lit.emission_energy_multiplier) if lit != null else "sin material")
	body_material.set_garment_visible(mesh, true)
	var dressed := _export("user://brillo_piel_prenda.glb")
	body_material.set_garment_visible(mesh, false)
	var dressed_image: Image = dressed.emission_texture.get_image() if dressed != null and dressed.emission_texture != null else null
	var lit_count := _lit(image)
	var dressed_count := _lit(dressed_image)
	print("MEDIDA texels que brillan: %d sin prenda, %d con prenda" % [lit_count, dressed_count])
	check("exportar: bajo la prenda no brilla", dressed_count > 0 and dressed_count < lit_count * DRESSED_SHARE)
	var tres: ShaderMaterial = load("user://brillo_piel_venas.tres")
	var small: Texture2D = tres.get_shader_parameter("skin_glow_layer") if tres != null else null
	check("exportar: el .tres lleva la capa a 512² y la fuerza", small != null and small.get_size() == Vector2(512, 512)
		and is_equal_approx(tres.get_shader_parameter("skin_glow_strength"), 2.0))
	body_material.set_glow(mesh, {})
	var plain := _export("user://brillo_piel_despues.glb")
	check("sin brillo: el .glb idéntico byte a byte y sin emisión",
		FileAccess.get_file_as_bytes("user://brillo_piel_despues.glb") == before and plain != null and not plain.emission_enabled)


func _lit(image: Image) -> int:
	if image == null:
		return 0
	var data := image.get_data()
	var count := 0
	for i in range(0, data.size(), 3):
		count += 1 if data[i] > 8 else 0
	return count


## El material «cuerpo» del .glb, leído de vuelta (null si falla).
func _export(path: String) -> StandardMaterial3D:
	var error: Error = view.export_glb(path)
	if error != OK:
		check("exportar %s" % path, false, "error %d" % error)
		return null
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file(ProjectSettings.globalize_path(path), state) != OK:
		return null
	for found: Material in state.get_materials():
		if found is StandardMaterial3D and found.resource_name == "cuerpo":
			return found
	return null


func _distance(a: Color, b: Color) -> int:
	return maxi(maxi(absi(a.r8 - b.r8), absi(a.g8 - b.g8)), absi(a.b8 - b.b8))


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame
