extends SceneTree
## Paso PO.4a (ruta/pasos/PO4_piercings.md §5.1): elige los puntos de piercing de la humana en su malla base (en
## reposo, sin formas) con una regla geométrica por punto y escribe datos/<especie>/piercings.json. Imprime los índices.
## Reglas (s = mitad de la distancia entre los ojos, LeftEye.x; +X = izquierda del personaje, +Z = delante):
## - lóbulo: la oreja = los vértices de la cabeza con |x| ≥ EAR_X × el más ancho; el rayo desde fuera (±X) a
##   LOBE_UP por encima de su vértice más bajo. Cuelga hacia abajo.
## - hélix: el rayo desde fuera a HELIX_DOWN por debajo de su vértice más alto. Cuelga hacia arriba (rodea el borde).
## - ceja: el rayo desde delante en (1,5·s, LeftEye.y + 0,75·s). La barra va en vertical.
## - aleta de la nariz: el rayo desde delante y un poco desde el lado en (0,35·s, entre la base y la punta de la nariz).
## - septum: el rayo desde abajo en la línea media, entre la base y la punta de la nariz; atraviesa de lado (X).
## - labio: el perfil de la línea media (rayos desde delante): bajo la nariz, el segundo saliente (labio inferior),
##   LIP_DOWN más abajo. Cuelga hacia arriba (rodea el borde del labio).
## - ombligo: en la línea media del vientre (entre Spine y Chest), el vértice con más vecinos a NAVEL_R; su vértice de
##   la línea media más alto a esa distancia (el borde de arriba). Cuelga hacia abajo.
## «giro» = el giro de la pieza en el marco del punto (PiercingPoints.frame) para que atraviese y cuelgue así.
## Uso (desde la raíz del repositorio):
##   (ulimit -v 4000000; timeout 120 godot --headless --path godot -s ../scripts/elegir_puntos_piercing.gd)

const SpeciesData := preload("res://addons/creador/species_data.gd")
const PiercingPoints := preload("res://addons/creador/piercing_points.gd")
const FOLDER := "res://datos/humana"
const EAR_X := 0.88
const LOBE_UP := 0.004  # metros
const HELIX_DOWN := 0.004
const LIP_DOWN := 0.003
const NAVEL_R := 0.012
const FAR := 0.3

var vertices: PackedVector3Array
var normals: PackedVector3Array
var colors: PackedColorArray
var index: PackedInt32Array
var head := PackedByteArray()  # 1 = pesa sobre todo en la cabeza (Head, Jaw)


func _initialize() -> void:
	var species := SpeciesData.new()
	if species.load_folder(FOLDER) != "":
		push_error(species.error)
		quit(1)
		return
	var arrays := species.mesh.mesh.surface_get_arrays(0)
	vertices = arrays[Mesh.ARRAY_VERTEX]
	normals = arrays[Mesh.ARRAY_NORMAL]
	colors = arrays[Mesh.ARRAY_COLOR]
	index = arrays[Mesh.ARRAY_INDEX]
	_mark_head(species.skeleton, species.mesh.skin, arrays[Mesh.ARRAY_BONES], arrays[Mesh.ARRAY_WEIGHTS])
	var skeleton := species.skeleton
	var eye := skeleton.get_bone_global_rest(skeleton.find_bone("LeftEye")).origin
	var points := []
	for side: float in [1.0, -1.0]:
		points.append(_ear(side, true))
		points.append(_ear(side, false))
	for side: float in [1.0, -1.0]:
		points.append(_brow(side, eye))
	var nose := _nose()
	for side: float in [1.0, -1.0]:
		points.append(_nostril(side, eye, nose))
	points.append(_septum(nose))
	points.append(_lip(nose))
	var spine := skeleton.get_bone_global_rest(skeleton.find_bone("Spine")).origin.y
	var chest := skeleton.get_bone_global_rest(skeleton.find_bone("Chest")).origin.y
	points.append(_navel(spine, chest))
	var lines := PackedStringArray()  # un punto por línea
	for point: Dictionary in points:
		print("%-10s vértices %s  baricéntricas %s  giro %s" % [point["id"], point["vertices"], point["baricentricas"], point["giro"]])
		lines.append("\t\t" + JSON.stringify(point, "", false))
	var note := "PO.4a: puntos de piercing de la humana. Lo escribe scripts/elegir_puntos_piercing.gd (no editar a mano)."
	var file := FileAccess.open(FOLDER.path_join(SpeciesData.PIERCINGS_FILE), FileAccess.WRITE)
	file.store_string("{\n\t\"_nota\": %s,\n\t\"puntos\": [\n%s\n\t]\n}\n" % [JSON.stringify(note), ",\n".join(lines)])
	file.close()
	print("escrito ", FOLDER.path_join(SpeciesData.PIERCINGS_FILE))
	species.scene.free()
	quit()


