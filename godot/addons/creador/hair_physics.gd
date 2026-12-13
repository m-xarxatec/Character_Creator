class_name HairPhysics
extends RefCounted
## Pasos PE.4 y PE.4c (fichas en `ruta/pasos/`): movimiento del pelo. Un SpringBoneSimulator3D hijo del esqueleto, una
## entrada por cadena de HairChains, colisiones en cabeza, cuello, hombros y tronco (un poco dentro de la piel) y
## «tiras» (cápsulas finas pegadas a la piel de espalda, nuca y hombros). Cada articulación choca con un radio igual a
## su holgura quieta (con tope).
## Uso:
##   var simulator := HairPhysics.attach(skeleton, HairChains.build(mesh, skeleton), body)   # null si no hay cadenas
##   HairPhysics.attach(skeleton, chains, body, HairPhysics.settings_of(card))   # F12: con los valores del peinado
##   HairPhysics.refit(simulator, body)   # tras cambiar el cuerpo: mide otra vez y reinicia
## Comprobado en Godot 4.7.2: las colisiones no escalan con su hueso (refit pone medidas reales) y Godot prueba el
## choque de cada hueso en su punta a la longitud SIN la escala de Proporción (por eso `_tail`).
## Paso F12: cada choque crece hacia la piel mientras no toque el pelo quieto (la esfera de la cabeza, a su caja) y
## cada peinado puede traer sus valores (`settings_of`, campo «fisica» de pack.json).
## Paso PE.5: con el ajuste «escalas» ({hueso: escala}, de HairScene), refit usa esas (en el .glb todas son 1).
## Paso F52: con el ajuste «pose_a» ({hueso: giro del mundo de pose T a pose A}, de HairScene), refit mide las tiras con
## el cuerpo en esa pose y devuelve el esqueleto a la suya; lo demás, en la pose que tiene.
## Paso D6a: también cadenas de otras piezas (PieceChains): con el ajuste «cadenas» (una lista: los valores de cada
## cadena, que pisan los generales; «tope», el radio más grande de sus articulaciones), «piernas» (choques también en
## muslos y piernas) y «nombre» (el del nodo). Sin ellos, el pelo, igual que antes.
## Paso D6b: cada muslo y cada pierna, dos cápsulas (mitad de arriba y de abajo, cada una medida con sus puntos): con una
## sola, recta, sobresalía en la rodilla, la falda quieta la encogía a la mitad y la tela se metía en el muslo.

const MeshBaker := preload("mesh_baker.gd")

const DEFAULTS := {  # PROVISIONAL
	"rigidez": 1.0,
	"rigidez_punta": 0.4,  # de la raíz a la punta: la punta se mueve más
	"freno": 0.4,
	"gravedad": 0.0,  # los peinados ya cuelgan: con 0,05 se hundían 4–14 mm quietos
	"radio": 0.005,  # metros: radio mínimo de una articulación, con la cabeza a ×1 (crece con ella)
	"percentil": 0.25,  # radio de cada colisión, de la distancia de la piel al eje (con 0,4 el pelo ya chocaba)
}
## F12: claves de «fisica» en pack.json (ARQUITECTURA §6) → claves de DEFAULTS, con su mínimo y su máximo.
const PACK_KEYS := {"rigidez": ["rigidez", 0.01, 10.0], "rigidez_punta": ["rigidez_punta", 0.0, 10.0],
	"arrastre": ["freno", 0.0, 1.0], "gravedad": ["gravedad", 0.0, 1.0]}
