// Paso SH.2: toon anime. Sombra calculada desde el color de cada zona (D48). Apagado por defecto (BodyMaterial.soft_enabled).
// El bloque «Común» se comparte con eye_layers.gdshader (SH.2b): si se cambia aquí, se cambia igual allí.
shader_type spatial;
render_mode specular_disabled;  // SH.3b: sin ambient_light_disabled, la luz ambiente de la escena se suma (D48 c)

uniform vec3 skin_color : source_color = vec3(0.80, 0.80, 0.80);
uniform vec3 garment_color : source_color = vec3(0.20, 0.20, 0.23);
uniform vec3 mouth_color : source_color = vec3(0.03, 0.02, 0.02);  // 9.8b (D58): interior de la boca (verde del color = 0)
uniform bool show_garment = true;
uniform bool unlit = false;
uniform float threshold : hint_range(-1.0, 1.0) = 0.05;
uniform float softness : hint_range(0.0, 0.5) = 0.09;
uniform float shade_strength : hint_range(0.0, 1.0) = 1.0;
// F26: sombra de la piel elegida a mano (D48: «como mucho, en avanzado»). 0 = la calculada, como antes; 1 = shade_color.
uniform float shade_pick : hint_range(0.0, 1.0) = 0.0;
uniform vec3 shade_color : source_color = vec3(0.62, 0.42, 0.45);
uniform float ground_weight : hint_range(0.0, 1.0) = 0.025;
uniform vec3 rim_color : source_color = vec3(1.0, 0.95, 0.92);
uniform float rim_strength : hint_range(0.0, 1.0) = 0.075;
uniform float rim_width : hint_range(0.0, 1.0) = 0.3;
uniform float edge_strength : hint_range(0.0, 1.0) = 0.0;  // SH.3c: banda cálida entre luz y sombra; 0 = apagada
uniform float gloss_strength : hint_range(0.0, 1.0) = 0.0;  // SH.3d: brillo suave de la piel (no en la prenda); 0 = apagado
uniform float gloss_size : hint_range(0.0, 0.5) = 0.05;
uniform float gloss_softness : hint_range(0.0, 0.5) = 0.05;
// SL.1: relleno cálido (la sombra de la piel recibe luz rebotada: cálida desde abajo, fría desde arriba) y borde de
// contraluz (más fuerte donde la luz viene de detrás, con color propio y corte nítido opcional). 0 = como antes.
uniform float fill_strength : hint_range(0.0, 1.0) = 0.0;
uniform vec3 fill_warm : source_color = vec3(1.0, 0.72, 0.58);
uniform vec3 fill_cool : source_color = vec3(0.70, 0.80, 1.0);
uniform float rim_back : hint_range(0.0, 1.0) = 0.0;
uniform float rim_sharp : hint_range(0.0, 1.0) = 0.0;
uniform float mid_strength : hint_range(0.0, 1.0) = 0.0;  // SL.4: rampa de 3 tonos (0: dos tonos, como antes)
uniform float mid_gap : hint_range(0.0, 0.6) = 0.3;  // F27: dónde empieza la luz alta tras el borde de la sombra (antes, fijo en 0,3)
uniform float smooth_light : hint_range(0.0, 1.0) = 0.0;  // D17a: 0 = corte de sombra (anime); 1 = luz continua (semirrealista)
uniform vec3 rim_back_color : source_color = vec3(1.0, 0.86, 0.74);
// SH.13: semirrealista tipo Overwatch (lo pone el estilo). real_light 0: manda la luz más fuerte, como antes (anime); 1: las
// luces se suman, en la sombra queda solo «Relleno» (fill_strength) de la luz y el brillo sale de la rugosidad.
uniform float real_light : hint_range(0.0, 1.0, 1.0) = 0.0;
uniform float real_rough : hint_range(0.05, 1.0) = 0.56;  // rugosidad de la piel: menos, brillo más pequeño y fuerte
uniform vec3 gloss_color : source_color = vec3(1.0, 0.96, 0.94);
// SH.8: zonas de la piel (datos/humana/piel.png; FORMATO.md). Sin textura (negro) no hay rubor, labios ni pecas.
uniform sampler2D skin_zones : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform float blush_amount : hint_range(0.0, 1.0) = 0.0;  // rubor; su color sale de la piel
uniform float lips_amount : hint_range(0.0, 1.0) = 0.0;  // labios; su color sale de la piel
uniform float freckles : hint_range(0.0, 10.0, 1.0) = 0.0;  // SH.8b: 0 = sin pecas; 1 = pocas en la cara ... 10 = todo el cuerpo
// PO.1: color elegido de rubor, labios y pecas (pick 0 = natural, sacado de la piel; 1 = el elegido), brillo de labial
// y tamaño y densidad de las pecas (1 = como antes).
uniform float blush_pick : hint_range(0.0, 1.0) = 0.0;
uniform vec3 blush_color : source_color = vec3(0.95, 0.45, 0.50);
uniform float lips_pick : hint_range(0.0, 1.0) = 0.0;
uniform vec3 lips_color : source_color = vec3(0.80, 0.30, 0.35);
uniform float lips_gloss : hint_range(0.0, 1.0) = 0.0;
uniform float freckle_pick : hint_range(0.0, 1.0) = 0.0;
uniform vec3 freckle_color : source_color = vec3(0.45, 0.28, 0.18);
uniform float freckle_size : hint_range(0.5, 2.5) = 1.0;
uniform float freckle_density : hint_range(0.5, 2.5) = 1.0;
// PO.2: pecas por región (regiones.png: R = región × 25, sin filtro; sin mapa, todas 1): × la cantidad del nivel;
// por encima de 1, la región se llena aunque el nivel no llegue (2: entera).
uniform sampler2D skin_regions : hint_default_black, filter_nearest, repeat_disable;
uniform float freckle_face : hint_range(0.0, 2.0) = 1.0;
uniform float freckle_cheeks : hint_range(0.0, 2.0) = 1.0;
uniform float freckle_neck : hint_range(0.0, 2.0) = 1.0;
uniform float freckle_shoulders : hint_range(0.0, 2.0) = 1.0;
uniform float freckle_chest : hint_range(0.0, 2.0) = 1.0;
uniform float freckle_back : hint_range(0.0, 2.0) = 1.0;
uniform float freckle_arms : hint_range(0.0, 2.0) = 1.0;
uniform float freckle_hands : hint_range(0.0, 2.0) = 1.0;
uniform float freckle_legs : hint_range(0.0, 2.0) = 1.0;
// PO.2: sombra de ojos (maquillaje.png: R párpado móvil, G bajo el ojo, B rabillo; rampa que recorta el difuminado).
// SL.3: A = manchas de los brillos de cara (sin textura, transparente: ninguna).
uniform sampler2D skin_makeup : hint_default_transparent, filter_linear_mipmap, repeat_disable;
uniform vec3 shadow_color : source_color = vec3(0.55, 0.32, 0.42);
uniform float shadow_amount : hint_range(0.0, 1.0) = 0.0;  // párpado móvil
uniform float shadow_under : hint_range(0.0, 1.0) = 0.0;  // bajo el ojo
uniform float shadow_wing : hint_range(0.0, 1.0) = 0.0;  // rabillo
uniform float shadow_soft : hint_range(0.0, 1.0) = 0.5;  // difuminado: 0 borde duro, 1 degradado entero
// SL.3: brillos de cara (punta de la nariz, pómulos y labio de abajo; A de skin_makeup) y translucidez (grosor.png: R =
// finura). 0 = como antes. Solo en la piel; el ojo no los usa (sus varyings, a 0).
uniform float face_shine : hint_range(0.0, 1.0) = 0.0;
uniform float translucency : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D skin_thickness : hint_default_black, filter_linear_mipmap, repeat_disable;
// M69b: relieve de la piel (relieve.png: R surco muscular, G surco natural, B oscuridad natural (M69e); sin mapa, ninguno). Zonas por id de
// skin_regions (G músculo 1–8, B surco 1–6; sin filtro, como las pecas; fuera de toda zona, 1). El surco sube el umbral
// de la sombra (entra en sombra antes: se mueve con la luz) y tiñe un poco hacia el color de sombra. Generales a 0: nada.
uniform sampler2D skin_relief : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform float muscle_definition : hint_range(0.0, 1.0) = 0.0;
uniform float fold_amount : hint_range(0.0, 1.0) = 0.0;
uniform float def_chest : hint_range(0.0, 2.0) = 1.0;
uniform float def_abs : hint_range(0.0, 2.0) = 1.0;
uniform float def_back : hint_range(0.0, 2.0) = 1.0;
uniform float def_shoulders : hint_range(0.0, 2.0) = 1.0;
uniform float def_arms : hint_range(0.0, 2.0) = 1.0;
uniform float def_glutes : hint_range(0.0, 2.0) = 1.0;
uniform float def_thighs : hint_range(0.0, 2.0) = 1.0;
uniform float def_calves : hint_range(0.0, 2.0) = 1.0;
uniform float fold_breast : hint_range(0.0, 2.0) = 1.0;
uniform float fold_buttocks : hint_range(0.0, 2.0) = 1.0;
uniform float fold_armpit : hint_range(0.0, 2.0) = 1.0;
uniform float fold_groin : hint_range(0.0, 2.0) = 1.0;
uniform float fold_navel : hint_range(0.0, 2.0) = 1.0;
uniform float fold_collar : hint_range(0.0, 2.0) = 1.0;
uniform float body_muscle = 0.5;  // los pone la vista desde «muscle» y «weight» (decisión 2b de la ficha M69)
uniform float body_weight = 0.5;
uniform float relief_shift : hint_range(0.0, 1.0) = 0.35;  // cuánto sube el umbral de la sombra un surco hondo
uniform float relief_tint : hint_range(0.0, 1.0) = 0.15;  // oscurecido fijo mínimo (que se note también a plena luz)
uniform float relief_dark : hint_range(0.0, 1.0) = 0.6;  // M69e: cuánto oscurece la oscuridad natural (B de relieve.png)
uniform float relief_bump : hint_range(0.0, 1.0) = 0.0;  // D17c: 0 = el relieve solo oscurece (hoy); 1 = inclina la normal
uniform sampler2D pattern_relief : hint_default_black, filter_linear_mipmap, repeat_disable;  // D19b: altura del dibujo de la piel (SkinPattern.relief)
uniform float pattern_bump : hint_range(0.0, 1.0) = 0.0;  // D19b: «Relieve» del dibujo (0 = plano)
uniform sampler2D tattoo_layer : source_color, hint_default_transparent, filter_linear_mipmap, repeat_disable;  // PO.3a: tatuajes (tattoo_paint.gd)
uniform sampler2D skin_glow_layer : hint_default_black, filter_linear_mipmap, repeat_disable;  // D20c: venas o runas (skin_glow.gd), cobertura en R
uniform vec3 skin_glow_color : source_color = vec3(1.0, 0.45, 0.1);  // D20c
uniform float skin_glow_strength : hint_range(0.0, 3.0) = 0.0;  // D20c: 0 = no brilla
// M24a: pintura facial (face_paint.gd). Trazos en unidades de la cara: paint_frame.xy el centro entre los ojos (UV),
// .zw hacia la barbilla con largo = media distancia entre ojos; x hacia la izquierda del personaje. Dos vec4 por trazo:
// [a, b] y [r0, r1]. paint_side: 0 los dos lados, 1 solo el izquierdo, 2 solo el derecho.
uniform float paint_design : hint_range(0.0, 12.0, 1.0) = 0.0;  // 0: ninguno
uniform float paint_variant : hint_range(0.0, 9.0, 1.0) = 0.0;
uniform float paint_amount : hint_range(0.0, 1.0) = 0.85;
uniform float paint_width : hint_range(0.5, 2.5) = 1.0;
uniform float paint_soft : hint_range(0.0, 1.0) = 0.15;
uniform float paint_side : hint_range(0.0, 2.0, 1.0) = 0.0;
uniform vec3 paint_color : source_color = vec3(0.72, 0.10, 0.14);
uniform vec4 paint_frame = vec4(0.0);
uniform vec4 paint_strokes[32];
// M24b: maquillaje de cara (face_makeup.gd), en el marco de paint_frame. Base en toda la cara; rubor con forma,
// contorno e iluminador en trazos con espejo: [a, b] y [r0, r1, difuminado, capa (0 rubor, 1 contorno, 2 iluminador)].
// Las formas de contorno e iluminador ya van en makeup_strokes (set_skin); 0 en todo: como antes.
uniform float base_amount : hint_range(0.0, 1.0) = 0.0;
uniform float base_tone : hint_range(-1.0, 1.0) = 0.0;  // -1 más tostada, 1 más clara
uniform float contour_amount : hint_range(0.0, 1.0) = 0.0;
uniform float contour_shape : hint_range(0.0, 3.0, 1.0) = 0.0;
uniform float glow_amount : hint_range(0.0, 1.0) = 0.0;
uniform float glow_shape : hint_range(0.0, 3.0, 1.0) = 0.0;
uniform float glow_pick : hint_range(0.0, 1.0) = 0.0;
uniform vec3 glow_color : source_color = vec3(1.0, 0.88, 0.74);
uniform float blush_shape : hint_range(0.0, 5.0, 1.0) = 0.0;  // 0: el rubor natural (R de skin_zones)
uniform float lips_shape : hint_range(0.0, 3.0, 1.0) = 0.0;  // 0: los labios naturales (B de skin_zones)
uniform vec4 makeup_strokes[32];
// M25: piel con sudor o mojada: brillos (y, mojada, un poco más oscura); solo aquí y en el .tres, no en el .glb (D66).
uniform float wet_amount : hint_range(0.0, 1.0) = 0.0;  // 0: seca, como antes
uniform float wet_mode : hint_range(0.0, 1.0, 1.0) = 0.0;  // 0: sudor (por regiones); 1: mojada (toda la piel)
// M26: material de la piel (materiales.json, BodyMaterial.set_skin «skin_material»): brillo, metal, borde y emisión.
// Todo a 0: piel normal, como antes. Solo en la piel (las piezas componen desde aquí con skin = 0).
uniform float skin_mat_gloss : hint_range(0.0, 1.0) = 0.0;
uniform float skin_mat_metal : hint_range(0.0, 1.0) = 0.0;
uniform float skin_mat_rim : hint_range(0.0, 1.0) = 0.0;
uniform float skin_mat_emission : hint_range(0.0, 1.0) = 0.0;
uniform float shadow_receive : hint_range(0.0, 1.0) = 1.0;  // SH.4: sombra proyectada que recibe; 0 = ninguna
uniform float face_shadow_receive : hint_range(0.0, 1.0) = 1.0;
uniform float face_light : hint_range(0.0, 0.5) = 0.0;
// D23b: sombra de cara limpia (ruta/pasos/D23_sombra_cara_limpia.md; cara_sombra.png en FORMATO.md). En la cara, la luz
// sale del mapa de umbrales según el ángulo horizontal de la luz en la cabeza (hair_head). face_sdf 0 o sin mapa (su A
// es 1; sin textura, 0): como antes.
uniform sampler2D face_shadow_map : hint_default_transparent, filter_linear_mipmap, repeat_disable;
uniform float face_sdf : hint_range(0.0, 1.0) = 0.0;  // 0: la cara se sombrea como antes; 1: sigue el mapa
uniform float face_sdf_soft : hint_range(0.0, 0.2) = 0.02;  // borde de la sombra del mapa
// SH.6b: banda de brillo del pelo («anillo»). Altura: la de la dirección del centro de la cabeza al punto, en el sistema
// del hueso de la cabeza (hair_head: mundo → cabeza, con origen en su centro; lo pone la vista cada fotograma). Fuerza 0
// salvo en piezas de pelo.
uniform float hair_band_strength : hint_range(0.0, 2.0) = 0.0;
uniform float hair_band_height : hint_range(-1.0, 1.0) = 0.55;
uniform float hair_band_width : hint_range(0.0, 0.5) = 0.07;
uniform float hair_band_softness : hint_range(0.0, 0.5) = 0.05;
uniform vec3 hair_band_color : source_color = vec3(1.0, 0.98, 0.95);
uniform mat4 hair_head = mat4(1.0);  // X.7: baja el umbral en la cara (más cara con luz); 0 = como el cuerpo  // SH.4: y en la cara (canal A de skin_zones), × la de arriba
uniform sampler2D detail_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float detail_amount : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D hide_mask : hint_default_transparent, filter_nearest, repeat_disable;  // 12.1b: piel bajo la ropa
uniform sampler2D base_tex : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;  // 13.3h: textura de la pieza

