extends SceneTree
# F123 (ficha ruta/pasos/F123_cadera_exportada.md): el clip de la .tscn exportada (ExportScene) lleva la posición de la
# cadera, así que en el juego los pies quedan en el suelo como en el editor (D9). Sin ventana.
# - El clip tiene una pista de posición de Hips.
# - Con el clip horneado puesto en el esqueleto exportado, el pie más bajo queda a su altura de reposo (± FLOOR_MM) en
#   cada fotograma (Reposo apoya los pies todo el rato).
# - SETUP con motion_scale 2 (como con BoneMap) deja la cadera igual que con 1, también con dos copias de la escena.
# Uso: (ulimit -v 4000000; timeout 300 godot --headless --path pruebas/godot -s probar_cadera_exportada.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')
# Que detecta el fallo: en ExportScene._bake, sin la pista de Hips -> fallan la pista y los pies (unos 35 mm); en SETUP,
# sin _undo_motion_scale -> falla «motion_scale 2».

const FLOOR_MM := 3.0  # PROVISIONAL: pie más bajo frente a su reposo, con el clip horneado
const FEET := ["LeftFoot", "RightFoot", "LeftToes", "RightToes"]

var failures := 0
var addon: String


func _initialize() -> void:
	var root_dir := ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	addon = root_dir.path_join("godot/addons/creador")
	var species = load(addon.path_join("species_data.gd")).new()
	if species.load_folder(root_dir.path_join("godot/datos/humana")):
		print("ERROR: ", species.error)
		quit(1)
		return
	root.add_child(species.scene)
	var animations = load(addon.path_join("animation_set.gd")).new()
	if animations.load_file(root_dir.path_join("godot/datos/animaciones/humanoide.json")):
		print("ERROR: ", animations.error)
		quit(1)
		return
	root.add_child(animations.scene)
	await process_frame
	load(addon.path_join("character_updater.gd")).new(species).update({"leg_length": 1.0}, true)
	var exporter: GDScript = load(addon.path_join("glb_exporter.gd"))
	var export_scene: GDScript = load(addon.path_join("export_scene.gd"))
	var job: Dictionary = exporter.prepare(species.mesh, species.skeleton, species.manifest["bones"]["sockets"], true, [])
	exporter.compute(job)
	var character: Node3D = exporter.finish(job)
	var scene: Dictionary = export_scene.read(character, animations, {})
	var animation: Animation = scene["animation"]
	var skeleton: Skeleton3D = character.find_children("*", "Skeleton3D", true, false)[0]
	var hips_track := animation.find_track(NodePath(".:Hips"), Animation.TYPE_POSITION_3D) if animation else -1
	check("el clip lleva la posición de Hips", hips_track >= 0)
	if animation:
		_check_feet(skeleton, animation)
	if hips_track >= 0:
		await _check_motion_scale(export_scene, scene, skeleton, animation, hips_track)
	character.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


## El clip puesto a mano en el esqueleto exportado (giros y cadera), fotograma a fotograma.
func _check_feet(skeleton: Skeleton3D, animation: Animation) -> void:
	skeleton.reset_bone_poses()
	var floor := _lowest(skeleton)
	var worst := 0.0
	var steps := 30
	for i in steps + 1:
		_pose_at(skeleton, animation, animation.length * i / steps)
		worst = maxf(worst, absf(_lowest(skeleton) - floor))
	skeleton.reset_bone_poses()
	check("con el clip, el pie más bajo en su suelo (± %.0f mm)" % FLOOR_MM, worst * 1000.0 < FLOOR_MM, "%.1f mm" % (worst * 1000.0))


## SETUP en una escena hecha aquí (esqueleto + reproductor), con motion_scale 1 y 2: la misma cadera.
func _check_motion_scale(export_scene: GDScript, scene: Dictionary, skeleton: Skeleton3D, animation: Animation,
		hips_track: int) -> void:
	var wanted: Vector3 = animation.track_get_key_value(hips_track, 0)
	var got := []
	for scale: float in [1.0, 2.0, 2.0]:  # la segunda de 2: otra copia de la escena con la misma animación
		var holder := Node3D.new()
		var copy := skeleton.duplicate() as Skeleton3D
		for child in copy.get_children():
			copy.remove_child(child)
			child.free()
		copy.motion_scale = scale
		holder.add_child(copy)
		var player: AnimationPlayer = export_scene._player(scene)
		holder.add_child(player)
		root.add_child(holder)
		player.play(animation.resource_name)
		player.pause()
		player.seek(0.0, true)  # pone la pose ya, sin avanzar
		got.append(copy.get_bone_pose_position(copy.find_bone("Hips")))
		holder.queue_free()
		await process_frame
	var labels := ["motion_scale 1", "motion_scale 2", "motion_scale 2, otra copia"]
	for i in got.size():
		check(labels[i] + ": la cadera del clip", (got[i] as Vector3).distance_to(wanted) < 0.0005,
			"%s frente a %s" % [got[i], wanted])


func _pose_at(skeleton: Skeleton3D, animation: Animation, time: float) -> void:
	for track in animation.get_track_count():
		var bone := skeleton.find_bone(String(animation.track_get_path(track).get_subname(0)))
		if bone < 0:
			continue
		if animation.track_get_type(track) == Animation.TYPE_ROTATION_3D:
			skeleton.set_bone_pose_rotation(bone, animation.rotation_track_interpolate(track, time))
		elif animation.track_get_type(track) == Animation.TYPE_POSITION_3D:
			skeleton.set_bone_pose_position(bone, animation.position_track_interpolate(track, time))


func _lowest(skeleton: Skeleton3D) -> float:
	var low := INF
	for name: String in FEET:
		var bone := skeleton.find_bone(name)
		if bone >= 0:
			low = minf(low, _global(skeleton, bone).origin.y)
	return low


## El esqueleto exportado no está en el árbol: get_bone_global_pose no se actualiza (se encadenan las poses locales).
func _global(skeleton: Skeleton3D, bone: int) -> Transform3D:
	var pose := skeleton.get_bone_pose(bone)
	var parent := skeleton.get_bone_parent(bone)
	while parent >= 0:
		pose = skeleton.get_bone_pose(parent) * pose
		parent = skeleton.get_bone_parent(parent)
	return pose
