class_name GlbExporter
extends RefCounted
## Exporta el personaje del editor a un .glb listo para un juego (paso 3.6.5).
##
## Uso:
##   var error := GlbExporter.save(species.mesh, species.skeleton, species.manifest["bones"]["sockets"], "user://heroe.glb", true)
## - t_pose: true = pose T horneada; false = pose A.
## Sin congelar la ventana (paso P.1): job = prepare(…) → compute(job) en un hilo → write(finish(job), job["toon"], ruta).
## OPT.3b: también el horneado va en un hilo; ver start.
## F67 (ruta/pasos/F67_ojos_en_paralelo.md): las texturas de los ojos, en tareas parejas (líneas en trozos) y sin
## repetir las líneas iguales de los dos lados; salen idénticas byte a byte.
## Hornea (character_baker.gd), pasa los anclajes a nodos (sockets.gd) y escribe con GLTFDocument.
## Normales del estilo (paso 3.16, style_normals.gd): torso suavizado y cara de elipsoide; viajan en el .glb.
## En el archivo: Character → Armature → huesos, malla y anclajes (misma estructura que los .glb de Blender).
## El personaje del editor no cambia.
## Paso AB.7: pieces (BodyPiece) salen como mallas aparte del mismo esqueleto, horneadas igual, con un
## StandardMaterial3D de su color (el toon del .tres es el del cuerpo; en el juego se puede poner también a ellas).
## Paso 13.3h-c: la pieza con textura (BodyMaterial.get_base_texture) la lleva en albedo_texture, con su color (glTF los
## multiplica, como la vista).
## Material: StandardMaterial3D con luz, sin brillo (metálico 0, rugosidad 1; paso 3.11a), para que reciba sombra fuera
## del editor, con la prenda horneada en una textura (garment_texture.gd). Con la prenda oculta, sin textura: todo color piel.
## SH.8c: en estilo anime, la piel de esa textura lleva el rubor, los labios y las pecas (skin_paint.gd); M4, también las
## pecas por zona y la sombra de ojos; M69d, el relieve (relieve.png).
## Paso 9.7.3 (D31): las expresiones salen como formas (morph targets) del cuerpo y de cada malla que las tenga, con el
## nombre VRM; solo posiciones (las normales del estilo no tienen forma). La bolsa hundida tras el ojo las conserva.
## El estilo toon no viaja en el .glb: al lado se guarda heroe.tres (paso 3.11b), el material toon con el contorno y
## los shaders incrustados (BodyMaterial.standalone()), que funciona sin el addon. En el juego:
##   malla.material_override = load("res://heroe.tres")
## SL.5: el .tres lleva toda la piel (los deslizadores de Piel del cuerpo: relleno, contraluz, tono medio…). El
## resplandor (SL.2) es de la escena del editor y no viaja (D63 P2): en el juego, Environment.glow si se quiere.
## Color por vértice: en el archivo, `garment` va en el alfa y el RGB es blanco. La norma glTF multiplica el material
## por el color por vértice (Blender lo hace): con `garment` en el RGB, la piel saldría negra. 9.8b (D58): justo eso
## se usa para el interior de la boca: allí el RGB es MOUTH_DARK y la boca abierta se ve oscura en cualquier visor.
## Paso AC.6b: eyes (las mallas de EyeMesh) salen como piezas, con sus capas y líneas horneadas en texturas
## (eye_texture.gd) en vez de color plano; eye_data (ojos.json) dice qué vértices del cuerpo forman cada bolsa, que en
## la copia se hunde EYE_SINK detrás del ojo (sin depth_pull, dos superficies iguales parpadearían). El lazo no se mueve.
## Paso MZ.5: una pieza con zonas sale con una superficie y un material glTF por zona (zone_export.gd); sin zonas, igual
## que antes.
## M22: un peinado con coordenadas (UV2) sale sin ellas y, con varios colores, con la zona 0 pintada en COLOR_0 (hair_colors.gd).
## Paso F41 (D64): for_blender = true (perfil Blender) saca los huesos sin los ejes del perfil (cada uno apunta a su hijo
## en Blender) y solo el .glb, sin .tres. Sin él, el archivo sale igual que antes.
## M14: cull = true borra del cuerpo la piel tapada por la ropa (SkinCull, con la máscara del editor). Sin máscara o
## con cull = false, el archivo sale igual que antes.
## M27b: una pieza con UV y textura de material (trama, rayado, escamas) lleva el dibujo horneado en su textura de color
## (pattern_bake.gd), en todas sus superficies. Sin UV o sin textura, el archivo sale igual que antes.
## M36: damage = true añade una forma de choque por zona (damage_zones.gd), hija de su hueso. Con false, igual que antes.
## M61b2: una pieza con mapa de zonas sale con las zonas opacas horneadas en texturas y el cristal aparte (zone_map_bake.gd).
## M40: job["game"] = true (lo pone quien llama tras start) junta todo en una malla, un material y un atlas (game_merge.gd)
## al final de finish. Sin él, igual que antes.
## D20c: con brillo de la piel (venas o runas, anime y semirrealista), el material del cuerpo lleva emissiveTexture y
## KHR_materials_emissive_strength; sin brillo, el archivo sale igual que antes.
## M39b (ruta/pasos/M39b_luces_en_glb.md): las luces de las piezas (PieceLight) salen como KHR_lights_punctual, hijas del
## nodo del anclaje o del hueso de su pieza (también con «game»). Sin piezas de luz, el archivo sale igual que antes.
## D20a (ruta/pasos/D20_pieles_especiales.md): con la piel transparente (BodyMaterial.skin_clear > 0), el material del
## cuerpo sale con alphaMode BLEND y el alfa del color por vértice es 1 en la prenda visible y en la boca y 1 − transparencia
## en la piel (glTF multiplica el color base por COLOR_0, también el alfa; el .tres lo vuelve a leer con SkinClear). Con
## «game» (M40), la piel sale opaca. Con 0, el archivo sale igual que antes.

