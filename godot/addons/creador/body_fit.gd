class_name BodyFit
extends RefCounted
## Paso MP.1a: las formas de una pieza, calculadas al ponerla desde su mapa (ruta/pasos/mp_mapa_cuerpo.md §5).
##
## Uso:
##   var error := BodyFit.fit_file(mesh, species.mesh, ruta_del_mapa, species.folder)  # "" o el motivo; si falla, la pieza no cambia
##   BodyFit.fit_file(mesh, species.mesh, ruta_del_mapa, species.folder, false)  # D22: sin holgura (h = 0 en todo)
##   BodyFit.clear_cache()  # suelta las cachés del cuerpo (se rehacen solas en el siguiente fit)
## La cuenta (§5.2): cada vértice de la pieza cuelga de hasta 8 vértices del cuerpo (anclas, con su peso); en cada forma
## del cuerpo se mueve como la mezcla de sus anclas, más su altura sobre la normal de la piel, que gira con la forma.
## Normales de la piel (B-b, §5.5b): las del generador (suma de productos vectoriales sobre la piel soldada), con el
## signo corregido porque Godot invierte el orden de los triángulos. Las formas calculadas llevan las normales de
## reposo de la pieza (lo que hace Godot con las formas sin normales, §5.5b A). Las formas propias del .glb mandan.
## D22 (ruta/pasos/D22_ropa_holgada.md §5): la tela separada de la piel no copia sus bultos pequeños. Holgura de cada
## vértice h (0 pegado, 1 suelto) por la altura de la prenda en su zona y la suya (_looseness); cada ancla que usa tela
## suelta guarda sus vecinos de la piel (radio LOOSE_RADIUS) y el vértice se mueve con (1 − h)·su ancla + h·la media de
## los vecinos (también la normal). Una pieza con h = 0 en todo hace la cuenta de antes; lo pegado de una mixta, también.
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
const LOOSE_RADIUS := 0.03    # m: R, vecinos de la piel de cada ancla (D22 §5.2; σ = R/2)  PROVISIONAL
const LOOSE_NEIGHBORS := 24   # N: como mucho, los más cercanos  PROVISIONAL
const LOOSE_TIGHT := 0.004    # m: PEGADO, altura del vértice con h = 0 (D22 §5.1)  PROVISIONAL
const LOOSE_FREE := 0.025     # m: SUELTO, altura del vértice con h = 1  PROVISIONAL
const ZONE_RADIUS := 0.06     # m: la zona de cada vértice (D22b: con 3 cm, lazos y adornos de las ceñidas contaban)  PROVISIONAL
const ZONE_QUANTILE := 0.1    # la altura de la zona: lo más pegado de ella (D22b: la mediana dejaba ceñidas sueltas)  PROVISIONAL
const ZONE_TIGHT := 0.008     # m: altura de zona con la que no se suaviza (las ceñidas, ≤ 6,5 mm)  PROVISIONAL
const ZONE_FREE := 0.012      # m: altura de zona con la que se suaviza del todo  PROVISIONAL
const ZONE_CELL := ZONE_RADIUS / 2.0  # m: celda de la rejilla de la zona (cada celda vale por su mediana)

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
## loose (D22): false → sin holgura (h = 0 en todo, la cuenta de MP.1a).
static func fit(piece: MeshInstance3D, body: MeshInstance3D, map: Dictionary, species := "", loose := true) -> String:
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
	if loose:
		_prepare_loose(ctx, cache)
	var jobs: Array[Dictionary] = []
	for s in cache["names"].size():
		jobs.append({})
	var task := WorkerThreadPool.add_group_task(func(s: int) -> void: _shape_task(s, ctx, cache, jobs[s]),
		jobs.size(), max_threads, true)  # alta prioridad: con la normal, Godot usa como mucho el 30 % de los hilos
	WorkerThreadPool.wait_for_group_task_completion(task)
	_replace_mesh(piece, arrays, jobs, cache["names"])
	return ""


static func fit_file(piece: MeshInstance3D, body: MeshInstance3D, path: String, species := "", loose := true) -> String:
	return fit(piece, body, read(path), species, loose)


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


