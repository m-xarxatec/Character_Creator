#!/bin/bash
# Batería de pruebas de GameMolde: lanza una detrás de otra, con sus argumentos y su límite de tiempo.
# Uso: pruebas/bateria.sh <carpeta de logs> [filtro]
#   Guarda <carpeta>/<prueba>.log por prueba y <carpeta>/RESUMEN.txt (OK / FALLO / TIEMPO por prueba).
#   [filtro]: solo las pruebas cuya ruta contiene ese texto (p. ej. "fase_2" o "probar_glb").
# Descubre pruebas/fase_*/probar_*.py (Blender, 600 s) y pruebas/godot/probar_*.gd (Godot sin ventana, 120 s).
# Excepciones (argumentos y tiempo propios) en las funciones args_godot y limite_blender.
# Se genera solo (si falta): cara_anime.json.
# Antes de las pruebas de glb/normales hacen falta las salidas de probar_exportar.gd y probar_normales_cara.gd.
# probar_retarget va por pruebas/fase_5/probar_overwrite_axis.sh y usa los .glb de probar_exportar y probar_ejes_perfil.
# Con ventana (al final): probar_cara_anime y probar_animacion (copia al_azar.glb de probar_exportar como _anim.glb).
# Pasa si no sale «FALLO» ni «ERROR de script» y acaba con código 0 (o dice «TODO BIEN»).
# Medidas (2026-12-10): probar_formas_propias 246 s (OK); probar_exportar_datos 1086 s (límite propio de 1500 s).
raiz=$(cd "$(dirname "$0")/.." && pwd)
logs=${1:?uso: pruebas/bateria.sh <carpeta de logs> [filtro]}
filtro=${2:-}
mkdir -p "$logs" && logs=$(cd "$logs" && pwd)
cd "$raiz" || exit 1
: > "$logs/RESUMEN.txt"

# Pruebas de Godot con argumentos propios: imprime "tiempo|ventana(0/1)|argumentos" (vacío = por defecto)
args_godot() {
  case "$1" in
    probar_glb) echo "120|0|-- $raiz/pruebas/fase_3/salida/t" ;;
    probar_normales_leidas) echo "120|0|-- ../fase_3/salida/normales/cara.glb" ;;
  esac
}
limite_blender() { case "$1" in */probar_exportar_datos.py) echo 1500 ;; *) echo 600 ;; esac; }

# La maqueta cara_anime.json la leen probar_formas_cara.py y probar_cara_anime.gd: se genera antes (6 s)
if [ ! -f pruebas/fase_3/salida/cara_anime/cara_anime.json ]; then
  (ulimit -v 4000000; timeout 300 blender -b -P blender/cara_anime.py -- pruebas/fase_3/salida/cara_anime/cara_anime.json > "$logs/_preparar_cara_anime.log" 2>&1)
fi

total=0; malas=0
anotar() {  # nombre código segundos
  local estado=OK
  if [ "$2" = 124 ]; then estado=TIEMPO
  elif [ "$2" != 0 ] || grep -qE 'FALLO|SCRIPT ERROR' "$logs/$1.log"; then estado=FALLO; fi
  [ "$estado" != OK ] && malas=$((malas+1))
  total=$((total+1))
  printf '%-7s %-45s %4ss\n' "$estado" "$1" "$3" >> "$logs/RESUMEN.txt"
}
correr() {  # nombre tiempo comando...
  local n=$1 t=$2; shift 2
  local ini=$(date +%s)
  (ulimit -v ${MEM:-4000000}; timeout "$t" "$@" > "$logs/$n.log" 2>&1); local rc=$?
  anotar "$n" $rc $(( $(date +%s) - ini ))
}

for f in pruebas/fase_*/probar_*.py; do
  [[ -n $filtro && $f != *$filtro* ]] && continue
  correr "blender_$(basename "$(dirname "$f")")_$(basename "$f" .py)" "$(limite_blender "$f")" blender -b -P "$f"
done
for f in pruebas/godot/probar_*.gd; do
  [[ -n $filtro && $f != *$filtro* ]] && continue
  n=$(basename "$f" .gd)
  [ "$n" = probar_importado ] && continue   # lo lanza probar_importador.sh
  [ "$n" = probar_cara_anime ] && continue  # necesita ventana: va en la parte con ventana, al final
  [ "$n" = probar_animacion ] && continue   # necesita ventana y un .glb: va en la parte con ventana, al final
  if [ "$n" = probar_retarget ]; then       # sola no encuentra t_con.glb (inf°): la lanza su .sh, tras exportar y ejes_perfil
    correr probar_retarget 1300 sh pruebas/fase_5/probar_overwrite_axis.sh; continue
  fi
  IFS='|' read -r t v a < <(args_godot "$n"); t=${t:-120}
  # shellcheck disable=SC2086
  correr "$n" "$t" godot --headless --path pruebas/godot -s "$n.gd" $a
done
# Pruebas con ventana (DISPLAY=:1, 8 GB): el driver reserva ~3,5 GB. Miran «free -m» antes si hay otra prueba larga.
if [[ -z $filtro || probar_cara_anime == *$filtro* ]]; then
  MEM=8000000 DISPLAY=:1 correr probar_cara_anime 600 godot --path pruebas/godot -s probar_cara_anime.gd
fi
if [[ -z $filtro || probar_animacion == *$filtro* ]]; then
  # Su .glb sale de probar_exportar.gd (corre antes, arriba). Se copia a pruebas/godot, se importa y se borra al acabar.
  cp pruebas/fase_3/salida/t/al_azar.glb pruebas/godot/_anim.glb 2>/dev/null
  (ulimit -v 4000000; timeout 120 godot --headless --path pruebas/godot --import > "$logs/_importar_animacion.log" 2>&1)
  MEM=8000000 DISPLAY=:1 correr probar_animacion 120 godot --path pruebas/godot -s probar_animacion.gd -- _anim.glb _anim
  rm -f pruebas/godot/_anim*  # el .glb y lo que el importador extrae (texturas)
fi
if [[ -z $filtro || probar_importador == *$filtro* ]]; then
  correr probar_importador 400 sh pruebas/fase_3/probar_importador.sh
fi
echo "TOTAL $total pruebas, $malas sin pasar" >> "$logs/RESUMEN.txt"
cat "$logs/RESUMEN.txt"
