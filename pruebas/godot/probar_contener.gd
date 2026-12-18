extends SceneTree
# D7 (ruta/pasos/D7_pelo_piezas_cruzan.md): una pieza «contenedor» mete dentro lo de otras ranuras.
# Núcleo (PieceContain): cada peinado de serie con la gorra holgada, la ajustada y el sombrero (D7a), con la cabeza
# neutra y ancha y alta; cada pantalón con cada bota (D7b); una correa alrededor de la cabeza (D7c, hecha aquí con la
# banda de la gorra). Ningún pelo cruza la pieza (entre su cara interior y 1 cm por fuera; lo que sale por debajo del
# borde puede seguir fuera) y ninguna pernera queda fuera de la caña; 4 cm bajo la gorra o 6 sobre la bota, nada se mueve.
# Vista (BodyView): poner la gorra mete el pelo, el .glb sale con el pelo dentro y quitarla devuelve la malla de antes.
# Sin ventana. Uso: (ulimit -v 4000000; timeout 300 godot --headless --path pruebas/godot -s probar_contener.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA')
# Que detecta el fallo: en PieceContain.squeeze, `continue` al principio del segundo bucle -> falla «fuera»; en
# Grid._blend, BAND = 30 -> falla «lejos no se mueve»; en BodyView._update_contain, no
# volver a la original -> falla «quitar la gorra devuelve la malla».

const OUTSIDE_TOL := 0.0005  # metros: fuera = más allá de la cara interior − esto (MARGIN es 1 mm)
const PIERCE := 0.01  # metros: pelo «cruzando» la gorra = fuera, hasta esto más allá de la cara interior
const STILL_MAX := 0.001  # PROVISIONAL: lo que está lejos de la pieza se mueve como mucho esto
const FAR := 0.04  # metros: «lejos» = más de esto bajo lo más bajo de la gorra
const FAR_LEGS := 0.06  # metros: o sobre lo más alto de la bota (la franja donde la pernera se recoge son ~4,3 cm)
const MS_MAX := 1200  # PROVISIONAL: medido ~100 ms un peinado y 873 ms un pantalón largo (cientos de formas)
const HATS := [["claude_gorras", "gorra_plana"], ["claude_gorras", "gorra_plana_ajustada"],
	["claude_sombreros", "sombrero_bruja"]]
const CASES := {"neutra": {}, "ancha y alta": {"head_width": 1.0, "head_height": 1.0}}
const BOOTS := [["claude_botas", "botas_medievales"], ["claude_botas_futuristas", "botas_futuristas"]]
const GLB := "user://d7_contener.glb"

var repo: String
var contain: GDScript
var pieces: GDScript
var library
var failures := 0
var worst_ms := 0


func _initialize() -> void:
	repo = ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	var core := repo.path_join("godot/addons/creador")
	contain = load(core.path_join("piece_contain.gd"))
	pieces = load(core.path_join("body_piece.gd"))
	library = load(core.path_join("pack_library.gd")).new()
	library.scan(PackedStringArray([repo.path_join("godot/packs")]))
	await process_frame
	var species = load(core.path_join("species_data.gd")).new()
	species.load_folder(repo.path_join("godot/datos/humana"))
	root.add_child(species.scene)
	var updater = load(core.path_join("character_updater.gd")).new(species)
	_check_specs()
	await _check_hair(species, updater)
	await _check_legs(species, updater)
	species.scene.free()
	await _check_view()
	print("  MEDIDA D7: lo más lento, %d ms" % worst_ms)
	check("meter tarda ≤ %d ms" % MS_MAX, worst_ms <= MS_MAX, "%d ms" % worst_ms)
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(0 if failures == 0 else 1)


func _check_specs() -> void:
	for pair: Array in HATS + BOOTS:
		check("%s trae «contiene»" % pair[1], not contain.spec_of(library.piece(pair[0], pair[1])).is_empty())
	check("«contiene» mal escrito no vale", contain.check({"ranuras": ["pelo"]}) != ""
		and contain.check({"ranuras": [], "centro": "Head"}) != "")


