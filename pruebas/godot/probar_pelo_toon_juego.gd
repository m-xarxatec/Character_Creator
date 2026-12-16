extends SceneTree
# Paso D29b (ficha `ruta/pasos/D29b_pelo_toon_juego.md`): el pelo lleva su toon del editor en el juego.
# Exporta como el editor (BodyView.export_glb, estilo anime, `makehuman/long01` con mechas, M22) a user://d29b_vacio y:
# - sale heroe_pelo.tres, sin rutas al addon, con el shader toon (banda, mechas del color por vértice) y los mismos
#   parámetros que el material del pelo del editor (salvo hair_head y unlit);
# - el .glb es idéntico al exportado sin el toon del pelo (sha256, sin el número del nodo que deja HairScene.measure,
#   que cambia en cada exportación desde antes): no cambia;
# - sin peinado, salen los mismos archivos que antes (heroe.glb, .tres y .tscn) y la .tscn no nombra el pelo.
# En un proyecto vacío (sin el addon) un hijo (este script con `--hijo`) carga heroe.tscn sin animación: el pelo lleva
# ese material, con las mechas en su color por vértice, y al girar el hueso Head 90° su hair_head gira 90°.
# Uso: (ulimit -v 4000000; timeout 300 godot --headless --path pruebas/godot -s probar_pelo_toon_juego.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')
# Que detecta el fallo: en export_scene.gd SETUP, quitar «band.set_shader_parameter('hair_head', head)» -> falla «el
# hijo lee hair_head del pelo»; en ExportScene.save, no escribir hair_material -> falla «la .tscn pone el toon del pelo»
# y «el pelo lleva el material de heroe_pelo.tres».

const PACK := "makehuman"
const PIECE := "long01"
const TURN_TOL_DEG := 1.0  # PROVISIONAL: al girar Head 90°, la banda gira 90° ± esto

var failures := 0
var root_dir: String
var tmp: String


func _initialize() -> void:
	root_dir = ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	var args := OS.get_cmdline_user_args()
	await process_frame
	if args.size() >= 1 and args[0] == "--hijo":
		await _child()
		print("HIJO: TERMINADO")
		quit(0)
		return
	await _parent()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


# ---------------------------------------------------------------- padre

func _parent() -> void:
	tmp = ProjectSettings.globalize_path("user://d29b_vacio")
	_remove(tmp)
	for d in ["pelo", "sin_pelo", "aparte"]:
		DirAccess.make_dir_recursive_absolute(tmp.path_join(d))
	_write(tmp.path_join("project.godot"), "config_version=5\n\n[application]\n\nconfig/name=\"Pelo toon vacio\"\nconfig/features=PackedStringArray(\"4.7\")\n")
	var main: Control = load(root_dir.path_join("godot/app/main.gd")).new()
	root.add_child(main)
	await process_frame
	var view = main.body_view
	view.life_on = false
	view.set_anime_style(true)
	check("pone el peinado", view.set_piece(PACK, PIECE, true))
	var key := PACK.path_join(PIECE)
	check("pone mechas (M22)", view.set_hair_colors(key, {"modo": "mechas", "color": Color.GOLD}))
	await process_frame
	var editor := view.hair[key].material_override as ShaderMaterial
	var glb := tmp.path_join("pelo/heroe.glb")
	check("con pelo: exporta", view.export_glb(glb) == OK)
	_check_files(glb, true)
	_check_tres(glb.get_basename() + "_pelo.tres", editor)
	var plain := tmp.path_join("aparte/heroe.glb")
	var job: Dictionary = view.start_export()
	job.erase("hair_toon")  # como antes de D29b
	var exporter: GDScript = load(root_dir.path_join("godot/addons/creador/glb_exporter.gd"))
	exporter.compute_bake(job)
	exporter.after_bake(job)
	exporter.compute(job)
	view.finish_export(job, plain)
	check("el .glb es idéntico al exportado sin el toon del pelo (sha256)", _digest(glb) != "" and _digest(glb) == _digest(plain))
	view.set_piece(PACK, PIECE, false)
	await process_frame
	var bare := tmp.path_join("sin_pelo/heroe.glb")
	check("sin pelo: exporta", view.export_glb(bare) == OK)
	_check_files(bare, false)
	main.free()
	_godot(["--headless", "--path", tmp, "--import"])
	var r := _run_child()
	check("el hijo carga heroe.tscn y termina sin errores", r["done"] and r["bad"] == 0, "errores %d" % r["bad"])
	check("en el juego, el pelo lleva el material de heroe_pelo.tres", r.get("puesto", false))
	check("en el juego, las mechas van en el color por vértice del pelo", r.get("mechas", false))
	if r.get("rest") is Transform3D and r.get("turned") is Transform3D:
		var rest: Transform3D = r["rest"]
		var turned: Transform3D = r["turned"]
		var turn := rad_to_deg(Quaternion(turned.basis.orthonormalized()).angle_to(Quaternion(rest.basis.orthonormalized())))
		print("MEDIDA giro de hair_head del pelo al girar Head 90°: %.3f°" % turn)
		check("en el juego, hair_head del pelo deja la identidad", not rest.is_equal_approx(Transform3D.IDENTITY))
		check("al girar Head 90°, la banda del pelo gira 90°", absf(turn - 90.0) < TURN_TOL_DEG, "%.3f°" % turn)
	else:
		check("el hijo lee hair_head del pelo", false)
	_remove(tmp)


