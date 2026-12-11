extends SceneTree
# M61a: importar un .json de materiales (MaterialLibrary.import_file).
# - Un archivo guardado por «Guardar» de otra biblioteca se importa como propio, con sus valores y se guarda.
# - Un id repetido o con caracteres raros (../) se cambia por uno libre: no pisa nada ni sale de la carpeta.
# - Un archivo de otro formato o que no existe da aviso y no importa nada.
# Uso: (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot -s probar_importar_material.gd 2>&1 | grep -E 'FALLO|RESULTADO')
# Que detecta el fallo: en MaterialLibrary.import_file, `_safe_id(entry["id"])` -> `entry["id"]`: falla «el id raro se limpia».

const DIR_A := "user://prueba_importar_a"
const DIR_B := "user://prueba_importar_b"

var failures := 0


func _initialize() -> void:
	var repo := ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	for dir in [DIR_A, DIR_B]:
		for f in (DirAccess.get_files_at(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray()):
			DirAccess.remove_absolute(dir.path_join(f))
	var a = _library(repo, DIR_A)
	a.load_all()
	var mine: String = a.duplicate_material("metal")
	a.set_values(mine, {"metal": 0.33, "brillo_fuerza": 0.44})
	var b = _library(repo, DIR_B)
	b.load_all()
	var result: Dictionary = b.import_file(DIR_A.path_join(mine + ".json"))
	var ids: Array = result["ids"]
	_check(ids.size() == 1 and b.is_own(ids[0]) and absf(b.values(ids[0])["metal"] - 0.33) < 0.001, "se importa como propio con sus valores", str(result))
	_check(FileAccess.file_exists(DIR_B.path_join(ids[0] + ".json")), "se guarda en la carpeta de materiales propios")
	var again: Dictionary = b.import_file(DIR_A.path_join(mine + ".json"))
	_check(again["ids"].size() == 1 and again["ids"][0] != ids[0], "el mismo id otra vez no pisa: toma uno libre", str(again))
	var evil := FileAccess.open(DIR_A.path_join("raro.json"), FileAccess.WRITE)
	evil.store_string(JSON.stringify({"formato": "gamemolde-materiales", "version": 1,
		"materiales": [{"id": "../../Raro X", "nombre": "Raro", "valores": {"metal": 0.5}}, 7]}))
	evil.close()
	var weird: Dictionary = b.import_file(DIR_A.path_join("raro.json"))
	var wid: String = weird["ids"][0] if not weird["ids"].is_empty() else ""
	_check(wid == "______raro_x" and FileAccess.file_exists(DIR_B.path_join(wid + ".json")), "el id raro se limpia", wid)
	_check(weird["warnings"].size() == 1, "una entrada que no es material da aviso", str(weird["warnings"]))
	var bad: Dictionary = b.import_file(DIR_A.path_join("no_hay.json"))
	_check(bad["ids"].is_empty() and bad["warnings"].size() == 1, "un archivo que no existe: aviso y nada", str(bad))
	var other := FileAccess.open(DIR_A.path_join("otro.json"), FileAccess.WRITE)
	other.store_string("{\"formato\": \"otra-cosa\"}")
	other.close()
	bad = b.import_file(DIR_A.path_join("otro.json"))
	_check(bad["ids"].is_empty() and bad["warnings"].size() == 1, "otro formato: aviso y nada", str(bad))
	var fresh = _library(repo, DIR_B)
	fresh.load_all()
	_check(fresh.has(ids[0]) and fresh.has(wid), "al volver a leer, lo importado sigue")
	print("RESULTADO: ", "TODO BIEN" if failures == 0 else "%d FALLOS" % failures)
	quit(1 if failures else 0)


func _library(repo: String, dir: String):
	var library = load(repo.path_join("godot/addons/creador/material_library.gd")).new()
	library.builtin_path = repo.path_join("godot/addons/creador/materiales.json")
	library.user_dir = dir
	return library


func _check(ok: bool, text: String, detail := "") -> void:
	if not ok:
		failures += 1
		print("FALLO: ", text, " ", detail)
