// Topo das telas internas: logo, "← Biblioteca" e o nome da tela (igual à página da instância)
import QtQuick

Row {
    id: nav
    property string title: ""
    signal back()
    spacing: 20
    height: 40
    T {
        anchors.verticalCenter: parent.verticalCenter
        text: Launcher.appName.toUpperCase()
        color: Theme.c.primary
        font.weight: Font.ExtraBold
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: nav.back() }
    }
    Item {
        width: backText.implicitWidth
        height: 40
        T {
            id: backText
            anchors.verticalCenter: parent.verticalCenter
            text: "← Biblioteca"
            color: backMa.containsMouse ? Theme.c.onSurface : Theme.c.onSurfaceVariant
        }
        MouseArea { id: backMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: nav.back() }
    }
    Item {
        width: curText.implicitWidth
        height: 40
        T { id: curText; anchors.verticalCenter: parent.verticalCenter; text: nav.title }
        Rectangle { anchors { left: curText.left; right: curText.right; top: curText.bottom; topMargin: 3 } height: 2; color: Theme.c.primary }
    }
}
