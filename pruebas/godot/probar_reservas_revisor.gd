extends SceneTree
# F34: reservas viejas del revisor (cierre de la Fase 3). Es una COMPROBACIÓN: mide, no arregla. Sin ventana.
# Uso: (ulimit -v 4000000; timeout 300 godot --headless --path pruebas/godot -s probar_reservas_revisor.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')
# Opcional: `-- --salida=<carpeta>` (sin él, user://reservas) para el .glb exportado; `-- --control` hace la prueba del control negativo.
# 1) Normales: del .glb exportado y leído de nuevo, caras con los 3 vértices de la cabeza (peso de Head > 0,5) cuya normal
#    geométrica (orden de vértices; el signo se calibra con el resto del cuerpo) mira al revés que la media de sus normales
#    de vértice (la de elipsoide del estilo). Se separan las de la bolsa de la boca (verde del color por vértice < 0,2).
# 2) TANGENT: ¿algún primitivo del .glb lleva el atributo? y tamaño del archivo.
# 3) Dedos en el muslo al sentarse (mitad del clip), con límites (F22) encendidos y apagados: penetración máxima (mm) de los
#    vértices de mano y dedos en la superficie del muslo (distancia con signo al vértice más cercano del muslo, normal exterior
#    calculada de la malla en pose; es una aproximación a nivel de vértice) y el «cruce» de cápsulas del 5.10 (MeshChecks).
# Límites PROVISIONALES: la medida actual (F34) con un margen pequeño; solo detectan que EMPEORA. No son una norma.
# Control negativo (`-- --control`): se invierte a propósito el orden de los vértices de la cabeza y se exige que el contador
# suba mucho, y se exige que la penetración medida sea > 0 (con los límites en 0, los chequeos de abajo fallarían).

const REVERSED_MAX := 880  # PROVISIONAL: caras de la cabeza al revés fuera de la bolsa de la boca (medido en F34)
const REVERSED_MOUTH_MAX := 782  # PROVISIONAL: caras al revés dentro de la bolsa de la boca (medido en F34)
const TANGENT_MAX_BYTES := 232272  # PROVISIONAL: bytes de TANGENT en el .glb neutro (medido en F34: 15,1 %); hoy SÍ lleva; solo detecta que crezca
const GLB_MAX_BYTES := 1730896  # PROVISIONAL (F95: medido 1730896 B / 72,0 mm; aprobado por el usuario 2026-12-10)
const PEN_LIMITS_ON_MM := 72.0  # PROVISIONAL (F95: medido 1730896 B / 72,0 mm; aprobado por el usuario 2026-12-10)
const PEN_LIMITS_OFF_MM := 102.7  # PROVISIONAL: penetración máxima mano–muslo sin límites (medido en F34)
const HAND_BONES := ["Hand", "Thumb", "Index", "Middle", "Ring", "Little"]

var failures := 0
var control := "--control" in OS.get_cmdline_user_args()
var root_dir: String
var addon: String
var species
var updater
var animations
var exporter: GDScript
var checks: GDScript
var limits_script: GDScript
var limits_table: Dictionary


func _initialize() -> void:
	root_dir = ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	addon = root_dir.path_join("godot/addons/creador")
	exporter = load(addon.path_join("glb_exporter.gd"))
	checks = load(addon.path_join("mesh_checks.gd"))
	limits_script = load(addon.path_join("joint_limits.gd"))
	limits_table = limits_script.load_file(root_dir.path_join("godot/datos/animaciones/limites.json"))
	species = load(addon.path_join("species_data.gd")).new()
	if species.load_folder(root_dir.path_join("godot/datos/humana")):
		print("ERROR: ", species.error)
		quit(1)
		return
	root.add_child(species.scene)
	updater = load(addon.path_join("character_updater.gd")).new(species)
	animations = load(addon.path_join("animation_set.gd")).new()
	var error: String = animations.load_file(root_dir.path_join("godot/datos/animaciones/humanoide.json"))
	if error:
		print("ERROR: ", error)
		quit(1)
		return
	root.add_child(animations.scene)
	await process_frame
	updater.update({}, false)
	var folder := _arg("--salida=", "user://reservas")
	DirAccess.make_dir_recursive_absolute(folder)
	var path := ProjectSettings.globalize_path(folder).path_join("neutro.glb")
	_export(path)
	_check_tangent(path)
	_check_normals(path)
	await _check_sitting()
	animations.scene.free()
	species.scene.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func _arg(prefix: String, fallback: String) -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with(prefix):
			return arg.trim_prefix(prefix)
	return fallback


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _export(path: String) -> void:
	var character: Node3D = exporter.build(species.mesh, species.skeleton, species.manifest["bones"]["sockets"], true)
	var material: GDScript = load(addon.path_join("body_material.gd"))
	var error: int = exporter.write(character, material.standalone(species.mesh), path)
	check("el neutro se exporta", error == OK, str(error))


