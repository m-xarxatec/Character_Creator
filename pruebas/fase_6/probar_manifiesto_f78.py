"""F78: manifest() de exportar_datos.py incluye los PNG de piel. Solo la parte del manifiesto, sin regenerar datos.
Uso: blender -b -P pruebas/fase_6/probar_manifiesto_f78.py 2>&1 | grep -E 'FALLO|RESULTADO'"""
import json
import os
import shutil
import sys
import tempfile
import types

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "blender"))
import exportar_datos as ed  # noqa: E402

DATOS = os.path.join(ROOT, "godot", "datos", "humana")
tmp = tempfile.mkdtemp(prefix="f78_")
shutil.copytree(DATOS, tmp, dirs_exist_ok=True)
fake_mesh = types.SimpleNamespace(data=types.SimpleNamespace(vertices=[]))
fake_rig = types.SimpleNamespace(data=types.SimpleNamespace(bones=[]))
mine = ed.manifest(tmp, fake_mesh, fake_rig)["files"]
with open(os.path.join(DATOS, "manifiesto.json"), encoding="utf-8") as file:
    real = json.load(file)["files"]
shutil.rmtree(tmp)
fails = [n for n in real if mine.get(n) != real[n]]
fails += [n for n in mine if n not in real]
for name in fails:
    print("FALLO:", name)
print("RESULTADO: %d FALLOS" % len(fails))
