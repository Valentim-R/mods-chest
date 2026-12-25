import QtQuick

Rectangle {
    id: t
    property alias text: label.text
    property color fg: Theme.c.secondary
    property bool live: false
    color: Theme.c.secondaryContainer
    radius: 0
    implicitHeight: 22
    implicitWidth: row.implicitWidth + 12

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 6
        Rectangle {
            visible: t.live
            width: 6; height: 6; radius: 0
            anchors.verticalCenter: parent.verticalCenter
            color: t.fg
            SequentialAnimation on opacity {
                running: t.visible && t.live && !t.Window.window?.renderPaused
                loops: Animation.Infinite
                NumberAnimation { to: 0.25; duration: 800 }
                NumberAnimation { to: 1; duration: 800 }
            }
        }
        T { id: label; font.pixelSize: 11; font.weight: Font.DemiBold; elide: Text.ElideNone; color: t.fg }
    }
}