## Hueso, forma y eje de la cápsula ("ancho" = izquierda-derecha: el tronco es más ancho que hondo).
const COLLIDERS := [
	["Head", "esfera", ""], ["Neck", "capsula", "hueso"], ["LeftShoulder", "capsula", "hueso"],
	["RightShoulder", "capsula", "hueso"], ["UpperChest", "capsula", "ancho"], ["Chest", "capsula", "ancho"],
	["LeftUpperArm", "capsula", "hueso"], ["RightUpperArm", "capsula", "hueso"],  # F12
]
const LEGS := [  # D6a: colas y faldas; D6b: el tramo del hueso (fracción de sus puntos, de arriba abajo)
	["LeftUpperLeg", "capsula", "hueso", [0.0, 0.5]], ["LeftUpperLeg", "capsula", "hueso", [0.5, 1.0]],
	["RightUpperLeg", "capsula", "hueso", [0.0, 0.5]], ["RightUpperLeg", "capsula", "hueso", [0.5, 1.0]],
	["LeftLowerLeg", "capsula", "hueso", [0.0, 0.5]], ["LeftLowerLeg", "capsula", "hueso", [0.5, 1.0]],
	["RightLowerLeg", "capsula", "hueso", [0.0, 0.5]], ["RightLowerLeg", "capsula", "hueso", [0.5, 1.0]]]
const INFLATE := 0.6  # F12, PROVISIONAL: percentil hasta el que crece cada choque si el pelo quieto lo deja
const EXTENT := 0.05  # fracción de puntos que se deja fuera en cada extremo del eje
## Tiras: hueso, dirección de las franjas, cara que toca la piel y, si no es la de STRIP, su «piel» con la cabeza a ×1
## (lo alto de los hombros: con 0,9 quedaba 2–6 cm bajo la piel; con la cabeza a ×1,5 vuelve a 0,9).
const STRIPS := [
	["Spine", "arriba", "atras"], ["Chest", "arriba", "atras"], ["UpperChest", "arriba", "atras"],
	["Neck", "arriba", "atras"], ["UpperChest", "ancho", "arriba", 0.98],
]
const STRIP := {"paso": 0.04, "radio": 0.045, "piel": 0.9}  # PROVISIONAL; metros × la escala del hueso
const HOLGURA := {"margen": 0.002, "tope": 0.04, "tope_cabeza": 0.015}  # PROVISIONAL; tope_cabeza: sobre el cuello
const DIRECTIONS := {"arriba": Vector3.UP, "ancho": Vector3.RIGHT, "atras": Vector3.FORWARD}  # mira a +Z


## F12: los valores de un peinado, de la primera entrada de su «fisica» sin «raiz» (vale para todas sus cadenas):
## {"rigidez": 1.0, "rigidez_punta": 0.4, "arrastre": 0.4, "gravedad": 0.0}. Lo que no diga sale de DEFAULTS.
static func settings_of(card: Dictionary) -> Dictionary:
	var out := {}
	for entry: Variant in card.get("fisica", []):
		if entry is Dictionary and not entry.has("raiz"):
			for key: String in PACK_KEYS:
				if typeof(entry.get(key)) in [TYPE_FLOAT, TYPE_INT]:
					out[PACK_KEYS[key][0]] = clampf(entry[key], PACK_KEYS[key][1], PACK_KEYS[key][2])
			break
	return out