// D23b: un solo varying (el límite es 32 y las piezas ya usan casi todos). xy: umbrales del mapa aquí (x: luz desde la
// derecha del personaje; y: desde la izquierda); z: cuánto sigue la cara el mapa (face_sdf × cara × hay mapa; 0 = como antes).
varying vec3 face_sdf_data;

// D23b: la luz de la cara (0–1), de la de la normal (lit) a la del mapa según face_sdf_data.z. light: hacia la luz, en el
// mundo. Ángulo horizontal en la cabeza (sin la altura, D23 §4 3a): 0 de frente, 1 de lado, > 1 por detrás. En sombra
// pasado el umbral, con un borde de 2 × face_sdf_soft; por detrás, toda en sombra. Fuera del bloque común: el ojo tiene
// la suya, que no cambia nada.
float face_lit(float lit, vec3 light) {
	if (face_sdf_data.z <= 0.0) {
		return lit;
	}
	vec3 head = mat3(hair_head) * light;
	float angle = atan(abs(head.x), head.z + 0.00001) / (PI / 2.0);
	float limit = head.x < 0.0 ? face_sdf_data.x : face_sdf_data.y;
	float soft = max(face_sdf_soft, 0.0001);
	return mix(lit, smoothstep(angle - soft, angle + soft, limit + soft), face_sdf_data.z);
}

