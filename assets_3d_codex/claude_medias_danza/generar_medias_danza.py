"""Medias de danza altas de canalé con estribo (ficha: planos/fichas/medias_danza.md).

Uso:  ~/.venvs/gamemolde_assets/bin/python generar_medias_danza.py [--ref CARPETA]
Escribe godot/packs/claude_medias_danza/: una sola pieza (ranura «accesorio», sin «cubre») con mapa del cuerpo.
Con --ref escribe además en CARPETA la misma pieza sin mapa (formas horneadas) para comparar_mapa.
- Caña y pie: rejilla (φ, s) alrededor de un eje que baja por la pierna y gira hacia el pie (cuarto de círculo);
  radio medido con rayos sobre la piel (alisado en φ, sin meterse) + 1,2 mm; 40 costillas de canalé por vuelta.
  Acaba en el plano z = 0,090 sobre el empeine; talón abierto (elipse) y tira bajo el arco.
- Puño: banda de canalé fino (80 costillas) con canto de arriba enrollado y vuelta por dentro.
- Cordón en los cantos del estribo. La media derecha es el reflejo de la izquierda.
Zonas (COLOR_0): (0,0,0) tela, r puño.
"""
import json, math, sys
from pathlib import Path
import numpy as np
from scipy.interpolate import PchipInterpolator

HERE = Path(__file__).parent
sys.path.insert(0, str(HERE.parent / "claude_traje_top"))
import generar_traje_top as tt

lm, v3, v2, bl, sud, tr, bk, ct, cs = tt.lm, tt.v3, tt.v2, tt.bl, tt.sud, tt.tr, tt.bk, tt.ct, tt.cs
P0, F0, unit, smooth = tt.P0, sud.F0, tt.unit, tt.smooth
OUT = HERE.resolve().parents[1] / "godot" / "packs" / "claude_medias_danza"
PID, NAME = "medias_danza", "Medias de danza con estribo"
ZONES = {"tela": (0, 0, 0, 1), "puno": (1, 0, 0, 1)}
# rodajas: y, cx, cz (centro de la pierna izquierda)
AXIS = [(0.74, 0.102, 0.040), (0.70, 0.108, 0.044), (0.65, 0.114, 0.045), (0.60, 0.119, 0.044), (0.55, 0.126, 0.043),
        (0.49, 0.136, 0.039), (0.43, 0.153, 0.016), (0.35, 0.164, 0.007), (0.30, 0.167, 0.007), (0.25, 0.172, 0.009),
        (0.20, 0.178, 0.011), (0.14, 0.184, 0.014), (0.12, 0.185, 0.017), (0.105, 0.186, 0.020)]
ARC_C, ARC_R = np.array([0.186, 0.105, 0.090]), 0.070      # cuarto de círculo hacia el pie
TOP = [(0, 0.725), (90, 0.740), (180, 0.735), (270, 0.715), (360, 0.725)]   # canto de arriba por φ
CUFF_H, OVERLAP = 0.035, 0.004
NCOL, RIBS, RIBS_CUFF = 160, 40, 80
GAP, RIB_H, RIB_CUFF = 0.0012, 0.0008, 0.0005
CUFF_IN, CUFF_T, CUFF_ROLL, CUFF_BACK = 0.0010, 0.0025, 0.00125, 0.012
DS, DS_FINE = 0.016, 0.009
KNEE = (0.42, 0.53)
HEEL = dict(y=0.030, z=-0.005, ry=0.060, rz=0.042)
FRONT_Z = 0.090
CORD_R = 0.0010
MASK = (P0[:, 0] > 0.003) & (P0[:, 1] < 0.80) & ~sud.hand_like & (sud.arm_w < 0.3)
LEG_T = P0[F0[MASK[F0].all(1)]]
LEG_C = LEG_T.mean(1)


