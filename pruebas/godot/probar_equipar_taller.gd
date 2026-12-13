extends SceneTree
# D4 (ruta/pasos/D4_equipar_taller.md): las piezas del Taller se ponen desde Accesorios (apartado «Taller»), en
# socket_hand_r, y salen en el .glb. Las de antes de TA.6 (sin anclaje) se ponen al día solas. Sin ventana.
# Escribe carpetas taller_* en user://packs (de este proyecto de pruebas) y las borra al acabar.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_equipar_taller.gd 2>&1 | grep -E 'FALLO|RESULTADO|MEDIDA')
# Que detecta el fallo: en PiecesPanel._fill, no apartar las del Taller (is_workshop -> false) -> falla «sale bajo
# Taller»; en AssetStore._pack_data, sin «anclaje» -> falla «pack.json lleva anclaje»; en AssetStore.upgrade_old,
# devolver 0 sin hacer nada -> falla «la de antes se pone al día».

const SWORD_A := {"longitud_m": 1.0, "ancho_hoja_m": 0.08, "grosor_m": 0.02}
const SWORD_B := {"longitud_m": 0.6, "ancho_hoja_m": 0.05, "grosor_m": 0.012}
const GRIP_MAX := 0.001  # PROVISIONAL (D4): el centro del mango, a menos de 1 mm del origen del agarre
const HAND_WEIGHT_MAX := 0.001  # como probar_importar_pieza (13.3e)
const GLB := "user://d4_equipar_taller.glb"

var core: String
var store_script: GDScript
var recipe: GDScript
var swords: GDScript
var rigid: GDScript
var made: Array[String] = []
var failures := 0


func _initialize() -> void:
	core = ProjectSettings.globalize_path("res://").path_join("../../godot/addons/creador").simplify_path()
	store_script = load(core.path_join("taller_assets/asset_store.gd"))
	recipe = load(core.path_join("taller_assets/asset_recipe.gd"))
	swords = load(core.path_join("taller_assets/sword_generator.gd"))
	rigid = load(core.path_join("rigid_piece.gd"))
	var view = load(_repo("godot/app/body_view.gd")).new()
	root.add_child(view)
	await process_frame
	check("la vista carga", view.error == "", view.error)
	var store = store_script.new()
	var saved: Dictionary = store.save(_sword("Espada D4", SWORD_A))
	check("guarda la espada", saved.error == "", saved.error)
	var id: String = saved.get("id", "")
	made.append(id)
	_check_card(view, id)
	var namesake := _serie_name(view)
	var twin_saved: Dictionary = store.save(_sword(namesake, SWORD_B))
	check("guarda otra con el nombre de una de serie: " + namesake, twin_saved.error == "", twin_saved.error)
	var twin: String = twin_saved.get("id", "")
	made.append(twin)
	view.rescan_packs()
	var panel = load(_repo("godot/app/pieces_panel.gd")).new()
	root.add_child(panel)
	panel.setup(view, "accesorio")
	_check_section(panel, {id.path_join("pieza"): "Espada D4", twin.path_join("pieza"): namesake}, namesake)
	_check_wear(view, panel, id)
	view.set_piece(twin, "pieza", true)  # D4c: dos piezas del Taller puestas a la vez
	_check_export(view, id, twin)
	view.set_piece(twin, "pieza", false)
	_check_old(view, store)
	_check_resave(view, panel, store, id)
	_check_remove(view, panel, store)
	panel.free()
	view.free()
	for folder: String in made:
		store.remove(folder)
	for extension: String in ["glb", "tres", "tscn"]:  # el exportador escribe también .tres y .tscn
		DirAccess.remove_absolute(GLB.get_basename() + "." + extension)
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


## pack.json con anclaje en la mano derecha; la biblioteca la ve como accesorio rígido de la especie.
func _check_card(view, id: String) -> void:
	var pack: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://packs".path_join(id).path_join("pack.json")))
	var card: Dictionary = pack.piezas[0] if pack is Dictionary else {}
	check("pack.json lleva anclaje en socket_hand_r", card.get("anclaje", {}).get("hueso", "") == "socket_hand_r", str(card.get("anclaje")))
	view.rescan_packs()
	var known: Dictionary = view.library.piece(id, "pieza")
	check("es un accesorio rígido", rigid.is_rigid(known))
	check("vale para la especie", view.library.pieces("accesorio", view.SPECIES).any(
		func(c: Dictionary) -> bool: return c["pack"] == id))
	check("se reconoce por la carpeta", view.library.is_workshop(id) and not view.library.is_workshop("base"))


