// Escolha entre poucas opções (ex.: "Padrão" | "Personalizada") no visual Pixel; a escolhida é roxa
import QtQuick

Item {
    id: seg
    property var options: []
    property int current: 0
    signal picked(int index)
    implicitWidth: row.implicitWidth + 10
    implicitHeight: 38

    PixelBox { anchors.fill: parent; tone: "field"; px: 3 }
    Row {
        id: row
        anchors.centerIn: parent
        spacing: 2
        Repeater {
            model: seg.options
            delegate: Item {
                required property var modelData
                required property int index
                width: lbl.implicitWidth + 28
                height: 28
                PixelBox {
                    anchors.fill: parent
                    visible: index === seg.current || ma.containsMouse
                    tone: index === seg.current ? "primary" : "control"
                    px: 3
                }
                T {
                    id: lbl
                    anchors.centerIn: parent
                    text: modelData
                    elide: Text.ElideNone
                    font.pixelSize: 13
                    font.weight: index === seg.current ? Font.DemiBold : Font.Normal
                    color: index === seg.current || ma.containsMouse ? Theme.c.onSurface : Theme.c.onSurfaceVariant
                }
                MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: seg.picked(index) }
            }
        }
    }
}
