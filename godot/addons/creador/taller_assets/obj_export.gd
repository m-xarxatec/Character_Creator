extends RefCounted
## M57a: escribe una pieza del Taller en .obj, con su .mtl (un material por región) y, si hay dibujo, su .png.
## Uso: ObjExport.write(malla, "/ruta/pieza.obj", [carpetas_prohibidas]) devuelve "" o el motivo.
## Godot dibuja de frente en sentido horario y OBJ en antihorario: cada triángulo sale (a, c, b).
## La V de la UV va hacia arriba en OBJ: se escribe 1 - v.


static func write(mesh: ArrayMesh, path: String, forbidden: PackedStringArray = PackedStringArray()) -> String:
	var target := ProjectSettings.globalize_path(path).simplify_path()
	if target.get_extension().to_lower() != "obj":
		return "El archivo debe acabar en .obj."
	for folder in forbidden:
		if target.begins_with(folder.simplify_path() + "/"):
			return "Exporta fuera de la biblioteca de piezas."
	if mesh == null or mesh.get_surface_count() == 0:
		return "No hay pieza que exportar."
	var base := target.get_basename()
	var mtl := _materials(mesh, base)
	if mtl == "":
		return "No se pudo escribir el dibujo de la pieza."
	var obj := "# GameMolde, Taller\nmtllib %s.mtl\no pieza\n" % base.get_file() + _geometry(mesh)
	if not _save(base + ".mtl", mtl) or not _save(target, obj):
		return "No se pudo escribir el .obj."
	return ""


static func _geometry(mesh: ArrayMesh) -> String:
	var lines := PackedStringArray()
	var offset := 0
	for i in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(i)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if indices.is_empty():
			indices = PackedInt32Array(range(points.size()))
		lines.append("g %s\nusemtl %s" % [_region(mesh, i), _region(mesh, i)])
		for p in points:
			lines.append("v %.6f %.6f %.6f" % [p.x, p.y, p.z])
		for n in normals:
			lines.append("vn %.6f %.6f %.6f" % [n.x, n.y, n.z])
		for uv in uvs:
			lines.append("vt %.6f %.6f" % [uv.x, 1.0 - uv.y])
		for t in range(0, indices.size(), 3):
			lines.append("f " + " ".join([_corner(indices[t], offset, normals, uvs),
				_corner(indices[t + 2], offset, normals, uvs), _corner(indices[t + 1], offset, normals, uvs)]))
		offset += points.size()
	return "\n".join(lines) + "\n"


## «v/vt/vn» con índices desde 1. Cada superficie tiene tantas normales y UV como vértices.
static func _corner(index: int, offset: int, normals: PackedVector3Array, uvs: PackedVector2Array) -> String:
	var k := str(index + offset + 1)
	if normals.is_empty():
		return k if uvs.is_empty() else "%s/%s" % [k, k]
	return "%s/%s/%s" % [k, k if not uvs.is_empty() else "", k]


static func _materials(mesh: ArrayMesh, base: String) -> String:
	var lines := PackedStringArray(["# GameMolde, Taller"])
	for i in mesh.get_surface_count():
		var material := mesh.surface_get_material(i) as BaseMaterial3D
		var color := material.albedo_color if material != null else Color.WHITE
		lines.append("newmtl %s\nKd %.4f %.4f %.4f\nd %.4f" % [_region(mesh, i), color.r, color.g, color.b, color.a])
		var texture := material.albedo_texture if material != null else null
		if texture != null:
			var png := "%s_%s.png" % [base.get_file(), _region(mesh, i)]
			if texture.get_image().save_png(base.get_base_dir().path_join(png)) != OK:
				return ""
			lines.append("map_Kd " + png)
	return "\n".join(lines) + "\n"


static func _region(mesh: ArrayMesh, i: int) -> String:
	var name := mesh.surface_get_name(i).validate_filename().replace(" ", "_")
	return name if name != "" else "region_%d" % i


static func _save(path: String, text: String) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(text)
	file.close()
	return true