# ---------------- eje ----------------
def axis():
    """Puntos del eje cada 1 mm, tangente (hacia abajo/delante), «delante» y «fuera», y longitud de arco."""
    tab = np.array([[c[1], c[0], c[2]] for c in AXIS])
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(tab, axis=0), axis=1))]
    u = np.arange(0, s[-1], 0.001)
    straight = np.stack([PchipInterpolator(s, tab[:, k])(u) for k in range(3)], 1)
    a = np.linspace(0, math.pi / 2, int(ARC_R * math.pi / 2 / 0.001))
    arc = np.c_[np.full(len(a), ARC_C[0]), ARC_C[1] - ARC_R * np.sin(a), ARC_C[2] - ARC_R * np.cos(a)]
    A = np.r_[straight, arc[1:]]
    t = unit(np.gradient(A, axis=0))
    front = unit(np.c_[np.zeros(len(t)), t[:, 2], -t[:, 1]])
    front = unit(front - t * (front * t).sum(1, keepdims=True))
    side = unit(np.cross(t, front))
    side *= np.sign(side[:, :1] + 1e-9)              # +x para la pierna izquierda
    L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(A, axis=0), axis=1))]
    return A, t, front, side, L


AX = axis()


def at(s):
    A, t, front, side, L = AX
    return [np.stack([np.interp(s, L, X[:, k]) for k in range(3)], -1) for X in (A, t, front, side)]


def s_of_y(y):
    """s del eje en la parte recta a la altura y."""
    A, _, _, _, L = AX
    m = A[:, 1] > ARC_C[1]
    return np.interp(-np.asarray(y), -A[m, 1], L[m])


# ---------------- rayos ----------------
def cast(o, d):
    """Primer corte de cada rayo (o, d) con la piel de la pierna (los triángulos cercanos a su origen)."""
    out = np.full(len(o), np.nan)
    near = np.linalg.norm(LEG_C[None] - o.mean(0)[None], axis=-1)[0] < 0.20
    T = LEG_T[near]
    e1, e2 = T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]
    pv = np.cross(d[:, None], e2[None])
    det = (e1[None] * pv).sum(-1)
    inv = 1 / np.where(np.abs(det) > 1e-14, det, np.inf)
    r = o[:, None] - T[None, :, 0]
    u = (r * pv).sum(-1) * inv
    q = np.cross(r, e1[None])
    v = (q * d[:, None]).sum(-1) * inv
    t = (q * e2[None]).sum(-1) * inv
    ok = (u >= -1e-6) & (v >= -1e-6) & (u + v <= 1 + 1e-6) & (t > 0) & (inv != 0)
    t = np.where(ok, t, np.inf).min(1)
    out[np.isfinite(t)] = t[np.isfinite(t)]
    return out


def grid(rows, h_of, cols=NCOL):
    """Rejilla: rows (lista de s por columna, (nr, ncol)) → puntos a la altura h_of(fila, columna) sobre la piel."""
    phis = np.arange(cols) * 360.0 / cols
    nr = rows.shape[0]
    P = np.zeros((nr, cols, 3))
    for i in range(nr):
        o, d, r = ring_cols(rows[i], phis)
        q = o + d * r[:, None]
        _, _, _, n = bk.on_skin(q)
        h = h_of(i)
        P[i] = bk.push_out(q + n * h[:, None], 0.8 * h)       # nunca dentro de la piel
    return P


def ring_cols(svals, phis):
    """Como ring, pero cada columna en su propia s."""
    o, t, front, side = at(svals)
    a = np.radians(phis)
    d = unit(front * np.cos(a)[:, None] + side * np.sin(a)[:, None])
    r = cast(o, d)
    ok = np.isfinite(r)
    assert ok.mean() > 0.9, "rodaja sin piel en s = %.3f" % svals.mean()
    k = np.arange(len(r))
    r = np.interp(k, k[ok], r[ok], period=len(r))
    return o, d, np.maximum((np.roll(r, 1) + r + np.roll(r, -1)) / 3, r)


def grid_faces(nr, nc):
    i, j = np.meshgrid(np.arange(nr - 1), np.arange(nc), indexing="ij")
    a, b = i * nc + j, i * nc + (j + 1) % nc
    c, d = a + nc, b + nc
    return np.r_[np.stack([a, c, b], -1).reshape(-1, 3), np.stack([b, c, d], -1).reshape(-1, 3)]


