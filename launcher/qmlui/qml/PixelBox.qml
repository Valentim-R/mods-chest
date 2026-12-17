// Caixa do tema Pixel: cantos retos "mordidos" em 1 bloco, luz em cima/esquerda e sombra embaixo/direita.
// Uso: PixelBox { fill: cor; selected: bool; hot: bool } e o conteúdo dentro.
import QtQuick

Item {
    id: box
    property color fill: Theme.c.surfaceContainer
    property bool selected: false       // destaque na cor principal
    property bool hot: false            // mouse em cima
    property bool sunken: false         // campo de texto: luz e sombra invertidas
    property int px: 2                  // tamanho do "pixel" da borda
    readonly property color base: selected ? Theme.c.primaryContainer : fill
    readonly property color face: hot ? Qt.lighter(base, 1.15) : base
    readonly property color light: Qt.lighter(face, 1.45)
    readonly property color shade: Qt.darker(face, 1.7)

    // contorno escuro em cruz: deixa os 4 cantos sem pintar
    Rectangle { anchors { fill: parent; leftMargin: box.px; rightMargin: box.px } color: Theme.c.surfaceContainerLowest }
    Rectangle { anchors { fill: parent; topMargin: box.px; bottomMargin: box.px } color: Theme.c.surfaceContainerLowest }
    Rectangle { anchors { fill: parent; margins: box.px } color: box.face }
    Rectangle { anchors { left: parent.left; right: parent.right; top: parent.top; margins: box.px } height: box.px; color: box.sunken ? box.shade : box.light }
    Rectangle { anchors { left: parent.left; top: parent.top; bottom: parent.bottom; margins: box.px } width: box.px; color: box.sunken ? box.shade : box.light }
    Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: box.px } height: box.px; color: box.sunken ? box.light : box.shade }
    Rectangle { anchors { right: parent.right; top: parent.top; bottom: parent.bottom; margins: box.px } width: box.px; color: box.sunken ? box.light : box.shade }
}
