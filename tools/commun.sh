# Ce que tools/jouer.sh et tools/fabriquer.sh font pareil : trouver Godot, installer
# Voxel Tools s'il manque, préparer le projet. Ne se lance pas : se lit, par
#   . "$(dirname "$0")/commun.sh"
# Écrit pour le bash de macOS (3.2) comme pour celui de Linux et Git Bash. Une
# variable suivie d'un accent ou de « … » s'écrit ${AINSI}.

# Un chemin donné par la personne, complet : à appeler avant de changer de dossier.
chemin_complet() {
	case "$1" in
		"" | /*) printf '%s' "$1" ;;
		[A-Za-z]:[/\\]*) printf '%s' "${1//\\//}" ;; # chemin complet de Windows, avec \ ou /
		*/*) printf '%s' "$PWD/$1" ;;
		*) printf '%s' "$1" ;; # un nom de programme, à chercher dans le PATH
	esac
}

# Met dans GODOT le programme à employer, ou s'arrête en disant quoi faire.
#   $1 : le script lancé, pour l'exemple de commande
trouver_godot() {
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
		echo "S'il est déjà là, dis où : GODOT=$where $1" >&2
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
}

# Voxel Tools à sa place, puis l'import du projet (sinon Godot ne voit pas les
# nouveaux fichiers).
preparer_projet() {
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
			echo "Voxel Tools est là mais ne se charge pas : supprime le dossier addons/zylann.voxel, puis relance $1." >&2
		fi
		echo "La préparation a échoué (tout est dans $log)." >&2
		exit 1
	fi
}
