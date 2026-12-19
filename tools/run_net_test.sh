#!/usr/bin/env bash
# Test réseau : un hôte et un client dans deux processus Godot sans affichage.
#   GODOT=/Applications/Godot.app/Contents/MacOS/Godot tools/run_net_test.sh
set -u
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
"$GODOT" --headless --editor --quit >/dev/null 2>&1

log_dir="$(mktemp -d)"
"$GODOT" --headless --path . -s tests/net_peer.gd -- --role=host --profil=test_hote >"$log_dir/host.log" 2>&1 &
host_pid=$!
sleep 2
"$GODOT" --headless --path . -s tests/net_peer.gd -- --role=client --profil=test_client >"$log_dir/client.log" 2>&1
client_code=$?
wait $host_pid
host_code=$?

echo "--- hôte";   cat "$log_dir/host.log"
echo "--- client"; cat "$log_dir/client.log"
if grep -qE "SCRIPT ERROR|^ERROR:" "$log_dir/host.log" "$log_dir/client.log"; then
	echo "Erreur détectée dans la sortie de Godot." >&2
	exit 1
fi
[ $host_code -eq 0 ] && [ $client_code -eq 0 ]
