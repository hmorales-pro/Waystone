#!/usr/bin/env bash
# Plusieurs programmes Godot devant les mêmes mondes : course à la même prise, jeu tué
# net ou gelé, port repris, et chaque geste sur un monde coupé en route. À lancer sur
# chaque système (Mac, Windows dans Git Bash, Linux) si on touche à WorldHold, WorldGuard,
# WorldBackups, WorldShelf ou SafeFile. Rien n'y touche aux mondes du joueur.
#   tools/run_verrou_test.sh
#   tools/run_verrou_test.sh --fois=30 --seulement=coupures
#   GODOT=/Applications/Godot.app/Contents/MacOS/Godot tools/run_verrou_test.sh
set -u
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
"$GODOT" --headless --editor --quit >/dev/null 2>&1
exec "$GODOT" --headless --path . -s tests/world_peer.gd -- --role=juge "$@"
