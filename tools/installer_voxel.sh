#!/usr/bin/env bash
# Installe Voxel Tools (module natif, non versionné) dans addons/zylann.voxel.
#   tools/installer_voxel.sh                 télécharge la version publiée
#   tools/installer_voxel.sh chemin/du.zip   prend une archive déjà téléchargée
#                                            (ou son dossier, déjà dépaqueté)
# N'efface ni ne remplace jamais un dossier déjà en place.
# Écrit pour le bash de macOS (3.2) comme pour celui de Linux. Une variable
# suivie d'un accent ou de « … » s'écrit ${AINSI} : le bash de macOS prend
# sinon ce caractère pour la suite du nom.
set -euo pipefail
zip="${1:-}"
case "$zip" in
	"" | /*) ;;
	[A-Za-z]:[/\\]*) zip="${zip//\\//}" ;; # chemin complet de Windows, avec \ ou /
	*) zip="$PWD/$zip" ;;
esac
cd "$(dirname "$0")/.."
[ -f project.godot ] || {
	echo "Lance ce script par son vrai chemin, dans le dossier du projet : tools/installer_voxel.sh" >&2
	exit 1
}

VERSION="${VOXEL_VERSION:-v1.7x}"
REPO="Zylann/godot_voxel"
PAGE="https://github.com/$REPO/releases/tag/$VERSION"
DEST="addons/zylann.voxel"

fail() {
	echo "$1" >&2
	echo "À la main : télécharge le .zip de $PAGE puis lance : tools/installer_voxel.sh suivi du chemin du .zip (ou de son dossier, s'il s'est ouvert tout seul)." >&2
	exit 1
}

if [ -e "$DEST/voxel.gdextension" ]; then
	echo "Voxel Tools est déjà installé ($DEST)."
	exit 0
fi
if [ -e "$DEST" ]; then
	echo "Le dossier $DEST existe mais il est incomplet : supprime-le, puis relance." >&2
	exit 1
fi

case "$(uname -s)" in
	Darwin) wanted="*macos.editor*" ;;
	Linux) case "$(uname -m)" in
		aarch64 | arm64) wanted="*linux.editor.arm64*" ;;
		*) wanted="*linux.editor.x86_64*" ;;
		esac ;;
	*) wanted="*windows.editor*" ;;
esac

# Sur le même disque que le projet : le déplacement final est un simple
# changement de nom, jamais une copie coupée au milieu. Godot et Git ignorent
# .godot/.
mkdir -p .godot
work="$(mktemp -d .godot/voxel.XXXXXX)"
trap 'rm -rf "${work:?}"' EXIT

if [ -z "$zip" ]; then
	echo "Recherche de Voxel Tools ${VERSION}…"
	url="$(curl -fsSL "https://api.github.com/repos/$REPO/releases/tags/$VERSION" \
		| grep -o 'https://[^"]*/releases/download/[^"]*\.zip' | head -n 1 || true)"
	[ -n "$url" ] || fail "Lien de téléchargement introuvable."
	echo "Téléchargement : $url"
	zip="$work/voxel.zip"
	curl -fL --progress-bar -o "$zip" "$url" || fail "Le téléchargement a échoué."
fi
if [ -d "$zip" ]; then
	contents="$zip"
else
	[ -f "$zip" ] || fail "Archive introuvable : $zip"
	contents="$work/contenu"
	unzip -q -o "$zip" -d "$contents" || fail "Archive illisible : $zip"
fi
found="$(find "$contents" -type f -name voxel.gdextension -path '*zylann.voxel*' ! -path '*__MACOSX*' | head -n 1)"
[ -n "$found" ] || fail "L'archive ne contient pas addons/zylann.voxel."
src="$(dirname "$found")"
[ -n "$(find "$src/bin" -name "$wanted" 2>/dev/null | head -n 1)" ] \
	|| fail "L'archive n'a pas de bibliothèque pour cette machine ($wanted)."

mkdir -p addons
cp -R "$src" "$work/zylann.voxel"
# macOS bloque les bibliothèques téléchargées par un navigateur.
if [ "$(uname -s)" = Darwin ]; then
	xattr -dr com.apple.quarantine "$work/zylann.voxel" 2>/dev/null || true
fi
mv "$work/zylann.voxel" "$DEST"
echo "Voxel Tools est installé dans $DEST."
