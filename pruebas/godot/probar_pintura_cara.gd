extends SceneTree
# Paso M24a (ruta/pasos/M24a_pintura_facial.md): pintura facial (FacePaint) en la textura del .glb (SkinPaint), en el
# shader (toon_soft) y en el guardado. Con ventana.
# - Marco: el ojo izquierdo del marco cae en el lado +X de la malla (izquierda del personaje) y «abajo» llega a los labios.
# - CPU (1024²): cada diseño pinta y solo en la cara, nunca en los labios ni en la abertura del ojo; los 12, distintos;
#   la variante cambia y se repite igual; un lado deja el otro limpio; el color elegido sale tal cual en piel clara y
#   oscura; «Ninguno» e intensidad 0 dejan la piel igual.
# - Guardar y abrir (Preset), exportar (.glb pintado y .tres con los trazos) y, en la vista, cada diseño cambia la cara,
#   «Ninguno» la deja como antes y «solo izquierdo» pinta solo la mitad de la pantalla de la derecha.
# Uso: DISPLAY=:1 (ulimit -v 8000000; timeout 300 godot --path pruebas/godot -s probar_pintura_cara.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA|ERROR')
# Que detecta el fallo: en face_paint.gd paint(), sin la línea de los labios → «labios limpios»; sin el espejo
# (solo [1.0]) → «los dos lados»; sin la de EYE_KEEP → «abertura del ojo». En toon_soft paint_cover, sin la segunda
# llamada a stroke_distance → «vista: los dos lados».

const SIZE := 1024  # = el ancho de piel.png (el exportador usa 2048)
const LIGHT := Color(0.96, 0.80, 0.70)
const DARK := Color(0.36, 0.22, 0.15)
const GREEN := Color(0.2, 0.8, 0.3)
const TOLERANCE := 2  # /255
const MIN_PAINTED := 30  # PROVISIONAL: píxeles que debe pintar cada diseño en 1024²
const CHANGED := 20  # píxeles distintos para decir que algo cambia (como probar_pecas_maquillaje)
const CELL := Vector2i(320, 320)
const FACE := [0.0, 2.0, Vector3(0, 1.55, 0), 0.35]  # [yaw, pitch, objetivo, distancia], como probar_pecas_maquillaje
const FOV_NEAR := 35.0

var failures := 0
var repo: String
var body_material: GDScript
var face_paint: GDScript
var skin_paint: GDScript
var species
var zones: Image
var frame: Vector4
var view


func _initialize() -> void:
	repo = ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	body_material = load(repo.path_join("godot/addons/creador/body_material.gd"))
	face_paint = load(repo.path_join("godot/addons/creador/face_paint.gd"))
	skin_paint = load(repo.path_join("godot/addons/creador/skin_paint.gd"))
	species = load(repo.path_join("godot/addons/creador/species_data.gd")).new()
	species.load_folder(repo.path_join("godot/datos/humana"))
	zones = species.skin_zones.get_image()
	zones.clear_mipmaps()
	zones.convert(Image.FORMAT_RGBA8)
	frame = face_paint.frame(species.skin_makeup.get_image())
	_check_frame()
	_check_designs()
	_check_sides()
	_check_colors()
	root.size = Vector2i(120, 90)
	view = load(repo.path_join("godot/app/body_view.gd")).new()
	view.life_on = false  # M34: sin parpadeo (capturas estables)
	view.size = CELL
	root.add_child(view)
	await _wait(5)
	view.stretch = false
	view.viewport.size = CELL
	view.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.camera.instant = true
	view.gaze_mode = "frente"
	view.set_anime_style(true)
	body_material.set_color(view.species.mesh, "skin_color", LIGHT)
	body_material.set_garment_visible(view.species.mesh, false)
	_check_save()
	_check_export()
	await _check_render()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _paint(params: Dictionary, skin := LIGHT, size := SIZE) -> Image:
	var all: Dictionary = body_material.SKIN_START.duplicate()
	all.merge(params, true)
	all["blush_amount"] = 0.0
	all["lips_amount"] = 0.0
	if not all.has("paint_frame"):
		all["paint_frame"] = frame
	return skin_paint.skin_image(size, skin, zones, all)


## Coordenadas de la cara (FacePaint) del centro del píxel (x, y) de una imagen size².
func _face(x: int, y: int, size := SIZE) -> Vector2:
	var down := Vector2(frame.z, frame.w)
	var rel := Vector2(x + 0.5, y + 0.5) / size - Vector2(frame.x, frame.y)
	return Vector2(rel.dot(Vector2(down.y, -down.x)), rel.dot(down)) / down.length_squared()


