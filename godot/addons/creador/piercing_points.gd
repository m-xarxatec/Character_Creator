extends RefCounted
## Paso PO.4a (ruta/pasos/PO4_piercings.md): los puntos de piercing de una especie (piercings.json, opcional) y el
## anclaje en la piel: marco (punto, normal y tangente) sobre la malla con las formas del cuerpo, pesos y expresiones.
## Sin interfaz. Lo usa piercing_piece.gd.
## Un punto: {"id", "nombre", "vertices": [a, b, c] (malla base), "baricentricas": [u, v, w] (suman 1),
## "giro": [x, y, z] (grados: orientación de partida de la pieza en el marco), "espejo": id del otro lado o ""}.
## Uso:
##   var points := PiercingPoints.read(species.piercing_points, vertex_count)   # [] si la especie no tiene
##   var point := PiercingPoints.find(points, "lobulo_l")                     # {} si no existe
##   var arrays := body.mesh.surface_get_arrays(0)                            # una vez
##   var frame := PiercingPoints.frame(point, PiercingPoints.shaped(body, arrays[Mesh.ARRAY_VERTEX], point["vertices"]),
##       arrays[Mesh.ARRAY_NORMAL])
##   var skin := PiercingPoints.skin_weights(point, arrays[Mesh.ARRAY_BONES], arrays[Mesh.ARRAY_WEIGHTS])  # 4, suman 1
##   var moves := PiercingPoints.expression_moves(body, arrays[Mesh.ARRAY_VERTEX], point)   # {«happy»: Vector3, …}

const ShapeWeights := preload("shape_weights.gd")
const MeshBaker := preload("mesh_baker.gd")
const EXPRESSIONS := ["happy", "angry", "sad", "surprised", "blinkLeft", "blinkRight", "aa", "ih", "ou", "ee", "oh"]
const MIN_MOVE := 0.0001  # PROVISIONAL: una expresión que mueve el punto menos (metros) no se añade a la pieza


## Los puntos válidos de data (piercings.json leído): con 3 vértices dentro de la malla y baricéntricas que suman 1
## (se normalizan). Los que no valen se saltan con aviso.
static func read(data: Dictionary, vertex_count: int) -> Array:
	var out := []
	var list: Variant = data.get("puntos", [])
	if not list is Array:
		return out
	for entry: Variant in list:
		var point := _point(entry, vertex_count)
		if point.is_empty():
			push_warning("piercings.json: punto no válido: %s" % str(entry).left(80))
		else:
			out.append(point)
	return out


static func _point(entry: Variant, vertex_count: int) -> Dictionary:
	if not entry is Dictionary or not entry.get("id") is String or not entry.get("vertices") is Array \
			or not entry.get("baricentricas") is Array or entry["vertices"].size() != 3 or entry["baricentricas"].size() != 3:
		return {}
	var ids := PackedInt32Array()
	for v: Variant in entry["vertices"]:
		if not (v is float or v is int) or int(v) < 0 or int(v) >= vertex_count:
			return {}
		ids.append(int(v))
	var bary := Vector3(entry["baricentricas"][0], entry["baricentricas"][1], entry["baricentricas"][2])
	var total := bary.x + bary.y + bary.z
	if not total > 0.0 or bary.x < 0.0 or bary.y < 0.0 or bary.z < 0.0:
		return {}
	var turn: Array = entry.get("giro", [0, 0, 0]) if entry.get("giro") is Array and entry["giro"].size() == 3 else [0, 0, 0]
	return {"id": entry["id"], "nombre": str(entry.get("nombre", entry["id"])), "vertices": ids, "baricentricas": bary / total,
		"giro": Vector3(turn[0], turn[1], turn[2]), "espejo": str(entry.get("espejo", ""))}


static func find(points: Array, id: String) -> Dictionary:
	for point: Dictionary in points:
		if point["id"] == id:
			return point
	return {}


