extends SceneTree
# Pasos F33 y F33b (ficha `ruta/pasos/F33_pelo_proyecto_vacio.md`): el pelo exportado, en un proyecto de Godot vacío.
# Exporta la trenza (`claude_pelo`) como el editor (GlbExporter + HairScene) a una carpeta temporal de user://, crea
# allí un proyecto vacío, lo importa con `godot --headless --import` y lanza un hijo (este mismo script con `--hijo`)
# que carga `heroe.tscn`, gira la cabeza y el tronco sobre el eje Y del mundo y mide. Compara con el editor.
# Casos: (a) sin BoneMap; (b) con BoneMap humanoide (el esqueleto pasa a llamarse GeneralSkeleton): lo mismo y,
# además, el mismo movimiento que sin BoneMap. Control negativo: la misma .tscn sin simulador tiene que NO pasar las
# comprobaciones. Borra la carpeta temporal al terminar. Sin ventana, sin red.
# F40 (ficha `ruta/pasos/F40_escena_godot.md`): exporta como el editor (ExportScene) la trenza y también sin pelo; en
# los cuatro casos (con y sin pelo, con y sin BoneMap) la escena lleva el .tres en el cuerpo y «Animacion» en autoplay,
# sonando, que mueve el esqueleto igual con y sin BoneMap; sin pelo, el .glb es idéntico al exportado sin la escena. El
# hijo comprueba la escena con su autoplay y luego, en otra copia sin autoplay, el pelo. Control negativo: la .tscn
# mínima (sin «Animacion») NO pasa las comprobaciones de escena.
# F58 (ficha `ruta/pasos/F58_prueba_ve_errores.md`): el hijo debe imprimir «HIJO: TERMINADO», salir con 0 y no escribir «Parse Error», «Failed to load» ni «SCRIPT ERROR»
# (Detecta: quitar el print final del hijo, o `quit(3)`, o romper MOUNT -> falla «hijo ...: terminó...»).
# Uso: (ulimit -v 4000000; timeout 300 godot --headless --path pruebas/godot -s probar_pelo_proyecto_vacio.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')
# Que detecta el fallo: el control negativo (sin simulador); en HairScene.save, volver a colgar el simulador de la ruta
# fija `Armature/Skeleton3D` -> falla «con BoneMap»; quitar el encogido de HairPhysics._inflate (F33b) -> falla «quieto»;
# en ExportScene.read, no hornear la animación -> fallan las cuatro «Animacion en autoplay» (F40).
# F52 (ficha `ruta/pasos/F52_tiras_pelo_pose_a.md`): exporta también long01 y, sin BoneMap, lo compara con el editor
# (las tiras se miden en pose A). Detecta: en HairScene.measure, no pasar «pose_a» -> falla «long01: cabeza como el editor».

const CELLS := 7  # cadenas de la trenza
const SHAPES := 26  # choques que lleva la .tscn
const DRAG := 0.6  # arrastre de la trenza (pack.json)
const DT := 1.0 / 60.0
const LAG_MIN_MM := 10.0  # como probar_pelo_exportado: al girar la cabeza la punta se queda atrás
const STILL_MAX_MM := 2.0  # PROVISIONAL: quieto; el de PE.4 (F33 medía 8,8 mm en la trenza; tras F33b, 0)
const DIFF_MAX_MM := 5.0  # PROVISIONAL: retraso de la punta al girar la cabeza, proyecto vacío frente a editor (medido 0,0)
const TORSO_DIFF_MAX_MM := 5.0  # PROVISIONAL: igual al girar el tronco (medido 0,8)
const MAPPED_DIFF_MAX_MM := DIFF_MAX_MM  # PROVISIONAL (F33b): con BoneMap frente a sin BoneMap, cabeza y tronco
const MIN_TRACKS := 53  # PROVISIONAL (F40): pistas de giro, una por hueso con pareja en humanoide.json (medido 53)
const HAND_MIN_MM := 100.0  # PROVISIONAL (F40): la mano, lejos de la pose T al empezar la animación (medido 615,4)
const MAPPED_HAND_MAX_MM := 5.0  # PROVISIONAL (F40): la mano con BoneMap donde sin BoneMap, a los 0,5 s (medido 0,00)
const LONG_DIFF_MAX_MM := 5.0  # PROVISIONAL (F52): long01 frente al editor; medido cabeza 0,3 y tronco 0,2 (antes 30,6 y 0,6)
const PACK := "claude_pelo"
const PIECE := "cabello_trenza"
var failures := 0
var quiet := false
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
		print("HIJO: TERMINADO")  # F58: solo si llegó al final
		quit(0)
		return
	await _parent()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	if not quiet:
		print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