# ---------------- holgura (D22, §5.1 y §5.2) ----------------
## Si algún vértice de la pieza tiene h > 0: ctx["h"]; por vértice soldado de la piel, las anclas de la tela suelta de
## las que es vecino y su peso (ctx["rev_start"], ["rev_anchor"], ["rev_w"]); ctx["region"] (los soldados cuya forma
## mueve alguna de esas anclas: los vecinos y los de sus caras); por ancla, la suma de las normales de sus vecinos en
## reposo ctx["sn_sum"] (normalizada, ctx["sn0"]); la normal de reposo mezclada de cada vértice ctx["m0"]. Si no hay
## tela suelta, ctx no cambia (la cuenta de MP.1a).
static func _prepare_loose(ctx: Dictionary, c: Dictionary) -> void:
	var h := _looseness(ctx, c)
	if h.is_empty():
		return
	var anchors: PackedInt32Array = ctx["anchors"]
	var start: PackedInt32Array = ctx["start"]
	var anchor_of: PackedInt32Array = ctx["anchor_of"]
	var weight_of: PackedFloat32Array = ctx["weight_of"]
	var needs := PackedByteArray()
	needs.resize(anchors.size())
	for i in h.size():
		if h[i] > 0.0:
			for q in range(start[i], start[i + 1]):
				needs[anchor_of[q]] = 1
	var lists := _skin_neighbors(c, anchors, needs)
	var normals: PackedVector3Array = c["normals"]
	var count := (c["rest"] as PackedVector3Array).size()
	var rev_start := PackedInt32Array()
	rev_start.resize(count + 1)
	var sn_sum := PackedVector3Array()
	sn_sum.resize(anchors.size())
	var sn0: PackedVector3Array = (ctx["anchor_n"] as PackedVector3Array).duplicate()
	for a in anchors.size():
		if needs[a]:
			var ids: PackedInt32Array = lists[anchors[a]][0]
			var w: PackedFloat32Array = lists[anchors[a]][1]
			for x in ids.size():
				rev_start[ids[x] + 1] += 1
				sn_sum[a] += normals[ids[x]] * w[x]
			sn0[a] = sn_sum[a].normalized()
	for v in count:
		rev_start[v + 1] += rev_start[v]
	var fill := rev_start.duplicate()
	var rev_anchor := PackedInt32Array()
	rev_anchor.resize(rev_start[count])
	var rev_w := PackedFloat32Array()
	rev_w.resize(rev_start[count])
	for a in anchors.size():
		if needs[a]:
			var ids: PackedInt32Array = lists[anchors[a]][0]
			var w: PackedFloat32Array = lists[anchors[a]][1]
			for x in ids.size():
				rev_anchor[fill[ids[x]]] = a
				rev_w[fill[ids[x]]] = w[x]
				fill[ids[x]] += 1
	var region := PackedByteArray()
	region.resize(count)
	var faces: PackedInt32Array = c["faces"]
	var adj_start: PackedInt32Array = c["adj_start"]
	var adj: PackedInt32Array = c["adj_faces"]
	for v in count:
		if rev_start[v] < rev_start[v + 1]:
			for q in range(adj_start[v], adj_start[v + 1]):
				for corner in 3:
					region[faces[3 * adj[q] + corner]] = 1
	var anchor_n: PackedVector3Array = ctx["anchor_n"]
	var m0: PackedVector3Array = (ctx["n0"] as PackedVector3Array).duplicate()
	var w_anchor := PackedFloat32Array()  # peso·(1 − h) y peso·h de cada ancla de cada vértice
	w_anchor.resize(weight_of.size())
	var w_soft := PackedFloat32Array()
	w_soft.resize(weight_of.size())
	for i in h.size():
		if h[i] > 0.0:
			var acc := Vector3.ZERO
			for q in range(start[i], start[i + 1]):
				w_anchor[q] = weight_of[q] * (1.0 - h[i])
				w_soft[q] = weight_of[q] * h[i]
				acc += anchor_n[anchor_of[q]] * w_anchor[q] + sn0[anchor_of[q]] * w_soft[q]
			m0[i] = acc.normalized()
	ctx.merge({"h": h, "rev_start": rev_start, "rev_anchor": rev_anchor, "rev_w": rev_w, "region": region,
		"sn_sum": sn_sum, "sn0": sn0, "m0": m0, "w_anchor": w_anchor, "w_soft": w_soft})