static func attach(skeleton: Skeleton3D, chains: Array[PackedStringArray], body: MeshInstance3D,
		settings := {}) -> SpringBoneSimulator3D:
	if chains.is_empty():
		return null
	var config := DEFAULTS.duplicate()
	config.merge(settings, true)
	var simulator := SpringBoneSimulator3D.new()
	simulator.name = config.get("nombre", "FisicaPelo")  # D6a
	simulator.set_meta("percentil", config["percentil"])
	simulator.set_meta("radio", config["radio"])
	simulator.set_meta("escalas", config.get("escalas", {}))
	simulator.set_meta("pose_a", config.get("pose_a", {}))  # F52
	simulator.set_meta("ajustes", settings)  # F12: los del peinado, para HairScene.read
	skeleton.add_child(simulator)
	for entry: Array in COLLIDERS + (LEGS if config.get("piernas", false) else []):
		if skeleton.find_bone(entry[0]) >= 0:
			var shape: SpringBoneCollision3D = SpringBoneCollisionSphere3D.new() if entry[1] == "esfera" else SpringBoneCollisionCapsule3D.new()
			shape.name = "Choque" + entry[0] + ("Bajo" if entry.size() > 3 and entry[3][0] > 0.0 else "")
			shape.bone_name = entry[0]
			shape.set_meta("eje", entry[2])
			if entry.size() > 3:  # D6b
				shape.set_meta("tramo", entry[3])
			simulator.add_child(shape)
	var tops := PackedFloat32Array()  # D6a: radio más grande de cada cadena (0: el de HOLGURA)
	simulator.setting_count = chains.size()
	for i in chains.size():
		var own := config.duplicate()
		if i < config.get("cadenas", []).size():  # D6a: los valores de esta cadena
			own.merge(config["cadenas"][i], true)
		tops.append(own.get("tope", 0.0))
		var stiffness := Curve.new()
		stiffness.add_point(Vector2(0.0, 1.0))
		stiffness.add_point(Vector2(1.0, own["rigidez_punta"] / own["rigidez"]))
		simulator.set_root_bone_name(i, chains[i][0])
		simulator.set_end_bone_name(i, chains[i][chains[i].size() - 1])  # la punta no lleva peso: hace de cola
		simulator.set_stiffness(i, own["rigidez"])
		simulator.set_stiffness_damping_curve(i, stiffness)
		simulator.set_drag(i, own["freno"])
		simulator.set_gravity(i, own["gravedad"])
		simulator.set_gravity_direction(i, Vector3.DOWN)
		simulator.set_enable_all_child_collisions(i, true)
	simulator.set_meta("topes", tops)
	refit(simulator, body)
	return simulator


## Mide las colisiones con el cuerpo tal como está (formas, Proporción y pose) y reinicia la simulación.
static func refit(simulator: SpringBoneSimulator3D, body: MeshInstance3D) -> void:
	if simulator == null:
		return
	var skeleton := simulator.get_parent() as Skeleton3D
	for shape: Node in simulator.get_children():
		if shape.name.begins_with("Tira"):  # las del refit anterior
			simulator.remove_child(shape)
			shape.free()
	var points: PackedVector3Array = MeshBaker.bake(body, skeleton)["vertices"]
	var owners := _owners(body, skeleton)
	var globals := MeshBaker.global_poses(skeleton)
	for shape: Node in simulator.get_children():
		if shape is SpringBoneCollision3D:
			var frame := _frame(globals, skeleton.find_bone(shape.bone_name))
			var mine := _local(points, owners, skeleton.find_bone(shape.bone_name), frame)
			if shape.has_meta("tramo"):  # D6b
				mine = _stretch(mine, shape.get_meta("tramo"))
			if mine.size() >= 4:
				_fit(shape, mine, frame, simulator.get_meta("percentil"))
	var grow := _scale(simulator, skeleton, globals, skeleton.find_bone(simulator.get_root_bone_name(0)))  # crece con la cabeza
	var base: float = simulator.get_meta("radio") * grow
	_inflate(simulator, skeleton, globals, base + HOLGURA["margen"])
	var turns: Dictionary = simulator.get_meta("pose_a", {})
	var strip_points := points
	var strip_globals := globals
	if not turns.is_empty():  # F52: las tiras, en pose A; luego, la pose de antes tal cual (el .glb no cambia)
		var saved := _turn(skeleton, turns, globals)
		strip_points = MeshBaker.bake(body, skeleton)["vertices"]
		strip_globals = MeshBaker.global_poses(skeleton)
		for bone in skeleton.get_bone_count():
			skeleton.set_bone_pose_position(bone, saved[bone][0])
			skeleton.set_bone_pose_rotation(bone, saved[bone][1])
	for entry: Array in STRIPS:
		if skeleton.find_bone(entry[0]) >= 0:
			_strip(simulator, skeleton, entry, strip_points, owners, strip_globals, grow)
	_retreat(simulator, skeleton, globals, base + HOLGURA["margen"])
	_joint_radii(simulator, skeleton, globals, base)
	simulator.reset()
	if simulator.has_meta("guarda"):  # F49b: la piel nueva para la guarda (HairGuard), que se recalibra
		simulator.get_meta("guarda").set_skin(skeleton, body)