## Los archivos exportados: con pelo, también heroe_pelo.tres y la .tscn lo nombra; sin pelo, los de antes.
func _check_files(glb: String, hair: bool) -> void:
	var names := Array(DirAccess.get_files_at(glb.get_base_dir()))
	names.sort()
	var expected := ["heroe.glb", "heroe.tres", "heroe.tscn"] + (["heroe_pelo.tres"] if hair else [])
	expected.sort()
	var label := "con pelo" if hair else "sin pelo"
	check("%s: salen %s" % [label, expected], names == expected, str(names))
	var scene := FileAccess.get_file_as_string(glb.get_basename() + ".tscn")
	check("%s: la .tscn %s el toon del pelo" % [label, "pone" if hair else "no nombra"],
		scene.contains("path=\"heroe_pelo.tres\"") == hair and scene.contains("hair_material = ExtResource(\"3_pelo\")") == hair
		and not scene.contains("hair_material = null"))


## heroe_pelo.tres: sin el addon, el toon del pelo con los parámetros del editor.
func _check_tres(path: String, editor: ShaderMaterial) -> void:
	var text := FileAccess.get_file_as_string(path)
	check("heroe_pelo.tres no nombra archivos (shaders y texturas dentro)", text != "" and not text.contains("res://")
		and not text.contains("ext_resource"))
	var copy := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as ShaderMaterial
	if copy == null:
		check("carga heroe_pelo.tres", false)
		return
	var code := copy.shader.code
	check("el shader es el toon de pieza con banda y mechas del color por vértice", code.contains("uniform float hair_band_strength")
		and code.contains("hair2_mode") and code.contains("COLOR.rgb * texture(base_tex, UV).rgb")
		and not code.contains("hair2_amount(UV2)"))
	check("lleva la banda encendida y el contorno", float(copy.get_shader_parameter("hair_band_strength")) > 0.0
		and copy.next_pass is ShaderMaterial)
	var different := []
	for uniform: Dictionary in editor.shader.get_shader_uniform_list():
		var name: String = uniform["name"]
		if name in ["hair_head", "unlit"]:
			continue
		if not _same(editor.get_shader_parameter(name), copy.get_shader_parameter(name)):
			different.append(name)
	check("sus parámetros, los del pelo del editor", different.is_empty(), str(different))


## sha256 del .glb sin el número del nodo _PhysicalBoneSimulator3D_<id> que deja HairScene.measure (cambia en cada
## exportación, también antes de D29b).
func _digest(path: String) -> String:
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.size() < 20:
		return ""
	var length := bytes.decode_u32(12)
	var json := bytes.slice(20, 20 + length).get_string_from_utf8()
	json = RegEx.create_from_string("_PhysicalBoneSimulator3D_\\d+").sub(json, "_PhysicalBoneSimulator3D_", true)
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(json.to_utf8_buffer())
	context.update(bytes.slice(20 + length))
	return context.finish().hex_encode()


func _same(a: Variant, b: Variant) -> bool:
	if a is Texture2D or b is Texture2D:
		return a is Texture2D and b is Texture2D and a.get_image().get_data() == b.get_image().get_data()
	return a == b


func _run_child() -> Dictionary:
	var output := []
	var script := ProjectSettings.globalize_path("res://probar_pelo_toon_juego.gd")
	OS.execute("bash", ["-c", "ulimit -v 4000000; exec timeout 120 '%s' --headless --path '%s' -s '%s' -- --hijo 2>&1"
		% [OS.get_executable_path(), tmp, script]], output, true)
	var out := {"done": false, "bad": 0}
	for line: String in (output[0] if output.size() else "").split("\n"):
		out["done"] = out["done"] or line.strip_edges() == "HIJO: TERMINADO"
		for bad in ["Parse Error", "Failed to load", "SCRIPT ERROR"]:
			out["bad"] += int(line.contains(bad))
		if line.begins_with("DATO "):
			var parts := line.substr(5).split(" ", true, 1)
			out[parts[0]] = str_to_var(parts[1])
	return out


func _godot(args: Array) -> void:
	OS.execute("bash", ["-c", "ulimit -v 4000000; exec timeout 180 '%s' %s >/dev/null 2>&1"
		% [OS.get_executable_path(), " ".join(args.map(func(a: String) -> String: return "'%s'" % a))]], [], true)


func _write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _remove(path: String) -> void:
	if path.ends_with("/d29b_vacio") and DirAccess.dir_exists_absolute(path):
		OS.execute("rm", ["-rf", path])


# ---------------------------------------------------------------- hijo (en el proyecto vacío, sin el addon)

func _child() -> void:
	var packed: PackedScene = load("res://pelo/heroe.tscn")
	if packed == null:
		return
	var instance: Node = packed.instantiate()
	var player := instance.get_node("Animacion") as AnimationPlayer
	player.autoplay = ""  # quieto, en reposo
	root.add_child(instance)
	await process_frame
	await process_frame
	var hair := instance.find_child(player.get("hair"), true, false) as MeshInstance3D
	var shader := player.get("hair_material") as ShaderMaterial
	if hair == null or shader == null:
		return
	print("DATO puesto %s" % var_to_str(hair.material_override == shader and shader.resource_path.ends_with("heroe_pelo.tres")))
	print("DATO mechas %s" % var_to_str(hair.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR] is PackedColorArray))
	print("DATO rest %s" % var_to_str(shader.get_shader_parameter("hair_head")).replace("\n", ""))
	var skeleton: Skeleton3D = instance.find_children("*", "Skeleton3D", true, false)[0]
	var head := skeleton.find_bone("Head")
	skeleton.set_bone_pose_rotation(head, skeleton.get_bone_pose_rotation(head) * Quaternion(Vector3.UP, PI / 2.0))
	await process_frame
	await process_frame
	print("DATO turned %s" % var_to_str(shader.get_shader_parameter("hair_head")).replace("\n", ""))
