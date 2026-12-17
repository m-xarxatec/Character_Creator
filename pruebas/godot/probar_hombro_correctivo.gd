extends SceneTree
# D11a (ficha ruta/pasos/D11_hombro_brazo_arriba.md): formas correctivas del hombro (shoulder_correctives.gd). Sin ventana.
# Hundimiento = cuánto queda la piel (skinning lineal de Godot, con las formas puestas por el controlador) por dentro de
# la del skinning de cuaternión dual (DQS, conserva el volumen), a lo largo de la normal, en la zona de mezcla del hombro
# derecho. Posturas: el brazo derecho girado desde la T hacia arriba, abajo y adelante, 40° y 80°; cuerpos neutro y extremo.
# Uso: (ulimit -v 4000000; timeout 300 godot --headless --path pruebas/godot -s probar_hombro_correctivo.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')
# Vista principal (style_view.gd): la copia del maniquí, en su reposo (pose A), con el brazo en las mismas posturas finales.
# Que detecta el fallo: --sin-controlador (no se llama a apply ni a pose_correctives) -> el hundimiento vuelve y falla.

const MAX_SINK_MM := 6.0  # aprobado (2026-12-17): con las formas 0,9–3,2 mm en la T; vista principal (pose A) hasta 5,7 mm (brazo arriba) y 4,6 (adelante); sin ellas, 3,3–54,5 mm
const SHAPES := 6
const TURNS := {"arriba": Vector3(0, 0, -1), "abajo": Vector3(0, 0, 1), "adelante": Vector3(0, 1, 0)}  # eje (brazo derecho en −X)

var failures := 0
var corrective: GDScript
var mesh_baker: GDScript
var setup := GDScript.new()  # el script que viaja en heroe.tscn (ExportScene.SETUP)
var worst_copy := 0.0


func _initialize() -> void:
	var root_dir := ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	var addon := root_dir.path_join("godot/addons/creador")
	corrective = load(addon.path_join("shoulder_correctives.gd"))
	mesh_baker = load(addon.path_join("mesh_baker.gd"))
	var exporter: GDScript = load(addon.path_join("glb_exporter.gd"))
	setup.source_code = load(addon.path_join("export_scene.gd")).SETUP
	setup.reload()
	var species = load(addon.path_join("species_data.gd")).new()
	if species.load_folder(root_dir.path_join("godot/datos/humana")):
		print("ERROR: ", species.error)
		quit(1)
		return
	root.add_child(species.scene)
	var updater = load(addon.path_join("character_updater.gd")).new(species)
	var driver := not "--sin-controlador" in OS.get_cmdline_user_args()
	for body: String in ["neutro", "extremo"]:
		updater.update(_values(species, body), false)
		var character: Node3D = exporter.build(species.mesh, species.skeleton, species.manifest["bones"]["sockets"], true)
		root.add_child(character)
		await process_frame  # en _initialize, el árbol entra en el primer fotograma
		var skeleton: Skeleton3D = character.find_children("*", "Skeleton3D", true, false)[0]
		var mesh: MeshInstance3D = skeleton.get_child(0)
		var names: Array = []
		for shape in mesh.mesh.get_blend_shape_count():
			if corrective.is_corrective(mesh.mesh.get_blend_shape_name(shape)):
				names.append(String(mesh.mesh.get_blend_shape_name(shape)))
		check("%s: el cuerpo lleva las %d formas correctivas" % [body, SHAPES], names.size() == SHAPES, str(names))
		corrective.apply(skeleton)
		var at_rest: Dictionary = corrective.weights_of(skeleton)
		check("%s: en la T, todas a 0" % body, at_rest.values().all(func(w: float) -> bool: return w == 0.0), str(at_rest))
		var zone := _zone(mesh, skeleton)
		for pose: String in TURNS:
			for degrees in [40.0, 80.0]:
				_turn_arm(skeleton, TURNS[pose], degrees)
				_compare_copy(skeleton)
				var before := _sink(mesh, skeleton, zone)
				if driver:
					corrective.apply(skeleton)
				var after := _sink(mesh, skeleton, zone)
				print("  MEDIDA %s, brazo %s %d°: hundimiento %.1f → %.1f mm" % [body, pose, degrees, before * 1000.0, after * 1000.0])
				check("%s, brazo %s %d°: hundimiento < %.0f mm" % [body, pose, degrees, MAX_SINK_MM], after * 1000.0 < MAX_SINK_MM,
					"%.1f mm" % (after * 1000.0))
				_zero(mesh)
		if body == "neutro":
			_check_player(character, skeleton, mesh)
		character.free()
	check("la copia de heroe.tscn da los mismos pesos (diferencia máx. %.6f)" % worst_copy, worst_copy < 1e-5)
	species.scene.free()
	await _check_main_view(root_dir, driver)
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _values(species, body: String) -> Dictionary:
	var values := {}
	if body == "extremo":
		for row: Dictionary in species.sliders:
			if row["tipo"] != "Por crear":
				for side: String in (["_l", "_r"] if row["lados"] == "2" else [""]):
					values[row["id"] + side] = 1.0
	return values


