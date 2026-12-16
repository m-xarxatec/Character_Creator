class_name LimbBones
extends RefCounted
## D14 (ficha `ruta/pasos/D14_huesos_largos_gruesos.md`; ARQUITECTURA §2.2, D23 a): deslizadores Proporción de largo y
## grosor de hueso, sin escala en la pose (los huesos siguen rígidos: sin cizalla al animar).
##
## Uso (CharacterUpdater, justo después de SkeletonRefit.apply, que deja reposos y binds recién hechos):
##   LimbBones.apply(species.skeleton, species.mesh.skin, LimbBones.factors(values, species.sliders))
## En el CSV, decr e incr son "largo:Hueso+Hueso=x" o "grosor:Hueso+Hueso=x" (tipo Proporción; valor → factor como
## "escala:": 0 → x de decr, neutro → 1, 1 → x de incr). Con dos lados, _l son los huesos Left… y _r los Right….
## Por hueso, S = largo a lo largo de su eje y grosor en las dos perpendiculares; el eje es la posición de reposo del
## hueso siguiente (el primer hijo en BONE_NEXT), en el espacio del hueso: no se supone que sea Y.
## - La bind pose del hueso pasa a S × bind: sus vértices se estiran o engordan alrededor de su cabeza (no se hereda).
## - Largo: el reposo (y la pose) del hueso siguiente pasa a S × su posición; su bind no cambia, así que lo que cuelga
##   de él se traslada entero. Va en el reposo porque el horneado (CharacterBaker) pone la pose igual al reposo.
## - Un factor exactamente 1 no toca nada: el neutro queda idéntico byte a byte.

const PREFIXES := ["largo:", "grosor:"]
## Hueso → el siguiente de la cadena (sin lado): de él sale el eje y es el que se desplaza con el largo.
const BONE_NEXT := {"UpperArm": "LowerArm", "LowerArm": "Hand", "UpperLeg": "LowerLeg", "LowerLeg": "Foot"}


## ¿Es una fila de largo o grosor de hueso? (Proportions deja estas filas para aquí.)
static func is_limb_row(row: Dictionary) -> bool:
	return row["tipo"] == "Proporción" and PREFIXES.any(func(prefix: String) -> bool: return row["decr"].begins_with(prefix))


## {hueso con lado: Vector2(largo, grosor)} de cada valor (los que faltan, neutros).
static func factors(values: Dictionary, sliders: Array) -> Dictionary:
	var result := {}
	for row: Dictionary in sliders:
		if not is_limb_row(row):
			continue
		var low := _parse(row["decr"])
		var high := _parse(row["incr"])
		var n := float(row["neutro"])
		for side: String in (["_l", "_r"] if row["lados"] == "2" else [""]):
			var v: float = values.get(row["id"] + side, n)
			var factor := lerpf(low[2], 1.0, v / n) if v < n else lerpf(1.0, high[2], (v - n) / (1.0 - n))
			for bone: String in low[1]:
				var key := _bone(bone, side)
				var pair: Vector2 = result.get(key, Vector2.ONE)
				pair[0 if low[0] == "largo:" else 1] = factor
				result[key] = pair
	return result


## Pone el largo y el grosor de cada hueso de factors (factors()) en el reposo del siguiente y en los binds de skin.
static func apply(skeleton: Skeleton3D, skin: Skin, factors: Dictionary) -> void:
	for bone_name: String in factors:
		var pair: Vector2 = factors[bone_name]
		var bone := skeleton.find_bone(bone_name)
		var next := skeleton.find_bone(_next(bone_name))
		if pair == Vector2.ONE or bone < 0 or next < 0:
			continue
		var rest := skeleton.get_bone_rest(next)
		var stretch := stretch_basis(rest.origin.normalized(), pair.x, pair.y)
		rest.origin = stretch * rest.origin
		skeleton.set_bone_rest(next, rest)
		skeleton.set_bone_pose_position(next, rest.origin)
		for i in skin.get_bind_count():
			var bind_bone := skin.get_bind_bone(i)
			if bind_bone < 0:
				bind_bone = skeleton.find_bone(skin.get_bind_name(i))
			if bind_bone == bone:
				skin.set_bind_pose(i, Transform3D(stretch, Vector3.ZERO) * skin.get_bind_pose(i))


## Escala length a lo largo de axis (unitario) y girth en las dos perpendiculares: girth·I + (length − girth)·axis·axisᵀ.
static func stretch_basis(axis: Vector3, length: float, girth: float) -> Basis:
	var along := length - girth
	return Basis(Vector3(girth, 0, 0) + axis * axis.x * along, Vector3(0, girth, 0) + axis * axis.y * along,
		Vector3(0, 0, girth) + axis * axis.z * along)


## "largo:UpperArm+LowerArm=0.7" → ["largo:", ["UpperArm", "LowerArm"], 0.7]
static func _parse(text: String) -> Array:
	var prefix: String = PREFIXES.filter(func(p: String) -> bool: return text.begins_with(p))[0]
	var parts := text.trim_prefix(prefix).split("=")
	return [prefix, Array(parts[0].split("+")), float(parts[1])]


static func _bone(bone: String, side: String) -> String:
	return {"_l": "Left", "_r": "Right"}.get(side, "") + bone


## "LeftUpperArm" → "LeftLowerArm"
static func _next(bone_name: String) -> String:
	for side: String in ["Left", "Right", ""]:
		var bare := bone_name.trim_prefix(side)
		if bone_name.begins_with(side) and BONE_NEXT.has(bare):
			return side + BONE_NEXT[bare]
	return ""
