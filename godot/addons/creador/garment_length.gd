class_name GarmentLength
extends RefCounted
## M15 (ruta/pasos/M15_largo_prendas.md): largo de manga, pernera y falda de una prenda que sigue al cuerpo. Sin interfaz.
## La prenda declara en pack.json qué largos admite: «largos»: ["manga", "pernera"] (o "falda"; sin él, ninguno).
## Cada largo es un valor de 0 (lo más corto, SHORTEST) a 1 (el largo de la prenda: no se corta nada, malla idéntica).
## Se mide en la malla en reposo, sin formas, en metros:
## - manga: a lo largo del brazo (cabeza de UpperArm → cabeza de Hand), en los vértices cuyo hueso principal es del brazo;
## - pernera y falda (el mismo corte): bajando desde la altura de las caderas (cabeza de UpperLeg), en los demás.
## Acortar recorta la malla por esa medida: los triángulos que cruzan el corte se parten justo en él (borde recto),
## con posiciones, normales, UV, tangentes, pesos y formas interpolados; el color por vértice (zonas) es el del lado
## que se queda. Nada se estira.
## M71b (ruta/pasos/M71b_alargar_prenda.md): de 1 a MAX_VALUE (2) el largo pasa del de la prenda: a 2 llega al final
## (manga: la muñeca, cabeza de Hand; pernera y falda: el tobillo, altura de la cabeza de Foot). Como al alargar un
## patrón por su línea de alargar: la prenda se parte a HEM_KEEP de su final, el final (puño o bajo, con su grosor)
## baja entero hasta el destino y el hueco se llena con anillos cada RING_STEP. Manga y pernera bajan por el eje del
## miembro y cada vértice se coloca sobre la piel con la holgura que tenía (mínimo MIN_GAP); la falda baja recta y
## solo se aparta de la piel si queda a menos de MIN_GAP. Pesos y formas, los de la piel más cercana (en los anillos,
## mezclados con los del corte para no dar un salto); UV, zonas, normales y tangente, los del corte.
## M71a (ruta/pasos/M71a_dobladillo.md): con dobladillo, la prenda cortada lleva además la cara de dentro de la tela
## a menos de HEM_WIDTH del corte (la misma tela con las caras al revés, en el mismo sitio: no entra en la piel).
## La piel que la prenda deja de tapar vuelve a verse: trim_mask borra de su máscara (12.1b) los triángulos del cuerpo
## con algún vértice a menos de SKIN_MARGIN del corte o más allá (M14 usa esa máscara: no borra piel a la vista).
## Uso:
##   var fields := GarmentLength.fields(piece.mesh.surface_get_arrays(0), piece.skin, skeleton, joints, ["manga"])
##   var cuts := GarmentLength.cuts(fields, {"manga": 0.4})        # {"manga": metros} (vacío: nada que cortar)
##   piece.mesh = GarmentLength.trim(full_mesh, fields, cuts, hem)  # la misma malla si no se corta nada
##   var longer := GarmentLength.extensions(fields, {"falda": 1.5}, joints)  # {"falda": metros} (vacío: nada)
##   var body := {"mesh": body.mesh, "skin": body.skin, "skeleton": skeleton, "joints": joints}
##   var long_mesh := GarmentLength.extend(full_mesh, piece.skin, fields, longer, body)  # la misma si no alarga
##   var body := GarmentLength.fields(body_arrays, body.skin, skeleton, joints, ["manga"])
##   var mask := GarmentLength.trim_mask(image, body_arrays[Mesh.ARRAY_TEX_UV], body_arrays[Mesh.ARRAY_INDEX], body, cuts)

const MeshBaker := preload("mesh_baker.gd")  # M71b: las formas del cuerpo

const KINDS := ["manga", "pernera", "falda"]
const FIELD := {"manga": "manga", "pernera": "bajo", "falda": "bajo"}  # pernera y falda: el mismo corte
const SHORTEST := {"manga": 0.06, "bajo": 0.13}  # PROVISIONAL (M15): metros desde el hombro / bajo las caderas; ficha §6
const SKIN_MARGIN := 0.02  # PROVISIONAL (M15): metros de piel bajo el borde que vuelven a verse; ficha §6
const HEM_WIDTH := 0.03  # PROVISIONAL (M71a): metros de dobladillo (cara de dentro) desde el corte; ficha §6
const NO_CUT := -1000.0  # medida de los vértices que ese corte no toca
const INSIDE := 0.0005  # metros: un vértice que ese corte no toca queda al menos así de dentro (ver _over)
const ARMS := ["UpperArm", "LowerArm", "Hand", "Thumb", "Index", "Middle", "Ring", "Little"]  # tras Left/Right
const LEGS := ["UpperLeg", "LowerLeg", "Foot", "Toes"]  # M71b, tras Left/Right
const MAX_VALUE := 2.0  # M71b: el deslizador va de 0 a 2 (1 = el largo de la prenda; 2 = hasta la muñeca o el tobillo)
const HEM_KEEP := 0.03  # PROVISIONAL (M71b): metros del final de la prenda que bajan enteros (puño, bajo); ficha §6
const RING_STEP := 0.02  # PROVISIONAL (M71b): metros entre los anillos de la parte nueva; ficha §6
const MIN_GAP := 0.002  # PROVISIONAL (M71b): holgura mínima de la parte nueva sobre la piel; ficha §6


## Los largos que admite una ficha de pack.json (solo los conocidos, sin repetir; pernera y falda no van juntas).
static func kinds_of(card: Dictionary) -> Array[String]:
	var found: Array[String] = []
	var declared: Variant = card.get("largos", [])
	if typeof(declared) != TYPE_ARRAY:
		return found
	for kind: Variant in declared:
		if kind in KINDS and not kind in found and not (FIELD.get(kind) == "bajo" and found.any(
				func(other: String) -> bool: return FIELD[other] == "bajo")):
			found.append(kind)
	return found