// ==== Común (SH.2b): idéntico en toon_soft.gdshader y eye_layers.gdshader; lo vigila probar_base_ojo.gd ====
const float SHADE_VALUE_LIGHT = 0.78;  // cuánto oscurece un color claro
const float SHADE_VALUE_DARK = 0.92;   // un color oscuro baja menos, para no acabar casi negro
const float SHADE_MIN_DROP = 6.0 / 255.0;  // SH.9: pero baja al menos esto (lo que baja la piel oscura): la tela oscura tiene sombra
const float SHADE_SATURATION = 1.08;  // colores medios y oscuros
const float SHADE_SATURATION_LIGHT = 1.35;  // colores claros: la sombra de la piel clara no debe quedar beige (D47)
const float SHADE_HUE_DEGREES = 5.0;   // hacia el rojo, por el camino corto
const float EDGE_SATURATION = 1.6;  // SH.3c: la banda del borde entre luz y sombra, más saturada que el color
const float EDGE_HUE_DEGREES = 8.0;  // y más girada hacia el rojo que la sombra

varying vec3 shade_ratio;
varying vec3 edge_ratio;  // SH.3c: edge_of(color) / color
// SH.11: los números sueltos van de cuatro en cuatro: cada varying ocupa un sitio entero de los 32 aunque sea un float, y las
// piezas ya los llenaban. Se usan por su nombre, como antes; pack_b.w está libre.
varying vec4 pack_a;
varying vec4 pack_b;
#define gloss_mask pack_a.x  // SH.3d: 1 donde puede haber brillo (piel con luces), 0 donde no
#define lips_shine pack_a.y  // PO.1: brillo de labial aquí (0 fuera de los labios y en el ojo)
#define edge_from pack_a.z  // X.7: umbral de la luz aquí (threshold; en la cara, threshold - face_light)
#define band_amount pack_a.w  // SH.6b: banda de brillo del pelo aquí (0 fuera de ella y en todo lo que no es pelo)
#define receive pack_b.x  // SH.4: cuánto oscurece la sombra proyectada aquí (0: nada; 1: hasta el color de sombra)
#define through_amount pack_b.y  // SL.3: translucidez aquí (finura de grosor.png × translucency; 0 fuera de la piel y en el ojo)
#define face_spot pack_b.z  // SL.3: brillo de cara aquí (A de maquillaje.png × face_shine; 0 fuera de las manchas y en el ojo)

vec3 to_srgb(vec3 c) {
	return mix(12.92 * c, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c));
}

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

vec3 rgb_to_hsv(vec3 c) {
	vec4 k = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, k.wz), vec4(c.gb, k.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + 1e-5)), d / (q.x + 1e-5), q.x);
}