## F52: gira cada hueso en el mundo con su giro de «turns» (de padre a hijo; el hijo sigue al padre) desde las poses
## globales «before». Devuelve la pose local de antes ([posición, giro] por hueso) para reponerla.
static func _turn(skeleton: Skeleton3D, turns: Dictionary, before: Array[Transform3D]) -> Array:
	var saved := []
	var after: Array[Transform3D] = before.duplicate()
	for bone in skeleton.get_bone_count():  # en un Skeleton3D el padre siempre va antes que el hijo
		saved.append([skeleton.get_bone_pose_position(bone), skeleton.get_bone_pose_rotation(bone)])
		var parent := skeleton.get_bone_parent(bone)
		var turn: Basis = turns.get(skeleton.get_bone_name(bone), Basis.IDENTITY)
		var origin: Vector3 = before[bone].origin if parent < 0 else after[parent] * (before[parent].affine_inverse() * before[bone].origin)
		after[bone] = Transform3D(turn * before[bone].basis, origin)
		var local: Transform3D = after[bone] if parent < 0 else after[parent].affine_inverse() * after[bone]
		skeleton.set_bone_pose_position(bone, local.origin)
		skeleton.set_bone_pose_rotation(bone, local.basis.get_rotation_quaternion())
	return saved


## Una tira: el hueso en franjas; en cada una, una cápsula a lo largo con su cara en la piel (percentil «piel»).
static func _strip(simulator: SpringBoneSimulator3D, skeleton: Skeleton3D, entry: Array, points: PackedVector3Array,
		owners: PackedInt32Array, globals: Array[Transform3D], grow: float) -> void:
	var bone := skeleton.find_bone(entry[0])
	var k := _scale(simulator, skeleton, globals, bone)  # Proporción: con Altura 0,65 la tira también es más pequeña
	var step: float = STRIP["paso"] * k
	var radius: float = STRIP["radio"] * k
	var skin: float = STRIP["piel"] if entry.size() < 4 else lerpf(entry[3], STRIP["piel"], clampf((grow - 1.0) * 2.0, 0.0, 1.0))
	var to_bone := skeleton.get_bone_global_rest(bone).basis.orthonormalized().inverse()  # direcciones del reposo
	var cut: Vector3 = (to_bone * DIRECTIONS[entry[1]]).normalized()
	var face: Vector3 = (to_bone * DIRECTIONS[entry[2]]).normalized()
	face = (face - cut * face.dot(cut)).normalized()
	var axis := cut.cross(face).normalized()
	var mine := _local(points, owners, bone, _frame(globals, bone))
	if mine.size() < 20:
		return
	var heights := PackedFloat32Array()
	for p in mine:
		heights.append(p.dot(cut))
	var h := _percentile(heights, 0.02) + step * 0.5
	var top := _percentile(heights, 0.98)
	while h < top:
		var along := PackedFloat32Array()
		var outward := PackedFloat32Array()
		for p in mine:
			if absf(p.dot(cut) - h) < step * 0.5:
				along.append(p.dot(axis))
				outward.append(p.dot(face))
		if along.size() >= 20:  # franjas con pocos puntos: sueltas
			var low := _percentile(along, 0.15)
			var high := _percentile(along, 0.85)
			var shape := SpringBoneCollisionCapsule3D.new()
			shape.name = "Tira%d" % simulator.get_child_count()
			shape.bone_name = entry[0]
			shape.set_meta("cara", face)
			simulator.add_child(shape)
			shape.position_offset = axis * (low + high) * 0.5 + cut * h + face * (_percentile(outward, skin) - radius)
			shape.rotation_offset = Quaternion(Vector3.UP, axis)
			shape.radius = radius
			shape.height = 2.0 * (maxf((high - low) * 0.5 - radius, 0.0) + radius)
		h += step