## h de cada vértice (§5.1), o vacío si es 0 en todos. Altura = (p − mezcla de sus anclas)·n̂(N_0). h es la menor de
## la de su zona (ZONE_TIGHT → ZONE_FREE: solo se suaviza la zona con mucha tela) y la suya (LOOSE_TIGHT → LOOSE_FREE:
## la tela cerca de la piel la sigue, para no entrar en ella).
static func _looseness(ctx: Dictionary, c: Dictionary) -> PackedFloat32Array:
	var p: PackedVector3Array = ctx["p"]
	var rest: PackedVector3Array = c["rest"]
	var anchors: PackedInt32Array = ctx["anchors"]
	var start: PackedInt32Array = ctx["start"]
	var anchor_of: PackedInt32Array = ctx["anchor_of"]
	var weight_of: PackedFloat32Array = ctx["weight_of"]
	var n0: PackedVector3Array = ctx["n0"]
	var heights := PackedFloat32Array()
	heights.resize(p.size())
	var top := -INF
	for i in p.size():
		var mix := Vector3.ZERO
		for q in range(start[i], start[i + 1]):
			mix += rest[anchors[anchor_of[q]]] * weight_of[q]
		heights[i] = (p[i] - mix).dot(n0[i])
		top = maxf(top, heights[i])
	if top <= LOOSE_TIGHT:
		return PackedFloat32Array()
	var zone := _zone_height(p, heights)
	var h := PackedFloat32Array()
	h.resize(p.size())
	var any := false
	for i in p.size():
		h[i] = minf(clampf((zone[i] - ZONE_TIGHT) / (ZONE_FREE - ZONE_TIGHT), 0.0, 1.0),
			clampf((heights[i] - LOOSE_TIGHT) / (LOOSE_FREE - LOOSE_TIGHT), 0.0, 1.0))
		any = any or h[i] > 0.0
	return h if any else PackedFloat32Array()


