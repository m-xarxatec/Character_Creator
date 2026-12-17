extends RefCounted
# Paso 7.0: guardar y abrir el preset del personaje de la vista (valores, colores, prenda, acabado y, F63, ojos), en el formato
# de addons/creador/preset.gd. Sin interfaz: los botones están en body_actions.gd.
# Uso:
#   var error := PresetFile.save(path, body_view, editor.values)   # el nombre del preset = el del archivo
#   var text := PresetFile.to_text("", body_view, editor.values)    # paso P.4: para comparar
#   var loaded := PresetFile.read(path, body_view)                  # {"error": ""…} como Preset.from_text
#   if loaded["error"] == "": PresetFile.apply(loaded, body_view, editor)

const Preset := preload("../addons/creador/preset.gd")
const BodyMaterial := preload("../addons/creador/body_material.gd")
const EyeStyle := preload("../addons/creador/eye_style.gd")
const COLORS := ["skin_color", "garment_color", "brow_color", "blush_color", "lips_color", "freckle_color", "shadow_color", "liner_color", "shade_color", "paint_color", "glow_color"]  # AC.6c.4a: ceja; PO.1; PO.2; F26; M24a; M24b


static func save(path: String, view: SubViewportContainer, values: Dictionary) -> Error:
	var text := to_text(path.get_file().get_basename(), view, values)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(text + "\n")
	file.close()
	return OK


## El preset del personaje de la vista, como texto (paso P.4: también sirve para saber si hay cambios).
static func to_text(preset_name: String, view: SubViewportContainer, values: Dictionary) -> String:
	return Preset.to_text(to_dict(preset_name, view, values))


## Paso 10.2: el mismo preset como diccionario (va dentro del proyecto .gmolde).
static func to_dict(preset_name: String, view: SubViewportContainer, values: Dictionary) -> Dictionary:
	var mesh: MeshInstance3D = view.species.mesh
	var colors := {}
	for key: String in COLORS:
		colors[key] = BodyMaterial.get_color(mesh, key)
	return Preset.to_dict(preset_name, view.SPECIES, values, colors, BodyMaterial.is_garment_visible(mesh),
		BodyMaterial.get_finish(mesh), BodyMaterial.style_id(mesh), BodyMaterial.get_skin(mesh),
		EyeStyle.style(view.eyes), BodyMaterial.get_tattoos(mesh), BodyMaterial.get_line_colors(mesh), view.piercings,
		BodyMaterial.get_pattern(mesh), BodyMaterial.own_skin_material(mesh), BodyMaterial.skin_clear(mesh),
		BodyMaterial.get_glow(mesh))  # PO.3a; M70; PO.4a; D19a; M75; D20a; D20c


static func read(path: String, view: SubViewportContainer) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"error": "no existe el archivo"}
	return Preset.from_text(FileAccess.get_file_as_string(path), view.SPECIES, view.species.sliders)


## Valores al editor (un cambio para Deshacer) y aspecto al material y a los ojos (estos no entran en Deshacer).
static func apply(loaded: Dictionary, view: SubViewportContainer, editor) -> void:
	view.set_style_name(loaded.get("estilo", "clasico"))  # SH.7a: también las piezas; M8: por nombre
	Preset.apply_look(view.species.mesh, loaded)
	EyeStyle.apply_style(view.eyes, loaded.get("ojos", {}))  # F63
	view.set_piercings(loaded.get("piercings", []))  # PO.4a: antes de load_values, que los recoloca
	view.sync_lines()
	view.sync_line_colors()  # M70: también para volver a los del estilo
	editor.load_values(loaded["valores"])