## F12: cada choque crece hacia la piel (su radio «piel») sin acercarse a menos de «gap» de lo que Godot prueba quieto.
static func _inflate(simulator: SpringBoneSimulator3D, skeleton: Skeleton3D, globals: Array[Transform3D], gap: float) -> void:
	var tested := _tested(simulator, globals)
	for shape: Node in simulator.get_children():
		if shape is SpringBoneCollision3D and shape.has_meta("piel"):
			if shape.has_meta("centro"):  # la esfera pasa al centro de la caja solo si el pelo quieto lo deja
				var before: Vector3 = shape.position_offset
				shape.position_offset = shape.get_meta("centro")
				if _overlap(skeleton, shape, globals, tested, gap) > 0.0:
					shape.position_offset = before
			var slack := INF
			for p in tested:
				slack = minf(slack, _distance(skeleton, shape, globals, p) - gap)
			var radius: float = minf(shape.get_meta("piel"), shape.radius + maxf(slack, 0.0))
			if slack < -HOLGURA["margen"]:  # F33b: quieto ya toca una articulación (en pose T el pecho se ensancha): encoge
				radius = maxf(shape.radius + slack, HOLGURA["margen"])
				if shape is SpringBoneCollisionCapsule3D:  # también los extremos: toda la superficie se retira lo mismo
					var height: float = shape.height + 2.0 * (radius - shape.radius)
					shape.radius = radius  # primero el radio: Godot no deja la altura por debajo de 2 radios
					shape.height = maxf(height, 2.0 * radius)
			if shape is SpringBoneCollisionCapsule3D:
				shape.height = maxf(shape.height, 2.0 * radius)
			shape.radius = radius


## Retira cada tira hasta que ningún punto que Godot prueba quede, quieto, a menos de «gap» (si tocara, el pelo se
## movería solo); si aun así toca (el punto le queda de lado), se quita (con Cabeza ×0,8 se movía quieto 27 mm).
static func _retreat(simulator: SpringBoneSimulator3D, skeleton: Skeleton3D, globals: Array[Transform3D], gap: float) -> void:
	var tested := _tested(simulator, globals)
	for shape: Node in simulator.get_children():
		if shape.name.begins_with("Tira"):
			shape.position_offset -= (shape.get_meta("cara") as Vector3) * _overlap(skeleton, shape, globals, tested, gap)
			if _overlap(skeleton, shape, globals, tested, gap) > HOLGURA["margen"]:
				simulator.remove_child(shape)
				shape.free()


## Los puntos que Godot prueba, quietos: cada articulación y la punta de su hueso.
static func _tested(simulator: SpringBoneSimulator3D, globals: Array[Transform3D]) -> PackedVector3Array:
	var tested := PackedVector3Array()
	for i in simulator.setting_count:
		for j in simulator.get_joint_count(i):
			tested.append(globals[simulator.get_joint_bone(i, j)].origin)
			if j + 1 < simulator.get_joint_count(i):
				tested.append(_tail(simulator, globals, i, j))
	return tested


## Cuánto se mete la tira, como mucho, en la distancia «gap» de los puntos.
static func _overlap(skeleton: Skeleton3D, shape: SpringBoneCollision3D, globals: Array[Transform3D],
		tested: PackedVector3Array, gap: float) -> float:
	var worst := 0.0
	for p in tested:
		worst = maxf(worst, gap - _distance(skeleton, shape, globals, p))
	return worst


