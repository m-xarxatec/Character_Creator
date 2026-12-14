# IB.2 — Registro de herramientas, barra y panel (interface)

> Ficha del 2026-12-13 (nivel: fuerte). **Hecha el 2026-12-13** (falta revisión visual, al final de la tarea). Rama `interfaz-b`. Guía: `diseno/maqueta_v3.md` §1.3, §1.4, §2, §3.1, §3.2 y §5 Paso 2.

## 1. Objetivo y «Hecho cuando»

Las piezas de la interfaz B, aún sin montar en la ventana (eso es IB.3): una sola lista de herramientas, la barra de la izquierda y el panel de la derecha con secciones plegables.

Hecho cuando:
- `herramientas.gd` es la única lista (`TOOLS` con id, nombre, ayuda, atajo, icono, grupo, tipo, partes y plataformas; `TITLES` de cada sección). Orden de §3.2. Clave de sección: `herramienta/Parte/id`.
- Barra según §2: 56 px, botones 44, a 16 px, centrada, alto máximo vista − 144, desplazable sin barra visible, ▴/▾ de 180 px solo si no cabe, activa con `acento_suave` + `acento_texto`, separador entre grupos, etiqueta propia (nombre, ayuda, atajo) que nunca se sale de la ventana. Las de menú no cambian la activa.
- Panel según §2: 300 px, a 16 px y 72 px de arriba, alto según contenido (máx. vista − 144); cabecera con ↺, 🔍 y —; chips de partes; secciones (cabecera 36 px: ▸/▾, título, número) siempre cerradas al cambiar de herramienta, de parte o al desplegar; plegado = pastilla «Herramienta · Parte ▾». «Buscar» encuentra en todas las secciones y abre la del resultado.
- Lo de dentro de una sección es un Control del almacén (de los paneles, IB.4): al abrir se mueve dentro y al cerrar vuelve, así cada control vive en un solo sitio con sus señales y su Deshacer.
- Fila de deslizador compacta (30 px, nombre 84 px ≤ 12 letras, número editable, ↺ solo al pasar el ratón; nombre largo, tipo y extremos en la ayuda), con la misma API pública.
- Atajos de §4.4 en `commands_dialog.gd`.

## 2. Archivos

Crear: `godot/app/herramientas.gd`, `barra_herramientas.gd`, `panel_herramienta.gd`, `seccion_plegable.gd`; iconos `tema/iconos/{pose,taller,materiales,ver,extras,menu,arriba,abajo,cerrar}.svg` (trazos de la maqueta §3.2, propios, MIT: no hace falta `CREDITOS.md`); `pruebas/godot/probar_barra_herramientas.gd`, `probar_panel_herramienta.gd`.

Modificar: `tema/tokens.gd` (medidas de §2), `tema/theme_builder.gd` (iconos y variaciones Flotante, PanelHerramienta, MenuFlotante, Etiqueta, BotonBarra, CabeceraSeccion, Pastilla, BotonFlotante), `slider_row.gd`, `commands_dialog.gd`, `pruebas/godot/probar_fila.gd` (los extremos, en la ayuda).

## 3. Prueba

`probar_barra_herramientas.gd`: registro (nombre ≤ 16, ayuda, icono, partes con título, atajos únicos y en Comandos; Android sin Taller); a 1440×900 sin flechas, a 1280×720 ▾ y al desplazar ▴; con 6 entradas falsas más no pasa del alto máximo; etiquetas dentro. Control negativo: sin el alto máximo → 2 FALLOS.

`probar_panel_herramienta.gd`: abrir dos y cambiar de parte, volver, plegar y desplegar, cambiar de herramienta → todo cerrado y lo de dentro en el almacén; medidas y alto máximo; fila ≤ 32 px; «tobillo» → Cuerpo › Piernas › Pies abierta. Control negativo: desplegar sin cerrar → FALLO.
