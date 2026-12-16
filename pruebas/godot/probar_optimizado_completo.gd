extends SceneTree
# Paso M40b1 (ruta/pasos/M40b_optimizado_completo.md): el optimizado para juego (game_merge.gd) lleva metal, rugosidad
# y emisión en dos atlas más (ORM: G rugosidad, B metal; emisión), con las baldosas del color.
# Con el programa entero (main.gd), sin ventana: camiseta y orbe (zonas Metal y Neón).
# - El .glb optimizado: 1 malla, 1 superficie, 1 material, con metallicRoughnessTexture y emissiveTexture.
# - En la malla junta, cada vértice muestreado da en los atlas el metal, la rugosidad y la emisión (× su fuerza) de su
#   parte por separado; azul alto en la zona metálica y bajo en la piel.
# - Solo con la camiseta (nada emite): sin emissiveTexture.
# - Con la piel de Metal y la prenda base (M26: la piel lleva textura ORM), los vértices del cuerpo dan su ORM recortado.
# - Sin la casilla: export_glb da el mismo .glb que la ruta con game = false (y no corre nada de game_merge.gd).
# Uso:
#   (ulimit -v 4000000; timeout 300 godot --headless --path pruebas/godot -s probar_optimizado_completo.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA')
# Que detecta el fallo (hechos y deshechos el 2026-12-16), en game_merge.gd: canales G y B cambiados en _orm_tile ->
# «metal y rugosidad lisos» (0/3735) y «azul alto/bajo»; _like siempre null -> «con textura» (0,0000); _maps sin
# emisión -> «emissiveTexture» y «emisión con su atlas»; _glow_tile sin pasar a sRGB -> «emisión» (3671/3735).

const OUT_PLAIN := "user://prueba_completo_normal.glb"
const OUT_OFF := "user://prueba_completo_apagado.glb"
const OUT_ON := "user://prueba_completo.glb"
const OUT_MATTE := "user://prueba_completo_sin_emision.glb"
const STRIDE := 5  # uno de cada STRIDE vértices
const PBR_TOL := 2.5 / 255.0  # PROVISIONAL (M40b1): metal y rugosidad de un vértice (8 bits y el filtrado)
const GLOW_TOL := 0.02  # PROVISIONAL (M40b1): emisión lineal × fuerza de un vértice
const TEX_SHARE := 0.99  # PROVISIONAL (M40b1): parte de vértices con textura ORM que coinciden (la baldosa va escalada)
const METAL_HIGH := 0.8  # la zona Metal del orbe: 0,9
const METAL_LOW := 0.05  # la piel: 0

var failures := 0
var repo: String
var exporter


func _initialize() -> void:
	repo = ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	exporter = load(repo.path_join("godot/addons/creador/glb_exporter.gd"))
	await _check_export()
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _job(view, game: bool) -> Dictionary:
	var job: Dictionary = view.start_export(true, false, false, false, game)
	exporter.compute_bake(job)
	exporter.after_bake(job)
	exporter.compute(job)
	return job


func _check_export() -> void:
	var main: Control = load(repo.path_join("godot/app/main.gd")).new()
	root.add_child(main)
	await process_frame
	var view = main.body_view
	check("se pone la camiseta", view.set_piece("overscore", "os_tank_top", true))
	check("exportar optimizado sin nada que emita", view.finish_export(_job(view, true), OUT_MATTE) == OK)
	var matte := _json(OUT_MATTE)
	var matte_pbr: Dictionary = matte["materials"][0].get("pbrMetallicRoughness", {})
	print("  MEDIDA sin emisión: texturas %d; metallicRoughnessTexture %s" % [matte.get("textures", []).size(),
		matte_pbr.has("metallicRoughnessTexture")])
	check("sin nada que emita: sin emissiveTexture", not matte["materials"][0].has("emissiveTexture"))
	check("se pone el orbe", view.set_piece("claude_luces", "orbe", true))
	check("exportar normal", view.export_glb(OUT_PLAIN) == OK)
	check("exportar con la casilla apagada", view.finish_export(_job(view, false), OUT_OFF) == OK)
	var plain := FileAccess.get_file_as_bytes(OUT_PLAIN)
	check("apagada: el mismo .glb que siempre", plain.size() > 0 and plain == FileAccess.get_file_as_bytes(OUT_OFF))
	check("exportar optimizado", view.finish_export(_job(view, true), OUT_ON) == OK)
	_check_file()
	_check_pair(view, true)
	var body_material: GDScript = load(repo.path_join("godot/addons/creador/body_material.gd"))
	var mesh: MeshInstance3D = view.species.mesh
	body_material.set_skin(mesh, "skin_material", body_material.skin_material_ids().find("metal") + 1)
	body_material.set_garment_visible(mesh, true)
	print("  con la piel de Metal y la prenda base:")
	_check_pair(view, false)
	main.free()


