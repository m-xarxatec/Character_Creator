extends SceneTree
# M65 (ficha `ruta/pasos/M65_peinados_overscore.md`): los peinados de OverScore del pack overscore_pelo
# (blender/exportar_overscore_pelo.py). Sin ventana, con el programa entero (main.gd):
# - el pack se lee sin avisos (PackLibrary), CC0-1.0, de overscore_media, con los peinados de HAIRS;
# - cada peinado: una malla con UV, triángulos en rango, pesos válidos (≤ 4, suman 1), formas con nombres de cuerpo.glb,
#   su textura (1024²) y su física (los 4 valores, de pack.json);
# - en el editor se pone (lleva su textura; si cuelga, su simulador con su rigidez, arrastre y gravedad) y se quita
#   (sin cadenas ni simulador; el esqueleto, como antes);
# - el personaje con uno puesto se exporta a un .glb válido con el peinado, su textura y sus UV.
# Uso: (ulimit -v 4000000; timeout 300 godot --headless --path pruebas/godot -s probar_peinados_overscore.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA|ERROR')
# Que detecta el fallo: en body_view.set_piece, no pasar HairPhysics.settings_of(card) a HairPhysics.attach -> falla
# «simulador con su física» en los que cuelgan; quitar «fisica» de una pieza en pack.json -> falla «física propia».

const BodyMaterial := preload("res://../../godot/addons/creador/body_material.gd")
const HairPhysics := preload("res://../../godot/addons/creador/hair_physics.gd")
const PACK := "overscore_pelo"
const HAIRS := ["os_bangs_over_eyes", "os_curtain_bangs", "os_peekaboo_bangs", "os_double_buns", "os_half_top_knot",
	"os_sleek_bun", "os_high_ponytail", "os_long_mid_ponytail", "os_low_ponytail", "os_pigtails", "os_pixie_cut",
	"os_feathered_short_cut", "os_blunt_bob", "os_layered_straight_hair", "os_long_wavy_hair", "os_braid"]
const EXPORTED := ["os_long_mid_ponytail", "os_pixie_cut"]  # uno que cuelga y uno corto
const MIN_TRIS := 800  # PROVISIONAL: exportar_overscore_pelo.MIN_TRIS
const MAX_TRIS := 6000  # PROVISIONAL: exportar_overscore_pelo.MAX_TRIS
const WEIGHT_TOL := 1e-3  # PROVISIONAL: la suma de pesos tras importar (16 bits por peso en el .glb)
const TEXTURE_SIZE := 1024
const PHYSICS_KEYS := ["rigidez", "rigidez_punta", "freno", "gravedad"]
const OUT := "user://prueba_peinados_overscore.glb"

var failures := 0


func _initialize() -> void:
	var main: Control = load(ProjectSettings.globalize_path("res://").path_join("../../godot/app/main.gd").simplify_path()).new()
	root.add_child(main)
	await process_frame
	var view = main.body_view if main != null else null
	check("el programa carga", view != null)
	if view != null:
		_check_pack(view.library)
		var body_names := {}
		for i in view.species.mesh.mesh.get_blend_shape_count():
			body_names[String(view.species.mesh.mesh.get_blend_shape_name(i))] = true
		for id: String in HAIRS:
			_check_piece(view.library, id, body_names)
			_check_editor(view, id)
		for id: String in EXPORTED:
			_check_glb(view, id)
	if main != null:
		main.free()
	DirAccess.remove_absolute(OUT)
	DirAccess.remove_absolute(OUT.get_basename() + ".tres")
	DirAccess.remove_absolute(OUT.get_basename() + ".tscn")
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _check_pack(library) -> void:
	check("el pack overscore_pelo está", library.packs.has(PACK))
	if not library.packs.has(PACK):
		return
	var data: Dictionary = library.packs[PACK]["datos"]
	check("CC0-1.0, de overscore_media", data["licencia"] == "CC0-1.0" and data["autor"] == "overscore_media")
	var ids: Array = data["piezas"].map(func(card: Dictionary) -> String: return card["id"])
	check("trae los %d peinados" % HAIRS.size(), ids == HAIRS, str(ids))
	var kinds := {}
	for card: Dictionary in data["piezas"]:
		kinds[str(HairPhysics.settings_of(card))] = true
	check("no todos con la misma física", kinds.size() > 1, str(kinds.size()))


