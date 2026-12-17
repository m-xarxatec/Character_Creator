extends RefCounted
# IB.2 (ruta/pasos/IB.2_barra_y_panel.md): la ÚNICA lista de herramientas de la interfaz B (diseno/maqueta_v3.md §3.2).
# Cada herramienta: id, nombre (≤ 16), ayuda (una línea), atajo, icono (tema/iconos), grupo (personaje | crear | vista),
# tipo (panel | menu), partes ([parte, [ids de sección]]) y plataformas (pc, android).
# La clave de una sección es "herramienta/Parte/id"; su título, TITLES[id]. Lo que va dentro lo da cada panel con
# sections() (IB.4). Herramienta nueva: diseno/GUIA_CRECER_INTERFAZ.md.
# Uso: Tools.TOOLS · Tools.by_id("cuerpo") · Tools.key("cuerpo", "Piernas", "pies") · Tools.title("pies")

const TOOLS := [
	{"id": "cuerpo", "nombre": "Cuerpo", "ayuda": "Forma, proporciones y piel", "atajo": "Alt+1", "icono": "cuerpo",
		"grupo": "personaje", "tipo": "panel", "plataformas": ["pc", "android"],
		"partes": [["Global", ["plantilla", "forma", "malla"]], ["Cabeza", ["cabeza", "cuello"]],
			["Torso", ["hombros", "tronco", "pecho", "cintura"]], ["Cadera", ["caderas", "gluteos"]],
			["Brazos", ["brazos", "manos", "dedos"]], ["Piernas", ["piernas", "pies"]],
			["Piel", ["color", "rubor", "pecas", "pecas_zona", "tatuajes", "dibujo", "runas", "piercings", "mojada", "relieve",
				"relieve_musculos", "relieve_surcos", "avanzado"]]]},  # M69c: relieve
	{"id": "cara", "nombre": "Cara", "ayuda": "Forma, ojos, nariz, boca, orejas, maquillaje y gestos", "atajo": "Alt+2",
		"icono": "cara", "grupo": "personaje", "tipo": "panel", "plataformas": ["pc", "android"],
		"partes": [["Forma", ["cara", "mandibula"]], ["Ojos", ["editar", "forma", "iris", "pupila", "brillos"]],
			["Nariz", ["nariz"]], ["Boca", ["forma", "labios"]], ["Orejas", ["orejas"]], ["Cejas", ["cejas"]],
			["Maquillaje", ["sombra", "delineado", "cara", "pintura"]], ["Gestos", ["cara"]]]},
	{"id": "pelo", "nombre": "Pelo", "ayuda": "Peinado, color, brillo y material", "atajo": "Alt+3", "icono": "pelo",
		"grupo": "personaje", "tipo": "panel", "plataformas": ["pc", "android"],
		"partes": [["Peinado", ["peinados"]], ["Color", ["color"]], ["Brillo", ["brillo"]], ["Material", ["material"]]]},
	{"id": "ropa", "nombre": "Ropa", "ayuda": "Prendas, largo y material", "atajo": "Alt+4", "icono": "ropa",
		"grupo": "personaje", "tipo": "panel", "plataformas": ["pc", "android"],
		"partes": [["Prendas", ["puestas"]], ["Largo", ["largo"]], ["Material", ["zona"]]]},
	{"id": "extras", "nombre": "Extras", "ayuda": "Accesorios: colocar, material e importar", "atajo": "Alt+5",
		"icono": "extras", "grupo": "personaje", "tipo": "panel", "plataformas": ["pc", "android"],
		"partes": [["Piezas", ["puestas"]], ["Colocar", ["sitio"]], ["Material", ["material"]], ["Importar", ["importar"]]]},
	{"id": "estilo", "nombre": "Estilo", "ayuda": "Sombreado, contorno y brillos", "atajo": "Alt+6", "icono": "estilo",
		"grupo": "personaje", "tipo": "panel", "plataformas": ["pc", "android"],
		"partes": [["Sombreado", ["sombreado", "luz"]], ["Contorno", ["linea", "color_zona"]], ["Brillos", ["brillos"]]]},
	{"id": "pose", "nombre": "Pose", "ayuda": "Poses, huesos, manos, escena, luces y foto", "atajo": "Alt+7", "icono": "pose",
		"grupo": "personaje", "tipo": "panel", "plataformas": ["pc", "android"],
		"partes": [["Poses", ["biblioteca", "pose", "mezcla"]], ["Huesos", ["hueso", "espejo", "bloquear"]],
			["Manos", ["izquierda", "derecha"]], ["Escena", ["elementos", "fondo", "camara"]], ["Luces", ["luces"]],
			["Foto", ["imagen", "guardar"]]]},
	{"id": "taller", "nombre": "Taller de piezas", "ayuda": "Crea piezas propias: espadas, desde imagen…", "atajo": "Alt+8",
		"icono": "taller", "grupo": "crear", "tipo": "panel", "plataformas": ["pc"],
		"partes": [["Crear", ["nueva"]], ["Espada", ["modelo", "hoja", "proporcion", "forma", "colores"]],
			["Desde imagen", ["imagen", "forma", "color"]], ["Biblioteca", ["guardadas", "pieza"]]]},
	{"id": "materiales", "nombre": "Materiales", "ayuda": "Biblioteca y editor de materiales", "atajo": "Alt+9",
		"icono": "materiales", "grupo": "crear", "tipo": "panel", "plataformas": ["pc", "android"],
		"partes": [["Biblioteca", ["lista", "acciones"]],
			["Editar", ["principal", "mas", "pelaje", "textura", "vista_previa"]]]},
	{"id": "azar", "nombre": "Azar", "ayuda": "Tirada, atrevimiento, describir y fijar", "atajo": "Alt+R", "icono": "dado",
		"grupo": "vista", "tipo": "menu", "plataformas": ["pc", "android"], "partes": []},
	{"id": "sim", "nombre": "Simetría", "ayuda": "Dos lados a la vez, mantener la diferencia, igualar", "atajo": "Alt+X",
		"icono": "simetria", "grupo": "vista", "tipo": "menu", "plataformas": ["pc", "android"], "partes": []},
	{"id": "ver", "nombre": "Ver", "ayuda": "Prenda base, límites, zonas, rejilla y luz", "atajo": "Alt+V", "icono": "ver",
		"grupo": "vista", "tipo": "menu", "plataformas": ["pc", "android"], "partes": []},
]