# ---------------------------------------------------------------- padre

func _parent() -> void:
	tmp = ProjectSettings.globalize_path("user://f33_vacio")
	_remove(tmp)
	for d in ["sin_bonemap", "con_bonemap", "negativo", "sin_pelo", "sin_pelo_bonemap", "long01"]:
		DirAccess.make_dir_recursive_absolute(tmp.path_join(d))
	var file := FileAccess.open(tmp.path_join("project.godot"), FileAccess.WRITE)
	file.store_string("config_version=5\n\n[application]\n\nconfig/name=\"Pelo exportado vacio\"\nconfig/features=PackedStringArray(\"4.7\")\n")
	file.close()
	var editor: Dictionary = await _export(tmp.path_join("sin_bonemap/heroe.glb"), true)
	await _export(tmp.path_join("sin_pelo/heroe.glb"), false)
	var long_editor: Dictionary = await _export(tmp.path_join("long01/heroe.glb"), true, ["makehuman", "long01"])  # F52
	for ext in ["glb", "tres", "tscn"]:
		DirAccess.copy_absolute(tmp.path_join("sin_bonemap/heroe." + ext), tmp.path_join("con_bonemap/heroe." + ext))
		DirAccess.copy_absolute(tmp.path_join("sin_bonemap/heroe." + ext), tmp.path_join("negativo/heroe." + ext))
		DirAccess.copy_absolute(tmp.path_join("sin_pelo/heroe." + ext), tmp.path_join("sin_pelo_bonemap/heroe." + ext))
	_write(tmp.path_join("negativo/heroe.tscn"), "[gd_scene format=3]\n\n[ext_resource type=\"PackedScene\" path=\"heroe.glb\" id=\"1_glb\"]\n\n[node name=\"heroe\" instance=ExtResource(\"1_glb\")]\n")
	_godot(["--headless", "--path", tmp, "--import"])
	_set_bonemap(tmp.path_join("con_bonemap/heroe.glb"))
	_set_bonemap(tmp.path_join("sin_pelo_bonemap/heroe.glb"))
	_godot(["--headless", "--path", tmp, "--import"])
	var plain := _run_child("sin_bonemap")
	var mapped := _run_child("con_bonemap")
	var negative := _run_child("negativo")
	var bare := _run_child("sin_pelo")
	var bare_mapped := _run_child("sin_pelo_bonemap")
	var long := _run_child("long01")
	print("  MEDIDA editor: cabeza %.1f mm, tronco %.1f mm | sin BoneMap: %s, quieto %s mm | con BoneMap: %s, quieto %s mm, %s"
		% [editor["lag_neck"], editor["lag_spine"], plain.get("MOV", "-"), plain.get("still", "-"), mapped.get("MOV", "-"),
		mapped.get("still", "-"), mapped.get("INFO", "-")])
	_judge("sin BoneMap", plain, editor)
	_judge("con BoneMap", mapped, editor)
	check("con BoneMap: esqueleto GeneralSkeleton", mapped.get("INFO", "").contains("GeneralSkeleton"), mapped.get("INFO", "-"))
	for key in ["lag_neck", "lag_spine"]:
		check("con BoneMap: %s como sin BoneMap" % key, absf(float(mapped.get(key, "999")) - float(plain.get(key, "0")))
			<= MAPPED_DIFF_MAX_MM, "%s frente a %s mm" % [mapped.get(key, "?"), plain.get(key, "?")])
	check("control negativo: sin simulador NO pasa las comprobaciones", not _passes(negative, editor))
	_judge_long(long, long_editor)
	for pair in [["sin_bonemap", plain], ["con_bonemap", mapped], ["negativo", negative], ["sin_pelo", bare],
			["sin_pelo_bonemap", bare_mapped], ["long01", long]]:
		_judge_child(pair[0], pair[1])
	print("  MEDIDA escena: %s | %s | %s | %s" % [plain.get("ESCENA", "-"), mapped.get("ESCENA", "-"), bare.get("ESCENA", "-"),
		bare_mapped.get("ESCENA", "-")])
	for pair in [["con pelo, sin BoneMap", plain], ["con pelo, con BoneMap", mapped]]:
		_judge_scene(pair[0], pair[1])
	for pair in [["sin pelo, sin BoneMap", bare], ["sin pelo, con BoneMap", bare_mapped]]:
		check("%s: carga heroe.tscn sin errores ni avisos" % pair[0], pair[1].get("load", "") == "1" and pair[1].get("warn", "1") == "0",
			"avisos " + pair[1].get("warn", "?"))
		_judge_scene(pair[0], pair[1])
	check("sin pelo, con BoneMap: esqueleto GeneralSkeleton", bare_mapped.get("INFO", "").contains("GeneralSkeleton"), bare_mapped.get("INFO", "-"))
	for pair in [["con pelo", plain, mapped], ["sin pelo", bare, bare_mapped]]:
		var gap := _hand(pair[1]).distance_to(_hand(pair[2])) * 1000.0
		check("%s: con BoneMap la animación pone la mano donde sin BoneMap" % pair[0], gap <= MAPPED_HAND_MAX_MM, "%.2f mm" % gap)
	check("control negativo: la .tscn mínima NO pasa las comprobaciones de escena", not _scene_passes(negative))
	# F66: el horneado no mete nada en la raíz del árbol (en la _ready de la ventana la raíz está ocupada: «Parent node is busy»)
	var source := FileAccess.get_file_as_string(root_dir.path_join("godot/addons/creador/export_scene.gd"))
	check("F66: export_scene.gd no cuelga nada de la raíz del árbol", source != "" and not _adds_to_root(source))
	check("control negativo F66: un horneado que hace root.add_child SÍ se detecta", _adds_to_root("x\n\t(Engine.get_main_loop() as SceneTree).root.add_child(copy)\n"))
	if OS.get_environment("F33_DEBUG") == "":
		_remove(tmp)
	DirAccess.remove_absolute("user://f33_bonemap.tres")


