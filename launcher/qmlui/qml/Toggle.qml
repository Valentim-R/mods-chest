// Chave liga/desliga no visual Pixel: trilho quadrado e botão quadrado (liga = roxo)
import QtQuick

Item {
    id: sw
    property bool on: false
    signal toggled(bool value)
    implicitWidth: 44
    implicitHeight: 24

    PixelBox { anchors.fill: parent; tone: sw.on ? "primary" : "field"; px: 3; hot: ma.containsMouse }
    Rectangle {
        id: knob
        width: 12; height: 12
        y: (parent.height - height) / 2
        x: sw.on ? parent.width - width - 8 : 8
        color: sw.on ? Theme.c.onPrimaryContainer : Theme.c.onSurfaceVariant
        Behavior on x { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
    }
    MouseArea {
        id: ma
        anchors.fill: parent
        anchors.margins: -6
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: sw.toggled(!sw.on)
    }
}
