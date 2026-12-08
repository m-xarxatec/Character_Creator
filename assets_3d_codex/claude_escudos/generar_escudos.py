"""M20b: escudos de pack para los puntos de agarre (ficha ruta/pasos/M20b_escudos.md; sin plano: formas genéricas).

Uso:  python generar_escudos.py
Escribe godot/packs/claude_escudos/: rodela, cometa y rectangular, accesorios RÍGIDOS (sigue_al_cuerpo: false)
colgados de socket_hand_l; «Colocar» los lleva a la espalda (girados 180° en Y), a la otra mano o a la cadera.
- Asa de cuero en el origen; la cara mira a +Z y la placa queda delante del asa. En metros, caras planas.
- Piezas cerradas: placa abombada (madera), ribete y umbo (metal), asa con dos soportes (cuero).
- Zonas en COLOR_0: (0,0,0) madera, r = 1 metal, g = 1 cuero. Reutiliza write_glb y card de generar_objetos.py.
"""
import math, json, sys
from pathlib import Path
import numpy as np

HERE = Path(__file__).parent
sys.path.insert(0, str(HERE.parent / "claude_objetos"))
from generar_objetos import write_glb, card, lathe                  # noqa: E402

OUT = HERE.resolve().parents[1] / "godot" / "packs" / "claude_escudos"
ZONES = {"madera": (0, 0, 0), "metal": (1, 0, 0), "cuero": (0, 1, 0)}
COLOR = [0.50, 0.33, 0.18]                                          # madera
MATERIALS = {"madera": "satinado"}
Z0, THICK = 0.035, 0.014                                            # borde de la placa (por detrás) y su grosor
RINGS = [0.0, 0.35, 0.65, 0.88, 1.0]                                # anillos del abombado (0 centro, 1 borde)


class Mesh:
    """Triángulos sueltos con normal plana; cada cara con el sentido que pide su «hint» (hacia fuera)."""

    def __init__(self):
        self.pos, self.nrm, self.col = [], [], []

    def tri(self, a, b, c, hint, code):
        a, b, c = (np.asarray(v, float) for v in (a, b, c))
        n = np.cross(b - a, c - a)
        size = np.linalg.norm(n)
        if size < 1e-12:
            return
        if np.dot(n, hint) < 0:
            b, c, n = c, b, -n
        for v in (a, b, c):
            self.pos.append(v); self.nrm.append(n / size); self.col.append(list(code) + [1])

    def quad(self, a, b, c, d, hint, code):
        self.tri(a, b, c, hint, code)
        self.tri(a, c, d, hint, code)

    def arrays(self):
        pos = np.array(self.pos)
        return pos, np.array(self.nrm), np.array(self.col), np.arange(len(pos)).reshape(-1, 3)


def dome(s, depth):
    return depth * (1 - s * s)


def plate(mesh, outline, center, depth, s0, s1, back, front, code):
    """Pieza cerrada entre los anillos s0 y s1 del contorno, de z = back a z = front (más el abombado)."""
    c = np.array(center)
    ring = lambda s, z: [np.append(c + s * (p - c), z + dome(s, depth)) for p in outline]
    rings = [s for s in RINGS if s0 <= s <= s1] if s0 == 0 else [s0, s1]
    n = len(outline)
    for k in range(len(rings) - 1):
        for face, z, hint in (("front", front, (0, 0, 1)), ("back", back, (0, 0, -1))):
            a, b = ring(rings[k], z), ring(rings[k + 1], z)
            for i in range(n):
                j = (i + 1) % n
                mesh.quad(a[i], a[j], b[j], b[i], hint, code)
    walls = [(rings[-1], 1)] + ([(rings[0], -1)] if s0 > 0 else [])
    for s, sign in walls:
        f, b = ring(s, front), ring(s, back)
        for i in range(n):
            j = (i + 1) % n
            out = np.append((outline[i] + outline[j]) / 2 - c, 0) * sign
            mesh.quad(f[i], f[j], b[j], b[i], out, code)


def box(mesh, lo, hi, code):
    lo, hi = np.array(lo, float), np.array(hi, float)
    for axis in range(3):
        for side, value in ((-1, lo[axis]), (1, hi[axis])):
            u, v = [a for a in range(3) if a != axis]
            corners = []
            for du, dv in ((0, 0), (1, 0), (1, 1), (0, 1)):
                p = np.zeros(3); p[axis] = value
                p[u] = (lo[u], hi[u])[du]; p[v] = (lo[v], hi[v])[dv]
                corners.append(p)
            hint = np.zeros(3); hint[axis] = side
            mesh.quad(*corners, hint, code)


