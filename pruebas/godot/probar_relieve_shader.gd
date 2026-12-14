extends SceneTree
# Paso M69b (ruta/pasos/M69_definicion_muscular.md §5.3 y §6): relieve de la piel en toon_soft (borde de la sombra y
# tinte) y en el clásico (solo el borde). Sin ventana: lo visual lo juzga el usuario abriendo el editor.
# - Claves de BodyMaterial (SKIN, SKIN_START, SOFT_DEFAULTS, DEFAULTS, RELIEF_ZONES): generales de 0 a 1 (serie 0), zonas
#   de 0 a 2 (serie 1). Los dos shaders compilan y tienen los uniform con esos nombres y rangos.
# - SpeciesData carga relieve.png (y null sin él); set_skin_maps pone skin_relief; set_build, body_muscle y body_weight;
#   el mapa sobrevive al cambio de estilo; el .tres lleva el relieve (256², RG8) y las regiones en RGB8 solo si se usa.
# - La hondura: las expresiones de relief_depth de cada shader (id de zona, cuerpo y suma), evaluadas con Expression
#   sobre los píxeles de relieve.png y regiones.png: generales a 0 → 0; Definición 1 → el abdomen se hunde; def_abs 0 →
#   el abdomen a 0; más músculo, más; más grasa, menos; fold_navel 0 → el ombligo a 0; en la prenda, 0.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_relieve_shader.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA|ERROR')
# Que detecta el fallo: en toon_soft relief_depth, quitar «* muscle_zone» → «toon_soft.gdshader: def_abs 0, el abdomen a 0».
# Paso M69e: la oscuridad natural (B de relieve.png, la raja): relief_dark (0,6) en los dos estilos y en los dos shaders;
# relief_darkness evaluada igual en la raja (B > 0,5 y zona de surco 2): Surcos 0 → 0; Surcos 1 → se oscurece, más que
# el tinte de G; fold_buttocks 0 → 0. El .tres lleva el relieve en RGB8. Que detecta el fallo: en toon_soft
# relief_darkness, quitar «* fold_zone» → «toon_soft.gdshader: M69e: fold_buttocks 0, la raja sin oscurecer».

const SHADERS := ["toon_soft.gdshader", "toon.gdshader"]
const ABS := 2  # ids de FORMATO.md (G de regiones.png: músculo; B: surco)
const NAVEL := 5
const STEP := 25.0  # REGION_STEP
const SAMPLES := 4  # un píxel de cada SAMPLES × SAMPLES
const DEEP_ABS := 0.02  # PROVISIONAL: con Definición 1 y el cuerpo neutro, hondura media del abdomen (R > 0,1) mayor que esto
const CLEFT := 2  # M69e: fold_buttocks (B de regiones.png)

var failures := 0
var repo: String
var addon: String
var body_material: GDScript
var species
var relief: Image
var regions: Image


