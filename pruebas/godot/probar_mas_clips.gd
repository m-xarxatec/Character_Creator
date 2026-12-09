extends SceneTree
# Paso M31: más clips (UAL1_Extra.glb) y cargar clips propios (AnimationSet.add_clips, botón «Más clips…»). Sin ventana.
# Los archivos de prueba se crean por código en user://mas_clips/ (no pisa otras pruebas).
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_mas_clips.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')

const OUT := "user://mas_clips"
const EXTRA_CLIPS := 12  # PROVISIONAL: clips de UAL1_Extra.glb (medida real: 12)

var failures := 0
var root_dir := ""


func _initialize() -> void:
	root_dir = ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	DirAccess.make_dir_recursive_absolute(OUT)
	var set_path := root_dir.path_join("godot/datos/animaciones/humanoide.json")
	var animations = _load_set(set_path)
	check("el juego carga con 5 clips", animations.clip_ids().size() == 5)
	_check_extra(animations)
	_check_own(animations)
	_check_invalid(animations)
	animations.scene.free()
	await _check_button(set_path)
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _load_set(path: String):
	var animations = load(root_dir.path_join("godot/addons/creador/animation_set.gd")).new()
	var error: String = animations.load_file(path)
	check("carga %s" % path.get_file(), error == "", error)
	root.add_child(animations.scene)
	return animations


func _check_extra(animations) -> void:
	var error: String = animations.add_clips(root_dir.path_join("godot/datos/animaciones/UAL1_Extra.glb"))
	check("UAL1_Extra.glb se añade sin error", error == "", error)
	check("quedan 5 + %d clips" % EXTRA_CLIPS, animations.added == EXTRA_CLIPS and animations.clips.size() == 5 + EXTRA_CLIPS,
		"añadidos %d" % animations.added)
	var ids: Array = animations.clip_ids()
	check("un clip nuevo se puede reproducir y avanza", animations.play(ids[6]) and animations.length() > 0.0)
	var before: Quaternion = animations.skeleton.get_bone_pose_rotation(animations.skeleton.find_bone("pelvis"))
	animations.seek(animations.length() * 0.3)
	check("el clip nuevo mueve el esqueleto", animations.skeleton.get_bone_pose_rotation(animations.skeleton.find_bone("pelvis")) != before
		or animations.skeleton.get_bone_pose_position(animations.skeleton.find_bone("pelvis")) != Vector3.ZERO)
	check("las poses fijas siguen en la lista", animations.entries().size() == 5 + EXTRA_CLIPS + animations.poses.size())
	error = animations.add_clips(root_dir.path_join("godot/datos/animaciones/UAL1_Extra.glb"))
	var unique := {}
	for id: String in animations.clip_ids():
		unique[id] = true
	check("añadirlo otra vez no repite ids", error == "" and unique.size() == animations.clips.size())


# glTF mínimo a mano (sin malla: una cadena de nodos, un «skin» y un clip de giro en `anim_bone`). Godot lo abre con su esqueleto.
func _write_gltf(path: String, names: Array, parents: Array, rests: Array, anim_bone: String) -> void:
	var nodes := []
	var roots := []
	for i in names.size():
		var rest: Transform3D = rests[i]
		var q := rest.basis.get_rotation_quaternion()
		nodes.append({"name": names[i], "translation": [rest.origin.x, rest.origin.y, rest.origin.z], "rotation": [q.x, q.y, q.z, q.w], "children": []})
		if parents[i] < 0:
			roots.append(i)
		else:
			nodes[parents[i]]["children"].append(i)
	for node: Dictionary in nodes:
		if node["children"].is_empty():
			node.erase("children")
	var buffer := PackedByteArray()
	buffer.append_array(PackedFloat32Array([0.0, 1.0]).to_byte_array())
	var turn := Quaternion(Vector3.RIGHT, 0.5)
	buffer.append_array(PackedFloat32Array([0, 0, 0, 1, turn.x, turn.y, turn.z, turn.w]).to_byte_array())
	var skin_node := {"name": "Piel", "skin": 0}
	nodes.append(skin_node)
	var gltf := {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": roots + [nodes.size() - 1]}], "nodes": nodes,
		"skins": [{"joints": range(names.size()), "skeleton": roots[0]}],
		"buffers": [{"byteLength": buffer.size(), "uri": "data:application/octet-stream;base64," + Marshalls.raw_to_base64(buffer)}],
		"bufferViews": [{"buffer": 0, "byteOffset": 0, "byteLength": 8}, {"buffer": 0, "byteOffset": 8, "byteLength": 32}],
		"accessors": [{"bufferView": 0, "componentType": 5126, "count": 2, "type": "SCALAR", "min": [0.0], "max": [1.0]},
			{"bufferView": 1, "componentType": 5126, "count": 2, "type": "VEC4"}],
		"animations": [{"name": "Saludo_Propio", "samplers": [{"input": 0, "output": 1}],
			"channels": [{"sampler": 0, "target": {"node": names.find(anim_bone), "path": "rotation"}}]}]}
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(gltf))
	file.close()


