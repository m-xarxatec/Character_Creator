extends SceneTree
# Paso M24b (ruta/pasos/M24b_maquillaje_cara.md): base, contorno, iluminador y formas de rubor y labios (FaceMakeup) en
# la textura del .glb (SkinPaint), en el shader (toon_soft) y en el guardado. Con ventana.
# - CPU (1024²): todo a 0 deja la piel igual; base solo en la cara (tono +1 más clara, −1 más oscura); cada forma de
#   contorno oscurece y de iluminador aclara, distintas, solo en la cara, sin ojo ni labios; el iluminador elegido va
#   hacia su color; cada forma de rubor cambia solo la cara; cada forma de labios cambia solo los labios. Piel clara y
#   oscura.
# - Guardar y abrir (Preset), exportar (.glb = la misma pintura de la CPU; .tres con los trazos) y, en la vista, cada
#   control cambia la cara, todo a 0 la deja como antes y las formas pintan las dos mitades.
# Uso: DISPLAY=:1 (ulimit -v 8000000; timeout 300 godot --path pruebas/godot -s probar_maquillaje_cara.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA|ERROR')
# Que detecta el fallo: en skin_paint.gd _made_up, sin `* off_lips` en el iluminador → «iluminador … sin labios»; en
# toon_soft makeup_cover, sin la segunda makeup_distance (el espejo) → «vista: … las dos mitades».

const SIZE := 1024  # = el ancho de piel.png (el exportador usa 2048: cada píxel de piel.png, 2×2)
const LIGHT := Color(0.96, 0.80, 0.70)
const DARK := Color(0.36, 0.22, 0.15)
const GREEN := Color(0.2, 0.8, 0.3)
const TOLERANCE := 2  # /255
const MIN_PAINTED := 30  # PROVISIONAL: píxeles que debe cambiar cada forma en 1024²
const CHANGED := 20  # píxeles distintos para decir que algo cambia (como probar_pintura_cara)
const CELL := Vector2i(320, 320)
const FACE := [0.0, 2.0, Vector3(0, 1.55, 0), 0.35]  # como probar_pintura_cara
const FOV_NEAR := 35.0
const NEW_KEYS := ["base_amount", "base_tone", "contour_amount", "contour_shape", "glow_amount", "glow_shape", "glow_pick",
	"blush_shape", "lips_shape"]

var failures := 0
var repo: String
var body_material: GDScript
var face_makeup: GDScript
var skin_paint: GDScript
var species
var zones: Image
var frame: Vector4
var view


func _initialize() -> void:
	repo = ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	body_material = load(repo.path_join("godot/addons/creador/body_material.gd"))
	face_makeup = load(repo.path_join("godot/addons/creador/face_makeup.gd"))
	skin_paint = load(repo.path_join("godot/addons/creador/skin_paint.gd"))
	species = load(repo.path_join("godot/addons/creador/species_data.gd")).new()
	species.load_folder(repo.path_join("godot/datos/humana"))
	zones = species.skin_zones.get_image()
	zones.clear_mipmaps()
	zones.convert(Image.FORMAT_RGBA8)
	frame = load(repo.path_join("godot/addons/creador/face_paint.gd")).frame(species.skin_makeup.get_image())
	var started := Time.get_ticks_msec()
	_check_strokes()
	_check_off()
	for skin: Color in [LIGHT, DARK]:
		_check_base(skin)
		_check_layer(skin, "contour", face_makeup.CONTOUR_NAMES, -1.0)
		_check_layer(skin, "glow", face_makeup.GLOW_NAMES, 1.0)
	_check_glow_pick()
	_check_blush()
	_check_lips()
	print("MEDIDA pruebas de CPU: %d ms" % (Time.get_ticks_msec() - started))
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


## La piel pintada por la CPU con SKIN_START + params (sin rubor ni labios, salvo que params los traiga).
func _paint(params: Dictionary, skin := LIGHT, drop_new := false) -> Image:
	var all: Dictionary = body_material.SKIN_START.duplicate()
	all["blush_amount"] = 0.0
	all["lips_amount"] = 0.0
	all.merge(params, true)
	if drop_new:
		for key: String in NEW_KEYS:
			all.erase(key)
	all["paint_frame"] = frame
	return skin_paint.skin_image(SIZE, skin, zones, all)


## Coordenadas de la cara del centro del píxel (x, y), como FacePaint.
func _face(x: int, y: int) -> Vector2:
	var down := Vector2(frame.z, frame.w)
	var rel := Vector2(x + 0.5, y + 0.5) / SIZE - Vector2(frame.x, frame.y)
	return Vector2(rel.dot(Vector2(down.y, -down.x)), rel.dot(down)) / down.length_squared()


func _uv(p: Vector2) -> Vector2:
	var down := Vector2(frame.z, frame.w)
	return Vector2(frame.x, frame.y) + p.x * Vector2(down.y, -down.x) + p.y * down


## Píxeles de b distintos de a: [cuántos, fuera de la cara (A ≥ 0,7), en la abertura del ojo, en labios (B ≥ 0,5),
## cambio medio de claridad (media de R, G y B, 0–255), cuántos con x > 0, cuántos con x < 0].
func _diff(a: Image, b: Image) -> Array:
	var one := a.get_data()
	var two := b.get_data()
	var zone_bytes := zones.get_data()
	var found := [0, 0, 0, 0, 0.0, 0, 0]
	for i in SIZE * SIZE:
		var j := 3 * i
		if one[j] == two[j] and one[j + 1] == two[j + 1] and one[j + 2] == two[j + 2]:
			continue
		var x := i % SIZE
		var y := i / SIZE
		var p := _face(x, y)
		found[0] += 1
		found[1] += 1 if zone_bytes[4 * i + 3] >= 0.7 * 255 else 0
		found[2] += 1 if (Vector2(absf(p.x) - 1.0, p.y) / face_makeup.EYE_KEEP).length() < 1.0 else 0
		found[3] += 1 if zone_bytes[4 * i + 2] >= 0.5 * 255 else 0
		found[4] += (two[j] + two[j + 1] + two[j + 2] - one[j] - one[j + 1] - one[j + 2]) / 3.0
		found[5] += 1 if p.x > 0.0 else 0
		found[6] += 1 if p.x < 0.0 else 0
	if found[0] > 0:
		found[4] /= found[0]
	return found


func _check_strokes() -> void:
	var bad := []
	for shapes: Array in [face_makeup.BLUSH, face_makeup.CONTOUR, face_makeup.GLOW]:
		for shape: Array in shapes:
			for s: Array in shape:
				if s[0] < 0.0 or s[2] < 0.0 or s[6] <= 0.0:
					bad.append(s)
	check("trazos: todos del lado izquierdo (x ≥ 0) y con difuminado", bad.is_empty(), str(bad))
	var most: int = face_makeup._list(5, 3, 3).size()
	check("trazos: el máximo cabe en makeup_strokes", most <= face_makeup.MAX_STROKES, str(most))
	check("formas: tantas como el rango de su barra", body_material.SKIN["blush_shape"][1] == face_makeup.BLUSH_NAMES.size() - 1
		and body_material.SKIN["contour_shape"][1] == face_makeup.CONTOUR_NAMES.size() - 1
		and body_material.SKIN["glow_shape"][1] == face_makeup.GLOW_NAMES.size() - 1
		and body_material.SKIN["lips_shape"][1] == face_makeup.LIPS_NAMES.size() - 1)


