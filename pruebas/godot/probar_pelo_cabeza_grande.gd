extends SceneTree
# Paso M44 (ficha ruta/pasos/M44_pelo_cabeza_grande.md): con Cabeza › Tamaño ×2,5, el pelo del .glb (pose T) no se mete
# en cuello, hombros y brazos más que en el editor (pose A). Por vértice: lo hundido en el .glb menos lo hundido en el
# editor (0 si allí estaba fuera). El pelo lejos de la piel (y fuera) queda donde en el editor. Sin ventana.
# Uso: (ulimit -v 4000000; timeout 300 godot --headless --path pruebas/godot -s probar_pelo_cabeza_grande.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')
# Que detecta el fallo: en CharacterBaker.compute_bake, quitar la llamada a _ride_hair -> falla «no se hunde más que en el editor».

const EXTRA_MM := 10.0  # PROVISIONAL: lo que un vértice puede hundirse de más en el .glb (medido 7,5 mm con long01; sin M44, 28–34 mm)
const FAR_MM := 0.01  # el pelo lejos de la piel, igual que en el editor
const FAR := 0.06  # metros: «lejos» (más que HairContact.FAR)
const CELL := 0.04
const ZONE := ["Neck", "LeftShoulder", "RightShoulder", "UpperChest", "Chest", "Spine", "LeftUpperArm", "RightUpperArm"]
const HAIRS := [["makehuman", "bob02"], ["makehuman", "long01"], ["quaternius", "hair_long"]]
var failures := 0
var root_dir: String
var addon: String
var library