## Brazo derecho girado desde la T (todos los huesos en reposo) alrededor de su articulación.
func _turn_arm(skeleton: Skeleton3D, axis: Vector3, degrees: float) -> void:
	skeleton.reset_bone_poses()
	var arm := skeleton.find_bone("RightUpperArm")
	var parent := skeleton.get_bone_global_rest(skeleton.get_bone_parent(arm))
	var turned := Basis(axis, deg_to_rad(degrees)) * skeleton.get_bone_global_rest(arm).basis
	skeleton.set_bone_pose_rotation(arm, (parent.basis.inverse() * turned).get_rotation_quaternion())


## Brazo derecho apuntando a direction (en el mundo), con el giro más corto desde su reposo.
func _aim_arm(skeleton: Skeleton3D, direction: Vector3) -> void:
	skeleton.reset_bone_poses()
	var arm := skeleton.find_bone("RightUpperArm")
	var rest := skeleton.get_bone_global_rest(arm)
	var from := (skeleton.get_bone_global_rest(skeleton.find_bone("RightLowerArm")).origin - rest.origin).normalized()
	var turn := Basis(Quaternion(from, direction.normalized()))
	var parent := skeleton.get_bone_global_rest(skeleton.get_bone_parent(arm))
	skeleton.set_bone_pose_rotation(arm, (parent.basis.inverse() * turn * rest.basis).get_rotation_quaternion())


## El script de heroe.tscn, colgado del personaje: en su _process pone las formas del hombro.
func _check_player(character: Node3D, skeleton: Skeleton3D, mesh: MeshInstance3D) -> void:
	var player := AnimationPlayer.new()
	player.set_script(setup)
	player.set("body", String(mesh.name))
	character.add_child(player)
	_turn_arm(skeleton, TURNS["abajo"], 60.0)
	player._process(0.0)
	var shape := mesh.find_blend_shape_by_name("corr_shoulder_down_r")
	var want: float = corrective.weights_of(skeleton)["corr_shoulder_down_r"]
	check("en el juego, el script pone corr_shoulder_down_r con el brazo abajo (%.3f)" % mesh.get_blend_shape_value(shape),
		want > 0.1 and is_equal_approx(mesh.get_blend_shape_value(shape), want))