## UV de un punto de la cara.
func _uv(p: Vector2) -> Vector2:
	var down := Vector2(frame.z, frame.w)
	return Vector2(frame.x, frame.y) + p.x * Vector2(down.y, -down.x) + p.y * down


## Píxeles distintos de la piel lisa: [cuántos, fuera de la cara, en labios, en la abertura del ojo, p.x mínimo, máximo].
func _painted(image: Image, skin := LIGHT) -> Array:
	var plain := Color8(skin.r8, skin.g8, skin.b8)
	var found := [0, 0, 0, 0, INF, -INF]
	for y in SIZE:
		for x in SIZE:
			if image.get_pixel(x, y) == plain:
				continue
			var zone := zones.get_pixel(x, y)
			var p := _face(x, y)
			found[0] += 1
			found[1] += 1 if zone.a >= 0.7 else 0
			found[2] += 1 if zone.b >= 0.5 else 0
			found[3] += 1 if (Vector2(absf(p.x) - 1.0, p.y) / face_paint.EYE_KEEP).length() < 1.0 else 0
			found[4] = minf(found[4], p.x)
			found[5] = maxf(found[5], p.x)
	return found


func _check_frame() -> void:
	var down := Vector2(frame.z, frame.w)
	var lips := 0.0  # lo más rojo de labios en el eje, de 1,8 a 2,4 (en el centro está la raja de la boca)
	for step in 13:
		lips = maxf(lips, zones.get_pixelv(Vector2i((_uv(Vector2(0.0, 1.8 + 0.05 * step)) * SIZE).floor())).b)
	check("marco: «abajo» llega a los labios (boca en (0, 2,1))", down.length() > 0.0 and lips > 0.5, "B %.2f" % lips)
	var mesh: Mesh = species.mesh.mesh
	var arrays := mesh.surface_get_arrays(0)
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var eye := _uv(Vector2(1.0, 0.0))
	var best := 0
	for i in uvs.size():
		if uvs[i].distance_squared_to(eye) < uvs[best].distance_squared_to(eye):
			best = i
	check("marco: el ojo izquierdo del marco es el de +X (izquierda del personaje)", points[best].x > 0.01,
		"%s a %.4f en UV" % [points[best], uvs[best].distance_to(eye)])
	print("MEDIDA marco: %s; media distancia entre ojos %.4f en UV" % [frame, down.length()])


func _check_designs() -> void:
	var images := []
	var bad := []
	var counts := []
	var started := Time.get_ticks_msec()
	for design in range(1, face_paint.NAMES.size()):
		var image := _paint({"paint_design": float(design)})
		var found := _painted(image)
		counts.append(found[0])
		if found[0] < MIN_PAINTED or found[1] > 0 or found[3] > 0:
			bad.append("%s %s" % [face_paint.NAMES[design], str(found.slice(0, 4))])
		images.append(image.get_data())
	print("MEDIDA píxeles pintados por diseño (1024², %d ms en total): %s" % [Time.get_ticks_msec() - started, str(counts)])
	check("cada diseño pinta, solo en la cara y nunca en la abertura del ojo", bad.is_empty(), str(bad))
	var same := 0
	for i in images.size():
		for j in range(i + 1, images.size()):
			same += 1 if images[i] == images[j] else 0
	check("los %d diseños son distintos" % images.size(), same == 0, str(same))
	var moved := _paint({"paint_design": 1.0, "paint_variant": 3.0}).get_data()
	check("variante 3: distinta de la 0 y siempre igual", moved != images[0]
		and moved == _paint({"paint_design": 1.0, "paint_variant": 3.0}).get_data())
	var plain := _paint({}).get_data()
	check("«Ninguno» e intensidad 0: la piel sin cambios", _paint({"paint_design": 0.0}).get_data() == plain
		and _paint({"paint_design": 3.0, "paint_amount": 0.0}).get_data() == plain)
	var down := Vector2(frame.z, frame.w)
	var at_mouth := frame + Vector4(down.x, down.y, 0.0, 0.0) * 2.2  # el antifaz, bajado a la boca
	var mouth := _painted(_paint({"paint_design": 9.0, "paint_frame": at_mouth}))
	check("antifaz bajado a la boca: pinta y deja los labios limpios", mouth[0] > MIN_PAINTED and mouth[2] == 0,
		str(mouth.slice(0, 3)))