func _initialize() -> void:
	repo = ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	addon = repo.path_join("godot/addons/creador")
	body_material = load(addon.path_join("body_material.gd"))
	_check_keys()
	species = load(addon.path_join("species_data.gd")).new()
	if species.load_folder(repo.path_join("godot/datos/humana")):
		print("ERROR: ", species.error)
		quit(1)
		return
	check("la especie carga relieve.png (1024²)", species.skin_relief != null and species.skin_relief.get_width() == 1024)
	_check_missing()
	relief = Image.load_from_file(repo.path_join("godot/datos/humana/relieve.png"))
	regions = Image.load_from_file(repo.path_join("godot/datos/humana/regiones.png"))
	for file: String in SHADERS:
		_check_shader(file)
	_check_material()
	species.scene.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _check_keys() -> void:
	var zones: Array = body_material.RELIEF_ZONES
	var ok: bool = zones.size() == 14 and zones[ABS - 1] == "def_abs" and zones[8 + NAVEL - 1] == "fold_navel"
	for key: String in ["muscle_definition", "fold_amount"]:
		ok = ok and body_material.SKIN.get(key) == [0.0, 1.0] and body_material.SKIN_START.get(key) == 0.0 \
			and body_material.SOFT_DEFAULTS.get(key) == 0.0 and body_material.DEFAULTS.get(key) == 0.0
	for key: String in zones:
		ok = ok and body_material.SKIN.get(key) == [0.0, 2.0] and body_material.SKIN_START.get(key) == 1.0 \
			and body_material.SOFT_DEFAULTS.get(key) == 1.0 and body_material.DEFAULTS.get(key) == 1.0
	check("claves: generales de 0 a 1 (serie 0) y 14 zonas de 0 a 2 (serie 1)", ok)
	ok = body_material.SOFT_DEFAULTS.get("relief_tint") == 0.15 and not body_material.DEFAULTS.has("relief_tint")
	for key: String in ["body_muscle", "body_weight", "relief_shift", "relief_dark"]:
		ok = ok and body_material.SOFT_DEFAULTS.has(key) and body_material.DEFAULTS.get(key) == body_material.SOFT_DEFAULTS[key] \
			and not body_material.SKIN.has(key)
	check("cuerpo y borde fuera de SKIN; el tinte, solo en el anime", ok)
	check("M69e: relief_dark 0,6 de serie", body_material.SOFT_DEFAULTS.get("relief_dark") == 0.6)


## Sin relieve.png (copia de la especie sin él), la especie carga y skin_relief es null.
func _check_missing() -> void:
	var folder := repo.path_join("godot/datos/humana")
	var copy := OS.get_user_data_dir().path_join("prueba_relieve")
	for sub in ["", "presets"]:
		DirAccess.make_dir_recursive_absolute(copy.path_join(sub))
		for file in DirAccess.get_files_at(folder.path_join(sub)):
			DirAccess.copy_absolute(folder.path_join(sub).path_join(file), copy.path_join(sub).path_join(file))
	DirAccess.remove_absolute(copy.path_join("relieve.png"))
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(copy.path_join("manifiesto.json")))
	manifest["files"].erase("relieve.png")
	FileAccess.open(copy.path_join("manifiesto.json"), FileAccess.WRITE).store_string(JSON.stringify(manifest))
	var other = load(addon.path_join("species_data.gd")).new()
	var error: String = other.load_folder(copy)
	check("sin relieve.png: la especie carga y skin_relief es null", error == "" and other.skin_relief == null, error)
	if other.scene != null:
		other.scene.free()
	for sub in ["presets", ""]:
		for file in DirAccess.get_files_at(copy.path_join(sub)):
			DirAccess.remove_absolute(copy.path_join(sub).path_join(file))
	DirAccess.remove_absolute(copy.path_join("presets"))
	DirAccess.remove_absolute(copy)


func _check_shader(file: String) -> void:
	var code := FileAccess.get_file_as_string(addon.path_join(file))
	var shader := Shader.new()
	shader.code = code
	var names := {}
	for uniform: Dictionary in shader.get_shader_uniform_list():
		var hint: PackedStringArray = uniform["hint_string"].split(",")  # "mín,máx,paso"
		names[uniform["name"]] = Vector2(float(hint[0]), float(hint[1])) if hint.size() >= 2 else Vector2(-1, -1)
	check("%s compila (%d uniform)" % [file, names.size()], names.size() > 30)
	var ok: bool = names.has("skin_relief") and names.has("skin_regions") and names.get("muscle_definition") == Vector2(0, 1) \
		and names.get("fold_amount") == Vector2(0, 1) and names.has("body_muscle") and names.has("relief_shift") \
		and names.get("relief_dark") == Vector2(0, 1)
	for key: String in body_material.RELIEF_ZONES:
		ok = ok and names.get(key) == Vector2(0, 2)
	check("%s: uniform del relieve con sus rangos" % file, ok)
	var muscles := "float[8](%s)" % ", ".join(body_material.RELIEF_ZONES.slice(0, 8))
	var folds := "float[6](%s)" % ", ".join(body_material.RELIEF_ZONES.slice(8))
	check("%s: las zonas en el orden de RELIEF_ZONES (ids de regiones.png)" % file, code.contains(muscles) and code.contains(folds))
	var parts := _formula(code)
	check("%s: relief_depth con id de zona, cuerpo y suma" % file, parts.size() == 4, str(parts.keys()))
	if parts.size() == 4:
		_check_depth(file, parts)
		_check_darkness(file, code, parts)


