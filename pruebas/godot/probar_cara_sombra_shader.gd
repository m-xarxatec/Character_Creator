extends SceneTree
# Paso D23b (ruta/pasos/D23_sombra_cara_limpia.md §5.2 y §6): sombra de cara limpia en toon_soft. Sin ventana: lo
# visual lo juzga el usuario abriendo el editor.
# - Claves de BodyMaterial (SKIN, SKIN_START, SOFT_DEFAULTS; no en el clásico) y uniform con sus rangos; toon_soft, el ojo
#   y el clásico compilan; light() pasa la luz al mundo (INV_VIEW_MATRIX) antes de face_lit.
# - SpeciesData carga cara_sombra.png (y null sin él); set_skin_maps pone face_shadow_map; el mapa sobrevive al cambio
#   de estilo; el .tres lo lleva (256², RG8) solo si face_sdf > 0.
# - La fórmula del shader (face_sdf_data.z de fragment() y face_lit), evaluada con Expression en los vértices de la cara
#   (A de piel.png < 0,5), con sus UV en cara_sombra.png y la cabeza de la especie en reposo (BodyView.head_of):
#   face_sdf 0 o sin mapa → igual que hoy; luz de frente → cara entera en luz; de lado (derecha del personaje, −X) → en
#   sombra el lado lejano (x > 0) y no el cercano; la altura de la luz no cuenta (3a); por detrás → toda en sombra;
#   girando la luz, ningún punto vuelve a la luz; girar hair_head 90° = girar la luz 90°.
# - Control negativo dentro de la prueba: la misma fórmula sin «mat3(hair_head) *» → girar la cabeza no mueve la sombra.
# Uso: (ulimit -v 4000000; timeout 300 godot --headless --path pruebas/godot -s probar_cara_sombra_shader.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA|ERROR')
# Que detecta el fallo: en toon_soft face_lit, «vec3 head = light;» → «girar la cabeza 90° = girar la luz» falla.

const FRONT_LIT := 0.99  # PROVISIONAL: con la luz de frente, parte de la cara (vértices) en luz, como mínimo
const FAR_DARK := 0.95  # PROVISIONAL: con la luz de lado, parte del lado lejano (|x| > SIDE m) en sombra, como mínimo
const NEAR_LIT := 0.95  # PROVISIONAL: y del lado cercano en luz, como mínimo
const SIDE := 0.03  # m desde el centro de la cabeza
const HEIGHT_SAME := 0.001  # PROVISIONAL: con la luz subida 45° (en la cabeza), diferencia máxima con la horizontal (medida 0,00008)
const TURN := PI / 2.0

var failures := 0
var repo: String
var addon: String
var body_material: GDScript
var species
var code: String
var shadow_map: Image
var zones: Image
var points: Array[Dictionary] = []  # vértices de la cara: {"x", "zone" (A de piel.png), "map" (cara_sombra.png)}


func _initialize() -> void:
	repo = ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	addon = repo.path_join("godot/addons/creador")
	body_material = load(addon.path_join("body_material.gd"))
	code = FileAccess.get_file_as_string(addon.path_join("toon_soft.gdshader"))
	_check_keys()
	for file: String in ["toon_soft.gdshader", "eye_layers.gdshader", "toon.gdshader"]:
		_check_compiles(file)
	_check_light_text()
	species = load(addon.path_join("species_data.gd")).new()
	if species.load_folder(repo.path_join("godot/datos/humana")):
		print("ERROR: ", species.error)
		quit(1)
		return
	root.add_child(species.scene)
	await process_frame
	check("la especie carga cara_sombra.png (1024²)", species.face_shadow != null and species.face_shadow.get_width() == 1024)
	_check_missing()
	shadow_map = Image.load_from_file(repo.path_join("godot/datos/humana/cara_sombra.png"))
	zones = Image.load_from_file(repo.path_join("godot/datos/humana/piel.png"))
	_collect_points()
	var head: Transform3D = load(repo.path_join("godot/app/body_view.gd")).head_of(species.skeleton)
	var forward := head.basis * Vector3(0, 0, 1)
	print("MEDIDA +Z del mundo en la cabeza en reposo: %s (%.1f° de +Z)" % [forward, rad_to_deg(forward.angle_to(Vector3(0, 0, 1)))])
	var formula := _formula(code)
	check("face_lit y face_sdf_data.z se leen del shader", formula.size() == 7, str(formula.keys()))
	if formula.size() == 7:
		_check_formula(formula, head)
		_check_negative(head)
	_check_material()
	species.scene.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _check_keys() -> void:
	var ok: bool = body_material.SKIN.get("face_sdf") == [0.0, 1.0] and body_material.SKIN.get("face_sdf_soft") == [0.0, 0.2]
	ok = ok and body_material.SKIN_START.get("face_sdf") == 0.0 and body_material.SKIN_START.get("face_sdf_soft") == 0.02
	ok = ok and body_material.SOFT_DEFAULTS.get("face_sdf") == 0.0 and body_material.SOFT_DEFAULTS.get("face_sdf_soft") == 0.02
	ok = ok and not body_material.DEFAULTS.has("face_sdf") and "face_shadow_map" in body_material.KEEP_ON_SWITCH
	check("claves: face_sdf 0–1 (serie 0, decisión 1b) y face_sdf_soft 0–0,2 (serie 0,02); no en el clásico", ok)


