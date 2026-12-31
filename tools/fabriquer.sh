#!/usr/bin/env bash
# Fabrique les versions à télécharger : elles s'ouvrent d'un double-clic, sans Godot
# ni commande. Une archive par système dans build/, et build/VERSION.txt, qui dit d'où
# elles viennent. On les fabrique toutes d'un Mac, d'un PC ou de Linux.
#   tools/fabriquer.sh                 les trois : mac, windows, linux
#   tools/fabriquer.sh mac windows     seulement celles-là
#   tools/fabriquer.sh --modeles       une fois par version de Godot : télécharge ses
#                                      modèles d'export (1,3 Go, vérifiés)
#   GODOT=/chemin/vers/godot tools/fabriquer.sh
# Le numéro de version vit dans project.godot (application/config/version).
# Ni signature payante d'Apple, ni certificat de Windows : la première ouverture
# demande une confirmation, expliquée dans le Lis-moi.txt de chaque archive.
set -euo pipefail
[ -f "$(dirname "$0")/commun.sh" ] || {
	echo "Lance ce script par son vrai chemin, dans le dossier du projet : tools/fabriquer.sh" >&2
	exit 1
}
. "$(dirname "$0")/commun.sh"
GODOT="$(chemin_complet "${GODOT:-}")"
cd "$(dirname "$0")/.."

fail() {
	echo "$1" >&2
	exit 1
}

models=no
systems=""
for option in "$@"; do
	case "$option" in
		--modeles) models=yes ;;
		mac | windows | linux) systems="$systems $option" ;;
		*) fail "Je ne connais pas « ${option} ». Exemples : tools/fabriquer.sh, tools/fabriquer.sh mac windows" ;;
	esac
done
[ -n "$systems" ] || systems="mac windows linux"

trouver_godot tools/fabriquer.sh

# « 4.8.stable.official.6b1d9928d » : les modèles vont dans le dossier « 4.8.stable ».
version_godot="$("$GODOT" --version 2>/dev/null | tr -d '\r' | tail -n 1 | sed -n 's/^\([0-9][0-9.]*\.[a-z][a-z0-9]*\).*/\1/p')"
[ -n "$version_godot" ] || fail "Ce Godot ne dit pas sa version : $GODOT"
case "$(uname -s)" in
	Darwin) templates="$HOME/Library/Application Support/Godot/export_templates/$version_godot" ;;
	MINGW* | MSYS* | CYGWIN*) templates="$(cygpath -u "$APPDATA")/Godot/export_templates/$version_godot" ;;
	*) templates="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/$version_godot" ;;
esac

# Le modèle de Godot et la bibliothèque de Voxel Tools que demande chaque système.
template_of() {
	case "$1" in
		mac) echo macos.zip ;;
		windows) echo windows_release_x86_64.exe ;;
		linux) echo linux_release.x86_64 ;;
	esac
}
library_of() {
	case "$1" in
		mac) echo libvoxel.macos.template_release.universal ;;
		windows) echo libvoxel.windows.template_release.x86_64.dll ;;
		linux) echo libvoxel.linux.template_release.x86_64.so ;;
	esac
}

# Télécharge les modèles d'export de cette version, compare leur empreinte à celle
# que Godot publie, et range les trois qui servent. Coupé en route, reprend là où il
# en était.
install_models() {
	tag="${version_godot%.*}-${version_godot##*.}"
	file="Godot_v${tag}_export_templates.tpz"
	from="https://github.com/godotengine/godot-builds/releases/download/$tag"
	mkdir -p .godot/modeles "$templates"
	echo "Téléchargement des modèles d'export de Godot ${tag} (1,3 Go)…"
	curl -fL -C - --progress-bar -o ".godot/modeles/$file" "$from/$file" \
		|| fail "Le téléchargement a échoué. Relance : tools/fabriquer.sh --modeles (il reprend où il en était)."
	curl -fsSL -o .godot/modeles/SHA512-SUMS.txt "$from/SHA512-SUMS.txt" || fail "L'empreinte des modèles ne se télécharge pas."
	wanted="$(sed -n "s/^\([0-9a-f]*\)  *${file}\$/\1/p" .godot/modeles/SHA512-SUMS.txt)"
	if command -v sha512sum >/dev/null 2>&1; then
		got="$(sha512sum ".godot/modeles/$file")"
	else
		got="$(shasum -a 512 ".godot/modeles/$file")"
	fi
	if [ -z "$wanted" ] || [ "${got%% *}" != "$wanted" ]; then
		rm -f ".godot/modeles/$file"
		fail "Les modèles téléchargés n'ont pas la bonne empreinte : je les ai jetés. Relance : tools/fabriquer.sh --modeles"
	fi
	for s in mac windows linux; do
		unzip -q -o -j ".godot/modeles/$file" "templates/$(template_of "$s")" -d "$templates" || fail "Les modèles ne s'ouvrent pas."
	done
	rm -f ".godot/modeles/$file"
	echo "Modèles rangés dans $templates"
}

if [ "$models" = yes ]; then
	install_models
fi

version="$(sed -n 's/^config\/version="\(.*\)"$/\1/p' project.godot | tr -d '\r')"
[ -n "$version" ] || fail "project.godot ne dit pas la version du jeu (application/config/version)."
for s in $systems; do
	[ -f "$templates/$(template_of "$s")" ] \
		|| fail "Il manque les modèles d'export de Godot ${version_godot}. Pour les télécharger (1,3 Go) : tools/fabriquer.sh --modeles"