vec3 hsv_to_rgb(vec3 c) {
	vec3 p = abs(fract(c.xxx + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
	return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}

// El giro se reduce en colores casi neutros: blanco, gris y negro no cogen matiz.
vec3 shade_of(vec3 color) {
	vec3 hsv = rgb_to_hsv(to_srgb(clamp(color, 0.0, 1.0)));
	float to_red = fract(0.5 - hsv.x) - 0.5;
	float turn = clamp(to_red, -SHADE_HUE_DEGREES / 360.0, SHADE_HUE_DEGREES / 360.0) * min(hsv.y * 4.0, 1.0);
	float value = mix(SHADE_VALUE_DARK, SHADE_VALUE_LIGHT, smoothstep(0.2, 0.8, hsv.z));
	float saturation = mix(SHADE_SATURATION, SHADE_SATURATION_LIGHT, smoothstep(0.75, 0.92, hsv.z));
	vec3 shaded = vec3(fract(hsv.x + turn), min(hsv.y * saturation, 1.0), max(min(hsv.z * value, hsv.z - SHADE_MIN_DROP), 0.0));
	return mix(color, to_linear(hsv_to_rgb(shaded)), shade_strength);
}

// SH.3c: color de la banda cálida del borde entre luz y sombra (la luz que «se cuela» bajo la piel): mismo valor que el
// color, más saturado y girado hacia el rojo. Como en shade_of, blanco, gris y negro no cogen matiz.
vec3 edge_of(vec3 color) {
	vec3 hsv = rgb_to_hsv(to_srgb(clamp(color, 0.0, 1.0)));
	float to_red = fract(0.5 - hsv.x) - 0.5;
	float turn = clamp(to_red, -EDGE_HUE_DEGREES / 360.0, EDGE_HUE_DEGREES / 360.0) * min(hsv.y * 4.0, 1.0);
	return to_linear(hsv_to_rgb(vec3(fract(hsv.x + turn), min(hsv.y * EDGE_SATURATION, 1.0), hsv.z)));
}

// D17a: luz continua, sin corte: media Lambert al cuadrado desde el umbral (x = N·L - umbral). Sube siempre con x, sin
// escalones, y deja algo de luz en la parte de atrás. smooth_light mezcla el corte del anime con esta.
float smooth_lit(float cut, float x) {
	float half_lambert = clamp(0.5 + 0.5 * x, 0.0, 1.0);
	return mix(cut, half_lambert * half_lambert, smooth_light);
}

const float OMNI_FULL = 0.5;  // SH.3a: a partir de esta atenuación una omni o foco da su suelo de sombra entero

const float REAL_GLOSS = 1.5;  // SH.13: con «Brillo» (gloss_strength) a 0,6, el de la muestra elegida
const float BOUNCE_GAIN = 1.25;  // SH.13: para que fill_cool y fill_warm tiñan sin oscurecer
const float ACCENT_GLOSS = 0.12;  // y en las luces de acento, casi nada: si no, el contraluz deja manchas blancas
const float ACCENT_FLAT = 0.45;  // SH.13: parte del contraluz en lo que mira de frente a la cámara
// SH.13: el brillo de una piel de rugosidad real_rough (GGX, con el Fresnel de la piel, 0,028): ancho y suave.
float real_gloss(vec3 n, vec3 l, vec3 v) {
	vec3 h = normalize(l + v);
	float nl = clamp(dot(n, l), 0.0, 1.0);
	float nh = clamp(dot(n, h), 0.0, 1.0);
	float a2 = pow(real_rough, 4.0);
	float d = nh * nh * (a2 - 1.0) + 1.0;
	float fresnel = 0.028 + 0.972 * pow(1.0 - clamp(dot(h, v), 0.0, 1.0), 5.0);
	return a2 / (d * d) * fresnel * 0.25 / max(0.15, mix(nl, clamp(dot(n, v), 0.0, 1.0), 0.5)) * nl;
}

void light() {
	float lit = smooth_lit(smoothstep(edge_from - softness, edge_from + softness, dot(NORMAL, LIGHT)), dot(NORMAL, LIGHT) - edge_from);
	vec3 light_in_world = (INV_VIEW_MATRIX * vec4(LIGHT, 0.0)).xyz;  // D23b: para la sombra de cara limpia (face_lit)
	lit = face_lit(lit, light_in_world);
	lit *= mix(1.0, smoothstep(0.15, 0.85, ATTENUATION), receive);  // SH.4: sombra proyectada, según receive
	vec3 full = LIGHT_COLOR / PI;
	// La direccional no se apaga con la distancia; omni y foco, sí, sin salto al llegar a su alcance.
	float reach = LIGHT_IS_DIRECTIONAL ? 1.0 : mix(smoothstep(0.0, OMNI_FULL, ATTENUATION), ATTENUATION, real_light);
	float below = 0.5 - 0.5 * (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	// SH.13: en el semirrealista la sombra es honda: queda «Relleno» (fill_strength) de la luz, algo fría por arriba y cálida
	// por abajo, como la que rebota del cielo y del suelo. En el anime, el color de sombra de siempre.
	vec3 bounce = mix(vec3(1.0), mix(fill_cool, fill_warm, below) * BOUNCE_GAIN, 0.5);
	vec3 shade = mix(shade_ratio, shade_ratio * fill_strength * bounce, real_light);
	// SH.3b: el rim es luz (sin luz no brilla) y entra en el tono de cada luz, antes del max().
	float rim = smoothstep(1.0 - rim_width, 1.0, 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0));
	// SH.3c: la banda vale 1 a mitad del paso de luz a sombra (también en el borde de la sombra proyectada) y 0 fuera.
	float band = 4.0 * lit * (1.0 - lit) * edge_strength;
	vec3 base = mix(shade, vec3(1.0), lit) * mix(vec3(1.0), edge_ratio, band);
	// SL.4: rampa de 3 tonos: sombra, un tono medio cálido (entre los dos, teñido como la banda) y luz, que empieza
	// mid_gap (F27) más allá del borde de la sombra. Con mid_strength = 0, los dos tonos de antes.
	const float MID_LIGHT = 0.55;
	float lit_high = face_lit(smooth_lit(smoothstep(edge_from + mid_gap - softness, edge_from + mid_gap + softness, dot(NORMAL, LIGHT)),
		dot(NORMAL, LIGHT) - edge_from - mid_gap), light_in_world)
		* mix(1.0, smoothstep(0.15, 0.85, ATTENUATION), receive);
	vec3 ramp = mix(mix(shade, mix(shade, vec3(1.0), MID_LIGHT) * edge_ratio, lit), vec3(1.0), lit_high);
	base = mix(base, ramp, mid_strength);
	// SL.1: relleno, solo en la piel (gloss_mask) y en la parte sin luz: acerca la sombra al color con luz, teñido.
	base += (1.0 - real_light) * fill_strength * gloss_mask * (1.0 - lit) * max(vec3(1.0) - shade_ratio, vec3(0.0)) * mix(fill_cool, fill_warm, below);
	// SL.3: translucidez: con la luz detrás, lo fino de la piel (orejas, aletas de la nariz, dedos) deja pasar luz cálida:
	// el tono se acerca al de la banda (edge_ratio, la luz bajo la piel) por THROUGH_GAIN, para que se vea también en la
	// piel oscura (D47). Va dentro del tono de esta luz: con el max(), contraluz y luz de frente no se suman.
	const float THROUGH_GAIN = 1.5;
	float through = pow(clamp(dot(VIEW, -normalize(LIGHT + 0.3 * NORMAL)), 0.0, 1.0), 2.0) * through_amount;
	base = mix(base, max(base, edge_ratio * THROUGH_GAIN), through);
	// SL.1: borde de contraluz, solo en la piel: en el lado que mira a la luz, cuanto más detrás esté la luz, más fuerte.
	float back_shape = smoothstep(1.0 - rim_width, mix(1.0, 1.0 - rim_width + 0.02, rim_sharp), 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0));
	float back = back_shape * smoothstep(-0.1, 0.4, dot(NORMAL, LIGHT)) * clamp(0.5 - 0.5 * dot(LIGHT, VIEW), 0.0, 1.0)
		* rim_back * gloss_mask;
	// SH.3d: brillo suave de piel (D49). Mancha de borde suave alrededor del medio vector, solo en la parte con luz. Aclara
	// el color de la piel por un factor (como mucho ×(1 + gloss_color)): igual de suave en piel clara y oscura.
	float gloss = smoothstep(1.0 - gloss_size - gloss_softness, 1.0 - gloss_size + gloss_softness,
		dot(NORMAL, normalize(LIGHT + VIEW))) * lit * (gloss_mask * gloss_strength * (1.0 - real_light) + lips_shine);
	// SL.3: brillos de cara (manchas de face_spot), enteros donde da la luz de cara: un lóbulo más ancho que el del brillo.
	float spot = smoothstep(0.5, 0.8, dot(NORMAL, normalize(LIGHT + VIEW))) * lit * face_spot;
	// SH.6b: la banda del pelo aclara el color del pelo como el brillo de piel, solo donde da la luz.
	vec3 tone = full * (base + rim_color * rim * rim_strength + gloss_color * (gloss + spot) + hair_band_color * band_amount * lit + rim_back_color * back) * reach;
	// SH.12: cuánto manda la sombra de esta luz: su «Specular» de Godot. 1 (de serie), luz principal: donde no llega pone su
	// color de sombra, como siempre. 0, luz de acento (contraluz, luces de color): solo cuenta donde da; si no, su color
	// de sombra teñía toda la piel, también la que no alcanza.
	float main_light = clamp(SPECULAR_AMOUNT, 0.0, 1.0);
	tone *= mix(clamp(max(lit, back), 0.0, 1.0), 1.0, main_light);
	// Lo que una luz de acento deja pasar por lo fino (orejas, dedos; SL.3) se suma a la principal: con el max() no se vería.
	vec3 passed = full * edge_ratio * edge_ratio * THROUGH_GAIN * through * reach * (1.0 - main_light);
	if (real_light > 0.5) {
		// SH.13: lo iluminado se suma entre luces; la sombra (solo la de la luz principal) va aparte, en SPECULAR_LIGHT, y ahí
		// manda la más fuerte: así el resultado tampoco depende del orden de las luces. Con una sola luz, suma tone.
		vec3 floor_tone = full * shade * reach * main_light;
		if (LIGHT_IS_DIRECTIONAL) {  // el contraluz luce en el borde; en lo que mira a la cámara (al girarla), menos: no quema
			tone *= mix(mix(ACCENT_FLAT, 1.0, pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.5)), 1.0, main_light);
		}
		tone += full * reach * real_gloss(NORMAL, LIGHT, VIEW) * REAL_GLOSS * gloss_strength * gloss_mask
			* mix(ACCENT_GLOSS, 1.0, main_light) * mix(1.0, smoothstep(0.15, 0.85, ATTENUATION), receive) / max(ALBEDO, vec3(0.05));
		DIFFUSE_LIGHT += tone + passed - floor_tone;
		SPECULAR_LIGHT = max(SPECULAR_LIGHT, floor_tone * ALBEDO);
	} else {
		// SH.3a: las luces no se suman, manda la más fuerte en cada canal. max() no depende del orden en que Godot
		// evalúa las luces: un contraluz no aclara la cara de delante y dos suelos de sombra no se acumulan.
		DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, tone);
		SPECULAR_LIGHT += passed * ALBEDO;
	}
}
// ==== Fin del común ====

