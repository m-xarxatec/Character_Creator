class_name DamageZones
extends RefCounted
## M36 (ruta/pasos/M36_zonas_de_dano.md): zonas de daño del personaje exportado, una forma de choque por zona. Sin interfaz.
##
## Uso (GlbExporter.finish, con la casilla «Zonas de daño»):
##   DamageZones.add(character, body_arrays)
## Por zona: BoneAttachment3D "zona_<id>_attachment" (hijo del esqueleto, como los anclajes) → AnimatableBody3D
## "zona_<id>" → CollisionShape3D "zona_<id>_forma". En el .glb van como OMI_physics_body (cinemático) y
## OMI_physics_shape: Godot los escribe y los lee (un Area3D pierde la forma en Godot 4.7.2, medido).
## Cada forma se mide con los vértices del cuerpo cuyo hueso con más peso es de la zona, en el marco de su hueso en
## reposo (la pose T horneada, ya con los deslizadores): caja = la de sus vértices; esfera = su centro y la mitad del
## lado mayor; cápsula = a lo largo del eje hueso → punta, radio = media de los dos semiejes perpendiculares.

const SIDES := {"l": "Left", "r": "Right"}
const FINGERS := ["Thumb", "Index", "Middle", "Ring", "Little"]
const SEGMENTS := ["Metacarpal", "Proximal", "Intermediate", "Distal"]
## id, hueso, punta (eje de la cápsula; "" si no es cápsula), forma, huesos que la miden.
const ZONES := [
	["cabeza", "Head", "", "esfera", ["Head", "Jaw", "LeftEye", "RightEye"]],
	["cuello", "Neck", "Head", "capsula", ["Neck"]],
	["torso", "Chest", "Neck", "capsula", ["Spine", "Chest", "UpperChest", "LeftShoulder", "RightShoulder"]],
	["cadera", "Hips", "Spine", "capsula", ["Hips"]],
]
## Las mismas, por lado: "{s}" = Left o Right; la mano lleva además los dedos.
const SIDE_ZONES := [
	["brazo", "{s}UpperArm", "{s}LowerArm", "capsula", ["{s}UpperArm"]],
	["antebrazo", "{s}LowerArm", "{s}Hand", "capsula", ["{s}LowerArm"]],
	["mano", "{s}Hand", "", "caja", ["{s}Hand"]],
	["muslo", "{s}UpperLeg", "{s}LowerLeg", "capsula", ["{s}UpperLeg"]],
	["pierna", "{s}LowerLeg", "{s}Foot", "capsula", ["{s}LowerLeg"]],
	["pie", "{s}Foot", "", "caja", ["{s}Foot", "{s}Toes"]],
]


## Todas las zonas: {id, bone, tip, shape, bones}.
static func zones() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for row: Array in ZONES:
		out.append({"id": row[0], "bone": row[1], "tip": row[2], "shape": row[3], "bones": row[4]})
	for side: String in SIDES:
		for row: Array in SIDE_ZONES:
			var bones: Array = (row[4] as Array).map(func(b: String) -> String: return b.replace("{s}", SIDES[side]))
			if row[0] == "mano":
				for finger: String in FINGERS:
					for segment: String in SEGMENTS:
						bones.append(SIDES[side] + finger + segment)
			out.append({"id": "%s_%s" % [row[0], side], "bone": String(row[1]).replace("{s}", SIDES[side]),
				"tip": String(row[2]).replace("{s}", SIDES[side]), "shape": row[3], "bones": bones})
	return out


## Añade las zonas al esqueleto del personaje exportado. arrays: los del cuerpo (primer hijo del esqueleto).
static func add(character: Node3D, arrays: Array) -> void:
	var skeleton := character.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var points := _points_by_bone(skeleton, (skeleton.get_child(0) as MeshInstance3D).skin, arrays)
	for zone: Dictionary in zones():
		var bone := skeleton.find_bone(zone["bone"])
		var to_local := skeleton.get_bone_global_rest(bone).affine_inverse() if bone >= 0 else Transform3D()
		var local := []
		for name: String in zone["bones"]:
			for p: Vector3 in points.get(skeleton.find_bone(name), []):
				local.append(to_local * p)
		if bone < 0 or local.is_empty():
			continue
		var holder := BoneAttachment3D.new()
		holder.name = "zona_%s_attachment" % zone["id"]
		skeleton.add_child(holder)
		holder.bone_name = zone["bone"]
		var body := AnimatableBody3D.new()
		body.name = "zona_" + zone["id"]
		holder.add_child(body)
		var shape := CollisionShape3D.new()
		shape.name = body.name + "_forma"
		body.add_child(shape)
		var tip := skeleton.find_bone(zone["tip"])
		var axis := (to_local * skeleton.get_bone_global_rest(tip).origin).normalized() if tip >= 0 else Vector3.UP
		_fit(shape, zone["shape"], local, axis)


## Hueso → puntos (en el espacio del esqueleto) de los vértices en los que ese hueso tiene más peso.
static func _points_by_bone(skeleton: Skeleton3D, skin: Skin, arrays: Array) -> Dictionary:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var per := bones.size() / vertices.size()
	var to_model := []  # bind → reposo global del hueso × bind pose
	for i in skin.get_bind_count():
		to_model.append(skeleton.get_bone_global_rest(skin.get_bind_bone(i)) * skin.get_bind_pose(i))
	var out := {}
	for v in vertices.size():
		var best := v * per
		for k in range(v * per + 1, v * per + per):
			if weights[k] > weights[best]:
				best = k
		var bone := skin.get_bind_bone(bones[best])
		if not out.has(bone):
			out[bone] = []
		out[bone].append(to_model[bones[best]] * vertices[v])
	return out


## La forma y su posición en el marco del hueso. axis: hacia la punta (cápsula).
static func _fit(node: CollisionShape3D, kind: String, points: Array, axis: Vector3) -> void:
	var frame := Basis()
	if kind == "capsula":
		var x := (Vector3.FORWARD if absf(axis.z) < 0.9 else Vector3.RIGHT).cross(axis).normalized()
		frame = Basis(x, axis, x.cross(axis))
	var box := AABB(frame.transposed() * (points[0] as Vector3), Vector3.ZERO)
	for p: Vector3 in points:
		box = box.expand(frame.transposed() * p)
	node.transform = Transform3D(frame, frame * box.get_center())
	match kind:
		"caja":
			var shape := BoxShape3D.new()
			shape.size = box.size
			node.shape = shape
		"esfera":
			var shape := SphereShape3D.new()
			shape.radius = box.size[box.get_longest_axis_index()] / 2.0
			node.shape = shape
		_:
			var shape := CapsuleShape3D.new()
			shape.radius = (box.size.x + box.size.z) / 4.0
			shape.height = maxf(box.size.y, 2.0 * shape.radius)
			node.shape = shape
