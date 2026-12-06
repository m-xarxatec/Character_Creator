"""Peinado largo con trenza trasera, flequillo recto y mechones laterales (ficha: planos/fichas/cabello.md).

Uso:  ~/.venvs/gamemolde_assets/bin/python generar_cabello.py [--ref CARPETA]
Escribe cabello_trenza.glb y .mapa en godot/packs/claude_pelo/ y su ficha en pack.json (conserva las demás).
Cáscara continua con grosor (mechones en relieve, borde en puntas) de la coronilla a la nuca; flequillo recto (9) y lateral (2); mechones
laterales ondulados con anilla; trenza de 3 cabos con atadura; coleta en abanico. Zonas: (0,0,0) pelo, r anillas.
"""
import sys
import numpy as np
import pelo as pl

np_, unit, smooth = np, pl.unit, pl.smooth
C = pl.C
ZONES = {"pelo": (0, 0, 0, 1), "anillas": (1, 0, 0, 1)}
W_EL = 80.0                                          # remolino: elevación de salida desde C
R0 = np.array([0.030, 1.470, -0.030])                # recogida en la nuca (dirección desde C)
CAP_H = 0.006
BND = ([0, 60, 99, 140, 180], [1.625, 1.585, 1.560, 1.500, 1.455])
BANGS = [(-48, 1.552), (-36, 1.560), (-24, 1.568), (-12, 1.562), (0, 1.565), (12, 1.562), (24, 1.568), (36, 1.560),
         (48, 1.552)]
BRAID_AX = [(0.022, 1.40, -0.05), (0.014, 1.32, -0.07), (0.008, 1.20, -0.08)]
BRAID_P = 0.060


def signed(a):
    return (np.asarray(a, float) + 180) % 360 - 180


def top_point(az, h, el=W_EL):
    d = pl.adir(np.atleast_1d(float(az)), np.atleast_1d(el))
    return pl.C + d * (pl.skin_r(d) + h)[:, None]


def head_strand(ctrl, hfun, wfun, tfun, step=0.010, m=8):
    p = pl.resample(ctrl, step)
    s = pl.arclen(p) / pl.arclen(p)[-1]
    p = pl.on_head(p, hfun(p, s))
    for _ in range(3):
        p[1:-1] = 0.5 * p[1:-1] + 0.25 * (p[:-2] + p[2:])
        p = pl.on_head(p, hfun(p, s))
    p = pl.keep_out(p, 0.004)
    return pl.strand(p, pl.head_normal(p), wfun(s), tfun(s), m), p


def braid_top():
    """Arranque de la trenza: dentro de la cáscara, en la nuca (a 1,2 cm de la piel)."""
    return pl.on_head(R0[None], 0.016)[0]


RIDGES = 22                                          # mechones en relieve alrededor de la cabeza


def flow_az(az, s, a_rt):
    """Azimut del mechón que pasa por (az, s): detrás, las líneas convergen hacia la trenza (a_rt)."""
    au = np.mod(az, 360)
    back = smooth((np.abs(signed(az)) - 80) / 30)
    f = 0.8 * smooth(s) * back
    return (au - a_rt * f) / (1 - f)


def shell_h(az, s, a_rt):
    """Altura de la cáscara sobre la piel: 3 cm arriba, baja hacia el borde (delante, 1 cm en la línea del pelo);
    crestas redondas y surcos en V a lo largo de cada mechón."""
    a = np.abs(signed(az))
    front = smooth((75 - a) / 30)
    base = 0.030 - (0.020 * front + 0.014 * (1 - front)) * s ** 1.5     # abultado (anime)
    fa = np.radians(flow_az(az, s, a_rt))
    ridge = 1 - np.abs(np.sin(RIDGES * fa / 2)) ** 1.5
    return base + 0.008 * (1 - 0.4 * s) * (ridge - 0.5), ridge


def boundary(az, a_rt):
    """Elevación del borde de la cáscara por azimut (a los lados, con una punta por mechón)."""
    yb = np.interp(np.abs(az), *BND)
    elb = pl.el_at(az, yb, 0.008)
    side = smooth((np.abs(az) - 55) / 15) * smooth((150 - np.abs(az)) / 15)
    tip = ((1 + np.cos(RIDGES * np.radians(flow_az(az, 1.0, a_rt)))) / 2) ** 3
    return elb - side * tip * np.degrees(0.024 / 0.09)


