class_name BodyFit
extends RefCounted
## Paso MP.1a: las formas de una pieza, calculadas al ponerla desde su mapa (ruta/pasos/mp_mapa_cuerpo.md §5).
##
## Uso:
##   var error := BodyFit.fit_file(mesh, species.mesh, ruta_del_mapa, species.folder)  # "" o el motivo; si falla, la pieza no cambia
##   BodyFit.clear_cache()  # suelta las cachés del cuerpo (se rehacen solas en el siguiente fit)
## La cuenta (§5.2): cada vértice de la pieza cuelga de hasta 8 vértices del cuerpo (anclas, con su peso); en cada forma
## del cuerpo se mueve como la mezcla de sus anclas, más su altura sobre la normal de la piel, que gira con la forma.
## Normales de la piel (B-b, §5.5b): las del generador (suma de productos vectoriales sobre la piel soldada), con el
## signo corregido porque Godot invierte el orden de los triángulos. Las formas calculadas llevan las normales de
## reposo de la pieza (lo que hace Godot con las formas sin normales, §5.5b A). Las formas propias del .glb mandan.
## Caché de sesión (§5.6, M46): una por especie (la clave que se pasa en fit), compartida por todos sus personajes; sin
## especie, una sola ligada a la malla del cuerpo sin guardar una referencia fuerte. Por forma guarda solo los vértices soldados que mueve (las formas enteras, ~57 MB,
## pasaban del límite de 30 MB).

const Baker := preload("mesh_baker.gd")
const MAGIC := "GMMP"
const VERSION := 1
const HEADER_BYTES := 36
const MAX_ANCHORS := 8
const SUM_TOL := 0.0001       # suma de los pesos de cada vértice
const PRINT_TOL := 0.00001    # m: huella leída frente a la medida  PROVISIONAL
const WELD := 0.000001        # m: la soldadura de los generadores (B-b, §5.5b)

static var max_threads := -1  ## hilos de fit (-1: todos); la prueba de tiempo usa 4
static var builds := 0  ## construcciones de la caché (para las pruebas)
static var _caches := {}  # especie ("" = sin especie: ligada a la malla) → caché
static var _lock := Mutex.new()


## {"error": "", "k", "ids", "pesos", "alturas", "minimos" (vacíos si no los trae), "vertices", "vertices_cuerpo",
##  "umbral_previo", "umbral_final", "huella": Vector2(media, máx)}, o {"error": "motivo"}.
static func read(path: String) -> Dictionary:
	if path == "" or not FileAccess.file_exists(path):
		return {"error": "no existe el mapa '%s'" % path}
	var b := FileAccess.get_file_as_bytes(path)
	if b.size() < HEADER_BYTES or b.slice(0, 4).get_string_from_ascii() != MAGIC:
		return {"error": "no es un mapa del cuerpo (.mapa)"}
	var k := b.decode_u16(6)
	var n := b.decode_u32(8)
	var flags := b.decode_u32(16)
	if b.decode_u16(4) != VERSION:
		return {"error": "versión %d del mapa; este código lee la %d" % [b.decode_u16(4), VERSION]}
	if k < 1 or k > MAX_ANCHORS:
		return {"error": "el mapa tiene %d anclas por vértice (de 1 a %d)" % [k, MAX_ANCHORS]}
	if flags > 3:
		return {"error": "el mapa trae datos desconocidos (flags %d)" % flags}
	var nk := n * k
	var at := HEADER_BYTES + 8 * nk
	var size := at + 4 * n * ((flags & 1) + (flags >> 1 & 1))
	if b.size() != size:
		return {"error": "el mapa mide %d bytes y debería medir %d (archivo cortado o roto)" % [b.size(), size]}
	var map := {"error": "", "k": k, "vertices": n, "vertices_cuerpo": b.decode_u32(12),
		"umbral_previo": b.decode_float(20), "umbral_final": b.decode_float(24),
		"huella": Vector2(b.decode_float(28), b.decode_float(32)),
		"ids": b.slice(HEADER_BYTES, HEADER_BYTES + 4 * nk).to_int32_array(),
		"pesos": b.slice(HEADER_BYTES + 4 * nk, at).to_float32_array(),
		"alturas": PackedFloat32Array(), "minimos": PackedFloat32Array()}
	for bit: int in [0, 1]:
		if flags >> bit & 1:
			map["alturas" if bit == 0 else "minimos"] = b.slice(at, at + 4 * n).to_float32_array()
			at += 4 * n
	return map


