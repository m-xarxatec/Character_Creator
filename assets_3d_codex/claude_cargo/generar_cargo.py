"""Pantalón cargo futurista (plano: planos/pantalon_cargo_futurista.png).

Uso:  ~/.venvs/gamemolde_assets/bin/python generar_cargo.py
Escribe godot/packs/claude_cargo/cargo_futurista.glb (+ .mapa, ranura «ropa_piernas») y el pack.json.
Una sola pieza. La piel recortada de la cintura al tobillo, copiada e hinchada desde el eje de cada pierna (muy holgado,
como el plano), con arrugas, y recogido en un puño en el tobillo. Encima: cinturilla ancha con trabillas, pestaña y
bragueta con botones, bolsillos cargo con solapa, bolsillos de ribete detrás, líneas doradas, rodilleras mecánicas
(rígidas, con su correa) y las correas que cuelgan de la cintura (fijas, sin físicas: decidido por el responsable).
Zonas (COLOR_0): tela (0,0,0) crema; r dorado (líneas, ribetes, hebillas); g rodilleras y botones; b correas y trabillas.
"""
import json
import math
import sys
from pathlib import Path

import numpy as np
from scipy.spatial import cKDTree

HERE = Path(__file__).parent
sys.path[:0] = [str(HERE.parent / "claude_bodysuits"), str(HERE.parent / "claude_eva")]
import cortes as ct
import generar_eva as eva

sud, tr, bk, P0 = ct.sud, ct.tr, ct.bk, ct.P0
OUT = HERE.resolve().parents[1] / "godot" / "packs" / "claude_cargo"
PID = "cargo_futurista"
WAIST_Y = 1.005                  # borde de arriba (talle alto, como el plano)
T_END = 1.865                    # bajo: a lo largo de la pierna (0 cadera, 1 rodilla, 2 tobillo)
AXIS_Z = [(0.90, 0.020), (0.97, 0.045), (1.22, 0.045)]
# holgura desde el eje de la pierna (t, m): globo en el muslo, recogida en la rodilla, globo abajo y puño
GLOBE = [(-0.40, 0.004), (-0.25, 0.012), (-0.05, 0.030), (0.15, 0.050), (0.45, 0.065), (0.78, 0.055), (0.93, 0.018),
         (1.07, 0.018), (1.22, 0.050), (1.50, 0.080), (1.68, 0.075), (1.78, 0.035), (1.82, 0.008), (2.1, 0.008)]
INNER = 0.45                     # por dentro de la pierna, esta parte de la holgura
TORSO_EASE = [(0.90, 0.030), (0.95, 0.009), (1.01, 0.0055)]   # tronco (por la normal): (y, m)
LEG_GAP = 0.006                  # las perneras no pasan de x = ±6 mm
FOLDS = [(0.0, 0.0), (0.15, 0.007), (0.80, 0.007), (0.92, 0.0), (1.10, 0.0), (1.25, 0.009), (1.50, 0.009),
         (1.62, 0.004), (1.77, 0.0)]   # pliegues grandes en diagonal: alto a lo largo de la pierna
BUNCH = [(1.50, 0.0), (1.60, 0.008), (1.76, 0.008), (1.80, 0.0)]   # recogido sobre el puño
SMOOTH_IT = 30
THICK = 0.002
BAND_C, BAND_HALF, BAND_OUT = 0.984, 0.023, 0.004       # cinturilla: centro, media altura y grosor
CUFF_T, CUFF_HALF = 1.84, 0.018                         # puño
KNEE_T = 1.0
LINE_R = 0.0013                  # líneas doradas
MIN_MOVE = 0.0005
ZONES = {"tela": (0, 0, 0, 1), "dorado": (1, 0, 0, 1), "bronce": (0, 1, 0, 1), "correa": (0, 0, 1, 1)}
FORMAS_PROPIAS = ()              # con mapa del cuerpo

SIDES = {"Left": 1.0, "Right": -1.0}
LEG = {s: [sud.joint_pos(s + b) for b in ("UpperLeg", "LowerLeg", "Foot")] for s in SIDES}


def smooth(x):
    x = np.clip(x, 0, 1)
    return x * x * (3 - 2 * x)


def unit(x):
    return x / np.maximum(np.linalg.norm(x, axis=-1, keepdims=True), 1e-12)


