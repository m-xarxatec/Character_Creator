extends SceneTree
# F15: la gorra plana ajustada (cabezas sin pelo o rapadas) no atraviesa la piel ni flota, con Cabeza neutra, pequeña y grande.
# Mide en metros, por vértice de la gorra: distancia con signo (por la normal del vértice del cuerpo más cercano, ≤ 3 cm).
# Penetración = lo más hundido en la piel; separación = percentil 45 de las distancias (la mitad de los vértices es la cara de fuera y la visera se aleja por diseño: el p45 es la cara de dentro).
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_gorra_ajustada.gd 2>&1 | grep -E 'FALLO|MEDIDA|RESULTADO|ERROR')
# Que detecta el fallo: con la variable de entorno GORRA_DESPLAZA=-0.01 (mm hacia dentro, en y) salta la penetración.
const MAX_PEN := 0.001   # PROVISIONAL: medido 0 mm (la distancia mínima es 0,8 mm)
const MAX_SEP := 0.014   # PROVISIONAL: medido 12,2 mm (cabeza 0,75) + 15 %. Solo la gorra; el monograma es relieve y solo se mira la penetración
const NEAR := 0.03
const CELL := 0.03
const CASES := {"neutra": 0.5, "pequena": 0.25, "grande": 0.75}


func _initialize() -> void:
	var root_dir := ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	var addon := root_dir.path_join("godot/addons/creador")
	var baker: GDScript = load(addon.path_join("mesh_baker.gd"))
	var library = load(addon.path_join("pack_library.gd")).new()
	library.scan(PackedStringArray([root_dir.path_join("godot/packs")]))
	await process_frame
	var species = load(addon.path_join("species_data.gd")).new()
	species.load_folder(root_dir.path_join("godot/datos/humana"))
	root.add_child(species.scene)
	var updater = load(addon.path_join("character_updater.gd")).new(species)
	var pieces: GDScript = load(addon.path_join("body_piece.gd"))
	var offset := float(OS.get_environment("GORRA_DESPLAZA")) if OS.has_environment("GORRA_DESPLAZA") else 0.0
	var fails := 0
	for id in ["gorra_plana_ajustada", "gorra_plana_ajustada_gm"]:
		var cap: MeshInstance3D = pieces.attach(library.load_piece("claude_gorras", id), species.skeleton)
		if cap == null:
			print("  FALLO %s: no carga" % id)
			fails += 1
			continue
		var wres := _check_weights(cap, species.skeleton, OS.has_environment("GORRA_PESO_MAL"))
		print("  PESOS %s: máx. %d influencias, suma %.4f a %.4f, huesos %s" % [id, wres[0], wres[1], wres[2], wres[3]])
		if wres[0] > 4 or wres[1] < 0.999 or wres[2] > 1.001:
			print("  FALLO %s: pesos (máx. 4 influencias y suma 1)" % id)
			fails += 1
		updater.pieces.append(cap)
		for case in CASES:
			updater.update({"head_size": CASES[case]}, true)
			var body: Dictionary = baker.bake(species.mesh, species.skeleton)
			var hat: Dictionary = baker.bake(cap, species.skeleton)
			var res := _measure(hat["vertices"], body["vertices"], body["normals"], offset)
			print("  MEDIDA %s, cabeza %s: penetración %.2f mm, separación (p45) %.2f mm, %d vértices cerca" % [
					id, case, res[0] * 1000, res[1] * 1000, res[2]])
			var logo: bool = id.ends_with("_gm")
			if res[0] > MAX_PEN or (not logo and (res[2] < 5000 or res[1] > MAX_SEP)):
				print("  FALLO %s, cabeza %s" % [id, case])
				fails += 1
		updater.pieces.erase(cap)
		cap.free()
	print("RESULTADO: ", "TODO BIEN" if fails == 0 else "%d FALLOS" % fails)
	quit(0 if fails == 0 else 1)


func _measure(hat: PackedVector3Array, bv: PackedVector3Array, bn: PackedVector3Array, offset: float) -> Array:
	var grid := {}
	for i in bv.size():
		var key := Vector3i((bv[i] / CELL).floor())
		if not grid.has(key):
			grid[key] = PackedInt32Array()
		grid[key].append(i)
	var ds: Array[float] = []
	var pen := 0.0
	for p0: Vector3 in hat:
		var p := p0 + Vector3(0, offset, 0)
		var c := Vector3i((p / CELL).floor())
		var best := NEAR * NEAR
		var near := -1
		for x in range(-1, 2):
			for y in range(-1, 2):
				for z in range(-1, 2):
					for i in grid.get(c + Vector3i(x, y, z), PackedInt32Array()):
						var d2 := p.distance_squared_to(bv[i])
						if d2 < best:
							best = d2
							near = i
		if near >= 0:
			var d := (p - bv[near]).dot(bn[near])
			ds.append(d)
			pen = maxf(pen, -d)
	ds.sort()
	return [pen, ds[int(ds.size() * 0.45)] if ds.size() > 0 else 0.0, ds.size()]


## Pesos: por vértice ≤4 influencias no nulas y suma 1 ± 0,001. Devuelve [máx. influencias, suma mín., suma máx., huesos usados].
func _check_weights(cap: MeshInstance3D, skeleton: Skeleton3D, break_one: bool) -> Array:
	var most := 0
	var lo := 1.0
	var hi := 1.0
	var names := PackedStringArray()
	for surface in cap.mesh.get_surface_count():
		var arrays := cap.mesh.surface_get_arrays(surface)
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var per := indices.size() / (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		if break_one:
			weights[0] *= 2.0  # control negativo
		for v in weights.size() / per:
			var total := 0.0
			var used := 0
			for k in range(per * v, per * v + per):
				total += weights[k]
				if weights[k] > 0.0:
					used += 1
					var bind := indices[k]
					var bone := cap.skin.get_bind_bone(bind) if cap.skin and bind < cap.skin.get_bind_count() else -1
					var name := skeleton.get_bone_name(bone) if bone >= 0 else "?%d" % indices[k]
					if not name in names:
						names.append(name)
			most = maxi(most, used)
			lo = minf(lo, total)
			hi = maxf(hi, total)
	return [most, lo, hi, ",".join(names)]
