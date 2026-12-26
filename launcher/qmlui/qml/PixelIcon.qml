// Ícone 16x16 do design system, ampliado sem borrar. Use size 16, 32 ou 48.
// name: arquivo em pixel/ sem ".png"; a versão branca termina em "-branco" (ex.: "filtros-branco").
import QtQuick

Image {
    property string name: ""
    property int size: 32
    property color tint: "transparent"
    // os ícones brancos acompanham o texto quando as cores vêm do sistema (que pode ser claro)
    readonly property color ink: tint.a === 0 && Theme.fromSystem && name.endsWith("-branco") ? Theme.c.onSurface : tint
    width: size
    height: size
    source: !name ? "" : ink.a === 0 || Qt.colorEqual(ink, "white") ? "qrc:/qmlui/pixel/" + name + ".png"
           : "image://tintedicon/" + ink.toString().slice(1) + "/" + name
    smooth: false
    mipmap: false
}