## Por articulación (Godot ya no usa los valores del ajuste; los leídos tras refit no sirven: el freno sale 0):
## rigidez y freno del ajuste y radio = su holgura quieta − margen, con tope.
static func _joint_radii(simulator: SpringBoneSimulator3D, skeleton: Skeleton3D, globals: Array[Transform3D], base: float) -> void:
	var neck_y := globals[skeleton.find_bone("Neck")].origin.y
	for i in simulator.setting_count:
		var n := simulator.get_joint_count(i)
		simulator.set_individual_config(i, true)
		for j in n:
			simulator.set_joint_stiffness(i, j, simulator.get_stiffness(i) * simulator.get_stiffness_damping_curve(i).sample(float(j) / maxf(n - 1, 1)))
			simulator.set_joint_drag(i, j, simulator.get_drag(i))
			simulator.set_joint_gravity(i, j, simulator.get_gravity(i))
			simulator.set_joint_gravity_direction(i, j, simulator.get_gravity_direction(i))
			var at := globals[simulator.get_joint_bone(i, j)].origin
			var room := _clearance(simulator, skeleton, globals, at)
			if j + 1 < n:
				room = minf(room, _clearance(simulator, skeleton, globals, _tail(simulator, globals, i, j)))
			var top: float = HOLGURA["tope"] if at.y < neck_y else HOLGURA["tope_cabeza"]
			var tops: PackedFloat32Array = simulator.get_meta("topes", PackedFloat32Array())
			if i < tops.size() and tops[i] > 0.0:  # D6a: el de la cadena
				top = tops[i]
			simulator.set_joint_radius(i, j, clampf(room - HOLGURA["margen"], base, maxf(top, base)))


## Donde Godot prueba el choque de la articulación j: la punta de su hueso a la longitud sin la escala de Proporción.
static func _tail(simulator: SpringBoneSimulator3D, globals: Array[Transform3D], i: int, j: int) -> Vector3:
	var origin := globals[simulator.get_joint_bone(i, j)]
	var next := globals[simulator.get_joint_bone(i, j + 1)].origin
	return origin.origin + (next - origin.origin) / origin.basis.get_scale().x


## Distancia de un punto a la superficie del choque más cercano.
static func _clearance(simulator: SpringBoneSimulator3D, skeleton: Skeleton3D, globals: Array[Transform3D], point: Vector3) -> float:
	var best := INF
	for shape: Node in simulator.get_children():
		if shape is SpringBoneCollision3D:
			best = minf(best, _distance(skeleton, shape, globals, point))
	return best


## Distancia de un punto a la superficie de una colisión, colocada como la coloca Godot (su hueso sin la escala).
static func _distance(skeleton: Skeleton3D, shape: SpringBoneCollision3D, globals: Array[Transform3D], point: Vector3) -> float:
	var place := _frame(globals, skeleton.find_bone(shape.bone_name)) * Transform3D(Basis(shape.rotation_offset), shape.position_offset)
	if shape is SpringBoneCollisionCapsule3D:
		var axis := place.basis.y.normalized()
		var half: float = shape.height * 0.5 - shape.radius
		return point.distance_to(place.origin + axis * clampf((point - place.origin).dot(axis), -half, half)) - shape.radius
	return point.distance_to(place.origin) - shape.radius


## Escala de un hueso: la del ajuste «escalas» si la tiene (paso PE.5).
static func _scale(simulator: SpringBoneSimulator3D, skeleton: Skeleton3D, globals: Array[Transform3D], bone: int) -> float:
	return simulator.get_meta("escalas").get(skeleton.get_bone_name(bone), globals[bone].basis.get_scale().x)


## Marco de un hueso sin la escala.
static func _frame(globals: Array[Transform3D], bone: int) -> Transform3D:
	return Transform3D(globals[bone].basis.orthonormalized(), globals[bone].origin)


## D6b: los puntos (en el marco del hueso) del tramo [desde, hasta] (fracciones de ellos, por su altura a lo largo del
## hueso, de arriba abajo: el hueso de la pierna va hacia abajo, +Y del marco).
static func _stretch(points: PackedVector3Array, span: Array) -> PackedVector3Array:
	var heights := PackedFloat32Array()
	for p in points:
		heights.append(p.y)
	var low := _percentile(heights, span[0])
	var high := _percentile(heights, span[1])
	var out := PackedVector3Array()
	for p in points:
		if p.y >= low and p.y <= high:
			out.append(p)
	return out