func _check_compiles(file: String) -> void:
	var shader := Shader.new()
	shader.code = FileAccess.get_file_as_string(addon.path_join(file))
	var names := {}
	for uniform: Dictionary in shader.get_shader_uniform_list():
		var hint: PackedStringArray = uniform["hint_string"].split(",")
		names[uniform["name"]] = Vector2(float(hint[0]), float(hint[1])) if hint.size() >= 2 else Vector2(-1, -1)
	check("%s compila (%d uniform)" % [file, names.size()], names.size() > 30)
	if file == "toon_soft.gdshader":
		check("toon_soft: uniform de la sombra de cara con sus rangos", names.has("face_shadow_map")
			and names.get("face_sdf") == Vector2(0, 1) and names.get("face_sdf_soft") == Vector2(0, 0.2))
	elif file == "toon.gdshader":
		check("el clásico no se toca (sin face_sdf)", not names.has("face_sdf") and not shader.code.contains("face_lit"))


## light() (bloque común): la luz al mundo antes de face_lit, en los dos tonos.
func _check_light_text() -> void:
	var start := code.find("void light()")
	var body := code.substr(start, code.find("\n}", start) - start)
	check("light(): la luz al mundo con INV_VIEW_MATRIX y face_lit en la luz y en el tono medio",
		body.contains("vec3 light_in_world = (INV_VIEW_MATRIX * vec4(LIGHT, 0.0)).xyz;")
		and body.contains("lit = face_lit(lit, light_in_world);") and body.count(", light_in_world)") == 2)
	check("fragment(): los umbrales del mapa a face_sdf_data.xy", code.contains("face_sdf_data = vec3(face_map.rg, "))


## Sin cara_sombra.png (copia de la especie sin él), la especie carga y face_shadow es null.
func _check_missing() -> void:
	var folder := repo.path_join("godot/datos/humana")
	var copy := OS.get_user_data_dir().path_join("prueba_cara_sombra")
	for sub in ["", "presets"]:
		DirAccess.make_dir_recursive_absolute(copy.path_join(sub))
		for file in DirAccess.get_files_at(folder.path_join(sub)):
			DirAccess.copy_absolute(folder.path_join(sub).path_join(file), copy.path_join(sub).path_join(file))
	DirAccess.remove_absolute(copy.path_join("cara_sombra.png"))
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(copy.path_join("manifiesto.json")))
	manifest["files"].erase("cara_sombra.png")
	FileAccess.open(copy.path_join("manifiesto.json"), FileAccess.WRITE).store_string(JSON.stringify(manifest))
	var other = load(addon.path_join("species_data.gd")).new()
	var error: String = other.load_folder(copy)
	check("sin cara_sombra.png: la especie carga y face_shadow es null", error == "" and other.face_shadow == null, error)
	if other.scene != null:
		other.scene.free()
	for sub in ["presets", ""]:
		for file in DirAccess.get_files_at(copy.path_join(sub)):
			DirAccess.remove_absolute(copy.path_join(sub).path_join(file))
	DirAccess.remove_absolute(copy.path_join("presets"))
	DirAccess.remove_absolute(copy)


## Los vértices de la cara (A de piel.png < 0,5) con su x (m, del modelo) y los píxeles de piel.png y cara_sombra.png.
func _collect_points() -> void:
	var arrays: Array = species.mesh.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	for i in vertices.size():
		var zone := _pixel(zones, uvs[i])
		if zone.a < 0.5:
			points.append({"x": vertices[i].x, "zone": zone, "map": _pixel(shadow_map, uvs[i])})
	print("MEDIDA vértices de la cara: %d" % points.size())


func _pixel(image: Image, uv: Vector2) -> Color:
	var size := image.get_size()
	return image.get_pixel(clampi(int(uv.x * size.x), 0, size.x - 1), clampi(int(uv.y * size.y), 0, size.y - 1))


## Las partes de la fórmula (face_sdf_data.z de fragment() y el cuerpo de face_lit), traducidas a Expression. El varying
## junto (xy umbrales, z mezcla) se lee con los nombres de antes: face_limits y face_sdf_mix.
func _formula(source: String) -> Dictionary:
	var found := {}
	var mix := RegEx.create_from_string("\\n\\tface_sdf_data = vec3\\(face_map\\.rg, ([^;]+)\\);").search(source)
	if mix != null:
		found["mix"] = mix.get_string(1)
	var start := source.find("float face_lit(")
	var body := source.substr(start, source.find("\n}", start) - start) if start >= 0 else ""
	var early := RegEx.create_from_string("if \\(([^)]+)\\) \\{\\n\\t\\treturn lit;").search(body)
	if early != null:
		found["early"] = early.get_string(1)
	for name: String in ["head", "angle", "limit", "soft"]:
		var match := RegEx.create_from_string("\\b(?:vec3|float) " + name + " = ([^;]+);").search(body)
		if match != null:
			found[name] = match.get_string(1)
	var back := RegEx.create_from_string("\\n\\treturn ([^;]+);").search(body)
	if back != null:
		found["out"] = back.get_string(1)
	for name: String in found:
		var text: String = found[name].replace("face_sdf_data.z", "face_sdf_mix").replace("face_sdf_data.x", "face_limits.r") \
			.replace("face_sdf_data.y", "face_limits.g").replace("mat3(hair_head)", "hair_head.basis").replace("atan(", "atan2(").replace("mix(", "lerp(")
		var ternary := RegEx.create_from_string("^(.+) \\? (.+) : (.+)$").search(text)
		found[name] = "[%s, %s][int(%s)]" % [ternary.get_string(3), ternary.get_string(2), ternary.get_string(1)] \
			if ternary != null else text
	return found


## La luz de la cara en cada vértice: [lit con la fórmula]. values: face_sdf, face_sdf_soft, lit, light, hair_head,
## has_map (A del mapa: 1 con mapa, 0 sin él).
func _lights(formula: Dictionary, values: Dictionary) -> PackedFloat32Array:
	var inputs := ["face_sdf", "face_sdf_soft", "all_zones", "face_map", "face_sdf_mix", "face_limits", "lit", "light",
		"hair_head", "head", "angle", "limit", "soft"]
	var exprs := {}
	for name: String in formula:
		exprs[name] = Expression.new()
		if exprs[name].parse(formula[name], inputs) != OK:
			check("Expression entiende «%s»" % formula[name], false, exprs[name].get_error_text())
			return PackedFloat32Array()
	var out := PackedFloat32Array()
	for point: Dictionary in points:
		var map: Color = point["map"]
		map.a = values.get("has_map", 1.0)
		var args: Array = [values.get("face_sdf", 1.0), values.get("face_sdf_soft", 0.02), point["zone"], map, 0.0, map,
			values.get("lit", 0.37), values["light"], values["hair_head"], Vector3.ZERO, 0.0, 0.0, 0.0]
		args[4] = exprs["mix"].execute(args)
		if exprs["early"].execute(args):
			out.append(args[6])
			continue
		for name: String in ["head", "angle", "limit", "soft"]:
			args[inputs.find(name)] = exprs[name].execute(args)
		out.append(exprs["out"].execute(args))
	return out


## Parte de los vértices que cumple `test` (con su x) entre los que cumplen `where`.
func _share(lights: PackedFloat32Array, test: Callable, where: Callable) -> float:
	var hits := 0
	var count := 0
	for i in lights.size():
		if where.call(points[i]["x"]):
			count += 1
			hits += 1 if test.call(lights[i]) else 0
	return float(hits) / maxf(count, 1.0)


func _max_difference(a: PackedFloat32Array, b: PackedFloat32Array) -> float:
	var worst := 0.0 if a.size() == b.size() and a.size() > 0 else INF
	for i in mini(a.size(), b.size()):
		worst = maxf(worst, absf(a[i] - b[i]))
	return worst


## Dirección hacia la luz: 0° de frente (+Z), 90° desde la derecha del personaje (−X); height, grados hacia arriba.
func _light(degrees: float, height := 0.0) -> Vector3:
	var turn := deg_to_rad(degrees)
	var up := deg_to_rad(height)
	return Vector3(-sin(turn) * cos(up), sin(up), cos(turn) * cos(up))


func _check_formula(formula: Dictionary, head: Transform3D) -> void:
	var any := func(_x: float) -> bool: return true
	var front := _light(0.0)
	var right := _light(90.0)
	for lit: float in [0.37, 0.81]:
		var flat := _lights(formula, {"face_sdf": 0.0, "lit": lit, "light": right, "hair_head": head})
		var no_map := _lights(formula, {"has_map": 0.0, "lit": lit, "light": right, "hair_head": head})
		check("face_sdf 0 y sin mapa: la luz de hoy (lit %.2f)" % lit, _max_difference(flat, _same(lit)) == 0.0
			and _max_difference(no_map, _same(lit)) == 0.0)
	var on := _lights(formula, {"light": front, "hair_head": head, "lit": 0.0})
	var front_lit := _share(on, func(v: float) -> bool: return v > 0.5, any)
	check("luz de frente: la cara entera en luz", front_lit >= FRONT_LIT, "%.4f" % front_lit)
	var side := _lights(formula, {"light": right, "hair_head": head, "lit": 0.5})
	var far := _share(side, func(v: float) -> bool: return v < 0.5, func(x: float) -> bool: return x > SIDE)
	var near := _share(side, func(v: float) -> bool: return v > 0.5, func(x: float) -> bool: return x < -SIDE)
	var half := _share(side, func(v: float) -> bool: return v < 0.5, any)
	check("luz de lado (derecha): en sombra el lado lejano y no el cercano", far >= FAR_DARK and near >= NEAR_LIT,
		"lejano %.4f, cercano %.4f" % [far, near])
	var left := _lights(formula, {"light": _light(-90.0), "hair_head": head, "lit": 0.5})
	var mirror_far := _share(left, func(v: float) -> bool: return v < 0.5, func(x: float) -> bool: return x < -SIDE)
	check("luz de lado (izquierda): el espejo", mirror_far >= FAR_DARK, "%.4f" % mirror_far)
	# 3a: la altura en el sistema de la cabeza no cuenta (exacto); subida en el mundo, la cabeza (inclinada) la ve algo girada
	var flat := _lights(formula, {"light": head.basis.inverse() * _light(60.0), "hair_head": head, "lit": 0.5})
	var raised := _lights(formula, {"light": head.basis.inverse() * _light(60.0, 45.0), "hair_head": head, "lit": 0.5})
	check("la altura de la luz no cuenta (3a)", _max_difference(flat, raised) <= HEIGHT_SAME, "%.6f" % _max_difference(flat, raised))
	var world_flat := _lights(formula, {"light": _light(60.0), "hair_head": head, "lit": 0.5})
	var world_raised := _lights(formula, {"light": _light(60.0, 45.0), "hair_head": head, "lit": 0.5})
	var flipped := 0
	for i in world_flat.size():
		flipped += 1 if (world_flat[i] < 0.5) != (world_raised[i] < 0.5) else 0
	print("MEDIDA luz a 60° subida 45° en el mundo: cambian de luz a sombra %d de %d vértices" % [flipped, world_flat.size()])
	var back := _lights(formula, {"light": _light(180.0), "hair_head": head, "lit": 0.0})
	var core := 0.0
	for value: float in back:
		core = maxf(core, value)
	check("luz por detrás: toda la cara en sombra", core < 0.01, "%.4f" % core)
	_check_sweep(formula, head)
	var turned := head * Transform3D(Basis(Vector3.UP, -TURN))  # la cabeza girada 90° hacia su izquierda
	var turned_front := _lights(formula, {"light": front, "hair_head": turned, "lit": 0.5})
	var same := _max_difference(turned_front, side)
	var moved := _share(turned_front, func(v: float) -> bool: return v < 0.5, any) - _share(on, func(v: float) -> bool: return v < 0.5, any)
	check("girar la cabeza 90° = girar la luz 90° (la sombra se mueve con la cabeza)", same < 0.0001 and moved > 0.2,
		"diferencia %.6f, sombra +%.3f" % [same, moved])
	print("MEDIDA luz de frente: %.4f en luz; de lado: %.4f de la cara en sombra (lejano %.4f, cercano en luz %.4f); detrás: máx. %.4f"
		% [front_lit, half, far, near, core])


