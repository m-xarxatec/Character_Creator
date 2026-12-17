class_name RigidShapes
extends RefCounted
## M47a (ficha `ruta/pasos/M47_piezas_rigidas_ligeras.md` §8): piezas que siguen al cuerpo cuyas formas mueven la pieza
## entera, sin deformarla: cada forma es una traslación t o una caja (escala por ejes s y traslación t; residuo ≤ TOL).
## Esas formas no se suben a la tarjeta: la malla se queda sin ellas y la pieza guarda, por forma, [t, s] (meta
## «rigid_shapes» de la MeshInstance3D). BodyPiece.follow compone con los pesos del cuerpo X = escala 1 + Σ w·(s − 1)
## y traslación Σ w·t (las formas son lineales: exacto) y la pone en cada bind pose (bind × X); la guarda en el meta
## «rigid_x» para quien necesita las posiciones con formas sin la piel (PieceChains). Todo lo que pasa por la piel
## (MeshBaker, CharacterBaker, la exportación) sale igual sin tocarlo.
## Las expresiones (expr_*) de una pieza rígida se quitan sin más (decisión del usuario, 2026-12-17): un casco no se
## mueve al abrir la boca, ni en el editor ni en el .glb. No se miran (se quedan con sus formas) las que no cuelgan
## enteras de un solo hueso (las rígidas de la ficha sí; así no se leen de la tarjeta las formas de las prendas grandes,
## cientos de MB; aprobado por el usuario).
## M47b: una pieza con «rigida» en su ficha trae ya el meta (PackLibrary.load_piece) y un .glb sin formas: no se detecta.
## Uso:
##   var shapes := RigidShapes.detect(mesh_instance.mesh)   # {forma: [t, s]} o {} (no todas rígidas, o sin formas)
##   RigidShapes.strip(mesh_instance, shapes)                # la misma malla sin formas; shapes en el meta
##   var x := RigidShapes.compose(RigidShapes.shapes_of(mesh_instance), weights)   # weights: {forma: peso}
##   var x := RigidShapes.transform_of(mesh_instance)        # la X de ahora (IDENTITY si no es rígida)

const ShapeWeights := preload("shape_weights.gd")

const TOL := 0.00001  # metros (0,01 mm): residuo máximo de un vértice frente a su traslación o caja
const SHAPES_META := &"rigid_shapes"
const X_META := &"rigid_x"


## {nombre de forma: [t, s]} si todas las formas de la malla (menos las expresiones, que no cuentan) son traslación o
## caja; {} si alguna no o si no tiene.
static func detect(mesh: Mesh) -> Dictionary:
	var array_mesh := mesh as ArrayMesh
	if array_mesh == null or array_mesh.get_blend_shape_count() == 0 or not _one_bone(array_mesh):
		return {}
	var base := PackedVector3Array()
	var moved: Array[PackedVector3Array] = []
	moved.resize(array_mesh.get_blend_shape_count())
	for surface in array_mesh.get_surface_count():
		base.append_array(array_mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX])
		var shapes := array_mesh.surface_get_blend_shape_arrays(surface)
		for k in shapes.size():
			moved[k].append_array(shapes[k][Mesh.ARRAY_VERTEX])
	var out := {}
	for k in moved.size():
		if ShapeWeights.is_expression(array_mesh.get_blend_shape_name(k)):
			continue
		var fit := fit_shape(base, moved[k])
		if fit.is_empty():
			return {}
		out[String(array_mesh.get_blend_shape_name(k))] = fit
	return out


## Si todos los vértices de la malla van enteros (peso 1) a un mismo hueso.
static func _one_bone(mesh: ArrayMesh) -> bool:
	var bone := -1
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES] if arrays[Mesh.ARRAY_BONES] != null else PackedInt32Array()
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS] if arrays[Mesh.ARRAY_WEIGHTS] != null else PackedFloat32Array()
		for k in weights.size():
			if weights[k] > 0.0:
				if weights[k] < 0.999 or (bone >= 0 and bones[k] != bone):
					return false
				bone = bones[k]
	return bone >= 0


