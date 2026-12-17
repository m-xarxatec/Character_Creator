class_name PieceChains
extends RefCounted
## Paso D6a (ficha `ruta/pasos/D6_fisica_cuelga.md`): cadenas de huesos de cualquier pieza que cuelga (colas,
## tentáculos…), las que declara su «fisica» en pack.json. Cada entrada con «desde» es una cadena:
##   {"raiz": "Hips", "desde": [x, y, z], "por": [[x, y, z], …], "hasta": [x, y, z], "segmentos": 6, "radio": 0.04,
##    "rigidez": 1.0, "arrastre": 0.4, "gravedad": 0.0}
## en metros sobre la pieza de serie («por», opcional: puntos del eje entre «desde» y «hasta», para ejes curvos).
## Como HairChains: «segmentos» huesos `x_<pieza>_<cadena>_<k>` repartidos por el eje, el primero hijo de «raiz», al
## final del esqueleto (los del cuerpo no cambian de índice); pesos rehechos (≤ 4, suman 1) y binds en su Skin: en
## reposo la malla queda donde estaba. Cada isla de la malla va a la cadena más cercana; cada vértice, a los dos huesos
## más cercanos por el eje, y lo de antes de «desde» (y un poco después: fundido) se queda con su peso del cuerpo.
## D6d (partes que cuelgan dentro de una prenda): con «alcance» (metros), la cadena solo se lleva las islas con el centro
## a menos de «alcance» de su eje; las islas lejos de toda cadena conservan sus pesos.
## D6b (faldas): una entrada con «anillo» en vez de «desde»/«hasta» es un anillo de «cadenas» cadenas que bajan desde la
## altura de «centro» (el eje, vertical, pasa por él) hasta «alto» metros más abajo; son de la falda los vértices de
## debajo a menos de «radio» del eje que no van con los brazos (las mangas de un vestido, en pose A, bajan hasta ahí):
##   {"raiz": "Hips", "anillo": {"centro": [x, y, z], "radio": 0.4, "alto": 0.5, "cadenas": 12}, "segmentos": 6, …}
## Las cadenas se reparten por igual entre los ángulos donde hay tela (las aberturas no llevan) y cada articulación va a
## la cara de dentro de la tela a su altura. Cada vértice de la falda pasa (fundido en FADE, sin escalón con la cintura)
## de su peso del cuerpo (también el de las piernas) a las dos cadenas de su lado, por su ángulo, y por su altura.
## Uso:
##   var entries := PieceChains.entries_of(card)       # [] si la pieza no tiene cadenas
##   var chains := PieceChains.build(mesh, skeleton, entries, PieceChains.prefix_of(key))   # tras BodyPiece.follow
##   HairPhysics.attach(skeleton, chains, body, PieceChains.settings_of(entries, skeleton, name))
##   PieceChains.remove(skeleton, PieceChains.prefix_of(key))   # al quitarla (antes, su simulador y su malla)

const HairChains := preload("hair_chains.gd")
const HairPhysics := preload("hair_physics.gd")
const GarmentLength := preload("garment_length.gd")  # D6b: los huesos del brazo
const MeshBaker := preload("mesh_baker.gd")
const RigidShapes := preload("rigid_shapes.gd")  # M47a: las piezas rígidas no tienen formas; su X va en las binds

const PREFIX := "x_"  # todos los huesos añadidos (pelo y piezas) empiezan así
const FADE := 0.03  # metros desde «desde» en que se pasa del peso del cuerpo a la cadena (como el pelo)
const MAX_SEGMENTS := 20
const RING_CHAINS := [3, 24]  # D6b: cadenas que admite un anillo
const RING_BINS := 72  # D6b: sectores de 5° para ver dónde hay tela
const RING_INNER := 0.1  # D6b: la articulación, a este percentil de la distancia de la tela al eje (cara de dentro)


## Si el hueso es de una cadena (del pelo o de una pieza).
static func is_chain_bone(bone_name: String) -> bool:
	return bone_name.begins_with(PREFIX)


## Prefijo de los huesos de la pieza «pack/pieza».
static func prefix_of(key: String) -> String:
	return PREFIX + key.get_file() + "_"