## La altura de la zona de cada vértice: rejilla de celdas ZONE_CELL sobre la pieza; cada celda, la mediana de sus
## vértices; la zona de una celda, el cuantil ZONE_QUANTILE de las celdas ocupadas a ≤ ZONE_RADIUS (así un lazo, una
## costura o un adorno no cuentan como tela, y una capa densa no pesa más); la de un vértice, trilineal entre los
## centros de las celdas (h continua).
static func _zone_height(p: PackedVector3Array, heights: PackedFloat32Array) -> PackedFloat32Array:
	var lo := p[0]
	var hi := p[0]
	for v in p:
		lo = lo.min(v)
		hi = hi.max(v)
	var dims := Vector3i(((hi - lo) / ZONE_CELL).floor()) + Vector3i.ONE
	var grid := PackedInt32Array()
	grid.resize(dims.x * dims.y * dims.z)
	grid.fill(-1)
	var cells := PackedVector3Array()  # celda ocupada → sus coordenadas (enteras)
	var cell_of := PackedInt32Array()
	cell_of.resize(p.size())
	var count := PackedInt32Array()
	for i in p.size():
		var g := Vector3i(((p[i] - lo) / ZONE_CELL).floor()).min(dims - Vector3i.ONE)
		var at := (g.x * dims.y + g.y) * dims.z + g.z
		if grid[at] < 0:
			grid[at] = cells.size()
			cells.append(Vector3(g))
			count.append(0)
		cell_of[i] = grid[at]
		count[grid[at]] += 1
	var first := PackedInt32Array([0])
	for k in count.size():
		first.append(first[k] + count[k])
	var fill := first.slice(0, count.size())
	var sorted := PackedFloat32Array()
	sorted.resize(p.size())
	for i in p.size():
		sorted[fill[cell_of[i]]] = heights[i]
		fill[cell_of[i]] += 1
	var own := PackedFloat32Array()  # mediana de cada celda
	own.resize(cells.size())
	for k in cells.size():
		var values := sorted.slice(first[k], first[k + 1])
		values.sort()
		own[k] = values[values.size() / 2]
	var ball: Array[Vector3i] = []
	var reach := int(ZONE_RADIUS / ZONE_CELL)
	for dx in range(-reach, reach + 1):
		for dy in range(-reach, reach + 1):
			for dz in range(-reach, reach + 1):
				if Vector3(dx, dy, dz).length() * ZONE_CELL <= ZONE_RADIUS + 0.000001:
					ball.append(Vector3i(dx, dy, dz))
	var zone := PackedFloat32Array()
	zone.resize(cells.size())
	for k in cells.size():
		var g := Vector3i(cells[k])
		var values := PackedFloat32Array()
		for d in ball:
			var o := g + d
			if o.x >= 0 and o.y >= 0 and o.z >= 0 and o.x < dims.x and o.y < dims.y and o.z < dims.z:
				var at := grid[(o.x * dims.y + o.y) * dims.z + o.z]
				if at >= 0:
					values.append(own[at])
		values.sort()
		zone[k] = values[roundi(ZONE_QUANTILE * (values.size() - 1))]
	var out := PackedFloat32Array()
	out.resize(p.size())
	for i in p.size():
		var u := (p[i] - lo) / ZONE_CELL - Vector3(0.5, 0.5, 0.5)
		var base := Vector3i(u.floor())
		var f := u - Vector3(base)
		var acc := 0.0
		var total := 0.0
		for corner in 8:
			var o := base + Vector3i(corner & 1, corner >> 1 & 1, corner >> 2 & 1)
			if o.x < 0 or o.y < 0 or o.z < 0 or o.x >= dims.x or o.y >= dims.y or o.z >= dims.z:
				continue
			var at := grid[(o.x * dims.y + o.y) * dims.z + o.z]
			if at < 0:
				continue
			var w := (f.x if corner & 1 else 1.0 - f.x) * (f.y if corner >> 1 & 1 else 1.0 - f.y) \
				* (f.z if corner >> 2 & 1 else 1.0 - f.z)
			acc += zone[at] * w
			total += w
		out[i] = acc / total if total > 0.0 else zone[cell_of[i]]
	return out


## Vecinos de la piel (soldados) de las anclas con needs: {soldado: [ids, pesos]}. Se guardan en la caché del cuerpo
## (dependen solo de él, §7) y se calculan en paralelo los que faltan.
static func _skin_neighbors(c: Dictionary, anchors: PackedInt32Array, needs: PackedByteArray) -> Dictionary:
	_lock.lock()
	if not c.has("neighbors"):
		c["neighbors"] = {}
	var known: Dictionary = c["neighbors"]
	var missing := PackedInt32Array()
	for a in anchors.size():
		if needs[a] and not known.has(anchors[a]):
			missing.append(anchors[a])
	_lock.unlock()
	var jobs: Array[Dictionary] = []
	for r in missing:
		jobs.append({})
	var task := WorkerThreadPool.add_group_task(func(x: int) -> void: jobs[x]["nb"] = _neighbors_of(c, missing[x]),
		jobs.size(), max_threads, true)
	WorkerThreadPool.wait_for_group_task_completion(task)
	var out := {}
	_lock.lock()
	for x in missing.size():
		known[missing[x]] = jobs[x]["nb"]
	for a in anchors.size():
		if needs[a]:
			out[anchors[a]] = known[anchors[a]]
	_lock.unlock()
	return out


