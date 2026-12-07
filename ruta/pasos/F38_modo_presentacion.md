# F38 — Modo presentación

> Ficha del 2026-12-07 (nivel: simple). Aprobada por el responsable. Solo la vista de la app; no toca el núcleo, la malla, los huesos, los presets ni la exportación.

## 1. Objetivo y «Hecho cuando»

**Objetivo:** que el personaje gire solo, despacio, en la vista (tecla P o chip «Girar»).
**Hecho cuando:** `probar_presentacion.gd` da TODO BIEN, `probar_camara.gd` sigue bien y el control negativo salta.

## 2. Nivel de modelo

**Simple.**

## 3. Archivos

- `godot/app/orbit_camera.gd`: `spinning`, `SPIN_SPEED`, tecla P, giro en `_process`; arrastrar (`rotate_by`) lo apaga.
- `godot/app/view_bar.gd`: chip «Girar» junto a «Espejo».
- Nuevo: `pruebas/godot/probar_presentacion.gd`. Documentos: listado, `PLAN.md`, `revision-visual.md`.

## 4. Diseño

- Apagado por defecto. Velocidad fija de 18°/s (una vuelta cada 20 s). No gira mientras una vista rápida está en curso.
- Frame, vistas rápidas y espejo no cambian.

## 5. Pruebas

Encendido, el yaw avanza con el tiempo; apagado, no; arrastrar lo apaga; tecla P lo alterna. Control: poner `SPIN_SPEED` a 0 a mano y comprobar que la prueba falla.