const CharacterBaker := preload("character_baker.gd")
const Sockets := preload("sockets.gd")
const BodyMaterial := preload("body_material.gd")
const GarmentTexture := preload("garment_texture.gd")
const SkinPaint := preload("skin_paint.gd")  # SH.8c
const StyleNormals := preload("style_normals.gd")
const EyeTexture := preload("eye_texture.gd")  # AC.6b
const ZoneExport := preload("zone_export.gd")  # MZ.5
const HairColors := preload("hair_colors.gd")  # M22
const MeshBaker := preload("mesh_baker.gd")  # paso 9.7.3
const SkinCull := preload("skin_cull.gd")  # M14
const PatternBake := preload("pattern_bake.gd")  # M27b
const DamageZones := preload("damage_zones.gd")  # M36
const GameMerge := preload("game_merge.gd")  # M40
const ZoneMapBake := preload("zone_map_bake.gd")  # M61b2
const PieceLight := preload("piece_light.gd")  # M39b
const PolyLevels := preload("poly_levels.gd")  # D16
const TEXTURE_SIZE := 2048  # 1 píxel ≈ 0,9 mm en el borde de la prenda (medido en el paso 3.6.6)
const EYE_SINK := 0.001  # metros: lo que se hunde la bolsa del cuerpo detrás del ojo (AC.3b §5.7)
const MOUTH_DARK := 0.06  # 9.8b (D58): el color por vértice del interior de la boca en el .glb (× la textura: casi negro)
const EYE_THREADS := 2  # hilos para las texturas del ojo: con más, la ventana pierde fluidez al exportar (medido)
const LINE_CHUNK_PIXELS := 32768  # F67: píxeles de cada trozo de línea (32 filas de 1024): reparte bien entre los hilos


## El personaje que se exporta, en memoria (quien llama lo libera). null si no se puede (ver Sockets.error).
## En pose T, los huesos salen con los ejes del perfil humanoide (D11, paso 5.16): un juego lo anima sin «Overwrite Axis».
static func build(mesh: MeshInstance3D, skeleton: Skeleton3D, socket_names: Array, t_pose: bool, pieces: Array = [],
		rigid: Array = [], eyes: Array = [], eye_data: Dictionary = {}, for_blender := false, cull := false,
		damage := false) -> Node3D:
	var job := prepare(mesh, skeleton, socket_names, t_pose, pieces, rigid, eyes, eye_data, null, for_blender, cull, damage)
	compute(job)
	return finish(job)


## Paso P.1: exportar en partes, para que lo pesado vaya en un hilo. Paso OPT.3b: el horneado también.
## Orden: start (principal) → compute_bake (hilo) → after_bake (principal) → compute (hilo) → finish (principal) → write.
## prepare = start + compute_bake + after_bake, todo seguido (para quien no usa hilos).
static func prepare(mesh: MeshInstance3D, skeleton: Skeleton3D, socket_names: Array, t_pose: bool,
		pieces: Array = [], rigid: Array = [], eyes: Array = [], eye_data: Dictionary = {}, cache: Variant = null,
		for_blender := false, cull := false, damage := false) -> Dictionary:
	var job := start(mesh, skeleton, socket_names, t_pose, pieces, rigid, eyes, eye_data, cache, for_blender, cull, damage)
	compute_bake(job)
	after_bake(job)
	return job


