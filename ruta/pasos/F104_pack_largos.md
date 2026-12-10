# F104 — probar_helpers_oculta en rojo («write_pack da el mismo pack.json»)

Nivel: simple. Archivo: `godot/packs/base/pack.json` (solo formato, sin cambiar datos).

- Causa: la lista `largos` de `tights` estaba en una línea; `write_pack` (json.dump indent=1, sort_keys) la escribe en 4.
- Aprobado (2026-12-11): reescrito con la salida exacta de `write_pack`; el diff es solo esa lista.
- Sin huella: ningún sitio guarda sha256 ni tamaño de `pack.json` (los sha256 son de mallas y máscaras).
- Control negativo: lista otra vez en una línea, la prueba falla; deshecho.