func _judge(tag: String, r: Dictionary, editor: Dictionary) -> void:
	check("%s: carga heroe.tscn sin errores ni avisos" % tag, r.get("load", "") == "1" and r.get("warn", "1") == "0", "avisos " + r.get("warn", "?"))
	check("%s: simulador con %d cadenas, %d choques con hueso y arrastre %.1f" % [tag, CELLS, SHAPES, DRAG],
		r.get("sim", "") == "1" and r.get("cells", "") == str(CELLS) and r.get("shapes", "") == str(SHAPES)
		and r.get("bad", "1") == "0" and is_equal_approx(float(r.get("drag", "0")), DRAG), str(r))
	check("%s: quieto no se mueve" % tag, float(r.get("still", "999")) <= STILL_MAX_MM, "%s mm" % r.get("still", "?"))
	check("%s: al girar la cabeza la punta se queda atrás" % tag, float(r.get("lag_neck", "0")) >= LAG_MIN_MM, "%s mm" % r.get("lag_neck", "?"))
	check("%s: cabeza como el editor" % tag, absf(float(r.get("lag_neck", "999")) - editor["lag_neck"]) <= DIFF_MAX_MM,
		"%s frente a %.1f mm" % [r.get("lag_neck", "?"), editor["lag_neck"]])
	check("%s: tronco como el editor" % tag, absf(float(r.get("lag_spine", "999")) - editor["lag_spine"]) <= TORSO_DIFF_MAX_MM,
		"%s frente a %.1f mm" % [r.get("lag_spine", "?"), editor["lag_spine"]])