def outward(V, F):
    """Caras hacia fuera de la piel (si no, la media se ve del revés)."""
    _, _, _, sn = bk.on_skin(V)
    return F if (sud.vertex_normals(V, F) * sn).sum(1).mean() > 0 else F[:, ::-1]


# ---------------- caña y pie ----------------
def top_y(phis):
    return np.interp(phis, *zip(*TOP))


def row_params(s0, s1):
    """Fracciones 0..1 de las filas: cada DS, cada DS_FINE en la rodilla y en la curva del eje."""
    A, _, _, _, L = AX
    s = np.linspace(s0, s1, 2000)
    y = np.interp(s, L, A[:, 1])
    fine = ((y > KNEE[0]) & (y < KNEE[1])) | (s > s_of_y(ARC_C[1] + 0.01))
    ds = np.where(fine, DS_FINE, DS)
    u = np.r_[0, np.cumsum(np.diff(s) / ds[1:])]
    n = int(round(u[-1]))
    return np.interp(np.linspace(0, u[-1], n + 1), u, (s - s0) / (s1 - s0))


def leg():
    phis = np.arange(NCOL) * 360.0 / NCOL
    s0 = s_of_y(top_y(phis) - CUFF_H + OVERLAP)
    s1 = AX[4][-1]
    f = row_params(s0.min(), s1)
    rows = s0[None] + (s1 - s0)[None] * f[:, None]
    col = np.arange(NCOL) % 4
    rib = np.where(col < 2, 1.0, 0.0)                # trapecio: 2 columnas de cresta, 2 de valle (40 por vuelta)
    P = grid(rows, lambda i: GAP + RIB_H * rib)
    V = P.reshape(-1, 3)
    F = outward(V, grid_faces(*P.shape[:2]))
    e = ((V[:, 2] - HEEL["z"]) / HEEL["rz"]) ** 2 + ((V[:, 1] - HEEL["y"]) / HEEL["ry"]) ** 2
    V, F = tr.clip(V, F, (1 - e) * 0.03)             # talón abierto (en todo su ancho)
    V, F = tr.largest_part(V, F)
    V, F = bk._compact(V, F)
    return V, F


# ---------------- puño ----------------
def cuff():
    """Perfil (bajada desde el canto, altura) barrido por cada columna: cara de fuera, canto enrollado, vuelta."""
    prof = [(-CUFF_H, GAP + RIB_H + 0.0002)]
    prof += [(-y, CUFF_IN + CUFF_T) for y in np.linspace(CUFF_H - 0.0006, 0.0015, 5)]
    c = (-0.0015, CUFF_IN + CUFF_T / 2)
    prof += [(c[0] + CUFF_ROLL * math.sin(a) * 1.2, c[1] + CUFF_ROLL * math.cos(a))
             for a in np.linspace(0.4, math.pi - 0.4, 4)]
    prof += [(-y, CUFF_IN) for y in np.linspace(0.0015, CUFF_BACK, 2)]
    prof = np.array(prof)
    phis = np.arange(NCOL) * 360.0 / NCOL
    top = s_of_y(top_y(phis))
    rows = top[None] - prof[:, :1]                # bajar desde el canto es subir s
    rib = np.where(np.arange(NCOL) % 2 == 0, 1.0, 0.0) * RIB_CUFF
    outer = (prof[:, 1] > CUFF_IN + CUFF_T * 0.6)
    P = grid(rows, lambda i: prof[i, 1] + rib * outer[i])
    V = P.reshape(-1, 3)
    return V, outward(V, grid_faces(*P.shape[:2]))


# ---------------- cantos del estribo ----------------
def cords(V, F):
    out = []
    sheet = v2.Sheet(V, F)
    for lp in sud.boundary_loops(F):
        if V[lp, 1].mean() > 0.4:                    # el canto de arriba queda bajo el puño
            continue
        p = sheet.on(v3.smooth_path(V[lp], 0.005, 4, 0.3))[0]     # alisado, de vuelta sobre la tela
        n, sd = tt.edge_frame(sheet, p)
        n = n * np.sign((n * bk.on_skin(p)[3]).sum(1, keepdims=True))   # hacia fuera de la piel
        out.append(tt.band(p + sd * CORD_R, n, sd, 2 * CORD_R, CORD_R, 0.0003, True, 6))   # sin salir del canto
    return out