// ---- SH.8: rubor, labios y pecas (solo la piel; el ojo no los usa) ----
const float FRECKLE_CELLS = 240.0;  // celdas por unidad de UV (la cara tiene el doble de UV por metro: pecas más finas)
const float FRECKLE_FIRST = 0.035;  // alcance del nivel 1 (fracción de 1,7 m desde el centro de la cara): nariz y mejillas
const float FRECKLE_OPACITY = 0.6;  // nada exagerado

// Un color hermano del de la piel: girado hacia `hue` (vueltas) como mucho `turn_degrees`, con la saturación y el valor
// multiplicados. Como en shade_of, los colores casi neutros no cogen matiz.
vec3 tint_of(vec3 color, float hue, float turn_degrees, float saturation, float value) {
	vec3 hsv = rgb_to_hsv(to_srgb(clamp(color, 0.0, 1.0)));
	float to_hue = fract(hue - hsv.x + 0.5) - 0.5;
	float turn = clamp(to_hue, -turn_degrees / 360.0, turn_degrees / 360.0) * min(hsv.y * 4.0, 1.0);
	return to_linear(hsv_to_rgb(vec3(fract(hsv.x + turn), min(hsv.y * saturation, 1.0), hsv.z * value)));
}

vec3 hash3(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yxz + 33.33);
	return fract((q.xxy + q.yzz) * q.zyx);
}

// M24a: distancia al trazo (cápsula con el radio de r0 a r1), negativa dentro.
float stroke_distance(vec2 p, vec4 ends, vec4 radii) {
	vec2 pa = p - ends.xy;
	vec2 ba = ends.zw - ends.xy;
	float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
	return length(pa - ba * h) - mix(radii.x, radii.y, h) * paint_width;
}

// M24a: cuánto tapa la pintura facial (0–1), como FacePaint.paint. face: A de skin_zones (0 en la cara); lips: su B.
float paint_cover(vec2 uv, float face, float lips) {
	float k = dot(paint_frame.zw, paint_frame.zw);
	float side = floor(paint_side + 0.5);  // como FacePaint.whole
	if (floor(paint_design + 0.5) < 0.5 || paint_amount <= 0.0 || k <= 0.0) {
		return 0.0;
	}
	vec2 rel = uv - paint_frame.xy;
	vec2 p = vec2(dot(rel, vec2(paint_frame.w, -paint_frame.z)), dot(rel, paint_frame.zw)) / k;
	if (p.x < -3.6 || p.x > 3.6 || p.y < -3.4 || p.y > 4.8) {  // FacePaint.REACH
		return 0.0;
	}
	float best = 1e3;
	for (int i = 0; i < 16; i++) {
		vec4 radii = paint_strokes[2 * i + 1];
		if (radii.x + radii.y <= 0.0) {
			continue;
		}
		if (side < 1.5) {
			best = min(best, stroke_distance(p, paint_strokes[2 * i], radii));
		}
		if (side < 0.5 || side > 1.5) {
			best = min(best, stroke_distance(vec2(-p.x, p.y), paint_strokes[2 * i], radii));
		}
	}
	float edge = mix(0.03, 0.3, paint_soft);
	float cover = 1.0 - smoothstep(-edge, edge, best);
	cover *= smoothstep(1.0, 1.2, length(vec2(abs(p.x) - 1.0, p.y) / vec2(0.55, 0.25)));  // la abertura del ojo, limpia
	cover *= 1.0 - smoothstep(0.15, 0.5, lips);
	cover *= 1.0 - smoothstep(0.3, 0.7, face);
	return cover * paint_amount;
}