## {corte: PackedFloat32Array} con la medida de cada vértice (NO_CUT donde ese corte no toca) y {"_" + corte: …} con
## la medida geométrica de todos (en el brazo más cercano), para partir bien las aristas del borde de la región.
## kinds: de kinds_of.
static func fields(arrays: Array, skin: Skin, skeleton: Skeleton3D, joints: Dictionary, kinds: Array) -> Dictionary:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var per := bones.size() / maxi(vertices.size(), 1)
	var arm_of := _arm_bones(skin, skeleton)  # bind → "Left"/"Right" si es del brazo
	var wanted := {}
	for kind: String in kinds:
		wanted[FIELD[kind]] = true
	var hips := _hips(joints)
	var out := {}
	for field: String in wanted:
		for name: String in [field, "_" + field]:
			var values := PackedFloat32Array()
			values.resize(vertices.size())
			values.fill(NO_CUT)
			out[name] = values
	var arms := {}  # lado → [hombro, dirección del brazo]
	for side: String in ["Left", "Right"]:
		var shoulder := _joint(joints, side + "UpperArm")
		arms[side] = [shoulder, (_joint(joints, side + "Hand") - shoulder).normalized()]
	for i in vertices.size():
		var best := i * per
		for k in range(i * per, i * per + per):
			if weights[k] > weights[best]:
				best = k
		var side: String = arm_of.get(bones[best], "")
		if out.has("manga"):
			var near := side if side != "" else ("Left" if absf(vertices[i].x - arms["Left"][0].x)
				< absf(vertices[i].x - arms["Right"][0].x) else "Right")
			out["_manga"][i] = (vertices[i] - arms[near][0]).dot(arms[near][1])
			if side != "":
				out["manga"][i] = out["_manga"][i]
		if out.has("bajo"):
			out["_bajo"][i] = hips - vertices[i].y
			if side == "":
				out["bajo"][i] = out["_bajo"][i]
	return out


## {corte: metros} de los valores del deslizador (0–1; 1 o más = sin cortar: no sale). El largo de la prenda es la
## mayor medida de sus vértices; lo más corto, SHORTEST (o el largo, si la prenda ya es más corta).
static func cuts(fields: Dictionary, values: Dictionary) -> Dictionary:
	var out := {}
	for kind: String in values:
		var field: String = FIELD.get(kind, "")
		var value: float = clampf(values[kind], 0.0, 1.0)
		if not fields.has(field) or value >= 1.0:
			continue
		var longest := _longest(fields[field])
		if longest == NO_CUT:
			continue
		var shortest := minf(SHORTEST[field], longest)
		out[field] = lerpf(shortest, longest, value)
	return out


## La malla recortada (superficie 0, con sus formas) o la misma `mesh` si ningún vértice pasa del corte.
## hem (M71a): con la cara de dentro de la tela junto al corte (_hem).
static func trim(mesh: ArrayMesh, fields: Dictionary, cuts: Dictionary, hem := false) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	var count: int = arrays[Mesh.ARRAY_VERTEX].size()
	var over := _over(fields, cuts, count, 0.0)
	if _longest(over) <= 0.0:
		return mesh
	var clipped := _clip(arrays[Mesh.ARRAY_INDEX], over, count)
	var kept: PackedInt32Array = clipped["kept"]
	var out_arrays := _rebuild(arrays, kept, clipped["new"], count)
	out_arrays[Mesh.ARRAY_INDEX] = clipped["index"]
	var shapes := []
	for shape: Array in mesh.surface_get_blend_shape_arrays(0):
		var rebuilt := _rebuild(shape, kept, clipped["new"], count)
		rebuilt[Mesh.ARRAY_INDEX] = null
		shapes.append(rebuilt)
	if hem:
		var near := PackedFloat32Array()  # over de la malla cortada: los vértices nuevos están en el corte (0)
		near.resize(kept.size() + clipped["new"].size())
		for i in kept.size():
			near[i] = over[kept[i]]
		_hem(out_arrays, shapes, near)
	var out := ArrayMesh.new()
	out.blend_shape_mode = mesh.blend_shape_mode
	for s in mesh.get_blend_shape_count():
		out.add_blend_shape(mesh.get_blend_shape_name(s))
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out_arrays, shapes, {},
		mesh.surface_get_format(0) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	out.surface_set_material(0, mesh.surface_get_material(0))
	out.surface_set_name(0, mesh.surface_get_name(0))
	out.resource_name = mesh.resource_name
	return out


## M71b: {largo: metros hasta donde llegar} de los valores de más de 1 (hasta MAX_VALUE): de la mayor medida de la
## prenda (1) al final del miembro (2, _farthest). No sale el largo que la prenda ya alcanza. Va por largo y no por
## corte: pernera y falda se miden igual pero se colocan distinto.
static func extensions(fields: Dictionary, values: Dictionary, joints: Dictionary) -> Dictionary:
	var out := {}
	for kind: String in values:
		var field: String = FIELD.get(kind, "")
		var value: float = clampf(values[kind], 0.0, MAX_VALUE)
		if not fields.has(field) or value <= 1.0:
			continue
		var longest := _longest(fields[field])
		var target := lerpf(longest, _farthest(field, joints), value - 1.0)
		if longest != NO_CUT and target > longest + 0.001:
			out[kind] = target
	return out