func _mark_head(skeleton: Skeleton3D, skin: Skin, bones: PackedInt32Array, weights: PackedFloat32Array) -> void:
	var per := bones.size() / vertices.size()
	head.resize(vertices.size())
	for i in vertices.size():
		var weight := 0.0
		for k in range(i * per, i * per + per):
			if String(skeleton.get_bone_name(skin.get_bind_bone(bones[k]))) in ["Head", "Jaw"]:
				weight += weights[k]
		head[i] = 1 if weight >= 0.5 else 0


## Lóbulo (lobe = true) u hélix de un lado.
func _ear(side: float, lobe: bool) -> Dictionary:
	var widest := 0.0
	for i in vertices.size():
		if head[i]:
			widest = maxf(widest, vertices[i].x * side)
	var low := -1
	var high := -1
	for i in vertices.size():
		if head[i] and vertices[i].x * side >= EAR_X * widest:
			if low < 0 or vertices[i].y < vertices[low].y:
				low = i
			if high < 0 or vertices[i].y > vertices[high].y:
				high = i
	var at := vertices[low] + Vector3(0.0, LOBE_UP, 0.0) if lobe else vertices[high] - Vector3(0.0, HELIX_DOWN, 0.0)
	var hit := _ray(Vector3(side * FAR, at.y, at.z), Vector3(-side, 0.0, 0.0), _faces(func(i: int) -> bool: return head[i] == 1))
	var name := ("Lóbulo " if lobe else "Hélix ") + ("izquierdo" if side > 0.0 else "derecho")
	var id := ("lobulo_" if lobe else "helix_") + ("l" if side > 0.0 else "r")
	return _point(id, name, hit, Vector3.ZERO, Vector3.DOWN if lobe else Vector3.UP, _mirror(id))


func _brow(side: float, eye: Vector3) -> Dictionary:
	var hit := _ray(Vector3(side * 1.5 * eye.x, eye.y + 0.75 * eye.x, FAR), Vector3.FORWARD, _front_face())
	var id := "ceja_" + ("l" if side > 0.0 else "r")
	return _point(id, "Ceja " + ("izquierda" if side > 0.0 else "derecha"), hit, Vector3.ZERO, Vector3.UP, _mirror(id))


## {tip, base}: la punta de la nariz (el vértice de la cabeza más adelantado de la línea media) y su base (el menos
## adelantado de la línea media entre la punta y 2 cm más abajo, por delante de la boca).
func _nose() -> Dictionary:
	var tip := -1
	for i in vertices.size():
		if head[i] and absf(vertices[i].x) < 0.0015 and colors[i].g > 0.5 and (tip < 0 or vertices[i].z > vertices[tip].z):
			tip = i
	var base := -1
	for i in vertices.size():
		var v := vertices[i]
		if head[i] and absf(v.x) < 0.0015 and colors[i].g > 0.5 and v.y < vertices[tip].y and v.y > vertices[tip].y - 0.02 \
				and v.z > vertices[tip].z - 0.03 and (base < 0 or v.z < vertices[base].z):
			base = i
	print("nariz: punta %d %s, base %d %s" % [tip, vertices[tip], base, vertices[base]])
	return {"tip": vertices[tip], "base": vertices[base]}


func _nostril(side: float, eye: Vector3, nose: Dictionary) -> Dictionary:
	var tip: Vector3 = nose["tip"]
	var base: Vector3 = nose["base"]
	var through := Vector3(side * 0.35 * eye.x, base.y + 0.4 * (tip.y - base.y), tip.z)
	var direction := Vector3(-side * 0.4, 0.0, -1.0).normalized()
	var hit := _ray(through - direction * FAR, direction, _front_face())
	var id := "nariz_" + ("l" if side > 0.0 else "r")
	return _point(id, "Aleta " + ("izquierda" if side > 0.0 else "derecha") + " de la nariz", hit, Vector3.ZERO, Vector3.DOWN,
		_mirror(id))


func _septum(nose: Dictionary) -> Dictionary:
	var tip: Vector3 = nose["tip"]
	var base: Vector3 = nose["base"]
	var hit := _ray(Vector3(0.0, base.y, base.z + 0.5 * (tip.z - base.z)), Vector3.UP, _front_face())
	return _point("septum", "Septum", hit, Vector3.RIGHT, Vector3.DOWN, "")


## Labio inferior: perfil de la línea media cada 0,5 mm bajo la base de la nariz; segundo máximo de z.
func _lip(nose: Dictionary) -> Dictionary:
	var faces := _front_face()
	var base: Vector3 = nose["base"]
	var profile := []  # [y, z]
	for k in 120:
		var y := base.y - 0.0005 * k
		var hit := _ray(Vector3(0.0, y, FAR), Vector3.FORWARD, faces)
		profile.append([y, hit["at"].z if not hit.is_empty() else -INF])
	var peaks := []
	for k in range(1, profile.size() - 1):
		if profile[k][1] >= profile[k - 1][1] and profile[k][1] > profile[k + 1][1]:
			peaks.append(profile[k][0])
	print("labio: salientes del perfil en y = ", peaks.slice(0, 3))
	var hit := _ray(Vector3(0.0, peaks[1] - LIP_DOWN, FAR), Vector3.FORWARD, faces)
	return _point("labio", "Labio inferior", hit, Vector3.ZERO, Vector3.UP, "")


