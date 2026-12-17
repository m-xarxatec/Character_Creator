extends SceneTree
# D22b (ruta/pasos/D22_ropa_holgada.md §6): la holgura de la ropa suelta en BodyFit, con las prendas de los packs. Sin ventana.
# 1) Sudadera con los bultos al máximo (Músculo 1, Grasa 0, Complexión 0): su tela separada de la piel (≥ 1 cm) se
#    marca al menos MARK_DROP menos que sin holgura (rms de la alta frecuencia del desplazamiento, la medida de D22a §9);
#    en el tronco no entra en la piel más que sin holgura (+PEN_TOL_MM) con los bultos, todo al máximo y la esquina 1 1 1.
# 2) Ceñidas (TIGHT, con su «holgura» de pack.json, como las pone BodyView): las mismas formas que sin holgura.
# 3) Leotardo con mangas: el tronco, las mismas formas que sin holgura; las mangas, suavizadas (cambian).
# 4) «holgura»: PackLibrary la valida; BodyView la pasa (la sudadera con «holgura»: false sale como sin holgura).
# 5) Reposo: con el cuerpo neutro, cada prenda probada sale igual que sin holgura.
# 6) Tiempo de ponerse la sudadera y el jersey (4 hilos, mediana de 3): MEDIDA; lo de más, ≤ FIT_MAX_S.
# Uso: (ulimit -v 8000000; timeout 900 godot --headless --path godot -s ../pruebas/godot/probar_ropa_holgada.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')
# Que detecta el fallo: en BodyFit._looseness, devolver PackedFloat32Array() (h = 0 en todo) → falla «se marca menos»
# (y «las mangas cambian»); h[i] = 1.0 en todo → falla «ceñidas: las mismas formas» (y «el tronco igual» y «no entra en
# la piel»); en BodyView.set_piece, pasar true a fit_file en vez de la «holgura» de la ficha → falla «BodyView: … false».

const BodyFit := preload("res://addons/creador/body_fit.gd")
const BodyPiece := preload("res://addons/creador/body_piece.gd")
const ShapeWeights := preload("res://addons/creador/shape_weights.gd")
const LOOSE := ["claude_sudaderas", "sudadera_capucha"]
const MIXED := ["claude_leotardo_mangas", "leotardo_mangas"]
const TIMED := [["claude_sudaderas", "sudadera_capucha"], ["claude_jersey_rosa", "jersey_rosa"]]
const TIGHT := [["claude_bikinis", "bikini_negro"], ["claude_leotardos", "leotardo_negro"],
	["claude_bodysuit_dorado", "bodysuit_dorado"], ["claude_bodysuit_arnes", "bodysuit_arnes"],
	["claude_bodysuit_espalda", "bodysuit_espalda"], ["claude_conjunto_tecno", "mallas_tecno"],
	["claude_conjunto_amarillo", "mallas_franja"], ["claude_armadura_modular", "armadura_body"],
	["claude_conjunto_tecno", "body_tecno"], ["claude_traje_sexy_neos", "top_neos"],
	["claude_traje_futurista", "traje_futurista"], ["claude_arnes_sexy", "arnes_tiras"]]
const MARK_DROP := 0.20      # PROVISIONAL (D22 §1.1): baja mínima del rms de la marca en la sudadera (D22a: 27 %)
const SAME_MM := 0.01        # D22 §1.3: «idéntica»
const PEN_TOL_MM := 0.1      # PROVISIONAL: lo que puede entrar de más en el tronco (redondeo)
const SLEEVE_MIN_MM := 1.0   # PROVISIONAL: lo que cambian como mínimo las mangas sueltas con todo al máximo
const FIT_MAX_S := 1.0       # el de probar_mapa_cuerpo (MP): lo que puede tardar de más ponerse una prenda
const SEPARATED := 0.01      # m: tela separada de la piel (D22a)
const MARK_RADIUS := 0.03    # m: la media gaussiana de la marca (σ = R/2, hasta MARK_CAP vecinos de la prenda; D22a)
const MARK_CAP := 64
const TIME_THREADS := 4

