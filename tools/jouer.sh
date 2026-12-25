#!/usr/bin/env bash
# Prépare le projet et lance le jeu : installe Voxel Tools s'il manque, importe
# (utile après chaque mise à jour : sinon Godot ne voit pas les nouveaux
# fichiers), puis démarre.
#   tools/jouer.sh                    jouer
#   tools/jouer.sh --qualite=basse    avec une option du jeu (voir README)
#   tools/jouer.sh --mesure           mesurer cet ordinateur, puis jouer (voir README)
#   tools/jouer.sh --essai-filon      essayer les filons, dans un monde neuf (voir README)
#   GODOT=/chemin/vers/godot tools/jouer.sh
# Sur Windows, dans Git Bash (il vient avec Git) :
#   GODOT="C:/Jeux/Godot_v4.8-stable_win64.exe" tools/jouer.sh
set -euo pipefail
GODOT="${GODOT:-}"
case "$GODOT" in
	/*) ;;
	[A-Za-z]:[/\\]*) GODOT="${GODOT//\\//}" ;; # chemin complet de Windows, avec \ ou /
	*/*) GODOT="$PWD/$GODOT" ;;
esac
cd "$(dirname "$0")/.."
[ -f project.godot ] || {
	echo "Lance ce script par son vrai chemin, dans le dossier du projet : tools/jouer.sh" >&2
	exit 1
}

if [ -z "$GODOT" ]; then
	for g in /Applications/Godot.app/Contents/MacOS/Godot "$HOME/Applications/Godot.app/Contents/MacOS/Godot" \
		"$(command -v godot || true)" "$(command -v godot4 || true)"; do
		if [ -n "$g" ] && [ -x "$g" ]; then
			GODOT="$g"
			break
		fi
	done
fi
if [ -z "$GODOT" ]; then
	where="/chemin/vers/godot"
	case "$(uname -s)" in
		Darwin) how="Pour l'installer : brew install --cask godot" ;;
		MINGW* | MSYS* | CYGWIN*)
			how="Pour l'installer : winget install GodotEngine.GodotEngine, puis ouvre un nouveau Git Bash. Ou télécharge-le sur godotengine.org."
			where='"C:/Jeux/Godot_v4.8-stable_win64.exe"'
			;;
		*) how="Pour l'installer : godotengine.org, ou les paquets de ton système." ;;
	esac
	echo "Godot est introuvable. $how" >&2
	echo "S'il est déjà là, dis où : GODOT=$where tools/jouer.sh" >&2
	exit 1
fi

# Le dossier Godot.app lui-même : le programme est dedans.
if [ -d "$GODOT/Contents/MacOS" ]; then
	GODOT="$GODOT/Contents/MacOS/Godot"
fi
if [ -d "$GODOT" ] || ! command -v "$GODOT" >/dev/null 2>&1; then
	echo "Godot n'est pas ici : $GODOT" >&2
	exit 1
fi

[ -e addons/zylann.voxel/voxel.gdextension ] || tools/installer_voxel.sh
# macOS bloque les bibliothèques téléchargées par un navigateur.
if [ "$(uname -s)" = Darwin ]; then
	xattr -dr com.apple.quarantine addons/zylann.voxel 2>/dev/null || true
fi

echo "Préparation du projet…"
mkdir -p .godot
log=".godot/import.log"
if ! "$GODOT" --headless --path . --import >"$log" 2>&1 || grep -q "SCRIPT ERROR" "$log"; then
	grep -E "ERROR|dlopen|dynamic library" "$log" | head -n 15 >&2 || true
	if grep -qi "dynamic library" "$log"; then
		echo "Voxel Tools est là mais ne se charge pas : supprime le dossier addons/zylann.voxel, puis relance tools/jouer.sh." >&2
	fi
	echo "La préparation a échoué (tout est dans $log)." >&2
	exit 1
fi

exec "$GODOT" --path . -- "$@"
