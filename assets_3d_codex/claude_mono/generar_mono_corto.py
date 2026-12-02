"""Mono corto utilitario (plano: planos/mono_corto_utilitario.webp).

Uso:  ~/.venvs/gamemolde_assets/bin/python generar_mono_corto.py
Escribe godot/packs/claude_mono/mono_corto.glb (+ .mapa; ranura «ropa_torso», cubre «ropa_piernas») y el pack.json.
Una sola pieza. Generador de maillots (claude_bodysuits/cortes.py): la piel recortada, ceñida, de una cara.
- Mangas cortas y perneras cortas (planos perpendiculares al hueso) con puño gris vuelto.
- Paneles verdes en los costados, delante y detrás; el borde de cada zona cortado por su línea (zonas.py): nítido.
- Cuello alto (el del jersey rosa, liso) con el interior verde; cremallera delante del bajo del cuello a la entrepierna.
- Correas por encima de los hombros con parche rojo delante y detrás; bolsas en las caderas con solapa, botón y
  parche rojo; pestaña roja en el bajo de cada pernera.
Zonas (COLOR_0): tela (0,0,0) negra; r rojo; g verde; b gris (puños); (1,0,1) correas, bolsas y cremallera.
Todo lo largo se barre por caminos alisados; las placas, con contorno curvo (sin escalones).
"""
import json
import math
import sys
from pathlib import Path

import numpy as np
from scipy.spatial import cKDTree

HERE = Path(__file__).parent
for d in ("claude_bodysuits", "claude_armadura_modular", "claude_cargo"):
    sys.path.insert(0, str(HERE.parent / d))
import cortes as ct
import generar_cargo as cg
import generar_jersey_rosa as jr
import generar_top_arnes as ta
import zonas

sud, tr, bk, P0, eva = ct.sud, ct.tr, ct.bk, ct.P0, cg.eva
OUT = HERE.resolve().parents[1] / "godot" / "packs" / "claude_mono"
PID, NAME = "mono_corto", "Mono corto utilitario"
ZONES = {"tela": (0, 0, 0, 1), "rojo": (1, 0, 0, 1), "verde": (0, 1, 0, 1), "gris": (0, 0, 1, 1),
         "correa": (1, 0, 1, 1)}
NECK_Y = 1.415                   # la tela acaba bajo el cuello alto
SLEEVE_T = 0.45                  # manga corta (0 hombro, 1 codo)
LEG_T = 0.36                     # pernera corta (0 cadera, 1 rodilla)
# paneles verdes: fuera de la franja central (|x| > W) y fuera de la franja del costado; por debajo de GREEN_TOP
WF = [(0.62, 0.070), (0.85, 0.068), (0.95, 0.058), (1.05, 0.042), (1.15, 0.050), (1.30, 0.068)]
WB = [(0.62, 0.075), (0.85, 0.075), (0.95, 0.070), (1.05, 0.048), (1.15, 0.058), (1.30, 0.075)]
SIDE = (90.0, 11.0)              # franja negra del costado: centro y media anchura (grados)
GREEN_TOP = 1.29
CUFF_H, CUFF_OUT = 0.014, 0.0040  # puños: media altura y grosor
ZIP_HW = 0.0032
STRAP_HW, STRAP_T = 0.011, 0.0025
MIN_MOVE = 0.0005
FORMAS_PROPIAS = ()


def smooth(x):
    return cg.smooth(x)


# ---------------- tela ----------------
def leg_cut(t_end):
    def f(V):
        t = cg.leg_frame(V[:, :3])[0]
        return np.where((V[:, 3] > 0.5) & (np.maximum(V[:, 4], V[:, 5]) < 0.5), t - t_end, -1.0)
    return f


def green_field(O, si, sw):
    """> 0 en lo verde (en metros, más o menos)."""
    x, y = np.abs(O[:, 0]), O[:, 1]
    phi = ta.phi_of(O)
    front = smooth((90 - phi) / 30 + 0.5)
    w = np.interp(y, *zip(*WF)) * front + np.interp(y, *zip(*WB)) * (1 - front)
    side = (np.abs(phi - SIDE[0]) - SIDE[1]) * 0.0015
    arm = (0.5 - (sud.arm_w[si] * sw).sum(1)) * 0.05
    return np.minimum.reduce([x - w, side, GREEN_TOP - y, arm])


