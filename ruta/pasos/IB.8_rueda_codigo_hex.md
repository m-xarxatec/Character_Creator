# IB.8 — Rueda de color: el código hex devolvía el color anterior (interface)

> Ficha del 2026-12-16 (nivel: simple). **Hecha el 2026-12-16** (falta revisión del usuario). Fallo visto por el usuario.

## 1. Objetivo y «Hecho cuando»

- Al elegir en el disco y pulsar «Listo» (o el brillo), la casilla se queda el color nuevo, en todas las casillas.
- Causa: la rueda abre con el cursor en el código hex; con cursor no se actualizaba y, al perderlo, aplicaba el código viejo.
- Arreglo: el código solo se aplica si el usuario ha escrito en él (`hex_typed`); si no, sigue siempre al color.

## 2. Archivos

Modificar:
- `godot/app/rueda_color.gd`: `hex_typed`, `_refresh` y `_apply_hex`.
- `pruebas/godot/probar_rueda_color.gd`: `_check_hex_focus`.

## 3. Prueba

`probar_rueda_color.gd`. Control negativo: con la condición vieja (`has_focus`) y sin `hex_typed` → falla «disco y brillo» y «disco y Listo».
