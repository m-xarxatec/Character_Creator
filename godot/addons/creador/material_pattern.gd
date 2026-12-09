extends RefCounted
## Paso M27 (ruta/pasos/M27_texturas_ropa.md): texturas de material hechas con cuentas, sin imágenes: trama de tela,
## metal rayado y escamas. Solo el código del shader, para pegarlo en otro (hoy PieceShader; la piel, en M75).
## - mt_value(tipo, p): de 0 (surco) a 1 (relieve); p en celdas (una celda = un hilo, unas rayas, una escama).
## - mt_triplanar(tipo, pos, normal): la misma en 3D, proyectada en los tres planos según la normal (sin UV: la mayoría
##   de piezas no las tienen). La piel, que sí tiene UV, puede llamar a mt_value(tipo, UV * celdas).
## - mt_tone(tipo, pos, normal, celda, fuerza): multiplicador del color: 1 en el relieve, 1 − MT_DEPTH·fuerza en el surco.
## Uso: code = MaterialPattern.CODE + code  (fuera de las funciones del shader)
## M27b (ruta/pasos/M27b_textura_ropa_glb.md): value, triplanar y tone son la misma cuenta en la CPU, para hornear el
## dibujo en el .glb (pattern_bake.gd); hash2 da los mismos números que mt_hash.

const KINDS := ["Ninguna", "Trama de tela", "Metal rayado", "Escamas"]  # el valor de «textura» es el índice
const CODE := """// ---- M27: texturas de material (MaterialPattern) ----
const float MT_DEPTH = 0.6;  // PROVISIONAL (M27): cuánto oscurece el surco con fuerza 1

// M27b: con enteros (no con sin), para que la CPU (MaterialPattern.hash2) dé los mismos números al hornear el .glb.
float mt_hash(vec2 p) {
	uvec2 q = uvec2(ivec2(p));
	uint h = (q.x * 1597334677u) ^ (q.y * 668265261u);
	h = (h ^ (h >> 15u)) * 374761393u;
	h ^= h >> 13u;
	return float(h >> 8u) / 16777216.0;
}

// Trama: hilos que pasan por encima y por debajo, en damero (tafetán).
float mt_weave(vec2 p) {
	vec2 f = fract(p);
	bool across = mod(floor(p.x) + floor(p.y), 2.0) < 1.0;
	float thread = across ? sin(3.14159 * f.y) : sin(3.14159 * f.x);
	return thread * (0.75 + 0.25 * sin(3.14159 * (across ? f.x : f.y)));
}

// Metal rayado: rayas finas a lo largo de x, cada tramo con su fuerza; alguna, más honda.
float mt_brushed(vec2 p) {
	float row = floor(p.y * 6.0);
	float h = mt_hash(vec2(row, floor(p.x * 0.3 + 10.0 * mt_hash(vec2(row, 1.0)))));
	return h > 0.92 ? 0.15 : 0.55 + 0.45 * h;
}

// Escamas: filas desplazadas media escama; el borde redondo, abajo y oscuro.
float mt_scales(vec2 p) {
	p.y = -p.y;
	float row = floor(p.y);
	vec2 q = vec2(fract(p.x + 0.5 * mod(row, 2.0)) - 0.5, fract(p.y));
	float d = length(q) / 0.72;
	if (d > 1.0) { d = min(length(q - vec2(-0.5, 1.0)), length(q - vec2(0.5, 1.0))) / 0.72; }
	return 1.0 - smoothstep(0.55, 1.0, d);
}

float mt_value(int kind, vec2 p) {
	if (kind == 1) { return mt_weave(p); }
	if (kind == 2) { return mt_brushed(p); }
	if (kind == 3) { return mt_scales(p); }
	return 1.0;
}

float mt_triplanar(int kind, vec3 pos, vec3 n) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= max(w.x + w.y + w.z, 0.00001);
	return w.x * mt_value(kind, pos.zy) + w.y * mt_value(kind, pos.xz) + w.z * mt_value(kind, pos.xy);
}

float mt_tone(int kind, vec3 pos, vec3 n, float cell, float strength) {
	if (kind <= 0 || strength <= 0.0 || cell <= 0.0) { return 1.0; }
	return 1.0 - MT_DEPTH * strength * (1.0 - mt_triplanar(kind, pos / cell, n));
}

"""

const DEPTH := 0.6  # = MT_DEPTH del shader
const MASK := 0xFFFFFFFF


static func hash2(x: float, y: float) -> float:
	var h := (((int(x) & MASK) * 1597334677) & MASK) ^ (((int(y) & MASK) * 668265261) & MASK)
	h = ((h ^ (h >> 15)) * 374761393) & MASK
	h ^= h >> 13
	return float(h >> 8) / 16777216.0


static func value(kind: int, p: Vector2) -> float:
	match kind:
		1:  # trama
			var f := Vector2(p.x - floorf(p.x), p.y - floorf(p.y))
			var across := fposmod(floorf(p.x) + floorf(p.y), 2.0) < 1.0
			var thread := sin(PI * f.y) if across else sin(PI * f.x)
			return thread * (0.75 + 0.25 * sin(PI * (f.x if across else f.y)))
		2:  # rayado
			var row := floorf(p.y * 6.0)
			var h := hash2(row, floorf(p.x * 0.3 + 10.0 * hash2(row, 1.0)))
			return 0.15 if h > 0.92 else 0.55 + 0.45 * h
		3:  # escamas
			var y := -p.y
			var row := floorf(y)
			var q := Vector2(fposmod(p.x + 0.5 * fposmod(row, 2.0), 1.0) - 0.5, y - row)
			var d := q.length() / 0.72
			if d > 1.0:
				d = minf((q - Vector2(-0.5, 1.0)).length(), (q - Vector2(0.5, 1.0)).length()) / 0.72
			return 1.0 - smoothstep(0.55, 1.0, d)
	return 1.0


static func triplanar(kind: int, pos: Vector3, n: Vector3) -> float:
	var w := Vector3(pow(absf(n.x), 4.0), pow(absf(n.y), 4.0), pow(absf(n.z), 4.0))
	w /= maxf(w.x + w.y + w.z, 0.00001)
	return w.x * value(kind, Vector2(pos.z, pos.y)) + w.y * value(kind, Vector2(pos.x, pos.z)) \
		+ w.z * value(kind, Vector2(pos.x, pos.y))


static func tone(kind: int, pos: Vector3, n: Vector3, cell: float, strength: float) -> float:
	if kind <= 0 or strength <= 0.0 or cell <= 0.0:
		return 1.0
	return 1.0 - DEPTH * strength * (1.0 - triplanar(kind, pos / cell, n))