## start: hilo principal. Lee del editor todo lo que hace falta; lo que cambie después no entra.
## cache (paso OPT.3a): las formas del cuerpo que la vista ya tiene (StyleView.shape_cache()); así no se piden a la malla
## (335–386 ms con ventana). Solo se le añaden las que falten; el archivo sale igual.
static func start(mesh: MeshInstance3D, skeleton: Skeleton3D, socket_names: Array, t_pose: bool,
		pieces: Array = [], rigid: Array = [], eyes: Array = [], eye_data: Dictionary = {}, cache: Variant = null,
		for_blender := false, cull := false, damage := false) -> Dictionary:
	var colors := {}  # paso AB.7 y AB.11: color del editor de cada pieza y accesorio, por nombre
	var textures := {}  # paso 13.3h-c: textura de las que la tienen, por nombre
	var piece_zones := {}  # MZ.5: zonas de las que las tienen, por nombre
	var hair_colors := {}  # M22: ajustes del pelo de varios colores de los peinados con coordenadas, por nombre
	var patterns := {}  # M27b: textura de material de las que la tienen, por nombre
	var zone_maps := {}  # M61b2: las que tienen mapa de zonas, por nombre (sin zones ni patterns)
	var colored: Array = pieces.duplicate()
	for holder: Node in rigid:
		colored.append_array(holder.get_children().filter(func(n: Node) -> bool: return n is MeshInstance3D))
	for piece: MeshInstance3D in colored:
		colors[piece.name] = BodyMaterial.get_color(piece, "skin_color")
		var texture := BodyMaterial.get_base_texture(piece)
		if texture != null:
			textures[piece.name] = texture
		var map_entry := ZoneMapBake.read(piece.material_override, texture.get_image() if texture != null else null)
		if not map_entry.is_empty():  # M61b2
			map_entry["local"] = _rigid_local(piece, pieces) if not map_entry["pattern"].is_empty() else []
			zone_maps[piece.name] = map_entry
			continue
		var read_zones := ZoneExport.read(piece.material_override)
		if not read_zones.is_empty():
			piece_zones[piece.name] = read_zones
		if HairColors.has_coords(piece):  # M22
			hair_colors[piece.name] = HairColors.read(piece.material_override)
		var pattern := PatternBake.read(piece.material_override)
		if not pattern.is_empty():  # M27b: el rígido, con su malla de siempre (la que ve el shader del editor)
			patterns[piece.name] = {"pattern": pattern, "base": texture.get_image() if texture != null else null,
				"local": _rigid_local(piece, pieces)}
	var eye_values := []  # AC.6b
	for eye: MeshInstance3D in eyes:
		var is_eye := String(eye.name).begins_with("ojo_")
		eye_values.append({"name": eye.name, "is_eye": is_eye,
			"values": EyeTexture.eye_values(eye) if is_eye else EyeTexture.line_values(eye)})
	var job := {"normals": BodyMaterial.style_normals(mesh), "bake": CharacterBaker.prepare_bake(mesh, skeleton, t_pose, t_pose and not for_blender, pieces + eyes, rigid,
		cache), "for_blender": for_blender, "sockets": socket_names, "colors": colors, "textures": textures, "zones": piece_zones, "hair_colors": hair_colors, "patterns": patterns, "zone_maps": zone_maps, "eye_values": eye_values, "eye_data": eye_data,
		"toon": BodyMaterial.standalone(mesh),
		"skin": BodyMaterial.get_color(mesh, "skin_color"), "garment": BodyMaterial.get_color(mesh, "garment_color"),
		"garment_visible": BodyMaterial.is_garment_visible(mesh), "damage": damage,
		"clear": BodyMaterial.skin_clear(mesh)}  # D20a
	if BodyMaterial.is_soft(mesh):  # SH.8c: el rubor, los labios y las pecas van pintados en la textura del .glb
		var zones: Texture2D = (mesh.material_override as ShaderMaterial).get_shader_parameter("skin_zones")
		var image: Image = zones.get_image() if zones != null else null
		if image != null:
			var params := BodyMaterial.get_skin(mesh)
			for name: String in ["blush_color", "lips_color", "freckle_color", "shadow_color", "paint_color", "glow_color"]:  # PO.1, M4, M24a y M24b
				params[name] = BodyMaterial.get_color(mesh, name)
			params["paint_frame"] = (mesh.material_override as ShaderMaterial).get_shader_parameter("paint_frame")  # M24a
			params["tattoo_layer"] = BodyMaterial.tattoo_image(mesh)  # PO.3a: null si no hay tatuajes
			params["pattern_grooves"] = BodyMaterial.pattern_grooves(mesh)  # D19b: null si no se ve el relieve del dibujo
			params["shade_color"] = BodyMaterial.get_color(mesh, "shade_color")  # M69d: el relieve, hacia la sombra
			for name: String in ["shade_strength", "relief_shift", "relief_tint", "relief_dark", "body_muscle", "body_weight", "pattern_bump"]:  # M69e: y relief_dark
				var value: Variant = (mesh.material_override as ShaderMaterial).get_shader_parameter(name)
				if value != null:  # sin poner: el de serie de SkinPaint (= toon_soft)
					params[name] = value
			job["paint"] = {"zones": image, "params": params, "regions": _map_image(mesh, "skin_regions"),
				"makeup": _map_image(mesh, "skin_makeup"), "relief": _map_image(mesh, "skin_relief")}  # M4; M69d: relieve
		var glow := BodyMaterial.glow_emission(mesh)  # D20c: venas o runas, en emissiveTexture
		if glow != null:
			job["glow"] = glow
			job["glow_strength"] = BodyMaterial.get_glow(mesh)["brillo"]
		var skin_values := BodyMaterial.skin_values(mesh)  # M75: también un material propio
		if not skin_values.is_empty():  # M26: metal y rugosidad de la piel, como una zona de pieza (sin alfa ni emisión)
			skin_values.merge({"color": Color.WHITE, "zone_alpha": 0.0, "zone_emission": 0.0}, true)
			var pbr := ZoneExport.material(skin_values, "cuerpo")
			job["skin_pbr"] = [pbr.metallic, pbr.roughness]
	var hide: Texture2D = BodyMaterial.get_hide_mask(mesh) if cull else null  # M14: la máscara de piel oculta del editor
	if hide != null:
		job["cull"] = hide.get_image()
		# M14: las piezas que en el editor dejan ver a través (pasada transparente) no tapan piel
		job["cull_skip"] = colored.filter(func(p: MeshInstance3D) -> bool: return SkinCull.see_through(p)).map(
			func(p: Node) -> StringName: return p.name)
	return job