## [ids, pesos]: los vértices soldados de la piel unidos a r sin salir de la bola de radio LOOSE_RADIUS, los
## LOOSE_NEIGHBORS más cercanos, con pesos gaussianos (σ = R/2) que suman 1.
static func _neighbors_of(c: Dictionary, r: int) -> Array:
	var rest: PackedVector3Array = c["rest"]
	var faces: PackedInt32Array = c["faces"]
	var adj_start: PackedInt32Array = c["adj_start"]
	var adj: PackedInt32Array = c["adj_faces"]
	var center := rest[r]
	var r2 := LOOSE_RADIUS * LOOSE_RADIUS
	var seen := {r: true}
	var queue := PackedInt32Array([r])
	var keys := PackedInt64Array()  # (d² en pm², 40 bits) << 20 | id: ordenar por distancia
	var head := 0
	while head < queue.size():
		var v := queue[head]
		head += 1
		keys.append(int(center.distance_squared_to(rest[v]) * 1e12) << 20 | v)
		for q in range(adj_start[v], adj_start[v + 1]):
			for corner in 3:
				var u := faces[3 * adj[q] + corner]
				if not seen.has(u):
					seen[u] = true
					if center.distance_squared_to(rest[u]) < r2:
						queue.append(u)
	keys.sort()
	var s2 := 2.0 * (LOOSE_RADIUS * 0.5) * (LOOSE_RADIUS * 0.5)
	var ids := PackedInt32Array()
	var w := PackedFloat32Array()
	var total := 0.0
	for x in mini(keys.size(), LOOSE_NEIGHBORS):
		var v := keys[x] & 0xFFFFF
		ids.append(v)
		w.append(exp(-center.distance_squared_to(rest[v]) / s2))
		total += w[x]
	for x in w.size():
		w[x] /= total
	return [ids, w]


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
	var loose := ctx.has("h")
	if touched.is_empty() and not loose:
		return
	var pos: PackedVector3Array = (c["rest"] as PackedVector3Array).duplicate()
	var moved_pos: PackedVector3Array = c["moved_pos"][s]
	for x in ids.size():
		pos[ids[x]] = moved_pos[x]
	var soft := {}  # D22: {"touched", "soft", "soft_n"} de las anclas de la tela suelta que mueve la forma
	if loose:
		soft = _soft_moves(ctx, c, ids, pos)
		if touched.is_empty() and (soft["touched"] as PackedInt32Array).is_empty():
			return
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
	var plain := _plain_delta(ctx, touched, offset, anchor_n) if not touched.is_empty() else {}
	var shape := PackedVector3Array()
	if loose:
		shape = _loose_shape(ctx, [touched, soft["touched"]], offset, anchor_n, soft["soft"], soft["soft_n"], plain)
	elif not plain.is_empty():
		shape = (ctx["p"] as PackedVector3Array).duplicate()
		var verts: PackedInt32Array = plain["verts"]
		var delta: PackedVector3Array = plain["delta"]
		for x in verts.size():
			shape[verts[x]] += delta[x]
	if not shape.is_empty():
		job["pos"] = shape


## §5.2 de MP en los vértices de la pieza que cuelgan de las anclas tocadas: {"verts", "delta"}, o vacío si no hay forma.
## D22: con tela suelta, solo los vértices con h = 0 (los de h > 0 se cuentan solo si hacen falta para los umbrales).
static func _plain_delta(ctx: Dictionary, touched: PackedInt32Array, offset: PackedVector3Array,
		anchor_n: PackedVector3Array) -> Dictionary:
	var h: PackedFloat32Array = ctx.get("h", PackedFloat32Array())
	var inv_start: PackedInt32Array = ctx["inv_start"]
	var inv: PackedInt32Array = ctx["inv"]
	var flag := PackedByteArray()
	flag.resize((ctx["p"] as PackedVector3Array).size())
	var verts := PackedInt32Array()
	var others := PackedInt32Array()
	for a in touched:
		for q in range(inv_start[a], inv_start[a + 1]):
			if not flag[inv[q]]:
				flag[inv[q]] = 1
				if h.is_empty() or h[inv[q]] == 0.0:
					verts.append(inv[q])
				else:
					others.append(inv[q])
	if verts.is_empty():  # D22: todo es tela suelta
		return {}
	var delta := _translate(ctx, verts, offset)
	var top := _top(delta)
	var other := PackedVector3Array()
	if top < ctx["before"] and not others.is_empty():
		other = _translate(ctx, others, offset)
		top = maxf(top, _top(other))
	if top < ctx["before"]:
		return {}
	top = _finish(ctx, verts, delta, anchor_n)
	if (top < ctx["after"] or top == 0.0) and not others.is_empty():
		if other.is_empty():
			other = _translate(ctx, others, offset)
		top = maxf(top, _finish(ctx, others, other, anchor_n))
	if top < ctx["after"] or top == 0.0:  # una forma que no mueve nada no se crea
		return {}
	return {"verts": verts, "delta": delta}