func _initialize() -> void:
	root_dir = ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	addon = root_dir.path_join("godot/addons/creador")
	library = load(addon.path_join("pack_library.gd")).new()
	for warning: String in library.scan(PackedStringArray([root_dir.path_join("godot/packs")])):
		print("ERROR: ", warning)
	for hair: Array in HAIRS:
		_check(hair[0], hair[1])
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _check(pack: String, id: String) -> void:
	var species = load(addon.path_join("species_data.gd")).new()
	if species.load_folder(root_dir.path_join("godot/datos/humana")):
		print("ERROR: ", species.error)
		return
	root.add_child(species.scene)
	var skeleton: Skeleton3D = species.skeleton
	var updater = load(addon.path_join("character_updater.gd")).new(species)
	updater.update({}, false)
	var piece = load(addon.path_join("body_piece.gd"))
	var mesh: MeshInstance3D = piece.attach(library.load_piece(pack, id), skeleton)
	piece.follow(mesh, species.mesh)
	updater.pieces.append(mesh)
	check("%s: tiene cadenas" % id, not load(addon.path_join("hair_chains.gd")).build(mesh, skeleton).is_empty())
	updater.update({"head_size": 1.0}, false)  # ×2,5
	var baker = load(addon.path_join("mesh_baker.gd"))
	var body: Dictionary = baker.bake(species.mesh, skeleton)
	var hair: PackedVector3Array = baker.bake(mesh, skeleton)["vertices"]
	var zone := _zone(species.mesh, skeleton)
	var started := Time.get_ticks_msec()
	var character: Node3D = load(addon.path_join("character_baker.gd")).bake(species.mesh, skeleton, true, true, [mesh])
	var spent := Time.get_ticks_msec() - started
	var glb_body: Array = (character.get_child(0).get_child(0) as MeshInstance3D).mesh.surface_get_arrays(0)
	var glb_hair: PackedVector3Array = (character.get_child(0).get_child(1) as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var before := _depths(hair, body["vertices"], body["normals"], zone)
	var after := _depths(glb_hair, glb_body[Mesh.ARRAY_VERTEX], glb_body[Mesh.ARRAY_NORMAL], zone)
	var worst_editor := 0.0
	var worst_glb := 0.0
	var extra := 0.0
	for i in hair.size():
		worst_editor = maxf(worst_editor, before[i])
		worst_glb = maxf(worst_glb, after[i])
		if after[i] > -INF:
			extra = maxf(extra, after[i] - maxf(before[i], 0.0))
	print("  MEDIDA %s, cabeza ×2,5: hundido máximo editor %.1f mm, .glb %.1f mm; de más en un vértice %.1f mm; horneado %d ms"
		% [id, worst_editor * 1000, worst_glb * 1000, extra * 1000, spent])
	check("%s, cabeza ×2,5: no se hunde más que en el editor" % id, extra * 1000 <= EXTRA_MM, "%.1f mm" % (extra * 1000))
	var lift: Vector3 = (glb_body[Mesh.ARRAY_VERTEX] as PackedVector3Array)[_top(body["vertices"])] - body["vertices"][_top(body["vertices"])]
	var far := 0.0
	var far_count := 0
	var clear := _clearance(hair, body["vertices"], body["normals"])
	for i in hair.size():
		if clear[i] > FAR:
			far_count += 1
			far = maxf(far, glb_hair[i].distance_to(hair[i] + lift))
	print("  MEDIDA %s: %d vértices lejos de la piel, a %.4f mm del editor" % [id, far_count, far * 1000])
	check("%s: el pelo lejos de la piel no cambia" % id, far_count > 0 and far * 1000 <= FAR_MM, "%.4f mm" % (far * 1000))
	character.free()
	species.scene.free()


## 1 en los vértices de piel cuyo hueso de más peso es de cuello, hombros, espalda o brazo.
func _zone(body: MeshInstance3D, skeleton: Skeleton3D) -> PackedByteArray:
	var arrays := body.mesh.surface_get_arrays(0)
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var out := PackedByteArray()
	out.resize(weights.size() / 4)
	for i in out.size():
		var best := 4 * i
		for k in range(4 * i, 4 * i + 4):
			if weights[k] > weights[best]:
				best = k
		var bone := body.skin.get_bind_bone(bones[best])
		var bone_name := String(body.skin.get_bind_name(bones[best])) if bone < 0 else skeleton.get_bone_name(bone)
		out[i] = 1 if bone_name in ZONE else 0
	return out


## Por punto: lo hundido bajo la piel más cercana (negativo = fuera), o -INF si esa piel no es de la zona.
## La rejilla lleva toda la piel: con solo la zona, el pelo junto a la mandíbula contaba como dentro del cuello.
func _depths(points: PackedVector3Array, skin: PackedVector3Array, normals: PackedVector3Array, zone: PackedByteArray) -> PackedFloat32Array:
	var grid := _grid(skin)
	var out := PackedFloat32Array()
	out.resize(points.size())
	for i in points.size():
		var nearest := _nearest(points[i], skin, grid)
		out[i] = -INF if nearest < 0 or not zone[nearest] else -(points[i] - skin[nearest]).dot(normals[nearest])
	return out


## Por punto: distancia a la piel más cercana (INF si no hay en 3 × 3 × 3 celdas; -1 si está dentro: con la cabeza a ×2,5
## hay pelo de long01 hasta 6 cm dentro del hombro, que sí va con la piel).
func _clearance(points: PackedVector3Array, skin: PackedVector3Array, normals: PackedVector3Array) -> PackedFloat32Array:
	var grid := _grid(skin)
	var out := PackedFloat32Array()
	out.resize(points.size())
	for i in points.size():
		var nearest := _nearest(points[i], skin, grid)
		if nearest < 0:
			out[i] = INF
		else:
			out[i] = -1.0 if (points[i] - skin[nearest]).dot(normals[nearest]) < 0.0 else points[i].distance_to(skin[nearest])
	return out


func _grid(skin: PackedVector3Array) -> Dictionary:
	var grid := {}
	for v in skin.size():
		var cell := Vector3i((skin[v] / CELL).floor())
		if not grid.has(cell):
			grid[cell] = PackedInt32Array()
		grid[cell].append(v)
	return grid


func _nearest(point: Vector3, skin: PackedVector3Array, grid: Dictionary) -> int:
	var center := Vector3i((point / CELL).floor())
	var best := INF
	var nearest := -1
	for x in range(-1, 2):
		for y in range(-1, 2):
			for z in range(-1, 2):
				for v: int in grid.get(center + Vector3i(x, y, z), PackedInt32Array()):
					var distance := point.distance_squared_to(skin[v])
					if distance < best:
						best = distance
						nearest = v
	return nearest


## El vértice más alto de la piel (la coronilla: en pose T no se mueve; sirve para quitar el apoyo en el suelo).
func _top(skin: PackedVector3Array) -> int:
	var top := 0
	for v in skin.size():
		if skin[v].y > skin[top].y:
			top = v
	return top
