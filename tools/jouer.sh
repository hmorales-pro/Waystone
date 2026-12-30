#!/usr/bin/env bash
# Prépare le projet et lance le jeu : installe Voxel Tools s'il manque, importe
# (utile après chaque mise à jour : sinon Godot ne voit pas les nouveaux
# fichiers), puis démarre.
#   tools/jouer.sh                    jouer
#   tools/jouer.sh --qualite=basse    avec une option du jeu (voir README)
#   tools/jouer.sh --mesure           mesurer cet ordinateur, puis jouer (voir README)
#   tools/jouer.sh --essai-filon      essayer les filons, dans un monde neuf (voir README)
#   tools/jouer.sh --essai-passages   essayer les pierres de passage, dans un monde neuf (voir README)
#   tools/jouer.sh --essai-dragon     voir le dragon se réveiller, dans un monde neuf (voir README)
#   tools/jouer.sh --essai-geant      attendre le géant de mousse en forêt, la nuit (voir README)
#   tools/jouer.sh --essai-tortue     chercher la tortue-île, son radeau à côté de soi (voir README)
#   GODOT=/chemin/vers/godot tools/jouer.sh
# Sur Windows, dans Git Bash (il vient avec Git) :
#   GODOT="C:/Jeux/Godot_v4.8-stable_win64.exe" tools/jouer.sh
set -euo pipefail
[ -f "$(dirname "$0")/commun.sh" ] || {
	echo "Lance ce script par son vrai chemin, dans le dossier du projet : tools/jouer.sh" >&2
	exit 1
}
. "$(dirname "$0")/commun.sh"
GODOT="$(chemin_complet "${GODOT:-}")"
cd "$(dirname "$0")/.."

trouver_godot tools/jouer.sh
preparer_projet tools/jouer.sh

exec "$GODOT" --path . -- "$@"