func _check_sides() -> void:
	var both := _painted(_paint({"paint_design": 1.0}))
	var left := _painted(_paint({"paint_design": 1.0, "paint_side": 1.0}))
	var right := _painted(_paint({"paint_design": 1.0, "paint_side": 2.0}))
	check("rayas en los dos lados", both[4] < -0.6 and both[5] > 0.6, "x de %.2f a %.2f" % [both[4], both[5]])
	check("solo izquierdo: nada a la derecha; solo derecho: nada a la izquierda", left[0] > MIN_PAINTED and left[4] > 0.0
		and right[0] > MIN_PAINTED and right[5] < 0.0, "x %.2f / %.2f" % [left[4], right[5]])


## El color elegido, tal cual en el centro de las mejillas de payaso (intensidad 1, borde limpio).
func _check_colors() -> void:
	var at := Vector2i((_uv(Vector2(1.55, 1.0)) * SIZE).floor())
	for skin: Color in [LIGHT, DARK]:
		var image := _paint({"paint_design": 12.0, "paint_amount": 1.0, "paint_soft": 0.0, "paint_color": GREEN}, skin)
		check("color elegido en piel %s" % ("clara" if skin == LIGHT else "oscura"), _distance(image.get_pixelv(at), GREEN)
			<= TOLERANCE, _bytes(image.get_pixelv(at)))
		var half := _paint({"paint_design": 12.0, "paint_amount": 0.5, "paint_soft": 0.0, "paint_color": GREEN}, skin)
		var expected := skin.srgb_to_linear().lerp(GREEN.srgb_to_linear(), 0.5).linear_to_srgb()
		check("intensidad 0,5 en piel %s: mitad de camino" % ("clara" if skin == LIGHT else "oscura"),
			_distance(half.get_pixelv(at), expected) <= TOLERANCE, _bytes(half.get_pixelv(at)))


func _check_save() -> void:
	var mesh: MeshInstance3D = view.species.mesh
	var preset: GDScript = load(repo.path_join("godot/addons/creador/preset.gd"))
	var preset_file: GDScript = load(repo.path_join("godot/app/preset_file.gd"))
	check("marco puesto en el cuerpo anime", body_material.get_skin(mesh).has("paint_design")
		and (mesh.material_override as ShaderMaterial).get_shader_parameter("paint_frame") == frame)
	var chosen := {"paint_design": 3.0, "paint_variant": 2.0, "paint_amount": 0.7, "paint_width": 1.4, "paint_soft": 0.3,
		"paint_side": 1.0}
	for key: String in chosen:
		body_material.set_skin(mesh, key, chosen[key])
	body_material.set_color(mesh, "paint_color", GREEN)
	var values: Dictionary = preset.from_text(view.species.preset_text(), view.SPECIES, view.species.sliders)["valores"]
	var text: String = preset_file.to_text("", view, values)
	for key: String in body_material.SKIN_START:
		body_material.set_skin(mesh, key, body_material.SKIN_START[key])
	body_material.set_color(mesh, "paint_color", body_material.EXTRA_COLORS["paint_color"])
	var strokes: Variant = (mesh.material_override as ShaderMaterial).get_shader_parameter("paint_strokes")
	check("quitar el diseño: sin trazos", strokes is PackedVector4Array and Array(strokes).all(func(v: Vector4) -> bool:
		return v == Vector4.ZERO))
	var loaded: Dictionary = preset.from_text(text, view.SPECIES, view.species.sliders)
	check("abrir el preset guardado: sin error", loaded["error"] == "", str(loaded["error"]))
	if loaded["error"] != "":
		return
	preset.apply_look(mesh, loaded)
	var skin: Dictionary = body_material.get_skin(mesh)
	var back := chosen.keys().filter(func(k: String) -> bool: return absf(skin[k] - chosen[k]) > 0.001)
	var color: Color = body_material.get_color(mesh, "paint_color")
	check("guardar y abrir: el diseño, sus valores y su color vuelven", back.is_empty() and _distance(color, GREEN) <= 1,
		str(back) + " " + str(color))
	check("abrir: los trazos son los del diseño", (mesh.material_override as ShaderMaterial).get_shader_parameter("paint_strokes")
		== face_paint.strokes(3, 2))