var failures := 0
var main: Control
var view
var species
var c: Dictionary
var neutrals: Dictionary
var bodies := {}


func _initialize() -> void:
	main = load("res://app/main.gd").new()
	root.add_child(main)
	await process_frame
	view = main.body_view
	species = view.species
	c = BodyFit._cache_for(species.mesh.mesh, species.folder)
	neutrals = ShapeWeights.neutral_values(species.sliders)
	var all_max := {}
	for key: String in neutrals:
		all_max[key] = 1.0
	bodies = {"bultos": neutrals.merged({"muscle": 1.0, "weight": 0.0, "gender": 0.0}, true), "todo al máximo": all_max,
		"esquina 1 1 1": neutrals.merged({"muscle": 1.0, "weight": 1.0, "gender": 1.0}, true)}
	_check_loose()
	_check_tight()
	_check_mixed()
	_check_field()
	_check_time()
	main.free()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


# ---------------- prendas ----------------
## {"p": reposo, "index", "hoy": {forma: posiciones} sin holgura, "nuevo": con la «holgura» de su ficha}.
func _fit_both(pair: Array) -> Dictionary:
	var card: Dictionary = view.library.piece(pair[0], pair[1])
	var mesh := BodyPiece.attach(view.library.load_piece(pair[0], pair[1]), species.skeleton)
	var map := BodyFit.read(view.library.map_file(pair[0], pair[1]))
	var arrays := (mesh.mesh as ArrayMesh).surface_get_arrays(0)
	var out := {"p": arrays[Mesh.ARRAY_VERTEX], "index": arrays[Mesh.ARRAY_INDEX]}
	for key: String in ["hoy", "nuevo"]:
		var copy := MeshInstance3D.new()
		copy.mesh = mesh.mesh
		var error := BodyFit.fit(copy, species.mesh, map, species.folder, key == "nuevo" and card.get("holgura", true))
		check("%s: fit %s sin error" % [pair[1], key], error == "", error)
		out[key] = _shapes(copy.mesh)
		copy.free()
	mesh.free()
	_check_rest(pair[1], out)
	return out


static func _shapes(m: ArrayMesh) -> Dictionary:
	var out := {}
	var blends := m.surface_get_blend_shape_arrays(0)
	for s in m.get_blend_shape_count():
		out[String(m.get_blend_shape_name(s))] = blends[s][Mesh.ARRAY_VERTEX]
	return out


## Máxima distancia entre las formas de a y b (una que falta, la de reposo p), en los vértices de which (vacío: todos).
static func _max_diff(a: Dictionary, b: Dictionary, p: PackedVector3Array, which := PackedInt32Array()) -> float:
	var worst := 0.0
	var names := a.merged(b)
	for name: String in names:
		var pa: PackedVector3Array = a.get(name, p)
		var pb: PackedVector3Array = b.get(name, p)
		if which.is_empty():
			for i in p.size():
				worst = maxf(worst, pa[i].distance_to(pb[i]))
		else:
			for i in which:
				worst = maxf(worst, pa[i].distance_to(pb[i]))
	return worst


## Desplazamiento de la prenda con los valores values de los deslizadores.
func _garment_delta(shapes: Dictionary, values: Dictionary, p: PackedVector3Array) -> PackedVector3Array:
	var weights := ShapeWeights.weights(values, c["names"], neutrals)
	var d := PackedVector3Array()
	d.resize(p.size())
	for name: String in shapes:
		var w: float = weights.get(name, 0.0)
		if w != 0.0:
			var pos: PackedVector3Array = shapes[name]
			for i in p.size():
				d[i] += (pos[i] - p[i]) * w
	return d


## 5) Reposo: con el cuerpo neutro, igual que sin holgura.
func _check_rest(label: String, fits: Dictionary) -> void:
	var p: PackedVector3Array = fits["p"]
	var a := _garment_delta(fits["hoy"], neutrals, p)
	var b := _garment_delta(fits["nuevo"], neutrals, p)
	var worst := 0.0
	for i in p.size():
		worst = maxf(worst, a[i].distance_to(b[i]))
	check("%s: en reposo, igual que sin holgura (≤ %.2f mm)" % [label, SAME_MM], worst * 1000.0 <= SAME_MM,
		"%.4f mm" % (worst * 1000.0))