def body(sleeve_t, leg_t, y_low):
    cuts = [ct.neck_top(NECK_Y), ct.sleeve("Left", sleeve_t), ct.sleeve("Right", sleeve_t), leg_cut(leg_t)]
    O, F, loops, si, sw = ct.sheet(cuts, y_range=(y_low, 1.50))
    F2, new, green = zonas.split(F, green_field(O, si, sw))
    O2 = zonas.lerp(O, new)
    si2, sw2 = zonas.lerp_skin(si, sw, new)
    Z = np.where(green[:, None], np.array(ZONES["verde"], float), np.array(ZONES["tela"], float))
    return (O, F, loops, si, sw), (O2, F2, si2, sw2, Z)


# ---------------- cuello alto ----------------
def collar():
    jr.TN_Y0, jr.TN_TOP_BACK, jr.TN_TOP_FRONT = 1.400, 1.490, 1.462
    jr.TN_OFF, jr.TN_RIB, jr.TN_FOLD = 0.010, 0.0, 0.0
    v, f = jr.turtleneck()
    n = jr.TN_ROWS * jr.TN_COLS
    zone = np.array(["tela"] * len(v), object)
    zone[n:2 * n] = "verde"                        # por dentro, verde
    return v, f, zone


# ---------------- detalles ----------------
def surface_pick(O, c, d, box=0.008):
    """Vértice de O junto a c (en x e y) más hacia la dirección d."""
    half = (O[:, 2] - np.interp(O[:, 1], *zip(*cg.AXIS_Z))) * np.sign(d[2]) > 0 if d[2] else True   # delante o detrás
    m = (np.abs(O[:, 0] - c[0]) < box) & (np.abs(O[:, 1] - c[1]) < box) & half
    if not m.any():
        m = (np.linalg.norm(O[:, :2] - c[:2], axis=1) < 3 * box) & half
    return O[np.where(m)[0][(O[m] @ d).argmax()]]


def path_on(surf, ctrl, lift, per=14, it=8):
    pts = eva.catmull(np.asarray(ctrl, float), per)
    for _ in range(it):
        pts = surf.clear(pts, lift)
        pts[1:-1] = 0.5 * pts[1:-1] + 0.25 * (pts[:-2] + pts[2:])
    pts = surf.clear(pts, lift)
    _, n = eva.on_surface(surf, pts, 0)
    for _ in range(it):
        n[1:-1] = 0.5 * n[1:-1] + 0.25 * (n[:-2] + n[2:])
    return pts, cg.unit(n)


def zipper(surf, cv):
    """Del bajo de la entrepierna al borde del cuello, por el centro de delante (sobre el cuello también)."""
    ys = np.linspace(0.80, 1.40, 16)
    ctrl = [surface_pick(surf.v, [0, y, 0], [0, 0, 1.0], 0.006) for y in ys]
    ctrl += [cv[np.argmin(np.where(np.abs(cv[:, 0]) < 0.006, -cv[:, 2] + 3 * np.abs(cv[:, 1] - y), 9))]
             for y in (1.425, 1.450)]
    ctrl = np.array(ctrl)
    ctrl[:, 0] = 0.0                               # recta por el centro
    pts, n = path_on(surf, ctrl, 0.0010)
    tape = tr.sweep(pts, n, tr.rect(-0.0006, 0.0008, ZIP_HW))
    top, tn = pts[-1], n[-1]
    up = cg.unit(pts[-1] - pts[-3])
    pull = tr.sweep(np.array([top + tn * 0.002 - up * 0.012, top + tn * 0.002]), np.tile(tn, (2, 1)),
                    tr.rect(-0.001, 0.0015, 0.0045))
    return [(tape, "correa", "tela"), (pull, "correa", "tela")]


def strap(surf, sx):
    """Correa por encima del hombro, de delante (bajo el pecho alto) a detrás, con parche rojo a cada lado."""
    O = surf.v
    ctrl = [surface_pick(O, [sx * 0.088, 1.235], [0, 0, 1.0]), surface_pick(O, [sx * 0.097, 1.330], [0, 0.4, 1.0]),
            surface_pick(O, [sx * 0.112, 1.392], [0, 1.0, 0.25]), surface_pick(O, [sx * 0.112, 1.392], [0, 1.0, -0.25]),
            surface_pick(O, [sx * 0.097, 1.320], [0, 0.4, -1.0]), surface_pick(O, [sx * 0.090, 1.215], [0, 0, -1.0])]
    pts, n = path_on(surf, ctrl, 0.0015, per=16)
    v, f = tr.sweep(pts, n, tr.rect(0, STRAP_T, STRAP_HW))
    parts = [((v, f), "correa", "tela")]
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))]
    for at in (0.26 * s[-1], 0.74 * s[-1]):        # parches rojos, cerca de lo alto delante y detrás
        k = np.searchsorted(s, [at - 0.016, at + 0.016])
        seg, sn = pts[k[0]:k[1]], n[k[0]:k[1]]
        parts.append((tr.sweep(seg + sn * (STRAP_T + 0.0001), sn, tr.rect(0, 0.0014, STRAP_HW * 0.72)), "rojo", "tela"))
    return parts