## Las expresiones de relief_depth (lo de después del «=» o del «return»), para Expression.
func _formula(code: String) -> Dictionary:
	var start := code.find("float relief_depth(")
	var body := code.substr(start, code.find("\n}", start) - start)
	var found := {}
	for name: String in ["muscle_id", "fold_id", "build"]:
		var match := RegEx.create_from_string("\\b(?:int|float) " + name + " = ([^;]+);").search(body)
		if match != null:
			found[name] = match.get_string(1)
	var back := RegEx.create_from_string("\\n\\treturn (\\([^;]+);").search(body)
	if back != null:
		found["depth"] = back.get_string(1)
	var fat := RegEx.create_from_string("const float RELIEF_FAT = ([0-9.]+);").search(code)
	for name: String in found:
		found[name] = found[name].replace("RELIEF_FAT", fat.get_string(1) if fat != null else "?")
	return found


func _check_depth(file: String, parts: Dictionary) -> void:
	var zero := _depths(parts, _values({}), ABS, 1.0)
	check("%s: generales a 0, hondura 0" % file, zero["max"] == 0.0, str(zero))
	var deep := _depths(parts, _values({"muscle_definition": 1.0}), ABS, 1.0)
	check("%s: Definición 1, el abdomen se hunde" % file, deep["mean"] > DEEP_ABS, "%.4f (%d px)" % [deep["mean"], deep["n"]])
	var cut := _depths(parts, _values({"muscle_definition": 1.0, "def_abs": 0.0}), ABS, 1.0)
	check("%s: def_abs 0, el abdomen a 0" % file, cut["max"] == 0.0, str(cut))
	var strong := _depths(parts, _values({"muscle_definition": 1.0, "body_muscle": 1.0}), ABS, 1.0)
	var fat := _depths(parts, _values({"muscle_definition": 1.0, "body_weight": 1.0}), ABS, 1.0)
	var thin := _depths(parts, _values({"muscle_definition": 1.0, "body_muscle": 0.0}), ABS, 1.0)
	check("%s: cuerpo: más músculo, más; más grasa, menos; sin músculo, nada" % file,
		strong["mean"] > deep["mean"] and fat["mean"] < deep["mean"] and thin["max"] == 0.0,
		"%.4f %.4f %.4f" % [strong["mean"], fat["mean"], thin["max"]])
	var navel := _depths(parts, _values({"fold_amount": 1.0}), -NAVEL, 1.0)
	var no_navel := _depths(parts, _values({"fold_amount": 1.0, "fold_navel": 0.0}), -NAVEL, 1.0)
	check("%s: Surcos 1, el ombligo se hunde; con fold_navel 0, no" % file, navel["mean"] > 0.0 and no_navel["max"] == 0.0,
		"%.4f %.4f" % [navel["mean"], no_navel["max"]])
	var garment := _depths(parts, _values({"muscle_definition": 1.0, "fold_amount": 1.0}), ABS, 0.0)
	check("%s: en la prenda, 0" % file, garment["max"] == 0.0)
	print("MEDIDA %s: hondura media del abdomen (R > 0,1; %d px) %.4f (músculo 1: %.4f; grasa 1: %.4f); ombligo %.4f"
		% [file, deep["n"], deep["mean"], strong["mean"], fat["mean"], navel["mean"]])