## "" o el motivo: vértices de la pieza y del cuerpo, una sola superficie, ids en rango, pesos ≥ 0 que suman 1,
## números finitos y huella (PRINT_TOL).
static func check(map: Dictionary, piece: ArrayMesh, body: ArrayMesh) -> String:
	if map.get("error", "") != "":
		return map["error"]
	if piece == null or piece.get_surface_count() != 1:
		return "la pieza debe tener una sola superficie"
	return _check_arrays(map, piece.surface_get_arrays(0)[Mesh.ARRAY_VERTEX], body.surface_get_arrays(0)[Mesh.ARRAY_VERTEX])


## "" o el motivo. Cambia piece.mesh por una con las formas propias y las calculadas. Si falla, la pieza no cambia.
static func fit(piece: MeshInstance3D, body: MeshInstance3D, map: Dictionary, species := "") -> String:
	if map.get("error", "") != "":
		return map["error"]
	var source := piece.mesh as ArrayMesh
	if source == null or source.get_surface_count() != 1:
		return "la pieza debe tener una sola superficie"
	if not piece.transform.is_equal_approx(Transform3D.IDENTITY):
		return "la pieza no está en el origen de su esqueleto"
	if source.get_blend_shape_count() > 0 and source.blend_shape_mode != Mesh.BLEND_SHAPE_MODE_NORMALIZED:
		return "la pieza tiene formas relativas: con mapa no se admiten"
	var arrays := source.surface_get_arrays(0)
	var cache := _cache_for(body.mesh as ArrayMesh, species)
	var error := _check_arrays(map, arrays[Mesh.ARRAY_VERTEX], cache["body"])
	if error != "":
		return error
	var ctx := _prepare(map, cache, arrays[Mesh.ARRAY_VERTEX])
	var jobs: Array[Dictionary] = []
	for s in cache["names"].size():
		jobs.append({})
	var task := WorkerThreadPool.add_group_task(func(s: int) -> void: _shape_task(s, ctx, cache, jobs[s]),
		jobs.size(), max_threads, true)  # alta prioridad: con la normal, Godot usa como mucho el 30 % de los hilos
	WorkerThreadPool.wait_for_group_task_completion(task)
	_replace_mesh(piece, arrays, jobs, cache["names"])
	return ""


static func fit_file(piece: MeshInstance3D, body: MeshInstance3D, path: String, species := "") -> String:
	return fit(piece, body, read(path), species)


static func clear_cache() -> void:
	_lock.lock()
	_caches = {}
	_lock.unlock()