def boss(mesh, radius, z, code):
    """Umbo: media esfera con su base, eje Z (lathe de generar_objetos girado: Y -> Z)."""
    profile = [(0, 0), (radius, 0)] + [(radius * math.cos(a), radius * math.sin(a))
                                       for a in np.linspace(0, math.pi / 2, 6)[1:]]
    pos, nrm, _, tris = lathe(profile, ZONES["metal"])
    turn = lambda v: np.stack([v[:, 0], -v[:, 2], v[:, 1]], 1)       # giro de 90° en X: Y -> Z
    pos, nrm = turn(pos) + [0, 0, z], turn(nrm)
    for t in tris:
        mesh.tri(*pos[t], nrm[t].sum(0), code)


def handle(mesh, back_z):
    """Asa de cuero: barra horizontal en el origen y dos soportes hasta la placa."""
    box(mesh, (-0.065, -0.014, -0.010), (0.065, 0.014, 0.010), ZONES["cuero"])
    for x in (-0.075, 0.055):
        box(mesh, (x, -0.016, -0.010), (x + 0.020, 0.016, back_z + 0.006), ZONES["cuero"])


def circle(radius, segs=32, cy=0.0):
    return np.array([(radius * math.sin(a), cy + radius * math.cos(a))
                     for a in np.linspace(0, 2 * math.pi, segs, endpoint=False)])


def kite():
    """Cometa: arco arriba, lados curvos (convexos) hasta la punta de abajo."""
    top = [(0.25 * math.cos(a), 0.10 + 0.25 * math.sin(a)) for a in np.linspace(0, math.pi, 13)]
    side = [(-0.25 * (1 - t) ** 0.75, 0.10 - 0.70 * t) for t in np.linspace(0, 1, 9)[1:]]
    other = [(-x, y) for x, y in reversed(side[:-1])]
    return np.array(top + side + other)


def rounded_rect(w, h, r, cy, steps=4):
    pts = []
    for cx_, cy_, a0 in ((w / 2 - r, h / 2 - r, 0), (-w / 2 + r, h / 2 - r, 90),
                         (-w / 2 + r, -h / 2 + r, 180), (w / 2 - r, -h / 2 + r, 270)):
        for a in np.radians(np.linspace(a0, a0 + 90, steps + 1)):
            pts.append((cx_ + r * math.cos(a), cy + cy_ + r * math.sin(a)))
    return np.array(pts)


# (id, nombre, contorno, centro, abombado, radio del umbo (0 sin umbo))
SHIELDS = [
    ("escudo_redondo", "Escudo redondo", circle(0.30), (0.0, 0.0), 0.035, 0.065),
    ("escudo_cometa", "Escudo de cometa", kite(), (0.0, -0.05), 0.030, 0.0),
    ("escudo_rectangular", "Escudo rectangular", rounded_rect(0.50, 0.80, 0.04, -0.05), (0.0, -0.05), 0.025, 0.055),
]


def build(outline, center, depth, boss_r):
    mesh = Mesh()
    front = Z0 + THICK
    plate(mesh, outline, center, depth, 0.0, 1.0, Z0, front, ZONES["madera"])
    plate(mesh, outline, center, depth, 0.93, 1.03, Z0 - 0.004, front + 0.004, ZONES["metal"])   # ribete
    if boss_r:
        boss(mesh, boss_r, front + depth - 0.002, ZONES["metal"])
    handle(mesh, Z0 + depth)
    return mesh.arrays()


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    cards = []
    for pid, name, outline, center, depth, boss_r in SHIELDS:
        pos, nrm, col, tris = build(outline, center, depth, boss_r)
        sha = write_glb(OUT / (pid + ".glb"), pos, nrm, col, tris, pid, COLOR)
        lo, hi = pos.min(0), pos.max(0)
        print("MEDIDA %s: %d vértices, %d triángulos, %.2f × %.2f × %.2f m, %.3f MB" % (
            pid, len(pos), len(tris), *(hi - lo), (OUT / (pid + ".glb")).stat().st_size / 1e6))
        cards.append(card(pid, name, sha, COLOR, "socket_hand_l"))
    pack = {"formato": "gamemolde-pack", "version": 1, "id": "claude_escudos", "nombre": "Escudos",
            "autor": "GameMolde", "licencia": "CC0-1.0", "origen": "", "piezas": cards}
    sys.path.insert(0, str(HERE.parent / "herramientas"))
    import zonas_pack                                                        # MZ.3: «zonas» de la pieza
    zonas_pack.poner(pack, OUT, dict(ZONES), MATERIALS)
    (OUT / "pack.json").write_text(json.dumps(pack, ensure_ascii=False, indent=1), encoding="utf-8")


if __name__ == "__main__":
    main()