## Los puntos del cuerpo de un hueso, en su marco.
static func _local(points: PackedVector3Array, owners: PackedInt32Array, bone: int, frame: Transform3D) -> PackedVector3Array:
	var mine := PackedVector3Array()
	for i in points.size():
		if owners[i] == bone:
			mine.append(frame.affine_inverse() * points[i])
	return mine


## Por vértice del cuerpo, el hueso que más pesa.
static func _owners(body: MeshInstance3D, skeleton: Skeleton3D) -> PackedInt32Array:
	var arrays := body.mesh.surface_get_arrays(0)
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var count := (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var per := bones.size() / count
	var owners := PackedInt32Array()
	owners.resize(count)
	for i in count:
		var best := 0
		for k in per:
			if weights[i * per + k] > weights[i * per + best]:
				best = k
		var bind := bones[i * per + best]
		var bone := body.skin.get_bind_bone(bind)
		owners[i] = bone if bone >= 0 else skeleton.find_bone(body.skin.get_bind_name(bind))
		if owners[i] >= 0 and skeleton.get_bone_name(owners[i]) == "Jaw":  # M6: la barbilla cuenta para la esfera de la cabeza
			owners[i] = skeleton.get_bone_parent(owners[i])
	return owners


## Coloca y mide una colisión con los puntos del hueso (en su marco sin escala).
static func _fit(shape: SpringBoneCollision3D, points: PackedVector3Array, frame: Transform3D, percentile: float) -> void:
	if shape is SpringBoneCollisionSphere3D:
		var center := Vector3.ZERO
		for p in points:
			center += p
		center /= points.size()
		var distances := PackedFloat32Array()
		for p in points:
			distances.append(p.distance_to(center))
		shape.position_offset = center
		shape.radius = _percentile(distances, percentile)
		# F12: su «piel», la esfera que cabe en la caja de la cabeza (la media se va a la cara, con más vértices)
		var low := Vector3.ZERO
		var high := Vector3.ZERO
		for axis in 3:
			var values := PackedFloat32Array()
			for p in points:
				values.append(p[axis])
			low[axis] = _percentile(values, 0.0)  # los extremos: lo alto del cráneo tiene pocos vértices
			high[axis] = _percentile(values, 1.0)
		var half := (high - low) * 0.5
		shape.set_meta("centro", (low + high) * 0.5)
		shape.set_meta("piel", minf(half.x, minf(half.y, half.z)))
		return
	var axis := Vector3.UP if shape.get_meta("eje") == "hueso" else (frame.basis.inverse() * Vector3.RIGHT).normalized()
	var along := PackedFloat32Array()
	var across := Vector3.ZERO
	for p in points:
		along.append(p.dot(axis))
		across += p - axis * p.dot(axis)
	across /= points.size()
	var radial := PackedFloat32Array()
	for p in points:
		radial.append((p - axis * p.dot(axis) - across).length())
	var radius := _percentile(radial, percentile)
	var low := _percentile(along, EXTENT)
	var high := _percentile(along, 1.0 - EXTENT)
	var capsule := shape as SpringBoneCollisionCapsule3D
	shape.position_offset = across + axis * (low + high) * 0.5
	shape.rotation_offset = Quaternion(Vector3.UP, axis)
	capsule.height = maxf(high - low, 2.0 * radius) + 2.0 * radius  # primero cabe el radio; luego la altura buena
	capsule.radius = radius
	capsule.height = maxf(high - low, 2.0 * radius)
	shape.set_meta("piel", _percentile(radial, INFLATE))


static func _percentile(values: PackedFloat32Array, fraction: float) -> float:
	var sorted := values.duplicate()
	sorted.sort()
	return sorted[clampi(int(fraction * (sorted.size() - 1)), 0, sorted.size() - 1)]