## La pieza sola: malla, triángulos, pesos, formas, textura y física.
func _check_piece(library, id: String, body_names: Dictionary) -> void:
	var card: Dictionary = library.piece(PACK, id)
	var node: Node3D = library.load_piece(PACK, id)
	var meshes: Array = node.find_children("*", "MeshInstance3D", true, false) if node != null else []
	check(id + ": se abre con una malla, ranura pelo, que sigue al cuerpo", meshes.size() == 1
		and card.get("ranura") == "pelo" and card.get("sigue_al_cuerpo") == true)
	if meshes.size() != 1:
		if node != null:
			node.free()
		return
	var mesh: Mesh = (meshes[0] as MeshInstance3D).mesh
	var triangles := 0
	var most := 0
	var worst := 0.0
	var uv_ok := true
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		var count := (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		triangles += (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		var uv: Variant = arrays[Mesh.ARRAY_TEX_UV]
		uv_ok = uv_ok and uv is PackedVector2Array and (uv as PackedVector2Array).size() == count
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var per := weights.size() / maxi(count, 1)
		for i in count:
			var total := 0.0
			var used := 0
			for k in per:
				total += weights[i * per + k]
				used += 1 if weights[i * per + k] > 0.0 else 0
			worst = maxf(worst, absf(total - 1.0))
			most = maxi(most, used)
	var shapes := []
	var strange := []
	for i in mesh.get_blend_shape_count():
		shapes.append(String(mesh.get_blend_shape_name(i)))
		if not body_names.has(shapes[-1]):
			strange.append(shapes[-1])
	print("  MEDIDA %s: %d triángulos, %d formas, hasta %d influencias, error de la suma %.5f" % [id, triangles,
		shapes.size(), most, worst])
	check(id + ": triángulos en %d–%d" % [MIN_TRIS, MAX_TRIS], triangles >= MIN_TRIS and triangles <= MAX_TRIS, str(triangles))
	check(id + ": con UV", uv_ok)
	check(id + ": pesos válidos (≤ 4, suman 1)", most > 0 and most <= 4 and worst <= WEIGHT_TOL, "%d, %.5f" % [most, worst])
	check(id + ": formas con nombres de cuerpo.glb", not shapes.is_empty() and strange.is_empty(), str(strange))
	var image: Image = library.texture(PACK, id)
	check(id + ": su textura", image != null and image.get_width() == TEXTURE_SIZE and image.get_height() == TEXTURE_SIZE)
	var own: Dictionary = HairPhysics.settings_of(card)
	check(id + ": física propia (los 4 valores)", PHYSICS_KEYS.all(func(key: String) -> bool: return own.has(key)), str(own))
	node.free()


## En el editor: se pone (textura y, si cuelga, su simulador con su física) y se quita (el esqueleto, como antes).
func _check_editor(view, id: String) -> void:
	var key := PACK.path_join(id)
	var bones: int = view.species.skeleton.get_bone_count()
	check(id + ": se pone en el editor", view.set_piece(PACK, id, true) and view.hair.has(key))
	if not view.hair.has(key):
		return
	check(id + ": lleva su textura", BodyMaterial.get_base_texture(view.hair[key]) != null)
	var own: Dictionary = HairPhysics.settings_of(view.library.piece(PACK, id))
	var simulator: SpringBoneSimulator3D = view.hair_physics.get(key)
	var chains: int = simulator.setting_count if simulator != null else 0
	print("  MEDIDA %s: %d cadenas de pelo" % [id, chains])
	if simulator != null:
		var ok := true
		for i in chains:
			ok = ok and is_equal_approx(simulator.get_stiffness(i), own["rigidez"]) \
				and is_equal_approx(simulator.get_drag(i), own["freno"]) \
				and is_equal_approx(simulator.get_gravity(i), own["gravedad"])
		check(id + ": simulador con su física", ok, "%.2f %.2f %.2f" % [simulator.get_stiffness(0), simulator.get_drag(0),
			simulator.get_gravity(0)])
	view.set_piece(PACK, id, false)
	check(id + ": se quita (sin malla, sin simulador, el esqueleto como antes)", not view.pieces.has(key)
		and not view.hair.has(key) and not view.hair_physics.has(key) and view.species.skeleton.get_bone_count() == bones)


## Exportado con el peinado puesto: .glb que se vuelve a leer, con el peinado, su textura y sus UV.
func _check_glb(view, id: String) -> void:
	var key := PACK.path_join(id)
	view.set_piece(PACK, id, true)
	var name := String(view.hair[key].name).to_lower() if view.hair.has(key) else id
	check(id + ": se exporta", view.export_glb(OUT) == OK)
	print("  MEDIDA %s: .glb %.2f MB" % [id, FileAccess.get_file_as_bytes(OUT).size() / 1e6])
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file(OUT, state) != OK:
		check(id + ": el .glb se vuelve a leer", false)
		return
	var scene := document.generate_scene(state)
	var found := false
	for node: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		for surface in node.mesh.get_surface_count():
			var material := node.mesh.surface_get_material(surface) as BaseMaterial3D
			if material == null or not material.resource_name.begins_with(name):
				continue
			var uv: Variant = node.mesh.surface_get_arrays(surface)[Mesh.ARRAY_TEX_UV]
			found = material.albedo_texture != null and uv is PackedVector2Array and not (uv as PackedVector2Array).is_empty()
	check(id + ": el .glb lleva el peinado con su textura y sus UV", found)
	scene.free()
	view.set_piece(PACK, id, false)