## M4: la imagen de un mapa de la piel del material del cuerpo (null si no lo tiene).
static func _map_image(mesh: MeshInstance3D, name: String) -> Image:
	var texture: Texture2D = (mesh.material_override as ShaderMaterial).get_shader_parameter(name)
	return texture.get_image() if texture != null else null


## compute_bake (OPT.3b): cualquier hilo. Formas y huesos de todas las mallas (CharacterBaker.compute_bake).
static func compute_bake(job: Dictionary) -> void:
	CharacterBaker.compute_bake(job["bake"])


## after_bake (OPT.3b): hilo principal. Crea el personaje horneado y lo pasa a anclajes; lee sus arrays para compute.
## Las mallas se crean aquí y se leen otra vez (como antes de OPT.3b): Godot comprime las normales al crear la malla, y
## compute tiene que partir de los mismos números para que el archivo salga idéntico.
static func after_bake(job: Dictionary) -> void:
	# Paso 9.7.3 (revisión): las expresiones de cada malla, ya calculadas en compute_bake. Leerlas otra vez de las
	# mallas horneadas serían más pasadas por todos los vértices en el hilo principal.
	var morphs := {}
	for entry: Dictionary in job["bake"]["meshes"]:
		morphs[entry["name"]] = entry["morphs"]
	var body_morphs: Dictionary = job["bake"]["meshes"][0]["morphs"]  # el cuerpo es la primera
	var baked: Node3D = CharacterBaker.finish_bake(job["bake"])
	var lights: Array = job["bake"]["lights"]  # M39b
	job.erase("bake")  # ~decenas de MB de arrays y formas: ya no hacen falta
	var character: Node3D = Sockets.to_nodes(baked, job["sockets"])
	baked.free()
	job["character"] = character
	if character == null:
		return
	PieceLight.hang(character, lights, job["sockets"])  # M39b
	_color_pieces(character, job["colors"], job["eye_values"].map(func(e: Dictionary) -> StringName: return e["name"]),
		job["textures"])
	for name: StringName in job["patterns"]:  # M27b: antes de partir en zonas (lee el código de zona del color por vértice)
		var piece := character.find_child(String(name), true, false) as MeshInstance3D
		job["patterns"][name]["arrays"] = _piece_arrays(piece, job["patterns"][name]["local"])
	for name: StringName in job["zone_maps"]:  # M61b2: los arrays para hornear y la malla partida (opaca y cristal)
		var piece := character.find_child(String(name), true, false) as MeshInstance3D
		if piece != null:
			job["zone_maps"][name]["arrays"] = _piece_arrays(piece, job["zone_maps"][name]["local"])
			ZoneMapBake.split(piece, job["zone_maps"][name], job["textures"].get(name))
	for name: StringName in job["zones"]:  # MZ.5
		var piece := character.find_child(String(name), true, false) as MeshInstance3D
		if piece != null:
			ZoneExport.split(piece, job["zones"][name], job["textures"].get(name))
	for name: StringName in job["hair_colors"]:  # M22: tras partir en zonas, la zona 0 pintada y sin UV2
		var piece := character.find_child(String(name), true, false) as MeshInstance3D
		if piece != null:
			HairColors.paint(piece, job["hair_colors"][name])
	var exported := character.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	job["arrays"] = exported.mesh.surface_get_arrays(0)
	job["morphs"] = body_morphs  # paso 9.7.3: las expresiones (desplazamientos)
	job["head"] = StyleNormals.head_weights(job["arrays"], exported.skin, exported.get_parent() as Skeleton3D)
	job["eyes"] = _prepare_eyes(character, job["eye_values"], job["eye_data"], morphs)
	if job.has("cull"):  # M14: huesos y prendas (sin los ojos ni las transparentes)
		job["cull_data"] = SkinCull.read(character, job["eye_values"].map(func(e: Dictionary) -> StringName: return e["name"])
			+ job["cull_skip"])


## M27b: el rígido, con su malla de siempre (la que ve el shader del editor): [posiciones, normales]; [] si es pieza.
static func _rigid_local(piece: MeshInstance3D, pieces: Array) -> Array:
	var local: Array = piece.mesh.surface_get_arrays(0) if not pieces.has(piece) else []
	return [local[Mesh.ARRAY_VERTEX], local[Mesh.ARRAY_NORMAL]] if not local.is_empty() else []


## M27b: los arrays de la pieza horneada (con las posiciones y normales de _rigid_local, si las hay); [] sin pieza.
static func _piece_arrays(piece: MeshInstance3D, local: Array) -> Array:
	var arrays: Array = piece.mesh.surface_get_arrays(0) if piece != null else []
	if not arrays.is_empty() and not local.is_empty():
		arrays[Mesh.ARRAY_VERTEX] = local[0]
		arrays[Mesh.ARRAY_NORMAL] = local[1]
	return arrays