# ---------------- comprobación ----------------
static func _check_arrays(map: Dictionary, piece_pos: PackedVector3Array, body_pos: PackedVector3Array) -> String:
	var n: int = map["vertices"]
	var k: int = map["k"]
	if piece_pos.size() != n:
		return "el mapa es de una pieza de %d vértices y esta tiene %d" % [n, piece_pos.size()]
	if body_pos.size() != map["vertices_cuerpo"]:
		return "el mapa es de un cuerpo de %d vértices y este tiene %d" % [map["vertices_cuerpo"], body_pos.size()]
	for x: float in [map["umbral_previo"], map["umbral_final"], map["huella"].x, map["huella"].y]:
		if not is_finite(x):
			return "el mapa trae un número no válido en la cabecera"
	for values: PackedFloat32Array in [map["alturas"], map["minimos"]]:
		for x in values:
			if not is_finite(x):
				return "el mapa trae una altura o un mínimo no válido"
	var ids: PackedInt32Array = map["ids"]
	var weights: PackedFloat32Array = map["pesos"]
	var total := 0.0
	var worst := 0.0
	for i in n:
		var sum := 0.0
		var mix := Vector3.ZERO
		for j in k:
			var w := weights[i * k + j]
			var id := ids[i * k + j]
			if not is_finite(w) or w < 0.0 or id < 0 or id >= body_pos.size():
				return "el vértice %d del mapa tiene un ancla o un peso no válido" % i
			sum += w
			mix += body_pos[id] * w
		if absf(sum - 1.0) > SUM_TOL:
			return "los pesos del vértice %d suman %.4f y no 1" % [i, sum]
		var d := piece_pos[i].distance_to(mix)
		total += d
		worst = maxf(worst, d)
	var got := Vector2(total / maxi(n, 1), worst)
	if absf(got.x - map["huella"].x) > PRINT_TOL or absf(got.y - map["huella"].y) > PRINT_TOL:
		return "la huella del mapa no casa: es de otra pieza, de otro cuerpo o de otro orden de vértices"
	return ""


# ---------------- caché de sesión (por especie) ----------------
static func _cache_for(mesh: ArrayMesh, species: String) -> Dictionary:
	_lock.lock()
	var c: Dictionary = _caches.get(species, {})
	if c.is_empty() or not _cache_fits(c, mesh, species):
		c = _build_cache(mesh)
		_caches[species] = c
		builds += 1
	_lock.unlock()
	return c


## Con especie vale para cualquier malla con los mismos vértices y formas; sin ella, solo para la suya.
static func _cache_fits(c: Dictionary, mesh: ArrayMesh, species: String) -> bool:
	if species == "":
		return (c["mesh"] as WeakRef).get_ref() == mesh
	return c["body"].size() == mesh.surface_get_array_len(0) and c["names"].size() == mesh.get_blend_shape_count()


static func _build_cache(mesh: ArrayMesh) -> Dictionary:
	var arrays := mesh.surface_get_arrays(0)
	var body: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var names := PackedStringArray()
	for s in mesh.get_blend_shape_count():
		names.append(mesh.get_blend_shape_name(s))
	var c := {"mesh": weakref(mesh), "body": body, "names": names}
	_weld(c, body, arrays[Mesh.ARRAY_INDEX])
	var rest: PackedVector3Array = c["rest"]
	var normals := PackedVector3Array()
	normals.resize(rest.size())
	var godot_n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var dot := 0.0
	for r in rest.size():
		normals[r] = _normal(r, rest, c["faces"], c["adj_start"], c["adj_faces"], 1.0)
		dot += normals[r].dot(godot_n[c["first"][r]])
	c["sign"] = -1.0 if dot < 0.0 else 1.0  # Godot invierte el orden de los triángulos del glTF
	for r in rest.size():
		normals[r] *= c["sign"]
	c["normals"] = normals
	var kept := Baker.kept_shapes(mesh)  # M21: con la copia en la CPU, cada hilo rehace solo su forma
	var shapes := Baker.shape_arrays(mesh) if kept.is_empty() else []
	var jobs: Array[Dictionary] = []
	for s in mesh.get_blend_shape_count():
		jobs.append({})
	var task := WorkerThreadPool.add_group_task(func(s: int) -> void: _moved_task(
		shapes[s][Mesh.ARRAY_VERTEX] if kept.is_empty() else Baker.dense_shape(kept, s)[0], c, jobs[s]),
		jobs.size(), max_threads, true)
	WorkerThreadPool.wait_for_group_task_completion(task)
	c["moved_ids"] = jobs.map(func(job: Dictionary) -> PackedInt32Array: return job["ids"])
	c["moved_pos"] = jobs.map(func(job: Dictionary) -> PackedVector3Array: return job["pos"])
	return c


