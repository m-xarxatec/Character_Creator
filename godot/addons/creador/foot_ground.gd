extends RefCounted
# D14b (ficha `ruta/pasos/D14_huesos_largos_gruesos.md` §9): el editor apoya los pies en el suelo con el criterio del
# .glb (CharacterBaker): el punto más bajo del cuerpo queda en y = 0, en la pose base (A o T).
# Solo mira los vértices con peso en los pies (Foot, Toes): en pose A o T el punto más bajo del cuerpo está ahí.
# Mueve la pose (no el reposo) de los huesos sin padre (Root): el horneado parte del reposo y se apoya solo, así que el
# .glb no cambia; PoseRetarget y StaticPose no tocan Root, así que al animar el desplazamiento se queda.
# A menos de GROUNDED ya está en el suelo y no se mueve (el neutro, a −0,00005 mm, queda igual que antes).
# Uso: FootGround.apply(species.mesh, species.skeleton)   # al final de CharacterUpdater.update (formas y huesos puestos)
#      var y := FootGround.lowest(species.mesh, species.skeleton)   # m, en el espacio del esqueleto

const MeshBaker := preload("mesh_baker.gd")
const FOOT_BONES := ["Foot", "Toes"]  # sufijos de los huesos humanoides (LeftFoot, RightToes…)
const GROUNDED := 0.0001  # m

static var _feet := {}  # Mesh → datos de sus vértices de los pies (_read_feet)


## Baja o sube el personaje (pose de los huesos sin padre) hasta que el punto más bajo del cuerpo quede en y = 0.
static func apply(mesh: MeshInstance3D, skeleton: Skeleton3D) -> void:
	var low := lowest(mesh, skeleton)
	if absf(low) < GROUNDED:
		return
	for bone in skeleton.get_parentless_bones():
		skeleton.set_bone_pose_position(bone, skeleton.get_bone_pose_position(bone) - Vector3(0.0, low, 0.0))


## Altura del vértice más bajo de los pies, con las formas y la pose de ahora (como MeshBaker.bake, solo esos vértices).
static func lowest(mesh: MeshInstance3D, skeleton: Skeleton3D) -> float:
	if not _feet.has(mesh.mesh):
		_feet[mesh.mesh] = _read_feet(mesh, skeleton)
	var feet: Dictionary = _feet[mesh.mesh]
	var positions: PackedVector3Array = (feet["vertices"] as PackedVector3Array).duplicate()
	var active := MeshBaker.active_shapes(mesh)
	for shape: int in active:
		var moved: Array = feet["shapes"].get(shape, [])
		for j in range(0, moved.size(), 2):
			positions[moved[j]] += active[shape] * (moved[j + 1] as Vector3)
	var matrices := MeshBaker.skin_matrices(skeleton, mesh.skin)
	var bones: PackedInt32Array = feet["bones"]
	var weights: PackedFloat32Array = feet["weights"]
	var low := INF
	for k in positions.size():
		var point := Vector3.ZERO
		var total := 0.0
		for j in range(4 * k, 4 * k + 4):
			if weights[j] > 0.0:
				point += weights[j] * (matrices[bones[j]] * positions[k])
				total += weights[j]
		low = minf(low, point.y / total)
	return low


## {vertices, bones, weights (4 por vértice), shapes: {forma: [k, delta, k, delta…]}} de los vértices con peso en un pie.
static func _read_feet(mesh: MeshInstance3D, skeleton: Skeleton3D) -> Dictionary:
	var arrays := mesh.mesh.surface_get_arrays(0)
	var all_vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var all_bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var all_weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var foot_binds := _foot_binds(mesh.skin, skeleton)
	var feet := {"vertices": PackedVector3Array(), "bones": PackedInt32Array(), "weights": PackedFloat32Array(), "shapes": {}}
	var slot := {}  # vértice de la malla → su sitio en feet
	for i in all_vertices.size():
		for j in range(4 * i, 4 * i + 4):
			if all_weights[j] > 0.0 and foot_binds.has(all_bones[j]):
				slot[i] = slot.size()
				feet["vertices"].append(all_vertices[i])
				feet["bones"].append_array(all_bones.slice(4 * i, 4 * i + 4))
				feet["weights"].append_array(all_weights.slice(4 * i, 4 * i + 4))
				break
	_read_shapes(mesh.mesh, all_vertices, slot, feet["shapes"])
	return feet


## Índices de bind de la Skin cuyos huesos son de un pie.
static func _foot_binds(skin: Skin, skeleton: Skeleton3D) -> Dictionary:
	var binds := {}
	for i in skin.get_bind_count():
		var bone := skin.get_bind_bone(i)
		var bone_name := String(skin.get_bind_name(i)) if bone < 0 else skeleton.get_bone_name(bone)
		if FOOT_BONES.any(func(suffix: String) -> bool: return bone_name.ends_with(suffix)):
			binds[i] = true
	return binds


## Desplazamientos de cada forma en los vértices de slot: de la copia en la CPU (M21) o, sin ella, de la malla.
static func _read_shapes(mesh: Mesh, base: PackedVector3Array, slot: Dictionary, out: Dictionary) -> void:
	var kept := MeshBaker.kept_shapes(mesh)
	for shape in (mesh as ArrayMesh).get_blend_shape_count():
		var moved := []
		if not kept.is_empty():
			var kept_vertices: PackedVector3Array = kept["vertices"]
			var ids: PackedInt32Array = kept["shapes"][shape][0]
			var positions: PackedVector3Array = kept["shapes"][shape][1]
			for j in ids.size():
				if slot.has(ids[j]):
					moved.append_array([slot[ids[j]], positions[j] - kept_vertices[ids[j]]])
		else:
			var shape_vertices: PackedVector3Array = MeshBaker.shape_arrays(mesh)[shape][Mesh.ARRAY_VERTEX]
			for i: int in slot:
				if shape_vertices[i] != base[i]:
					moved.append_array([slot[i], shape_vertices[i] - base[i]])
		if not moved.is_empty():
			out[shape] = moved