# ---------------- 1) la sudadera ----------------
func _check_loose() -> void:
	var fits := _fit_both(LOOSE)
	var p: PackedVector3Array = fits["p"]
	var mark := _mark_setup(p, fits["index"])
	var values: Dictionary = bodies["bultos"]
	var before := _mark(_garment_delta(fits["hoy"], values, p), mark)
	var after := _mark(_garment_delta(fits["nuevo"], values, p), mark)
	var drop := 1.0 - after / maxf(before, 1e-12)
	print("MEDIDA D22b %s, bultos: marca (rms) %.2f → %.2f mm (baja %.0f %%)" % [LOOSE[1], before * 1000, after * 1000,
		drop * 100])
	check("%s: con los bultos se marca al menos un %.0f %% menos" % [LOOSE[1], MARK_DROP * 100], drop >= MARK_DROP,
		"%.0f %%" % (drop * 100))
	_pen_setup(p)
	for body: String in bodies:
		var dbody := _body_delta(bodies[body])
		var a := _trunk_pen(dbody, p, _garment_delta(fits["hoy"], bodies[body], p))
		var b := _trunk_pen(dbody, p, _garment_delta(fits["nuevo"], bodies[body], p))
		print("MEDIDA D22b %s, %s: entra en la piel del tronco %.1f → %.1f mm" % [LOOSE[1], body, a * 1000, b * 1000])
		check("%s, %s: en el tronco no entra en la piel más que sin holgura (+%.1f mm)" % [LOOSE[1], body, PEN_TOL_MM],
			b <= a + PEN_TOL_MM / 1000.0, "%.2f → %.2f mm" % [a * 1000, b * 1000])


## La malla soldada de la prenda (por posición) y, en su tela separada, los vecinos de la media de la marca.
func _mark_setup(p: PackedVector3Array, index: PackedInt32Array) -> Dictionary:
	var rest: PackedVector3Array = c["rest"]
	var ctx := BodyFit._prepare(BodyFit.read(view.library.map_file(LOOSE[0], LOOSE[1])), c, p)
	var seen := {}
	var weld := PackedInt32Array()
	var first := PackedInt32Array()
	for i in p.size():
		var key := Vector3i((p[i] * 100000.0).round())
		if not seen.has(key):
			seen[key] = first.size()
			first.append(i)
		weld.append(seen[key])
	var links: Array[Dictionary] = []
	for r in first.size():
		links.append({})
	for t in index.size() / 3:
		for k in 3:
			links[weld[index[3 * t + k]]][weld[index[3 * t + (k + 1) % 3]]] = true
			links[weld[index[3 * t + (k + 1) % 3]]][weld[index[3 * t + k]]] = true
	var sep := PackedInt32Array()
	for r in first.size():
		var i := first[r]
		var mix := Vector3.ZERO
		for q in range(ctx["start"][i], ctx["start"][i + 1]):
			mix += rest[ctx["anchors"][ctx["anchor_of"][q]]] * ctx["weight_of"][q]
		if (p[i] - mix).dot(ctx["n0"][i]) >= SEPARATED:
			sep.append(r)
	var near := []
	for r in sep:
		near.append(_near(r, first, p, links))
	return {"first": first, "sep": sep, "near": near}


## Los vecinos de r por la malla sin salir de la bola de MARK_RADIUS, los MARK_CAP más cercanos: [ids, pesos gaussianos].
static func _near(r: int, first: PackedInt32Array, p: PackedVector3Array, links: Array[Dictionary]) -> Array:
	var center := p[first[r]]
	var seen := {r: true}
	var queue := [r]
	var found := []
	var head := 0
	while head < queue.size():
		var v: int = queue[head]
		head += 1
		found.append([center.distance_squared_to(p[first[v]]), v])
		for u: int in links[v]:
			if not seen.has(u):
				seen[u] = true
				if center.distance_squared_to(p[first[u]]) < MARK_RADIUS * MARK_RADIUS:
					queue.append(u)
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	found.resize(mini(found.size(), MARK_CAP))
	var s2 := 2.0 * (MARK_RADIUS * 0.5) * (MARK_RADIUS * 0.5)
	var ids := PackedInt32Array()
	var w := PackedFloat32Array()
	var total := 0.0
	for e: Array in found:
		ids.append(e[1])
		w.append(exp(-e[0] / s2))
		total += w[w.size() - 1]
	for x in w.size():
		w[x] /= total
	return [ids, w]