def shell():
    """Cáscara continua con grosor (como los peinados de Quaternius): de la coronilla al borde; sobre las orejas y a
    los lados el borde acaba en puntas, una por mechón."""
    RT = braid_top()
    a_rt = float(pl.az_of(RT[None])[0]) % 360
    nc, nr = 132, 30
    az = np.linspace(-180, 180, nc, endpoint=False)
    elb = boundary(az, a_rt)
    G = np.zeros((nr, nc, 3))
    for i, s in enumerate(np.linspace(0, 1, nr)):
        el = 88 + (elb - 88) * s
        d = pl.adir(az, el)
        h, _ = shell_h(az, np.full(nc, s), a_rt)
        G[i] = C + d * (pl.skin_r(d) + h)[:, None]
    top = C + np.array([0, 1.0, 0]) * (pl.skin_r(np.array([[0, 1.0, 0]]))[0] + 0.030)
    V = np.r_[G.reshape(-1, 3), top[None]]
    F = np.r_[pl.grid_faces(nr, nc, False, True), [[len(V) - 1, (j + 1) % nc, j] for j in range(nc)]]
    V = pl.keep_out(V, 0.005)
    if (pl.tr.vertex_normals(V, F) * (V - C)).sum(1).mean() < 0:
        F = F[:, ::-1]
    v, f, _ = pl.v2.edge_sheet(V, F, np.zeros(len(V), bool), 0.003)
    return v, f


def loose_temple():
    out = []
    for a in (-100, -115, -130):                     # sueltos sobre la oreja derecha: nacen dentro de la cáscara
        ctrl = np.r_[pl.scalp(a, 1.60, 0.014), pl.scalp(a, 1.56, 0.016), pl.scalp(a, 1.53, 0.014), pl.scalp(a - 5, 1.495, 0.011)]
        hf = lambda p, s: 0.011 + 0.006 * np.clip((p[:, 1] - 1.50) / 0.08, 0, 1)
        out.append(head_strand(ctrl, hf, lambda s: 0.028 * pl.taper(s, 0.35), lambda s: 0.002 + 0.006 * pl.taper(s, 0.35))[0])
    return out


def bangs():
    out = []
    for a, yt in BANGS:
        ctrl = np.r_[top_point(a * 0.5, 0.016, 76), pl.scalp(a * 0.8, 1.645, 0.017), pl.scalp(a, 1.625, 0.014),
                     pl.scalp(a, (1.625 + yt) / 2, 0.012), pl.scalp(a, yt, 0.007)]
        hf = lambda p, s, yt=yt: np.interp(p[:, 1], [yt, yt + 0.02, 1.625, 1.66], [0.007, 0.011, 0.014, 0.017])
        wf = lambda s: np.interp(s, [0, 0.55, 1], [0.018, 0.025, 0.025]) * pl.taper(s, 0.30)
        out.append(head_strand(ctrl, hf, wf, lambda s: 0.0015 + 0.0055 * pl.taper(s, 0.30))[0])
    for sg in (1, -1):                               # flequillo lateral
        ctrl = np.r_[top_point(sg * 30, 0.016, 76), pl.scalp(sg * 40, 1.645, 0.017), pl.scalp(sg * 62, 1.60, 0.014),
                     pl.scalp(sg * 62, 1.555, 0.012), pl.scalp(sg * 64, 1.515, 0.010)]
        hf = lambda p, s: np.interp(p[:, 1], [1.515, 1.54, 1.60, 1.66], [0.009, 0.012, 0.014, 0.017])
        out.append(head_strand(ctrl, hf, lambda s: 0.024 * pl.taper(s, 0.30), lambda s: 0.0015 + 0.0055 * pl.taper(s, 0.30))[0])
    return out


def side_locks():
    meshes, rings = [], []
    for sg in (1, -1):
        root = pl.scalp(sg * 82, 1.585, 0.006)
        ctrl = np.r_[root, pl.scalp(sg * 80, 1.54, 0.008), pl.scalp(sg * 74, 1.48, 0.008),
                     [[sg * 0.088, 1.40, 0.072], [sg * 0.095, 1.28, 0.090]]]
        p = pl.resample(ctrl, 0.008)
        y = p[:, 1]
        k = np.clip((1.46 - y) / 0.04, 0, 1)
        amp = 0.012 + 0.004 * np.clip((1.46 - y) / 0.18, 0, 1)
        ph = 2 * np.pi * np.clip(1.46 - y, 0, None) / 0.08
        p[:, 0] += sg * amp * np.sin(ph) * k
        L = pl.arclen(p)
        s = L / L[-1]
        p[:, 0] += sg * 0.015 * np.clip((s - 0.85) / 0.15, 0, 1) ** 2      # punta hacia fuera
        near = y > 1.50
        p[near] = pl.on_head(p[near], 0.008)
        p = pl.keep_out(p, 0.008)
        N = unit(pl.v2.relax(pl.bk.on_skin(p)[3], 6, False))
        w = np.interp(s, [0, 0.5, 1], [0.016, 0.021, 0.021]) * pl.taper(s, 0.06 / L[-1])
        t = 0.0015 + 0.0045 * pl.taper(s, 0.06 / L[-1])
        tw = np.radians(20) * np.sin(ph) * k
        meshes.append((pl.strand(p, N, w, t, 6, tw), root[0]))
        i = np.argmin(np.abs(y - 1.48))
        T = unit(p[i + 1] - p[i - 1])
        Nn = unit(N[i] - T * (N[i] @ T))
        B = np.cross(T, Nn)
        c, s_ = np.cos(tw[i]), np.sin(tw[i])
        rings.append((pl.ring(p[i], T, B * c + Nn * s_, w[i] / 2 + 0.0005, t[i] / 2 + 0.0005, 0.0015, 0.006, 16), root[0]))
    return meshes, rings