// M24b: cobertura de cada capa (x rubor, y contorno, z iluminador) en el punto p de la cara, como FaceMakeup.layers.
float makeup_distance(vec2 p, vec4 ends, vec4 radii) {
	vec2 pa = p - ends.xy;
	vec2 ba = ends.zw - ends.xy;
	float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
	return length(pa - ba * h) - mix(radii.x, radii.y, h);
}

vec3 makeup_cover(vec2 p) {
	vec3 cover = vec3(0.0);
	for (int i = 0; i < 16; i++) {
		vec4 radii = makeup_strokes[2 * i + 1];
		if (radii.x + radii.y <= 0.0) {
			break;
		}
		float d = min(makeup_distance(p, makeup_strokes[2 * i], radii), makeup_distance(vec2(-p.x, p.y), makeup_strokes[2 * i], radii));
		float layer = floor(radii.w + 0.5);
		cover = max(cover, (1.0 - smoothstep(-radii.z, radii.z, d)) * vec3(float(layer < 0.5), float(layer > 0.5 && layer < 1.5), float(layer > 1.5)));
	}
	return cover * smoothstep(1.0, 1.2, length(vec2(abs(p.x) - 1.0, p.y) / vec2(0.55, 0.25)));  // la abertura del ojo, limpia
}

// M24b: la máscara de labios con su forma, como FaceMakeup.lips_mask (LIPS_MID y LIPS_HALF).
float lips_shaped(float b, vec2 p) {
	float shape = floor(lips_shape + 0.5);
	vec2 q = (p - vec2(0.0, 2.13)) / vec2(0.4, 0.35);
	if (shape > 2.5) {
		return smoothstep(0.08, 0.35, b);
	} else if (shape > 1.5) {
		return b * (1.0 - smoothstep(0.38, 0.6, abs(q.x)));
	} else if (shape > 0.5) {
		return b * (1.0 - smoothstep(0.2, 1.0, length(q)));
	}
	return b;
}

// M24b: los colores del maquillaje de cara, sacados del color (lineal), como SkinPaint.
vec3 base_of(vec3 color) {
	vec3 even = tint_of(color, 0.07, 5.0, 1.0 - 0.25 * base_tone, 1.0);
	return base_tone >= 0.0 ? mix(even, vec3(1.0), 0.2 * base_tone) : even * (1.0 + 0.4 * base_tone);
}

vec3 glow_of(vec3 color) {
	return mix(mix(tint_of(color, 0.11, 8.0, 0.6, 1.0), vec3(1.0), 0.45), glow_color, glow_pick);
}

// Cuánto tapa una peca este punto (0–1). near: canal G de skin_zones. El nivel N llega hasta la distancia
// FRECKLE_FIRST · (1 / FRECKLE_FIRST)^((N - 1) / 9): 1 = nariz y mejillas, 3 = la cara, 5 = cuello y pecho, 10 = todo.
// Más lejos del centro, menos pecas, y el nivel 1 lleva la mitad que el 10. Cuando una peca ocupa menos de un píxel, se apaga en vez de parpadear.
// PO.2: la cantidad de la región de este punto (1 fuera de toda región).
float freckle_region(vec2 uv) {
	int id = int(round(texture(skin_regions, uv).r * 255.0 / 25.0));
	float amounts[9] = float[9](freckle_face, freckle_cheeks, freckle_neck, freckle_shoulders, freckle_chest,
		freckle_back, freckle_arms, freckle_hands, freckle_legs);
	return id >= 1 && id <= 9 ? amounts[id - 1] : 1.0;
}

float freckle_cover(vec2 uv, float near) {
	float region = freckle_region(uv);  // PO.2
	if ((freckles < 0.5 && region <= 1.0) || near <= 0.0 || region <= 0.0) {
		return 0.0;
	}
	float level = max(freckles, 1.0);  // PO.2: con el nivel a 0, una región por encima de 1 usa el nivel 1
	float order = (1.0 - near) * (1.0 - near);
	float reach = FRECKLE_FIRST * pow(1.0 / FRECKLE_FIRST, (level - 1.0) / 9.0);
	float zone = 1.0 - smoothstep(reach * 0.7, reach, order);
	zone = region <= 1.0 ? zone * region : mix(zone, 1.0, region - 1.0);  // PO.2
	vec2 p = uv * FRECKLE_CELLS;
	float fade = 1.0 - smoothstep(0.3, 0.6, max(fwidth(p.x), fwidth(p.y)));
	if (zone * fade <= 0.0) {
		return 0.0;
	}
	float density = mix(0.35, 0.12, clamp(order / reach, 0.0, 1.0)) * mix(0.5, 1.0, (level - 1.0) / 9.0) * freckle_density;  // nivel 1: pocas; PO.1: densidad
	vec2 cell = floor(p);
	float cover = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 here = cell + vec2(float(x), float(y));
			vec3 h = hash3(here);
			if (h.z < density) {
				float radius = mix(0.14, 0.28, fract(h.z * 17.0)) * freckle_size;  // PO.1
				float d = length(p - (here + 0.2 + 0.6 * h.xy));
				float edge = max(fwidth(d), 0.02);
				cover = max(cover, (1.0 - smoothstep(radius - edge, radius + edge, d)) * mix(0.5, 1.0, fract(h.x * 7.0)));
			}
		}
	}
	return cover * zone * fade * FRECKLE_OPACITY;
}

// SH.9: ningún color baja de DARK_FLOOR de valor (sRGB), con el mismo matiz y saturación; los demás no cambian. Así el
// negro puro se lee gris muy oscuro (D47) y la línea (casi 0) se distingue. Más de 14/255 movería el negro 0,05 de SH.2.
const float DARK_FLOOR = 14.0 / 255.0;

// M25: cuánto brilla aquí la piel mojada. Sudor: por región de regiones.png (0 fuera, como sin mapa); mojada: toda.
const float WET_SHINE = 1.2;  // por el lóbulo del brillo de piel (el ancho de los brillos de cara aclaraba toda la cara)
const float WET_DARK = 0.12;  // mojada: cuánto oscurece la piel
float wet_cover(vec2 uv, float skin, float mouth) {
	int id = clamp(int(round(texture(skin_regions, uv).r * 255.0 / 25.0)), 0, 9);
	// sin región, cara, nariz y mejillas, cuello, hombros, pecho, espalda, brazos, manos, piernas
	float sweat[10] = float[10](0.0, 1.0, 1.0, 1.0, 1.0, 1.0, 0.5, 0.6, 0.0, 0.0);
	return wet_amount * (wet_mode >= 0.5 ? 1.0 : sweat[id]) * skin * mouth;
}

