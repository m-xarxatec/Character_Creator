extends RefCounted
# Paso F18: contorno y volumen de una malla, sin interfaz ni suposiciones de especie (solo triángulos).
#   Contorno (waist_girth): se corta con un plano horizontal (y) los triángulos cuyos 3 vértices están en la máscara
#     (el torso, sin brazos), y se mide la envolvente convexa de los puntos del corte: una cinta métrica rodea la cintura
#     y no entra en el ombligo ni en los huecos. Es la envolvente de un solo lazo: sirve para el tronco, no para un corte
#     con dos piernas separadas.
#   Volumen (volume): teorema de la divergencia, suma de tetraedros con el origen. Es exacto si la malla es cerrada (con
#     los vértices soldados por posición); si tuviera agujeros, el error sería el de la superficie que falta.
# Todo en metros y metros cúbicos. El signo del volumen depende del giro de los triángulos: se devuelve su valor absoluto.
# Uso: var v := BodyGirth.volume(vertices, indices)   # m³
#      var c := BodyGirth.waist_girth(vertices, indices, y, mask)   # m; mask: 1 en los vértices que cuentan (vacío = todos)


## Volumen de la malla cerrada en m³.
static func volume(vertices: PackedVector3Array, indices: PackedInt32Array) -> float:
	var total := 0.0
	for i in range(0, indices.size(), 3):
		var a := vertices[indices[i]]
		total += a.dot(vertices[indices[i + 1]].cross(vertices[indices[i + 2]]))
	return absf(total) / 6.0


## Perímetro de la envolvente convexa del corte horizontal a la altura y; 0 si el plano no corta nada.
static func waist_girth(vertices: PackedVector3Array, indices: PackedInt32Array, y: float, mask := PackedByteArray()) -> float:
	return hull_perimeter(section_points(vertices, indices, y, mask))


## Puntos (x, z) donde el plano horizontal y corta las aristas de los triángulos cuyos 3 vértices están en la máscara.
static func section_points(vertices: PackedVector3Array, indices: PackedInt32Array, y: float,
		mask := PackedByteArray()) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in range(0, indices.size(), 3):
		var tri := [indices[i], indices[i + 1], indices[i + 2]]
		if not mask.is_empty() and not (mask[tri[0]] and mask[tri[1]] and mask[tri[2]]):
			continue
		for k in 3:
			var a := vertices[tri[k]]
			var b := vertices[tri[(k + 1) % 3]]
			if (a.y < y) != (b.y < y):  # la arista cruza el plano
				var p := a.lerp(b, (y - a.y) / (b.y - a.y))
				points.append(Vector2(p.x, p.z))
	return points


## Perímetro de la envolvente convexa de puntos 2D (cadena monótona de Andrew); 0 si hay menos de 3 distintos.
static func hull_perimeter(points: PackedVector2Array) -> float:
	var sorted := Array(points)
	sorted.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x or (a.x == b.x and a.y < b.y))
	if sorted.size() < 3:
		return 0.0
	var hull: Array[Vector2] = []
	for pass_index in 2:
		var start := hull.size()
		for p: Vector2 in sorted:
			while hull.size() >= start + 2 and _turn(hull[-2], hull[-1], p) <= 0.0:
				hull.pop_back()
			hull.append(p)
		hull.pop_back()
		sorted.reverse()
	var length := 0.0
	for i in hull.size():
		length += hull[i].distance_to(hull[(i + 1) % hull.size()])
	return length if hull.size() >= 3 else 0.0


## Producto cruz (b − a) × (c − a): > 0 si a→b→c gira a la izquierda.
static func _turn(a: Vector2, b: Vector2, c: Vector2) -> float:
	return (b - a).cross(c - a)
