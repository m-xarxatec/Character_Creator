extends RefCounted
## M39 (ruta/pasos/M39_luces_como_pieza.md): una pieza da luz si su categoría está en agarres.json «luces». Sin interfaz.
## Uso:
##   var light := PieceLight.attach(RigidPiece.meshes(holder)[0], card)   # Light3D hija de esa malla, o null (sin luz)
##   PieceLight.flicker(light, seconds)                                    # cada frame: parpadeo suave (si la tabla lo pide)
## La luz sale del «punto» (metros, en el sitio de la pieza: el origen es su agarre) y el foco mira a «direccion».
## Al ser hija de la malla, sigue a la pieza al moverla con «Colocar» y desaparece con ella.
## M39b (ruta/pasos/M39b_luces_en_glb.md): al hornear (.glb y estudio) CharacterBaker la lee (read) y GlbExporter la
## cuelga del hueso o anclaje del personaje horneado (hang).

const GRIPS := preload("agarres.json")
const GROUP := "luz_pieza"  # todas las luces de pieza (vista y estudio): la vista las hace parpadear


## La entrada de la tabla para la categoría de la ficha; {} si no da luz.
static func spec(card: Dictionary) -> Dictionary:
	var data: Variant = (GRIPS as JSON).data
	var table: Variant = data.get("luces", {}) if data is Dictionary else {}
	var entry: Variant = table.get("categorias", {}).get(card.get("categoria", ""), {}) if table is Dictionary else {}
	return entry if entry is Dictionary else {}


## Crea la luz de esa ficha como hija de mesh (null si la categoría no da luz).
static func attach(mesh: Node3D, card: Dictionary) -> Light3D:
	var entry := spec(card)
	if entry.is_empty():
		return null
	var light: Light3D = SpotLight3D.new() if entry.get("tipo", "omni") == "spot" else OmniLight3D.new()
	light.name = "luz"
	var c: Array = entry.get("color", [1, 1, 1])
	light.light_color = Color(c[0], c[1], c[2])
	light.light_energy = entry.get("energia", 1.0)
	var range_m: float = entry.get("alcance", 5.0)
	if light is SpotLight3D:
		light.spot_range = range_m
		light.spot_angle = entry.get("angulo", 40.0)
	else:
		light.omni_range = range_m
	var p: Array = entry.get("punto", [0, 0, 0])
	var at := Vector3(p[0], p[1], p[2])
	var d: Array = entry.get("direccion", [0, 0, -1])
	var dir := Vector3(d[0], d[1], d[2]).normalized()
	var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
	light.transform = Transform3D(Basis.looking_at(dir, up), at)
	light.light_specular = 0.0  # SH.12: luz de acento: no tiñe lo que no alcanza (toon_soft, main_light)
	light.set_meta("base_energy", light.light_energy)
	light.set_meta("flicker", entry.get("parpadeo", 0.0))
	light.add_to_group(GROUP)
	mesh.add_child(light)
	return light


## M39b: los datos de una luz de pieza (para el horneado, sin el nodo): la energía de la tabla, no la del parpadeo.
static func read(light: Light3D) -> Dictionary:
	var spot := light is SpotLight3D
	return {"spot": spot, "color": light.light_color, "energy": light.get_meta("base_energy", light.light_energy),
		"range": light.spot_range if spot else (light as OmniLight3D).omni_range,
		"angle": light.spot_angle if spot else 0.0, "flicker": light.get_meta("flicker", 0.0)}


## M39b: una luz nueva con esos datos (en el estudio parpadea igual que la del vivo).
static func make(data: Dictionary, name: String) -> Light3D:
	var light: Light3D = SpotLight3D.new() if data["spot"] else OmniLight3D.new()
	light.name = name
	light.light_color = data["color"]
	light.light_energy = data["energy"]
	if light is SpotLight3D:
		light.spot_range = data["range"]
		light.spot_angle = data["angle"]
	else:
		light.omni_range = data["range"]
	light.light_specular = 0.0  # SH.12
	light.set_meta("base_energy", data["energy"])
	light.set_meta("flicker", data["flicker"])
	light.add_to_group(GROUP)
	return light


## M39b: cuelga las luces horneadas (CharacterBaker: {name, bone, local, data}) del personaje de Sockets.to_nodes: de un
## anclaje, de su nodo («<socket>_attachment/<socket>»); de otro hueso, de un BoneAttachment3D «<hueso>_luces». En el
## .glb salen como KHR_lights_punctual, hijas de ese nodo o hueso.
static func hang(character: Node3D, lights: Array, socket_names: Array) -> void:
	var skeleton: Skeleton3D = character.get_child(0)
	for entry: Dictionary in lights:
		var bone: String = entry["bone"]
		var holder := skeleton.get_node_or_null(bone + "_attachment/" + bone) if bone in socket_names else \
			skeleton.get_node_or_null(bone + "_luces")
		if holder == null:
			var attachment := BoneAttachment3D.new()
			attachment.name = bone + "_luces"
			skeleton.add_child(attachment)
			attachment.bone_name = bone
			holder = attachment
		var light := make(entry["data"], entry["name"])
		light.transform = entry["local"]
		holder.add_child(light)


## Parpadeo suave: la energía de la tabla × (1 ± parpadeo), con dos senos lentos (sin saltos). Sin «parpadeo», fija.
static func flicker(light: Light3D, seconds: float) -> void:
	var amount: float = light.get_meta("flicker", 0.0)
	if amount > 0.0:
		var wave := 0.6 * sin(seconds * 9.0) + 0.4 * sin(seconds * 23.0 + 1.3)
		light.light_energy = float(light.get_meta("base_energy")) * (1.0 + amount * wave)