## M71b: la malla alargada (superficie 0, con sus formas) o la misma `mesh` si no hay nada que alargar. skin: el de la
## pieza (sus binds); extensions: de extensions(); body: {"mesh": ArrayMesh del cuerpo, "skin", "skeleton", "joints"}.
## Un largo cuyo corte no da lazos cerrados (borde abierto que lo cruza) no se alarga y se avisa.
static func extend(mesh: ArrayMesh, skin: Skin, fields: Dictionary, extensions: Dictionary, body: Dictionary) -> ArrayMesh:
	var levels := {}  # corte → {"kind", "cut": medida donde se parte, "shift": metros que baja}
	for kind: String in extensions:
		var longest := _longest(fields[FIELD[kind]])
		levels[FIELD[kind]] = {"kind": kind, "cut": longest - HEM_KEEP, "shift": extensions[kind] - longest}
	if levels.is_empty():
		return mesh
	var arrays := mesh.surface_get_arrays(0)
	var count: int = arrays[Mesh.ARRAY_VERTEX].size()
	var cuts := {}
	for field: String in levels:
		cuts[field] = levels[field]["cut"]
	var over := _over(fields, cuts, count, 0.0)
	var under := PackedFloat32Array()
	under.resize(count)
	for i in count:
		over[i] = over[i] if over[i] != 0.0 else -0.000001  # nada justo en el corte: cada arista que lo cruza se parte
		under[i] = -over[i]
	var upper := _clip(arrays[Mesh.ARRAY_INDEX], over, count)  # lo que se queda
	var lower := _clip(arrays[Mesh.ARRAY_INDEX], under, count)  # el final, que baja
	var edges := _cut_edges(upper)
	var open := _open_fields(arrays[Mesh.ARRAY_VERTEX], upper, edges, fields, levels)
	if not open.is_empty():
		var rest := extensions.duplicate()
		for field: String in open:
			push_warning("largo: el corte de «%s» no da un borde cerrado (no se alarga)" % levels[field]["kind"])
			rest.erase(levels[field]["kind"])
		return extend(mesh, skin, fields, rest, body)
	var ctx := _context(body, skin, levels.values().map(func(level: Dictionary) -> String: return level["kind"]))
	var plan := _plan(ctx, arrays, upper, lower, fields, levels)
	var parts := [_rebuild(arrays, upper["kept"], upper["new"], count), _rebuild(arrays, lower["kept"], lower["new"], count)]
	var shapes := _extend_shapes(mesh, ctx, plan, upper, lower, count, parts)
	var out_arrays := _extend_arrays(parts, ctx, plan, arrays[Mesh.ARRAY_BONES].size() / count)
	out_arrays[Mesh.ARRAY_INDEX] = _extend_index(upper, lower, edges, plan)
	var out := ArrayMesh.new()
	out.blend_shape_mode = mesh.blend_shape_mode
	for s in mesh.get_blend_shape_count():
		out.add_blend_shape(mesh.get_blend_shape_name(s))
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out_arrays, shapes, {},
		mesh.surface_get_format(0) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	out.surface_set_material(0, mesh.surface_get_material(0))
	out.surface_set_name(0, mesh.surface_get_name(0))
	out.resource_name = mesh.resource_name
	return out


## Copia de la máscara (Image RGBA, A = oculta) sin los triángulos del cuerpo que tienen algún vértice a menos de
## SKIN_MARGIN del corte o más allá. body_fields: fields() del cuerpo. La misma imagen si no hay cortes.
static func trim_mask(image: Image, uvs: PackedVector2Array, index: PackedInt32Array, body_fields: Dictionary,
		cuts: Dictionary) -> Image:
	if image == null or cuts.is_empty():
		return image
	var shown := _over(body_fields, cuts, uvs.size(), SKIN_MARGIN)
	var out := image.duplicate() as Image
	out.convert(Image.FORMAT_RGBA8)
	var size := out.get_size()
	var data := out.get_data()
	for t in range(0, index.size(), 3):
		if shown[index[t]] > 0.0 or shown[index[t + 1]] > 0.0 or shown[index[t + 2]] > 0.0:
			_clear_triangle(data, size, uvs[index[t]] * Vector2(size), uvs[index[t + 1]] * Vector2(size),
				uvs[index[t + 2]] * Vector2(size))
	return Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGBA8, data)


## M71a: añade a la malla cortada (arrays y sus formas) la cara de dentro de la tela a menos de HEM_WIDTH del corte:
## la misma franja (recortada con _clip, solo en los triángulos que la tocan) con el orden de vértices invertido, las
## normales al revés y el signo de la tangente cambiado. over: el de cada vértice de la malla cortada (≤ 0).
static func _hem(arrays: Array, shapes: Array, over: PackedFloat32Array) -> void:
	var count := over.size()
	var band := PackedFloat32Array()  # ≤ 0 dentro de la franja
	band.resize(count)
	for i in count:
		band[i] = -(over[i] + HEM_WIDTH)
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var touching := PackedInt32Array()
	for t in range(0, index.size(), 3):
		if band[index[t]] <= 0.0 or band[index[t + 1]] <= 0.0 or band[index[t + 2]] <= 0.0:
			touching.append_array([index[t], index[t + 1], index[t + 2]])
	var clipped := _clip(touching, band, count)
	var kept: PackedInt32Array = clipped["kept"]
	_append_flipped(arrays, _rebuild(arrays, kept, clipped["new"], count))
	for shape: Array in shapes:
		_append_flipped(shape, _rebuild(shape, kept, clipped["new"], count))
	var faces: PackedInt32Array = clipped["index"]
	for t in range(0, faces.size(), 3):
		index.append_array([count + faces[t], count + faces[t + 2], count + faces[t + 1]])
	arrays[Mesh.ARRAY_INDEX] = index


## Pone detrás de arrays los vértices de band, con normales al revés y el signo de la tangente cambiado.
static func _append_flipped(arrays: Array, band: Array) -> void:
	for slot in Mesh.ARRAY_MAX:
		if slot == Mesh.ARRAY_INDEX or arrays[slot] == null or arrays[slot].size() == 0:
			continue
		var values: Variant = band[slot]
		if slot == Mesh.ARRAY_NORMAL:
			values = Transform3D(Basis.from_scale(-Vector3.ONE), Vector3.ZERO) * values  # todas de una vez (rápido)
		elif slot == Mesh.ARRAY_TANGENT:
			for i in range(3, values.size(), 4):
				values[i] = -values[i]
		var merged: Variant = arrays[slot]
		merged.append_array(values)
		arrays[slot] = merged


## M71b: hasta dónde llega el largo a 2 (media de los dos lados): manga, del hombro a la muñeca (cabeza de Hand);
## bajo, de las caderas a la altura del tobillo (cabeza de Foot).
static func _farthest(field: String, joints: Dictionary) -> float:
	var total := 0.0
	for side: String in ["Left", "Right"]:
		if field == "manga":
			total += _joint(joints, side + "UpperArm").distance_to(_joint(joints, side + "Hand"))
		else:
			total += _hips(joints) - _joint(joints, side + "Foot").y
	return total * 0.5


## M71b: las aristas del corte en la malla de arriba ([a, b, a, b…], en su numeración y en el orden de su triángulo):
## las dos puntas son vértices nuevos (cada triángulo partido tiene dos, seguidos, y la arista entre ellos es el corte).
static func _cut_edges(upper: Dictionary) -> PackedInt32Array:
	var first: int = upper["kept"].size()
	var index: PackedInt32Array = upper["index"]
	var edges := PackedInt32Array()
	for t in range(0, index.size(), 3):
		for k in 3:
			if index[t + k] >= first and index[t + (k + 1) % 3] >= first:
				edges.append_array([index[t + k], index[t + (k + 1) % 3]])
	return edges


## M71b: los cortes cuyas aristas no forman lazos cerrados (unidas por posición, por las costuras de UV): en un lazo,
## a cada punto llegan tantas aristas como salen.
static func _open_fields(vertices: PackedVector3Array, upper: Dictionary, edges: PackedInt32Array, fields: Dictionary,
		levels: Dictionary) -> Array:
	var first: int = upper["kept"].size()
	var new: Array = upper["new"]
	var balance := {}
	for e in range(0, edges.size(), 2):
		for end in 2:
			var key := _cut_key(vertices, new[edges[e + end] - first])
			balance[key] = balance.get(key, 0) + (1 if end == 0 else -1)
	var open := []
	for entry: Array in new:
		var field := _field_of(fields, levels, entry[1])
		if balance.get(_cut_key(vertices, entry), 0) != 0 and not field in open:
			open.append(field)
	return open


static func _cut_key(vertices: PackedVector3Array, entry: Array) -> Vector3i:
	return Vector3i((vertices[entry[0]].lerp(vertices[entry[1]], entry[2]) * 100000.0).round())


## M71b: el corte que baja al vértice v de la malla entera ("" si no baja).
static func _field_of(fields: Dictionary, levels: Dictionary, v: int) -> String:
	for field: String in levels:
		var value: float = fields[field][v]
		if value != NO_CUT and value > levels[field]["cut"]:
			return field
	return ""


## M71b: lo que hace falta del cuerpo: sus vértices, normales y pesos; un AStar3D (búsqueda del vértice más cercano)
## por miembro con los vértices cuyo hueso principal es de él ("manga_Left", "pernera_Right"… y "falda", las dos
## piernas); "binds": bind del cuerpo → bind de la pieza (por hueso; −1 si la pieza no lo tiene); "axes": cuánto se
## mueve un vértice por metro de medida; y las formas del cuerpo (MeshBaker).
static func _context(body: Dictionary, skin: Skin, kinds: Array) -> Dictionary:
	var arrays: Array = (body["mesh"] as ArrayMesh).surface_get_arrays(0)
	var skeleton: Skeleton3D = body["skeleton"]
	var body_skin: Skin = body["skin"]
	var joints: Dictionary = body["joints"]
	var ctx := {"vertices": arrays[Mesh.ARRAY_VERTEX], "normals": arrays[Mesh.ARRAY_NORMAL], "joints": joints,
		"bones": arrays[Mesh.ARRAY_BONES], "weights": arrays[Mesh.ARRAY_WEIGHTS], "sets": {}, "axes": {}}
	var piece_binds := {}
	for i in skin.get_bind_count():
		piece_binds[_bind_bone(skin, i, skeleton)] = i
	var binds := PackedInt32Array()
	var limbs := PackedStringArray()  # bind del cuerpo → "manga_Left", "pernera_Right"… o ""
	for j in body_skin.get_bind_count():
		var bone := _bind_bone(body_skin, j, skeleton)
		binds.append(piece_binds.get(bone, -1))
		limbs.append(_limb_of(skeleton.get_bone_name(bone)) if bone >= 0 else "")
	ctx["binds"] = binds
	for side: String in ["Left", "Right"]:
		var arm := _joint(joints, side + "UpperArm")
		ctx["axes"]["manga_" + side] = (_joint(joints, side + "Hand") - arm).normalized()
		var leg := (_joint(joints, side + "Foot") - _joint(joints, side + "UpperLeg")).normalized()
		ctx["axes"]["pernera_" + side] = leg / maxf(-leg.y, 0.1)  # la medida del bajo es vertical
	ctx["axes"]["falda"] = Vector3.DOWN
	var wanted := {}
	for kind: String in kinds:
		for group: String in (["falda"] if kind == "falda" else [kind + "_Left", kind + "_Right"]):
			wanted[group] = AStar3D.new()
	var bones: PackedInt32Array = ctx["bones"]
	var weights: PackedFloat32Array = ctx["weights"]
	var vertices: PackedVector3Array = ctx["vertices"]
	var per := bones.size() / maxi(vertices.size(), 1)
	for v in vertices.size():
		var best := v * per
		for k in range(v * per, v * per + per):
			if weights[k] > weights[best]:
				best = k
		var limb := limbs[bones[best]]
		for group: String in [limb, "falda" if limb.begins_with("pernera") else ""]:
			if wanted.has(group):
				wanted[group].add_point(v, vertices[v])
	ctx["sets"] = wanted
	ctx["kept"] = MeshBaker.kept_shapes(body["mesh"])
	ctx["shape_of"] = {}  # nombre → forma del cuerpo
	for s in (body["mesh"] as ArrayMesh).get_blend_shape_count():
		ctx["shape_of"][String((body["mesh"] as ArrayMesh).get_blend_shape_name(s))] = s
	if ctx["kept"].is_empty():  # sin la copia de M21: de la malla (todas a la vez)
		ctx["dense"] = (body["mesh"] as ArrayMesh).surface_get_blend_shape_arrays(0)
	return ctx


static func _bind_bone(skin: Skin, i: int, skeleton: Skeleton3D) -> int:
	var bone := skin.get_bind_bone(i)
	return bone if bone >= 0 else skeleton.find_bone(skin.get_bind_name(i))


## M71b: "manga_Left", "pernera_Right"… del hueso (o "" si no es de un brazo ni de una pierna).
static func _limb_of(bone_name: String) -> String:
	for side: String in ["Left", "Right"]:
		var part := bone_name.trim_prefix(side)
		if bone_name.begins_with(side) and ARMS.any(func(arm: String) -> bool: return part.begins_with(arm)):
			return "manga_" + side
		if bone_name.begins_with(side) and LEGS.any(func(leg: String) -> bool: return part.begins_with(leg)):
			return "pernera_" + side
	return ""