def extrude(c, frame, outline, z0, z1, bevel=0.003, steps=5):
    """Pieza sólida: contorno 2D (en estrella respecto al centro) extruido de z0 a z1 en un solo marco, con el canto de
    delante redondeado (radio bevel). Lisa: todas las normales salen del mismo marco."""
    n, up, right = frame
    M = len(outline)
    r = np.linalg.norm(outline, axis=1).max()
    prof = [(1.0, z0)] + [(1 - (bevel / r) * (1 - math.cos(a)), z1 - bevel + bevel * math.sin(a))
                          for a in np.linspace(0, math.pi / 2, steps)]
    rings = [c + np.outer(outline[:, 0] * k, right) + np.outer(outline[:, 1] * k, up) + n * z for k, z in prof]
    v = np.vstack(rings + [c + n * z0, c + n * z1])
    i = np.arange(M)
    f = [tr.ring_faces(len(prof), M, False)]
    back, front = len(v) - 2, len(v) - 1
    last = (len(prof) - 1) * M
    f += [np.stack([np.full(M, back), (i + 1) % M, i], -1), np.stack([np.full(M, front), last + i, last + (i + 1) % M], -1)]
    f = np.concatenate(f)
    fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    cen = v[f].mean(1) - c
    want = cen - np.outer(cen @ n, n)                                   # lados: hacia fuera del eje…
    k = len(f) - 2 * M
    want[k:k + M], want[k + M:] = -n, n                                 # …tapa de atrás y de delante
    flip = (fn * want).sum(1) < 0
    f[flip] = f[flip][:, ::-1]
    return v, f


def pouch(surf, sx):
    """Bolsa en la cadera: cuerpo de contorno curvo, solapa con botón y parche rojo (piezas sólidas, lisas)."""
    c = surface_pick(surf.v, [sx * 0.150, 0.905], [sx * 1.0, 0, 0.55])
    frame = surf.frame(c)
    n, up, right = frame
    body = cg.polygon(np.array([[-0.038, 0.030], [0.038, 0.030], [0.040, -0.010], [0.020, -0.036], [-0.020, -0.036],
                                [-0.040, -0.010]]), 96)
    for _ in range(6):                             # esquinas redondas
        body = 0.5 * body + 0.25 * (np.roll(body, 1, 0) + np.roll(body, -1, 0))
    parts = [(extrude(c, frame, body, -0.008, 0.018, 0.004), "correa", "piel")]
    fc = c + up * 0.014
    flap = cg.polygon(np.array([[-0.041, 0.018], [0.041, 0.018], [0.041, -0.008], [0.0, -0.019], [-0.041, -0.008]]), 96)
    for _ in range(6):
        flap = 0.5 * flap + 0.25 * (np.roll(flap, 1, 0) + np.roll(flap, -1, 0))
    parts.append((extrude(fc, frame, flap, 0.016, 0.021, 0.002), "correa", "piel"))
    a = np.linspace(0, 2 * math.pi, 32, endpoint=False)
    parts.append((extrude(fc - up * 0.007, frame, np.c_[np.cos(a), np.sin(a)] * 0.0045, 0.020, 0.0235, 0.0012),
                  "correa", "piel"))
    parts.append((extrude(fc + up * 0.009, frame, cg.rounded_rect(0.026, 0.0045, 0.003, 64), 0.020, 0.0225, 0.001),
                  "rojo", "piel"))
    return parts


def cuff(O, sel, center, axis):
    return eva.band(O, sel, center, axis, CUFF_H, eva.bevel_prof(CUFF_H, CUFF_OUT), 96)