## AC.6b: de cada malla del ojo, sus arrays horneados y sus uniforms (leídos en start); de cada ojo con datos, los
## vértices del cuerpo que se hunden (la bolsa menos el lazo) y la normal del ojo horneado. morphs (9.7.3): malla →
## sus expresiones, de compute_bake.
static func _prepare_eyes(character: Node3D, eye_values: Array, eye_data: Dictionary, morphs: Dictionary) -> Array:
	var out := []
	for read: Dictionary in eye_values:
		var exported := character.find_child(read["name"], true, false) as MeshInstance3D
		var is_eye: bool = read["is_eye"]
		var entry := {"name": read["name"], "is_eye": is_eye, "arrays": exported.mesh.surface_get_arrays(0),
			"values": read["values"], "morphs": morphs.get(read["name"], {})}
		var side := String(read["name"]).get_slice("_", 1)
		if is_eye and eye_data.has(side):
			var rim := {}
			for v: float in eye_data[side]["lazo"]:
				rim[int(v)] = true
			var sunk := PackedInt32Array()
			for v: float in eye_data[side]["bolsa"]:
				if not rim.has(int(v)):
					sunk.append(int(v))
			entry["sink"] = sunk
			entry["normal"] = (entry["arrays"][Mesh.ARRAY_NORMAL] as PackedVector3Array)[0]
		out.append(entry)
	return out


## compute: cualquier hilo. Solo arrays e Image: normales del estilo, `garment` al alfa y la textura de la prenda.
static func compute(job: Dictionary) -> void:
	if job["character"] == null:
		return
	var eyes: Array = job["eyes"]  # AC.6b: sus texturas, en paralelo con la del cuerpo (no dependen de ella)
	var tasks := _eye_tasks(eyes)  # F67: ojos enteros y líneas en trozos; las repetidas no se hornean
	var eye_task := WorkerThreadPool.add_group_task(_bake_eye.bind(tasks), tasks.size(), EYE_THREADS) if not tasks.is_empty() else -1
	for entry: Dictionary in job["patterns"].values():  # M27b
		entry["image"] = PatternBake.bake(entry["arrays"], entry["pattern"], entry["base"]) if not entry["arrays"].is_empty() else null
		entry.erase("arrays")
	for entry: Dictionary in job["zone_maps"].values():  # M61b2
		if entry.has("arrays"):
			ZoneMapBake.bake(entry["arrays"], entry)
			entry.erase("arrays")
	var arrays: Array = job["arrays"]
	arrays[Mesh.ARRAY_NORMAL] = StyleNormals.apply(arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_NORMAL],
		arrays[Mesh.ARRAY_INDEX], job["head"], job["normals"][0], job["normals"][1])  # D17b: las del estilo
	arrays[Mesh.ARRAY_TANGENT] = null  # ya no casarían con las normales (sin mapas de normales no hacen falta)
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var skin_image: Image = null
	if job.has("paint"):  # SH.8c
		skin_image = SkinPaint.skin_image(TEXTURE_SIZE, job["skin"], job["paint"]["zones"], job["paint"]["params"],
			job["paint"]["regions"], job["paint"]["makeup"], job["paint"]["relief"])
	if job["garment_visible"]:  # la textura lee `garment` en el rojo: antes de pasarlo al alfa
		job["image"] = GarmentTexture.bake_arrays(arrays[Mesh.ARRAY_TEX_UV], colors, arrays[Mesh.ARRAY_INDEX],
			TEXTURE_SIZE, job["skin"], job["garment"], skin_image)
	elif skin_image != null:
		job["image"] = skin_image
	if job.has("skin_pbr") and job["garment_visible"]:  # M26: metal y rugosidad solo en la piel (G rugosidad, B metal)
		job["orm"] = GarmentTexture.bake_arrays(arrays[Mesh.ARRAY_TEX_UV], colors, arrays[Mesh.ARRAY_INDEX], TEXTURE_SIZE,
			Color(1.0, job["skin_pbr"][1], job["skin_pbr"][0]), Color(1.0, 1.0, 0.0), null)
	if job.has("glow"):  # D20c: del tamaño de la textura y apagado bajo la prenda (negro, como la prenda del ORM)
		var glow: Image = job["glow"]
		if glow.get_width() != TEXTURE_SIZE:
			glow.resize(TEXTURE_SIZE, TEXTURE_SIZE, Image.INTERPOLATE_BILINEAR)
		if job["garment_visible"]:
			job["glow"] = GarmentTexture.bake_arrays(arrays[Mesh.ARRAY_TEX_UV], colors, arrays[Mesh.ARRAY_INDEX],
				TEXTURE_SIZE, Color.BLACK, Color.BLACK, glow)
	var clear: float = job.get("clear", 0.0)  # D20a
	for i in colors.size():  # 9.8b: el RGB, blanco salvo en la boca (el verde de los datos es 0 en su bolsa)
		var light := lerpf(MOUTH_DARK, 1.0, colors[i].g)
		var alpha := colors[i].r if clear <= 0.0 else _clear_alpha(colors[i], clear, job["garment_visible"])
		colors[i] = Color(light, light, light, alpha)
	arrays[Mesh.ARRAY_COLOR] = colors
	if eye_task >= 0:
		WorkerThreadPool.wait_for_group_task_completion(eye_task)
	_finish_eyes(eyes)
	_sink_eyes(eyes, arrays)
	if job.has("cull"):  # M14: al final, sobre los arrays ya hechos (las normales y la bolsa no cambian)
		var culled := SkinCull.apply(arrays, job["morphs"], SkinCull.removable(arrays, job["cull"], job["cull_data"]))
		job["arrays"] = culled["arrays"]
		job["morphs"] = culled["morphs"]
		job["kept"] = culled["kept"]
	if job.get("poly_ratio", 1.0) < 1.0:  # D16: al final, sobre los arrays ya hechos
		var reduced := PolyLevels.reduce_arrays(job["arrays"], job["morphs"], job["poly_ratio"])
		job["arrays"] = reduced["arrays"]
		job["morphs"] = reduced["morphs"]


