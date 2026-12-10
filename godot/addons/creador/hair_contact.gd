class_name HairContact
extends RefCounted
## Paso M44 (ficha `ruta/pasos/M44_pelo_cabeza_grande.md`): en la pose T del .glb, el pelo que cuelga y toca la piel en
## la pose A del editor va con esa piel. Con Cabeza › Tamaño ×2,5 el pelo llega a los hombros; en pose T la clavícula y el
## brazo suben y, sin esto, se meten en el pelo (que pesa en Head y en las cadenas, que no se mueven).
## Uso (CharacterBaker.compute_bake, en cualquier hilo: solo arrays):
##   var riders := HairContact.riders(bones, weights, binds, names)   # 1 = el vértice pesa en una cadena x_pelo_*
##   HairContact.ride(hair_t, hair_a, riders, body_a, body_a_normals, body_t)   # mueve hair_t en sitio
## Posición nueva = lerp(pelo_T, pelo_A + (piel_T − piel_A), w), con la piel más cercana en pose A; w = 1 dentro de la
## piel o hasta NEAR y baja suave a 0 en FAR. Donde la piel no se mueve (cabeza, cuello) no cambia nada.

const HairChains := preload("hair_chains.gd")

const NEAR := 0.01  # PROVISIONAL: metros; a esto o menos de la piel (o dentro), el pelo va del todo con ella
const FAR := 0.04  # PROVISIONAL: metros; desde aquí el pelo no cambia
const CELL := 0.04  # metros: rejilla de la piel (3 × 3 × 3 celdas alcanzan FAR)


## Si la malla tiene binds de cadena de pelo (hilo principal: lee la Skin).
static func has_chains(mesh: MeshInstance3D, skeleton: Skeleton3D) -> bool:
	for i in mesh.skin.get_bind_count():
		var bone := mesh.skin.get_bind_bone(i)
		var bone_name := String(mesh.skin.get_bind_name(i)) if bone < 0 else skeleton.get_bone_name(bone)
		if HairChains.is_chain_bone(bone_name):
			return true
	return false


## 1 en los vértices con algún peso en un hueso de cadena de pelo. binds: hueso de cada bind; names: nombre de cada hueso.
static func riders(bones: PackedInt32Array, weights: PackedFloat32Array, binds: PackedInt32Array,
		names: PackedStringArray) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(weights.size() / 4)
	for i in out.size():
		for k in range(4 * i, 4 * i + 4):
			if weights[k] > 0.0 and HairChains.is_chain_bone(names[binds[bones[k]]]):
				out[i] = 1
	return out


static func ride(hair: PackedVector3Array, hair_rest: PackedVector3Array, riders: PackedByteArray,
		body_rest: PackedVector3Array, body_rest_normals: PackedVector3Array, body: PackedVector3Array) -> void:
	var grid := {}
	for v in body_rest.size():
		var cell := Vector3i((body_rest[v] / CELL).floor())
		if not grid.has(cell):
			grid[cell] = PackedInt32Array()
		grid[cell].append(v)
	for i in hair.size():
		if not riders[i]:
			continue
		var skin := _nearest(hair_rest[i], body_rest, grid)
		if skin < 0:
			continue
		var offset := hair_rest[i] - body_rest[skin]
		var inside := offset.dot(body_rest_normals[skin]) < 0.0
		var w := 1.0 if inside else 1.0 - smoothstep(NEAR, FAR, offset.length())
		if w > 0.0:
			hair[i] = hair[i].lerp(hair_rest[i] + body[skin] - body_rest[skin], w)


static func _nearest(point: Vector3, skin: PackedVector3Array, grid: Dictionary) -> int:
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
