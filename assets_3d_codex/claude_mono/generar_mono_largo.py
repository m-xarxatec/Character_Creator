"""Mono largo utilitario (plano: planos/mono_largo_utilitario.webp).

Uso:  ~/.venvs/gamemolde_assets/bin/python generar_mono_largo.py
Escribe godot/packs/claude_mono/mono_largo.glb (+ .mapa; ranura «ropa_torso», cubre «ropa_piernas») en el pack
claude_mono (junto al mono corto). Una sola pieza:
- Mono verde ceñido hasta el tobillo (generador de maillots), con paneles de otro verde cortados por su línea (nítidos).
- Torera blanca corta (cubre hombros y lo alto del pecho), con cuello alto y pestaña.
- Mangas como el plano: la misma tela que la torera desde el hombro (con bolsillo en el brazo); bajo el codo, banda
  naranja y puño ancho que **pasa de los dedos** (pedido por el responsable), con el borde de dentro naranja y parche. Fijas por ahora: físicas pendientes (plan, X).
- Piezas en L en las caderas.
Zonas (COLOR_0): tela (0,0,0) verde oscuro; g verde claro; b blanco; r naranja.
"""
import math
import sys
from pathlib import Path

import numpy as np
from scipy.spatial import cKDTree

HERE = Path(__file__).parent
sys.path.insert(0, str(HERE))
import generar_mono_corto as mc

ct, cg, jr, ta, zonas, eva = mc.ct, mc.cg, mc.jr, mc.ta, mc.zonas, mc.eva
sud, tr, bk, P0 = mc.sud, mc.tr, mc.bk, mc.P0
PID, NAME = "mono_largo", "Mono largo utilitario"
ZONES = {"tela": (0, 0, 0, 1), "claro": (0, 1, 0, 1), "blanco": (0, 0, 1, 1), "naranja": (1, 0, 0, 1)}
NECK_Y = 1.415
BODY_SLEEVE_T = 0.20             # el mono llega pasada la axila (el resto queda dentro de la manga ancha)
LEG_T = 1.93                     # hasta el tobillo
# paneles claros: centro del tronco (|x| < W) y paneles de las piernas (t, grados)
WF = [(0.80, 0.000), (0.86, 0.060), (0.95, 0.065), (1.05, 0.045), (1.18, 0.060), (1.30, 0.000)]
WB = [(0.84, 0.000), (0.90, 0.075), (1.05, 0.050), (1.20, 0.065), (1.28, 0.000)]
LEG_PANELS = [(0.18, 0.72, 92, 32), (1.12, 1.75, 92, 24), (0.25, 0.70, -95, 28)]   # t0, t1, centro, media anchura
# torera
BOLERO_BOT = [(0, 1.300), (60, 1.270), (100, 1.245), (140, 1.265), (180, 1.285)]   # bajo (grados, y)
# como el plano: la manga es la misma tela que la torera desde el hombro; bajo el codo, banda naranja y puño ancho
CUFF_START = 1.13                # el puño empieza aquí (a lo largo del brazo: 0 hombro, 1 codo, 2 muñeca)
BOLERO_ARM_END = 1.24            # la manga de la torera entra un poco en el puño (no se ve)
ARM_R = [(0.0, 0.0), (0.10, 0.058), (0.30, 0.070), (1.0, 0.074), (1.3, 0.074)]   # radio de la manga de la torera
BOLERO_GAP, BOLERO_THICK = 0.0075, 0.003
# manga ancha: radio a lo largo (fracción del camino)
SLEEVE_R = [(0.0, 0.081), (0.12, 0.083), (0.50, 0.091), (1.0, 0.094)]   # puño ancho (fracción de su largo)
BAND_AT = 0.03                   # banda naranja: tapa la unión
BEYOND = 0.045                   # pasa de la punta de los dedos
SLEEVE_N, SLEEVE_M = 56, 28      # anillos a lo largo y puntos por anillo
TORSO_CLEAR = 0.010
MIN_MOVE = 0.0005
FORMAS_PROPIAS = ()


def smooth(x):
    return cg.smooth(x)


