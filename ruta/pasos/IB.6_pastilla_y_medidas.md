# IB.6 — Pastilla de vistas y botón de medidas (interface)

> Ficha del 2026-12-14 (nivel: simple). **Hecha el 2026-12-14** (falta revisión visual). Rama `interfaz-b`. Pedido del usuario tras revisar IB.5.

## 1. Objetivo y «Hecho cuando»

- La pastilla de abajo queda en «Vista: Frente ▾ | Animación: ninguna ▾ | ▶».
  - «Vista ▾» es un desplegable como el de Animación: Frente, ¾, Perfil, Espalda, Cara y, al final, Espejo y Girar (casillas que quedan abiertas al marcarlas).
  - El botón dice la vista elegida y «· espejo» o «girando» si están encendidos.
  - En el Taller solo ofrece Frente, ¾ y Perfil.
  - Los botones de `view_bar.gd` siguen (en el almacén): mueven la cámara y atienden a las teclas 1-4, M y P.
- El ▶ de Probar huesos es redondo (variación `BotonPastilla`) y cabe en la pastilla.
- «Medidas e informe»:
  - si su texto entero tocara la pastilla (8 px de margen), queda en un botón redondo con el icono de la regla, como ☰;
  - el texto pasa a la ayuda del botón;
  - vuelve a tener texto al agrandar la ventana.

## 2. Archivos

Modificar:
- `godot/app/main.gd`: `_fill_view_pill`, `_show_views`, `_on_view_chosen`, `_name_view`, `_pill_button` y `_pop_above`.
- `godot/app/capa_vista.gd`: `set_info` y `fit_info`.
- `godot/app/tema/theme_builder.gd`: `BotonPastilla` y el icono `medidas`.
- `pruebas/godot/probar_menus_b.gd`: `_check_pill`.
- `pruebas/godot/capturar_interfaz_b.gd`: captura de «Vista ▾».
- Referencia `pruebas/capturas/15.2/arbol_pc.txt`.

Crear:
- `godot/app/tema/iconos/medidas.svg` (propio, MIT).

## 3. Prueba

`probar_menus_b.gd` comprueba:
- las opciones de «Vista ▾» y que Espejo se enciende;
- el nombre del botón;
- el Taller con 3 vistas;
- el ▶ dentro de la pastilla;
- medidas con texto a 1280 px y en icono a 1000 px, sin tocar la pastilla.

Control negativo:
- `fit_info` sin plegar → falla «a 1000 px»;
- un ▶ de 60 px → falla «ninguna capa tapa».
