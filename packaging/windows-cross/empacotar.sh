#!/usr/bin/env bash
# Monta a pasta portátil do Mod's Chest pra Windows a partir do build cruzado e gera ModsChest-windows.zip.
# Uso: ~/Projetos/andamento/prism-fork/windows/scripts/empacotar.sh
set -euo pipefail
W="$(cd "$(dirname "$0")/.." && pwd)"
SYS="$W/sysroot/ucrt64"
OUT="$W/ModsChest"
ZIP="$W/../entrega/windows/ModsChest-windows.zip"
mkdir -p "$(dirname "$ZIP")"
rm -rf "$OUT" && mkdir -p "$OUT"
cmake --install "$W/build" --prefix "$OUT" --component Runtime > /dev/null
cmake --install "$W/build" --prefix "$OUT" --component Unspecified > /dev/null

# plugins do Qt (janela, imagens, ícones svg, TLS, rede)
mkdir -p "$OUT/plugins"
for d in platforms imageformats iconengines tls networkinformation styles generic; do
  [ -d "$SYS/share/qt6/plugins/$d" ] && cp -r "$SYS/share/qt6/plugins/$d" "$OUT/plugins/"
done
# módulos QML usados pela interface nova (QtQuick, Window, Effects + base QtQml); sem Controls/Dialogs
mkdir -p "$OUT/qml/QtQuick"
cp -r "$SYS/share/qt6/qml/QtQml" "$OUT/qml/"
cp "$SYS/share/qt6/qml/QtQuick/"{qmldir,qtquick2plugin.dll,plugins.qmltypes} "$OUT/qml/QtQuick/" 2>/dev/null || true
cp -r "$SYS/share/qt6/qml/QtQuick/"{Window,Effects,Shapes,Layouts} "$OUT/qml/QtQuick/"
cat > "$OUT/qt.conf" <<'CONF'
[Paths]
Prefix=.
Plugins=plugins
QmlImports=qml
CONF
# portátil: dados ficam na própria pasta (não mistura com Prism instalado no PC do amigo)
touch "$OUT/portable.txt"

# runtime do GCC: o mais novo (do MinGW do sistema, GCC 16) serve pro nosso exe e pro Qt do MSYS2
for f in libstdc++-6.dll libgcc_s_seh-1.dll libwinpthread-1.dll; do cp /usr/x86_64-w64-mingw32/bin/$f "$OUT/"; done

# dependências: segue as DLLs importadas (objdump) e copia as que existem no sysroot
declare -A done
queue=( $(find "$OUT" -iname '*.exe' -o -iname '*.dll') )
while [ ${#queue[@]} -gt 0 ]; do
  f="${queue[0]}"; queue=("${queue[@]:1}")
  for dll in $(x86_64-w64-mingw32-objdump -p "$f" 2>/dev/null | awk '/DLL Name:/{print $3}'); do
    key="${dll,,}"
    [ -n "${done[$key]:-}" ] && continue
    done[$key]=1
    [ -e "$OUT/$dll" ] && { queue+=("$OUT/$dll"); continue; }
    src=$(find "$SYS/bin" -maxdepth 1 -iname "$dll" | head -1)
    if [ -n "$src" ]; then cp "$src" "$OUT/"; queue+=("$OUT/$(basename "$src")"); fi
  done
done
x86_64-w64-mingw32-strip --strip-unneeded "$OUT"/*.exe 2>/dev/null || true
rm -f "$ZIP"
(cd "$W" && bsdtar --options zip:compression-level=9 -a -cf "$ZIP" ModsChest)
du -sh "$OUT" "$ZIP"
