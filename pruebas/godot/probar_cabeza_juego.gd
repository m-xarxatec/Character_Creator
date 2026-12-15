extends SceneTree
# Paso D29 (ficha `ruta/pasos/D29_cabeza_en_el_juego.md`): en el juego, la sombra de cara limpia sigue a la cabeza.
# Exporta como el editor (GlbExporter + ExportScene con el esqueleto del editor) el cuerpo en anime con la sombra de
# cara limpia encendida (face_sdf 1) a user://d29_vacio, crea allí un proyecto vacío (sin el addon), lo importa y lanza
# un hijo (este script con `--hijo`) que carga heroe.tscn sin animación y lee hair_head del material del cuerpo:
# - en reposo, la misma cabeza que el editor (BodyView.head_of del esqueleto del editor en reposo): giro < ROT_MAX_DEG y
#   centro < POS_MAX_MM;
# - al girar el hueso Head 90° (Y), la cabeza gira 90°;
# - con BoneMap humanoide (GeneralSkeleton), lo mismo;
# - con face_sdf 0 en el .tres, hair_head se queda en la identidad (como hoy).
# Control negativo dentro de la prueba: la misma cuenta sin head_axes (los ejes del hueso del horneado) NO da la cabeza
# del editor.
# Uso: (ulimit -v 4000000; timeout 400 godot --headless --path pruebas/godot -s probar_cabeza_juego.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')
# Que detecta el fallo: en export_scene.gd SETUP, «* Transform3D(head_axes)» → «» → falla «en reposo, la cabeza del editor».

const ROT_MAX_DEG := 0.5  # PROVISIONAL: giro entre la cabeza del juego y la del editor
const POS_MAX_MM := 1.0  # PROVISIONAL: distancia entre sus centros
const TURN_TOL_DEG := 1.0  # PROVISIONAL: al girar Head 90°, la cabeza gira 90° ± esto

var failures := 0
var root_dir: String
var addon: String
var tmp: String


func _initialize() -> void:
	root_dir = ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	addon = root_dir.path_join("godot/addons/creador")
	var args := OS.get_cmdline_user_args()
	await process_frame
	if args.size() >= 2 and args[0] == "--hijo":
		await _child(args[1])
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
	tmp = ProjectSettings.globalize_path("user://d29_vacio")
	_remove(tmp)
	for d in ["sin_bonemap", "con_bonemap", "apagada"]:
		DirAccess.make_dir_recursive_absolute(tmp.path_join(d))
	_write(tmp.path_join("project.godot"), "config_version=5\n\n[application]\n\nconfig/name=\"Cabeza vacio\"\nconfig/features=PackedStringArray(\"4.7\")\n")
	var editor: Transform3D = _export(tmp.path_join("sin_bonemap/heroe.glb"))
	for ext in ["glb", "tres", "tscn"]:
		for d in ["con_bonemap", "apagada"]:
			DirAccess.copy_absolute(tmp.path_join("sin_bonemap/heroe." + ext), tmp.path_join(d + "/heroe." + ext))
	var tres := tmp.path_join("apagada/heroe.tres")
	var text := FileAccess.get_file_as_string(tres)
	check("el .tres lleva la sombra de cara limpia encendida", text.contains("shader_parameter/face_sdf = 1.0"))
	_write(tres, text.replace("shader_parameter/face_sdf = 1.0", "shader_parameter/face_sdf = 0.0"))
	_godot(["--headless", "--path", tmp, "--import"])
	_set_bonemap(tmp.path_join("con_bonemap/heroe.glb"))
	_godot(["--headless", "--path", tmp, "--import"])
	for d in ["sin_bonemap", "con_bonemap"]:
		var r := _run_child(d)
		check("%s: el hijo carga heroe.tscn y termina sin errores" % d, r["done"] and r["bad"] == 0, "errores %d" % r["bad"])
		if not r.has("rest"):
			check("%s: el hijo lee hair_head" % d, false)
			continue
		var rest: Transform3D = r["rest"]
		var turned: Transform3D = r["turned"]
		var rot := rad_to_deg(Quaternion(rest.basis.orthonormalized()).angle_to(Quaternion(editor.basis.orthonormalized())))
		var gap := (rest.affine_inverse().origin - editor.affine_inverse().origin).length() * 1000.0
		print("MEDIDA %s: con el editor, giro %.4f°, centro %.4f mm; %s" % [d, rot, gap, r.get("info", "")])
		check("%s: en reposo, la cabeza del editor (< %s° y < %s mm)" % [d, ROT_MAX_DEG, POS_MAX_MM], rot < ROT_MAX_DEG and gap < POS_MAX_MM)
		var turn := rad_to_deg(Quaternion(turned.basis.orthonormalized()).angle_to(Quaternion(rest.basis.orthonormalized())))
		check("%s: al girar Head 90°, la cabeza gira 90°" % d, absf(turn - 90.0) < TURN_TOL_DEG, "%.3f°" % turn)
		if d == "sin_bonemap":
			var plain: Transform3D = r["no_axes"]
			var off := rad_to_deg(Quaternion(plain.basis.orthonormalized()).angle_to(Quaternion(editor.basis.orthonormalized())))
			check("control negativo: sin head_axes NO es la cabeza del editor", off >= ROT_MAX_DEG, "%.3f°" % off)
	var off_case := _run_child("apagada")
	check("con face_sdf 0, hair_head no se toca (el de serie del shader: la identidad)", off_case["done"]
		and off_case.get("rest", 0) in [null, Transform3D.IDENTITY],
		str(off_case.get("rest", "-")))
	_remove(tmp)