## F52: long01 sin BoneMap, frente al editor (cabeza y tronco).
func _judge_long(r: Dictionary, editor: Dictionary) -> void:
	print("  MEDIDA long01 editor: cabeza %.1f mm, tronco %.1f mm | exportado: %s, quieto %s mm" % [editor["lag_neck"],
		editor["lag_spine"], r.get("MOV", "-"), r.get("still", "-")])
	check("long01: carga heroe.tscn sin errores ni avisos", r.get("load", "") == "1" and r.get("warn", "1") == "0", "avisos " + r.get("warn", "?"))
	check("long01: quieto no se mueve", float(r.get("still", "999")) <= STILL_MAX_MM, "%s mm" % r.get("still", "?"))
	for key in ["lag_neck", "lag_spine"]:
		check("long01: %s como el editor" % ("cabeza" if key == "lag_neck" else "tronco"),
			absf(float(r.get(key, "999")) - editor[key]) <= LONG_DIFF_MAX_MM, "%s frente a %.1f mm" % [r.get(key, "?"), editor[key]])


## F40: el .tres en el cuerpo y «Animacion» en autoplay, sonando, con sus pistas y moviendo la mano.
func _judge_scene(tag: String, r: Dictionary) -> void:
	check("%s: el cuerpo lleva heroe.tres" % tag, r.get("mat", "0") == "1", "mallas con el .tres: " + r.get("mat", "?"))
	check("%s: «Animacion» en autoplay, sonando, con ≥ %d pistas" % [tag, MIN_TRACKS], r.get("play", "0") == "1"
		and r.get("auto", "") != "" and r.get("cur", "-") == r.get("auto", "") and int(r.get("tracks", "0")) >= MIN_TRACKS,
		"autoplay «%s», suena «%s», %s pistas" % [r.get("auto", "?"), r.get("cur", "?"), r.get("tracks", "?")])
	check("%s: la animación mueve el esqueleto" % tag, float(r.get("hand_mm", "0")) >= HAND_MIN_MM, "mano a %s mm de la pose T" % r.get("hand_mm", "?"))


func _scene_passes(r: Dictionary) -> bool:
	var before := failures
	quiet = true
	_judge_scene("negativo (se espera que falle)", r)
	var failed := failures > before
	failures = before
	quiet = false
	return not failed


func _hand(r: Dictionary) -> Vector3:
	return Vector3(float(r.get("hx", "99")), float(r.get("hy", "99")), float(r.get("hz", "99")))


func _passes(r: Dictionary, editor: Dictionary) -> bool:
	var before := failures
	quiet = true
	_judge("negativo (se espera que falle)", r, editor)
	var failed := failures > before
	failures = before
	quiet = false
	return not failed


## F58: el hijo tiene que haber llegado al final («HIJO: TERMINADO»), salir con 0 y no haber escrito errores de carga.
func _judge_child(tag: String, r: Dictionary) -> void:
	check("hijo %s: terminó, salió con 0 y sin errores de compilación o carga" % tag,
		r.get("done", "0") == "1" and r.get("exit", "-1") == "0" and r.get("bad_lines", "1") == "0",
		"terminó %s, salida %s, líneas de error %s" % [r.get("done", "?"), r.get("exit", "?"), r.get("bad_lines", "?")])


func _run_child(dir: String) -> Dictionary:
	var output := []
	var script := ProjectSettings.globalize_path("res://probar_pelo_proyecto_vacio.gd")
	var code := OS.execute("bash", ["-c", "ulimit -v 4000000; exec timeout 120 '%s' --headless --path '%s' -s '%s' -- --hijo %s 2>&1"
		% [OS.get_executable_path(), tmp, script, dir]], output, true)
	var out := {"warn": "0", "exit": str(code), "done": "0", "bad_lines": "0"}
	var text: String = output[0] if output.size() else ""
	if OS.get_environment("F33_DEBUG") != "":
		print(text)
	for line in text.split("\n"):
		if line.strip_edges() == "HIJO: TERMINADO":
			out["done"] = "1"
		for bad in ["Parse Error", "Failed to load", "SCRIPT ERROR"]:
			if line.contains(bad):
				out["bad_lines"] = str(int(out["bad_lines"]) + 1)
				break
		if line.begins_with("WARNING") or line.begins_with("ERROR") or line.begins_with("SCRIPT ERROR"):
			out["warn"] = str(int(out["warn"]) + 1)
		if line.begins_with("DATOS ") or line.begins_with("ESCENA "):
			if line.begins_with("ESCENA "):
				out["ESCENA"] = line.substr(7)
			for pair in line.substr(line.find(" ") + 1).split(" "):
				var kv := pair.split("=", true, 1)
				if kv.size() == 2:
					out[kv[0]] = kv[1]
		if line.begins_with("INFO ") or line.begins_with("MOV "):
			out[line.get_slice(" ", 0)] = line
	return out