## Posiciones en reposo de unos vértices del cuerpo con sus formas de ahora, sin las de expresión (expr_*: las lleva
## la pieza como formas). De la copia en la CPU (M21), solo esos vértices; sin ella, de la malla.
## base: los vértices de la malla (surface_get_arrays, leídos una vez por quien llama).
static func shaped(body: MeshInstance3D, base: PackedVector3Array, ids: PackedInt32Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in ids:
		out.append(base[i])
	var names := ShapeWeights.shape_names(body.mesh)
	var kept := MeshBaker.kept_shapes(body.mesh)
	for shape in names.size():
		var weight := body.get_blend_shape_value(shape)
		if weight == 0.0 or ShapeWeights.is_expression(names[shape]):
			continue
		var moved := _shape_positions(body.mesh, kept, shape, ids)
		for k in ids.size():
			out[k] += weight * (moved[k] - base[ids[k]])
	return out


## Las posiciones de esos vértices en una forma (absolutas, como las guarda Godot).
static func _shape_positions(mesh: Mesh, kept: Dictionary, shape: int, ids: PackedInt32Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	if kept.is_empty():
		var all: PackedVector3Array = MeshBaker.shape_arrays(mesh)[shape][Mesh.ARRAY_VERTEX]
		for i in ids:
			out.append(all[i])
		return out
	var moved: Array = kept["shapes"][shape]
	var moved_ids: PackedInt32Array = moved[0]
	var moved_positions: PackedVector3Array = moved[1]
	var base: PackedVector3Array = kept["vertices"]
	for i in ids:
		var k := moved_ids.bsearch(i)
		out.append(moved_positions[k] if k < moved_ids.size() and moved_ids[k] == i else base[i])
	return out


## Marco del anclaje: origen p = u·A + v·B + w·C; Y = normal del triángulo (hacia fuera, como las normales de sus
## vértices); X = el lado A→B proyectado; Z = X × Y. corners: las posiciones de A, B y C (shaped).
static func frame(point: Dictionary, corners: PackedVector3Array, normals: PackedVector3Array) -> Transform3D:
	var ids: PackedInt32Array = point["vertices"]
	var bary: Vector3 = point["baricentricas"]
	var origin := corners[0] * bary.x + corners[1] * bary.y + corners[2] * bary.z
	var normal := (corners[1] - corners[0]).cross(corners[2] - corners[0]).normalized()
	if normal.dot(normals[ids[0]] + normals[ids[1]] + normals[ids[2]]) < 0.0:
		normal = -normal
	var tangent := (corners[1] - corners[0])
	tangent = (tangent - normal * tangent.dot(normal)).normalized()
	return Transform3D(Basis(tangent, normal, tangent.cross(normal)), origin)


## D78 P1-A: la mezcla baricéntrica de los pesos de A, B y C (bones/weights: los arrays del cuerpo, 4 por vértice);
## los 4 mayores, normalizados a 1. per: pesos por vértice del cuerpo. [PackedInt32Array(4), PackedFloat32Array(4)].
static func skin_weights(point: Dictionary, bones: PackedInt32Array, weights: PackedFloat32Array, per := 4) -> Array:
	var ids: PackedInt32Array = point["vertices"]
	var bary: Vector3 = point["baricentricas"]
	var mixed := {}  # hueso → peso
	for corner in 3:
		for k in range(ids[corner] * per, ids[corner] * per + per):
			if weights[k] > 0.0:
				mixed[bones[k]] = mixed.get(bones[k], 0.0) + bary[corner] * weights[k]
	var order := mixed.keys()
	order.sort_custom(func(a: int, b: int) -> bool: return mixed[a] > mixed[b] or (mixed[a] == mixed[b] and a < b))
	order = order.slice(0, 4)
	var total := 0.0
	for bone: int in order:
		total += mixed[bone]
	var out_bones := PackedInt32Array([0, 0, 0, 0])
	var out_weights := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	for k in order.size():
		out_bones[k] = order[k]
		out_weights[k] = mixed[order[k]] / total
	return [out_bones, out_weights]


## {nombre VRM: desplazamiento de p en reposo} de las expresiones del cuerpo que mueven el punto MIN_MOVE o más.
static func expression_moves(body: MeshInstance3D, base: PackedVector3Array, point: Dictionary) -> Dictionary:
	var ids: PackedInt32Array = point["vertices"]
	var bary: Vector3 = point["baricentricas"]
	var names := ShapeWeights.shape_names(body.mesh)
	var kept := MeshBaker.kept_shapes(body.mesh)
	var out := {}
	for expression: String in EXPRESSIONS:
		var shape := names.find(ShapeWeights.EXPRESSION_PREFIX + expression)
		if shape < 0:
			continue
		var moved := _shape_positions(body.mesh, kept, shape, ids)
		var move := Vector3.ZERO
		for k in 3:
			move += bary[k] * (moved[k] - base[ids[k]])
		if move.length() >= MIN_MOVE:
			out[expression] = move
	return out
