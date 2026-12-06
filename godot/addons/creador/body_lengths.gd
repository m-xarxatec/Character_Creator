extends RefCounted
# Paso F5: medidas de longitud del cuerpo en metros, sin interfaz. Llamarla en pose de reposo (T).
#   span (envergadura): de punta de dedos a punta de dedos con los brazos en T, sumando huesos (el reposo del editor
#     no es la T): hombro a hombro + por cada lado hombro→codo→muñeca→dedo medio, con la punta = una falange más.
#   leg (pierna): de la articulación de la cadera (UpperLeg) al suelo (el punto más bajo).
#   shoulders (hombros): de articulación a articulación del hombro (UpperArm izquierdo y derecho).
# Uso: var l := BodyLengths.measure(puntos_ya_deformados, skeleton)   # {span, leg, shoulders}

const MeshBaker := preload("mesh_baker.gd")


static func measure(points: PackedVector3Array, skeleton: Skeleton3D) -> Dictionary:
	var bottom := INF
	for p: Vector3 in points:
		bottom = minf(bottom, p.y)
	var globals := MeshBaker.global_poses(skeleton)
	var joint := func(bone: String) -> Vector3: return globals[skeleton.find_bone(bone)].origin
	var hip_y: float = (joint.call("LeftUpperLeg").y + joint.call("RightUpperLeg").y) / 2.0
	var shoulders: float = joint.call("LeftUpperArm").distance_to(joint.call("RightUpperArm"))
	var span := shoulders
	for side in ["Left", "Right"]:
		var chain := ["UpperArm", "LowerArm", "Hand", "MiddleProximal", "MiddleIntermediate", "MiddleDistal"]
		for i in chain.size() - 1:
			span += joint.call(side + chain[i]).distance_to(joint.call(side + chain[i + 1]))
		span += joint.call(side + "MiddleIntermediate").distance_to(joint.call(side + "MiddleDistal"))
	return {"span": span, "leg": hip_y - bottom, "shoulders": shoulders}