## El traslado de los vértices verts: la mezcla del de sus anclas.
static func _translate(ctx: Dictionary, verts: PackedInt32Array, offset: PackedVector3Array) -> PackedVector3Array:
	var start: PackedInt32Array = ctx["start"]
	var anchor_of: PackedInt32Array = ctx["anchor_of"]
	var weight_of: PackedFloat32Array = ctx["weight_of"]
	var delta := PackedVector3Array()
	delta.resize(verts.size())
	for x in verts.size():
		var acc := Vector3.ZERO
		for q in range(start[verts[x]], start[verts[x] + 1]):
			acc += offset[anchor_of[q]] * weight_of[q]
		delta[x] = acc
	return delta


static func _top(delta: PackedVector3Array) -> float:
	var top := 0.0
	for d in delta:
		top = maxf(top, _abs_max(d))
	return top


## Añade al traslado el giro de la altura y quita lo que no llega a su mínimo; devuelve el máximo.
static func _finish(ctx: Dictionary, verts: PackedInt32Array, delta: PackedVector3Array, anchor_n: PackedVector3Array) -> float:
	var start: PackedInt32Array = ctx["start"]
	var anchor_of: PackedInt32Array = ctx["anchor_of"]
	var weight_of: PackedFloat32Array = ctx["weight_of"]
	var heights: PackedFloat32Array = ctx["heights"]
	var mins: PackedFloat32Array = ctx["mins"]
	var n0: PackedVector3Array = ctx["n0"]
	var top := 0.0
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
	return top


## D22 §5.2: el movimiento suave de cada ancla de la tela suelta en una forma (la media de sus vecinos, que se reparte
## desde los soldados que mueve la forma): {"touched": anclas que mueve, "soft": traslado, "soft_n": normal}.
static func _soft_moves(ctx: Dictionary, c: Dictionary, ids: PackedInt32Array, pos: PackedVector3Array) -> Dictionary:
	var rest: PackedVector3Array = c["rest"]
	var normals: PackedVector3Array = c["normals"]
	var faces: PackedInt32Array = c["faces"]
	var adj_start: PackedInt32Array = c["adj_start"]
	var adj: PackedInt32Array = c["adj_faces"]
	var sign_n: float = c["sign"]
	var rev_start: PackedInt32Array = ctx["rev_start"]
	var rev_anchor: PackedInt32Array = ctx["rev_anchor"]
	var rev_w: PackedFloat32Array = ctx["rev_w"]
	var region: PackedByteArray = ctx["region"]
	var with_n := not (ctx["heights"] as PackedFloat32Array).is_empty()  # sin alturas, las normales no cuentan
	var count: int = (ctx["anchors"] as PackedInt32Array).size()
	var soft := PackedVector3Array()
	soft.resize(count)
	var dn := PackedVector3Array()
	dn.resize(count)
	var hit := PackedByteArray()
	hit.resize(count)
	var touched := PackedInt32Array()
	var done := PackedByteArray()
	if with_n:
		done.resize(rest.size())
	for m in ids:
		if not region[m]:
			continue
		var d := pos[m] - rest[m]
		for q in range(rev_start[m], rev_start[m + 1]):
			soft[rev_anchor[q]] += d * rev_w[q]
			if not hit[rev_anchor[q]]:
				hit[rev_anchor[q]] = 1
				touched.append(rev_anchor[q])
		if not with_n:
			continue
		for f in range(adj_start[m], adj_start[m + 1]):
			for corner in 3:
				var u := faces[3 * adj[f] + corner]
				if done[u] or rev_start[u] == rev_start[u + 1]:
					continue
				done[u] = 1
				var change := _normal(u, pos, faces, adj_start, adj, sign_n) - normals[u]
				for q in range(rev_start[u], rev_start[u + 1]):
					dn[rev_anchor[q]] += change * rev_w[q]
					if not hit[rev_anchor[q]]:
						hit[rev_anchor[q]] = 1
						touched.append(rev_anchor[q])
	var soft_n: PackedVector3Array = (ctx["sn0"] as PackedVector3Array).duplicate()
	if with_n:
		var sn_sum: PackedVector3Array = ctx["sn_sum"]
		for a in touched:
			soft_n[a] = (sn_sum[a] + dn[a]).normalized()
	return {"touched": touched, "soft": soft, "soft_n": soft_n}