## Título de cada sección (§3.2).
const TITLES := {
	"plantilla": "Plantilla", "forma": "Forma", "malla": "Malla", "cabeza": "Cabeza", "cuello": "Cuello",
	"hombros": "Hombros", "tronco": "Tronco", "pecho": "Pecho", "cintura": "Cintura", "caderas": "Caderas",
	"gluteos": "Glúteos", "brazos": "Brazos", "manos": "Manos", "dedos": "Dedos", "piernas": "Piernas", "pies": "Pies",
	"color": "Color", "rubor": "Rubor", "pecas": "Pecas", "pecas_zona": "Pecas por zona", "tatuajes": "Tatuajes",
	"dibujo": "Manchas y rayas",  # D19c
	"runas": "Runas y venas",  # D20c2
	"piercings": "Piercings", "mojada": "Mojada", "relieve": "Relieve", "relieve_musculos": "Músculos por zona",
	"relieve_surcos": "Surcos por zona", "avanzado": "Avanzado", "cara": "Cara", "mandibula": "Mandíbula",
	"editar": "Editar", "iris": "Iris", "pupila": "Pupila", "brillos": "Brillos", "nariz": "Nariz", "labios": "Labios",
	"orejas": "Orejas", "cejas": "Cejas", "sombra": "Sombra de ojos", "delineado": "Delineado", "pintura": "Pintura",
	"boca": "Boca", "peinados": "Peinados", "brillo": "Brillo", "material": "Material", "puestas": "Puestas",
	"largo": "Largo", "zona": "Zona", "sitio": "Sitio", "importar": "Importar", "sombreado": "Sombreado", "luz": "Luz",
	"linea": "Línea", "color_zona": "Color por zona", "biblioteca": "Biblioteca", "pose": "Pose", "mezcla": "Mezcla",
	"hueso": "Hueso", "espejo": "Espejo", "bloquear": "Bloquear", "izquierda": "Izquierda", "derecha": "Derecha",
	"elementos": "Elementos", "fondo": "Fondo", "camara": "Cámara", "luces": "Luces", "imagen": "Imagen",
	"guardar": "Guardar", "nueva": "Nueva", "modelo": "Modelo", "hoja": "Hoja", "proporcion": "Proporción",
	"colores": "Colores", "guardadas": "Guardadas", "pieza": "Pieza", "lista": "Materiales",
	"acciones": "Acciones", "principal": "Principal", "mas": "Más", "pelaje": "Pelaje", "textura": "Textura",
	"vista_previa": "Vista previa",
}


