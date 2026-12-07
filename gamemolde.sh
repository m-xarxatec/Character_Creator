#!/bin/bash
# F44: abre GameMolde desde la terminal (alias «gamemolde» en ~/.bashrc). Sin límite de tiempo ni de memoria.
# Uso: gamemolde   (o ./gamemolde.sh desde la raíz del repositorio)
cd "$(dirname "$(readlink -f "$0")")" && exec godot --path godot "$@"