## D7a y D7c: cada peinado de serie con cada gorra o sombrero, y con una correa.
func _check_hair(species, updater) -> void:
	var hairs := []
	for pack_id: String in library.packs:
		for card: Dictionary in library.packs[pack_id]["datos"]["piezas"]:
			if card["ranura"] == "pelo" and card["sigue_al_cuerpo"] and not card.has("corte") and not card.has("derivada"):
				hairs.append([pack_id, card["id"]])
	check("hay peinados", hairs.size() >= 40, str(hairs.size()))
	for case: String in CASES:
		updater.update(CASES[case], true)
		for hat_id: Array in HATS + [["claude_gorras", "correa"]]:
			var strap: bool = hat_id[1] == "correa"
			var hat: MeshInstance3D = pieces.attach(library.load_piece("claude_gorras", "gorra_plana") if strap
				else library.load_piece(hat_id[0], hat_id[1]), species.skeleton)
			if strap:
				hat.mesh = _strap_of(hat.mesh)
			updater.pieces.append(hat)
			pieces.follow(hat, species.mesh)
			var spec := {"ranuras": ["pelo"], "centro": "Head"}
			var hull: PackedVector3Array = contain.current_points(hat.mesh, hat)
			var grid = contain.Grid.around(hull, _indices(hat.mesh), contain._center(hat, "Head"))
			var low := INF
			for p in hull:
				low = minf(low, p.y)
			var worst := [0, 0.0, ""]  # fuera, movido fuera de la zona, peinado
			var squeezed := 0
			for hair_id: Array in hairs:
				var hair: MeshInstance3D = pieces.attach(library.load_piece(hair_id[0], hair_id[1]), species.skeleton)
				if hair == null:
					check("%s carga" % hair_id[1], false)
					continue
				pieces.follow(hair, species.mesh)
				var res := _measure(hair, [[hat, spec]], grid, func(p: Vector3) -> bool: return p.y < low - FAR)
				squeezed += 1 if res[2] else 0
				if res[0] > worst[0] or res[1] > worst[1]:
					worst = [maxi(res[0], worst[0]), maxf(res[1], worst[1]), hair_id[1]]
				hair.free()
				await process_frame  # MeshBaker suelta las formas leídas
			updater.pieces.erase(hat)
			hat.free()
			print("  MEDIDA %s, cabeza %s: %d peinados metidos de %d; peor: %d vértices fuera, %.2f mm lejos (%s)" % [
				hat_id[1], case, squeezed, hairs.size(), worst[0], worst[1] * 1000, worst[2]])
			check("%s, cabeza %s: ningún pelo fuera" % [hat_id[1], case], worst[0] == 0, worst[2])
			check("%s, cabeza %s: lejos no se mueve" % [hat_id[1], case], worst[1] <= STILL_MAX, worst[2])
			check("%s, cabeza %s: mete algún peinado" % [hat_id[1], case], squeezed > 0)
	updater.update({}, true)


## D7b: cada pantalón (ranura ropa_piernas) con cada bota.
func _check_legs(species, updater) -> void:
	var fitter: GDScript = load(repo.path_join("godot/addons/creador/body_fit.gd"))
	var pants := []
	for pack_id: String in library.packs:
		for card: Dictionary in library.packs[pack_id]["datos"]["piezas"]:
			if card["ranura"] == "ropa_piernas" and card["sigue_al_cuerpo"] and not card.has("corte") and not card.has("derivada"):
				pants.append([pack_id, card["id"]])
	for boot_id: Array in BOOTS:
		var boot := _fitted(boot_id, species, fitter)
		updater.pieces.append(boot)
		pieces.follow(boot, species.mesh)
		var spec: Dictionary = contain.spec_of(library.piece(boot_id[0], boot_id[1]))
		var hull: PackedVector3Array = contain.current_points(boot.mesh, boot)
		var grids := []
		for bones: Array in contain.LEG_BONES:
			var axis: Array = contain._axis(boot, bones)
			grids.append([contain.Grid.along(hull, _indices(boot.mesh), axis[0], axis[1]), axis[2]])
		var high := -INF
		for p in hull:
			high = maxf(high, p.y)
		var worst := [0, 0.0, ""]
		var squeezed := 0
		for pant_id: Array in pants:
			var pant := _fitted(pant_id, species, fitter)
			if pant == null:
				continue
			pieces.follow(pant, species.mesh)
			var res := _measure(pant, [[boot, spec]], grids, func(p: Vector3) -> bool: return p.y > high + FAR_LEGS)
			squeezed += 1 if res[2] else 0
			if res[0] > worst[0] or res[1] > worst[1]:
				worst = [maxi(res[0], worst[0]), maxf(res[1], worst[1]), pant_id[1]]
			pant.free()
			await process_frame  # MeshBaker suelta las formas leídas
		updater.pieces.erase(boot)
		boot.free()
		print("  MEDIDA %s: %d pantalones metidos de %d; peor: %d vértices fuera, %.2f mm lejos (%s)" % [
			boot_id[1], squeezed, pants.size(), worst[0], worst[1] * 1000, worst[2]])
		check("%s: ninguna pernera fuera" % boot_id[1], worst[0] == 0, worst[2])
		check("%s: lejos no se mueve" % boot_id[1], worst[1] <= STILL_MAX, worst[2])
		check("%s: mete algún pantalón" % boot_id[1], squeezed > 0)