# ---------------- mono ----------------
def panel_field(O):
    """> 0 en lo verde claro."""
    x, y = np.abs(O[:, 0]), O[:, 1]
    phi = ta.phi_of(O)
    front = smooth((90 - phi) / 30 + 0.5)
    w = np.interp(y, *zip(*WF)) * front + np.interp(y, *zip(*WB)) * (1 - front)
    torso = w - x
    t, _, _, _, th = cg.leg_frame(O)
    legs = []
    for t0, t1, c, hw in LEG_PANELS:
        da = np.abs(np.degrees(np.angle(np.exp(1j * (th - math.radians(c))))))
        legs.append(np.minimum.reduce([(t - t0) * 0.39, (t1 - t) * 0.39, (hw - da) * 0.0013]))
    on_leg = O[:, 1] < 0.80
    return np.maximum(torso, np.where(on_leg, np.max(legs, 0), -1.0))


def suit():
    under = lambda V: V[:, 1] - (np.interp(ta.phi_of(V[:, :3]), *zip(*BOLERO_BOT)) + 0.03)   # bajo la torera no se ve
    cuts = [under, ct.sleeve("Left", BODY_SLEEVE_T), ct.sleeve("Right", BODY_SLEEVE_T), mc.leg_cut(LEG_T)]
    O, F, loops, si, sw = ct.sheet(cuts, y_range=(0.05, 1.50))
    F2, new, light = zonas.split(F, panel_field(O))
    O2 = zonas.lerp(O, new)
    si2, sw2 = zonas.lerp_skin(si, sw, new)
    Z = np.where(light[:, None], np.array(ZONES["claro"], float), np.array(ZONES["tela"], float))
    return (O, F, loops, si, sw), (O2, F2, si2, sw2, Z)


# ---------------- torera ----------------
def bolero_cut(V):
    phi = ta.phi_of(V[:, :3])
    hem = np.where(np.maximum(V[:, 4], V[:, 5]) < 0.5, np.interp(phi, *zip(*BOLERO_BOT)) - V[:, 1], -1.0)   # solo el tronco
    f = np.maximum(V[:, 1] - NECK_Y + 0.004, hem)
    for c, side in ((4, "Left"), (5, "Right")):
        f = np.maximum(f, ct.sleeve(side, BOLERO_ARM_END)(V))
    return f


def bolero(suit_surf):
    V, F, loops = ct.cut_skin([bolero_cut], (0.95, 1.50))
    q, si, sw, n = bk.on_skin(V)
    T = q + n * BOLERO_GAP
    arm_w = (sud.arm_w[si] * sw).sum(1)
    keep = []                                      # (vértices, eje, radio, peso): el radio se vuelve a poner al final
    for side, sx in (("Left", 1.0), ("Right", -1.0)):    # manga de la torera: ancha como el plano hasta el puño
        m = (np.sign(q[:, 0]) == sx) & (arm_w > 0.05)
        t, c = arm_frame(q[m], side)
        r_skin = np.linalg.norm(q[m] - c, axis=1)
        u = cg.unit(q[m] - c)
        r = np.maximum(r_skin + BOLERO_GAP, np.interp(t, *zip(*ARM_R)))
        p = c + u * r[:, None]
        for _ in range(10):                        # sin meterse en el tronco (axila)
            bad = ta.TORSO_KD.query(p)[0] < 0.010
            r = np.where(bad, np.maximum(r * 0.95, r_skin + BOLERO_GAP), r)
            p = c + u * r[:, None]
        b = smooth((arm_w[m] - 0.05) / 0.5)[:, None]
        T[m] = T[m] * (1 - b) + p * b
        keep.append((np.where(m)[0], c, r, b[:, 0]))
    D = T - q
    adj, deg = sud.laplacian(F, len(V))
    for _ in range(40):                            # tela tensa y sin saltos entre hombro y manga
        D = 0.5 * D + 0.5 * (adj @ D) / deg[:, None]
    O = q + D
    for idx, c, r, b in keep:                      # alisar el vector encoge la manga (se anula de lado a lado)
        now = np.linalg.norm(O[idx] - c, axis=1)
        O[idx] = c + cg.unit(O[idx] - c) * np.maximum(now, r * b + now * (1 - b))[:, None]
    O = cg.lift_to(O, np.full(len(V), BOLERO_GAP))
    for lp in loops:                               # bordes lisos
        for _ in range(15):
            O[lp] = 0.5 * O[lp] + 0.25 * (np.roll(O[lp], 1, 0) + np.roll(O[lp], -1, 0))
    O = cg.lift_to(O, np.full(len(O), BOLERO_GAP))
    near = suit_surf.kd.query(O)[0] < 0.015        # solo donde hay mono debajo (por encima de él está recortado)
    O[near] = suit_surf.clear(O[near], BOLERO_GAP - 0.0025 + BOLERO_THICK)   # por fuera del mono (puentea huecos)
    v, f, src = tr.thick_sheet(O, F, BOLERO_THICK)
    return v, f, si[src], sw[src], O, F


