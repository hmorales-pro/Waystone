#!/usr/bin/env bash
# Lance les tests automatiques sans affichage.
# Échoue si un test échoue OU si Godot affiche une erreur de script.
#   GODOT=/Applications/Godot.app/Contents/MacOS/Godot tools/run_tests.sh
set -u
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"

# Importe le projet (génère .godot/ au premier lancement).
"$GODOT" --headless --editor --quit >/dev/null 2>&1

out="$("$GODOT" --headless --path . -s tests/run_tests.gd 2>&1)"
code=$?
echo "$out"

if echo "$out" | grep -qE "SCRIPT ERROR|Parse Error|Compile Error"; then
	echo "Erreur de script détectée dans la sortie de Godot." >&2
	exit 1
fi
exit $code