done

preparer_projet tools/fabriquer.sh
for s in $systems; do
	[ -n "$(find addons/zylann.voxel/bin -type f -name "$(library_of "$s")" 2>/dev/null)" ] \
		|| fail "Voxel Tools n'a pas sa bibliothèque pour ${s} ($(library_of "$s")). Mets de côté le dossier addons/zylann.voxel, puis lance tools/installer_voxel.sh : l'archive publiée les a toutes."
done

commit="$(git rev-parse --short HEAD 2>/dev/null || echo inconnu)"
if [ -n "$(git status --porcelain 2>/dev/null)" ]; then
	commit="$commit et des changements pas enregistrés"
fi

# Sur le même disque que build/ : l'archive finie change seulement de nom.
work="$(mktemp -d .godot/fabriquer.XXXXXX)"
extension=addons/zylann.voxel/voxel.gdextension
put_back() {
	if [ -f "$work/voxel.gdextension" ]; then
		cp -p "$work/voxel.gdextension" "$extension"
		rm -f "$work/voxel.gdextension"
	fi
}
trap 'put_back; rm -rf "${work:?}"' EXIT

for s in $systems; do
	case "$s" in
		mac) preset=Mac ;;
		windows) preset=Windows ;;
		linux) preset=Linux ;;
	esac
	echo "Fabrication : ${s}…"
	mkdir -p "$work/$s"
	log=".godot/export_$s.log"
	# Pour le Mac, Voxel Tools nomme le fichier au fond de sa bibliothèque, et Godot le
	# copie sans le signer : le jeu n'a plus de signature valable, macOS le dirait
	# « endommagé ». Nommer son dossier suffit ; seulement le temps de cet export.
	if [ "$s" = mac ]; then
		"$GODOT" --headless --path . -s tools/modele_mac.gd -- "--modele=$templates/$(template_of mac)" >"$log" 2>&1 \
			|| fail "Le modèle du Mac ne se prépare pas (tout est dans $log)."
		cp -p "$extension" "$work/voxel.gdextension"
		sed 's#^\(macos\.release *= *"[^"]*\.framework\)/[^"]*"#\1"#' "$work/voxel.gdextension" >"$extension"
	fi
	if ! "$GODOT" --headless --path . --export-release "$preset" "$work/$s/Waystone.zip" >"$log" 2>&1 \
		|| [ ! -s "$work/$s/Waystone.zip" ] || grep -qE "SCRIPT ERROR|^ERROR:" "$log"; then
		grep -E "ERROR|WARNING" "$log" | head -n 15 >&2 || true
		fail "La version ${s} n'est pas sortie (tout est dans $log)."
	fi
	put_back
done

"$GODOT" --headless --path . -s tools/empaqueter.gd -- "--dossier=$work" "--version=$version ($commit)" >.godot/empaqueter.log 2>&1 || {
	grep -F "Le programme du Mac est coupé" .godot/empaqueter.log >&2 || true
	fail "Les textes joints ne s'ajoutent pas (tout est dans .godot/empaqueter.log)."
}

# Ce qui doit être dans chaque archive, et ce qui n'a rien à y faire. Les fichiers du
# jeu sont dans un seul bloc : leurs noms y sont écrits en clair (un octet qui suit un
# nom peut ressembler à une lettre).
for s in $systems; do
	archive="$work/$s/Waystone.zip"
	names="$(unzip -Z1 "$archive")" || fail "L'archive de la version ${s} est illisible."
	case "$s" in
		mac) pack="Waystone.app/Contents/Resources/Waystone.pck" ;;
		windows) pack="Waystone.exe" ;;
		linux) pack="Waystone" ;;
	esac
	for f in "$pack" "$(library_of "$s")" Lis-moi.txt Licences.txt; do
		printf '%s\n' "$names" | grep -qF "$f" || fail "Il manque $f dans la version ${s}."
	done
	unzip -p "$archive" "$pack" | LC_ALL=C tr -c '[:print:]' '\n' | LC_ALL=C grep -E '^[A-Za-z0-9_./-]*(content|client/polices|tests|tools|docs)/' >"$work/$s/dedans" || true
	for f in $(find content client/polices -name '*.json' -o -name '*.txt'); do
		grep -qF "$f" "$work/$s/dedans" || fail "$f n'est pas dans la version ${s} : vois include_filter dans export_presets.cfg."
	done
	if grep -qE '^(tests|tools|docs)/' "$work/$s/dedans"; then
		fail "La version ${s} contient des fichiers qui n'ont rien à y faire : $(grep -E '^(tests|tools|docs)/' "$work/$s/dedans" | head -n 3 | tr '\n' ' ')"
	fi
done

mkdir -p build
for s in $systems; do
	mv -f "$work/$s/Waystone.zip" "build/Waystone-$version-$s.zip"
done
{
	echo "Waystone $version"
	echo "commit : $commit"
	echo "fabriqué le : $(date '+%Y-%m-%d à %H:%M')"
	echo "Godot : $version_godot"
	for s in $systems; do
		echo "Waystone-$version-$s.zip"
	done
} >build/VERSION.txt
echo "Waystone $version ($commit) est dans build/ :"
for s in $systems; do
	du -h "build/Waystone-$version-$s.zip"
done