func _check_export() -> void:
	var mesh: MeshInstance3D = view.species.mesh
	for key: String in body_material.SKIN_START:
		body_material.set_skin(mesh, key, body_material.SKIN_START[key])
	var plain := _export("user://pintura_serie.glb")
	body_material.set_skin(mesh, "paint_design", 12.0)
	body_material.set_skin(mesh, "paint_amount", 1.0)
	body_material.set_skin(mesh, "paint_soft", 0.0)
	body_material.set_color(mesh, "paint_color", GREEN)
	var started := Time.get_ticks_msec()
	var made := _export("user://pintura_payaso.glb")
	print("MEDIDA exportar con pintura facial: %d ms" % (Time.get_ticks_msec() - started))
	var at := Vector2i((_uv(Vector2(1.55, 1.0)) * 2048).floor())
	check("exportar: el .glb lleva la pintura con su color", made != null and plain != null
		and _distance(made.get_pixelv(at), GREEN) <= TOLERANCE and _distance(plain.get_pixelv(at), GREEN) > 40,
		_bytes(made.get_pixelv(at)) if made != null else "sin textura")
	var tres: ShaderMaterial = load("user://pintura_payaso.tres")
	check("exportar: el .tres lleva el diseño, el marco y los trazos", tres != null
		and tres.get_shader_parameter("paint_design") == 12.0 and tres.get_shader_parameter("paint_frame") == frame
		and tres.get_shader_parameter("paint_strokes") == face_paint.strokes(12, 0))
	body_material.set_skin(mesh, "paint_design", 0.0)
	body_material.set_color(mesh, "paint_color", body_material.EXTRA_COLORS["paint_color"])


func _check_render() -> void:
	var mesh: MeshInstance3D = view.species.mesh
	for key: String in body_material.SKIN_START:
		body_material.set_skin(mesh, key, body_material.SKIN_START[key])
	var before := await _capture()
	var counts := []
	var still := []
	for design in range(1, face_paint.NAMES.size()):
		body_material.set_skin(mesh, "paint_design", float(design))
		var changed := _different(before, await _capture())
		counts.append(changed)
		if changed <= CHANGED:
			still.append(face_paint.NAMES[design])
	print("MEDIDA píxeles de la cara cambiados por diseño (vista %s): %s" % [CELL, str(counts)])
	check("vista: cada diseño cambia la cara", still.is_empty(), str(still))
	body_material.set_skin(mesh, "paint_design", 0.0)
	check("vista: «Ninguno» deja la cara como antes", _different(before, await _capture()) == 0)
	body_material.set_skin(mesh, "paint_design", 1.0)
	var both := _halves(before, await _capture())
	check("vista: los dos lados pintan las dos mitades", both[0] > CHANGED and both[1] > CHANGED, str(both))
	body_material.set_skin(mesh, "paint_side", 1.0)
	var halves := _halves(before, await _capture())
	check("vista: solo izquierdo pinta a la derecha de la pantalla (la izquierda del personaje)",
		halves[1] > CHANGED and halves[0] <= CHANGED, str(halves))
	body_material.set_skin(mesh, "paint_design", 0.0)
	body_material.set_skin(mesh, "paint_side", 0.0)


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
	camera.yaw = FACE[0]
	camera.pitch = FACE[1]
	camera.zoom = 1.0
	camera.goal_target = FACE[2]
	camera.target = FACE[2]
	camera.goal_distance = 1.0
	camera.fit_distance = 1.0
	camera.distance = 1.0
	camera.fov = rad_to_deg(2.0 * atan(FACE[3] * tan(deg_to_rad(FOV_NEAR) / 2.0)))
	camera.snap()
	await _wait(10)
	var image: Image = view.viewport.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	return image


func _different(a: Image, b: Image) -> int:
	var halves := _halves(a, b)
	return halves[0] + halves[1]


## Píxeles distintos en la mitad izquierda y en la derecha de la imagen.
func _halves(a: Image, b: Image) -> Array:
	var counts := [0, 0]
	for y in a.get_height():
		for x in a.get_width():
			var p := a.get_pixel(x, y)
			var q := b.get_pixel(x, y)
			if absf(p.r - q.r) + absf(p.g - q.g) + absf(p.b - q.b) > 3.0 / 255.0:
				counts[0 if x < a.get_width() / 2 else 1] += 1
	return counts


func _distance(a: Color, b: Color) -> int:
	return maxi(maxi(absi(a.r8 - b.r8), absi(a.g8 - b.g8)), absi(a.b8 - b.b8))


func _bytes(color: Color) -> String:
	return "(%d,%d,%d)" % [color.r8, color.g8, color.b8]


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame
