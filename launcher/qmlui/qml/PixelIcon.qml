// Ícone 16x16 do design system, ampliado sem borrar. Use size 16, 32 ou 48.
// name: arquivo em pixel/ sem ".png"; a versão branca termina em "-branco" (ex.: "filtros-branco").
import QtQuick

Image {
    property string name: ""
    property int size: 32
    width: size
    height: size
    source: name ? "qrc:/qmlui/pixel/" + name + ".png" : ""
    smooth: false
    mipmap: false
}
