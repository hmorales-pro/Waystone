#!/usr/bin/env bash
# Test réseau : un hôte et un client dans deux processus Godot sans affichage.
#   GODOT=/Applications/Godot.app/Contents/MacOS/Godot tools/run_net_test.sh
set -u
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
"$GODOT" --headless --editor --quit >/dev/null 2>&1

here="$PWD"
log_dir="$(mktemp -d)"
result=0

# Un scénario : l'hôte et le client, chacun dans son processus et son dossier du
# jeu. Garde leurs sorties, et l'échec de l'un ou de l'autre dans `result`.
# Les deux n'ont pas forcément le même affichage (`host_relief`, `client_relief` :
# 1, relief sans cubes ; 0, cubes) : rien n'en passe par le réseau, et chacun
# doit voir l'autre les pieds sur son propre sol.
#   scenario <nom> <rôles> <dossier de l'hôte> <dossier du client> [options…]
host_relief=1
client_relief=1
scenario() {
	local name="$1" roles="$2" host_dir="$3" client_dir="$4"
	shift 4
	"$GODOT" --headless --path "$host_dir" -s tests/net_peer.gd -- "--role=${roles}host" --profil=test_hote "--relief=$host_relief" "$@" >"$log_dir/$name (hôte).log" 2>&1 &
	local host_pid=$!
	# Le client vient quand l'hôte a préparé son monde (CLIENT_AWAITED de
	# tests/net_peer.gd), pas avant : plus ou moins long selon la machine.
	local waited=0
	until grep -qs "client attendu" "$log_dir/$name (hôte).log" || ! kill -0 $host_pid 2>/dev/null || [ $waited -ge 120 ]; do
		sleep 0.5
		waited=$((waited + 1))
	done
	"$GODOT" --headless --path "$client_dir" -s tests/net_peer.gd -- "--role=${roles}client" --profil=test_client "--relief=$client_relief" "$@" >"$log_dir/$name (client).log" 2>&1 || result=1
	wait $host_pid || result=1
}

# Une autre version du jeu, dans "$1" : celle-ci (liens vers ses dossiers) au
# protocole "$2", avec un message de plus, rangé avant tous les autres, sur Game
# (GameLink) et sur Game/Server (GameServer). Godot numérote les messages d'un
# nœud par ordre alphabétique : tous ceux de ces deux nœuds sont décalés.
other_version() {
	local dir="$1" entry
	mkdir "$dir"
	for entry in .godot *; do
		case "$entry" in
			core | server) cp -R "$entry" "$dir/" ;;
			*) ln -s "$here/$entry" "$dir/$entry" ;;
		esac
	done
	sed "s/^const PROTOCOL_VERSION := .*/const PROTOCOL_VERSION := $2/" core/constants.gd >"$dir/core/constants.gd"
	printf '\n\n@rpc("authority", "call_local", "reliable")\nfunc aaa_essai() -> void:\n\tpass\n' >>"$dir/core/game_link.gd"
	printf '\n\n@rpc("any_peer", "call_local", "reliable")\nfunc aaa_essai() -> void:\n\tpass\n' >>"$dir/server/game_server.gd"
}

# Le jeu en Balade ; jalon 10 : un monde en Voyage (corps du Passeur).
# Relief chez l'un, cubes chez l'autre, chacun son tour.
client_relief=0 scenario "1 Balade" "" . .
host_relief=0 scenario "2 Voyage" "voyage_" . .
# Jalon 11 : le radeau devenu maison, son passager, son retour à bord.
host_relief=1 client_relief=1 scenario "5 radeau" "raft_" . .
# Les énigmes des pierres, en Voyage : un invité arrivé au milieu les finit.
client_relief=0 scenario "6 énigmes" "riddle_" . .
client_relief=1
# Le dragon des cimes, dans un monde neuf : son réveil, puis sa ronde, vus de l'invité.
scenario "7 dragon" "dragon_" . .
# Le géant de mousse : une nuit, sa marche, son arrêt devant l'invité, son repos à l'aube.
scenario "8 géant" "giant_" . .
# La tortue-île : l'invité sur son dos, son saut, son retour pendant qu'elle nage.
client_relief=0 scenario "9 tortue" "tortue_" . .
client_relief=1

# Deux versions du jeu : chacune est l'hôte à son tour.
version="$(sed -n 's/^const PROTOCOL_VERSION := //p' core/constants.gd)"
next=$((version + 1))
other_version "$log_dir/autre" "$next"
scenario "3 hôte plus ancien" "version_" . "$log_dir/autre" "--hote=$version" "--invite=$next"
scenario "4 hôte plus récent" "version_" "$log_dir/autre" . "--hote=$next" "--invite=$version"
rm -r "$log_dir/autre"

for log in "$log_dir"/*.log; do
	echo "--- $(basename "$log" .log)"
	cat "$log"
done
if grep -qE "SCRIPT ERROR|^ERROR:" "$log_dir"/*.log; then
	echo "Erreur détectée dans la sortie de Godot." >&2
	exit 1
fi
exit $result