## M71b: dónde va cada vértice que baja. "low": [posición, piel] de cada vértice de la malla de abajo (los nuevos del
## corte, como el final de su columna); "ring": los de los anillos (steps − 1 por vértice del corte, de arriba abajo)
## con "from" (su vértice del corte, en la malla de arriba) y "blend" (0 arriba → 1 abajo).
static func _plan(ctx: Dictionary, arrays: Array, upper: Dictionary, lower: Dictionary, fields: Dictionary,
		levels: Dictionary) -> Dictionary:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var longest := 0.0
	for field: String in levels:
		longest = maxf(longest, levels[field]["shift"])
	var steps := maxi(1, ceili(longest / RING_STEP))
	var first_low: int = lower["kept"].size()
	var low_pos := PackedVector3Array()
	var low_skin := PackedInt32Array()
	low_pos.resize(first_low + lower["new"].size())
	low_skin.resize(first_low + lower["new"].size())
	for i in first_low:
		var v: int = lower["kept"][i]
		var level: Dictionary = levels[_field_of(fields, levels, v)]
		var placed := _place(ctx, level["kind"], vertices[v], level["shift"], _gap(ctx, level["kind"], vertices[v]))
		low_pos[i] = placed[0]
		low_skin[i] = placed[1]
	var twins := {}  # Vector2i(vértice de arriba, vértice de abajo) → su vértice nuevo en la malla de abajo
	for j in lower["new"].size():
		twins[Vector2i(lower["new"][j][1], lower["new"][j][0])] = first_low + j
	var first_up: int = upper["kept"].size()
	var twin := PackedInt32Array()
	var ring_pos := PackedVector3Array()
	var ring_skin := PackedInt32Array()
	var from := PackedInt32Array()
	var blend := PackedFloat32Array()
	for j in upper["new"].size():
		var entry: Array = upper["new"][j]
		var level: Dictionary = levels[_field_of(fields, levels, entry[1])]
		var p := vertices[entry[0]].lerp(vertices[entry[1]], entry[2])
		var gap := _gap(ctx, level["kind"], p)
		twin.append(twins[Vector2i(entry[0], entry[1])])
		for k in range(1, steps + 1):
			var placed := _place(ctx, level["kind"], p, level["shift"] * k / steps, gap)
			if k == steps:
				low_pos[twin[j]] = placed[0]
				low_skin[twin[j]] = placed[1]
			else:
				ring_pos.append(placed[0])
				ring_skin.append(placed[1])
				from.append(first_up + j)
				blend.append(float(k) / steps)
	return {"steps": steps, "low_pos": low_pos, "low_skin": low_skin, "twin": twin, "ring_pos": ring_pos,
		"ring_skin": ring_skin, "from": from, "blend": blend}


## M71b: la holgura sobre la piel de un vértice de manga o pernera (al menos MIN_GAP; en la falda no se usa).
static func _gap(ctx: Dictionary, kind: String, p: Vector3) -> float:
	if kind == "falda":
		return MIN_GAP
	var s: int = ctx["sets"][kind + "_" + _side(ctx, kind, p)].get_closest_point(p)
	return MIN_GAP if s < 0 else maxf((p - ctx["vertices"][s]).dot(ctx["normals"][s]), MIN_GAP)


## M71b: [posición, vértice de piel más cercano] de p bajado `shift` metros de medida. Manga y pernera: por el eje del
## miembro y luego, por la normal de la piel más cercana, a `gap` de ella (dos pasadas: la más cercana cambia al
## moverse). Falda: recta hacia abajo, y fuera de la piel si queda a menos de MIN_GAP.
static func _place(ctx: Dictionary, kind: String, p: Vector3, shift: float, gap: float) -> Array:
	var group := "falda" if kind == "falda" else kind + "_" + _side(ctx, kind, p)
	var finder: AStar3D = ctx["sets"][group]
	var vertices: PackedVector3Array = ctx["vertices"]
	var normals: PackedVector3Array = ctx["normals"]
	var q: Vector3 = p + ctx["axes"][group] * shift
	var s := -1
	for _pass in (1 if kind == "falda" else 2):
		s = finder.get_closest_point(q)
		if s < 0:
			break
		var height := (q - vertices[s]).dot(normals[s])
		if kind != "falda" or height < MIN_GAP:
			q += normals[s] * ((gap if kind != "falda" else MIN_GAP) - height)
	return [q, s]


## M71b: "Left" o "Right": el lado del miembro más cercano (por la X de su articulación de arriba).
static func _side(ctx: Dictionary, kind: String, p: Vector3) -> String:
	var top := "UpperArm" if kind == "manga" else "UpperLeg"
	return "Left" if absf(p.x - _joint(ctx["joints"], "Left" + top).x) < absf(p.x - _joint(ctx["joints"],
		"Right" + top).x) else "Right"