## [t, s] de una forma (posiciones absolutas, como las da Godot): traslación si basta (s = 1 exacto), si no caja por
## mínimos cuadrados en cada eje; [] si el residuo pasa de TOL. Las sumas, en float de 64 bits (Vector3 es de 32: con
## 55 000 vértices la media se iba 0,4 mm).
static func fit_shape(base: PackedVector3Array, shape: PackedVector3Array) -> Array:
	if base.is_empty() or shape.size() != base.size():
		return []
	var n := float(base.size())
	var t := Vector3.ZERO
	var s := Vector3.ONE
	for a in 3:
		var sum_p := 0.0
		var sum_q := 0.0
		for i in base.size():
			sum_p += base[i][a]
			sum_q += shape[i][a]
		t[a] = (sum_q - sum_p) / n
	if _residual(base, shape, t, s) <= TOL:
		return [t, s]
	for a in 3:
		var mean_p := 0.0
		var mean_q := 0.0
		for i in base.size():
			mean_p += base[i][a]
			mean_q += shape[i][a]
		mean_p /= n
		mean_q /= n
		var cov := 0.0
		var spread := 0.0
		for i in base.size():
			cov += (base[i][a] - mean_p) * (shape[i][a] - mean_q)
			spread += (base[i][a] - mean_p) * (base[i][a] - mean_p)
		s[a] = cov / spread if spread > 0.0 else 1.0
		t[a] = mean_q - s[a] * mean_p
	return [t, s] if _residual(base, shape, t, s) <= TOL else []


## Lo que más se aparta un vértice de la forma de s·p + t.
static func _residual(base: PackedVector3Array, shape: PackedVector3Array, t: Vector3, s: Vector3) -> float:
	var worst := 0.0
	for i in base.size():
		worst = maxf(worst, (s * base[i] + t - shape[i]).length())
	return worst


## Cambia la malla de la pieza por la misma sin formas (superficies, material, nombre) y guarda shapes en el meta.
## La piel no cambia. Sin shapes, no hace nada.
static func strip(piece: MeshInstance3D, shapes: Dictionary) -> void:
	if shapes.is_empty():
		return
	var source := piece.mesh as ArrayMesh
	var mesh := ArrayMesh.new()
	for surface in source.get_surface_count():
		mesh.add_surface_from_arrays(source.surface_get_primitive_type(surface), source.surface_get_arrays(surface), [],
			{}, source.surface_get_format(surface) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		mesh.surface_set_material(surface, source.surface_get_material(surface))
		mesh.surface_set_name(surface, source.surface_get_name(surface))
	mesh.resource_name = source.resource_name
	piece.mesh = mesh
	piece.set_meta(SHAPES_META, shapes)


## Las formas rígidas de la pieza ({} si no es rígida).
static func shapes_of(piece: MeshInstance3D) -> Dictionary:
	return piece.get_meta(SHAPES_META, {})


## X de los pesos {forma: peso}: escala por ejes 1 + Σ w·(s − 1) y traslación Σ w·t.
static func compose(shapes: Dictionary, weights: Dictionary) -> Transform3D:
	var scale := Vector3.ONE
	var move := Vector3.ZERO
	for name: String in shapes:
		var w: float = weights.get(name, 0.0)
		if w != 0.0:
			move += w * (shapes[name][0] as Vector3)
			scale += w * ((shapes[name][1] as Vector3) - Vector3.ONE)
	return Transform3D(Basis.from_scale(scale), move)


## La X que puso BodyPiece.follow (IDENTITY si la pieza no es rígida o aún no la ha seguido).
static func transform_of(piece: MeshInstance3D) -> Transform3D:
	return piece.get_meta(X_META, Transform3D.IDENTITY)