# ---------------- eje de la pierna ----------------
def leg_frame(p):
    """Para cada punto (de su lado): t (0 cadera, 1 rodilla, 2 tobillo), punto del eje, dirección del eje y ángulo
    alrededor (0 por fuera, +90° delante)."""
    t, c, a = np.zeros(len(p)), np.zeros_like(p), np.zeros_like(p)
    for s, sx in SIDES.items():
        m = np.sign(p[:, 0] + 1e-9) == sx
        h, k, f = LEG[s]
        d1, d2 = k - h, f - k
        t1 = (p[m] - h) @ d1 / (d1 @ d1)
        t2 = np.clip((p[m] - k) @ d2 / (d2 @ d2), 0, None)
        low = t1 > 1
        t[m] = np.where(low, 1 + t2, t1)
        c[m] = np.where(low[:, None], k + np.outer(t2, d2), h + np.outer(t1, d1))
        a[m] = np.where(low[:, None], unit(d2), unit(d1))
    u = p - c
    u = unit(u - a * (u * a).sum(1, keepdims=True))
    sx = np.where(p[:, 0] >= 0, 1.0, -1.0)
    return t, c, a, u, np.arctan2(u[:, 2], sx * u[:, 0])


def cut(V):
    t = leg_frame(V[:, :3])[0]
    f = np.maximum(V[:, 1] - WAIST_Y, np.where(V[:, 3] > 0.5, t - T_END, -1.0))
    return np.where(np.maximum(V[:, 4], V[:, 5]) > 0.5, 1.0, f)


# ---------------- tela ----------------
def lift_to(p, target):
    for _ in range(3):
        q, _, _, n = bk.on_skin(p)
        h = ((p - q) * n).sum(1)
        p = p + n * np.maximum(target - h, 0)[:, None]
    return p


def separate_legs(p, low):
    sx = np.sign(p[low, 0] + 1e-9)
    p[low, 0] = sx * np.maximum(sx * p[low, 0], LEG_GAP)
    return p


def shell():
    V, F, _ = ct.cut_skin([cut], (0.05, 1.06))
    V, F = bk.subdivide(V, F)                      # más resolución para las arrugas
    q, si, sw, n = bk.on_skin(V)
    loops = sud.boundary_loops(F)
    L = bk.leg_weight()
    leg = np.clip(((L[si] * sw).sum(1) - 0.1) / 0.5, 0, 1)
    t, c, a, u, th = leg_frame(q)
    out = 0.5 + 0.5 * np.cos(th)
    g = np.interp(t, *zip(*GLOBE)) * (INNER + (1 - INNER) * out)
    D = n * ((1 - leg) * np.interp(q[:, 1], *zip(*TORSO_EASE)))[:, None] + u * (leg * g)[:, None]
    fixed = np.zeros(len(V), bool)
    fixed[np.concatenate(loops)] = True
    adj, deg = sud.laplacian(F, len(V))
    for _ in range(SMOOTH_IT):                     # sin saltos entre tronco y piernas
        D[~fixed] = (0.5 * D + 0.5 * (adj @ D) / deg[:, None])[~fixed]
    folds = np.sin(2 * math.pi * t / 0.32 + 1.7 * th) * (0.65 + 0.35 * np.sin(3 * th + 5 * t))
    bunch = np.sin(2 * math.pi * t / 0.075 + 0.6 * np.sin(2 * th))
    wr = leg * (np.interp(t, *zip(*FOLDS)) * folds + np.interp(t, *zip(*BUNCH)) * bunch)
    O = q + D + u * wr[:, None]
    low = q[:, 1] < 0.80
    O = separate_legs(O, low)
    ease = np.maximum((D * n).sum(1), 0.003)
    O = separate_legs(lift_to(O, 0.6 * ease), low)
    return O, F, si, sw, loops, t, th


# ---------------- piezas ----------------
class Surf(eva.Surface):
    def clear(self, p, gap):
        for _ in range(3):
            i = self.kd.query(p)[1]
            h = ((p - self.v[i]) * self.n[i]).sum(1)
            p = p + self.n[i] * np.maximum(gap - h, 0)[:, None]
        return p


def at(O, t, th, side, tt, ang):
    """Punto de la tela de un lado en (t, ángulo en grados)."""
    m = (np.sign(O[:, 0]) == side) & (np.abs(t - tt) < 0.02)
    d = np.abs(np.angle(np.exp(1j * (th[m] - math.radians(ang)))))
    return O[np.where(m)[0][d.argmin()]]