## Suelda el cuerpo por posición (como generar_sudadera.py): c["weld"] (vértice del .glb → soldado), c["first"]
## (soldado → su primer vértice del .glb), c["rest"] (posición de cada soldado), las caras soldadas sin degeneradas y,
## por vértice soldado, sus caras (c["adj_start"], c["adj_faces"]).
static func _weld(c: Dictionary, body: PackedVector3Array, index: PackedInt32Array) -> void:
	var seen := {}
	var weld := PackedInt32Array()
	weld.resize(body.size())
	var first := PackedInt32Array()
	var rest := PackedVector3Array()
	for v in body.size():
		var p := body[v]
		var key := Vector3i(roundi(p.x / WELD), roundi(p.y / WELD), roundi(p.z / WELD))
		if not seen.has(key):
			seen[key] = first.size()
			first.append(v)
			rest.append(p)
		weld[v] = seen[key]
	var faces := PackedInt32Array()
	var start := PackedInt32Array()
	start.resize(first.size() + 1)
	for t in index.size() / 3:
		var a := weld[index[3 * t]]
		var b := weld[index[3 * t + 1]]
		var d := weld[index[3 * t + 2]]
		if a != b and b != d and a != d:
			faces.append_array([a, b, d])
			for x: int in [a, b, d]:
				start[x + 1] += 1
	for r in first.size():
		start[r + 1] += start[r]
	var fill := start.duplicate()
	var adj := PackedInt32Array()
	adj.resize(faces.size())
	for f in faces.size() / 3:
		for corner in 3:
			adj[fill[faces[3 * f + corner]]] = f
			fill[faces[3 * f + corner]] += 1
	c.merge({"weld": weld, "first": first, "rest": rest, "faces": faces, "adj_start": start, "adj_faces": adj})


## Los vértices soldados que mueve una forma, y su posición en ella.
static func _moved_task(shape: PackedVector3Array, c: Dictionary, job: Dictionary) -> void:
	var first: PackedInt32Array = c["first"]
	var rest: PackedVector3Array = c["rest"]
	var ids := PackedInt32Array()
	var pos := PackedVector3Array()
	for r in first.size():
		if shape[first[r]] != rest[r]:
			ids.append(r)
			pos.append(shape[first[r]])
	job["ids"] = ids
	job["pos"] = pos


## Normal del vértice soldado r con las posiciones pos (soldadas): suma de los productos vectoriales de sus caras.
static func _normal(r: int, pos: PackedVector3Array, faces: PackedInt32Array, adj_start: PackedInt32Array,
		adj: PackedInt32Array, factor: float) -> Vector3:
	var acc := Vector3.ZERO
	for q in range(adj_start[r], adj_start[r + 1]):
		var f := adj[q]
		var p0 := pos[faces[3 * f]]
		acc += (pos[faces[3 * f + 1]] - p0).cross(pos[faces[3 * f + 2]] - p0)
	return acc.normalized() * factor


