extends RefCounted
## Lo que las pruebas esperan de las expresiones según blender/expresiones.json (el mismo orden que
## blender/expresiones.py: las recetas en su orden y, al final, las correcciones de las que mueven los párpados (M5):
## el parpadeo «propio» y las que traen «parpados», cada una con las 10 formas de ojo de FIXES).
## repo: la raíz del repositorio. Sin recetas, las dos listas están vacías.

const FIXES := ["eye_tall_decr", "eye_tall_incr", "eye_size_decr", "eye_size_incr", "eye_corner_decr", "eye_corner_incr",
	"eye_position_decr", "eye_position_incr", "eye_spacing_decr", "eye_spacing_incr"]


static func recipes(repo: String) -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(repo.path_join("blender/expresiones.json")))
	return data["expresiones"] if data is Dictionary else {}


## Nombres VRM que lleva el .glb exportado (sin prefijo), en su orden.
static func vrm_names(repo: String) -> Array:
	return recipes(repo).keys()


## Si la receta mueve los párpados (y lleva correcciones).
static func has_lids(recipe: Variant) -> bool:
	return (recipe is String and recipe == "propio") or (recipe is Dictionary and recipe.has("parpados"))


## Formas expr_* de cuerpo.glb (datos), con las correcciones al final.
static func shape_names(repo: String) -> Array:
	var all := recipes(repo)
	var out := []
	for name: String in all:
		out.append("expr_" + name)
	for name: String in all:
		if has_lids(all[name]):
			for fix: String in FIXES:
				out.append("expr_%s*%s" % [name, fix])
	return out