func _godot(args: Array) -> void:
	OS.execute("bash", ["-c", "ulimit -v 4000000; exec timeout 180 '%s' %s >/dev/null 2>&1"
		% [OS.get_executable_path(), " ".join(args.map(func(a: String) -> String: return "'%s'" % a))]], [], true)


## .import del .glb con el BoneMap humanoide (nombres iguales a los del perfil, que son los que lleva el .glb).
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
	ResourceSaver.save(map, "user://f33_bonemap.tres")
	var config := ConfigFile.new()
	config.load(glb + ".import")
	config.set_value("params", "_subresources", {"nodes": {"PATH:" + str(scene.get_path_to(skeleton)): {"retarget/bone_map": load("user://f33_bonemap.tres")}}})
	OS.delay_msec(1100)  # F33b: Godot ve el .import cambiado por su hora en segundos; en el mismo segundo, no reimporta
	config.save(glb + ".import")
	scene.free()


func _write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _remove(path: String) -> void:
	if path.ends_with("/f33_vacio") and DirAccess.dir_exists_absolute(path):  # `rm`: el borrado de Godot no ve `.godot`
		OS.execute("rm", ["-rf", path])


## Exporta como el editor (con la trenza o sin pelo) y devuelve lo que el editor mide con el mismo movimiento.
## F40: sin pelo, exporta otra vez sin ExportScene.read y compara el .glb byte a byte.
func _export(glb: String, with_hair: bool, piece := [PACK, PIECE]) -> Dictionary:
	var library = load(addon.path_join("pack_library.gd")).new()
	library.scan(PackedStringArray([root_dir.path_join("godot/packs")]))
	var species = load(addon.path_join("species_data.gd")).new()
	species.load_folder(root_dir.path_join("godot/datos/humana"))
	root.add_child(species.scene)
	var skeleton: Skeleton3D = species.skeleton
	skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
	var updater = load(addon.path_join("character_updater.gd")).new(species)
	var pieces: GDScript = load(addon.path_join("body_piece.gd"))
	var exporter: GDScript = load(addon.path_join("glb_exporter.gd"))
	var scene_script: GDScript = load(addon.path_join("hair_scene.gd"))
	var export_scene: GDScript = load(addon.path_join("export_scene.gd"))
	var animations = load(addon.path_join("animation_set.gd")).new()
	check("carga las animaciones", animations.load_file(root_dir.path_join("godot/datos/animaciones/humanoide.json")) == "")
	root.add_child(animations.scene)
	var limits: Dictionary = load(addon.path_join("joint_limits.gd")).load_file(root_dir.path_join("godot/datos/animaciones/limites.json"))
	var worn: Array = []
	var editor := {}
	var hair := {}
	if with_hair:
		var mesh: MeshInstance3D = pieces.attach(library.load_piece(piece[0], piece[1]), skeleton)
		pieces.follow(mesh, species.mesh)
		updater.pieces.append(mesh)
		worn.append(mesh)
	updater.update({}, false)
	if with_hair:
		var physics: GDScript = load(addon.path_join("hair_physics.gd"))
		var chains: Array[PackedStringArray] = load(addon.path_join("hair_chains.gd")).build(worn[0], skeleton)
		var simulator: SpringBoneSimulator3D = physics.attach(skeleton, chains, species.mesh, physics.settings_of(library.piece(piece[0], piece[1])))
		await process_frame
		editor = await _motion(skeleton, simulator)
		hair = scene_script.read(simulator)
	var job: Dictionary = exporter.prepare(species.mesh, skeleton, species.manifest["bones"]["sockets"], true, worn)
	exporter.compute(job)
	var character: Node3D = exporter.finish(job)
	var copied: SpringBoneSimulator3D = scene_script.measure(hair, character) if with_hair else null
	var scene: Dictionary = export_scene.read(character, animations, limits)
	var ok: bool = exporter.write(character, job["toon"], glb) == OK and export_scene.save(glb, scene,
		scene_script.prepare(copied) if copied else null) == OK
	check("%s: exporta heroe.glb, heroe.tres y heroe.tscn" % ("con pelo" if with_hair else "sin pelo"), ok
		and FileAccess.file_exists(glb.get_basename() + ".tres") and FileAccess.file_exists(glb.get_basename() + ".tscn"))
	if copied:
		copied.free()
	if not with_hair:
		var plain := glb.get_basename() + "_sin_escena.glb"
		var again: Dictionary = exporter.prepare(species.mesh, skeleton, species.manifest["bones"]["sockets"], true, worn)
		exporter.compute(again)
		exporter.write(exporter.finish(again), again["toon"], plain)
		check("sin pelo: el .glb es idéntico al exportado sin la escena", FileAccess.get_sha256(glb) == FileAccess.get_sha256(plain)
			and FileAccess.get_sha256(glb) != "")
		for file in [plain, plain.get_basename() + ".tres"]:
			DirAccess.remove_absolute(file)
	animations.scene.free()
	species.scene.free()
	return editor