def slab(surf, p, boundary, h, lift, K=5, edge=0.25):
    """Placa con la forma de boundary (2D, en estrella respecto a p) pegada a la tela, grosor h y canto redondeado."""
    M = len(boundary)
    rr = np.linspace(0, 1, K + 1)[1:]
    pts = np.vstack([[0, 0], np.concatenate([boundary * r for r in rr])])
    rad = np.r_[0, np.repeat(rr, M)]
    base, sn = surf.place(p, pts, lift)
    top = base + sn * (h * np.sqrt(np.clip((1 - rad) / edge, 0.15, 1)))[:, None]
    i = np.arange(M)
    f = [np.stack([np.zeros(M, int), 1 + i, 1 + (i + 1) % M], -1)]
    for k in range(K - 1):
        a0, b0 = 1 + k * M + i, 1 + k * M + (i + 1) % M
        f += [np.stack([a0, a0 + M, b0], -1), np.stack([b0, a0 + M, b0 + M], -1)]
    f = np.concatenate(f)
    o, o2, n = 1 + (K - 1) * M + i, 1 + (K - 1) * M + (i + 1) % M, len(top)
    side = [np.stack([o2, o, o + n], -1), np.stack([o2, o + n, o2 + n], -1)]
    return tr.orient_closed(np.vstack([top, base]), np.concatenate([f, f[:, ::-1] + len(top)] + side))


def ring_point(surf, c, ang, y):
    """Punto de la tela a la altura y, en el ángulo ang (grados desde delante, + hacia la izquierda del personaje)."""
    a = math.radians(ang)
    m = np.abs(surf.v[:, 1] - y) < 0.006
    d = surf.v[m][:, [0, 2]] - c[[0, 2]]
    return surf.v[np.where(m)[0][(unit(d) @ [math.sin(a), math.cos(a)]).argmax()]]


def polygon(pts, m=48):
    """Polígono cerrado repartido en m puntos por su contorno."""
    p = np.vstack([pts, pts[:1]])
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]
    u = np.linspace(0, s[-1], m, endpoint=False)
    return np.c_[np.interp(u, s, p[:, 0]), np.interp(u, s, p[:, 1])]


def rounded_rect(hw, hh, r, m=48):
    a = np.linspace(0, 2 * math.pi, m, endpoint=False)
    c, s = np.cos(a), np.sin(a)
    e = 2 / max(r / min(hw, hh), 0.05)             # superelipse: esquinas más o menos redondas
    return np.c_[hw * np.sign(c) * np.abs(c) ** (2 / e), hh * np.sign(s) * np.abs(s) ** (2 / e)]


def cord(pts, up, r, closed=False):
    if closed:
        pts, up = np.vstack([pts, pts[:2]]), np.vstack([up, up[:2]])
    return tr.sweep(pts, up, bk.circle(r, 8))


def surface_line(surf, O, t, th, side, ctrl, lift):
    """Línea por la tela por puntos de control (t, grados)."""
    p = np.array([at(O, t, th, side, a, b) for a, b in ctrl])
    p = eva.catmull(p, 16)
    q, n = eva.on_surface(surf, p, lift)
    return cord(q, n, LINE_R)


def waist(shell_v, torso):
    c = np.array([0, BAND_C, np.interp(BAND_C, *zip(*AXIS_Z))])
    belt = eva.band(shell_v, torso, c, [0, 1, 0], BAND_HALF, eva.bevel_prof(BAND_HALF, BAND_OUT), 96)
    rings = []
    for dy in (BAND_HALF - 0.003, -BAND_HALF + 0.003):
        prof = [(BAND_OUT + 0.0012 * math.cos(a), dy + 0.0012 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 8,
                                                                                               endpoint=False)]
        rings.append(eva.band(shell_v, torso, c, [0, 1, 0], BAND_HALF, prof, 96))
    return belt, rings, c


def details(O, F, t, th):
    surf = Surf(O, F)
    torso = (O[:, 1] > 0.94)
    belt, rings, wc = waist(O, torso)
    P = [(belt, "tela")] + [(r, "dorado") for r in rings]
    lift_b = BAND_OUT + 0.0005
    for ang in (35, 80, 145):                      # trabillas
        for sx in (1, -1):
            p = ring_point(surf, wc, sx * ang, BAND_C)
            P.append((slab(surf, p, rounded_rect(0.006, 0.026, 0.002, 24), 0.002, lift_b), "correa"))
    front = ring_point(surf, wc, 0, BAND_C)
    P.append((slab(surf, front, rounded_rect(0.022, 0.016, 0.004), 0.002, lift_b), "correa"))  # pestaña
    P.append((eva.pad(surf, front, 0.006, 0.006, 0.003, lift_b + 0.002), "bronce"))
    fly = surf.v[np.argmin(np.where((np.abs(surf.v[:, 0] - 0.012) < 0.01) & (surf.v[:, 2] > 0),
                                    np.abs(surf.v[:, 1] - 0.915), 9))]
    P.append((slab(surf, fly, rounded_rect(0.016, 0.045, 0.006), 0.002, 0.0008), "tela"))       # bragueta
    for dy in (0.022, -0.012):
        b = surf.place(fly, np.array([[0.0, dy]]), 0)[0][0]
        P.append((eva.pad(surf, b, 0.0055, 0.0055, 0.0025, 0.0028), "bronce"))
    for s in (1, -1):
        sx = s
        # bolsillo cargo con solapa y su ribete dorado
        pc = at(O, t, th, sx, 0.42, 18)
        P.append((slab(surf, pc, rounded_rect(0.058, 0.075, 0.008), 0.006, 0.0006), "tela"))
        flap = np.array([[-0.064, 0.018], [0.064, 0.018], [0.064, -0.012], [0.0, -0.040], [-0.064, -0.012]])
        fc = surf.place(pc, np.array([[0.0, 0.060]]), 0)[0][0]
        P.append((slab(surf, fc, polygon(flap, 60), 0.003, 0.0066), "tela"))
        q, n = surf.place(fc, polygon(flap * 0.97, 80), 0.0098)
        P.append((cord(q, n, 0.0012, closed=True), "dorado"))
        # bolsillo de ribete detrás
        bp = surf.v[np.argmin(np.where((np.abs(surf.v[:, 0] - 0.075 * sx) < 0.01) & (surf.v[:, 2] < 0),
                                       np.abs(surf.v[:, 1] - 0.925), 9))]
        P.append((slab(surf, bp, rounded_rect(0.052, 0.006, 0.003, 32), 0.0015, 0.0008), "dorado"))
        # líneas doradas
        for ctrl in ([(-0.15, 55), (0.05, 75), (0.35, 92), (0.86, 92)], [(1.13, 92), (1.50, 90), (1.83, 88)],
                     [(-0.08, -15), (0.30, -12), (0.86, -8)], [(1.13, -8), (1.83, -5)]):
            P.append((surface_line(surf, O, t, th, sx, ctrl, 0.0004), "dorado"))
        # rodillera: correa alrededor, placa y adornos
        h, k, f = LEG["Left" if sx > 0 else "Right"]
        sel = (np.sign(O[:, 0]) == sx) & (np.abs(t - KNEE_T) < 0.06)
        strap = eva.band(O, sel, k, f - h, 0.012, eva.bevel_prof(0.012, 0.0035), 72)
        P.append((strap, "bronce"))
        kp = at(O, t, th, sx, KNEE_T, 95)
        P.append((eva.pad(surf, kp, 0.042, 0.052, 0.014, 0.0025), "bronce"))
        P.append((eva.pad(surf, surf.place(kp, np.array([[0, 0.030]]), 0)[0][0], 0.016, 0.005, 0.004, 0.0145), "dorado"))
        for ang in (35, 155):
            P.append((eva.pad(surf, at(O, t, th, sx, KNEE_T, ang), 0.012, 0.012, 0.006, 0.004), "dorado"))
        # puño y su cremallera
        a = unit(f - k)
        cc = k + (f - k) * (CUFF_T - 1)
        sel = (np.sign(O[:, 0]) == sx) & (np.abs(t - CUFF_T) < 0.05)
        P.append((eva.band(O, sel, cc, a, CUFF_HALF, eva.bevel_prof(CUFF_HALF, 0.004), 72), "tela"))
        z0, z1 = at(O, t, th, sx, CUFF_T - 0.035, 0), at(O, t, th, sx, CUFF_T + 0.035, 0)
        zp = z0 + np.outer(np.linspace(0, 1, 8), z1 - z0)
        zq, zn = eva.on_surface(surf, zp, 0.0045)
        P.append((cord(zq, zn, 0.0011), "dorado"))
        # correa que cuelga: de la hebilla de delante al costado y vuelve a la de detrás
        P += hanging_strap(surf, O, t, th, sx, lift_b)
    return P


def hanging_strap(surf, O, t, th, sx, lift_b):
    ctrl = [(-0.33, 62), (-0.05, 52), (0.25, 30), (0.52, 2), (0.60, -25), (0.48, -60), (0.15, -95), (-0.12, -118),
            (-0.33, -128)]
    p = eva.catmull(np.array([at(O, t, th, sx, a, b) for a, b in ctrl]), 14)
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]
    hang = 0.006 + 0.016 * np.sin(math.pi * s / s[-1]) ** 2           # se separa de la tela en medio
    q, n = eva.on_surface(surf, p, 0)
    q = q + n * hang[:, None]
    q = surf.clear(q, 0.006)
    _, n = eva.on_surface(surf, q, 0)
    parts = [(tr.sweep(q, n, tr.rect(-0.0015, 0.0015, 0.011)), "correa")]
    for end in (q[0], q[-1]):
        c = surf.v[surf.kd.query(end)[1]]
        parts.append((slab(surf, c, rounded_rect(0.014, 0.020, 0.003, 32), 0.003, lift_b), "dorado"))
    return parts


# ---------------- pieza ----------------
def main():
    O, F, si, sw, loops, t, th = shell()
    v, f, src = tr.thick_sheet(O, F, THICK)
    parts = [(v, f, "tela", si[src], sw[src], MIN_MOVE)]
    tree = cKDTree(O)
    knee = {s: (np.sign(P0[:, 0]) == s) & (bk.leg_weight() > 0.5) & (np.abs(P0[:, 1] - LEG["Left"][1][1]) < 0.08)
            for s in (1, -1)}
    for (pv, pf), zone in details(O, F, t, th):
        pv = np.asarray(pv, float)
        rigid = zone == "bronce" and np.abs(pv[:, 1].mean() - LEG["Left"][1][1]) < 0.06
        if rigid:                                  # rodilleras: siguen a la piel de la rodilla
            pi, pw = sud.nearest_skin(pv, 8, knee[np.sign(pv[:, 0].mean())])
        else:                                      # el resto sigue a la tela que tiene debajo
            i = tree.query(pv)[1]
            pi, pw = si[i], sw[i]
        parts.append((pv, pf, zone, pi, pw, MIN_MOVE))

    V, Fs, Z, I, W, M, base = [], [], [], [], [], [], 0
    for pv, pf, zone, pi, pw, mm in parts:
        V.append(pv); Fs.append(np.asarray(pf) + base); base += len(pv)
        Z.append(np.tile(ZONES[zone], (len(pv), 1)))
        I.append(ct.pad8(pi)); W.append(ct.pad8(pw)); M.append(np.full(len(pv), mm))
    V, I, W = np.concatenate(V), np.concatenate(I), np.concatenate(W)
    q, n = (P0[I] * W[..., None]).sum(1), bk.normal_at(bk.SKIN_N, I, W)
    H = ((V - q) * n).sum(1)

    inner = v[len(O):2 * len(O)]
    qi, _, _, ni = bk.on_skin(inner)
    hi = ((inner - qi) * ni).sum(1)
    print("MEDIDA cargo: cara de dentro a la piel mín %.1f mm (%d bajo 1 mm); de y = %.3f a %.3f; holgura máx %.1f cm" % (
        1000 * hi.min(), (hi < 0.001).sum(), O[:, 1].min(), O[:, 1].max(), 100 * hi.max()))

    OUT.mkdir(parents=True, exist_ok=True)
    bk.OUT = OUT
    sha, _, mapa = bk.write(V, np.concatenate(Fs), np.concatenate(Z), I, W, H, PID, np.concatenate(M),
                            own=FORMAS_PROPIAS)
    card = tr.card(PID, "Pantalón cargo futurista", sha, [0.90, 0.86, 0.78], "ropa", "ropa_piernas", mapa=mapa)
    pack = {"formato": "gamemolde-pack", "version": 1, "id": "claude_cargo", "nombre": "Pantalones cargo (pruebas)",
            "autor": "GameMolde", "licencia": "CC0-1.0", "origen": "", "piezas": [card]}
    sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "herramientas"))
    import zonas_pack                                                        # MZ.3: «zonas» de cada pieza
    zonas_pack.poner(pack, OUT, ZONES)
    import fisica_pack                                                       # D30: las perneras se mueven
    fisica_pack.holgada(card, OUT, "perneras")
    (OUT / "pack.json").write_text(json.dumps(pack, ensure_ascii=False, indent=1), encoding="utf-8")
    (OUT / (PID + ".glb.import")).write_text('[remap]\n\nimporter="keep"\n', encoding="utf-8")


if __name__ == "__main__":
    main()