## M69e: relief_darkness (id de zona y return), evaluada con Expression en la raja (B > 0,5 y zona CLEFT).
func _check_darkness(file: String, code: String, parts: Dictionary) -> void:
	var start := code.find("float relief_darkness(")
	var body := code.substr(start, code.find("\n}", start) - start) if start >= 0 else ""
	var fold_id := RegEx.create_from_string("\\bint fold_id = ([^;]+);").search(body)
	var back := RegEx.create_from_string("\\n\\treturn ([^;]+);").search(body)
	check("%s: M69e: relief_darkness con id de zona y return" % file, fold_id != null and back != null)
	if fold_id == null or back == null:
		return
	var exprs := [Expression.new(), Expression.new()]
	var inputs: Array = ["id", "dark", "fold_zone", "skin"] + _values({}).keys()
	if exprs[0].parse(fold_id.get_string(1), inputs) != OK or exprs[1].parse(back.get_string(1), inputs) != OK:
		check("%s: Expression entiende relief_darkness" % file, false)
		return
	var none := _darkness(exprs, _values({}))
	var full := _darkness(exprs, _values({"fold_amount": 1.0}))
	var off := _darkness(exprs, _values({"fold_amount": 1.0, "fold_buttocks": 0.0}))
	var groove := _depths(parts, _values({"fold_amount": 1.0}), -CLEFT, 1.0)
	var dark: float = body_material.SOFT_DEFAULTS["relief_dark"] * full["mean"]
	var tint: float = body_material.SOFT_DEFAULTS["relief_tint"] * groove["mean"]
	print("MEDIDA %s: M69e raja (%d px): oscuridad media %.3f (× relief_dark %.3f), tinte de G %.3f" % [file, full["n"],
		full["mean"], dark, tint])
	check("%s: M69e: Surcos 0, la raja sin oscurecer" % file, none["max"] == 0.0)
	check("%s: M69e: Surcos 1, la raja se oscurece, más que el tinte de G" % file, full["n"] > 50 and dark > tint)
	check("%s: M69e: fold_buttocks 0, la raja sin oscurecer" % file, off["max"] == 0.0, str(off))


## M69e: oscuridad de relief_darkness en los píxeles de la raja. {mean, max, n}.
func _darkness(exprs: Array, values: Dictionary) -> Dictionary:
	var total := 0.0
	var top := 0.0
	var count := 0
	for y in range(0, regions.get_height(), SAMPLES):
		for x in range(0, regions.get_width(), SAMPLES):
			var id := regions.get_pixel(x, y).b
			var dark := relief.get_pixel(x, y).b
			if roundi(id * 255.0 / STEP) != CLEFT or dark <= 0.5:
				continue
			var args: Array = [id, dark, 1.0, 1.0] + values.values()
			args[2] = _zone(values, int(exprs[0].execute(args)), 8, 6)
			var value: float = exprs[1].execute(args)
			total += value
			top = maxf(top, value)
			count += 1
	return {"mean": total / maxf(count, 1.0), "max": top, "n": count}


## Los uniform del relieve: los de serie, cambiados por `changed`.
func _values(changed: Dictionary) -> Dictionary:
	var values := {}
	for key: String in ["muscle_definition", "fold_amount", "body_muscle", "body_weight"] + body_material.RELIEF_ZONES:
		values[key] = body_material.SOFT_DEFAULTS[key]
	values.merge(changed, true)
	return values


