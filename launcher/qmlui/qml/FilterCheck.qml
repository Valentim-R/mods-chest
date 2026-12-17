import QtQuick

MouseArea {
    id: check
    required property string label
    required property bool checked
    property string icon: ""
    implicitHeight: 33
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    Rectangle {
        width: 24; height: 24
        anchors.verticalCenter: parent.verticalCenter
        color: check.checked ? "#513980" : "#101010"
        border.width: 2
        border.color: check.checked || check.containsMouse ? "#BB99FF" : "#454545"
        PixelIcon { visible: check.checked; anchors.centerIn: parent; size: 16; name: "confirmar-branco" }
    }
    PixelIcon {
        x: 34; anchors.verticalCenter: parent.verticalCenter
        name: check.icon; size: 16
    }
    T {
        x: check.icon ? 65 : 34
        width: parent.width - x
        anchors.verticalCenter: parent.verticalCenter
        text: check.label
        font.pixelSize: 16
    }
}