# ---------------- pieza ----------------
## Listas compactas de la pieza: anclas con peso > 0 (vértice soldado), por vértice sus anclas y pesos, por ancla sus
## vértices de la pieza y los vértices soldados de sus caras, n̂(N_0) de cada vértice.
static func _prepare(map: Dictionary, c: Dictionary, piece_pos: PackedVector3Array) -> Dictionary:
	var k: int = map["k"]
	var ids: PackedInt32Array = map["ids"]
	var weights: PackedFloat32Array = map["pesos"]
	var weld: PackedInt32Array = c["weld"]
	var normals: PackedVector3Array = c["normals"]
	var local := {}
	var anchors := PackedInt32Array()
	var start := PackedInt32Array([0])
	var anchor_of := PackedInt32Array()
	var weight_of := PackedFloat32Array()
	for i in piece_pos.size():
		for j in k:
			var w := weights[i * k + j]
			if w > 0.0:
				var r := weld[ids[i * k + j]]
				if not local.has(r):
					local[r] = anchors.size()
					anchors.append(r)
				anchor_of.append(local[r])
				weight_of.append(w)
		start.append(anchor_of.size())
	var ctx := {"p": piece_pos, "anchors": anchors, "start": start, "anchor_of": anchor_of, "weight_of": weight_of,
		"heights": map["alturas"], "mins": map["minimos"], "before": map["umbral_previo"], "after": map["umbral_final"]}
	_invert(ctx, start, anchor_of, anchors.size())
	var near_start := PackedInt32Array([0])
	var near := PackedInt32Array()
	var faces: PackedInt32Array = c["faces"]
	var adj: PackedInt32Array = c["adj_faces"]
	var anchor_n := PackedVector3Array()
	for r in anchors:
		for q in range(c["adj_start"][r], c["adj_start"][r + 1]):
			near.append_array([faces[3 * adj[q]], faces[3 * adj[q] + 1], faces[3 * adj[q] + 2]])
		near_start.append(near.size())
		anchor_n.append(normals[r])
	var n0 := PackedVector3Array()
	n0.resize(piece_pos.size())
	for i in piece_pos.size():
		var acc := Vector3.ZERO
		for q in range(start[i], start[i + 1]):
			acc += anchor_n[anchor_of[q]] * weight_of[q]
		n0[i] = acc.normalized()
	ctx.merge({"near_start": near_start, "near": near, "anchor_n": anchor_n, "n0": n0})
	return ctx


## ctx["inv_start"], ctx["inv"]: por ancla, los vértices de la pieza que cuelgan de ella.
static func _invert(ctx: Dictionary, start: PackedInt32Array, anchor_of: PackedInt32Array, count: int) -> void:
	var inv_start := PackedInt32Array()
	inv_start.resize(count + 1)
	for a in anchor_of:
		inv_start[a + 1] += 1
	for a in count:
		inv_start[a + 1] += inv_start[a]
	var fill := inv_start.duplicate()
	var inv := PackedInt32Array()
	inv.resize(anchor_of.size())
	for i in start.size() - 1:
		for q in range(start[i], start[i + 1]):
			inv[fill[anchor_of[q]]] = i
			fill[anchor_of[q]] += 1
	ctx["inv_start"] = inv_start
	ctx["inv"] = inv


# ---------------- una forma (en su hilo; escribe solo en su job) ----------------
static func _shape_task(s: int, ctx: Dictionary, c: Dictionary, job: Dictionary) -> void:
	var ids: PackedInt32Array = c["moved_ids"][s]
	if ids.is_empty():
		return
	var moved := PackedByteArray()
	moved.resize((c["rest"] as PackedVector3Array).size())
	for r in ids:
		moved[r] = 1
	var anchors: PackedInt32Array = ctx["anchors"]
	var near: PackedInt32Array = ctx["near"]
	var near_start: PackedInt32Array = ctx["near_start"]
	var touched := PackedInt32Array()  # anclas con alguna cara que la forma mueve
	for a in anchors.size():
		for q in range(near_start[a], near_start[a + 1]):
			if moved[near[q]]:
				touched.append(a)
				break
	if touched.is_empty():
		return
	var pos: PackedVector3Array = (c["rest"] as PackedVector3Array).duplicate()
	var moved_pos: PackedVector3Array = c["moved_pos"][s]
	for x in ids.size():
		pos[ids[x]] = moved_pos[x]
	var rest: PackedVector3Array = c["rest"]
	var faces: PackedInt32Array = c["faces"]
	var adj_start: PackedInt32Array = c["adj_start"]
	var adj: PackedInt32Array = c["adj_faces"]
	var sign_n: float = c["sign"]
	var offset := PackedVector3Array()
	offset.resize(anchors.size())
	var anchor_n: PackedVector3Array = ctx["anchor_n"].duplicate()
	for a in touched:
		var r := anchors[a]
		offset[a] = pos[r] - rest[r]
		anchor_n[a] = _normal(r, pos, faces, adj_start, adj, sign_n)
	var shape := _shape_delta(ctx, touched, offset, anchor_n)
	if not shape.is_empty():
		job["pos"] = shape