## La malla junta frente a las partes por separado (skin_low: la piel, sin metal).
func _check_pair(view, skin_low: bool) -> void:
	var parts: Node3D = exporter.finish(_job(view, false))
	var joined: Node3D = exporter.finish(_job(view, true))
	_check_merged(parts, joined, skin_low)
	parts.free()
	joined.free()


## El JSON del .glb optimizado: una malla, una superficie, un material con las tres texturas.
func _check_file() -> void:
	var on := _json(OUT_ON)
	var off := _json(OUT_OFF)
	var material: Dictionary = on["materials"][0]
	var pbr: Dictionary = material.get("pbrMetallicRoughness", {})
	print("  MEDIDA .glb: %d → %d bytes; texturas %d → %d; material %s" % [FileAccess.get_file_as_bytes(OUT_OFF).size(),
		FileAccess.get_file_as_bytes(OUT_ON).size(), off.get("textures", []).size(), on.get("textures", []).size(), material])
	check("1 malla, 1 superficie, 1 material", on["meshes"].size() == 1 and on["meshes"][0]["primitives"].size() == 1
		and on["materials"].size() == 1)
	check("con metallicRoughnessTexture y emissiveTexture", pbr.has("metallicRoughnessTexture") and material.has("emissiveTexture"))
	check("3 texturas distintas (color, ORM, emisión)", on.get("textures", []).size() == 3 and on.get("images", []).size() == 3)


func _json(path: String) -> Dictionary:
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.size() < 20:
		return {"materials": [{}], "meshes": []}
	return JSON.parse_string(bytes.slice(20, 20 + bytes.decode_u32(12)).get_string_from_utf8())