## Todo a 0 (con rubor y labios de serie): idéntico a sin las claves nuevas; formas sin cantidad, también.
func _check_off() -> void:
	var serie := {"blush_amount": body_material.SKIN_START["blush_amount"], "lips_amount": body_material.SKIN_START["lips_amount"]}
	var before := _paint(serie, LIGHT, true).get_data()
	check("todo a 0: la piel idéntica a la de antes", _paint(serie).get_data() == before)
	var shapes := serie.merged({"contour_shape": 3.0, "glow_shape": 2.0, "base_tone": 1.0})
	check("formas y tono sin cantidad: la piel idéntica", _paint(shapes).get_data() == before)


func _check_base(skin: Color) -> void:
	var name := "clara" if skin == LIGHT else "oscura"
	var plain := _paint({}, skin)
	var values := []
	var bad := []
	for tone: float in [-1.0, 0.0, 1.0]:
		var found := _diff(plain, _paint({"base_amount": 1.0, "base_tone": tone}, skin))
		values.append(found[4])
		if found[0] < MIN_PAINTED or found[1] > 0:
			bad.append("%s %s" % [tone, str(found.slice(0, 4))])
	print("MEDIDA base en piel %s: cambio medio de claridad con tono -1, 0, 1: %s" % [name, str(values)])
	check("base en piel %s: pinta, solo en la cara" % name, bad.is_empty(), str(bad))
	check("base en piel %s: tono -1 más oscura que la piel y tono 1 más clara" % name, values[0] < -2.0 and values[2] > 2.0,
		str(values))


## Contorno (sign −1: oscurece) o iluminador (1: aclara): cada forma pinta, distinta, solo en la cara, sin ojo ni labios.
func _check_layer(skin: Color, layer: String, names: Array, sign: float) -> void:
	var name := "clara" if skin == LIGHT else "oscura"
	var title := "contorno" if layer == "contour" else "iluminador"
	var plain := _paint({}, skin)
	var images := []
	var bad := []
	var counts := []
	for shape in names.size():
		var image := _paint({layer + "_amount": 1.0, layer + "_shape": float(shape)}, skin)
		var found := _diff(plain, image)
		counts.append(found[0])
		if found[0] < MIN_PAINTED or found[1] > 0 or found[2] > 0 or found[3] > 0 or found[4] * sign <= 0.0 \
				or found[5] < MIN_PAINTED or found[6] < MIN_PAINTED:
			bad.append("%s %s" % [names[shape], str(found)])
		images.append(image.get_data())
	print("MEDIDA %s en piel %s, píxeles por forma: %s" % [title, name, str(counts)])
	check("%s en piel %s: cada forma %s, en los dos lados, solo en la cara, sin ojo ni labios" % [title, name,
		"oscurece" if sign < 0.0 else "aclara"], bad.is_empty(), str(bad))
	var same := 0
	for i in images.size():
		for j in range(i + 1, images.size()):
			same += 1 if images[i] == images[j] else 0
	check("%s en piel %s: las %d formas, distintas" % [title, name, images.size()], same == 0, str(same))


func _check_glow_pick() -> void:
	var at := Vector2i((_uv(Vector2(1.75, 0.43)) * SIZE).floor())  # lo alto del pómulo (CHEEKBONE)
	var plain := _paint({"glow_amount": 1.0}).get_pixelv(at)
	var picked := _paint({"glow_amount": 1.0, "glow_pick": 1.0, "glow_color": GREEN}).get_pixelv(at)
	check("iluminador elegido: va hacia su color", _distance(picked, GREEN) < _distance(plain, GREEN) - 40,
		"%s → %s" % [_bytes(plain), _bytes(picked)])