# Esqueleto con los nombres humanoides del personaje y el mismo reposo que la fuente; rest_turn gira un brazo.
func _write_humanoid(animations, path: String, rest_turn := 0.0) -> void:
	var reverse := {}
	for bone: String in animations.bones:
		reverse[animations.bones[bone]] = bone
	var source: Skeleton3D = animations.skeleton
	var names := []
	var parents := []
	var rests := []
	for bone in source.get_bone_count():
		var name: String = reverse.get(source.get_bone_name(bone), source.get_bone_name(bone))
		names.append(name)
		parents.append(source.get_bone_parent(bone))
		var rest := source.get_bone_rest(bone)
		if name == "LeftUpperArm" and rest_turn != 0.0:
			rest.basis = rest.basis * Basis(Vector3.FORWARD, deg_to_rad(rest_turn))
		rests.append(rest)
	_write_gltf(path, names, parents, rests, "Spine")
	check("se crea el archivo de prueba %s" % path.get_file(), FileAccess.file_exists(path))


func _check_own(animations) -> void:
	var path := OUT.path_join("humanoide.gltf")
	_write_humanoid(animations, path)
	var count: int = animations.clips.size()
	var error: String = animations.add_clips(ProjectSettings.globalize_path(path))
	check("un .glb propio con nombres humanoides se añade", error == "" and animations.added == 1, error)
	check("el clip propio se llama Saludo Propio", animations.clips.size() == count + 1 and animations.clips[-1]["nombre"] == "Saludo Propio")
	var spine: int = animations.skeleton.find_bone("spine_01")
	animations.play(animations.clips[-1]["id"])
	animations.seek(0.5)
	check("el clip propio gira el hueso mapeado (Spine → spine_01)",
		animations.skeleton.get_bone_pose_rotation(spine).angle_to(animations.skeleton.get_bone_rest(spine).basis.get_rotation_quaternion()) > 0.05)


func _check_invalid(animations) -> void:
	var count: int = animations.clips.size()
	var before: Array = animations.clip_ids()
	var error: String = animations.add_clips(root_dir.path_join("godot/datos/humana/manifiesto.json"))
	check("un .json no es un clip: error claro", error.contains("No se puede abrir"), error)
	error = animations.add_clips("/no/existe.glb")
	check("un archivo que no existe: error claro", error.contains("No se puede abrir"), error)
	error = animations.add_clips(root_dir.path_join("godot/datos/humana/cuerpo.glb"))
	check("el cuerpo sin animaciones ni humanoide se rechaza", error != "", error)
	_write_gltf(OUT.path_join("no_humanoide.gltf"), ["raiz", "punta"], [-1, 0], [Transform3D(), Transform3D(Basis(), Vector3.UP)], "raiz")
	error = animations.add_clips(ProjectSettings.globalize_path(OUT.path_join("no_humanoide.gltf")))
	check("un esqueleto no humanoide: mensaje claro", error.begins_with("No es un esqueleto humanoide"), error)
	_write_humanoid(animations, OUT.path_join("pose_a.gltf"), 90.0)
	check("los errores no cambian la lista", animations.clips.size() == count and animations.clip_ids() == before)
	error = animations.add_clips(ProjectSettings.globalize_path(OUT.path_join("pose_a.gltf")))
	# M31b: un reposo que no es pose T ya no se rechaza: carga y avisa
	check("un reposo que no es pose T carga con aviso", error == "" and animations.added == 1
		and animations.warning.begins_with("El reposo no es una pose T") and animations.clips.size() == count + 1, error + " / " + animations.warning)
	error = animations.add_clips(ProjectSettings.globalize_path(OUT.path_join("humanoide.gltf")))
	check("un reposo correcto no deja aviso", error == "" and animations.warning == "", animations.warning)


func _check_button(set_path: String) -> void:
	var main: Control = load(root_dir.path_join("godot/app/main.gd")).new()
	root.add_child(main)
	await process_frame
	var bar = main.body_actions
	check("el botón «Más clips…» existe y está activo", bar.clips_button != null and not bar.clips_button.disabled)
	var rows: int = bar.animation_list.item_count
	check("los %d clips de Extra salen de serie (Sin animación + 5 + %d + 3 poses + rango)" % [EXTRA_CLIPS, EXTRA_CLIPS],
		rows == 1 + 5 + EXTRA_CLIPS + 3 + 1, "filas %d" % rows)  # aprobado por el usuario 2026-12-09 (M31b, medida real 22)
	_write_humanoid(main.body_view.animations, OUT.path_join("boton.gltf"))
	var error: String = bar.load_clips(ProjectSettings.globalize_path(OUT.path_join("boton.gltf")))
	check("el botón añade el clip propio a la lista", error == "" and bar.animation_list.item_count == rows + 1,
		"%d → %d" % [rows, bar.animation_list.item_count])
	_write_humanoid(main.body_view.animations, OUT.path_join("boton_a.gltf"), 90.0)
	error = bar.load_clips(ProjectSettings.globalize_path(OUT.path_join("boton_a.gltf")))
	check("un reposo torcido por el botón carga y avisa", error == "" and bar.message.dialog_text.contains("puede verse torcido"),
		error + " " + bar.message.dialog_text)
	check("el rango de movimiento sigue al final", bar.animation_list.get_item_text(bar.animation_list.item_count - 1) == "Rango de movimiento")
	bar.set_animation(7)
	check("un clip nuevo de la lista se reproduce", main.body_view.clip == main.body_view.animations.clips[6]["id"] and main.body_view.clip != "")
	rows = bar.animation_list.item_count
	error = bar.load_clips("/no/existe.glb")
	check("un archivo malo avisa y no cambia la lista", error != "" and bar.animation_list.item_count == rows
		and bar.message.title == "No se pudieron cargar los clips")
	main.free()