## Cada vértice muestreado (en el orden de la malla junta: las partes una tras otra, las de dos caras dos veces).
func _check_merged(parts: Node3D, joined: Node3D, skin_low: bool) -> void:
	var meshes := (parts.find_children("*", "Skeleton3D", true, false)[0] as Node).get_children().filter(
		func(n: Node) -> bool: return n is MeshInstance3D)
	var merged := (joined.find_children("*", "Skeleton3D", true, false)[0] as Node).get_children().filter(
		func(n: Node) -> bool: return n is MeshInstance3D)[0] as MeshInstance3D
	var material := merged.mesh.surface_get_material(0) as BaseMaterial3D
	var orm := _image(material.metallic_texture)
	var glow := _image(material.emission_texture)
	check("material: metal × azul y rugosidad × verde del mismo ORM", orm != null and material.metallic_texture == material.roughness_texture
		and material.metallic_texture_channel == BaseMaterial3D.TEXTURE_CHANNEL_BLUE
		and material.roughness_texture_channel == BaseMaterial3D.TEXTURE_CHANNEL_GREEN)
	check("material: emisión con su atlas", glow != null and material.emission_enabled)
	if orm == null or glow == null:
		return
	var uv_on: PackedVector2Array = merged.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	var stats := {"tex_n": 0, "tex": 0, "n": 0, "pbr": 0, "glow": 0, "metal_n": 0, "metal": 0, "skin_n": 0, "skin": 0, "glow_n": 0, "worst": 0.0}
	var first := 0
	for mesh: MeshInstance3D in meshes:
		for s in mesh.mesh.get_surface_count():
			var arrays := mesh.mesh.surface_get_arrays(s)
			var part := mesh.mesh.surface_get_material(s) as BaseMaterial3D
			var skin: bool = skin_low and mesh == meshes[0]
			_check_surface(arrays, part, skin, uv_on, first, orm, glow, material.emission_energy_multiplier, stats)
			first += (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() * (2 if part.cull_mode == BaseMaterial3D.CULL_DISABLED else 1)
	print("  MEDIDA vértices: %d lisos (metal/rugosidad bien %d) y %d con textura ORM (bien %d); emisión bien %d (peor %.4f); metálicos lisos %d; que emiten %d" % [
		stats["n"], stats["pbr"], stats["tex_n"], stats["tex"], stats["glow"], stats["worst"], stats["metal_n"], stats["glow_n"]])
	check("metal y rugosidad lisos: los de su parte", stats["n"] > 0 and stats["pbr"] == stats["n"], "%d / %d" % [stats["pbr"], stats["n"]])
	if not skin_low:
		var share: float = float(stats["tex"]) / maxi(1, stats["tex_n"])
		check("metal y rugosidad con textura: los de su parte", stats["tex_n"] > 0 and share >= TEX_SHARE, "%.4f" % share)
	check("emisión: la de su parte", stats["glow"] == stats["n"] + stats["tex_n"], "%d / %d" % [stats["glow"], stats["n"] + stats["tex_n"]])
	check("zona metálica: azul alto", stats["metal_n"] > 0 and stats["metal"] == stats["metal_n"], "%d / %d" % [stats["metal"], stats["metal_n"]])
	if skin_low:
		check("piel: azul bajo", stats["skin_n"] > 0 and stats["skin"] == stats["skin_n"], "%d / %d" % [stats["skin"], stats["skin_n"]])
	else:
		check("piel de Metal: con su textura ORM", (meshes[0].mesh.surface_get_material(0) as BaseMaterial3D).metallic_texture != null)
	check("hay vértices que emiten", stats["glow_n"] > 0)


func _check_surface(arrays: Array, part: BaseMaterial3D, skin: bool, uv_on: PackedVector2Array, first: int, orm: Image,
		glow: Image, strength: float, stats: Dictionary) -> void:
	var uv: Variant = arrays[Mesh.ARRAY_TEX_UV]
	var part_orm := _image(part.metallic_texture)
	var part_glow := _image(part.emission_texture)
	for v in range(0, (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), STRIDE):
		var at: Vector2 = uv[v] if uv != null else Vector2.ZERO
		var tex := _pixel(part_orm, at) if part_orm != null else Color.WHITE
		var metal := part.metallic * tex.b
		var rough := part.roughness * tex.g
		var got := _pixel(orm, uv_on[first + v])
		var key := "n" if part_orm == null else "tex_n"
		stats[key] += 1
		stats["pbr" if part_orm == null else "tex"] += 1 if absf(got.b - metal) <= PBR_TOL and absf(got.g - rough) <= PBR_TOL else 0
		var want := Color.BLACK
		if part.emission_enabled:
			var t := _pixel(part_glow, at).srgb_to_linear() if part_glow != null else Color.WHITE
			want = part.emission.linear_to_srgb() * part.emission_energy_multiplier * t
		var have := _pixel(glow, uv_on[first + v]).srgb_to_linear() * strength
		var diff := maxf(absf(have.r - want.r), maxf(absf(have.g - want.g), absf(have.b - want.b)))
		stats["worst"] = maxf(stats["worst"], diff)
		stats["glow"] += 1 if diff <= GLOW_TOL else 0
		stats["glow_n"] += 1 if maxf(want.r, maxf(want.g, want.b)) > 0.1 else 0
		if metal >= METAL_HIGH and part_orm == null:
			stats["metal_n"] += 1
			stats["metal"] += 1 if got.b >= METAL_HIGH else 0
		if skin:
			stats["skin_n"] += 1
			stats["skin"] += 1 if got.b <= METAL_LOW else 0


func _image(texture: Texture2D) -> Image:
	if texture == null:
		return null
	var image := texture.get_image()
	if image.is_compressed():
		image.decompress()
	return image


func _pixel(image: Image, uv: Vector2) -> Color:
	var size := image.get_size()
	return image.get_pixel(clampi(floori(fposmod(uv.x, 1.0) * size.x), 0, size.x - 1),
		clampi(floori(fposmod(uv.y, 1.0) * size.y), 0, size.y - 1))