def details(O, F, si, sw, cv, sleeve_t, leg_t):
    surf = cg.Surf(O, F)
    P = zipper(surf, cv)
    for sx, side in ((1.0, "Left"), (-1.0, "Right")):
        P += strap(surf, sx)
        P += pouch(surf, sx)
        a = sud.ARM[side]
        d = cg.unit(a["lower"] - a["upper"])
        c = a["upper"] + (a["lower"] - a["upper"]) * sleeve_t - d * (CUFF_H - 0.004)
        arm = (sud.arm_w[si] * sw).sum(1) > 0.5
        sel = arm & (np.sign(O[:, 0]) == sx) & (np.abs((O - c) @ d) < CUFF_H + 0.01)
        P.append((cuff(O, sel, c, d), "gris", "tela"))
        h, k, f = cg.LEG[side]
        dl = cg.unit(k - h)
        cl = h + (k - h) * leg_t - dl * (CUFF_H - 0.004)
        t = cg.leg_frame(O)[0]
        sel = (np.sign(O[:, 0]) == sx) & (np.abs(t - leg_t) < 0.08) & ~arm
        P.append((cuff(O, sel, cl, dl), "gris", "tela"))
        tab = cg.at(O, t, cg.leg_frame(O)[4], sx, leg_t - 0.10, 5)
        P.append((extrude(tab, surf.frame(tab), cg.rounded_rect(0.0055, 0.014, 0.004, 48), -0.002, 0.0022, 0.0012),
                  "rojo", "tela"))
    return P


# ---------------- pieza ----------------
def build(pid=PID, name=NAME, sleeve_t=SLEEVE_T, leg_t=LEG_T, y_low=0.62):
    (O, F, loops, si, sw), (v, f, i, w, Z0) = body(sleeve_t, leg_t, y_low)
    cv, cf, cz = collar()
    neck = (sud.arm_w < 0.3) & ~sud.hand_like & (P0[:, 1] > 1.33) & (sud.main_bone != "Head")
    parts = [(v, f, Z0, i, w)]
    ci, cw = sud.nearest_skin(cv, 8, neck)
    parts.append((cv, cf, np.array([ZONES[z] for z in cz], float), ci, cw))
    tree = cKDTree(O)
    torso = (sud.arm_w < 0.3) & ~sud.hand_like & (sud.main_bone != "Head") & (bk.leg_weight() < 0.5)
    for (pv, pf), zone, follow in details(O, F, si, sw, cv, sleeve_t, leg_t):
        pv = np.asarray(pv, float)
        if follow == "tela":                       # siguen a la tela de debajo
            k = tree.query(pv)[1]
            pi, pw = si[k], sw[k]
        else:                                      # las bolsas, a la piel de la cadera
            pi, pw = sud.nearest_skin(pv, 8, torso)
        parts.append((pv, pf, np.tile(ZONES[zone], (len(pv), 1)), pi, pw))
    V, Fs, Z, I, W, base = [], [], [], [], [], 0
    for pv, pf, z, pi, pw in parts:
        V.append(pv); Fs.append(np.asarray(pf) + base); base += len(pv)
        Z.append(z); I.append(ct.pad8(pi)); W.append(ct.pad8(pw))
    V, I, W = np.concatenate(V), np.concatenate(I), np.concatenate(W)
    q, n = (P0[I] * W[..., None]).sum(1), bk.normal_at(bk.SKIN_N, I, W)
    H = ((V - q) * n).sum(1)
    OUT.mkdir(parents=True, exist_ok=True)
    bk.OUT = OUT
    sha, targets, mapa = bk.write(V, np.concatenate(Fs), np.concatenate(Z), I, W, H, pid, np.full(len(V), MIN_MOVE),
                                  own=FORMAS_PROPIAS)
    ct.measure(O, F, loops, si, sw, targets)
    return tr.card(pid, name, sha, [0.17, 0.17, 0.18], "ropa", "ropa_torso", ["ropa_piernas"], mapa)


def save(card, zones=ZONES):
    """zones: el ZONES del generador de la pieza (MZ.3: pone su «zonas»)."""
    sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "herramientas"))
    import zonas_pack                                                        # MZ.3
    zonas_pack.ficha(card, OUT, zones)
    p = OUT / "pack.json"
    old = json.loads(p.read_text(encoding="utf-8"))["piezas"] if p.exists() else []
    piezas = [c for c in old if c["id"] != card["id"]] + [card]
    piezas.sort(key=lambda c: c["id"])
    pack = {"formato": "gamemolde-pack", "version": 1, "id": "claude_mono", "nombre": "Monos utilitarios (pruebas)",
            "autor": "GameMolde", "licencia": "CC0-1.0", "origen": "", "piezas": piezas}
    (OUT / "pack.json").write_text(json.dumps(pack, ensure_ascii=False, indent=1), encoding="utf-8")
    (OUT / (card["id"] + ".glb.import")).write_text('[remap]\n\nimporter="keep"\n', encoding="utf-8")


if __name__ == "__main__":
    save(build())
