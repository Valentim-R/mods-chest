// Chave liga/desliga (igual ao protótipo: trilho 30x16, bolinha 12)
import QtQuick

Item {
    id: sw
    property bool on: false
    signal toggled(bool value)
    implicitWidth: 30
    implicitHeight: 16

    Rectangle {
        anchors.fill: parent
        radius: 8
        color: sw.on ? Theme.c.primary : Theme.c.outlineVariant
        Behavior on color { ColorAnimation { duration: 150 } }
        Rectangle {
            width: 12; height: 12; radius: 6
            y: 2
            x: sw.on ? parent.width - width - 2 : 2
            color: sw.on ? Theme.c.onPrimary : Theme.c.onSurfaceVariant
            Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
        }
    }
    MouseArea {
        anchors.fill: parent
        anchors.margins: -6
        cursorShape: Qt.PointingHandCursor
        onClicked: sw.toggled(!sw.on)
    }
}