## M71b: los arrays por vértice de la malla alargada: los de arriba, los de abajo (en su sitio nuevo y con los pesos de
## su piel) y los de los anillos (lo del corte; pesos mezclados del corte a la piel). parts: [arriba, abajo] (_rebuild).
static func _extend_arrays(parts: Array, ctx: Dictionary, plan: Dictionary, per: int) -> Array:
	var up: Array = parts[0]
	var low: Array = parts[1].duplicate()
	low[Mesh.ARRAY_VERTEX] = plan["low_pos"]
	var bones: PackedInt32Array = (low[Mesh.ARRAY_BONES] as PackedInt32Array).duplicate()
	var weights: PackedFloat32Array = (low[Mesh.ARRAY_WEIGHTS] as PackedFloat32Array).duplicate()
	var low_skin: PackedInt32Array = plan["low_skin"]
	for i in low_skin.size():
		var own := [bones.slice(i * per, i * per + per), weights.slice(i * per, i * per + per)]
		var mixed := _blend_weights(own, _skin_weights(ctx, low_skin[i], per), 1.0, per)
		for k in per:
			bones[i * per + k] = mixed[0][k]
			weights[i * per + k] = mixed[1][k]
	var up_bones: PackedInt32Array = up[Mesh.ARRAY_BONES]
	var up_weights: PackedFloat32Array = up[Mesh.ARRAY_WEIGHTS]
	var from: PackedInt32Array = plan["from"]
	var ring_skin: PackedInt32Array = plan["ring_skin"]
	var blend: PackedFloat32Array = plan["blend"]
	var ring_bones := PackedInt32Array()
	var ring_weights := PackedFloat32Array()
	for r in from.size():
		var u := from[r]
		var mixed := _blend_weights([up_bones.slice(u * per, u * per + per), up_weights.slice(u * per, u * per + per)],
			_skin_weights(ctx, ring_skin[r], per), blend[r], per)
		ring_bones.append_array(mixed[0])
		ring_weights.append_array(mixed[1])
	bones.append_array(ring_bones)
	weights.append_array(ring_weights)
	low[Mesh.ARRAY_BONES] = bones
	low[Mesh.ARRAY_WEIGHTS] = weights
	var count: int = (up[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var out := up.duplicate()
	for slot in Mesh.ARRAY_MAX:
		if slot == Mesh.ARRAY_INDEX or up[slot] == null or up[slot].size() == 0:
			continue
		var merged: Variant = up[slot].duplicate()
		merged.append_array(low[slot])  # pesos: ya con los de los anillos detrás
		if slot == Mesh.ARRAY_VERTEX:
			merged.append_array(plan["ring_pos"])
		elif slot != Mesh.ARRAY_BONES and slot != Mesh.ARRAY_WEIGHTS:
			merged.append_array(_gather(up[slot], up[slot].size() / count, from))
		out[slot] = merged
	return out


## M71b: los índices de la malla alargada: arriba, abajo y, por cada arista del corte (a → b en su triángulo), una
## tira de dos triángulos por anillo con el orden de la tela (b, a, a', …: las caras miran al mismo lado).
static func _extend_index(upper: Dictionary, lower: Dictionary, edges: PackedInt32Array, plan: Dictionary) -> PackedInt32Array:
	var first_up: int = upper["kept"].size()
	var n_up: int = first_up + upper["new"].size()
	var n_low: int = lower["kept"].size() + lower["new"].size()
	var steps: int = plan["steps"]
	var index: PackedInt32Array = (upper["index"] as PackedInt32Array).duplicate()
	for v: int in lower["index"]:
		index.append(n_up + v)
	for e in range(0, edges.size(), 2):
		var a := edges[e] - first_up
		var b := edges[e + 1] - first_up
		for k in steps:
			var a0 := _column(a, k, first_up, n_up, n_low, steps, plan["twin"])
			var b0 := _column(b, k, first_up, n_up, n_low, steps, plan["twin"])
			var a1 := _column(a, k + 1, first_up, n_up, n_low, steps, plan["twin"])
			var b1 := _column(b, k + 1, first_up, n_up, n_low, steps, plan["twin"])
			index.append_array([b0, a0, a1, b0, a1, b1])
	return index


## M71b: el vértice k (0 = el corte arriba, steps = su copia abajo) de la columna del vértice del corte j.
static func _column(j: int, k: int, first_up: int, n_up: int, n_low: int, steps: int, twin: PackedInt32Array) -> int:
	if k == 0:
		return first_up + j
	if k == steps:
		return n_up + twin[j]
	return n_up + n_low + j * (steps - 1) + k - 1


## M71b: las formas de la malla alargada (una tarea por forma, en paralelo). Las de arriba como estaban; abajo y en los
## anillos, en el sitio nuevo con el desplazamiento de la piel más cercana en la forma del cuerpo del mismo nombre
## (en los anillos, mezclado desde el del corte; si el cuerpo no la tiene, el del propio vértice o del corte).
static func _extend_shapes(mesh: ArrayMesh, ctx: Dictionary, plan: Dictionary, upper: Dictionary, lower: Dictionary,
		count: int, parts: Array) -> Array:
	var skins := {}  # vértice de piel → su sitio en `near`
	var near := PackedInt32Array()
	for list: PackedInt32Array in [plan["low_skin"], plan["ring_skin"]]:
		for s in list:
			if s >= 0 and not skins.has(s):
				skins[s] = near.size()
				near.append(s)
	var sources := mesh.surface_get_blend_shape_arrays(0)
	var jobs: Array[Dictionary] = []
	for s in sources.size():
		jobs.append({"shape": sources[s], "body": ctx["shape_of"].get(String(mesh.get_blend_shape_name(s)), -1)})
	var task := WorkerThreadPool.add_group_task(func(s: int) -> void:
		jobs[s]["out"] = _extend_shape(jobs[s], ctx, plan, upper, lower, count, parts, [skins, near]),
		jobs.size(), -1, true)
	WorkerThreadPool.wait_for_group_task_completion(task)
	return jobs.map(func(job: Dictionary) -> Array: return job["out"])


## M71b: una forma de la malla alargada (ver _extend_shapes). base: [arrays de arriba, de abajo] sin formas;
## near: [vértice de piel → sitio, vértices de piel].
static func _extend_shape(job: Dictionary, ctx: Dictionary, plan: Dictionary, upper: Dictionary, lower: Dictionary,
		count: int, base: Array, near: Array) -> Array:
	var up := _rebuild(job["shape"], upper["kept"], upper["new"], count)
	var low := _rebuild(job["shape"], lower["kept"], lower["new"], count)
	var deltas := _skin_deltas(ctx, job["body"], near[1])
	var up_rest: PackedVector3Array = base[0][Mesh.ARRAY_VERTEX]
	var low_rest: PackedVector3Array = base[1][Mesh.ARRAY_VERTEX]
	var up_shape: PackedVector3Array = up[Mesh.ARRAY_VERTEX]
	var low_shape: PackedVector3Array = low[Mesh.ARRAY_VERTEX]
	var low_pos: PackedVector3Array = plan["low_pos"]
	var low_skin: PackedInt32Array = plan["low_skin"]
	for i in low_pos.size():
		var own := low_shape[i] - low_rest[i]
		low_shape[i] = low_pos[i] + (deltas[near[0][low_skin[i]]] if job["body"] >= 0 and low_skin[i] >= 0 else own)
	var ring_pos: PackedVector3Array = plan["ring_pos"]
	var ring_skin: PackedInt32Array = plan["ring_skin"]
	var from: PackedInt32Array = plan["from"]
	var blend: PackedFloat32Array = plan["blend"]
	var ring := PackedVector3Array()
	ring.resize(ring_pos.size())
	for r in ring_pos.size():
		var cut := up_shape[from[r]] - up_rest[from[r]]
		var skin_delta: Vector3 = deltas[near[0][ring_skin[r]]] if job["body"] >= 0 and ring_skin[r] >= 0 else cut
		ring[r] = ring_pos[r] + cut.lerp(skin_delta, blend[r])
	var out := up.duplicate()
	for slot in Mesh.ARRAY_MAX:
		if slot == Mesh.ARRAY_INDEX or up[slot] == null or up[slot].size() == 0:
			continue
		var merged: Variant = up_shape.duplicate() if slot == Mesh.ARRAY_VERTEX else up[slot].duplicate()
		merged.append_array(low_shape if slot == Mesh.ARRAY_VERTEX else low[slot])
		merged.append_array(ring if slot == Mesh.ARRAY_VERTEX else _gather(up[slot], up[slot].size()
			/ up_rest.size(), from))
		out[slot] = merged
	out[Mesh.ARRAY_INDEX] = null
	return out


## M71b: desplazamiento (forma − base) de cada vértice de piel de `near` en la forma `shape` del cuerpo (−1: ceros).
static func _skin_deltas(ctx: Dictionary, shape: int, near: PackedInt32Array) -> PackedVector3Array:
	var deltas := PackedVector3Array()
	deltas.resize(near.size())
	if shape < 0:
		return deltas
	if ctx.has("dense"):
		var moved: PackedVector3Array = ctx["dense"][shape][Mesh.ARRAY_VERTEX]
		for d in near.size():
			deltas[d] = moved[near[d]] - ctx["vertices"][near[d]]
		return deltas
	var kept: Dictionary = ctx["kept"]
	var ids: PackedInt32Array = kept["shapes"][shape][0]
	var positions: PackedVector3Array = kept["shapes"][shape][1]
	var rest: PackedVector3Array = kept["vertices"]
	for d in near.size():
		var k := ids.bsearch(near[d])
		if k < ids.size() and ids[k] == near[d]:
			deltas[d] = positions[k] - rest[near[d]]
	return deltas


## M71b: los valores (per por vértice) de los vértices `from`, en ese orden.
static func _gather(values: Variant, per: int, from: PackedInt32Array) -> Variant:
	var picked: Variant = values.slice(0, 0)
	for u in from:
		if per == 1:
			picked.append(values[u])
		else:
			picked.append_array(values.slice(u * per, u * per + per))
	return picked


## M71b: [huesos, pesos] (binds de la pieza) del vértice de piel s, o [] si s < 0 o la pieza no tiene alguno de sus huesos.
static func _skin_weights(ctx: Dictionary, s: int, per: int) -> Array:
	if s < 0:
		return []
	var bones: PackedInt32Array = ctx["bones"]
	var weights: PackedFloat32Array = ctx["weights"]
	var body_per := bones.size() / (ctx["vertices"] as PackedVector3Array).size()
	var out := [PackedInt32Array(), PackedFloat32Array()]
	for k in range(s * body_per, s * body_per + body_per):
		if weights[k] <= 0.0:
			continue
		var bind: int = ctx["binds"][bones[k]]
		if bind < 0:
			return []
		out[0].append(bind)
		out[1].append(weights[k])
	return out


## M71b: [huesos, pesos] de la mezcla de a ([huesos, pesos]) y b (con peso f; [] = solo a): los per mayores, suman 1.
static func _blend_weights(a: Array, b: Array, f: float, per: int) -> Array:
	var mixed := {}
	var share := 1.0 - f if not b.is_empty() else 1.0
	for k in a[0].size():
		mixed[a[0][k]] = mixed.get(a[0][k], 0.0) + a[1][k] * share
	if not b.is_empty():
		for k in b[0].size():
			mixed[b[0][k]] = mixed.get(b[0][k], 0.0) + b[1][k] * f
	return _top_weights(mixed, per)


## La mayor de las medidas (NO_CUT si no hay ninguna).
static func _longest(values: PackedFloat32Array) -> float:
	var longest := NO_CUT
	for v in values:
		longest = maxf(longest, v)
	return longest


## Por vértice, cuánto pasa del corte (+ margin): > 0 = fuera. Uno que el corte no toca se queda dentro, pero con su
## medida geométrica (como mucho −INSIDE): así una arista que sale de la región se parte donde cruza el corte, y no
## pegada al vértice de fuera (el borde, recto también junto al hombro). M71b: la medida de la región del vértice manda
## sobre la de fuera de otro corte (con manga y pernera a la vez, el −INSIDE de la manga torcía el borde de la pernera).
static func _over(fields: Dictionary, cuts: Dictionary, count: int, margin: float) -> PackedFloat32Array:
	var over := PackedFloat32Array()
	over.resize(count)
	over.fill(NO_CUT)
	var outside := over.duplicate()  # la de los vértices que ningún corte toca
	for field: String in cuts:
		var values: PackedFloat32Array = fields[field]
		var geometric: PackedFloat32Array = fields["_" + field]
		var cut: float = cuts[field] - margin
		for i in count:
			if values[i] != NO_CUT:
				over[i] = maxf(over[i], values[i] - cut)
			else:
				outside[i] = maxf(outside[i], minf(geometric[i] - cut, -INSIDE))
	for i in count:
		if over[i] == NO_CUT:
			over[i] = outside[i]
	return over


## Recorta los triángulos por over = 0. Devuelve "index" (ya en el orden nuevo), "kept" (vértices viejos que se quedan,
## en orden) y "new" ([viejo de dentro, viejo de fuera, t] de cada vértice nuevo, que van detrás).
static func _clip(index: PackedInt32Array, over: PackedFloat32Array, count: int) -> Dictionary:
	var raw := PackedInt32Array()  # viejo, o count + n para el vértice nuevo n
	var made := {}  # Vector2i(dentro, fuera) → count + n
	var new := []
	for t in range(0, index.size(), 3):
		var polygon := PackedInt32Array()
		for k in 3:
			var p := index[t + k]
			var q := index[t + (k + 1) % 3]
			var p_in := over[p] <= 0.0
			if p_in:
				polygon.append(p)
			if p_in != (over[q] <= 0.0):
				var inside := p if p_in else q
				var outside := q if p_in else p
				var key := Vector2i(inside, outside)
				if not made.has(key):
					made[key] = count + new.size()
					new.append([inside, outside, over[inside] / (over[inside] - over[outside])])
				polygon.append(made[key])
		for k in range(1, polygon.size() - 1):
			raw.append_array([polygon[0], polygon[k], polygon[k + 1]])
	var remap := PackedInt32Array()
	remap.resize(count)
	remap.fill(-1)
	for v in raw:
		if v < count:
			remap[v] = 0
	var kept := PackedInt32Array()
	for v in count:
		if remap[v] == 0:
			remap[v] = kept.size()
			kept.append(v)
	for k in raw.size():
		raw[k] = remap[raw[k]] if raw[k] < count else kept.size() + raw[k] - count
	return {"index": raw, "kept": kept, "new": new}


## Los arrays por vértice con los vértices kept (por tramos seguidos: rápido) y detrás los nuevos, interpolados.
static func _rebuild(arrays: Array, kept: PackedInt32Array, new: Array, count: int) -> Array:
	var out := arrays.duplicate()
	var runs := PackedInt32Array()  # [inicio, fin) de cada tramo de vértices seguidos
	for v in kept:
		if runs.is_empty() or runs[-1] != v:
			runs.append_array([v, v + 1])
		else:
			runs[-1] = v + 1
	for slot in Mesh.ARRAY_MAX:
		if slot == Mesh.ARRAY_INDEX or out[slot] == null or out[slot].size() == 0:
			continue
		var values: Variant = out[slot]
		var per: int = values.size() / count
		var picked: Variant = values.slice(0, 0)
		for r in range(0, runs.size(), 2):
			picked.append_array(values.slice(runs[r] * per, runs[r + 1] * per))
		_add_new(slot, values, picked, per, new, arrays)
		out[slot] = picked
	return out


## Añade a picked los vértices nuevos del array `slot`: interpolados, salvo color y lo desconocido (los de dentro).
static func _add_new(slot: int, values: Variant, picked: Variant, per: int, new: Array, arrays: Array) -> void:
	for entry: Array in new:
		var a: int = entry[0]
		var b: int = entry[1]
		var t: float = entry[2]
		match slot:
			Mesh.ARRAY_VERTEX, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2:
				picked.append(values[a].lerp(values[b], t))
			Mesh.ARRAY_NORMAL:
				picked.append(values[a].lerp(values[b], t).normalized())
			Mesh.ARRAY_TANGENT:
				var tangent := Vector3(values[a * 4], values[a * 4 + 1], values[a * 4 + 2]).lerp(
					Vector3(values[b * 4], values[b * 4 + 1], values[b * 4 + 2]), t).normalized()
				picked.append_array([tangent.x, tangent.y, tangent.z, values[a * 4 + 3]])
			Mesh.ARRAY_BONES:
				picked.append_array(_mix_weights(arrays, a, b, t, per)[0])
			Mesh.ARRAY_WEIGHTS:
				picked.append_array(_mix_weights(arrays, a, b, t, per)[1])
			_:
				picked.append_array(values.slice(a * per, a * per + per))


## [huesos, pesos] de un vértice entre a y b: los `per` huesos con más peso de la mezcla, que suman 1.
static func _mix_weights(arrays: Array, a: int, b: int, t: float, per: int) -> Array:
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var mixed := {}
	for k in per:
		mixed[bones[a * per + k]] = mixed.get(bones[a * per + k], 0.0) + weights[a * per + k] * (1.0 - t)
		mixed[bones[b * per + k]] = mixed.get(bones[b * per + k], 0.0) + weights[b * per + k] * t
	return _top_weights(mixed, per)


## [huesos, pesos] de los per huesos con más peso de mixed ({hueso: peso}), que suman 1.
static func _top_weights(mixed: Dictionary, per: int) -> Array:
	var order := mixed.keys()
	order.sort_custom(func(x: int, y: int) -> bool: return mixed[x] > mixed[y] or (mixed[x] == mixed[y] and x < y))
	var out_bones := PackedInt32Array()
	var out_weights := PackedFloat32Array()
	var total := 0.0
	for k in per:
		out_bones.append(order[k] if k < order.size() else 0)
		out_weights.append(mixed[order[k]] if k < order.size() else 0.0)
		total += out_weights[k]
	for k in per:
		out_weights[k] /= maxf(total, 0.000001)
	return [out_bones, out_weights]


## Bind → lado ("Left"/"Right") de los huesos del brazo y la mano.
static func _arm_bones(skin: Skin, skeleton: Skeleton3D) -> Dictionary:
	var found := {}
	for i in skin.get_bind_count():
		var bone := skin.get_bind_bone(i)
		var bone_name := skeleton.get_bone_name(bone) if bone >= 0 else String(skin.get_bind_name(i))
		for side: String in ["Left", "Right"]:
			if bone_name.begins_with(side) and ARMS.any(func(part: String) -> bool:
					return bone_name.trim_prefix(side).begins_with(part)):
				found[i] = side
	return found


## La altura de las caderas (media de las cabezas de UpperLeg).
static func _hips(joints: Dictionary) -> float:
	return (_joint(joints, "LeftUpperLeg").y + _joint(joints, "RightUpperLeg").y) * 0.5


static func _joint(joints: Dictionary, bone_name: String) -> Vector3:
	var head: Array = joints[bone_name]["head"]
	return Vector3(head[0], head[1], head[2])


## Pone A = 0 en los píxeles que toca el triángulo (en píxeles; un poco de más por los bordes: el shader lee el más
## cercano).
static func _clear_triangle(data: PackedByteArray, size: Vector2i, a: Vector2, b: Vector2, c: Vector2) -> void:
	var low := a.min(b).min(c).floor() - Vector2.ONE
	var high := a.max(b).max(c).ceil() + Vector2.ONE
	var area := (b - a).cross(c - a)
	if absf(area) < 0.000001:
		return
	var edges := [[a, b], [b, c], [c, a]]
	for y in range(maxi(int(low.y), 0), mini(int(high.y), size.y - 1) + 1):
		for x in range(maxi(int(low.x), 0), mini(int(high.x), size.x - 1) + 1):
			var p := Vector2(x + 0.5, y + 0.5)
			var inside := true
			for edge: Array in edges:  # distancia con signo a cada lado, en píxeles (dentro > 0)
				var e: Vector2 = edge[1] - edge[0]
				if signf(area) * e.cross(p - edge[0]) / e.length() < -1.0:
					inside = false
					break
			if inside:
				data[(y * size.x + x) * 4 + 3] = 0