# ---------------- mangas ----------------
def arm_frame(p, side):
    """t a lo largo del brazo (0 hombro, 1 codo, 2 muñeca) y el punto del eje."""
    a = sud.ARM[side]
    d1, d2 = a["lower"] - a["upper"], a["hand"] - a["lower"]
    t1 = (p - a["upper"]) @ d1 / (d1 @ d1)
    t2 = np.clip((p - a["lower"]) @ d2 / (d2 @ d2), 0, None)
    low = t1 > 1
    return np.where(low, 1 + t2, t1), np.where(low[:, None], a["lower"] + np.outer(t2, d2), a["upper"] + np.outer(t1, d1))


def sleeve_path(side):
    a = sud.ARM[side]
    hand = sud.hand_like & (np.sign(P0[:, 0]) == np.sign(a["hand"][0]))
    d = cg.unit(a["knuckle"] - a["hand"])
    tip = a["hand"] + d * (((P0[hand] - a["hand"]) @ d).max() + BEYOND)
    fore = a["hand"] - a["lower"]
    ctrl = np.array([a["lower"] + fore * (CUFF_START - 1), a["lower"] + fore * 0.6, a["hand"], a["knuckle"], tip])
    p = eva.catmull(ctrl, 30)
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]
    u = np.linspace(0, s[-1], SLEEVE_N)
    return np.stack([np.interp(u, s, p[:, k]) for k in range(3)], 1), u / s[-1]


def sleeve_frames(pts):
    t = cg.unit(np.gradient(pts, axis=0))
    up = np.array([0, 0, 1.0])                     # marco que no gira (transporte paralelo)
    u = [cg.unit(up - t[0] * (up @ t[0]))]
    for k in range(1, len(t)):
        x = u[-1] - t[k] * (u[-1] @ t[k])
        u.append(cg.unit(x))
    u = np.array(u)
    return t, u, np.cross(t, u)


def sleeve(side):
    pts, s = sleeve_path(side)
    t, u, b = sleeve_frames(pts)
    r = np.interp(s, *zip(*SLEEVE_R))
    a = np.linspace(0, 2 * math.pi, SLEEVE_M, endpoint=False)
    dirs = np.cos(a)[None, :, None] * u[:, None] + np.sin(a)[None, :, None] * b[:, None]
    R = np.repeat(r[:, None], SLEEVE_M, 1)
    torso = ta.TORSO_KD
    for _ in range(12):                            # sin meterse en el tronco (A: la axila)
        p = pts[:, None] + dirs * R[..., None]
        d = torso.query(p.reshape(-1, 3))[0].reshape(R.shape)
        R = np.where(d < TORSO_CLEAR, R * 0.93, R)
    for _ in range(6):                             # lisa
        R = 0.5 * R + 0.25 * (np.roll(R, 1, 1) + np.roll(R, -1, 1))
        R[1:-1] = 0.5 * R[1:-1] + 0.25 * (R[:-2] + R[2:])
    outer = pts[:, None] + dirs * R[..., None]
    inner = pts[:, None] + dirs * (R - 0.003)[..., None]
    n, m = SLEEVE_N, SLEEVE_M
    vo, vi = outer.reshape(-1, 3), inner.reshape(-1, 3)
    fo = tr.ring_faces(n, m, False)
    i = np.arange(m)
    lo, li = (n - 1) * m + i, (n - 1) * m + (i + 1) % m
    f = np.concatenate([fo, fo[:, ::-1] + len(vo), np.stack([lo, li, li + len(vo)], -1),
                        np.stack([lo, li + len(vo), lo + len(vo)], -1),
                        np.stack([(i + 1) % m, i, i + len(vo)], -1),               # canto de arriba (cerrada)
                        np.stack([(i + 1) % m, i + len(vo), (i + 1) % m + len(vo)], -1)])
    v = np.vstack([vo, vi])
    fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    axis_pt = np.repeat(pts, m, 0)
    cen = v[f].mean(1)
    k = cKDTree(pts).query(cen)[1]
    want = cen - pts[k]                            # fuera: hacia fuera del eje; dentro: hacia el eje
    want[len(fo):2 * len(fo)] *= -1
    e = 2 * len(fo)
    want[e:e + 2 * m] = t[-1]                      # canto del puño: hacia delante
    want[e + 2 * m:] = -t[0]                       # canto de arriba: hacia atrás
    flip = (fn * want).sum(1) < 0
    f[flip] = f[flip][:, ::-1]
    zone = np.array(["blanco"] * len(v), object)
    rows = np.repeat(s, m)
    zone[len(vo):2 * len(vo)][rows > 0.975] = "naranja"      # borde de dentro del puño
    return v, f, zone, pts, s, R, u, b


def ring(pts, s, R, u, b, at, width, out, m=64):
    """Banda alrededor de la manga en la fracción at."""
    k = int(np.searchsorted(s, at))
    c, tt = pts[k], cg.unit(pts[min(k + 1, len(pts) - 1)] - pts[max(k - 1, 0)])
    a = np.linspace(0, 2 * math.pi, m, endpoint=False)
    rr = np.interp(a, np.linspace(0, 2 * math.pi, R.shape[1] + 1), np.r_[R[k], R[k, :1]])
    p = c + (np.cos(a)[:, None] * u[k] + np.sin(a)[:, None] * b[k]) * (rr + out * 0.5)[:, None]
    p = np.vstack([p, p[:2]])
    up = cg.unit(p - c)
    return tr.sweep(p, up, tr.rect(-out, out * 0.5, width))


def sleeve_details(v, f, pts, s, R, u, b, sx):
    surf = cg.Surf(v[:len(pts) * SLEEVE_M], tr.ring_faces(len(pts), SLEEVE_M, False))
    P = [(ring(pts, s, R, u, b, BAND_AT, 0.009, 0.004), "naranja")]
    out = cg.unit(np.array([sx, 0.6, 0.0]))
    k = 0
    j = ((np.cos(np.linspace(0, 2 * math.pi, SLEEVE_M, endpoint=False))[:, None] * u[k]
          + np.sin(np.linspace(0, 2 * math.pi, SLEEVE_M, endpoint=False))[:, None] * b[k]) @ out).argmax()
    k2 = int(np.searchsorted(s, 0.22))             # parche ovalado del puño, arriba por fuera (como el plano)
    c2 = pts[k2] + (math.cos(2 * math.pi * j / SLEEVE_M) * u[k2] + math.sin(2 * math.pi * j / SLEEVE_M) * b[k2]) \
        * R[k2, j]
    a = np.linspace(0, 2 * math.pi, 64, endpoint=False)
    P.append((mc.extrude(c2, surf.frame(c2), np.c_[0.010 * np.cos(a), 0.017 * np.sin(a)], -0.003, 0.007, 0.002),
              "blanco"))
    return P


def arm_pocket(BO, BF, side, sx):
    """Bolsillo en el brazo, por fuera, bajo el hombro: sobre la manga de la torera."""
    t, c = arm_frame(BO, side)
    m = (np.sign(BO[:, 0]) == sx) & (np.abs(t - 0.32) < 0.04)
    out = cg.unit(np.array([sx, 0.5, 0.0]))
    p = BO[np.where(m)[0][(cg.unit(BO[m] - c[m]) @ out).argmax()]]
    fr = cg.Surf(BO, BF).frame(p)
    return [(mc.extrude(p, fr, cg.rounded_rect(0.024, 0.034, 0.006, 64), -0.004, 0.010, 0.003), "blanco"),
            (mc.extrude(p + fr[1] * 0.014, fr, cg.rounded_rect(0.013, 0.005, 0.0045, 48), 0.004, 0.0125, 0.0015),
             "blanco")]


# ---------------- caderas y cuello ----------------
def hip_pieces(surf):
    P = []
    L = cg.polygon(np.array([[-0.040, 0.010], [0.014, 0.010], [0.014, -0.030], [0.002, -0.030], [0.002, -0.002],
                             [-0.040, -0.002]]) - [-0.004, 0.004], 96)
    for _ in range(4):
        L = 0.5 * L + 0.25 * (np.roll(L, 1, 0) + np.roll(L, -1, 0))
    for sx in (1.0, -1.0):
        c = mc.surface_pick(surf.v, [sx * 0.135, 0.955], [sx * 0.9, 0, 1.0])
        P.append((mc.extrude(c, surf.frame(c), L * [sx * 1.45, 1.45], -0.007, 0.013, 0.004), "blanco"))
    return P


def collar_parts():
    jr.TN_Y0, jr.TN_TOP_BACK, jr.TN_TOP_FRONT = 1.405, 1.495, 1.462
    jr.TN_OFF, jr.TN_RIB, jr.TN_FOLD = 0.016, 0.0, 0.0
    jr.TN_COLS, jr.TN_ROWS = 72, 14                # liso: no necesita más
    v, f = jr.turtleneck()
    surf = cg.Surf(v[:jr.TN_ROWS * jr.TN_COLS], tr.ring_faces(jr.TN_ROWS, jr.TN_COLS, False))
    c = mc.surface_pick(v, [0.022, 1.450], [0.3, 0, 1.0], 0.01)
    tab = mc.extrude(c, surf.frame(c), cg.rounded_rect(0.024, 0.008, 0.004, 64), -0.001, 0.0035, 0.0012)
    return [((v, f), "blanco"), (tab, "blanco")]


# ---------------- pieza ----------------
def main():
    (O, F, loops, si, sw), (v, f, i, w, Z0) = suit()
    neck = (sud.arm_w < 0.3) & ~sud.hand_like & (P0[:, 1] > 1.30) & (sud.main_bone != "Head")
    tree = cKDTree(O)

    def on_suit(pv):
        k = tree.query(pv)[1]
        return si[k], sw[k]

    parts = [(v, f, Z0, i, w)]
    bv, bf, bsi, bsw, BO, BF = bolero(cg.Surf(O, F))
    parts.append((bv, bf, np.tile(ZONES["blanco"], (len(bv), 1)), bsi, bsw))
    for (pv, pf), zone in collar_parts():
        parts.append((pv, pf, np.tile(ZONES[zone], (len(pv), 1)), *sud.nearest_skin(pv, 8, neck)))
    hips = (sud.arm_w < 0.3) & ~sud.hand_like & (bk.leg_weight() < 0.5) & (np.abs(P0[:, 1] - 0.95) < 0.1)
    for (pv, pf), zone in hip_pieces(cg.Surf(O, F)):
        parts.append((pv, pf, np.tile(ZONES[zone], (len(pv), 1)), *sud.nearest_skin(pv, 8, hips)))
    for sx, side in ((1.0, "Left"), (-1.0, "Right")):
        arm = (sud.bone_weight([side + b for b in ("UpperArm", "LowerArm", "Hand")]) > 0.5) & (
            sud.bone_weight([side + b for b in ("Thumb", "Index", "Middle", "Ring", "Little")]) < 0.2)
        arm |= (np.sign(P0[:, 0]) == sx) & (sud.arm_w > 0.3) & (P0[:, 1] > 1.25)
        sv, sf, sz, pts, s, R, u, b = sleeve(side)
        hand = sud.hand_like & (np.sign(P0[:, 0]) == sx)
        hp = P0[hand]
        kk = cKDTree(pts).query(hp)[1]
        out = np.linalg.norm(hp - pts[kk], axis=1) > R[kk].min(1) - 0.004
        print("MEDIDA manga %s: %d de %d puntos de la mano asoman; pasa la punta de los dedos %.1f cm" % (
            side, out.sum(), len(hp), 100 * BEYOND))
        parts.append((sv, sf, np.array([ZONES[z] for z in sz], float), *sud.nearest_skin(sv, 8, arm)))
        for (pv, pf), zone in sleeve_details(sv, sf, pts, s, R, u, b, sx) + arm_pocket(BO, BF, side, sx):
            pv = np.asarray(pv, float)
            parts.append((pv, pf, np.tile(ZONES[zone], (len(pv), 1)), *sud.nearest_skin(pv, 8, arm)))
    V, Fs, Z, I, W, base = [], [], [], [], [], 0
    for pv, pf, z, pi, pw in parts:
        V.append(pv); Fs.append(np.asarray(pf) + base); base += len(pv)
        Z.append(z); I.append(ct.pad8(pi)); W.append(ct.pad8(pw))
    V, I, W = np.concatenate(V), np.concatenate(I), np.concatenate(W)
    q, n = (P0[I] * W[..., None]).sum(1), bk.normal_at(bk.SKIN_N, I, W)
    H = ((V - q) * n).sum(1)
    mc.OUT.mkdir(parents=True, exist_ok=True)
    bk.OUT = mc.OUT
    sha, targets, mapa = bk.write(V, np.concatenate(Fs), np.concatenate(Z), I, W, H, PID, np.full(len(V), MIN_MOVE),
                                  own=FORMAS_PROPIAS)
    ct.measure(O, F, loops, si, sw, targets)
    return tr.card(PID, NAME, sha, [0.20, 0.30, 0.25], "ropa", "ropa_torso", ["ropa_piernas"], mapa)


if __name__ == "__main__":
    mc.save(main(), ZONES)