# ---------------- comprobaciones ----------------
def heights(label, V, I, W, H):
    out = []
    for name, act in [("reposo", {})] + list(SHORT.COMBOS.items()):
        P = P0 + SHORT.combo(act)
        n = bk.normal_at(sud.vertex_normals(P, F0), I, W)
        X = (P[I] * W[..., None]).sum(1) + n * H[:, None]
        h = SHORT.on_body(X, P)
        k = h.argmin()
        out.append("%s %.1f" % (name, 1000 * h[k]) + ("" if h[k] >= -0.0001 else " en (%.3f, %.3f, %.3f)" % tuple(X[k])))
    print("MEDIDA %s, mín sobre la piel (mm): %s" % (label, "; ".join(out)))


sys.path.insert(0, str(HERE.parent / "claude_short_cuero"))
import generar_short_cuero as SHORT                  # cuerpos extremos y altura sobre la piel deformada


def mirror(v, f):
    return v * [-1, 1, 1], np.asarray(f)[:, ::-1]


# ---------------- montaje ----------------
def main():
    ref = Path(sys.argv[sys.argv.index("--ref") + 1]) if "--ref" in sys.argv else None
    V, F = leg()
    meshes = [((V, F), "tela"), (cuff(), "puno")] + [(c, "tela") for c in cords(V, F)]
    parts = []
    for (v, f), zone in meshes:
        for side in (1, -1):
            mv, mf = (np.asarray(v, float), np.asarray(f)) if side > 0 else mirror(v, f)
            _, si, sw, _ = bk.on_skin(mv)
            parts.append((mv, mf, zone, (si, sw), True, None, None, None))
    for zone in ZONES:
        print("   %-5s %6d vértices" % (zone, sum(len(p[0]) for p in parts if p[2] == zone)))
    print("MEDIDA tela: de y = %.3f a %.3f; filas de la caña %d" % (V[:, 1].min(), V[:, 1].max(), len(V) // NCOL))
    lm.write(parts, OUT, PID, "claude_medias_danza", "Medias de danza (pruebas)", NAME, [0.12, 0.12, 0.13], ZONES)
    pj = OUT / "pack.json"
    pack = json.loads(pj.read_text(encoding="utf-8"))
    pack["piezas"][0].update({"tipo": "accesorio", "ranura": "accesorio"})
    pack["piezas"][0].pop("cubre", None)
    pj.write_text(json.dumps(pack, ensure_ascii=False, indent=1), encoding="utf-8")

    I = np.concatenate([ct.pad8(p[3][0]) for p in parts])
    W = np.concatenate([ct.pad8(p[3][1]) for p in parts])
    Vall = np.concatenate([p[0] for p in parts])
    H = ((Vall - (P0[I] * W[..., None]).sum(1)) * bk.normal_at(bk.SKIN_N, I, W)).sum(1)
    tela = np.concatenate([np.full(len(p[0]), p[2] == "tela") for p in parts])
    heights("tela", Vall[tela], I[tela], W[tela], H[tela])
    heights("puño", Vall[~tela], I[~tela], W[~tela], H[~tela])
    if ref:
        ref.mkdir(parents=True, exist_ok=True)
        bk.OUT = ref
        Z = np.concatenate([np.tile(ZONES[p[2]], (len(p[0]), 1)) for p in parts])
        Fs, base = [], 0
        for p in parts:
            Fs.append(np.asarray(p[1]) + base)
            base += len(p[0])
        bk.write(Vall, np.concatenate(Fs), Z, I, W, H, PID, np.full(len(Vall), lm.MIN_MOVE), own=None)
        print("REFERENCIA", ref / (PID + ".glb"))


if __name__ == "__main__":
    main()
