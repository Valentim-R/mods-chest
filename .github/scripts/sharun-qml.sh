#!/usr/bin/env bash
# [prism-fork] sharun + módulos QML da interface nova. Uso: sharun-qml.sh <pasta> [opções do sharun]
set -euo pipefail
dir="$1"
shift
qml="$(qmake -query QT_INSTALL_QML)"

# copia os módulos usados pela interface (launcher/qmlui/qml) para <pasta>/qml
mkdir -p "$dir/qml/QtQuick"
cp "$qml/QtQuick/qmldir" "$qml/QtQuick/plugins.qmltypes" "$qml/QtQuick/libqtquick2plugin.so" "$dir/qml/QtQuick/"
cp -r "$qml/QtQml" "$dir/qml/"
for m in Window Effects Shapes Layouts; do
    cp -r "$qml/QtQuick/$m" "$dir/qml/QtQuick/"
done

# os .so dos módulos entram na lista só para o sharun levar as bibliotecas de que eles dependem
mapfile -t qmlso < <(cd "$qml" && find QtQml QtQuick/Window QtQuick/Effects QtQuick/Shapes QtQuick/Layouts QtQuick/libqtquick2plugin.so -name '*.so' -printf "$qml/%p\n")

sharun lib4bin --with-hooks "$@" --dst-dir "$dir" "$dir"/bin/* "$QT_PLUGIN_PATH"/*/*.so "${qmlso[@]}"

echo 'QML_IMPORT_PATH=${SHARUN_DIR}/qml' >>"$dir/.env"
# o binário real roda de shared/bin e procura jars/regras em shared/share
ln -sfn ../share "$dir/shared/share"