## IB.4: zona de deslizadores.csv → su sección (slider_panel.sections; clic en el cuerpo, «Ir a la parte», ↺).
## IB.7: secciones fijas: siempre abiertas, sin cabecera, arriba de su parte (p. ej. Ojos › Ambos / Izq. / Der.).
const FIXED := ["cara/Ojos/editar"]
const ZONE_SECTIONS := {
	"Global": "cuerpo/Global/forma", "Base": "cuerpo/Global/malla", "Cabeza": "cuerpo/Cabeza/cabeza",
	"Cuello": "cuerpo/Cabeza/cuello", "Hombros": "cuerpo/Torso/hombros", "Torso": "cuerpo/Torso/tronco",
	"Pecho": "cuerpo/Torso/pecho", "Cintura": "cuerpo/Torso/cintura", "Caderas": "cuerpo/Cadera/caderas",
	"Glúteos": "cuerpo/Cadera/gluteos", "Brazos": "cuerpo/Brazos/brazos", "Manos": "cuerpo/Brazos/manos",
	"Dedos": "cuerpo/Brazos/dedos", "Piernas": "cuerpo/Piernas/piernas", "Pies": "cuerpo/Piernas/pies",
	"Cara": "cara/Forma/cara", "Mandíbula": "cara/Forma/mandibula", "Ojos": "cara/Ojos/forma", "Nariz": "cara/Nariz/nariz",
	"Boca": "cara/Boca/forma", "Orejas": "cara/Orejas/orejas",
}
## Azar › Fijar: un chip por parte; fija todas sus zonas (las que el azar toca).
const LOCK_PARTS := [["Global", ["Global"]], ["Cabeza", ["Cabeza", "Cuello"]],
	["Torso", ["Hombros", "Torso", "Pecho", "Cintura"]], ["Cadera", ["Caderas", "Glúteos"]],
	["Brazos", ["Brazos", "Manos", "Dedos"]], ["Piernas", ["Piernas", "Pies"]],
	["Cara", ["Cara", "Mandíbula", "Ojos", "Nariz", "Boca", "Orejas"]]]


## [herramienta, parte] de una zona de deslizadores.csv ([] si no tiene).
static func zone_part(zone: String) -> Array:
	if not ZONE_SECTIONS.has(zone):
		return []
	var bits: PackedStringArray = ZONE_SECTIONS[zone].split("/")
	return [bits[0], bits[1]]


static func by_id(id: String) -> Dictionary:
	for tool: Dictionary in TOOLS:
		if tool["id"] == id:
			return tool
	return {}


## Las de esta plataforma ("pc" o "android").
static func for_platform(platform: String) -> Array:
	return TOOLS.filter(func(tool: Dictionary) -> bool: return platform in tool["plataformas"])


static func key(tool_id: String, part: String, section: String) -> String:
	return "%s/%s/%s" % [tool_id, part, section]


static func title(section: String) -> String:
	return TITLES.get(section, section.capitalize())


## Partes de una herramienta, solo sus nombres.
static func parts(tool_id: String) -> Array:
	return by_id(tool_id).get("partes", []).map(func(part: Array) -> String: return part[0])


## Ids de sección de una parte.
static func sections(tool_id: String, part: String) -> Array:
	for entry: Array in by_id(tool_id).get("partes", []):
		if entry[0] == part:
			return entry[1]
	return []


## Todas las claves de sección, en orden.
static func all_keys() -> Array[String]:
	var keys: Array[String] = []
	for tool: Dictionary in TOOLS:
		for entry: Array in tool["partes"]:
			for section: String in entry[1]:
				keys.append(key(tool["id"], entry[0], section))
	return keys
