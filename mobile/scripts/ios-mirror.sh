#!/usr/bin/env bash
# iOS собирается на машинах GitHub в публичном зеркале ctmakc/freeboard-app (там macOS-минуты бесплатны).
# В зеркало уходит только mobile/ с собранной игрой (mobile/www) и два workflow: без исходников и секретов.
#   bash mobile/scripts/ios-mirror.sh                                      -> обновить зеркало; push сам соберёт IPA и прогонит симуляторы
#   gh workflow run ios-build.yml -R ctmakc/freeboard-app -f upload=true   -> собрать и загрузить в App Store Connect (нужна карточка)
set -euo pipefail
cd "$(git -C "$(dirname "$0")" rev-parse --show-toplevel)"
SRC_DIR=$PWD
MIRROR=${MIRROR:-ctmakc/freeboard-app}
[ -f mobile/www/index.html ] || { echo "нет mobile/www: сперва node mobile/scripts/sync-www.mjs"; exit 1; }
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
git archive HEAD mobile .github/workflows/ios-build.yml .github/workflows/ios-ui-check.yml | tar -x -C "$TMP"
rm -f "$TMP/mobile/scripts/sync-www.mjs" "$TMP/mobile/scripts/android-build.sh" "$TMP/mobile/store/tools/art.py" "$TMP/mobile/store/art/scene-tall.jpg"
cp -r mobile/www "$TMP/mobile/www"
printf 'node_modules/\n*.log\n' > "$TMP/mobile/.gitignore"
printf '# Freeboard\n\nApp shell of the game Freeboard (Android, iOS) with the built game inside.\n' > "$TMP/README.md"
SRC=$(git rev-parse --short HEAD)
cd "$TMP"
git init -q -b main
git remote add origin "https://github.com/$MIRROR.git"
if git fetch -q --depth 1 origin main 2>/dev/null; then git reset -q --soft FETCH_HEAD; fi
git add -A
git -c user.name="$(git -C "$SRC_DIR" config user.name)" -c user.email="$(git -C "$SRC_DIR" config user.email)" \
  commit -q -m "Freeboard app shell from freeboard@$SRC" || { echo "nothing to mirror"; exit 0; }
git push -q origin HEAD:main
echo "mirrored freeboard@$SRC -> $MIRROR"
