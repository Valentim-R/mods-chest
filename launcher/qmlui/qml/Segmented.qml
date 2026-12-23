// Escolha entre poucas opções (ex.: "Padrão" | "Personalizada") no visual Pixel; a escolhida é roxa
import QtQuick

Item {
    id: seg
    property var options: []
    property int current: 0
    property bool navigation: false
    property bool large: false
    readonly property int columns: navigation && width / Math.max(1, options.length) < (options.length === 10 ? 94 : 108) ? Math.ceil(options.length / 2) : options.length
    readonly property int rows: navigation && columns < options.length ? 2 : 1
    signal picked(int index)
    implicitWidth: navigation ? options.length * 294 : row.implicitWidth + 10
    implicitHeight: navigation ? (rows === 2 ? 92 : 55) : large ? 58 : 44

    PixelBox { visible: !seg.navigation; anchors.fill: parent; tone: "field"; px: 3 }
    Row { id: row; anchors.centerIn: parent; spacing: 2 }
    Flow { id: tabs; anchors.fill: parent }
    Repeater {
        parent: seg.navigation ? tabs : row
        model: seg.options
        delegate: Item {
            id: option
            required property var modelData
            required property int index
            readonly property bool chosen: index === seg.current
            Accessible.role: seg.navigation ? Accessible.PageTab : Accessible.RadioButton
            Accessible.name: modelData
            Accessible.selected: chosen
            Accessible.onPressAction: seg.picked(index)
            readonly property int countInRow: index < seg.columns ? seg.columns : seg.options.length - seg.columns
            readonly property int columnIndex: index % seg.columns
            width: seg.navigation ? Math.floor(seg.width * (columnIndex + 1) / countInRow)
                                  - Math.floor(seg.width * columnIndex / countInRow) : lbl.implicitWidth + (seg.large ? 54 : 28)
            height: seg.navigation ? seg.height / seg.rows : seg.height - 10
            activeFocusOnTab: true
            Keys.onSpacePressed: seg.picked(index)
            Keys.onReturnPressed: seg.picked(index)
            Keys.onEnterPressed: seg.picked(index)
            // Aba ativa elevada, com moldura e base lilás. A área clicável é sempre a mesma.
            Rectangle {
                visible: seg.navigation
                anchors.fill: parent
                anchors.topMargin: option.chosen ? 0 : 4
                color: option.chosen ? "#554292" : "#0D0D0D"
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: option.chosen ? 2 : 3
                    anchors.bottomMargin: option.chosen ? 7 : 3
                    color: option.chosen ? "#28203F" : ma.containsMouse ? "#242424" : "#171717"
                    Rectangle {
                        visible: !option.chosen
                        width: parent.width; height: 2; color: "#282828"
                    }
                }
                Rectangle {
                    visible: option.chosen
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 2; rightMargin: 2 }
                    height: 5; color: "#BB99FF"
                }
                Rectangle {
                    visible: option.activeFocus
                    anchors.fill: parent
                    color: "transparent"; border.width: 2; border.color: "#BB99FF"
                }
            }
            PixelBox {
                anchors.fill: parent
                visible: !seg.navigation && (index === seg.current || ma.containsMouse || parent.activeFocus)
                tone: index === seg.current ? "primary" : "control"
                px: 3
            }
            T {
                id: lbl
                anchors.centerIn: parent
                anchors.verticalCenterOffset: seg.navigation ? (option.chosen ? -3 : 2) : 0
                text: modelData
                elide: Text.ElideNone
                font.pixelSize: seg.large || (seg.navigation && parent.width >= 160) ? 17 : seg.navigation && parent.width > 118 ? 16 : 14
                font.weight: index === seg.current ? Font.DemiBold : Font.Normal
                color: seg.navigation ? (option.chosen || ma.containsMouse ? "#EEEAFD" : "#C5C2C9")
                                      : option.chosen || ma.containsMouse ? Theme.c.onSurface : Theme.c.onSurfaceVariant
            }
            MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: seg.picked(index) }
        }
    }
}