# ---------------------------------------------------------------- hijo (corre dentro del proyecto vacío)

func _child(dir: String) -> void:
	var packed = load("res://%s/heroe.tscn" % dir)
	if packed == null:
		print("DATOS load=0")
		return
	await _scene_data(packed)
	var instance: Node = packed.instantiate()
	var player := instance.get_node_or_null("Animacion") as AnimationPlayer
	if player:
		player.autoplay = ""  # F40: el pelo se mide quieto y con giros a mano, sin la animación
	root.add_child(instance)
	await process_frame  # F33b: el simulador se cuelga del esqueleto un fotograma después
	var skeleton: Skeleton3D = instance.find_children("*", "Skeleton3D", true, false)[0]
	var sims := skeleton.find_children("*", "SpringBoneSimulator3D", false, false)
	print("INFO esqueleto %s, simuladores bajo el esqueleto %d, bajo la raiz %d" % [skeleton.name, sims.size(),
		instance.find_children("*", "SpringBoneSimulator3D", false, false).size()])
	if sims.is_empty():
		print("DATOS load=1 sim=0")
		return
	var sim: SpringBoneSimulator3D = sims[0]
	skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
	await process_frame
	var shapes := sim.get_children().filter(func(n: Node) -> bool: return n is SpringBoneCollision3D)
	var bad := shapes.filter(func(n: Node) -> bool: return skeleton.find_bone(n.bone_name) < 0).size()
	var r: Dictionary = await _motion(skeleton, sim)
	print("DATOS load=1 sim=1 cells=%d shapes=%d bad=%d drag=%.2f still=%.2f lag_neck=%.1f lag_spine=%.1f" % [
		sim.setting_count, shapes.size(), bad, sim.get_joint_drag(0, 1), r["still"], r["lag_neck"], r["lag_spine"]])
	print("MOV cabeza %.1f mm, tronco %.1f mm" % [r["lag_neck"], r["lag_spine"]])