## La marca: rms de |desplazamiento − su media gaussiana| en la tela separada.
static func _mark(d: PackedVector3Array, mark: Dictionary) -> float:
	var first: PackedInt32Array = mark["first"]
	var sep: PackedInt32Array = mark["sep"]
	var total := 0.0
	for x in sep.size():
		var ids: PackedInt32Array = mark["near"][x][0]
		var w: PackedFloat32Array = mark["near"][x][1]
		var mean := Vector3.ZERO
		for k in ids.size():
			mean += d[first[ids[k]]] * w[k]
		total += (d[first[sep[x]]] - mean).length_squared()
	return sqrt(total / maxi(sep.size(), 1))


## Desplazamiento del cuerpo (soldado) con los valores values.
func _body_delta(values: Dictionary) -> PackedVector3Array:
	var weights := ShapeWeights.weights(values, c["names"], neutrals)
	var rest: PackedVector3Array = c["rest"]
	var d := PackedVector3Array()
	d.resize(rest.size())
	for s in (c["names"] as PackedStringArray).size():
		var w: float = weights.get(c["names"][s], 0.0)
		if w != 0.0:
			var ids: PackedInt32Array = c["moved_ids"][s]
			var pos: PackedVector3Array = c["moved_pos"][s]
			for x in ids.size():
				d[ids[x]] += (pos[x] - rest[ids[x]]) * w
	return d


var _cand_start: PackedInt32Array
var _cand: PackedInt32Array


## Caras candidatas de cada vértice del tronco de la prenda: las de los 4 soldados de la piel más cercanos en reposo.
func _pen_setup(p: PackedVector3Array) -> void:
	var rest: PackedVector3Array = c["rest"]
	var cell := 0.02
	var grid := {}
	for r in rest.size():
		var key := Vector3i((rest[r] / cell).floor())
		if not grid.has(key):
			grid[key] = PackedInt32Array()
		grid[key].append(r)
	_cand_start = PackedInt32Array([0])
	_cand = PackedInt32Array()
	for i in p.size():
		if _in_trunk(p[i]):
			var base := Vector3i((p[i] / cell).floor())
			var found := []
			for ring in 6:
				for dx in range(-ring, ring + 1):
					for dy in range(-ring, ring + 1):
						for dz in range(-ring, ring + 1):
							if maxi(absi(dx), maxi(absi(dy), absi(dz))) == ring:
								for r: int in grid.get(base + Vector3i(dx, dy, dz), PackedInt32Array()):
									found.append([p[i].distance_squared_to(rest[r]), r])
				if found.size() >= 4:
					found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
					if sqrt(found[3][0]) <= ring * cell:
						break
			var seen := {}
			for e: Array in found.slice(0, 4):
				for k in range(c["adj_start"][e[1]], c["adj_start"][e[1] + 1]):
					if not seen.has(c["adj_faces"][k]):
						seen[c["adj_faces"][k]] = true
						_cand.append(c["adj_faces"][k])
		_cand_start.append(_cand.size())


static func _in_trunk(q: Vector3) -> bool:
	return absf(q.x) < 0.14 and q.y > 0.8 and q.y < 1.45


