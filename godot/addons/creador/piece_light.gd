extends RefCounted
## M39 (ruta/pasos/M39_luces_como_pieza.md): una pieza da luz si su categoría está en agarres.json «luces». Sin interfaz.
## Uso:
##   var light := PieceLight.attach(RigidPiece.meshes(holder)[0], card)   # Light3D hija de esa malla, o null (sin luz)
##   PieceLight.flicker(light, seconds)                                    # cada frame: parpadeo suave (si la tabla lo pide)
## La luz sale del «punto» (metros, en el sitio de la pieza: el origen es su agarre) y el foco mira a «direccion».
## Al ser hija de la malla, sigue a la pieza al moverla con «Colocar» y desaparece con ella. No toca el .glb.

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
	light.set_meta("base_energy", light.light_energy)
	light.set_meta("flicker", entry.get("parpadeo", 0.0))
	light.add_to_group(GROUP)
	mesh.add_child(light)
	return light


## Estudio: la misma luz (copia) colgada del nodo del anclaje («<socket>_attachment/<socket>») del personaje horneado (los
## puntos de anclaje salen como nodos hijos del hueso, Sockets.to_nodes), en el mismo sitio que la malla de la pieza. Se va con el personaje
## al salir. null si la pieza no da luz o el anclaje no existe.
static func copy_to_socket(skeleton: Skeleton3D, socket: String, place: Transform3D, light: Light3D) -> Light3D:
	var holder := skeleton.get_node_or_null(socket + "_attachment/" + socket)  # el nodo del anclaje, en su sitio de reposo
	if light == null or holder == null:
		return null
	var copy: Light3D = light.duplicate()
	copy.set_meta("base_energy", light.get_meta("base_energy"))
	copy.set_meta("flicker", light.get_meta("flicker"))
	copy.transform = place * light.transform
	holder.add_child(copy)
	return copy


## Parpadeo suave: la energía de la tabla × (1 ± parpadeo), con dos senos lentos (sin saltos). Sin «parpadeo», fija.
static func flicker(light: Light3D, seconds: float) -> void:
	var amount: float = light.get_meta("flicker", 0.0)
	if amount > 0.0:
		var wave := 0.6 * sin(seconds * 9.0) + 0.4 * sin(seconds * 23.0 + 1.3)
		light.light_energy = float(light.get_meta("base_energy")) * (1.0 + amount * wave)
