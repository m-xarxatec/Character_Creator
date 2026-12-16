extends SceneTree
# D14b (ficha ruta/pasos/D14_huesos_largos_gruesos.md §9): en el editor, el punto más bajo del cuerpo en y = 0, como en el
# .glb (foot_ground.gd, al final de CharacterUpdater.update). El .glb idéntico lo mira probar_huesos_largos_gruesos.gd.
# Uso: (ulimit -v 4000000; timeout 300 godot --headless --path pruebas/godot -s probar_pies_en_el_suelo.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')
# Que detecta el fallo: quitar FootGround.apply de CharacterUpdater.update -> fallan leg_length, Altura y las barras nuevas.

const FLOOR_MM := 5.0  # PROVISIONAL: el punto más bajo de la malla horneada entera, a menos de esto del suelo
const LOWEST_MM := 0.1  # FootGround.lowest (solo los pies) frente al más bajo de toda la malla
const CASES := {
	"leg_length 0": {"leg_length": 0.0}, "leg_length 1": {"leg_length": 1.0},
	"Altura 0": {"height": 0.0}, "Altura 1": {"height": 1.0},
	"piernas largas": {"leg_bone_length_l": 1.0, "leg_bone_length_r": 1.0},
	"piernas cortas": {"leg_bone_length_l": 0.0, "leg_bone_length_r": 0.0},
	"una pierna larga": {"leg_bone_length_l": 1.0, "leg_bone_length_r": 0.0},
	"piernas gruesas": {"leg_bone_girth_l": 1.0, "leg_bone_girth_r": 1.0},
	"todo junto": {"height": 0.0, "leg_length": 1.0, "leg_bone_length_l": 1.0, "leg_bone_length_r": 1.0,
		"foot_size_l": 1.0, "arm_bone_length_l": 1.0}}

var failures := 0
var species
var updater
var baker: GDScript
var ground: GDScript


func _initialize() -> void:
	var root_dir := ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	var addon := root_dir.path_join("godot/addons/creador")
	baker = load(addon.path_join("mesh_baker.gd"))
	ground = load(addon.path_join("foot_ground.gd"))
	species = load(addon.path_join("species_data.gd")).new()
	if species.load_folder(root_dir.path_join("godot/datos/humana")):
		print("ERROR: ", species.error)
		quit(1)
		return
	root.add_child(species.scene)
	await process_frame
	await process_frame
	updater = load(addon.path_join("character_updater.gd")).new(species)
	var root_bone: int = species.skeleton.find_bone("Root")
	for t_pose: bool in [false, true]:
		updater.update({}, t_pose)
		check("neutro, pose %s: no se mueve (Root en su reposo, como antes)" % ("T" if t_pose else "A"),
			species.skeleton.get_bone_pose_position(root_bone) == species.skeleton.get_bone_rest(root_bone).origin)
	for label: String in CASES:
		for t_pose: bool in [false, true]:
			updater.update(CASES[label], t_pose)
			var low := _lowest()
			var name := "%s, pose %s: " % [label, "T" if t_pose else "A"]
			check(name + "los pies en el suelo (± %.0f mm)" % FLOOR_MM, absf(low) * 1000.0 < FLOOR_MM, "%.3f mm" % (low * 1000.0))
			var fast: float = ground.lowest(species.mesh, species.skeleton)
			check(name + "los pies dan el punto más bajo de todo el cuerpo (± %.1f mm)" % LOWEST_MM,
				absf(fast - low) * 1000.0 < LOWEST_MM, "%.4f mm" % ((fast - low) * 1000.0))
	_check_speed()
	await _check_clip(root_dir, root_bone)
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _lowest() -> float:
	var low := INF
	for p: Vector3 in baker.bake(species.mesh, species.skeleton)["vertices"]:
		low = minf(low, p.y)
	return low


func _check_speed() -> void:
	updater.update({"leg_length": 1.0}, false)
	var start := Time.get_ticks_usec()
	for i in 10:
		ground.lowest(species.mesh, species.skeleton)
	print("  MEDIDA FootGround.lowest: %.2f ms" % ((Time.get_ticks_usec() - start) / 10000.0))


## Al animar (PoseRetarget no toca Root) el personaje sigue subido lo mismo que en su pose base.
func _check_clip(root_dir: String, root_bone: int) -> void:
	var addon := root_dir.path_join("godot/addons/creador")
	var animations = load(addon.path_join("animation_set.gd")).new()
	if animations.load_file(root_dir.path_join("godot/datos/animaciones/humanoide.json")):
		check("biblioteca de animaciones", false, animations.error)
		return
	root.add_child(animations.scene)
	updater.update({"leg_length": 1.0}, true)
	var lifted: Vector3 = species.skeleton.get_bone_pose_position(root_bone)
	var retarget = load(addon.path_join("pose_retarget.gd")).new(animations.skeleton, species.skeleton, animations.bones,
		animations.hips)
	retarget.capture()
	animations.play("caminar")
	for step in 5:
		animations.seek(animations.length() * step / 5.0)
		retarget.apply()
	var rise: float = lifted.y - species.skeleton.get_bone_rest(root_bone).origin.y
	check("al animar, Root sigue subido lo mismo (leg_length 1)", rise > 0.1
		and species.skeleton.get_bone_pose_position(root_bone) == lifted, "%.4f m" % rise)
	animations.scene.queue_free()
	updater.update({}, false)