## Exporta el cuerpo en anime con face_sdf 1; devuelve la cabeza del editor en reposo (BodyView.head_of).
func _export(glb: String) -> Transform3D:
	var species = load(addon.path_join("species_data.gd")).new()
	species.load_folder(root_dir.path_join("godot/datos/humana"))
	root.add_child(species.scene)
	var skeleton: Skeleton3D = species.skeleton
	load(addon.path_join("character_updater.gd")).new(species).update({}, false)
	load(addon.path_join("style_library.gd")).use(species.mesh, "anime")
	var material: GDScript = load(addon.path_join("body_material.gd"))
	material.set_skin(species.mesh, "face_sdf", 1.0)
	skeleton.reset_bone_poses()
	var head_up: float = load(root_dir.path_join("godot/app/body_view.gd")).HEAD_CENTER_UP
	var editor: Transform3D = load(root_dir.path_join("godot/app/body_view.gd")).head_of(skeleton)
	var exporter: GDScript = load(addon.path_join("glb_exporter.gd"))
	var export_scene: GDScript = load(addon.path_join("export_scene.gd"))
	var job: Dictionary = exporter.prepare(species.mesh, skeleton, species.manifest["bones"]["sockets"], true, [])
	exporter.compute(job)
	var character: Node3D = exporter.finish(job)
	var scene: Dictionary = export_scene.read(character, null, {}, skeleton, head_up)
	var ok: bool = exporter.write(character, job["toon"], glb) == OK and export_scene.save(glb, scene, null) == OK
	check("exporta heroe.glb, heroe.tres y heroe.tscn", ok and FileAccess.file_exists(glb.get_basename() + ".tscn"))
	print("MEDIDA ejes de la cabeza guardados: %s" % scene["head_axes"])
	species.scene.free()
	return editor


func _run_child(dir: String) -> Dictionary:
	var output := []
	var script := ProjectSettings.globalize_path("res://probar_cabeza_juego.gd")
	OS.execute("bash", ["-c", "ulimit -v 4000000; exec timeout 120 '%s' --headless --path '%s' -s '%s' -- --hijo %s 2>&1"
		% [OS.get_executable_path(), tmp, script, dir]], output, true)
	var out := {"done": false, "bad": 0}
	for line: String in (output[0] if output.size() else "").split("\n"):
		out["done"] = out["done"] or line.strip_edges() == "HIJO: TERMINADO"
		for bad in ["Parse Error", "Failed to load", "SCRIPT ERROR"]:
			out["bad"] += int(line.contains(bad))
		if line.begins_with("CABEZA "):
			var parts := line.substr(7).split(" ", true, 1)
			out[parts[0]] = str_to_var(parts[1])
		if line.begins_with("INFO "):
			out["info"] = line.substr(5)
	return out


func _godot(args: Array) -> void:
	OS.execute("bash", ["-c", "ulimit -v 4000000; exec timeout 180 '%s' %s >/dev/null 2>&1"
		% [OS.get_executable_path(), " ".join(args.map(func(a: String) -> String: return "'%s'" % a))]], [], true)


## .import del .glb con el BoneMap humanoide (como probar_pelo_proyecto_vacio).
func _set_bonemap(glb: String) -> void:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	doc.append_from_file(glb, state)
	var scene: Node = doc.generate_scene(state)
	var skeleton: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
	var map := BoneMap.new()
	map.profile = SkeletonProfileHumanoid.new()
	for i in map.profile.bone_size:
		var bone := map.profile.get_bone_name(i)
		if skeleton.find_bone(bone) >= 0:
			map.set_skeleton_bone_name(bone, bone)
	ResourceSaver.save(map, "user://d29_bonemap.tres")
	var config := ConfigFile.new()
	config.load(glb + ".import")
	config.set_value("params", "_subresources", {"nodes": {"PATH:" + str(scene.get_path_to(skeleton)): {"retarget/bone_map": load("user://d29_bonemap.tres")}}})
	OS.delay_msec(1100)  # Godot ve el .import cambiado por su hora en segundos
	config.save(glb + ".import")
	scene.free()


func _write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _remove(path: String) -> void:
	if path.ends_with("/d29_vacio") and DirAccess.dir_exists_absolute(path):
		OS.execute("rm", ["-rf", path])


# ---------------------------------------------------------------- hijo (en el proyecto vacío, sin el addon)

func _child(dir: String) -> void:
	var packed: PackedScene = load("res://%s/heroe.tscn" % dir)
	if packed == null:
		return
	var instance: Node = packed.instantiate()
	var player := instance.get_node("Animacion") as AnimationPlayer
	player.autoplay = ""  # quieto, en reposo
	root.add_child(instance)
	await process_frame
	await process_frame
	var skeleton: Skeleton3D = instance.find_children("*", "Skeleton3D", true, false)[0]
	var shader := player.get("material") as ShaderMaterial
	print("INFO esqueleto %s" % skeleton.name)
	print("CABEZA rest %s" % var_to_str(shader.get_shader_parameter("hair_head")).replace("\n", ""))
	var head := skeleton.find_bone("Head")
	var up: float = player.get("head_up")
	var plain := (skeleton.global_transform * skeleton.get_bone_global_pose(head)).translated_local(Vector3(0, up, 0)).affine_inverse()
	print("CABEZA no_axes %s" % var_to_str(plain).replace("\n", ""))
	skeleton.set_bone_pose_rotation(head, skeleton.get_bone_pose_rotation(head) * Quaternion(Vector3.UP, PI / 2.0))
	await process_frame
	await process_frame
	print("CABEZA turned %s" % var_to_str(shader.get_shader_parameter("hair_head")).replace("\n", ""))
