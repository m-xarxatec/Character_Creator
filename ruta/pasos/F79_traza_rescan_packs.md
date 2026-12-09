# F79 — Traza en `rescan_packs` durante la autoprueba

> Ficha del 2026-12-09 (nivel: simple). Viene de M31b.

## 1. Objetivo y «Hecho cuando»

- La autoprueba da TODO BIEN y no imprime ningún `WARNING` de `rescan_packs`.

## 2. Causa

No es un error: son 6 avisos (`push_warning`, `body_view.gd:704`) de `PackLibrary` («el id ya está en otro pack»).
En `~/.local/share/godot/app_userdata/GameMolde/packs/` quedaron copias viejas de pruebas manuales de `claude_arnes_sexy`,
`claude_conjunto_amarillo`, `claude_conjunto_tecno`, `claude_medias_danza`, `claude_pelo` y `claude_short_cuero`.
Su `pack.json` difiere del de `godot/packs/`, y el id está repetido. El código hace lo correcto: avisa y no carga el duplicado.

## 3. Archivos

Ninguno del proyecto. Solo se borran esas 6 carpetas de la carpeta de usuario (datos locales, fuera del repositorio).

Resuelta el 2026-12-09: el usuario borró las copias; autoprueba con 0 avisos y TODO BIEN. Sin cambios de código.

## 4. Prueba

`godot --headless --path godot -- --autoprueba 2>&1 | grep -c WARNING` debe dar 0 y terminar en TODO BIEN.