def braid():
    """Trenza de 3 cabos: nace dentro del pelo de la nuca y baja pegada a la espalda (5 mm de aire)."""
    A = pl.resample(np.r_[braid_top()[None], np.array(BRAID_AX, float)], 0.004)
    L = pl.arclen(A)
    s = L / L[-1]
    Wb, Tb = np.interp(s, [0, 1], [0.058, 0.036]), np.interp(s, [0, 1], [0.034, 0.024])
    wc, tc = np.interp(s, [0, 1], [0.028, 0.018]), np.interp(s, [0, 1], [0.016, 0.011])
    gap = 0.005 + Tb / 2
    for _ in range(5):
        A = pl.keep_out(A, gap * smooth((s - 0.05) / 0.15) + 0.002)
        A[1:-1] = 0.5 * A[1:-1] + 0.25 * (A[:-2] + A[2:])
    A = pl.keep_out(A, gap * smooth((s - 0.05) / 0.15) + 0.002)
    T = unit(np.gradient(A, axis=0))
    Bx = unit(np.array([1.0, 0, 0]) - T * T[:, :1])
    Nx = unit(np.cross(Bx, T))
    Nx *= -np.sign(Nx[:, 2:3])                       # hacia fuera de la espalda (−Z)
    out = []
    for k in range(3):
        th = 2 * np.pi * L / BRAID_P + 2 * np.pi * k / 3
        P = A + Bx * ((Wb - wc) / 2 * np.sin(th))[:, None] + Nx * ((Tb - tc) / 2 * np.sin(2 * th))[:, None]
        out.append(pl.strand(P, Nx, wc, tc, 10))
    tie = pl.ring(A[-1], T[-1], Bx[-1], 0.018 + 0.0005, 0.012 + 0.0005, 0.002, 0.008, 20)
    return out, tie, (A[-1], T[-1], Bx[-1], Nx[-1])


def ponytail(E, T, Bx, Nx):
    out = []
    rng = np.random.default_rng(7)
    for k in range(16):
        front = k < 6
        f = np.linspace(-1, 1, 6)[k] if front else np.linspace(-1, 1, 10)[k - 6]
        Lk = 0.20 if front else 0.27 - 0.07 * abs(f)
        dep = -0.006 if front else 0.006
        n = int(Lk / 0.008) + 1
        s = np.linspace(0, 1, n)
        u = s * Lk
        ph = rng.uniform(0, 2 * np.pi)
        lat = f * np.interp(s, [0, 0.5, 1], [0.012, 0.055, 0.045]) + 0.015 * np.sin(2 * np.pi * u / 0.07 + ph) * smooth(s / 0.2)
        dz = dep + 0.015 * np.sin(2 * np.pi * u / 0.07 + ph + 1.0) * smooth(s / 0.2)
        dz += (1 if k % 2 else -1) * 0.02 * np.clip((s - 0.85) / 0.15, 0, 1) ** 2
        P = E + np.outer(-u, [0, 1.0, 0]) + np.outer(lat, Bx) + np.outer(dz, Nx)
        P = pl.keep_out(P, 0.008)
        N = unit(pl.v2.relax(pl.bk.on_skin(P)[3], 4, False))
        w = (0.022 + 0.008 * (1 - abs(f))) * pl.taper(s, 0.25)
        tw = np.radians(25) * np.sin(2 * np.pi * u / 0.07 + ph)
        out.append(pl.strand(P, N, w, 0.0015 + 0.0055 * pl.taper(s, 0.25), 8, tw))
    return out


def main():
    ref = sys.argv[sys.argv.index("--ref") + 1] if "--ref" in sys.argv else None
    parts = [pl.part(shell(), "pelo")]
    parts += [pl.part(m, "pelo") for m in loose_temple() + bangs()]
    locks, rings = side_locks()
    parts += [pl.part(m, "pelo", r) for m, r in locks]
    parts += [pl.part(m, "anillas", r) for m, r in rings]
    cabos, tie, (E, T, Bx, Nx) = braid()
    parts += [pl.part(m, "pelo") for m in cabos]
    parts.append(pl.part(tie, "anillas"))
    parts += [pl.part(m, "pelo") for m in ponytail(E, T, Bx, Nx)]
    card = pl.write(parts, "cabello_trenza", "Trenza larga con flequillo", [0.78, 0.06, 0.12], ZONES,
                    "claude_pelo", "Peinados (pruebas)", ref)
    card["fisica"] = [{"arrastre": 0.6}]   # F12: la trenza pesa, se frena más que el pelo suelto (0,4)
    pl.write_pack([card], "claude_pelo", "Peinados (pruebas)")


if __name__ == "__main__":
    main()