## D22 §5.3: la forma con la tela suelta suavizada. Los vértices con h = 0 salen como en plain (la cuenta y los umbrales
## de MP.1a); los de h > 0, con (1 − h)·su ancla + h·sus vecinos, en el traslado y en la normal, y con los mismos
## umbrales contados solo entre ellos. Vacío si no hay forma.
static func _loose_shape(ctx: Dictionary, touched: Array, offset: PackedVector3Array, anchor_n: PackedVector3Array,
		soft: PackedVector3Array, soft_n: PackedVector3Array, plain: Dictionary) -> PackedVector3Array:
	var heights: PackedFloat32Array = ctx["heights"]
	var with_n := not heights.is_empty()
	var p: PackedVector3Array = ctx["p"]
	var h: PackedFloat32Array = ctx["h"]
	var start: PackedInt32Array = ctx["start"]
	var anchor_of: PackedInt32Array = ctx["anchor_of"]
	var w_anchor: PackedFloat32Array = ctx["w_anchor"]
	var w_soft: PackedFloat32Array = ctx["w_soft"]
	var inv_start: PackedInt32Array = ctx["inv_start"]
	var inv: PackedInt32Array = ctx["inv"]
	var flag := PackedByteArray()
	flag.resize(p.size())
	var verts := PackedInt32Array()
	for list: PackedInt32Array in touched:
		for a in list:
			for q in range(inv_start[a], inv_start[a + 1]):
				var i := inv[q]
				if h[i] > 0.0 and not flag[i]:
					flag[i] = 1
					verts.append(i)
	var delta := PackedVector3Array()
	delta.resize(verts.size())
	var top := 0.0
	for x in verts.size():
		var i := verts[x]
		var acc := Vector3.ZERO
		if h[i] == 1.0:  # suelta del todo: solo los vecinos (más rápido)
			for q in range(start[i], start[i + 1]):
				acc += soft[anchor_of[q]] * w_soft[q]
		else:
			for q in range(start[i], start[i + 1]):
				acc += offset[anchor_of[q]] * w_anchor[q] + soft[anchor_of[q]] * w_soft[q]
		delta[x] = acc
		top = maxf(top, _abs_max(acc))
	if top < ctx["before"]:  # la tela suelta, con sus propios umbrales
		verts = PackedInt32Array()
	var mins: PackedFloat32Array = ctx["mins"]
	var m0: PackedVector3Array = ctx["m0"]
	top = 0.0
	for x in verts.size():
		var i := verts[x]
		if with_n:
			var ns := Vector3.ZERO
			if h[i] == 1.0:
				for q in range(start[i], start[i + 1]):
					ns += soft_n[anchor_of[q]] * w_soft[q]
			else:
				for q in range(start[i], start[i + 1]):
					ns += anchor_n[anchor_of[q]] * w_anchor[q] + soft_n[anchor_of[q]] * w_soft[q]
			delta[x] += (ns.normalized() - m0[i]) * heights[i]
		if not mins.is_empty() and delta[x].length() < mins[i]:
			delta[x] = Vector3.ZERO
		top = maxf(top, _abs_max(delta[x]))
	if top < ctx["after"] or top == 0.0:
		verts = PackedInt32Array()
	if verts.is_empty() and plain.is_empty():
		return PackedVector3Array()
	var out := p.duplicate()
	if not plain.is_empty():
		var plain_verts: PackedInt32Array = plain["verts"]
		var plain_delta: PackedVector3Array = plain["delta"]
		for x in plain_verts.size():
			out[plain_verts[x]] += plain_delta[x]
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
