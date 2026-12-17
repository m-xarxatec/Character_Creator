"""M47b (ruta/pasos/M47_piezas_rigidas_ligeras.md §10): el campo «rigida» de pack.json para una pieza que se mueve
entera con las formas del cuerpo (traslación o caja), así su .glb sale sin formas (pack «version» 2).

separar(v, targets) -> {forma: [[tx, ty, tz], [sx, sy, sz]]}. v: vértices de la pieza (N×3, metros); targets:
{forma: desplazamiento N×3} (los del .glb de antes). Ajuste como RigidShapes.fit_shape del núcleo: traslación (media)
si basta (s = 1 exacto); si no, caja por mínimos cuadrados en cada eje. Las expresiones (expr_*) se quitan (M47a: la
pieza no se mueve al abrir la boca). Error (ValueError) si alguna forma se aparta más de TOL de su ajuste.
Redondeo: t a 1e-7 m y s a 1e-7.
Uso (en el generador):  card["rigida"] = rigida_pack.separar(v, targets)   y el .glb, con targets = {}.
"""
import numpy as np

TOL = 0.00001  # metros (0,01 mm), el de RigidShapes.TOL
EXPRESSION = "expr_"


def separar(v, targets):
    p = np.asarray(v, float)
    out = {}
    for name, d in targets.items():
        if name.startswith(EXPRESSION):
            continue
        q = p + np.asarray(d, np.float32).astype(float)  # lo que guardaba el .glb (float32)
        t, s = _fit(p, q)
        worst = np.linalg.norm(s * p + t - q, axis=1).max()
        if worst > TOL:
            raise ValueError("forma %s: no es traslación ni caja (se aparta %.4f mm)" % (name, worst * 1000))
        out[name] = [[round(float(x), 7) for x in t], [round(float(x), 7) for x in s]]
    return out


def _fit(p, q):
    t, s = q.mean(0) - p.mean(0), np.ones(3)
    if np.linalg.norm(p + t - q, axis=1).max() <= TOL:
        return t, s
    mp, mq = p.mean(0), q.mean(0)
    spread = ((p - mp) ** 2).sum(0)
    s = np.where(spread > 0, ((p - mp) * (q - mq)).sum(0) / np.where(spread > 0, spread, 1), 1.0)
    return mq - s * mp, s
