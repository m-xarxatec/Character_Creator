extends RefCounted
# Paso MP.1a: piezas sintéticas hechas desde el cuerpo, con su mapa (ruta/pasos/mp_mapa_cuerpo.md §6), para
# probar_mapa_cuerpo.gd. Deterministas (semilla fija). Cada pieza cuelga del esqueleto del cuerpo con los pesos de
# hueso de su ancla principal, para poder seguir al cuerpo y hornearla.
# Uso: var fx = load(".../mapa_fixtures.gd").new(species.mesh); var piece: Dictionary = fx.patch()
#      fx.write_map(ruta, piece) → escribe el .mapa; piece["mesh"] es un MeshInstance3D nuevo cada vez (fx.mesh_of).

const SEED := 7
const PATCH_GAP := 0.0025      # m: el parche, sobre la piel por la normal
const CLOTH_GAP := 0.05        # m: la tela, de 0 a esto sobre la piel
const UMBRAL_PREVIO := 0.0005
const UMBRAL_FINAL_MIN := 0.0002
const MINIMO := 0.001

var body: MeshInstance3D
var b: PackedVector3Array
var n: PackedVector3Array
var bones: PackedInt32Array
var weights: PackedFloat32Array
var per := 4
var torso: PackedInt32Array       # triángulos (índice del primero) del torso


func _init(body_mesh: MeshInstance3D) -> void:
	body = body_mesh
	var arrays := (body.mesh as ArrayMesh).surface_get_arrays(0)
	b = arrays[Mesh.ARRAY_VERTEX]
	n = arrays[Mesh.ARRAY_NORMAL]
	bones = arrays[Mesh.ARRAY_BONES]
	weights = arrays[Mesh.ARRAY_WEIGHTS]
	per = bones.size() / b.size()
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for t in index.size() / 3:
		if _in_torso(b[index[3 * t]]) and _in_torso(b[index[3 * t + 1]]) and _in_torso(b[index[3 * t + 2]]):
			torso.append_array([index[3 * t], index[3 * t + 1], index[3 * t + 2]])


static func _in_torso(p: Vector3) -> bool:
	return p.y > 0.95 and p.y < 1.40 and absf(p.x) < 0.17


## Parche: los vértices del torso de delante a 2,5 mm por la normal; k = 1, con alturas.
func patch() -> Dictionary:
	var ids := PackedInt32Array()
	for v in b.size():
		if _in_torso(b[v]) and b[v].z > 0.0:
			ids.append(v)
	ids.resize(ids.size() - ids.size() % 3)
	var p := PackedVector3Array()
	var heights := PackedFloat32Array()
	for v in ids:
		p.append(b[v] + n[v] * PATCH_GAP)
		heights.append(PATCH_GAP)
	var w := PackedFloat32Array()
	w.resize(ids.size())
	w.fill(1.0)
	return {"p": p, "k": 1, "ids": ids, "w": w, "alturas": heights, "minimos": PackedFloat32Array(),
		"umbral_previo": 0.0, "umbral_final": 0.0}


## Tela: count puntos en triángulos del torso con mezcla baricéntrica (k = 3, rellenado hasta 8 con peso 0), de 0 a 5 cm
## sobre la piel; sin alturas. with_mins: mínimo de 1 mm en la mitad de los vértices.
func cloth(count := 3000, with_mins := false) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var piece := {"p": PackedVector3Array(), "k": 8, "ids": PackedInt32Array(), "w": PackedFloat32Array(),
		"alturas": PackedFloat32Array(), "minimos": PackedFloat32Array(), "umbral_previo": UMBRAL_PREVIO,
		"umbral_final": UMBRAL_FINAL_MIN if with_mins else 0.0}
	for i in count - count % 3:
		var t := rng.randi_range(0, torso.size() / 3 - 1)
		var r1 := sqrt(rng.randf())
		var r2 := rng.randf()
		var bary := [1.0 - r1, r1 * (1.0 - r2), r1 * r2]
		var p := Vector3.ZERO
		var nn := Vector3.ZERO
		for c in 3:
			p += b[torso[3 * t + c]] * bary[c]
			nn += n[torso[3 * t + c]] * bary[c]
			piece["ids"].append(torso[3 * t + c])
			piece["w"].append(bary[c])
		for c in 5:
			piece["ids"].append(0)
			piece["w"].append(0.0)
		piece["p"].append(p + nn.normalized() * rng.randf() * CLOTH_GAP)
		if with_mins:
			piece["minimos"].append(MINIMO if i % 2 == 0 else 0.0)
	return piece


