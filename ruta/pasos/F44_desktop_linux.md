# F44 — Acceso directo de Linux

> Ficha del 2026-12-07 (nivel: simple). Viene de la ficha P.7 (§7, trampas).

## 1. Objetivo y «Hecho cuando»

**Objetivo:** un `gamemolde.desktop` dentro del `.zip` de Linux, con el icono del programa.
**Hecho cuando:** `desktop-file-validate` no da errores, `empaquetar.sh` copia el `.desktop` y el icono a la carpeta del paquete, y el control negativo salta.

## 2. Nivel de modelo

**Simple.**

## 3. Archivos

- `pruebas/fase_7/gamemolde.desktop` (nuevo; es la plantilla, el único sitio con el nombre del programa).
- `pruebas/fase_7/empaquetar.sh`: copia el `.desktop` y `godot/app/icono.png` (ya existe, P.7) a la carpeta del paquete; el `.desktop` pasa a ser ejecutable.
- `README.md`: una línea en el paso de Linux.
- No se tocan: Godot, build, icono, exportación.

## 4. Diseño

- `Name=GameMolde` (nombre definitivo, D28), `Comment` en español, `Exec=./gamemolde.x86_64`, `Icon=/opt/gamemolde/icono.png` (el validador rechaza `Icon` relativo: es una ruta de ejemplo que el usuario cambia), `Type=Application`, `Categories=Graphics;3DGraphics;`, `Terminal=false`.
- **Límite:** la norma pide rutas absolutas en `Exec` e `Icon`; con rutas relativas, muchos escritorios solo lo lanzan si se abre desde la carpeta descomprimida. Si no sale el icono o no arranca: editar las dos líneas con la ruta completa, y marcar el archivo como ejecutable / «Permitir lanzar» (clic derecho).

## 5. Prueba

`desktop-file-validate`; control negativo: quitar `Type=` → debe fallar. `empaquetar.sh` necesita el build exportado (`build/linux/`): solo se comprueba de lectura que las líneas existen.

## 6. Juicio visual

Que el icono salga en el menú del escritorio: lo mira el usuario.