## Bajo el título «Taller», con su nombre, y no en la lista general; la de serie con el mismo nombre sigue arriba.
func _check_section(panel, expected: Dictionary, namesake: String) -> void:
	var title: Node = panel.list.get_node_or_null("Taller")
	check("sale el título Taller", title != null)
	if title == null:
		return
	var under := 0
	for key: String in panel.buttons:
		var below: bool = panel.buttons[key].get_parent().get_index() > title.get_index()
		if expected.has(key):
			check("sale bajo Taller: " + expected[key], below and panel.buttons[key].text == expected[key])
		under += 1 if below else 0
		if not expected.has(key) and panel.buttons[key].text == namesake:
			check("la de serie con el mismo nombre sigue en la lista general", not below)
	check("solo las del Taller bajo Taller", under == expected.size(), "%d" % under)


## Un clic: cuelga de socket_hand_r y el centro del mango (origen de la espada) cae en el origen del agarre.
func _check_wear(view, panel, id: String) -> void:
	var key := id.path_join("pieza")
	panel.buttons[key].button_pressed = true
	check("se pone con un clic", view.accessories.has(key))
	if not view.accessories.has(key):
		return
	var holder: BoneAttachment3D = view.accessories[key]
	check("cuelga de socket_hand_r", holder.bone_name == &"socket_hand_r", holder.bone_name)
	var grip: Transform3D = rigid.default_place(view.library.piece(id, "pieza"))["place"]
	var instance: MeshInstance3D = rigid.meshes(holder)[0]
	var generated: AABB = swords.generate(recipe.normalize(_recipe(SWORD_A)).receta).malla.get_aabb()
	var shown: AABB = instance.mesh.get_aabb()
	for part: MeshInstance3D in rigid.meshes(holder):  # una malla por parte (hoja, guarda, mango)
		shown = shown.merge(part.mesh.get_aabb())
	var gap := maxf((shown.position - generated.position).length(), (shown.end - generated.end).length())
	var placed := (instance.transform.origin - grip.origin).length()
	print("  MEDIDA D4: el mango, a %.6f m del origen del agarre (malla movida %.6f m)" % [placed, gap])
	check("el centro del mango en el agarre", maxf(gap, placed) < GRIP_MAX, "%.6f" % maxf(gap, placed))


## En el .glb, su malla con piel al 100 % de la mano derecha.
func _check_export(view, id: String, twin: String) -> void:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if view.export_glb(ProjectSettings.globalize_path(GLB)) != OK or document.append_from_file(GLB, state) != OK:
		check("exporta y relee el .glb", false)
		return
	var scene := document.generate_scene(state)
	var skeleton: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
	var part := scene.find_child(id + "_m0", true, false) as MeshInstance3D
	var names := {}
	for mesh: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		names[mesh.name] = names.get(mesh.name, 0) + 1
	check("D4c: cada pieza del Taller con su nombre en el .glb", names.has(id + "_m0") and names.has(twin + "_m0")
		and names.values().max() == 1, str(names.keys()))
	var skinned := part != null and part.skin != null and part.skin.get_bind_count() > 0
	check("el .glb trae la espada con piel", skinned)
	if skinned:
		var missing := _missing_weight(part, skeleton, skeleton.find_bone("RightHand"))
		print("  MEDIDA D4: peso que falta en RightHand %.6f" % missing)
		check("la espada va al 100 % en RightHand", missing <= HAND_WEIGHT_MAX, "%.6f" % missing)
	scene.free()


## Una ficha de antes de TA.6 (sin anclaje, especies []) se pone al día al listar, una sola vez, y se puede poner.
func _check_old(view, store) -> void:
	var old: String = store.save(_sword("Antigua", SWORD_B)).get("id", "")
	made.append(old)
	var path := "user://packs".path_join(old).path_join("pack.json")
	var pack: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	pack.piezas[0].erase("anclaje")
	pack.piezas[0].especies = []
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(pack, "\t", false))
	file.close()
	var listed: Dictionary = store.list()
	var fresh: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	check("la de antes se pone al día", listed.avisos.is_empty() and fresh.piezas[0].has("anclaje"), str(listed.avisos))
	check("y solo una vez", store.upgrade_old() == 0)
	view.rescan_packs()
	check("la de antes se puede poner", view.set_piece(old, "pieza", true) and view.accessories.has(old.path_join("pieza")))
	view.set_piece(old, "pieza", false)