## Cada forma de rubor (cantidad 1): distinta de la natural y de las demás; fuera de la cara, igual que la natural; en la
## abertura del ojo no pinta donde la natural no pintaba (en el borde de la cara queda algo del natural, como en toon_soft).
func _check_blush() -> void:
	var bare := _paint({})
	var natural := _paint({"blush_amount": 1.0})
	var images := []
	var bad := []
	for shape in range(1, face_makeup.BLUSH_NAMES.size()):
		var image := _paint({"blush_amount": 1.0, "blush_shape": float(shape)})
		var found := _diff(natural, image)
		var in_eye := _new_in_eye(bare, natural, image)
		if found[0] < MIN_PAINTED or found[1] > 0 or in_eye > 0:
			bad.append("%s %s ojo %d" % [face_makeup.BLUSH_NAMES[shape], str(found.slice(0, 4)), in_eye])
		images.append(image.get_data())
	check("rubor: cada forma cambia la cara y nada más (ni la abertura del ojo)", bad.is_empty(), str(bad))
	var same := 0
	for i in images.size():
		for j in range(i + 1, images.size()):
			same += 1 if images[i] == images[j] else 0
	check("rubor: las %d formas, distintas" % images.size(), same == 0, str(same))


## Píxeles de la abertura del ojo que image pinta (distintos de bare) y natural no.
func _new_in_eye(bare: Image, natural: Image, image: Image) -> int:
	var count := 0
	for y in SIZE:
		for x in SIZE:
			var p := _face(x, y)
			if (Vector2(absf(p.x) - 1.0, p.y) / face_makeup.EYE_KEEP).length() >= 1.0:
				continue
			var plain := bare.get_pixel(x, y)
			count += 1 if image.get_pixel(x, y) != plain and natural.get_pixel(x, y) == plain else 0
	return count


## Cada forma de labios (cantidad 1) cambia solo junto a los labios; «Centro» deja limpias las comisuras; «Degradado»,
## menos color en ellas que el natural.
func _check_lips() -> void:
	var bare := _paint({})
	var natural := _paint({"lips_amount": 1.0})
	var bad := []
	var images := []
	for shape in range(1, face_makeup.LIPS_NAMES.size()):
		var image := _paint({"lips_amount": 1.0, "lips_shape": float(shape)})
		var found := _diff(natural, image)
		var outside := _outside_lips(natural, image)
		if found[0] < MIN_PAINTED or outside > 0:
			bad.append("%s %d fuera %d" % [face_makeup.LIPS_NAMES[shape], found[0], outside])
		images.append(image)
	check("labios: cada forma cambia los labios y nada más", bad.is_empty(), str(bad))
	var corner := _corner()
	var plain := bare.get_pixelv(corner)
	check("labios «Centro»: la comisura sin color", _distance(images[1].get_pixelv(corner), plain) <= TOLERANCE,
		"%s / piel %s" % [_bytes(images[1].get_pixelv(corner)), _bytes(plain)])
	check("labios «Degradado»: menos color en la comisura que los naturales",
		_distance(images[0].get_pixelv(corner), plain) + 10 < _distance(natural.get_pixelv(corner), plain),
		"%s / %s" % [_bytes(images[0].get_pixelv(corner)), _bytes(natural.get_pixelv(corner))])


## Píxeles distintos lejos de los labios (fuera de |x| < 0,7 y 1,5 < y < 2,8).
func _outside_lips(a: Image, b: Image) -> int:
	var one := a.get_data()
	var two := b.get_data()
	var count := 0
	for i in SIZE * SIZE:
		if one[3 * i] == two[3 * i] and one[3 * i + 1] == two[3 * i + 1] and one[3 * i + 2] == two[3 * i + 2]:
			continue
		var p := _face(i % SIZE, i / SIZE)
		count += 0 if absf(p.x) < 0.7 and p.y > 1.5 and p.y < 2.8 else 1
	return count


## Un píxel de labio (B > 0,5) cerca de la comisura izquierda (x ≈ 0,32).
func _corner() -> Vector2i:
	var best := Vector2i.ZERO
	var most := 0.0
	for step in 30:
		var at := Vector2i((_uv(Vector2(0.32, 1.8 + 0.02 * step)) * SIZE).floor())
		if zones.get_pixelv(at).b > most and zones.get_pixelv(at).a < 0.3:
			most = zones.get_pixelv(at).b
			best = at
	return best