## AC.6b: hunde la bolsa del cuerpo detrás de cada ojo, después de las normales del estilo (que así no cambian).
static func _sink_eyes(eyes: Array, body_arrays: Array) -> void:
	var body_vertices: PackedVector3Array = body_arrays[Mesh.ARRAY_VERTEX]
	for entry: Dictionary in eyes:
		if entry.has("sink"):
			var normal: Vector3 = (entry["normal"] as Vector3)
			for v: int in entry["sink"]:
				body_vertices[v] -= normal * EYE_SINK
	body_arrays[Mesh.ARRAY_VERTEX] = body_vertices


## F67: las tareas de los ojos, primero los ojos enteros ({"entry"}) y luego las líneas en trozos de filas
## ({"plan", "from", "to"}, que rellenan los huecos de los hilos). Una malla con las mismas entradas que otra anterior
## (las líneas de los dos lados) no se hornea: entry["same"] = la otra, y _finish_eyes la copia.
static func _eye_tasks(eyes: Array) -> Array:
	var whole := []
	var chunks := []
	for index in eyes.size():
		var entry: Dictionary = eyes[index]
		var twin: Variant = _twin(eyes, index)
		if twin != null:
			entry["same"] = twin
		elif entry["is_eye"]:
			whole.append({"entry": entry})
		else:
			var plan := EyeTexture.line_plan(entry["arrays"][Mesh.ARRAY_TEX_UV], entry["values"])
			var rows := maxi(1, LINE_CHUNK_PIXELS / int(plan["width"]))
			entry["plan"] = plan
			entry["chunks"] = []
			for from in range(0, plan["height"], rows):
				var chunk := {"plan": plan, "from": from, "to": mini(from + rows, plan["height"])}
				entry["chunks"].append(chunk)
				chunks.append(chunk)
	return whole + chunks


## F67: la primera malla anterior con las mismas entradas del horneado (tipo, valores, UV, alturas e índices), o null.
static func _twin(eyes: Array, index: int) -> Variant:
	var entry: Dictionary = eyes[index]
	var arrays: Array = entry["arrays"]
	for other: Dictionary in eyes.slice(0, index):
		var same: Array = other["arrays"]
		if other["is_eye"] == entry["is_eye"] and other["values"] == entry["values"] \
				and same[Mesh.ARRAY_TEX_UV] == arrays[Mesh.ARRAY_TEX_UV] and same[Mesh.ARRAY_TEX_UV2] == arrays[Mesh.ARRAY_TEX_UV2] \
				and same[Mesh.ARRAY_INDEX] == arrays[Mesh.ARRAY_INDEX]:
			return other
	return null


## AC.6b: una tarea de WorkerThreadPool: un ojo entero (textura y UV de 0 a 1) o, F67, un trozo de filas de una línea.
## Solo Image, arrays y su propio diccionario: nada del RenderingServer.
static func _bake_eye(index: int, tasks: Array) -> void:
	var task: Dictionary = tasks[index]
	if task.has("plan"):
		task["data"] = EyeTexture.line_rows(task["plan"], task["from"], task["to"])
		return
	var entry: Dictionary = task["entry"]
	var arrays: Array = entry["arrays"]
	var heights := PackedFloat32Array()
	for h: Vector2 in arrays[Mesh.ARRAY_TEX_UV2]:
		heights.append(h.x)
	var baked := EyeTexture.bake_eye(arrays[Mesh.ARRAY_TEX_UV], heights, arrays[Mesh.ARRAY_INDEX], entry["values"])
	arrays[Mesh.ARRAY_TEX_UV] = baked["uv"]
	arrays[Mesh.ARRAY_TEX_UV2] = null
	arrays[Mesh.ARRAY_TANGENT] = null
	entry["image"] = baked["image"]