## La vista principal: la copia del estilo lleva las formas, calculadas para su reposo en pose A, y pose_correctives
## las pone según el brazo.
func _check_main_view(root_dir: String, driver: bool) -> void:
	var view: SubViewportContainer = load(root_dir.path_join("godot/app/body_view.gd")).new()
	root.add_child(view)
	await process_frame
	check("vista principal: carga sin error", view.error == "", view.error)
	if view.error == "":
		var style: MeshInstance3D = view.style
		var skeleton: Skeleton3D = view.species.skeleton
		var names: Array = []
		for shape in style.mesh.get_blend_shape_count():
			names.append(String(style.mesh.get_blend_shape_name(shape)))
		check("vista principal: la copia lleva las %d formas correctivas y las «_far» de arriba" % SHAPES,
			names.size() == SHAPES + 2 and "corr_shoulder_up_r_far" in names and "corr_shoulder_up_l_far" in names
			and names.all(func(n: String) -> bool: return corrective.is_corrective(n)), str(names))
		var zone := _zone(style, skeleton)
		for pose: String in TURNS:
			for degrees in [40.0, 80.0]:
				_aim_arm(skeleton, Basis(TURNS[pose], deg_to_rad(degrees)) * Vector3.LEFT)
				_zero(style)
				var before := _sink(style, skeleton, zone)
				if driver:
					style.pose_correctives()
				var after := _sink(style, skeleton, zone)
				print("  MEDIDA vista principal, brazo %s %d° (como desde la T): hundimiento %.1f → %.1f mm" % [pose, degrees,
					before * 1000.0, after * 1000.0])
				check("vista principal, brazo %s %d°: hundimiento < %.0f mm" % [pose, degrees, MAX_SINK_MM],
					after * 1000.0 < MAX_SINK_MM, "%.1f mm" % (after * 1000.0))
	view.free()


func _compare_copy(skeleton: Skeleton3D) -> void:
	var core: Dictionary = corrective.weights_of(skeleton)
	var copy: Dictionary = setup.shoulder_weights(skeleton)
	for name: String in core:
		worst_copy = maxf(worst_copy, absf(core[name] - copy.get(name, -1.0)))


func _zero(mesh: MeshInstance3D) -> void:
	for shape in mesh.mesh.get_blend_shape_count():
		mesh.set_blend_shape_value(shape, 0.0)


## Vértices de la mezcla del hombro derecho: peso de RightShoulder + RightUpperArm entre 0,3 y 0,97, sin antebrazo.
func _zone(mesh: MeshInstance3D, skeleton: Skeleton3D) -> PackedInt32Array:
	var arrays := mesh.mesh.surface_get_arrays(0)
	var binds: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var wanted := [skeleton.find_bone("RightShoulder"), skeleton.find_bone("RightUpperArm")]
	var lower := skeleton.find_bone("RightLowerArm")
	var zone := PackedInt32Array()
	for v in binds.size() / 4:
		var w := 0.0
		var elbow := false
		for i in range(4 * v, 4 * v + 4):
			var bone := mesh.skin.get_bind_bone(binds[i])
			if bone in wanted:
				w += weights[i]
			elif bone == lower and weights[i] > 0.0:
				elbow = true
		if w > 0.3 and w < 0.97 and not elbow:
			zone.append(v)
	return zone


## Mayor hundimiento (m) de la zona: (DQS de la malla sin formas − la malla horneada con sus formas) · normal.
func _sink(mesh: MeshInstance3D, skeleton: Skeleton3D, zone: PackedInt32Array) -> float:
	var arrays := mesh.mesh.surface_get_arrays(0)
	var rest: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var binds: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var baked: Dictionary = mesh_baker.bake(mesh, skeleton)
	var matrices: Array[Transform3D] = mesh_baker.skin_matrices(skeleton, mesh.skin)
	var worst := 0.0
	for v in zone:
		var real := Quaternion(0, 0, 0, 0)
		var dual := Quaternion(0, 0, 0, 0)
		for i in range(4 * v, 4 * v + 4):
			var w := weights[i]
			if w <= 0.0:
				continue
			var m := matrices[binds[i]]
			var r := m.basis.get_rotation_quaternion()
			var d := Quaternion(m.origin.x, m.origin.y, m.origin.z, 0.0) * r * 0.5
			if real.length_squared() > 0.0 and real.dot(r) < 0.0:
				w = -w
			real += r * w
			dual += d * w
		var size := real.length()
		real /= size
		dual /= size
		var move := dual * real.inverse() * 2.0
		var dqs := Basis(real) * rest[v] + Vector3(move.x, move.y, move.z)
		var normal: Vector3 = baked["normals"][v]
		worst = maxf(worst, (dqs - baked["vertices"][v]).dot(normal.normalized()))
	return worst