## Lo más que entra en la piel (m) un vértice del tronco de la prenda p + gd en el cuerpo rest + dbody.
func _trunk_pen(dbody: PackedVector3Array, p: PackedVector3Array, gd: PackedVector3Array) -> float:
	var body: PackedVector3Array = (c["rest"] as PackedVector3Array).duplicate()
	for r in body.size():
		body[r] += dbody[r]
	var faces: PackedInt32Array = c["faces"]
	var worst := 0.0
	for i in p.size():
		var q := p[i] + gd[i]
		var signed := INF
		for k in range(_cand_start[i], _cand_start[i + 1]):
			var f := _cand[k]
			var a := body[faces[3 * f]]
			var b := body[faces[3 * f + 1]]
			var d := body[faces[3 * f + 2]]
			var cp := _closest(q, a, b, d)
			if q.distance_to(cp) < absf(signed):
				var n: Vector3 = (b - a).cross(d - a).normalized() * c["sign"]
				signed = q.distance_to(cp) * (1.0 if (q - cp).dot(n) >= 0.0 else -1.0)
		if signed < 0.0:
			worst = maxf(worst, -signed)
	return worst


## Punto más cercano a p en el triángulo abc (Ericson, Real-Time Collision Detection 5.1.5).
static func _closest(p: Vector3, a: Vector3, b: Vector3, c2: Vector3) -> Vector3:
	var ab := b - a
	var ac := c2 - a
	var ap := p - a
	var d1 := ab.dot(ap)
	var d2 := ac.dot(ap)
	if d1 <= 0.0 and d2 <= 0.0:
		return a
	var bp := p - b
	var d3 := ab.dot(bp)
	var d4 := ac.dot(bp)
	if d3 >= 0.0 and d4 <= d3:
		return b
	var vc := d1 * d4 - d3 * d2
	if vc <= 0.0 and d1 >= 0.0 and d3 <= 0.0:
		return a + ab * (d1 / (d1 - d3))
	var cp := p - c2
	var d5 := ab.dot(cp)
	var d6 := ac.dot(cp)
	if d6 >= 0.0 and d5 <= d6:
		return c2
	var vb := d5 * d2 - d1 * d6
	if vb <= 0.0 and d2 >= 0.0 and d6 <= 0.0:
		return a + ac * (d2 / (d2 - d6))
	var va := d3 * d6 - d5 * d4
	if va <= 0.0 and (d4 - d3) >= 0.0 and (d5 - d6) >= 0.0:
		return b + (c2 - b) * ((d4 - d3) / ((d4 - d3) + (d5 - d6)))
	var denom := 1.0 / (va + vb + vc)
	return a + ab * (vb * denom) + ac * (vc * denom)


# ---------------- 2) ceñidas y 3) mixta ----------------
func _check_tight() -> void:
	for pair: Array in TIGHT:
		var fits := _fit_both(pair)
		var worst := _max_diff(fits["hoy"], fits["nuevo"], fits["p"])
		var field: Variant = view.library.piece(pair[0], pair[1]).get("holgura")
		check("ceñidas: %s, las mismas formas que sin holgura (≤ %.2f mm%s)" % [pair[1], SAME_MM,
			"" if field == null else "; «holgura»: %s" % field], worst * 1000.0 <= SAME_MM, "%.4f mm" % (worst * 1000.0))


func _check_mixed() -> void:
	var fits := _fit_both(MIXED)
	var p: PackedVector3Array = fits["p"]
	var trunk := PackedInt32Array()
	var sleeves := PackedInt32Array()
	for i in p.size():
		if _in_trunk(p[i]):
			trunk.append(i)
		elif absf(p[i].x) > 0.3:
			sleeves.append(i)
	var worst := _max_diff(fits["hoy"], fits["nuevo"], p, trunk)
	check("%s: el tronco (%d vértices), las mismas formas que sin holgura (≤ %.2f mm)" % [MIXED[1], trunk.size(),
		SAME_MM], not trunk.is_empty() and worst * 1000.0 <= SAME_MM, "%.4f mm" % (worst * 1000.0))
	var a := _garment_delta(fits["hoy"], bodies["todo al máximo"], p)
	var b := _garment_delta(fits["nuevo"], bodies["todo al máximo"], p)
	var moved := 0.0
	for i in sleeves:
		moved = maxf(moved, a[i].distance_to(b[i]))
	print("MEDIDA D22b %s: las mangas (%d vértices) cambian hasta %.1f mm con todo al máximo" % [MIXED[1],
		sleeves.size(), moved * 1000])
	check("%s: las mangas sueltas cambian (≥ %.1f mm con todo al máximo)" % [MIXED[1], SLEEVE_MIN_MM],
		moved * 1000.0 >= SLEEVE_MIN_MM, "%.1f mm" % (moved * 1000.0))