vec3 floor_dark(vec3 color) {
	vec3 hsv = rgb_to_hsv(to_srgb(clamp(color, 0.0, 1.0)));
	return hsv.z < DARK_FLOOR ? to_linear(hsv_to_rgb(vec3(hsv.xy, DARK_FLOOR))) : color;
}

// M69b: hondura del relieve aquí (0 sin relieve). Músculo × la zona × el cuerpo (más músculo, más; más grasa, menos)
// + surco natural × su zona. skin: 0 en la prenda (la prenda no lleva abdominales).
const float RELIEF_FAT = 0.8;  // cuánto lo borra la grasa (decisión 2b; a medir)
float relief_depth(vec2 uv, float skin) {
	if (muscle_definition + fold_amount <= 0.0 || skin <= 0.0) {
		return 0.0;
	}
	vec2 relief = texture(skin_relief, uv).rg;
	vec2 ids = texture(skin_regions, uv).gb;
	int muscle_id = int(round(ids.x * 255.0 / 25.0));
	int fold_id = int(round(ids.y * 255.0 / 25.0));
	float muscles[8] = float[8](def_chest, def_abs, def_back, def_shoulders, def_arms, def_glutes, def_thighs, def_calves);
	float folds[6] = float[6](fold_breast, fold_buttocks, fold_armpit, fold_groin, fold_navel, fold_collar);
	float muscle_zone = muscle_id >= 1 && muscle_id <= 8 ? muscles[muscle_id - 1] : 1.0;
	float fold_zone = fold_id >= 1 && fold_id <= 6 ? folds[fold_id - 1] : 1.0;
	float build = clamp(body_muscle - RELIEF_FAT * (body_weight - 0.5), 0.0, 1.5);
	return (relief.r * muscle_definition * muscle_zone * build + relief.g * fold_amount * fold_zone) * skin;
}

// M69e: oscuridad natural aquí (B de relieve.png: la raja de las nalgas), fija, sin luz: × «Surcos» × su zona × piel.
// D17c: la normal inclinada por una altura (relieve de verdad: la luz lo aclara por un lado y lo oscurece por el otro).
// Sin tangente ni mapa nuevo: derivadas de pantalla de la posición (dpdx, dpdy) y de la altura (dhx, dhy) (bump mapping
// de superficie sin parametrizar, Mikkelsen 2010). Una línea por paso: probar_relieve_bump.gd la lee y la evalúa.
const float RELIEF_HEIGHT = 0.004;  // m de hondura por unidad de relief_depth (un surco del abdomen: unos 0,7 mm)
vec3 relief_normal(vec3 n, vec3 dpdx, vec3 dpdy, float dhx, float dhy) {
	vec3 r1 = cross(dpdy, n);
	vec3 r2 = cross(n, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dhx * r1 + dhy * r2);
	return normalize(abs(det) * n - grad);
}

// D19b: altura del dibujo de la piel aquí (1 = centro de la escama o de la mancha, 0 = surco), en unidades de
// relief_depth: sube la superficie. Solo entra en el bloque de relief_bump (anime y clásico, igual). 0 sin dibujo.
const float PATTERN_HEIGHT = 0.25;  // × RELIEF_HEIGHT: 1 mm de escama con «Relieve» 1 (por revisar en la revisión visual)
float pattern_height(vec2 uv, float skin) {
	if (pattern_bump <= 0.0) { return 0.0; }
	return PATTERN_HEIGHT * pattern_bump * texture(pattern_relief, uv).r * skin;
}

// SH.13: la altura de la piel en un punto del mapa (m): el surco baja y el dibujo sube (D19b).
float skin_height(vec2 uv, float skin) {
	return -RELIEF_HEIGHT * relief_bump * (relief_depth(uv, skin) - pattern_height(uv, skin));
}

float relief_darkness(vec2 uv, float skin) {
	if (fold_amount <= 0.0 || skin <= 0.0) {
		return 0.0;
	}
	float dark = texture(skin_relief, uv).b;
	float id = texture(skin_regions, uv).b;
	int fold_id = int(round(id * 255.0 / 25.0));
	float folds[6] = float[6](fold_breast, fold_buttocks, fold_armpit, fold_groin, fold_navel, fold_collar);
	float fold_zone = fold_id >= 1 && fold_id <= 6 ? folds[fold_id - 1] : 1.0;
	return dark * fold_amount * fold_zone * skin;
}