# ---------- 2) TANGENT ----------

func _glb_json(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	file.seek(12)
	var length := file.get_32()
	file.get_32()
	return JSON.parse_string(file.get_buffer(length).get_string_from_utf8())


func _check_tangent(path: String) -> void:
	var json := _glb_json(path)
	var count := 0
	var primitives := 0
	var tangent_bytes := 0
	for mesh: Dictionary in json["meshes"]:
		for primitive: Dictionary in mesh["primitives"]:
			primitives += 1
			if (primitive["attributes"] as Dictionary).has("TANGENT"):
				count += 1
				var accessor: Dictionary = json["accessors"][int(primitive["attributes"]["TANGENT"])]
				tangent_bytes += int(accessor["count"]) * 16  # vec4 de 4 bytes por componente
	var bytes := FileAccess.get_file_as_bytes(path).size()
	print("  MEDIDA TANGENT: %d de %d primitivos; .glb %d bytes; TANGENT ocupa %d bytes (%.1f %%)" % [count, primitives, bytes, tangent_bytes, 100.0 * tangent_bytes / bytes])
	check("bytes de TANGENT <= límite", tangent_bytes <= TANGENT_MAX_BYTES, "%d bytes" % tangent_bytes)
	check("tamaño del .glb dentro del límite", bytes <= GLB_MAX_BYTES, "%d bytes" % bytes)


# ---------- 1) normales de la cabeza ----------

func _check_normals(path: String) -> void:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var error := document.append_from_file(path, state)
	var scene: Node = document.generate_scene(state) if error == OK else null
	check("el .glb se vuelve a leer", scene != null)
	if scene == null:
		return
	root.add_child(scene)
	var mesh: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
	var skeleton: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
	var arrays := mesh.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var head: PackedFloat32Array = load(addon.path_join("style_normals.gd")).head_weights(arrays, mesh.skin, skeleton)
	var is_head := func(v: int) -> bool: return head[v] > 0.5
	if control:  # control negativo: se invierte el orden de los vértices de las caras de la cabeza
		for t in indices.size() / 3:
			if is_head.call(indices[3 * t]) and is_head.call(indices[3 * t + 1]) and is_head.call(indices[3 * t + 2]):
				var swap := indices[3 * t + 1]
				indices[3 * t + 1] = indices[3 * t + 2]
				indices[3 * t + 2] = swap
	var wind := _winding_sign(vertices, normals, indices, head)
	var center := Vector3.ZERO
	var n := 0
	for v in vertices.size():
		if is_head.call(v):
			center += vertices[v]
			n += 1
	center /= maxf(n, 1)
	var total := 0
	var reversed := 0
	var reversed_mouth := 0
	var reversed_center := 0
	var bands := {}
	var stats := {}
	var eye_l: Vector3 = skeleton.get_bone_global_pose(skeleton.find_bone("LeftEye")).origin
	var eye_r: Vector3 = skeleton.get_bone_global_pose(skeleton.find_bone("RightEye")).origin
	var mouth_center := Vector3.ZERO
	var mouth_count := 0
	for v in vertices.size():
		if is_head.call(v) and colors[v].g < 0.2:
			mouth_center += vertices[v]
			mouth_count += 1
	mouth_center /= maxf(mouth_count, 1)
	for t in indices.size() / 3:
		var a := indices[3 * t]
		var b := indices[3 * t + 1]
		var c := indices[3 * t + 2]
		if not (is_head.call(a) and is_head.call(b) and is_head.call(c)):
			continue
		total += 1
		var geo := wind * (vertices[c] - vertices[a]).cross(vertices[b] - vertices[a])
		var mean := normals[a] + normals[b] + normals[c]
		var mouth := minf(minf(colors[a].g, colors[b].g), colors[c].g) < 0.2
		if geo.dot((vertices[a] + vertices[b] + vertices[c]) / 3.0 - center) < 0.0 and not mouth:
			reversed_center += 1
		if geo.dot(mean) < 0.0:
			if mouth:
				reversed_mouth += 1
			else:
				reversed += 1
				var spot := (vertices[a] + vertices[b] + vertices[c]) / 3.0
				var zone := "otra"
				if spot.distance_to(eye_l) < 0.035 or spot.distance_to(eye_r) < 0.035:
					zone = "ojos (< 3,5 cm)"
				elif spot.distance_to(mouth_center) < 0.045:
					zone = "labios (< 4,5 cm de la bolsa de la boca)"
				stats[zone] = stats.get(zone, 0) + 1
				var key := "y%.2f z%s" % [snappedf(vertices[a].y, 0.02), "+" if vertices[a].z > center.z else "-"]
				bands[key] = bands.get(key, 0) + 1
	print("  MEDIDA normales: %d caras de cabeza (3 vértices de Head > 0,5); al revés vs normal de vértice: %d fuera de la boca, %d en la bolsa de la boca; hacia el centro de la cabeza (fuera de la boca): %d" % [total, reversed, reversed_mouth, reversed_center])
	print("  MEDIDA normales: al revés fuera de la boca: ", stats, " ojo_i ", eye_l, " boca ", mouth_center)
	var keys := bands.keys()
	keys.sort_custom(func(x, y) -> bool: return bands[x] > bands[y])
	print("  MEDIDA normales: zonas con más caras al revés (fuera de la boca): ", ", ".join(PackedStringArray(keys.slice(0, 6).map(func(k) -> String: return "%s=%d" % [k, bands[k]]))))
	if control:
		check("control negativo: invertir la cabeza sube el contador", reversed + reversed_mouth > total / 2, str(reversed + reversed_mouth))
	else:
		check("caras de la cabeza al revés fuera de la boca <= límite", reversed <= REVERSED_MAX, str(reversed))
		check("caras al revés en la bolsa de la boca <= límite", reversed_mouth <= REVERSED_MOUTH_MAX, str(reversed_mouth))
	scene.free()


## +1 o −1: con cuál de los dos órdenes la normal geométrica coincide con la de vértice en el resto del cuerpo.
func _winding_sign(vertices: PackedVector3Array, normals: PackedVector3Array, indices: PackedInt32Array, head: PackedFloat32Array) -> float:
	var agree := 0
	var other := 0
	for t in range(0, indices.size() / 3, 7):
		var a := indices[3 * t]
		var b := indices[3 * t + 1]
		var c := indices[3 * t + 2]
		if head[a] > 0.5 or head[b] > 0.5 or head[c] > 0.5:
			continue
		var geo := (vertices[c] - vertices[a]).cross(vertices[b] - vertices[a])
		if geo.dot(normals[a] + normals[b] + normals[c]) > 0.0:
			agree += 1
		else:
			other += 1
	return 1.0 if agree >= other else -1.0


# ---------- 3) dedos en el muslo al sentarse ----------

func _check_sitting() -> void:
	var one := {}
	for row: Dictionary in species.sliders:
		if row["tipo"] != "Por crear":
			for side: String in (["_l", "_r"] if row["lados"] == "2" else [""]):
				one[row["id"] + side] = 1.0
	var worst_on := 0.0
	var worst_off := 0.0
	for body: String in ["neutro", "todo a 1"]:
		updater.update({} if body == "neutro" else one, false)
		for t_pose: bool in [true, false]:
			var character: Node3D = exporter.build(species.mesh, species.skeleton, species.manifest["bones"]["sockets"], t_pose)
			root.add_child(character)
			await process_frame
			var skeleton: Skeleton3D = character.find_children("*", "Skeleton3D", true, false)[0]
			var mesh: MeshInstance3D = character.find_children("*", "MeshInstance3D", true, false)[0]
			for limits_on: bool in [true, false]:
				skeleton.reset_bone_poses()  # capture() guarda la pose actual: tiene que ser la T
				var retarget = load(addon.path_join("pose_retarget.gd")).new(animations.skeleton, skeleton, animations.bones, animations.hips)
				retarget.capture()
				retarget.limits = limits_table if limits_on else {}
				animations.play("sentarse")
				animations.seek(animations.length() * 0.5)
				retarget.apply()
				var pen := _hand_in_thigh(mesh, skeleton)
				var cross := _cross_hand_leg(mesh, skeleton)
				print("  MEDIDA sentarse, %s, %s, límites %s: penetración mano–muslo %.1f mm (%s); cruce de cápsulas mano–pierna %.1f mm" % [
					body, "T" if t_pose else "A", "sí" if limits_on else "no", pen[0], pen[1], cross])
				if limits_on:
					worst_on = maxf(worst_on, pen[0])
				else:
					worst_off = maxf(worst_off, pen[0])
			skeleton.reset_bone_poses()
			character.free()
	print("  MEDIDA sentarse: peor penetración con límites %.1f mm, sin límites %.1f mm" % [worst_on, worst_off])
	if control:
		check("control negativo: la medida ve penetración (con límite 0 saltaría)", worst_on > 0.0 or worst_off > 0.0, "%.1f / %.1f" % [worst_on, worst_off])
	else:
		check("penetración mano–muslo con límites <= límite", worst_on <= PEN_LIMITS_ON_MM + 0.05, "%.1f mm" % worst_on)
		check("penetración mano–muslo sin límites <= límite", worst_off <= PEN_LIMITS_OFF_MM + 0.05, "%.1f mm" % worst_off)


func _is_hand(bone_name: String) -> bool:
	for part: String in HAND_BONES:
		if part in bone_name:
			return true
	return false


## [mm, texto]: la mayor penetración de un vértice de mano o dedos (el hueso de mayor peso) en el muslo del mismo lado o del otro.
func _hand_in_thigh(mesh: MeshInstance3D, skeleton: Skeleton3D) -> Array:
	var posed: PackedVector3Array = load(addon.path_join("mesh_baker.gd")).bake(mesh, skeleton)["vertices"]
	var arrays := mesh.mesh.surface_get_arrays(0)
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var owners: PackedInt32Array = checks._owners(arrays, mesh.skin, skeleton)
	var globals: Array[Transform3D] = load(addon.path_join("mesh_baker.gd")).global_poses(skeleton)
	var normals := _vertex_normals(posed, indices)
	var worst := 0.0
	var text := "sin contacto"
	for side: String in ["Left", "Right"]:
		var thigh := skeleton.find_bone(side + "UpperLeg")
		var a := globals[thigh].origin
		var b := globals[skeleton.find_bone(side + "LowerLeg")].origin
		var points := PackedInt32Array()
		var outward := 0.0
		for v in owners.size():
			if owners[v] == thigh:
				points.append(v)
				var radial := posed[v] - Geometry3D.get_closest_point_to_segment(posed[v], a, b)
				outward += radial.dot(normals[v])
		var flip := 1.0 if outward >= 0.0 else -1.0  # el orden de los vértices decide hacia dónde mira la normal calculada
		for v in owners.size():
			if not _is_hand(skeleton.get_bone_name(owners[v])):
				continue
			var best := -1
			var best_d := INF
			for q in points:
				var d := posed[v].distance_squared_to(posed[q])
				if d < best_d:
					best_d = d
					best = q
			var signed := flip * (posed[v] - posed[best]).dot(normals[best])
			if signed < 0.0 and -signed * 1000.0 > worst:
				worst = -signed * 1000.0
				text = "%s en %s" % [skeleton.get_bone_name(owners[v]), side + "UpperLeg"]
	return [worst, text]


## Cruce de cápsulas del 5.10 (el que midió el revisor): el mayor entre un hueso de mano o dedos y uno de pierna.
func _cross_hand_leg(mesh: MeshInstance3D, skeleton: Skeleton3D) -> float:
	var worst := 0.0
	for result: Dictionary in checks.run(mesh, skeleton):
		if result["id"] == "cruce" and result["huesos"].size() == 2:
			var names: PackedStringArray = result["huesos"]
			if (_is_hand(names[0]) and "Leg" in names[1]) or (_is_hand(names[1]) and "Leg" in names[0]):
				worst = maxf(worst, result["valor"])
	return worst


func _vertex_normals(vertices: PackedVector3Array, indices: PackedInt32Array) -> PackedVector3Array:
	var normals := PackedVector3Array()
	normals.resize(vertices.size())
	for t in indices.size() / 3:
		var a := indices[3 * t]
		var b := indices[3 * t + 1]
		var c := indices[3 * t + 2]
		var face := (vertices[b] - vertices[a]).cross(vertices[c] - vertices[a])
		normals[a] += face
		normals[b] += face
		normals[c] += face
	for v in normals.size():
		normals[v] = normals[v].normalized()
	return normals