## Hondura con las expresiones del shader en los píxeles de la zona `zone` (> 0: músculo, G; < 0: surco, B) donde su
## relieve vale algo (R o G > 0,1). {mean, max, n}.
func _depths(parts: Dictionary, values: Dictionary, zone: int, skin: float) -> Dictionary:
	var inputs: Array = ["muscle_id", "fold_id", "build", "ids", "relief", "groove", "muscle_zone", "fold_zone", "skin"] + values.keys()
	var exprs := {}
	for name: String in parts:
		exprs[name] = Expression.new()
		if exprs[name].parse(parts[name], inputs) != OK:
			check("Expression entiende «%s»" % parts[name], false, exprs[name].get_error_text())
			return {"mean": -1.0, "max": -1.0, "n": 0}
	var total := 0.0
	var count := 0
	var top := 0.0
	for y in range(0, regions.get_height(), SAMPLES):
		for x in range(0, regions.get_width(), SAMPLES):
			var region := regions.get_pixel(x, y)
			var groove := relief.get_pixel(x, y)
			var id := roundi((region.g if zone > 0 else region.b) * 255.0 / STEP)
			if id != absi(zone) or (groove.r if zone > 0 else groove.g) <= 0.1:
				continue
			# relief y groove: el mapa (así se llama en toon_soft y en el clásico)
			var args: Array = [0, 0, 0.0, Vector2(region.g, region.b), groove, groove, 1.0, 1.0, skin] + values.values()
			args[0] = exprs["muscle_id"].execute(args)
			args[1] = exprs["fold_id"].execute(args)
			args[2] = exprs["build"].execute(args)
			args[6] = _zone(values, int(args[0]), 0, 8)
			args[7] = _zone(values, int(args[1]), 8, 6)
			var depth: float = exprs["depth"].execute(args)
			total += depth
			top = maxf(top, depth)
			count += 1
	return {"mean": total / maxf(count, 1.0), "max": top, "n": count}


## El valor de la zona `id` (1 a size) de RELIEF_ZONES desde `first`; fuera de toda zona, 1 (como el shader).
func _zone(values: Dictionary, id: int, first: int, size: int) -> float:
	return values[body_material.RELIEF_ZONES[first + id - 1]] if id >= 1 and id <= size else 1.0


func _check_material() -> void:
	var mesh: MeshInstance3D = species.mesh
	body_material.apply(mesh)
	body_material.set_style(mesh, true)
	var material := mesh.material_override as ShaderMaterial
	body_material.set_skin_maps(mesh, species.skin_regions, species.skin_makeup, species.skin_thickness)
	check("set_skin_maps sin relieve: skin_relief null", material.get_shader_parameter("skin_relief") == null)
	body_material.set_skin_maps(mesh, species.skin_regions, species.skin_makeup, species.skin_thickness, species.skin_relief)
	check("set_skin_maps: pone skin_relief", material.get_shader_parameter("skin_relief") == species.skin_relief)
	body_material.set_build(mesh, 0.7, 0.3)
	check("set_build: body_muscle y body_weight", is_equal_approx(material.get_shader_parameter("body_muscle"), 0.7)
		and is_equal_approx(material.get_shader_parameter("body_weight"), 0.3))
	body_material.set_style(mesh, false)
	body_material.set_style(mesh, true)
	check("el mapa y el cuerpo sobreviven al cambio de estilo", material.get_shader_parameter("skin_relief") == species.skin_relief
		and is_equal_approx(material.get_shader_parameter("body_muscle"), 0.7))
	var plain: ShaderMaterial = body_material.standalone(mesh)
	check(".tres sin relieve: sin su mapa ni el de regiones", plain.get_shader_parameter("skin_relief") == null
		and plain.get_shader_parameter("skin_regions") == null)
	body_material.set_skin(mesh, "muscle_definition", 0.6)
	var copy: ShaderMaterial = body_material.standalone(mesh)
	var map: Texture2D = copy.get_shader_parameter("skin_relief")
	var zones: Texture2D = copy.get_shader_parameter("skin_regions")
	check(".tres con relieve: el mapa en %d² RGB8 (M69e) y las regiones en RGB8" % body_material.EXPORT_ZONES_SIZE, map != null
		and map.get_width() == body_material.EXPORT_ZONES_SIZE and map.get_image().get_format() == Image.FORMAT_RGB8
		and zones != null and zones.get_image().get_format() == Image.FORMAT_RGB8
		and is_equal_approx(copy.get_shader_parameter("muscle_definition"), 0.6))
	body_material.set_skin(mesh, "muscle_definition", 0.0)
	body_material.set_skin(mesh, "freckle_face", 0.5)  # M4: sin relieve, las regiones siguen en R8
	var red: Texture2D = body_material.standalone(mesh).get_shader_parameter("skin_regions")
	check(".tres sin relieve y con pecas por zona: las regiones en R8, como antes", red != null
		and red.get_image().get_format() == Image.FORMAT_R8)
