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
## que se queda. Nada se estira. Alargar más que la prenda no se puede (aún).
## M71a (ruta/pasos/M71a_dobladillo.md): con dobladillo, la prenda cortada lleva además la cara de dentro de la tela
## a menos de HEM_WIDTH del corte (la misma tela con las caras al revés, en el mismo sitio: no entra en la piel).
## La piel que la prenda deja de tapar vuelve a verse: trim_mask borra de su máscara (12.1b) los triángulos del cuerpo
## con algún vértice a menos de SKIN_MARGIN del corte o más allá (M14 usa esa máscara: no borra piel a la vista).
## Uso:
##   var fields := GarmentLength.fields(piece.mesh.surface_get_arrays(0), piece.skin, skeleton, joints, ["manga"])
##   var cuts := GarmentLength.cuts(fields, {"manga": 0.4})        # {"manga": metros} (vacío: nada que cortar)
##   piece.mesh = GarmentLength.trim(full_mesh, fields, cuts, hem)  # la misma malla si no se corta nada
##   var body := GarmentLength.fields(body_arrays, body.skin, skeleton, joints, ["manga"])
##   var mask := GarmentLength.trim_mask(image, body_arrays[Mesh.ARRAY_TEX_UV], body_arrays[Mesh.ARRAY_INDEX], body, cuts)

const KINDS := ["manga", "pernera", "falda"]
const FIELD := {"manga": "manga", "pernera": "bajo", "falda": "bajo"}  # pernera y falda: el mismo corte
const SHORTEST := {"manga": 0.06, "bajo": 0.13}  # PROVISIONAL (M15): metros desde el hombro / bajo las caderas; ficha §6
const SKIN_MARGIN := 0.02  # PROVISIONAL (M15): metros de piel bajo el borde que vuelven a verse; ficha §6
const HEM_WIDTH := 0.03  # PROVISIONAL (M71a): metros de dobladillo (cara de dentro) desde el corte; ficha §6
const NO_CUT := -1000.0  # medida de los vértices que ese corte no toca
const INSIDE := 0.0005  # metros: un vértice que ese corte no toca queda al menos así de dentro (ver _over)
const ARMS := ["UpperArm", "LowerArm", "Hand", "Thumb", "Index", "Middle", "Ring", "Little"]  # tras Left/Right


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
	var hips := (_joint(joints, "LeftUpperLeg").y + _joint(joints, "RightUpperLeg").y) * 0.5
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


## La mayor de las medidas (NO_CUT si no hay ninguna).
static func _longest(values: PackedFloat32Array) -> float:
	var longest := NO_CUT
	for v in values:
		longest = maxf(longest, v)
	return longest


## Por vértice, cuánto pasa del corte (+ margin): > 0 = fuera. Uno que el corte no toca se queda dentro, pero con su
## medida geométrica (como mucho −INSIDE): así una arista que sale de la región se parte donde cruza el corte, y no
## pegada al vértice de fuera (el borde, recto también junto al hombro).
static func _over(fields: Dictionary, cuts: Dictionary, count: int, margin: float) -> PackedFloat32Array:
	var over := PackedFloat32Array()
	over.resize(count)
	over.fill(NO_CUT)
	for field: String in cuts:
		var values: PackedFloat32Array = fields[field]
		var geometric: PackedFloat32Array = fields["_" + field]
		var cut: float = cuts[field] - margin
		for i in count:
			over[i] = maxf(over[i], values[i] - cut if values[i] != NO_CUT else minf(geometric[i] - cut, -INSIDE))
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