## §5.2 en los vértices de la pieza que cuelgan de las anclas tocadas: posiciones absolutas, o vacío si no hay forma.
static func _shape_delta(ctx: Dictionary, touched: PackedInt32Array, offset: PackedVector3Array,
		anchor_n: PackedVector3Array) -> PackedVector3Array:
	var p: PackedVector3Array = ctx["p"]
	var start: PackedInt32Array = ctx["start"]
	var anchor_of: PackedInt32Array = ctx["anchor_of"]
	var weight_of: PackedFloat32Array = ctx["weight_of"]
	var inv_start: PackedInt32Array = ctx["inv_start"]
	var inv: PackedInt32Array = ctx["inv"]
	var flag := PackedByteArray()
	flag.resize(p.size())
	var verts := PackedInt32Array()
	for a in touched:
		for q in range(inv_start[a], inv_start[a + 1]):
			if not flag[inv[q]]:
				flag[inv[q]] = 1
				verts.append(inv[q])
	var delta := PackedVector3Array()
	delta.resize(verts.size())
	var top := 0.0
	for x in verts.size():
		var acc := Vector3.ZERO
		for q in range(start[verts[x]], start[verts[x] + 1]):
			acc += offset[anchor_of[q]] * weight_of[q]
		delta[x] = acc
		top = maxf(top, _abs_max(acc))
	if top < ctx["before"]:
		return PackedVector3Array()
	var heights: PackedFloat32Array = ctx["heights"]
	var mins: PackedFloat32Array = ctx["mins"]
	var n0: PackedVector3Array = ctx["n0"]
	top = 0.0
	for x in verts.size():
		var i := verts[x]
		if not heights.is_empty():
			var ns := Vector3.ZERO
			for q in range(start[i], start[i + 1]):
				ns += anchor_n[anchor_of[q]] * weight_of[q]
			delta[x] += (ns.normalized() - n0[i]) * heights[i]
		if not mins.is_empty() and delta[x].length() < mins[i]:
			delta[x] = Vector3.ZERO
		top = maxf(top, _abs_max(delta[x]))
	if top < ctx["after"] or top == 0.0:  # una forma que no mueve nada no se crea
		return PackedVector3Array()
	var out := p.duplicate()
	for x in verts.size():
		out[verts[x]] += delta[x]
	return out


static func _abs_max(v: Vector3) -> float:
	return maxf(absf(v.x), maxf(absf(v.y), absf(v.z)))


# ---------------- malla nueva ----------------
## Como HairChains._replace_mesh: mismos arrays, material, nombre y flag de 8 pesos; formas propias primero (con sus
## valores; mandan por nombre, §5.3) y después las calculadas, en el orden del cuerpo.
static func _replace_mesh(piece: MeshInstance3D, arrays: Array, jobs: Array[Dictionary], names: PackedStringArray) -> void:
	var source := piece.mesh as ArrayMesh
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	var blends := source.surface_get_blend_shape_arrays(0)
	var own := {}
	var values := PackedFloat32Array()
	for s in source.get_blend_shape_count():
		own[String(source.get_blend_shape_name(s))] = true
		mesh.add_blend_shape(source.get_blend_shape_name(s))
		values.append(piece.get_blend_shape_value(s))
	for s in jobs.size():
		if jobs[s].has("pos") and not own.has(names[s]):
			mesh.add_blend_shape(names[s])
			var shape := []
			shape.resize(Mesh.ARRAY_MAX)
			shape[Mesh.ARRAY_VERTEX] = jobs[s]["pos"]
			shape[Mesh.ARRAY_NORMAL] = arrays[Mesh.ARRAY_NORMAL]
			shape[Mesh.ARRAY_TANGENT] = arrays[Mesh.ARRAY_TANGENT]
			blends.append(shape)
	var flags := source.surface_get_format(0) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, blends, {}, flags)
	mesh.surface_set_material(0, source.surface_get_material(0))
	mesh.resource_name = source.resource_name
	piece.mesh = mesh
	for s in values.size():
		piece.set_blend_shape_value(s, values[s])
