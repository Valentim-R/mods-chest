#!/usr/bin/env bash
# Monta o AppImage do Mod's Chest a partir do build/ (mesmo método do CI do Prism: sharun embute TODAS as bibliotecas,
# inclusive a glibc, então roda em distros antigas). Ferramentas oficiais em ~/Projetos/andamento/prism-fork/ferramentas (sharun, mkappimage).
# Uso: montar-appimage.sh [build_dir] [saída.AppImage]
set -euo pipefail
P="$HOME/Projetos/andamento/prism-fork"
BUILD="${1:-$P/build}"
OUT="${2:-$P/entrega/linux/ModsChest-x86_64.AppImage}"
T="$P/ferramentas"
W="$P/entrega/trabalho"
A="$W/AppDir"
Q=/usr/lib/qt6
APPID=io.github.modschest.ModsChest

rm -rf "$A" && mkdir -p "$A"
cmake --install "$BUILD" --prefix "$A" > /dev/null

# plugins do Qt que o app usa (sem temas do KDE/GTK nem o qtengine do sistema, que puxariam bibliotecas do desktop)
plugins=()
for p in platforms/libqxcb.so platforms/libqwayland.so platforms/libqoffscreen.so \
         xcbglintegrations/*.so wayland-decoration-client/*.so wayland-graphics-integration-client/*.so wayland-shell-integration/*.so \
         imageformats/*.so iconengines/libqsvgicon.so tls/libqopensslbackend.so tls/libqcertonlybackend.so \
         networkinformation/*.so platforminputcontexts/libcomposeplatforminputcontextplugin.so platforminputcontexts/libibusplatforminputcontextplugin.so \
         platformthemes/libqxdgdesktopportal.so generic/*.so; do
  for f in $Q/plugins/$p; do [ -f "$f" ] && plugins+=("$f"); done
done
# módulos QML usados pela interface nova
qmlmods=(QtQml QtQuick/Window QtQuick/Effects QtQuick/Shapes QtQuick/Layouts)
qmlso=( $Q/qml/QtQuick/libqtquick2plugin.so )
for m in "${qmlmods[@]}"; do while IFS= read -r f; do qmlso+=("$f"); done < <(find "$Q/qml/$m" -name '*.so'); done

"$T/sharun" lib4bin --hard-links --with-hooks --strip --quiet-mode --dst-dir "$A" "$A"/bin/* "${plugins[@]}" "${qmlso[@]}"

# arquivos QML (qmldir/qmltypes) ao lado dos .so que o sharun copiou
QD="$A/shared/lib/qt6/qml"
mkdir -p "$QD/QtQuick"
cp "$Q/qml/QtQuick/"{qmldir,plugins.qmltypes} "$QD/QtQuick/" 2>/dev/null || true
for m in "${qmlmods[@]}"; do
  (cd "$Q/qml" && find "$m" -type f ! -name '*.so' -exec install -D -m644 {} "$QD/{}" \;)
done

# gamemode não é portátil pelo DBus (igual ao Prism)
find "$A" -name '*gamemode*' -exec rm -f {} +
cat > "$A/.env" <<ENV
QML_IMPORT_PATH=\${SHARUN_DIR}/shared/lib/qt6/qml
QML2_IMPORT_PATH=\${SHARUN_DIR}/shared/lib/qt6/qml
QT_QPA_PLATFORMTHEME=xdgdesktopportal
ENV

ln -sf share/applications/$APPID.desktop "$A/$APPID.desktop"
ln -sf share/icons/hicolor/256x256/apps/$APPID.png "$A/$APPID.png"
ln -sf $APPID.png "$A/.DirIcon"
ln -sf $APPID.metainfo.xml "$A/share/metainfo/$APPID.appdata.xml"
# o binário real roda de shared/bin, então o Prism procura jars/regras em shared/share: aponta pro share do AppDir
ln -sfn ../share "$A/shared/share"
mv "$A/sharun" "$A/AppRun"
chmod 0755 "$A"

mkdir -p "$(dirname "$OUT")"
rm -f "$OUT"
(cd "$W" && ARCH=x86_64 VERSION=1.0 "$T/mkappimage" "$A" "$OUT" > "$W/mkappimage.log" 2>&1) || { tail -20 "$W/mkappimage.log"; exit 1; }
ls -la "$OUT"