## Guardar de nuevo con otro largo: la puesta cambia de malla y conserva su hueso y su sitio.
func _check_resave(view, panel, store, id: String) -> void:
	var key := id.path_join("pieza")
	var place := Transform3D(Basis(Vector3.UP, 0.5), Vector3(0.01, 0.02, 0.03))
	rigid.set_place(view.accessories[key], "LeftHand", place)
	var before: AABB = rigid.meshes(view.accessories[key])[0].mesh.get_aabb()
	var entry := _sword("Espada D4", SWORD_B)
	entry.reemplaza = id
	check("guarda otra vez", store.save(entry).error == "")
	panel.reload_packs()
	check("sigue puesta tras guardar", view.accessories.has(key))
	if not view.accessories.has(key):
		return
	var holder: BoneAttachment3D = view.accessories[key]
	check("cambia de malla", not rigid.meshes(holder)[0].mesh.get_aabb().is_equal_approx(before))
	check("conserva el hueso", holder.bone_name == &"LeftHand", holder.bone_name)
	check("conserva el sitio", rigid.get_place(holder).is_equal_approx(place))
	check("su fila sigue bajo Taller", panel.buttons.has(key) and panel.buttons[key].button_pressed)


## Borrarla en el Taller: se quita del personaje y sale del apartado; sin piezas, la pista.
func _check_remove(view, panel, store) -> void:
	for folder: String in made:
		store.remove(folder)
	panel.reload_packs()
	check("borrada: se quita del personaje", not view.accessories.keys().any(
		func(key: String) -> bool: return key.begins_with("taller_")))
	check("borrada: sale del apartado", not panel.buttons.keys().any(
		func(key: String) -> bool: return key.begins_with("taller_")))
	var hint: bool = panel.list.get_children().any(func(child: Node) -> bool:
		return child is Label and child.text == panel.WORKSHOP_HINT)
	check("sin piezas: título y pista", panel.list.get_node_or_null("Taller") != null and hint)


## El nombre de un accesorio de serie de la lista general (para repetirlo en el Taller).
func _serie_name(view) -> String:
	for card: Dictionary in view.library.pieces("accesorio", view.SPECIES):
		if not view.library.is_workshop(card["pack"]) and (card["sigue_al_cuerpo"] or rigid.is_rigid(card)):
			return card["nombre"].left(40)
	return "Sin serie"


func _recipe(params: Dictionary) -> Dictionary:
	return {"formato": "gamemolde-asset-receta", "version": 1, "id": "pieza", "modo": "espada_parametrica",
		"autor": "Taller", "licencia": "propia", "parametros": params, "colores": {"hoja": "#A0A0B0"}}


func _sword(title: String, params: Dictionary) -> Dictionary:
	var data := _recipe(params)
	return {"nombre": title, "receta": data, "malla": swords.generate(data).malla, "miniatura": null}


## Lo que le falta a algún vértice para pesar 1 en bone (el peor). Como probar_importar_pieza.
func _missing_weight(instance: MeshInstance3D, skeleton: Skeleton3D, bone: int) -> float:
	var arrays := instance.mesh.surface_get_arrays(0)
	var count: int = arrays[Mesh.ARRAY_VERTEX].size()
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var per := bones.size() / count
	var worst := 0.0
	for v: int in count:
		var on := 0.0
		for k: int in range(v * per, (v + 1) * per):
			if weights[k] <= 0.0:
				continue
			var named := instance.skin.get_bind_name(bones[k])
			var bound := instance.skin.get_bind_bone(bones[k]) if named == &"" else skeleton.find_bone(named)
			on += weights[k] if bound == bone else 0.0
		worst = maxf(worst, absf(1.0 - on))
	return worst


func check(label: String, ok: bool, detail := "") -> void:
	print(("  bien  " if ok else "  FALLO ") + label, " ", detail)
	if not ok:
		failures += 1


func _repo(path: String) -> String:
	return ProjectSettings.globalize_path("res://").path_join("../..").path_join(path).simplify_path()