## [vértices fuera tras meter, lo más movido lejos del contenedor, si cambió]. grids: una Grid (pelo: fuera = cruzando,
## hasta PIERCE) o [[Grid, lado], …] (perneras: fuera = cualquier distancia); far: si un punto está lejos.
func _measure(inner: MeshInstance3D, holders: Array, grids: Variant, far := Callable()) -> Array:
	var original: ArrayMesh = inner.mesh
	var t := Time.get_ticks_msec()
	var result: ArrayMesh = contain.apply(original, inner, holders)
	worst_ms = maxi(worst_ms, Time.get_ticks_msec() - t)
	var before: PackedVector3Array = contain.current_points(original, inner)
	var after: PackedVector3Array = contain.current_points(result, inner)
	var list: Array = grids if grids is Array else [[grids, 0.0]]
	var reach := INF if grids is Array else PIERCE
	var outside := 0
	var still := 0.0
	for i in after.size():
		for pair: Array in list:
			if pair[1] * before[i].x < 0.0:
				continue
			var cell: int = pair[0].cell_of(after[i])
			var r: float = pair[0].radius_of(after[i]) - pair[0].inner[cell] if cell >= 0 else -INF
			if cell >= 0 and pair[0].weight[cell] == 1.0 and r > -OUTSIDE_TOL and r <= reach:
				outside += 1
		if far.is_valid() and far.call(before[i]):
			still = maxf(still, before[i].distance_to(after[i]))
	return [outside, still, result != original]


## Vista: el pelo se mete al poner la gorra, sale metido en el .glb y vuelve al quitarla.
func _check_view() -> void:
	var view = load(repo.path_join("godot/app/body_view.gd")).new()
	root.add_child(view)
	await process_frame
	check("la vista carga", view.error == "", view.error)
	view.set_piece("makehuman", "short01", true)
	var hair: MeshInstance3D = view.pieces["makehuman/short01"]
	var original: ArrayMesh = hair.mesh
	view.set_piece("claude_gorras", "gorra_plana_ajustada", true)
	check("poner la gorra mete el pelo", hair.mesh != original and view.contained.has("makehuman/short01"))
	view.set_values({"head_width": 1.0})
	view._refit_hair()
	check("al cambiar la cabeza se mete otra vez desde la original", view.contained.get("makehuman/short01", {}).get("original") == original)
	view.set_values({})
	view._refit_hair()
	_check_glb(view)
	view.set_piece("claude_gorras", "gorra_plana_ajustada", false)
	check("quitar la gorra devuelve la malla", hair.mesh == original and not view.contained.has("makehuman/short01"))
	view.free()


## En el .glb, el pelo dentro de la gorra (mismas medidas que en el núcleo, sobre las mallas releídas).
func _check_glb(view) -> void:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if view.export_glb(ProjectSettings.globalize_path(GLB)) != OK or document.append_from_file(GLB, state) != OK:
		check("exporta y relee el .glb", false)
		return
	var scene := document.generate_scene(state)
	root.add_child(scene)
	var hair: MeshInstance3D = null
	var hat: MeshInstance3D = null
	for mesh: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var name := String(mesh.name).to_lower()
		hair = mesh if name.begins_with("short01") else hair
		hat = mesh if name.begins_with("gorra_plana_ajustada") else hat
	check("el .glb trae el pelo y la gorra", hair != null and hat != null)
	if hair != null and hat != null:
		var grid = contain.Grid.around(contain.current_points(hat.mesh, hat), _indices(hat.mesh), contain._center(hat, "Head"))
		var res := _measure(hair, [], grid)
		print("  MEDIDA .glb: %d vértices del pelo fuera de la gorra" % res[0])
		check("en el .glb el pelo sale dentro de la gorra", res[0] == 0, str(res[0]))
	scene.free()


func _fitted(pair: Array, species, fitter: GDScript) -> MeshInstance3D:
	var card: Dictionary = library.piece(pair[0], pair[1])
	var mesh: MeshInstance3D = pieces.attach(library.load_piece(pair[0], pair[1]), species.skeleton)
	if mesh != null and card.has("mapa"):
		fitter.fit_file(mesh, species.mesh, library.map_file(pair[0], pair[1]), species.folder, card.get("holgura", true))
	return mesh


## D7c: una correa de 15 mm alrededor de la cabeza, hecha con los triángulos de la banda de la gorra.
func _strap_of(mesh: ArrayMesh) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var low := INF
	for p in points:
		low = minf(low, p.y)
	var kept := PackedInt32Array()
	for t in range(0, indices.size(), 3):
		var y := (points[indices[t]].y + points[indices[t + 1]].y + points[indices[t + 2]].y) / 3.0
		if y > low + 0.03 and y < low + 0.045:
			kept.append_array([indices[t], indices[t + 1], indices[t + 2]])
	arrays[Mesh.ARRAY_INDEX] = kept
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, mesh.surface_get_format(0) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	return out


func _indices(mesh: ArrayMesh) -> PackedInt32Array:
	return mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]


func check(what: String, ok: bool, detail := "") -> void:
	if not ok:
		failures += 1
		print("  FALLO: %s %s" % [what, detail])
