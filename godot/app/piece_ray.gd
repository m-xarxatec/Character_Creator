extends RefCounted
# M61c2 (ruta/pasos/M61c_pintar_zonas.md): qué punto de una pieza puesta toca un rayo y sus UV, con la pose y las
# formas de ahora. Como ZoneRay (el cuerpo), en la CPU: la pieza que sigue al cuerpo, con MeshBaker (formas + huesos,
# superficie 0); el accesorio rígido, sus vértices (todas las superficies) con su transformación.
# refresh lee las posiciones (una vez por trazo: es lo caro); hit, en cada punto del trazo.
# Uso: var ray := PieceRay.new(); ray.refresh(view.meshes_of(key), species.skeleton)
#      if ray.hit(from, direction): ray.hit_uv, ray.hit_world

const MeshBaker := preload("../addons/creador/mesh_baker.gd")
const ZonePaint := preload("../addons/creador/zone_paint.gd")

var parts: Array[Dictionary] = []  # {"to_world", "points", "uvs", "indices"} por superficie con UV
var hit_uv := Vector2.INF  # UV del último punto tocado; INF si no tocó
var hit_world := Vector3.INF
var hit_part := -1  # índice en parts y primer índice del triángulo tocado (-1 si no tocó)
var hit_triangle := -1
var refresh_ms := 0


## Lee las posiciones de ahora de las mallas de la pieza.
func refresh(meshes: Array, skeleton: Skeleton3D) -> void:
	var start := Time.get_ticks_msec()
	parts.clear()
	for mesh: MeshInstance3D in meshes:
		var to_world := mesh.global_transform if mesh.is_inside_tree() else Transform3D.IDENTITY
		var skinned := mesh.skin != null and skeleton != null
		var baked: PackedVector3Array = MeshBaker.bake(mesh, skeleton)["vertices"] if skinned else PackedVector3Array()
		for surface in 1 if skinned else mesh.mesh.get_surface_count():
			var arrays := mesh.mesh.surface_get_arrays(surface)
			if arrays[Mesh.ARRAY_TEX_UV] == null:
				continue
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null \
				else PackedInt32Array(range((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()))
			parts.append({"to_world": to_world, "points": baked if skinned else arrays[Mesh.ARRAY_VERTEX],
				"uvs": arrays[Mesh.ARRAY_TEX_UV], "indices": indices})
	refresh_ms = Time.get_ticks_msec() - start


## Toca el rayo (en el mundo) la pieza: el triángulo más cercano; deja hit_uv y hit_world.
func hit(from: Vector3, direction: Vector3) -> bool:
	var best := INF
	hit_uv = Vector2.INF
	hit_world = Vector3.INF
	hit_part = -1
	hit_triangle = -1
	for p in parts.size():
		var part := parts[p]
		var to_world: Transform3D = part["to_world"]
		var local := to_world.affine_inverse()
		var origin := local * from
		var ray := (local.basis * direction).normalized()
		var points: PackedVector3Array = part["points"]
		var indices: PackedInt32Array = part["indices"]
		var found := -1
		var found_at := Vector3.ZERO
		for t in range(0, indices.size(), 3):
			var at: Variant = Geometry3D.ray_intersects_triangle(origin, ray, points[indices[t]], points[indices[t + 1]],
				points[indices[t + 2]])
			if at != null:
				var distance := from.distance_squared_to(to_world * (at as Vector3))
				if distance < best:
					best = distance
					found = t
					found_at = at
		if found >= 0:
			var uvs: PackedVector2Array = part["uvs"]
			hit_world = to_world * found_at
			hit_part = p
			hit_triangle = found
			hit_uv = ZonePaint.uv_at(points[indices[found]], points[indices[found + 1]], points[indices[found + 2]],
				uvs[indices[found]], uvs[indices[found + 1]], uvs[indices[found + 2]], found_at)
	return hit_uv != Vector2.INF