func _check_save() -> void:
	var mesh: MeshInstance3D = view.species.mesh
	var preset: GDScript = load(repo.path_join("godot/addons/creador/preset.gd"))
	var preset_file: GDScript = load(repo.path_join("godot/app/preset_file.gd"))
	var chosen := {"base_amount": 0.6, "base_tone": -0.5, "contour_amount": 0.7, "contour_shape": 2.0, "glow_amount": 0.5,
		"glow_shape": 3.0, "glow_pick": 0.4, "blush_shape": 4.0, "lips_shape": 1.0}
	for key: String in chosen:
		body_material.set_skin(mesh, key, chosen[key])
	body_material.set_color(mesh, "glow_color", GREEN)
	var values: Dictionary = preset.from_text(view.species.preset_text(), view.SPECIES, view.species.sliders)["valores"]
	var text: String = preset_file.to_text("", view, values)
	for key: String in body_material.SKIN_START:
		body_material.set_skin(mesh, key, body_material.SKIN_START[key])
	body_material.set_color(mesh, "glow_color", body_material.EXTRA_COLORS["glow_color"])
	check("quitar el maquillaje: trazos de las formas de serie", (mesh.material_override as ShaderMaterial).get_shader_parameter(
		"makeup_strokes") == face_makeup.strokes(0, 0, 0))
	var loaded: Dictionary = preset.from_text(text, view.SPECIES, view.species.sliders)
	check("abrir el preset guardado: sin error", loaded["error"] == "", str(loaded["error"]))
	if loaded["error"] != "":
		return
	preset.apply_look(mesh, loaded)
	var skin: Dictionary = body_material.get_skin(mesh)
	var back := chosen.keys().filter(func(k: String) -> bool: return absf(skin[k] - chosen[k]) > 0.001)
	var color: Color = body_material.get_color(mesh, "glow_color")
	check("guardar y abrir: los valores y el color del iluminador vuelven", back.is_empty() and _distance(color, GREEN) <= 1,
		str(back) + " " + str(color))
	check("abrir: los trazos son los de las formas", (mesh.material_override as ShaderMaterial).get_shader_parameter(
		"makeup_strokes") == face_makeup.strokes(4, 2, 3))
	for key: String in body_material.SKIN_START:
		body_material.set_skin(mesh, key, body_material.SKIN_START[key])
	body_material.set_color(mesh, "glow_color", body_material.EXTRA_COLORS["glow_color"])


func _check_export() -> void:
	var mesh: MeshInstance3D = view.species.mesh
	var plain := _export("user://maquillaje_serie.glb")
	var chosen := {"base_amount": 0.5, "base_tone": 0.5, "contour_amount": 1.0, "contour_shape": 3.0, "glow_amount": 1.0,
		"glow_shape": 3.0, "blush_shape": 2.0, "lips_shape": 2.0}
	for key: String in chosen:
		body_material.set_skin(mesh, key, chosen[key])
	var started := Time.get_ticks_msec()
	var made := _export("user://maquillaje_cara.glb")
	print("MEDIDA exportar con maquillaje de cara: %d ms" % (Time.get_ticks_msec() - started))
	var params: Dictionary = body_material.get_skin(mesh)
	for name: String in ["blush_color", "lips_color", "freckle_color", "glow_color"]:
		params[name] = body_material.get_color(mesh, name)
	params["paint_frame"] = frame
	var cpu: Image = skin_paint.skin_image(SIZE, body_material.get_color(mesh, "skin_color"), zones, params)
	var hollow := _uv(Vector2(2.25, 1.45))  # el centro del contorno bajo el pómulo
	var at := Vector2i((hollow * SIZE).floor())
	var worst := 0
	for p: Vector2 in [Vector2(2.25, 1.45), Vector2(1.75, 0.43), Vector2(0.0, 0.5), Vector2(1.5, 1.0), Vector2(0.3, 2.13)]:
		var here := Vector2i((_uv(p) * SIZE).floor())
		if made != null:
			worst = maxi(worst, _distance(made.get_pixelv(here * 2), cpu.get_pixelv(here)))
	check("exportar: el .glb lleva el maquillaje (= la pintura de la CPU)", made != null and plain != null and worst <= TOLERANCE
		and _value(made.get_pixelv(at * 2)) < _value(plain.get_pixelv(at * 2)) - 5, "peor %d; contorno %s / sin %s" % [worst,
		_bytes(made.get_pixelv(at * 2)), _bytes(plain.get_pixelv(at * 2))] if made != null and plain != null else "sin textura")
	var tres: ShaderMaterial = load("user://maquillaje_cara.tres")
	check("exportar: el .tres lleva las cantidades, el marco y los trazos", tres != null
		and tres.get_shader_parameter("contour_amount") == 1.0 and tres.get_shader_parameter("paint_frame") == frame
		and tres.get_shader_parameter("makeup_strokes") == face_makeup.strokes(2, 3, 3))
	for key: String in body_material.SKIN_START:
		body_material.set_skin(mesh, key, body_material.SKIN_START[key])


