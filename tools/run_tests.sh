#!/usr/bin/env bash
# Lance les tests automatiques sans affichage, en deux parts à la fois.
# Échoue si un test échoue OU si Godot affiche une erreur de script, dans une part
# ou dans l'autre.
#   tools/run_tests.sh
#   tools/run_tests.sh --une-part            tout d'un trait, dans l'ordre
#   tools/run_tests.sh --parts=3             trois à la fois (beaucoup de cœurs)
#   tools/run_tests.sh "--only=filons|carte" quelques tests, d'un trait
#   GODOT=/Applications/Godot.app/Contents/MacOS/Godot tools/run_tests.sh
# Le reste (--durees) passe à tests/run_tests.gd. Chaque part a son dossier
# de données : ni les sauvegardes ni le profil du joueur ne sont touchés.
set -u
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"

parts=2
options=()
for option in "$@"; do
	case "$option" in
		--une-part) parts=1 ;;
		--parts=*) parts="${option#--parts=}" ;;
		--only=*) parts=1; options+=("$option") ;;
		*) options+=("$option") ;;
	esac
done
case "$parts" in
	''|0*|*[!0-9]*) echo "--parts= : un nombre, 1 ou plus (sans zéro devant)." >&2; exit 1 ;;
esac

logs="$(mktemp -d "${TMPDIR:-/tmp}/waystone-tests.XXXXXX")"
# Arrêté en route : les Godot s'arrêtent aussi.
stop() {
	for f in "$logs"/*.pid; do
		[ -f "$f" ] && kill "$(cat "$f")" 2>/dev/null
	done
}
trap 'stop; rm -rf "$logs"' EXIT
trap 'exit 130' INT TERM

# Importe le projet (génère .godot/ au premier lancement).
"$GODOT" --headless --editor --quit >/dev/null 2>&1

# Joue la part $1 : sortie entière dans son journal, et à l'écran précédée de son
# numéro quand il y en a plusieurs. (${options[@]+…} : bash 3.2 de macOS.)
play() {
	{
		"$GODOT" --headless --log-file "$logs/$1.godot" --path . -s tests/run_tests.gd -- "--part=$1/$parts" "--donnees=$$-$1" \
			${options[@]+"${options[@]}"} 2>&1 &
		echo $! > "$logs/$1.pid"
		wait $!
		echo $? > "$logs/$1.code"
		rm -f "$logs/$1.pid"
	} | while IFS= read -r line || [ -n "$line" ]; do
		printf '%s\n' "$line" >> "$logs/$1.log"
		if [ "$parts" -gt 1 ]; then printf '[%s] %s\n' "$1" "$line"; else printf '%s\n' "$line"; fi
	done
}

for ((i = 1; i <= parts; i++)); do
	play "$i" &
done
wait

checks=0
failures=0
bad=0
for ((i = 1; i <= parts; i++)); do
	log="$logs/$i.log"
	where=""
	[ "$parts" -gt 1 ] && where=" (part $i)"
	if grep -qE "SCRIPT ERROR|Parse Error|Compile Error|^ERROR:" "$log" 2>/dev/null; then
		echo "Erreur détectée dans la sortie de Godot${where} :" >&2
		grep -E "SCRIPT ERROR|Parse Error|Compile Error|^ERROR:" "$log" | sort | uniq -c | head -5 >&2
		bad=1
	fi
	total="$(sed -n 's/^\([0-9][0-9]*\) vérifications, \([0-9][0-9]*\) échec(s).*/\1 \2/p' "$log" 2>/dev/null | tail -n 1)"
	if [ -z "$total" ]; then
		echo "Arrêt avant la fin${where}." >&2
		bad=1
	else
		checks=$((checks + ${total% *}))
		failures=$((failures + ${total#* }))
	fi
	[ "$(cat "$logs/$i.code" 2>/dev/null)" = "0" ] || bad=1
done
if [ "$parts" -gt 1 ]; then
	echo "TOTAL : ${checks} vérifications, ${failures} échec(s), en ${parts} parts, ${SECONDS} s"
	grep -hE "^    \[|^  ÉCHEC" "$logs"/*.log 2>/dev/null
fi
if [ "$checks" = 0 ] && [ "$bad" = 0 ]; then
	echo "Aucune vérification n'a tourné." >&2
	bad=1
fi
[ "$bad" = 0 ] || echo "Les tests ne passent pas." >&2
exit "$bad"