## F67: tras las tareas, la imagen de cada línea (sus trozos, en orden) y la copia de las repetidas (imagen propia).
static func _finish_eyes(eyes: Array) -> void:
	for entry: Dictionary in eyes:
		var arrays: Array = entry["arrays"]
		if entry.has("same"):
			var twin: Dictionary = entry["same"]
			entry["image"] = (twin["image"] as Image).duplicate()
			arrays[Mesh.ARRAY_TEX_UV] = twin["arrays"][Mesh.ARRAY_TEX_UV]
		elif entry.has("plan"):
			entry["image"] = EyeTexture.line_image(entry["plan"], entry["chunks"].map(func(c: Dictionary) -> PackedByteArray:
				return c["data"]))
			arrays[Mesh.ARRAY_TEX_UV] = entry["plan"]["uv"]
		else:
			continue
		arrays[Mesh.ARRAY_TEX_UV2] = null
		arrays[Mesh.ARRAY_TANGENT] = null
	for entry: Dictionary in eyes:
		for key in ["same", "plan", "chunks"]:
			entry.erase(key)


## D20a: el alfa del vértice con la piel transparente: 1 en la prenda visible y en la boca; 1 − clear en la piel.
static func _clear_alpha(color: Color, clear: float, garment_visible: bool) -> float:
	var opaque := (garment_visible and color.r >= 0.5) or color.g < 0.5
	return 1.0 if opaque else 1.0 - clear


## finish: hilo principal. Crea la malla y el material; devuelve el personaje (null si no se pudo).
static func finish(job: Dictionary) -> Node3D:
	var character: Node3D = job["character"]
	if character != null:
		var exported := character.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		var mesh := MeshBaker.with_morphs(job["arrays"], job["morphs"])  # paso 9.7.3: con las expresiones
		mesh.surface_set_material(0, _material(job))
		exported.mesh = mesh
		for entry: Dictionary in job["eyes"]:  # AC.6b
			var eye := character.find_child(entry["name"], true, false) as MeshInstance3D
			var eye_mesh := MeshBaker.with_morphs(entry["arrays"], entry["morphs"])
			eye_mesh.surface_set_material(0, _eye_material(entry))
			eye.mesh = eye_mesh
		for name: StringName in job["patterns"]:  # M27b: la misma imagen en todas sus superficies (zonas)
			var piece := character.find_child(String(name), true, false) as MeshInstance3D
			if piece != null and job["patterns"][name]["image"] != null:
				var texture := ImageTexture.create_from_image(job["patterns"][name]["image"])
				for surface in piece.mesh.get_surface_count():
					(piece.mesh.surface_get_material(surface) as BaseMaterial3D).albedo_texture = texture
		for name: StringName in job["zone_maps"]:  # M61b2: las texturas horneadas en la superficie opaca
			var piece := character.find_child(String(name), true, false) as MeshInstance3D
			if piece != null and job["zone_maps"][name].has("albedo"):
				ZoneMapBake.dress(piece, job["zone_maps"][name])
		if job.get("damage", false):  # M36
			DamageZones.add(character, job["arrays"])
		if job.get("poly_ratio", 1.0) < 1.0:  # D16: las prendas y el pelo (no ojos, piercings ni rígidas)
			for name: StringName in job.get("poly_names", []):
				var piece := character.find_child(String(name), true, false) as MeshInstance3D
				if piece != null:
					PolyLevels.reduce_mesh(piece, job["poly_ratio"])
			job["poly_triangles"] = PolyLevels.triangles(character)
		if job.get("game", false):  # M40: al final, sobre el personaje ya hecho
			var body := character.find_children("*", "Skeleton3D", true, false)[0].get_child(0) as MeshInstance3D
			job["game_body"] = {"mesh": body.mesh, "skin": body.skin}  # M40b2: la física se mide con el cuerpo, no la malla junta
			GameMerge.apply(character)
	return character


## AC.6b: ojo opaco con su textura; línea con alfa y por las dos caras (como eye_line.gdshader).
static func _eye_material(entry: Dictionary) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.resource_name = String(entry["name"])
	material.metallic = 0.0
	material.roughness = 1.0
	material.albedo_texture = ImageTexture.create_from_image(entry["image"])
	if not entry["is_eye"]:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


static func _material(job: Dictionary) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.resource_name = "cuerpo"
	material.metallic = 0.0  # PBR sin brillo
	material.roughness = 1.0
	if job.has("orm"):  # M26: con la prenda, en textura (Godot la escribe como metallicRoughnessTexture)
		var orm := ImageTexture.create_from_image(job["orm"])
		material.metallic = 1.0
		material.metallic_texture = orm
		material.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
		material.roughness_texture = orm
		material.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	elif job.has("skin_pbr"):  # M26: sin prenda, toda la malla es piel
		material.metallic = job["skin_pbr"][0]
		material.roughness = job["skin_pbr"][1]
	if job.has("image"):
		material.albedo_texture = ImageTexture.create_from_image(job["image"])
	else:
		material.albedo_color = job["skin"]
	if job.has("glow"):  # D20c: emissiveTexture (color × cobertura) × KHR_materials_emissive_strength (el brillo)
		material.emission_enabled = true
		material.emission = Color.WHITE
		material.emission_energy_multiplier = job["glow_strength"]
		material.emission_texture = ImageTexture.create_from_image(job["glow"])
	if job.get("clear", 0.0) > 0.0 and not job.get("game", false):  # D20a: glTF alphaMode BLEND (el alfa, en COLOR_0)
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.vertex_color_use_as_albedo = true
	return material


