import QtQuick

Rectangle {
    id: b
    property alias text: label.text
    property bool primary: false
    property bool big: false
    property bool enabledLook: true
    readonly property bool hovered: ma.containsMouse
    signal clicked()

    implicitWidth: label.implicitWidth + (big ? 60 : 28)
    implicitHeight: big ? 42 : 32
    radius: 8
    opacity: enabledLook ? 1 : 0.5
    color: primary ? (ma.containsMouse ? Theme.c.onPrimaryContainer : Theme.c.primary)
                   : (ma.containsMouse ? Theme.c.surfaceBright : Theme.c.surfaceContainerHighest)
    Behavior on color { ColorAnimation { duration: 150 } }

    T {
        id: label
        anchors.centerIn: parent
        font.pixelSize: b.big ? 15 : 12
        font.bold: b.primary
        color: b.primary ? Theme.c.onPrimary : Theme.c.onSurface
    }
    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: if (b.enabledLook) b.clicked()
    }
}
