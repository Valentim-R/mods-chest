// Ícone 16x16 do design system, ampliado sem borrar. Use size 16, 32 ou 48.
// name: arquivo em pixel/ sem ".png"; a versão branca termina em "-branco" (ex.: "filtros-branco").
import QtQuick

Image {
    property string name: ""
    property int size: 32
    property color tint: "transparent"
    width: size
    height: size
    source: !name ? "" : tint.a === 0 || Qt.colorEqual(tint, "white") ? "qrc:/qmlui/pixel/" + name + ".png"
           : "image://tintedicon/" + tint.toString().slice(1) + "/" + name
    smooth: false
    mipmap: false
}