func _check_render() -> void:
	var mesh: MeshInstance3D = view.species.mesh
	for key: String in body_material.SKIN_START:
		body_material.set_skin(mesh, key, body_material.SKIN_START[key])
	var before := await _capture()
	var still := []
	var counts := []
	var one_side := []
	var cases := [["base", {"base_amount": 1.0, "base_tone": 1.0}]]
	for shape in face_makeup.CONTOUR_NAMES.size():
		cases.append(["contorno %d" % shape, {"contour_amount": 1.0, "contour_shape": float(shape)}])
	for shape in face_makeup.GLOW_NAMES.size():
		cases.append(["iluminador %d" % shape, {"glow_amount": 1.0, "glow_shape": float(shape)}])
	for shape in range(1, face_makeup.BLUSH_NAMES.size()):
		cases.append(["rubor %d" % shape, {"blush_amount": 1.0, "blush_shape": float(shape)}])
	for shape in range(1, face_makeup.LIPS_NAMES.size()):
		cases.append(["labios %d" % shape, {"lips_amount": 1.0, "lips_shape": float(shape)}])
	for item: Array in cases:
		var reference := before
		if item[1].has("blush_shape") or item[1].has("lips_shape"):  # la forma, contra la natural con la misma cantidad
			var amount_key: String = "blush_amount" if item[1].has("blush_shape") else "lips_amount"
			body_material.set_skin(mesh, amount_key, 1.0)
			reference = await _capture()
		for key: String in item[1]:
			body_material.set_skin(mesh, key, item[1][key])
		var halves := _halves(reference, await _capture())
		counts.append(halves[0] + halves[1])
		if halves[0] + halves[1] <= CHANGED:
			still.append(item[0])
		elif not item[0].begins_with("labios") and (halves[0] <= CHANGED or halves[1] <= CHANGED):
			one_side.append("%s %s" % [item[0], str(halves)])
		for key: String in body_material.SKIN_START:
			body_material.set_skin(mesh, key, body_material.SKIN_START[key])
	print("MEDIDA píxeles de la cara cambiados (vista %s): %s" % [CELL, str(counts)])
	check("vista: cada control cambia la cara", still.is_empty(), str(still))
	check("vista: base, contorno, iluminador y rubor en las dos mitades", one_side.is_empty(), str(one_side))
	check("vista: todo a 0 deja la cara como antes", _different(before, await _capture()) == 0)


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


func _value(color: Color) -> int:
	return maxi(maxi(color.r8, color.g8), color.b8)


func _distance(a: Color, b: Color) -> int:
	return maxi(maxi(absi(a.r8 - b.r8), absi(a.g8 - b.g8)), absi(a.b8 - b.b8))


func _bytes(color: Color) -> String:
	return "(%d,%d,%d)" % [color.r8, color.g8, color.b8]


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame
