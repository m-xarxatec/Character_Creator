"""Shorts negros deportivos (plano: planos/Ficha técnica de shorts negros deportivos.png).

Uso:  ~/.venvs/gamemolde_assets/bin/python generar_shorts_deportivos.py
Escribe godot/packs/claude_shorts/shorts_deportivos.glb (+ .mapa, ranura «ropa_piernas») y el pack.json.
Una sola pieza: la piel recortada (talle medio a la entrepierna) y separada; holgada hacia el bajo, con grosor.
Abertura redonda en cada costado (sin forro), cinturilla elástica fruncida con el borde enrollado, ribete
de cordón en el bajo y lazo delante con los cabos colgando y puntas.
Zonas (COLOR_0): tela (0,0,0), ribete y cordón r, puntas b.
"""
import json
import sys
from pathlib import Path

import numpy as np
from scipy.spatial import cKDTree

HERE = Path(__file__).parent
sys.path.insert(0, str(HERE.parent / "claude_bodysuits"))
import cortes as ct

sud, tr, bk, P0 = ct.sud, ct.tr, ct.bk, ct.P0
OUT = HERE.resolve().parents[1] / "godot" / "packs" / "claude_shorts"
PID = "shorts_deportivos"
WAIST = [(0, 0.965), (90, 0.975), (180, 0.985)]   # (grados desde delante, y): talle medio
AXIS_Z = [(0.90, 0.020), (0.97, 0.045), (1.22, 0.045)]
HEM_Y = 0.750                    # bajo delante, detrás y dentro (la entrepierna está en ~0,78)
HEM_SWEEP = 0.012                # el bajo sube algo hacia el costado…
NOTCH, NOTCH_HW = 0.085, 0.95    # …y la abertura: alto y media anchura (rad alrededor del muslo)
GAP = 0.0035                     # cinturilla sobre la piel
LOOSE_IN, LOOSE_OUT = 0.004, 0.011   # holgura en el bajo: por dentro y por fuera del muslo
Y_FLARE = 0.90                   # por encima, ceñidos
BAND, BAND_H = 0.035, 0.0015     # cinturilla: alto y relieve
RUCHE_N, RUCHE_H = 70, 0.0008    # fruncido de la cinturilla: ondas por vuelta y alto
THICK = 0.0015
ROLL_R = 0.0028                  # borde enrollado de la cinturilla
PIPE_R = 0.0020                  # ribete del bajo
CORD_R = 0.0021
TAIL = 0.075                     # cabos del lazo
AGLET_L, AGLET_R = 0.013, 0.0030
SMOOTH_IT = 25
HEM_IT = 40                      # alisado del borde del bajo
MIN_MOVE = 0.0005
ZONES = {"tela": (0, 0, 0, 1), "ribete": (1, 0, 0, 1), "puntas": (0, 0, 1, 1)}
FORMAS_PROPIAS = ()              # con mapa del cuerpo; ninguna forma se queda en el .glb

HIP = sud.joint_pos("LeftUpperLeg")
KNEE = sud.joint_pos("LeftLowerLeg")


def smooth(x):
    x = np.clip(x, 0, 1)
    return x * x * (3 - 2 * x)


def waist_phi(p):
    return np.degrees(np.arctan2(np.abs(p[:, 0]), p[:, 2] - np.interp(p[:, 1], *zip(*AXIS_Z))))


def leg_theta(p):
    """Ángulo alrededor del eje del muslo de su lado: 0 por fuera, ±π por dentro."""
    s = np.where(p[:, 0] >= 0, 1.0, -1.0)
    t = np.clip((HIP[1] - p[:, 1]) / (HIP[1] - KNEE[1]), 0, 1)
    ax = HIP[0] + (KNEE[0] - HIP[0]) * t
    az = HIP[2] + (KNEE[2] - HIP[2]) * t
    return np.arctan2(p[:, 2] - az, s * p[:, 0] - ax)


def hem_y(p):
    th = leg_theta(p)
    d = np.clip(np.abs(th) / NOTCH_HW, 0, 1)
    return HEM_Y + HEM_SWEEP * np.maximum(np.cos(th), 0) + NOTCH * (1 - d * d) ** 2


def arms(V):
    return np.maximum(V[:, 4], V[:, 5]) > 0.5


def shell_cut(V):
    f = np.maximum(V[:, 1] - np.interp(waist_phi(V), *zip(*WAIST)), hem_y(V) - V[:, 1])
    return np.where(arms(V), 1.0, f)


# ---------------- tela ----------------
def offset(q):
    th, y = leg_theta(q), q[:, 1]
    top = np.interp(waist_phi(q), *zip(*WAIST))
    loose = (LOOSE_IN + (LOOSE_OUT - LOOSE_IN) * (0.5 + 0.5 * np.cos(th))) * smooth((Y_FLARE - y) / (Y_FLARE - HEM_Y))
    band = smooth((y - (top - BAND)) / 0.004)
    ruche = RUCHE_H * (0.5 + 0.5 * np.sin(np.radians(waist_phi(q)) * RUCHE_N / 2))
    return GAP + loose + band * (BAND_H + ruche)


def lift_to(p, target):
    """Saca cada punto hasta target (por vértice) sobre la piel."""
    for _ in range(3):
        q, _, _, n = bk.on_skin(p)
        h = ((p - q) * n).sum(1)
        p = p + n * np.maximum(target - h, 0)[:, None]
    return p


def shell():
    V, F, loops = ct.cut_skin([shell_cut], (0.68, 1.05))
    q, si, sw, n = bk.on_skin(V)
    off = offset(q)
    O = q + n * off[:, None]
    waist = max(loops, key=lambda lp: V[lp, 1].mean())
    a, deg = sud.laplacian(F, len(O))
    free = np.ones(len(O), bool)
    free[waist] = False
    for _ in range(SMOOTH_IT):                     # tela: tapa los surcos de la piel (entrepierna, glúteos)
        O[free] = (0.5 * O + 0.5 * (a @ O) / deg[:, None])[free]
        O = lift_to(O, 0.8 * off)
    hems = [lp for lp in loops if lp is not waist]
    for lp in hems:                                # bajo sin ondas (lo sigue el ribete)
        for _ in range(HEM_IT):
            O[lp] = 0.5 * O[lp] + 0.25 * (np.roll(O[lp], 1, 0) + np.roll(O[lp], -1, 0))
    edge = np.concatenate(loops)
    inner = np.ones(len(O), bool)
    inner[edge] = False
    for _ in range(10):                            # los vecinos siguen al bajo alisado (sin caras dobladas)
        O[inner] = (0.5 * O + 0.5 * (a @ O) / deg[:, None])[inner]
    O = lift_to(O, 0.8 * off)
    return O, F, si, sw, waist, hems



# ---------------- detalles ----------------
class Surface:
    """La cara de fuera de la tela, para sacar los cordones de ella."""
    def __init__(self, O, F):
        self.O, self.N, self.tree = O, sud.vertex_normals(O, F), cKDTree(O)

    def clear(self, p, gap):
        for _ in range(3):
            i = self.tree.query(p)[1]
            h = ((p - self.O[i]) * self.N[i]).sum(1)
            p = p + self.N[i] * np.maximum(gap - h, 0)[:, None]
        return p


def ring_tube(O, F, loop, r, inset):
    """Cordón cerrado por el borde (a media tela, abombado hacia fuera)."""
    N = sud.vertex_normals(O, F)
    p = np.r_[O[loop], O[loop[:1]]]                # repartido por igual antes del spline (si no, hace bultos)
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]
    u = np.linspace(0, s[-1], max(8, int(s[-1] / 0.008)) + 1)
    pts = bk.spline(np.stack([np.interp(u, s, p[:, k]) for k in range(3)], 1), step=0.003, closed=True)
    i = cKDTree(O).query(pts)[1]
    pts = pts + N[i] * (r - inset)
    pts = np.r_[pts, pts[:2]]
    return tr.sweep(pts, N[cKDTree(O).query(pts)[1]], bk.circle(r, 10))


def bow(surf, top_y):
    """Lazo delante, bajo el borde de la cinturilla, con los cabos colgando y sus puntas."""
    O, N = surf.O, surf.N
    front = np.where(np.abs(O[:, 0]) < 0.01, -np.abs(O[:, 1] - (top_y - 0.022)) + O[:, 2] * 0.2, -9)
    k = front.argmax()
    p, n, up = O[k], N[k], np.array([0.0, 1.0, 0.0])
    up = up - n * (up @ n)
    up /= np.linalg.norm(up)
    t = np.cross(up, n)
    t /= np.linalg.norm(t)
    s = np.linspace(0, 1, 28)[:, None]
    cords, aglets = [], []
    for side in (1, -1):
        loop = p + t * side * 0.028 * np.sin(np.pi * s) + up * 0.008 * np.sin(2 * np.pi * s) * side \
            + n * (0.003 + 0.004 * np.sin(np.pi * s))
        tail = p + t * side * (0.004 + 0.010 * s) - up * TAIL * s + n * 0.003
        for c in (loop, tail):
            c = surf.clear(bk.spline(surf.clear(c, CORD_R + 0.001)), CORD_R + 0.001)
            cords.append(tr.sweep(c, surf.N[surf.tree.query(c)[1]], bk.circle(CORD_R)))
        end = c[-1]
        d = (c[-1] - c[-4]) / np.linalg.norm(c[-1] - c[-4])
        a = surf.clear(end + d * np.linspace(-0.002, AGLET_L, 6)[:, None], AGLET_R + 0.0008)
        aglets.append(tr.sweep(a, surf.N[surf.tree.query(a)[1]], bk.circle(AGLET_R, 10)))
    knot = p + n * 0.004 + t * np.linspace(-0.004, 0.004, 5)[:, None]
    cords.append(tr.sweep(knot, np.tile(n, (5, 1)), bk.circle(0.0045)))
    return cords, aglets


# ---------------- pieza ----------------
def main():
    O, F, si, sw, waist, hems = shell()
    surf = Surface(O, F)
    v, f, src = tr.thick_sheet(O, F, THICK)
    parts = [(v, f, "tela", si[src], sw[src])]
    shell_tree = cKDTree(O)

    def on_shell(pv):                              # los cordones del borde siguen a la tela que tocan
        i = shell_tree.query(pv)[1]
        return si[i], sw[i]

    for lp, r in [(waist, ROLL_R)] + [(h, PIPE_R) for h in hems]:
        pv, pf = ring_tube(O, F, lp, r, THICK / 2)
        parts.append((pv, pf, "tela" if lp is waist else "ribete", *on_shell(pv)))
    top_y = np.interp(0, *zip(*WAIST))
    cords, aglets = bow(surf, top_y)
    belly = (bk.leg_weight() < 0.3) & (P0[:, 1] > 0.80) & (P0[:, 1] < 1.05)
    for (pv, pf), zone in [(c, "ribete") for c in cords] + [(a, "puntas") for a in aglets]:
        parts.append((pv, pf, zone, *sud.nearest_skin(pv, 8, belly)))

    V, Fs, Z, I, W, M, base = [], [], [], [], [], [], 0
    for pv, pf, zone, pi, pw in parts:
        V.append(pv); Fs.append(np.asarray(pf) + base); base += len(pv)
        Z.append(np.tile(ZONES[zone], (len(pv), 1)))
        I.append(ct.pad8(pi)); W.append(ct.pad8(pw))
        M.append(np.full(len(pv), MIN_MOVE))
    V, I, W = np.concatenate(V), np.concatenate(I), np.concatenate(W)
    q, n = (P0[I] * W[..., None]).sum(1), bk.normal_at(bk.SKIN_N, I, W)
    H = ((V - q) * n).sum(1)

    inner = v[len(O):2 * len(O)]
    qi, _, _, ni = bk.on_skin(inner)
    hi = ((inner - qi) * ni).sum(1)
    print("MEDIDA shorts: cara de dentro a la piel mín %.1f mm; bajo de y = %.3f a %.3f; cinturilla a y = %.3f" % (
        1000 * hi.min(), O[np.concatenate(hems), 1].min(), O[np.concatenate(hems), 1].max(), O[waist, 1].mean()))
    print("MEDIDA lazo: de y = %.3f a %.3f" % (min(c[0][:, 1].min() for c in cords + aglets),
                                              max(c[0][:, 1].max() for c in cords + aglets)))

    OUT.mkdir(parents=True, exist_ok=True)
    bk.OUT = OUT
    sha, _, mapa = bk.write(V, np.concatenate(Fs), np.concatenate(Z), I, W, H, PID, np.concatenate(M),
                            own=FORMAS_PROPIAS)
    card = tr.card(PID, "Shorts negros deportivos", sha, [0.05, 0.05, 0.06], "ropa", "ropa_piernas", mapa=mapa)
    pack = {"formato": "gamemolde-pack", "version": 1, "id": "claude_shorts", "nombre": "Shorts (pruebas)",
            "autor": "GameMolde", "licencia": "CC0-1.0", "origen": "", "piezas": [card]}
    sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "herramientas"))
    import zonas_pack                                                        # MZ.3: «zonas» de cada pieza
    zonas_pack.poner(pack, OUT, ZONES)
    (OUT / "pack.json").write_text(json.dumps(pack, ensure_ascii=False, indent=1), encoding="utf-8")


if __name__ == "__main__":
    main()
