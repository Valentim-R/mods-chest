// Escolha entre poucas opções (ex.: "Padrão" | "Personalizada")
import QtQuick

Rectangle {
    id: seg
    property var options: []
    property int current: 0
    signal picked(int index)
    implicitWidth: row.implicitWidth + 6
    implicitHeight: 32
    radius: 8
    color: Theme.c.surfaceContainer
    Row {
        id: row
        anchors.centerIn: parent
        spacing: 2
        Repeater {
            model: seg.options
            delegate: Rectangle {
                required property var modelData
                required property int index
                width: lbl.implicitWidth + 24
                height: 26
                radius: 6
                color: index === seg.current ? Theme.c.primaryContainer : (ma.containsMouse ? Theme.c.surfaceContainerHigh : "transparent")
                T {
                    id: lbl
                    anchors.centerIn: parent
                    text: modelData
                    font.pixelSize: 12
                    color: index === seg.current ? Theme.c.onPrimaryContainer : Theme.c.onSurfaceVariant
                }
                MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: seg.picked(index) }
            }
        }
    }
}