## Las entradas de «fisica» que son cadenas (con «desde» o, D6b, «anillo»; las de F12, sin ellos, son valores del pelo).
static func entries_of(card: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Variant in card.get("fisica", []):
		if entry is Dictionary and (entry.has("desde") or entry.has("anillo")):
			out.append(entry)
	return out


## Error de una entrada con «desde» o «anillo» ("" si vale): para PackLibrary.
static func check_entry(entry: Dictionary) -> String:
	if typeof(entry.get("raiz")) != TYPE_STRING:
		return "«raiz» no es un texto"
	if entry.has("anillo"):  # D6b
		var ring: Variant = entry["anillo"]
		if not ring is Dictionary or not _is_point(ring.get("centro")):
			return "«anillo» no tiene «centro» [x, y, z]"
		if not ["radio", "alto"].all(func(key: String) -> bool: return _is_number(ring.get(key)) and ring[key] > 0.0):
			return "«anillo»: «radio» o «alto» no son metros"
		if not _is_number(ring.get("cadenas")) or int(ring["cadenas"]) < RING_CHAINS[0] or int(ring["cadenas"]) > RING_CHAINS[1]:
			return "«anillo»: «cadenas» no es un número de %d a %d" % RING_CHAINS
	else:
		var points: Array = [entry.get("desde"), entry.get("hasta")] + (entry.get("por", []) if entry.get("por", []) is Array else [null])
		if points.any(func(p: Variant) -> bool: return not _is_point(p)):
			return "«desde», «por» o «hasta» no son puntos [x, y, z]"
		if entry.has("alcance") and not (_is_number(entry["alcance"]) and entry["alcance"] > 0.0):  # D6d
			return "«alcance» no son metros"
	if not _is_number(entry.get("segmentos")) or int(entry["segmentos"]) < 2 or int(entry["segmentos"]) > MAX_SEGMENTS:
		return "«segmentos» no es un número de 2 a %d" % MAX_SEGMENTS
	return ""


static func _is_number(x: Variant) -> bool:
	return typeof(x) in [TYPE_FLOAT, TYPE_INT]


static func _is_point(p: Variant) -> bool:
	return p is Array and p.size() == 3 and p.all(func(x: Variant) -> bool: return _is_number(x))


## Valores del simulador (HairPhysics.attach): los de cada cadena que se puede crear, con choques en las piernas.
static func settings_of(entries: Array[Dictionary], skeleton: Skeleton3D, simulator_name: String) -> Dictionary:
	var chains := []
	for entry in entries:
		if _valid(entry, skeleton):
			var own := {}
			for key: String in HairPhysics.PACK_KEYS:
				if typeof(entry.get(key)) in [TYPE_FLOAT, TYPE_INT]:
					var spec: Array = HairPhysics.PACK_KEYS[key]
					own[spec[0]] = clampf(entry[key], spec[1], spec[2])
			if typeof(entry.get("radio")) in [TYPE_FLOAT, TYPE_INT]:
				own["tope"] = maxf(entry["radio"], 0.0)
			for c in int(entry["anillo"]["cadenas"]) if entry.has("anillo") else 1:  # D6b: las del anillo, iguales
				chains.append(own)
	return {"cadenas": chains, "piernas": true, "nombre": simulator_name}


static func _valid(entry: Dictionary, skeleton: Skeleton3D) -> bool:
	if skeleton.find_bone(entry["raiz"]) < 0:
		return false
	if entry.has("anillo"):  # D6b
		return entry["anillo"]["alto"] > 0.01 and entry["anillo"]["radio"] > 0.0
	return _length(_polyline(entry)) > 0.01


## Crea las cadenas de las entradas válidas y rehace los pesos. reference: la malla de serie (sin cadenas ni ajustes),
## sobre la que están las entradas; sin ella, la de la pieza. Devuelve los nombres de cada cadena (raíz → punta), en el
## orden de las entradas (las de un anillo, seguidas).
static func build(piece: MeshInstance3D, skeleton: Skeleton3D, entries: Array[Dictionary], prefix: String,
		reference: ArrayMesh = null) -> Array[PackedStringArray]:
	var result: Array[PackedStringArray] = []
	var valid: Array[Dictionary] = []
	var lines: Array[PackedVector3Array] = []
	var reaches := PackedFloat32Array()  # D6d: «alcance» de cada eje (INF sin él)
	for entry in entries:
		if _valid(entry, skeleton):
			valid.append(entry)
			if not entry.has("anillo"):
				lines.append(_polyline(entry))
				reaches.append(entry.get("alcance", INF))
	if valid.is_empty() or piece.mesh == null or piece.skin == null or piece.mesh.get_surface_count() != 1:
		return result
	if not piece.transform.is_equal_approx(Transform3D.IDENTITY):
		push_error("PieceChains: la pieza no está en el espacio del esqueleto")
		return result
	var arrays := piece.mesh.surface_get_arrays(0)
	var base: PackedVector3Array = (reference if reference else piece.mesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var shaped := _shaped_points(piece, arrays)
	var rings := _ring_members(base, valid, _on_arms(arrays, piece.skin, skeleton))  # D6b: por vértice, su anillo
	var owners := PackedInt32Array()
	var arcs := PackedFloat32Array()
	if not lines.is_empty():
		owners = _owners(base, arrays[Mesh.ARRAY_INDEX], lines, reaches)
		arcs.resize(base.size())
		for i in base.size():
			arcs[i] = _closest(lines[owners[i]], base[i])[0] if owners[i] >= 0 else 0.0
			if owners[i] >= 0 and reaches[owners[i]] < INF:
				rings[i] = -1  # D30: lo que cuelga con su «alcance» (cintas, mangas) no entra en el anillo del bajo
	var chains: Array[Dictionary] = []
	var line := 0
	for e in valid.size():
		var made: Array[Dictionary] = []
		if valid[e].has("anillo"):
			made = _ring_chains(valid[e], e, base, shaped, rings)
		else:
			made.append(_joints(lines[line], line, int(valid[e]["segmentos"]), base, shaped, owners, arcs))
			made[0]["linea"] = line
			line += 1
		for chain in made:
			var names := _add_bones(chain["points"], "%s%d_" % [prefix, chains.size()], skeleton,
				skeleton.find_bone(valid[e]["raiz"]), piece.skin, RigidShapes.transform_of(piece))
			chain["binds"] = PackedInt32Array(range(piece.skin.get_bind_count() - names.size(), piece.skin.get_bind_count()))
			chains.append(chain)
			result.append(names)
	_reweight(piece, arrays, base, owners, arcs, chains, rings)
	return result


## Quita los huesos que empiezan por prefix (HairChains.remove) y vuelve a apuntar a los que quedan los binds de las
## pieles y las cadenas de los simuladores que siguen puestos (cambian de índice). Antes, su simulador y su malla.
static func remove(skeleton: Skeleton3D, prefix: String) -> void:
	var count := skeleton.get_bone_count()
	HairChains.remove(skeleton, prefix)
	if skeleton.get_bone_count() == count:
		return
	for mesh: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.skin.get_bind_count() if mesh.skin else 0:
			var bind_name := String(mesh.skin.get_bind_name(i))
			if bind_name != "" and mesh.skin.get_bind_bone(i) >= 0:
				mesh.skin.set_bind_bone(i, skeleton.find_bone(bind_name))
	for simulator: SpringBoneSimulator3D in skeleton.find_children("*", "SpringBoneSimulator3D", false, false):
		for i in simulator.setting_count:
			var root := simulator.get_root_bone_name(i)
			var end := simulator.get_end_bone_name(i)
			simulator.set_root_bone(i, -1)
			simulator.set_end_bone(i, -1)
			simulator.set_root_bone_name(i, root)
			simulator.set_end_bone_name(i, end)
		simulator.reset()


## desde, por… y hasta.
static func _polyline(entry: Dictionary) -> PackedVector3Array:
	var line := PackedVector3Array()
	for p: Array in [entry["desde"]] + entry.get("por", []) + [entry["hasta"]]:
		line.append(Vector3(p[0], p[1], p[2]))
	return line


static func _length(line: PackedVector3Array) -> float:
	var total := 0.0
	for k in range(1, line.size()):
		total += line[k].distance_to(line[k - 1])
	return total


## [largo por el eje hasta el punto más cercano, distancia a él].
static func _closest(line: PackedVector3Array, p: Vector3) -> Vector2:
	var best := Vector2(0.0, INF)
	var walked := 0.0
	for k in range(1, line.size()):
		var a := line[k - 1]
		var segment := line[k] - a
		var t := clampf((p - a).dot(segment) / maxf(segment.length_squared(), 1e-12), 0.0, 1.0)
		var distance := p.distance_to(a + segment * t)
		if distance < best.y:
			best = Vector2(walked + segment.length() * t, distance)
		walked += segment.length()
	return best


## Punto del eje a «along» metros de «desde».
static func _point_at(line: PackedVector3Array, along: float) -> Vector3:
	for k in range(1, line.size()):
		var length := line[k].distance_to(line[k - 1])
		if along <= length or k == line.size() - 1:
			return line[k - 1].lerp(line[k], clampf(along / maxf(length, 1e-12), 0.0, 1.0))
		along -= length
	return line[line.size() - 1]


## Cadena de cada vértice: la más cercana al centro de su isla (soldada por posición, como el pelo); -1 si el centro
## queda fuera del «alcance» de todas (D6d).
static func _owners(points: PackedVector3Array, indices: PackedInt32Array, lines: Array[PackedVector3Array],
		reaches: PackedFloat32Array) -> PackedInt32Array:
	var parent := HairChains._islands(points, indices)
	var sums := {}
	for i in points.size():
		var root := HairChains._find(parent, i)
		sums[root] = sums.get(root, Vector4.ZERO) + Vector4(points[i].x, points[i].y, points[i].z, 1.0)
	var chosen := {}
	for root: int in sums:
		var sum: Vector4 = sums[root]
		var center := Vector3(sum.x, sum.y, sum.z) / sum.w
		var best := Vector2(-1, INF)  # [cadena, distancia]
		for c in lines.size():
			var distance := _closest(lines[c], center).y
			if distance < best.y and distance <= reaches[c]:
				best = Vector2(c, distance)
		chosen[root] = int(best.x)
	var owners := PackedInt32Array()
	owners.resize(points.size())
	for i in points.size():
		owners[i] = chosen[HairChains._find(parent, i)]
	return owners


## Articulaciones de la cadena c, por igual a lo largo del eje, movidas lo que se han movido de media sus vértices
## cercanos (formas del cuerpo y ajuste M17) o, si no tiene, los de toda la cadena.
static func _joints(line: PackedVector3Array, c: int, count: int, base: PackedVector3Array, shaped: PackedVector3Array,
		owners: PackedInt32Array, arcs: PackedFloat32Array) -> Dictionary:
	var spacing := _length(line) / (count - 1)
	var moved := []
	moved.resize(count)
	moved.fill(Vector4.ZERO)
	var all := Vector4.ZERO
	for i in base.size():
		if owners[i] == c:
			var delta := shaped[i] - base[i]
			var d := Vector4(delta.x, delta.y, delta.z, 1.0)
			all += d
			var k := roundi(arcs[i] / spacing)
			if absf(arcs[i] - k * spacing) <= spacing * 0.5:
				moved[k] += d
	var points: Array[Vector3] = []
	for k in count:
		var d: Vector4 = moved[k] if moved[k].w > 0.0 else all
		points.append(_point_at(line, k * spacing) + (Vector3(d.x, d.y, d.z) / d.w if d.w > 0.0 else Vector3.ZERO))
	return {"points": points, "spacing": spacing}


## Crea los huesos (el 0, hijo de root) y sus binds en la piel (M47a: × x, la X de la pieza rígida, como en
## BodyPiece.follow). Devuelve sus nombres.
static func _add_bones(points: Array[Vector3], prefix: String, skeleton: Skeleton3D, root: int, skin: Skin,
		x := Transform3D.IDENTITY) -> PackedStringArray:
	var names := PackedStringArray()
	var parent := root
	var parent_global := skeleton.get_bone_global_rest(root)
	var direction := (points[1] - points[0]).normalized()
	for k in points.size():
		if k + 1 < points.size():
			direction = (points[k + 1] - points[k]).normalized()
		var global := Transform3D(HairChains._basis_along(direction, Vector3.RIGHT), points[k])
		var bone_name := "%s%d" % [prefix, k]
		var bone := skeleton.add_bone(bone_name)
		skeleton.set_bone_parent(bone, parent)
		skeleton.set_bone_rest(bone, parent_global.affine_inverse() * global)
		skeleton.reset_bone_pose(bone)
		skin.add_bind(bone, global.affine_inverse() * x)
		skin.set_bind_name(skin.get_bind_count() - 1, bone_name)
		names.append(bone_name)
		parent = bone
		parent_global = global
	return names


## Como HairChains._shaped_points, sin dejar las formas de la malla en la caché del fotograma (MeshBaker.shape_arrays):
## con un vestido son cientos de MB y la prueba de los largos se quedaba sin memoria (D6b). M47a: con la X de la pieza
## rígida (sus formas).
static func _shaped_points(piece: MeshInstance3D, arrays: Array) -> PackedVector3Array:
	var points: PackedVector3Array = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
	var normals: PackedVector3Array = (arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array).duplicate()
	var active := MeshBaker.active_shapes(piece)
	MeshBaker.add_shape_arrays(points, normals, active, MeshBaker.read_shapes(piece.mesh, MeshBaker.kept_shapes(piece.mesh),
		active.keys()))
	return RigidShapes.transform_of(piece) * points


## D6b: por vértice, el anillo (índice de la entrada) del que es: por debajo de su «centro», a menos de «radio» del
## eje y sin ir con los brazos; -1 si de ninguno.
static func _ring_members(base: PackedVector3Array, valid: Array[Dictionary], arms: PackedByteArray) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(base.size())
	out.fill(-1)
	for e in valid.size():
		if valid[e].has("anillo"):
			var center := _center(valid[e])
			var radius: float = valid[e]["anillo"]["radio"]
			for i in base.size():
				if out[i] < 0 and not arms[i] and base[i].y <= center.y \
						and Vector2(base[i].x - center.x, base[i].z - center.z).length() <= radius:
					out[i] = e
	return out


## D6b: por vértice, 1 si su hueso que más pesa es del brazo o de la mano (como el largo de manga, M15).
static func _on_arms(arrays: Array, skin: Skin, skeleton: Skeleton3D) -> PackedByteArray:
	var arm_binds := GarmentLength._arm_bones(skin, skeleton)
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var count := (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var per := bones.size() / count
	var out := PackedByteArray()
	out.resize(count)
	for i in count:
		var best := i * per
		for k in range(i * per, i * per + per):
			if weights[k] > weights[best]:
				best = k
		out[i] = int(arm_binds.has(bones[best]))
	return out


static func _center(entry: Dictionary) -> Vector3:
	var c: Array = entry["anillo"]["centro"]
	return Vector3(c[0], c[1], c[2])


## D6b: ángulo de p alrededor del eje vertical que pasa por center (0 delante, +Z; positivo hacia +X).
static func _angle(p: Vector3, center: Vector3) -> float:
	return atan2(p.x - center.x, p.z - center.z)


static func _bin(angle: float) -> int:
	return clampi(floori((angle + PI) / TAU * RING_BINS), 0, RING_BINS - 1)


## D6b: las cadenas del anillo de la entrada e. Sus ángulos, repartidos por igual entre los sectores con tela; cada
## articulación, a su altura, en la cara de dentro de la tela de su cadena (o, si ahí no hay, de la altura más cercana
## que tenga), movida lo que se han movido de media esos vértices (formas del cuerpo y ajuste M17).
static func _ring_chains(entry: Dictionary, e: int, base: PackedVector3Array, shaped: PackedVector3Array,
		rings: PackedInt32Array) -> Array[Dictionary]:
	var center := _center(entry)
	var count := int(entry["segmentos"])
	var n := int(entry["anillo"]["cadenas"])
	var spacing: float = entry["anillo"]["alto"] / (count - 1)
	var covered := PackedByteArray()
	covered.resize(RING_BINS)
	for i in base.size():
		if rings[i] == e:
			covered[_bin(_angle(base[i], center))] = 1
	var bins := PackedInt32Array()
	for b in RING_BINS:
		if covered[b] or not 1 in covered:  # sin tela: todo el anillo
			bins.append(b)
	var angles := PackedFloat32Array()
	for c in n:
		angles.append(-PI + (bins[int((c + 0.5) * bins.size() / n)] + 0.5) * TAU / RING_BINS)
	var radii := []  # [cadena][altura] → distancias de la tela al eje
	var moved := []  # [cadena][altura] → suma de lo que se han movido (w: cuántos)
	for c in n:
		radii.append([])
		moved.append([])
		for j in count:
			radii[c].append(PackedFloat32Array())
			moved[c].append(Vector4.ZERO)
	for i in base.size():
		if rings[i] == e:
			var c := _nearest(angles, _angle(base[i], center))
			var j := clampi(roundi((center.y - base[i].y) / spacing), 0, count - 1)
			radii[c][j].append(Vector2(base[i].x - center.x, base[i].z - center.z).length())
			var d := shaped[i] - base[i]
			moved[c][j] += Vector4(d.x, d.y, d.z, 1.0)
	var chains: Array[Dictionary] = []
	for c in n:
		var points: Array[Vector3] = []
		for j in count:
			var k := j
			for step in count:  # la altura más cercana con tela
				if j - step >= 0 and radii[c][j - step].size() > 0:
					k = j - step
					break
				if j + step < count and radii[c][j + step].size() > 0:
					k = j + step
					break
			var radius: float = HairPhysics._percentile(radii[c][k], RING_INNER) if radii[c][k].size() > 0 else entry["anillo"]["radio"]
			var d: Vector4 = moved[c][k] if moved[c][k].w > 0.0 else Vector4(0.0, 0.0, 0.0, 1.0)
			points.append(center + Vector3(sin(angles[c]) * radius, -j * spacing, cos(angles[c]) * radius)
				+ Vector3(d.x, d.y, d.z) / d.w)
		chains.append({"points": points, "spacing": spacing, "anillo": e, "angulo": angles[c], "centro": center})
	return chains


## D6b: la cadena de ángulo más cercano.
static func _nearest(angles: PackedFloat32Array, angle: float) -> int:
	var best := 0
	for c in angles.size():
		if absf(angle_difference(angle, angles[c])) < absf(angle_difference(angle, angles[best])):
			best = c
	return best


## D6b: [a, b, t]: las dos cadenas (de las «own», en orden de ángulo) entre las que cae el ángulo y cuánto pesa b.
static func _between(chains: Array[Dictionary], own: Array, angle: float) -> Array:
	var a: int = own.size() - 1
	for k in own.size():
		if chains[own[k]]["angulo"] <= angle:
			a = k
	var b := (a + 1) % own.size()
	var gap := fposmod(chains[own[b]]["angulo"] - chains[own[a]]["angulo"], TAU)
	return [own[a], own[b], fposmod(angle - chains[own[a]]["angulo"], TAU) / gap if gap > 0.0 else 0.0]


## Pesos nuevos: lo de antes de «desde» con los del cuerpo, que pasan a la cadena en FADE; luego, los dos huesos más
## cercanos por el eje (la punta no lleva peso). D6b: en un anillo, igual bajando desde su «centro», repartido entre
## las dos cadenas de su lado por el ángulo. Los vértices sin cadena, como estaban. Malla rehecha con las mismas formas
## y material (HairChains).
static func _reweight(piece: MeshInstance3D, arrays: Array, base: PackedVector3Array, owners: PackedInt32Array,
		arcs: PackedFloat32Array, chains: Array[Dictionary], rings: PackedInt32Array) -> void:
	var old_bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var old_weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var per := old_bones.size() / base.size()
	var bones := old_bones.duplicate()
	var weights := old_weights.duplicate()
	var line_chain := {}  # línea → cadena
	var ring_chains := {}  # anillo → sus cadenas
	for k in chains.size():
		if chains[k].has("linea"):
			line_chain[chains[k]["linea"]] = k
		else:
			ring_chains.get_or_add(chains[k]["anillo"], []).append(k)
	for i in base.size():
		var parts := []  # [cadena, metros bajando por ella, parte]
		var into := 0.0
		if rings[i] >= 0:
			var own: Array = ring_chains[rings[i]]
			var center: Vector3 = chains[own[0]]["centro"]
			var depth := center.y - base[i].y
			var pick := _between(chains, own, _angle(base[i], center))
			into = clampf(depth / FADE, 0.0, 1.0)
			parts = [[pick[0], depth, 1.0 - pick[2]], [pick[1], depth, pick[2]]]
		elif not owners.is_empty() and owners[i] >= 0:
			into = clampf(arcs[i] / FADE, 0.0, 1.0)
			parts = [[line_chain[owners[i]], arcs[i], 1.0]]
		else:
			continue
		var mix := {}
		for k in per:
			if old_weights[i * per + k] > 0.0:
				mix[old_bones[i * per + k]] = mix.get(old_bones[i * per + k], 0.0) + (1.0 - into) * old_weights[i * per + k]
		for part: Array in parts:
			_add_along(mix, chains[part[0]], part[1], into * part[2])
		HairChains._write_top(mix, bones, weights, i * per, per)
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	HairChains._replace_mesh(piece, arrays, per)


## Suma a mix el peso «share» de la cadena a «arc» metros de su raíz: los dos huesos más cercanos (la punta no lleva).
static func _add_along(mix: Dictionary, chain: Dictionary, arc: float, share: float) -> void:
	var binds: PackedInt32Array = chain["binds"]
	var last := binds.size() - 2
	var along: float = arc / chain["spacing"] - 0.5
	var k0 := clampi(floori(along), 0, last)
	var f := clampf(along - k0, 0.0, 1.0) if along >= 0.0 and k0 < last else 0.0
	mix[binds[k0]] = mix.get(binds[k0], 0.0) + share * (1.0 - f)
	if f > 0.0:
		mix[binds[k0 + 1]] = mix.get(binds[k0 + 1], 0.0) + share * f