# ---------------- 4) el campo «holgura» ----------------
func _check_field() -> void:
	var card: Dictionary = view.library.piece(LOOSE[0], LOOSE[1])
	var folder: String = view.library.packs[LOOSE[0]]["carpeta"]
	check("«holgura»: false vale", view.library._check_piece(card.merged({"holgura": false}, true), folder, {}) == "")
	check("«holgura» que no es true ni false rechaza la pieza", view.library._check_piece(card.merged({"holgura": 0},
		true), folder, {}) != "")
	var no_map := card.duplicate(true)
	no_map.erase("mapa")
	check("«holgura» sin «mapa» rechaza la pieza", view.library._check_piece(no_map.merged({"holgura": true}, true),
		folder, {}) != "")
	var key: String = LOOSE[0] + "/" + LOOSE[1]
	var shapes := {}
	for field: Variant in [null, false]:
		for item: Dictionary in view.library.packs[LOOSE[0]]["datos"]["piezas"]:
			if item["id"] == LOOSE[1]:
				if field == null:
					item.erase("holgura")
				else:
					item["holgura"] = field
		view.set_piece(LOOSE[0], LOOSE[1], true)
		shapes[field] = _shapes(view.pieces[key].mesh)
		view.set_piece(LOOSE[0], LOOSE[1], false)
	for item: Dictionary in view.library.packs[LOOSE[0]]["datos"]["piezas"]:
		if item["id"] == LOOSE[1]:
			item.erase("holgura")
	var fits := _fit_both(LOOSE)
	var p: PackedVector3Array = fits["p"]
	var off := _max_diff(_only(shapes[false], fits["hoy"]), fits["hoy"], p)
	var auto := _max_diff(_only(shapes[null], fits["hoy"].merged(fits["nuevo"])), fits["nuevo"], p)
	check("BodyView: la sudadera con «holgura»: false, sin holgura (≤ %.2f mm)" % SAME_MM, off * 1000.0 <= SAME_MM,
		"%.4f mm" % (off * 1000.0))
	check("BodyView: sin «holgura», con holgura (≤ %.2f mm)" % SAME_MM, auto * 1000.0 <= SAME_MM,
		"%.4f mm" % (auto * 1000.0))


## Las formas de shapes que están en names (las calculadas; quita las que añade BodyView después).
static func _only(shapes: Dictionary, names: Dictionary) -> Dictionary:
	var out := {}
	for name: String in shapes:
		if names.has(name):
			out[name] = shapes[name]
	return out


# ---------------- 6) tiempo ----------------
func _check_time() -> void:
	BodyFit.max_threads = TIME_THREADS
	for pair: Array in TIMED:
		var mesh := BodyPiece.attach(view.library.load_piece(pair[0], pair[1]), species.skeleton)
		var map := BodyFit.read(view.library.map_file(pair[0], pair[1]))
		var times := {}
		for loose: bool in [false, true]:
			var runs := []
			for run in 3:
				var copy := MeshInstance3D.new()
				copy.mesh = mesh.mesh
				var t0 := Time.get_ticks_usec()
				BodyFit.fit(copy, species.mesh, map, species.folder, loose)
				runs.append((Time.get_ticks_usec() - t0) / 1e6)
				copy.free()
			runs.sort()
			times[loose] = runs[1]
		mesh.free()
		var extra: float = times[true] - times[false]
		print("MEDIDA D22b tiempo de ponerse %s (%d hilos, mediana de 3): %.3f s sin holgura, %.3f s con ella (+%.3f s)" % [
			pair[1], TIME_THREADS, times[false], times[true], extra])
		check("%s: la holgura tarda ≤ %.1f s más" % [pair[1], FIT_MAX_S], extra <= FIT_MAX_S, "+%.3f s" % extra)
	BodyFit.max_threads = -1