void fragment() {
	if (texture(hide_mask, UV).a > 0.5) { discard; }
	float garment = show_garment ? step(0.5, min(COLOR.r, COLOR.a)) : 0.0;
	vec3 color = mix(skin_color, garment_color, garment) * texture(base_tex, UV).rgb;
	vec4 all_zones = texture(skin_zones, UV);
	vec3 zones = all_zones.rgb;  // SH.8: solo en la piel, nunca en la prenda
	receive = shadow_receive * mix(face_shadow_receive, 1.0, all_zones.a);  // A: 0 en la cara (sin textura, 1)
	edge_from = threshold - face_light * (1.0 - all_zones.a);
	vec4 face_map = texture(face_shadow_map, UV);  // D23b: sombra de cara limpia (face_lit)
	face_sdf_data = vec3(face_map.rg, face_sdf * (1.0 - all_zones.a) * face_map.a);
	band_amount = 0.0;
	if (hair_band_strength > 0.0 && !unlit) {
		vec3 local = (hair_head * vec4((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, 1.0)).xyz;
		float off = abs(normalize(local).y - hair_band_height);
		band_amount = hair_band_strength * (1.0 - smoothstep(hair_band_width - hair_band_softness,
			hair_band_width + hair_band_softness, off)) * smoothstep(0.0, 0.35, dot(NORMAL, VIEW));
	}
	float skin = 1.0 - garment;
	float depth = relief_depth(UV, skin);  // M69b: antes del maquillaje y del tatuaje (el tatuaje no se hunde)
	float dark = relief_dark * relief_darkness(UV, skin);  // M69e: oscuridad natural, hacia la misma sombra
	if (relief_bump > 0.0) {  // D17c: uniforme en todo el dibujo (las derivadas valen); la hondura baja la superficie
		// SH.13: la pendiente sale del mapa (un punto a cada lado) y no de restar píxeles vecinos, que dejaba cuadritos de 2 × 2.
		const float STEP = 1.0 / 1024.0;  // el lado de relieve.png
		float du = (skin_height(UV + vec2(STEP, 0.0), skin) - skin_height(UV - vec2(STEP, 0.0), skin)) / (2.0 * STEP);
		float dv = (skin_height(UV + vec2(0.0, STEP), skin) - skin_height(UV - vec2(0.0, STEP), skin)) / (2.0 * STEP);
		vec2 uvx = dFdx(UV);
		vec2 uvy = dFdy(UV);
		NORMAL = relief_normal(NORMAL, dFdx(VERTEX), dFdy(VERTEX), du * uvx.x + dv * uvx.y, du * uvy.x + dv * uvy.y);
	}
	if (depth + dark > 0.0) {
		depth *= 1.0 - relief_bump;  // D17c: con la normal inclinada, el oscurecido fijo baja (no se cuenta dos veces)
		edge_from += depth * relief_shift;
		vec3 relief_shade = mix(shade_of(color), color * mix(vec3(1.0), shade_color / max(floor_dark(skin_color), vec3(0.0001)),
			shade_strength), shade_pick);  // hacia la sombra de esta piel (F26: la elegida, si la hay)
		color = mix(color, relief_shade, min(relief_tint * depth + dark, 1.0));
	}
	float blush_mask = zones.r;
	float lips_mask = zones.b;
	float face_k = dot(paint_frame.zw, paint_frame.zw);
	if (face_k > 0.0 && all_zones.a < 0.7 && (base_amount + contour_amount + glow_amount > 0.0 || blush_shape >= 0.5 || lips_shape >= 0.5)) {
		vec2 rel = UV - paint_frame.xy;  // M24b: maquillaje de cara, antes del rubor
		vec2 p = vec2(dot(rel, vec2(paint_frame.w, -paint_frame.z)), dot(rel, paint_frame.zw)) / face_k;
		float on_face = (1.0 - smoothstep(0.3, 0.7, all_zones.a)) * skin;
		float off_lips = 1.0 - smoothstep(0.15, 0.5, zones.b);
		vec3 layers = makeup_cover(p);
		color = mix(color, base_of(color), base_amount * on_face);
		color = mix(color, tint_of(color, 0.05, 10.0, 1.15, 0.78), layers.y * contour_amount * off_lips * on_face);
		color = mix(color, glow_of(color), layers.z * glow_amount * off_lips * on_face);
		blush_mask = blush_shape >= 0.5 ? mix(zones.r, layers.x, on_face) : zones.r;
		lips_mask = lips_shaped(zones.b, p);
	}
	color = mix(color, mix(tint_of(color, 0.97, 12.0, 1.45, 0.96), blush_color, blush_pick), blush_mask * blush_amount * skin);  // hacia el rosa
	color = mix(color, mix(tint_of(color, 0.98, 14.0, 1.6, 0.85), lips_color, lips_pick), lips_mask * lips_amount * skin);
	color = mix(color, mix(tint_of(color, 0.07, 10.0, 1.35, 0.72), freckle_color, freckle_pick), freckle_cover(UV, zones.g) * skin);  // hacia el marrón
	if (shadow_amount + shadow_under + shadow_wing > 0.0) {  // PO.2: sombra de ojos
		vec3 mask = texture(skin_makeup, UV).rgb;
		vec3 cut = smoothstep(vec3(0.5 - 0.5 * shadow_soft), vec3(0.5 + 0.5 * shadow_soft + 0.001), mask);
		float shadow = max(max(cut.r * shadow_amount, cut.g * shadow_under), cut.b * shadow_wing);
		color = mix(color, shadow_color, shadow * skin);
	}
	color = mix(color, paint_color, paint_cover(UV, all_zones.a, zones.b) * skin);  // M24a: pintura facial
	vec4 tattoo = texture(tattoo_layer, UV);  // PO.3a: tatuajes, como TattooPaint.blend
	color = mix(color, tattoo.rgb, tattoo.a * skin);
	color = mix(color, mouth_color, (1.0 - COLOR.g) * skin);  // 9.8b (D58): el verde es 0 en la bolsa de la boca
	if (detail_amount > 0.0) {
		color *= mix(vec3(1.0), texture(detail_tex, UV).rgb / 0.266, detail_amount);
	}
	float wet = (wet_amount > 0.0 && !unlit) ? wet_cover(UV, skin, COLOR.g) : 0.0;  // M25
	if (wet > 0.0 && wet_mode >= 0.5) {
		color *= 1.0 - WET_DARK * wet;
	}
	color = floor_dark(color);
	float mat_on = (!unlit && skin_mat_gloss + skin_mat_metal + skin_mat_rim + skin_mat_emission > 0.0) ? skin : 0.0;  // M26
	if (mat_on > 0.0) {  // metal: las franjas del reflejo, como PieceShader; borde: rim teñido
		vec3 mat_reflect = reflect(-VIEW, NORMAL);
		float mat_bands = 0.3 + 0.6 * smoothstep(-0.06, 0.06, mat_reflect.y) + 0.5 * smoothstep(0.5, 0.56, mat_reflect.y);
		float mat_rim = smoothstep(1.0 - rim_width, 1.0, 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0));
		color *= mix(1.0, mat_bands, skin_mat_metal * mat_on) * (vec3(1.0) + rim_color * mat_rim * skin_mat_rim * mat_on);
	}
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	shade_ratio = shade_of(color) / max(color, vec3(0.0001));
	// F26: la elegida, como proporción sobre la piel lisa (así rubor, labios y pecas siguen en la sombra); la piel lisa
	// queda en shade_color. Con shade_pick = 0, la de arriba sin cambios. Las piezas no son piel: no les llega.
	shade_ratio = mix(shade_ratio, mix(vec3(1.0), shade_color / max(floor_dark(skin_color), vec3(0.0001)), shade_strength),
		shade_pick * skin);
	edge_ratio = edge_of(color) / max(color, vec3(0.0001));
	if (mat_on > 0.0) {  // M26: el metal no lleva sombra toon (como tone → franjas en PieceShader)
		shade_ratio = mix(shade_ratio, vec3(1.0), skin_mat_metal * mat_on);
		edge_ratio = mix(edge_ratio, vec3(1.0), skin_mat_metal * mat_on);
	}
	gloss_mask = unlit ? 0.0 : 1.0 - garment;
	lips_shine = unlit ? 0.0 : zones.b * lips_gloss * skin;  // PO.1
	face_spot = unlit ? 0.0 : smoothstep(0.35, 0.65, texture(skin_makeup, UV).a) * face_shine * skin;  // SL.3
	lips_shine += wet * WET_SHINE;  // M25: por la vía del brillo de labios (sin tocar el bloque común); con 0, nada
	lips_shine += skin_mat_gloss * mat_on;  // M26: brillo del material, por la misma vía
	through_amount = unlit ? 0.0 : texture(skin_thickness, UV).r * translucency * skin;  // SL.3
	if (mat_on > 0.0 && skin_mat_emission > 0.0) {
		EMISSION = color * skin_mat_emission * mat_on * 3.0;  // M26: neón (PieceShader.EMISSION_SCALE)
	}
	if (skin_glow_strength > 0.0 && !unlit) {  // D20c: el brillo de la piel (los tatuajes no brillan)
		EMISSION += skin_glow_color * texture(skin_glow_layer, UV).r * skin_glow_strength * skin;
	}
	if (unlit) {
		ALBEDO = vec3(0.0);
		EMISSION = color;
	} else {
		vec3 world_normal = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
		ALBEDO = color * (1.0 - ground_weight * (0.5 - 0.5 * world_normal.y));
	}
}
