extends SceneTree
# D9 (ficha ruta/pasos/D9_pies_al_suelo.md): al animar con PoseRetarget, cuando la fuente apoya un pie, el pie más bajo
# del personaje queda a la altura de su pose T (en el suelo), con cualquier cuerpo y con las rodillas dobladas.
# Uso: (ulimit -v 4000000; timeout 300 godot --headless --path pruebas/godot -s probar_pies_animados.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')
# Que detecta el fallo: en PoseRetarget.apply, quitar la llamada a _plant_feet -> fallan los cuerpos con otras piernas.

const SAMPLES := 48  # instantes por clip
const PLANTED := 0.02  # m de la fuente: por debajo, el pie está apoyado (como PoseRetarget.PLANTED)
const FLOAT_MM := 3.0  # PROVISIONAL: pie apoyado de la fuente → pie del personaje a menos de esto de su suelo
const CLIPS := ["caminar", "correr", "atacar", "sentarse"]
const BODIES := {
	"neutro": {}, "piernas largas": {"leg_length": 1.0}, "piernas cortas": {"leg_length": 0.0},
	"bajo": {"height": 0.0}, "alto": {"height": 1.0},
	"huesos largos": {"leg_bone_length_l": 1.0, "leg_bone_length_r": 1.0},
	"una pierna larga": {"leg_bone_length_l": 1.0, "leg_bone_length_r": 0.0}}

var failures := 0


func _initialize() -> void:
	var root_dir := ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	var addon := root_dir.path_join("godot/addons/creador")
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
	await process_frame
	var updater = load(addon.path_join("character_updater.gd")).new(species)
	var retarget = load(addon.path_join("pose_retarget.gd")).new(animations.skeleton, species.skeleton, animations.bones,
		animations.hips)
	var feet: Array = animations.feet
	var source_feet: Array = feet.map(func(name: String) -> String: return animations.bones.get(name, name))
	var source_rest := _lowest(animations.skeleton, source_feet, true)
	for body: String in BODIES:
		updater.update(BODIES[body], true)
		var ground := _lowest(species.skeleton, feet)
		retarget.capture()
		for clip: String in CLIPS:
			animations.play(clip)
			var worst := 0.0
			var planted := 0
			for i in SAMPLES:
				animations.seek(animations.length() * i / SAMPLES)
				retarget.apply()
				var lift: float = _lowest(animations.skeleton, source_feet) - source_rest
				if lift < PLANTED:
					planted += 1
					var off: float = (_lowest(species.skeleton, feet) - ground) - lift * retarget.hips_ratio
					worst = maxf(worst, absf(off))
			check("%s, %s: pie apoyado en el suelo (± %.0f mm, %d instantes)" % [body, clip, FLOAT_MM, planted],
				planted > 0 and worst * 1000.0 < FLOAT_MM, "%.1f mm" % (worst * 1000.0))
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _lowest(skeleton: Skeleton3D, feet: Array, rest := false) -> float:
	var low := INF
	for name: String in feet:
		var bone := skeleton.find_bone(name)
		if bone >= 0:
			low = minf(low, (skeleton.get_bone_global_rest(bone) if rest else skeleton.get_bone_global_pose(bone)).origin.y)
	return low
