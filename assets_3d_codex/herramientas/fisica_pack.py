"""D6a (ruta/pasos/D6_fisica_cuelga.md §5.1): una entrada «fisica» de pack.json, una cadena de huesos por eje.

cadena(eje, raiz, segmentos, radio) -> {"raiz", "desde", "por", "hasta", "segmentos", "radio", "rigidez", "arrastre",
"gravedad"}. eje: puntos (N×3, metros, la pieza de serie) de la raíz, hundida en la piel, a la punta. «desde» queda FUERA
metros por el eje (lo hundido sigue al cuerpo); «por», PUNTOS a la misma distancia hasta «hasta» (el último del eje).
Gravedad 0 de serie: como el pelo, las piezas ya cuelgan como deben y quietas no se mueven.
D6d: alcance (metros), para lo que cuelga dentro de una prenda: la cadena solo se lleva las islas de la malla con el
centro a menos de «alcance» del eje (las mangas, cordones o cintas, no el resto de la prenda).
D6b: anillo(puntos, arriba, segmentos) -> la entrada de una falda: «cadenas» cadenas alrededor del eje vertical de la
falda que bajan desde y = arriba (donde la tela deja de apoyarse en la cadera) hasta su bajo; «radio» encierra toda la
tela de debajo (más HOLGURA). puntos: los vértices de la falda, sin las mangas (lo de encima de «arriba» no cuenta;
el programa tampoco cuenta lo que va con los brazos).
"""
import numpy as np

FUERA = 0.04   # metros: 2 cm hundida + 2 cm fuera de la piel
PUNTOS = 6     # puntos intermedios del eje (ejes curvos)
HOLGURA = 0.05  # D6b: metros de más en el radio del anillo
RIGIDEZ, RIGIDEZ_PUNTA = 3.0, 1.5  # M47 (pedido del usuario): más rígidas que el pelo (1,0 y 0,4), no se mueven como él


def cadena(eje, raiz, segmentos, radio, rigidez=RIGIDEZ, arrastre=0.4, gravedad=0.0, alcance=None, rigidez_punta=None):
    eje = np.asarray(eje, float)
    arc = np.r_[0, np.cumsum(np.linalg.norm(np.diff(eje, axis=0), axis=1))]
    at = np.linspace(min(FUERA, arc[-1] / 4), arc[-1], PUNTOS + 2)
    p = [[round(float(np.interp(a, arc, eje[:, k])), 4) for k in range(3)] for a in at]
    out = {"raiz": raiz, "desde": p[0], "por": p[1:-1], "hasta": p[-1], "segmentos": int(segmentos),
           "radio": round(float(radio), 4), "rigidez": rigidez, "rigidez_punta": rigidez_punta if rigidez_punta is not None else RIGIDEZ_PUNTA * rigidez / RIGIDEZ,
           "arrastre": arrastre, "gravedad": gravedad}
    if alcance is not None:
        out["alcance"] = round(float(alcance), 4)
    return out


def colgante(puntos, desde, hacia, raiz, alcance, segmentos=4, radio=0.02):
    """D6d: cadena de una parte que cuelga dentro de una prenda (manga, cordón, cinta): eje recto de «desde» al centro
    de lo más lejano de «puntos» (sus vértices) en la dirección de «desde» a «hacia»; solo se lleva las islas con el
    centro a menos de «alcance» del eje."""
    p, desde = np.asarray(puntos, float), np.asarray(desde, float)
    d = np.asarray(hacia, float) - desde
    t = (p - desde) @ (d / np.linalg.norm(d))
    return cadena([desde, p[t >= np.quantile(t, 0.95)].mean(0)], raiz, segmentos, radio, alcance=alcance)


def manga(puntos, lado, joint_pos, alcance=0.10):
    """D6d: manga suelta de un lado («Left»/«Right»): cuelga del antebrazo, desde el codo hacia la mano."""
    codo = joint_pos(lado + "LowerArm")
    return colgante(puntos, codo, joint_pos(lado + "Hand"), lado + "LowerArm", alcance)


def anillo(puntos, arriba, segmentos, cadenas=24, raiz="Hips", radio=0.05, rigidez=RIGIDEZ, arrastre=0.4, gravedad=0.0):
    p = np.asarray(puntos, float)
    p = p[p[:, 1] < arriba]
    cx, cz = (p[:, 0].min() + p[:, 0].max()) / 2, (p[:, 2].min() + p[:, 2].max()) / 2
    reach = np.hypot(p[:, 0] - cx, p[:, 2] - cz).max() + HOLGURA
    ring = {"centro": [round(float(cx), 4), round(float(arriba), 4), round(float(cz), 4)],
            "radio": round(float(reach), 4), "alto": round(float(arriba - p[:, 1].min()), 4), "cadenas": int(cadenas)}
    return {"raiz": raiz, "anillo": ring, "segmentos": int(segmentos), "radio": round(float(radio), 4),
            "rigidez": rigidez, "rigidez_punta": RIGIDEZ_PUNTA * rigidez / RIGIDEZ, "arrastre": arrastre, "gravedad": gravedad}