## F40: la escena con su autoplay: material del cuerpo, animación sonando, la mano fuera de la pose T y, a los 0,5 s,
## dónde está la mano (en el mundo). Luego la quita.
func _scene_data(packed: PackedScene) -> void:
	var instance: Node = packed.instantiate()
	root.add_child(instance)
	await process_frame
	await process_frame
	var skeleton: Skeleton3D = instance.find_children("*", "Skeleton3D", true, false)[0]
	var meshes := instance.find_children("*", "MeshInstance3D", true, false)
	var body: MeshInstance3D = meshes[0]
	for mesh: MeshInstance3D in meshes:
		if mesh.mesh.surface_get_array_len(0) > body.mesh.surface_get_array_len(0):
			body = mesh
	var tres := meshes.filter(func(m: MeshInstance3D) -> bool: return _is_tres(m.material_override))
	var player := instance.get_node_or_null("Animacion") as AnimationPlayer
	var hand := skeleton.find_bone("LeftHand")
	var moved := (skeleton.get_bone_global_pose(hand).origin - skeleton.get_bone_global_rest(hand).origin).length() * 1000.0
	var line := "ESCENA mat=%d play=0" % (1 if tres == [body] else 0)
	if player and player.autoplay != "":
		var playing := player.is_playing()
		var current := player.current_animation
		player.seek(0.5, true)
		var at := skeleton.global_transform * skeleton.get_bone_global_pose(hand).origin
		line = "ESCENA mat=%d play=%d auto=%s cur=%s tracks=%d hand_mm=%.1f hx=%.5f hy=%.5f hz=%.5f" % [1 if tres == [body] else 0,
			1 if playing else 0, player.autoplay, current, player.get_animation(player.autoplay).get_track_count(), moved, at.x, at.y, at.z]
	print(line)
	instance.free()


func _is_tres(material: Material) -> bool:
	return material != null and material.resource_path.ends_with("/heroe.tres")


## Quieto 60 f; giro de cabeza de 30° (30 f) y vuelta; giro de tronco de 30° y vuelta. Giros sobre el eje Y del MUNDO.
## Mide (mm) cuánto se queda atrás la punta de cada cadena respecto a donde la llevaría la cabeza.
func _motion(skeleton: Skeleton3D, sim: SpringBoneSimulator3D) -> Dictionary:
	var tips := PackedInt32Array()
	for i in sim.setting_count:
		tips.append(sim.get_joint_bone(i, sim.get_joint_count(i) - 1))
	var head := skeleton.find_bone("Head")
	var neck := skeleton.find_bone("Neck")
	var spine := skeleton.find_bone("Spine")
	var start := {}
	for t in tips:
		start[t] = skeleton.get_bone_global_pose(t).origin
	var head0 := skeleton.get_bone_global_pose(head)
	var neck0 := skeleton.get_bone_pose_rotation(neck)
	var spine0 := skeleton.get_bone_pose_rotation(spine)
	var neck_up := skeleton.get_bone_global_pose(skeleton.get_bone_parent(neck)).basis.get_rotation_quaternion()
	var spine_up := skeleton.get_bone_global_pose(skeleton.get_bone_parent(spine)).basis.get_rotation_quaternion()
	var res := {"still": 0.0, "lag_neck": 0.0, "lag_spine": 0.0}
	var phase := ["still"]
	var on_update := func() -> void:
		var carry := skeleton.get_bone_global_pose(head) * head0.affine_inverse()
		var worst := 0.0
		for t in tips:
			worst = maxf(worst, skeleton.get_bone_global_pose(t).origin.distance_to(carry * start[t]))
		if phase[0] in res:
			res[phase[0]] = maxf(res[phase[0]], worst * 1000.0)
	skeleton.skeleton_updated.connect(on_update)
	for f in 60 + 30 + 90 + 30 + 90:
		var turn := Quaternion(Vector3.UP, deg_to_rad(30.0) * sin(PI * ((f - 60) % 30 + 1) / 30.0))
		if f >= 60 and f < 90:
			skeleton.set_bone_pose_rotation(neck, neck_up.inverse() * turn * neck_up * neck0)
			phase[0] = "lag_neck"
		elif f >= 90 and f < 180:
			skeleton.set_bone_pose_rotation(neck, neck0)
			phase[0] = "back"
		elif f >= 180 and f < 210:
			skeleton.set_bone_pose_rotation(spine, spine_up.inverse() * Quaternion(Vector3.UP, deg_to_rad(30.0) * sin(PI * (f - 179) / 30.0)) * spine_up * spine0)
			phase[0] = "lag_spine"
		elif f >= 210:
			skeleton.set_bone_pose_rotation(spine, spine0)
			phase[0] = "back"
		skeleton.advance(DT)
		await process_frame
	skeleton.skeleton_updated.disconnect(on_update)
	return res


func _adds_to_root(source: String) -> bool:
	for line in source.split("\n"):
		if not line.strip_edges().begins_with("#") and line.contains("root.add_child"):
			return true
	return false