static func save(mesh: MeshInstance3D, skeleton: Skeleton3D, socket_names: Array, path: String, t_pose: bool,
		pieces: Array = [], for_blender := false) -> Error:
	var toon: ShaderMaterial = null if for_blender else BodyMaterial.standalone(mesh)
	return write(build(mesh, skeleton, socket_names, t_pose, pieces, [], [], {}, for_blender), toon, path)


## Paso AB.7: material de cada pieza exportada (todas las mallas detrás de la primera), con el color del editor.
## colors: {nombre: color}, leído en start. skip (AC.6b): nombres de las mallas del ojo, que llevan su textura (finish).
## textures (13.3h-c): {nombre: Texture2D}, leído en start; el color la tiñe.
## M60b: con alfa en la textura, recortada como en la vista (ALPHA_SCISSOR, el .glb lleva alphaMode MASK).
static func _color_pieces(character: Node3D, colors: Dictionary, skip: Array = [], textures: Dictionary = {}) -> void:
	for exported: MeshInstance3D in character.find_children("*", "MeshInstance3D", true, false).slice(1):
		if exported.name in skip:
			continue
		var material := StandardMaterial3D.new()
		material.resource_name = String(exported.name).to_lower()
		material.metallic = 0.0
		material.roughness = 1.0
		material.albedo_color = colors.get(exported.name, Color.WHITE)
		material.albedo_texture = textures.get(exported.name)
		if material.albedo_texture != null and material.albedo_texture.get_image().detect_alpha() != Image.ALPHA_NONE:
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR  # M60b: recorte (glTF: MASK y alphaCutoff)
			material.alpha_scissor_threshold = GameMerge.ALPHA_CUT
		exported.mesh.surface_set_material(0, material)


## write: hilo principal. Escribe el .glb y, al lado, el material toon (.tres; sin él si toon es null). Libera el personaje.
static func write(character: Node3D, toon: ShaderMaterial, path: String) -> Error:
	if character == null:
		return ERR_INVALID_DATA
	var prepared := write_prepare(character)
	write_part(prepared, path)
	return write_end(character, toon, path, prepared["error"])


## M43: el archivo temporal de un .glb (acaba en .glb: GLTFDocument elige el formato por la extensión).
static func partial_path(path: String) -> String:
	return path.get_basename() + ".parcial.glb"


## M43: monta el documento glTF desde el personaje. Hilo principal (en un hilo se cuelga o bloquea el principal).
## Devuelve lo que necesita write_part: {"document", "state", "error"}.
static func write_prepare(character: Node3D) -> Dictionary:
	_drop_empty_simulators(character)
	_add_armature_node(character)
	_set_owner(character, character)
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	return {"document": document, "state": state, "error": document.append_from_scene(character, state)}


## F119: el Skeleton3D crea un PhysicalBoneSimulator3D interno al entrar en el árbol (HairScene.measure), con un número
## que cambia en cada exportación; sin huesos físicos no hace nada: fuera, para que el .glb salga igual cada vez.
static func _drop_empty_simulators(character: Node3D) -> void:
	for skeleton: Node in character.find_children("*", "Skeleton3D", true, false):
		for child: Node in skeleton.get_children(true):
			if child is PhysicalBoneSimulator3D and child.get_child_count(true) == 0:
				skeleton.remove_child(child)
				child.free()


## M43: la parte lenta de write (serializa y escribe el .glb), apta para un hilo mientras el principal sigue dibujando
## fotogramas (con el principal bloqueado en wait_to_finish no vale). Escribe a un temporal: si se corta no queda un
## .glb a medias. Deja el error en prepared["error"].
static func write_part(prepared: Dictionary, path: String) -> void:
	if prepared["error"] == OK:
		prepared["error"] = prepared["document"].write_to_filesystem(prepared["state"], partial_path(path))


## M43: lo corto de write, en el principal: pone el .glb en su sitio, guarda el .tres y libera el personaje.
static func write_end(character: Node3D, toon: ShaderMaterial, path: String, error: Error) -> Error:
	var temp := partial_path(path)
	if error == OK:
		error = DirAccess.rename_absolute(temp, path)
	if FileAccess.file_exists(temp):
		DirAccess.remove_absolute(temp)
	if error == OK and toon != null:
		error = ResourceSaver.save(toon, path.get_basename() + ".tres")
	character.free()
	return error


## Mete el esqueleto en un nodo "Armature", como los .glb de Blender: así valen los mismos ajustes de
## importación de Godot (el BoneMap se asigna a la ruta Armature/Skeleton3D).
static func _add_armature_node(character: Node3D) -> void:
	var skeleton := character.get_child(0)
	var armature := Node3D.new()
	armature.name = "Armature"
	character.remove_child(skeleton)
	character.add_child(armature)
	armature.add_child(skeleton)


static func _set_owner(node: Node, owner: Node) -> void:
	for child in node.get_children():
		child.owner = owner
		_set_owner(child, owner)
