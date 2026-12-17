class_name GameToon
extends RefCounted
## M40b2 (ficha `ruta/pasos/M40b2_toon_malla_junta.md`): el material toon de la malla junta de «Optimizado para juego»
## (GameMerge), para un juego sin el addon. Es el shader de pieza (PieceShader) del estilo del cuerpo, incrustado, todo
## zona 0 en blanco: el color sale de base_tex, que la .tscn (ExportScene, SETUP con atlas) toma del .glb al arrancar.
## Sin mapas de la piel (sus UV no son las del atlas); el contorno, el del cuerpo sin sus mapas de cara y manos.
## Uso (body_view.gd, al empezar a exportar):
##   job["game_toon"] = GameToon.make(species.mesh)

const BodyMaterial := preload("body_material.gd")
const PieceShader := preload("piece_shader.gd")
const OUTLINE_MAPS := ["skin_zones", "skin_regions", "hide_mask", "base_tex"]


static func make(mesh: MeshInstance3D) -> ShaderMaterial:
	var body := BodyMaterial.standalone(mesh)
	var soft := mesh.material_override != null and BodyMaterial.is_soft(mesh)
	var material := ShaderMaterial.new()
	material.shader = Shader.new()
	material.shader.code = PieceShader.compose(soft)
	for name: String in (BodyMaterial.SOFT_DEFAULTS if soft else BodyMaterial.DEFAULTS):
		var value: Variant = body.get_shader_parameter(name)
		if value != null and not value is Texture:
			material.set_shader_parameter(name, value)
	PieceShader.init_zones(material, Color.WHITE)
	material.set_shader_parameter("unlit", false)
	var outline := body.get_meta("outline") as ShaderMaterial  # D20a: con piel transparente, next_pass es otra pasada
	for name: String in OUTLINE_MAPS:
		outline.set_shader_parameter(name, null)
	for name: String in ["skin_color", "garment_color"]:  # el color ya va en el atlas: el tinte de la línea sale de él
		outline.set_shader_parameter(name, Color.WHITE)
	material.next_pass = outline
	return material
