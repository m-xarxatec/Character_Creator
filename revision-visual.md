# Revisión visual pendiente

Lo que tengo que mirar yo en el editor. Cuando lo revise, marco la casilla.

Abrir el editor: `(ulimit -v 8000000; timeout 900 godot --path godot)`

## F4 — Taller: borrar, exportar y avisar al salir

- [ ] El botón **Eliminar** debajo de la lista de piezas: ¿se ve bien y en su sitio?
- [ ] Al pulsar Eliminar sale una ventana que pregunta antes de borrar.
- [ ] Si borro la pieza que tengo abierta, se queda en pantalla como pieza nueva. ¿Me parece bien así?
- [ ] **Exportar**: sale la ventana para elegir dónde guardar el `.glb`, y al terminar pone «Exportada: …» a la derecha.
- [ ] Cambio algo en el Taller y abro otra pieza: me avisa de que no he guardado.
- [ ] Cambio algo en el Taller y cierro el programa: me avisa antes de cerrar.
- [ ] Todo lo anterior, en tema claro y en tema oscuro.

## F5 — Medidas en cm

- [ ] En la barra de abajo, junto a la altura y las cabezas, aparece «envergadura … cm · pierna … cm · hombros … cm». ¿Se lee bien y cabe sin cortarse?
- [ ] Muevo el deslizador de Altura, el de brazos, el de piernas y el de hombros: los números cambian al soltarlos.
- [ ] Las cifras me parecen razonables para el personaje (la envergadura es parecida a la altura).
- [ ] Todo lo anterior, en tema claro y en tema oscuro.

## F6 — Aleatorio con candados

- [ ] En la pestaña **Zonas** (panel izquierdo), cada zona tiene una casilla «Fijar» a la derecha y, bajo la lista, un deslizador «Atrevimiento» y el botón «Repetir tirada». ¿Se ven bien y caben sin cortarse?
- [ ] Marco «Fijar» en Brazos y pulso Aleatorio (pestaña Género): los brazos se quedan como estaban y el resto cambia.
- [ ] Bajo el Atrevimiento a casi 0 y pulso Aleatorio: casi no cambia nada; con el deslizador a tope, el cambio es grande.
- [ ] Pulso Aleatorio, toco algo a mano y pulso «Repetir tirada»: vuelve la misma tirada de antes. Al principio el botón está apagado.
- [ ] Todo lo anterior, en tema claro y en tema oscuro.
- Decisiones mías para confirmar: puse los candados y el atrevimiento en la pestaña Zonas (no en Género, donde está el botón Aleatorio) y no hay candado en la cara ni en las zonas que el azar ya no toca.

## F7 — Autoguardado

- [ ] Cambio algo del personaje (por ejemplo la altura), espero unos 2 minutos y cierro el programa **a la fuerza** (matando el proceso, no con la X). Al volver a abrirlo sale «¿Recuperar el personaje sin guardar?» con Recuperar y Descartar.
- [ ] Con Recuperar vuelve el personaje como estaba, sin nombre de archivo y con el punto de «cambios sin guardar». Con Descartar empiezo de cero y la pregunta no vuelve a salir.
- [ ] Si cierro con la X de forma normal (guardando o con «Salir sin guardar»), al abrir no pregunta nada.
- [ ] Las copias quedan en su propia carpeta, separada de proyectos y exportaciones: en Linux `~/.local/share/godot/app_userdata/<nombre del programa>/autoguardado/`; en Windows `%APPDATA%\Godot\app_userdata\<nombre del programa>\autoguardado\`. Solo hay un archivo, `autoguardado.gmolde`.

## F8 — Código de personaje

- [ ] En la barra de arriba, justo después de «Guardar…», hay dos botones nuevos: «Copiar código» y «Pegar código». Se ven bien en tema claro y en oscuro.
- [ ] Cambio el personaje (altura, músculo, una pieza con color) y pulso «Copiar código»: sale un aviso con la cantidad de caracteres. Lo pego en un bloc de notas: es una línea corta que empieza por GM1:.
- [ ] Cambio muchas cosas del personaje y pulso «Pegar código»: sale «¿Sustituir el personaje actual por el del código?». Con Cancelar no cambia nada; con Sustituir vuelve el personaje de cuando copié (mismos deslizadores, misma pieza y color), sin nombre y con el punto de «cambios sin guardar».
- [ ] Copio algo cualquiera (una frase) y pulso «Pegar código»: sale un aviso claro de que no es un código, sin preguntar, y el personaje no cambia.