## Tela de prueba de tiempo: count puntos con 8 anclas (los vértices de 3 triángulos seguidos del torso), pesos al azar
## y alturas, como el jersey.
func cloth8(count := 20000) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + 1
	var piece := {"p": PackedVector3Array(), "k": 8, "ids": PackedInt32Array(), "w": PackedFloat32Array(),
		"alturas": PackedFloat32Array(), "minimos": PackedFloat32Array(), "umbral_previo": UMBRAL_PREVIO,
		"umbral_final": 0.0}
	var tris := torso.size() / 3
	for i in count - count % 3:
		var t := rng.randi_range(0, tris - 3)
		var raw := []
		var total := 0.0
		for c in 8:
			raw.append(rng.randf_range(0.1, 1.0))
			total += raw[c]
		var p := Vector3.ZERO
		for c in 8:
			var v := torso[3 * t + c]
			piece["ids"].append(v)
			piece["w"].append(raw[c] / total)
		for c in 8:
			p += b[piece["ids"][8 * i + c]] * piece["w"][8 * i + c]
		var gap := rng.randf() * CLOTH_GAP
		piece["p"].append(p + n[torso[3 * t]] * gap)
		piece["alturas"].append(gap)
	return piece


## Una MeshInstance3D nueva de la pieza: triángulos seguidos, normales y pesos de hueso de su ancla principal, colgada
## del esqueleto del cuerpo con su misma Skin.
func mesh_of(piece: Dictionary) -> MeshInstance3D:
	var k: int = piece["k"]
	var count: int = piece["p"].size()
	var normals := PackedVector3Array()
	var piece_bones := PackedInt32Array()
	var piece_weights := PackedFloat32Array()
	var index := PackedInt32Array()
	for i in count:
		var main := _main_anchor(piece, i, k)
		normals.append(n[main])
		piece_bones.append_array(bones.slice(main * per, main * per + per))
		piece_weights.append_array(weights.slice(main * per, main * per + per))
		index.append(i)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = piece["p"]
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_BONES] = piece_bones
	arrays[Mesh.ARRAY_WEIGHTS] = piece_weights
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
		Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if per == 8 else 0)
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.skin = body.skin.duplicate()
	var skeleton := body.get_node(body.skeleton) as Skeleton3D
	skeleton.add_child(instance)
	instance.skeleton = NodePath("..")
	return instance


static func _main_anchor(piece: Dictionary, i: int, k: int) -> int:
	var best := 0
	for j in k:
		if piece["w"][i * k + j] > piece["w"][i * k + best]:
			best = j
	return piece["ids"][i * k + best]


## Escribe el .mapa v1 (§5.1) de la pieza, con su huella. Devuelve los bytes (para romperlos en la prueba).
func write_map(path: String, piece: Dictionary) -> PackedByteArray:
	var k: int = piece["k"]
	var p: PackedVector3Array = piece["p"]
	var total := 0.0
	var worst := 0.0
	for i in p.size():
		var mix := Vector3.ZERO
		for j in k:
			mix += b[piece["ids"][i * k + j]] * piece["w"][i * k + j]
		var d := p[i].distance_to(mix)
		total += d
		worst = maxf(worst, d)
	var flags := (1 if not piece["alturas"].is_empty() else 0) | (2 if not piece["minimos"].is_empty() else 0)
	var out := StreamPeerBuffer.new()
	out.put_data("GMMP".to_ascii_buffer())
	out.put_u16(1)
	out.put_u16(k)
	out.put_u32(p.size())
	out.put_u32(b.size())
	out.put_u32(flags)
	for x: float in [piece["umbral_previo"], piece["umbral_final"], total / p.size(), worst]:
		out.put_float(x)
	var bytes := out.data_array
	bytes.append_array((piece["ids"] as PackedInt32Array).to_byte_array())
	bytes.append_array((piece["w"] as PackedFloat32Array).to_byte_array())
	for key in ["alturas", "minimos"]:
		if not piece[key].is_empty():
			bytes.append_array((piece[key] as PackedFloat32Array).to_byte_array())
	save(path, bytes)
	return bytes


static func save(path: String, bytes: PackedByteArray) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()
