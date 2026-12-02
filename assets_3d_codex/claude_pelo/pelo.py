"""Herramientas comunes de los peinados (claude_pelo): cráneo medido, casquete, mechón en cinta con punta, anillas y
escritura con mapa del cuerpo.

- Cráneo: radio de la piel de la cabeza desde C por rayos (scalp(az, y, h): punto a h sobre la piel, a esa altura).
- Mechón: curva guía → cinta de sección en lente (6 u 8 vértices) con ancho y grueso por punto, tapas en los extremos.
- Seguir al cuerpo: pesos 100 % Head (el núcleo crea las cadenas y la física de lo que cuelga); mapa: cada vértice
  cuelga de la piel de la cabeza más cercana y, donde cuelga lejos de ella, de la piel de su raíz (4 + 4 anclas).
Azimut: 0° delante (+Z), + a la izquierda (+X), ±180° detrás.
"""
import json, math, sys
from pathlib import Path
import numpy as np
from scipy.spatial import cKDTree

HERE = Path(__file__).parent
sys.path.insert(0, str(HERE.parent / "claude_conjunto_amarillo"))
import generar_conjunto_amarillo as ca

sc, ns, tt, lm, v2, bl, sud, tr, bk, ct, tf, cs = ca.sc, ca.ns, ca.tt, ca.lm, ca.v2, ca.bl, ca.sud, ca.tr, ca.bk, ca.ct, ca.tf, ca.cs
P0, F0, unit, smooth, grid_faces = ca.P0, ca.F0, ca.unit, ca.smooth, ca.grid_faces
OUT = HERE.resolve().parents[1] / "godot" / "packs" / "claude_pelo"
C = np.array([0.0, 1.560, 0.053])
HEAD = sud.main_bone == "Head"
HEAD_T = sc.tris(HEAD | (~sud.hand_like & (sud.arm_w < 0.3) & (P0[:, 1] > 1.30)))
HEAD_I = lm.vq.JN.index("Head")


def adir(az, el):
    az, el = np.radians(az), np.radians(el)
    return np.stack([np.cos(el) * np.sin(az), np.sin(el), np.cos(el) * np.cos(az)], -1)


def skin_r(d):
    """Radio de la piel de la cabeza (y el cuello alto) desde C en las direcciones d."""
    d = np.atleast_2d(d)
    r = tf.cast(np.tile(C, (len(d), 1)), d, HEAD_T, True)
    ok = np.isfinite(r)
    if not ok.all():
        r[~ok] = np.interp(np.where(~ok)[0], np.where(ok)[0], r[ok]) if ok.any() else 0.09
    return r


def az_of(p):
    return np.degrees(np.arctan2(p[:, 0] - C[0], p[:, 2] - C[2]))


def el_at(az, y, h=0.0):
    """Elevación desde C a la que la superficie piel + h llega a la altura y (por azimut)."""
    az = np.atleast_1d(np.asarray(az, float))
    y = np.broadcast_to(np.asarray(y, float), az.shape)
    els = np.linspace(89, -75, 165)
    out = np.empty(len(az))
    for i, (a, yy) in enumerate(zip(az, y)):
        d = adir(np.full(len(els), a), els)
        ys = C[1] + d[:, 1] * (skin_r(d) + h)
        k = np.argmax(ys <= yy) if (ys <= yy).any() else len(els) - 1
        k = max(k, 1)
        t = (ys[k - 1] - yy) / max(ys[k - 1] - ys[k], 1e-9)
        out[i] = els[k - 1] + (els[k] - els[k - 1]) * t
    return out


def scalp(az, y, h):
    """Punto a h sobre la piel de la cabeza, en el azimut az y (aprox.) la altura y."""
    az = np.atleast_1d(np.asarray(az, float))
    h = np.broadcast_to(np.asarray(h, float), az.shape)
    el = el_at(az, y, h)
    d = adir(az, el)
    return C + d * (skin_r(d) + h)[:, None]


def on_head(p, h):
    """Lleva p a h sobre la piel de la cabeza por su dirección desde C."""
    d = unit(p - C)
    return C + d * (skin_r(d) + h)[:, None]


def resample(ctrl, step=0.012):
    ctrl = np.asarray(ctrl, float)
    p = tt.curve(ctrl, 400)
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]
    n = max(int(s[-1] / step) + 1, 4)
    u = np.linspace(0, s[-1], n)
    return np.stack([np.interp(u, s, p[:, k]) for k in range(3)], -1)


def arclen(p):
    return np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]


def head_normal(p):
    return unit(p - C)