func _navel(spine: float, chest: float) -> Dictionary:
	var middle := []
	for i in vertices.size():
		if absf(vertices[i].x) < 0.001 and vertices[i].z > 0.0 and vertices[i].y > spine and vertices[i].y < chest and not head[i]:
			middle.append(i)
	var best := -1
	var most := 0
	for i: int in middle:
		var count := 0
		for j in vertices.size():
			if vertices[j].distance_to(vertices[i]) < NAVEL_R:
				count += 1
		if count > most:
			most = count
			best = i
	var top := best
	for i: int in middle:
		if vertices[i].distance_to(vertices[best]) < NAVEL_R and vertices[i].y > vertices[top].y:
			top = i
	print("ombligo: centro %d %s, borde de arriba %d %s" % [best, vertices[best], top, vertices[top]])
	var hit := _ray(Vector3(0.0, vertices[top].y, FAR), Vector3.FORWARD,
		_faces(func(i: int) -> bool: return absf(vertices[i].x) < 0.05 and vertices[i].z > 0.0 and not head[i]))
	return _point("ombligo", "Ombligo", hit, Vector3.ZERO, Vector3.DOWN, "")


func _mirror(id: String) -> String:
	return id.trim_suffix("_l") + "_r" if id.ends_with("_l") else id.trim_suffix("_r") + "_l"


## Las caras de la cabeza por delante (z > 0), fuera de la bolsa de la boca.
func _front_face() -> PackedInt32Array:
	return _faces(func(i: int) -> bool: return head[i] == 1 and vertices[i].z > 0.0 and colors[i].g > 0.5)


## Los triángulos (su primer índice) con los tres vértices que cumplen keep.
func _faces(keep: Callable) -> PackedInt32Array:
	var out := PackedInt32Array()
	for t in range(0, index.size(), 3):
		if keep.call(index[t]) and keep.call(index[t + 1]) and keep.call(index[t + 2]):
			out.append(t)
	return out


## El primer triángulo de faces que corta el rayo (Möller-Trumbore): {"t", "at", "vertices", "baricentricas"}; {} si ninguno.
func _ray(origin: Vector3, direction: Vector3, faces: PackedInt32Array) -> Dictionary:
	var best := {}
	for t in faces:
		var a := vertices[index[t]]
		var b := vertices[index[t + 1]]
		var c := vertices[index[t + 2]]
		var ab := b - a
		var ac := c - a
		var p := direction.cross(ac)
		var det := ab.dot(p)
		if absf(det) < 1e-12:
			continue
		var s := origin - a
		var u := s.dot(p) / det
		var q := s.cross(ab)
		var v := direction.dot(q) / det
		var along := ac.dot(q) / det
		if u < 0.0 or v < 0.0 or u + v > 1.0 or along <= 0.0 or (not best.is_empty() and along >= best["t"]):
			continue
		best = {"t": along, "at": origin + direction * along,
			"vertices": [index[t], index[t + 1], index[t + 2]], "baricentricas": [1.0 - u - v, u, v]}
	return best


## El punto del json; giro: el de la pieza en el marco para que atraviese por through (cero: la normal) y cuelgue
## hacia hang.
func _point(id: String, name: String, hit: Dictionary, through: Vector3, hang: Vector3, mirror: String) -> Dictionary:
	if hit.is_empty():
		push_error("punto %s: el rayo no toca la malla" % id)
		return {}
	var bary := Vector3(hit["baricentricas"][0], hit["baricentricas"][1], hit["baricentricas"][2])
	var point := {"vertices": PackedInt32Array(hit["vertices"]), "baricentricas": bary}
	var corners := PackedVector3Array()
	for v: int in hit["vertices"]:
		corners.append(vertices[v])
	var frame := PiercingPoints.frame(point, corners, normals)
	var y := frame.basis.y if through == Vector3.ZERO else through.normalized()
	var z := (hang - y * hang.dot(y)).normalized()
	var wanted := Basis(y.cross(z), y, z)
	var turn := (frame.basis.transposed() * wanted).get_euler() * (180.0 / PI)
	return {"id": id, "nombre": name, "vertices": hit["vertices"],
		"baricentricas": [snappedf(bary.x, 1e-6), snappedf(bary.y, 1e-6), snappedf(bary.z, 1e-6)],
		"giro": [snappedf(turn.x, 0.01), snappedf(turn.y, 0.01), snappedf(turn.z, 0.01)], "espejo": mirror}