func _same(lit: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(points.size())
	out.fill(lit)
	return out


## Girando la luz de 0° a 180° desde la derecha y desde la izquierda: ningún punto vuelve a la luz.
func _check_sweep(formula: Dictionary, head: Transform3D) -> void:
	var worst := 0.0
	for sign: float in [1.0, -1.0]:
		var before := PackedFloat32Array()
		for degrees in range(0, 181, 10):
			var now := _lights(formula, {"light": _light(sign * degrees), "hair_head": head, "lit": 1.0})
			for i in mini(before.size(), now.size()):
				worst = maxf(worst, now[i] - before[i])
			before = now
	check("girando la luz, ningún punto vuelve a la luz", worst <= 0.0001, "%.6f" % worst)


## Control negativo: la misma fórmula sin la cabeza (la luz del mundo) no sigue a la cabeza girada.
func _check_negative(head: Transform3D) -> void:
	var broken := _formula(code.replace("mat3(hair_head) * light", "light"))
	var turned := head * Transform3D(Basis(Vector3.UP, -TURN))
	var a := _lights(broken, {"light": _light(0.0), "hair_head": turned, "lit": 0.5})
	var b := _lights(broken, {"light": _light(90.0), "hair_head": head, "lit": 0.5})
	check("control: sin hair_head, girar la cabeza no mueve la sombra (la prueba lo ve)", _max_difference(a, b) > 0.5,
		"%.4f" % _max_difference(a, b))


func _check_material() -> void:
	var mesh: MeshInstance3D = species.mesh
	body_material.apply(mesh)
	body_material.set_style(mesh, true)
	var material := mesh.material_override as ShaderMaterial
	body_material.set_skin_maps(mesh, species.skin_regions, species.skin_makeup, species.skin_thickness, species.skin_relief)
	check("set_skin_maps sin el mapa: face_shadow_map null", material.get_shader_parameter("face_shadow_map") == null)
	body_material.set_skin_maps(mesh, species.skin_regions, species.skin_makeup, species.skin_thickness, species.skin_relief,
		species.face_shadow)
	check("set_skin_maps: pone face_shadow_map", material.get_shader_parameter("face_shadow_map") == species.face_shadow)
	body_material.set_style(mesh, false)
	body_material.set_style(mesh, true)
	check("el mapa sobrevive al cambio de estilo", material.get_shader_parameter("face_shadow_map") == species.face_shadow)
	check("face_sdf de serie 0 en el anime", material.get_shader_parameter("face_sdf") == 0.0)
	var plain: ShaderMaterial = body_material.standalone(mesh)
	check(".tres con face_sdf 0: sin el mapa", plain.get_shader_parameter("face_shadow_map") == null)
	body_material.set_skin(mesh, "face_sdf", 0.8)
	var copy: ShaderMaterial = body_material.standalone(mesh)
	var map: Texture2D = copy.get_shader_parameter("face_shadow_map")
	check(".tres con face_sdf > 0: el mapa en %d² RG8" % body_material.EXPORT_ZONES_SIZE, map != null
		and map.get_width() == body_material.EXPORT_ZONES_SIZE and map.get_image().get_format() == Image.FORMAT_RG8
		and is_equal_approx(copy.get_shader_parameter("face_sdf"), 0.8))
	body_material.set_skin(mesh, "face_sdf", 0.0)
