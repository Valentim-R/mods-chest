import QtQuick

Rectangle {
    id: t
    property alias text: label.text
    property color fg: Theme.c.secondary
    property bool live: false
    color: Theme.c.secondaryContainer
    radius: 4
    implicitHeight: 20
    implicitWidth: row.implicitWidth + 12

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 6
        Rectangle {
            visible: t.live
            width: 7; height: 7; radius: 4
            anchors.verticalCenter: parent.verticalCenter
            color: t.fg
            SequentialAnimation on opacity {
                running: t.live
                loops: Animation.Infinite
                NumberAnimation { to: 0.25; duration: 800 }
                NumberAnimation { to: 1; duration: 800 }
            }
        }
        T { id: label; font.pixelSize: 10; color: t.fg }
    }
}