def taper(s, tip=0.25, root=0.0):
    """Factor de ancho por fracción s del largo: 0 en la punta (último tip del largo), opcional desde la raíz."""
    f = np.clip((1 - s) / tip, 0, 1) ** 0.8 if tip > 0 else np.ones_like(s)
    if root > 0:
        f = f * (0.55 + 0.45 * smooth(s / root))
    return f


def strand(P, N, w, t, m=6, twist=None):
    """Cinta por los puntos P: ancho w (por B = T × N) y grueso t (por N); sección en lente de m vértices, tapas."""
    P = np.asarray(P, float)
    n = len(P)
    T = unit(np.gradient(P, axis=0))
    N = unit(N - T * (N * T).sum(1, keepdims=True))
    B = unit(np.cross(T, N))
    if twist is not None:
        c, s = np.cos(twist)[:, None], np.sin(twist)[:, None]
        B, N = B * c + N * s, N * c - B * s
    a = np.linspace(0, 2 * np.pi, m, endpoint=False)
    cx, sy = np.cos(a), np.sin(a)
    sy = np.sign(sy) * np.abs(sy) ** 0.5                       # lente: aristas afiladas a los lados
    w, t = np.broadcast_to(w, (n,)), np.broadcast_to(t, (n,))
    G = P[:, None] + B[:, None] * (w[:, None] / 2 * cx)[..., None] + N[:, None] * (t[:, None] / 2 * sy)[..., None]
    V = G.reshape(-1, 3)
    F = [grid_faces(n, m, False, True)]
    for end, ring in ((0, np.arange(m)), (n - 1, (n - 1) * m + np.arange(m))):
        c = len(V)
        V = np.r_[V, P[end][None]]
        F.append(np.array([[c, ring[(j + 1) % m], ring[j]] if end == 0 else [c, ring[j], ring[(j + 1) % m]]
                           for j in range(m)]))
    F = np.concatenate(F)
    return cs.orient_closed(V, F)


def ring(P, T, U, a_in, b_in, wall, height, k=16):
    """Anilla elíptica que abraza un mechón: eje T, semiejes de dentro (a_in por U, b_in por T × U), pared y alto."""
    T = unit(np.asarray(T, float))
    U = unit(U - T * (U @ T))
    Vv = np.cross(T, U)
    ang = np.linspace(0, 2 * np.pi, k, endpoint=False)
    path = P + np.outer((a_in + wall / 2) * np.cos(ang), U) + np.outer((b_in + wall / 2) * np.sin(ang), Vv)
    return bl.closed_tube(path, np.tile(T, (k, 1)), tr.rect(-height / 2, height / 2, wall))


def keep_out(p, gap):
    """Fuera de la piel del cuerpo (cuello, hombros, espalda) a gap."""
    return bk.push_out(np.asarray(p, float), gap)


HEAD_KD = cKDTree(P0[HEAD])


BODY = ~sud.hand_like & (sud.arm_w < 0.3)


def anchors(v, root=None):
    """La piel más cercana (sin brazos ni manos): en la cabeza, la de la cabeza; lo que cuelga, la de la espalda, el
    cuello o el pecho que tiene cerca (si crecen, lo apartan). root queda por compatibilidad."""
    return sud.nearest_skin(np.asarray(v, float), 8, BODY)


def part(mesh, zone, root=None):
    v = keep_out(np.asarray(mesh[0], float), 0.0015)   # ningún canto dentro de la piel
    jw = (np.tile([HEAD_I, 0, 0, 0], (len(v), 1)), np.tile([1.0, 0, 0, 0], (len(v), 1)))
    return (v, np.asarray(mesh[1]), zone, anchors(v, root), False, jw)


def write(parts, pid, name, color, zones, pack_id, pack_name, ref=None):
    ns.OUT = OUT
    for zone in zones:
        nv = sum(len(p[0]) for p in parts if p[2] == zone)
        print("   %-18s %-8s %6d vértices" % (pid, zone, nv))
    card = ns.write_piece(parts, pid, name, color, zones, "pelo", [])
    sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "herramientas"))
    import zonas_pack                                                        # MZ.3: «zonas» de cada pieza
    zonas_pack.ficha(card, OUT, zones)
    card["tipo"] = "pelo"
    if ref:
        ca.reference(Path(ref), pid, parts, zones)
    return card


def write_pack(cards, pack_id, pack_name):
    path = OUT / "pack.json"
    old = json.loads(path.read_text(encoding="utf-8"))["piezas"] if path.exists() else []
    ids = {c["id"] for c in cards}
    pack = {"formato": "gamemolde-pack", "version": 1, "id": pack_id, "nombre": pack_name, "autor": "GameMolde",
            "licencia": "CC0-1.0", "origen": "", "piezas": [c for c in old if c["id"] not in ids] + cards}
    path.write_text(json.dumps(pack, ensure_ascii=False, indent=1), encoding="utf-8")

